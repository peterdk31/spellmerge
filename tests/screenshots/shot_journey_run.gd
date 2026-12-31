extends "res://tests/support/screenshot.gd"
## The journey in the game itself: a chamber run set out for from the hub with the loads and the waits a player has, then
## the stop before its second place. It prints when each thing happened, and takes a few pictures of each.
## `-- --style=painting|ink`.

const LoadWatchScript := preload("res://bench/load_watch.gd")
const EventsScript := preload("res://core/events/events.gd")
const LONG: int = 3600

var _frame: int = 0


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	var style: StringName = &"painting"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--style="):
			style = StringName(argument.get_slice("=", 1))
	var flow: Node = root.get_node("Flow")
	var events: EventsScript = root.get_node("Events").get("bus")
	flow.set(&"loading_enabled", true)
	SessionRules.machine().screen_waits = 1
	root.get_node("PlayerInput").call("join", int(root.get_node("PlayerInput").get("KEYBOARD")))
	root.get_node("PlayerInput").call("add_virtual_device", 1)
	var screen: JourneyScreen = root.find_child("Journey", true, false) as JourneyScreen
	if screen == null:
		fail("no journey in the HUD")
		return
	screen.enabled = true
	screen.settings = SettingsFile.new("user://shot_journey_settings.cfg")
	screen.settings.set_setting(JourneyStyles.PIN_KEY, String(style))
	events.journey_opened.connect(func(_places: Array[StringName], from: int, to: int, _fresh: bool, staffs: Array[StringName]) -> void: _say("opened %d to %d %s" % [from, to, staffs]))
	events.journey_closed.connect(func() -> void: _say("closed"))
	events.world_waiting_changed.connect(func(waiting: bool) -> void: _say("world waits" if waiting else "world goes"))
	events.hub_requested.emit(0)
	for frame in 240:
		await process_frame
	# The second player's wizard takes the moon staff along, so that the two are told apart.
	var worn: PlayerLoadout = PlayerLoadout.new()
	worn.add_staff(0, &"moon", [] as Array[StringName])
	worn.set_hands(PackedInt32Array([0]))
	var second := flow.call("get_wizard", 1) as Actor
	var bag: Inventory = HubBag.inventory_of(second)
	if bag != null:
		bag.take_loadout(worn, root.get_node("Registry"))
	flow.set(&"run_id_to_play", &"chambers")
	LoadWatchScript.depart_for_run(flow, root.get_node("Frames"), 7, true)
	await _watch(screen, "start_%s" % style)
	var map: BiomeMap = (flow.get("biome") as Object).get("map")
	var next: int = 0
	while next < map.rooms() and map.biome_of(next) == 0:
		next += 1
	(flow.get("journey") as JourneyHold).begin(map, next - 1, next, Sim.found(flow))
	await _watch(screen, "next_%s" % style)


## Follows the screen from when it shows until it is gone, a picture as each phase has stood a while.
func _watch(screen: JourneyScreen, label: String) -> void:
	var phase: int = -1
	var since: int = 0
	var seen: bool = false
	for frame in LONG:
		await process_frame
		_frame += 1
		if screen.phase != phase:
			phase = screen.phase
			since = 0
			_say("%s: %s" % [label, JourneyScreen.Phase.keys()[phase]])
		since += 1
		seen = seen or screen.is_showing()
		if phase == JourneyScreen.Phase.SHOWN and since == 1:
			for staff in screen.view.staffs:
				_say("seat %d brings %s" % [staff.seat, staff.base.id if staff.base != null else &"nothing"])
		if phase == JourneyScreen.Phase.SHOWN and since in [40, 200]:
			await shot("journey_run_%s_%d" % [label, since])
		if seen and not screen.is_showing():
			await shot("journey_run_%s_after" % label)
			return
	fail("%s: it never came to an end" % label)


func _say(what: String) -> void:
	print("JOURNEY %d: %s" % [_frame, what])
