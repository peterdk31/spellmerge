extends "res://tests/support/suite.gd"
## The Old Broom's fight as the game plays it (docs/milestones/boss-old-broom-2.md): in its own hall, on the
## real autoloads, against wizards nothing hurts. It sleeps until somebody comes, plays every attack of each
## phase, wakes the heaps that stand as mites, sets off the dust it sweeps through once it burns, and
## goes on the same from a snapshot in mid-fight.
##
## This test is the broom's own: deleting its folder deletes it (decision 28).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const LAIR: StringName = &"test_broom_lair"
const RUG: int = 0
const SPRING: int = 1
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026

var flow: FlowScript
var tick: TickScript
var input: Node
var broom: EnemyBase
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
	broom = registry.call("get_resource", &"bosses", &"old_broom") as EnemyBase
	kept = broom.biomes
	broom.biomes = [LAIR] as Array[StringName]
	flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", &"boss_broom") as RoomBase, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	broom.biomes = kept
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


func _brain() -> AIBrain:
	return (boss.controller as AIController).brain


func _to_phase(index: int) -> void:
	boss.health.health = boss.health.max_health * broom.phases[index].health_below
	check(_until(func() -> bool: return boss.phases.current == index, 3.0) >= 0.0, "phase %d" % index)


func _mites() -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		if is_instance_valid(enemy) and enemy != boss and not (enemy as Actor).is_dying():
			found.append(enemy as Actor)
	return found


func _heaps(state: StringName) -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == &"dust_heap" and prop.state_triggers.state_id() == state and not prop.is_dying():
			found.append(prop)
	return found


func test_it_sleeps_until_somebody_comes_near() -> void:
	input.call("add_virtual_device", 0)
	EventBus.of(root).play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	var wizard := flow.get_wizard(0) as Actor
	for i in 120:
		tick.run(STEP)
	check(boss.is_spawning() and boss.spawn_waits, "asleep in its heap")
	var before: float = boss.health.health
	root.get_node("Combat").call("hit", wizard.id, boss, 50.0)
	check_equal(boss.health.health, before, "nothing hurts it asleep")
	wizard.set_place(boss.place() + Vector2(0.0, 90.0))
	var took: float = _until(func() -> bool: return not boss.is_spawning(), 10.0)
	check(took >= broom.entrance.seconds - 0.2, "it heaves itself up first: %s s" % took)


## Every attack of every phase comes round, the opening first, none twice running, each staff of it warned of.
func test_every_attack_of_every_phase_is_played() -> void:
	_begin(1, Vector2(90.0, -60.0))
	for phase in range(-1, broom.phases.size()):
		if phase >= 0:
			_to_phase(phase)
		_play_all(broom.profile if phase < 0 else broom.phases[phase].profile, phase)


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
				# A daze (its dust's) may break an attack off before its last staff.
				check(root.get_node("Combat").call("dazed_left", boss) > 0.0 or wound.has(boss.staff_entries()[at].staff), "phase %d, attack %d warns with staff %d" % [phase, made[-1], at])
			if range(profile.attack_plans.size()).all(func(at: int) -> bool: return made.has(at)):
				break
		attacking = now
	check(not made.is_empty() and profile.attack_plans[made[0]].opens, "phase %d opens as planned: %s" % [phase, made])
	for at in profile.attack_plans.size():
		check(made.has(at), "phase %d, attack %d came round: %s" % [phase, at, made])
	for n in range(1, made.size()):
		check(made[n] != made[n - 1], "none twice running: %s" % [made])


## The Sweep it opens a later phase with goes there and back, and the Big Sweep still has its turn.
func test_it_sweeps_and_back_and_the_big_sweep_has_its_turn() -> void:
	_begin(1, Vector2(90.0, -60.0))
	for phase: int in [RUG, SPRING]:
		_to_phase(phase)
		var health: float = boss.health.health
		var sweeps: int = 0
		var big: bool = false
		var opened: bool = false
		var before: StringName = &""
		for i in roundi(60.0 / STEP):
			tick.run(STEP)
			boss.health.health = health
			var now: StringName = _winds()
			if now != before and now == broom.phases[phase].staffs[2].staff.display_name and not opened:
				sweeps += 1
			opened = opened or (sweeps > 0 and _brain().state != AIBrain.State.ATTACK)
			big = big or now == &"Big Sweep"
			before = now
			if opened and big:
				break
		check(sweeps >= 2, "phase %d: %d Sweeps in its opening" % [phase, sweeps])
		check(big, "phase %d: the Big Sweep within a minute" % phase)


## The name of the staff it winds up now, or none.
func _winds() -> StringName:
	for hand in boss.caster.staff_count:
		if boss.caster.is_winding(hand):
			return boss.caster.staff_of(hand).display_name
	return &""


## What the players left standing is what wakes: with every heap kicked flat only the two that always
## come do; with the heaps whole, as many as the cap lets.
func test_the_heaps_left_standing_wake_as_mites() -> void:
	for tidy: bool in [true, false]:
		if not tidy:
			await after_each()
			before_each()
		_begin(1, Vector2(90.0, -60.0))
		var standing: Array[Actor] = _heaps(&"heap")
		check(standing.size() >= 6, "its hall has heaps: %d" % standing.size())
		if tidy:
			for heap: Actor in standing:
				heap.state_triggers.enter(&"scattered")
		_to_phase(RUG)
		_until(func() -> bool: return false, 1.2)
		var entry: EnemyAdds = broom.phases[RUG].adds[0]
		check_equal(_mites().size(), entry.burst_for(1) if tidy else entry.cap_for(1), "mites, the hall tidy: %s" % tidy)
	# One that came out of a heap leaves its dust where it falls.
	var flat: int = _heaps(&"scattered").size()
	for mite: Actor in _mites():
		Spawning.land_bodies([mite])
		root.get_node("Combat").call("hit", -1, mite, 1000.0)
	_until(func() -> bool: return false, 0.5)
	check(_heaps(&"scattered").size() > flat, "their dust lies where they fell: %d, was %d" % [_heaps(&"scattered").size(), flat])


## The fight's one idea: burning, it sweeps through a heap between it and a wizard, and the dust goes up under it.
func test_burning_it_sets_off_the_dust_it_sweeps_through() -> void:
	_begin(1, Vector2(90.0, -60.0))
	_to_phase(SPRING)
	var combat: Node = root.get_node("Combat")
	var wizard := flow.get_wizard(0) as Actor
	var heaps: Array[Actor] = _heaps(&"heap")
	check(not heaps.is_empty(), "heaps stand")
	var heap: Actor = heaps[0]
	var inward: Vector2 = (Vector2(416.0, 262.0) - heap.position).normalized()
	# (Its rows open the phase; its Sweep, right after them, is what is asked about.)
	AIAttackPlans.take(_brain(), 0)
	_until(func() -> bool: return _brain().state != AIBrain.State.TRANSITION, 4.0)
	boss.set_place(heap.place() + inward * 110.0)
	wizard.set_place(heap.place() - inward * 45.0)
	var before: float = boss.health.health
	var meter: float = (combat.call("stagger_of", boss) as Vector2).x
	check(_until(func() -> bool: return heap.state_triggers.state_id() == &"burnt", 6.0) >= 0.0, "it blows")
	_until(func() -> bool: return boss.health.health < before, 1.0)
	check(boss.health.health < before, "under it, hurting it: %s" % (before - boss.health.health))
	check((combat.call("stagger_of", boss) as Vector2).x > meter + 0.3, "and half way to dazed: %s" % combat.call("stagger_of", boss))


## Taken in mid-fight, in the phase with the most in it (mites up, dust lying, an attack under way), a
## snapshot goes on to the same state as the fight it was taken from.
func test_a_snapshot_in_mid_fight_goes_on_the_same() -> void:
	_begin(2, Vector2(90.0, -60.0))
	for phase: int in [RUG, SPRING]:
		_to_phase(phase)
		check(_until(func() -> bool: return _brain().state == AIBrain.State.ATTACK, 12.0) >= 0.0, "it attacks")
		_until(func() -> bool: return false, 0.4)
		var snapshot := Snapshot.take(tick.state_areas(), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken")
		var on: Array[Dictionary] = []
		for again in 2:
			if again == 1:
				check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "put back")
			for i in roundi(4.0 / STEP):
				tick.run(STEP)
			on.append(SimHash.areas(tick.state_areas()))
		check_equal(on[1], on[0], "phase %d goes on the same" % phase)
