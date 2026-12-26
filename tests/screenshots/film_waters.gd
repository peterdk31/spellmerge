extends "res://tests/support/screenshot.gd"
## Films of the game's waters, a picture every other frame into `user://film/<part>/`: run once on today's look and once
## on a new one, the two lie side by side frame for frame (nothing in the game reads a look).
##
## `-- --part=crypt|graveyard|gardens|beach` (a fight on wet ground), `close` (one puddle through all its states),
## `pond`, `fountain` (`rock`: the shore's), `spout`; `--every=2` how many frames apart; `--stills` a few pictures instead.

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const PLACES: Dictionary[String, String] = {
	"crypt": "res://content/rooms/crypt/arena_01.tres",
	"close": "res://content/rooms/crypt/arena_01.tres",
	"graveyard": "res://content/rooms/graveyard/grave_rows/grave_rows.tres",
	"gardens": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"beach": "res://content/rooms/shore/shore_long/shore_long.tres",
	"pond": "res://content/rooms/gardens/gardens_pond/gardens_pond.tres",
	"spout": "res://content/rooms/gardens/gardens_fountain/gardens_fountain.tres",
	"surf": "res://content/rooms/shore/shore_long/shore_long.tres",
}
const FOES: Dictionary[String, Array] = {
	"crypt": ["splinter", "crypt_mite", "spitter"],
	"graveyard": ["splinter", "crypt_mite", "spitter"],
	"gardens": ["splinter", "storm_fork", "spitter"],
	"beach": ["paddle", "parasol", "paddle"],
}

var _args: Dictionary[String, String] = {}
var _flow: Node = null
var _wizard: Actor = null
var _events: EventBus = null
var _part: String = ""
var _taken: int = 0
var _every: int = 2


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat", "Spells", "Hud", "Events", "Cover"]):
		return
	for argument: String in OS.get_cmdline_user_args():
		_args[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	_every = int(_args.get("every", "2"))
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	for part: String in _args.get("part", "").split(",", false):
		_part = part
		_taken = 0
		if part == "fountain" or part == "rock":
			await _fountain(part == "rock")
			_flow.call("stop_run")
			await settle(10)
			continue
		if part == "pond_mirrored":
			await _mirrored_pond()
			_flow.call("stop_run")
			await settle(10)
			continue
		if not await _enter(ResourceLoader.load(PLACES[part]) as RoomBase):
			return
		match part:
			"close": await _close()
			"pond": await _look_at(Vector2(416.0, 384.0), 6.0)
			"surf": await _look_at(_wizard.global_position, 1.0)
			"spout": await _look_at(Vector2(150.0, 172.0), 4.0)
			_: await _fight()
		_flow.call("stop_run")
		await settle(10)


func _enter(room: RoomBase) -> bool:
	_flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % room.id)
		return false
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	root.get_node("Hud").set("visible", false)
	await settle(150)
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var tide: Node = root.get_node_or_null("Tide")
	var run: TideRun = tide.call("run_of", 0) as TideRun if tide != null else null
	if run != null:
		run.wait = 1.0e9
	await settle(10)
	return true


## `frames` frames of the film, `each` called before each with the frame's number.
func _roll(frames: int, each: Callable = Callable()) -> void:
	for at in frames:
		if _args.has("stop") and _taken >= int(_args["stop"]):
			return
		if each.is_valid():
			each.call(at)
		if at % _every == 0:
			var image: Image = await grab()
			image.convert(Image.FORMAT_RGB8)
			var folder: String = "user://film/%s" % _part
			DirAccess.make_dir_recursive_absolute(folder)
			image.save_jpg("%s/%04d.jpg" % [folder, _taken], 0.97)
			_taken += 1
		else:
			await settle(1)


func _look_at(at: Vector2, seconds: float) -> void:
	_wizard.set_place(at)
	await settle(90)
	await _roll(int(seconds * 60.0))


func _touch(element: StringName, at: Vector2, radius: float) -> void:
	_events.emit_signal("floor_touched", -1, element, at, radius, 0)


## The wizard's water and lightning among foes, then a walk through what they left.
func _fight() -> void:
	_events.enemy_telegraphs_changed.emit(true)
	var spells: Node = root.get_node("Spells")
	var cards: Array[Array] = [[&"water", &"bolt"], [&"water", &"nova"], [&"lightning", &"bolt"]]
	for n in cards.size():
		var picked: Array[StringName] = []
		picked.assign(cards[n])
		spells.call("install_staff", _wizard.id, n + 1, spells.call("compile_staff", picked, STAFF))
	var stood: Vector2 = _wizard.global_position
	var foes: Array = FOES[_part]
	for n in foes.size():
		var foe: Actor = RoomContents.make_body(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [foes[n], foes[n]]) as EnemyBase) as Actor
		_wizard.get_parent().add_child(foe)
		foe.health.max_health = 1.0e5
		foe.health.health = 1.0e5
		foe.set_place(stood + Vector2(150.0, 0.0).rotated(-0.7 + 0.7 * float(n)))
	await settle(30)
	var step: Callable = func(at: int) -> void:
		if at < 390:
			_wizard.set_place(stood)
		else:
			_wizard.set_place(stood + Vector2(float(at - 390) * 0.9, 14.0 * sin(float(at - 390) * 0.04)))
		if at < 230 and at % 18 == 0:
			spells.call("cast_staff", _wizard.id, 1, stood, Vector2.from_angle(-0.6 + 0.4 * float((at / 18) % 4)), 100.0)
		if at == 60 or at == 150:
			spells.call("cast_staff", _wizard.id, 2, stood + Vector2(60.0, 0.0), Vector2.RIGHT, 100.0)
			_touch(&"water", stood + Vector2(84.0, 8.0), 34.0)
			_touch(&"water", stood + Vector2(50.0, -18.0), 24.0)
		if at >= 240 and at < 380 and at % 40 == 0:
			spells.call("cast_staff", _wizard.id, 3, stood, Vector2.from_angle(-0.3 + 0.3 * float((at / 40) % 3)), 100.0)
	await _roll(510, step)


## One puddle laid, walked through, live, frozen, thawed and dried.
func _close() -> void:
	var stood: Vector2 = _wizard.global_position
	var middle: Vector2 = stood + Vector2(96.0, 0.0)
	var walk: Callable = func(at: int) -> void:
		if at == 10:
			_puddle(middle)
		_wizard.set_place(stood if at < 60 else stood + Vector2(minf(float(at - 60) * 1.0, 190.0), 0.0))
		if at == 250 or at == 600:
			_touch(&"lightning", middle + Vector2(-10.0, 4.0), 0.0)
		if at == 420:
			_touch(&"frost", middle, 60.0)
		if at == 540:
			_touch(&"fire", middle, 60.0)
	await _roll(640, walk)
	if _args.has("stop"):
		return
	# Until just before it dries (12 s after the thaw).
	var cover: Node = root.get_node("Cover")
	if not await wait_for(func() -> bool: return _state(cover, middle) == &"drying", 60 * 30):
		fail("the puddle did not dry")
		return
	await _roll(120)


func _puddle(middle: Vector2) -> void:
	for at: Vector2 in [Vector2(0, 0), Vector2(22, 4), Vector2(-20, 8), Vector2(6, 18), Vector2(-6, -16), Vector2(30, -12), Vector2(-32, -6)]:
		_touch(&"water", middle + at, 15.0)


func _state(cover: Node, at: Vector2) -> StringName:
	var state: CoverState = cover.call("cover_state_at", (cover.get("layout") as CoverLayout).cell_of(at))
	return state.state_id if state != null else &""


## The pool full, drunk to half and to nothing.
func _fountain(on_the_shore: bool) -> void:
	var templates: Array[StringName] = [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_fountain"]
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0] as Array[int], templates, [&"fight", &"start", &"fountain"] as Array[StringName])
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if on_the_shore:
		map = BiomeMap.new()
		map.add_room(&"shore_fountain", Vector2.ZERO, 0, &"fountain")
		map.work_out_depths()
		fights.resize(1)
	if not _flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle(30)
	_wizard = _flow.call("get_wizard", 0) as Actor
	root.get_node("Hud").set("visible", false)
	if not on_the_shore:
		Actor.set_place_of(_wizard, (_flow.get(&"biome").call(&"room_rect", 2) as Rect2).position + Vector2(224.0, 250.0))
	await settle(60)
	var pool: Node = _find_pool(root)
	if pool == null:
		fail("no pool")
		return
	_wizard.set_place((pool.get("area") as Rect2).get_center() + Vector2(0.0, 74.0))
	await settle(90)
	var held: float = 1.0
	await _roll(150)
	for left: float in [0.5, 0.0]:
		var from: float = held
		var say: Callable = func(at: int) -> void:
			pool.set("wanted", move_toward(from, left, float(at) / 70.0))
		await _roll(170, say)
		held = left


## The pond's room laid mirrored both ways: what lies in the water is still right.
func _mirrored_pond() -> void:
	var map := BiomeMap.new()
	map.add_room(&"gardens_pond", Vector2.ZERO, 3, &"fight")
	map.work_out_depths()
	var fights: Array[RoomFight] = [RoomFight.new()]
	if not _flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle(30)
	_wizard = _flow.call("get_wizard", 0) as Actor
	root.get_node("Hud").set("visible", false)
	var whole: Rect2 = _flow.get(&"biome").call(&"room_rect", 0) as Rect2
	await _look_at(whole.position + whole.size - Vector2(416.0, 250.0), 3.0)


func _find_pool(under: Node) -> Node:
	if under.get_script() != null and (under.get_script() as Script).resource_path.ends_with("fountain_pool.gd"):
		return under
	for child in under.get_children():
		var found: Node = _find_pool(child)
		if found != null:
			return found
	return null
