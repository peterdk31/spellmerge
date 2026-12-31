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
	_until(func() -> bool: return _is_in(friend), "back")
	_steps(10)
	check_equal([(_machines[0].play.session as NetHost).guests.size(), _seats_of(friend)], [1, 0b0010], "one machine, on its seat")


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
