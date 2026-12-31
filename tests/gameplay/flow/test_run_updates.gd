extends "res://tests/support/continue_suite.gd"
## A saved run read by a later build, or played by other players (run saves RS4,
## docs/milestones/run-saves.md, "Updates", "Several players"): a room gone puts the party in a new map at the
## place it was in; a card, a relic or a foe gone is left out and one renamed has its new name; the rooms ahead
## are filled for who plays; and a wizard nobody took keeps everything through save after save.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ChamberMaps := preload("res://tests/support/chamber_maps.gd")

var _filled: Dictionary[int, Array] = {}


## The bytes of a run saved in the first place's way at room `rooms`, `players` in it.
func _world_saved(players: int, rooms: int = 1) -> PackedByteArray:
	_start_run(FlowScript.DEFAULT_RUN_ID, players, 5)
	_give_things()
	var way: PackedInt32Array = _way()
	for at in rooms:
		_visit(way[at], players)
	return _told[rooms - 1]


## `bytes` with its records changed by `change`.
func _changed(bytes: PackedByteArray, change: Callable) -> PackedByteArray:
	var whole: Dictionary = JSON.parse_string(bytes.get_string_from_ascii())
	change.call(whole["records"])
	return JSON.stringify(whole).to_ascii_buffer()


## What seat `seat` holds of coins, keys and rerolls.
func _currency(seat: int) -> Array:
	var held: Inventory = _wizard(seat).inventory
	return [held.count_of(ItemKinds.bag_of(ItemKinds.COIN), CoinBase.ID), held.count_of(ItemKinds.bag_of(ItemKinds.KEY), KeyBase.ID), held.count_of(ItemKinds.bag_of(ItemKinds.REROLL), RerollBase.REWARD)]


## A room's elites hold the same whatever was filled before it: another number of foes in one changes no other.
func test_a_room_s_elites_hold_the_same_whatever_was_filled_before() -> void:
	_start_run(FlowScript.DEFAULT_RUN_ID, 1, 5)
	var run: Object = root.get_node("Run")
	var fresh: EliteRolls = run.call(&"_elite_rolls", run.call(&"_content_of", tick.sim), tick.sim)
	var enemies: Array[StringName] = [flow.life.fights[_way()[0]].enemies[0]]
	var elites: Array[StringName] = [&"bolt"]
	var alone: Array = fresh.staffs_of(enemies, elites, 7, 3, 1)
	check(not (alone[0] as Array).is_empty(), "it holds something")
	fresh.staffs_of(enemies, elites, 6, 3, 1)
	check_equal(fresh.staffs_of(enemies, elites, 7, 3, 1), alone, "the same after another room's")


func _hear_fills() -> void:
	_filled.clear()
	events.run_room_filled.connect(func(room: int, enemies: Array[StringName], scale: float, _group: int, _refill: int, _stagger: float, _elites: Array[StringName], _staffs: Array, _loot: float) -> void:
		_filled[room] = [enemies.duplicate(), scale])


func test_a_world_s_room_gone_goes_on_in_a_new_map() -> void:
	var saved: PackedByteArray = _world_saved(1, 2)
	var coins: int = _wizard(0).inventory.count_of(ItemKinds.bag_of(ItemKinds.COIN), CoinBase.ID)
	var had: Array = _currency(0)
	var cleared: int = (_records(saved)["progression"]["facts"]["rooms_cleared"] as Array).size()
	saved = _changed(saved, func(records: Dictionary) -> void: records["map"]["room_templates"][5] = "no_such_room")
	_fresh()
	var moved: Array[StringName] = []
	events.run_moved_on.connect(func(place: StringName) -> void: moved.append(place))
	_continue(saved, 1)
	check_equal(moved, [flow.biome.map.biome_id_of(0)] as Array[StringName], "it is said where")
	check_equal(_wizard(0).room, 0, "in the first room of the place it was in")
	_ticks(60)
	check(coins >= 41, "it had coins")
	check_equal(_currency(0), had, "with what it had, the start's gifts not given again")
	check_equal(root.get_node("Progression").get(&"facts").rooms_cleared.size(), cleared, "the rooms it cleared still count")
	_told.clear()
	_visit(_way()[0], 1)
	check_equal(_told.size(), 1, "and it plays on")


func test_a_later_place_in_a_new_map_has_those_before_it_done() -> void:
	var saved: PackedByteArray = _world_saved(1, 1)
	var place: int = flow.world_joins.biome_b[flow.world_joins.hidden.find(0)]
	saved = _changed(saved, func(records: Dictionary) -> void:
		records["map"]["room_templates"][5] = "no_such_room"
		records["party"]["place"] = place)
	_fresh()
	_continue(saved, 1)
	var map: BiomeMap = flow.biome.map
	check_equal(_wizard(0).room, map.first_room(place), "in the place's first room")
	for room in range(0, map.first_room(1)):
		check(flow.life.has(room, RoomLife.CLEARED) and flow.gates.is_open(room) and flow.locks.is_open(room), "room %d behind it is done and open" % room)
	check(flow.world_joins.is_open(flow.world_joins.hidden.find(0)), "the way there is open")
	_ticks(60)
	check(flow.life.has(map.first_room(place), RoomLife.ENTERED), "and its room begins")


func test_a_chamber_run_s_room_gone_goes_on_in_a_new_map() -> void:
	_start_run(ChamberMaps.RUN, 2, 5)
	_give_things()
	_through_a_door(2)
	check_equal(_told.size(), 1, "told")
	var level: int = flow.biome.map.biome_count() - 1
	var saved: PackedByteArray = _changed(_told[0], func(records: Dictionary) -> void:
		records["map"]["room_templates"][1] = "no_such_room"
		records["party"]["place"] = level)
	_fresh()
	_continue(saved, 2)
	var map: BiomeMap = flow.biome.map
	check_equal(flow.chamber_doors.room, map.first_room(level), "in the first room of the level it was in")
	check_equal([_wizard(0).room, _wizard(1).room], [map.first_room(level), map.first_room(level)], "both of them")
	_ticks(60)
	check(flow.life.has(map.first_room(level), RoomLife.ENTERED), "and it begins")


## The party through the first door of the chamber it is in, its fight won.
func _through_a_door(players: int) -> void:
	_win(flow.chamber_doors.room)
	for offer: RewardOffer in (rewards.get(&"_offers") as Array).duplicate():
		events.reward_pick_requested.emit(offer.seat, offer.number, 0)
	_ticks(30)
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(flow.chamber_doors.doors_here()[0]).get_center())
	for _at in 600:
		if not _told.is_empty():
			break
		tick.run(DT)


func test_things_gone_are_left_out_and_things_renamed_have_their_new_name() -> void:
	var saved: PackedByteArray = _changed(_world_saved(1), func(records: Dictionary) -> void:
		var wizard: Dictionary = records["party"]["wizards"][0]
		wizard["stack_bags"].append_array(["cards", "cards", "relics"])
		wizard["stack_ids"].append_array(["slam", "no_such_card", "no_such_relic"])
		wizard["stack_counts"].append_array([2, 1, 1])
		wizard["stack_levels"].append_array([1, 1, 1])
		wizard["worn"][0] = "no_such_relic"
		wizard["staffs"][0]["cards"][0] = "no_such_card"
		wizard["staffs"][1]["id"] = "no_such_staff")
	var staffs: int = (_records(saved)["party"]["wizards"][0]["staffs"] as Array).size()
	_fresh()
	_continue(saved, 1)
	var held: Inventory = _wizard(0).inventory
	check_equal(held.count_of(ItemKinds.bag_of(ItemKinds.CARD), &"hammer"), 2, "the Slam is the Hammer now")
	check_equal(held.count_of(ItemKinds.bag_of(ItemKinds.CARD), &"no_such_card"), 0, "a card gone is left out")
	check_equal(held.count_of(ItemKinds.bag_of(ItemKinds.RELIC), &"no_such_relic"), 0, "a relic gone is left out")
	check_equal(held.numbers().size(), staffs - 1, "a staff gone is left out")
	for number: int in held.numbers():
		check(not held.staff(number).cards.has(&"no_such_card"), "and no staff holds a card gone")
	_ticks(60)


func test_what_is_gone_is_sold_and_offered_no_more() -> void:
	var registry: RewardOffer.RegistryScript = root.get_node("Registry") as RewardOffer.RegistryScript
	var offer := RewardOffer.new()
	for id: StringName in [&"no_such_card", &"slam", &""]:
		offer.kinds.append(ItemKinds.CARD if id != &"" else ItemKinds.COIN)
		offer.ids.append(id)
		offer.counts.append(1)
		offer.stacks.append(null)
	check(offer.settle(registry), "something is left")
	check_equal(offer.ids, [&"hammer", &""] as Array[StringName], "the card gone is not, the others are")
	offer.kinds.assign([ItemKinds.CARD])
	offer.ids.assign([&"no_such_card"])
	offer.counts = PackedInt32Array([1])
	offer.stacks.assign([null])
	check(not offer.settle(registry), "an offer of nothing is none")


func test_a_foe_gone_has_its_room_filled_again() -> void:
	var gone: Array[int] = []
	var saved: PackedByteArray = _world_saved(1)
	var way: PackedInt32Array = _way()
	saved = _changed(saved, func(records: Dictionary) -> void:
		var ends: Array = records["map"]["room_enemy_ends"]
		for room: int in way.slice(1):
			if int(ends[room]) > int(ends[room - 1]) and gone.is_empty():
				records["map"]["room_enemies"][int(ends[room - 1])] = "no_such_foe"
				gone.append(room))
	_fresh()
	_continue(saved, 1)
	_ticks(60)
	_hear_fills()
	_visit(gone[0], 1, false)
	check_equal(_filled.keys(), [gone[0]], "the room is filled again as it is entered, no other")
	check(not (_filled[gone[0]][0] as Array).has(&"no_such_foe") and not (_filled[gone[0]][0] as Array).is_empty(), "with foes there are")
	check(not flow.life.fights[gone[0]].enemies.has(&"no_such_foe") and flow.life.fights[gone[0]].has_enemies(), "and they fight there")


## Two saved, one goes on: the rooms ahead are for one, those behind as they were; the other's things are
## unchanged through two more saves, and theirs again when they are back.
func test_one_of_two_goes_on() -> void:
	var saved: PackedByteArray = _world_saved(2)
	var other: Dictionary = _records(saved)["party"]["wizards"][1]
	var way: PackedInt32Array = _way()
	var scale: float = flow.life.fights[way[1]].scale
	var last_scale: float = flow.life.fights[way[2]].scale
	var map_was: Dictionary = _records(saved)["map"]
	_fresh()
	_continue(saved, 1)
	check(flow.get_wizard(1) == null, "one plays")
	_ticks(60)
	_told.clear()
	check_equal(flow.biome.map.room_places, _map_of(saved).room_places, "in the same rooms")
	_visit(way[1], 1)
	check(flow.life.fights[way[1]].scale < scale and flow.life.fights[way[1]].scale > 0.0, "a room entered now is for one")
	_visit(way[2], 1)
	check_equal(_told.size(), 2, "saved twice more")
	for told: PackedByteArray in _told:
		var out := PackedStringArray()
		_differences(other, _records(told)["party"]["wizards"][1], "", out)
		check(out.is_empty(), "the other's things are unchanged:\n%s" % "\n".join(out))
		check_equal(_records(told)["map"]["room_templates"], map_was["room_templates"], "the map too")
	var last: PackedByteArray = _told[1]
	_fresh()
	_continue(last, 2)
	_ticks(60)
	check(flow.life.has(way[2], RoomLife.ENTERED) and is_equal_approx(flow.life.fights[way[2]].scale, last_scale), "with both back the next is for two")
	check_equal(_wizard(1).inventory.numbers().size(), (other["staffs"] as Array).size(), "and the other has its staffs")


func _map_of(bytes: PackedByteArray) -> BiomeMap:
	var read := RunCheckpoint.new()
	read.decode(bytes)
	var map := BiomeMap.new()
	read.give_back(&"map", map)
	return map


## A third player, never in the run, plays on with a new wizard, as a run's start gives one.
func test_one_more_plays_on() -> void:
	var saved: PackedByteArray = _world_saved(1)
	_fresh()
	_continue(saved, 2)
	check(_wizard(1) != null and _wizard(1).room == _wizard(0).room, "a new wizard beside the other")
	check(not _wizard(1).inventory.numbers().is_empty(), "with a staff")


## A chamber run gone on by one of two: the next room is for one, and a player who leaves leaves the rooms after
## for those who stay.
func test_a_chamber_run_s_next_room_is_for_those_who_play() -> void:
	_start_run(ChamberMaps.RUN, 2, 5)
	var scale: float = _next_scale()
	root.get_node("PlayerInput").call(&"leave", 1)
	_ticks(2)
	_through_a_door(1)
	var one: float = flow.life.fights[flow.chamber_doors.room].scale
	check(one > 0.0 and one < scale, "%s, not %s" % [one, scale])


func _next_scale() -> float:
	return flow.life.fights[(flow.biome.map as ChamberMap).door_to(flow.chamber_doors.doors_here()[0])].scale
