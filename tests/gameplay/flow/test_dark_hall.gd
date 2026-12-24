extends "res://tests/support/suite.gd"
## The castle's dark hall to try (CS1, docs/milestones/wizards-castle.md; content/rooms/castle/castle_trial),
## on the real autoloads: the developer menu's trial run stands with its candles, all of them out until
## somebody walks up to one; its candles are state (a snapshot plays on the same); and what Feel draws over the dark
## (gameplay/feel/dark_halls.gd): every foe's eyes, and every foe's lane though "Enemy telegraphs" is off.
## How dark it is is checked by eye (tests/screenshots/shot_castle.gd): no test says how bright a room is.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"castle_trial"

var flow: FlowScript
var tick: TickScript
var input: Node
var feel: Node
var events: EventBus
var _light_was: bool = false


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	feel = root.get_node("Feel")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_light_was = feel.get("_spectacle").light != null
	feel.call(&"set_spell_light", true)
	input.add_virtual_device(0)
	events.hub_requested.emit(0)
	flow.step(DT)


func after_each() -> void:
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.leave(0)
	await commands_applied()
	tick.begin_run()


func _enter() -> void:
	events.apply_command(&"dev_run_requested", [0, TRIAL])
	for i in 900:
		if flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING:
			break
		flow.step(DT)
		await physics_frame
	check(flow.biome.map != null and flow.biome.map.room_templates[0] == TRIAL, "in the hall")
	(flow.get_wizard(0) as Actor).health.invincible = true


func _halls() -> DarkHallsScript:
	return feel.get("_dark_halls") as DarkHallsScript


func _candles() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"hall_candle":
			found.append(body as Actor)
	return found


func _lit() -> int:
	return _candles().filter(func(candle: Actor) -> bool: return candle.state_triggers.state_id() == &"lit").size()


func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).data != null and (body as Actor).data.id != &"training_dummy":
			found.append(body as Actor)
	return found


func test_it_starts_with_no_candle_lit_and_the_first_beside_the_party() -> void:
	await _enter()
	for i in 30:
		tick.run(DT)
	check_equal(_candles().size(), 12, "its candles")
	check_equal(_lit(), 0, "all of them out")
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(Actor.place_of(wizard) + Vector2(24.0, 0.0))
	for i in 10:
		tick.run(DT)
	check_equal(_lit(), 1, "a step from the door lights the first")
	var room := root.get_node("Registry").call("get_resource", &"rooms", TRIAL) as RoomBase
	var thrown: Array[StringName] = []
	for item: Resource in room.places().placed_of(StaffItem):
		check_equal((item as StaffItem).problems(), PackedStringArray(), "%s is sound" % (item as StaffItem).display_name)
		thrown.append_array((item as StaffItem).cards)
	for element: StringName in [&"fire", &"frost", &"water", &"void"] as Array[StringName]:
		check(thrown.has(element), "a staff of %s lies there" % element)
	check(room.places().holes.is_empty(), "no pit in the dark")


func test_every_foes_eyes_show_over_the_dark() -> void:
	check(not _halls().any and _halls().lifted == 0, "the hub is no such hall: nothing is done there")
	await _enter()
	for i in 5:
		await process_frame
	check(_halls().any and _halls().holds(Actor.place_of(flow.get_wizard(0) as Actor)), "the hall is")
	check(_foes().size() > 5, "foes stand in it")
	for foe in _foes():
		check(foe.face() != null and foe.face().eyes_lifted(), "%s has eyes, over the dark" % foe.data.id)
	check((flow.get_wizard(0) as Actor).face().eyes_lifted(), "a wizard's too")
	feel.call(&"set_spell_light", false)
	await process_frame
	await process_frame
	check(_halls().lifted == 0 and not _foes()[0].face().eyes_lifted(), "no light drawn, no dark: they lie on the body again")


func test_a_small_foes_lane_shows_there_with_the_setting_off() -> void:
	await _enter()
	var lanes := feel.get("_lanes") as LanesScript
	check(not lanes.show_enemies, "the setting is off, as it is by default")
	(flow.get_wizard(0) as Actor).set_place(Vector2(690.0, 340.0))
	for i in 600:
		if lanes.count > 0:
			break
		await physics_frame
	check(lanes.count > 0, "a foe's wind-up shows its lane")
	for i in lanes.count:
		check(lanes._over_dark[i] == 1 and lanes._sprites[i].z_as_relative, "over the dark, not on the floor under it")
	feel.call(&"set_enemy_telegraphs", false)
	check(lanes.count > 0 and lanes._end[0] <= 0.0, "turning the setting off ends none of them")


func test_a_snapshot_with_candles_lit_and_smoking_plays_on_the_same() -> void:
	await _enter()
	(flow.get_wizard(0) as Actor).set_place(Vector2(520.0, 390.0))
	_candles()[3].state_triggers.enter(&"lit")
	_candles()[5].state_triggers.enter(&"snuffed")
	for i in 60:
		tick.run(DT)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "it is taken whole")
	var first: Array[int] = _hashes(180)
	check_equal(_candles()[5].state_triggers.state_id(), &"unlit", "the smoking one went out meanwhile")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "and written back whole")
	check_equal(_candles()[5].state_triggers.state_id(), &"snuffed", "it smokes again")
	check_equal(_hashes(180), first, "the same game, tick for tick")


## The whole state's hash after each tenth of `ticks` ticks.
func _hashes(ticks: int) -> Array[int]:
	var found: Array[int] = []
	for i in ticks:
		tick.run(DT)
		if i % 10 == 9:
			var walk := StateWalk.new()
			walk.with_paths = false
			found.append(SimHash.whole(SimHash.areas(tick.state_areas(), walk)))
	return found
