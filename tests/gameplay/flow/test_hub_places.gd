extends "res://tests/support/suite.gd"
## The hub's places to the view (meta progression MP6; gameplay/flow/hub_rules.gd): a prop that keeps a
## hub place (`PropBase.place`: the Runekeeper keeps `runekeeper`) tells each seat whose wizard stands
## within its place zone (`place_reach` from its feet) that it is there (`place_near_changed`, the
## top of its hurt box where the hint sits), as it comes and goes, told only as it changes; out of the
## hub, none.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var tick: TickScript
## Every place_near_changed heard, as [seat, place, at].
var told: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	told.clear()
	events.place_near_changed.connect(_on_place_near)


func after_each() -> void:
	events.place_near_changed.disconnect(_on_place_near)
	flow.stop_run()
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_place_near(seat: int, place: StringName, at: Vector2) -> void:
	told.append([seat, place, at])


func _keeper() -> Actor:
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null


func _of(seat: int) -> Array[Array]:
	var found: Array[Array] = []
	for row: Array in told:
		if row[0] == seat:
			found.append(row)
	return found


func test_the_runekeeper_keeps_its_place() -> void:
	check_equal(KEEPER.place, &"runekeeper", "the Runekeeper keeps the place of its boons")
	check(KEEPER.place_reach > 0.0 and KEEPER.place_reach <= KEEPER.lines.reach, "its zone within its talking reach (%s)" % KEEPER.place_reach)


func test_seats_at_the_place_are_told_as_they_come_and_go() -> void:
	for seat in 2:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	var keeper: Actor = _keeper()
	check(keeper != null, "the Runekeeper stands in the hub")
	if keeper == null:
		return
	var feet: Vector2 = Actor.place_of(keeper)
	for seat in 2:
		Actor.set_place_of(flow.get_wizard(seat) as Node2D, feet + Vector2(0.0, 200.0 + 20.0 * seat))
	tick.run(DT)
	check_equal(_of(0).back(), [0, &"", Vector2.ZERO], "away: at no place")
	Actor.set_place_of(flow.get_wizard(0) as Node2D, feet + Vector2(0.0, KEEPER.place_reach - 4.0))
	tick.run(DT)
	var at: Vector2 = feet + Vector2(0.0, KEEPER.body_rect().position.y)
	check_equal(_of(0).back(), [0, &"runekeeper", at], "within its zone: at the Runekeeper, the hint over its head")
	check_equal(_of(1).back()[1], &"", "the other seat is not")
	var count: int = told.size()
	tick.run(DT)
	tick.run(DT)
	check_equal(told.size(), count, "told only as it changes")
	Actor.set_place_of(flow.get_wizard(0) as Node2D, feet + Vector2(0.0, KEEPER.place_reach + 30.0))
	tick.run(DT)
	check_equal(_of(0).back(), [0, &"", Vector2.ZERO], "walked off: at none")
