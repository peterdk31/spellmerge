extends "res://tests/support/suite.gd"
## A room with a boss made here and one phase that calls the adds of one entry (`adds`), on the real
## autoloads and the real tick: what the tests of a phase's adds share (test_flow_adds_more.gd,
## test_flow_adds_held.gd).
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


func _hashes() -> Dictionary:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.areas(tick.state_areas(), walk)
