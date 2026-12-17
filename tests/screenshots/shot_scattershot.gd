extends "res://tests/support/screenshot.gd"
## The Scattershot's look (content/spells/carriers/scattershot/; the owner, 2026-12-17: "A point-blank
## blast of 7 pellets in a cone that fall off fast with range: huge up close, nothing far away"), in
## the crypt's first arena: player 1 blasts at a foe close in front, a second foe further out and a
## third past its range.
## - `scattershot_blast`: the blast as a strip, every 2 or 3 frames from its cast until its pellets end;
## - `scattershot_plus_two`: the same with +2 (three blasts' pellets in the one cone), as a strip;
## - `<strip>_pellets`: each strip's fourth frame round its pellets half way out, at 3x.

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: float = 14.0
## Where its foes stand from the wizard (along the aim, then aside).
const FOES: Array[Vector2] = [Vector2(30.0, -16.0), Vector2(66.0, 26.0), Vector2(150.0, 0.0)]
## The floor clear ahead (along the aim) and either side for it.
const AHEAD: float = 170.0
const ASIDE: float = 40.0
## The strip's cells, in picture pixels each way (the picture shows the world at 2x), and its frames.
const CELL_W: int = 420
const CELL_H: int = 220
const STRIP: Array[int] = [1, 3, 5, 7, 9, 12, 15, 18]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _actors: Node = null
var _wizard: Actor = null


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Actors"]):
		return
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	_actors = root.get_node("Actors")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	var at: Vector2 = _open_floor(_wizard.global_position)
	if not at.is_finite():
		fail("no open floor ahead of the wizard")
		return
	if not await wait_for(func() -> bool: return _foes().size() >= FOES.size(), 600):
		fail("the arena's foes did not come")
		return
	if not await _strip(at, [&"scattershot"] as Array[StringName], "scattershot_blast"):
		return
	await _strip(at, [&"plus_two", &"scattershot"] as Array[StringName], "scattershot_plus_two")


## One blast of `cards` from `at` along +x, its foes placed asleep, as a strip named `name`.
func _strip(at: Vector2, cards: Array[StringName], name: String) -> bool:
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		_actors.call("set_asleep", foes[n].id, true)
		Actor.set_place_of(foes[n], at + FOES[n] if n < FOES.size() else at + Vector2(-260.0, 30.0 * n))
	Actor.set_place_of(_wizard, at)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", cards, STAFF))
	await settle(30)
	Actor.set_place_of(_wizard, at)
	_spells.call("cast_staff", _wizard.id, SLOT, at + Vector2.RIGHT * TIP, Vector2.RIGHT, MANA)
	var strip := Image.create(CELL_W * STRIP.size(), CELL_H, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var middle: Vector2 = at + Vector2(80.0, 0.0)
	var seen: bool = false
	for cell in STRIP.size():
		while Engine.get_physics_frames() - start < STRIP[cell]:
			await physics_frame
		if (_shots.call("get_count") as int) > 0:
			seen = true
		var image: Image = await grab()
		if cell == 3:
			# The pellets close up, half way out: small squares behind their streaks.
			save_crop(image, on_screen(at + Vector2(48.0, 0.0)), name + "_pellets", Vector2i(90, 50), 3)
		strip.blit_rect(_cell(image, middle), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(CELL_W * cell, 0))
	save(strip.duplicate() as Image, name)
	if not seen:
		fail("no pellets were seen for %s" % name)
		return false
	return true


## A place near `near` with open floor AHEAD px along +x and ASIDE px either side, nearest first.
func _open_floor(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			if _clear(grid, at):
				best = at
	return best


func _clear(grid: RoomGrid, at: Vector2) -> bool:
	var x: float = -24.0
	while x <= AHEAD:
		var y: float = -ASIDE
		while y <= ASIDE:
			if grid.circle_blocked(at + Vector2(x, y), 0.0, true):
				return false
			y += 8.0
		x += 8.0
	return true


func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	var ids := PackedInt32Array()
	ids.resize(256)
	var count: int = int(_actors.call("open_ids", ids))
	var team: int = int(_actors.call("team_of", _wizard.id))
	for n in count:
		var body := _actors.call("node_of", ids[n]) as Actor
		if body != null and int(_actors.call("team_of", ids[n])) != team and body.get("prop") == null:
			found.append(body)
	return found


## The CELL_W x CELL_H picture pixels round `at`.
func _cell(image: Image, at: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at) * scale_to_image)
	var half := Vector2i(CELL_W / 2, CELL_H / 2)
	var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	return image.get_region(Rect2i(corner, half * 2))
