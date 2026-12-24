extends "res://tests/support/suite.gd"
## What a chamber run's move from room to room carries, and who joins it midway (docs/milestones/
## chamber-runs.md, CH1e): an offer not yet picked waits, a possession ends and its foe stays behind, a
## wizard's souls come along, a seat that joins past the start room comes in with the next move. On the real autoloads with a hand-made
## map (tests/support/hand_made_chambers.gd). The vote and the move themselves: test_chamber_doors.gd.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const CoopScript := preload("res://gameplay/coop/coop.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const SOULS: SigilBase = preload("res://content/sigils/staff_souls/staff_souls.tres")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const IMP: StringName = &"ember_imp"
const NONE: int = ChamberDoors.NONE
## The start room's two doors, as test_chamber_doors.gd.
const TO_FIGHT: int = ChamberMaps.TO_FIGHT
const TO_SHOP: int = ChamberMaps.TO_SHOP

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var rewards: RewardsScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	rewards = root.get_node("Rewards") as RewardsScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _start(players: int, foes: Array[StringName] = [IMP]) -> void:
	var map: ChamberMap = ChamberMaps.forked()
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, ChamberMaps.fights(map, foes)), "the chamber run starts")
	# Every run of this file rolls the same (a run's own seed is a new one each time).
	tick.sim.run_seed = 7
	_ticks(2)


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _doors() -> ChamberDoors:
	return flow.chamber_doors


func _at(seat: int, door: int) -> void:
	_wizard(seat).set_place(_doors().zone_of(door).get_center())


## Ticks until the party's room is `room`, `most` at most.
func _until_in(room: int, most: int = 3 * SECOND) -> void:
	for _n in most:
		if _doors().room == room:
			return
		tick.run(DT)
	check_equal(_doors().room, room, "the party came to the room")


func _until_chosen() -> void:
	for _n in 10 * SECOND:
		if _doors().chosen != NONE:
			return
		tick.run(DT)
	check(false, "the vote chose a door")


## The party of `players` in the fight's room, its foes standing.
func _in_the_fight(players: int, foes: Array[StringName] = [IMP]) -> Array[Actor]:
	_start(players, foes)
	for seat in players:
		_at(seat, TO_FIGHT)
	_until_in(ChamberMaps.FIGHT)
	_ticks(SECOND)
	flow.stand_all_now()
	var out: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		(enemy as Actor).spawn(0.0, &"")
		out.append(enemy as Actor)
	check_equal(out.size(), foes.size(), "its foes stand")
	# Nobody is hurt while a test looks at who drives whom.
	for seat in players:
		_wizard(seat).health.hold(true)
	return out


func _beat() -> void:
	flow.stand_all_now()
	for enemy: Node in flow.get(&"_enemies").duplicate():
		if is_instance_valid(enemy):
			(enemy as Actor).die(-1)
	_ticks(3)


func _down(seat: int) -> void:
	_wizard(seat).health.take(_wizard(seat).health.health + 100.0)
	_ticks(1)
	while tick.sim.hold_left > 0:
		_ticks(1)
	check(_wizard(seat).is_downed(), "downed")


## True when seat `seat`'s wizard stands beside room `room`'s entrance.
func _beside_the_entrance(seat: int, room: int) -> bool:
	var entrance: Vector2 = flow.biome.socket_point(room, (flow.biome.map as ChamberMap).entrance_of(room))
	return _wizard(seat) != null and _wizard(seat).room == room and _wizard(seat).local_place().distance_to(entrance) < 100.0


## Room `room`'s clear rewards every seat from the treasure table, a chest each in the room's middle.
func _reward(room: int) -> void:
	var spots := PackedVector2Array()
	for seat in 4:
		spots.append(flow.biome.room_rect(room).get_center() + Vector2(24.0 * seat, 0.0))
	events.room_rewards_due.emit(room, &"treasure", spots)
	_ticks(1)


# --- Rewards ------------------------------------------------------------------------------------

func test_an_offer_left_in_a_room_waits_for_its_player() -> void:
	_start(2)
	_reward(ChamberMaps.START)
	var offer: Dictionary = rewards.waiting_of(0)[0]
	check(offer["lying"], "a chest each in the room")
	_wizard(0).set_place(flow.biome.room_rect(ChamberMaps.START).get_center())
	_ticks(1)
	var near: Array[int] = []
	var hear := func(seat: int, number: int, _where: Vector2) -> void:
		if seat == 0:
			near.append(number)
	events.reward_near_changed.connect(hear)
	# Seat 1 picks the door; seat 0 still stands at its chest.
	_at(1, TO_SHOP)
	_until_in(ChamberMaps.SHOP, 10 * SECOND)
	events.reward_near_changed.disconnect(hear)
	for seat in 2:
		check_equal(rewards.waiting_of(seat).size(), 1, "seat %d keeps its offer" % seat)
		check(not rewards.waiting_of(seat)[0]["lying"], "which waits on its panel")
	check_equal(rewards.waiting_of(0)[0]["choices"], offer["choices"], "with the same choices")
	check_equal(near, [-1] as Array[int], "no longer in reach")
	check_equal(rewards.rewards_left().count(1), 0, "no room behind says it holds a reward")
	_ticks(SECOND)
	events.reward_pick_requested.emit(0, offer["offer"], 0)
	_ticks(1)
	check(rewards.waiting_of(0).is_empty(), "and is picked in the next room")
	check_equal(rewards.waiting_of(1).size(), 1, "the other's still waits")


func test_a_player_away_finds_the_offer_it_left() -> void:
	_start(2)
	_reward(ChamberMaps.START)
	input.leave(1)
	_ticks(1)
	_at(0, TO_SHOP)
	_until_in(ChamberMaps.SHOP)
	check_equal(rewards.waiting_of(1).size(), 1, "kept for its return")
	check(not rewards.waiting_of(1)[0]["lying"], "waiting, as it could never walk back to it")


# --- Possession -----------------------------------------------------------------------------------

func test_a_possessed_foe_is_left_behind_under_its_own_ai() -> void:
	var foe: Actor = _in_the_fight(1)[0]
	var own: ActorController = foe.controller
	check(Possession.begin(_wizard(0), foe, 1000.0) != null, "possessed")
	_ticks(2)
	check(flow.life.has(ChamberMaps.FIGHT, RoomLife.CLEARED), "no foe left to beat: cleared")
	check(_wizard(0).controller == null, "its own body stands empty")
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_wizard(0).controller == _wizard(0).home_controller, "the seat is back in its own body")
	check(_wizard(0).home_controller.possessions.is_empty(), "and possesses nobody")
	check(_beside_the_entrance(0, ChamberMaps.BOSS), "in the next room")
	check(is_instance_valid(foe) and foe.room == ChamberMaps.FIGHT, "the foe stays in the room left")
	check(foe.possessed_by == null and foe.controller == own, "under its own AI")
	_ticks(1)
	check(flow.actors.is_dormant(foe.id), "it rests at once")
	check(not flow.biome.is_laid(ChamberMaps.FIGHT) and not flow.life.is_awake(ChamberMaps.FIGHT), "and keeps the room neither laid nor awake")
	var id: int = foe.id
	var kept := Snapshot.take(tick.state_areas(), root)
	check_equal(kept.problems, PackedStringArray(), "a snapshot holds it")
	_ticks(SECOND)
	var after: int = SimHash.whole(SimHash.areas(tick.state_areas()))
	check_equal(kept.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	_ticks(SECOND)
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas())), after, "and it plays on the same")
	check(flow.actors.is_dormant(id), "the foe still at rest")


func test_every_foe_possessed_is_let_go() -> void:
	var foes: Array[Actor] = _in_the_fight(1, [IMP, IMP] as Array[StringName])
	var own: Array[ActorController] = [foes[0].controller, foes[1].controller]
	for foe in foes:
		check(Possession.begin(_wizard(0), foe, 1000.0) != null, "possessed")
	check(foes[1].controller is PuppetController, "the second by a puppet")
	# A puppet has no seat, so the second foe holds the room's clear: cleared by hand.
	flow.call(&"_clear_biome_room", ChamberMaps.FIGHT)
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_wizard(0).controller == _wizard(0).home_controller, "back in its own body")
	for n in 2:
		check(foes[n].possessed_by == null and foes[n].controller == own[n], "foe %d under its own AI" % n)
		check_equal(foes[n].room, ChamberMaps.FIGHT, "left behind")


func test_players_possessing_each_other_and_a_foe_all_come_home() -> void:
	var foe: Actor = _in_the_fight(3)[0]
	# Seat 1 drives the foe; seat 0 drives seat 1's body, left empty; the foe's caster then takes seat 2's.
	check(Possession.begin(_wizard(1), foe, 1000.0) != null, "seat 1 in the foe")
	check(Possession.begin(_wizard(0), _wizard(1), 1000.0) != null, "seat 0 in seat 1's body")
	check(Possession.begin(foe, _wizard(2), 1000.0) != null, "seat 2's body held through the foe")
	_ticks(2)
	flow.call(&"_clear_biome_room", ChamberMaps.FIGHT)
	for seat in 3:
		_at(seat, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	for seat in 3:
		var wizard: Actor = _wizard(seat)
		check(wizard.controller == wizard.home_controller and wizard.possessed_by == null, "seat %d drives its own body" % seat)
		check(_beside_the_entrance(seat, ChamberMaps.BOSS), "seat %d in the next room" % seat)
	check_equal(foe.room, ChamberMaps.FIGHT, "the foe left behind")


func test_a_downed_wizard_driving_a_foe_comes_along_downed() -> void:
	var foe: Actor = _in_the_fight(2)[0]
	check(Possession.begin(_wizard(1), foe, 1000.0) != null, "possessed")
	_wizard(1).health.hold(false)
	_down(1)
	_ticks(1)
	check(foe.controller == _wizard(1).home_controller, "its seat still in the foe")
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_wizard(1).is_downed(), "still down")
	check(_wizard(1).controller == _wizard(1).home_controller, "its seat back in it")
	check(_beside_the_entrance(1, ChamberMaps.BOSS), "carried along")
	check(foe.room == ChamberMaps.FIGHT and foe.possessed_by == null, "the foe left behind")


# --- Souls ------------------------------------------------------------------------------------------

func test_a_wizards_soul_comes_along_awake() -> void:
	_start(1)
	var inventory: Inventory = _wizard(0).inventory
	inventory.add(ItemStack.of(ItemKinds.SIGIL, SOULS.id, 1))
	check_equal(inventory.put_sigil(0, SOULS.id), Inventory.Refusal.NONE, "the sigil on its staff")
	_ticks(3 * SECOND)
	var entities := root.get_node("Entities") as EntitiesScript
	var souls: Array[Actor] = entities.souls_of(_wizard(0).id)
	check_equal(souls.size(), 1, "a soul out")
	if souls.is_empty():
		return
	_at(0, TO_FIGHT)
	_until_in(ChamberMaps.FIGHT)
	for _n in 5:
		_ticks(1)
		check(not flow.actors.is_dormant(souls[0].id) and souls[0].is_inside_tree(), "awake")
		check_equal(souls[0].room, ChamberMaps.FIGHT, "in the next room")
	check(souls[0].place().distance_to(_wizard(0).place()) < 100.0, "by its holder")


# --- Joining ----------------------------------------------------------------------------------------

func test_a_seat_joining_past_the_start_room_arrives_with_the_next_move() -> void:
	var told: Array = []
	var hear := func(seat: int, held: bool, next_room: bool) -> void: told.append([seat, held, next_room])
	_start(1)
	events.join_held.connect(hear)
	_at(0, TO_FIGHT)
	_until_in(ChamberMaps.FIGHT)
	# Before the party stands in it: the room is not entered yet, but the start room is behind.
	check(not flow.life.has(ChamberMaps.FIGHT, RoomLife.ENTERED), "still materializing")
	input.add_virtual_device(1)
	_ticks(SECOND)
	check(_wizard(1) == null and flow.joins.is_held(1), "a seat joining in a fight waits")
	check_equal(told, [[1, true, true]], "told it comes in with the next room")
	_beat()
	_ticks(SECOND)
	check(_wizard(1) == null, "and still as the room is cleared")
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_beside_the_entrance(1, ChamberMaps.BOSS), "it arrives beside the party")
	check(_wizard(1).is_spawning(), "materializing as they do")
	check_equal(told.back(), [1, false, false], "and waits no more")
	events.join_held.disconnect(hear)
	_ticks(SECOND)
	check(_wizard(1).is_present(), "it plays")
	_wizard(0).health.hold(false)
	_down(0)
	_wizard(0).set_place(_wizard(1).place() + Vector2(12.0, 0.0))
	_ticks(5)
	check(Downed.of(_wizard(0)).revive_progress() > 0.0, "and revives, as any teammate")


func test_a_seat_joining_in_the_start_room_plays_at_once_even_in_the_dark() -> void:
	_start(1)
	_at(0, TO_FIGHT)
	_ticks(SECOND / 2)
	input.add_virtual_device(1)
	_ticks(1)
	check(_wizard(1) != null and _wizard(1).room == ChamberMaps.START, "during the count: in the start room")
	_at(1, TO_FIGHT)
	_until_chosen()
	_ticks(2)
	input.add_virtual_device(2)
	_ticks(1)
	check(_wizard(2) != null and _doors().room == ChamberMaps.START, "in the dark too")
	_until_in(ChamberMaps.FIGHT, SECOND)
	for seat in 3:
		check(_beside_the_entrance(seat, ChamberMaps.FIGHT), "seat %d went along" % seat)


func test_a_seat_joining_in_the_dark_arrives_with_that_move() -> void:
	_in_the_fight(1)
	_beat()
	_at(0, ChamberMaps.FIGHT_ON)
	_until_chosen()
	_ticks(3)
	input.add_virtual_device(1)
	_ticks(1)
	check(flow.joins.is_held(1), "held for a moment")
	_until_in(ChamberMaps.BOSS, SECOND)
	check(_beside_the_entrance(1, ChamberMaps.BOSS), "and arrives with the party")


func test_a_seat_joining_in_the_last_boss_room_waits_for_the_runs_end() -> void:
	_in_the_fight(1)
	_beat()
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	_ticks(SECOND)
	var told: Array = []
	var hear := func(seat: int, held: bool, next_room: bool) -> void: told.append([seat, held, next_room])
	events.join_held.connect(hear)
	input.add_virtual_device(1)
	_ticks(SECOND)
	events.join_held.disconnect(hear)
	check(_wizard(1) == null, "no move is to come")
	check_equal(told, [[1, true, false]], "told it joins after the run")


func test_a_returning_player_arrives_with_what_it_left_with() -> void:
	_in_the_fight(2)
	check(_wizard(1).inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "it holds two potions more")
	var left_with: PlayerLoadout = PlayerController.loadout_of(_wizard(1))
	input.leave(1)
	_ticks(2)
	input.add_virtual_device(1)
	_ticks(2)
	check(flow.joins.is_held(1), "it waits for the next move")
	_beat()
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_beside_the_entrance(1, ChamberMaps.BOSS), "back beside the party")
	check(PlayerController.loadout_of(_wizard(1)).equals(left_with), "holding what it left with")


func test_a_held_seat_that_leaves_does_not_arrive() -> void:
	_in_the_fight(1)
	input.add_virtual_device(1)
	_ticks(2)
	input.leave(1)
	_ticks(2)
	_beat()
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)
	check(_wizard(1) == null, "nobody came")


func test_a_seat_comes_in_at_once_when_nobody_is_left_playing() -> void:
	_in_the_fight(1)
	_beat()
	input.add_virtual_device(1)
	_ticks(2)
	check(flow.joins.is_held(1), "it waits for the party")
	input.leave(0)
	_ticks(2)
	check(_beside_the_entrance(1, ChamberMaps.FIGHT), "the party gone, it comes in where they were")
	input.leave(1)
	_ticks(PieceLaying.UNLAY_TICKS + SECOND)
	input.add_virtual_device(0)
	_ticks(SECOND)
	check(_beside_the_entrance(0, ChamberMaps.FIGHT), "and one joining an empty run does too")
	check(flow.biome.is_laid(ChamberMaps.FIGHT), "the room laid round it")
	check(_wizard(0).is_present(), "and plays")
	_at(0, ChamberMaps.FIGHT_ON)
	_until_in(ChamberMaps.BOSS)


# --- An unplugged gamepad --------------------------------------------------------------------------

func test_an_unplugged_gamepad_stops_the_count_and_the_move() -> void:
	_start(2)
	_at(0, TO_FIGHT)
	_at(1, TO_FIGHT)
	_ticks(SECOND / 2)
	var settled: float = _doors().settled
	events.pad_wait_requested.emit(1, 1)
	_ticks(3 * SECOND)
	check_equal(CoopScript.pad_waits(tick.sim), 1 << 1, "the game waits for its gamepad")
	check(_doors().room == ChamberMaps.START and _doors().settled <= settled + DT, "the count stands still")
	events.pad_wait_requested.emit(1, 0)
	_until_chosen()
	_ticks(2)
	events.pad_wait_requested.emit(1, 1)
	_ticks(SECOND)
	check_equal(_doors().room, ChamberMaps.START, "nor does the move go in the dark")
	# "Leave game" frees the seat: the rest go on.
	input.leave(1)
	_until_in(ChamberMaps.FIGHT)
	check(_beside_the_entrance(0, ChamberMaps.FIGHT), "the one still there arrives")
	check(_wizard(1) == null, "the one who left does not")


# --- State ------------------------------------------------------------------------------------------

func _hash_after(ticks: int) -> int:
	_ticks(ticks)
	return SimHash.whole(SimHash.areas(tick.state_areas()))


## A party with everything the move turns or carries: a foe possessed, a teammate down, an offer lying, a
## seat waiting to join. At the count's start.
func _laden() -> void:
	var foe: Actor = _in_the_fight(2)[0]
	check(Possession.begin(_wizard(0), foe, 1000.0) != null, "possessed")
	_ticks(2)
	_reward(ChamberMaps.FIGHT)
	_wizard(1).health.hold(false)
	_down(1)
	input.add_virtual_device(2)
	_ticks(1)
	check(flow.joins.is_held(2), "a seat waits")
	_at(0, ChamberMaps.FIGHT_ON)
	_ticks(SECOND / 2)


func test_a_snapshot_mid_count_and_mid_move_carries_the_same() -> void:
	_laden()
	check(_doors().left > 0.0 and _doors().chosen == NONE, "mid-count")
	var counting := Snapshot.take(tick.state_areas(), root)
	_until_chosen()
	_ticks(2)
	check_equal(_doors().room, ChamberMaps.FIGHT, "mid-move")
	var moving := Snapshot.take(tick.state_areas(), root)
	var end: int = _hash_after(90)
	check_equal(_doors().room, ChamberMaps.BOSS, "they went")
	check(moving.restore(tick.state_areas(), root).is_empty(), "restored to mid-move")
	check_equal(_hash_after(90), end, "the same state from mid-move")
	check(_wizard(2) != null and not rewards.waiting_of(0)[0]["lying"], "the seat joined, the offer waits")
	check(counting.restore(tick.state_areas(), root).is_empty(), "restored to mid-count")
	_until_chosen()
	check_equal(_hash_after(92), end, "the same state from mid-count")


func test_a_move_called_off_in_the_dark_holds_its_room_again() -> void:
	_start(1)
	_at(0, TO_FIGHT)
	for _n in 10 * SECOND:
		if _doors().ahead != NONE:
			break
		tick.run(DT)
	check_equal(_doors().ahead, ChamberMaps.FIGHT, "the next room may be laid")
	input.leave(0)
	_ticks(2)
	check(_doors().ahead == NONE and _doors().room == ChamberMaps.START, "nobody left: called off")
	check(flow.laying.is_held(ChamberMaps.FIGHT), "the next room is held again")
	var kept := Snapshot.take(tick.state_areas(), root)
	var end: int = _hash_after(30)
	check(kept.restore(tick.state_areas(), root).is_empty(), "restored")
	check_equal(_hash_after(30), end, "and plays on the same")


func test_the_same_move_twice_is_the_same() -> void:
	var hashes: Array[int] = []
	for _run in 2:
		_laden()
		_until_in(ChamberMaps.BOSS)
		hashes.append(_hash_after(SECOND))
		flow.stop_run()
		for seat in 4:
			input.leave(seat)
		tick.begin_run()
	check_equal(hashes[0], hashes[1], "the same state")
