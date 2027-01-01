extends "res://tests/support/screenshot.gd"
## Films of the fire on the ground (gameplay/feel/ground_fire.gd), a picture every other frame into
## `user://film/<part>/`: `-- --part=<a part of PLACES>[,<another>]`, `--low` for the effects' Low row.
## `oil`: a slick lit at one end, burning from cell to cell until it is soot; `bed`: a garden's flower beds lit by
## what lands in them; `web`: the crypt's cobwebs; `fight`: foes and a wizard on burning ground, one of them on fire.
## `pool`, `pool_trail`, `pool_fight`, `pool_oil` (beside and over burning oil), `pool_mix` (with other infusions): pools
## with Fire; `thicket`, `clippings`, `heap` (one that smokes first), `plants` (both, beside burning oil): props.

const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const CRYPT: String = "res://content/rooms/crypt/arena_01.tres"
const PLACES: Dictionary[String, String] = {
	"oil": CRYPT,
	"fight": CRYPT,
	"web": CRYPT,
	"props": CRYPT,
	"pool": CRYPT,
	"pool_trail": CRYPT,
	"pool_fight": CRYPT,
	"pool_oil": CRYPT,
	"pool_mix": CRYPT,
	"thicket": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"heap": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"clippings": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"plants": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"bed": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
}
const WIDE: Array[Vector2] = [Vector2(0, 0), Vector2(22, 4), Vector2(-20, 8), Vector2(6, 18), Vector2(-6, -16), Vector2(30, -12), Vector2(-32, -6)]
const HALF := Vector2i(112, 70)
const EVERY: int = 4

var _flow: Node = null
var _events: EventBus = null
var _wizard: Actor = null
var _part: String = ""
var _shots: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Spells", "Combat", "Hud", "Events"]):
		return
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var parts: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			parts = argument.get_slice("=", 1)
		if argument.begins_with("--shots="):
			for shot_at in argument.get_slice("=", 1).split(","):
				_shots.append(int(shot_at))
	for part: String in parts.split(",", false):
		_part = part
		if not await _enter(ResourceLoader.load(PLACES[part]) as RoomBase):
			return
		if OS.get_cmdline_user_args().has("--low"):
			root.get_node("Feel").call("set_effects_mode", EffectsQualityScript.setting_of(EffectsQualityScript.Level.LOW))
			await settle(30)
		match part:
			"oil": await _oil()
			"bed": await _light([&"frost_bed", &"lightning_bed"], 22.0, 100)
			"web": await _light([&"cobweb"], 22.0, 100)
			"fight": await _fight()
			"props": await _props()
			"thicket": await _plants(["thicket:burning", "thicket:", "thicket:"], 32.0, 260)
			"clippings": await _plants(["clippings:burns", "clippings:burns"], 52.0, 320)
			"heap": await _plants(["clippings:smokes"], 52.0, 180)
			"plants": await _plants(["thicket:burning", "clippings:burns"], 56.0, 130)
			"pool": await _pools([[&"fire", &"pool"]], 300)
			"pool_trail": await _pools([[&"slow", &"timer", &"bolt", &"fire", &"pool"]], 300, 130.0)
			"pool_mix": await _pools([[&"fire", &"frost", &"pool"], [&"fire", &"lightning", &"pool"], [&"frost", &"pool"]], 120)
			"pool_fight": await _pool_fight()
			"pool_oil": await _pool_oil()
		_flow.call("stop_run")
		await settle(10)


func _cover() -> Node:
	return root.get_node("Feel").call("cover") as Node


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
	await settle(10)
	return true


## `frames` frames of the film round `middle`, `each` called before each with the frame's number.
func _roll(frames: int, middle: Vector2, each: Callable) -> void:
	var folder: String = "user://film/%s" % _part
	DirAccess.make_dir_recursive_absolute(folder)
	for at in frames:
		each.call(at)
		if not _shots.is_empty() and at > _shots[_shots.size() - 1]:
			return
		if (at % EVERY == 0) if _shots.is_empty() else _shots.has(at):
			crop_round(await grab(), on_screen(middle), HALF).save_png("%s/%04d.png" % [folder, at])
		await settle(1)


func _touch(element: StringName, at: Vector2, radius: float) -> void:
	_events.emit_signal("floor_touched", -1, element, at, radius, 0)


func _oil() -> void:
	var stood: Vector2 = _wizard.global_position
	var middle: Vector2 = stood + Vector2(90.0, 0.0)
	await _roll(560, middle, func(at: int) -> void:
		_wizard.set_place(stood)
		if at == 0:
			for way in WIDE:
				_touch(&"oil", middle + way * 1.3, 18.0)
			for n in 5:
				_touch(&"oil", middle + Vector2(-90.0 + 12.0 * float(n), -4.0), 0.0)
		if at == 30:
			_touch(&"fire", middle + Vector2(-90.0, -4.0), 4.0))


## The cells of `kinds` nearest the wizard lit at three places, a moment apart.
func _light(kinds: Array[StringName], radius: float, frames: int) -> void:
	var layout: CoverLayout = _cover().get("layout") as CoverLayout
	var near: Vector2 = Vector2.INF
	for cell in layout.cells.size():
		var kind: CoverKind = layout.kind_at(cell)
		var middle: Vector2 = layout.cell_rect(cell).get_center()
		if kind != null and kinds.has(kind.id) and (not near.is_finite() or middle.distance_to(_wizard.global_position) < near.distance_to(_wizard.global_position)):
			near = middle
	if not near.is_finite():
		fail("%s has none of %s" % [_part, kinds])
		return
	_wizard.set_place(near + Vector2(0.0, 34.0))
	await settle(60)
	await _roll(frames, near, func(at: int) -> void:
		for n in 3:
			if at == 10 + 9 * n:
				_touch(&"fire", near + Vector2(24.0 * float(n), 12.0 * float(n)), radius))


func _fight() -> void:
	_events.enemy_telegraphs_changed.emit(true)
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _wizard.id, 1, spells.call("compile_staff", [&"lightning", &"bolt"] as Array[StringName], STAFF))
	spells.call("install_staff", _wizard.id, 2, spells.call("compile_staff", [&"frost", &"bolt"] as Array[StringName], STAFF))
	var stood: Vector2 = _wizard.global_position + Vector2(20.0, 0.0)
	var middle: Vector2 = stood + Vector2(70.0, 0.0)
	var foes: Array[Actor] = []
	for n in 3:
		var id: String = ["splinter", "crypt_mite", "spitter"][n]
		var foe := RoomContents.make_body(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [id, id]) as EnemyBase) as Actor
		_wizard.get_parent().add_child(foe)
		foe.health.max_health = 1.0e5
		foe.health.health = 1.0e5
		foe.set_place(middle + Vector2(20.0 + 24.0 * float(n), -34.0 + 32.0 * float(n)))
		foes.append(foe)
	await settle(40)
	await _roll(300, middle, func(at: int) -> void:
		_wizard.set_place(stood + Vector2(minf(float(at) * 0.25, 46.0), 8.0))
		if at == 0:
			for way in WIDE:
				_touch(&"oil", middle + way * 1.7, 24.0)
		if at == 20:
			_touch(&"fire", middle, 30.0)
			root.get_node("Combat").call("apply_status", _wizard.id, foes[0], &"burn", 30.0, 1.0)
		if at > 50 and at % 30 == 0:
			spells.call("cast_staff", _wizard.id, 1 + (at / 30) % 2, _wizard.global_position, Vector2.from_angle(-0.25 + 0.25 * float((at / 30) % 3)), 100.0))


## Painted flames beside the ground's: a thicket, clippings, a fire pit, the Pool card with Fire.
func _props() -> void:
	var stood: Vector2 = _wizard.global_position + Vector2(20.0, 0.0)
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _wizard.id, 1, spells.call("compile_staff", [&"fire", &"pool"] as Array[StringName], STAFF))
	var middle: Vector2 = stood + Vector2(80.0, 0.0)
	var made: Array[String] = ["thicket:burning", "clippings:burns", "fire_pit:lit"]
	await _roll(100, middle, func(at: int) -> void:
		_wizard.set_place(stood)
		if at == 0:
			for way in WIDE:
				_touch(&"oil", middle + Vector2(50.0, 36.0) + way * 0.7, 14.0)
			spells.call("cast_staff", _wizard.id, 1, middle + Vector2(-100.0, 40.0), Vector2.RIGHT, 100.0)
		if at == 20:
			_touch(&"fire", middle + Vector2(50.0, 36.0), 40.0)
			for n in made.size():
				var id: String = made[n].get_slice(":", 0)
				var body: Actor = PropBody.make(ResourceLoader.load("res://content/props/%s/%s.tres" % [id, id]) as PropBase)
				_wizard.get_parent().add_child(body)
				body.set_place(middle + Vector2(-60.0 + 62.0 * float(n), -24.0))
				EventBus.of(root).prop_state_requested.emit(body.id, StringName(made[n].get_slice(":", 1))))


## Staffs of `cards` cast once each, one under the other.
func _pools(cards: Array, frames: int, ahead: float = 56.0) -> void:
	var stood: Vector2 = _wizard.global_position + Vector2(20.0, 0.0)
	var spells: Node = root.get_node("Spells")
	for n in cards.size():
		spells.call("install_staff", _wizard.id, 1 + n, spells.call("compile_staff", Array(cards[n], TYPE_STRING_NAME, &"", null) as Array[StringName], STAFF))
	_wizard.set_place(stood)
	await settle(30)
	await _roll(frames, stood + Vector2(ahead, 0.0), func(at: int) -> void:
		_wizard.set_place(stood)
		if at == 6:
			for n in cards.size():
				spells.call("cast_staff", _wizard.id, 1 + n, stood + Vector2(0.0, (float(n) - 0.5 * float(cards.size() - 1)) * 44.0), Vector2.RIGHT, 100.0))


## Two pools with Fire and burning oil: one beside it, one half over it.
func _pool_oil() -> void:
	var stood: Vector2 = _wizard.global_position + Vector2(20.0, 0.0)
	var spells: Node = root.get_node("Spells")
	for n in 2:
		spells.call("install_staff", _wizard.id, 1 + n, spells.call("compile_staff", [&"fire", &"pool"] as Array[StringName], STAFF))
	var oil: Vector2 = stood + Vector2(112.0, 0.0)
	await _roll(160, stood + Vector2(70.0, 0.0), func(at: int) -> void:
		_wizard.set_place(stood + Vector2(-20.0, 0.0))
		if at == 0:
			for way in WIDE:
				_touch(&"oil", oil + way * Vector2(0.7, 1.7), 16.0)
		if at == 20:
			_touch(&"fire", oil, 60.0)
		if at == 40:
			spells.call("cast_staff", _wizard.id, 1, stood + Vector2(-36.0, -32.0), Vector2.RIGHT, 100.0)
			spells.call("cast_staff", _wizard.id, 2, stood + Vector2(26.0, 30.0), Vector2.RIGHT, 100.0))


## Foes, one of them on fire, and a wizard who shoots and pours pools with Fire under them.
func _pool_fight() -> void:
	_events.enemy_telegraphs_changed.emit(true)
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _wizard.id, 1, spells.call("compile_staff", [&"lightning", &"bolt"] as Array[StringName], STAFF))
	for n in 2:
		spells.call("install_staff", _wizard.id, 2 + n, spells.call("compile_staff", [&"fire", &"pool"] as Array[StringName], STAFF))
	var stood: Vector2 = _wizard.global_position + Vector2(20.0, 0.0)
	var middle: Vector2 = stood + Vector2(70.0, 0.0)
	var foes: Array[Actor] = []
	for n in 3:
		var id: String = ["splinter", "crypt_mite", "spitter"][n]
		var foe := RoomContents.make_body(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [id, id]) as EnemyBase) as Actor
		_wizard.get_parent().add_child(foe)
		foe.health.max_health = 1.0e5
		foe.health.health = 1.0e5
		foe.set_place(middle + Vector2(20.0 + 24.0 * float(n), -34.0 + 32.0 * float(n)))
		foes.append(foe)
	await settle(40)
	await _roll(300, middle, func(at: int) -> void:
		_wizard.set_place(stood + Vector2(minf(float(at) * 0.25, 46.0), 8.0))
		if at == 10:
			root.get_node("Combat").call("apply_status", _wizard.id, foes[0], &"burn", 30.0, 1.0)
			spells.call("cast_staff", _wizard.id, 2, middle + Vector2(-56.0, 12.0), Vector2.RIGHT, 100.0)
		if at == 50:
			spells.call("cast_staff", _wizard.id, 3, middle + Vector2(-26.0, -14.0), Vector2.RIGHT, 100.0)
		if at > 50 and at % 30 == 0:
			spells.call("cast_staff", _wizard.id, 1, _wizard.global_position, Vector2.from_angle(-0.25 + 0.25 * float((at / 30) % 3)), 100.0))


## Props side by side, `apart` px, each `<id>:<the state asked of it>` (none: it catches from the one beside it); `plants`
## with burning oil to their right.
func _plants(named: Array[String], apart: float, frames: int) -> void:
	var middle: Vector2 = _wizard.global_position + Vector2(0.0, 26.0)
	_wizard.set_place(middle + Vector2(0.0, 44.0))
	var oil: Vector2 = middle + Vector2(66.0, -2.0)
	var bodies: Array[Actor] = []
	for n in named.size():
		var id: String = named[n].get_slice(":", 0)
		var body: Actor = PropBody.make(ResourceLoader.load("res://content/props/%s/%s.tres" % [id, id]) as PropBase)
		_wizard.get_parent().add_child(body)
		body.set_place(middle + Vector2((float(n) - 0.5 * float(named.size() - 1)) * apart - (36.0 if _part == "plants" else 0.0), 10.0))
		if id == "clippings":
			EventBus.of(root).prop_state_requested.emit(body.id, &"lying")
		bodies.append(body)
	await settle(60)
	await _roll(frames, middle, func(at: int) -> void:
		if _part == "plants" and at == 0:
			for way in WIDE:
				_touch(&"oil", oil + way * 0.7, 12.0)
		if _part == "plants" and at == 24:
			_touch(&"fire", oil, 40.0)
		if at == (40 if _part == "plants" else 12):
			for n in named.size():
				var asked: String = named[n].get_slice(":", 1)
				if asked != "":
					EventBus.of(root).prop_state_requested.emit(bodies[n].id, StringName(asked)))
