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
		# A steady fight: about 30 damage a second, on what holds it while it is held.
		if i % 20 == 0:
			var held: Array[Actor] = _adds() if boss.health.held else ([] as Array[Actor])
			combat.call("hit", wizard.id, held[0] if not held.is_empty() else boss, 10.0)
		tick.run(STEP)
	check(not is_instance_valid(boss) or boss.is_dying(), "it falls")
	check_equal(seen, [-1, 0, 1] as Array[int], "through each form")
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


func test_nobody_is_left_out_of_view_below_it() -> void:
	_begin(2, Vector2(-60.0, 40.0))
	for i in 900:
		tick.run(STEP)
	check(boss.place().y >= (flow.get_wizard(0) as Actor).place().y - MOST_BELOW - 6.0, "it stayed near them")
