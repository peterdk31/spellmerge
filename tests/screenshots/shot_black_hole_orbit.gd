extends "res://tests/support/screenshot.gd"
## Black holes that keep flying (docs/milestones/black-hole-carrier.md H11, H12; the owner, 2026-12-04:
## "orbiting planets moving forwards", "black holes should enter and exit portals", "spiral and other
## projectile modifiers should work for them"), in the crypt's first arena, the foes away, player 1
## casting, each as a strip of one still window:
## - `black_hole_pack_two`, `black_hole_pack`, `black_hole_pack_four`: a Double of two black holes, a
##   +2 and a +3 black hole, every 16 frames: the holes open on a ring round the tip, each pushed round
##   it, and gravity alone swings them round each other as their middle flies on along the aim (1x; the
##   owner, 2026-12-04: "Plain gravity + birth push");
## - `black_hole_portal`: a +2 portal (a mouth and three exits), then a black hole into its mouth, every
##   14 frames: it comes out of every exit, the first keeping it, the others its copies (1x);
## - `black_hole_spiral`: a spiral black hole, every 14 frames: it weaves round its line as it flies (1x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
## Mana enough for any cast.
const MANA: float = 1000.0
const HOLE_SLOT: int = 3
const OTHER_SLOT: int = 1
## Where the wizard stands from where it starts, and the foes, asleep, far behind it.
const FROM: Vector2 = Vector2(-120.0, -40.0)
const AWAY: Vector2 = Vector2(-220.0, 60.0)
## How far ahead of the wizard a cast opens (its staff's tip).
const TIP: Vector2 = Vector2(14.0, -6.0)
const CELLS: int = 12
const PACK_STEP: int = 16
const PACK_HALF: Vector2i = Vector2i(110, 50)
const PORTAL_STEP: int = 14
const PORTAL_HALF: Vector2i = Vector2i(120, 80)
const SPIRAL_STEP: int = 14
const SPIRAL_HALF: Vector2i = Vector2i(100, 40)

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
	await _strip([&"double", &"black_hole", &"black_hole"], [], "black_hole_pack_two", PACK_STEP, PACK_HALF, Vector2(95.0, 0.0))
	await _strip([&"plus_two", &"black_hole"], [], "black_hole_pack", PACK_STEP, PACK_HALF, Vector2(95.0, 0.0))
	await _strip([&"plus_three", &"black_hole"], [], "black_hole_pack_four", PACK_STEP, PACK_HALF, Vector2(95.0, 0.0))
	await _strip([&"black_hole"], [&"plus_two", &"portal"], "black_hole_portal", PORTAL_STEP, PORTAL_HALF, Vector2(105.0, 0.0))
	await _strip([&"spiral", &"black_hole"], [], "black_hole_spiral", SPIRAL_STEP, SPIRAL_HALF, Vector2(85.0, 0.0))


## Casts `first` (a portal, when not empty) then `cards` along the aim from the wizard's tip, and
## saves CELLS cells every `step` frames of the window `half` round `ahead` of the tip.
func _strip(cards: Array[StringName], first: Array[StringName], shot_name: String, step: int, half: Vector2i, ahead: Vector2) -> void:
	_reset()
	_install(HOLE_SLOT, cards)
	if not first.is_empty():
		_install(OTHER_SLOT, first)
	await settle(10)
	Actor.set_place_of(_wizard, _at)
	await physics_frame
	if not first.is_empty():
		_spells.call("cast_staff", _wizard.id, OTHER_SLOT, _at + TIP, Vector2.RIGHT, MANA)
		await physics_frame
		_cool()
	_spells.call("cast_staff", _wizard.id, HOLE_SLOT, _at + TIP, Vector2.RIGHT, MANA)
	if not await wait_for(func() -> bool: return _holes() != null and _holes().hole_count() > 0, 120):
		fail("the black hole did not open for " + shot_name)
		return
	Actor.set_place_of(_wizard, _at + AWAY)
	var middle: Vector2 = _at + TIP + ahead
	var cells: Array[Image] = []
	for frame in CELLS * step:
		if frame % step == step - 1:
			cells.append(crop_round(await grab(), on_screen(middle), half))
		else:
			await physics_frame
	_save_strip(cells, shot_name, 1)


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
