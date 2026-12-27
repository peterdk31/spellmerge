extends "res://tests/support/suite.gd"
## The run's own ending as the game's (the wizard's castle CS9, `EndingHold`), on the real autoloads: the trial's boss
## falls by itself and the ending opens in place of the portal home; the run is won from then on, whoever is down; the
## game stands but its picture runs on, a pause stops it all; he comes for the one that dealt most, the next as they
## leave; it ends in the hub by itself, or as any seat skips it; a snapshot restores it, and the damage dealt.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const DeskScript := preload("res://gameplay/feel/ending/desk_wizard.gd")
const PAUSED: StringName = &"menu_0"
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"ending_trial"

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var heard: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	heard.clear()
	events.ending_opened.connect(_on_opened)
	events.ending_closed.connect(_on_closed)
	events.run_outcome_decided.connect(_on_decided)
	events.run_ended.connect(_on_ended)


func after_each() -> void:
	events.ending_opened.disconnect(_on_opened)
	events.ending_closed.disconnect(_on_closed)
	events.run_outcome_decided.disconnect(_on_decided)
	events.run_ended.disconnect(_on_ended)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.call(&"leave", seat)
	await commands_applied()
	tick.begin_run()


func _on_opened(seat: int, _fell_at: Vector2, ticks: int, fresh: bool, _farewell: bool) -> void:
	heard.append([&"opened", seat, ticks, fresh])


func _on_closed() -> void:
	heard.append([&"closed"])


func _on_decided(victory: bool) -> void:
	heard.append([&"decided", victory])


func _on_ended(victory: bool) -> void:
	heard.append([&"ended", victory])


func _of(kind: StringName) -> Array[Array]:
	return heard.filter(func(row: Array) -> bool: return row[0] == kind)


func _play(players: int) -> void:
	flow.run_id_to_play = TRIAL
	for seat in players:
		input.call(&"add_virtual_device", seat)
	events.play_requested.emit(0)
	for at in 30:
		if flow.get_wizard(players - 1) != null:
			break
		tick.run(DT)


## The run's last boss is down.
func _open() -> void:
	flow.call(&"_end_world", 0)


func _run(ticks: int) -> void:
	for at in ticks:
		tick.run(DT)


func _to(beat: int) -> void:
	_run(roundi(EndingBeats.start_of(beat) * 60.0) - flow.ending.ticks + 2)


func _dealt(seat: int, amount: float) -> void:
	var run: Node = root.get_node("Run")
	(run.get(&"tally") as RunTally).add(seat, RunTally.Stat.DEALT, amount)


func test_the_trial_s_boss_falls_and_the_ending_opens() -> void:
	_play(1)
	for at in 3600:
		tick.run(DT)
		if at % 60 == 0:
			for node: Node in flow.world.find_children("*", "Actor", true, false):
				if (node as Actor).data != null and (node as Actor).data.boss:
					(flow.get_wizard(0) as Actor).health.invincible = true
					(flow.get_wizard(0) as Actor).set_place((node as Actor).place() + Vector2(-60.0, 40.0))
		if flow.ending.opened:
			break
	check(flow.ending.opened, "it fell, and the ending opened")
	check(flow.ending.fell_at != Vector2.ZERO, "and where it fell is known")
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "with no portal home")


func test_the_game_goes_on_a_moment_then_stands_with_its_picture() -> void:
	_play(1)
	_open()
	check_equal(_of(&"opened"), [[&"opened", 0, 0, true]] as Array[Array], "told, fresh")
	_run(30)
	check(not tick.sim.is_stopped(), "the game goes on as it falls")
	_to(EndingBeats.SHADOW)
	check(tick.sim.stopped_for(EndingHold.STOP), "and stands from the shadow on")
	check(not tick.sim.stops_picture() and not paused, "its picture runs on")
	check_equal(_of(&"decided"), [[&"decided", true]] as Array[Array], "won, decided")


func test_the_shadow_takes_him_off_his_stool_and_his_pen_is_not_heard() -> void:
	_play(1)
	var feel: FeelScript = root.get_node("Feel") as FeelScript
	var him: Sprite2D = DeskScript.find(flow.actors)
	check(him != null and him.modulate == Color.WHITE, "he sits at the real desk of the real room")
	check(not feel.ambience().hushed, "his pen is heard")
	_open()
	_to(EndingBeats.FEELS)
	for i in 600:
		await process_frame
		if him.modulate.a == 0.0:
			break
	check_equal(him.modulate.a, 0.0, "gone from it once the hand is there")
	check(feel.ambience().hushed, "and his pen with him")


func test_a_pause_stops_it() -> void:
	_play(1)
	_open()
	_to(EndingBeats.FEELS)
	tick.sim.stop(PAUSED)
	var at: int = flow.ending.ticks
	_run(20)
	check_equal(flow.ending.ticks, at, "it waits for the pause")
	check(tick.sim.stops_picture(), "and so does the picture")
	tick.sim.go(PAUSED)
	_run(5)
	check_equal(flow.ending.ticks, at + 5, "and goes on after it")


func test_nobody_loses_it() -> void:
	_play(2)
	for seat in 2:
		events.player_downed.emit(seat)
	check(flow.is_restarting(), "all down: the run would be lost")
	_open()
	check(not flow.is_restarting(), "but it is won")
	_run(150)
	check(not flow.is_restarting() and not flow.departure.is_under_way(), "and stays so")
	check_equal(flow.ending.seat, 0, "and he picks one up")


func test_he_comes_for_the_one_that_dealt_most() -> void:
	_play(4)
	for row: Array in [[0, 10.0], [1, 80.0], [2, 80.2], [3, 40.0]]:
		_dealt(row[0] as int, row[1] as float)
	_open()
	check_equal(flow.ending.best, PackedInt32Array([1, 2, 3, 0]), "in order, the lower seat first where they show the same")
	check_equal(flow.ending.seat, 1, "the first of them")
	_to(EndingBeats.FEELS)
	input.call(&"leave", 1)
	_run(3)
	check_equal(flow.ending.seat, 2, "it left: the next")
	var told: Array = _of(&"opened").back()
	check(told[1] == 2 and told[3] == false and int(told[2]) > 0, "told again, where it is, not fresh")
	for seat: int in [0, 2, 3]:
		input.call(&"leave", seat)
	_run(3)
	check(not flow.ending.opened, "nobody is left: over")


func test_it_ends_in_the_hub_won() -> void:
	_play(1)
	_open()
	_run(roundi(EndingBeats.whole() * 60.0) + 1)
	check(not flow.ending.opened and not tick.sim.is_stopped(), "over, and the game goes")
	check(flow.departure.is_under_way() and flow.departure.won, "home, won")
	_run(Departure.TICKS + 2)
	check_equal(_of(&"ended"), [[&"ended", true]] as Array[Array], "the run ended, won")
	check_equal(_of(&"decided").size(), 1, "decided once")


func test_any_seat_skips_it() -> void:
	_play(2)
	events.apply_command(&"ending_skip_requested", [1])
	check(not flow.departure.is_under_way(), "with none open it does nothing")
	_open()
	_to(EndingBeats.TAKES)
	events.apply_command(&"ending_skip_requested", [3])
	check(flow.ending.opened, "a seat with no wizard skips nothing")
	events.apply_command(&"ending_skip_requested", [1])
	check(not flow.ending.opened and flow.departure.won, "one that has: over, home, won")
	check(not tick.sim.is_stopped(), "the game goes")


func test_left_for_the_main_menu_it_is_won() -> void:
	_play(1)
	_open()
	_to(EndingBeats.FACE)
	events.main_menu_requested.emit(0)
	check_equal(_of(&"ended"), [[&"ended", true]] as Array[Array], "won")
	check(not tick.sim.is_stopped() and not flow.ending.opened, "nothing of it is left")


func test_a_snapshot_restores_it_and_the_damage() -> void:
	_play(2)
	_dealt(0, 10.0)
	_dealt(1, 50.0)
	var areas: Dictionary = tick.state_areas()
	var before := Snapshot.take(areas, root)
	check_equal(before.problems, PackedStringArray(), "taken in the fight")
	_dealt(0, 500.0)
	_open()
	check_equal(flow.ending.seat, 0, "the first dealt more since")
	_to(EndingBeats.PATS)
	var during := Snapshot.take(areas, root)
	var at: int = flow.ending.ticks
	check_equal(before.restore(areas, root), PackedStringArray(), "back in the fight")
	check(not flow.ending.opened and not tick.sim.is_stopped(), "no ending there")
	_open()
	check_equal(flow.ending.seat, 1, "and the damage as it was then: the second")
	heard.clear()
	check_equal(during.restore(areas, root), PackedStringArray(), "back in the ending")
	check_equal([flow.ending.ticks, flow.ending.seat], [at, 0], "as far in, for the same one")
	check(tick.sim.stopped_for(EndingHold.STOP), "the game standing")
	check(_of(&"opened").has([&"opened", 0, at, false]), "told, not fresh")
	_run(3)
	check_equal(flow.ending.ticks, at + 3, "and it goes on")


func test_a_run_already_lost_is_not_won() -> void:
	_play(1)
	flow.call(&"_depart_for_hub", false)
	_open()
	check(not flow.ending.opened, "on the way home, a boss that falls wins nothing")


func test_a_boss_that_fell_in_a_lost_run_leaves_nothing_behind() -> void:
	var hold := EndingHold.new()
	hold.fell_at = Vector2(10.0, 20.0)
	hold.close(null)
	check_equal(hold.fell_at, Vector2.ZERO, "the next run starts afresh")


## The hole he drops things down is a pit, and the game goes on for the first beat: whoever is falling into it, over it in
## the air or lying over it as the game stands would hang there to the end, so all of them are stood beside it.
func test_nobody_is_left_over_the_hole_as_the_game_stands() -> void:
	_play(4)
	var grid: RoomGrid = flow.projectiles.grid()
	var hole: Vector2 = _hole(grid)
	check(hole.is_finite(), "the room has its hole")
	var wizards: Array[Actor] = []
	for seat in 4:
		wizards.append(flow.get_wizard(seat) as Actor)
	_open()
	var stands: int = roundi(EndingBeats.start_of(EndingBeats.SHADOW) * 60.0)
	_until(stands - 12)
	wizards[2].health.take(wizards[2].health.health + 100.0)
	wizards[2].set_place(hole)
	# (A wizard downed holds the game a few ticks.)
	_until(stands - 6)
	check(not tick.sim.is_stopped(), "a moment before it stands")
	var beside: Vector2 = wizards[3].place()
	var health: float = wizards[0].health.health
	wizards[0].set_place(hole)
	wizards[0].call(&"_fall")
	wizards[1].set_place(hole)
	wizards[1].mover.hover_worn = true
	_run(2)
	check(wizards[0].is_falling() and wizards[1].hovers() and wizards[2].is_downed(), "one falls, one hovers over it, one lies over it")
	_to(EndingBeats.SHADOW)
	check(tick.sim.stopped_for(EndingHold.STOP), "the game stands")
	for seat in 3:
		check(not wizards[seat].is_falling() and not grid.is_hole(wizards[seat].place()), "P%d stands beside it" % (seat + 1))
	check_equal(wizards[0].health.health, health, "and pays nothing for it")
	check_equal(wizards[3].place(), beside, "who stood elsewhere is left")


## The ending come to its tick `at`.
func _until(at: int) -> void:
	while flow.ending.ticks < at:
		tick.run(DT)


func _hole(grid: RoomGrid) -> Vector2:
	var room: Rect2 = flow.biome.room_rect(0)
	for x in range(int(room.position.x) + 16, int(room.end.x), 16):
		for y in range(int(room.position.y) + 16, int(room.end.y), 16):
			var at := Vector2(x, y)
			if grid.is_hole(at) and room.grow(-64.0).has_point(at) and grid.is_hole(at + Vector2(24, 0)) and grid.is_hole(at - Vector2(24, 0)):
				return at
	return Vector2.INF
