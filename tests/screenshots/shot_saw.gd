extends "res://tests/support/screenshot.gd"
## The Saw Disc's look (content/spells/carriers/saw/; the owner, 2026-12-16: "A spinning disc that
## rolls along the floor and hugs walls round corners, grinding anything it passes"), in the crypt's
## first arena: player 1 bowls a disc at a wall whose end is a little way down it, a foe against the
## wall and one round its corner.
## - `saw_grind`: the disc grinding down the wall through the first foe, sparks off the wall (3x);
## - `saw_corner`: its roll as a strip, every 10 frames from its cast round the wall's corner (2x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: Vector2 = Vector2(14.0, -6.0)
## How far ahead of where the wizard stands the wall's face may be, and how far below the aim its
## end (a corner).
const FACE_MIN: float = 56.0
const FACE_MAX: float = 120.0
const DOWN_MAX: float = 100.0
## The strip's cells, in picture pixels each way, and its frames.
const CELL_W: int = 210
const CELL_H: int = 190
const STRIP: Array[int] = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _aim: Vector2 = Vector2.RIGHT
var _face: float = 0.0
var _down: float = 0.0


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
	var at: Vector2 = _before_a_corner(_wizard.global_position)
	if not at.is_finite():
		fail("no wall with a corner below the aim near the wizard")
		return
	var actors: Node = root.get_node("Actors")
	if not await wait_for(func() -> bool: return not _foes().is_empty(), 600):
		fail("the arena's foes did not come")
		return
	# Its foes asleep: one against the wall it rolls down, one round the corner, the rest far off.
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		var spot: Vector2 = Vector2(-200.0, 30.0 * n)
		if n == 0:
			spot = Vector2(_face - 8.0, _down * 0.45)
		elif n == 1:
			spot = Vector2(_face + 24.0, _down + 12.0)
		Actor.set_place_of(foes[n], _p(at, spot) if n < 2 else at + spot)
	Actor.set_place_of(_wizard, at)
	_input.call("send_virtual_aim", 0, _aim)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"saw"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, at)
	_spells.call("cast_staff", _wizard.id, SLOT, at + _aim * TIP.x, _aim, MANA)
	var saws: CarrierSaw = CarrierSaw.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return saws.disc_count() > 0, 120):
		fail("the disc was not bowled")
		return
	var middle: Vector2 = _p(at, Vector2(_face * 0.55, _down * 0.5))
	var strip := Image.create(CELL_W * STRIP.size(), CELL_H, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	var grind_taken: bool = false
	while cell < STRIP.size() and Engine.get_physics_frames() - start <= STRIP.back() + 2:
		var frame: int = Engine.get_physics_frames() - start
		var grinding: bool = not grind_taken and _grinding_down(saws, at)
		if frame < STRIP[cell] and not grinding:
			await physics_frame
			continue
		var image: Image = await grab()
		if grinding:
			grind_taken = true
			save_crop(image, on_screen(_p(at, Vector2(_face, _down * 0.45))), "saw_grind", Vector2i(60, 50), 3)
		if frame >= STRIP[cell]:
			strip.blit_rect(_cell(image, middle), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(CELL_W * cell, 0))
			cell += 1
	save(strip, "saw_corner")
	if not grind_taken:
		fail("the disc never ground down the wall by the first foe")


## The point `local` (along the aim, then along the side the disc turns to) from `at`.
func _p(at: Vector2, local: Vector2) -> Vector2:
	return at + _aim * local.x + Vector2(-_aim.y, _aim.x) * local.y


## True when a disc of `saws` grinds its wall a little before the first foe, on the way down.
func _grinding_down(saws: CarrierSaw, at: Vector2) -> bool:
	for row in 16:
		if saws.disc_on(row) and saws.disc_grinds(row):
			var along: float = (saws.disc_at(row) - at).dot(Vector2(-_aim.y, _aim.x))
			if along > _down * 0.3 and along < _down * 0.6:
				return true
	return false


## A place near `near` with floor under it and a wall ahead to the right, its face FACE_MIN to
## FACE_MAX away (`_face`), that runs down to a corner 24 to DOWN_MAX below the aim (`_down`), with
## floor along its face and round the corner: searched over the room's grid, nearest first.
func _before_a_corner(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			for aim: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				var side := Vector2(-aim.y, aim.x)
				var face: float = _run(grid, at, aim, FACE_MAX)
				if face < FACE_MIN or face >= FACE_MAX or not _clear(grid, at, aim, 0.0, face - 12.0):
					continue
				var down: float = _run(grid, at + aim * (face + 4.0), side, DOWN_MAX, false)
				if down < 24.0 or down >= DOWN_MAX:
					continue
				if _clear(grid, at + aim * (face - 12.0), side, 0.0, down + 24.0) and _clear(grid, at + aim * (face - 12.0) + side * (down + 20.0), aim, 0.0, 56.0):
					best = at
					_aim = aim
					_face = face
					_down = down
					break
	return best


## How far along `way` from `at` the first wall is (`walls`; else the first floor), 4 px at a time,
## up to `most`.
func _run(grid: RoomGrid, at: Vector2, way: Vector2, most: float, walls: bool = true) -> float:
	var x: float = 0.0
	while x < most:
		if grid.circle_blocked(at + way * x, 0.0, true) == walls:
			return x
		x += 4.0
	return most


## True when the floor along `way` from `at` + `way` * `from`, `length` px, is clear (8 px apart),
## and 6 px either side.
func _clear(grid: RoomGrid, at: Vector2, way: Vector2, from: float, length: float) -> bool:
	var side := Vector2(-way.y, way.x)
	var x: float = from
	while x <= from + length:
		for y: float in [-6.0, 0.0, 6.0]:
			if grid.circle_blocked(at + way * x + side * y, 0.0, true):
				return false
		x += 8.0
	return true


## True when there is wall all the way down from `at`, `length` px (8 px apart).
func _wall(grid: RoomGrid, at: Vector2, length: float) -> bool:
	var y: float = 0.0
	while y <= length:
		if not grid.circle_blocked(at + Vector2(0.0, y), 0.0):
			return false
		y += 8.0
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
