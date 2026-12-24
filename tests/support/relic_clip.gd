extends "res://tests/support/screenshot.gd"
## The rig of the clips of relics at work on a body (the hovers and the vanish; the owner, 2026-12-22): a run
## of one crypt room for two wizards, its enemies gone and the HUD hidden, player one wearing the relics
## asked for. A clip is frames kept every EVERY ticks (`<clip>/0000.png` and up beside the shots; make a
## clip of them with ffmpeg) and a sheet of moments of it (`_keep`).

const STONE := preload("res://content/props/cracked_pillar/cracked_pillar.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
## A room with a pit.
const PIT_ROOM: RoomBase = preload("res://content/rooms/crypt/arena_04.tres")
const EVERY: int = 3
const HALF := Vector2i(200, 112)
const SHEET: int = 12


## A seat's frames: it walks `move` and holds the button of the staff `held` (-1: none), nothing else.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO
	var held: int = -1

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)
		if held >= 0:
			frame.hold(held, true)


var _world: Node2D = null
var _walks: Array[Walk] = [Walk.new(), Walk.new()]
var _one: Actor = null
var _two: Actor = null
var _grid: RoomGrid = null


## The two seats' frames and the HUD, once before the first `_start`.
func _seat_two() -> bool:
	if not need(["PlayerInput", "Flow", "Projectiles", "Frames", "Registry", "Hud"]):
		return false
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
		root.get_node("Frames").call("set_source", seat, _walks[seat])
	(root.get_node("Hud") as CanvasLayer).visible = false
	return true


## A run of `room` alone with its enemies gone, player one wearing `relics`.
func _start(room: RoomBase, relics: Array[StringName]) -> bool:
	var flow: Node = root.get_node("Flow")
	if _one != null:
		flow.call("stop_run")
		await settle(10)
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room))
	for walk in _walks:
		walk.move = Vector2.ZERO
		walk.held = -1
	flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null, 300):
		fail("the run did not start")
		return false
	_one = flow.call("get_wizard", 0) as Actor
	_two = flow.call("get_wizard", 1) as Actor
	_world = _one.get_parent() as Node2D
	_grid = _one.projectiles.grid()
	await settle(30)
	for child: Node in _world.get_children():
		if child is Actor and (child as Actor).home_controller is AIController:
			child.queue_free()
	for id: StringName in relics:
		_one.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	await settle(10)
	return true


## `body` in the run's world, its feet at `at`.
func _stand(body: Actor, at: Vector2) -> Actor:
	body.set_local_place(at.round())
	_world.add_child(body)
	return body


func _put(body: Actor, at: Vector2) -> void:
	body.set_place(at.round())
	body.placed()


func _use(id: StringName, seat: int = 0) -> void:
	EventBus.of(root).emit_signal("quick_use_requested", seat, (_one if seat == 0 else _two).inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), id))


## Clear floor `half` round it nearest the room's middle; INF for none.
func _clear_spot(half: Vector2) -> Vector2:
	var area: Rect2 = _one.projectiles.bounds()
	var best: Vector2 = Vector2.INF
	var y: float = area.position.y + half.y
	while y < area.end.y - half.y:
		var x: float = area.position.x + half.x
		while x < area.end.x - half.x:
			var at := Vector2(x, y)
			if at.distance_squared_to(area.get_center()) < best.distance_squared_to(area.get_center()) and _all_clear(Rect2(at - half, half * 2.0)):
				best = at
			x += 16.0
		y += 16.0
	return best


func _all_clear(rect: Rect2) -> bool:
	var y: float = rect.position.y
	while y <= rect.end.y:
		var x: float = rect.position.x
		while x <= rect.end.x:
			if _grid.circle_blocked(Vector2(x, y), 8.0, true):
				return false
			x += 16.0
		y += 16.0
	return true


## A way right over a pit at least 60 px across, with floor on its near side: [the lip, its far side].
func _pit() -> Array:
	var area: Rect2 = _one.projectiles.bounds()
	var y: float = area.position.y + 64.0
	while y < area.end.y - 64.0:
		var x: float = area.position.x + 120.0
		while x < area.end.x - 120.0:
			if not _grid.is_hole(Vector2(x, y)) and _grid.is_hole(Vector2(x + 8.0, y)) and _all_clear(Rect2(x - 104.0, y - 16.0, 88.0, 32.0)):
				var far: float = x + 8.0
				while _grid.is_hole(Vector2(far, y)) and far < x + 400.0:
					far += 8.0
				if far - x > 60.0 and far - x < 190.0 and _all_clear(Rect2(far + 16.0, y - 8.0, 32.0, 16.0)):
					return [Vector2(x, y), far]
			x += 8.0
		y += 8.0
	return []


## The clip's frames, and SHEET of them as one sheet.
func _keep(frames: Array[Image], clip: String) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s" % [SHOTS_DIR, clip])
	for i in frames.size():
		frames[i].save_png("%s/%s/%04d.png" % [SHOTS_DIR, clip, i])
	var moments: Array[Image] = []
	for i in SHEET:
		moments.append(frames[i * (frames.size() - 1) / (SHEET - 1)])
	var size: Vector2i = moments[0].get_size()
	var sheet := Image.create((size.x + 4) * 3 - 4, (size.y + 4) * 4 - 4, false, moments[0].get_format())
	sheet.fill(Color("4a4663"))
	for i in SHEET:
		sheet.blit_rect(moments[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % 3) * (size.x + 4), (i / 3) * (size.y + 4)))
	save(sheet, clip)
