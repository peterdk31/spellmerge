extends "res://tests/support/suite.gd"
## The Castaway's fight as the game plays it (docs/milestones/third-place.md, BJ7): its data, the way through
## each of its patterns, and in its own hall, on the real autoloads, against wizards nothing hurts: it keeps to
## its towel, plays every attack of each phase, raises the thickets, calls the wave from the left and the right
## and rides it, goes on the same from a snapshot, and leaves the sea its own again.
##
## This test is the Castaway's own: deleting its folder deletes it (decision 28).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const StepAway := preload("res://tests/support/step_away.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const LAIR: StringName = &"test_castaway_lair"
const JUNGLE: int = 0
const HIGH_TIDE: int = 1
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next (so how many waves it rides) is by it.
const RUN_SEED: int = 28122026

var flow: FlowScript
var tick: TickScript
var input: Node
var castaway: EnemyBase
var kept: Array[StringName] = []
var boss: Actor


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	var registry: Node = root.get_node("Registry")
	castaway = registry.call("get_resource", &"bosses", &"castaway") as EnemyBase
	kept = castaway.biomes
	castaway.biomes = [LAIR] as Array[StringName]
	flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", &"boss_castaway") as RoomBase, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	castaway.biomes = kept
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.call("leave", seat)
	await commands_applied()


## The fight begun with `count` wizards, each `off` the boss.
func _begin(count: int, off: Vector2) -> void:
	for seat in count:
		input.call("add_virtual_device", seat)
	EventBus.of(root).play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	for seat in count:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.invincible = true
		wizard.set_place(boss.place() + off + Vector2(24.0 * seat, 0.0))
	check(_until(func() -> bool: return not boss.is_spawning(), 20.0) >= 0.0, "it comes in")


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
	return -1.0


func _wait(seconds: float) -> void:
	_until(func() -> bool: return false, seconds)


func _brain() -> AIBrain:
	return (boss.controller as AIController).brain


func _to_phase(index: int) -> void:
	boss.health.health = boss.health.max_health * castaway.phases[index].health_below
	check(_until(func() -> bool: return boss.phases.current == index, 3.0) >= 0.0, "phase %d" % index)


func _run() -> TideRun:
	return root.get_node("Tide").call("run_of", boss.room) as TideRun


func _thickets(state: StringName) -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == &"thicket" and prop.state_triggers.state_id() == state:
			found.append(prop)
	return found


func test_its_data_is_sound_and_its_body_s() -> void:
	check_equal(castaway.problems(), PackedStringArray(), "the data")
	var moments := load("res://content/bosses/castaway/moments.tres") as BodyMoments
	check(castaway.entrance == moments.entrance and castaway.scene == moments.body, "the entrance and the body made for it")
	for at in castaway.phases.size():
		check(castaway.phases[at].look == moments.looks[at], "phase %d looks as made" % at)
	for entry: StaffCards in castaway.staffs + castaway.phases[JUNGLE].staffs + castaway.phases[HIGH_TIDE].staffs:
		check(root.get_node("Registry").call("get_resource", &"cues", entry.staff.wind_cue) != null, "%s warns" % entry.staff.display_name)


## Each pattern of shots, played again and again from one spot, leaves a wizard who only walks a way through,
## from wherever they start.
func test_every_pattern_leaves_a_way_through() -> void:
	for profile: AIProfile in [castaway.profile, castaway.phases[JUNGLE].profile, castaway.phases[HIGH_TIDE].profile]:
		var staffs: Array[StaffCards] = castaway.staffs
		if profile != castaway.profile:
			staffs = castaway.phases[JUNGLE if profile == castaway.phases[JUNGLE].profile else HIGH_TIDE].staffs
		for plan: AttackPlan in profile.attack_plans:
			var fx := AIFixture.new(root, 1)
			var way := WayThrough.new(fx.spells, fx.projectiles)
			var compiled: Array[CompiledStaff] = []
			var waits := PackedFloat32Array()
			var words := PackedStringArray()
			for at: int in plan.staffs:
				var entry: StaffCards = staffs[at]
				compiled.append(fx.spells.compile_staff(entry.cards, entry.staff, castaway.stats.spell_scale))
				waits.append(entry.staff.wind_up + entry.staff.cooldown)
				words.append(entry.staff.display_name)
			way.play(compiled, waits, plan.seconds + 3.0, plan.gap)
			check(way.lost().is_empty(), "%s: no way out from %s" % [" and ".join(words), way.lost()])
			fx.free_all()


## Regression: a ring of his is born at the tip of his staff, 40 px over his feet, and whoever walked up past him from
## the first moment of the warning came to just there as it opened: 198 health at once of Ribs, 248 of Curls. Nothing
## limits what one cast takes (the owner, 2026-12-29: "Attacks should hurt"), so the warning is long enough to be past.
func test_who_walks_from_the_warning_is_out_of_his_rings() -> void:
	var harm: float = (load("res://content/runs/chambers.tres") as RunDefinition).scaling.per_place[2].bosses
	var away := StepAway.new(root)
	for told: Array in [[castaway.staffs, castaway.profile, "Ribs"], [castaway.staffs, castaway.profile, "Twirl"], [castaway.phases[HIGH_TIDE].staffs, castaway.phases[HIGH_TIDE].profile, "Curls"]]:
		var staffs: Array[StaffCards] = told[0]
		var at: int = staffs.find_custom(func(entry: StaffCards) -> bool: return entry.staff.display_name == told[2])
		var profile: AIProfile = told[1]
		var plan: AttackPlan = profile.attack_plans[profile.attack_plans.find_custom(func(one: AttackPlan) -> bool: return one.staffs.has(at))]
		for off: Vector2 in [Vector2(0.0, -10.0), Vector2(0.0, -20.0), Vector2(-10.0, 0.0)]:
			var cost: float = away.costs(castaway, staffs[at], plan, harm, off, Vector2.UP)
			check(cost >= 0.0 and cost <= 60.0, "%s: from %s it takes %.0f" % [told[2], off, cost])
		var stands: float = away.costs(castaway, staffs[at], plan, harm, Vector2(0.0, -40.0), Vector2.ZERO)
		check(stands >= 100.0, "%s: who stands where it is born pays (%.0f)" % [told[2], stands])


## In Low Tide it guards its towel: it never walks off after anybody.
func test_it_keeps_to_its_towel_at_low_tide() -> void:
	_begin(1, Vector2(90.0, 40.0))
	var home: Vector2 = boss.place()
	(flow.get_wizard(0) as Actor).set_place(home + Vector2(300.0, 60.0))
	var farthest: float = 0.0
	for i in roundi(15.0 / STEP):
		tick.run(STEP)
		farthest = maxf(farthest, boss.place().distance_to(home))
	check(farthest < 24.0, "it went %.0f px off" % farthest)
	check_equal(_thickets(&"flat").size(), 16, "the jungle is cut back")


## Every attack of every phase comes round, the opening first, none twice running, each staff of it warned of.
func test_every_attack_of_every_phase_is_played() -> void:
	_begin(1, Vector2(90.0, 40.0))
	for phase in range(-1, castaway.phases.size()):
		if phase >= 0:
			_to_phase(phase)
		_play_all(castaway.profile if phase < 0 else castaway.phases[phase].profile, phase)


func _play_all(profile: AIProfile, phase: int) -> void:
	var made := PackedInt32Array()
	var wound: Dictionary[StaffBase, bool] = {}
	var attacking: bool = false
	var health: float = boss.health.health
	for i in roundi(150.0 / STEP):
		tick.run(STEP)
		boss.health.health = health
		var now: bool = _brain().state == AIBrain.State.ATTACK
		if now and not attacking:
			made.append(_brain().attack_next)
			wound.clear()
		if now:
			for hand in boss.caster.staff_count:
				if boss.caster.is_winding(hand):
					wound[boss.caster.staff_of(hand)] = true
		elif attacking:
			for at: int in profile.attack_plans[made[-1]].staffs:
				check(root.get_node("Combat").call("dazed_left", boss) > 0.0 or wound.has(boss.staff_entries()[at].staff), "phase %d, attack %d warns with staff %d" % [phase, made[-1], at])
			if range(profile.attack_plans.size()).all(func(at: int) -> bool: return made.has(at)):
				break
		attacking = now
	# (A wave that comes as the phase begins is ridden first.)
	check(not made.is_empty() and (profile.attack_plans[made[0]].opens or profile.attack_plans[made[0]].on_wave > 0.0), "phase %d opens as planned: %s" % [phase, made])
	for at in profile.attack_plans.size():
		check(made.has(at), "phase %d, attack %d came round: %s" % [phase, at, made])
	for n in range(1, made.size()):
		check(made[n] != made[n - 1], "none twice running: %s" % [made])


func test_the_jungle_comes_up_and_the_tide_flattens_it() -> void:
	_begin(1, Vector2(90.0, 40.0))
	_to_phase(JUNGLE)
	check(_until(func() -> bool: return _thickets(&"thick").size() == 16, 12.0) >= 0.0, "every thicket up: %d" % _thickets(&"thick").size())
	_thickets(&"thick")[0].state_triggers.enter(&"burnt")
	_to_phase(HIGH_TIDE)
	check(not boss.front_guard.is_guarding(), "its sail stops nothing")
	check(_until(func() -> bool: return _thickets(&"flat").size() == 16, 14.0) >= 0.0, "the first wave takes them all: %d" % _thickets(&"flat").size())


## From the far end of the hall too there is always something to dodge: in every phase its layer of patterns stands there
## most of the time, whatever else it does, a daze in between too.
func test_a_layer_of_shots_goes_on_under_its_other_attacks() -> void:
	_begin(1, Vector2(90.0, 40.0))
	(flow.get_wizard(0) as Actor).set_place(boss.place() + Vector2(330.0, 40.0))
	for phase in range(-1, castaway.phases.size()):
		if phase >= 0:
			_to_phase(phase)
			_wait(castaway.phases[phase].transition)
		var health: float = boss.health.health
		var stood: int = 0
		var others: int = 0
		var most: int = roundi(20.0 / STEP)
		var first: int = most
		for i in most:
			tick.run(STEP)
			boss.health.health = health
			var standing: bool = _brain().stand_left.count(0.0) < _brain().stand_left.size()
			stood += int(standing)
			if standing and first == most:
				first = i
			others += int(standing and _brain().state == AIBrain.State.ATTACK and _brain().profile.attack_plans[_brain().attack_next].plants == null)
			if i == most / 2:
				root.get_node("Combat").call("daze", boss, 1.0)
		check(first < roundi(6.0 / STEP), "phase %d: it is planted first of all, at tick %d" % [phase, first])
		check(stood > most * 0.6, "phase %d: it stands %d of %d ticks" % [phase, stood, most])
		check(others > most * 0.25, "phase %d: it attacks through it, %d ticks" % [phase, others])


## In High Tide the waves come from both sides in turn, ten seconds apart, and it rides them the way they run.
func test_it_rides_the_waves() -> void:
	_begin(1, Vector2(90.0, 40.0))
	_to_phase(HIGH_TIDE)
	var health: float = boss.health.health
	var from: Array[RoomTide.Shore] = []
	var began := PackedFloat64Array()
	var rides: int = 0
	var clock: float = 0.0
	var phase: TideRun.Phase = _run().phase
	var riding: bool = false
	var at: Vector2 = Vector2.ZERO
	var far: float = 0.0
	for i in roundi(70.0 / STEP):
		tick.run(STEP)
		clock += STEP
		boss.health.health = health
		if _run().phase != phase:
			phase = _run().phase
			if phase == TideRun.Phase.COMING and _run().caller == boss.id:
				from.append(_run().tide.side)
				began.append(clock)
		var now: bool = _brain().state == AIBrain.State.ATTACK and _brain().attack_next == 0
		if now and not riding:
			at = boss.place()
		elif riding and not now:
			var way: float = 1.0 if from[-1] == RoomTide.Shore.LEFT else -1.0
			var gone: float = (boss.place() - at).x * way
			check(gone > -8.0, "with the wave, never against it: %.0f px" % gone)
			far = maxf(far, gone)
			rides += 1
		riding = now
	check(from.size() >= 5, "waves: %d" % from.size())
	for n in range(1, from.size()):
		check(from[n] != from[n - 1], "left and right in turn")
		check(absf(began[n] - began[n - 1] - 10.0) < 0.5, "%.1f s after the last" % (began[n] - began[n - 1]))
	check(rides >= 4, "it rode %d of %d waves" % [rides, from.size()])
	check(far > 250.0, "across the hall: %.0f px" % far)


func test_when_it_is_gone_the_sea_is_the_room_s_again() -> void:
	_begin(1, Vector2(90.0, 40.0))
	_to_phase(HIGH_TIDE)
	_wait(3.0)
	check_equal(_run().caller, boss.id, "it calls the waves")
	var run: TideRun = _run()
	root.get_node("Combat").call("hit", (flow.get_wizard(0) as Actor).id, boss, 5000.0)
	_wait(8.0)
	check(run.caller == -1 and run.tide.side == RoomTide.Shore.LEFT and run.tide.flattens == &"", "the room's own tide")


## Taken in mid-fight, an attack under way, a snapshot goes on to the same state as the fight it was taken from.
func test_a_snapshot_in_mid_fight_goes_on_the_same() -> void:
	_begin(2, Vector2(90.0, 40.0))
	for phase: int in [JUNGLE, HIGH_TIDE]:
		_to_phase(phase)
		check(_until(func() -> bool: return _brain().state == AIBrain.State.ATTACK and (phase != HIGH_TIDE or _run().is_breaking()), 40.0) >= 0.0, "it attacks")
		_wait(0.4)
		var snapshot := Snapshot.take(tick.state_areas(), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken")
		var on: Array[Dictionary] = []
		for again in 2:
			if again == 1:
				check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "put back")
			_wait(4.0)
			on.append(SimHash.areas(tick.state_areas()))
		check_equal(on[1], on[0], "phase %d goes on the same" % phase)
