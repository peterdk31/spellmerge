extends "res://tests/support/suite.gd"
## A floor that gives way in a fight (`FloorBreak`, gameplay/flow/floor_breaks.gd; docs/milestones/wizard-boss.md, "The
## fall"), in the wizard's own room: each piece a hole at its time and not before, whoever stands there falls, pays it and
## is put on floor that is still there, and all of it back and forth through a snapshot.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const Snapshot := preload("res://core/sim/snapshot.gd")
const HOW: FloorBreak = preload("res://content/rooms/castle/wizards_room/wizards_room_break.tres")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: TickScript
var events: EventBus


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	await commands_applied()
	tick.begin_run()


## His room up, its floor breaking from now on, a player in it.
func _start() -> Actor:
	flow.run_id_to_play = &"wizard_trial"
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	events.play_requested.emit(0)
	for i in 600:
		await _ticks(1)
		if flow.fallen_boss.stands:
			break
	# Nobody but the floor does anything here.
	(flow.fallen_boss.boss as Actor).controller = null
	(flow.get_wizard(0) as Actor).health.protect(999.0)
	check(flow.floor_breaks.begin(0, HOW, flow.biome), "it begins")
	check(not flow.floor_breaks.begin(0, HOW, flow.biome), "a room breaks once")
	return flow.get_wizard(0) as Actor


func _ticks(count: int) -> void:
	for i in count:
		tick.run(DT)


func _until(seconds: float) -> void:
	# Never for good, whatever goes wrong.
	for i in ceili(seconds / DT) + 60:
		if flow.floor_breaks.clocks.is_empty() or flow.floor_breaks.clocks[0] >= seconds:
			return
		tick.run(DT)


func _hole(piece: int) -> bool:
	return flow.projectiles.grid().is_hole(HOW.holes[HOW.pieces.find(piece)].get_center() + flow.biome.room_rect(0).position)


func test_it_is_whole_and_of_its_room() -> void:
	check_equal(HOW.problems(), PackedStringArray(), "nothing wrong with it")
	var shape: Dictionary = (preload("res://content/rooms/castle/wizards_room/wizards_room.shape.json") as JSON).data
	check_equal(HOW.size, Vector2(shape["size"][0], shape["size"][1]), "as big as the room")
	check(HOW.falls_at.size() <= FloorBreakLook.MOST, "no more pieces than are drawn")
	var wrong := FloorBreak.new()
	wrong.size = Vector2(64.0, 64.0)
	wrong.falls_at = PackedFloat32Array([1.0])
	wrong.holes = [Rect2(4.0, 0.0, 8.0, 8.0)]
	wrong.pieces = PackedInt32Array([0])
	check_equal(wrong.problems().size(), 2, "no time to crack, and half a cell")


func test_each_piece_falls_at_its_time_and_a_snapshot_goes_on_with_it() -> void:
	await _start()
	_until(HOW.falls_at[0] - 0.1)
	check(not _hole(0), "it only cracks")
	var before := Snapshot.take(tick.state_areas(), root)
	_until(HOW.falls_at[2] + 0.1)
	check(_hole(0) and _hole(2) and not _hole(3), "the first three are holes")
	var between := Snapshot.take(tick.state_areas(), root)
	_until(HOW.ends_at() + 0.1)
	for piece in HOW.count():
		check(_hole(piece), "piece %d is a hole" % piece)
	check(between.restore(tick.state_areas(), root).is_empty(), "restored in the middle")
	check(_hole(0) and not _hole(3), "as far as it was")
	check(before.restore(tick.state_areas(), root).is_empty(), "restored before the first fell")
	check(not _hole(0), "whole again")
	_until(HOW.falls_at[0] + 0.05)
	check(_hole(0), "and falls again")


func test_whoever_stands_there_falls_and_comes_back_on_floor_that_is_left() -> void:
	var player: Actor = await _start()
	player.set_local_place(HOW.middle_of(3))
	_until(HOW.falls_at[3] - 0.05)
	check(not player.is_falling(), "it stands till then")
	_ticks(8)
	check(player.is_falling(), "it falls")
	var full: float = player.health.health
	_ticks(60)
	check(not player.is_falling(), "it is back")
	check(not flow.projectiles.grid().is_hole(player.place()), "on floor")
	# As the game stops for the ending: its last ground is the piece that fell.
	player.ground = HOW.middle_of(3) + flow.biome.room_rect(0).position
	player.set_local_place(HOW.middle_of(3))
	player.stand_off_holes()
	check(not flow.projectiles.grid().is_hole(player.place()), "stood beside it, not back in it")
	check(player.health.health < full and player.health.health > 0.0, "and pays for it")


func test_the_view_is_told_and_waits_for_the_game() -> void:
	var look := own(FloorBreakLook.new()) as FloorBreakLook
	root.add_child(look)
	look.bind(events)
	var played: Array[StringName] = []
	look.play_cue = func(cue: StringName, _by: int, _at: Vector2, _way: Vector2, _size: float) -> void: played.append(cue)
	await _start()
	await tree.process_frame
	check_equal(look.count(), 1, "told as it begins")
	for i in 600:
		look.step(DT, 0.0)
	check(look.clock_of(0) < HOW.falls_at[0] - HOW.cracks, "it does not crack before the game has it")
	_until(HOW.falls_at[0] + 0.05)
	await tree.process_frame
	look.step(DT, 0.0)
	check(played.has(HOW.cracks_cue) and played.has(HOW.falls_cue), "its moments: %s" % [played])
	flow.floor_breaks.clear()
	await tree.process_frame
	check_equal(look.count(), 0, "forgotten with its world")
