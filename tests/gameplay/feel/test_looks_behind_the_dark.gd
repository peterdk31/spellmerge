extends "res://tests/support/suite.gd"
## No frame shows a laid piece whose looks still wait, but one that is fully dark and held dark for them
## (tests/support/looks_seen.gd): the walk of tests/screenshots/shot_world_crossing.gd without a display, through the far
## move into the boss's room, whose new place has pictures still to load (the daily build of 2026-12-28).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const LooksSeen := preload("res://tests/support/looks_seen.gd")
const ViewFadesScript := preload("res://gameplay/feel/view_fades.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
## Past any count of frames a headless run has drawn (none).
const DRAWN_FROM: int = 1000
const PICTURE := Rect2(0.0, 0.0, 640.0, 360.0)

var flow: FlowScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	root.get_node("PlayerInput").call(&"leave", 0)
	root.get_node("Tick").call(&"begin_run")


func test_a_look_waits_only_in_a_picture_held_dark_for_it() -> void:
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	var fades := own(ViewFadesScript.new()) as ViewFadesScript
	check_equal(LooksSeen.problem(looks, fades, PICTURE), "", "none waits")
	looks.want(PICTURE, func() -> void: pass, func() -> bool: return false)
	check(LooksSeen.problem(looks, fades, PICTURE) != "", "one waits in the light")
	fades._on_view_fade_told(0, 1.0)
	check(LooksSeen.problem(looks, fades, PICTURE) != "", "in the dark, which does not wait for it")
	fades.looks_waiting = true
	check_equal(LooksSeen.problem(looks, fades, PICTURE), "", "in the dark held for it")


func test_a_walk_through_a_far_move_shows_no_look_that_waits() -> void:
	var feel: Node = root.get_node("Feel")
	var bake: Object = (feel.get_node("Ground") as Object).get(&"bake")
	var baking_was: bool = bake.get(&"enabled")
	bake.set(&"enabled", true)
	# The pictures load on threads, a few frames behind, as in a game that draws.
	var registry: Node = root.get_node("Registry")
	var threads_were: bool = registry.get(&"art_threads")
	registry.set(&"art_threads", true)
	var walk := WorldWalk.new(root)
	check(walk.start(1), "the world starts")
	var looks: LaidLooksScript = feel.call(&"laid_looks") as LaidLooksScript
	var join: Rect2 = (flow.biome as BiomeWorld).bridge_rect(walk.main_join())
	var dark_frames: int = 0
	for at in walk.places.size():
		walk.play(at)
		await process_frame
		# Headless counts no frame drawn: the bakes are shown, and so let go, as drawn frames would.
		bake.call(&"step", DRAWN_FROM + at)
		var picture: Rect2 = feel.get(&"party_camera").call(&"visible_rect")
		dark_frames += 1 if looks.hidden else 0
		var wrong: String = LooksSeen.problem(looks, feel.get(&"_view_fades"), picture)
		if wrong != "":
			check(false, "step %d: %s" % [at, wrong])
			break
		if join.has_point(walk.places[at]):
			break
	check(dark_frames > 0, "a far move on the way (%d dark frames)" % dark_frames)
	bake.set(&"enabled", baking_was)
	registry.set(&"art_threads", threads_were)
