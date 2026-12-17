extends "res://tests/support/screenshot.gd"
## A chakram's throw as frames (the owner, 2026-12-17: "The staff's head becomes a ring blade, thrown
## and caught: it flies out, hangs spinning for a moment, then cuts its way back to your hand. The
## staff shows without its head while the ring is out"): player 1 stands before three bone husks in a
## line and throws to the right; the crop round the wizard is taken every FRAME_STEP frames from the
## cast, in two rows, left to right: the staff's head becoming a ring, the ring thrown out through the
## husks, hanging, coming back through them, caught on the headless staff, and the head growing back.
## `chakram_throw` is the strip as drawn (the 2x picture); `chakram_staff_6x` the headless staff and
## its ring whole while it hangs.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows (60 a second; a 0.24 s wind-up, a 0.9 s throw, 0.34 s to settle).
## FRAME_STEP 6 x 14 frames covers it.
const FRAME_STEP: int = 6
const FRAMES: int = 14
const ROW: int = 7
## The frame while it hangs, for the close shot.
const HANG_FRAME: int = 42
## Where the husks stand before the wizard (pixels).
const HUSKS: Array[Vector2] = [Vector2(32.0, 12.0), Vector2(52.0, -12.0), Vector2(76.0, 12.0)]
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(112, 72)
const OFFSET: Vector2 = Vector2(40.0, -6.0)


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
	var cards: Array[StringName] = [&"chakram"]
	# A staff slow enough that the throw plays at its card's own pace (`StaffPoses.leave_rates`).
	var slow := STAFF.duplicate() as StaffBase
	slow.cooldown = 1.5
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, slow))
	# The camera follows the group: let it come round.
	await settle(40)
	var strip := Image.create(HALF.x * 2 * ROW, HALF.y * 2 * (FRAMES / ROW), false, Image.FORMAT_RGBA8)
	_place(wizard, at, husks)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame == HANG_FRAME:
			save_crop(image, on_screen(at + Vector2(40.0, -10.0)), "chakram_staff_6x", Vector2i(104, 36), 3)
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var n: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (n % ROW), HALF.y * 2 * (n / ROW)))
	save(strip, "chakram_throw")


## The wizard and the husks back where they stood (a throw pushes them on).
func _place(wizard: Actor, at: Vector2, husks: Array[Actor]) -> void:
	Actor.set_place_of(wizard, at)
	for i in husks.size():
		if is_instance_valid(husks[i]):
			husks[i].set_place(at + HUSKS[i])
