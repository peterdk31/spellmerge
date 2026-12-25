extends "res://tests/support/suite.gd"
## A chamber run's doors, the vote at them and the move to the next room (docs/milestones/chamber-runs.md,
## CH1d; gameplay/flow/chamber_doors.gd), on the real autoloads with a hand-made map
## (tests/support/hand_made_chambers.gd: a start room, a fight or a shop, the boss's room).
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const IMP: StringName = &"ember_imp"
const NONE: int = ChamberDoors.NONE
const TO_FIGHT: int = ChamberMaps.TO_FIGHT
const TO_SHOP: int = ChamberMaps.TO_SHOP

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
## Each door told last, by its number: [area, way, kind, lit, seats]; and the counts told.
var told: Dictionary = {}
var counts: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	told.clear()
	counts.clear()
	events.chamber_door_shown.connect(_on_door)
	events.chamber_vote_shown.connect(_on_vote)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.chamber_door_shown.disconnect(_on_door)
	events.chamber_vote_shown.disconnect(_on_vote)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_door(door: int, area: Rect2, way: Vector2, kind: StringName, lit: bool, seats: int) -> void:
	if door < 0:
		told.clear()
	else:
		told[door] = [area, way, kind, lit, seats]


func _on_vote(door: int, share: float, held: bool) -> void:
	counts.append([door, share, held])


func _start(players: int, foes: Array[StringName] = [IMP], map: ChamberMap = null) -> ChamberMap:
	if map == null:
		map = ChamberMaps.forked()
	check_equal(ChamberMaps.problems(registry, map), PackedStringArray(), "the test's map has no problems")
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, ChamberMaps.fights(map, foes)), "the chamber run starts")
	# Every run of this file rolls the same (a run's own seed is a new one each time).
	tick.sim.run_seed = 7
	_ticks(2)
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _doors() -> ChamberDoors:
	return flow.chamber_doors


## Seat `seat`'s wizard onto door `door` (NONE: to its room's middle, at no door).
func _at(seat: int, door: int) -> void:
	var to: Vector2 = _doors().zone_of(door).get_center() if door != NONE else flow.biome.room_rect(_doors().room).get_center()
	_wizard(seat).set_place(to)


## Ticks until the party's room is `room`, `most` at most: how many it took.
func _until_in(room: int, most: int) -> int:
	for n in most:
		if _doors().room == room:
			return n
		tick.run(DT)
	check_equal(_doors().room, room, "the party came to the room")
	return most


## Every foe of the fight under way down.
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


func test_a_world_run_has_no_chamber_doors() -> void:
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, BiomeMaps.split(registry), fights), "the biome starts")
	_ticks(3)
	check(not _doors().is_on(), "off on any map but a chamber map")
	check_equal(_doors().clock, 0, "and never stepped")
	check(told.is_empty(), "nothing told")


func test_doors_light_once_the_room_is_cleared_and_show_what_lies_behind() -> void:
	var map: ChamberMap = _start(1)
	check_equal(told.size(), 2, "the start room's two doors are told, no other room's")
	check_equal([told[TO_FIGHT][2], told[TO_FIGHT][3]], [&"fight", true], "a room with no fight lights them as it is entered; the first shows a fight")
	check_equal(told[TO_SHOP][2], &"shop", "the second a shop")
	_at(0, TO_FIGHT)
	_until_in(ChamberMaps.FIGHT, 3 * SECOND)
	_ticks(SECOND)
	check(flow.life.has(ChamberMaps.FIGHT, RoomLife.SEALED), "its fight started and sealed")
	check_equal(told.keys(), [ChamberMaps.FIGHT_ON], "only the new room's door is told")
	check_equal(told[ChamberMaps.FIGHT_ON][3], false, "shut while the fight is on")
	_at(0, ChamberMaps.FIGHT_ON)
	_ticks(2 * SECOND)
	check_equal(_doors().room, ChamberMaps.FIGHT, "a shut door takes nobody on")
	check_equal(_doors().at_door[0], NONE, "nor counts who stands at it")
	_beat()
	check(told[ChamberMaps.FIGHT_ON][3], "lit as the room is cleared")
	_until_in(ChamberMaps.BOSS, 3 * SECOND)
	check_equal(map.leads_to(ChamberMaps.FIGHT), PackedInt32Array([ChamberMaps.BOSS]), "where its door leads")


func test_one_player_goes_after_the_short_count_and_arrives_at_the_entrance() -> void:
	var map: ChamberMap = _start(1)
	_at(0, TO_FIGHT)
	var took: int = _until_in(ChamberMaps.FIGHT, 3 * SECOND)
	check(took >= SECOND and took <= SECOND + 15, "after a second at the door and the short fade (%d ticks)" % took)
	var entrance: Vector2 = flow.biome.socket_point(ChamberMaps.FIGHT, map.entrance_of(ChamberMaps.FIGHT))
	check(_wizard(0).local_place().distance_to(entrance) < 80.0, "beside the entrance's socket")
	check_equal(_wizard(0).room, ChamberMaps.FIGHT, "in the next room")
	check(_wizard(0).is_spawning(), "materializing there")
	check(not flow.life.has(ChamberMaps.FIGHT, RoomLife.STARTED), "the fight waits until it stands")
	check_equal(counts.back(), [TO_FIGHT, 1.0, false], "the count told whole as they went")


func test_stepping_off_stops_the_count() -> void:
	_start(1)
	_at(0, TO_FIGHT)
	_ticks(SECOND / 2)
	check(_doors().left > 0.0, "it runs")
	_at(0, NONE)
	_ticks(1)
	check_equal(_doors().left, ChamberDoors.STOPPED, "below the quorum it stops")
	_at(0, TO_FIGHT)
	_ticks(SECOND / 2)
	check_equal(_doors().room, ChamberMaps.START, "and starts again from the whole count")
	check_equal(counts.map(func(count: Array) -> int: return count[0]).count(NONE), 1, "told as it stopped")


func test_half_the_standing_wizards_start_the_count_and_the_most_win() -> void:
	_start(4)
	_at(0, TO_FIGHT)
	_ticks(2)
	check_equal(_doors().left, ChamberDoors.STOPPED, "one of four is no quorum")
	_at(1, TO_SHOP)
	_ticks(1)
	check(_doors().left > ChamberDoors.VOTE_SECONDS - 0.1, "two of four start the whole count")
	_ticks(4 * SECOND)
	_at(2, TO_FIGHT)
	_ticks(1)
	_at(2, TO_SHOP)
	_ticks(1)
	check(_doors().left < ChamberDoors.VOTE_SECONDS - 3.9, "changing doors does not start it again")
	# The other door is the lower number and was stood at first: only the most wizards choose the shop.
	_until_in(ChamberMaps.SHOP, 5 * SECOND)
	for seat in 4:
		check_equal(_wizard(seat).room, ChamberMaps.SHOP, "the door with the most wizards took seat %d, the one at no door too" % seat)


func test_a_tie_goes_to_the_door_stood_at_first() -> void:
	_start(2)
	_at(1, TO_SHOP)
	_ticks(5)
	_at(0, TO_FIGHT)
	_until_in(ChamberMaps.SHOP, 3 * SECOND)
	check_equal(_wizard(0).room, ChamberMaps.SHOP, "both went through the door stood at first")


func test_stepping_off_and_back_loses_the_first_place() -> void:
	_start(2)
	_at(1, TO_SHOP)
	_ticks(5)
	_at(0, TO_FIGHT)
	_ticks(5)
	_at(1, NONE)
	_ticks(2)
	_at(1, TO_SHOP)
	_until_in(ChamberMaps.FIGHT, 3 * SECOND)


func test_a_breather_counts_longer() -> void:
	var kind := RoomKind.new()
	check_equal(ChamberDoors.vote_seconds(kind), ChamberDoors.VOTE_SECONDS, "a fight's")
	kind.holds = [RoomKind.FILL_FOUNTAIN] as Array[StringName]
	check_equal(ChamberDoors.vote_seconds(kind), ChamberDoors.BREATHER_SECONDS, "a rest room's")
	_start(2)
	_at(0, TO_SHOP)
	_at(1, TO_SHOP)
	_until_in(ChamberMaps.SHOP, 3 * SECOND)
	_ticks(SECOND)
	_at(0, ChamberMaps.SHOP_ON)
	_ticks(2)
	check(_doors().left > ChamberDoors.BREATHER_SECONDS - 0.1, "one of two starts a shop's long count")


func test_a_downed_wizard_has_no_vote_and_comes_along_downed() -> void:
	_start(2)
	_down(1)
	# The downed one's door is the lower number and was reached first: a vote of its own would win the tie.
	_at(1, TO_FIGHT)
	_ticks(5)
	_at(0, TO_SHOP)
	_until_in(ChamberMaps.SHOP, 3 * SECOND)
	check(_wizard(1).is_downed(), "still down")
	check_equal(_wizard(1).room, ChamberMaps.SHOP, "in the next room")
	check(_wizard(1).local_place().distance_to(_wizard(0).local_place()) < 60.0, "beside its teammate, to be revived")


func test_a_player_leaving_mid_count_no_longer_votes() -> void:
	_start(3)
	_at(0, TO_SHOP)
	_at(1, TO_SHOP)
	_at(2, TO_FIGHT)
	_ticks(10)
	input.leave(0)
	_ticks(2)
	check_equal(_doors().at_door[0], NONE, "its seat is at no door")
	input.leave(1)
	_until_in(ChamberMaps.FIGHT, 3 * SECOND)


func test_a_move_that_never_goes_is_voted_on_again() -> void:
	_start(1)
	_at(0, TO_FIGHT)
	while _doors().chosen == NONE:
		_ticks(1)
	# As if the next room could not be laid all the while the view may be dark.
	flow.fades.dark_for[0] = MoveFade.DARK_MOST + 1
	_ticks(1)
	check_equal(_doors().chosen, NONE, "given up: the vote starts over")
	_until_in(ChamberMaps.FIGHT, 3 * SECOND)


func test_a_revive_holds_the_count() -> void:
	_start(2)
	_down(1)
	_at(0, TO_FIGHT)
	_wizard(1).set_place(_doors().zone_of(TO_FIGHT).get_center() + Vector2(10.0, 0.0))
	_ticks(3)
	var left: float = _doors().left
	_ticks(SECOND)
	check(_wizard(1).is_downed(), "the revive is under way")
	check_equal(_doors().left, left, "the count stands still")
	check_equal(_doors().room, ChamberMaps.START, "nobody goes")
	check(counts.back()[2], "the view is told it is held")
	for _i in 5 * SECOND:
		if not _wizard(1).is_downed():
			break
		_ticks(1)
	check(not _wizard(1).is_downed(), "revived")
	_until_in(ChamberMaps.FIGHT, 10 * SECOND)
	check(not _wizard(1).is_downed(), "and they go on together, both standing")


func test_what_the_party_cast_ends_as_it_leaves() -> void:
	var projectiles: Node = root.get_node("Projectiles")
	var entities: Node = root.get_node("Entities")
	var cards: Array = flow.start_cards
	flow.start_cards = [[&"totem", &"bolt"], [&"slow", &"bolt"], [], []]
	_start(1)
	flow.start_cards = cards
	_at(0, TO_FIGHT)
	_ticks(SECOND / 2)
	check(_wizard(0).caster.cast(0), "it plants a totem")
	_ticks(SECOND / 3)
	check(_wizard(0).caster.cast(1), "and shoots")
	_ticks(2)
	check_equal(int(entities.call(&"count")), 1, "the totem stands")
	while _doors().chosen == NONE:
		_ticks(1)
	check(int(projectiles.call(&"get_count")) > 0, "a shot is in the air as the vote ends")
	_until_in(ChamberMaps.FIGHT, SECOND)
	check_equal(int(entities.call(&"count")), 0, "the totem went")
	check_equal(int(projectiles.call(&"get_count")), 0, "no shot is left in the air")
	_ticks(PieceLaying.UNLAY_TICKS + SECOND)
	check(not flow.biome.is_laid(ChamberMaps.START), "and nothing keeps the room they left laid")


func test_only_the_last_room_opens_the_portal_home() -> void:
	# The boss's room twice: the first leads on, the second is the end.
	var map: ChamberMap = ChamberMaps.made([&"crypt_start", &"boss_broom", &"boss_broom"] as Array[StringName], [&"start", &"boss", &"boss"] as Array[StringName], [Vector2i(0, 1), Vector2i(1, 2)] as Array[Vector2i])
	_start(1, [IMP], map)
	_at(0, 0)
	_until_in(1, 3 * SECOND)
	_ticks(SECOND)
	_beat()
	check(flow.life.has(1, RoomLife.CLEARED), "the first boss's room is cleared")
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "no portal home where a door leads on")
	check(told[1][3], "its door is lit")
	_at(0, 1)
	_until_in(2, 3 * SECOND)
	_ticks(SECOND)
	check(told.is_empty(), "the last room has no door")
	_beat()
	check_equal(flow.gates.portal_room, 2, "the portal home opens in the last room")


func test_the_map_teleports_nobody() -> void:
	_start(1)
	var rooms: Array = []
	var hear := func(_seat: int, to: PackedInt32Array, _at_places: PackedVector2Array) -> void: rooms.append(to)
	events.teleport_rooms_shown.connect(hear)
	var whys: Array = []
	var hear_why := func(seat: int, why: StringName) -> void: whys.append([seat, why])
	events.teleport_reason_shown.connect(hear_why)
	flow.teleports.forget()
	whys.clear()
	_at(0, TO_FIGHT)
	_until_in(ChamberMaps.FIGHT, 3 * SECOND)
	_ticks(SECOND)
	_beat()
	events.map_teleport_requested.emit(0, ChamberMaps.START)
	_ticks(SECOND / 2)
	events.teleport_rooms_shown.disconnect(hear)
	events.teleport_reason_shown.disconnect(hear_why)
	check_equal(_wizard(0).room, ChamberMaps.FIGHT, "it stays")
	check(rooms.all(func(to: PackedInt32Array) -> bool: return to.is_empty()), "and no seat is offered a room")
	check_equal(whys, [[0, &"doors"], [1, &"doors"], [2, &"doors"], [3, &"doors"]], "each told why, once")


## The state's hash `ticks` on from now.
func _hash_after(ticks: int) -> int:
	_ticks(ticks)
	return SimHash.whole(SimHash.areas(tick.state_areas()))


func test_a_snapshot_mid_count_and_mid_move_plays_on_the_same() -> void:
	_start(2)
	_at(1, TO_SHOP)
	_ticks(3)
	_at(0, TO_FIGHT)
	_ticks(SECOND / 2)
	check(_doors().left > 0.0 and _doors().chosen == NONE, "mid-count")
	var counting := Snapshot.take(tick.state_areas(), root)
	while _doors().chosen == NONE:
		_ticks(1)
	_ticks(2)
	check_equal([_doors().chosen, _doors().room], [TO_SHOP, ChamberMaps.START], "mid-move: chosen, the views darkening")
	var moving := Snapshot.take(tick.state_areas(), root)
	var end: int = _hash_after(90)
	check_equal(_doors().room, ChamberMaps.SHOP, "they went")
	check(moving.restore(tick.state_areas(), root).is_empty(), "restored to mid-move")
	check_equal(told.size(), 2, "the view is told the room's doors again")
	check_equal(_hash_after(90), end, "the same state from mid-move")
	check(counting.restore(tick.state_areas(), root).is_empty(), "restored to mid-count")
	while _doors().chosen == NONE:
		_ticks(1)
	check_equal(_hash_after(92), end, "the same state from mid-count")


## A revive under way holds the count from the first tick after a restore: its progress is Coop's state, and
## each wizard's own copy of it (`Downed`) is told again (found in CH1e: the copy kept what it was before
## the restore, so the vote read another game's revive).
func test_a_snapshot_mid_revive_holds_the_count_the_same() -> void:
	_start(2)
	_down(1)
	_at(0, TO_FIGHT)
	_wizard(1).set_place(_doors().zone_of(TO_FIGHT).get_center() + Vector2(10.0, 0.0))
	_ticks(SECOND / 2)
	var reviving := Snapshot.take(tick.state_areas(), root)
	var next: int = _hash_after(1)
	var end: int = _hash_after(SECOND)
	check(_wizard(1).is_downed(), "still being revived, further on than the snapshot")
	check(reviving.restore(tick.state_areas(), root).is_empty(), "restored")
	check_equal(Downed.of(_wizard(1)).revive_progress(), root.get_node("Coop").call(&"revive_progress_of", 1), "its wizard knows how far it is")
	check_equal(_hash_after(1), next, "the same state a tick on")
	check_equal(_hash_after(SECOND), end, "and a second on")


func test_the_same_run_twice_is_the_same() -> void:
	var hashes: Array[int] = []
	for _run in 2:
		_start(2)
		_at(0, TO_FIGHT)
		_ticks(20)
		_at(1, TO_FIGHT)
		hashes.append(_hash_after(4 * SECOND))
		check(flow.life.has(ChamberMaps.FIGHT, RoomLife.STARTED), "in the fight")
		flow.stop_run()
		for seat in 4:
			input.leave(seat)
		tick.begin_run()
	check_equal(hashes[0], hashes[1], "the same state")
