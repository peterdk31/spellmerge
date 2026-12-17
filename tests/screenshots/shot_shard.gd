extends "res://tests/support/screenshot.gd"
## The Shard's look (content/spells/carriers/shard/; the owner, 2026-12-17: "A crystal that shatters
## on its first hit into a fan of small shards flying on, so it hits what stands behind"), in the
## crypt's first arena: player 1 casts a crystal at a foe with three more standing behind it.
## - `shard_break`: just after it breaks, its shards fanning out past the first foe (3x);
## - `shard_strip`: its flight as a strip, every 4 frames from its cast to its shards' last hits (2x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: float = 14.0
## How far ahead the first foe stands, and the ones behind it (along the aim, then aside).
const FRONT: float = 70.0
const BEHIND: Array[Vector2] = [Vector2(125.0, -26.0), Vector2(135.0, 4.0), Vector2(122.0, 32.0)]
## Floor clear this far along the aim, and this far aside.
const CLEAR: float = 170.0
const CLEAR_SIDE: float = 44.0
## Frames after it breaks that `shard_break` is taken: its shards out of the foe, fanning.
const BREAK_AFTER: int = 5
## The strip's cells, in picture pixels each way, and its frames.
const CELL_W: int = 330
const CELL_H: int = 170
const STRIP: Array[int] = [0, 6, 10, 13, 16, 20, 26, 34]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _aim: Vector2 = Vector2.RIGHT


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
	var at: Vector2 = _open_floor(_wizard.global_position)
	if not at.is_finite():
		fail("no open floor ahead of the wizard")
		return
	var actors: Node = root.get_node("Actors")
	if not await wait_for(func() -> bool: return _foes().size() >= 1 + BEHIND.size(), 600):
		fail("the arena's foes did not come")
		return
	# Its foes asleep: one in front, three behind it, the rest far off.
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		var spot: Vector2 = at + Vector2(-260.0, 30.0 * n)
		if n == 0:
			spot = _p(at, Vector2(FRONT, 0.0))
		elif n <= BEHIND.size():
			spot = _p(at, BEHIND[n - 1])
		Actor.set_place_of(foes[n], spot)
	Actor.set_place_of(_wizard, at)
	_input.call("send_virtual_aim", 0, _aim)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"shard"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, at)
	if float(_spells.call("cast_staff", _wizard.id, SLOT, at + _aim * TIP, _aim, MANA)) < 0.0:
		fail("the crystal was not cast")
		return
	var middle: Vector2 = _p(at, Vector2(FRONT, 0.0))
	var strip := Image.create(CELL_W * STRIP.size(), CELL_H, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	var broke_taken: bool = false
	var broke_at: int = -1
	while cell < STRIP.size() and Engine.get_physics_frames() - start <= STRIP.back() + 2:
		var frame: int = Engine.get_physics_frames() - start
		if broke_at < 0 and _shard_count() >= 3:
			broke_at = frame
		var broke: bool = not broke_taken and broke_at >= 0 and frame >= broke_at + BREAK_AFTER
		if frame < STRIP[cell] and not broke:
			await physics_frame
			continue
		var image: Image = await grab()
		if broke:
			broke_taken = true
			save_crop(image, on_screen(_p(at, Vector2(FRONT + 24.0, 0.0))), "shard_break", Vector2i(70, 50), 3)
		if frame >= STRIP[cell]:
			strip.blit_rect(_cell(image, middle), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(CELL_W * cell, 0))
			cell += 1
	save(strip, "shard_strip")
	if not broke_taken:
		fail("the crystal never broke into its shards")


## The live shots of the shard card (its crystals and its shards).
func _shard_count() -> int:
	var count: int = 0
	for slot in int(_shots.call("get_cap")):
		if bool(_shots.call("is_alive", slot)) and SpellTag.caster_of(int(_shots.call("get_tag_of", slot))) == _wizard.id:
			count += 1
	return count


## The point `local` (along the aim, then aside) from `at`.
func _p(at: Vector2, local: Vector2) -> Vector2:
	return at + _aim * local.x + Vector2(-_aim.y, _aim.x) * local.y


## A place near `near` with floor clear CLEAR px along one of the four aims and CLEAR_SIDE either
## side of it: searched over the room's grid, nearest first.
func _open_floor(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-30, 31):
		for gx in range(-50, 51):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
				if _clear(grid, at, aim):
					best = at
					_aim = aim
					break
	return best


## True when the floor from `at` along `way`, CLEAR px, is clear 8 px apart, and CLEAR_SIDE either side.
func _clear(grid: RoomGrid, at: Vector2, way: Vector2) -> bool:
	var side := Vector2(-way.y, way.x)
	var x: float = 0.0
	while x <= CLEAR:
		var y: float = -CLEAR_SIDE
		while y <= CLEAR_SIDE:
			if grid.circle_blocked(at + way * x + side * y, 0.0, true):
				return false
			y += 11.0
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
