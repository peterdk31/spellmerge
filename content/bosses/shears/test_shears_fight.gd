extends "res://tests/support/suite.gd"
## The Shears's fight as the game plays it (docs/milestones/castle-gardens.md, "The Shears"): the way through each of its
## patterns, and in its own hall, on the real autoloads, against wizards nothing hurts: it plays every attack of each
## phase, cuts the hedge a wizard hides behind, comes apart into two halves with one health, comes together again and
## cuts all that is left standing, and goes on the same from a snapshot.
##
## This test is the Shears' own: deleting its folder deletes it (decision 28).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const AttackWays := preload("res://tests/support/attack_ways.gd")
const LAIR: StringName = &"test_shears_lair"
const TWO: int = 0
const LAST: int = 1
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026

var flow: FlowScript
var tick: TickScript
var input: Node
var shears: EnemyBase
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
	shears = registry.call("get_resource", &"bosses", &"shears") as EnemyBase
	kept = shears.biomes
	shears.biomes = [LAIR] as Array[StringName]
	flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", &"boss_shears") as RoomBase, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	shears.biomes = kept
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
	boss.health.health = boss.health.max_health * shears.phases[index].health_below
	check(_until(func() -> bool: return boss.phases.current == index, 3.0) >= 0.0, "phase %d" % index)


func _hedges(state: StringName) -> int:
	return _props([&"hedge", &"hedge_wide", &"hedge_long"], state)


func _props(ids: Array[StringName], state: StringName) -> int:
	var found: int = 0
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and ids.has(prop.prop.id) and prop.state_triggers.state_id() == state:
			found += 1
	return found


func _half() -> Actor:
	return boss.partners[0] as Actor if not boss.partners.is_empty() else null


## Each attack, played again and again from one spot, leaves a player a way through from wherever they start: a walk, or
## one dash. Each staff of it strikes somewhere, or the test would prove nothing of it.
func test_every_pattern_leaves_a_way_through() -> void:
	var sets: Array = [[shears.profile, shears.staffs]]
	for phase in shears.phases:
		sets.append([phase.profile, phase.staffs])
	sets.append([(load("res://content/bosses/shears/right_half/shears_right.tres") as EnemyBase).profile, (load("res://content/bosses/shears/right_half/shears_right.tres") as EnemyBase).staffs])
	var ways := AttackWays.new(root, shears.stats.spell_scale)
	var fx := AIFixture.new(root, 0)
	var radius: float = fx.enemy(shears.scene, shears).wall_radius()
	fx.free_all()
	for one: Array in sets:
		var staffs: Array[StaffCards] = one[1]
		for plan: AttackPlan in (one[0] as AIProfile).attack_plans:
			var words: String = " and ".join(Array(plan.staffs).map(func(at: int) -> String: return staffs[at].staff.display_name))
			ways.play(one[0] as AIProfile, plan, staffs)
			check(ways.idle.is_empty(), "%s: %s strikes nothing" % [words, ways.idle])
			check(ways.unwalked.is_empty(), "%s: warned too late to walk out of %s" % [words, ways.unwalked])
			for at: int in plan.staffs:
				# (What a run or a shot sets off where it ends shows in no warning.)
				check(not staffs[at].cards.has(&"on_expire"), "%s: an end nothing warns of" % words)
			check(ways.lost.is_empty(), "%s: no way out from %s" % [words, ways.lost])
			check(ways.lane_missed(one[0] as AIProfile, plan, staffs, radius) <= 0.0, "%s: no way out of its lane" % words)


## Every attack of every phase comes round, each staff of it warned of.
func test_every_attack_of_every_phase_is_played() -> void:
	_begin(1, Vector2(90.0, 40.0))
	for phase in range(-1, shears.phases.size()):
		if phase >= 0:
			_to_phase(phase)
		_play_all(shears.profile if phase < 0 else shears.phases[phase].profile, phase)


func _play_all(profile: AIProfile, phase: int) -> void:
	var made: Dictionary[int, bool] = {}
	var wound: Dictionary[StaffBase, bool] = {}
	var warns := PackedInt32Array()
	var attacking: bool = false
	var health: float = boss.health.health
	var comes: int = profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.is_for(boss.players)).size()
	var from_afar: int = profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.is_for(boss.players) and plan.within <= 0.0).size()
	for i in roundi(90.0 / STEP):
		tick.run(STEP)
		boss.health.health = health
		if made.size() == from_afar:
			# (What it does to one who comes near waits for one who does.)
			(flow.get_wizard(0) as Actor).set_place(boss.place() + Vector2(60.0, 0.0))
		var now: bool = _brain().state == AIBrain.State.ATTACK
		if now and not attacking:
			made[_brain().attack_next] = true
			warns = profile.attack_plans[_brain().attack_next].staffs
			wound.clear()
		if now:
			for hand in boss.caster.staff_count:
				if boss.caster.is_winding(hand):
					wound[boss.caster.staff_of(hand)] = true
		if attacking and not now:
			for at: int in warns:
				check(wound.has(boss.staff_entries()[at].staff), "phase %d: staff %d is warned of" % [phase, at])
			if made.size() == comes:
				break
		attacking = now
	for at in profile.attack_plans.size():
		if not profile.attack_plans[at].is_for(boss.players):
			check(not made.has(at), "phase %d, attack %d is not for %d" % [phase, at, boss.players])
			continue
		check(made.has(at), "phase %d, attack %d came round: %s" % [phase, at, made.keys()])


## With four, one Flicks of its own goes for as many of them as it has staffs that aim (a ring has no aim), none twice.
func test_each_of_a_party_is_flicked_at() -> void:
	_begin(4, Vector2(90.0, 40.0))
	for phase in range(-1, shears.phases.size()):
		if phase >= 0:
			_to_phase(phase)
		var profile: AIProfile = shears.profile if phase < 0 else shears.phases[phase].profile
		var health: float = boss.health.health
		var most: int = 0
		var least: int = 0
		for i in roundi(90.0 / STEP):
			tick.run(STEP)
			boss.health.health = health
			var brain: AIBrain = _brain()
			if brain.state != AIBrain.State.ATTACK or not profile.attack_plans[brain.attack_next].each_another:
				continue
			least = profile.attack_plans[brain.attack_next].staffs.size()
			var once: Dictionary[int, bool] = {}
			for key in brain.attack_aimed:
				once[key] = true
			check_equal(once.size(), brain.attack_aimed.size(), "phase %d: nobody twice" % phase)
			most = maxi(most, once.size())
			if most == least:
				break
		check(least >= 3 and most == least, "phase %d: %d of %d aimed at others" % [phase, most, least])


## The halves take turns at a player who is alone: never both in a big attack at once.
func test_the_halves_take_turns_at_one_player() -> void:
	check_equal(_both_at_once(1), 0, "steps with both at once")


func test_two_players_meet_both_halves_at_once() -> void:
	check(_both_at_once(2) > 0, "both at once")


## How many steps of 40 s of phase 2 both halves are in a big attack, with `count` wizards.
func _both_at_once(count: int) -> int:
	_begin(count, Vector2(90.0, 40.0))
	_to_phase(TWO)
	check(_until(func() -> bool: return _half() != null, 6.0) >= 0.0, "its other half stands")
	var health: float = boss.health.health
	var both: int = 0
	var big: Array[int] = [0, 0]
	for i in roundi(40.0 / STEP):
		tick.run(STEP)
		boss.health.health = health
		var at_it: int = 0
		for side in 2:
			var brain: AIBrain = AIAttackPlans.brain_of(boss if side == 0 else _half())
			if brain.state == AIBrain.State.ATTACK and AIAttackPlans.current(brain).takes_turn:
				big[side] += 1
				at_it += 1
		both += 1 if at_it == 2 else 0
	check(big[0] > 120 and big[1] > 120, "each makes its own: %s steps" % [big])
	return both


## No two of its shots fly as one, their damage added: a row against a wall, or two attacks laid over each other.
func test_no_two_of_its_shots_fly_as_one() -> void:
	_begin(4, Vector2(-200.0, 0.0))
	for phase in range(-1, shears.phases.size()):
		if phase >= 0:
			_to_phase(phase)
		var health: float = boss.health.health
		var stacked: Dictionary[Vector2i, int] = {}
		var seen: int = 0
		for i in roundi(40.0 / STEP):
			tick.run(STEP)
			boss.health.health = health
			if i % 12 != 0:
				continue
			var here: Dictionary[Vector2i, Vector2] = {}
			for slot in boss.projectiles.shot_view.slot_high():
				if not boss.projectiles.is_alive(slot):
					continue
				seen += 1
				var at := Vector2i((boss.projectiles.get_position_of(slot) * 4.0).round())
				var speed: Vector2 = boss.projectiles.get_velocity_of(slot)
				if here.has(at) and here[at].distance_to(speed) < 1.0:
					stacked[Vector2i(speed)] = stacked.get(Vector2i(speed), 0) + 1
				here[at] = speed
		check(seen > 500, "phase %d fills the hall: %d" % [phase, seen])
		check(stacked.is_empty(), "phase %d: shots on top of each other, by their speed: %s" % [phase, stacked])


## A wizard who hides behind a hedge is cut out of it; nobody else ever cuts one.
func test_it_cuts_the_hedge_one_hides_behind() -> void:
	_begin(1, Vector2(90.0, 40.0))
	var all: int = _hedges(&"tall")
	check(all >= 10, "the hall is full of hedges: %d" % all)
	var wizard := flow.get_wizard(0) as Actor
	# Behind the wide hedge to its upper left.
	wizard.set_place(boss.place() + Vector2(-128.0, -110.0))
	check(_until(func() -> bool: return _hedges(&"cut") > 0, 40.0) >= 0.0, "the hedge between them goes down")
	check(_hedges(&"tall") > 0, "and not all of them")


func test_it_comes_apart_and_together_and_cuts_all_that_is_left() -> void:
	_begin(2, Vector2(90.0, 40.0))
	_to_phase(TWO)
	check(_until(func() -> bool: return _half() != null, 6.0) >= 0.0, "its other half stands")
	# (Until its change is over nothing hurts it.)
	_wait(1.4)
	check(_half().place().distance_to(boss.place()) > 40.0, "well apart: %.0f px" % _half().place().distance_to(boss.place()))
	var before: float = boss.health.health
	root.get_node("Combat").call("hit", -1, _half(), 20.0)
	check(is_equal_approx(boss.health.health, before - 20.0), "one health")
	_to_phase(LAST)
	check(_until(func() -> bool: return _half() == null, 1.0) >= 0.0, "one body again")
	check(_until(func() -> bool: return _hedges(&"tall") == 0, 6.0) >= 0.0, "nothing left standing: %d" % _hedges(&"tall"))
	check(_until(func() -> bool: return _props([&"clippings"], &"burns") > 0, 16.0) >= 0.0, "and what fell catches fire")


## No half rests for long behind a hedge: the blade it throws cuts it.
func test_a_thrown_blade_cuts_a_hedge() -> void:
	var blade: StaffBase = (load("res://content/bosses/shears/halves/throw.tres") as StaffCards).staff
	check(blade.cuts, "it cuts what it meets")


## Killed while it is two, it is one death.
func test_killed_in_two_it_falls_as_one() -> void:
	_begin(1, Vector2(90.0, 40.0))
	_to_phase(TWO)
	_wait(5.0)
	var left: Actor = _half()
	shears.phases[LAST].health_below = 0.0
	root.get_node("Combat").call("hit", -1, left, 100000.0)
	_wait(0.2)
	shears.phases[LAST].health_below = 0.25
	check_equal(flow.enemies_left(), 0, "nobody is left")


## Two halves in mid-fight, and the last cut with its clippings: from a snapshot it goes on to the same state.
func test_it_goes_on_the_same_from_a_snapshot() -> void:
	_begin(2, Vector2(90.0, 40.0))
	for phase: int in [TWO, LAST]:
		_to_phase(phase)
		_wait(5.0)
		var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
		check_equal(snapshot.problems, PackedStringArray(), "it is whole")
		var on: Array[Dictionary] = []
		for again in 2:
			if again == 1:
				check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
			_wait(5.0)
			on.append(SimHash.areas(tick.state_areas()))
		check_equal(on[1], on[0], "phase %d goes on the same" % phase)
