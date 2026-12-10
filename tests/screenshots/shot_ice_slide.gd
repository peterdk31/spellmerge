extends "res://tests/support/screenshot.gd"
## Screenshots of a wizard sliding on ice (open-world OW5b, docs/milestones/open-world.md, "Still
## water": walked on and slid on; `Mover.ICE_GRIP`): the split test map's court behind a water gate
## (tests/support/biome_maps.gd), its band frozen by a frost touch, the wizard set on the ice walking
## along it, then let go: it glides on, slowing. Frames: ice_slide_1 to ice_slide_4 (crops), a few
## ticks apart from the moment it is let go.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
const CROP := Vector2i(112, 72)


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
	for x in range(int(band.position.x) + 4, int(band.end.x), 8):
		for y in range(int(band.position.y) + 4, int(band.end.y), 8):
			events.floor_touched.emit(wizard.id, &"frost", Vector2(x, y), 4.0, 0)
	await settle(50)
	var grid: RoomGrid = (root.get_node("Projectiles").call(&"grid")) as RoomGrid
	var start := Vector2(band.get_center().x, band.position.y + 12.0)
	Actor.set_place_of(wizard, start)
	await settle(2)
	if not grid.is_ice_at(wizard.place()):
		fail("the wizard does not stand on ice")
		return
	# Walk down the ice (S held) for a while, then let go.
	_key(input, KEY_S, true)
	await settle(24)
	_key(input, KEY_S, false)
	if wizard.mover.slide.length() < 1.0:
		fail("no momentum on the ice")
		return
	for frame in 4:
		await settle(4)
		var image: Image = await grab()
		save_crop(image, on_screen(band.get_center()), "ice_slide_%d" % (frame + 1), CROP)
	if wizard.place().y <= start.y + 8.0:
		fail("the wizard did not slide")


func _key(input: Node, key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	input.call("handle_event", press)
