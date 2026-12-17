extends "res://tests/support/screenshot.gd"
## Screenshots of the perks at work in a run (meta progression MP14, docs/milestones/
## meta-progression.md, "Perks: unlocks in groups"), played by the keyboard (the Y map is read from a
## machine's own device): a hub whose meta has bought Dowsing Rod and Pocket Key; P1 sets Dowsing Rod at
## the perk satchel (the one place command) and the run begins from the circle: on its large map (a tap
## of M) every Rune Hollow of the world shows from the start, before any room near it is entered. Then a
## second run with Pocket Key set: P1's corner panel shows the key it starts with.
##
## Shots: dowsing_map (the run's large map at its start), pocket_key_panel (P1's corner panel at the
## run's start, 3x), pocket_key_screen.

const DOWSING_ROD: StringName = &"dowsing_rod"
const POCKET_KEY: StringName = &"pocket_key"


func _init() -> void:
	# The generated crypt world, not the pinned room: its map holds the Rune Hollows.
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Frames", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	input.call("join", int(input.get("KEYBOARD")))
	if not await _run_with(DOWSING_ROD):
		return
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	var full: RefCounted = hud.call("get_map_full") as RefCounted
	if not bool(full.call("is_open", 0)):
		fail("a tap of M did not open the large map")
		return
	await shot("dowsing_map")
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(30)
	flow.call("stop_run")
	await settle(10)
	if not await _run_with(POCKET_KEY):
		return
	await settle(30)
	var image: Image = await grab()
	save(image, "pocket_key_screen")
	save_crop(image, Vector2(280.0, 120.0), "pocket_key_panel", Vector2i(140, 60), 3)
	flow.call("stop_run")
	root.get_node("Frames").call(&"hold_meta", null)
	await create_timer(0.3).timeout


## Land in the hub with Dowsing Rod and Pocket Key bought, set the perk `perk` at the satchel (the one
## place command) and begin the run from the circle. False (and a failure said) when it did not start.
func _run_with(perk: StringName) -> bool:
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var meta := RunMeta.new()
	meta.set_runedust(50)
	meta.set_rank(DOWSING_ROD, 1)
	meta.set_rank(POCKET_KEY, 1)
	root.get_node("Frames").call(&"hold_meta", meta)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return false
	await settle(30)
	events.emit_signal("place_act_requested", 0, PerkBase.PLACE, perk, 0)
	await settle(3)
	var circle: Array[Node2D] = (flow.get("contents") as RoomContents).with_role(HubRules.ROLE_RUN_START)
	if circle.is_empty():
		fail("the hub stands no rune circle")
		return false
	Actor.set_place_of(flow.call("get_wizard", 0) as Node2D, circle[0].global_position + Vector2(-16.0, 10.0))
	if not await wait_for(func() -> bool: return bool(flow.call("is_stone_lit"))):
		fail("the circle did not light with the wizard in it")
		return false
	events.call("apply_command", &"run_requested", [0])
	if not await wait_for(func() -> bool: return flow.get("mode") == &"run" and flow.call("get_wizard", 0) != null, 900):
		fail("the run did not start from the circle with %s set" % perk)
		return false
	await settle(60)
	return true


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)
