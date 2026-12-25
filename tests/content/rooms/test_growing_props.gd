extends "res://tests/support/suite.gd"
## Rooms with props that come back where they stood (BJ1: the thicket; any prop with a state that waits
## for clear ground, `PropTrigger.clear`): with every one of them shut at once, every spot of the room a
## wizard fits on is still walked to from where the party starts, so nobody is ever closed in, wherever
## they stood when the last one shut. Found by folder: a new room or prop is checked the day it lands.

const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const CELL: float = 8.0
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func comes_back(prop: PropBase) -> bool:
	if prop.states == null:
		return false
	for state: PropState in prop.states.list:
		if state.triggers.any(func(row: PropTrigger) -> bool: return row.clear):
			return true
	return false


func test_nobody_is_ever_closed_in() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: int = 0
	for room: RoomBase in RoomScan.templates(registry):
		var places: RoomPlaces = room.places()
		var props: Array[Resource] = places.placed_of(PropBase)
		if not props.any(func(prop: PropBase) -> bool: return comes_back(prop)):
			continue
		rooms += 1
		_check_room(room, places, props)
	check(rooms >= 1, "the beach's trial is found")


## Every prop's ground counts as shut, those that never move among them.
func _check_room(room: RoomBase, places: RoomPlaces, props: Array[Resource]) -> void:
	var layout: Node = own(room.scene.instantiate()) as Node
	var shut: Array[Rect2] = RoomScan.wall_rects(layout) + RoomPlaces.hole_rects(layout)
	var size: Vector2 = RoomScan.wall_bounds(layout).end
	var at: PackedVector2Array = places.placed_at_of(PropBase)
	for i in props.size():
		var ground: Rect2 = (props[i] as PropBase).ground_rect()
		ground.position += at[i]
		shut.append(ground)
	var blocked: Dictionary = {}
	for rect in shut:
		for y in range(floori(rect.position.y / CELL), ceili(rect.end.y / CELL)):
			for x in range(floori(rect.position.x / CELL), ceili(rect.end.x / CELL)):
				blocked[Vector2i(x, y)] = true
	var grid := Vector2i((size / CELL).ceil())
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i((places.player_spawns[0] / CELL).floor())]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in STEPS:
			var next: Vector2i = cell + step
			if not seen.has(next) and _fits(blocked, next, grid):
				seen[next] = true
				queue.append(next)
	var closed: Array[Vector2] = []
	for y in grid.y:
		for x in grid.x:
			if _fits(blocked, Vector2i(x, y), grid) and not seen.has(Vector2i(x, y)):
				closed.append(Vector2(x, y) * CELL)
	check_equal(closed, [] as Array[Vector2], "%s: every spot is walked to with every prop shut" % room.id)


## A wizard's body is three cells wide.
static func _fits(blocked: Dictionary, cell: Vector2i, grid: Vector2i) -> bool:
	if cell.x < 1 or cell.y < 1 or cell.x >= grid.x - 1 or cell.y >= grid.y - 1:
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if blocked.has(cell + Vector2i(dx, dy)):
				return false
	return true
