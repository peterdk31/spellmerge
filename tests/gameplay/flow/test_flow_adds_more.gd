extends "res://tests/gameplay/flow/fixtures/adds_games.gd"
## More ways for a body to call its adds (graveyard GY11, `EnemyAdds`), on the real autoloads and the
## real tick, with a test boss made here (test_flow_adds.gd's way): adds that wake props and leave them
## behind, come one after another and again after the last fell, have numbers of their own, lend their
## caller an element and circle it. 1, 2 and 4 players, with possessions, and through a snapshot.


# --- Waking a prop ------------------------------------------------------------------------

func _wake() -> void:
	adds.at = EnemyAdds.At.PROPS
	adds.prop_roles = [ROLE] as Array[StringName]


func test_adds_wake_the_nearest_props_of_their_role_then_stand_on_the_ring() -> void:
	_wake()
	var boss: Actor = _start(1)
	var far: Vector2 = _crate(boss, Vector2(-100, 0)).position
	var near: Vector2 = _crate(boss, Vector2(60, 0)).position
	var other: Actor = _crate(boss, Vector2(0, 50), OTHER_ROLE)
	_begin(boss)
	var called: Array[Actor] = _called()
	check_equal(called.size(), 3, "three called")
	check(called[0].position.is_equal_approx(near), "the nearest prop first: %s" % called[0].position)
	check(called[1].position.is_equal_approx(far), "then the next: %s" % called[1].position)
	check(called[2].woke_from == null and called[2].position.distance_to(boss.position) < 60.0, "with none left, on the ring")
	check_equal(woken, 2, "each prop told as it woke")
	check(flow.contents.with_role(ROLE).is_empty(), "the props are gone")
	check(not other.is_dying(), "one of another role stays")


func test_two_roles_and_every_prop_of_them_under_the_cap() -> void:
	for cap: int in [0, 3]:
		_wake()
		adds.prop_roles = [ROLE, OTHER_ROLE] as Array[StringName]
		adds.every_prop = true
		adds.count = 1
		adds.cap = cap
		var boss: Actor = _start(1)
		for at in 4:
			_crate(boss, Vector2(40 + 20 * at, 0), ROLE if at % 2 == 0 else OTHER_ROLE)
		_begin(boss)
		check_equal(_called().size(), 4 if cap == 0 else 3, "cap %d: every prop, no more than the cap" % cap)
		check_equal(flow.contents.with_role(ROLE).size() + flow.contents.with_role(OTHER_ROLE).size(), 0 if cap == 0 else 1, "cap %d: the props left" % cap)
		await _leave()


## A prop broken before the call wakes nobody where the entry wants whole ones only.
func test_only_whole_props_wake_where_it_says_so() -> void:
	for whole_only: bool in [false, true]:
		_wake()
		adds.every_prop = true
		adds.count = 1
		adds.whole_only = whole_only
		var boss: Actor = _start(1)
		_crate(boss, Vector2(60, 0))
		_crate(boss, Vector2(-60, 0)).state_triggers.enter(&"broken")
		_begin(boss)
		check_equal(_called().size(), 1 if whole_only else 2, "whole ones only: %s" % whole_only)
		await _leave()


## A wave that comes while a gapped call still wakes props calls none for the props that call is to wake.
func test_every_prop_is_called_once_across_two_calls() -> void:
	_wake()
	adds.every_prop = true
	adds.count = 1
	adds.gap = 0.5
	var boss: Actor = _start(1)
	for at in 4:
		_crate(boss, Vector2(40 + 25 * at, 0))
	_begin(boss)
	events.adds_requested.emit(boss.id, adds, 0, false)
	_play(3.0)
	check_equal(woken, 4, "every prop woke")
	check_equal(_called().size(), 5, "one a prop, and the second call's own one")


func test_a_fallen_add_leaves_its_prop_to_be_woken_again() -> void:
	_wake()
	adds.count = 1
	adds.after_last = 1.0
	adds.wave_count = 1
	adds.leaves_prop = true
	adds.leaves_state = &"broken"
	var boss: Actor = _start(1)
	_crate(boss, Vector2(60, 0))
	_begin(boss)
	for round: int in 3:
		check_equal(_called().size(), 1, "round %d: one woke" % round)
		var add: Actor = _called()[0]
		var where: Vector2 = add.position
		check(add.woke_from != null, "round %d: from the prop, not on the ring" % round)
		_kill(add)
		var left: Array[Node2D] = flow.contents.with_role(ROLE)
		check_equal(left.size(), 1, "round %d: it left its prop" % round)
		if left.is_empty():
			return
		check(left[0].position.distance_to(where) <= 1.5, "round %d: where it fell" % round)
		check_equal((left[0] as Actor).state_triggers.state_id(), &"broken", "round %d: lying" % round)
		check((left[0] as Actor).is_spawning(), "round %d: fading in, not there in one jump" % round)
		_play(1.4)


func test_an_add_from_the_ring_or_of_a_plain_entry_leaves_nothing() -> void:
	_wake()
	adds.leaves_prop = true
	adds.count = 1
	var boss: Actor = _start(1)
	_begin(boss)
	_kill(_called()[0])
	check(flow.contents.with_role(ROLE).is_empty(), "no prop where none woke")


func test_a_prop_somebody_possesses_or_that_is_going_does_not_wake() -> void:
	_wake()
	adds.count = 2
	var boss: Actor = _start(1)
	var held: Actor = _crate(boss, Vector2(40, 0))
	check(Possession.begin(flow.get_wizard(0), held, 5.0) != null, "a wizard possesses the crate")
	_crate(boss, Vector2(50, 0)).die(-1)
	_begin(boss)
	check_equal(woken, 0, "neither woke")
	check_equal(_called().size(), 2, "the ring instead")
	check(held.possessed_by != null, "the possession goes on")


# --- One after another, and after the last ------------------------------------------------

func test_adds_come_a_gap_apart_and_count_as_the_caller_s_from_the_call() -> void:
	for count: int in [1, 2, 4]:
		adds.per_player = 1
		adds.gap = 0.5
		adds.cap = 4
		adds.cap_per_player = 0
		var boss: Actor = _start(count)
		_begin(boss)
		var wanted: int = mini(2 + count, 4)
		check_equal(_called().size(), 1, "%d players: the first at once" % count)
		check_equal(boss.phases.adds_left(), wanted, "%d players: all of them count" % count)
		_play(0.55)
		check_equal(_called().size(), 2, "%d players: the second a gap later" % count)
		_play(0.5 * float(wanted))
		check_equal(_called().size(), wanted, "%d players: all came, under the cap" % count)
		_kill(_called()[0])
		check_equal(boss.phases.adds_left_of(0), wanted - 1, "%d players: one fell" % count)
		await _leave()


func test_a_call_waits_through_a_possession_and_ends_with_its_caller_or_phase() -> void:
	adds.gap = 0.3
	var boss: Actor = _start(1)
	_begin(boss)
	check(Possession.begin(flow.get_wizard(0), boss, 1.0) != null, "a wizard possesses the boss")
	_play(0.9)
	check_equal(_called().size(), 1, "nobody comes for its driver")
	_play(0.6)
	check(_called().size() > 1, "they come on after")
	boss.phases.begin(0)
	flow.adds_calls.step(0.0, Callable())
	check_equal(flow.adds_calls.to_come(boss, 0), 3, "a call of the phase in play goes on beside the last's")
	boss.phases.current = -1
	check(flow.adds_calls.step(1.0, Callable()), "its phase over, the calls end")
	check(flow.adds_calls.callers.is_empty(), "none left")
	boss.phases.begin(0)
	combat.call("hit", -1, boss, 100000.0)
	Spawning.land(flow)
	_play(1.0)
	check_equal(flow.enemies_left(), 0, "the caller dead, nobody more comes")
	check(flow.adds_calls.callers.is_empty(), "and its call is forgotten")


func test_a_wave_comes_so_long_after_the_last_fell() -> void:
	adds.count = 2
	adds.after_last = 1.0
	adds.wave_count = 1
	var boss: Actor = _start(1)
	_begin(boss)
	_play(2.0)
	check_equal(_called().size(), 2, "none while they live")
	_kill(_called()[0])
	_play(1.5)
	check_equal(_called().size(), 1, "none while one lives")
	_kill(_called()[0])
	check_equal(boss.phases.adds_left(), 0, "none left")
	_play(0.9)
	check_equal(_called().size(), 0, "not yet")
	_play(0.2)
	check_equal(_called().size(), 1, "a wave a second after the last fell")


## Entries that come one after another and rise again together, once all of them are down.
func test_entries_wait_their_turn_and_come_again_after_all_fell() -> void:
	var entries: Array[EnemyAdds] = []
	for at in 3:
		var entry := EnemyAdds.new()
		entry.enemy = &"shooting_dummy"
		entry.count = 1
		entry.wave_count = 1
		entry.after_last = 1.0
		entry.after_all = true
		entry.wait = 0.5 * at
		entry.least_players = 2 if at == 2 else 1
		check_equal(entry.problems(), PackedStringArray(), "sound")
		entries.append(entry)
	boss_data.phases[0].adds = entries
	for players: int in [1, 2]:
		var boss: Actor = _start(players)
		_begin(boss)
		check_equal([_called().size(), boss.phases.adds_left()], [1, players + 1], "%d players: one stands, all count" % players)
		_play(0.55)
		check_equal(_called().size(), 2, "%d players: the second in its turn" % players)
		_play(0.5)
		check_equal(_called().size(), players + 1, "%d players: the third only for two" % players)
		_kill(_called()[0])
		_play(1.5)
		check_equal(_called().size(), players, "%d players: none comes back while another stands" % players)
		while not _called().is_empty():
			_kill(_called()[0])
		_play(0.9)
		check_equal(boss.phases.adds_left(), 0, "%d players: not yet" % players)
		_play(0.2)
		check_equal(boss.phases.adds_left(), players + 1, "%d players: then all of them" % players)
		_play(1.1)
		check_equal(_called().size(), players + 1, "%d players: one after another again" % players)
		await _leave()


## The first one's fall before the second stands frees nobody.
func test_a_held_caller_stays_held_until_those_to_come_fell_too() -> void:
	var second := EnemyAdds.new()
	for entry: EnemyAdds in [adds, second] as Array[EnemyAdds]:
		entry.enemy = &"shooting_dummy"
		entry.count = 1
		entry.holds = true
	second.wait = 0.8
	boss_data.phases[0].adds = [adds, second] as Array[EnemyAdds]
	var boss: Actor = _start(1)
	_begin(boss)
	_kill(_called()[0])
	_play(0.4)
	check(boss.health.held, "one is still to come")
	_play(0.5)
	check_equal(_called().size(), 1, "it stands")
	check(boss.health.held, "and holds it")
	_kill(_called()[0])
	_play(0.1)
	check(not boss.health.held, "free once both fell")


func test_a_whole_call_waits() -> void:
	adds.wait = 0.5
	var boss: Actor = _start(1)
	_begin(boss)
	check_equal([_called().size(), boss.phases.adds_left()], [0, 3], "still to come, and counted")
	_play(0.55)
	check_equal(_called().size(), 3, "all at once then")


# --- Their own numbers --------------------------------------------------------------------

func test_adds_have_the_entry_s_health_and_staffs() -> void:
	adds.count = 1
	adds.health = 60.0
	adds.health_per_player = 0.5
	adds.staffs = [_staff_of([&"fire", &"bolt"], 2), _staff_of([&"bolt"], 1)] as Array[StaffCards]
	var plain: EnemyBase = registry.call("get_resource", &"enemies", &"shooting_dummy") as EnemyBase
	for count: int in [1, 2, 4]:
		var boss: Actor = _start(count)
		_begin(boss)
		var add: Actor = _called()[0]
		var most: float = 60.0 * add.stat_scale * (1.0 + 0.5 * float(count - 1))
		check(is_equal_approx(add.health.max_health, most), "%d players: %s, wanted %s" % [count, add.health.max_health, most])
		check(add.data == plain, "it is still that enemy")
		check_equal(add.caster.staff_count, 2, "the entry's staffs")
		check_equal(add.caster.cards_of(0), [&"fire", &"bolt"] as Array[StringName], "and cards")
		check(add.data.entry_of(1, add.caster.staff_of(1), -1, add.own_staffs()) == adds.staffs[1], "its AI finds the entry")
		if count == 2:
			input.call("leave", 1)
			await commands_applied()
			check(is_equal_approx(add.health.max_health, 60.0 * add.stat_scale), "one left: the entry's share goes")
		await _leave()


func test_an_entry_with_no_numbers_leaves_the_enemy_its_own() -> void:
	var boss: Actor = _start(2)
	_begin(boss)
	var add: Actor = _called()[0]
	check(is_equal_approx(add.health.max_health, add.data.health_for(2, add.stat_scale)), "its health")
	check_equal(add.own_staffs(), add.data.staffs, "its staffs")


# --- An element lent ----------------------------------------------------------------------

## The cards of the spell the boss's staff `at` casts next.
func _casts(boss: Actor, at: int = 0) -> Array[StringName]:
	return spells.cards_of(spells.current_tag(boss.caster.number, at))


## Three entries, one add each, lending fire, frost and storm.
func _lenders() -> void:
	var entries: Array[EnemyAdds] = []
	for element: StringName in [&"fire", &"frost", &"storm"]:
		var entry := EnemyAdds.new()
		entry.enemy = &"shooting_dummy"
		entry.count = 1
		entry.lends = element
		entries.append(entry)
	boss_data.phases[0].adds = entries


func test_all_that_lend_lend_together_and_each_fall_takes_its_own() -> void:
	_lenders()
	boss_data.staffs = [_staff_of([&"", &"", &"", &"bolt"], 4), _staff_of([&"fire", &"bolt"], 2), _staff_of([&"bolt"], 3)] as Array[StaffCards]
	var boss: Actor = _start(1)
	# Its AI presses nothing: only what is lent changes its staffs.
	boss.controller.set_physics_process(false)
	_begin(boss)
	var called: Array[Actor] = _called()
	check_equal(boss.caster.lent.keys(), [&"fire", &"frost", &"storm"] as Array[StringName], "every one lends, in the order they were raised")
	_free_staffs(boss)
	check_equal(_casts(boss), [&"bolt", &"fire", &"frost", &"storm"] as Array[StringName], "a staff with room takes them all")
	check_equal(_casts(boss, 1), [&"bolt", &"fire"] as Array[StringName], "a full one stays as it is")
	check_equal(_casts(boss, 2), [&"bolt", &"fire", &"frost"] as Array[StringName], "one with two free places takes the first two")
	check_equal(boss.caster.cards_of(0), [&"", &"", &"", &"bolt"] as Array[StringName], "the cards it holds stay its own")
	_kill(called[1])
	check_equal(boss.caster.lent.keys(), [&"fire", &"storm"] as Array[StringName], "one falls: its element alone goes")
	_free_staffs(boss)
	check_equal(_casts(boss, 2), [&"bolt", &"fire", &"storm"] as Array[StringName], "and the one that waited for a place comes in")
	_kill(called[0])
	_kill(called[2])
	_free_staffs(boss)
	check_equal(_casts(boss), [&"bolt"] as Array[StringName], "none left: its magic is plain")


## The first entry's add falls and rises again, last: the staff is as it was, whoever rose when.
func test_the_same_adds_standing_make_the_same_spell_in_whatever_order_they_rose() -> void:
	_lenders()
	boss_data.phases[0].adds[0].after_last = 0.5
	boss_data.phases[0].adds[0].wave_count = 1
	boss_data.staffs = [_staff_of([&"", &"", &"", &"bolt"], 4)] as Array[StaffCards]
	var boss: Actor = _start(1)
	boss.controller.set_physics_process(false)
	_begin(boss)
	_kill(_called()[0])
	_play(0.8)
	check_equal(boss.caster.lent.keys(), [&"frost", &"storm", &"fire"] as Array[StringName], "fire rose last")
	_free_staffs(boss)
	check_equal(_casts(boss), [&"bolt", &"fire", &"frost", &"storm"] as Array[StringName], "its place is the first all the same")


func test_two_that_lend_the_same_count_once_until_both_are_down() -> void:
	adds.lends = &"frost"
	adds.count = 2
	boss_data.staffs = [_staff_of([&"", &"", &"bolt"], 3)] as Array[StaffCards]
	var boss: Actor = _start(1)
	boss.controller.set_physics_process(false)
	_begin(boss)
	_free_staffs(boss)
	check_equal(_casts(boss), [&"bolt", &"frost"] as Array[StringName], "frost once")
	var called: Array[Actor] = _called()
	check_equal([called[0].tied_to, called[1].tied_to], [boss.id, boss.id], "both are tied to it")
	_kill(called[0])
	check_equal(boss.caster.lent.keys(), [&"frost"] as Array[StringName], "one falls: the other lends still")
	_kill(called[1])
	check_equal(boss.caster.lent.keys(), [] as Array[StringName], "both are down")


## Whom an add is tied to (what the threads are drawn by): its caller while it lends or holds, nobody else.
func test_an_add_is_tied_to_its_caller_while_it_lends_or_holds() -> void:
	_lenders()
	var entries: Array[EnemyAdds] = boss_data.phases[0].adds
	entries[1].lends = &""
	entries[1].holds = true
	entries[2].lends = &""
	var boss: Actor = _start(1)
	_begin(boss)
	var called: Array[Actor] = _called()
	check_equal([called[0].tied_to, called[0].tied_element], [boss.id, &"fire"], "one that lends")
	check_equal([called[1].tied_to, called[1].tied_element], [boss.id, &""], "one that holds")
	check_equal(called[2].tied_to, Actors.NONE, "a plain one is not")
	check_equal([called[0].seen.tied_to(), called[0].seen.tied_element()], [boss.id, &"fire"], "its view row says so")
	events.adds_dismissed.emit(boss.id, Phases.adds_key(0, 0))
	check_equal(called[0].tied_to, Actors.NONE, "let go, it is not any more")


## The boss's staffs take what they are due, whatever its AI winds up.
func _free_staffs(boss: Actor) -> void:
	for at in boss.caster.staff_count:
		spells.cancel_wind(boss.caster.number, at)
	boss.caster._take_lent()


func test_a_cast_winding_up_leaves_as_it_was_and_the_next_has_the_element() -> void:
	adds.lends = &"fire"
	adds.count = 1
	boss_data.staffs = [_staff_of([&"", &"bolt", &"bolt"], 3)] as Array[StaffCards]
	var boss: Actor = _start(1)
	var number: int = boss.caster.number
	var steps: int = 0
	check(boss.caster.cast(0, true, true) and boss.caster.is_winding(0), "it winds up a cast")
	var tag: int = spells.current_tag(number, 0)
	var turn: int = spells.cast_index(number, 0)
	_begin(boss)
	check_equal(boss.caster.lent, {&"fire": 0} as Dictionary[StringName, int], "fire is lent")
	while boss.caster.is_winding(0) and steps < 1200:
		check_equal(spells.current_tag(number, 0), tag, "the cast winding up is the one that leaves")
		tick.run(STEP)
		steps += 1
	while spells.current_tag(number, 0) == tag and steps < 1300:
		tick.run(STEP)
		steps += 1
	check(_casts(boss).has(&"fire"), "then it takes the element")
	check_equal(spells.cast_index(number, 0), (turn + 1) % 2, "and its cycle goes on")


## A cast asked in the air waits for the landing, and the lent card waits for it.
func test_a_cast_that_waits_for_a_landing_is_not_lost() -> void:
	adds.lends = &"fire"
	adds.count = 1
	var boss: Actor = _start(1)
	boss.caster._wait(0, true, true)
	# By hand: no step makes the waiting cast.
	boss.phases.begin(0)
	check_equal(boss.caster.lent, {&"fire": 0} as Dictionary[StringName, int], "fire is lent")
	boss.caster._take_lent()
	check(boss.caster.is_waiting(0), "the cast still waits")
	check(not _casts(boss).has(&"fire"), "so the staff is as it was")
	boss.caster.forget_waits()
	_free_staffs(boss)
	check(_casts(boss).has(&"fire"), "then it takes the element")


## The rows of `boss`'s live beams.
func _burning(boss: Actor) -> Array[int]:
	var beams: CarrierBeam = CarrierBeam.of(spells)
	var on: Array[int] = []
	for at in beams.beam_slots():
		if beams.beam_on(at) and beams.beam_caster(at) == boss.id:
			on.append(at)
	return on


## Casts staff 0 of `boss` and plays until a beam of its burns; its row.
func _burn(boss: Actor) -> int:
	boss.caster.cast(0, true, true)
	for at in 600:
		if not _burning(boss).is_empty():
			break
		tick.run(STEP)
	check_equal(_burning(boss).size(), 1, "its beam burns")
	return _burning(boss)[0]


## The beams that burn change as an element is lent and as each of those that lend falls, all still
## standing together; they burn on as they are. 1, 2 and 4 players.
func test_a_beam_that_burns_changes_with_what_is_lent() -> void:
	for players: int in [1, 2, 4]:
		_lenders()
		boss_data.staffs = [_staff_of([&"", &"", &"", &"hold", &"beam"], 5)] as Array[StaffCards]
		var boss: Actor = _start(players)
		boss.controller.set_physics_process(false)
		var beams: CarrierBeam = CarrierBeam.of(spells)
		var at: int = _burn(boss)
		var born: int = beams._bm_born[at]
		check_equal(beams.beam_elements(at), [] as Array[StringName], "plain")
		_begin(boss)
		tick.run(STEP)
		var all: Array[StringName] = [&"fire", &"frost", &"storm"]
		check_equal(beams.beam_elements(at), all, "%d players: at once, though its staff still holds it" % players)
		check(boss.caster.is_holding(0), "which it does")
		for add: Actor in _called():
			var element: StringName = add.tied_element
			_kill(add)
			tick.run(STEP)
			all.erase(element)
			check_equal(beams.beam_elements(at), all, "%s falls: its own alone goes" % element)
		check_equal([_burning(boss), beams._bm_born[at]], [[at], born], "the same beam all along")
		check_equal(all, [] as Array[StringName], "plain in the end")
		await _leave()


## One of a staff that is winding up its next cast changes too; the cast winding up leaves as it was and
## changes as it burns.
func test_a_beam_changes_while_its_staff_winds_up_the_next() -> void:
	adds.lends = &"fire"
	adds.count = 1
	boss_data.staffs = [_staff_of([&"", &"slow", &"slow", &"slow", &"beam"], 5)] as Array[StaffCards]
	var boss: Actor = _start(1)
	boss.controller.set_physics_process(false)
	var beams: CarrierBeam = CarrierBeam.of(spells)
	var at: int = _burn(boss)
	spells.ready_staff(boss.caster.number, 0)
	check(boss.caster.cast(0, true, true) and boss.caster.is_winding(0), "it winds up another")
	_begin(boss)
	tick.run(STEP)
	check_equal(beams.beam_elements(at), [&"fire"] as Array[StringName], "the one that burns is of fire at once")
	check(boss.caster.is_winding(0), "and the cast winds on")
	for step in 600:
		if not boss.caster.is_winding(0):
			break
		tick.run(STEP)
	tick.run(STEP)
	tick.run(STEP)
	for row in _burning(boss):
		check_equal(beams.beam_elements(row), [&"fire"] as Array[StringName], "and so is the next")


func test_where_a_lent_card_goes() -> void:
	var caster: Caster = _start(1).caster
	var cases: Array = [
		[[&"", &"bolt"], [&"fire", &"bolt"]],
		[[&"", &"", &"bolt"], [&"", &"fire", &"bolt"]],
		[[&"", &"bolt", &"", &"beam"], [&"fire", &"bolt", &"fire", &"beam"]],
		[[&"", &"swift", &"bolt"], [&"fire", &"swift", &"bolt"]],
		[[&"swift", &"bolt", &""], [&"fire", &"swift", &"bolt"]],
		[[&"swift", &"bolt"], [&"swift", &"bolt"]],
		[[&"", &"swift"], [&"", &"swift"]],
	]
	for row: Array in cases:
		var cards: Array[StringName] = []
		cards.assign(row[0])
		var levels := PackedInt32Array()
		for at in cards.size():
			levels.append(at + 1 if cards[at] != &"" else 1)
		var got: Array = caster.with_lent(cards, levels, {&"fire": 0})
		check_equal(Array(got[0] as Array[StringName]), row[1], "%s" % [row[0]])
		for at in cards.size():
			if cards[at] != &"":
				check_equal((got[1] as PackedInt32Array)[(got[0] as Array).find(cards[at])], at + 1, "%s: %s keeps its level" % [row[0], cards[at]])


## Several lent: the slots nearest each carrier, by their places; with too few, the first raised.
func test_where_several_lent_cards_go() -> void:
	var caster: Caster = _start(1).caster
	# Storm rose first, but its place is last.
	var lent: Dictionary[StringName, int] = {&"storm": 2, &"fire": 0, &"frost": 1}
	var cases: Array = [
		[[&"", &"", &"", &"bolt"], [&"fire", &"frost", &"storm", &"bolt"]],
		[[&"", &"", &"", &"", &"bolt"], [&"", &"fire", &"frost", &"storm", &"bolt"]],
		[[&"", &"bolt"], [&"storm", &"bolt"]],
		[[&"", &"swift", &"", &"bolt"], [&"fire", &"swift", &"storm", &"bolt"]],
		[[&"", &"bolt", &"", &"", &"beam"], [&"storm", &"bolt", &"fire", &"storm", &"beam"]],
		[[&"swift", &"bolt", &"", &""], [&"fire", &"storm", &"swift", &"bolt"]],
		[[&"swift", &"bolt"], [&"swift", &"bolt"]],
	]
	for row: Array in cases:
		var cards: Array[StringName] = []
		cards.assign(row[0])
		var levels := PackedInt32Array()
		for at in cards.size():
			levels.append(at + 1 if cards[at] != &"" else 1)
		var got: Array = caster.with_lent(cards, levels, lent)
		check_equal(Array(got[0] as Array[StringName]), row[1], "%s" % [row[0]])
		check_equal((got[1] as PackedInt32Array).size(), cards.size(), "%s: a level a slot" % [row[0]])
		for at in cards.size():
			if cards[at] != &"":
				check_equal((got[1] as PackedInt32Array)[(got[0] as Array).find(cards[at])], at + 1, "%s: %s keeps its level" % [row[0], cards[at]])


func test_a_possessor_never_sees_the_lent_card_among_the_staff_s() -> void:
	adds.lends = &"fire"
	adds.count = 1
	var boss: Actor = _start(1)
	_begin(boss)
	_free_staffs(boss)
	check(Possession.begin(flow.get_wizard(0), boss, 2.0) != null, "a wizard possesses the boss")
	check_equal(boss.caster.cards_of(0), [&"", &"bolt", &""] as Array[StringName], "its own cards alone")
	check(_casts(boss).has(&"fire"), "it still casts with the element")
	boss.inventory.replace_hands([boss_data.staffs[0].staff] as Array[StaffBase], [[&"beam"]])
	check(_casts(boss).has(&"fire") and _casts(boss).has(&"beam"), "new cards take it too: %s" % [_casts(boss)])


# --- Circling a body ----------------------------------------------------------------------

func _ring(count: int, speed: float = 40.0) -> void:
	adds.count = count
	adds.circle_radius = 60.0
	adds.circle_speed = speed


## Each add's angle from the boss, in degrees, and how far off its circle the worst is.
func _angles(boss: Actor) -> Array:
	var angles := PackedFloat64Array()
	var off: float = 0.0
	for add: Actor in _called():
		var way: Vector2 = add.place() - boss.place()
		angles.append(rad_to_deg(way.angle()))
		off = maxf(off, absf(way.length() - 60.0))
	return [angles, off]


func test_adds_slide_to_their_places_and_go_round() -> void:
	for speed: float in [40.0, -40.0]:
		_ring(4, speed)
		var boss: Actor = _start(1)
		_begin(boss)
		var before: PackedVector2Array = []
		for add: Actor in _called():
			before.append(add.place())
		_play(0.3)
		for at in 4:
			check(_called()[at].place().is_equal_approx(before[at]), "one still rising stands")
		var last: Vector2 = _called()[0].place()
		for at in 90:
			tick.run(STEP)
			var now: Vector2 = _called()[0].place()
			check(now.distance_to(last) <= adds.circle_slide * STEP + 0.01, "it slides, never jumps")
			last = now
		var there: Array = _angles(boss)
		check(there[1] < 1.5, "on the circle: %s off" % there[1])
		for at in 4:
			check(absf(absf(angle_difference(deg_to_rad(there[0][at]), deg_to_rad(there[0][(at + 1) % 4]))) - PI / 2.0) < 0.05 or absf(absf(angle_difference(deg_to_rad(there[0][at]), deg_to_rad(there[0][(at + 1) % 4]))) - PI) < 0.05, "evenly round")
		_play(0.5)
		var turned: float = rad_to_deg(angle_difference(deg_to_rad(there[0][0]), deg_to_rad((_angles(boss)[0] as PackedFloat64Array)[0])))
		check(absf(turned - speed * 0.5) < 1.5, "speed %s: turned %s in half a second" % [speed, turned])
		await _leave()


func test_a_fallen_one_leaves_a_hole_the_next_fills() -> void:
	_ring(4)
	adds.every = 1000.0
	adds.wave_count = 1
	adds.cap = 4
	var boss: Actor = _start(1)
	_begin(boss)
	_play(2.0)
	var places: PackedInt32Array = flow.adds_circles.places.duplicate()
	places.sort()
	check_equal(places, PackedInt32Array([0, 1, 2, 3]), "four places taken")
	var hole: int = flow.adds_circles.places[1]
	_kill(flow.adds_circles.adds[1] as Actor)
	_play(0.5)
	check_equal(flow.adds_circles.adds.size(), 3, "its place is empty")
	check(_angles(boss)[1] < 1.5, "the others keep theirs")
	events.adds_requested.emit(boss.id, adds, 0, true)
	check_equal(flow.adds_circles.places[3], hole, "the next takes the hole")
	check_equal(flow.adds_circles.of[3], 4, "of the same four")


func test_a_full_circle_makes_room() -> void:
	_ring(2)
	var boss: Actor = _start(1)
	_begin(boss)
	events.adds_requested.emit(boss.id, adds, 0, false)
	check_equal(flow.adds_circles.of, PackedInt32Array([4, 4, 4, 4]), "four places")
	_play(2.5)
	check(_angles(boss)[1] < 1.5, "all on it")


func test_a_possessed_add_is_its_driver_s_and_slides_back() -> void:
	_ring(3)
	var boss: Actor = _start(1)
	_begin(boss)
	_play(2.0)
	var add: Actor = _called()[0]
	check(Possession.begin(flow.get_wizard(0), add, 1.0) != null, "a wizard possesses an add")
	_play(0.1)
	check(not add.mover.gliding, "it no longer glides")
	var stood: Vector2 = add.place()
	_play(0.5)
	check(add.place().distance_to(stood) < 1.0, "its driver stands still, so it does")
	check_equal(boss.phases.adds_left(), 3, "still the boss's")
	_play(2.0)
	check(add.possessed_by == null and add.mover.gliding, "back on the circle after")
	check(_angles(boss)[1] < 1.5, "at its place: %s off" % _angles(boss)[1])


func test_an_add_let_go_over_a_hole_or_in_a_prop_glides_to_the_ground() -> void:
	for over_hole: bool in [true, false]:
		_ring(1, 0.0)
		var boss: Actor = _start(1)
		_begin(boss)
		_play(2.0)
		var add: Actor = _called()[0]
		var spot: Vector2 = add.place()
		if over_hole:
			root.get_node("Projectiles").call("set_holes", [Rect2(spot - Vector2(20, 20), Vector2(40, 40))] as Array[Rect2])
		else:
			_crate(boss, spot - boss.place())
		_play(0.2)
		check(add.place().distance_to(spot) < 1.0, "it stays at its place over it")
		check(Possession.begin(flow.get_wizard(0), add, 3.0) != null, "possessed there")
		var last: Vector2 = add.place()
		for at in 60:
			tick.run(STEP)
			check(add.place().distance_to(last) <= adds.circle_slide * STEP + 0.01, "it glides, no jump: %s" % add.place().distance_to(last))
			check(not add.is_falling(), "and does not fall")
			last = add.place()
		check(not add.mover.gliding, "then it is its driver's")
		var grid: RoomGrid = root.get_node("Projectiles").call("grid")
		check(grid.circle_blocked(spot, add.wall_radius(), true), "the spot was no ground to stand on (hole %s)" % over_hole)
		check(not grid.circle_blocked(last, add.wall_radius(), true), "and it stands on clear ground (hole %s)" % over_hole)
		await _leave()


## A caller that fades away to elsewhere (`FadeAway`, graveyard GY13): its circle goes with its place,
## the adds sliding over, and an element lent while it is gone is on its staff when it is back.
func test_a_caller_that_fades_away_keeps_its_circle_and_takes_a_lent_element() -> void:
	_ring(3)
	boss_data.relics = [&"glimmer_cape"] as Array[StringName]
	var boss: Actor = _start(1)
	_begin(boss)
	_play(2.0)
	boss.caster.cancel_winds()
	check(boss.fade.start(FadeMove.new()), "it fades")
	var lasts: Dictionary = {}
	var lent: bool = false
	for i in 600:
		for add: Actor in _called():
			lasts[add.id] = add.place()
		tick.run(STEP)
		for add: Actor in _called():
			# Two that brush past each other on the way push one another a little on top of the slide.
			check(add.place().distance_to(lasts[add.id]) <= adds.circle_slide * STEP * 2.0, "its adds slide, never jump: %s to %s" % [lasts[add.id], add.place()])
		if boss.is_gone() and not lent:
			lent = true
			# On open floor, so no wall holds an add off the circle.
			boss.set_place(MIDDLE + Vector2(-90.0, 0.0))
			boss.caster.lend({&"fire": 0})
	check(lent and not boss.fade.is_fading(), "it was gone and is back")
	check_equal(_called().size(), 3, "with all its adds")
	check(_angles(boss)[1] < 1.5, "on their circle round it: %s off" % _angles(boss)[1])
	check_equal(boss.caster._lent_due, 0, "its staffs took the element")
	boss_data.relics = [] as Array[StringName]


func test_a_possessed_caller_keeps_its_circle_and_a_dead_one_lets_go() -> void:
	_ring(3)
	adds.stays = true
	var boss: Actor = _start(2)
	_begin(boss)
	_play(2.0)
	check(Possession.begin(flow.get_wizard(0), boss, 0.5) != null, "a wizard possesses the boss")
	_play(0.4)
	check(_angles(boss)[1] < 1.5, "they go round it still")
	_play(0.5)
	combat.call("hit", -1, boss, 100000.0)
	_play(0.1)
	check_equal(_called().size(), 3, "they stay")
	check(flow.adds_circles.adds.is_empty(), "no circle")
	for add: Actor in _called():
		check(not add.mover.gliding, "each by itself")


func test_a_circling_add_passes_a_prop_and_stops_at_a_wall() -> void:
	_ring(1, 90.0)
	var boss: Actor = _start(1)
	for at in 8:
		_crate(boss, Vector2.RIGHT.rotated(TAU * at / 8.0) * 60.0)
	_begin(boss)
	_play(5.0)
	check(_angles(boss)[1] < 1.5, "past the crates in its way: %s off" % _angles(boss)[1])
	check_equal(flow.contents.with_role(ROLE).size(), 8, "which stand")
	adds.circle_radius = 1000.0
	adds.circle_slide = 2000.0
	_play(1.0)
	var add: Actor = _called()[0]
	check(not bool(root.get_node("Projectiles").call("circle_blocked", add.place(), add.wall_radius() - 0.5)), "never in a wall")


# --- All of it through a snapshot ---------------------------------------------------------

## Mid-call, some still sliding, an element lent and a prop still to wake: played on, then restored and
## played on again, the state is the same at every tick.
func test_restored_mid_call_it_plays_on_the_same() -> void:
	_wake()
	_ring(4)
	adds.gap = 0.4
	adds.lends = &"frost"
	adds.health = 5.0
	adds.leaves_prop = true
	adds.leaves_state = &"broken"
	adds.after_last = 0.5
	adds.wave_count = 2
	adds.staffs = [_staff_of([&"bolt"], 1)] as Array[StaffCards]
	var boss: Actor = _start(2)
	for at in 3:
		_crate(boss, Vector2(40 + 25 * at, 20))
	_begin(boss)
	_play(1.0)
	var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	check(not flow.adds_calls.callers.is_empty(), "taken mid-call")
	var first: Array[Dictionary] = []
	for round in 2:
		if round == 1:
			check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
		for at in 240:
			if at == 90:
				# As in the steps the tick then runs: what goes and comes is changed at its close.
				TreeLater.holding = true
				Sim.stepping = tick.sim
				combat.call("hit", -1, _called()[0], 100000.0)
			tick.run(STEP)
			if round == 0:
				first.append(_hashes())
			else:
				var now: Dictionary = _hashes()
				var parted: Array = now.keys().filter(func(area: Variant) -> bool: return now[area] != first[at][area])
				if not parted.is_empty():
					check(false, "tick %d: the state parted in %s" % [at, parted])
					return
	check_equal(flow.contents.with_role(ROLE).size(), 1, "the killed one left its prop")
	check(_called().size() >= 3, "and all came: %d" % _called().size())
