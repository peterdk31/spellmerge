extends "res://tests/support/suite.gd"
## The Magician's endless scarf (docs/milestones/magician.md, "The endless scarf"; gameplay/flow/scarf_play.gd):
## on the real autoloads, in the split test map with his room east of the nave (room 2). Any hit of a player's
## spell opens a knot and nobody else's does, it is won together, and it ends by itself.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const NAVE: int = 0
const ROOM: int = 2
const Phase := TrickLook.Phase

var flow: FlowScript
var tick: TickScript
var input: Node
var frames: Node
var events: EventBus
var rules: ScarfTrickBase
var due: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	events = EventBus.of(root)
	rules = root.get_node("Registry").call("get_resource", TrickBase.FOLDER, &"scarf") as ScarfTrickBase
	due.clear()
	events.trick_rewards_due.connect(_on_due)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.trick_rewards_due.disconnect(_on_due)
	flow.stop_run()
	for seat in 4:
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


func _on_due(room: int, table: StringName, seats: int, coins: PackedInt32Array, spots: PackedVector2Array) -> void:
	due.append([room, table, seats, coins, spots.size()])


## His room with `players` standing in it, off every hat.
func _start(players: int) -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_magician"] as Array[StringName], [&"fight", &"start", &"magician"] as Array[StringName])
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	_ticks(1)
	flow.tricks.begin(flow.biome, (root.get_node("Projectiles").call(&"grid") as RoomGrid), PackedInt32Array([ROOM]), [rules] as Array[TrickBase])
	check_equal(flow.tricks.tricks(), 1, "one trick")
	check_equal(flow.tricks.room_of(0), ROOM, "in his room")
	for seat in players:
		_put(seat, _aside(seat))
	_ticks(1)


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _put(seat: int, at: Vector2) -> void:
	Actor.set_local_place_of(_wizard(seat), flow.tricks.middle_of(0) + at)


## A place near the hats that picks none.
func _aside(seat: int) -> Vector2:
	return Vector2(-60.0 + seat * 40.0, 141.0)


## Runs until the trick is in `phase` (at most `seconds`); true when it got there.
func _until(phase: int, seconds: float) -> bool:
	for _i in ceili(seconds / DT):
		if flow.tricks.phases[0] == phase:
			return true
		_ticks(1)
	return flow.tricks.phases[0] == phase


func _begin(players: int) -> void:
	_start(players)
	_put(0, TrickLook.PLACES[TrickLook.MIDDLE])
	check(_until(Phase.ROLL, 2.0), "standing on the star starts him")


## The scarf begun with `players` in his room.
func _scarf(players: int) -> ScarfPlay:
	_begin(players)
	check(_until(Phase.SCARF, rules.roll_seconds + 0.2), "the drum roll, then the scarf")
	return flow.tricks.scarf


## The bodies of the knots tied now.
func _tied(scarf: ScarfPlay) -> Array[Actor]:
	var found: Array[Actor] = []
	for id: int in scarf.bodies:
		if id >= 0:
			found.append(root.get_node("Actors").call(&"node_of", id) as Actor)
	return found


## A spell of `by` lands on `knot`.
func _hit(by: Actor, knot: Actor, kind: StringName = &"shot") -> void:
	events.hit_landed.emit(by.id, knot, 1.0, knot.place(), kind, -1, &"bolt")


## Every knot opened as it comes, seat by seat in turn; how many opened, `most` at most.
func _open_all(scarf: ScarfPlay, seats: int, most: int = 99) -> int:
	var opened: int = 0
	for _i in 2400:
		if int(flow.tricks.phases[0]) != Phase.SCARF:
			break
		for knot in _tied(scarf):
			if opened < most:
				_hit(_wizard(opened % seats), knot)
				opened += 1
		_ticks(1)
	return opened


func test_more_players_get_more_knots() -> void:
	check_equal([rules.knots_for(1), rules.knots_for(2), rules.knots_for(4)], [9, 12, 18], "nine for one, three more for each further player")
	var scarf: ScarfPlay = _scarf(2)
	check_equal(int(scarf.totals[0]), 12, "twelve for two")


func test_a_pull_brings_three_knots_and_the_next_waits_its_time() -> void:
	var scarf: ScarfPlay = _scarf(1)
	check(_tied(scarf).is_empty(), "the cloth runs out first")
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	check_equal(_tied(scarf).size(), rules.knots_a_pull, "then its knots stand")
	_ticks(ceili((rules.pull_seconds - rules.slide_seconds * 2.0) / DT))
	check_equal(int(scarf.pulled[0]), 1, "with knots tied, the next pull waits")
	_ticks(ceili(rules.slide_seconds * 2.0 / DT))
	check_equal([int(scarf.pulled[0]), _tied(scarf).size()], [2, rules.knots_a_pull * 2], "and comes on its clock")


func test_with_every_knot_out_open_the_next_pull_comes_at_once() -> void:
	var scarf: ScarfPlay = _scarf(1)
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	for knot in _tied(scarf):
		_hit(_wizard(0), knot)
	_ticks(2)
	check_equal(int(scarf.pulled[0]), 2, "no waiting for who is quick")


func test_all_open_gives_a_pick_to_each_who_opened_one() -> void:
	var scarf: ScarfPlay = _scarf(3)
	check_equal(_open_all(scarf, 2), rules.knots_for(3), "every knot opened, by two of the three")
	check(flow.tricks.seconds[0] < 5.0 or int(flow.tricks.phases[0]) != Phase.SCARF, "it is over at once")
	check(due.is_empty(), "nothing before his bow")
	check(_until(Phase.OVER, 6.0), "it ends")
	check_equal(due, [[ROOM, &"magician", 3, PackedInt32Array([0, 0, 0, 0]), 4]], "a pick for the two, nothing for who opened none")
	check(flow.life.has(ROOM, RoomLife.CLEARED), "his room is cleared")


func test_half_open_gives_coins_and_less_gives_one() -> void:
	for opened: int in [5, 4]:
		due.clear()
		var scarf: ScarfPlay = _scarf(1)
		_open_all(scarf, 1, opened)
		check(_until(Phase.OVER, 6.0), "he runs out of scarf")
		check_equal(due, [[ROOM, &"magician", 0, PackedInt32Array([rules.coins[1 if opened == 5 else 0], 0, 0, 0]), 4]], "%d of 9 open" % opened)
		check(_tied(scarf).is_empty(), "the knots left went with it")
		after_each()
		before_each()


func test_it_ends_by_itself_with_nobody_there() -> void:
	var scarf: ScarfPlay = _scarf(1)
	Actor.set_local_place_of(_wizard(0), flow.biome.room_rect(NAVE).get_center())
	check(not _until(Phase.FINALE, rules.scarf_seconds - 1.0), "thirty seconds")
	check_equal(_tied(scarf).size(), rules.knots_for(1), "every knot came")
	check(_until(Phase.OVER, 1.2 + rules.finale_seconds), "then it is over")
	check_equal(due, [[ROOM, &"magician", 0, PackedInt32Array([0, 0, 0, 0]), 4]], "with nothing won")


func test_only_a_players_hit_opens_a_knot_and_once() -> void:
	var scarf: ScarfPlay = _scarf(2)
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	var knot: Actor = _tied(scarf)[0]
	events.hit_landed.emit(EventBus.NO_PLAYER, knot, 1.0, Vector2.ZERO, &"shot", -1, &"bolt")
	_hit(knot, knot)
	_hit(_wizard(0), knot, &"heal")
	check_equal(scarf.open_of(0), 0, "nobody's hit, a knot's own and a heal open none")
	_hit(_wizard(1), knot)
	_hit(_wizard(0), knot)
	check_equal(flow.tricks.rights_of(0), PackedByteArray([0, 1, 0, 0]), "the first to hit it opened it")
	_ticks(2)
	check_equal(_tied(scarf).size(), rules.knots_a_pull - 1, "and it is gone")


## A real shot of a player's staff opens one: a knot is a body like any other.
func test_a_shot_opens_a_knot() -> void:
	var scarf: ScarfPlay = _scarf(1)
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	var knot: Actor = _tied(scarf)[2]
	Actor.set_local_place_of(_wizard(0), knot.local_place() + Vector2(0.0, 50.0))
	input.send_virtual_aim(0, Vector2.UP)
	input.send_virtual(0, &"staff_1", 1.0)
	for _i in 90:
		_ticks(1)
		if scarf.open_of(0) > 0:
			break
	input.send_virtual(0, &"staff_1", 0.0)
	check_equal(int(flow.tricks.rights_of(0)[0]), 1, "one shot, one knot")


func test_every_knot_can_stand_on_floor_and_none_blocks() -> void:
	_start(1)
	var grid: RoomGrid = root.get_node("Projectiles").call(&"grid") as RoomGrid
	for room in 12:
		var spots: PackedVector2Array = ScarfPlay.spots(Sim.found(root), room, rules, rules.knots_for(4))
		check_equal(spots.size(), 18, "as many as four players get")
		for at: Vector2 in spots:
			check(not grid.circle_blocked(flow.tricks.middle_of(0) + at, 6.0), "%s is floor" % at)
	var states: PropStates = (root.get_node("Registry").call("get_resource", &"props", ScarfPlay.KNOT_PROP) as PropBase).states
	for state in states.list:
		check(not state.blocks, "%s: nobody is stopped by it" % state.state_id)


## Every trick a room kind or a run names is there: a wrong id would leave his room empty.
func test_every_trick_named_is_there() -> void:
	var registry: Node = root.get_node("Registry")
	var ids: Array = registry.call("get_ids", TrickBase.FOLDER)
	for kind: RoomKind in registry.call("get_all", &"room_kinds"):
		for id in kind.tricks:
			check(ids.has(id), "%s: no trick '%s'" % [kind.id, id])
	for run: RunDefinition in registry.call("get_all", &"runs"):
		check(run.trick == &"" or ids.has(run.trick), "%s: no trick '%s'" % [run.id, run.trick])


## A wizard gone for a moment (the Glimmer Cape) has not left: the knots it opened stay its own.
func test_a_vanish_keeps_the_knots_opened() -> void:
	var scarf: ScarfPlay = _scarf(1)
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	_hit(_wizard(0), _tied(scarf)[0])
	var move := FadeMove.new()
	check(_wizard(0).fade.start(move), "it vanishes")
	_ticks(ceili(move.out_seconds / DT) + 2)
	check(_wizard(0).is_gone(), "and is gone")
	check_equal(int(flow.tricks.rights_of(0)[0]), 1, "its knot still counts")


func test_who_leaves_keeps_nothing_and_the_others_still_win() -> void:
	var scarf: ScarfPlay = _scarf(2)
	_ticks(ceili(rules.slide_seconds / DT) + 1)
	_hit(_wizard(1), _tied(scarf)[0])
	input.leave(1)
	_ticks(3)
	check_equal(flow.tricks.rights_of(0), PackedByteArray([0, 0, 0, 0]), "a seat left has nothing")
	_open_all(scarf, 1)
	check(_until(Phase.OVER, 6.0), "it ends")
	check_equal(due, [[ROOM, &"magician", 1, PackedInt32Array([0, 0, 0, 0]), 4]], "the one who stayed has the pick")


## The seed picks which of his tricks a run has, and a trial's run names its own.
func test_a_run_has_one_of_his_tricks_by_its_seed() -> void:
	var kind := root.get_node("Registry").call("get_resource", &"room_kinds", &"magician") as RoomKind
	check_equal(kind.tricks, [&"hats", &"scarf", &"card"] as Array[StringName], "the three he has")
	_start(1)
	var game: Sim = Sim.found(root)
	var was: int = game.run_seed
	var met: Dictionary[StringName, int] = {}
	for number in 200:
		game.run_seed = number * 7919
		for id: StringName in flow.call(&"_tricks_for", PackedInt32Array([ROOM])):
			met[id] = met.get(id, 0) + 1
	check(met.get(&"hats", 0) > 45 and met.get(&"scarf", 0) > 45 and met.get(&"card", 0) > 45, "each in about a third: %s" % met)
	var both: Array = flow.call(&"_tricks_for", PackedInt32Array([ROOM, ROOM]))
	check(both[0] != both[1], "a second room has another")
	flow.run_id_to_play = &"scarf_trial"
	check_equal(flow.call(&"_tricks_for", PackedInt32Array([ROOM])), [&"scarf"] as Array[StringName], "the trial's own")
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	game.run_seed = was
