extends "res://tests/support/screenshot.gd"
## The code others join a party by (docs/milestones/online-runs.md, step 1c): the pause menu's Online page in the hub
## with nobody else in yet (`online_pause`), with a friend's players in, in a run (`online_pause_run`), its code run out
## (`online_pause_gone`), no
## server to be had (`online_pause_no_server`), the main page with its row (`online_pause_row`), and the start screen before it is asked for
## (`online_start`), with the code (`online_start_code`) and with no server to be had (`online_start_gone`).

const PauseScript := preload("res://hud/menus/pause/pause_menu.gd")
const MenuScript := preload("res://hud/menus/main_menu/main_menu.gd")
const EventsScript := preload("res://core/events/events.gd")

var _events: EventsScript = null


func _room(state: StringName, left_s: int = 900, reason: StringName = &"") -> void:
	_events.online_room_changed.emit(state, "K7RMX" if state == EventsScript.ROOM_OPEN else "", left_s, reason)
	await settle(30)


func take() -> void:
	_events = EventBus.of(root)
	# No room server is asked: the pictures say on the bus what the network would.
	for asked: Signal in [_events.online_open_requested, _events.online_code_requested, _events.online_close_requested]:
		for heard: Dictionary in asked.get_connections():
			asked.disconnect(heard["callable"])
	var input: Node = root.get_node("PlayerInput")
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var menu := current_scene as MenuScript
	menu._hide_lines()
	menu.party.open(null, int(input.call("virtual_device_id", 0)))
	await settle(30)
	await shot("online_start")
	tap(0, &"extra")
	await settle(10)
	await _room(EventsScript.ROOM_OPEN)
	await shot("online_start_code")
	await _room(EventsScript.ROOM_GONE, -1, OnlineWhy.NO_SERVER)
	await shot("online_start_gone")
	await _room(EventsScript.ROOM_SHUT)
	menu.queue_free()
	_events.hub_requested.emit(0)
	var flow: Node = root.get_node("Flow")
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(90)
	var pause_menu := root.get_node("Hud").call("get_pause_menu") as PauseScript
	tap(0, &"pause")
	await settle(20)
	await shot("online_pause_row")
	root.get_node("UIFocus").call("focus", 0, pause_menu.button("Online"))
	tap(0, &"accept")
	await settle(10)
	await _room(EventsScript.ROOM_OPEN)
	await shot("online_pause")
	input.call("add_virtual_device", 1)
	input.call("add_virtual_device", 2)
	pause_menu._in_run = true
	pause_menu.refresh()
	await _room(EventsScript.ROOM_OPEN, 200)
	await shot("online_pause_run")
	pause_menu._in_run = false
	pause_menu.refresh()
	await _room(EventsScript.ROOM_GONE, -1, OnlineWhy.CODE_RAN_OUT)
	await shot("online_pause_gone")
	await _room(EventsScript.ROOM_GONE, -1, OnlineWhy.NO_SERVER)
	await shot("online_pause_no_server")
