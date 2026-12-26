extends "res://tests/support/screenshot.gd"
## Pictures of the wizard's shadow in a lit window of the castle gardens (gameplay/feel/window_watcher.gd): as he
## stands, looks aside, leans to the glass, walks off and has left it empty. WATCHER_FILM=1: his acts one after
## another instead, as numbered frames for a film (12 a second).

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const Room: RoomBase = preload("res://content/rooms/gardens/gardens_knot/gardens_knot.tres")

## The game frames between two of the film's, and each act of it: what, which way, how long at its height.
const FILM_EVERY: int = 5
const FILM: Array[Array] = [[WatcherScript.Act.STAND, 1.0, 0.7], [WatcherScript.Act.TURN, 1.0, 1.0], [WatcherScript.Act.STAND, 1.0, 0.6], [WatcherScript.Act.LEAN, 1.0, 1.2], [WatcherScript.Act.STAND, 1.0, 0.6], [WatcherScript.Act.LEAVE, -1.0, 2.6], [WatcherScript.Act.STAND, 1.0, 0.8]]


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), Room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null, 600):
		fail("the run did not start")
		return
	await settle(45)
	(root.get_node("Hud") as CanvasLayer).visible = false
	var feel: Node = root.get_node("Feel")
	var watchers: RefCounted = feel.get("_window_watchers")
	var standing: Array[WatcherScript] = watchers.call("standing")
	if standing.is_empty():
		fail("he stands in no window")
		return
	var him: WatcherScript = standing[0]
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, him.global_position)
	camera.reset_smoothing()
	await settle(3)
	if OS.get_environment("WATCHER_FILM") != "":
		await _film(him)
		return
	for pose: Array in [["stands", WatcherScript.Act.STAND, 1.0, 0.0], ["turns", WatcherScript.Act.TURN, 1.0, 1.9], ["turns_west", WatcherScript.Act.TURN, -1.0, 1.9], ["leans", WatcherScript.Act.LEAN, 1.0, 3.7], ["leaves", WatcherScript.Act.LEAVE, 1.0, 2.9], ["left", WatcherScript.Act.LEAVE, 1.0, 6.0]]:
		him.begin(pose[1], pose[2], 5.0)
		him.into = pose[3]
		him.step(0.0)
		him.show_pose()
		await settle(2)
		await shot("watcher_%s" % pose[0])


func _film(him: WatcherScript) -> void:
	var frame: int = 0
	for act: Array in FILM:
		him.begin(act[0], act[1], act[2])
		var lasts: float = act[2]
		if act[0] != WatcherScript.Act.STAND:
			lasts += WatcherScript.TIMES[act[0]].x + WatcherScript.TIMES[act[0]].w
		for i in floori(lasts * 60.0 / FILM_EVERY):
			for tick in FILM_EVERY:
				him.step(1.0 / 60.0)
			him.show_pose()
			await settle(1)
			await shot("watcher_film_%03d" % frame)
			frame += 1
