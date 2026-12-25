extends "res://tests/support/screenshot.gd"
## Screenshots of the hub's islets (meta progression MP7, docs/milestones/meta-progression.md, "Hub
## folk and islets"): the whole island with no islet (`islets_none`); the Wright's islet ready, its dark
## rune at the west coast socket and a wizard there told "Visit" (`islets_ready`, `islets_ready_close`),
## its place menu open on the raising (`islets_menu`); the raising, frame by frame from the place
## command (`islets_rise_00` ... : the climb, then the bridge's glyphs lit a tick each); the whole hub
## with it up (`islets_one`); a new landing with three islets up (`islets_three`) and a wizard on a
## bridge (`islets_bridge`). Until MP8 brings the folk, the meta the hub lands with is held on the frames
## service by this script (the Wright's folk rescued; then three islets raised).

## The ticks into the raising each frame is taken at.
const RISE_FRAMES: PackedInt32Array = [0, 15, 30, 50, 75, 100, 119, 121, 123, 125, 128]

var _input: Node = null
var _flow: Node = null
var _frames: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Frames"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_frames = root.get_node("Frames")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	if not await _land(RunMeta.new()):
		return
	await _island("islets_none")
	var wright: IsletBase = load("res://content/islets/wright/wright_islet.tres") as IsletBase
	var ready_meta := RunMeta.new()
	ready_meta.add(RunMeta.FOLK, wright.folk)
	if not await _land(ready_meta):
		return
	var islets: HubIslets = _flow.get(&"islets") as HubIslets
	var socket: Vector2 = islets.socket_at(wright)
	_place(0, socket + Vector2(14.0, 6.0))
	await settle(20)
	await _island("islets_ready")
	await snap(socket + Vector2(-40.0, 0.0), "islets_ready_close", Vector2i(120, 68), 2)
	# The seat's A there opens its place menu on the raising; A on the row sends the place command.
	tap(0, &"take")
	await settle(12)
	await shot("islets_menu")
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return _rising(islets, wright) >= 0, 30):
		fail("the islet did not start to rise")
		return
	var at: int = 0
	for want: int in RISE_FRAMES:
		for _wait in 240:
			if _rising(islets, wright) < 0 or _rising(islets, wright) >= mini(want, wright.lit_at()):
				break
			await process_frame
		var image: Image = await grab()
		save_crop(image, on_screen(socket + Vector2(-120.0, 0.0)), "islets_rise_%02d" % at, Vector2i(200, 112), 2)
		at += 1
	await settle(30)
	await _island("islets_one")
	# A new landing with three islets up.
	var three := RunMeta.new()
	for id: StringName in [&"wright_islet", &"binder_islet", &"steward_islet"]:
		three.add(RunMeta.ISLETS, id)
	if not await _land(three):
		return
	await _island("islets_three")
	var binder: IsletBase = load("res://content/islets/binder/binder_islet.tres") as IsletBase
	islets = _flow.get(&"islets") as HubIslets
	var bridge: Rect2 = islets.bridge_of(binder)
	_place(0, bridge.get_center())
	await settle(30)
	await snap(bridge.get_center(), "islets_bridge", Vector2i(160, 90), 2)
	_flow.call("stop_run")
	_frames.call(&"hold_meta", null)
	await settle(3)


## The ticks into `data`'s raising (-1: not rising; its whole once up).
func _rising(islets: HubIslets, data: IsletBase) -> int:
	var at: int = islets.raising.find(data.id)
	return islets.ticks[at] if at >= 0 else -1


## A landing in the hub with `meta` (held, as a circle run's), its first wizard stood.
func _land(meta: RunMeta) -> bool:
	_frames.call(&"hold_meta", meta)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null, 240):
		fail("the hub did not start")
		return false
	await settle(20)
	return true


## The whole hub from above at half size (as tests/screenshots/shot_hub.gd's `_island`).
func _island(shot_name: String) -> void:
	var size: Vector2 = (root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase).places().size
	var whole := SubViewport.new()
	whole.size = Vector2i(size)
	whole.world_2d = root.get_viewport().world_2d
	whole.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera2D.new()
	lens.position = size * 0.5
	whole.add_child(lens)
	root.add_child(whole)
	lens.make_current()
	await settle(10)
	await frame_drawn()
	var image: Image = whole.get_texture().get_image()
	image.resize(int(size.x * 0.5), int(size.y * 0.5), Image.INTERPOLATE_BILINEAR)
	save(image, shot_name)
	whole.queue_free()
	await settle(2)


func _place(seat: int, at: Vector2) -> void:
	Actor.set_local_place_of(_flow.call("get_wizard", seat) as Node2D, at)
