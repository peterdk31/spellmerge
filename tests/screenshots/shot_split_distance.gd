extends "res://tests/support/screenshot.gd"
## Where the Dynamic split starts (the owner, 2026-12-16: "the split screen camera should trigger
## much closer than it does now"; gameplay/feel/split_camera.gd, SPLIT_FIT). On the split test map
## (tests/support/biome_maps.gd), two players on this machine (virtual devices) stand side by side
## at four distances, each a step farther than the last (so the split's hysteresis never holds a
## merge back): just inside and just past the split today (704 px of the world: `split_distance_692`,
## `split_distance_716`), and just inside and past where it split until 2026-12-16 (1184 px:
## `_1172`, `_1196`; split now, one picture and split on the older code the shots compare with).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## How far apart the wizards stand in each shot (world pixels), nearest first.
const APART: Array[float] = [692.0, 716.0, 1172.0, 1196.0]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var feel: Node = root.get_node("Feel")
	feel.call("set_split_mode", SplitScreenSetting.DYNAMIC)
	var map: BiomeMap = BiomeMaps.split(registry)
	var east: Vector2 = BiomeMaps.socket_point(registry, map, 2, RoomSocket.Facing.WEST)
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	input.call("add_virtual_device", 0)
	input.call("add_virtual_device", 1)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle(30)
	var a := flow.call("get_wizard", 0) as Node2D
	var b := flow.call("get_wizard", 1) as Node2D
	if a == null or b == null:
		fail("no wizards")
		return
	var camera: Object = (feel.get("split_screen") as Object).get("camera")
	var middle: Vector2 = (west + east) * 0.5
	for apart: float in APART:
		Actor.set_place_of(a, middle - Vector2(apart * 0.5, 0.0))
		Actor.set_place_of(b, middle + Vector2(apart * 0.5, 0.0))
		await settle(150)
		print("SPLIT DISTANCE: %.0f px apart: %s" % [apart, "split" if bool(camera.get("split")) else "one picture"])
		await shot("split_distance_%d" % int(apart))
