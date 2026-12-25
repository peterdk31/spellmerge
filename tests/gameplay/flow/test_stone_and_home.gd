extends "res://tests/support/suite.gd"
## The way a player takes (chamber runs CH4, docs/milestones/chamber-runs.md): in the hub a wizard walks
## to the run switch and hits it, the party walks onto the circle and starts the run the stone shows,
## goes through chamber doors, falls, and is back in the hub, where the stone still shows the run chosen;
## then the other kind, and the first again. For one seat and for two, each seat played by its frames
## (`Walker`), the start by the command the HUD's A sends (`run_requested`). The switch's own rules:
## test_run_switch.gd; the doors': test_chamber_doors.gd.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const CHAMBERS: StringName = &"chambers"
const WORLD: StringName = FlowScript.DEFAULT_RUN_ID
## How many doors a chamber run is played through here.
const DOORS: int = 3
## Its rolls make a room with a pillar between the entrance and the door.
const SEED: int = 5

var flow: FlowScript
var tick: TickScript
var events: EventBus
var input: Node
var frames: Node
## What the stone's sign was told last: [standing, run shown, the run a hit gives].
var _shown: Array = []
var _ended: Array[bool] = []


## Seat `seat`'s wizard walked where the test wants it: the stone, the circle or a door.
class Walker:
	extends FrameSource
	const FlowType := preload("res://gameplay/flow/flow.gd")
	const RouteScript := preload("res://bench/bots/bot_route.gd")
	var flow: FlowType
	var seat: int = 0
	## The run to choose on the stone (seat 0's errand).
	var wanted: StringName = &""
	var ticks: int = 0
	var route := RouteScript.new()

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		ticks += 1
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard == null:
			return
		var from: Vector2 = Actor.local_place_of(wizard)
		if flow.mode == FlowType.MODE_HUB:
			var strikes: bool = seat == 0 and flow.run_id_to_play != wanted
			var role: StringName = RunSwitch.ROLE if strikes else HubRules.ROLE_RUN_START
			var stones: Array[Node2D] = flow.contents.with_role(role)
			if stones.is_empty():
				return
			var to: Vector2 = Actor.local_place_of(stones[0]) - from
			if strikes and to.length() <= 30.0:
				frame.set_aim(to.normalized())
				if ticks % 20 == 0:
					frame.press(0)
			else:
				_walk(frame, to + (Vector2.ZERO if strikes else Vector2(24.0 * seat, 0.0)))
		elif flow.chamber_doors.is_on():
			var doors: PackedInt32Array = flow.chamber_doors.doors_here()
			if not doors.is_empty():
				# Round the pillars and the walls, as a player walks.
				var room: int = flow.chamber_doors.room
				var body := wizard as Actor
				var door: Vector2 = flow.chamber_doors.zone_of(doors[0]).get_center()
				if from.distance_to(door) > 8.0:
					frame.set_move(route.aim(body.projectiles, body.place(), flow.biome.room_rect(room), RoomGrid.NO_PLACE, door, 8.0, body.wall_radius(), room))

	func _walk(frame: InputFrame, to: Vector2) -> void:
		if to.length() > 8.0:
			frame.set_move(to.normalized())


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_shown.clear()
	_ended.clear()
	events.run_switch_changed.connect(_on_switch)
	events.run_ended.connect(_on_ended)


func after_each() -> void:
	events.run_switch_changed.disconnect(_on_switch)
	events.run_ended.disconnect(_on_ended)
	for seat in 4:
		frames.call(&"set_source", seat, null)
		input.call(&"leave", seat)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	tick.begin_run()
	await commands_applied()


func _on_switch(standing: bool, _at: Vector2, run: StringName, next: StringName) -> void:
	_shown = [standing, run, next]


func _on_ended(victory: bool) -> void:
	_ended.append(victory)


func _until(reached: Callable, what: String, most: int = 40 * SECOND) -> bool:
	for _i in most:
		if reached.call():
			return true
		tick.run(DT)
	check(false, "%s within %d s" % [what, most / SECOND])
	return false


func test_one_seat_from_the_stone_and_home_and_again() -> void:
	_play(1)


func test_two_seats_from_the_stone_and_home_and_again() -> void:
	_play(2)


func _play(seats: int) -> void:
	var walkers: Array[Walker] = []
	for seat in seats:
		input.call(&"add_virtual_device", seat)
		var walker := Walker.new()
		walker.flow = flow
		walker.seat = seat
		walkers.append(walker)
		frames.call(&"set_source", seat, walker)
	events.hub_requested.emit(0)
	for run: StringName in [CHAMBERS, WORLD, CHAMBERS] as Array[StringName]:
		var other: StringName = WORLD if run == CHAMBERS else CHAMBERS
		walkers[0].wanted = run
		# The run's seed is the engine's next roll (`SimSeed.fresh`): the same runs every time.
		seed(SEED)
		if not _until(func() -> bool: return flow.mode == FlowScript.MODE_HUB and flow.run_id_to_play == run, "%s chosen on the stone" % run):
			return
		if not _until(func() -> bool: return flow.is_stone_lit(), "the party on the circle"):
			return
		check_equal(_shown, [true, run, other], "the stone shows %s and what a hit gives" % run)
		events.apply_command(&"run_requested", [0])
		if not _until(func() -> bool: return flow.mode == FlowScript.MODE_RUN and flow.biome.map != null, "the run began"):
			return
		check_equal(flow.biome.map is ChamberMap, run == CHAMBERS, "%s is the run played" % run)
		check_equal(_shown[0], false, "no sign of the stone in a run")
		for seat in seats:
			check(flow.get_wizard(seat) != null, "seat %d plays" % seat)
		if run == CHAMBERS and not _through_doors():
			return
		_fall(seats)
		if not _until(func() -> bool: return flow.mode == FlowScript.MODE_HUB and flow.get_wizard(seats - 1) != null, "home again"):
			return
		check_equal(_ended, [false] as Array[bool], "the run ended, once")
		_ended.clear()
		tick.run(DT)
		check_equal(flow.run_id_to_play, run, "the choice stays")
		check_equal(_shown, [true, run, other], "and the stone still shows it")


## Through DOORS doors, each room's foes felled by hand.
func _through_doors() -> bool:
	for n in DOORS:
		var here: int = flow.chamber_doors.room
		for _i in 40 * SECOND:
			if flow.chamber_doors.room != here:
				break
			for seat in 2:
				var wizard := flow.get_wizard(seat) as Actor
				if wizard != null:
					wizard.health.hold(true)
			if _i % SECOND == 0:
				flow.stand_all_now()
				for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
					if is_instance_valid(enemy) and not (enemy as Actor).is_dying():
						(enemy as Actor).die(-1)
			tick.run(DT)
		check(flow.chamber_doors.room != here, "through door %d" % (n + 1))
		if flow.chamber_doors.room == here:
			return false
	return true


func _fall(seats: int) -> void:
	# Past its rising: a wizard that materializes cannot be hurt.
	for _i in 2 * SECOND:
		tick.run(DT)
	for seat in seats:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.hold(false)
		wizard.health.take(wizard.health.health + 1000.0)
