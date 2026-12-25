extends "res://tests/support/screenshot.gd"
## The islands' gaps as they are played (content/edges/README.md, "A pit's shaft";
## docs/milestones/across-the-void.md): every room with an island started as a run, a wizard on the
## room's side of its gap, by where its bridge comes.
##
## Shots: `island_gap_<id>`, one a room, the whole picture.

const RegistryScript := preload("res://core/registry/registry.gd")
## How far from the gap's middle the wizard stands, away from the island, in px.
const BESIDE: float = 70.0


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	settle_frames = 40
	var flow: Node = root.get_node("Flow")
	var registry := root.get_node("Registry") as RegistryScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or not room.places().zone(IsleKind.ZONE_ISLE).has_area():
			continue
		flow.set("run_id_to_play", PinnedRun.pin(registry, room))
		if not flow.call("start_run", 0):
			fail("the run of %s did not start" % room.id)
			return
		await settle(5)
		var wizard := flow.call("get_wizard", 0) as Actor
		# The room's own place in the world: where its first wizard was put, less that spawn.
		var corner: Vector2 = wizard.position - room.places().player_spawns[0]
		var bridge: Vector2 = room.places().zone(IsleKind.ZONE_BRIDGE).get_center()
		var away: Vector2 = (bridge - room.places().zone(IsleKind.ZONE_ISLE).get_center()).normalized()
		wizard.set_local_place(corner + bridge + away * BESIDE)
		await shot("island_gap_%s" % room.id)
