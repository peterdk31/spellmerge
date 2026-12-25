extends "res://tests/support/screenshot.gd"
## The Lob's look (content/spells/carriers/lob/; the owner, 2026-12-16: "An arcing shot thrown over
## enemies and low walls, its landing shadow on the floor; it bursts where it lands"), in the crypt's
## first arena: player 1 stands before a wall with a foe behind it and lobs over it.
## - `lob_flight`: the ball at the top of its arc over the wall, its shadow on the floor under it and
##   the ring where it will land (3x);
## - `lob_arc`: its flight as a strip, every 6 frames from its throw to its landing (3x);
## - `lob_burst`: its burst where it landed, behind the wall (3x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: Vector2 = Vector2(14.0, -6.0)
## A wall this far ahead of where the wizard stands, floor before it and where the lob lands.
const WALL_FROM: float = 36.0
const WALL_TO: float = 80.0
const LAND: float = 126.0
## The strip's cells, in picture pixels each way, and its frames.
const CELL_W: int = 260
const CELL_H: int = 170
const STRIP: Array[int] = [0, 6, 12, 18, 24, 30, 36]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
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
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	var at: Vector2 = _before_a_wall(_wizard.global_position)
	if not at.is_finite():
		fail("no wall with floor either side near the wizard")
		return
	# Its foes asleep: one behind the wall where it lands, the rest far off.
	var actors: Node = root.get_node("Actors")
	if not await wait_for(func() -> bool: return not _foes().is_empty(), 600):
		fail("the arena's foes did not come")
		return
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		Actor.set_place_of(foes[n], at + (Vector2(LAND + 4.0, 10.0) if n == 0 else Vector2(-200.0, 30.0 * n)))
	Actor.set_place_of(_wizard, at)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"lob"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, at)
	_spells.call("cast_staff", _wizard.id, SLOT, at + TIP, Vector2.RIGHT, MANA)
	var lobs: CarrierLob = CarrierLob.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return lobs.lob_count() > 0, 120):
		fail("the lob was not thrown")
		return
	var middle: Vector2 = at + Vector2(LAND * 0.5, -30.0)
	var strip := Image.create(CELL_W * STRIP.size(), CELL_H, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	var flight_taken: bool = false
	while cell < STRIP.size() and Engine.get_physics_frames() - start <= STRIP.back() + 2:
		var frame: int = Engine.get_physics_frames() - start
		if frame < STRIP[cell] and (flight_taken or frame < 18):
			await physics_frame
			continue
		var image: Image = await grab()
		if not flight_taken and frame >= 18:
			flight_taken = true
			save_crop(image, on_screen(middle), "lob_flight", Vector2i(100, 60), 3)
		if frame >= STRIP[cell]:
			strip.blit_rect(_cell(image, middle), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(CELL_W * cell, 0))
			cell += 1
	strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(strip, "lob_arc")
	if not await wait_for(func() -> bool: return lobs.lob_count() == 0, 120):
		fail("the lob did not land")
		return
	for frame in 4:
		await physics_frame
	await snap(at + Vector2(LAND, 0.0), "lob_burst", Vector2i(70, 50), 3)


## A place near `near` with floor under it, a wall WALL_FROM to WALL_TO ahead of it to the right and
## floor again where a lob lands past it (LAND): searched over the room's grid, nearest first.
func _before_a_wall(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			if _clear(grid, at, 0.0, 24.0) and grid.circle_blocked(at + Vector2(WALL_FROM + 10.0, 0.0), 0.0) and _clear(grid, at + Vector2(WALL_TO, 0.0), 0.0, LAND + 30.0 - WALL_TO) and not _clear(grid, at, 24.0, WALL_TO - 24.0):
				best = at
	return best


## True when the floor along +x from `at` + `from`, `length` px, is clear (8 px apart), and 12 px either side.
func _clear(grid: RoomGrid, at: Vector2, from: float, length: float) -> bool:
	var x: float = from
	while x <= from + length:
		for y: float in [-12.0, 0.0, 12.0]:
			if grid.circle_blocked(at + Vector2(x, y), 0.0, true):
				return false
		x += 8.0
	return true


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


## The CELL_W x CELL_H picture pixels round `at`.
func _cell(image: Image, at: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at) * scale_to_image)
	var half := Vector2i(CELL_W / 2, CELL_H / 2)
	var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	return image.get_region(Rect2i(corner, half * 2))
