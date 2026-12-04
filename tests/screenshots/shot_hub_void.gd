extends "res://tests/support/screenshot.gd"
## The hub's deep void (hub awakening HA6, docs/milestones/hub-awakening.md, "The void"): the real hub
## woken by three hits on the Runekeeper with Feel's dark on, its four layers (far stars, the colossal
## rings and their glyphs, the far debris, the near motes) hidden in the dark and kindled by the reveal,
## and the seats' crystals on the altar.
##
## Shots: `hub_void_1_reveal` and `hub_void_1_reveal_past` (the reveal reaching the north coast, then
## past the east and west ones as the view pulls out: the void's motes kindling behind its front, the
## dark still ahead); `hub_void_2_overview` (the whole island lit against the void, as the
## pulled-out view shows it past the reveal); `hub_void_3_lit` (the island lit at a player's view, as
## mockup c); `hub_void_4_edge_a` and `hub_void_4_edge_b` (the north-west coast close up from two places of
## the camera, the same part of the screen: each layer moved by its own share); `hub_void_5_altar` (the seats' crystals, two seats
## taken); `hub_void_6_drift_view` (the void north-west of the island) and `hub_void_drift_00` on, a crop of the void every DRIFT_EVERY frames (the glyphs' steps,
## the debris' bob, the motes rising).

const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const RING_OUT: Array[int] = [16, 22]
const BETWEEN: Array[int] = [40, 52]
const TO_REST: int = 260
## The reveal's front for its shot: past the north coast, short of the east and west ones.
const REVEAL_AT: float = 380.0
## And past the east and west coasts, the view pulling out.
const REVEAL_PAST: float = 560.0
const DRIFT_SHOTS: int = 10
const DRIFT_EVERY: int = 20
## Where the staffs stand to look at the north-west coast from two places, and the middle of the
## void the close-ups show.
const EDGE_A: Vector2 = Vector2(560.0, 350.0)
const EDGE_B: Vector2 = Vector2(680.0, 340.0)
const EDGE_AT: Vector2 = Vector2(420.0, 330.0)
## Where the staffs stand for the drift's frames, and the middle of the void the frames show.
const DRIFT_FROM: Vector2 = Vector2(560.0, 340.0)
const DRIFT_AT: Vector2 = Vector2(405.0, 370.0)

var _flow: Node = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Combat", "Feel"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var dark: Object = root.get_node("Feel").call(&"hub_dark")
	dark.set(&"enabled", true)
	input.call("add_virtual_device", 0)
	input.call("add_virtual_device", 1)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(60)
	var keeper: Actor = _keeper()
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	var combat: Node = root.get_node("Combat")
	for hit in 2:
		combat.call("hit", -1, keeper, 1.0)
		await settle(RING_OUT[hit] + BETWEEN[hit])
	combat.call("hit", -1, keeper, 1.0)
	if not await wait_for(func() -> bool: return float(dark.get(&"front")) >= REVEAL_AT, 180):
		fail("the reveal never reached the coast")
		return
	save(await grab(), "hub_void_1_reveal")
	if not await wait_for(func() -> bool: return float(dark.get(&"front")) >= REVEAL_PAST, 120):
		fail("the reveal never passed the coast")
		return
	save(await grab(), "hub_void_1_reveal_past")
	if not await wait_for(func() -> bool: return int(dark.get(&"mode")) == HubDarkScript.Mode.LIT, 240):
		fail("the reveal never ended")
		return
	await settle(10)
	save(await grab(), "hub_void_2_overview")
	await settle(TO_REST)
	save(await grab(), "hub_void_3_lit")
	_place_both(EDGE_A)
	await settle(120)
	var image: Image = await grab()
	save(image, "hub_void_4_edge_a")
	save_crop(image, on_screen(EDGE_AT), "hub_void_4_edge_a_crop", Vector2i(200, 120), 2)
	_place_both(EDGE_B)
	await settle(120)
	image = await grab()
	save(image, "hub_void_4_edge_b")
	save_crop(image, on_screen(EDGE_AT), "hub_void_4_edge_b_crop", Vector2i(200, 120), 2)
	var seats: Object = root.get_node("Feel").call(&"altar_seats")
	_place_both(seats.call(&"foot_of", 0) + Vector2(-40.0, -10.0))
	await settle(120)
	image = await grab()
	save(image, "hub_void_5_altar")
	save_crop(image, on_screen(seats.call(&"foot_of", 1) + Vector2(9.0, -24.0)), "hub_void_5_altar_crop", Vector2i(80, 48), 4)
	_place_both(DRIFT_FROM)
	await settle(120)
	save(await grab(), "hub_void_6_drift_view")
	for i in DRIFT_SHOTS:
		image = await grab()
		save_crop(image, on_screen(DRIFT_AT), "hub_void_drift_%02d" % i, Vector2i(210, 160), 2)
		await settle(DRIFT_EVERY - 1)
	_flow.call("stop_run")
	await settle(3)


## Both staffs at `at`, side by side (the camera holds the party).
func _place_both(at: Vector2) -> void:
	for seat in 2:
		var wizard: Actor = _flow.call("get_wizard", seat)
		if wizard != null:
			Actor.set_place_of(wizard, at + Vector2(16.0 * seat, 0.0))


func _keeper() -> Actor:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null
