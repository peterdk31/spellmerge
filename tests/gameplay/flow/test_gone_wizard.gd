extends "res://tests/support/suite.gd"
## A wizard gone with its glow steered (the relic Stray Glimmer; the owner, 2026-12-22), and one that
## hovers (Thistledown), in a biome, on the real autoloads with CB3's split test map (the nave the start
## room 0, the antechamber west, room 1, the ossuary court east, room 2): the glow goes through an open
## doorway as its wizard would walk, and the room is entered as it appears there; no gate, wall, void or
## sealed fight lets it by; gone it opens no door, takes nothing and revives nobody, but it stands for
## the party: the run is not lost while it is gone. Used from the d-pad's command, as in play, and the
## same after a snapshot.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const IMP: StringName = &"ember_imp"
const VANISH: StringName = &"stray_glimmer"
const HOVER: StringName = &"thistledown"
const WEST: int = 1
const EAST: int = 2

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var _sources: Array[Walk] = []


## A seat's frames: it walks `move`, nothing else.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	_sources.clear()
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		frames.call("set_source", seat, null)
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	tick.begin_run()


## The split map with the court of kind `east_kind`, `players` seats, the fights `west` and `east`;
## seat 0 has both relics worn.
func _start(players: int, east_kind: StringName = &"fight", west: Array[StringName] = [], east: Array[StringName] = []) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = east_kind
	for seat in players:
		input.add_virtual_device(seat)
		var walk := Walk.new()
		_sources.append(walk)
		frames.call("set_source", seat, walk)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(west), RoomFight.of(east)]
	check(flow.start_biome(0, map, fights), "the biome starts")
	_ticks(2)
	for id: StringName in [VANISH, HOVER]:
		check(_wizard(0).inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "seat 0 takes %s" % id)
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


## A point of room `room` `inside` pixels in from its socket facing `facing`.
func _by_socket(map: BiomeMap, room: int, facing: int, inside: float) -> Vector2:
	return BiomeMaps.socket_point(registry, map, room, facing) - RoomSocket.way(facing) * inside


## Seat 0 uses `id` from its d-pad.
func _use(id: StringName) -> void:
	events.emit_signal("quick_use_requested", 0, _wizard(0).inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), id))
	_ticks(1)


## Seat 0 uses its vanish and is run until its fade is at `stage`, walking `way`.
func _vanish_until(stage: FadeAway.Stage, way: Vector2 = Vector2.ZERO) -> void:
	_sources[0].move = way
	if not _wizard(0).fade.is_fading():
		_use(VANISH)
		check(_wizard(0).fade.is_fading(), "it vanishes")
	for _i in 300:
		if _wizard(0).fade.stage == stage:
			return
		_ticks(1)
	check(false, "its fade comes to stage %d" % stage)


func test_the_glow_goes_through_an_open_doorway_and_the_room_is_entered_as_it_appears() -> void:
	var map: BiomeMap = _start(1, &"fight", [IMP])
	var body: Actor = _wizard(0)
	# On the bridge, just outside the antechamber's door.
	body.set_place(_by_socket(map, WEST, RoomSocket.Facing.EAST, -40.0))
	_ticks(2)
	check(not flow.life.has(WEST, RoomLife.ENTERED), "not entered from the bridge")
	_vanish_until(FadeAway.Stage.GONE, Vector2.LEFT)
	while body.is_gone():
		check(not flow.life.has(WEST, RoomLife.ENTERED), "nobody enters while it is gone")
		_ticks(1)
	check_equal(body.room, WEST, "it is in the antechamber")
	_ticks(2)
	check(flow.life.has(WEST, RoomLife.ENTERED), "and enters it as it appears")


func test_a_shut_gate_holds_the_glow_and_the_hover() -> void:
	for id: StringName in [VANISH, HOVER]:
		var map: BiomeMap = _start(2, &"boss", [], [IMP])
		var body: Actor = _wizard(0)
		var before_gate: Vector2 = BiomeMaps.socket_point(registry, map, EAST, RoomSocket.Facing.WEST) - RoomSocket.way(RoomSocket.Facing.WEST) * -40.0
		body.set_place(before_gate)
		_ticks(2)
		check(not flow.gates.is_open(EAST), "the gate waits for the other wizard")
		_sources[0].move = Vector2.RIGHT
		_use(id)
		var gone: bool = false
		for _i in 300:
			_ticks(1)
			gone = gone or body.is_gone()
			if body.room == EAST:
				break
		check(gone == (id == VANISH), "%s: used" % id)
		check(body.room != EAST and not flow.gates.is_open(EAST) and not flow.life.has(EAST, RoomLife.ENTERED), "%s: still outside: %s" % [id, body.place()])
		after_each()
		before_each()


func test_the_glow_never_leaves_a_sealed_fight() -> void:
	var map: BiomeMap = _start(1, &"fight", [IMP])
	var body: Actor = _wizard(0)
	body.set_place(_by_socket(map, WEST, RoomSocket.Facing.EAST, 24.0))
	_ticks(3)
	check(flow.life.has(WEST, RoomLife.SEALED), "the fight seals")
	_vanish_until(FadeAway.Stage.GONE, Vector2.RIGHT)
	_vanish_until(FadeAway.Stage.NONE, Vector2.RIGHT)
	check_equal(body.room, WEST, "it came back in the room: %s" % body.place())
	_use(HOVER)
	_ticks(120)
	check_equal(body.room, WEST, "nor does it float out")


## The dark between the rooms is Void Step's alone.
func test_neither_crosses_the_void() -> void:
	for id: StringName in [VANISH, HOVER]:
		var map: BiomeMap = _start(1)
		var body: Actor = _wizard(0)
		var rect: Rect2 = flow.biome.room_rect(0)
		var at: Vector2 = _by_socket(map, 0, RoomSocket.Facing.EAST, 48.0)
		body.set_place(at)
		_ticks(2)
		_sources[0].move = Vector2.DOWN
		_use(id)
		for _i in 420:
			_ticks(1)
			if _grid().is_void(body.place()) or not rect.has_point(body.place()):
				check(false, "%s: over the void at %s" % [id, body.place()])
				break
		check(body.place() != at, "%s: it moved" % id)
		after_each()
		before_each()


func test_the_run_is_not_lost_while_its_last_one_standing_is_gone() -> void:
	_start(2)
	var friend: Actor = _wizard(1)
	_vanish_until(FadeAway.Stage.GONE)
	friend.health.take(friend.health.max_health + 100.0)
	_ticks(1)
	while tick.sim.hold_left > 0:
		_ticks(1)
	check(friend.is_downed() and _wizard(0).is_gone(), "one down, one gone")
	check(float(flow.get(&"_restart_left")) < 0.0 and flow.state == FlowScript.State.RUNNING, "the run goes on")
	_vanish_until(FadeAway.Stage.NONE)
	check(float(flow.get(&"_restart_left")) < 0.0, "and after")


func test_gone_beside_a_downed_friend_it_revives_only_once_back() -> void:
	_start(2)
	var body: Actor = _wizard(0)
	var friend: Actor = _wizard(1)
	friend.set_place(body.place() + Vector2(12.0, 0.0))
	_vanish_until(FadeAway.Stage.GONE)
	friend.health.take(friend.health.max_health + 100.0)
	_ticks(1)
	while tick.sim.hold_left > 0:
		_ticks(1)
	while body.is_gone():
		check_equal(Downed.of(friend).revive_progress(), 0.0, "nobody is there to revive it")
		_ticks(1)
	_ticks(10)
	check(Downed.of(friend).revive_progress() > 0.0, "back, it revives")


func test_gone_it_takes_nothing_off_the_ground() -> void:
	_start(1)
	var items: Node = root.get_node("Items")
	var body: Actor = _wizard(0)
	var item: int = items.call(&"lay", ItemStack.card(&"fire"), body.place() + Vector2(4.0, 0.0))
	_ticks(2)
	check_equal(items.call(&"near_of", 0), item, "in reach")
	_vanish_until(FadeAway.Stage.GONE)
	_ticks(1)
	check(items.call(&"near_of", 0) != item, "gone, nothing is")
	_vanish_until(FadeAway.Stage.NONE)
	_ticks(1)
	check_equal(items.call(&"near_of", 0), item, "back, it is again")


## A gather door counts it as standing, and as nowhere.
func test_gone_at_a_gate_it_opens_nothing() -> void:
	var map: BiomeMap = _start(2, &"boss", [], [IMP])
	var before_gate: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 64.0
	_vanish_until(FadeAway.Stage.GONE)
	_wizard(0).set_place(before_gate)
	_wizard(1).set_place(before_gate)
	_ticks(3)
	check(_wizard(0).is_gone() and not flow.gates.is_open(EAST), "its glow at the gate does not open it")
	_vanish_until(FadeAway.Stage.NONE)
	_ticks(3 + MoveFade.STEPS)
	check(flow.gates.is_open(EAST), "back, everyone is there: it opens")


func test_leaving_the_game_while_gone_leaves_nothing_behind() -> void:
	_start(2)
	_vanish_until(FadeAway.Stage.GONE)
	input.leave(0)
	_ticks(3)
	check(flow.get_wizard(0) == null and flow.state == FlowScript.State.RUNNING, "it left and the run goes on")


func test_a_vanish_and_a_hover_survive_a_snapshot_of_the_game() -> void:
	_start(2)
	_use(HOVER)
	_vanish_until(FadeAway.Stage.GONE, Vector2(0.6, 0.8))
	_ticks(8)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	var ends: Array[Array] = []
	for again in 2:
		_ticks(200)
		var body: Actor = _wizard(0)
		ends.append([body.place(), body.hovers(), body.fade.stage, body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), VANISH)])
		if again == 0:
			check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored to before")
			check(_wizard(0).is_gone() and _wizard(0).hovers(), "gone again, its hover under way")
	check_equal(ends[1], ends[0], "it plays on as it did")
