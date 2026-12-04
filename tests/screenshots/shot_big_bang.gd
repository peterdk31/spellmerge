extends "res://tests/screenshots/shot_black_hole_ending.gd"
## The Big Bang (content/relics/big_bang/; the owner, 2026-12-03: "When a black hole dies, whatever it
## consumed explodes violently outwards"), in the crypt's first arena, player 1 casting a black hole to
## the right and then a stream of bolts into it, once plainly and once with the relic:
## - `big_bang_compare`: the two bursts as strips, a cell every few frames from just before the burst,
##   the plain hole's on top, the Big Bang's below (picture pixels);
## - `big_bang_plain_wide`, `big_bang_wide`: each burst a few frames in (2x).

const BIG_BANG: RelicBase = preload("res://content/relics/big_bang/big_bang.tres")
const BOLT_SLOT: int = 2
## The bolts fed into it: one every FEED_EVERY frames, FEED_BOLTS of them, from behind the hole's opening.
const FEED_EVERY: int = 8
const FEED_BOLTS: int = 20
const FEED_FROM: Vector2 = Vector2(-40.0, 0.0)
## The strip: from this life left, a cell every BANG_STEP frames, BANG_CELLS cells, each BANG_HALF layout
## pixels each way from the hole (times the picture's scale in picture pixels).
const BANG_LEFT: float = 0.05
const BANG_STEP: int = 4
const BANG_CELLS: int = 6
const BANG_HALF: int = 92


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
	var plain: Image = await _burst([] as Array[RelicBase], "big_bang_plain_wide")
	var bang: Image = await _burst([BIG_BANG] as Array[RelicBase], "big_bang_wide")
	if plain == null or bang == null:
		return
	var both := Image.create(plain.get_width(), plain.get_height() * 2, false, Image.FORMAT_RGBA8)
	both.blit_rect(plain, Rect2i(Vector2i.ZERO, plain.get_size()), Vector2i.ZERO)
	both.blit_rect(bang, Rect2i(Vector2i.ZERO, bang.get_size()), Vector2i(0, plain.get_height()))
	save(both, "big_bang_compare")


## A hole compiled with `relics` cast to the right, FEED_BOLTS bolts fed into it, and its burst: a strip
## of it (returned), and a wide shot a few frames in (`wide`).
func _burst(relics: Array[RelicBase], wide: String) -> Image:
	_shots.call("clear")
	var holes: CarrierBlackHole = CarrierBlackHole.of(_spells as SpellRuntime)
	holes.clear()
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"black_hole"] as Array[StringName], STAFF, 1.0, -1, PackedInt32Array(), relics))
	_spells.call("install_staff", _wizard.id, BOLT_SLOT, _spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, _at)
	_place_foes(false, Vector2.ZERO)
	_ready_casts()
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return holes.hole_count() > 0, 120):
		fail("the black hole did not open")
		return null
	var last: Vector2 = _hole_at(_at + TIP)
	for n in FEED_BOLTS:
		_ready_casts()
		_spells.call("cast_staff", _wizard.id, BOLT_SLOT, _at + TIP + FEED_FROM, (last - (_at + TIP + FEED_FROM)).normalized(), MANA)
		for f in FEED_EVERY:
			await physics_frame
			last = _hole_at(last)
	var eaten: int = holes.hole_eaten(0) if holes.hole_count() > 0 else 0
	if eaten < FEED_BOLTS / 2:
		fail("the hole ate only %d bolts" % eaten)
		return null
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < LIFE * 2 and _life_left() > BANG_LEFT:
		await physics_frame
		last = _hole_at(last)
	var strip: Image = null
	for cell in BANG_CELLS:
		var image: Image = await grab()
		last = _hole_at(last)
		image.convert(Image.FORMAT_RGBA8)
		var crop: Image = crop_round(image, on_screen(last), Vector2i(BANG_HALF, BANG_HALF))
		if strip == null:
			strip = Image.create(crop.get_width() * BANG_CELLS, crop.get_height(), false, Image.FORMAT_RGBA8)
		strip.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(crop.get_width() * cell, 0))
		if cell == 2:
			save_crop(image, on_screen(last), wide, Vector2i(160, 90), 2)
		for n in BANG_STEP:
			await physics_frame
	return strip


## Every staff of the wizard ready to cast again.
func _ready_casts() -> void:
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
