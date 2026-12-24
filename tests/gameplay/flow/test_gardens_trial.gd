extends "res://tests/support/suite.gd"
## The gardens' trial run (CG1, docs/milestones/castle-gardens.md), started as the developer menu starts
## it (tests/gameplay/flow/test_trial_runs.gd has the trials' own rules): its beds stand open and are told to
## the spells, foes, hedges and staffs are there, a fight over the beds plays on the same
## from a snapshot, and the hub after it knows of no bed.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"gardens_trial"
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"water"]

var flow: FlowScript
var tick: TickScript
var input: Node
var spells: SpellRuntime


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	spells = root.get_node("Spells") as SpellRuntime
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)
	EventBus.of(root).hub_requested.emit(0)
	flow.step(DT)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	for i in 900:
		if flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING:
			return
		flow.step(DT)
		await physics_frame


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.leave(0)
	await commands_applied()
	tick.begin_run()


func test_the_room_has_all_there_is_to_try_and_its_beds_lend() -> void:
	check(flow.biome.map != null and flow.biome.map.room_templates[0] == TRIAL, "in the gardens' room")
	tick.run(DT)
	check(spells._beds.live, "the spells know of beds")
	for bed: Array in [[Vector2(368, 144), &"fire"], [Vector2(368, 416), &"lightning"], [Vector2(608, 240), &"frost"], [Vector2(300, 288), &""]]:
		check_equal(spells._beds.at(bed[0]), bed[1], "what the floor lends at %s" % bed[0])
	var soils: Array[Node] = root.find_children("Bed*", "Sprite2D", true, false)
	check_equal(soils.size(), 5, "five beds of soil")
	for bed in soils:
		check((bed as Sprite2D).z_index + (bed.get_parent() as Node2D).z_index <= RoomBase.FLOOR_Z, "the soil lies under its flowers, which are drawn with the floor's marks")
	var kinds: Array[StringName] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).data != null:
			kinds.append((body as Actor).data.id)
		elif body is Actor and (body as Actor).prop != null:
			kinds.append((body as Actor).prop.id)
	for id: StringName in [&"training_dummy", &"shooting_dummy", &"splinter", &"storm_fork", &"hedge"] as Array[StringName]:
		check(kinds.has(id), "%s stands there" % id)
	var thrown: Array[StringName] = []
	for item: Resource in (root.get_node("Registry").call("get_resource", &"rooms", TRIAL) as RoomBase).places().placed_of(StaffItem):
		thrown.append_array((item as StaffItem).cards)
		check_equal((item as StaffItem).problems(), PackedStringArray(), "%s is sound" % (item as StaffItem).display_name)
	for element in ELEMENTS:
		check(thrown.has(element), "a staff of %s lies there" % element)
	flow._return_to_hub(0)
	for i in 5:
		await physics_frame
	check(not spells._beds.live, "no bed is left in the hub")


## Shots and a beam over the beds, a bed set alight, and a snapshot in the middle of it.
func test_a_snapshot_in_a_fight_over_the_beds_plays_on_the_same() -> void:
	var wizard := flow.get_wizard(0) as Actor
	var staff := preload("res://content/wizard/staffs/curl/curl.tres")
	spells.install_staff(wizard.id, 1, spells.compile_staff([&"plus_two", &"bolt"] as Array[StringName], staff))
	spells.install_staff(wizard.id, 2, spells.compile_staff([&"beam"] as Array[StringName], staff))
	tick.run(DT)
	spells.cast_staff(wizard.id, 1, Vector2(280, 144), Vector2.RIGHT, 100.0)
	spells.cast_staff(wizard.id, 2, Vector2(280, 416), Vector2.RIGHT, 100.0)
	EventBus.of(root).floor_touched.emit(wizard.id, &"fire", Vector2(608, 240), 40.0, 0)
	for i in 18:
		tick.run(DT)
	var lent: int = 0
	for own_hit: HitProfile in spells._rec_own_hit:
		if own_hit != null and own_hit.element_ids.has(&"fire"):
			lent += 1
	check(lent > 0, "shots carry the bed's fire")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "it is taken whole")
	var first: Array[int] = _hashes(120)
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "and written back whole")
	check_equal(_hashes(120), first, "the same game, tick for tick")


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
