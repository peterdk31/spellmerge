extends "res://tests/screenshots/shot_black_hole_wind.gd"
## The Thunderbolt's own sky-call (the owner, 2026-12-20; content/cues/thunderbolt_wind.tres and
## cast_thunderbolt.tres): player 1 in the crypt's first arena calls a bolt down on their own spot,
## aiming right, the foes away; a cell every 2 frames from the press, through the wind-up (the tip's
## glow, a small arc crackling up off it, sparks crawling up the staff) and the cast (a flash up to
## the sky, sparks rising, the camera kicked down) to the strike (3x):
## - `thunderbolt_cast_bare`: a bare Thunderbolt;
## - `thunderbolt_cast_void`: Void infused (its sparks in the infusion's colours);
## - `thunderbolt_cast_fire`: Fire infused.

## {name: its cards} (a cell every EVERY frames from the press, CAST_CELLS of them).
## Fire last: what it leaves burning on the floor would show under the next.
const CAST_CASES: Dictionary = {"bare": [&"thunderbolt"], "void": [&"void", &"thunderbolt"], "fire": [&"fire", &"thunderbolt"]}
const CAST_CELLS: int = 14
const CAST_CELL: int = 80
## How far above the tip a cell's middle is (the flash and the sparks go up).
const CAST_UP: float = 12.0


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
	for name: String in CAST_CASES:
		await _cast_strip(name, CAST_CASES[name])


## Casts `cards` from the wizard as a seat's press does (the wind-up, then the seat's `spell_cast`)
## and pictures round its tip a cell every EVERY frames.
func _cast_strip(name: String, cards: Array) -> void:
	_shots.call("clear")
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
	await settle(30)
	var tip: Vector2 = _spells.call("aim_origin_of", _wizard.id)
	if not tip.is_finite():
		tip = _at + TIP
	_spells.call("cast_staff", _wizard.id, SLOT, tip, Vector2.RIGHT, MANA)
	_wizard.events.spell_cast.emit(0, &"thunderbolt", tip, Vector2.RIGHT)
	var strip: Image = Image.create(CAST_CELL * CAST_CELLS, CAST_CELL, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	while cell < CAST_CELLS:
		var frame: int = Engine.get_physics_frames() - start
		if frame < cell * EVERY:
			await physics_frame
			continue
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(tip + Vector2(0.0, -CAST_UP)) * scale_to_image)
		var half := Vector2i(CAST_CELL / 2, CAST_CELL / 2)
		var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
		strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(CAST_CELL * cell, 0))
		cell += 1
	strip.resize(strip.get_width() * 3, strip.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(strip, "thunderbolt_cast_%s" % name)
