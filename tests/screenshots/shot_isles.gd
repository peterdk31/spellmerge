extends "res://tests/support/screenshot.gd"
## Screenshots of the islands across a gap (docs/milestones/across-the-void.md): the split test map
## (tests/support/biome_maps.gd) with a room that has one in the east, once for each kind of thing it
## holds. Shots, for each kind: warded in the fight (isle_<kind>_warded), open once cleared
## (isle_<kind>_open), the bridge half over (isle_<kind>_rising_crop) and up (isle_<kind>_bridged), each
## with a crop of the island; and the open island in each other room that has one (isle_in_<room>).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
const CROP := Vector2i(300, 220)
## By kind, the room it is shown in; then the rest of the rooms, a chest in each.
const SHOWN: Dictionary[StringName, StringName] = {&"chest": &"arena_08", &"shop": &"arena_09", &"pedestal": &"arena_07"}
const REST: Array[StringName] = [&"arena_17", &"grave_neck", &"grave_corner"]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	for kind: StringName in SHOWN:
		if not await _show(SHOWN[kind], kind, "isle_%s" % kind):
			return
	for room: StringName in REST:
		if not await _show(room, &"chest", "isle_in_%s" % room, false):
			return


func _show(room: StringName, kind: StringName, name: String, every_stage: bool = true) -> bool:
	var flow: Node = root.get_node("Flow")
	flow.call("stop_run")
	await settle(5)
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, room] as Array[StringName])
	if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.of([&"ember_imp"] as Array[StringName])] as Array[RoomFight]):
		fail("the biome did not start (%s)" % room)
		return false
	var isles: Isles = flow.get("isles") as Isles
	if isles.isles() == 0:
		fail("no island in %s" % room)
		return false
	isles.kinds[0] = kind
	isles.tell_all()
	await settle()
	var wizard := flow.call("get_wizard", 0) as Actor
	var area: Rect2 = isles.area_of(0)
	var middle: Vector2 = isles.area_of(0).get_center()
	# Past the bridge's far end, in the room.
	var bridge: Rect2 = isles.bridge_of(0)
	var out: Vector2 = (bridge.get_center() - isles.plate_of(0)).sign() * (Vector2(1.0, 0.0) if bridge.size.x >= bridge.size.y else Vector2(0.0, 1.0))
	Actor.set_place_of(wizard, bridge.get_center() + out * 72.0)
	wizard.health.hold(true)
	await settle(70)
	var image: Image = await grab()
	if every_stage:
		save(image, "%s_warded" % name)
		save_crop(image, on_screen(middle), "%s_warded_crop" % name, CROP)
	for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
		(foe as Actor).die(-1)
	await settle(80)
	image = await grab()
	save(image, "%s_open" % name)
	save_crop(image, on_screen(middle), "%s_open_crop" % name, CROP)
	if not every_stage:
		return true
	Actor.set_place_of(wizard, isles.plate_of(0))
	await settle(24)
	save_crop(await grab(), on_screen(area.get_center()), "%s_rising_crop" % name, CROP)
	await settle(60)
	image = await grab()
	save(image, "%s_bridged" % name)
	save_crop(image, on_screen(middle), "%s_bridged_crop" % name, CROP)
	return true
