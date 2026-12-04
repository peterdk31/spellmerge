extends "res://tests/support/screenshot.gd"
## Screenshots of the great rune circle (hub awakening HA3, docs/milestones/hub-awakening.md, "The
## great rune circle"), the hub's run starter, each a close crop of the circle and the whole screen:
##
## - `circle_asleep`: a dark carving in the floor, one wizard beside it;
## - `circle_waking`: woken by void (the third ring's in the awakening; here a void request), its
##   glyphs and runes lighting in a sweep from the north, its disc filling from the rim;
## - `circle_awake`: a portal of light, its tiny runes and its disc's bands turning;
## - `circle_lit`: all four wizards in it, lit, no column of light (the owner, 2026-12-04);
## - `circle_flare_1`, `_2`: a hit on the awake circle, its ring of light running out;
## - `circle_departure_1` to `_3` (each also `_screen`): A pressed, the wizards turning into beams of
##   light (the shaft growing over each), the narrow shafts stretched up, then shooting up;
## - `circle_departure_dark_screen`: the beams gone up, the screen darkening in dithered steps.

var _flow: Node = null
var _input: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var circle: Actor = _circle()
	if circle == null:
		fail("the hub stands no rune circle")
		return
	var middle: Vector2 = circle.global_position
	_place(0, middle + Vector2(-64.0, 76.0))
	await settle(30)
	if circle.state_triggers.state_id() != HubRules.ASLEEP:
		fail("the circle is not asleep at the start")
		return
	await _both(middle, "circle_asleep")
	# Woken by void, as the third ring will wake it (a request here; HA2 sends the ring).
	_events.emit_signal("prop_state_requested", circle.id, HubRules.UNLIT)
	await settle(40)
	save_crop(await grab(), on_screen(middle + Vector2(0.0, -20.0)), "circle_waking", Vector2i(84, 84), 3)
	await settle(60)
	await _both(middle, "circle_awake")
	# A hit on the awake circle: it flares and stays awake (the owner, 2026-12-03). The hit's own
	# moment, as Combat tells it, so only the look answers (a shot staged here would need an aim).
	circle.damaged.emit(0, 1.0, &"fire")
	await settle(2)
	save_crop(await grab(), on_screen(middle + Vector2(0.0, -20.0)), "circle_flare_1", Vector2i(84, 84), 3)
	await settle(4)
	save_crop(await grab(), on_screen(middle + Vector2(0.0, -20.0)), "circle_flare_2", Vector2i(84, 84), 3)
	if circle.state_triggers.state_id() != HubRules.UNLIT:
		fail("a hit changed the awake circle's state")
		return
	await settle(20)
	for seat in range(1, 4):
		_input.call("add_virtual_device", seat)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the other three did not join")
		return
	var spots: Array[Vector2] = [Vector2(-22.0, -12.0), Vector2(22.0, -12.0), Vector2(-22.0, 18.0), Vector2(22.0, 18.0)]
	for seat in 4:
		_place(seat, middle + spots[seat])
	if not await wait_for(func() -> bool: return bool(_flow.call("is_stone_lit"))):
		fail("the circle did not light with all four in it")
		return
	await settle(40)
	await _both(middle, "circle_lit")
	_events.call("apply_command", &"run_requested", [0])
	# The beams, look by look (DepartureRise: its looks, then the shoot), then the darkening, all
	# inside Departure.RISE_TICKS.
	var waits: Array[int] = [8, 16, 10]
	for i in waits.size():
		await settle(waits[i])
		var image: Image = await grab()
		save_crop(image, on_screen(middle + Vector2(0.0, -40.0)), "circle_departure_%d" % (i + 1), Vector2i(84, 84), 3)
		save(image, "circle_departure_%d_screen" % (i + 1))
	await settle(14)
	save(await grab(), "circle_departure_dark_screen")
	await settle(30)
	_flow.call("stop_run")
	await settle(3)


## A close crop of the circle and the whole screen.
func _both(middle: Vector2, shot_name: String) -> void:
	await settle()
	var image: Image = await grab()
	save_crop(image, on_screen(middle + Vector2(0.0, -20.0)), shot_name, Vector2i(84, 84), 3)
	save(image, shot_name + "_screen")


func _circle() -> Actor:
	var found: Array[Node2D] = (_flow.get("contents") as RoomContents).with_role(HubRules.ROLE_RUN_START)
	return found[0] as Actor if not found.is_empty() else null


func _place(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, at)
