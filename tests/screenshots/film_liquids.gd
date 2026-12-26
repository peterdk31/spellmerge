extends "res://tests/screenshots/film_waters.gd"
## Films of the game's other liquids, staged and kept as `film_waters.gd`'s (into `user://film/<part>/`).
##
## `-- --part=side_dark|side_light` (every liquid of the floor side by side, a dark place and a light one), `oil` (one
## slick close: poured, walked through, a flame carried past, alight, scorched), `pools` (the Pool card in every
## infusion), `lobs` (what thrown and sprayed liquids leave), `can` (the Watering Can tending), `soup` (the castle's
## kitchen), `roof` (its rain), `ichor` (foes falling).

const MORE: Dictionary[String, String] = {
	"side_dark": "res://content/rooms/crypt/arena_01.tres",
	"side_light": "res://content/rooms/shore/shore_long/shore_long.tres",
	"oil": "res://content/rooms/crypt/arena_01.tres",
	"pools": "res://content/rooms/crypt/arena_01.tres",
	"lobs": "res://content/rooms/crypt/arena_01.tres",
	"can": "res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres",
	"soup": "res://content/rooms/castle/castle_kitchen/castle_kitchen.tres",
	"roof": "res://content/rooms/castle/castle_roof/castle_roof.tres",
	"ichor": "res://content/rooms/crypt/arena_01.tres",
}
const INFUSIONS: Array[StringName] = [&"water", &"oil", &"mend", &"fire", &"frost", &"lightning", &"storm", &"void"]
## Where the slicks and puddles of the side by side lie from its middle (world px).
const APART := Vector2(74.0, 56.0)

## From where the crypt's wizard starts to the open floor in its middle.
const IN_THE_CRYPT := Vector2(112.0, -26.0)

var _spells: Node = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat", "Spells", "Hud", "Events", "Cover"]):
		return
	for argument: String in OS.get_cmdline_user_args():
		_args[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	_every = int(_args.get("every", "2"))
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_spells = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	for part: String in _args.get("part", "").split(",", false):
		_part = part
		_taken = 0
		if not await _enter(ResourceLoader.load(MORE[part]) as RoomBase):
			return
		match part:
			"side_dark", "side_light": await _side()
			"oil": await _oil()
			"pools": await _pools()
			"lobs": await _lobs()
			"can": await _can()
			"soup": await _look_at(Vector2(320.0, 220.0), 1.0)
			"roof": await _look_at(_wizard.global_position, 2.0)
			"ichor": await _ichor()
		_flow.call("stop_run")
		await settle(10)


func _staff(slot: int, cards: Array[StringName]) -> void:
	_spells.call("install_staff", _wizard.id, slot, _spells.call("compile_staff", cards, STAFF))


func _cast(slot: int, from: Vector2, way: Vector2) -> void:
	_spells.call("cast_staff", _wizard.id, slot, from, way, 100.0)


## A patch of `element` on the floor, as `_puddle` lays water.
func _patch(element: StringName, middle: Vector2) -> void:
	for at: Vector2 in [Vector2(0, 0), Vector2(16, 3), Vector2(-15, 6), Vector2(4, 12), Vector2(-4, -11)]:
		_touch(element, middle + at, 10.0)


## Two rows: water, live water, ice, steam; oil, burning oil, scorched, the healing pool of the Mend card. The wizard
## stands between the rows.
func _side() -> void:
	var stood: Vector2 = _wizard.global_position
	stood += Vector2(-44.0, -44.0) if _part == "side_light" else IN_THE_CRYPT
	var spot: Callable = func(n: int) -> Vector2:
		return stood + Vector2((float(n % 4) - 1.5) * APART.x, (float(n / 4) - 0.5) * APART.y)
	_staff(3, [&"mend", &"pool"])
	_wizard.set_place(stood)
	# The scorched one first: it burns down before the film begins.
	_patch(&"oil", spot.call(6))
	await settle(30)
	_touch(&"fire", spot.call(6), 40.0)
	await settle(440)
	_patch(&"water", spot.call(2))
	_patch(&"water", spot.call(3))
	await settle(30)
	_touch(&"frost", spot.call(2), 40.0)
	var step: Callable = func(at: int) -> void:
		_wizard.set_place(stood)
		if at == 0:
			_patch(&"water", spot.call(0))
			_patch(&"water", spot.call(1))
			_patch(&"oil", spot.call(4))
			_patch(&"oil", spot.call(5))
			_cast(3, spot.call(7) - Vector2(40.0, 0.0), Vector2.RIGHT)
		if at == 36:
			_touch(&"fire", spot.call(5), 40.0)
		if at >= 40 and at % 50 == 40:
			_touch(&"lightning", spot.call(1), 0.0)
		if at % 60 == 50:
			_touch(&"fire", spot.call(3), 40.0)
		if at > 60 and at % 60 == 25:
			_patch(&"water", spot.call(3))
	await _roll(240, step)


## One slick: poured, walked through, a flame carried past it, alight, burning and scorched.
func _oil() -> void:
	var stood: Vector2 = _wizard.global_position
	var middle: Vector2 = stood + Vector2(96.0, 0.0)
	_staff(3, [&"fire", &"bolt"])
	var step: Callable = func(at: int) -> void:
		if at == 10:
			for off: Vector2 in [Vector2(0, 0), Vector2(22, 4), Vector2(-20, 8), Vector2(6, 18), Vector2(-6, -16), Vector2(30, -12), Vector2(-32, -6)]:
				_touch(&"oil", middle + off, 15.0)
		_wizard.set_place(stood if at < 60 else stood + Vector2(minf(float(at - 60) * 1.0, 190.0), 0.0))
		# Bolts of fire over the floor beside it, none landing on it.
		if at >= 260 and at < 400 and at % 30 == 20:
			_cast(3, middle + Vector2(-70.0, -52.0), Vector2.RIGHT)
		if at == 430:
			_touch(&"fire", middle + Vector2(-36.0, -4.0), 6.0)
	await _roll(1160, step)


## The Pool card in each infusion, four at a time (a staff each: one built anew ends what it cast).
func _pools() -> void:
	var stood: Vector2 = _wizard.global_position + IN_THE_CRYPT
	var step: Callable = func(at: int) -> void:
		_wizard.set_place(stood)
		if at % 120 == 0:
			for n in 4:
				_staff(n, [INFUSIONS[at / 120 * 4 + n], &"pool"])
		if at % 120 == 4:
			for n in 4:
				_cast(n, stood + Vector2((float(n) - 1.5) * 80.0 - 40.0, -28.0 + float(at / 120) * 60.0), Vector2.RIGHT)
	await _roll(240, step)


## Lobs of water and oil, and a spray of each, against the floor.
func _lobs() -> void:
	var stood: Vector2 = _wizard.global_position + IN_THE_CRYPT
	var thrown: Array[Array] = [[&"water", &"lob"], [&"oil", &"lob"], [&"water", &"spray"], [&"oil", &"spray"]]
	for n in 4:
		var picked: Array[StringName] = []
		picked.assign(thrown[n])
		_staff(n, picked)
	var ways: Array[Vector2] = [Vector2(-1.0, -0.6), Vector2(1.0, -0.6), Vector2(-1.0, 0.3), Vector2(1.0, 0.3)]
	var step: Callable = func(at: int) -> void:
		_wizard.set_place(stood)
		if at % 40 == 10 and at < 160:
			_cast(at / 40, stood, ways[at / 40])
	await _roll(260, step)


## A Watering Can by the wizard, left to do as it does.
func _can() -> void:
	var stood: Vector2 = _wizard.global_position
	var foe: Actor = RoomContents.make_body(ResourceLoader.load("res://content/enemies/watering_can/watering_can.tres") as EnemyBase) as Actor
	_wizard.get_parent().add_child(foe)
	foe.health.max_health = 1.0e5
	foe.health.health = 1.0e5
	foe.set_place(stood + Vector2(110.0, -10.0))
	await _roll(480, func(_at: int) -> void: _wizard.set_place(stood))


## Foes falling, and what they leave.
func _ichor() -> void:
	var stood: Vector2 = _wizard.global_position
	for n in 4:
		var foe: Actor = RoomContents.make_body(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [["spitter", "crypt_mite", "splinter", "spitter"][n], ["spitter", "crypt_mite", "splinter", "spitter"][n]]) as EnemyBase) as Actor
		_wizard.get_parent().add_child(foe)
		foe.health.health = 1.0
		foe.set_place(stood + Vector2(60.0 + 26.0 * n, -30.0 + 22.0 * n))
	_staff(3, [&"bolt"])
	await _roll(160, func(at: int) -> void:
		_wizard.set_place(stood)
		if at % 12 == 0:
			_cast(3, stood, Vector2.from_angle(-0.5 + 0.13 * float((at / 12) % 7))))
