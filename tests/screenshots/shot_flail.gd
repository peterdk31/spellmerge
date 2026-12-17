extends "res://tests/support/screenshot.gd"
## A flail's whirl as frames (the owner, 2026-12-16: "The staff's head breaks off on a chain and
## whirls round you for a moment, hitting whatever it passes, then snaps back"): player 1 stands
## among three bone husks and whirls to the right; the crop round the wizard is taken every
## FRAME_STEP frames from the cast, in two rows, left to right: the staff's head swelling into a
## spiked ball, the head breaking off as its chain pays out, the whirl round (the staff turned with
## the head, the husks struck as it passes) and the chain hauled back, the ball on the staff again
## and going back into it. `flail_whirl` is the strip as drawn (the 2x picture); `flail_head_6x` the
## head and chain whole mid-whirl.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows (60 a second; a 0.28 s wind-up, a 1 s whirl, 0.34 s to settle).
const FRAME_STEP: int = 8
const FRAMES: int = 12
const ROW: int = 6
## The frame mid-whirl, for the close shot.
const WHIRL_FRAME: int = 60
## Where the husks stand round the wizard (pixels).
const HUSKS: Array[Vector2] = [Vector2(36.0, 8.0), Vector2(-30.0, 22.0), Vector2(-8.0, -36.0)]
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(112, 108)
const OFFSET: Vector2 = Vector2(0.0, -6.0)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	var at: Vector2 = wizard.global_position
	var husks: Array[Actor] = []
	for place in HUSKS:
		var husk := DUMMY.scene.instantiate() as Actor
		husk.data = DUMMY
		var mind: Node = husk.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(husk)
		husk.set_place(at + place)
		husks.append(husk)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"flail"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	var strip := Image.create(HALF.x * 2 * ROW, HALF.y * 2 * (FRAMES / ROW), false, Image.FORMAT_RGBA8)
	_place(wizard, at, husks)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var n: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (n % ROW), HALF.y * 2 * (n / ROW)))
	save(strip, "flail_whirl")
	# Again, the head and chain whole mid-whirl.
	await settle(60)
	_place(wizard, at, husks)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in WHIRL_FRAME:
		await physics_frame
	await snap(at + OFFSET, "flail_head_6x", Vector2i(56, 52), 4)


## The wizard and the husks back where they stood (a whirl pushes them out).
func _place(wizard: Actor, at: Vector2, husks: Array[Actor]) -> void:
	Actor.set_place_of(wizard, at)
	for i in husks.size():
		if is_instance_valid(husks[i]):
			husks[i].set_place(at + HUSKS[i])
