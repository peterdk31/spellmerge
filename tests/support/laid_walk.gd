extends RefCounted
## A walk down CB2's twelve rooms in a row on the real game (open-world OW10a: pieces laid ahead and
## freed behind; tests/core/test_determinism.gd, tests/core/test_snapshot_game.gd): seat 0's wizard
## put a few pixels further along the row's middles each tick, rooms and bridges in turn, as a walk
## through the doorways would take it; the same on every machine.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
## How far the wizard goes a tick (pixels).
const STEP: float = 8.0

var root: Node
var flow: Node
var tick: Node
## Where the wizard is put at each tick of the walk.
var places := PackedVector2Array()


func _init(tree_root: Node) -> void:
	root = tree_root
	flow = root.get_node("Flow")
	tick = root.get_node("Tick")


## The row started on a fresh run (seat 0 joined by the caller) and the walk worked out down to room
## `last`; false when the biome did not start.
func start(last: int) -> bool:
	tick.call(&"begin_run")
	var map: BiomeMap = BiomeMaps.twelve_rooms(root.get_node("Registry"))
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	# The run's seed is the machine's chance (`SimSeed.fresh`): pinned, so every walk starts alike.
	seed(0x1a1d)
	if not flow.call(&"start_biome", 0, map, fights):
		return false
	tick.call(&"run", DT)
	var biome: BiomeWorld = flow.get(&"biome")
	var route := PackedVector2Array([(flow.call(&"get_wizard", 0) as Actor).local_place()])
	for room in range(1, last + 1):
		route.append(biome.bridge_rect(room - 1).get_center())
		route.append(biome.room_rect(room).get_center())
	places.clear()
	for leg in range(1, route.size()):
		var steps: int = maxi(ceili(route[leg - 1].distance_to(route[leg]) / STEP), 1)
		for step in steps:
			places.append(route[leg - 1].lerp(route[leg], float(step + 1) / steps))
	return true


## Tick `at` of the walk: the wizard put at its place, then one tick (a standing pause past the walk).
func play(at: int) -> void:
	if at < places.size():
		(flow.call(&"get_wizard", 0) as Actor).set_local_place(places[at])
	tick.call(&"run", DT)


## The world's state hash now.
func state_hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.call(&"state_areas"), walk))


## The pieces laid now.
func laid() -> PackedByteArray:
	return (flow.get(&"biome") as BiomeWorld).laid_set()
