extends "res://tests/support/suite.gd"
## A phase that sets its room's props (`EnemyPhase.props`, `PhaseProps`, Flow's `PropCalls`; third-place.md, BJ6), on
## the real autoloads: the Castaway's body in the beach's trial room, whose thickets come up in the order and time
## its phase says, never on a body, for as long as the phase lasts, and the same through a snapshot.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const MOMENTS: BodyMoments = preload("res://content/bosses/castaway/moments.tres")
const LAIR: StringName = &"test_prop_calls_lair"
const BOSS_ID: StringName = &"test_prop_calls_boss"
const THICKET: StringName = &"thicket"
const STAFF: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")
const GAP: float = 0.2
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var registry: Node
var _data: EnemyBase


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_data = registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	if _data == null:
		_data = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
		_data.id = BOSS_ID
		_data.scene = MOMENTS.body
		_data.boss = true
		_data.biomes = [LAIR] as Array[StringName]
		_data.contact_damage = 0
		_data.move_speed = 0.0
		_data.max_health = 1000.0
		_data.staffs = [] as Array[StaffCards]
		registry.call("add", &"bosses", _data)
	_data.phases = [] as Array[EnemyPhase]
	SessionRules.machine().boss_intros = 0


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


static func _entry(order: PhaseProps.Order = PhaseProps.Order.ACROSS) -> PhaseProps:
	var entry := PhaseProps.new()
	entry.prop = THICKET
	entry.state = &"thick"
	entry.from = [&"cut", &"burnt", &"shoots"] as Array[StringName]
	entry.order = order
	entry.gap = GAP
	return entry


## The beach with its boss, whose one phase sets `entries`; every thicket of its room cut down.
func _begin(entries: Array[PhaseProps]) -> Actor:
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.transition = 0.0
	phase.props = entries
	var last := EnemyPhase.new()
	last.health_below = 0.1
	_data.phases = [phase, last] as Array[EnemyPhase]
	check_equal(_data.problems(), PackedStringArray(), "its data is sound")
	var room := registry.call("get_resource", &"rooms", &"shore_trial") as RoomBase
	flow.run_id_to_play = PinnedRun.pin(registry, room)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	tick.run(DT)
	(flow.get_wizard(0) as Actor).health.invincible = true
	flow._on_dev_spawn_requested(0, BOSS_ID)
	var boss: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		if (enemy as Actor).data.id == BOSS_ID:
			boss = enemy as Actor
	check(boss != null, "the boss stands on the beach")
	while boss.is_spawning():
		tick.run(DT)
	# Nobody else is about, to stand in a thicket's way.
	for node: Node in flow.contents.bodies.duplicate():
		var other := node as Actor if is_instance_valid(node) else null
		if other != null and other != boss and other.mover != null:
			other.die(-1)
	for thicket in _thickets():
		thicket.state_triggers.enter(&"cut")
	_run(0.05)
	return boss


func _run(seconds: float) -> void:
	for i in roundi(seconds / DT):
		tick.run(DT)


func _thickets() -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.contents.bodies:
		var prop := node as Actor if is_instance_valid(node) else null
		if prop != null and prop.prop != null and prop.prop.id == THICKET:
			found.append(prop)
	return found


func _up() -> Array[Actor]:
	return _thickets().filter(func(one: Actor) -> bool: return one.state_triggers.state_id() == &"thick")


func _next_phase(boss: Actor, share: float = 0.4) -> void:
	# Not a hit, which would daze it.
	boss.health.take(boss.health.health - boss.health.max_health * share)


func test_they_come_up_one_by_one_in_its_order() -> void:
	var entry: PhaseProps = _entry()
	entry.wait = 0.5
	var boss: Actor = _begin([entry] as Array[PhaseProps])
	var many: int = _thickets().size()
	check(many >= 4, "the beach has thickets (%d)" % many)
	_next_phase(boss)
	_run(0.45)
	check_equal(_up().size(), 0, "none before its wait is over")
	var seen: Array[Actor] = []
	for n in many:
		_run(GAP if n > 0 else 0.1)
		var up: Array[Actor] = _up()
		check_equal(up.size(), n + 1, "one more each %s s" % GAP)
		for one in up:
			if not seen.has(one):
				seen.append(one)
	for n in range(1, seen.size()):
		check(seen[n].place().x >= seen[n - 1].place().x, "from the left to the right")
	_run(0.1)
	check(flow.prop_calls.callers.is_empty(), "and the call is over")


func test_the_orders() -> void:
	var boss: Actor = _begin([] as Array[PhaseProps])
	var from: Vector2 = boss.place()
	var room: int = int(flow.call(&"_room_at", from))
	for order: PhaseProps.Order in [PhaseProps.Order.NEAR, PhaseProps.Order.FAR, PhaseProps.Order.DOWN, PhaseProps.Order.LAID]:
		var ids: PackedInt32Array = PropCalls._listed(_entry(order), from, room, flow.contents.bodies, flow._room_at)
		var places: Array[Vector2] = []
		for id in ids:
			places.append((boss.actors.node_of(id) as Actor).place())
		check_equal(places.size(), _thickets().size(), "every one")
		var laid: Array[Actor] = _thickets()
		for n in range(1, places.size()):
			var near: float = places[n].distance_to(from) - places[n - 1].distance_to(from)
			match order:
				PhaseProps.Order.NEAR:
					check(near >= -0.01, "the nearest first")
				PhaseProps.Order.FAR:
					check(near <= 0.01, "the farthest first")
				PhaseProps.Order.DOWN:
					check(places[n].y >= places[n - 1].y, "from the top down")
				PhaseProps.Order.LAID:
					check_equal(ids[n], laid[n].id, "as they lie")


## Round their middle by the clock, or back, whatever way they are laid: straight up is twelve, the last or the first.
func test_round_by_the_clock() -> void:
	var hours: Array[float] = []
	for hour in range(1, 13):
		hours.append(PropCalls._hour(Vector2.UP.rotated(TAU * hour / 12.0) * 80.0))
	for n in range(1, hours.size()):
		check(hours[n] > hours[n - 1] + 0.4, "%d after %d" % [n + 1, n])
	check(hours[0] > 0.0, "one is the first")
	for off: float in [-0.001, 0.0, 0.001] as Array[float]:
		check(PropCalls._hour(Vector2(off, -90.0)) > 6.0, "a hair to a side it is twelve still")
	var boss: Actor = _begin([] as Array[PhaseProps])
	var room: int = int(flow.call(&"_room_at", boss.place()))
	var there: PackedInt32Array = PropCalls._listed(_entry(PhaseProps.Order.ROUND), boss.place(), room, flow.contents.bodies, flow._room_at)
	var back: PackedInt32Array = PropCalls._listed(_entry(PhaseProps.Order.ROUND_BACK), boss.place(), room, flow.contents.bodies, flow._room_at)
	back.reverse()
	check_equal(back, there, "the one is the other backwards")


func test_none_closes_on_a_body() -> void:
	_stood_on(0.0)


func test_nor_in_a_later_round() -> void:
	_stood_on(0.4)


func _stood_on(every: float) -> void:
	var entry: PhaseProps = _entry()
	entry.gap = 0.0
	entry.every = every
	var boss: Actor = _begin([entry] as Array[PhaseProps])
	var many: int = _thickets().size()
	var one: Actor = _thickets()[1]
	var wizard := flow.get_wizard(0) as Actor
	var home: Vector2 = wizard.place()
	wizard.set_place(one.place() + Vector2(0.0, -14.0))
	_run(0.05)
	_next_phase(boss)
	_run(1.0)
	check_equal(_up().size(), many - 1, "the others are up at once")
	check_equal(one.state_triggers.state_id(), &"cut", "the one the wizard stands in waits")
	wizard.set_place(home)
	_run(0.1)
	check_equal(_up().size(), many, "and comes up as they are gone")


func test_it_leaves_what_is_in_another_state_and_ends_with_its_phase() -> void:
	var entry: PhaseProps = _entry()
	entry.from = [&"burnt"] as Array[StringName]
	entry.gap = 0.0
	entry.every = 0.5
	var boss: Actor = _begin([entry] as Array[PhaseProps])
	_next_phase(boss)
	_run(0.3)
	check_equal(_up().size(), 0, "those cut down stay")
	_thickets()[0].state_triggers.enter(&"burnt")
	_run(0.5)
	check_equal(_up().size(), 1, "one burnt since comes up in the next round")
	_next_phase(boss, 0.05)
	_thickets()[1].state_triggers.enter(&"burnt")
	_run(1.0)
	check(_up().size() == 1 and flow.prop_calls.callers.is_empty(), "none once the phase is over")


func test_it_waits_with_its_caller_and_ends_with_it() -> void:
	var boss: Actor = _begin([_entry()] as Array[PhaseProps])
	_next_phase(boss)
	_run(0.5)
	var up: int = _up().size()
	boss.possessed_by = Possession.new()
	_run(0.6)
	check_equal(_up().size(), up, "none while another drives it")
	boss.possessed_by = null
	_run(0.5)
	check(_up().size() > up, "on again after")
	up = _up().size()
	boss.die(-1)
	_run(0.6)
	check(_up().size() == up and flow.prop_calls.callers.is_empty(), "none once it is dead")
	await process_frame
	check_equal((root.get_node("Projectiles").get(&"fronts") as ShotFronts).live, 0, "nor does its parasol cover anything")


func test_a_run_s_end_forgets_them() -> void:
	var boss: Actor = _begin([_entry()] as Array[PhaseProps])
	_next_phase(boss)
	_run(0.3)
	check_equal(flow.prop_calls.callers.size(), 1, "a call is under way")
	flow.stop_run()
	check(flow.prop_calls.callers.is_empty(), "and gone with the run")


## Its call half through and a beam held at the boss's parasol: put back, all goes on the same.
func test_a_snapshot_goes_on_the_same() -> void:
	_goes_on_the_same(true)


## The same with a thicket held up by the wizard who stands in it.
func test_a_snapshot_with_one_held_up() -> void:
	_goes_on_the_same(false)


func _goes_on_the_same(beams: bool) -> void:
	var entry: PhaseProps = _entry()
	entry.gap = 0.3
	var boss: Actor = _begin([entry] as Array[PhaseProps])
	check_equal((root.get_node("Projectiles").get(&"fronts") as ShotFronts).live, 1, "its parasol is laid")
	_next_phase(boss)
	_run(0.3)
	var wizard := flow.get_wizard(0) as Actor
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", wizard.id, 1, spells.call("compile_staff", [&"beam"] as Array[StringName], STAFF))
	var middle: Vector2 = boss.place() + boss.body_offset
	var next: Actor = _thickets().filter(func(one: Actor) -> bool: return flow.prop_calls.to_come[0].has(one.id))[0]
	var stops: Array[int] = [0]
	var on_cue := func(by: int, cue: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		stops[0] += 1 if by == boss.id and cue == boss.front_guard.block_cue else 0
	events.cue_shown.connect(on_cue)
	if beams:
		_run(0.35)
		wizard.set_place(middle + boss.aim * 110.0)
		spells.call("cast_staff", wizard.id, 1, wizard.place(), -boss.aim, 100.0)
	else:
		# In its way all the time: a blow that pushed the wizard off let it come up, in one run of twenty.
		for i in roundi(3.0 / DT):
			wizard.set_place(next.place() + Vector2(0.0, -14.0))
			tick.run(DT)
	_run(0.05)
	var up: int = _up().size()
	check(up > 0 and up < _thickets().size(), "half of them are up")
	check(beams or not flow.prop_calls.held_up[0].is_empty(), "one is held up")
	var snapshot := Snapshot.take(tick.call(&"state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	stops[0] = 0
	_run(1.0)
	var stopped: int = stops[0]
	check_equal(stopped > 0, beams, "the parasol stops the beam")
	var hashes: Dictionary = SimHash.areas(tick.call(&"state_areas"), StateWalk.new())
	check(_up().size() > up, "more came up")
	check_equal(snapshot.restore(tick.call(&"state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(_up().size(), up, "as many as there were")
	stops[0] = 0
	_run(1.0)
	check_equal(stops[0], stopped, "as often as the first time")
	events.cue_shown.disconnect(on_cue)
	check_equal(SimHash.areas(tick.call(&"state_areas"), StateWalk.new()), hashes, "every area as it was the first time")


## What a body sets as it dies (`EnemyBase.death_props`) comes though its caller is gone, over a snapshot too.
func test_the_dead_set_theirs_too() -> void:
	var boss: Actor = _begin([] as Array[PhaseProps])
	var many: int = _thickets().size()
	_data.death_props = [_entry(PhaseProps.Order.LAID)] as Array[PhaseProps]
	root.get_node("Combat").call("hit", (flow.get_wizard(0) as Actor).id, boss, 100000.0)
	_run(GAP + 0.1)
	check_equal(_up().size(), 2, "one after another")
	var snapshot := Snapshot.take(tick.call(&"state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	_run(GAP * many)
	check_equal(_up().size(), many, "all of them")
	check(flow.prop_calls.callers.is_empty(), "and the call is over")
	check_equal(snapshot.restore(tick.call(&"state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(_up().size(), 2, "as many as there were")
	_run(GAP * many)
	check_equal(_up().size(), many, "and all of them again")
	_data.death_props = [] as Array[PhaseProps]


func test_what_is_wrong_with_an_entry() -> void:
	check_equal(_entry().problems(), PackedStringArray(), "sound")
	check_equal(_entry().prop_problems(registry.call("get_resource", &"props", THICKET) as PropBase), PackedStringArray(), "and its prop has those states")
	var bad := PhaseProps.new()
	bad.gap = -1.0
	check_equal(bad.problems().size(), 2, "no prop, a time below 0: %s" % bad.problems())
	check_equal(bad.prop_problems(null).size(), 1, "no such prop")
	var data := _data.duplicate() as EnemyBase
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.props = [bad, null] as Array[PhaseProps]
	data.phases = [phase] as Array[EnemyPhase]
	check_equal(data.problems().size(), 3, "its enemy's data says so: %s" % data.problems())
	data.phases = [] as Array[EnemyPhase]
	var over := _entry()
	over.every = 2.0
	data.death_props = [over] as Array[PhaseProps]
	check_equal(data.problems().size(), 1, "nor round and round by the dead: %s" % data.problems())
	for folder: StringName in [&"bosses", &"enemies"]:
		for id: StringName in registry.call("get_ids", folder):
			for each: EnemyPhase in (registry.call("get_resource", folder, id) as EnemyBase).phases:
				for props: PhaseProps in each.props:
					check_equal(props.prop_problems(registry.call("get_resource", &"props", props.prop) as PropBase), PackedStringArray(), "%s" % id)
