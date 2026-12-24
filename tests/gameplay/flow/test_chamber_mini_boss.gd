extends "res://tests/support/suite.gd"
## A chamber level's mini boss in play (docs/milestones/chamber-runs.md, "The mini boss halfway"), on the
## real autoloads: the door before it says what it is, the party arrives together with no gather door, the
## Bound Three stands sealed in with it, its fall lights the doors on and rolls each player's chest from its
## own table, and one player alone moves the party on; a snapshot mid-fight and a second run play the same.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const ChamberMaps := preload("res://tests/support/mini_boss_chambers.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const MINI: int = ChamberMaps.MINI

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
## Each clear's chest: [room, table].
var due: Array[Array] = []
## By door, the kind it was told to lead to.
var led_to: Dictionary = {}


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	due.clear()
	led_to.clear()
	events.room_rewards_due.connect(_on_due)
	events.chamber_door_shown.connect(_on_door)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.room_rewards_due.disconnect(_on_due)
	events.chamber_door_shown.disconnect(_on_door)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_due(room: int, table: StringName, _spots: PackedVector2Array) -> void:
	due.append([room, table])


func _on_door(door: int, _area: Rect2, _way: Vector2, kind: StringName, _lit: bool, _seats: int) -> void:
	led_to[door] = kind


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


## A party of two in the shop before the mini boss.
func _start() -> void:
	var map: ChamberMap = ChamberMaps.made()
	check_equal(HandMade.problems(root.get_node("Registry"), map), PackedStringArray(), "the test's map has no problems")
	for seat in 2:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, ChamberMaps.fights(map)), "the chamber run starts")
	tick.sim.run_seed = 7
	_ticks(2)
	_go(ChamberMaps.SHOP)


## Seat 0 alone at the door to room `room`, seat 1 where it stands: the party goes there by the count.
func _go(room: int) -> void:
	for door: int in flow.chamber_doors.doors_here():
		if (flow.biome.map as ChamberMap).door_to(door) == room:
			(flow.get_wizard(0) as Actor).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _i in 30 * SECOND:
		if flow.chamber_doors.room == room:
			return
		tick.run(DT)
	check_equal(flow.chamber_doors.room, room, "one player's vote takes the party on")


func _hash_after(ticks: int) -> int:
	_ticks(ticks)
	return SimHash.whole(SimHash.areas(tick.state_areas()))


func _foes() -> Array[Actor]:
	var out: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		if is_instance_valid(enemy) and (enemy as Actor).room == MINI and not (enemy as Actor).is_dying():
			out.append(enemy)
	return out


func test_the_mini_boss_is_met_beaten_and_left() -> void:
	_start()
	_ticks(SECOND)
	check(led_to.values().has(ChamberMaps.KIND), "the door before it says a mini boss waits: %s" % [led_to])
	_go(MINI)
	check_equal(flow.gates.doors(), 0, "no gather door in the run")
	_ticks(SECOND)
	check(flow.life.has(MINI, RoomLife.SEALED), "its fight seals the room")
	check_equal([(flow.get_wizard(0) as Actor).room, (flow.get_wizard(1) as Actor).room], [MINI, MINI], "both are in it")
	var foes: Array[Actor] = _foes()
	check(foes.size() == 1 and foes[0].data.is_mini_boss(), "the mini boss stands alone")
	for _i in 20:
		# Its pieces stand as it bursts: they fall too.
		if flow.life.has(MINI, RoomLife.CLEARED):
			break
		for foe: Actor in _foes():
			foe.health.empty(0)
		_ticks(SECOND / 2)
	check(flow.life.has(MINI, RoomLife.CLEARED), "it and its pieces down, the room is cleared")
	check_equal(due, [[MINI, ChamberMaps.KIND]] as Array[Array], "each player's chest from its own table")
	check(not flow.gates.opens_home(MINI), "no portal home")
	_go(ChamberMaps.AFTER)


func test_a_snapshot_mid_fight_plays_on_the_same() -> void:
	_start()
	_go(MINI)
	_ticks(2 * SECOND)
	var fighting := Snapshot.take(tick.state_areas(), root)
	var end: int = _hash_after(3 * SECOND)
	check(fighting.restore(tick.state_areas(), root).is_empty(), "restored to mid-fight")
	check_equal(_hash_after(3 * SECOND), end, "the same state from mid-fight")


func test_the_same_run_twice_is_the_same() -> void:
	var hashes: Array[int] = []
	for _run in 2:
		_start()
		_go(MINI)
		hashes.append(_hash_after(4 * SECOND))
		flow.stop_run()
		for seat in 4:
			input.leave(seat)
		tick.begin_run()
	check_equal(hashes[0], hashes[1], "the same state")
