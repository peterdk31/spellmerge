extends "res://tests/support/screenshot.gd"
## The loading screen before the first room (owner, 2026-10-29), half way through compiling the
## shaders: `loading_half`. The load is held still, so the shot does not depend on the frame
## rate. The shaders are not compiled first (`warm_first`), or there would be no load to show.
## Then the party's departure's cover (`run_departure_changed`; the owner, 2026-12-04: the screen
## darkens, no longer the loading screen): the hub half way to black in a whole-pixel dither
## (`departure_dark_half`), black (`departure_dark`), and the loading screen down over the black
## while the next world is built (`departure_loading`: "Loading", no bar), then the world built and
## its first looks drawn behind it, the bar's last part half filled (`departure_world_looks`; the owner,
## 2026-12-15: "keep the bar moving: its last part fills as the waiting looks drain"). Its frames are
## stepped by hand, so the shots do not depend on the frame rate either.


const DarkScript := preload("res://hud/panels/loading/departure_dark.gd")


func _init() -> void:
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Loading"]):
		return
	var flow: Node = root.get_node("Flow")
	flow.set("loading_enabled", true)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("play_requested", 0)
	var loading: Node = root.get_node("Loading")
	if not bool(loading.call("is_loading")):
		fail("the loading did not start")
		return
	loading.set_process(false)
	while true:
		loading.call("step")
		var now: Vector2i = loading.call("progress")
		if now.y > 0 and now.x >= now.y / 2:
			break
	# The bar drawn caught up with the load (it eases toward it).
	var veil: Node = root.get_node("Hud/Root/Loading")
	veil.set_process(false)
	for i in 120:
		veil.call("advance")
	veil.set_process(false)
	await shot("loading_half")
	veil.set_process(true)
	loading.set_process(true)
	if not await wait_for(func() -> bool: return not bool(loading.call("is_loading")), 2000):
		fail("the loading did not end")
		return
	await _departing(flow)


func _departing(flow: Node) -> void:
	flow.call("stop_run")
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null, 600):
		fail("the hub did not start after the load")
		return
	await wait_for(func() -> bool: return not bool(root.get_node("Hud/Root/Loading").get("visible")))
	var screen: Node = root.get_node("Hud/Root/DepartureDark")
	var room: RoomBase = root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase
	Actor.set_place_of(flow.call("get_wizard", 0) as Node2D, HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).get_center())
	await settle()
	# Only the HUD hears it: the shot is of the darkening, and the hub stays as it is under it.
	EventBus.of(root).emit_signal("run_departure_changed", true)
	screen.set_process(false)
	for i in DarkScript.STEPS / 2:
		screen.call("advance")
	screen.set_process(false)
	await shot("departure_dark_half")
	var loading_screen: Node = root.get_node("Hud/Root/Loading")
	while not bool(screen.call("is_black")):
		screen.call("advance")
	screen.set_process(false)
	# Black: the loading screen follows (the next world is built under it), held still for the shot.
	loading_screen.set_process(false)
	await shot("departure_dark")
	while not bool(loading_screen.call("is_down")):
		loading_screen.call("advance")
	loading_screen.set_process(false)
	await shot("departure_loading")
	# The world stands and waits for its screen; half its first looks are drawn (only the HUD hears it).
	var bus: EventBus = EventBus.of(root)
	bus.emit_signal("view_settling_changed", true)
	bus.emit_signal("world_waiting_changed", true)
	bus.emit_signal("view_settle_progressed", 1, 2)
	for i in 120:
		loading_screen.call("advance")
	loading_screen.set_process(false)
	await shot("departure_world_looks")
	bus.emit_signal("view_settling_changed", false)
	bus.emit_signal("world_waiting_changed", false)
	EventBus.of(root).emit_signal("run_departure_changed", false)
	loading_screen.set_process(true)
	screen.set_process(true)
