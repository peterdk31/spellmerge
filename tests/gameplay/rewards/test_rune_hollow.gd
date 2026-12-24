extends "res://tests/support/suite.gd"
## The Rune Hollow's shrine (meta progression MP5c, docs/milestones/meta-progression.md, "Where it comes
## from", 1; gameplay/rewards/rune_shrines.gd): a clear of a kind with `dust` (Flow's `room_dust_due`
## before its `room_rewards_due`) gives each seat its own pick at one shrine, two power rewards from the
## kind's table and a pile of Runedust (the kind's 20, grown by half a biome deeper, times the party's
## factor); the pile taken is the save's (`dust_taken`) and makes the seat's next one 25% bigger, to
## × 2, even one waiting; a power pick keeps the streak; a reroll keeps the pile; a dev run offers none;
## the shrine is said standing with the seats whose pick waits there, and gone with its world, its picks
## then waiting (rule 4); all through a snapshot.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const EventsScript := preload("res://core/events/events.gd")

## Where the seats' reward spots lie (their middle is the shrine's place).
const SPOTS: PackedVector2Array = [Vector2(-60, 48), Vector2(-36, 48), Vector2(36, 48), Vector2(60, 48)]
const SHRINE_AT: Vector2 = Vector2(0, 48)
const PILE: StringName = MetaRules.PILE_KIND

var _world: Fixture
var _rewards: RewardsScript
## Every dust_taken [seat, amount], rune_shrine_changed [room, at, waiting, shown] and
## reward_item_changed offer number said.
var _taken: Array = []
var _shrines: Array = []
var _chests: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(5)
	root.add_child(_rewards)
	_taken.clear()
	_shrines.clear()
	_chests.clear()
	_world.bus.dust_taken.connect(func(seat: int, amount: int) -> void: _taken.append([seat, amount]))
	_world.bus.rune_shrine_changed.connect(func(room: int, at: Vector2, waiting: int, shown: bool) -> void: _shrines.append([room, at, waiting, shown]))
	_world.bus.reward_item_changed.connect(func(_player: int, offer: int, _at: Vector2, _lying: bool, _tier: int, _table: StringName) -> void: _chests.append(offer))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


## `count` wizards standing in the room `room` (seat order), funded by a first step.
func _party(count: int, room: int = 3) -> Array[Actor]:
	var bodies: Array[Actor] = []
	for seat in count:
		var body: Actor = _world.wizard(seat, SHRINE_AT + Vector2(200 + 40 * seat, 0))
		body.room = room
		bodies.append(body)
	_tick()
	return bodies


## Room `room`, a Rune Hollow `deeper` biomes into the world, is cleared (as Flow says it) and rolled.
func _hollow(room: int, deeper: int = 0, spots: PackedVector2Array = SPOTS) -> void:
	_world.bus.room_cleared.emit(&"arena_10", room)
	_world.bus.room_dust_due.emit(room, 20, deeper)
	_world.bus.room_rewards_due.emit(room, &"rune_hollow", spots)
	_tick()


## Seat `seat`'s offers waiting, each as a list of [kind, count].
func _offers(seat: int) -> Array:
	var out: Array = []
	for offer: Dictionary in _rewards.waiting_of(seat):
		var row: Array = []
		for choice: Dictionary in offer["choices"]:
			row.append([choice["kind"], choice["count"]])
		out.append(row)
	return out


## Seat `seat`'s offer numbers waiting, oldest first.
func _numbers(seat: int) -> Array[int]:
	var out: Array[int] = []
	for offer: Dictionary in _rewards.waiting_of(seat):
		out.append(int(offer["offer"]))
	return out


## The pile in a row of [kind, count] choices ([] for none), and its index (-1: none).
func _pile_in(row: Array) -> Array:
	for choice: Array in row:
		if choice[0] == PILE:
			return choice
	return []


func _pile_index(seat: int) -> int:
	var row: Array = _offers(seat)[0]
	for at in row.size():
		if row[at][0] == PILE:
			return at
	return -1


## Seat `seat`'s wizard is in room `room` now.
func _wizard_to(seat: int, room: int) -> void:
	(_world.table.node_of(_world.table.home_of_seat(seat)) as Actor).room = room


func _pick(seat: int, offer: int, choice: int) -> void:
	_world.bus.reward_pick_requested.emit(seat, offer, choice)
	_tick()


func test_a_hollow_gives_each_seat_two_power_rewards_and_a_pile_at_one_shrine() -> void:
	_party(2)
	_hollow(3)
	for seat in 2:
		var offers: Array = _offers(seat)
		check_equal(offers.size(), 1, "seat %d: one pick" % seat)
		if offers.size() != 1:
			continue
		var row: Array = offers[0]
		check_equal(row.size(), 3, "seat %d: two power rewards and a pile" % seat)
		check_equal(_pile_in(row), [PILE, 20], "seat %d: the pile, 20 for each of two players (two piles' worth shared)" % seat)
		for choice in 3:
			if row[choice][0] == PILE:
				continue
			check([ItemKinds.CARD, ItemKinds.RELIC, ItemKinds.STAFF, ItemKinds.SIGIL].has(row[choice][0]), "seat %d: choice %d is power (%s)" % [seat, choice, row[choice][0]])
	check_equal(_shrines, [[3, SHRINE_AT, 0b11, true]], "one shrine, where the reward spots meet, both seats' picks waiting at it")
	check(_chests.is_empty(), "no chest is said: its look is the shrine's")
	check_equal(_rewards.rewards_left()[3], 1, "the room holds rewards to take")
	var view: Dictionary = (_rewards.waiting_of(0)[0]["choices"] as Array)[_pile_index(0)]
	check_equal(view["name"], "20 Runedust", "the pile's name")
	check(String(view["description"]) != "", "the pile says what it is")


func test_the_pile_grows_deeper_and_with_fewer_players() -> void:
	_party(1)
	_hollow(3, 1)
	check_equal(_pile_in(_offers(0)[0]), [PILE, 60], "alone a biome deeper: 20 grown to 30, then × 2")
	var rules := MetaRules.new()
	check_equal(RuneShrines.pile_for(rules, 30, 0, 4), 15, "four players: half each")
	check_equal(RuneShrines.pile_for(rules, 20, 7500, 3), 23, "the pacts' scale, then the party's, each floored")


func test_taking_the_pile_is_the_save_s_and_grows_the_seat_s_streak() -> void:
	_party(2)
	_hollow(3)
	_pick(0, _numbers(0)[0], _pile_index(0))
	check_equal(_taken, [[0, 20]], "the pile taken is told (Progression makes it the save's)")
	check_equal(_shrines.back(), [3, SHRINE_AT, 0b10, true], "seat 0's pick gone from the shrine; seat 1's still waits")
	_pick(1, _numbers(1)[0], 1 if _pile_index(1) == 0 else 0)
	check_equal(_taken, [[0, 20]], "a power pick takes no dust")
	check_equal(_shrines.back(), [3, SHRINE_AT, 0, true], "every pick taken: a spent shrine, still standing")
	check_equal(_rewards.shrines.taken, PackedInt32Array([1, 0, 0, 0]), "only the pile grows a streak")
	_hollow(5)
	check_equal(_pile_in(_offers(0)[0]), [PILE, 25], "seat 0's next pile is 25% bigger")
	check_equal(_pile_in(_offers(1)[0]), [PILE, 20], "seat 1's, which took power, is not")


func test_a_waiting_pile_grows_as_another_is_taken_and_the_streak_stops_at_double() -> void:
	_party(1)
	for room: int in [3, 4, 5, 6, 7, 8]:
		_hollow(room)
	check_equal(_offers(0).size(), 6, "six picks waiting")
	var amounts: Array = []
	for i in 6:
		var number: int = _numbers(0)[0]
		amounts.append(_pile_in(_offers(0)[0])[1])
		_pick(0, number, _pile_index(0))
	check_equal(amounts, [40, 50, 60, 70, 80, 80], "each pile taken makes the next 25% bigger, even one rolled before; at most × 2")
	check_equal(_taken.size(), 6, "each told")


func test_a_reroll_rolls_the_power_again_and_keeps_the_pile() -> void:
	var bodies: Array[Actor] = _party(1)
	check_equal(bodies[0].inventory.count_of(RewardsScript.COIN_BAG, RerollBase.REWARD), 1, "a reward reroll held")
	_hollow(3)
	var before: Array = _offers(0)[0]
	_world.bus.reward_reroll_requested.emit(0, _numbers(0)[0])
	_tick()
	var after: Array = _offers(0)[0]
	check_equal(bodies[0].inventory.count_of(RewardsScript.COIN_BAG, RerollBase.REWARD), 0, "the reroll spent")
	check_equal(after.size(), 3, "still two power rewards and the pile")
	var slot: int = before.find(_pile_in(before))
	check_equal(after[slot], before[slot], "the pile is no roll: it stays, in its slot")
	for choice in 3:
		check(choice == slot or after[choice][0] != PILE, "the power rolled anew")


func test_a_dev_run_offers_only_power() -> void:
	var bodies: Array[Actor] = _party(1)
	_hollow(3)
	check_equal(_offers(0)[0].size(), 3, "a pile before the mark")
	_world.bus.dev_run_marked.emit()
	check_equal(_offers(0)[0].size(), 2, "the mark takes the waiting pile away, the power stays")
	bodies[0].room = 4
	_hollow(4)
	var row: Array = _offers(0)[1]
	check_equal(row.size(), 2, "a dev run's shrine offers its power rewards alone")
	check(not row.has([PILE, 40]), "no pile")
	check_equal(_shrines.back(), [4, SHRINE_AT, 0b1, true], "its shrine still stands")


func test_its_world_going_leaves_the_picks_waiting() -> void:
	_party(1)
	_hollow(3)
	_world.bus.room_entered.emit(&"next", EventsScript.FIRST_ROOM)
	check_equal(_shrines.back(), [3, Vector2.ZERO, 0, false], "the shrine goes with its world")
	check_equal(_rewards.shrines.rooms.size(), 0, "no shrine stands")
	var waiting: Array[Dictionary] = _rewards.waiting_of(0)
	check(waiting.size() == 1 and not bool(waiting[0]["lying"]), "the pick waits on the corner panel, lying nowhere (rule 4)")
	_pick(0, _numbers(0)[0], _pile_index(0))
	check_equal(_taken, [[0, 40]], "and is taken from there")


func test_a_seat_away_finds_its_pick_waiting() -> void:
	var bodies: Array[Actor] = _party(2)
	bodies[1].room = 9
	_hollow(3)
	var waiting: Array[Dictionary] = _rewards.waiting_of(1)
	check(waiting.size() == 1 and not bool(waiting[0]["lying"]), "the seat away has its pick waiting")
	check_equal(_shrines.back(), [3, SHRINE_AT, 0b1, true], "only the seat there waits at the shrine")


func test_a_chest_room_is_still_a_chest() -> void:
	_party(1)
	_world.bus.room_rewards_due.emit(3, &"challenge", SPOTS)
	_tick()
	check(_shrines.is_empty(), "no shrine without its dust")
	check_equal(_chests.size(), 1, "a chest lies")
	check(not _offers(0)[0].has([PILE, 40]), "no pile")


func test_the_shrines_and_streaks_go_through_a_snapshot() -> void:
	_party(1)
	var areas: Dictionary = {"Rewards": _rewards, "Actors": _world.table}
	_hollow(3)
	var snapshot: Snapshot = Snapshot.take(areas)
	_pick(0, _numbers(0)[0], _pile_index(0))
	check_equal(_rewards.shrines.taken[0], 1, "a pile taken")
	_hollow(4)
	check_equal(_rewards.shrines.slot_rolls[0], 2, "a second slot rolled")
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	_shrines.clear()
	_rewards.rebuild_derived()
	check_equal(_rewards.shrines.taken[0], 0, "the streak is state")
	check_equal(_rewards.shrines.slot_rolls[0], 1, "the pile slots' count is state (MP5d)")
	check(_shrines.has([3, SHRINE_AT, 0b1, true]), "the shrine is said again, its pick waiting")
	_pick(0, _numbers(0)[0], _pile_index(0))
	check_equal(_taken.back(), [0, 40], "the pick again, the same pile")


func test_a_kind_s_dust_is_checked() -> void:
	var kind := RoomKind.new()
	kind.id = &"bad"
	kind.dust = 10
	check(not kind.problems().is_empty(), "a shrine's dust with no table for its power")
	kind.rewards = &"rune_hollow"
	check(kind.problems().is_empty(), "with its table: sound")
	var table := RewardTable.new()
	table.id = &"bad"
	table.choices = -1
	check(not table.problems().is_empty(), "a table's choices below 0")
	check_equal(RuneShrines.place_of(PackedVector2Array()), Vector2.INF, "no spots: no place")


## The pile's two steps (the party's at the roll, the streak as it is shown and taken) are the meta
## rules' one shrine pile, floor for floor.
func test_the_two_steps_are_the_rules_shrine_pile() -> void:
	var rules := MetaRules.new()
	var shrines := RuneShrines.new()
	for taken in 6:
		for players in range(1, 5):
			for shares: int in [0, 2500, 7500]:
				for base: int in [20, 30, 45]:
					check_equal(shrines.shown_pile(rules, 0, RuneShrines.pile_for(rules, base, shares, players)), rules.shrine_pile(base, shares, players, taken), "base %d, shares %d, %d players, %d taken" % [base, shares, players, taken])
		shrines.took(0)


## A Hollow's clear that rolls nothing (no table) leaves no pile due: a later chest of its number is
## a chest.
func test_a_clear_rolling_nothing_leaves_no_pile_due() -> void:
	_party(1)
	_world.bus.room_dust_due.emit(3, 20, 0)
	_world.bus.room_rewards_due.emit(3, &"no_such_table", SPOTS)
	_tick()
	check(_rewards.shrines.due_rooms.is_empty(), "no pile due")
	_world.bus.room_rewards_due.emit(3, &"challenge", SPOTS)
	_tick()
	check(_shrines.is_empty() and _chests.size() == 1, "a chest, no shrine")


## A pocket world closed with a shrine standing in it: the shrine goes, its pick waits.
func test_a_pocket_closed_takes_its_shrine_and_keeps_the_pick() -> void:
	_party(1)
	_hollow(3)
	_world.bus.pocket_closed.emit(-1, Rect2(-100, 0, 200, 100))
	check_equal(_shrines.back(), [3, Vector2.ZERO, 0, false], "the shrine goes")
	var waiting: Array[Dictionary] = _rewards.waiting_of(0)
	check(waiting.size() == 1 and not bool(waiting[0]["lying"]), "the pick waits")


## A chamber run's party leaves a room for good (docs/milestones/chamber-runs.md, CH1e): the shrine goes and
## its pick waits, a chest there too; another room's lies on.
func test_a_chamber_left_takes_its_shrine_and_keeps_the_pick() -> void:
	_party(1)
	_hollow(3)
	_world.bus.room_rewards_due.emit(3, &"treasure", SPOTS)
	_tick()
	_wizard_to(0, 4)
	_world.bus.room_rewards_due.emit(4, &"treasure", SPOTS)
	_tick()
	_world.bus.chamber_left.emit(3)
	check_equal(_shrines.back(), [3, Vector2.ZERO, 0, false], "the shrine goes")
	var lying: Array = _rewards.waiting_of(0).map(func(offer: Dictionary) -> bool: return offer["lying"])
	check_equal(lying, [false, false, true], "the pick and the chest wait; the other room's chest lies")


## A clear not yet rolled as the party leaves its room: rolled at the next step, waiting.
func test_a_clear_due_in_a_chamber_left_waits() -> void:
	_party(1)
	_world.bus.room_rewards_due.emit(3, &"treasure", SPOTS)
	_world.bus.chamber_left.emit(3)
	_tick()
	var waiting: Array[Dictionary] = _rewards.waiting_of(0)
	check(waiting.size() == 1 and not bool(waiting[0]["lying"]), "rolled, and it waits")


## MP5d (the owner, 2026-12-16: "I think this should inheritly just be random"): the pile is always
## offered, in a slot rolled with the run's chance for each seat (counted), every slot coming up; the
## same seed rolls the same slots.
func test_the_pile_takes_a_rolled_slot_among_the_choices() -> void:
	_party(2)
	var slots: Array[int] = []
	for room in range(3, 15):
		_hollow(room)
	for seat in 2:
		for offer: Dictionary in _rewards.waiting_of(seat):
			var choices: Array = offer["choices"]
			var at: int = -1
			for i in choices.size():
				if choices[i]["kind"] == PILE:
					check_equal(at, -1, "one pile an offer")
					at = i
			check(at >= 0, "the pile is always offered")
			slots.append(at)
	for slot in 3:
		check(slots.has(slot), "slot %d comes up (%s)" % [slot, slots])
	check_equal(_rewards.shrines.slot_rolls, PackedInt32Array([12, 12, 0, 0]), "a roll a seat's offer, counted")
	var first := RuneShrines.new()
	var again := RuneShrines.new()
	var sim_a: Sim = Sim.seeded(5)
	var sim_b: Sim = Sim.seeded(5)
	var rolled_a: Array[int] = []
	var rolled_b: Array[int] = []
	for i in 8:
		rolled_a.append(first.pile_slot(sim_a, 1, 2))
		rolled_b.append(again.pile_slot(sim_b, 1, 2))
	check_equal(rolled_a, rolled_b, "the same seed, the same slots")
