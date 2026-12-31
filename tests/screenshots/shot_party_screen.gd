extends "res://tests/support/screenshot.gd"
## The party screen of a saved run (run saves RS6): `party_alone`, one player, one saved wizard, picked already;
## `party_joining`, of three saved wizards one picked, one player scrolling, a spot empty; `party_new`, all picked, a
## third player with a new wizard; `party_new_game`, no run in the save, one player; `party_new_game_full`, four;
## `party_friends`, the spots shared with friends' machines on the host's, and `party_friends_there` the same on a friend's.

const MenuScript := preload("res://hud/menus/main_menu/main_menu.gd")
const PartyScript := preload("res://hud/menus/party/party_screen.gd")


## A saved run of wizards on `seats`.
func _saved(seats: Array) -> SavedRun:
	var saved := SavedRun.new()
	saved.problem = ""
	for seat: int in seats:
		var wizard := KeptWizard.new()
		for at in 2:
			var staff := ItemStack.new()
			staff.kind = ItemKinds.STAFF
			staff.id = [[&"curl", &"star"], [&"moon", &"curl"], [&"crystal", &"moon"], [&"star", &"curl"]][seat][at]
			staff.number = at + 1
			wizard.staffs.append(staff)
		wizard.hands = PackedInt32Array([1, 2])
		wizard.max_health = 100.0
		wizard.health = [82.0, 100.0, 34.0, 60.0][seat]
		saved.wizards[seat] = wizard
	saved.place = "The Lost Shore"
	saved.rooms = 17
	saved.is_world = true
	return saved


func _press(input: Node, seat: int, action: StringName) -> void:
	input.call("send_virtual", seat, action, 1.0)
	await settle(3)
	input.call("send_virtual", seat, action, 0.0)
	await settle(3)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var menu := current_scene as MenuScript
	var input: Node = root.get_node("PlayerInput")
	menu._hide_lines()
	var party: PartyScript = menu.party
	party.open(_saved([0]), int(input.call("virtual_device_id", 0)))
	await settle(30)
	await shot("party_alone")
	input.call("leave", 0)
	party.open(_saved([0, 1, 2]), int(input.call("virtual_device_id", 0)))
	await settle(10)
	input.call("add_virtual_device", 1)
	await settle(10)
	await _press(input, 0, &"move_right")
	await _press(input, 0, &"accept")
	await settle(30)
	await shot("party_joining")
	await _press(input, 1, &"accept")
	party.choice.wizards[0] = null
	input.call("add_virtual_device", 2)
	await settle(30)
	await shot("party_new")
	for seat in 4:
		input.call("leave", seat)
	party.open(null, int(input.call("virtual_device_id", 0)))
	await settle(30)
	await shot("party_new_game")
	for seat in range(1, 4):
		input.call("add_virtual_device", seat)
	await settle(30)
	await shot("party_new_game_full")
	for seat in 4:
		input.call("leave", seat)
	var bus: EventBus = EventBus.of(root)
	var told: Array[PartyTold] = []
	bus.connect("online_party_told", func(now: PartyTold) -> void: told.append(now))
	party.open(_saved([0, 1, 2]), int(input.call("virtual_device_id", 0)))
	bus.emit_signal("online_party_acted", 1, 0, PartyTold.Act.JOIN, 0)
	bus.emit_signal("online_party_acted", 1, 0, PartyTold.Act.LOOK, 2)
	bus.emit_signal("online_party_acted", 1, 0, PartyTold.Act.PICK, 2)
	bus.emit_signal("online_party_acted", 2, 0, PartyTold.Act.JOIN, 0)
	bus.emit_signal("online_room_changed", &"open", "K7RMX", 840, &"")
	party._room_asked = true
	await settle(30)
	await shot("party_friends")
	var there := PartyTold.new()
	told.back().hold_for(1)
	if there.decode(told.back().encode(), told.back().build, told.back().content) != "":
		push_error("shot_party_screen: the start screen does not come across")
	party._leave()
	bus.emit_signal("online_party_shown", there)
	await settle(30)
	await shot("party_friends_there")
