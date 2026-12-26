extends "res://tests/support/screenshot.gd"
## The crypt's holes as they are played (content/edges/README.md, "A pit's shaft"; the owner,
## 2026-12-23): every room with a pit started as a run, a wizard standing south of its first pit.
##
## Shots: `crypt_hole_<id>`, one a room, the whole picture; `crypt_hole_fight`, four wizards casting
## across the pit of `FIGHT_ROOM`: shots, foes and numbers over a hole are read first.

const FIGHT_ROOM: StringName = &"arena_13"
const FIGHT_FRAMES: int = 24
## How far south of the pit's own edge the wizard stands, in px.
const BESIDE: float = 26.0

const RegistryScript := preload("res://core/registry/registry.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	settle_frames = 40
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry := root.get_node("Registry") as RegistryScript
	input.call("add_virtual_device", 0)
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.ground_shape == null or not (room.ground_shape.data as Dictionary).has("pits"):
			continue
		if not await _stand_by_the_pit(flow, registry, room):
			return
		await shot("crypt_hole_%s" % room.id)
	for index in range(1, 4):
		input.call("add_virtual_device", index)
	if not await _stand_by_the_pit(flow, registry, registry.get_resource(&"rooms", FIGHT_ROOM) as RoomBase):
		return
	for index in 4:
		input.call("send_virtual_aim", index, Vector2.UP)
		input.call("send_virtual", index, &"staff_2", 1.0)
	await settle(FIGHT_FRAMES)
	await shot("crypt_hole_fight")


## The southernmost y of the pit `pit` of a room's shape: a round one's by its radii, a drawn one's by its corners.
func _south_of(pit: Dictionary) -> float:
	if not pit.has("points"):
		return float(pit["centre"][1]) + float(pit["radii"][1])
	var south: float = -INF
	for corner: Array in pit["points"]:
		south = maxf(south, float(corner[1]))
	return south


## `room`'s run started and the wizards stood south of its first pit; false (and failed) when it is not.
func _stand_by_the_pit(flow: Node, registry: RegistryScript, room: RoomBase) -> bool:
	flow.set("run_id_to_play", pin_filled(registry, room))
	if not flow.call("start_run", 0):
		fail("the run of %s did not start" % room.id)
		return false
	await settle(5)
	var pit: Dictionary = (room.ground_shape.data as Dictionary)["pits"][0]
	var beside := Vector2(float(pit["centre"][0]), _south_of(pit) + BESIDE)
	# The room's own place in the world: where its first wizard was put, less that spawn.
	var first := flow.call("get_wizard", 0) as Actor
	var corner: Vector2 = first.position - room.places().player_spawns[0]
	for seat in 4:
		var wizard := flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.set_local_place(corner + beside + Vector2(28.0 * float(seat), 0.0))
	return true
