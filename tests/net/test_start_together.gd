extends "res://tests/support/suite.gd"
## The start screen's four spots shared by friends' machines (docs/milestones/online-runs.md, step 7): each machine has
## its own start screen (hud/menus/party/), bus, input layer and NetPlay, on a stepped clock, linked by a room's code.
## Their players press to join, scroll and pick beside the host's, any of them starts, and each plays its wizard's seat.
# unit-test-heavy

const NetPlaySuite := preload("res://tests/net/test_net_play.gd")
const NetPlayScript := preload("res://net/net_play.gd")
const PartyScript := preload("res://hud/menus/party/party_screen.gd")
const SpotScript := preload("res://hud/menus/party/party_spot.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DT: float = 1.0 / 60.0
const NONE: int = InputManagerScript.NO_DEVICE
const NONE_SEATED: int = InputManagerScript.NO_PLAYER
const KEYBOARD: int = InputManagerScript.KEYBOARD


## A machine with a start screen: a host's is opened by its menu, a friend's by the host's word.
class Table:
	extends RefCounted
	var machine: NetPlaySuite.Machine
	var party: PartyScript
	var started: Array[int] = []
	var closed: int = 0

	func _init(root: Node, card: SpellComponent, table: Dictionary) -> void:
		machine = NetPlaySuite.Machine.new(root, card, table)
		machine.play.in_game = false
		for seat in Replay.SEATS:
			machine.fight.frames.set_source(seat, null)
			machine.fight.input.leave(seat)
		party = PartyScript.new()
		party.events = machine.fight.fight.bus
		party.input = machine.fight.input
		party.registry = root.get_node("Registry")
		root.add_child(party)
		party.set_process(false)
		party.started.connect(func(seat: int) -> void: started.append(seat))
		party.closed.connect(func() -> void: closed += 1)
		party.events.online_party_shown.connect(func(told: PartyTold) -> void:
			if told != null:
				party.show_told(told)
			else:
				party.hide_told()
			party.set_process(false))

	func step() -> void:
		machine.step()
		if party.visible:
			party.step(DT)

	func shows() -> Array:
		return range(4).map(func(seat: int) -> int: return party.spot(seat).shows)

	func press(device: int, button: JoyButton) -> void:
		for down: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = button
			event.pressed = down
			machine.fight.input.handle_event(event)
			step()

	## Back pressed at a pad that stands on no spot: the screen's own, as the tree hands it on.
	func back(device: int) -> void:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = JOY_BUTTON_B
		event.pressed = true
		party._unhandled_input(event)

	func free_all() -> void:
		party.free()
		machine.free_all()


var _table: Dictionary = {}
var _sides: Array[Table] = []


func before_each() -> void:
	_table = {}
	_sides = []


func after_each() -> void:
	for side in _sides:
		check_equal(side.machine.strays, PackedStringArray(), "nothing but names leaves net/")
		side.free_all()


func _table_of() -> Table:
	var side := Table.new(root, root.get_node("Registry").call(&"get_resource", &"spells", &"bolt") as SpellComponent, _table)
	_sides.append(side)
	return side


func _steps(count: int) -> void:
	for i in count:
		for side in _sides:
			side.step()


func _until(is_so: Callable, what: String, most: int = 900) -> void:
	for i in most:
		if is_so.call():
			return
		_steps(1)
	check(false, "%s never came" % what)


## The host's start screen, for a run with these wizards saved (none: a new game), pad 7 the first player's.
func _host(seats: Array) -> Table:
	var host: Table = _table_of()
	var saved: SavedRun = null
	if not seats.is_empty():
		saved = SavedRun.new()
		saved.problem = ""
		saved.place = "The Vaults"
		for seat: int in seats:
			saved.wizards[seat] = KeptWizard.new()
			saved.wizards[seat].health = 50.0
			saved.wizards[seat].max_health = 100.0
	host.party.open(saved, 7)
	host.party.set_process(false)
	host.party.events.online_open_requested.emit(0)
	_until(func() -> bool: return host.machine.play.code != "", "the code")
	return host


## A friend's machine joins by the code, somebody at its pad `pad`.
func _friend(host: Table, pad: int) -> Table:
	var friend: Table = _table_of()
	friend.machine.fight.input.join(pad)
	friend.party.events.online_join_requested.emit(0, host.machine.play.code)
	_until(func() -> bool: return friend.party.visible and friend.machine.fight.input.player_of(pad) >= 0, "the friend's spot")
	_steps(4)
	return friend


## The words of the row under spot `spot`.
func _words(side: Table, spot: int) -> Array:
	return side.party.spot(spot).row.entries().map(func(entry: Dictionary) -> String: return String(entry.get(&"verb", "")) + String(entry.get(&"lead", "")))


## The game begins on the host, and every friend's machine comes in.
func _begin(host: Table) -> void:
	host.party.events.hub_changed.emit(true)
	for side in _sides:
		if side != host:
			_until(func() -> bool: return side.machine.play.session is NetClient and (side.machine.play.session as NetClient).is_here(), "a friend's machine", 2400)
	_steps(60)


func test_four_spots_over_three_machines() -> void:
	var host: Table = _host([0, 1, 2, 3])
	var one: Table = _friend(host, 3)
	var two: Table = _friend(host, 5)
	check_equal(one.shows(), [SpotScript.Shows.CHOOSING, SpotScript.Shows.CHOOSING, SpotScript.Shows.CHOOSING, SpotScript.Shows.EMPTY], "each sees the others choose")
	check_equal([one.party.spot(0).is_here, one.party.spot(1).is_here, two.party.spot(1).is_here, two.party.spot(2).is_here], [false, true, false, true], "and which spot is its own")
	two.press(6, JOY_BUTTON_A)
	_steps(4)
	check_equal(two.machine.fight.input.device_of(3), 6, "a second pad there has the fourth spot")
	one.press(3, JOY_BUTTON_DPAD_RIGHT)
	check_equal(one.party.spot(1).picker.choice(), 2, "a step shows at once")
	_steps(4)
	check_equal([host.party.spot(1).picker.choice(), two.party.spot(1).picker.choice()], [2, 2], "and on the others' machines")
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	check_equal(two.shows()[1], SpotScript.Shows.PICKED, "picked, seen everywhere")
	check_equal(two.party.spot(2).picker.choice(), 3, "who looked at that one has the next")
	host.press(7, JOY_BUTTON_A)
	two.press(5, JOY_BUTTON_A)
	_steps(4)
	check_equal(two.shows()[3], SpotScript.Shows.CHOOSING, "one is left to choose")
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	check_equal(host.started, [], "nobody starts before all are ready")
	two.press(6, JOY_BUTTON_A)
	_steps(4)
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	check_equal(host.started, [], "no friend starts the host's game")
	check(_words(one, 1).has("Waiting for the host"), "it is told what it waits for (%s)" % [_words(one, 1)])
	host.press(7, JOY_BUTTON_A)
	_steps(4)
	check_equal(host.started, [0], "the host does")
	check_equal([one.started, two.started], [[], []], "only the host's game begins")
	check_equal(range(4).map(func(seat: int) -> bool: return host.machine.fight.input.is_joined(seat)), [true, true, true, true], "all four have their seats from the first tick")
	check_equal(host.machine.fight.input.device_of(0), 7, "the host's own pad its wizard's")
	_begin(host)
	check_equal(one.machine.fight.input.device_of(2), 3, "the friend's pad plays the wizard it picked")
	check_equal([two.machine.fight.input.device_of(3), two.machine.fight.input.device_of(1)], [5, 6], "and so do the two at the other machine")
	check_equal((one.machine.play.session as NetClient).seats, 1 << 2, "its seat alone is its own")
	check_equal((two.machine.play.session as NetClient).seats, 1 << 1 | 1 << 3, "their two are theirs")
	check_equal(range(4).map(func(seat: int) -> bool: return host.machine.fight.input.is_joined(seat)), [true, true, true, true], "nobody left meanwhile")
	_steps(120)
	var totals: NetStats = (host.machine.play.session as NetHost).totals()
	check(totals.checks >= 2 and totals.mismatches == 0, "the same game everywhere (%d checks)" % totals.checks)


func test_two_pick_one_wizard_at_once() -> void:
	var host: Table = _host([0, 1, 2])
	var one: Table = _friend(host, 3)
	one.press(3, JOY_BUTTON_DPAD_LEFT)
	_steps(4)
	check_equal([host.party.spot(0).picker.choice(), one.party.spot(1).picker.choice()], [0, 0], "both look at the first")
	# The host's press comes before the friend's is heard.
	host.party.step(DT)
	one.party.events.online_party_act_requested.emit(1, PartyTold.Act.PICK, 0)
	host.party._do(0, PartyTold.Act.PICK, 0)
	host.party._changed()
	_steps(6)
	check_equal(host.party.choice.picked, PackedInt32Array([0, PartyTold.CHOOSING, PartyTold.AWAY, PartyTold.AWAY]), "the first has it; the other got none it did not ask for")
	check_equal(one.party.choice.picked, host.party.choice.picked, "and sees so")
	check(one.party.spot(1).picker.choice() > 0, "another is shown there")


func test_a_new_game_starts_together() -> void:
	var host: Table = _host([])
	var one: Table = _friend(host, 3)
	check_equal(one.shows().slice(0, 2), [SpotScript.Shows.NEW, SpotScript.Shows.NEW], "new wizards, nothing to pick")
	host.press(7, JOY_BUTTON_A)
	check_equal(host.started, [0], "started")
	_steps(6)
	check(one.machine.coming.size() > 0 and one.machine.coming[0][0], "the friend is on its way in at once")
	_begin(host)
	check_equal(one.machine.fight.input.device_of(1), 3, "on the seat of its spot")


func test_a_machine_lost_while_choosing_frees_its_spots() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	check_equal(host.shows()[1], SpotScript.Shows.PICKED, "picked")
	one.machine.play.session.link.close()
	_steps(6)
	check_equal([host.shows()[1], host.machine.fight.input.is_joined(1)], [SpotScript.Shows.EMPTY, false], "its spot is free")
	host.press(7, JOY_BUTTON_A)
	host.press(7, JOY_BUTTON_A)
	check_equal(host.started, [0], "and the party starts without it")
	check(not one.party.visible, "there the screen is gone")


func test_back_leaves_the_spot_and_then_the_friend_s_game() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	one.press(3, JOY_BUTTON_B)
	_steps(4)
	check_equal([one.shows()[1], one.closed], [SpotScript.Shows.CHOOSING, 0], "back to choosing")
	one.press(3, JOY_BUTTON_B)
	check_equal(one.closed, 1, "then out of the friend's game")
	one.party.events.online_leave_requested.emit(0)
	_steps(30)
	check_equal([host.shows()[1], host.party.visible, host.machine.play.room], [SpotScript.Shows.EMPTY, true, &"open"], "the host's screen goes on, its room open")


func test_the_host_going_back_lets_the_friends_go() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	host.press(7, JOY_BUTTON_B)
	_steps(30)
	check_equal([host.closed, one.party.visible, one.machine.play.phase], [1, false, NetPlayScript.FAILED], "they are told")
	check_equal(one.machine.fight.input.device_of(0), 3, "and their pad is their own again")


func test_back_never_takes_the_others_of_a_machine_along() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	one.press(4, JOY_BUTTON_A)
	_steps(10)
	var input: InputManagerScript = one.machine.fight.input
	var spot: int = one.party._told.holders.find(1)
	check(input.player_of(4) >= 0 and spot >= 0 and one.party.spot(spot).is_here, "two of them stand there")
	one.press(4, JOY_BUTTON_B)
	_steps(4)
	check(input.player_of(4) == NONE_SEATED and input.player_of(3) >= 0, "one goes back off the spot")
	check(one.shows()[spot] == SpotScript.Shows.EMPTY and one.party.spot(spot).is_here, "its words stay the same as they fade")
	one.back(4)
	check_equal(one.closed, 0, "its next Back leaves the game to the one still there")
	one.press(3, JOY_BUTTON_B)
	_steps(4)
	one.back(4)
	check_equal(one.closed, 1, "with nobody left on a spot it is out")


func test_a_flood_of_acts_is_told_once_a_step() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	var guest: NetGuest = (host.machine.play.session as NetHost).guests[0]
	var spot: int = one.party._told.holders.find(0)
	var before: int = guest.stats.sent
	for i in 16:
		(one.machine.play.session as NetClient).act_on(spot, PartyTold.Act.LOOK, 1)
	_steps(4)
	check(guest.stats.sent - before <= 8, "not once an act (%d messages)" % (guest.stats.sent - before))


## Whoever comes by the code and never chooses holds nobody up: the host starts, and it comes in after, choosing there.
func test_the_host_starts_without_a_friend_who_does_not_choose() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	check_equal(host.shows()[1], SpotScript.Shows.CHOOSING, "the friend still chooses")
	host.press(7, JOY_BUTTON_A)
	check_equal(host.started, [] as Array[int], "the host picks first")
	_steps(4)
	host.press(7, JOY_BUTTON_A)
	check_equal(host.started, [0] as Array[int], "and then starts")
	check(not host.machine.fight.input.is_joined(1), "no idle player stands there")
	_begin(host)
	check(not one.party.visible, "the friend's screen goes")
	check(host.machine.fight.input.is_joined(1) and one.machine.fight.input.device_of(1) == 3, "and it is in after, at its pad")


## Whoever has the code has not the game: a friend in a new one, with nothing to pick, starts nothing.
func test_a_friend_never_starts_a_new_game() -> void:
	var host: Table = _host([])
	var one: Table = _friend(host, 3)
	for i in 3:
		one.press(3, JOY_BUTTON_A)
		_steps(4)
	check_equal([host.started, host.party.visible], [[], true], "the host's players are still there")
	check(_words(one, 1).has("Waiting for the host"), "and the friend is told so")


## The host stood for a while: a friend's held stick has said more looks than are kept waiting.
func test_a_friend_that_scrolls_while_the_host_stands_stays() -> void:
	var host: Table = _host([0, 1, 2])
	var one: Table = _friend(host, 3)
	var client: NetClient = one.machine.play.session as NetClient
	for i in NetGuest.MAX_ACTS + 10:
		client.act_on(1, PartyTold.Act.LOOK, i % 3)
	_steps(4)
	check(one.party.visible and host.shows()[1] == SpotScript.Shows.CHOOSING, "it is still there")
	check_equal(host.party.spot(1).picker.choice(), (NetGuest.MAX_ACTS + 9) % 3, "at the one it looked at last")


## Its gamepad was pulled out between the party's start and its arrival: the game waits for it, as in play.
func test_a_pad_unplugged_on_the_way_in_is_waited_for() -> void:
	var host: Table = _host([])
	var one: Table = _friend(host, 3)
	host.press(7, JOY_BUTTON_A)
	_steps(6)
	var input: InputManagerScript = one.machine.fight.input
	check_equal(input.player_of(3), NONE_SEATED, "on no seat while it comes")
	input._on_joy_connection_changed(3, false)
	_begin(host)
	check_equal([input.device_of(1), input.is_waiting(1)], [3, true], "its seat waits")
	input._on_joy_connection_changed(3, true)
	check(not input.is_waiting(1), "until it is back")


## The host may send the friends away by closing the room.
func test_a_friend_starts_nobody_unready_and_the_closed_room_sends_it_away() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	one.press(3, JOY_BUTTON_A)
	_steps(4)
	check_equal(host.started, [] as Array[int], "the host's player still chooses")
	host.party.events.online_close_requested.emit(0)
	_steps(10)
	check_equal([host.shows()[1], host.machine.play.phase, host.machine.play.session], [SpotScript.Shows.EMPTY, NetPlayScript.OFF, null], "its spot is free, and nobody is linked")
	check(not host.machine.fight.input.is_joined(1) and host.party.visible, "the party's screen stays")
	check_equal([one.party.visible, one.machine.play.phase], [false, NetPlayScript.FAILED], "the friend is told")


## The room closed by itself, then one of two friends was lost: going back still lets the other go.
func test_going_back_lets_a_friend_go_though_the_room_is_long_closed() -> void:
	var host: Table = _host([0, 1])
	var one: Table = _friend(host, 3)
	var two: Table = _friend(host, 5)
	host.machine.play._room_gone(NetWhy.new(OnlineWhy.SERVER_FAILED, "the room server is gone"))
	one.machine.play.session.link.close()
	_steps(10)
	check_equal((host.machine.play.session as NetHost).guests.size(), 1, "one is still there")
	host.party.events.online_party_told.emit(null)
	check(host.machine.play.session == null, "nobody is linked any more")
	_steps(10)
	check(not two.party.visible, "and the friend is told")
