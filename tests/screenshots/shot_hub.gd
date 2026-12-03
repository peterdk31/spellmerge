extends "res://tests/support/screenshot.gd"
## Screenshots of the hub (docs/milestones/online-lobby.md, L1), the island in the void that the
## main menu's Play goes to.
##
## Shots: one player just arrived on the landing (the rune circle asleep, the stone line counting); a
## close look at the landing (hub awakening HA4: the Runekeeper in its middle, the four spawns south of
## it, the great rune circle a step south, the places' rune rings painted dim on the black ground,
## hub_landing at 2x); the same player by the
## island's south-west edge, its rim of embers rising off it; the same player after the cheat code
## (hub awakening HA-C: the hub shows no rack and no prop yard, the code gives every premade staff),
## its inventory open on the staff bag (hub_cheat_staffs); two players in the rune circle (the hub's
## run starter, hub awakening HA3) and two out of it; all four in it lit ("A starts the run"), the
## column of light rising; the whole island from
## above (hub rework HR2; the small, bare island of hub awakening HA4), at rest on arrival
## (`hub_island_rest`) and lit at the end (`hub_island`), each at half size and alone at full size
## (`_close`).

const STEP_FRAMES := 3

var _input: Node = null
var _flow: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle()
	await shot("hub_arrived")
	# The landing (hub awakening HA4): the Runekeeper, the spawns and the circle, a step apart.
	await snap(Vector2(800.0, 478.0), "hub_landing", Vector2i(200, 112), 2)
	# The whole island at rest (hub awakening HA4): asleep, nobody in the circle.
	await _island("hub_island_rest")
	# The island's edge (the rim of motes, "A, mixed elements"): standing by its south-west corner
	# after three seconds of embers.
	_place(0, Vector2(480.0, 650.0))
	await create_timer(3.0).timeout
	await shot("hub_edge")
	# The cheat code (hub awakening HA-C): every premade staff in P1's staff bag, shown in its inventory.
	_place(0, room_spawn())
	events.emit_signal("all_cards_requested", 0)
	await settle(4)
	if not await _show_staff_bag(0):
		return
	await shot("hub_cheat_staffs")
	tap(0, &"back")
	tap(0, &"inventory")
	await settle(8)
	for index in range(1, 4):
		_input.call("add_virtual_device", index)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the other three did not join")
		return
	var stone: Rect2 = _stone()
	_place(0, stone.get_center() + Vector2(-20.0, -14.0))
	_place(1, stone.get_center() + Vector2(20.0, 10.0))
	await settle()
	if bool(_flow.call("is_stone_lit")):
		fail("the stone is lit with two of four on it")
		return
	await shot("hub_two_of_four")
	_place(2, stone.get_center() + Vector2(-20.0, 16.0))
	_place(3, stone.get_center() + Vector2(22.0, -16.0))
	if not await wait_for(func() -> bool: return bool(_flow.call("is_stone_lit"))):
		fail("the stone did not light with all four on it")
		return
	await settle(8)
	await shot("hub_circle_lit")
	# The whole island lit (hub rework HR2), as at rest above.
	await _island("hub_island")
	_flow.call("stop_run")
	await settle(STEP_FRAMES)


## The whole island (hub rework HR2): its coast, rock face and motes, through a view of the shot's own
## on the same world (Feel's party camera drives only the screen's camera, and never shows more than
## the room at zoom 0.5): `<shot_name>` at half size, and `<shot_name>_close` the island alone (its
## floor's used part and a margin of void) at full size (hub awakening HA4).
func _island(shot_name: String) -> void:
	var size: Vector2 = _room().places().size
	var whole := SubViewport.new()
	whole.size = Vector2i(size)
	whole.world_2d = root.get_viewport().world_2d
	whole.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera2D.new()
	lens.position = size * 0.5
	whole.add_child(lens)
	root.add_child(whole)
	lens.make_current()
	await settle(30)
	await frame_drawn()
	var island: Image = whole.get_texture().get_image()
	var layout: Node = _room().scene.instantiate()
	var used: Rect2i = (layout.get_node("Floor") as Sprite2D).texture.get_image().get_used_rect()
	layout.free()
	save(island.get_region(used.grow(48).intersection(Rect2i(Vector2i.ZERO, island.get_size()))), shot_name + "_close")
	island.resize(int(size.x * 0.5), int(size.y * 0.5), Image.INTERPOLATE_BILINEAR)
	save(island, shot_name)
	whole.queue_free()
	await settle(2)


func _room() -> RoomBase:
	return root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase


func room_spawn() -> Vector2:
	return _room().places().player_spawns[0]


func _stone() -> Rect2:
	var room: RoomBase = root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase
	return HubRules.area_of(room.places(), HubRules.ROLE_RUN_START)


func _place(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, at)


## Open seat `seat`'s inventory and enter its staff bag (its right stick at the bag, then A), as
## tests/screenshots/shot_inventory.gd does; false (and failed) when it did not open.
func _show_staff_bag(seat: int) -> bool:
	var hud: Node = root.get_node("Hud")
	tap(seat, &"inventory")
	if not await wait_for(func() -> bool: return hud.call("get_inventory", seat).call("is_open")):
		fail("P%d's inventory did not open" % (seat + 1))
		return false
	var menu: Node = hud.call("get_inventory", seat)
	var entry: int = menu.call("entry_of", "bag", &"staffs")
	if entry < 0:
		fail("the staff bag is not on P%d's ring" % (seat + 1))
		return false
	_input.call("send_virtual_aim", seat, menu.call("menu").call("direction_to", entry))
	await settle(6)
	tap(seat, &"accept")
	await settle(8)
	return true
