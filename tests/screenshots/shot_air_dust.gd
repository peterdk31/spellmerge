extends "res://tests/support/screenshot.gd"
## PROTOTYPE (branch shots/air-dust-web, not for merging): the hub and one run room with the air
## dust at the variant named by the environment's AIR_DUST: current, a (ring share halved) or b
## (the dust's lives halved). Saves `air_hub_<v>` and `air_room_<v>`, and prints the motes' rows
## drawn and alive (two primitives a row) as `AIRDUST:` lines.

const AirMotes := preload("res://gameplay/feel/air_motes.gd")
## Seconds the dust is let turn over before a shot.
const TURNOVER_FRAMES: int = 480


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel"]):
		return
	var v: String = OS.get_environment("AIR_DUST")
	if OS.get_environment("AIR_SHARE") != "":
		AirMotes.share_scale = float(OS.get_environment("AIR_SHARE"))
	if OS.get_environment("AIR_LIFE") != "":
		AirMotes.life_scale = float(OS.get_environment("AIR_LIFE"))
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	input.call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(TURNOVER_FRAMES)
	await shot("air_hub_%s" % v)
	_count("hub", v)
	if not flow.call("start_run", 0):
		fail("the run did not start")
		return
	await settle(TURNOVER_FRAMES)
	await shot("air_room_%s" % v)
	_count("room", v)


func _count(place: String, v: String) -> void:
	var pool: Object = root.get_node("Feel").call(&"motes")
	var regions: Object = pool.get(&"regions")
	var drawn: int = regions.call(&"rows_drawn")
	var alive: int = regions.call(&"rows_alive", float(pool.call(&"clock")))
	print("AIRDUST: %s %s rows_drawn=%d alive=%d primitives=%d chunks=%d" % [place, v, drawn, alive, drawn * 2, int(regions.call(&"chunks_shown"))])
