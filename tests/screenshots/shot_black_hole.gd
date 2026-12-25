extends "res://tests/support/screenshot.gd"
## The black hole's look (docs/milestones/black-hole-carrier.md, "How it looks and sounds", BH4; the
## owner, 2026-12-03: "Black Hole, drawn as magic"; "So it starts as a rotating point sucking in motes in
## a spiral and then it grows and flies forward"), in the crypt's first arena, player 1 casting it to
## the right at three foes:
## - `black_hole_birth`: the rotating point at its origin, motes spiralling into it (4x);
## - `black_hole_opening`: its birth and opening as a strip, every 4 frames (3x);
## - `black_hole_growing`: mid-growth, drifting, the floor drawn in round it, the foes pulled (2x);
## - `black_hole_full`: at its full size close up, the lens round it (4x);
## - `black_hole_collapse`: its implosion to a point and its freeze as a strip, every 3 frames, the last the hole gone (3x;
##   its burst is shot_black_hole_ending.gd's);
## - `black_hole_void`: a void and fire hole at its full size (4x), its infusions' shades;
## - `black_hole_low`: with the Effects row low, its painted art alone, fewer motes and no lens (4x);
## - `black_hole_growth`: its growth as a strip, every 8 frames from its birth to its full size: by every
##   pixel, drawn at its exact size (3x);
## - `black_hole_let_go`: a hole ended early (its shot ended in its life, as a held one let go) still
##   shrinks, as a strip every 2 frames (3x);
## - `black_hole_beam`: a beam cast into a full hole ends at its core's edge (BH3, H5), the foe beyond
##   it untouched (3x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
## Mana enough for any cast.
const MANA: float = 1000.0
const SLOT: int = 3
## The staff slot the beam into a hole is cast from (`black_hole_beam`).
const BEAM_SLOT: int = 2
## Where the wizard stands from where it starts, the foes from the wizard (pulled in toward its path).
const FROM: Vector2 = Vector2(-60.0, -50.0)
const FOES: Array[Vector2] = [Vector2(70.0, -40.0), Vector2(100.0, 34.0), Vector2(50.0, 44.0)]
## Where the foes wait, asleep, for the close-ups: far behind the wizard.
const AWAY: Vector2 = Vector2(-220.0, -40.0)
## How far ahead of the wizard the hole opens (its staff's tip) and drifts at 40 px a second.
const TIP: Vector2 = Vector2(14.0, -6.0)
## Frames from its opening (60 a second): its birth is 24, its growth 72 more, its life 300, its end 39.
const BIRTH_SHOT: int = 20
const GROWING_SHOT: int = 60
const FULL_SHOT: int = 112
const COLLAPSE_FROM: int = 262
const LIFE: int = 300
## The frames of the opening strip: its birth, then every frame of its opening (5 frames each, at 12 a
## second), then open.
const OPEN_FRAMES: Array[int] = [0, 8, 16, 24, 29, 34, 39, 46]
## The collapse strip's cells (every END_STEP frames, its last one the hole gone), and from when they are kept.
const END_CELLS: int = 14
const END_STEP: int = 3
## A strip's cell, in picture pixels each way.
const CELL: int = 84

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _feel: Node = null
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
	_feel = root.get_node("Feel")
	_feel.set("drive_engine", false)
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
	# The plain hole, through its life, the foes beside its path.
	await _ready_cast([&"black_hole"], true)
	var origin: Vector2 = _hole_at(_at + TIP)
	var strip_open := Image.create(CELL * 8, CELL, false, Image.FORMAT_RGBA8)
	var strip_end := Image.create(CELL * END_CELLS, CELL, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	# The last END_CELLS pictures, every END_STEP frames, up to the first with the hole gone: its collapse.
	var ends: Array[Image] = []
	var last_hole: Vector2 = origin
	var taken: Dictionary = {}
	while Engine.get_physics_frames() - start < LIFE + 120:
		var frame: int = Engine.get_physics_frames() - start
		var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
		var gone: bool = holes == null or holes.hole_count() == 0
		var wanted: Array[String] = []
		if frame >= COLLAPSE_FROM and not taken.has("away"):
			# The foes it pulled in sent away, asleep: its collapse is seen whole.
			taken["away"] = true
			_place(false)
		if frame >= BIRTH_SHOT and not taken.has("birth"):
			wanted.append("birth")
		if frame >= GROWING_SHOT and not taken.has("growing"):
			wanted.append("growing")
		for n in OPEN_FRAMES.size():
			if frame >= OPEN_FRAMES[n] and not taken.has("open%d" % n):
				wanted.append("open%d" % n)
		if frame >= COLLAPSE_FROM and frame % END_STEP == 0:
			wanted.append("end")
		if wanted.is_empty():
			await physics_frame
			continue
		var image: Image = await grab()
		var hole: Vector2 = _hole_at(last_hole)
		for what: String in wanted:
			taken[what] = true
			if what == "birth":
				save_crop(image, on_screen(origin), "black_hole_birth", Vector2i(40, 30), 4)
			elif what == "growing":
				save_crop(image, on_screen(hole + Vector2(40.0, 0.0)), "black_hole_growing", Vector2i(150, 80), 2)
			elif what.begins_with("open"):
				_blit(strip_open, image, hole, int(what.trim_prefix("open")))
			else:
				ends.append(_cell(image, hole))
				if ends.size() > END_CELLS:
					ends.pop_front()
		if not gone:
			last_hole = hole
		elif frame >= COLLAPSE_FROM:
			break
	for n in ends.size():
		strip_end.blit_rect(ends[n], Rect2i(Vector2i.ZERO, Vector2i(CELL, CELL)), Vector2i(CELL * n, 0))
	_save_strip(strip_open, "black_hole_opening")
	_save_strip(strip_end, "black_hole_collapse")
	# Close up, the foes away: the plain hole at its full size, and a void and fire one.
	await _ready_cast([&"black_hole"], false)
	for frame in FULL_SHOT:
		await physics_frame
	var looks: Object = _feel.call("spectacle").get("hole_looks")
	print("BLACK HOLE: %d warp circles, %d motes" % [int(looks.get("warps_drawn")), int(looks.get("motes_placed"))])
	await snap(_hole_at(origin), "black_hole_full", Vector2i(48, 34), 4)
	await _ready_cast([&"void", &"fire", &"black_hole"], false)
	for frame in FULL_SHOT:
		await physics_frame
	await snap(_hole_at(origin), "black_hole_void", Vector2i(48, 34), 4)
	# The Effects row low: the painted art alone.
	_feel.call("set_effects_mode", EffectsSetting.LOW)
	await _ready_cast([&"black_hole"], false)
	for frame in FULL_SHOT:
		await physics_frame
	await snap(_hole_at(origin), "black_hole_low", Vector2i(48, 34), 4)
	_feel.call("set_effects_mode", EffectsSetting.HIGH)
	await _strip([24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 104], "black_hole_growth", -1)
	var after: Array[int] = []
	for n in 12:
		after.append(78 + 2 * n)
	await _strip(after, "black_hole_let_go", 80)
	await _beam_into_hole()


## A full hole, a foe asleep beyond it, and a beam from another slot of the staff cast through it: the
## beam ends at the core (H5).
func _beam_into_hole() -> void:
	await _ready_cast([&"black_hole"], false)
	for frame in FULL_SHOT:
		await physics_frame
	var hole: Vector2 = _hole_at(_at + TIP)
	var foes: Array[Actor] = _foes()
	if not foes.is_empty():
		Actor.set_place_of(foes[0], hole + Vector2(90.0, 0.0))
	_spells.call("install_staff", _wizard.id, BEAM_SLOT, _spells.call("compile_staff", [&"beam"] as Array[StringName], STAFF))
	_spells.call("cast_staff", _wizard.id, BEAM_SLOT, _at + TIP, Vector2.RIGHT, MANA)
	for frame in 6:
		await physics_frame
	await snap(_hole_at(hole) + Vector2(10.0, 0.0), "black_hole_beam", Vector2i(150, 50), 3)


## A plain hole cast with the foes away, pictured at each of `frames` (from its opening) as a strip
## `shot_name`; its shot ended at frame `end_at` (none for -1).
func _strip(frames: Array[int], shot_name: String, end_at: int) -> void:
	await _ready_cast([&"black_hole"], false)
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	var slot: int = holes.hole_slot(0)
	var last: Vector2 = _hole_at(_at + TIP)
	var strip := Image.create(CELL * frames.size(), CELL, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	while cell < frames.size() and Engine.get_physics_frames() - start <= frames.back() + 4:
		var frame: int = Engine.get_physics_frames() - start
		if frame >= end_at and end_at >= 0 and holes.hole_count() > 0:
			_shots.call("end_life", slot)
		if frame < frames[cell]:
			await physics_frame
			continue
		var image: Image = await grab()
		last = _hole_at(last)
		_blit(strip, image, last, cell)
		cell += 1
	_save_strip(strip, shot_name)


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


## Clears the shots, puts the wizard in place and the foes beside its path (`near`) or far behind it,
## asleep, gives the wizard a staff of `cards` and casts it to the right.
func _ready_cast(cards: Array[StringName], near: bool) -> void:
	_shots.call("clear")
	var hole_carrier: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if hole_carrier != null:
		hole_carrier.clear()
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", cards, STAFF))
	await settle(20)
	_place(near)
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	# Its wind-up first: every frame counted below is from the hole's opening.
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return holes != null and holes.hole_count() > 0, 120):
		fail("the black hole did not open")


func _place(near: bool) -> void:
	Actor.set_place_of(_wizard, _at)
	var actors: Node = root.get_node("Actors")
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, not near)
		if near and n < FOES.size():
			Actor.set_place_of(foes[n], _at + FOES[n])
		elif not near:
			Actor.set_place_of(foes[n], _at + AWAY + Vector2(0.0, 24.0 * n))


## Where the first hole is now (its shot's place), else `fallback`.
func _hole_at(fallback: Vector2) -> Vector2:
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	if holes == null or holes.hole_count() == 0:
		return fallback
	return _shots.call("get_position_of", holes.hole_slot(0))


## Copies the CELL x CELL picture pixels round `at` into cell `cell` of `strip`.
func _blit(strip: Image, image: Image, at: Vector2, cell: int) -> void:
	strip.blit_rect(_cell(image, at), Rect2i(Vector2i.ZERO, Vector2i(CELL, CELL)), Vector2i(CELL * cell, 0))


## The CELL x CELL picture pixels round `at`.
func _cell(image: Image, at: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at) * scale_to_image)
	var half := Vector2i(CELL / 2, CELL / 2)
	var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	return image.get_region(Rect2i(corner, half * 2))


func _save_strip(strip: Image, shot_name: String) -> void:
	strip.resize(strip.get_width() * 3, strip.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(strip, shot_name)
