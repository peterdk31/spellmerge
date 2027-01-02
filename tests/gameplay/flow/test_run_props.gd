extends "res://tests/support/suite.gd"
## A run's props (meta progression MP8, `RunProps`: the folk's cage), on the real autoloads: what the
## run area tells as a run begins (`run_prop_placed`) stands in its room the first time the room is
## entered, on its ground above the room's middle, and nowhere before; a kind of room's own prop
## (`RoomKind.prop`: the Sendoff's slingshot) at its middle, once, entered or continued; a seat's bolt on the folk's cage
## opens it (the run area's, `Run._on_hit_landed`) and frees its folk once.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
const SEED: int = 1

var flow: FlowScript
var run: Node
var events: EventBus
var tick: TickScript
var input: Node
var _freed: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	run = root.get_node("Run")
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_freed.clear()
	events.folk_freed.connect(_on_freed)
	input.add_virtual_device(0)


func after_each() -> void:
	events.folk_freed.disconnect(_on_freed)
	run.set(&"cages", [] as Array[CagedFolk])
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_freed(seat: int, folk: StringName, at: Vector2) -> void:
	_freed.append([seat, folk, at])


func _cages() -> Array[Actor]:
	return _standing(FolkBase.cage_of(&"wright"))


func _standing(id: StringName) -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == id:
			found.append(prop)
	return found


func test_rows_once_a_room_and_prop() -> void:
	var props := RunProps.new()
	props.add(3, &"folk_cage")
	props.add(3, &"folk_cage")
	props.add(-1, &"folk_cage")
	props.add(5, &"")
	check_equal(props.of_room(3), [&"folk_cage"] as Array[StringName], "once")
	check(props.of_room(5).is_empty(), "an empty id is none")
	var spot: Vector2 = RunProps.spot_in(Rect2(0, 0, 320, 256))
	check_equal(spot, Vector2(160, 128 - RunProps.ABOVE), "above the middle")
	check(Rect2(0, 0, 320, 32).has_point(RunProps.spot_in(Rect2(0, 0, 320, 32))), "kept inside a short room")


func test_the_cage_stands_as_its_room_is_entered_and_a_seats_bolt_opens_it() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEED), "the world starts")
	if walk.map == null:
		return
	check(flow.run_props.rooms.is_empty(), "a test's own map: no run props")
	var boss: int = walk.boss_room(0)
	flow.run_props.add(boss, FolkBase.cage_of(&"wright"))
	check(_cages().is_empty(), "nothing stands before its room is entered")
	flow.call(&"_enter_biome_room", boss)
	var cages: Array[Actor] = _cages()
	check_equal(cages.size(), 1, "the cage stands as its room is entered")
	if cages.size() != 1:
		return
	var cage: Actor = cages[0]
	var room: Rect2 = flow.biome.room_rect(boss)
	check(room.has_point(cage.local_place()), "in its room (%s in %s)" % [cage.local_place(), room])
	check(cage.local_place().y < room.get_center().y, "above its middle")
	check_equal(cage.state_triggers.state_id(), &"caged", "caged")
	run.set(&"cages", [CagedFolk.of(boss, &"wright", false)] as Array[CagedFolk])
	var wizard: Actor = flow.get_wizard(0) as Actor
	events.hit_landed.emit(wizard.id, cage, 10.0, cage.local_place(), &"shot", -1, &"bolt")
	check_equal(cage.state_triggers.state_id(), FolkBase.CAGE_OPEN, "a seat's bolt opens it")
	check_equal(_freed.size(), 1, "the folk freed")
	if _freed.size() == 1:
		check_equal([_freed[0][0], _freed[0][1]], [0, &"wright"], "by seat 0")
	tick.run(DT)
	check_equal(_cages().size(), 1, "the open cage stays")
	# A snapshot of the run with its cage open restores it as it was, once.
	var areas: Dictionary = tick.call(&"state_areas")
	var hashes: Dictionary = SimHash.areas(areas, StateWalk.new())
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	tick.run(DT)
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	check_equal(SimHash.areas(areas, StateWalk.new()), hashes, "every area hashes as it did")
	var again: Array[Actor] = _cages()
	check_equal(again.size(), 1, "one cage after the restore")
	if again.size() == 1:
		check_equal(again[0].state_triggers.state_id(), FolkBase.CAGE_OPEN, "still open")


## A kind's own prop stands as a room of the kind is entered, and again as a saved run that had entered it goes on.
func test_a_kinds_prop_stands_at_the_middle_of_its_room() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEED), "the world starts")
	if walk.map == null:
		return
	var sling: StringName = &"sendoff_sling"
	var room: int = walk.map.room_kinds.find(&"spellmerger")
	check(room > 0, "a clearing that hosts it")
	if room <= 0:
		return
	flow.biome.map.room_kinds[room] = &"send_home"
	check(_standing(sling).is_empty(), "nothing stands before its room is entered")
	var opened: Array = []
	var hear: Callable = func(at_room: int, fill: StringName, _table: StringName, _shelf: Rect2, _pools: PackedVector2Array, board: Vector2) -> void: opened.append([at_room, fill, board])
	flow.events.special_room_opened.connect(hear)
	flow.call(&"_enter_biome_room", room)
	flow.events.special_room_opened.disconnect(hear)
	var found: Array[Actor] = _standing(sling)
	check_equal(found.size(), 1, "it stands as its room is entered")
	if found.size() != 1:
		return
	var at: Vector2 = found[0].local_place()
	check_equal(opened, [[room, RoomKind.FILL_SENDOFF, at]], "and the Rewards area is told where")
	check(at.distance_to(flow.biome.room_rect(room).get_center()) <= RunProps.GROUND, "at its middle: %s" % at)
	check_equal(flow.contents.problems, PackedStringArray(), "over no hole")
	# A continued run's world comes without it, its room entered before.
	flow.contents.bodies.erase(found[0])
	found[0].free()
	flow.call(&"_lay_kept_world")
	found = _standing(sling)
	check_equal(found.size(), 1, "it stands again, once, as the run goes on")
	if found.size() == 1:
		check_equal(found[0].local_place(), at, "where it stood")


## On several worlds the cage stands on the boss room's ground: over no hole, in its room.
func test_the_cage_stands_on_ground_in_every_boss_room() -> void:
	for seed_value: int in [1, 2, 3, 5, 8]:
		var walk := WorldWalk.new(root)
		if not walk.begin(seed_value):
			continue
		var boss: int = walk.boss_room(0)
		flow.run_props.add(boss, FolkBase.cage_of(&"wright"))
		flow.call(&"_enter_biome_room", boss)
		var cages: Array[Actor] = _cages()
		check_equal(cages.size(), 1, "seed %d: the cage stands" % seed_value)
		check_equal(flow.contents.problems, PackedStringArray(), "seed %d: over no hole" % seed_value)
		if cages.size() == 1:
			check(flow.biome.room_rect(boss).has_point(cages[0].local_place()), "seed %d: in its room" % seed_value)
		flow.stop_run()
		tick.begin_run()
