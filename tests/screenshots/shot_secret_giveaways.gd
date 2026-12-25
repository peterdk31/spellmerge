extends "res://tests/support/screenshot.gd"
## What an unfound secret room shows, way by way (the owner, 2026-12-08: "The bridge to a secret room
## should not be visible when the secret has not been found"), on hand-made maps
## (tests/support/biome_maps.gd), the nave the start room, P1 well inside it:
##
## - **The nave's west doorway** with a secret room past it, cropped 3x: by a hidden bridge
##   (giveaway_bridge_door), wall to wall through a seam (giveaway_seam_door), and, the reference, the
##   same doorway leading nowhere (the rune map's west socket is free: giveaway_free_door). Apart from
##   the rock's faint cracks (the secret's own hint) the first two look as the third: a closed lip.
## - **The rune's secret room across the dark**, whole frame: pure void until found (giveaway_rune),
##   then opening (giveaway_rune_found).
## - **Each found**, whole frame: the bridge building in (giveaway_bridge_building), whole
##   (giveaway_bridge_found); the seam's wall broken (giveaway_seam_found).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## Half the crop round a doorway (layout pixels) and its zoom.
const DOOR_HALF := Vector2i(96, 112)
const DOOR_ZOOM: int = 3


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Events"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	var registry: Node = root.get_node("Registry")
	var bridge: BiomeMap = BiomeMaps.split(registry)
	bridge.room_kinds[1] = &"secret"
	if not await _door(bridge, "giveaway_bridge", true):
		return
	if not await _door(BiomeMaps.wall_secret(registry), "giveaway_seam", true):
		return
	await _door(BiomeMaps.rune_secret(registry), "giveaway_free", false)


func _begin(map: BiomeMap) -> bool:
	var flow: Node = root.get_node("Flow")
	flow.call("stop_run")
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return false
	await settle()
	return true


## The nave's west doorway on `map`, cropped, and the whole frame; `find`: its secret is through it
## (the bridge or the seam): touched found, the build shot; else the rune's room east, then found.
func _door(map: BiomeMap, prefix: String, find: bool) -> bool:
	var registry: Node = root.get_node("Registry")
	var flow: Node = root.get_node("Flow")
	if not await _begin(map):
		return false
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	var wizard := flow.call("get_wizard", 0) as Node2D
	Actor.set_place_of(wizard, west + Vector2(128.0, 80.0))
	await settle(40)
	var image: Image = await grab()
	save(image, prefix + "_whole")
	save_crop(image, on_screen(west), prefix + "_door", DOOR_HALF, DOOR_ZOOM)
	var locks: LockDoors = flow.get("locks") as LockDoors
	if find:
		EventBus.of(root).floor_touched.emit(0, locks.element_of(1), locks.rock_of(0).get_center(), 8.0, 0)
		await settle(4)
		save(await grab(), prefix + "_building")
		await settle(40)
		if not locks.is_open(1):
			fail("%s: the secret was not found" % prefix)
			return false
		image = await grab()
		save(image, prefix + "_found")
		save_crop(image, on_screen(west), prefix + "_found_door", DOOR_HALF, DOOR_ZOOM)
		return true
	# The rune's secret room across the dark east: nothing of it until found.
	var runes: SecretRunes = flow.get("runes") as SecretRunes
	var at: Vector2 = runes.spot_of(0, 0)
	Actor.set_place_of(wizard, at + Vector2(-56.0, 24.0))
	await settle(40)
	await shot("giveaway_rune")
	EventBus.of(root).floor_touched.emit(0, locks.element_of(1), at, 8.0, 0)
	await settle(3)
	await shot("giveaway_rune_opening")
	await settle(30)
	await shot("giveaway_rune_found")
	return true
