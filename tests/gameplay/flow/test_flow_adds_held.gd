extends "res://tests/gameplay/flow/fixtures/adds_games.gd"
## Phases that are held, dazed and clear the air (graveyard GY12, `EnemyPhase`, `EnemyAdds.holds`,
## `EnemyAdds.dazes`), with a test boss made in the test: unhurt while its holders live or are to come,
## dazed and hurt more as the last falls, free with no daze when their time is up, and nothing of its
## magic or its earlier phase's adds left as a phase clears the air. With 1, 2 and 4 players, with
## possessions, and through a snapshot.

const TAKES: float = 1.5


func _phase() -> EnemyPhase:
	return boss_data.phases[0]


## Its phase's adds hold it and daze it for `seconds`; for `most` seconds at the most.
func _holding(count: int, seconds: float = 1.0, most: float = 0.0) -> void:
	adds.count = count
	adds.holds = true
	adds.dazes = seconds > 0.0
	_phase().daze_seconds = seconds
	_phase().daze_takes = TAKES if seconds > 0.0 else 1.0
	_phase().held_most = most


## The shared boss's own profile, which a test may have changed.
var _profile: AIProfile = null


func before_each() -> void:
	super.before_each()
	_profile = boss_data.profile


## Puts the shared boss back as the next test expects it.
func after_each() -> void:
	var plain := EnemyPhase.new()
	plain.health_below = 0.5
	plain.transition = 0.0
	boss_data.phases = [plain] as Array[EnemyPhase]
	boss_data.profile = _profile
	await super.after_each()


func _hit(body: Actor, amount: float) -> float:
	var before: float = body.health.health
	combat.call("hit", -1, body, amount)
	return before - body.health.health


func test_held_until_the_last_holder_falls_then_dazed_and_hurt_more() -> void:
	for players: int in [1, 2, 4]:
		_holding(2)
		adds.per_player = 1
		var boss: Actor = _start(players)
		_begin(boss)
		var holders: Array[Actor] = _called()
		check_equal(holders.size(), 1 + players, "%d players" % players)
		check(boss.phases.held and boss.health.is_protected(), "held")
		for at in holders.size():
			check_equal(_hit(boss, 10.0), 0.0, "unhurt with %d left" % (holders.size() - at))
			_kill(holders[at])
			if at < holders.size() - 1:
				tick.run(STEP)
		tick.run(STEP)
		check(not boss.phases.held and not boss.health.is_protected(), "free as the last falls")
		check(combat.call("dazed_left", boss) as float > 0.9, "and dazed")
		check_equal(_hit(boss, 4.0), 4.0 * TAKES, "a hit takes half as much again")
		_play(1.1)
		check_equal(combat.call("dazed_left", boss) as float, 0.0, "the daze ends")
		check_equal(_hit(boss, 4.0), 4.0, "and a hit takes its own again")
		await _leave()


## What a phase and its adds name for their moments is shown: on the body as its adds are called, on each as its
## thread is tied, on the body as each holder falls, and as the daze begins;
## a name it does not give shows nothing.
func test_its_moments_are_shown() -> void:
	_holding(2)
	_phase().holder_falls_cue = &"test_thread"
	_phase().daze_cue = &"test_fall"
	adds.called_cue = &"test_called"
	adds.tied_cue = &"test_tied"
	adds.wait = 0.2
	adds.gap = 0.3
	var heard: Array[StringName] = []
	var by: Array[int] = []
	var hear: Callable = func(a: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void:
		if cue in [&"test_thread", &"test_fall", &"test_called", &"test_tied", &""]:
			heard.append(cue)
			by.append(a)
	EventBus.of(root).cue_shown.connect(hear)
	var boss: Actor = _start(1)
	_begin(boss)
	check_equal(heard, [&"test_called"] as Array[StringName], "called, none standing yet")
	_play(0.8)
	var holders: Array[Actor] = _called()
	check_equal(heard, [&"test_called", &"test_tied", &"test_tied"] as Array[StringName], "one call, and a thread each")
	check_equal(by, [boss.id, holders[0].id, holders[1].id] as Array[int], "on the caller, then on each add")
	heard.clear()
	_kill(holders[0])
	_play(0.2)
	check_equal(heard, [&"test_thread"] as Array[StringName], "one falls")
	_kill(holders[1])
	_play(0.2)
	check_equal(heard, [&"test_thread", &"test_thread", &"test_fall"] as Array[StringName], "the last, and the daze")
	EventBus.of(root).cue_shown.disconnect(hear)


## The last holder falls while the body is faded out (`FadeAway`): it is dazed for the whole time as it
## comes back, and no part of it is lost while nothing could touch it.
func test_a_body_that_is_gone_is_freed_and_dazed_as_it_comes_back() -> void:
	_holding(1)
	boss_data.relics = [&"glimmer_cape"] as Array[StringName]
	var boss: Actor = _start(1)
	_begin(boss)
	boss.caster.cancel_winds()
	check(boss.fade.start(FadeMove.new()), "it fades")
	for at in 300:
		if boss.is_gone():
			break
		tick.run(STEP)
	check(boss.is_gone(), "it is gone")
	_kill(_called()[0])
	for at in 300:
		if not boss.is_gone():
			break
		check(combat.call("dazed_left", boss) as float == 0.0, "not dazed yet")
		tick.run(STEP)
	check(not boss.is_gone(), "it comes back")
	tick.run(STEP)
	check(not boss.phases.held, "free as it comes back")
	check(combat.call("dazed_left", boss) as float > 0.9, "and dazed for the whole time: %s" % combat.call("dazed_left", boss))
	boss_data.relics = [] as Array[StringName]


func test_held_from_the_call_while_its_holders_come_one_after_another() -> void:
	_holding(2)
	adds.gap = 0.5
	var boss: Actor = _start(1)
	_begin(boss)
	_kill(_called()[0])
	_play(0.2)
	check(boss.phases.held, "one is still to come")
	_play(0.5)
	check_equal(_called().size(), 1, "it came")
	_kill(_called()[0])
	tick.run(STEP)
	check(not boss.phases.held and boss.phases.daze_left > 0.0, "then it is free, and dazed")


func test_several_entries_hold_it_together() -> void:
	_holding(1)
	var other: EnemyAdds = adds.duplicate() as EnemyAdds
	_phase().adds = [adds, other] as Array[EnemyAdds]
	var boss: Actor = _start(1)
	_begin(boss)
	var holders: Array[Actor] = _called()
	_kill(holders[0])
	_play(0.1)
	check(boss.phases.held and boss.phases.daze_left == 0.0, "the other entry's still holds it")
	_kill(holders[1])
	tick.run(STEP)
	check(not boss.phases.held and boss.phases.daze_left > 0.0, "both are down")


func test_the_holders_crumble_when_their_time_is_up_with_no_daze() -> void:
	_holding(3, 1.0, 1.5)
	adds.gap = 1.0
	var boss: Actor = _start(1)
	_begin(boss)
	_play(1.4)
	check(boss.phases.held, "held still")
	_play(0.2)
	check(not boss.phases.held, "its time is up")
	_play(2.0)
	check(_called().is_empty(), "they crumbled, and the third never came: %d" % _called().size())
	check_equal(boss.phases.daze_left, 0.0, "with no daze")
	check_equal(combat.call("dazed_left", boss) as float, 0.0, "none at all")
	check_equal(_hit(boss, 4.0), 4.0, "it is open to harm")


func test_its_time_up_between_two_holders_leaves_no_daze_behind() -> void:
	_holding(2, 1.0, 0.5)
	adds.gap = 1.0
	var boss: Actor = _start(1)
	_begin(boss)
	_kill(_called()[0])
	_play(0.7)
	check(not boss.phases.held, "its time is up with nobody standing")
	check_equal(boss.phases.adds_left(), 0, "and none to come")
	_play(1.5)
	check(_called().is_empty(), "the second never came")
	check_equal([boss.phases.daze_left, combat.call("dazed_left", boss)], [0.0, 0.0], "no daze, now or later")


func test_adds_that_only_surround_it_daze_it_each_time_they_are_broken() -> void:
	_holding(2)
	adds.holds = false
	adds.after_last = 1.5
	adds.wave_count = 1
	var boss: Actor = _start(1)
	_begin(boss)
	check(not boss.phases.held, "nothing holds it")
	check_equal(_hit(boss, 1.0), 1.0, "it is hurt with them up")
	for add: Actor in _called():
		_kill(add)
	# The kills' hit-stop may hold a tick or two.
	_play(0.1)
	check(boss.phases.daze_left > 0.8, "dazed as the last falls")
	_play(1.6)
	check_equal(_called().size(), 1, "the ring is raised again")
	check_equal(boss.phases.daze_left, 0.0, "the daze is over")
	_kill(_called()[0])
	tick.run(STEP)
	check(boss.phases.daze_left > 0.9, "and it is dazed again")


func test_a_body_nobody_can_hold_is_not_held() -> void:
	_holding(2)
	adds.enemy = &"test_no_such_enemy"
	var boss: Actor = _start(1)
	_begin(boss)
	_play(0.2)
	check(not boss.phases.held and boss.phases.daze_left == 0.0, "no holder stood, so no hold and no daze")
	check_equal(_hit(boss, 1.0), 1.0, "it can be hurt")


func test_the_next_phase_waits_for_the_hold_and_the_daze() -> void:
	_holding(1)
	var after := EnemyPhase.new()
	after.health_below = 0.5
	after.transition = 0.0
	boss_data.phases = [_phase(), after] as Array[EnemyPhase]
	var boss: Actor = _start(1)
	_begin(boss)
	_play(0.5)
	check_equal(boss.phases.current, 0, "it waits while it is held")
	_kill(_called()[0])
	_play(0.5)
	check_equal(boss.phases.current, 0, "and while it is dazed")
	_play(0.6)
	check_equal(boss.phases.current, 1, "then it starts")


func test_a_possession_neither_holds_it_for_good_nor_frees_it() -> void:
	_holding(1, 1.0, 1.0)
	var boss: Actor = _start(2)
	_begin(boss)
	var holder: Actor = _called()[0]
	Spawning.land_bodies([holder])
	check(Possession.begin(flow.get_wizard(0), holder, 5.0) != null, "a wizard possesses its holder")
	check(Possession.begin(flow.get_wizard(1), boss, 5.0) != null, "and another the boss")
	_play(0.5)
	check(boss.phases.held and boss.health.is_protected(), "it is held still")
	_play(0.6)
	check(not boss.phases.held, "its time runs all the same")
	_play(0.2)
	check(_called().is_empty() and flow.get_wizard(0).controller != null, "the holder crumbled, its driver is back in its body")


## Combat's daze by itself: an ordinary one is as it was, and a phase's on top of it takes more.
func test_a_plain_daze_takes_no_more() -> void:
	adds.count = 0
	adds.wave_count = 1
	adds.every = 100.0
	var boss: Actor = _start(1)
	var stagger: CombatStagger = combat.get("stagger") as CombatStagger
	boss.health.max_health = 1000.0
	boss.health.health = 1000.0
	stagger.rescale(boss.id, 1000.0)
	if stagger.whole_of(boss.id) > 0.0 and stagger.dazes(boss.id):
		stagger.fill(boss.id, stagger.whole_of(boss.id))
	else:
		stagger.daze(boss.id, 2.0)
	check(absf(stagger.dazed_left(boss.id) - 2.0) < 0.01, "2 s, as ever")
	check_equal(_hit(boss, 4.0), 4.0, "and no more from a hit")
	combat.call("daze", boss, 0.5, 2.0)
	check(absf(stagger.dazed_left(boss.id) - 2.0) < 0.01, "of two dazes the longer stands")
	check_equal(_hit(boss, 4.0), 8.0, "with the higher share")
	stagger.empty(boss.id)
	check_equal(_hit(boss, 4.0), 4.0, "none once it is over")
	check(not combat.call("daze", 63, 1.0, 2.0), "nobody there")


# --- Clearing the air --------------------------------------------------------------------

func _live_of(actor: int) -> int:
	var many: int = 0
	for tag: int in spells._live:
		if SpellTag.caster_of(tag) == actor:
			many += spells._live[tag]
	return many


func _shots_of(actor: int) -> int:
	var shots: Node = root.get_node("Projectiles")
	var many: int = 0
	for slot in shots.get("_cap") as int:
		if shots.call("is_alive", slot) and (shots.get("_actor") as PackedInt32Array)[slot] == actor:
			many += 1
	return many


func test_a_phase_clears_the_air() -> void:
	# Each its own way to be alive: shots, a beam, a held field, a totem, a payload that waits and a pool.
	var builds: Array = [
		[&"nova", &"linger", &"bolt"], [&"linger", &"beam"], [&"hold", &"field"], [&"totem", &"bolt"],
		[&"on_expire", &"bolt", &"nova", &"bolt"], [&"pool"], [&"black_hole"], [&"saw"],
		[&"on_expire", &"dash", &"nova", &"bolt"], [&"dash", &"blast"], [&"totem", &"dash"],
		[&"timer", &"bolt", &"dash"],
	]
	for build: Array in builds:
		adds.count = 0
		adds.wave_count = 1
		adds.every = 100.0
		_phase().clears_air = true
		var cards: Array[StringName] = []
		cards.assign(build)
		boss_data.staffs = [_staff_of(cards, cards.size())] as Array[StaffCards]
		var boss: Actor = _start(1)
		var steps: int = 0
		boss.caster.cast(0, true, true)
		while _live_of(boss.id) == 0 and steps < 600:
			tick.run(STEP)
			steps += 1
		check(_live_of(boss.id) > 0, "%s: it is in the air" % [build])
		var wizard: Actor = flow.get_wizard(0)
		var theirs_of: StaffCards = _staff_of([&"linger", &"field"], 2)
		theirs_of.staff.wind_up = 0.0
		wizard.inventory.replace_hands([theirs_of.staff] as Array[StaffBase], [theirs_of.cards])
		wizard.caster.cast(0, true, true)
		_play(0.05)
		var theirs: int = _live_of(wizard.id)
		boss.controller = null
		boss.health.take(60.0)
		# A dash's hit may hold it a tick or two, and its pass ends at the step after.
		_play(0.1)
		check_equal(boss.phases.current, 0, "%s: its phase starts" % [build])
		check_equal([_live_of(boss.id), _shots_of(boss.id)], [0, 0], "%s: nothing of it is left" % [build])
		check(theirs > 0 and _live_of(wizard.id) > 0, "%s: a wizard's stays" % [build])
		_play(1.0)
		check_equal([_live_of(boss.id), _shots_of(boss.id)], [0, 0], "%s: and nothing comes of it later" % [build])
		check(root.find_children("*", "Totem", true, false).is_empty(), "%s: no totem stands" % [build])
		boss.caster.cast(0, true, true)
		steps = 0
		while _live_of(boss.id) == 0 and steps < 600:
			tick.run(STEP)
			steps += 1
		check(_live_of(boss.id) > 0, "%s: it casts on afterwards" % [build])
		await _leave()


## A move under way as the air clears: its body goes on to where it lands and pays nothing off there,
## a totem's dash neither.
func test_a_move_under_way_pays_nothing_off_once_the_air_is_clear() -> void:
	for build: Array in [[&"on_expire", &"dash", &"bolt"], [&"dash", &"blast"], [&"totem", &"on_expire", &"dash", &"bolt"]]:
		for clears: bool in [false, true]:
			adds.count = 0
			adds.wave_count = 1
			adds.every = 100.0
			_phase().clears_air = clears
			var cards: Array[StringName] = []
			cards.assign(build)
			boss_data.staffs = [_staff_of(cards, cards.size())] as Array[StaffCards]
			var boss: Actor = _start(1)
			boss.controller = null
			boss.aim = Vector2.RIGHT
			flow.get_wizard(0).set_place(MIDDLE + Vector2(0.0, 150.0))
			var dash: CarrierDash = CarrierDash.of(spells)
			boss.caster.cast(0, true, true)
			var steps: int = 0
			while dash._passes.is_empty() and steps < 600:
				tick.run(STEP)
				steps += 1
			check(not dash._passes.is_empty(), "%s: it dashes" % [build])
			var ended: Array[StringName] = []
			var on_ended: Callable = func(caster: int, card: StringName, _at: Vector2, _way: Vector2, _radius: float, _tint: Color, _look: Variant) -> void:
				if caster == boss.id:
					ended.append(card)
			boss.health.take(60.0)
			tick.run(STEP)
			check_equal(boss.phases.current, 0, "%s: its phase starts" % [build])
			events.carrier_ended.connect(on_ended)
			_play(1.0)
			events.carrier_ended.disconnect(on_ended)
			check_equal(ended.has(&"dash"), not clears, "%s: its end point (clears %s): %s" % [build, clears, ended])
			if clears:
				check_equal([_live_of(boss.id), _shots_of(boss.id), ended.size()], [0, 0, 0], "%s: nothing comes of it" % [build])
			await _leave()


func test_a_cast_winding_up_is_broken_as_the_air_clears() -> void:
	adds.count = 0
	adds.wave_count = 1
	adds.every = 100.0
	_phase().clears_air = true
	boss_data.staffs = [_staff_of([&"bolt"], 1)] as Array[StaffCards]
	boss_data.staffs[0].staff.wind_up = 1.0
	var boss: Actor = _start(1)
	boss.controller = null
	boss.caster.cast(0, true, true)
	check(boss.caster.is_winding(0), "it winds up")
	_begin(boss)
	check(not boss.caster.is_winding(0), "broken")
	_play(1.5)
	check_equal(_live_of(boss.id), 0, "it never left")


func test_the_adds_of_the_phase_before_crumble_and_never_count_as_the_new_one_s() -> void:
	adds.count = 3
	adds.gap = 0.4
	var staying: EnemyAdds = EnemyAdds.new()
	staying.enemy = adds.enemy
	staying.count = 1
	staying.stays = true
	_phase().adds = [adds, staying] as Array[EnemyAdds]
	var after := EnemyPhase.new()
	after.health_below = 0.2
	after.transition = 0.0
	after.clears_air = true
	after.daze_seconds = 1.0
	var holder: EnemyAdds = EnemyAdds.new()
	holder.enemy = adds.enemy
	holder.count = 1
	holder.holds = true
	holder.dazes = true
	after.adds = [holder] as Array[EnemyAdds]
	boss_data.phases = [_phase(), after] as Array[EnemyPhase]
	var boss: Actor = _start(1)
	_begin(boss)
	_play(0.5)
	check_equal(_called().size(), 3, "two of the first phase's and one that stays")
	boss.health.take(30.0)
	tick.run(STEP)
	check_equal(boss.phases.current, 1, "the next phase")
	check_equal(boss.phases.adds_left(), 1, "it counts its own alone")
	check(boss.phases.held and boss.phases.daze_left == 0.0, "held, with no daze for those that crumble")
	_play(2.0)
	check_equal(_called().size(), 2, "its own and the one that stays")
	check(boss.phases.held, "held still")


# --- Snapshots ---------------------------------------------------------------------------

func test_restored_while_held_and_while_dazed_it_plays_on_the_same() -> void:
	for dazed: bool in [false, true]:
		_holding(1, 1.0, 1.0)
		var boss: Actor = _start(2)
		_begin(boss)
		if dazed:
			_kill(_called()[0])
			tick.run(STEP)
			check(boss.phases.daze_left > 0.0, "dazed")
		_play(0.2)
		var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
		var first: Array[Dictionary] = []
		for round in 2:
			if round == 1:
				check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
			# What goes and comes in the steps is changed at the tick's close, as in a game.
			TreeLater.holding = true
			Sim.stepping = tick.sim
			for at in 90:
				tick.run(STEP)
				var now: Dictionary = _hashes()
				if round == 0:
					first.append(now)
				else:
					check_equal(now, first[at], "tick %d (dazed %s)" % [at, dazed])
		await _leave()
