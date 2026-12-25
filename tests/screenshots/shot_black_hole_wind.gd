extends "res://tests/screenshots/shot_black_hole_arms.gd"
## A Black Hole's wind-up on the staff tip (gameplay/feel/wind_spirals.gd; the owner, 2026-12-04: "The
## wind_up of a black hole should be spiraling(?) motes being sucked into the wand tip"), player 1 in
## the crypt's first arena casting to the right, the foes away; a cell every 2 frames from the press,
## through its wind-up, to the hole's birth (3x):
## - `black_hole_wind_strip`: a Black Hole alone (its 0.35 s wind-up);
## - `black_hole_wind_multicast`: a Triple of a Black Hole, a Hammer and a Bolt (their wind-ups added
##   up, each card's look in turn: the hole's spiral for its 0.35 s, then the slam's quiet 0.25 s);
## - `black_hole_wind_turns`: a Triple of two Black Holes and a Bolt (the two holes' shares as one
##   spiral handed over, no pop; the bolt winds up none).

## {name: [its cards, its cells]} (a cell every EVERY frames from the press).
const CASES: Dictionary = {"strip": [[&"black_hole"], 24], "multicast": [[&"triple", &"black_hole", &"hammer", &"bolt"], 24], "turns": [[&"triple", &"black_hole", &"black_hole", &"bolt"], 28]}
const EVERY: int = 2
const WIND_CELL: int = 64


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
	for name: String in CASES:
		await _wind_strip(name, CASES[name][0], CASES[name][1])


## Casts `cards` from the wizard and pictures its tip a cell every EVERY frames, `cells` of them.
func _wind_strip(name: String, cards: Array, cells: int) -> void:
	_shots.call("clear")
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes != null:
		holes.clear()
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var ids: Array[StringName] = []
	ids.assign(cards)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", ids, STAFF))
	await settle(40)
	Actor.set_place_of(_wizard, _at)
	_foes_away()
	await settle(10)
	var tip: Vector2 = _spells.call("aim_origin_of", _wizard.id)
	if not tip.is_finite():
		tip = _at + TIP
	_spells.call("cast_staff", _wizard.id, SLOT, tip, Vector2.RIGHT, MANA)
	var strip: Image = Image.create(WIND_CELL * cells, WIND_CELL, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	while cell < cells:
		var frame: int = Engine.get_physics_frames() - start
		if frame < cell * EVERY:
			await physics_frame
			continue
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var now: Vector2 = _spells.call("aim_origin_of", _wizard.id)
		if now.is_finite():
			tip = now
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(tip) * scale_to_image)
		var half := Vector2i(WIND_CELL / 2, WIND_CELL / 2)
		var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
		strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(WIND_CELL * cell, 0))
		cell += 1
	strip.resize(strip.get_width() * 3, strip.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(strip, "black_hole_wind_%s" % name)


## The foes away and asleep, out of the pictures (as `_cast` does).
func _foes_away() -> void:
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
