extends "res://tests/support/suite.gd"
## More ways for a body to call its adds (graveyard GY11, `EnemyAdds`), on the real autoloads and the
## real tick, with a test boss made here (test_flow_adds.gd's way): adds that wake props and leave them
## behind, come one after another and again after the last fell, have numbers of their own, lend their
## caller an element and circle it. 1, 2 and 4 players, with possessions, and through a snapshot.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const CRATE: PropBase = preload("res://content/props/crate/crate.tres")
const BOSS_ID: StringName = &"test_adds_more_boss"
const LAIR: StringName = &"test_adds_more_lair"
const ROLE: StringName = &"test_wakes"
const OTHER_ROLE: StringName = &"test_wakes_too"
const MIDDLE: Vector2 = Vector2(320.0, 170.0)
const STEP: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var spells: SpellsScript
var tick: TickScript
var registry: Node
var was_run: StringName
var boss_data: EnemyBase
## The one entry of the boss's one phase, new each test.
var adds: EnemyAdds
var woken: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	spells = root.get_node("Spells") as SpellsScript
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	woken = 0
	events.prop_woken.connect(_on_prop_woken)
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		registry.call("add", &"bosses", _make_boss())
	boss_data = registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	adds = EnemyAdds.new()
	adds.enemy = &"shooting_dummy"
	adds.count = 3
	boss_data.phases[0].adds = [adds] as Array[EnemyAdds]
	boss_data.staffs = [_staff_of([&"", &"bolt"], 3)] as Array[StaffCards]
	was_run = flow.run_id_to_play
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	events.prop_woken.disconnect(_on_prop_woken)
	await _leave()
	flow.world_parent = null
	flow.run_id_to_play = was_run


func _on_prop_woken(_actor: int, _prop: Node) -> void:
	woken += 1


func _make_boss() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"shooting_dummy") as EnemyBase).duplicate() as EnemyBase
	data.id = BOSS_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.max_health = 100.0
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.transition = 0.0
	data.phases = [phase] as Array[EnemyPhase]
	return data


func _staff_of(cards: Array[StringName], slots: int) -> StaffCards:
	var staff: StaffBase = (registry.call("get_resource", &"enemies", &"shooting_dummy") as EnemyBase).staffs[0].staff.duplicate() as StaffBase
	staff.slots = slots
	staff.max_mana = 1000.0
	return StaffCards.make(staff, cards)


## A run of `count` wizards nothing hurts, its boss in the room.
func _start(count: int) -> Actor:
	for index in count:
		input.call("add_virtual_device", index)
	events.play_requested.emit(0)
	Spawning.land(flow)
	for index in count:
		flow.get_wizard(index).health.invincible = true
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data == boss_data:
			# Out in the open, clear of the walls all round.
			(enemy as Actor).set_place(MIDDLE)
			return enemy as Actor
	return null


## Its phase starts in a tick, as in a fight: half its health is gone.
func _begin(boss: Actor) -> void:
	boss.health.take(60.0)
	tick.run(STEP)
	check_equal(boss.phases.current, 0, "its phase starts")


func _leave() -> void:
	TreeLater.holding = false
	Sim.stepping = null
	flow.stop_run()
	for index in 4:
		input.call("leave", index)
	await commands_applied()


func _called() -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data.id != BOSS_ID:
			found.append(enemy as Actor)
	return found


func _play(seconds: float) -> void:
	for at in roundi(seconds / STEP):
		tick.run(STEP)


func _kill(body: Actor) -> void:
	Spawning.land_bodies([body])
	combat.call("hit", -1, body, 100000.0)


## A crate of `role` at `off` from the boss.
func _crate(boss: Actor, off: Vector2, role: StringName = ROLE) -> Actor:
	var data: PropBase = CRATE.duplicate() as PropBase
	data.role = role
	return flow.contents.stand_prop(flow.world, data, boss.position + off) as Actor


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


func test_the_last_raised_lends_its_element_and_the_next_when_it_falls() -> void:
	_lenders()
	boss_data.staffs = [_staff_of([&"", &"bolt"], 2), _staff_of([&"fire", &"bolt"], 2), _staff_of([&"bolt"], 2)] as Array[StaffCards]
	var boss: Actor = _start(1)
	# Its AI presses nothing: only what is lent changes its staffs.
	boss.controller.set_physics_process(false)
	_begin(boss)
	var called: Array[Actor] = _called()
	check_equal(boss.caster.lent, &"storm", "the last raised lends")
	_free_staffs(boss)
	check(_casts(boss).has(&"storm"), "a staff with a free place takes it: %s" % [_casts(boss)])
	check(not _casts(boss, 1).has(&"storm"), "a full one stays as it is: %s" % [_casts(boss, 1)])
	check(_casts(boss, 2).has(&"storm"), "a free place after its cards does too: %s" % [_casts(boss, 2)])
	check_equal(boss.caster.cards_of(0), [&"", &"bolt"] as Array[StringName], "the cards it holds stay its own")
	_kill(called[0])
	check_equal(boss.caster.lent, &"storm", "an earlier one falls: nothing changes")
	_kill(called[2])
	check_equal(boss.caster.lent, &"frost", "the last falls: the next one's")
	_free_staffs(boss)
	check(_casts(boss).has(&"frost") and not _casts(boss).has(&"storm"), "taken on: %s" % [_casts(boss)])
	_kill(called[1])
	_free_staffs(boss)
	check_equal(_casts(boss), [&"bolt"] as Array[StringName], "none left: its magic is plain")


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
	check_equal(boss.caster.lent, &"fire", "fire is lent")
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
	check_equal(boss.caster.lent, &"fire", "fire is lent")
	boss.caster._take_lent()
	check(boss.caster.is_waiting(0), "the cast still waits")
	check(not _casts(boss).has(&"fire"), "so the staff is as it was")
	boss.caster.forget_waits()
	_free_staffs(boss)
	check(_casts(boss).has(&"fire"), "then it takes the element")


## A beam that burns (and a bolt in the air) keeps what it was cast with: it is the old build's.
func test_a_beam_that_burns_keeps_its_element() -> void:
	adds.lends = &"fire"
	adds.count = 1
	boss_data.staffs = [_staff_of([&"", &"linger", &"beam"], 3)] as Array[StaffCards]
	var boss: Actor = _start(1)
	var number: int = boss.caster.number
	var tag: int = spells.current_tag(number, 0)
	var steps: int = 0
	boss.caster.cast(0, true, true)
	while spells._live.get(tag, 0) == 0 and steps < 600:
		tick.run(STEP)
		steps += 1
	check(spells._live.get(tag, 0) > 0, "its beam burns")
	_begin(boss)
	tick.run(STEP)
	tick.run(STEP)
	check(spells.current_tag(number, 0) != tag, "the staff is free, so it takes the element")
	check(spells._live.get(tag, 0) > 0, "the beam burns on")
	check(not spells.cards_of(tag).has(&"fire"), "as it was cast")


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
		var got: Array = caster.with_lent(cards, levels, &"fire")
		check_equal(Array(got[0] as Array[StringName]), row[1], "%s" % [row[0]])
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
	var was: AIProfile = boss_data.profile
	var move := FadeMove.new()
	move.clearance = 0.0
	move.every = 1000.0
	boss_data.profile = (was if was != null else AIProfile.new()).duplicate() as AIProfile
	boss_data.profile.fade = move
	var boss: Actor = _start(1)
	_begin(boss)
	_play(2.0)
	boss.caster.cancel_winds()
	boss.fade.rested = move.every
	var from: Vector2 = boss.place()
	check(boss.fade.start(move), "it fades")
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
			check(boss.place().distance_to(from) >= FadeAway.LEAST_WAY, "elsewhere")
			# On open floor, so no wall holds an add off the circle.
			boss.set_place(MIDDLE + Vector2(-90.0, 0.0))
			boss.caster.lend(&"fire")
	check(lent and not boss.fade.is_fading(), "it was gone and is back")
	check_equal(_called().size(), 3, "with all its adds")
	check(_angles(boss)[1] < 1.5, "on their circle round it: %s off" % _angles(boss)[1])
	check_equal(boss.caster._lent_due, 0, "its staffs took the element")
	boss_data.profile = was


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

func _hashes() -> Dictionary:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.areas(tick.state_areas(), walk)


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
