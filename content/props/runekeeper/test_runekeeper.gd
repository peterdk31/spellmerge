extends "res://tests/support/suite.gd"
## The Runekeeper (hub awakening HA2, docs/milestones/hub-awakening.md, "The awakening"): a bent old
## staff carved with the island's runes, the awakening's target and the hub's guide (its role
## `guide`). Any hit, by any player and of any element, sends a pulse; any three hits wake it:
##
##     smoulder  any hit -> pulse_1   (entered: ring 1)          0.7 s -> stirred
##     pulse_1   any hit -> pulse_2                              (or the timer above)
##     stirred   any hit -> pulse_2   (entered: ring 2)          1.0 s -> roused
##     pulse_2   any hit -> pulse_3                              (or the timer above)
##     roused    any hit -> pulse_3   (entered: rings 3 and 4)   1.4 s -> awake
##
## There is no cooldown (the owner, 2026-12-04): a hit while it pulses sends the next pulse at once,
## so three hits wake it however fast they come, three in one tick too (a split volley, three seats).
## Its own rings never count (their end strikes round it, not on it). Its rings are of power 0 (its
## stats): they only touch what they strike (`Combat._powerless_touch`), so a prop hears its element
## and a wizard feels nothing. It resists chill fully, so frost never slows its pulses' timers.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")
const FIRE_PIT: PropBase = preload("res://content/props/fire_pit/fire_pit.tres")
const ALTAR: PropBase = preload("res://content/props/hub_altar/hub_altar.tres")

## Steps a second (the fixture's STEP is 1/16 s).
const PER_SECOND: int = 16
## Each pulse's time until it settles (its state's timer), in steps (0.7 s, 1.0 s, 1.4 s; a timer
## fires on the step its time is reached).
const SETTLE_1: int = 12
const SETTLE_2: int = 16
const SETTLE_3: int = 23
## The steps a hit's stop holds the body it lands on (`HitStop.SECONDS`, 0.04 s), its timers too.
const HELD: int = 2
## Every element a hit may carry (content/spells/elements; mend heals, which is no hit), plain first.
const ELEMENTS: Array[StringName] = [&"", &"fire", &"frost", &"lightning", &"oil", &"storm", &"void", &"water"]
## Every status an element puts on a body.
const STATUSES: Array[StringName] = [&"burn", &"chill", &"freeze", &"gust", &"hex", &"static", &"soak"]
## Steps the three hits of a play fall on, each after the pulse before it settled.
const HIT_AT: Array[int] = [2, 2 + SETTLE_1 + 3, 2 + SETTLE_1 + 3 + SETTLE_2 + 3]
## Steps three fast hits fall on: one a step, each while the pulse before it runs.
const FAST_AT: Array[int] = [2, 3, 4]
## How long a play runs: past the last pulse and its rings.
const PLAY: int = 2 + SETTLE_1 + 3 + SETTLE_2 + 3 + SETTLE_3 + 8

var _world: Fixture
## The casts that left, as [caster number, staff].
var _left: Array = []


func before_each() -> void:
	_world = _fresh()


func after_each() -> void:
	_world.free_all()


func _fresh() -> Fixture:
	var world := Fixture.new(root)
	world.projectiles.set_cap(512)
	_left.clear()
	world.bus.cast_left.connect(func(caster: int, staff: int) -> void: _left.append([caster, staff]))
	return world


func _keeper(at: Vector2 = Vector2.ZERO) -> Actor:
	return _world.add(PropBody.make(KEEPER), at)


func _state(body: Actor) -> StringName:
	return body.state_triggers.state_id()


## The casts `keeper`'s staff `staff` (0-3) made.
func _casts(keeper: Actor, staff: int) -> int:
	return _left.count([keeper.caster_number(), staff])


## Every pulse `keeper` sent (its four staffs' casts).
func _pulses(keeper: Actor) -> int:
	return _casts(keeper, 0) + _casts(keeper, 1) + _casts(keeper, 2) + _casts(keeper, 3)


## A wizard (the wizards' team) that only stands and is hurt, at `at`, with full health.
func _wizard(at: Vector2) -> Actor:
	var mind := Fixture.Scripted.new()
	mind.team = ActorsScript.TEAM_WIZARDS
	var body: Actor = _world.actor(at, [&"health", &"hurtbox"], mind)
	body.health.max_health = 100.0
	body.health.reset(100.0)
	return body


## Every status the elements put on a body, that `body` has now.
func _statuses(body: Actor) -> Array[StringName]:
	var found: Array[StringName] = []
	for status in STATUSES:
		if _world.combat.has_status(body, status):
			found.append(status)
	return found


## A plain hit on `keeper` (as a bolt's, of no element), heard at once.
func _hit(keeper: Actor) -> void:
	_world.combat.hit(ActorsScript.NONE, keeper, 1.0)


## A shooter of `cards` 40 px left of `keeper`'s body (`dy` px lower), aimed at it, not yet cast.
func _shooter(keeper: Actor, cards: Array[StringName], dy: float = 0.0) -> Actor:
	var at: Vector2 = keeper.global_position + keeper.body_offset + Vector2(-40.0, dy)
	var shooter: Actor = _world.actor(at, [&"caster"], Fixture.Scripted.new(), [cards])
	shooter.aim = Vector2.RIGHT
	shooter.set_local_place(shooter.position + at - shooter.muzzle_position())
	return shooter


## Wakes `keeper` to `state` (`stirred` or `roused`) by plain hits, each after the pulse before it settled.
func _wake_to(keeper: Actor, state: StringName) -> void:
	var cools: Array[int] = [SETTLE_1, SETTLE_2]
	var path: Array[StringName] = [&"stirred", &"roused"]
	for i in path.find(state) + 1:
		_hit(keeper)
		_world.run(cools[i] + HELD)
	check_equal(_state(keeper), state, "woken to %s" % state)


# --- The check first: a ring of power 0 ----------------------------------------------------------

## HA2 checks first: a power-0 pulse of plain, void and fire (each of its four staffs) lands on a
## prop as its `element_hit` and puts no damage, no status and no shove on a wizard inside it.
func test_a_power_0_pulse_lands_on_a_prop_and_spares_a_wizard() -> void:
	var elements: Array[StringName] = [&"", &"", &"void", &"fire"]
	for staff in 4:
		_world.free_all()
		_world = _fresh()
		var keeper: Actor = _keeper()
		var target: Actor = _keeper(Vector2(60, 0))
		var hits: Array = []
		target.damaged.connect(func(_by: int, amount: float, hit: StringName) -> void: hits.append([hit, amount]))
		# (The target's own ring then reaches the first, whose next ring reaches the target again: with
		# no cooldown the two wake each other on, so the state the hit first sent it to is read.)
		var entered: Array[StringName] = []
		target.state_triggers.entered.connect(func(state: StringName) -> void: entered.append(state))
		var wizard: Actor = _wizard(Vector2(-50, 0))
		var place: Vector2 = wizard.position
		check(keeper.caster.cast(staff), "staff %d casts" % (staff + 1))
		_world.run(6)
		check_equal(hits.slice(0, 1), [[elements[staff], 0.0]], "staff %d: its ring lands on the prop, of its element, as 0" % (staff + 1))
		check_equal(entered.slice(0, 1), [&"pulse_1"] as Array[StringName], "staff %d: as the prop's element_hit" % (staff + 1))
		check_equal(wizard.health.health, 100.0, "staff %d: no damage on the wizard" % (staff + 1))
		check_equal(_statuses(wizard), [] as Array[StringName], "staff %d: no status on the wizard" % (staff + 1))
		check(wizard.position.distance_to(place) < 0.01, "staff %d: nor a shove (%s)" % [staff + 1, wizard.position - place])


# --- What it is ----------------------------------------------------------------------------------

func test_it_is_sound() -> void:
	check_equal(KEEPER.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(KEEPER.look_problems(), PackedStringArray(), "its looks")
	check_equal(KEEPER.role, PropBase.ROLE_GUIDE, "the guide (so never in the hub's prop yard)")
	check_equal(KEEPER.stats.power, 0.0, "its rings hurt nobody")
	check_equal(KEEPER.stats.resist_chill, 1.0, "frost never slows its pulses' timers")


func test_it_stands_in_the_way_keeps_time_and_nothing_hurts_it() -> void:
	var keeper: Actor = _keeper()
	check(keeper.footprint.solid and keeper.hurtbox.is_on(), "it blocks, and hits land on it")
	check(keeper.health.invincible, "and hurt it not")
	check(keeper.state_triggers.keeps_time(), "its pulses settle by timers: it keeps time")
	check_equal(_world.table.still[keeper.id], 0, "so the actor table steps it, and its pools refill")
	check_equal(_state(keeper), &"smoulder", "it starts asleep")


func test_its_rings_reach_further_each_pulse() -> void:
	var reaches: Array[float] = []
	for staff in 4:
		var held: StaffCards = KEEPER.staffs[staff]
		var compiled: CompiledStaff = _world.spells.compile_staff(held.cards, held.staff, KEEPER.stats.spell_scale)
		check(compiled.wasted.is_empty(), "staff %d wastes no card (%s)" % [staff + 1, compiled.wasted])
		check_equal(compiled.nodes.size(), 1, "staff %d casts one spell" % (staff + 1))
		var spell: CompiledSpell = compiled.nodes[0]
		check_equal(spell.carrier, &"pulse", "staff %d casts a ring" % (staff + 1))
		reaches.append(spell.speed * spell.lifetime)
	check(reaches[0] > 80.0 and reaches[0] < 120.0, "ring 1 about 100 units (%s)" % reaches[0])
	check(reaches[1] > 230.0 and reaches[1] < 320.0, "ring 2 about 294 (%s)" % reaches[1])
	# Ring 3 the whole island and every islet (meta progression MP8; the farthest islet floor is about
	# 620 from it, tests/gameplay/flow/test_hub_awakening.gd), about 892. Bigger grows a ring's reach
	# as much as its look (the owner, 2026-12-18), so its staffs hold a Faster less than before.
	check(reaches[2] > 800.0 and reaches[2] < 940.0, "ring 3 the whole island and its islets, about 892 (%s)" % reaches[2])
	check_equal(reaches[3], reaches[2], "ring 4, fire, the same ring")


# --- Hits ----------------------------------------------------------------------------------------

func test_any_hit_of_any_element_sends_the_first_pulse() -> void:
	for element in ELEMENTS:
		_world.free_all()
		_world = _fresh()
		var keeper: Actor = _keeper()
		var landed: Array[StringName] = _world.shoot(keeper, element)
		check_equal(landed.slice(0, 1), [element] as Array[StringName], "a %s bolt lands" % (element if element != &"" else "plain"))
		check_equal(_state(keeper), &"pulse_1", "and sends the first pulse")
		check_equal(_casts(keeper, 0), 1, "ring 1 goes out")


func test_a_mend_bolt_heals_which_is_no_hit() -> void:
	var keeper: Actor = _keeper()
	check_equal(_world.shoot(keeper, &"mend"), [] as Array[StringName], "no hit lands")
	check_equal(_state(keeper), &"smoulder", "it sleeps on")


func test_a_hit_while_it_pulses_sends_the_next_pulse_at_once() -> void:
	var keeper: Actor = _keeper()
	var settles: Array[int] = [SETTLE_1, SETTLE_2, SETTLE_3]
	var pulsing: Array[StringName] = [&"pulse_1", &"pulse_2", &"pulse_3"]
	_hit(keeper)
	check_equal(_state(keeper), &"pulse_1", "hit 1 pulses")
	for i in 2:
		# Well inside the pulse's own time (its ring still out): the next hit counts at once.
		_world.run(3)
		check_equal(_state(keeper), pulsing[i], "still in pulse %d" % (i + 1))
		_hit(keeper)
		check_equal(_state(keeper), pulsing[i + 1], "a hit while it pulses sends pulse %d at once" % (i + 2))
	check_equal([_casts(keeper, 0), _casts(keeper, 1), _casts(keeper, 2), _casts(keeper, 3)], [1, 1, 1, 1], "one ring a pulse, each staff once")
	_world.run(settles[2] + HELD)
	check_equal(_state(keeper), &"awake", "then it settles awake")
	_hit(keeper)
	_world.run(PER_SECOND)
	check_equal(_state(keeper), &"awake", "awake, it stays awake")
	check_equal(_pulses(keeper), 4, "and pulses no more")


func test_a_hit_after_a_pulse_settled_counts_too() -> void:
	var keeper: Actor = _keeper()
	_wake_to(keeper, &"roused")
	_hit(keeper)
	check_equal(_state(keeper), &"pulse_3", "the third hit, after both pulses settled")
	_world.run(SETTLE_3 + HELD)
	check_equal(_state(keeper), &"awake", "wakes it")


func test_its_own_ring_never_counts_as_the_next_hit() -> void:
	var keeper: Actor = _keeper()
	_hit(keeper)
	_world.run(3 * PER_SECOND)
	check_equal(_state(keeper), &"stirred", "its first ring ran out and it waits")
	_hit(keeper)
	_world.run(3 * PER_SECOND)
	check_equal(_state(keeper), &"roused", "so does its second")
	check_equal(_pulses(keeper), 2, "two pulses for two hits")


## Regression (the owner's playtest, 2026-12-04): three hits in one tick wake it, each its pulse in
## order, all four rings leaving on that tick.
func test_three_hits_in_one_tick_wake_it() -> void:
	var keeper: Actor = _keeper()
	var entered: Array[StringName] = []
	keeper.state_triggers.entered.connect(func(state: StringName) -> void: entered.append(state))
	for i in 3:
		_hit(keeper)
	check_equal(entered, [&"pulse_1", &"pulse_2", &"pulse_3"] as Array[StringName], "each pulse in order")
	check_equal([_casts(keeper, 0), _casts(keeper, 1), _casts(keeper, 2), _casts(keeper, 3)], [1, 1, 1, 1], "every ring leaves, each staff once")
	_world.run(1)
	check_equal(CarrierPulse.of(_world.spells).pulse_count(), 4, "all four rings out together")
	_world.run(SETTLE_3 - 1 + HELD)
	check_equal(_state(keeper), &"awake", "then it is awake")


func test_a_multicast_of_three_shots_on_one_tick_wakes_it() -> void:
	var keeper: Actor = _keeper()
	var hits: Array[StringName] = []
	keeper.damaged.connect(func(_by: int, _amount: float, hit: StringName) -> void: hits.append(hit))
	var shooter: Actor = _shooter(keeper, [&"triple", &"bolt", &"bolt", &"bolt"] as Array[StringName])
	check(shooter.caster.cast(0), "three bolts leave as one cast")
	_world.run(PER_SECOND / 2)
	check_equal(hits.size(), 3, "all three land")
	check_equal(_pulses(keeper), 4, "three pulses: all four rings")
	check_equal(_state(keeper), &"pulse_3", "the third")
	_world.run(SETTLE_3 + HELD)
	check_equal(_state(keeper), &"awake", "and it wakes")


func test_three_seats_hitting_on_one_tick_wake_it() -> void:
	var keeper: Actor = _keeper()
	var hits: Array[StringName] = []
	keeper.damaged.connect(func(_by: int, _amount: float, hit: StringName) -> void: hits.append(hit))
	var shooters: Array[Actor] = []
	for dy: float in [-6.0, 0.0, 6.0]:
		shooters.append(_shooter(keeper, [&"bolt"] as Array[StringName], dy))
	for shooter in shooters:
		check(shooter.caster.cast(0), "each seat casts")
	_world.run(PER_SECOND / 2)
	check_equal(hits.size(), 3, "three bolts land")
	check_equal(_pulses(keeper), 4, "three pulses: all four rings")
	check_equal(_state(keeper), &"pulse_3", "the third")


func test_frost_on_it_in_a_pulse_does_not_stretch_the_cooldown() -> void:
	var keeper: Actor = _keeper()
	_hit(keeper)
	for i in 3:
		_world.combat.apply_status(ActorsScript.NONE, keeper, &"chill", 3.0, 100.0)
	check(not _world.combat.has_status(keeper, &"chill") and not _world.combat.has_status(keeper, &"freeze"), "no chill takes on it")
	_world.run(SETTLE_1 - 1)
	check_equal(_state(keeper), &"pulse_1", "still pulsing a step before 0.7 s")
	_world.run(1)
	check_equal(_state(keeper), &"stirred", "it settles on time, at 0.7 s")


func test_the_third_pulse_sends_both_rings_on_one_tick_and_wakes_it() -> void:
	var keeper: Actor = _keeper()
	_wake_to(keeper, &"roused")
	_hit(keeper)
	check_equal(_state(keeper), &"pulse_3", "the third hit")
	check_equal([_casts(keeper, 2), _casts(keeper, 3)], [1, 1], "the void ring and the fire ring leave on the same tick")
	_world.run(1)
	check_equal(CarrierPulse.of(_world.spells).pulse_count(), 2, "both rings out")
	_world.run(SETTLE_3 - 1 + HELD)
	check_equal(_state(keeper), &"awake", "then it is awake")


## The rings touch nothing else that matters ("The awakening"): in a test room with a fire pit, the
## hub's altar and a dummy all inside ring 1, rings 1 and 2 change nobody's state, and ring 3's fire
## lights the fire pit while its void changes nothing.
func test_no_ring_changes_another_prop_but_the_fire_ring_lights_the_fire_pit() -> void:
	var keeper: Actor = _keeper()
	var pit: Actor = _world.add(PropBody.make(FIRE_PIT), Vector2(70, 0))
	var altar: Actor = _world.add(PropBody.make(ALTAR), Vector2(-70, 10))
	var dummy: Actor = _wizard(Vector2(0, 60))
	var pit_hits: Array[StringName] = []
	pit.damaged.connect(func(_by: int, _amount: float, hit: StringName) -> void: pit_hits.append(hit))
	var altar_state: StringName = _state(altar)
	_wake_to(keeper, &"roused")
	check_equal(pit_hits, [&"", &""] as Array[StringName], "rings 1 and 2 reach the fire pit")
	check_equal(_state(pit), &"unlit", "and leave it unlit")
	_hit(keeper)
	_world.run(SETTLE_3 + HELD)
	check_equal(_state(keeper), &"awake", "awake")
	check(pit_hits.has(&"fire") and pit_hits.has(&"void"), "ring 3's void and fire reach it (%s)" % [pit_hits])
	check_equal(_state(pit), &"lit", "and the fire lights it")
	check_equal(_state(altar), altar_state, "the altar's state is as it was")
	check_equal(dummy.health.health, 100.0, "the dummy is not hurt")
	check_equal(_statuses(dummy), [] as Array[StringName], "nor has a status")


# --- The same on every machine -------------------------------------------------------------------

## The world's areas by name, as the Tick's: its services and every body by actor id.
func _areas() -> Dictionary:
	var areas: Dictionary = {"Actors": _world.table, "Projectiles": _world.projectiles, "Spells": _world.spells, "Combat": _world.combat}
	for body in _world.actors:
		if is_instance_valid(body) and body.is_inside_tree() and body.id != ActorsScript.NONE:
			areas["actor %d" % body.id] = body
	return areas


## Three hits on a Runekeeper (with a fire pit and the hub's altar inside its rings) from a fresh world:
## [its hashes, the snapshot taken after step `at` (null for none), its state then], the hits on the
## steps `hit_at`. Played on from `snapshot` instead when given, from the step after `at`.
func _play(at: int = -1, snapshot: Snapshot = null, hit_at: Array[int] = HIT_AT) -> Array:
	_world.free_all()
	_world = _fresh()
	var keeper: Actor = _keeper()
	_world.add(PropBody.make(FIRE_PIT), Vector2(70, 0))
	_world.add(PropBody.make(ALTAR), Vector2(-60, 20))
	var run := Desync.new()
	var taken: Snapshot = null
	var state: StringName = &""
	var from: int = 0
	if snapshot != null:
		check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored without problems")
		from = at + 1
	for i in range(from, PLAY):
		if hit_at.has(i):
			_hit(keeper)
		_world.run(1)
		run.capture(_areas())
		if i == at and snapshot == null:
			taken = Snapshot.take(_areas(), root)
			state = _state(keeper)
	return [run, taken, state]


func test_three_hits_played_twice_are_the_same() -> void:
	var first: Desync = _play()[0]
	var second: Desync = _play()[0]
	check_equal(first.hashes.size(), PLAY, "every step hashed")
	check_equal(Desync.first_parting(first, second), -1, "the same hashes, step by step")


func test_a_snapshot_in_pulse_2_and_in_pulse_3_finishes_the_same() -> void:
	for at: int in [HIT_AT[1] + 4, HIT_AT[2] + 4]:
		var played: Array = _play(at)
		var whole: Desync = played[0]
		var snapshot: Snapshot = played[1]
		check(String(played[2]).begins_with("pulse_"), "taken mid-pulse (%s)" % played[2])
		check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
		var restored: Desync = _play(at, snapshot)[0]
		var after := Desync.new()
		after.hashes = whole.hashes.slice(at + 1)
		check_equal(Desync.first_parting(after, restored), -1, "restored in %s, it finishes the same" % played[2])


## Regression (the owner's playtest, 2026-12-04): three hits a step apart, each while the pulse before
## it runs, play the same twice and through a snapshot taken with all three pulses' rings out.
func test_three_fast_hits_played_twice_and_restored_are_the_same() -> void:
	var first: Desync = _play(-1, null, FAST_AT)[0]
	var second: Desync = _play(-1, null, FAST_AT)[0]
	check_equal(Desync.first_parting(first, second), -1, "the same hashes, step by step")
	var at: int = FAST_AT[2] + 3
	var played: Array = _play(at, null, FAST_AT)
	check_equal(played[2], &"pulse_3", "taken in the third pulse")
	var restored: Desync = _play(at, played[1], FAST_AT)[0]
	var after := Desync.new()
	after.hashes = (played[0] as Desync).hashes.slice(at + 1)
	check_equal(Desync.first_parting(after, restored), -1, "restored, it finishes the same")
