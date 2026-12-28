extends "res://tests/support/screenshot.gd"
## A crossing into a new biome on the real game (the crossing task of 2026-12-11; open world OW10,
## "No hitch"): the world walk of tests/benchmark/world_crossing.gd (tests/support/world_walk.gd, seed
## SEED) played to the frame the wizard stands in the main join between the two biomes, the pieces
## round it laid as it goes, their ground drawn ahead (gameplay/feel/laid_looks.gd, `look_ahead`;
## gameplay/feel/ground/ground_drawings.gd). Shot: `world_crossing`, that frame. The script fails when,
## on any frame of the walk from the join's reach on, a look the picture reaches still waits as the
<<<<<<< HEAD
## frame is drawn: the look-ahead only makes it sooner, never later. (On the way Flow moves the wizard into the boss's
## room behind a short dark: there a look may wait, with the picture held dark for it; tests/support/looks_seen.gd.)
=======
## frame is drawn: the look-ahead only makes it sooner, never later. (Not while the picture is dark: a look in it
## waits for its worker then, and the dark for the look, `LaidLooks.hidden`; the first frame seen again counts.)
>>>>>>> origin/main

const SEED: int = 1
const WorldWalk := preload("res://tests/support/world_walk.gd")
const LooksSeen := preload("res://tests/support/looks_seen.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var walk := WorldWalk.new(root)
	if not walk.start(SEED):
		fail("no world for seed %d" % SEED)
		return
	var feel: Node = root.get_node("Feel")
	var looks: LaidLooksScript = feel.call("laid_looks") as LaidLooksScript
	var biome := root.get_node("Flow").get(&"biome") as BiomeWorld
	var join_rect: Rect2 = biome.bridge_rect(walk.main_join())
	var near: Rect2 = join_rect.grow(LaidLooksScript.LAY_REACH)
	var counting: bool = false
	for at in walk.places.size():
		walk.play(at)
		await process_frame
		var place: Vector2 = walk.places[at]
		counting = counting or near.has_point(place)
		if not counting:
			continue
		var picture: Rect2 = feel.get("party_camera").call("visible_rect")
<<<<<<< HEAD
		var wrong: String = LooksSeen.problem(looks, feel.get(&"_view_fades"), picture)
		if wrong != "":
			fail("step %d: %s" % [at, wrong])
=======
		var shown: int = looks.waiting_in(picture)
		if shown > 0 and not looks.hidden:
			fail("step %d: %d looks the picture shows still wait as it is drawn" % [at, shown])
>>>>>>> origin/main
			return
		if join_rect.has_point(place):
			if looks.hidden:
				fail("the picture is still dark in the main join")
				return
			print("WORLD CROSSING: seed %d, step %d in the main join; %d pieces prepared ahead, %d jobs waiting" % [SEED, at, looks.prepared, looks.waiting()])
			await shot("world_crossing")
			return
	fail("the walk never reached the main join")
