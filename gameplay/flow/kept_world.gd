class_name KeptWorld
extends RefCounted
## Flow's part of a saved world run besides its party (`KeptRun`; run saves RS3, docs/milestones/run-saves.md),
## the record `RECORD` of a `RunCheckpoint`: how the world's doors, keys, gates, puzzles, tricks, joins and
## pockets stand, where the party came into the room it enters, and the props that changed.
##
## Each part is one of Flow's own helpers, by its member's name (`PARTS`), and keeps what its own SAVED list
## says: what the map does not say. As a run is kept the parts are Flow's (`of`: only copied); as one goes
## on they are blank ones read from the save (`put`: copied into Flow's, begun on the same map).

const RECORD: StringName = &"world"
const PARTS: Array[StringName] = [&"gates", &"locks", &"passed_gates", &"build_gates", &"puzzles", &"tricks", &"lodger", &"isles", &"world_joins", &"pockets"]

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"at", &"gates", &"locks", &"passed_gates", &"build_gates", &"puzzles", &"tricks", &"lodger", &"isles", &"world_joins", &"pockets", &"graves", &"props"]

## Where the wizard that came in first stood (world pixels).
var at: Vector2 = Vector2.ZERO
var gates: GatherDoors = GatherDoors.new()
var locks: LockDoors = LockDoors.new()
var passed_gates: Gates = Gates.new()
var build_gates: BuildGates = BuildGates.new()
var puzzles: PuzzleRooms = PuzzleRooms.new()
var tricks: TrickRooms = TrickRooms.new()
var lodger: CupLodger = CupLodger.new()
var isles: Isles = Isles.new()
var world_joins: WorldJoins = WorldJoins.new()
var pockets: PocketWorlds = PocketWorlds.new()
var graves: Graves = Graves.new()
var props: KeptProps = KeptProps.new()


## The world of `flow` (whoever holds PARTS as members) as it is, whoever came in standing at `stood`.
static func of(flow: Object, stood: Vector2) -> KeptWorld:
	var kept := KeptWorld.new()
	for part: StringName in PARTS:
		kept.set(part, flow.get(part))
	kept.graves = flow.get(&"graves") as Graves
	kept.at = stood
	return kept


## Whether it is of a run on `map`: a row for each of its rooms and pockets, and no room past them.
func fits(map: BiomeMap) -> bool:
	if gates.opened.size() != map.rooms() or locks.opened.size() != map.rooms() or passed_gates.passed.size() != map.rooms() or pockets.states.size() != map.pockets():
		return false
	if lodger.room >= map.rooms() or not graves.fits(map.rooms()):
		return false
	for pocket in pockets.states.size():
		if pockets.host_rooms[pocket] >= map.rooms() or pockets.last_rooms[pocket] >= map.rooms():
			return false
		if pockets.states[pocket] == PocketWorlds.OPEN and pockets.last_rooms[pocket] < 0:
			return false
	return at.is_finite()


## Each part put into that of `flow`, whose world has begun on the same map. A part this build has laid out
## anew (a puzzle's board, a gate's band) stays as it began.
func put(flow: Object) -> void:
	for part: StringName in PARTS:
		RunKeep.put(get(part) as Object, flow.get(part) as Object)
	(flow.get(&"tricks") as TrickRooms).go_on()
	(flow.get(&"graves") as Graves).go_on(graves)
