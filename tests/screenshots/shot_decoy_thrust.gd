extends "res://tests/support/screenshot.gd"
## A decoy's thrust as frames (the owner, 2026-12-17: "I tested "timer, decoy, spear" and the decoy
## did not animate"): player 1 casts `timer · decoy · javelin` to the right; the decoy stands a step
## ahead and its timer casts the javelin from its body. A stand-in plays the thrust for the decoy
## (its own copy giving way while it does): the staff drawing back as the spear grows out of its
## tip, the lunge, the spear going back into the staff. The crop round the decoy is taken every
## FRAME_STEP frames from its timer's first thrust, side by side, left to right (`decoy_thrust`).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## The frames the strip shows (60 a second).
const FRAME_STEP: int = 3
const FRAMES: int = 12
## Frames waited at most for the decoy's first thrust.
const THRUST_WAIT: int = 240
## The crop round the decoy, half its size each way in the picture's pixels (two a world unit), and
## where it is from the decoy.
const HALF: Vector2i = Vector2i(120, 90)
const OFFSET: Vector2 = Vector2(0.0, -16.0)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Entities"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var entities: Node = root.get_node("Entities")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"timer", &"decoy", &"javelin"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(40)
	var at: Vector2 = wizard.global_position
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	var thrusts: CarrierJavelin = CarrierJavelin.of(spells as SpellRuntime)
	var waited: int = 0
	while thrusts.thrust_count() == 0 and waited < THRUST_WAIT:
		await physics_frame
		waited += 1
	var decoy: Actor = entities.call("decoy_of", wizard.id) as Actor
	if thrusts.thrust_count() == 0 or decoy == null:
		fail("the decoy's timer cast no thrust")
		return
	var centre: Vector2 = decoy.global_position + OFFSET
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(centre) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (frame / FRAME_STEP), 0))
	save(strip, "decoy_thrust")
