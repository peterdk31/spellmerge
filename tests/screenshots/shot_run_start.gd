extends "res://tests/support/screenshot.gd"
## The first frame after a run's start in a big crypt (open world OW10, "No hitch": a laid piece's
## slow looks, its ground drawn again mirrored and its mist, wait for their frames, nearest the
## picture first; gameplay/feel/laid_looks.gd): nothing the camera shows is missing in that frame.
##
## Shots, after the crypt of seed SEED is laid: `run_start_first_frame`, the first frame with no
## loading screen over it (its far pieces' looks still waiting), and `run_start_settled`, the same
## place once every look is drawn. The script fails when a look the picture reaches waits past the one
## frame a job handed over by a job waits (a floor's bake, `ground_layout.gd`: its textures are on in the
## frame it is handed over in, its bake made in the next) in a frame that shows the picture undarkened,
## the frames the world shows through the loading screen going up among them. A picture drawn fully dark
## (`LaidLooks.hidden`: a far move's fade) may wait for its looks' workers, and stays dark until done.

const SEED: int = 0
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Events"]):
		return
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var shapes: Dictionary = registry.call("piece_shapes", &"crypt")
	root.get_node("PlayerInput").call("join", int(root.get_node("PlayerInput").get("KEYBOARD")))
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(SEED))
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	if not root.get_node("Flow").call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	var looks: LaidLooksScript = root.get_node("Feel").call("laid_looks") as LaidLooksScript
	var waiting: int = looks.waiting()
	if waiting == 0:
		fail("no look waited: the run's start drew every piece's looks at once")
	var veil: Node = root.get_node("Hud").find_child("Loading", true, false)
	# Every frame from the start until the loading screen is up and gone: each drawn with nothing the
	# picture shows waiting (Feel's step does what the picture reaches before it is drawn), as the
	# world shows through it going up. The first frame with no screen at all is saved.
	var before: int = 0
	for frame in 120:
		var image: Image = await grab()
		var picture: Rect2 = root.get_node("Feel").get("party_camera").call("visible_rect")
		var shown: int = looks.waiting_in(picture)
		# A bake handed over in a frame waits for the next (its floor's textures are already on).
		if shown > 0 and before > 0 and not looks.hidden:
			fail("frame %d: %d looks the picture shows still wait as it is drawn, after a frame already" % [frame, shown])
		before = shown
		if veil == null or not (veil as CanvasItem).visible:
			save(image, "run_start_first_frame")
			print("RUN START: %d rooms; %d looks waited after the start, %d still wait at the first frame without the loading screen (frame %d)" % [map.rooms(), waiting, looks.waiting(), frame])
			break
	if not await wait_for(func() -> bool: return looks.waiting() == 0, 600):
		fail("the far pieces' looks were not all drawn within 600 frames")
	await shot("run_start_settled")
