extends "res://tests/support/perk_run.gd"
## Perks in play (meta progression MP14, docs/milestones/meta-progression.md, "Perks: unlocks in
## groups"): in the hub any seat buys a perk or sets one at the perk satchel (the one place command), the
## perks set told to the view (`perks_changed`); one a group, two seats setting two of a group in one tick
## leave the later seat's (seat order, the last change wins); the run from the circle takes the perk set
## with the hub's meta: its `Sim.meta` has it, its ruling has its row, and its reader acts on it (the
## party's map shows the special rooms from the start under Cartographer, every Rune Hollow under
## Dowsing Rod; each wizard holds a key under Pocket Key); the perks set are told again after a restore.


## The rooms of the run's map whose kind is one of `kinds`, and the party's map's level of each.
func _levels_of(kinds: Array[StringName]) -> Array[int]:
	var out: Array[int] = []
	var map: BiomeMap = flow.biome.map if flow.biome != null else null
	if map == null:
		return out
	for room in map.rooms():
		if kinds.has(map.room_kinds[room]):
			out.append(flow.party_map.level_of(room))
	return out


func test_a_perk_bought_at_the_satchel_goes_into_the_run_from_the_circle() -> void:
	_land(_meta(100), 2)
	check_equal(told, [[]], "the landing tells no perk set")
	_act(0, &"pocket_key")
	_tick()
	check_equal([done.back(), _hub_meta().runedust, _hub_meta().rank_of(&"pocket_key")], [[0, ""], 90, 1], "Pocket Key bought for 10")
	check_equal(told.back(), [&"pocket_key"], "bought is set")
	_act(1, &"cartographer")
	_tick()
	check_equal([done.back(), _hub_meta().runedust], [[1, ""], 75], "Cartographer bought by seat 1 for 15: a second Pathfinder")
	check_equal(told.back(), [&"cartographer"], "it took Pocket Key's place: one a group")
	check_equal(turned, [[&"pocket_key", true], [&"cartographer", true], [&"pocket_key", false]], "each set and taken off told for the save keeper")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started from the circle")
	var sim: Sim = tick.sim
	check_equal(sim.meta.ids(RunMeta.PERKS_ON), [&"cartographer"] as Array[StringName], "the run's meta has the perk set")
	var changes: Array[StatChange] = StatsSection.changes_of(sim.meta_ruling)
	check_equal([RunStats.whole_of(&"special_reveal", changes), RunStats.whole_of(KeyBase.START_STAT, changes)], [1, 0], "its row in the ruling, Pocket Key's not")
	var special: Array[StringName] = [&"shop", &"fountain", &"treasure", &"challenge", &"puzzle", &"rest", &"spellmerger"]
	var levels: Array[int] = _levels_of(special)
	check(not levels.is_empty(), "the run's map holds special rooms")
	check(levels.all(func(level: int) -> bool: return level >= PartyMap.SHOWN), "every special room on the map from the start: %s" % [levels])
	_tick(3)
	check_equal([_keys_of(0), _keys_of(1)], [0, 0], "no key: Pocket Key is not set")


func test_dowsing_rod_shows_every_rune_hollow_and_pocket_key_gives_a_key() -> void:
	_land(_meta(0, [&"dowsing_rod", &"pocket_key"] as Array[StringName]), 2)
	_act(0, &"dowsing_rod")
	_tick()
	check_equal(told.back(), [&"dowsing_rod"], "set")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var hollows: Array[int] = _levels_of([&"rune_hollow"] as Array[StringName])
	check(not hollows.is_empty(), "the run's world holds Rune Hollows")
	check(hollows.all(func(level: int) -> bool: return level >= PartyMap.SHOWN), "every Rune Hollow on the map from the start: %s" % [hollows])
	var shops: Array[int] = _levels_of([&"shop", &"treasure"] as Array[StringName])
	check(shops.any(func(level: int) -> bool: return level == PartyMap.UNSEEN), "the special rooms are not (Cartographer is not set): %s" % [shops])
	flow.stop_run()
	_tick()
	told.clear()
	_land(_meta(0, [&"dowsing_rod", &"pocket_key"] as Array[StringName]), 2)
	_act(1, &"pocket_key")
	_tick()
	_run_from_stone()
	_tick(3)
	check_equal([_keys_of(0), _keys_of(1)], [1, 1], "every wizard starts with a key")


func test_two_seats_setting_two_of_a_group_in_one_tick_leave_the_later_seat_s() -> void:
	_land(_meta(0, [&"dowsing_rod", &"pocket_key", &"cartographer"] as Array[StringName]), 2)
	# Applied at the tick's start in seat order (as the frames bring them).
	_act(0, &"pocket_key")
	_act(1, &"dowsing_rod")
	_tick()
	check_equal(done, [[0, ""], [1, ""]], "both applied, in seat order")
	check_equal(_hub_meta().ids(RunMeta.PERKS_ON), [&"dowsing_rod"] as Array[StringName], "seat 1's, applied last, wins")
	check_equal(told.back(), [&"dowsing_rod"], "told once for the tick")
	_act(0, &"dowsing_rod")
	_tick()
	check_equal(told.back(), [], "taken off: the group has none")
	_act(0, &"cartographer")
	_act(1, &"cartographer")
	_tick()
	check(_hub_meta().ids(RunMeta.PERKS_ON).is_empty(), "set, then taken off again: the last change wins")


func test_the_perks_set_are_told_again_after_a_restore() -> void:
	_land(_meta(0, [&"pocket_key"] as Array[StringName]))
	_act(0, &"pocket_key")
	_tick()
	check_equal(told.back(), [&"pocket_key"], "set")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	_act(0, &"pocket_key")
	_tick()
	check_equal(told.back(), [], "off")
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored")
	_tick()
	check_equal(told.back(), [&"pocket_key"], "told set again after the restore")
	check(_hub_meta().has(RunMeta.PERKS_ON, &"pocket_key"), "the hub's meta has it set again")
