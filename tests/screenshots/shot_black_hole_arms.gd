extends "res://tests/support/screenshot.gd"
## The black hole's arms as thrown motes (gameplay/feel/hole_arms.gd; the owner, 2026-12-04: "they
## should just be emitted from a rotating black hole, at 3-4 spots around it"), in the crypt's first
## arena, the foes away, player 1 casting it to the right; each hole pictured still (its drift stopped,
## as one held at a wall) and drifting on as cast:
## - `black_hole_arms_<still|drifting>_born`: at its birth, a point already sucking motes in (4x);
## - `black_hole_arms_<still|drifting>_growing`: mid-growth (4x);
## - `black_hole_arms_<still|drifting>_full`: at its full size (4x);
## - `black_hole_arms_<still|drifting>_opening`: its birth and opening, a cell every 2 frames (3x);
## - `black_hole_arms_<still|drifting>_strip`: open, a cell every 3 frames, so the arms are seen moving
##   (3x);
## - `black_hole_arms_<still|drifting>_collapse`: its implosion, its point and its burst, a cell every 2
##   frames (3x; the owner, 2026-12-04: smooth, never in steps).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
const FROM: Vector2 = Vector2(-60.0, -50.0)
const AWAY: Vector2 = Vector2(-220.0, -40.0)
const TIP: Vector2 = Vector2(14.0, -6.0)
## Frames from its opening (60 a second): its birth is 24, its growth 72 more.
const BORN_SHOT: int = 12
const GROWING_SHOT: int = 56
const FULL_SHOT: int = 112
## The strips: {name: [its first frame, frames a cell, cells]} (its life is 300 frames).
const STRIPS: Dictionary = {"opening": [16, 2, 14], "strip": [120, 3, 10], "collapse": [250, 2, 30]}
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
	await settle(60)
	for still: bool in [true, false]:
		await _pictures(still)


## One hole cast, still or drifting, pictured at its stages and as a strip.
func _pictures(still: bool) -> void:
	var label: String = "still" if still else "drifting"
	await _cast()
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if still:
		var ways: PackedVector2Array = holes.get(&"_bh_way")
		ways.fill(Vector2.ZERO)
		holes.set(&"_bh_way", ways)
	var strips: Dictionary = {}
	var last_frame: int = 0
	for name: String in STRIPS:
		var row: Array = STRIPS[name]
		strips[name] = Image.create(CELL * int(row[2]), CELL, false, Image.FORMAT_RGBA8)
		last_frame = maxi(last_frame, int(row[0]) + int(row[1]) * (int(row[2]) - 1))
	var shots: Dictionary = {BORN_SHOT: "born", GROWING_SHOT: "growing", FULL_SHOT: "full"}
	var start: int = Engine.get_physics_frames()
	var hole: Vector2 = _hole_at(_at + TIP)
	while Engine.get_physics_frames() - start <= last_frame:
		var frame: int = Engine.get_physics_frames() - start
		var stage: String = shots.get(frame, "")
		var cells: Array[String] = []
		for name: String in STRIPS:
			var row: Array = STRIPS[name]
			var into: int = frame - int(row[0])
			if into >= 0 and into % int(row[1]) == 0 and into / int(row[1]) < int(row[2]):
				cells.append(name)
		if stage.is_empty() and cells.is_empty():
			await physics_frame
			continue
		var image: Image = await grab()
		hole = _hole_at(hole)
		if not stage.is_empty():
			save_crop(image, on_screen(hole), "black_hole_arms_%s_%s" % [label, stage], Vector2i(48, 34), 4)
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(hole) * scale_to_image)
		var half := Vector2i(CELL / 2, CELL / 2)
		var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
		for name: String in cells:
			var row: Array = STRIPS[name]
			var strip: Image = strips[name]
			strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(CELL * ((frame - int(row[0])) / int(row[1])), 0))
	for name: String in STRIPS:
		var strip: Image = strips[name]
		strip.resize(strip.get_width() * 3, strip.get_height() * 3, Image.INTERPOLATE_NEAREST)
		save(strip, "black_hole_arms_%s_%s" % [label, name])


## Clears the shots, the foes away asleep, and casts a plain hole to the right from the wizard's place.
func _cast() -> void:
	_shots.call("clear")
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes != null:
		holes.clear()
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"black_hole"] as Array[StringName], STAFF))
	await settle(40)
	Actor.set_place_of(_wizard, _at)
	var actors: Node = root.get_node("Actors")
	var ids := PackedInt32Array()
	ids.resize(256)
	var count: int = int(actors.call("open_ids", ids))
	var team: int = int(actors.call("team_of", _wizard.id))
	var n: int = 0
	for k in count:
		var body := actors.call("node_of", ids[k]) as Actor
		if body != null and int(actors.call("team_of", ids[k])) != team and body.get("prop") == null:
			actors.call("set_asleep", ids[k], true)
			Actor.set_place_of(body, _at + AWAY + Vector2(0.0, 24.0 * n))
			n += 1
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	holes = CarrierBlackHole.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return holes != null and holes.hole_count() > 0, 120):
		fail("the black hole did not open")
		return
	# The wizard steps back out of the pictures (the hole stays where it opened).
	Actor.set_place_of(_wizard, _at + Vector2(-90.0, 50.0))


## Where the first hole is now, else `fallback` (where it was).
func _hole_at(fallback: Vector2) -> Vector2:
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes == null or holes.hole_count() == 0:
		return fallback
	return _shots.call("get_position_of", holes.hole_slot(0))
