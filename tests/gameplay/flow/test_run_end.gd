extends "res://tests/support/suite.gd"
## The run's end (run loop RL9, docs/milestones/run-loop.md, "The run's end"; gameplay/flow/flow.gd,
## gameplay/run/run.gd, hud/panels/end/): Flow tells the outcome (`run_outcome_reached`) as the
## departure for the hub comes due, under the cover and before the hub's restart; Run then
## tells `run_ended` and `run_summary_told`, a victory's and a defeat's; the AI's entities clear on
## `run_ended` then, never while the run is still on screen; back in the hub each player's end panel
## opens, stops nothing, and goes when anyone steps on the teleporter; a new run starts in about 3 s
## with a panel up (a little over with the departure's rise: the owner, 2026-12-03).
## Uses the real autoloads; time moves through Flow.step(), commands as a tick's start applies them.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const HudScript := preload("res://hud/panels/panels.gd")

const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var registry: Node
var entities: EntitiesScript
var hud: HudScript
## What was told, in order: [&"ended", victory, covered, mode, entities], [&"summary", rows],
## [&"hub", in_hub].
var told: Array = []
## Whether the departure's cover is wanted now (`run_departure_changed`).
var covered: bool = false


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	entities = root.get_node("Entities") as EntitiesScript
	hud = root.get_node("Hud") as HudScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	told.clear()
	covered = false
	events.connect("run_ended", _on_ended)
	events.connect("run_summary_told", _on_summary)
	events.connect("hub_changed", _on_hub)
	events.connect("run_departure_changed", _on_departure)
	events.connect("run_outcome_decided", _on_decided)


func after_each() -> void:
	events.disconnect("run_ended", _on_ended)
	events.disconnect("run_summary_told", _on_summary)
	events.disconnect("hub_changed", _on_hub)
	events.disconnect("run_departure_changed", _on_departure)
	events.disconnect("run_outcome_decided", _on_decided)
	if frames.call(&"is_playing"):
		frames.call(&"stop_playing")
	frames.call(&"stop_recording")
	flow.stop_run()
	flow.world_parent = null
	hud.close_ends()
	for at in 8:
		hud.step_ends()
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_ended(victory: bool) -> void:
	told.append([&"ended", victory, covered, flow.mode, entities.count()])


func _on_summary(rows: Array[Dictionary]) -> void:
	told.append([&"summary", rows.duplicate(true)])


func _on_hub(in_hub: bool) -> void:
	told.append([&"hub", in_hub])


func _on_decided(victory: bool) -> void:
	told.append([&"decided", victory, flow.departure.is_under_way()])


func _on_departure(departing: bool) -> void:
	covered = departing


func _tick() -> void:
	flow.step(DT)
	frames.call(&"begin_step", DT)


func _start(seats: Array) -> void:
	for seat: int in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", seats[0])


func _stone_centre() -> Vector2:
	return HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()


## Every wizard onto the stone, and seat 0's A there: the run starts after the departure.
func _run_from_stone() -> void:
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, _stone_centre() + Vector2(-24.0 + 16.0 * seat, 8.0))
	flow.step(DT)
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		flow.step(DT)


func _everyone_down(seats: int) -> void:
	for seat in seats:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.take(wizard.health.max_health)


## The index of the first thing told of `kind` (-1: none).
func _told_at(kind: StringName) -> int:
	for at in told.size():
		if told[at][0] == kind:
			return at
	return -1


## Tick until `run_ended` is told (at most `seconds`); true if it was.
func _until_ended(seconds: float) -> bool:
	var left: float = seconds
	while left > 0.0 and _told_at(&"ended") < 0:
		_tick()
		left -= DT
	return _told_at(&"ended") >= 0


func test_a_defeat_is_told_under_the_loading_screen_and_the_entities_clear_then() -> void:
	_start([0, 1])
	_tick()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var wizard := flow.get_wizard(0) as Actor
	events.emit_signal("entity_spawn_requested", wizard.id, Totem.KIND, wizard.local_place() + Vector2(24.0, 0.0), 60.0, 1)
	check(entities.count() > 0, "a totem stands by seat 0's wizard")
	told.clear()
	_everyone_down(2)
	# Until the run's end is told the totem stays, the run on screen.
	var left: float = 4.0
	var seen_while_shown: bool = true
	while left > 0.0 and _told_at(&"ended") < 0:
		if not covered and entities.count() == 0:
			seen_while_shown = false
		_tick()
		left -= DT
	check(seen_while_shown, "the totem never went while the run was on screen")
	var at: int = _told_at(&"ended")
	check(at >= 0, "the run's end was told")
	if at < 0:
		return
	check_equal(told[at][1], false, "a defeat")
	_check_decided(at, false)
	check(bool(told[at][2]), "told under the cover")
	check_equal(told[at][3], FlowScript.MODE_RUN, "before the hub's restart")
	check_equal(int(told[at][4]), 0, "the AI's entities cleared on it")
	var summary: int = _told_at(&"summary")
	check_equal(summary, at + 1, "the summary right after the run's end")
	if summary >= 0:
		var rows: Array = told[summary][1]
		check_equal(rows.size(), 2, "a row for each seat")
		check_equal(int((rows[0]["stats"] as Dictionary)["downed"]), 1, "seat 0 went down once")
		check(not bool(rows[0]["victory"]), "lost")
	for i in 30:
		_tick()
	var hub: int = told.rfind([&"hub", true])
	check(hub > summary, "the hub stood after the summary (%d, %d)" % [hub, summary])


func test_a_victory_tells_a_summary() -> void:
	_start([0])
	_tick()
	_run_from_stone()
	told.clear()
	# Every standing wizard in the portal home.
	flow.call(&"_take_portal_home")
	check(_until_ended(1.0), "the run's end was told")
	var at: int = _told_at(&"ended")
	if at < 0:
		return
	check_equal(told[at][1], true, "a victory")
	_check_decided(at, true)
	var summary: int = _told_at(&"summary")
	check_equal(summary, at + 1, "the summary right after")
	if summary >= 0:
		check(bool((told[summary][1] as Array)[0]["victory"]), "won")


## MP5d: the outcome was decided once, as the departure began, before the run's end (at `ended`).
func _check_decided(ended: int, victory: bool) -> void:
	var at: int = _told_at(&"decided")
	check(at >= 0 and at < ended, "the outcome decided before the run's end was told (%d, %d)" % [at, ended])
	if at >= 0:
		check_equal(told[at], [&"decided", victory, true], "decided as the departure began")
	var count: int = 0
	for row: Array in told:
		if row[0] == &"decided":
			count += 1
	check_equal(count, 1, "decided once")


## About 3 seconds from the death to the new run, a little over with the departure's rise (the owner,
## 2026-12-03), with each player's end panel up back in the hub: a panel stops nothing.
func test_a_new_run_starts_in_about_3_s_with_a_summary_panel_up() -> void:
	var limit: float = 3.0 + float(Departure.RISE_TICKS) * DT
	_start([0, 1])
	_tick()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	_everyone_down(2)
	var seconds: float = 0.0
	var world: Node = flow.world
	var back: bool = false
	var panels_up: bool = false
	var hub_walked: bool = false
	while seconds < limit and not (flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and flow.world != world and back):
		_tick()
		hud.step_ends()
		seconds += DT
		if flow.mode == FlowScript.MODE_HUB and flow.state == FlowScript.State.RUNNING and not back:
			back = true
			# The hub stands and the cover goes: each player's panel opens.
			check(not covered, "the cover is gone as the hub stands")
			hud.step_ends()
			panels_up = hud.get_end_panel(0).is_open() and hud.get_end_panel(1).is_open()
			check_equal(hud.get_end_panel(0).title_text(), "DEFEAT", "seat 0's panel says the run was lost")
			# It stops nothing: a wizard walks, the hub steps on.
			var wizard := flow.get_wizard(0) as Actor
			var from: Vector2 = wizard.local_place()
			Actor.set_local_place_of(wizard, from + Vector2(8.0, 0.0))
			_tick()
			seconds += DT
			hub_walked = flow.state == FlowScript.State.RUNNING and flow.mode == FlowScript.MODE_HUB and wizard.local_place() != from
			check(hud.get_end_panel(0).is_open(), "the panel stays up while the hub plays on")
			# The teleporter at once: everyone onto the stone, A.
			for seat in 2:
				Actor.set_local_place_of(flow.get_wizard(seat), _stone_centre() + Vector2(-8.0 + 16.0 * seat, 8.0))
			_tick()
			seconds += DT
			check(not hud.get_end_panel(0).is_open() and not hud.get_end_panel(1).is_open(), "stepping on the teleporter closes every panel")
			root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
			events.call("apply_command", &"run_requested", [0])
	check(back, "the party went back to the hub")
	check(panels_up, "each player's end panel was up in the hub")
	check(hub_walked, "the hub played on under the panels")
	check(flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and flow.world != world, "a new run started")
	check(seconds < limit, "about 3 seconds from the death to the new run, the rise over it (%.2f s, at most %.2f)" % [seconds, limit])
