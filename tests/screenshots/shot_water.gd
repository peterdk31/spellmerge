extends "res://tests/support/screenshot.gd"
## Screenshots of still water (open-world OW5, docs/milestones/open-world.md, "Still water"): the split
## test map (tests/support/biome_maps.gd: the nave the start room, the ossuary court east), the court a
## treasure room behind a water gate (placed by hand), its band of still water across its bridge.
##
## Shots: the water gate's band, open water (water_open, crop water_open_crop); the Y map open with its
## need mark, lit as the wizard holds frost (water_map, crop); a frost touch on the band mid-freeze, its
## stepped frames from the touch outward (water_freezing, crop); frozen (water_frozen, crop) and the
## wizard walking out over the ice (water_walked, crop); lightning along the ice and water
## (water_arc, crop); the Y map with the mark gone once frozen (water_map_passed, crop).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var events: EventBus = EventBus.of(root)
	input.call("join", int(input.get("KEYBOARD")))
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(EAST, GateRule.GATE_WATER, GateRule.NEED_FROST)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var wizard := flow.call("get_wizard", 0) as Actor
	var gates: WaterGates = flow.get("water_gates") as WaterGates
	if gates.bands() == 0:
		fail("no water gate was laid")
		return
	var band: Rect2 = gates.band_rect(0)
	var middle: Vector2 = band.get_center()
	var east_door: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST)
	Actor.set_place_of(wizard, east_door + Vector2(-64.0, 24.0))
	await settle(30)
	var image: Image = await grab()
	save(image, "water_open")
	save_crop(image, on_screen(middle), "water_open_crop", Vector2i(80, 56))
	wizard.inventory.add(ItemStack.of(ItemKinds.CARD, &"frost", 1))
	var feel: Node = root.get_node("Feel")
	var party_map: Node = feel.call("party_map")
	party_map.set("peek_after", 0.0)
	_hold_map(input, true)
	await settle(30)
	image = await grab()
	save(image, "water_map")
	save_crop(image, _map_middle(party_map), "water_map_crop", Vector2i(140, 64), 3)
	_hold_map(input, false)
	await settle(10)
	events.floor_touched.emit(wizard.id, &"frost", middle, 16.0, 0)
	await settle(9)
	image = await grab()
	save(image, "water_freezing")
	save_crop(image, on_screen(middle), "water_freezing_crop", Vector2i(80, 56))
	await settle(40)
	image = await grab()
	save(image, "water_frozen")
	save_crop(image, on_screen(middle), "water_frozen_crop", Vector2i(80, 56))
	Actor.set_place_of(wizard, middle)
	await settle(10)
	image = await grab()
	save(image, "water_walked")
	save_crop(image, on_screen(middle), "water_walked_crop", Vector2i(80, 56))
	Actor.set_place_of(wizard, east_door + Vector2(-64.0, 24.0))
	await settle(5)
	events.floor_touched.emit(wizard.id, &"lightning", middle + Vector2(0.0, 28.0), 4.0, 0)
	await settle(3)
	if int((feel.call("water_looks") as Node).call("arcs")) == 0:
		fail("no arc along the water was heard")
		return
	image = await grab()
	save(image, "water_arc")
	save_crop(image, on_screen(middle), "water_arc_crop", Vector2i(80, 56))
	if not (flow.get("passed_gates") as Gates).is_passed(EAST):
		fail("the frozen water gate was not passed")
		return
	await settle(20)
	_hold_map(input, true)
	await settle(30)
	image = await grab()
	save(image, "water_map_passed")
	save_crop(image, _map_middle(party_map), "water_map_passed_crop", Vector2i(140, 64), 3)


func _hold_map(input: Node, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = down
	input.call("handle_event", press)


## The middle of seat 0's open map frame, on the screen.
func _map_middle(party_map: Node) -> Vector2:
	var frame: Rect2i = party_map.call(&"frame_of", 0)
	var by: float = (party_map as CanvasLayer).transform.get_scale().x
	return Vector2(frame.get_center()) * by
