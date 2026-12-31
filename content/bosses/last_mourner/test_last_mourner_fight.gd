extends "res://tests/support/suite.gd"
## The Last Mourner's fight as the game plays it (graveyard GY10): in its own hall, against wizards nothing
## hurts who stand still, on the real autoloads, and once whole from its entrance to its grave. It makes its
## attacks one at a time, drawn,
## turns to a ghost held by three staffs, wakes and mixes two, and its raised staffs lend it their elements.
##
## This test is the Last Mourner's own: deleting its folder deletes it (decision 28).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const LAIR: StringName = &"test_mourner_lair"
const MOST_BELOW: float = 64.0
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026

var flow: FlowScript
var tick: TickScript
var input: Node
var spells: Node
var mourner: EnemyBase
var kept: Array[StringName] = []
var boss: Actor


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	spells = root.get_node("Spells")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	var registry: Node = root.get_node("Registry")
	mourner = registry.call("get_resource", &"bosses", &"last_mourner") as EnemyBase
	kept = mourner.biomes
	mourner.biomes = [LAIR] as Array[StringName]
	flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", &"boss_mourner") as RoomBase, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	mourner.biomes = kept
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


func _rest() -> Vector2:
	var grid: RoomGrid = boss.projectiles.grid()
	var room: Rect2 = grid.place_rect(grid.place_at(boss.place()))
	return room.position + room.size * mourner.profile.rest_at


func _any_winds() -> bool:
	return range(boss.caster.staff_count).any(func(at: int) -> bool: return boss.caster.is_winding(at))


## Its attacks played till each of `profile` was made, the number of each in the order they came; each as it
## is planned: its own staffs alone wind up, all of them, and one for the whole room at its resting place.
## Its health is kept as it is: a spell hurts everything, its caster too, and its own would fell it in time.
func _play_all(profile: AIProfile, most: float) -> PackedInt32Array:
	var brain: AIBrain = (boss.controller as AIController).brain
	var made := PackedInt32Array()
	var wound: Dictionary[int, bool] = {}
	var attacking: bool = false
	var health: float = boss.health.health
	for i in roundi(most / STEP):
		tick.run(STEP)
		boss.health.health = health
		var now: bool = brain.state == AIBrain.State.ATTACK
		if now and not attacking:
			made.append(brain.attack_next)
			wound.clear()
			if profile.attack_plans[brain.attack_next].at_rest:
				check(boss.place().distance_to(_rest()) < 6.0, "attack %d from its resting place" % brain.attack_next)
		if now:
			var plan: AttackPlan = profile.attack_plans[brain.attack_next]
			for hand in boss.caster.staff_count:
				if boss.caster.is_winding(hand):
					var at: int = boss.staff_entries().find_custom(func(entry: StaffCards) -> bool: return entry.staff == boss.caster.staff_of(hand))
					check(plan.staffs.has(at), "attack %d winds up staff %d" % [brain.attack_next, at])
					wound[at] = true
		elif attacking:
			check_equal(wound.size(), profile.attack_plans[made[-1]].staffs.size(), "attack %d: every staff of it" % made[-1])
			if range(profile.attack_plans.size()).all(func(at: int) -> bool: return made.has(at)):
				return made
		attacking = now
	return made


func _adds() -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		if is_instance_valid(enemy) and enemy != boss and not (enemy as Actor).is_dying():
			found.append(enemy as Actor)
	return found


func _fell_adds() -> void:
	for add: Actor in _adds():
		Spawning.land_bodies([add])
		root.get_node("Combat").call("hit", -1, add, 100000.0)


func test_it_plays_the_vigil_ghost_form_and_the_waking() -> void:
	_begin(1, Vector2(70.0, -40.0))
	_check_order(_play_all(mourner.profile, 200.0), mourner.profile)
	boss.health.take(boss.health.max_health * 0.4)
	check(_until(func() -> bool: return boss.phases.current == 0, 5.0) >= 0.0, "ghost form")
	tick.run(STEP)
	check(boss.health.held and boss.phases.adds_left() == 3, "held by three")
	check(_until(func() -> bool: return _adds().size() == 3, 4.0) >= 0.0, "that rise one after another")
	for i in 120:
		tick.run(STEP)
		check(not _any_winds(), "a ghost casts nothing")
	_fell_adds()
	check(_until(func() -> bool: return not boss.health.held, 1.0) >= 0.0, "free once they fell")
	check(_until(func() -> bool: return boss.phases.current == 1, 8.0) >= 0.0, "it wakes after its daze")
	check(_until(func() -> bool: return boss.caster.lent.size() == 3, 8.0) >= 0.0, "every element lent")
	_check_order(_play_all(mourner.phases[1].profile, 260.0), mourner.phases[1].profile)


func _check_order(made: PackedInt32Array, profile: AIProfile) -> void:
	check(not made.is_empty() and profile.attack_plans[made[0]].opens, "its opening first: %s" % [made])
	for at in profile.attack_plans.size():
		check(made.has(at), "attack %d came round: %s" % [at, made])
	for n in range(1, made.size()):
		check(made[n] != made[n - 1], "none twice running: %s" % [made])


## Lights drawn while stones lie broken: as they are warned of the nearest rise, and stand before they burn.
func test_the_lights_raise_cover() -> void:
	_begin(1, Vector2(70.0, -40.0))
	var wizard := flow.get_wizard(0) as Actor
	var stones: Array[Actor] = _stones()
	check(stones.size() >= 8, "its hall has stones")
	for stone in stones:
		root.get_node("Combat").call("hit", wizard.id, stone, 100000.0)
	tick.run(STEP)
	check(_stones().all(func(stone: Actor) -> bool: return not stone.state_triggers.in_first_state()), "all broken")
	var brain: AIBrain = (boss.controller as AIController).brain
	var profile: AIProfile = mourner.profile
	_until(func() -> bool: return brain.state == AIBrain.State.ATTACK, 10.0)
	_until(func() -> bool: return brain.state != AIBrain.State.ATTACK, 10.0)
	brain.attack_next = range(profile.attack_plans.size()).filter(func(at: int) -> bool: return profile.attack_plans[at].raises > 0)[0]
	check(_until(func() -> bool: return brain.state == AIBrain.State.ATTACK, 15.0) >= 0.0, "it comes to its lights")
	check(_until(func() -> bool: return _whole().size() >= profile.attack_plans[brain.attack_next].raises, 1.15) >= 0.0, "stones stand before they burn: %d" % _whole().size())
	check(range(4).any(func(hand: int) -> bool: return boss.caster.is_winding(hand)), "still a warning")
	check(_whole().any(func(stone: Actor) -> bool: return stone.place().distance_to(wizard.place()) < 130.0), "one within the wizard's reach")


func _stones() -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and String(prop.prop.id).begins_with("tombstone_"):
			found.append(prop)
	return found


func _whole() -> Array[Actor]:
	return _stones().filter(func(stone: Actor) -> bool: return stone.state_triggers.in_first_state() and not stone.is_spawning())


## The whole of it, in its own hall: it lies asleep, is woken, stands, is fought through its three forms by
## its own health alone, dies, is buried and leaves its stone, and the hall is cleared and stays so.
func test_from_its_entrance_to_its_grave() -> void:
	input.call("add_virtual_device", 0)
	var events: EventBus = EventBus.of(root)
	events.play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	var wizard := flow.get_wizard(0) as Actor
	wizard.health.invincible = true
	for i in 120:
		tick.run(STEP)
	check(boss.is_spawning() and boss.spawn_waits, "asleep until somebody comes near")
	wizard.set_place(boss.place() + Vector2(0.0, 60.0))
	var took: float = _until(func() -> bool: return not boss.is_spawning(), 20.0)
	check(took >= mourner.entrance.seconds - 0.2, "its entrance is played: %s s" % took)
	var seen: Array[int] = []
	var buried: Array[Vector2] = []
	var on_buried: Callable = func(_actor: int, at: Vector2) -> void: buried.append(at)
	events.boss_buried.connect(on_buried)
	var combat: Node = root.get_node("Combat")
	for i in roundi(180.0 / STEP):
		if not is_instance_valid(boss) or boss.is_dying():
			break
		if not seen.has(boss.phases.current):
			seen.append(boss.phases.current)
		# A steady fight: about 30 damage a second, on what holds it while it is held; none while it is dazed, for a
		# party quick enough fells it there, before its last rites.
		if i % 20 == 0 and boss.phases.daze_left <= 0.0:
			var held: Array[Actor] = _adds() if boss.health.held else ([] as Array[Actor])
			combat.call("hit", wizard.id, held[0] if not held.is_empty() else boss, 10.0)
		tick.run(STEP)
	check(not is_instance_valid(boss) or boss.is_dying(), "it falls")
	check_equal(seen, [-1, 0, 1, 2, 3] as Array[int], "through each form")
	# What died goes as the frame ends, its casts with it.
	await process_frame
	wizard.set_place(_hall().get_center() + Vector2(-200.0, 60.0))
	var stone: Callable = func() -> bool: return _stones().any(func(one: Actor) -> bool: return one.prop.id == mourner.burial.leaves and not one.is_spawning())
	took = _until(stone, mourner.burial.leaves_after + 5.0)
	events.boss_buried.disconnect(on_buried)
	check_equal(buried.size(), 1, "buried once")
	check(took >= mourner.burial.leaves_after - 0.5, "its own stone stands on the grave: %s s" % took)
	check(flow.life.has(0, RoomLife.CLEARED) and _adds().is_empty(), "the hall is cleared, its staffs gone")
	# One that was rising as it fell stands.
	for i in roundi(2.0 / STEP):
		tick.run(STEP)
	var broken: int = _stones().size() - _whole().size()
	var late: Array[String] = []
	var on_hit: Callable = func(caster: int, target: Node, _amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
		late.append("%d %s %s on %s" % [caster, kind, card, target.name])
	events.hit_landed.connect(on_hit)
	for i in roundi(30.0 / STEP):
		tick.run(STEP)
	events.hit_landed.disconnect(on_hit)
	check(late.is_empty(), "nothing of it hits any more: %s" % [late.slice(0, 5)])
	check(flow.regrowth.rooms.is_empty() and _stones().size() - _whole().size() == broken, "and nothing rises in it any more")


func _hall() -> Rect2:
	var grid: RoomGrid = root.get_node("Projectiles").call("grid") as RoomGrid
	return grid.place_rect(0)


## Its staffs left alone, ghost form ends by itself: no dead end.
func test_ghost_form_ends_by_itself() -> void:
	_begin(1, Vector2(70.0, -40.0))
	boss.health.take(boss.health.max_health * 0.4)
	check(_until(func() -> bool: return boss.phases.current == 0, 5.0) >= 0.0, "ghost form")
	var took: float = _until(func() -> bool: return boss.phases.current == 1, 45.0)
	check(took > 25.0 and took < 40.0, "about half a minute: %s" % took)


# --- Last Rites (GY14) -------------------------------------------------------------------

## Its phase `index` begun as after the ones before it, its body at that health, the wizards by a wall.
func _to_phase(index: int) -> void:
	for seat in 4:
		if flow.get_wizard(seat) == null:
			continue
		(flow.get_wizard(seat) as Actor).set_place(_hall().position + Vector2(90.0 + 24.0 * seat, 90.0))
	boss.health.health = boss.health.max_health * mourner.phases[index].health_below
	boss.phases.begin(index)
	tick.run(STEP)
	check_equal(boss.phases.current, index, "its phase")


func _attack_of() -> AttackPlan:
	var brain: AIBrain = (boss.controller as AIController).brain
	return AIAttackPlans.current(brain) if brain.state == AIBrain.State.ATTACK else null


## Ghost form a second time, then the ring: every pattern of it comes round, the ring broken stuns it and
## comes again half as many, and what it was hurt by meanwhile fells it.
func test_the_second_ghost_form_and_its_last_rites() -> void:
	_begin(1, Vector2(70.0, -40.0))
	_to_phase(2)
	check_equal([boss.health.held, boss.phases.adds_left()], [true, 3], "held by three again")
	check(_until(func() -> bool: return _adds().size() == 3, 4.0) >= 0.0, "all up")
	for add in _adds():
		check(boss.fights_beside(add) and add.fights_beside(boss), "it and its lights never go for each other")
	_fell_adds()
	check(_until(func() -> bool: return boss.phases.current == 3, 8.0) >= 0.0, "its last form after its daze")
	check(_until(func() -> bool: return boss.circled_by == 8 and boss.circled_coming == 0, 6.0) >= 0.0, "eight round it")
	var rest: Vector2 = _hall().position + _hall().size * mourner.phases[3].profile.rest_at
	check(_until(func() -> bool: return boss.place().distance_to(rest) < 6.0, 12.0) >= 0.0, "at its resting place")
	var made: Array[AttackPlan] = []
	var health: float = boss.health.health
	for i in roundi(60.0 / STEP):
		tick.run(STEP)
		boss.health.health = health
		for add: Actor in _adds():
			add.health.health = add.health.max_health
		var plan: AttackPlan = _attack_of()
		if plan != null and not made.has(plan):
			made.append(plan)
		if made.size() == 3:
			break
	check(made.size() == 3 and made[0].opens and made.all(func(plan: AttackPlan) -> bool: return plan.by_circle), "its opening, then the other two")
	_fell_adds()
	check(_until(func() -> bool: return root.get_node("Combat").call("dazed_left", boss.id) > 0.0, 1.0) >= 0.0, "stunned")
	check(_until(func() -> bool: return _attack_of() != null and _attack_of().alone, 8.0) >= 0.0, "it casts itself meanwhile")
	check(_until(func() -> bool: return boss.circled_by == 4 and boss.circled_coming == 0, 10.0) >= 0.0, "half as many come again")
	root.get_node("Combat").call("hit", -1, boss, 100000.0)
	check(_until(func() -> bool: return _adds().is_empty(), 4.0) >= 0.0, "they fall with it")


## A wizard who stands in the ring is met there; one is down and helped up again and the ring goes on;
## and with everybody down the run ends.
func test_a_wizard_in_the_ring_and_everybody_down_and_up_again() -> void:
	_begin(2, Vector2(20.0, 10.0))
	_to_phase(3)
	# Its ring's shots hurt it too, and would fell it before the run is lost.
	boss.health.invincible = true
	check(_until(func() -> bool: return _attack_of() != null, 8.0) >= 0.0, "it begins with them inside")
	for seat in 2:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.invincible = false
		wizard.set_place(boss.place() + Vector2(24.0 * seat, 12.0))
	var hurt: Callable = func() -> bool: return (flow.get_wizard(0) as Actor).health.health < (flow.get_wizard(0) as Actor).health.max_health
	check(_until(hurt, 6.0) >= 0.0, "the middle is no place to rest")
	var down := flow.get_wizard(0) as Actor
	var friend := flow.get_wizard(1) as Actor
	friend.health.invincible = true
	friend.set_place(down.place() + Vector2(8.0, 0.0))
	down.health.take(100000.0)
	check(down.is_down(), "down among them")
	check(_until(func() -> bool: return not down.is_down(), 20.0) >= 0.0, "and helped up")
	down.health.invincible = true
	check(_until(func() -> bool: return _attack_of() == null, 12.0) >= 0.0 and _until(func() -> bool: return _attack_of() != null, 12.0) >= 0.0, "one attack after another")
	var ended: Array[bool] = []
	var hear: Callable = func(victory: bool) -> void: ended.append(victory)
	EventBus.of(root).run_ended.connect(hear)
	for wizard: Actor in [down, friend]:
		wizard.health.invincible = false
		wizard.health.take(100000.0)
	check(_until(func() -> bool: return not ended.is_empty(), 15.0) >= 0.0, "with everybody down the run ends, lost")
	check_equal(ended, [false] as Array[bool], "once")
	check(_until(func() -> bool: return flow.mode == FlowScript.MODE_HUB and flow.state == FlowScript.State.RUNNING, 15.0) >= 0.0, "and they are back in the hub")
	EventBus.of(root).run_ended.disconnect(hear)


## It dies in each of its forms, its staffs still up: they go with it and it is buried.
func test_it_dies_in_each_form() -> void:
	for phase in [0, 1, 2, 3]:
		_begin(1, Vector2(70.0, -40.0))
		_to_phase(phase)
		for i in 200:
			tick.run(STEP)
		boss.health.hold(false)
		root.get_node("Combat").call("hit", -1, boss, 100000.0)
		check(_until(func() -> bool: return flow.life.has(0, RoomLife.CLEARED), 6.0) >= 0.0, "phase %d: cleared" % phase)
		check(_adds().is_empty(), "phase %d: nobody left" % phase)
		flow.stop_run()
		input.call("leave", 0)
		await commands_applied()


## In the finale, mid-pattern: played on, then put back and played again, the same at every tick.
func test_its_last_rites_through_a_snapshot() -> void:
	_begin(2, Vector2(70.0, -40.0))
	_to_phase(3)
	check(_until(func() -> bool: return _attack_of() != null, 8.0) >= 0.0, "it begins")
	for i in 80:
		tick.run(STEP)
	var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var walk := StateWalk.new()
	walk.with_paths = false
	var first: Array[Dictionary] = []
	for round in 2:
		if round == 1:
			check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
		for at in 300:
			tick.run(STEP)
			var now: Dictionary = SimHash.areas(tick.state_areas(), walk)
			if round == 0:
				first.append(now)
			elif now != first[at]:
				check(false, "tick %d: the state parted" % at)
				return


func test_nobody_is_left_out_of_view_below_it() -> void:
	_begin(2, Vector2(-60.0, 40.0))
	for i in 900:
		tick.run(STEP)
	check(boss.place().y >= (flow.get_wizard(0) as Actor).place().y - MOST_BELOW - 6.0, "it stayed near them")
