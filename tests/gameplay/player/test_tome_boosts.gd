extends "res://tests/support/suite.gd"
## The tome's boosts (meta progression MP10, docs/milestones/meta-progression.md, `WizardEffect`;
## gameplay/player, `WizardBoosts`): a hub whose meta has tome ranks built stands every seat's wizard
## with its base stats raised (most health, power, walk, every staff's regen); a rank bought at the tome
## in the hub (the place command, Progression's purchase, `meta_built`) raises every wizard there at
## once, by that rank's share alone; the run from the circle stands its wizards with every rank the hub
## held, once (never twice); a seat joining the hub after a rank was bought there stands as raised as
## the others (Flow's `tome_built`); a snapshot taken after a purchase and restored keeps the numbers,
## never raising them again; and a staff's pool gets its mana back faster by the regen's share.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WIZARD := preload("res://content/wizard/base/wizard.tscn")

const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `place_act_done` as [seat, why].
var done: Array[Array] = []
## The wizard scene's own numbers: most health, power, walk.
var base_health: float = 0.0
var base_power: float = 0.0
var base_speed: float = 0.0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	done.clear()
	events.place_act_done.connect(_on_done)
	var scene: Node = own(WIZARD.instantiate()) as Node
	for child in scene.get_children():
		if child is Health:
			base_health = (child as Health).max_health
		elif child is Mover:
			base_speed = (child as Mover).speed
		elif child is Stats:
			var stats := child as Stats
			base_power = stats.base.power if stats.base != null else 1.0


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


## A meta with the tome's entries at `ranks` (id to rank) and `dust` Runedust.
func _meta(ranks: Dictionary, dust: int = 0) -> RunMeta:
	var meta := RunMeta.new()
	for id: StringName in ranks:
		meta.set_rank(id, ranks[id])
	meta.set_runedust(dust)
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


func _buy(seat: int, id: StringName) -> void:
	events.call("apply_command", &"place_act_requested", [seat, &"tome", id, 0])
	_tick()


## Every wizard onto the stone, and seat 0's A there: the run starts after the departure.
func _run_from_stone() -> void:
	var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, centre + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		_tick()


## Seat `seat`'s wizard stands with `health`, `power`, `speed` and `regen` × its base numbers.
func _check_raised(seat: int, health: float, power: float, speed: float, regen: float, what: String) -> void:
	var wizard := flow.get_wizard(seat) as Actor
	if wizard == null:
		check(false, "%s: seat %d has a wizard" % [what, seat])
		return
	check(is_equal_approx(wizard.health.max_health, base_health * health), "%s: seat %d's most health %s (× %s)" % [what, seat, wizard.health.max_health, health])
	check(is_equal_approx(wizard.health.health, wizard.health.max_health), "%s: seat %d stays whole" % [what, seat])
	check(is_equal_approx(wizard.stats.power, base_power * power), "%s: seat %d's power %s (× %s)" % [what, seat, wizard.stats.power, power])
	check(is_equal_approx(wizard.mover.speed, base_speed * speed), "%s: seat %d's walk %s (× %s)" % [what, seat, wizard.mover.speed, speed])
	check(is_equal_approx(wizard.caster.regen_scale, regen), "%s: seat %d's regen × %s" % [what, seat, wizard.caster.regen_scale])


func test_every_tome_entry_is_sold_at_the_tome() -> void:
	var ids: Array[StringName] = []
	for row: PlaceRow in PlaceRow.rows_at(registry, &"tome"):
		ids.append(row.row_id())
	check_equal(ids, [&"vitality", &"might", &"focus", &"stride"] as Array[StringName], "the tome's four stats, in their order")


func test_a_hub_with_tome_ranks_stands_every_wizard_raised() -> void:
	_land(_meta({&"vitality": 3, &"might": 2, &"focus": 1, &"stride": 3}), 2)
	for seat in 2:
		_check_raised(seat, 1.30, 1.20, 1.30, 1.10, "the hub")


func test_a_hub_with_no_tome_ranks_stands_the_wizards_as_they_are() -> void:
	_land(_meta({}))
	_check_raised(0, 1.0, 1.0, 1.0, 1.0, "no ranks")


func test_a_rank_bought_at_the_tome_raises_every_wizard_at_once_and_the_run_carries_it() -> void:
	_land(_meta({&"vitality": 1}, 200), 2)
	_check_raised(0, 1.10, 1.0, 1.0, 1.0, "before")
	_buy(0, &"vitality")
	check_equal(done.back(), [0, ""], "the second Vitality rank bought")
	_buy(1, &"might")
	check_equal(done.back(), [1, ""], "the first Might rank bought, by the other seat")
	_buy(1, &"focus")
	_buy(0, &"stride")
	for seat in 2:
		_check_raised(seat, 1.20, 1.10, 1.10, 1.10, "bought in the hub")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started from the circle")
	for seat in 2:
		_check_raised(seat, 1.20, 1.10, 1.10, 1.10, "the run")


func test_a_run_with_tome_ranks_stands_its_wizards_raised_once() -> void:
	_land(_meta({&"vitality": 3, &"might": 3, &"focus": 3, &"stride": 3}))
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	_check_raised(0, 1.30, 1.30, 1.30, 1.30, "the run")
	_tick(30)
	_check_raised(0, 1.30, 1.30, 1.30, 1.30, "a moment later, never raised twice")


func test_a_staff_s_pool_gets_its_mana_back_faster_by_the_regen_s_share() -> void:
	_land(_meta({&"focus": 3}))
	var wizard := flow.get_wizard(0) as Actor
	var hand: int = -1
	for at in Caster.MAX_STAFFS:
		if wizard.caster.holds(at):
			hand = at
			break
	if hand < 0:
		check(false, "the wizard holds a staff")
		return
	var staff: StaffBase = wizard.caster.staff_of(hand)
	wizard.caster.set_mana(hand, 0.0)
	_tick(30)
	var got: float = wizard.caster.mana_of(hand)
	var raised: float = minf(staff.mana_regen * 1.30 * 30.0 * DT, staff.max_mana)
	check(staff.mana_regen * 30.0 * DT < staff.max_mana, "half a second does not fill the pool (the test means something)")
	check(absf(got - raised) < 0.01, "half a second's mana × 1.30: %s, not %s" % [got, raised])


func test_a_seat_joining_after_a_rank_was_bought_stands_as_raised() -> void:
	_land(_meta({&"vitality": 1}, 200))
	_buy(0, &"vitality")
	_buy(0, &"might")
	check_equal(done.back(), [0, ""], "two ranks bought")
	input.add_virtual_device(1)
	await commands_applied()
	_tick(2)
	_check_raised(1, 1.20, 1.10, 1.0, 1.0, "a seat joining after")
	_check_raised(0, 1.20, 1.10, 1.0, 1.0, "the seat that bought")


func test_a_restore_after_a_purchase_keeps_the_numbers_once() -> void:
	_land(_meta({}, 200))
	_buy(0, &"vitality")
	_buy(0, &"stride")
	_check_raised(0, 1.10, 1.0, 1.10, 1.0, "bought")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	_buy(0, &"vitality")
	_check_raised(0, 1.20, 1.0, 1.10, 1.0, "bought again")
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored")
	_tick(5)
	_check_raised(0, 1.10, 1.0, 1.10, 1.0, "restored to before the second, never raised again")
