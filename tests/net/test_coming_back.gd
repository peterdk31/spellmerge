extends "res://tests/support/suite.gd"
## Coming back by itself (docs/milestones/online-runs.md, step 5): a friend's machine whose link was lost finds its way
## back into the host's game, whenever the link dropped, and its players have their seats. The room server is a table in
## this process (`RoomHandshake`).

const NetPlaySuite := preload("res://tests/net/test_net_play.gd")
const NetPlayScript := preload("res://net/net_play.gd")
const EventsScript := preload("res://core/events/events.gd")
const Machine := NetPlaySuite.Machine
const RoomHandshake := preload("res://tests/net/room_handshake.gd")
const PLAYING: StringName = NetPlayScript.PLAYING
const FILE: String = "user://online_back.txt"

var _table: Dictionary = {}
var _machines: Array[Machine] = []
## Every `wizard_keep_requested` of the host's, as [wizard, ticks].
var _kept: Array[Array] = []


func before_each() -> void:
	_table = {}
	_machines = []
	_kept = []


func after_each() -> void:
	for machine in _machines:
		check_equal(machine.strays, PackedStringArray(), "nothing but names leaves net/")
		machine.free_all()
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _machine() -> Machine:
	var made := Machine.new(root, root.get_node("Registry").call(&"get_resource", &"spells", &"bolt") as SpellComponent, _table)
	_machines.append(made)
	return made


func _steps(count: int) -> void:
	for i in count:
		for machine in _machines:
			machine.step()


func _until(is_so: Callable, what: String, most: int = 1500) -> void:
	for i in most:
		if is_so.call():
			return
		_steps(1)
	check(false, "%s never came" % what)


## A host with its room open and a friend's machine in, its player on seat 1.
func _party() -> void:
	var host: Machine = _machine()
	host.fight.input.add_virtual_device(0)
	host.fight.fight.bus.wizard_keep_requested.connect(func(_player: int, wizard: int, ticks: int) -> void: _kept.append([wizard, ticks]))
	host.fight.fight.bus.online_open_requested.emit(0)
	_steps(4)
	_friend()


func _friend() -> Machine:
	var friend: Machine = _machine()
	friend.fight.input.add_virtual_device(1)
	friend.fight.frames.set_source(0, null)
	friend.fight.fight.bus.online_join_requested.emit(0, _machines[0].play.code)
	_until(func() -> bool: return _is_in(friend), "the friend")
	_steps(10)
	return friend


## Whether `friend` plays in the host's game, with a player on a seat.
func _is_in(friend: Machine) -> bool:
	return friend.play.phase == PLAYING and (friend.play.session as NetClient).is_here() and (friend.play.session as NetClient).seats != 0


func _seats_of(friend: Machine) -> int:
	return (friend.play.session as NetClient).seats if friend.play.session is NetClient else 0


func _drop(friend: Machine) -> void:
	friend.play.session.link.close()
	_until(func() -> bool: return friend.play.phase == NetPlayScript.RETURNING, "the lost link")


func test_a_lost_link_is_found_again_twice_in_a_row() -> void:
	_party()
	var friend: Machine = _machines[1]
	check_equal(friend.play.way_home.code, RoomHandshake.ROOM, "the friend's machine knows the way back")
	check_equal(_seats_of(friend), 0b0010, "on seat 1")
	for time: String in ["once", "twice"]:
		_kept.clear()
		_drop(friend)
		check_equal(_kept, [[1, NetPlayScript.KEEP_TICKS]], "%s: its wizard is kept" % time)
		check(not _machines[0].fight.input.is_joined(1), "%s: its seat left" % time)
		_until(func() -> bool: return _is_in(friend), "%s: back" % time)
		_steps(30)
		check_equal(_seats_of(friend), 0b0010, "%s: on its seat" % time)
		check_equal(_kept.back(), [1, 0], "%s: the wizard is its player's to pick" % time)
		check_equal((_machines[0].play.session as NetHost).guests.size(), 1, "%s: one machine" % time)
		check_equal((_machines[0].play.session as NetHost).totals().mismatches, 0, "%s: the same game" % time)


## The host still thinks the old link stands: the friend's machine is not let in beside itself.
func test_back_before_the_host_noticed() -> void:
	_party()
	var friend: Machine = _machines[1]
	# What the host sends goes nowhere from here on, and it hears nothing.
	var nowhere := NetLoopback.new()
	((_machines[0].play.session as NetHost).guests[0].link as NetLoopback)._peer = weakref(nowhere)
	(friend.play.session.link as NetLoopback)._peer = null
	friend.play.session.link.close()
	_until(func() -> bool: return friend.play.phase == NetPlayScript.RETURNING, "the lost link")
	check(_machines[0].fight.input.is_joined(1), "the host has not noticed")
	_kept.clear()
	_until(func() -> bool: return _is_in(friend), "back")
	_steps(10)
	check_equal([(_machines[0].play.session as NetHost).guests.size(), _seats_of(friend)], [1, 0b0010], "one machine, on its seat")
	check_equal([_kept.front(), _kept.back()], [[1, NetPlayScript.KEEP_TICKS], [1, 0]], "its wizard kept meanwhile, then its own to pick")


## With the players' own room closed, an unseen one is kept, and followed by the next in time.
func test_across_rooms_nobody_sees() -> void:
	_party()
	var host: Machine = _machines[0]
	var friend: Machine = _machines[1]
	host.fight.fight.bus.online_close_requested.emit(0)
	_steps(10)
	check_equal([host.play.code, host.play.room], ["", EventsScript.ROOM_SHUT], "the players see no room")
	var code: String = friend.play.way_home.code
	check(code != RoomHandshake.ROOM and _table.has(code), "the friend's machine knows another (%s)" % code)
	host.play.way_back._rooms[0].handshake.set(&"left", NetWayBack.RENEW_LEFT_S - 1)
	_steps(10)
	check(friend.play.way_home.code != code and _table.has(code), "grown old, the next is told, and the old one stays open")
	check_equal(host.play.way_back._rooms.size(), 2, "two rooms, not more")
	# Its link dropped before it heard: by the old code it finds back too.
	friend.play.session.link.close()
	friend.play.way_home.code = code
	(friend.play.session as NetClient).back_code = code
	_until(func() -> bool: return friend.play.phase == NetPlayScript.RETURNING, "the lost link")
	_until(func() -> bool: return _is_in(friend), "back")


func test_nobody_new_comes_by_a_room_for_those_who_were_here() -> void:
	_party()
	var host: Machine = _machines[0]
	host.fight.fight.bus.online_close_requested.emit(0)
	_steps(10)
	var other: Machine = _machine()
	other.fight.fight.bus.online_join_requested.emit(0, _machines[1].play.way_home.code)
	_until(func() -> bool: return other.play.phase == NetPlayScript.FAILED, "refused")
	check_equal((host.play.session as NetHost).guests.size(), 1, "only the friend is in")


## The game crashed: started anew, it knows from its file how to come back.
func test_after_a_crash() -> void:
	_party()
	var friend: Machine = _machines[1]
	friend.play.way_home.keeps_file = true
	friend.play.way_home.heard(friend.play.way_home.code, friend.play.way_home.key)
	friend.play.session.link.close()
	_machines.erase(friend)
	friend.free_all()
	_steps(10)
	check_equal(_kept, [[1, NetPlayScript.KEEP_TICKS]], "the wizard is kept")
	var anew: Machine = _machine()
	anew.fight.input.add_virtual_device(1)
	anew.play.way_home.keeps_file = true
	anew.play.way_home.remember()
	var told: Array[bool] = []
	anew.fight.fight.bus.online_way_back_told.connect(func(possible: bool) -> void: told.append(possible))
	anew.fight.fight.bus.online_way_back_asked.emit()
	check_equal(told, [true] as Array[bool], "the menu may offer it")
	anew.fight.fight.bus.online_rejoin_requested.emit(0)
	_until(func() -> bool: return _is_in(anew), "back")
	check_equal(_seats_of(anew), 0b0010, "on its seat")
	check_equal(_kept.back(), [1, 0], "with its wizard")


func test_with_the_room_gone_it_says_so_and_a_new_code_does() -> void:
	_party()
	var host: Machine = _machines[0]
	var friend: Machine = _machines[1]
	_table.erase(friend.play.way_home.code)
	host.play.way_back.close()
	friend.play.session.link.close()
	_until(func() -> bool: return friend.play.phase == NetPlayScript.WAY_LOST, "the end of its tries")
	check_equal(friend.play.reason, OnlineWhy.NO_ROOM, "the room is gone")
	friend.fight.fight.bus.main_menu_requested.emit(0)
	host.fight.fight.bus.online_code_requested.emit(0)
	_steps(4)
	friend.fight.fight.bus.online_join_requested.emit(0, host.play.code)
	_until(func() -> bool: return _is_in(friend), "in again")


func test_playing_on_alone() -> void:
	_party()
	var friend: Machine = _machines[1]
	_drop(friend)
	var room: Dictionary = _table.duplicate()
	_table.clear()
	_table.merge(room)
	friend.fight.fight.bus.online_alone_requested.emit(0)
	check_equal(friend.play.phase, NetPlayScript.ENDED, "it tries no more")
	var ticks: int = friend.fight.ticks
	_steps(300)
	check_equal([friend.play.phase, friend.fight.ticks], [NetPlayScript.ENDED, ticks + 300], "and its own copy plays on")


## Who leaves by choice, or whose host does, is not waited for.
func test_leaving_by_choice_is_no_lost_link() -> void:
	_party()
	var host: Machine = _machines[0]
	var friend: Machine = _machines[1]
	friend.fight.fight.bus.main_menu_requested.emit(0)
	_steps(10)
	check_equal(_kept, [], "nothing is kept")
	check(not friend.play.way_home.is_possible() and not host.play.way_back.waits_for_somebody(), "on neither side")
	friend = _friend()
	host.fight.fight.bus.main_menu_requested.emit(0)
	_steps(60)
	check_equal([friend.play.phase, friend.play.reason], [NetPlayScript.ENDED, OnlineWhy.HOST_LEFT], "the host left")
	check(not friend.play.way_home.is_possible(), "there is nothing to come back to")


## Two friends' machines lost at once: each has its own seat again, whoever is first.
func test_two_machines_lost_at_once() -> void:
	_party()
	var one: Machine = _machines[1]
	var two: Machine = _friend()
	check_equal([_seats_of(one), _seats_of(two)], [0b0010, 0b0100], "a seat each")
	one.play.session.link.close()
	two.play.session.link.close()
	_until(func() -> bool: return _machines[0].play.phase == NetPlayScript.CODE, "the empty room")
	# The first one takes longer.
	one.play.way_home._wait = 300
	_until(func() -> bool: return _is_in(two), "the second")
	check_equal(_seats_of(two), 0b0100, "its own seat, though the other was free")
	_until(func() -> bool: return _is_in(one), "the first")
	check_equal(_seats_of(one), 0b0010, "its own too")


## What stands in the file is this machine's own, and taken only in its form.
func test_a_file_out_of_form_is_nothing() -> void:
	var now: Array[int] = [5000]
	for text: String in ["", "1\nKQ7RM\n5\n", "2\nKQ7RM\n5\n4990\n", "1\nkq7rm\n5\n4990\n", "1\nKQ7RM\nfive\n4990\n", "1\nKQ7RM\n5\n4990\nmore\n", "1\nKQ7RM\n5\n9000\n", "1\nKQ7RM\n5\n4000\n"]:
		var out: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
		out.store_string(text)
		out.close()
		var back := NetReturn.new()
		back.clock = func() -> int: return now[0]
		back.remember()
		check(not back.is_possible(), "not by %s" % text.c_escape())
	var good := NetReturn.new()
	good.clock = func() -> int: return now[0]
	good.heard("KQ7RM", -5)
	var again := NetReturn.new()
	again.clock = good.clock
	again.remember()
	check_equal([again.is_possible(), again.code, again.key], [true, "KQ7RM", -5], "kept and read")
	now[0] += NetReturn.GOOD_S
	check(not again.is_possible(), "until no room is open so long")


## The room the lost machine knows is closed, or changed for another, by the players meanwhile.
func test_a_new_code_does_not_shut_out_who_is_on_its_way_back() -> void:
	for asks: String in ["a new code", "none"]:
		_party()
		var host: Machine = _machines[0]
		var friend: Machine = _machines[1]
		var code: String = friend.play.way_home.code
		_drop(friend)
		_until(func() -> bool: return not host.fight.input.is_joined(1), "the host knows")
		if asks == "none":
			host.fight.fight.bus.online_close_requested.emit(0)
		else:
			host.fight.fight.bus.online_code_requested.emit(0)
		check(_table.has(code) and host.play.code != code, "%s: the old one is not shown, and stands" % asks)
		_until(func() -> bool: return _is_in(friend), "%s: back" % asks)
		_steps(10)
		check_equal(_seats_of(friend), 0b0010, "%s: on its seat" % asks)
		after_each()
		before_each()


func test_giving_up_on_the_way_back_in_is_leaving() -> void:
	_party()
	var host: Machine = _machines[0]
	var friend: Machine = _machines[1]
	friend.play.way_home.keeps_file = true
	friend.play.way_home.heard(friend.play.way_home.code, friend.play.way_home.key)
	_drop(friend)
	var anew: Machine = _machine()
	anew.play.way_home.keeps_file = true
	anew.play.way_home.remember()
	friend.fight.fight.bus.online_alone_requested.emit(0)
	anew.fight.fight.bus.online_rejoin_requested.emit(0)
	_until(func() -> bool: return not host.play.way_back._machines.is_empty() and host.play.session != null and (host.play.session as NetHost).guests.any(func(guest: NetGuest) -> bool: return guest.key != 0), "known again")
	_kept.clear()
	anew.fight.fight.bus.online_leave_requested.emit(0)
	_steps(10)
	check(_kept.is_empty() and not host.play.way_back.is_anybody_away(), "nothing waits for it")


## A code stays good as long as its room does: a long evening in one room does not wear it out.
func test_a_code_is_good_while_the_link_stands() -> void:
	_party()
	var friend: Machine = _machines[1]
	var now: Array[int] = [100000]
	friend.play.way_home.clock = func() -> int: return now[0]
	friend.play.way_home.heard(friend.play.way_home.code, friend.play.way_home.key)
	now[0] += NetReturn.GOOD_S * 2
	friend.play._steps = NetPlayScript.STILL_GOOD_STEPS - 2
	_steps(4)
	check(friend.play.way_home.is_possible(), "it may come back")


## Half alive: the friend's game crashed, the host's end of the link still stands, and the first "Join again" does it.
func test_join_again_at_once_after_a_crash() -> void:
	_party()
	var friend: Machine = _machines[1]
	var code: String = friend.play.way_home.code
	var key: int = friend.play.way_home.key
	(friend.play.session.link as NetLoopback)._peer = null
	_machines.erase(friend)
	friend.free_all()
	check(_machines[0].fight.input.is_joined(1), "the host has not noticed")
	var anew: Machine = _machine()
	anew.fight.input.add_virtual_device(1)
	anew.play.way_home.heard(code, key)
	var phases: Array[StringName] = []
	anew.fight.fight.bus.online_changed.connect(func(phase: StringName, _code: String, _why: StringName, _facts: Dictionary) -> void: phases.append(phase))
	anew.fight.fight.bus.online_rejoin_requested.emit(0)
	_until(func() -> bool: return _is_in(anew), "back")
	check(not phases.has(NetPlayScript.FAILED), "the first time: %s" % [phases])
	check_equal(_seats_of(anew), 0b0010, "on its seat")


## The number a host gave is never sent: what is said of it is bound to the code, and another game's host cannot use it.
func test_a_machines_number_is_never_sent() -> void:
	_party()
	var friend: Machine = _machines[1]
	var home: NetReturn = friend.play.way_home
	_drop(friend)
	_until(func() -> bool: return friend.play._client != null, "the way back")
	var said: int = friend.play._client.again
	check(said != 0 and said != home.key and said == NetReturn.proof(home.key, home.code), "a proof goes, not the number")
	check(NetReturn.proof(home.key, "AAAAA") != said, "another by every code")
	_until(func() -> bool: return _is_in(friend), "back by it")
	check_equal(NetReturn.new().proof_for(home.code), 0, "a machine that was nowhere says nothing")
	var late: int = home.heard_at + NetReturn.GOOD_S
	home.clock = func() -> int: return late
	check_equal(home.proof_for(home.code), 0, "nor one whose code is too old")


## X lost wizard 1 for good, Y had it since and is lost as well: X comes back first, and it is still Y's.
func test_who_had_the_wizard_last_has_the_claim() -> void:
	var back := NetWayBack.new(Callable())
	for key in [5, 6]:
		back.joined(key)
	back.lost(5, PackedInt32Array([1, 2, -1, -1]), "KQ7RM")
	back.lost(6, PackedInt32Array([1, -1, -1, -1]), "KQ7RM")
	check_equal([back.had_by(5), back.had_by(6)], [PackedInt32Array([-1, 2, -1, -1]), PackedInt32Array([1, -1, -1, -1])], "X keeps only what nobody had since")


## Whoever is lost while it still chooses had no wizard yet, whatever seat it chose on. The run tells that it chooses no
## more as its seat leaves, inside the tick, before the host lets the machine go.
func test_a_seat_that_chooses_is_no_claim() -> void:
	_party()
	var friend: Machine = _machines[1]
	var bus: EventBus = _machines[0].fight.fight.bus
	bus.player_left.connect(_choose_no_more)
	bus.seat_left.connect(_choose_no_more)
	bus.wizard_choice_told.emit(1, [null, null] as Array[KeptWizard])
	var guest: NetGuest = (_machines[0].play.session as NetHost).guests[0]
	(friend.play.session.link as NetLoopback)._peer = null
	_machines.erase(friend)
	friend.free_all()
	# Silent for good, as the run's next tick finds it: its seat leaves there, before the host's own step.
	guest.link.close()
	_machines[0].fight.physics_step(_machines[0]._after_tick)
	_until(func() -> bool: return not _machines[0].fight.input.is_joined(1), "the host knows")
	_steps(5)
	check(not _kept.has([1, NetPlayScript.KEEP_TICKS]), "no wizard is kept for it")
	check_equal(_machines[0].play._choosing, 0, "and nothing is left of it")


func _choose_no_more(player: int) -> void:
	_machines[0].fight.fight.bus.wizard_choice_told.emit(player, [] as Array[KeptWizard])


## Found again and lost once more before its players sat: it keeps what it had.
func test_lost_again_on_the_way_in_it_keeps_its_claim() -> void:
	var back := NetWayBack.new(Callable())
	back.joined(5)
	back.lost(5, PackedInt32Array([1, 2, -1, -1]), "KQ7RM")
	back.lost(5, back.had_by(5), "KQ7RM")
	check_equal(back.had_by(5), PackedInt32Array([1, 2, -1, -1]), "both")


## It came back, its player left by choice, and its link is lost: nothing is kept for it.
func test_a_player_who_left_has_no_claim_from_before() -> void:
	_party()
	var friend: Machine = _machines[1]
	_drop(friend)
	_until(func() -> bool: return _is_in(friend), "back")
	_steps(30)
	var host: NetHost = _machines[0].play.session as NetHost
	var guest: NetGuest = host.guests[0]
	guest.take_back(1)
	_steps(5)
	_kept.clear()
	friend.play.session.link.close()
	_until(func() -> bool: return not host.guests.has(guest), "lost")
	check(not _kept.has([1, NetPlayScript.KEEP_TICKS]), "no wizard is kept")


## Back, and lost again as it still chooses: its own wizard is kept as before.
func test_lost_as_it_chooses_again_it_keeps_its_wizard() -> void:
	_party()
	var friend: Machine = _machines[1]
	_drop(friend)
	_until(func() -> bool: return _is_in(friend), "back")
	_machines[0].fight.fight.bus.wizard_choice_told.emit(1, [null, null] as Array[KeptWizard])
	_kept.clear()
	_drop(friend)
	_until(func() -> bool: return not _kept.is_empty(), "lost")
	check(_kept.has([1, NetPlayScript.KEEP_TICKS]), "its wizard from before is kept: %s" % [_kept])


## The game is open twice on one computer, with one file: the second is let in as the first, which stays out.
func test_a_game_open_twice_does_not_throw_itself_out_for_ever() -> void:
	_party()
	var first: Machine = _machines[1]
	var second: Machine = _machine()
	second.fight.input.add_virtual_device(1)
	second.play.way_home.heard(first.play.way_home.code, first.play.way_home.key)
	second.fight.fight.bus.online_rejoin_requested.emit(0)
	_until(func() -> bool: return _is_in(second), "the second")
	_steps(300)
	check(_is_in(second), "it stays")
	check_equal(first.play.phase, NetPlayScript.ENDED, "and the first does not try again")
	second.play.way_home.keeps_file = true
	second.play.way_home._unsaved = false
	second.play.way_home._saved_at = 0
	_steps(2)
	check(FileAccess.file_exists(FILE), "what the first forgot, the second writes down again")


## With as many machines as may be, one that crashed is let in while its old link seems to stand; a stranger is not.
func test_join_again_into_a_full_party() -> void:
	_party()
	_friend()
	_friend()
	var host: NetHost = _machines[0].play.session as NetHost
	check_equal(host.guests.size(), NetHost.GUESTS, "full")
	var stranger: Machine = _machine()
	stranger.fight.fight.bus.online_join_requested.emit(0, _machines[0].play.code)
	_steps(120)
	check(not stranger.play.phase == PLAYING and host.guests.size() == NetHost.GUESTS, "no room for another")
	# One that says nothing at all holds the place for a few seconds only.
	var silent: Array[NetLoopback] = NetLoopback.pair()
	(_table[RoomHandshake.ROOM] as Array[NetLink]).append(silent[0])
	_steps(60)
	check_equal(host.guests.size(), NetHost.GUESTS + 1, "it may still say it was here")
	_steps(NetPlayScript.PROVE_S * 60)
	check_equal([host.guests.size(), silent[1].is_open()], [NetHost.GUESTS, false], "it said nothing")
	_machines.erase(stranger)
	stranger.free_all()
	var friend: Machine = _machines[1]
	var code: String = friend.play.way_home.code
	var key: int = friend.play.way_home.key
	(friend.play.session.link as NetLoopback)._peer = null
	_machines.erase(friend)
	friend.free_all()
	var anew: Machine = _machine()
	anew.fight.input.add_virtual_device(1)
	anew.play.way_home.heard(code, key)
	var now: Array[float] = [0.0]
	host.clock = func() -> float: return now[0]
	anew.fight.fight.bus.online_rejoin_requested.emit(0)
	# Its game was started anew: what a room needs loads first, for longer than the host waits for its word, and
	# longer than a machine in the run may say nothing.
	anew.fight.fight.bus.loading_started.emit()
	for i in NetPlayScript.PROVE_S * 60 + 120:
		now[0] += NetSession.SILENT_MS / 200.0
		_steps(1)
	anew.fight.fight.bus.loading_finished.emit()
	_until(func() -> bool: return _is_in(anew), "back", 400)
	check_equal([_seats_of(anew), host.guests.size()], [0b0010, NetHost.GUESTS], "on its seat, and no more machines than before")


## A machine that never comes back: new codes park no room but the one it knows, and in the end none.
func test_unseen_rooms_do_not_pile_up() -> void:
	_party()
	_friend()
	var host: Machine = _machines[0]
	var friend: Machine = _machines[1]
	_drop(friend)
	friend.play.set_physics_process(false)
	_machines.erase(friend)
	_until(func() -> bool: return not host.fight.input.is_joined(1), "the host knows")
	for i in 6:
		host.fight.fight.bus.online_code_requested.emit(0)
		_steps(4)
		host.fight.fight.bus.online_close_requested.emit(0)
		_steps(4)
	check(host.play.way_back._rooms.size() <= 2, "the one it knows, and the one for who is here (%d)" % host.play.way_back._rooms.size())
	for machine: NetWayBack.Machine in host.play.way_back._machines.values():
		machine.waits = mini(machine.waits, 2) if not machine.here else 0
	_steps(4)
	check(not host.play.way_back.is_anybody_away(), "it is not waited for longer than its code can work")
	friend.free_all()


## A host may tell new codes as fast as it likes: the file is written now and then, and holds the last.
func test_the_file_is_not_written_at_every_word() -> void:
	var now: Array[int] = [5000]
	var home := NetReturn.new()
	home.clock = func() -> int: return now[0]
	home.heard("KQ7RM", 5)
	home.heard("AAAAA", 5)
	var saved := NetReturn.new()
	saved.clock = home.clock
	saved.remember()
	check_equal([saved.code, home.code], ["KQ7RM", "AAAAA"], "not again at once")
	now[0] += NetReturn.WRITE_EVERY_S
	home.write_down()
	saved.remember()
	check_equal(saved.code, "AAAAA", "but a little later")
	now[0] += NetReturn.GOOD_S
	saved.remember()
	check(saved.key == 0 and not FileAccess.file_exists(FILE), "and too old, it is gone")


func test_the_line_goes_with_the_link() -> void:
	_party()
	var friend: Machine = _machines[1]
	var lines: Array[Dictionary] = []
	friend.fight.fight.bus.online_line_changed.connect(func(said: Dictionary, _counters: String) -> void: lines.append(said))
	_drop(friend)
	check_equal(lines.back(), {}, "no counters of a link that is gone")
	lines.clear()
	friend.fight.fight.bus.online_alone_requested.emit(0)
	check_equal(lines.back(), {}, "nor playing on alone")
