extends "res://tests/support/screenshot.gd"
## The crypt's floors as they are played (content/grounds/README.md, "Marks"; the owner, 2026-12-23):
## six rooms started as a run, a wizard in each at its spot, or by the inlay where the room has one.
##
## Shots: `crypt_floor_<id>`, one a room, the whole picture; `crypt_floor_fight`, four wizards casting
## over the inlay of `FIGHT_ROOM`: the floor stays behind the shots.

const ROOMS: Dictionary[StringName, Vector2] = {
	&"arena_01": Vector2(330.0, 250.0), &"arena_06": Vector2(360.0, 330.0), &"arena_12": Vector2(350.0, 340.0),
	&"arena_17": Vector2(210.0, 270.0), &"arena_18": Vector2(480.0, 250.0), &"crypt_lair": Vector2(300.0, 270.0),
}
const FIGHT_ROOM: StringName = &"arena_18"
const FIGHT_FRAMES: int = 24

const RegistryScript := preload("res://core/registry/registry.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	settle_frames = 40
	var input: Node = root.get_node("PlayerInput")
	input.call("add_virtual_device", 0)
	for id: StringName in ROOMS:
		if not await _stand_in(id):
			return
		await shot("crypt_floor_%s" % id)
	for index in range(1, 4):
		input.call("add_virtual_device", index)
	if not await _stand_in(FIGHT_ROOM):
		return
	for index in 4:
		input.call("send_virtual_aim", index, Vector2.UP)
		input.call("send_virtual", index, &"staff_2", 1.0)
	await settle(FIGHT_FRAMES)
	await shot("crypt_floor_fight")


## The room's run started and the wizards stood in it; false (and failed) when it is not.
func _stand_in(id: StringName) -> bool:
	var flow: Node = root.get_node("Flow")
	var registry := root.get_node("Registry") as RegistryScript
	var room := registry.get_resource(&"rooms", id) as RoomBase
	flow.set("run_id_to_play", PinnedRun.pin(registry, room))
	if not flow.call("start_run", 0):
		fail("the run of %s did not start" % id)
		return false
	await settle(5)
	# The room's own place in the world: where its first wizard was put, less that spawn.
	var first := flow.call("get_wizard", 0) as Actor
	var corner: Vector2 = first.position - room.places().player_spawns[0]
	for seat in 4:
		var wizard := flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.set_local_place(corner + ROOMS[id] + Vector2(28.0 * float(seat), 0.0))
	return true
