extends "res://tests/support/screenshot.gd"
## The black hole's ending and its swallowing (docs/milestones/black-hole-carrier.md H6 and H8; the
## owner, 2026-12-03: "it should "swallow" props on it's way. And it needs a "crazier" ending"), in the
## crypt's first arena, player 1 casting it to the right:
## - `black_hole_ending`: its last suck, its freeze and its burst as a strip, a cell every few frames: it shrinks
##   to a point, holds it, then the white ring, the shake and the motes thrown (3x);
## - `black_hole_burst_wide`: its burst a few frames in, foes it sucked in thrown out (2x);
## - `black_hole_swallow`: a crate on its way falling in as a strip, every 3 frames (3x);
## - `black_hole_swallow_wide`: the crate halfway in, the hole drifting on (2x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const CRATE := preload("res://content/props/crate/crate.tres")
const EventsScript := preload("res://core/events/events.gd")
## Mana enough for any cast.
const MANA: float = 1000.0
const SLOT: int = 3
## Where the wizard stands from where it starts, and the hole's opening ahead of it (its staff's tip).
const FROM: Vector2 = Vector2(-90.0, -50.0)
const TIP: Vector2 = Vector2(14.0, -6.0)
## Where the foes stand from where the hole bursts, and where they wait, asleep, for the crate.
const FOES: Array[Vector2] = [Vector2(-10.0, -26.0), Vector2(22.0, 18.0), Vector2(-24.0, 20.0)]
const AWAY: Vector2 = Vector2(-220.0, -40.0)
## Frames from its opening (60 a second): its life (its card's 5 s), and the life left the ending
## strip starts at (its suck and freeze are its last 0.65 s).
const LIFE: int = 300
const ENDING_LEFT: float = 0.7
const ENDING_STEP: int = 3
const ENDING_CELLS: int = 26
## Cells kept past its burst.
const AFTER_CELLS: int = 6
## The crate from the hole's opening: on its way, about a second and a half of drift ahead.
const CRATE_AHEAD: Vector2 = Vector2(80.0, 4.0)
const SWALLOW_CELLS: int = 12
## The cells taken after the one it is swallowed in (the strip ends with that one and these), and
## the most cells waited for its swallowing.
const SWALLOW_AFTER: int = 4
const SWALLOW_MOST: int = 60
## A strip's cell, in picture pixels each way.
const CELL: int = 96

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Actors"]):
		return
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	_at = _wizard.global_position + FROM
	if not await wait_for(func() -> bool: return _foes().size() >= FOES.size(), 600):
		fail("the arena's foes did not come")
		return
	await _ending()
	await _swallow()


## Its suck, freeze and burst: the foes brought beside where it will burst, a strip from ENDING_FROM.
func _ending() -> void:
	await _cast(false)
	var start: int = Engine.get_physics_frames()
	var last: Vector2 = _hole_at(_at + TIP)
	while Engine.get_physics_frames() - start < LIFE * 2 and _life_left() > ENDING_LEFT:
		await physics_frame
		last = _hole_at(last)
	# Every ENDING_STEP frames (a picture's grab takes frames of its own too) until AFTER_CELLS past its burst.
	var cells: Array[Image] = []
	var after: int = -1
	while cells.size() < ENDING_CELLS and after < AFTER_CELLS:
		var image: Image = await grab()
		last = _hole_at(last)
		cells.append(_crop_cell(image, last))
		if after >= 0 or CarrierBlackHole.of(_spells as SpellRuntime).hole_count() == 0:
			after += 1
		for n in ENDING_STEP:
			await physics_frame
	var strip := Image.create(CELL * cells.size(), CELL, false, Image.FORMAT_RGBA8)
	for n in cells.size():
		strip.blit_rect(cells[n], Rect2i(Vector2i.ZERO, Vector2i(CELL, CELL)), Vector2i(CELL * n, 0))
	_save_strip(strip, "black_hole_ending")
	# Again with foes beside it: its suck takes them, its burst throws them.
	await _cast(false)
	start = Engine.get_physics_frames()
	last = _hole_at(_at + TIP)
	while Engine.get_physics_frames() - start < LIFE * 2 and _life_left() > ENDING_LEFT:
		await physics_frame
		last = _hole_at(last)
	_place_foes(true, last)
	while Engine.get_physics_frames() - start < LIFE * 2 and _life_left() > 0.0:
		await physics_frame
		last = _hole_at(last)
	for n in 5:
		await physics_frame
	await snap(last, "black_hole_burst_wide", Vector2i(110, 60), 2)


## A crate on its way falls in: a strip from just before it is swallowed, and a wide shot halfway.
func _swallow() -> void:
	await _cast(false)
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	var crate: Actor = PropBody.make(CRATE)
	crate.position = (_at + TIP + CRATE_AHEAD).round()
	_wizard.get_parent().add_child(crate)
	Actor.set_place_of(crate, (_at + TIP + CRATE_AHEAD).round())
	var swallowed: Array[bool] = [false]
	(_spells.get("events") as EventsScript).prop_swallowed.connect(func(_c: int, _p: Node, _w: Vector2, _h: float, _t: int, _s: int) -> void: swallowed[0] = true)
	var met: bool = await wait_for(func() -> bool: return holes.hole_count() > 0 and _hole_at(Vector2.ZERO).distance_to(crate.global_position + crate.body_offset) < 42.0, 240)
	if not met:
		fail("the hole never came near the crate")
		return
	var middle: Vector2 = crate.global_position + crate.body_offset + Vector2(-16.0, 0.0)
	# Cells every 3 frames until SWALLOW_AFTER past its swallowing (the hole's drift sets when that
	# is), the strip the last SWALLOW_CELLS of them.
	var cells: Array[Image] = []
	var after: int = -1
	while cells.size() < SWALLOW_MOST and (after < 0 or cells.size() < after + SWALLOW_AFTER):
		for n in 3:
			await physics_frame
		var image: Image = await grab()
		cells.append(_crop_cell(image, middle))
		if swallowed[0] and after < 0:
			after = cells.size()
		if after >= 0 and cells.size() == after + 1:
			save_crop(image, on_screen(middle), "black_hole_swallow_wide", Vector2i(110, 60), 2)
	var strip := Image.create(CELL * SWALLOW_CELLS, CELL, false, Image.FORMAT_RGBA8)
	var first: int = maxi(cells.size() - SWALLOW_CELLS, 0)
	for cell in range(first, cells.size()):
		strip.blit_rect(cells[cell], Rect2i(Vector2i.ZERO, Vector2i(CELL, CELL)), Vector2i(CELL * (cell - first), 0))
	_save_strip(strip, "black_hole_swallow")
	if not swallowed[0]:
		fail("the crate was not swallowed")


## Clears the shots and the holes, the wizard in place, the foes away asleep, and casts a plain hole
## to the right; returns once it has opened (every frame counted from its opening).
func _cast(_near: bool) -> void:
	_shots.call("clear")
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes != null:
		holes.clear()
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"black_hole"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, _at)
	_place_foes(false, Vector2.ZERO)
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return holes != null and holes.hole_count() > 0, 120):
		fail("the black hole did not open")


## The foes awake round `hole` (`near`), or asleep far behind the wizard.
func _place_foes(near: bool, hole: Vector2) -> void:
	var actors: Node = root.get_node("Actors")
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, not near)
		if near and n < FOES.size():
			Actor.set_place_of(foes[n], hole + FOES[n])
		else:
			Actor.set_place_of(foes[n], _at + AWAY + Vector2(0.0, 24.0 * n))


## The living foes of the wizard (bodies of another team, not props).
func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	var actors: Node = root.get_node("Actors")
	var ids := PackedInt32Array()
	ids.resize(256)
	var count: int = int(actors.call("open_ids", ids))
	var team: int = int(actors.call("team_of", _wizard.id))
	for n in count:
		var body := actors.call("node_of", ids[n]) as Actor
		if body != null and int(actors.call("team_of", ids[n])) != team and body.get("prop") == null:
			found.append(body)
	return found


## The first hole's life left (0 for none).
func _life_left() -> float:
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes == null or holes.hole_count() == 0:
		return 0.0
	return float(_shots.call("get_life_of", holes.hole_slot(0)))


## Where the first hole is now (its shot's place), else `fallback`.
func _hole_at(fallback: Vector2) -> Vector2:
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes == null or holes.hole_count() == 0:
		return fallback
	return _shots.call("get_position_of", holes.hole_slot(0))


## The CELL x CELL picture pixels round `at`.
func _crop_cell(image: Image, at: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at) * scale_to_image)
	var half := Vector2i(CELL / 2, CELL / 2)
	var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	return image.get_region(Rect2i(corner, half * 2))


func _save_strip(strip: Image, shot_name: String) -> void:
	strip.resize(strip.get_width() * 3, strip.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(strip, shot_name)
