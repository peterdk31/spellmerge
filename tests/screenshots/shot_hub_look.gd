extends "res://tests/support/screenshot.gd"
## The hub's look (docs/milestones/hub-look.md), place by place at the size it is played at, one wizard
## by each, the fire lit as the awakening's third ring lights it: `look_<place>`; then the whole island
## (`look_island`) and four players at once with their HUD
## (`look_four`).

## Each place: its name, where the picture looks and where the wizard stands.
const PLACES: Array[Array] = [
	["landing", Vector2(800.0, 400.0), Vector2(790.0, 474.0)],
	["armory", Vector2(610.0, 566.0), Vector2(590.0, 548.0)],
	["training", Vector2(1010.0, 540.0), Vector2(960.0, 560.0)],
	["fire", Vector2(720.0, 700.0), Vector2(690.0, 700.0)],
	["altar", Vector2(930.0, 674.0), Vector2(905.0, 700.0)],
	["gong", Vector2(730.0, 610.0), Vector2(690.0, 646.0)],
	["tower", Vector2(700.0, 300.0), Vector2(740.0, 330.0)],
	["wardrobe", Vector2(930.0, 310.0), Vector2(950.0, 340.0)],
]
const SIZE: Vector2i = Vector2i(720, 460)

var _flow: Node = null
var _input: Node = null


func take() -> void:
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	var events: EventBus = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle()
	for body: Actor in (_flow.get("contents") as RoomContents).bodies:
		if body.prop != null and body.prop.id == &"fire_pit":
			events.prop_state_requested.emit(body.id, &"lit")
	await settle(60)
	for place: Array in PLACES:
		_place(0, place[2] as Vector2)
		await settle(40)
		await _look(place[1] as Vector2, "look_%s" % String(place[0]), 2.0, SIZE)
	await _look(Vector2(800.0, 544.0), "look_island", 0.9, Vector2i(1280, 860))
	for index in range(1, 4):
		_input.call("add_virtual_device", index)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the other three did not join")
		return
	_place(0, Vector2(690.0, 590.0))
	_place(1, Vector2(900.0, 590.0))
	_place(2, Vector2(760.0, 690.0))
	_place(3, Vector2(860.0, 690.0))
	await settle(60)
	await shot("look_four")
	_flow.call("stop_run")
	await settle(4)


## A picture of `size` pixels round `at` in the room, `zoom` screen pixels a world unit, through a view
## of its own (no HUD).
func _look(at: Vector2, shot_name: String, zoom: float, size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	view.world_2d = root.get_viewport().world_2d
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera2D.new()
	lens.position = at
	lens.zoom = Vector2(zoom, zoom)
	view.add_child(lens)
	root.add_child(view)
	lens.make_current()
	await settle(3)
	await frame_drawn()
	save(view.get_texture().get_image(), shot_name)
	view.queue_free()


func _place(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, at)
