extends "res://tests/support/screenshot.gd"
## The Bell's look (content/spells/carriers/bell/; the owner, 2026-12-24), in the crypt's first arena,
## each a strip of moments left to right:
## - `bell_lands`: it falls onto a foe, its shadow and its ring on the floor first, and stands over it;
## - `bell_struck`: struck three times by the wizard's shots: it rocks, rings and hurts the foes near;
## - `bell_guard`: over the wizard while an enemy's shots hit it, and its lifting off at the end;
## - `bell_unaimed`: played with the sticks: aimed, then the aim let go (the ring round the wizard), then
##   cast walking: it falls onto the wizard and goes along until it lands;
## - `bell_elements`: rung with Fire, Frost, Lightning and Void, and a Bigger one (each its own colour).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const BELL_STAFF: int = 3
const SHOT_STAFF: int = 2
## A cell of the strips, world pixels round the bell's spot, and how much more of it is above.
const CELL: Vector2 = Vector2(150.0, 150.0)
const CELL_UP: float = 14.0
const REACH: float = 44.0
## Steps after the bell's cast each strip is taken at.
const LANDS: Array[int] = [8, 18, 26, 32, 36, 38, 42, 60]
const STRUCK_AT: Array[int] = [60, 85, 110]
const STRUCK: Array[int] = [66, 70, 74, 79, 92, 97, 117, 122]
const GUARD: Array[int] = [30, 60, 76, 90, 112, 215, 224, 230]
const UNAIMED: Array[int] = [2, 50, 62, 76, 86, 94, 100, 130]
const ELEMENTS: Array[Array] = [[&"fire", &"bell"], [&"frost", &"bell"], [&"lightning", &"bell"], [&"void", &"bell"], [&"bigger", &"bell"]]
const SPOT_APART: float = 110.0
const OPEN: float = 56.0

var _spells: Node = null
var _shots: Node = null
var _actors: Node = null
var _wizard: Actor = null
var _foe: Actor = null
var _others: Array[Actor] = []
var _spots: Array[Vector2] = []
var _next: int = 0
## Where the bell falls.
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Actors"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	_actors = root.get_node("Actors")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	if not await wait_for(func() -> bool: return _foes().size() >= 2, 600):
		fail("the arena's foes did not come")
		return
	_spots = _open_spots(_wizard.global_position)
	if _spots.is_empty():
		fail("no open floor near the wizard")
		return
	for body: Actor in [_wizard] + _foes():
		var health: Health = body.get_node_or_null("Health") as Health
		if health != null:
			health.grow(100000.0)
	_others = _foes()
	for body in _others:
		_actors.call("set_asleep", body.id, true)
	_foe = _others[0]
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _unaimed(input)
	await _lands()
	await _struck()
	await _guard()
	await _elements()


## The next open spot; the wizard west of it, the first foe on it, the rest far off.
func _set_up() -> void:
	_at = _spots[_next % _spots.size()]
	_next += 1
	for n in _others.size():
		Actor.set_place_of(_others[n], _at + Vector2(-400.0, 40.0 * n))
	Actor.set_place_of(_wizard, _at - Vector2(REACH + 16.0, 0.0))
	await settle(150)


## Casts `cards` from `actor`'s staff `staff` at `from` along `aim`.
func _cast(actor: int, staff: int, cards: Array, from: Vector2, aim: Vector2) -> void:
	var ids: Array[StringName] = []
	ids.assign(cards)
	_spells.call("install_staff", actor, staff, _spells.call("compile_staff", ids, STAFF))
	_spells.call("set_aim", actor, from, aim)
	_spells.call("cast_staff", actor, staff, from, aim, MANA)


## Plays on from the bell's cast, `at_step` (steps to calls) as it goes, and takes a cell at each of
## `shown`, saved side by side as `name`.
func _strip(shown: Array[int], name: String, at_step: Dictionary = {}) -> void:
	var cells: Array[Image] = []
	var start: int = Engine.get_physics_frames()
	var done: Dictionary = {}
	while cells.size() < shown.size():
		var step: int = Engine.get_physics_frames() - start
		for when: int in at_step:
			if step >= when and not done.has(when):
				done[when] = true
				(at_step[when] as Callable).call()
		if step >= shown[cells.size()]:
			cells.append(_cell(await grab()))
		else:
			await physics_frame
	_save_strip(cells, name)


func _unaimed(input: Node) -> void:
	await _set_up()
	_wizard.caster.set_staff(0, [&"bell"] as Array[StringName])
	await settle(5)
	var plays: Dictionary = {
		4: func() -> void: input.call("send_virtual_aim", 0, Vector2.ZERO),
		60: func() -> void: input.call("send_virtual", 0, &"move_right", 0.6),
		63: func() -> void: input.call("send_virtual", 0, &"staff_1", 1.0),
		66: func() -> void: input.call("send_virtual", 0, &"staff_1", 0.0),
		104: func() -> void: input.call("send_virtual", 0, &"move_right", 0.0),
	}
	await _strip(UNAIMED, "bell_unaimed", plays)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)


func _lands() -> void:
	await _set_up()
	Actor.set_place_of(_foe, _at + Vector2(0.0, 4.0))
	_cast(_wizard.id, BELL_STAFF, [&"bell"], _at - Vector2(REACH, 0.0), Vector2.RIGHT)
	await _strip(LANDS, "bell_lands")


func _struck() -> void:
	await _set_up()
	Actor.set_place_of(_foe, _at + Vector2(0.0, 4.0))
	if _others.size() > 1:
		Actor.set_place_of(_others[1], _at + Vector2(44.0, 30.0))
	_cast(_wizard.id, BELL_STAFF, [&"bell"], _at - Vector2(REACH, 0.0), Vector2.RIGHT)
	var strikes: Dictionary = {}
	for when in STRUCK_AT:
		strikes[when] = func() -> void: _cast(_wizard.id, SHOT_STAFF, [&"bolt"], _at - Vector2(REACH, 6.0), Vector2.RIGHT)
	await _strip(STRUCK, "bell_struck", strikes)


func _guard() -> void:
	await _set_up()
	var foe: Vector2 = _at + Vector2(68.0, -26.0)
	Actor.set_place_of(_foe, foe)
	_cast(_wizard.id, BELL_STAFF, [&"bell"], _at - Vector2(REACH, 0.0), Vector2.RIGHT)
	# It falls ahead of the wizard, who steps in under it.
	var strikes: Dictionary = {}
	for step in 14:
		var share: float = float(step + 1) / 14.0
		strikes[10 + step] = func() -> void: Actor.set_place_of(_wizard, (_at - Vector2(REACH + 16.0, 0.0)).lerp(_at + Vector2(0.0, 4.0), share))
	for when: int in [58, 72, 86, 106]:
		strikes[when] = func() -> void: _cast(_foe.id, SHOT_STAFF, [&"bolt"], foe, foe.direction_to(_at))
	await _strip(GUARD, "bell_guard", strikes)


func _elements() -> void:
	var cells: Array[Image] = []
	for cards: Array in ELEMENTS:
		await _set_up()
		_cast(_wizard.id, BELL_STAFF, cards, _at - Vector2(REACH, 0.0), Vector2.RIGHT)
		await settle(60)
		_shots.call("sweep", _wizard.id, _at - Vector2(REACH, 0.0), Vector2.RIGHT, 1, -0.4, 0.4, 60.0)
		for frame in 8:
			await physics_frame
		cells.append(_cell(await grab()))
	_save_strip(cells, "bell_elements")


## The cell round the bell's spot of `image`.
func _cell(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var to_image: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var scale: float = on_screen(_at + Vector2(1.0, 0.0)).x - on_screen(_at).x
	var size := Vector2i(CELL * scale * to_image)
	var middle := Vector2i(on_screen(_at - Vector2(0.0, CELL_UP)) * to_image)
	return image.get_region(Rect2i((middle - size / 2).clamp(Vector2i.ZERO, image.get_size() - size), size))


## `cells` in rows of four, saved as `name`.
func _save_strip(cells: Array[Image], name: String) -> void:
	var size: Vector2i = cells[0].get_size()
	var across: int = 4 if cells.size() % 4 == 0 else cells.size()
	var sheet := Image.create(size.x * across, size.y * ceili(float(cells.size()) / float(across)), false, Image.FORMAT_RGBA8)
	for n in cells.size():
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (n % across), size.y * (n / across)))
	save(sheet, name)


## Places near `near` with open floor round each, SPOT_APART from one another, nearest first.
func _open_spots(near: Vector2) -> Array[Vector2]:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var tried: Array[Vector2] = []
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			tried.append(near + Vector2(gx, gy) * 8.0)
	tried.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(near) < b.distance_to(near))
	var found: Array[Vector2] = []
	for at in tried:
		if found.all(func(other: Vector2) -> bool: return other.distance_to(at) >= SPOT_APART) and _clear(grid, at):
			found.append(at)
			if found.size() >= 8:
				break
	return found


## True when the floor within OPEN of `at` is clear (8 px apart).
func _clear(grid: RoomGrid, at: Vector2) -> bool:
	for gy in range(-roundi(OPEN / 8.0), roundi(OPEN / 8.0) + 1):
		for gx in range(-roundi(OPEN / 8.0), roundi(OPEN / 8.0) + 1):
			if grid.circle_blocked(at + Vector2(gx, gy) * 8.0, 0.0, true):
				return false
	return true


func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	var ids := PackedInt32Array()
	ids.resize(256)
	var team: int = int(_actors.call("team_of", _wizard.id))
	for n in int(_actors.call("open_ids", ids)):
		var body := _actors.call("node_of", ids[n]) as Actor
		if body != null and int(_actors.call("team_of", ids[n])) != team and body.get("prop") == null:
			found.append(body)
	return found
