extends "res://tests/support/screenshot.gd"
## Screenshots of the performance overlay (hud/menus/dev/perf_overlay.gd; the owner, 2026-12-14), in
## a run, P1 alone: F3 pressed, the readout after a second and every part drawn (perf_overlay); then
## the light pass (1) and the motes (4) switched off (perf_overlay_parts_off). The numbers are this
## machine's (a software renderer under the virtual display), not the owner's.

## Frames waited for a readout (over a second, at the fixed 60 a second).
const READOUT_FRAMES: int = 75


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the run did not start with a wizard")
		return
	await settle(30)
	var overlay: Node = root.get_node("Hud/PerfOverlay")
	if overlay == null or not bool(overlay.call("press", KEY_F3)):
		fail("the performance overlay did not take F3")
		return
	await settle(READOUT_FRAMES)
	await shot("perf_overlay")
	overlay.call("press", KEY_1)
	overlay.call("press", KEY_4)
	await settle(READOUT_FRAMES)
	await shot("perf_overlay_parts_off")
	overlay.call("press", KEY_BACKSPACE)
	overlay.call("press", KEY_F3)
	flow.call("stop_run")
	await create_timer(0.3).timeout
