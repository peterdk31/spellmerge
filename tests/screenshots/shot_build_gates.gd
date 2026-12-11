extends "res://tests/support/screenshot.gd"
## Screenshots of the band gates (open-world OW5b, docs/milestones/open-world.md, "A. Come back with
## the right build: gates"): the split test map (tests/support/biome_maps.gd: the nave the start room,
## the ossuary court east), the court a treasure room behind each gate in turn (placed by hand), its
## band across the court's bridge with its need mark in the world over it, lit (the wizard holds a card
## that meets its need).
##
## Shots, for each gate (vines, block, dark, hole): closed with its mark (gate_<gate>_closed, crop
## gate_<gate>_closed_crop) and passed, its mark gone (gate_<gate>_passed, crop): the vines burnt by a
## fire touch, the block shoved twice out of its gap (and mid-slide, gate_block_sliding_crop), the
## dark's two lamps lit, the hole crossed (the wizard in the court). Then still water's mark over its
## band (gate_water_closed, crop).
##
## Key frames of each change (crops, the redraw of 2026-12-11): the vines burning
## (gate_vines_burning_1..4_crop: the embers running, the strands charring and curling back, the ash),
## the block sliding (gate_block_sliding_1..3_crop: under way, a cell on, settling), and the lamps
## lighting (gate_dark_lighting_1..3_crop: the spark catching, the flame growing, lit).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
const CROP := Vector2i(112, 72)

## By gate: the card the wizard holds that meets its need.
const ANSWERS: Dictionary[StringName, StringName] = {
	GateRule.GATE_VINES: &"fire", GateRule.GATE_BLOCK: &"slam", GateRule.GATE_DARK: &"lightning",
	GateRule.GATE_HOLE: &"dash", GateRule.GATE_WATER: &"frost",
}


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	for gate: StringName in [GateRule.GATE_VINES, GateRule.GATE_BLOCK, GateRule.GATE_DARK, GateRule.GATE_HOLE, GateRule.GATE_WATER]:
		if not await _show(gate):
			return


func _show(gate: StringName) -> bool:
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var events: EventBus = EventBus.of(root)
	flow.call("stop_run")
	await settle(5)
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(EAST, gate, GateRule.fixed_need(gate))
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start (%s)" % gate)
		return false
	await settle()
	var wizard := flow.call("get_wizard", 0) as Actor
	wizard.inventory.add(ItemStack.of(ItemKinds.CARD, ANSWERS[gate], 1))
	var band: Rect2
	var way: Vector2
	var gates: BuildGates = flow.get("build_gates") as BuildGates
	if gate == GateRule.GATE_WATER:
		var water: WaterGates = flow.get("water_gates") as WaterGates
		if water.bands() == 0:
			fail("no water band was laid")
			return false
		band = water.band_rect(0)
	else:
		if gates.bands() == 0:
			fail("no %s band was laid" % gate)
			return false
		band = gates.band_rect(0)
		way = gates.band_way(0)
	var middle: Vector2 = band.get_center()
	var east_door: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST)
	Actor.set_place_of(wizard, east_door + Vector2(-56.0, 28.0))
	await settle(40)
	var image: Image = await grab()
	save(image, "gate_%s_closed" % gate)
	save_crop(image, on_screen(middle), "gate_%s_closed_crop" % gate, CROP)
	if gate == GateRule.GATE_WATER:
		return true
	match gate:
		GateRule.GATE_VINES:
			events.floor_touched.emit(wizard.id, &"fire", middle - way * 14.0, 6.0, 0)
			await _frames("gate_vines_burning", middle, [16, 24, 30, 30])
		GateRule.GATE_BLOCK:
			events.floor_shoved.emit(wizard.id, gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
			await settle(2)
			events.floor_shoved.emit(wizard.id, gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
			await settle(4)
			image = await grab()
			save_crop(image, on_screen(middle), "gate_block_sliding_crop", CROP)
			await _frames("gate_block_sliding", middle, [6, 14, 16])
		GateRule.GATE_DARK:
			var lamps: PackedVector2Array = gates.lamps_of(0)
			events.floor_touched.emit(wizard.id, &"lightning", lamps[0], 2.0, 0)
			events.floor_touched.emit(wizard.id, &"fire", lamps[1], 2.0, 0)
			await _frames("gate_dark_lighting", middle, [8, 18, 40])
		GateRule.GATE_HOLE:
			Actor.set_place_of(wizard, (flow.get("biome") as BiomeWorld).room_rect(EAST).get_center())
	await settle(50)
	if not (flow.get("passed_gates") as Gates).is_passed(EAST):
		fail("the %s gate was not passed" % gate)
		return false
	if gate == GateRule.GATE_HOLE:
		Actor.set_place_of(wizard, east_door + Vector2(-56.0, 28.0))
		await settle(20)
	image = await grab()
	save(image, "gate_%s_passed" % gate)
	save_crop(image, on_screen(middle), "gate_%s_passed_crop" % gate, CROP)
	return true


## Crops round `middle` after each of `waits` frames in turn, named `<shot_name>_<n>_crop` from 1.
func _frames(shot_name: String, middle: Vector2, waits: Array[int]) -> void:
	for n in waits.size():
		await settle(waits[n])
		save_crop(await grab(), on_screen(middle), "%s_%d_crop" % [shot_name, n + 1], CROP)
