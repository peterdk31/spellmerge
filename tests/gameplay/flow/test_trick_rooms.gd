extends "res://tests/support/suite.gd"
## The Magician's rooms (docs/milestones/magician.md, "Three hats"; gameplay/flow/trick_rooms.gd): on the real
## autoloads, in the split test map with his room east of the nave (room 2). The shuffle is honest and
## fair, a trick pays each player by how many rounds they had right, and nobody ever waits for a player who
## is downed, away or idle, nor is shut in.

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
var rules: HatsTrickBase
var due: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	events = EventBus.of(root)
	rules = root.get_node("Registry").call("get_resource", TrickBase.FOLDER, &"hats") as HatsTrickBase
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


## Plays a round: each seat to the star's place plus its entry of `off` (NONE: it stands off every hat).
func _play(off: PackedInt32Array) -> void:
	check(_until(Phase.PICK, 20.0), "the pick comes")
	var star: int = flow.tricks.hats.star_place(0)
	for seat in off.size():
		_put(seat, _aside(seat) if off[seat] == TrickLook.NONE else TrickLook.pick_spot((star + off[seat]) % TrickLook.HATS))
	check(_until(Phase.REVEAL, rules.pick_seconds + 0.1), "and is over in time")


func test_a_move_takes_every_hat_to_a_place_of_its_own() -> void:
	for move in TrickLook.RING_BACK + 1:
		var stands: Dictionary = {}
		var still: int = 0
		for place in TrickLook.HATS:
			stands[TrickLook.moved(place, move)] = true
			still += 1 if TrickLook.moved(place, move) == place else 0
		check_equal(stands.size(), TrickLook.HATS, "move %d: no two hats at one place" % move)
		check_equal(still, 1 if move < TrickLook.PAIRS.size() else 0, "move %d: a swap leaves one, a ring none" % move)


func test_the_shuffle_is_fair_and_never_undoes_itself() -> void:
	var game := Sim.new()
	var ends := PackedInt32Array([0, 0, 0])
	var rings: int = 0
	var undone: int = 0
	for room in 900:
		for number in rules.rounds():
			var moves: PackedByteArray = HatsTrick.moves(game, room, number, rules)
			check_equal(moves.size(), rules.swaps[number], "as many moves as the round has")
			for at in moves.size():
				rings += 1 if moves[at] >= TrickLook.RING_ON else 0
				undone += 1 if at > 0 and moves[at] < TrickLook.PAIRS.size() and moves[at] == moves[at - 1] else 0
			if number < rules.rings_from:
				check_equal(rings if room == 0 else 0, 0, "no ring before its round")
			ends[TrickLook.place_after(HatsTrick.star(game, room, number), moves, moves.size())] += 1
	for place in TrickLook.HATS:
		check(absi(ends[place] - 900) < 120, "the star ends at place %d a third of the time: %d of 2700" % [place, ends[place]])
	check(rings > 0, "the last round has rings")
	check_equal(undone, 0, "no move takes back the one before")


func test_each_player_is_paid_by_how_many_rounds_they_had_right() -> void:
	_begin(4)
	_play(PackedInt32Array([0, 0, 0, 1]))
	_play(PackedInt32Array([0, 0, 1, 1]))
	_play(PackedInt32Array([0, 1, 1, 2]))
	check(due.is_empty(), "nothing before the end")
	check(_until(Phase.OVER, 6.0), "the trick ends")
	check_equal(flow.tricks.rights_of(0), PackedByteArray([3, 2, 1, 0]), "the rounds each had right")
	check_equal(due, [[ROOM, &"magician", 1, PackedInt32Array([0, 15, 5, 1]), 4]], "a pick for three, coins for two and one, and one from behind the ear for none")
	check(flow.life.has(ROOM, RoomLife.CLEARED), "his room is cleared")
	_ticks(120)
	check_equal(due.size(), 1, "paid once")


## A wizard gone for a moment (the Glimmer Cape) has not left: what it had right stays.
func test_a_vanish_keeps_the_rounds_already_right() -> void:
	_begin(1)
	_play(PackedInt32Array([0]))
	check_equal(int(flow.tricks.rights_of(0)[0]), 1, "one right")
	var move := FadeMove.new()
	check(_wizard(0).fade.start(move), "it vanishes")
	_ticks(ceili(move.out_seconds / DT) + 2)
	check(_wizard(0).is_gone(), "and is gone")
	check_equal(int(flow.tricks.rights_of(0)[0]), 1, "with its round still right")


## Who stood before a hat but stepped off before the hats lift did not play, so gets no coin.
func test_stepping_off_before_the_end_is_no_pick() -> void:
	_begin(2)
	check(_until(Phase.PICK, 20.0), "the pick comes")
	_put(1, TrickLook.pick_spot(0))
	_ticks(10)
	_play(PackedInt32Array([0, TrickLook.NONE]))
	check_equal(flow.tricks.played_of(0), PackedByteArray([1, 0, 0, 0]), "one played")


func test_nobody_picking_ends_the_trick() -> void:
	_begin(1)
	_play(PackedInt32Array([TrickLook.NONE]))
	check(_until(Phase.OVER, rules.reveal_seconds + rules.finale_seconds + 0.1), "an idle player ends it after one round")
	check_equal(due, [[ROOM, &"magician", 0, PackedInt32Array([0, 0, 0, 0]), 4]], "with nothing won")


func test_a_pick_is_over_at_once_when_all_who_stand_there_have_chosen() -> void:
	_begin(3)
	check(_until(Phase.PICK, 20.0), "the pick comes")
	# One downed (too far off to be helped up), one in the nave: neither is waited for.
	_put(1, Vector2(90.0, 141.0))
	_wizard(1).set_down(true)
	Actor.set_local_place_of(_wizard(2), flow.biome.room_rect(NAVE).get_center())
	_put(0, TrickLook.pick_spot(0))
	check(_until(Phase.REVEAL, rules.pick_least + 0.1), "the one who stands there is enough")
	_wizard(1).set_down(false)


func test_moving_to_another_hat_gives_a_whole_second_again() -> void:
	_begin(1)
	check(_until(Phase.PICK, 20.0), "the pick comes")
	_put(0, TrickLook.pick_spot(0))
	_ticks(floori((rules.pick_least - 0.1) / DT))
	_put(0, TrickLook.pick_spot(2))
	_ticks(floori(rules.settle_seconds * 0.8 / DT))
	check_equal(int(flow.tricks.phases[0]), Phase.PICK, "a change of mind is not cut short")
	check(_until(Phase.REVEAL, 0.5), "and then it is over")


func test_nobody_waits_for_who_is_elsewhere_or_walked_off() -> void:
	_start(3)
	Actor.set_local_place_of(_wizard(1), flow.biome.room_rect(NAVE).get_center())
	_put(0, TrickLook.PLACES[TrickLook.MIDDLE])
	check(_until(Phase.ROLL, 2.0), "he starts")
	check(_until(Phase.HIDE, rules.roll_seconds + 0.1), "the drum roll waits for nobody")
	check(_until(Phase.PICK, 20.0), "the pick comes")
	# One of them walked off to the room's side.
	_put(2, Vector2(-190.0, 60.0))
	_put(0, TrickLook.pick_spot(0))
	check(_until(Phase.REVEAL, rules.pick_least + 0.1), "who is before a hat is enough")


## Four side by side before one hat all pick it, each clear of the others, and none has the hat over them.
func test_four_fit_before_one_hat() -> void:
	_begin(4)
	check(_until(Phase.PICK, 20.0), "the pick comes")
	for seat in 4:
		_put(seat, TrickLook.pick_spot(0) + Vector2(-21.0 + seat * 14.0, 0.0))
	_ticks(2)
	check_equal(flow.tricks.picks, PackedInt32Array([0, 0, 0, 0]), "all at the one hat")
	_put(0, TrickLook.PLACES[0])
	_ticks(2)
	check_equal(flow.tricks.picks[0], TrickLook.NONE, "under the hat itself picks nothing")


func test_everybody_leaving_ends_it_by_itself() -> void:
	_begin(1)
	Actor.set_local_place_of(_wizard(0), flow.biome.room_rect(NAVE).get_center())
	check(_until(Phase.OVER, 40.0), "it plays out with nobody there")
	check(not flow.life.has(ROOM, RoomLife.SEALED), "his room was never sealed")


func test_the_party_may_pass_him_by_but_not_leave_in_the_middle() -> void:
	_start(1)
	check(flow.tricks.is_waiting(ROOM), "waiting: a chamber's doors are lit")
	_ticks(600)
	check_equal(int(flow.tricks.phases[0]), Phase.WAITING, "nothing starts by itself")
	_put(0, TrickLook.PLACES[TrickLook.MIDDLE])
	_until(Phase.ROLL, 2.0)
	check(not flow.tricks.is_waiting(ROOM) and flow.tricks.is_playing(ROOM), "played: they are dark")


## His stage is solid, and every hat is reached.
func test_the_stage_is_solid_and_every_hat_is_free() -> void:
	_start(1)
	var grid: RoomGrid = root.get_node("Projectiles").call(&"grid") as RoomGrid
	var middle: Vector2 = flow.tricks.middle_of(0)
	check(grid.circle_blocked(flow.tricks.stage_of(0).get_center(), 4.0), "nobody walks behind the curtain")
	for place in TrickLook.HATS:
		check(not grid.circle_blocked(middle + TrickLook.PLACES[place], 6.0), "hat %d's place is floor" % place)
		for corner: Vector2 in [Vector2(-22.0, -14.0), Vector2(22.0, -14.0), Vector2(-22.0, 14.0), Vector2(22.0, 14.0)]:
			check(not grid.circle_blocked(middle + TrickLook.pick_spot(place) + corner, 6.0), "and where one stands to pick it")
