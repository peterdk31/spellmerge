extends "res://tests/support/screenshot.gd"
## Three fast hits on the Runekeeper (the owner's playtest, 2026-12-04: no cooldown between the hits,
## docs/milestones/hub-awakening.md, "The awakening: three hits, three pulses"): three bolts' hits
## FAST_GAP frames apart, so ring 1 and ring 2 are still going out as ring 3 starts; each ring drawn in
## its own look, the reveal riding ring 3's own front. Feel's dark is on (it is off under automation),
## and the speech box, as in play.
##
## Shots, the whole screen each: `hub_fast_hits_1_rings` (the three rings out together, the reveal
## just begun) and `hub_fast_hits_2_reveal` (mid-reveal, ring 3 past the rings before it).

const SEATS: int = 2
## Frames between the hits, and after the third before each shot.
const FAST_GAP: int = 4
const RINGS_AT: int = 10
const REVEAL_AT: int = 20

var _flow: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat", "Feel"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	(root.get_node("Hud").call(&"get_speech_box") as Object).set(&"enabled", true)
	(root.get_node("Feel").call(&"hub_dark") as Object).set(&"enabled", true)
	for seat in SEATS:
		input.call("add_virtual_device", seat)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", SEATS - 1) != null):
		fail("the hub did not start")
		return
	await settle(60)
	var keeper: Actor = _keeper()
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	var combat: Node = root.get_node("Combat")
	for hit in 3:
		combat.call("hit", -1, keeper, 1.0)
		if hit < 2:
			await settle(FAST_GAP)
	await settle(RINGS_AT)
	save(await grab(), "hub_fast_hits_1_rings")
	await settle(REVEAL_AT - RINGS_AT)
	save(await grab(), "hub_fast_hits_2_reveal")
	_flow.call("stop_run")
	await settle(3)


func _keeper() -> Actor:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null
