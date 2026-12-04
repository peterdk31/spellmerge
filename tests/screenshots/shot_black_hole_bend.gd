extends "res://tests/support/screenshot.gd"
## The black hole's bend (docs/milestones/black-hole-carrier.md H4, as changed 2026-12-04; the owner:
## "A black hole should curve shot waaay more. All of them (including other black holes)"), in the
## crypt's first arena, the foes away, player 1 casting:
## - `black_hole_bend`: a hole grown a while, a stream of bolts cast past it, as a strip every 6 frames: they
##   curve round into its core, and it grows with each (2x);
## - `black_hole_pass`: two holes cast toward each other a little off line, as a strip every 22
##   frames: they bend round each other and pass or orbit, neither swallowing the other (1x);
## - `black_hole_merge`: two holes, one cast a while after the other, as a strip every 3 frames: the smaller
##   (put just inside the bigger's core) spirals in, shrinking, and the bigger swells (H10; 3x);
## - `black_hole_grow`: a hole through its life, bolts cast into it all along, as a strip every 30
##   frames: born at 15%, growing steadily and with every bolt it eats, past its full size (H1; 1x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
## Mana enough for any cast.
const MANA: float = 1000.0
const HOLE_SLOT: int = 3
const BOLT_SLOT: int = 2
const OTHER_SLOT: int = 1
## Where the wizard stands from where it starts, and the foes, asleep, far behind it.
const FROM: Vector2 = Vector2(-60.0, -50.0)
const AWAY: Vector2 = Vector2(-220.0, -40.0)
## How far ahead of the wizard a cast opens (its staff's tip).
const TIP: Vector2 = Vector2(14.0, -6.0)
## Frames from the hole's opening until it has grown well (it grows over its whole life of 300).
const FULL: int = 200
## Where the bolts are cast from, from the hole, and every how many frames.
const BOLTS_FROM: Vector2 = Vector2(-80.0, -30.0)
const BOLT_EVERY: int = 4
## The bend strip: cells, every how many frames, each cell's half size in picture pixels.
const BEND_CELLS: int = 8
const BEND_STEP: int = 6
const BEND_HALF: Vector2i = Vector2i(70, 50)
## The two holes: how far apart they open, each side of the middle, and off line.
const APART: Vector2 = Vector2(90.0, 12.0)
const PASS_CELLS: int = 12
const PASS_STEP: int = 22
const PASS_HALF: Vector2i = Vector2i(100, 60)
## The merge strip.
const MERGE_CELLS: int = 10
const MERGE_STEP: int = 3
const MERGE_HALF: Vector2i = Vector2i(28, 28)
## Frames between the two holes of the merge.
const MERGE_GAP: int = 70
## The growth strip: a bolt every GROW_BOLT_EVERY frames.
const GROW_CELLS: int = 10
const GROW_STEP: int = 30
const GROW_HALF: Vector2i = Vector2i(60, 60)
const GROW_BOLT_EVERY: int = 15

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
	await settle(60)
	_send_foes_away()
	await _bend()
	await _pass()
	await _merge()
	await _grow()


## A full hole, then bolts cast past it, above its middle, every BOLT_EVERY frames.
func _bend() -> void:
	_reset()
	_install(HOLE_SLOT, [&"black_hole"])
	_install(BOLT_SLOT, [&"bolt"])
	await settle(10)
	Actor.set_place_of(_wizard, _at)
	_spells.call("cast_staff", _wizard.id, HOLE_SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return _holes() != null and _holes().hole_count() > 0, 120):
		fail("the black hole did not open")
		return
	for frame in FULL:
		await physics_frame
	var hole: Vector2 = _shots.call("get_position_of", _holes().hole_slot(0))
	Actor.set_place_of(_wizard, hole + BOLTS_FROM)
	var cells: Array[Image] = []
	for frame in BEND_CELLS * BEND_STEP:
		if frame % BOLT_EVERY == 0:
			_cool()
			var aim: Vector2 = Vector2(1.0, 0.12 * float((frame / BOLT_EVERY) % 3)).normalized()
			_input.call("send_virtual_aim", 0, aim)
			_spells.call("cast_staff", _wizard.id, BOLT_SLOT, hole + BOLTS_FROM, aim, MANA)
		if frame % BEND_STEP == BEND_STEP - 1:
			cells.append(crop_round(await grab(), on_screen(hole), BEND_HALF))
		else:
			await physics_frame
	_save_strip(cells, "black_hole_bend", 2)


## Two holes cast toward each other, a little off line.
func _pass() -> void:
	_reset()
	_install(HOLE_SLOT, [&"black_hole"])
	_install(OTHER_SLOT, [&"black_hole"])
	await settle(10)
	var middle: Vector2 = _at + Vector2(120.0, 0.0)
	Actor.set_place_of(_wizard, middle - APART - TIP)
	_spells.call("cast_staff", _wizard.id, HOLE_SLOT, middle - APART, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return _holes() != null and _holes().hole_count() > 0, 120):
		fail("the first hole did not open")
		return
	Actor.set_place_of(_wizard, middle + APART + Vector2(TIP.x, -TIP.y))
	_input.call("send_virtual_aim", 0, Vector2.LEFT)
	await physics_frame
	_cool()
	_spells.call("cast_staff", _wizard.id, OTHER_SLOT, middle + APART, Vector2.LEFT, MANA)
	if not await wait_for(func() -> bool: return _holes().hole_count() > 1, 120):
		fail("the second hole did not open")
		return
	Actor.set_place_of(_wizard, _at + AWAY)
	var cells: Array[Image] = []
	for frame in PASS_CELLS * PASS_STEP:
		if frame % PASS_STEP == PASS_STEP - 1:
			cells.append(crop_round(await grab(), on_screen(middle), PASS_HALF))
		else:
			await physics_frame
	_save_strip(cells, "black_hole_pass", 1)


## A hole grown a while, then another cast right into it: the smaller spirals in.
func _merge() -> void:
	_reset()
	_install(HOLE_SLOT, [&"black_hole"])
	_install(OTHER_SLOT, [&"black_hole"])
	await settle(10)
	Actor.set_place_of(_wizard, _at)
	_spells.call("cast_staff", _wizard.id, HOLE_SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return _holes() != null and _holes().hole_count() > 0, 120):
		fail("the first hole did not open")
		return
	# A second hole a while later, down and away, so both have grown before they meet.
	for frame in MERGE_GAP:
		await physics_frame
	Actor.set_place_of(_wizard, _at + Vector2(0.0, 80.0))
	_input.call("send_virtual_aim", 0, Vector2.DOWN)
	await physics_frame
	_cool()
	_spells.call("cast_staff", _wizard.id, OTHER_SLOT, _at + Vector2(0.0, 80.0) + TIP, Vector2.DOWN, MANA)
	if not await wait_for(func() -> bool: return _holes().hole_count() > 1, 120):
		fail("the second hole did not open")
		return
	for frame in FULL - MERGE_GAP:
		await physics_frame
	var hole: Vector2 = _shots.call("get_position_of", _holes().hole_slot(0))
	Actor.set_place_of(_wizard, hole + Vector2(-70.0, 30.0))
	# Staged: the smaller put just inside the bigger's core, as if it had drifted there.
	var core: float = _shots.call("get_radius_of", _holes().hole_slot(0))
	_shots.call("pass_shot", _holes().hole_slot(1), hole + Vector2(core * 0.8, core * 0.4), Vector2.ZERO)
	var cells: Array[Image] = []
	for frame in MERGE_CELLS * MERGE_STEP:
		if frame % MERGE_STEP == 0:
			cells.append(crop_round(await grab(), on_screen(hole), MERGE_HALF))
		else:
			await physics_frame
	_save_strip(cells, "black_hole_merge", 3)


## A hole through its life, a bolt cast into it every GROW_BOLT_EVERY frames from below and behind.
func _grow() -> void:
	_reset()
	_install(HOLE_SLOT, [&"black_hole"])
	_install(BOLT_SLOT, [&"bolt"])
	await settle(10)
	Actor.set_place_of(_wizard, _at)
	_spells.call("cast_staff", _wizard.id, HOLE_SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return _holes() != null and _holes().hole_count() > 0, 120):
		fail("the black hole did not open")
		return
	var shooter: Vector2 = _at + Vector2(-40.0, 70.0)
	Actor.set_place_of(_wizard, shooter)
	var cells: Array[Image] = []
	var last: Vector2 = _at + TIP
	for frame in GROW_CELLS * GROW_STEP:
		if _holes().hole_count() > 0:
			last = _shots.call("get_position_of", _holes().hole_slot(0))
		if frame % GROW_BOLT_EVERY == 0 and frame > 30:
			_cool()
			_spells.call("cast_staff", _wizard.id, BOLT_SLOT, shooter, (last - shooter).normalized(), MANA)
		if frame % GROW_STEP == GROW_STEP - 1:
			cells.append(crop_round(await grab(), on_screen(last), GROW_HALF))
		else:
			await physics_frame
	_save_strip(cells, "black_hole_grow", 1)


func _holes() -> CarrierBlackHole:
	return CarrierBlackHole.of(_spells as SpellRuntime)


func _install(slot: int, cards: Array[StringName]) -> void:
	_spells.call("install_staff", _wizard.id, slot, _spells.call("compile_staff", cards, STAFF))


func _cool() -> void:
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)


## No shots nor holes, every cooldown done, aimed right.
func _reset() -> void:
	_shots.call("clear")
	if _holes() != null:
		_holes().clear()
	_cool()
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)


func _send_foes_away() -> void:
	var actors: Node = root.get_node("Actors")
	var ids := PackedInt32Array()
	ids.resize(256)
	var count: int = int(actors.call("open_ids", ids))
	var team: int = int(actors.call("team_of", _wizard.id))
	for n in count:
		var body := actors.call("node_of", ids[n]) as Actor
		if body != null and int(actors.call("team_of", ids[n])) != team and body.get("prop") == null:
			actors.call("set_asleep", ids[n], true)
			Actor.set_place_of(body, _at + AWAY + Vector2(0.0, 24.0 * n))


## Lays `cells` side by side, `zoom` times bigger, and saves them as `shot_name`.
func _save_strip(cells: Array[Image], shot_name: String, zoom: int) -> void:
	if cells.is_empty():
		fail("no cells for " + shot_name)
		return
	var size: Vector2i = cells[0].get_size()
	var strip := Image.create(size.x * cells.size(), size.y, false, Image.FORMAT_RGBA8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGBA8)
		strip.blit_rect(cells[n], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * n, 0))
	if zoom != 1:
		strip.resize(strip.get_width() * zoom, strip.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	save(strip, shot_name)
