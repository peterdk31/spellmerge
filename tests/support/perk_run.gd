extends "res://tests/support/suite.gd"
## The game's own Flow for the perks' runs (`test_perks_run.gd`, a world run; `test_perks_in_chambers.gd`, a
## chamber run): the hub landed in with a meta (`_land`, `_meta`), perks bought and set at the satchel
## (`_act`), and the run begun from the circle as players begin it (`_run_from_stone`).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `place_act_done` as [seat, why], and every `perks_changed`'s ids.
var done: Array[Array] = []
var told: Array[Array] = []
## Every `perk_turned` as [id, on] (MP14b: for the save keeper).
var turned: Array[Array] = []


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
	turned.clear()
	events.place_act_done.connect(_on_done)
	events.perks_changed.connect(_on_perks)
	events.perk_turned.connect(_on_turned)


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	events.perks_changed.disconnect(_on_perks)
	events.perk_turned.disconnect(_on_turned)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


func _on_turned(id: StringName, on: bool) -> void:
	turned.append([id, on])


func _on_perks(perks: Array[StringName]) -> void:
	told.append(perks.duplicate())


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


## A save's meta: `dust` Runedust, the Pathfinders `owned` bought.
func _meta(dust: int, owned: Array[StringName] = []) -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(dust)
	for id: StringName in owned:
		meta.set_rank(id, 1)
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


## Seat `seat` acts on the perk `id` at the perk satchel (the one place command, at a tick's start).
func _act(seat: int, id: StringName) -> void:
	events.call("apply_command", &"place_act_requested", [seat, PerkBase.PLACE, id, 0])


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


func _keys_of(seat: int) -> int:
	var body := flow.get_wizard(seat) as Actor
	return body.inventory.count_of(ItemKinds.bag_of(ItemKinds.KEY), KeyBase.ID) if body != null else -1
