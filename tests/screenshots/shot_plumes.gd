extends "res://tests/support/screenshot.gd"
## Smoke plumes (gameplay/feel/plumes.gd, content/plumes; the owner, 2026-12-17) where they stand
## after a burst, as strips of frames side by side, left to right, every FRAME_STEP frames from the
## cast: player 1 faces a bone husk DUMMY_AHEAD pixels to the right and fires.
## - `plume_rocket_burst`: a Rocket, its trail in flight, then its burst's smoke standing over the
##   dummy, billowing up, thinning and gone (its cue's `plume` part, `burst_smoke`);
## - `plume_blast`: a Blast card's burst (its `fireball` cue, at a Blast's own 40 px) beside the
##   wizard, its smoke the same way;
## - `plume_burning`: a bone husk burning (status `burn`), its smoke rising off it.
## The trail in flight alone is `shot_rocket.gd`'s `rocket_flight`; a lit fire pit's smoke is
## `shot_props.gd`'s.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
const FRAME_STEP: int = 14
const FRAMES: int = 10
const DUMMY_AHEAD: float = 140.0
## The crop round the dummy, half its size each way in the picture's pixels (two a world unit), and
## where it is from the wizard.
const HALF: Vector2i = Vector2i(120, 90)
const OFFSET: Vector2 = Vector2(110.0, -24.0)
## A Blast card's own reach (px), as its cue is made at.
const BLAST_RADIUS: float = 40.0


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Combat"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var projectiles: Node = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	var from: Vector2 = wizard.global_position
	var wall: Vector2 = (projectiles.call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(DUMMY_AHEAD + 60.0, 0.0)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _strip(wizard, at, [&"rocket"] as Array[StringName], "plume_rocket_burst")
	await settle(120)
	Actor.set_place_of(wizard, at)
	await settle(40)
	EventBus.of(root).emit_signal(&"cue_shown", 0, &"fireball", at + Vector2(DUMMY_AHEAD, 0.0), Vector2.RIGHT, BLAST_RADIUS, Color.WHITE, 0)
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP == 0:
			_frame_into(strip, image, at, frame / FRAME_STEP)
	save(strip, "plume_blast")
	await settle(150)
	var dummy := DUMMY.scene.instantiate() as Actor
	dummy.data = DUMMY
	var mind: Node = dummy.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(dummy)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	await settle(10)
	root.get_node("Combat").call("apply_status", wizard.id, dummy, &"burn", 30.0, 1.0)
	var burning := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	for frame in FRAME_STEP * FRAMES:
		dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
		var image: Image = await grab()
		if frame % FRAME_STEP == 0:
			_frame_into(burning, image, at, frame / FRAME_STEP)
	save(burning, "plume_burning")


## Casts a staff of `cards` from `at` at a fresh dummy and saves the strip round the dummy as `shot_name`.
func _strip(wizard: Actor, at: Vector2, cards: Array[StringName], shot_name: String) -> void:
	var spells: Node = root.get_node("Spells")
	var dummy := DUMMY.scene.instantiate() as Actor
	dummy.data = DUMMY
	var mind: Node = dummy.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(dummy)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(40)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP == 0:
			_frame_into(strip, image, at, frame / FRAME_STEP)
	save(strip, shot_name)
	if is_instance_valid(dummy):
		dummy.queue_free()


## The crop of `image` round the dummy ahead of `at`, as frame `n` of `strip`.
func _frame_into(strip: Image, image: Image, at: Vector2, n: int) -> void:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
	var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
	strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * n, 0))
