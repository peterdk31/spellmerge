extends "res://tests/support/suite.gd"
## Pacts in play (meta progression MP13 and MP13b, docs/milestones/meta-progression.md, "Pacts"): in
## the hub any seat buys a pact (on at once) or turns one on or off at the pact stone (the one place
## command), the pacts on told to the view (`pacts_changed`); two seats toggling one pact in a tick leave
## it as it was (seat order, the last change wins); the hub's wizards stand as the run will start them, a
## pact turned on or off changing them at once, a seat joining later too; a landing with pacts on (the
## save's) tells them and stands its wizards with them; the run from the circle takes the pacts on with the
## hub's meta (stepping in is consent): its `Sim.meta` has them, its ruling stacks their effects (the
## depth scaling, the coins, the dust shares added) and its wizards stand with three quarters of their
## most health under Brittle Staff.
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
## Every `place_act_done` as [seat, why], and every `pacts_changed`'s ids.
var done: Array[Array] = []
var told: Array[Array] = []
## The wizard scene's own most health.
var base_health: float = 0.0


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
	told.clear()
	events.place_act_done.connect(_on_done)
	events.pacts_changed.connect(_on_pacts)
	var scene: Node = own(WIZARD.instantiate()) as Node
	for child in scene.get_children():
		if child is Health:
			base_health = (child as Health).max_health


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	events.pacts_changed.disconnect(_on_pacts)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


func _on_pacts(pacts: Array[StringName]) -> void:
	told.append(pacts.duplicate())


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


## A save's meta: `dust` Runedust, Thin Veil not bought, both deeds done.
func _meta(dust: int) -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(dust)
	meta.add(RunMeta.DEEDS, &"run_won")
	meta.add(RunMeta.DEEDS, &"old_broom_flawless")
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


## Seat `seat` acts on the pact `id` at the pact stone (the one place command, at a tick's start).
func _act(seat: int, id: StringName) -> void:
	events.call("apply_command", &"place_act_requested", [seat, PactBase.PLACE, id, 0])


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


func _hub_meta() -> RunMeta:
	return root.get_node("Progression").call("hub_meta") as RunMeta


func test_pacts_chosen_at_the_stone_go_into_the_run_from_the_circle() -> void:
	_land(_meta(40), 2)
	check_equal(told, [[]], "the landing tells no pact on")
	_act(0, &"thin_veil")
	_tick()
	check_equal([done.back(), _hub_meta().runedust, _hub_meta().rank_of(&"thin_veil")], [[0, ""], 15, 1], "Thin Veil bought for 25")
	check_equal(told.back(), [&"thin_veil"], "bought is on (MP13b): told")
	_act(1, &"brittle_staff")
	_tick()
	check_equal(told.back(), [&"brittle_staff", &"thin_veil"], "both on")
	for seat in 2:
		var wizard := flow.get_wizard(seat) as Actor
		check(is_equal_approx(wizard.health.max_health, base_health * 0.75), "seat %d's hub wizard stands as the run will start it (× 0.75) at once" % seat)
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started from the circle")
	var sim: Sim = tick.sim
	check_equal(sim.meta.ids(RunMeta.PACTS_ON), [&"brittle_staff", &"thin_veil"] as Array[StringName], "the run's meta has the pacts on")
	check_equal(DustSection.shares_of(sim.meta_ruling), 5500, "their dust bonuses added: +25% and +30%")
	check_equal(RulesSection.of(sim.meta_ruling).changes.size(), 2, "Thin Veil's depth scaling, start and end")
	check(StatsSection.changes_of(sim.meta_ruling).is_empty(), "Lean Purse is off: no coin change")
	for seat in 2:
		var body := flow.get_wizard(seat) as Actor
		check(body != null and is_equal_approx(body.health.max_health, base_health * 0.75), "seat %d's most health × 0.75 in the run" % seat)
		check(body != null and is_equal_approx(body.health.health, body.health.max_health), "seat %d starts whole" % seat)


func test_two_seats_toggling_one_pact_in_a_tick_leave_it_as_it_was() -> void:
	_land(_meta(0), 2)
	_act(0, &"lean_purse")
	_act(1, &"lean_purse")
	_tick()
	check_equal(done, [[0, ""], [1, ""]], "both applied, in seat order")
	check(not _hub_meta().has(RunMeta.PACTS_ON, &"lean_purse"), "on, then off again: the last change wins")
	check_equal(told, [[]], "nothing changed for the line")
	_act(1, &"lean_purse")
	_tick()
	check_equal(told.back(), [&"lean_purse"], "on")
	_act(0, &"thin_veil")
	_tick()
	check_equal(done.back(), [0, "Not enough Runedust"], "a pact for sale is not toggled before it is bought")


func test_a_pact_turned_off_in_the_hub_gives_its_wizards_back_their_health() -> void:
	_land(_meta(0))
	_act(0, &"brittle_staff")
	_tick()
	var wizard := flow.get_wizard(0) as Actor
	check(is_equal_approx(wizard.health.max_health, base_health * 0.75), "on: × 0.75")
	_act(0, &"brittle_staff")
	_tick()
	check(is_equal_approx(wizard.health.max_health, base_health), "off: whole again")
	_act(0, &"brittle_staff")
	_tick()
	input.add_virtual_device(1)
	await commands_applied()
	_tick(2)
	var late := flow.get_wizard(1) as Actor
	check(late != null and is_equal_approx(late.health.max_health, base_health * 0.75), "a seat joining after stands as the others (× 0.75)")


func test_a_landing_has_the_pacts_on_it_had_and_shows_them() -> void:
	var meta: RunMeta = _meta(40)
	meta.add(RunMeta.PACTS_ON, &"brittle_staff")
	meta.add(RunMeta.PACTS_ON, &"lean_purse")
	_land(meta)
	check_equal(told, [[&"brittle_staff", &"lean_purse"]], "the landing tells the pacts on, for the circle's line")
	var wizard := flow.get_wizard(0) as Actor
	check(is_equal_approx(wizard.health.max_health, base_health * 0.75), "the hub's wizard stands with Brittle Staff on")
	_run_from_stone()
	check_equal(tick.sim.meta.ids(RunMeta.PACTS_ON), [&"brittle_staff", &"lean_purse"] as Array[StringName], "the run takes them")
	check(is_equal_approx((flow.get_wizard(0) as Actor).health.max_health, base_health * 0.75), "the run's wizard × 0.75, once")


func test_a_run_with_no_pact_on_is_ruled_by_none() -> void:
	_land(_meta(40))
	_act(0, &"thin_veil")
	_act(0, &"thin_veil")
	_tick()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	check(tick.sim.meta.ids(RunMeta.PACTS_ON).is_empty(), "bought, then turned off: none")
	check_equal(DustSection.shares_of(tick.sim.meta_ruling), 0, "no dust bonus")
	var wizard := flow.get_wizard(0) as Actor
	check(is_equal_approx(wizard.health.max_health, base_health), "the wizard as it is")


func test_the_pacts_on_are_told_again_after_a_restore() -> void:
	_land(_meta(0))
	_act(0, &"lean_purse")
	_tick()
	check_equal(told.back(), [&"lean_purse"], "on")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	_act(0, &"lean_purse")
	_tick()
	check_equal(told.back(), [], "off")
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored")
	_tick()
	check_equal(told.back(), [&"lean_purse"], "told on again after the restore")
	check(_hub_meta().has(RunMeta.PACTS_ON, &"lean_purse"), "the hub's meta has it on again")
