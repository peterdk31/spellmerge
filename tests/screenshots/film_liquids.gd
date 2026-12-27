extends "res://tests/support/screenshot.gd"
## Films of the floor's liquids, a picture every other frame into `user://film/<part>/`. Run once on one look and once
## on another, the two lie side by side frame for frame: nothing in the game reads a look.
##
## `-- --part=<a part of PLACES>[,<another>]`: `side_dark`, `side_light` (every liquid side by side), `oil` (a slick
## poured, walked through, a flame carried past, lit, burning, scorched), `puddle` (one laid, walked through, live,
## frozen, thawed, dried), `pools` (the Pool card in every infusion), `crypt`, `graveyard`, `gardens`, `beach` (a fight
## on wet and burning ground). `--every=2`: how many frames apart; `--low`: the effects' Low row.

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const CRYPT: String = "res://content/rooms/crypt/arena_01.tres"
const SHORE: String = "res://content/rooms/shore/shore_long/shore_long.tres"
const PLACES: Dictionary[String, String] = {
	"side_dark": CRYPT,
	"side_light": SHORE,
	"oil": CRYPT,
	"puddle": CRYPT,
	"pools": CRYPT,
	"crypt": CRYPT,
	"graveyard": "res://content/rooms/graveyard/grave_rows/grave_rows.tres",
	"gardens": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"beach": SHORE,
}
const FOES: Dictionary[String, Array] = {
	"crypt": ["splinter", "crypt_mite", "spitter"],
	"graveyard": ["splinter", "crypt_mite", "spitter"],
	"gardens": ["splinter", "storm_fork", "spitter"],
	"beach": ["paddle", "parasol", "paddle"],
}
const INFUSIONS: Array[StringName] = [&"water", &"oil", &"mend", &"fire", &"frost", &"lightning", &"storm", &"void"]
## Where the liquids of the side by side lie from its middle, from where the crypt's wizard starts to the open floor in
## its middle, and the touches that lay a small spill and a wide one (world px).
const APART := Vector2(74.0, 56.0)
const IN_THE_CRYPT := Vector2(112.0, -26.0)
const SMALL: Array[Vector2] = [Vector2(0, 0), Vector2(16, 3), Vector2(-15, 6), Vector2(4, 12), Vector2(-4, -11)]
const WIDE: Array[Vector2] = [Vector2(0, 0), Vector2(22, 4), Vector2(-20, 8), Vector2(6, 18), Vector2(-6, -16), Vector2(30, -12), Vector2(-32, -6)]

var _flow: Node = null
var _spells: Node = null
var _events: EventBus = null
var _wizard: Actor = null
var _part: String = ""
var _taken: int = 0
var _every: int = 2


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Spells", "Hud", "Events", "Cover"]):
		return
	var parts: String = ""
	var low: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			parts = argument.get_slice("=", 1)
		elif argument.begins_with("--every="):
			_every = int(argument.get_slice("=", 1))
		low = low or argument == "--low"
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_events = EventBus.of(root)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	for part: String in parts.split(",", false):
		_part = part
		_taken = 0
		if not await _enter(ResourceLoader.load(PLACES[part]) as RoomBase):
			return
		if low:
			(root.get_node("Feel").call("cover") as Node).call("set_floor_quality", 0.0, false)
		match part:
			"side_dark", "side_light": await _side()
			"oil": await _oil()
			"puddle": await _puddle()
			"pools": await _pools()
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
func _roll(frames: int, each: Callable) -> void:
	for at in frames:
		each.call(at)
		if at % _every == 0:
			var image: Image = await grab()
			image.convert(Image.FORMAT_RGB8)
			var folder: String = "user://film/%s" % _part
			DirAccess.make_dir_recursive_absolute(folder)
			image.save_jpg("%s/%04d.jpg" % [folder, _taken], 0.97)
			_taken += 1
			# The picture is taken within its frame: on to the next, as below.
			await settle(1)
		else:
			# Only what is saved is drawn, but for the frame before it (what is handed to the drawing server a frame late).
			# Needs --fixed-fps 60: a frame not drawn takes no time of its own.
			RenderingServer.render_loop_enabled = at % _every >= _every - 2
			await settle(1)
			RenderingServer.render_loop_enabled = true


func _touch(element: StringName, at: Vector2, radius: float) -> void:
	_events.emit_signal("floor_touched", -1, element, at, radius, 0)


func _spill(element: StringName, middle: Vector2, touches: Array[Vector2], radius: float) -> void:
	for at in touches:
		_touch(element, middle + at, radius)


func _staff(slot: int, cards: Array[StringName]) -> void:
	_spells.call("install_staff", _wizard.id, slot, _spells.call("compile_staff", cards, STAFF))


func _cast(slot: int, from: Vector2, way: Vector2) -> void:
	_spells.call("cast_staff", _wizard.id, slot, from, way, 100.0)


## Two rows: water, live water, ice, steam; oil, burning oil, scorched, the Mend card's pool. The wizard stands between.
func _side() -> void:
	var stood: Vector2 = _wizard.global_position + (Vector2(-44.0, -44.0) if _part == "side_light" else IN_THE_CRYPT)
	var spot: Callable = func(n: int) -> Vector2:
		return stood + Vector2((float(n % 4) - 1.5) * APART.x, (float(n / 4) - 0.5) * APART.y)
	_staff(3, [&"mend", &"pool"])
	_wizard.set_place(stood)
	# The scorched one first: it burns down before the film begins.
	_spill(&"oil", spot.call(6), SMALL, 10.0)
	await settle(30)
	_touch(&"fire", spot.call(6), 40.0)
	await settle(440)
	_spill(&"water", spot.call(2), SMALL, 10.0)
	_spill(&"water", spot.call(3), SMALL, 10.0)
	await settle(30)
	_touch(&"frost", spot.call(2), 40.0)
	await _roll(240, func(at: int) -> void:
		_wizard.set_place(stood)
		if at == 0:
			for n: int in [0, 1]:
				_spill(&"water", spot.call(n), SMALL, 10.0)
			for n: int in [4, 5]:
				_spill(&"oil", spot.call(n), SMALL, 10.0)
			_cast(3, spot.call(7) - Vector2(40.0, 0.0), Vector2.RIGHT)
		if at == 36:
			_touch(&"fire", spot.call(5), 40.0)
		if at >= 40 and at % 50 == 40:
			_touch(&"lightning", spot.call(1), 0.0)
		if at % 60 == 50:
			_touch(&"fire", spot.call(3), 40.0)
		if at > 60 and at % 60 == 25:
			_spill(&"water", spot.call(3), SMALL, 10.0))


## The walk through a spill to the right of where the wizard `stood`, from frame `from`.
func _walk(stood: Vector2, at: int, from: int) -> void:
	_wizard.set_place(stood + Vector2(clampf(float(at - from), 0.0, 190.0), 0.0))


func _oil() -> void:
	var stood: Vector2 = _wizard.global_position
	var middle: Vector2 = stood + Vector2(96.0, 0.0)
	_staff(3, [&"fire", &"bolt"])
	await _roll(1040, func(at: int) -> void:
		if at == 10:
			_spill(&"oil", middle, WIDE, 15.0)
		_walk(stood, at, 60)
		# Bolts of fire over the floor beside it, none landing on it.
		if at >= 260 and at < 340 and at % 30 == 20:
			_cast(3, middle + Vector2(-70.0, -52.0), Vector2.RIGHT)
		if at == 370:
			_touch(&"fire", middle + Vector2(-36.0, -4.0), 6.0))


func _puddle() -> void:
	var stood: Vector2 = _wizard.global_position
	var middle: Vector2 = stood + Vector2(96.0, 0.0)
	await _roll(600, func(at: int) -> void:
		if at == 10:
			_spill(&"water", middle, WIDE, 15.0)
		_walk(stood, at, 60)
		if at == 250:
			_touch(&"lightning", middle + Vector2(-10.0, 4.0), 0.0)
		if at == 400:
			_touch(&"frost", middle, 60.0)
		if at == 520:
			_touch(&"fire", middle, 60.0))
	# Until just before it dries (12 s after the thaw).
	var cover: Node = root.get_node("Cover")
	var drying: Callable = func() -> bool:
		var state: CoverState = cover.call("cover_state_at", (cover.get("layout") as CoverLayout).cell_of(middle))
		return state != null and state.state_id == &"drying"
	if not await wait_for(drying, 60 * 30):
		fail("the puddle did not dry")
		return
	await _roll(120, func(_at: int) -> void: pass)


## The Pool card in each infusion, four at a time (a staff each: one built anew ends what it cast).
func _pools() -> void:
	var stood: Vector2 = _wizard.global_position + IN_THE_CRYPT
	await _roll(240, func(at: int) -> void:
		_wizard.set_place(stood)
		if at % 120 == 0:
			for n in 4:
				_staff(n, [INFUSIONS[at / 120 * 4 + n], &"pool"])
		if at % 120 == 4:
			for n in 4:
				_cast(n, stood + Vector2((float(n) - 1.5) * 72.0 - 64.0, -28.0 + float(at / 120) * 60.0), Vector2.RIGHT))


## The wizard's water and lightning among foes, oil lit behind them, then a walk through what they left.
func _fight() -> void:
	_events.enemy_telegraphs_changed.emit(true)
	_staff(1, [&"water", &"bolt"])
	_staff(2, [&"water", &"nova"])
	_staff(3, [&"lightning", &"bolt"])
	var stood: Vector2 = _wizard.global_position
	var foes: Array = FOES[_part]
	for n in foes.size():
		var foe: Actor = RoomContents.make_body(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [foes[n], foes[n]]) as EnemyBase) as Actor
		_wizard.get_parent().add_child(foe)
		foe.health.max_health = 1.0e5
		foe.health.health = 1.0e5
		foe.set_place(stood + Vector2(150.0, 0.0).rotated(-0.7 + 0.7 * float(n)))
	await settle(30)
	await _roll(510, func(at: int) -> void:
		var walked: float = maxf(float(at - 390), 0.0)
		_wizard.set_place(stood + Vector2(walked * 0.9, 14.0 * sin(walked * 0.04)))
		if at < 230 and at % 18 == 0:
			_cast(1, stood, Vector2.from_angle(-0.6 + 0.4 * float((at / 18) % 4)))
		if at == 60 or at == 150:
			_cast(2, stood + Vector2(60.0, 0.0), Vector2.RIGHT)
			_touch(&"water", stood + Vector2(84.0, 8.0), 34.0)
			_touch(&"water", stood + Vector2(50.0, -18.0), 24.0)
		if at == 170:
			_touch(&"oil", stood + Vector2(150.0, 40.0), 34.0)
		if at == 220:
			_touch(&"fire", stood + Vector2(140.0, 40.0), 8.0)
		if at >= 240 and at < 380 and at % 40 == 0:
			_cast(3, stood, Vector2.from_angle(-0.3 + 0.3 * float((at / 40) % 3))))
