extends "res://tests/support/suite.gd"
## A player who joins a run that is going picks the wizard of another seat (run saves RS4), and the player's device
## moves to that seat, whichever machine it is on (online runs, docs/milestones/online-runs.md, step 1): a host and
## two guest machines, each a bus, an input layer and a frames service, linked by loopbacks with the real sessions.
## The game's part, sending `seat_move_requested` in the same tick on every machine, is the test's. Also: a player
## who comes back is given the seat it had, and a machine that stands a while is not taken for gone.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const FramesScript := preload("res://core/sim/frames.gd")

const DT: float = 1.0 / 60.0
const HOST_PAD: int = 3
const PAD_A: int = 5
const PAD_B: int = 6
const PAD_C: int = 7
const FREE: int = InputManagerScript.NO_DEVICE


class Machine:
	extends RefCounted
	var bus: EventsScript = EventsScript.new()
	var input: InputManagerScript = InputManagerScript.new()
	var frames: FramesScript = FramesScript.new()
	var client: NetClient = null
	## Every seat_joined (seat + 1) and seat_left (-seat - 1).
	var seats: Array[int] = []

	func _init(under: Node) -> void:
		input.events = bus
		input.vibrator = func(_device: int, _weak: float, _strong: float, _seconds: float) -> void: pass
		frames.events = bus
		frames.input = input
		frames.auto_tick = false
		under.add_child(input)
		under.add_child(frames)
		bus.seat_joined.connect(func(seat: int) -> void: seats.append(seat + 1))
		bus.seat_left.connect(func(seat: int) -> void: seats.append(-seat - 1))

	func press(device: int, down: bool = true, button: JoyButton = JOY_BUTTON_A) -> void:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		input.handle_event(event)

	func devices() -> Array[int]:
		var out: Array[int] = []
		for seat in 4:
			var device: int = input.device_of(seat)
			out.append(-1 if InputManagerScript.is_virtual(device) else device)
		return out

	func free_all() -> void:
		frames.stop_playing()
		client = null
		input.events = null
		frames.events = null
		bus = null
		for node: Node in [frames, input]:
			node.free()


var _host: NetHost
var _here: Machine
var _guests: Array[Machine] = []
var _now: float = 0.0


func before_each() -> void:
	_now = 0.0
	_here = Machine.new(root)
	_host = NetHost.new(_here.frames, _here.input)
	_host.clock = _clock
	_guests.clear()


func after_each() -> void:
	_host.stop()
	for guest in _guests:
		guest.client.release_devices()
		guest.free_all()
	_here.free_all()


func _clock() -> float:
	return _now


## A guest machine whose players hold `pads`, asked for and seated in that order. `delay`: its input delay in ticks
## (below 0: from its ping).
func _guest(pads: Array[int], delay: int = 4) -> Machine:
	var machine := Machine.new(root)
	var ends: Array[NetLoopback] = NetLoopback.pair()
	machine.client = NetClient.new(machine.frames, ends[1], Callable(), 0, 2, delay, machine.input)
	machine.client.clock = _clock
	_host.add_guest(ends[0])
	for pad in pads:
		machine.press(pad)
	machine.client.seat_devices()
	_guests.append(machine)
	return machine


## The run: the host's pad on seat 0, the guests' players after it in order.
func _start() -> void:
	_here.press(HOST_PAD)
	for guest in _guests:
		_host.pump()
		guest.client.pump()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	_host.begin(_here.frames.record(&"play_requested", 0))
	_steps(20)


func _steps(count: int) -> void:
	for i in count:
		_now += DT * 1000.0
		for n in _here.frames.begin_step(DT):
			_here.frames.tick(DT)
			_host.after_tick()
		for guest in _guests:
			_step_guest(guest)


func _step_guest(guest: Machine) -> void:
	if not guest.client.started:
		guest.client.pump()
		return
	for n in guest.frames.begin_step(DT):
		guest.frames.tick(DT)
		guest.client.after_tick()


## The game on the host moves the player of seat `from`; every machine plays on until it is done.
func _move(from: int, to: int) -> void:
	for machine: Machine in [_here] + _guests:
		machine.seats.clear()
	_here.bus.seat_move_requested.emit(from, to)
	_steps(20)


## `machine`'s pad `pad` casts its first staff: the seats whose frames in the host's recording press.
func _pressed_by(machine: Machine, pad: int) -> Array[int]:
	var from: int = _host.replay.tick_count()
	machine.press(pad, true, JOY_BUTTON_RIGHT_SHOULDER)
	_steps(3)
	machine.press(pad, false, JOY_BUTTON_RIGHT_SHOULDER)
	_steps(20)
	return _pressed_since(from)


func _pressed_since(from: int) -> Array[int]:
	var frames: Array[InputFrame] = []
	for i in 4:
		frames.append(InputFrame.new())
	var out: Array[int] = []
	for tick in range(from, _host.replay.tick_count()):
		_host.replay.read_tick(tick, frames)
		for seat in 4:
			if frames[seat].pressed_bits != 0 and not out.has(seat):
				out.append(seat)
	return out


## Nobody was thrown out, every machine still plays the host's run.
func _check_whole() -> void:
	for guest in _host.guests:
		check_equal(guest.problem, "", "the host refused nothing")
	for guest in _guests:
		check_equal([guest.client.problem, guest.client.is_playing()], ["", true], "the guest refused nothing, and plays")


func test_a_guest_s_player_moves_to_a_free_seat() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	check_equal([one.devices(), _host.guests[0].seats], [[-1, PAD_A, FREE, FREE], 0b0010], "seated beside the host")
	_move(1, 3)
	check_equal(one.devices(), [-1, FREE, FREE, PAD_A], "its pad sits on the seat it picked")
	check_equal([one.client.seats, _host.guests[0].seats, _host.guests[0].holders[3]], [0b1000, 0b1000, 0], "which is its machine's, on both")
	check(_here.input.is_joined(3) and not _here.input.is_joined(1), "and on the host its seat moved")
	check_equal([_here.seats, one.seats], [[-2, 4], [-2, 4]], "the seat was left and the other joined, the same on both")
	check_equal(_pressed_by(one, PAD_A), [3], "its presses are that seat's")
	_check_whole()


func test_a_guest_s_player_and_the_host_s_change_places() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	_move(1, 0)
	check_equal([_here.devices(), one.devices()], [[-1, HOST_PAD, FREE, FREE], [PAD_A, -1, FREE, FREE]], "each device sits on the other's seat, on its own machine")
	check_equal([_here.seats, one.seats], [[], []], "and nobody left or joined")
	check_equal(_pressed_by(one, PAD_A), [0], "the guest's presses are its new seat's")
	check_equal(_pressed_by(_here, HOST_PAD), [1], "and so are the host's")
	_move(1, 0)
	check_equal([_here.devices(), one.devices()], [[HOST_PAD, -1, FREE, FREE], [-1, PAD_A, FREE, FREE]], "and back, the host's player asking")
	check_equal([_pressed_by(one, PAD_A), _pressed_by(_here, HOST_PAD)], [[1], [0]], "with their presses")
	_check_whole()


func test_players_of_two_guests_change_places() -> void:
	var one: Machine = _guest([PAD_A])
	var two: Machine = _guest([PAD_B])
	_start()
	check_equal([one.devices(), two.devices()], [[-1, PAD_A, -1, FREE], [-1, -1, PAD_B, FREE]], "one on each seat")
	_move(1, 2)
	check_equal([one.devices(), two.devices()], [[-1, -1, PAD_A, FREE], [-1, PAD_B, -1, FREE]], "changed on both")
	check_equal([_pressed_by(one, PAD_A), _pressed_by(two, PAD_B)], [[2], [1]], "with their presses")
	_check_whole()


func test_two_players_of_one_guest_change_places() -> void:
	var one: Machine = _guest([PAD_A, PAD_B])
	_start()
	check_equal(one.devices(), [-1, PAD_A, PAD_B, FREE], "both seated")
	_move(1, 2)
	check_equal([one.devices(), one.client.seats], [[-1, PAD_B, PAD_A, FREE], 0b0110], "changed")
	check_equal([_pressed_by(one, PAD_A), _pressed_by(one, PAD_B)], [[2], [1]], "with their presses")
	_check_whole()


## Frames on their way as two players of one machine change places are neither player's any more.
func test_presses_on_the_way_never_reach_the_other_player() -> void:
	var one: Machine = _guest([PAD_A, PAD_B])
	_start()
	one.press(PAD_A, true, JOY_BUTTON_RIGHT_SHOULDER)
	_here.bus.seat_move_requested.emit(1, 2)
	var from: int = _host.replay.tick_count()
	for i in 10:
		# The guest hears nothing new for a while, and goes on sending.
		_now += DT * 1000.0
		one.press(PAD_A, i % 2 == 0, JOY_BUTTON_RIGHT_SHOULDER)
		for n in _here.frames.begin_step(DT):
			_here.frames.tick(DT)
			_host.after_tick()
		one.client.send_frame(one.frames.play_tick(), _held(1))
	one.press(PAD_A, false, JOY_BUTTON_RIGHT_SHOULDER)
	_steps(20)
	check_equal(_pressed_since(from), [], "a press sent for the seat it had is not the other's")
	check_equal([_pressed_by(one, PAD_A), _pressed_by(one, PAD_B)], [[2], [1]], "and from then on each plays its own")
	_check_whole()


func _held(seat: int) -> InputFrame:
	var frame := InputFrame.new()
	frame.seat = seat
	frame.press(0)
	return frame


func test_a_player_who_leaves_as_it_is_moved_has_left() -> void:
	# The leave has reached the host's queue, or is still to be sent, as the host moves the player.
	for early: int in [0, 1, 2, 4]:
		var one: Machine = _guest([PAD_A, PAD_B])
		if _host.replay == null:
			_start()
		else:
			_host.admit(_host.guests.back())
			_steps(200)
		var at: int = one.input.player_of(PAD_A)
		one.input.leave(at)
		_steps(early)
		_here.bus.seat_move_requested.emit(at, 3)
		_steps(40)
		check_equal([one.input.player_of(PAD_A), _host.guests.back().seat_of(0)], [InputManagerScript.NO_PLAYER, -1], "left %d steps before: gone on both" % early)
		check(not _here.input.is_joined(3) and not _here.input.is_joined(at), "and no seat is held for it")
		check_equal(one.input.player_of(PAD_B), 2, "the other stays")
		one.press(PAD_A)
		_steps(20)
		check(one.input.player_of(PAD_A) != InputManagerScript.NO_PLAYER, "it may join again")
		_check_whole()
		_host.remove_guest(_host.guests.back())
		one.client.release_devices()
		one.free_all()
		_guests.clear()
		_steps(2)


func test_an_unplugged_pad_waits_on_the_seat_it_is_moved_to() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	one.input._on_joy_connection_changed(PAD_A, false)
	_move(1, 3)
	check_equal([one.input.device_of(3), one.input.is_waiting(3)], [PAD_A, true], "it still waits for its pad")
	one.input._on_joy_connection_changed(PAD_A, true)
	check(not one.input.is_waiting(3), "and plays once it is back")
	_check_whole()


## Its pad is unplugged and another takes over the waiting seat: the player is that pad's, wherever the host moves it.
func test_a_pad_that_took_over_a_waiting_seat_is_that_player_s() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	one.input._on_joy_connection_changed(PAD_A, false)
	one.press(PAD_B)
	_steps(5)
	check_equal(one.devices(), [-1, PAD_B, FREE, FREE], "the other pad plays on")
	_move(1, 3)
	check_equal([one.devices(), _host.guests[0].seats], [[-1, FREE, FREE, PAD_B], 0b1000], "and moves with its player")
	check_equal(_pressed_by(one, PAD_B), [3], "whose presses it makes")
	one.input.leave(3)
	_steps(20)
	one.press(PAD_B)
	_steps(20)
	check_equal(one.devices(), [-1, FREE, FREE, PAD_B], "it left, and comes back to the seat it had")
	_check_whole()


## A run begun anew that this host was never told of (joined by hand, the party home): it says nothing more, so the
## guest goes on alone.
func test_a_host_whose_run_is_over_does_not_hold_its_guests() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	_here.frames.stop_recording()
	for i in 700:
		_now += DT * 1000.0
		_host.stay_heard()
		_step_guest(one)
	check_equal(one.client.reason, OnlineWhy.SILENT, "let go after ten seconds")


func test_a_long_stand_piles_up_no_frames_whatever_the_delay() -> void:
	var one: Machine = _guest([PAD_A, PAD_B, PAD_C], 12)
	_start()
	_steps(60)
	for i in 1500:
		_now += DT * 1000.0
		_host.stay_heard()
		_step_guest(one)
	var from: int = _host.replay.tick_count()
	one.press(PAD_B, true, JOY_BUTTON_RIGHT_SHOULDER)
	_step_guest(one)
	one.press(PAD_B, false, JOY_BUTTON_RIGHT_SHOULDER)
	_step_guest(one)
	one.input.leave(3)
	_steps(200)
	_check_whole()
	check_equal(_pressed_since(from), [2], "a press made while it stood comes once it goes on")
	check_equal([_host.guests[0].seats, _pressed_by(one, PAD_A)], [0b0110, [1]], "a leave too, and they play on")


## Its machine is behind: the seat it is given is still somebody's there, and before that is over the host moves it.
func test_a_player_moved_before_its_machine_has_seated_it() -> void:
	var one: Machine = _guest([PAD_A])
	var two: Machine = _guest([PAD_B])
	_start()
	one.input.leave(1)
	# Guest two hears nothing from here until it steps again; its second player asks and is given seat 1.
	for i in 30:
		if i == 20:
			two.press(PAD_C)
		_now += DT * 1000.0
		for n in _here.frames.begin_step(DT):
			_here.frames.tick(DT)
			_host.after_tick()
		_step_guest(one)
	check_equal(_host.guests[1].seat_of(1), 1, "given the seat that is free on the host")
	# It reads the host's word, and plays none of its ticks yet.
	two.client.pump()
	check(two.input.player_of(PAD_C) == InputManagerScript.NO_PLAYER, "not seated: the other still sits there")
	_here.bus.seat_move_requested.emit(1, 0)
	_steps(40)
	check_equal([two.devices()[0], _here.devices()[1]], [PAD_C, HOST_PAD], "each on the other's seat")
	check_equal(_pressed_by(two, PAD_C), [0], "and it plays")
	_check_whole()


func test_two_who_come_back_in_the_other_order_get_their_own_seats() -> void:
	var one: Machine = _guest([PAD_A, PAD_B])
	_start()
	one.input.leave(1)
	one.input.leave(2)
	_steps(20)
	one.press(PAD_B)
	_steps(20)
	one.press(PAD_A)
	_steps(20)
	check_equal(one.devices(), [-1, PAD_A, PAD_B, FREE], "each its own")
	one.input.leave(1)
	_steps(20)
	one.press(PAD_C)
	_steps(20)
	one.input.leave(one.input.player_of(PAD_C))
	_steps(20)
	one.press(PAD_A)
	_steps(20)
	check_equal(one.devices()[1], PAD_A, "one who came in between takes nobody's number while there is another")
	_check_whole()


func test_a_moved_player_may_leave_and_gets_its_last_seat_back() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	_move(1, 3)
	one.input.leave(3)
	_steps(20)
	check_equal([one.devices(), _host.guests[0].seats], [[-1, FREE, FREE, FREE], 0], "it left, on both")
	one.press(PAD_A)
	_steps(20)
	check_equal(one.devices(), [-1, FREE, FREE, PAD_A], "back on the seat it had, not the lowest free")
	one.input.leave(3)
	_steps(20)
	_here.input.add_virtual_device(3)
	one.press(PAD_A)
	_steps(20)
	check_equal(one.devices(), [-1, PAD_A, FREE, -1], "never one somebody plays now")
	_check_whole()


func test_a_host_that_makes_no_tick_for_long_is_not_taken_for_gone() -> void:
	var one: Machine = _guest([PAD_A], -1)
	_start()
	_steps(300)
	var delay: int = one.client.delay
	# The host lays a run's rooms for 40 seconds: it steps, and makes no tick.
	for i in 2400:
		_now += DT * 1000.0
		_host.stay_heard()
		_step_guest(one)
	check(one.client.link.is_open() and one.client.problem == "", "the guest waits (%s)" % one.client.problem)
	for i in 300:
		_steps(1)
		if one.client.delay > delay:
			break
	check_equal(one.client.delay, delay, "its pings that waited count for nothing: its input delay stays")
	check_equal(one.client.replay.tick_count(), _host.replay.tick_count(), "and plays on with it")
	_check_whole()


func test_a_guest_that_stands_for_long_is_not_taken_for_gone() -> void:
	var one: Machine = _guest([PAD_A], -1)
	_start()
	_steps(300)
	var delay: int = one.client.delay
	for i in 2400:
		_now += DT * 1000.0
		for n in _here.frames.begin_step(DT):
			_here.frames.tick(DT)
			_host.after_tick()
		one.client.stay_heard()
	check_equal([_host.guests.size(), _host.guests[0].problem], [1, ""], "the host keeps it")
	_steps(120)
	check_equal([one.client.problem, one.client.delay], ["", delay], "it plays on, its input delay as it was")
	_check_whole()


## Without the word the silence still closes the link: a machine that is really gone is let go.
func test_a_host_that_says_nothing_is_gone() -> void:
	var one: Machine = _guest([PAD_A])
	_start()
	for i in 660:
		_now += DT * 1000.0
		_step_guest(one)
	check_equal(one.client.reason, OnlineWhy.SILENT, "taken for gone after ten seconds")
