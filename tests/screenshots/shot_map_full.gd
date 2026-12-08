extends "res://tests/support/screenshot.gd"
## Screenshots of the map's peek and its large map (the owner, 2026-12-08: "Tap opens a full map";
## hud/panels/map_full.gd, gameplay/feel/party_map_view.gd): the split test map (the nave the start
## room, the antechamber west, the ossuary court east; tests/support/biome_maps.gd), played by the
## keyboard, every room cleared.
##
## Shots: P1 in the antechamber holding M, the small peek with its legend (map_peek); a tap of M, the
## large map in the middle of the view, the nave picked with its arrow right to the court (the
## antechamber, where P1 stands, is no room to go to), the F "Teleport" tag under it and the legend
## (map_full); the pick stepped right to the court (2 on the keyboard), its arrow now back to the nave,
## the tag inside its foot (map_full_step); the large map with nowhere to go in a fight, its one
## muted line saying so (map_full_empty).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Hud", "Events"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var bus: EventBus = EventBus.of(root)
	var hud: Node = root.get_node("Hud")
	input.call("join", int(input.get("KEYBOARD")))
	var map: BiomeMap = BiomeMaps.split(registry)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var wizard := flow.call("get_wizard", 0) as Node2D
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	Actor.set_place_of(wizard, west - Vector2(64.0, 0.0))
	await settle(30)
	# The nave and the court cleared, as after their fights: both may be gone to from the antechamber,
	# where P1 stands.
	var grid: RoomGrid = root.get_node("Projectiles").call("grid") as RoomGrid
	bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 2]), PackedVector2Array([grid.place_rect(0).get_center(), grid.place_rect(2).get_center()]))
	_key(KEY_M, true)
	await settle(40)
	await shot("map_peek")
	_key(KEY_M, false)
	await settle(30)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	var full: RefCounted = hud.call("get_map_full") as RefCounted
	if not bool(full.call("is_open", 0)):
		fail("a tap of M did not open the large map")
		return
	await shot("map_full")
	_key(KEY_2, true)
	_key(KEY_2, false)
	await settle(40)
	await shot("map_full_step")
	# A fight begun: Flow tells no room, and why.
	bus.teleport_rooms_shown.emit(0, PackedInt32Array(), PackedVector2Array())
	bus.teleport_reason_shown.emit(0, &"fight")
	await settle(60)
	await shot("map_full_empty")
	_key(KEY_E, true)
	_key(KEY_E, false)
	await settle(20)
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)
