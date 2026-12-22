extends "res://tests/support/suite.gd"
## The Last Mourner's fight as the game plays it (graveyard GY10): in its own hall, against wizards nothing
## hurts who stand still, on the real autoloads. It makes its attacks one at a time,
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


func _winds(staff: int) -> bool:
	return boss.caster.is_winding(staff)


## Whether a staff but `other` winds up.
func _any_winds(other: int = -1) -> bool:
	return range(boss.caster.staff_count).any(func(at: int) -> bool: return at != other and _winds(at))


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
	for at in 4:
		check(_until(_winds.bind(at), 14.0) >= 0.0, "attack %d of the Vigil" % at)
		check(not _any_winds(at), "alone")
		if mourner.profile.attack_plans[at].at_rest:
			check(boss.place().distance_to(_rest()) < 6.0, "the lights from its resting place")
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
	for plan: AttackPlan in mourner.phases[1].profile.attack_plans:
		check(_until(_winds.bind(plan.staffs[0]), 16.0) >= 0.0, "a mixed attack")
		if plan.at_rest:
			check(boss.place().distance_to(_rest()) < 6.0, "from its resting place")
		check(_until(_winds.bind(plan.staffs[1]), 4.0) >= 0.0, "its second staff joins in")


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
