extends "res://tests/support/screenshot.gd"
## A rocket's flight as frames (the owner, 2026-12-17: "Starts slow and speeds up hard, wobbling and
## leaving a smoke trail; a big burst where it hits", its staff a bazooka while it fires): player 1
## faces a bone husk DUMMY_AHEAD pixels to the right and fires; the crop round them is taken every
## FRAME_STEP frames from the cast, side by side, left to right: the staff swelling into its bazooka
## (its `form` channel), the rocket leaving slow with a puff of smoke, wobbling as it speeds up over
## its smoke trail, and its burst on the dummy, the tube easing back into the staff. `rocket_flight`
## is the strip as drawn (the 2x picture); `rocket_bazooka_6x` the bazooka whole as it fires.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows (60 a second; a 0.16 s wind-up, then about 1.1 s of flight).
const FRAME_STEP: int = 9
const FRAMES: int = 10
## The frame it fires on, for the close shot.
const FIRE_FRAME: int = 11
## Where the dummy stands ahead of the wizard, in pixels.
const DUMMY_AHEAD: float = 140.0
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit), and
## where it is from the wizard.
const HALF: Vector2i = Vector2i(180, 56)
const OFFSET: Vector2 = Vector2(74.0, -10.0)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var projectiles: Node = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	# Room to fly to the right of where the wizard stands.
	var from: Vector2 = wizard.global_position
	var wall: Vector2 = (projectiles.call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(DUMMY_AHEAD + 60.0, 0.0)
	Actor.set_place_of(wizard, at)
	var dummy := DUMMY.scene.instantiate() as Actor
	dummy.data = DUMMY
	var mind: Node = dummy.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(dummy)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"rocket"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (frame / FRAME_STEP), 0))
	save(strip, "rocket_flight")
	# Again, the bazooka whole as it fires.
	await settle(60)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AHEAD, 0.0))
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FIRE_FRAME:
		await physics_frame
	await snap(at + Vector2(14.0, -12.0), "rocket_bazooka_6x", Vector2i(36, 22), 6)
