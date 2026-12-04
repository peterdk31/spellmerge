extends "res://tests/support/screenshot.gd"
## The hub's awakening as a first party meets it (hub awakening HA5, docs/milestones/hub-awakening.md,
## "The wow, beat by beat"): four staffs land in the dark (Feel's dark turned on: it is off under
## automation), three bolts' hits on the Runekeeper, the third's flash, the reveal riding its ring and
## the island in full light. The speech box is on, as in play.
##
## Shots, the whole screen each: `hub_awakening_1_dark` (beat 2: the eyes only, the rune on its crook);
## `hub_awakening_2_hit_1` and `hub_awakening_3_hit_2` (beats 5 and 6: each ring going out, a
## shockwave with nothing behind it); `hub_awakening_2b_after_ring_1` and `hub_awakening_3b_after_ring_2`
## (each ring passed: the ground dark again, the owner's decision of 2026-12-04);
## `hub_awakening_4_flash` (beat 7: hit 3's flash at its peak); `hub_awakening_5_reveal` (the reveal
## mid-ring); `hub_awakening_6_lit` (beat 9: the island in full light, the view back); and the reveal's
## frames, `hub_awakening_reveal_00` on, every REVEAL_EVERY frames from the flash.

const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const SEATS: int = 4
## Frames after each hit before its shot, and after the shot before the next hit (each ring passed, its
## pulse settled: 0.7 s and 1.0 s; there is no cooldown, so the wait is only for the shots).
const RING_OUT: Array[int] = [16, 22]
const BETWEEN: Array[int] = [40, 52]
## The reveal's frames after the flash's peak: how many shots, how many frames apart.
const REVEAL_FRAMES: int = 10
const REVEAL_EVERY: int = 4
const TO_LIT: int = 300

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
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", SEATS - 1) != null):
		fail("the party did not join")
		return
	await settle(60)
	var keeper: Actor = _keeper()
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	save(await grab(), "hub_awakening_1_dark")
	var combat: Node = root.get_node("Combat")
	for hit in 2:
		combat.call("hit", -1, keeper, 1.0)
		await settle(RING_OUT[hit])
		save(await grab(), "hub_awakening_%d_hit_%d" % [hit + 2, hit + 1])
		await settle(BETWEEN[hit])
		save(await grab(), "hub_awakening_%db_after_ring_%d" % [hit + 2, hit + 1])
	combat.call("hit", -1, keeper, 1.0)
	var dark: Object = root.get_node("Feel").call(&"hub_dark")
	if not await wait_for(func() -> bool: return float(dark.get(&"flash")) >= HubDarkScript.FLASH_PEAK, 30):
		fail("hit 3's flash did not come")
		return
	save(await grab(), "hub_awakening_4_flash")
	for i in REVEAL_FRAMES:
		save(await grab(), "hub_awakening_reveal_%02d" % i)
		await settle(REVEAL_EVERY - 1)
		if i == 3:
			save(await grab(), "hub_awakening_5_reveal")
	await settle(TO_LIT)
	save(await grab(), "hub_awakening_6_lit")
	_flow.call("stop_run")
	await settle(3)


func _keeper() -> Actor:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null
