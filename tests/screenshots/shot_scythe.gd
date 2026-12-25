extends "res://tests/support/screenshot.gd"
## A scythe's spin as frames (the owner, 2026-12-16: "The staff grows a blade: a full 360° spin round
## the wizard, hitting everyone around (unlike Swing's wedge)"): player 1 stands among four bone husks,
## one each way, and spins to the right; the crop round them is taken every FRAME_STEP frames from the
## cast, in two rows, left to right: the staff winding round as its crescent blade grows out of the
## head (its `form` channel), the whole turn with its comet trail closing on itself, every husk struck,
## and the follow-through as the blade goes back in. `scythe_spin` is the strip as drawn (the 2x
## picture); `scythe_blade_6x` the blade whole as the spin starts.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows (60 a second; a 0.18 s wind-up, then a 0.16 s spin).
const FRAME_STEP: int = 2
const FRAMES: int = 16
const PER_ROW: int = 8
## The frame the blade is whole and the spin starts, for the close shot.
const BLADE_FRAME: int = 11
## How far each husk stands from the wizard, in pixels: inside its 40 px reach.
const RING: float = 30.0
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(104, 104)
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
	var dummies: Array[Actor] = []
	for n in 4:
		var dummy := DUMMY.scene.instantiate() as Actor
		dummy.data = DUMMY
		var mind: Node = dummy.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(dummy)
		dummies.append(dummy)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"scythe"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	var strip := Image.create(HALF.x * 2 * PER_ROW, HALF.y * 2 * (FRAMES / PER_ROW), false, Image.FORMAT_RGBA8)
	_place(wizard, at, dummies)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * FRAMES:
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var shown: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (shown % PER_ROW), HALF.y * 2 * (shown / PER_ROW)))
	save(strip, "scythe_spin")
	# Again, the blade whole as the spin starts.
	await settle(60)
	_place(wizard, at, dummies)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in BLADE_FRAME:
		await physics_frame
	await snap(at + Vector2(0.0, -10.0), "scythe_blade_6x", Vector2i(36, 28), 6)


## The wizard at `at` and a husk each way round it, RING out.
func _place(wizard: Actor, at: Vector2, dummies: Array[Actor]) -> void:
	Actor.set_place_of(wizard, at)
	for n in dummies.size():
		dummies[n].set_place(at + Vector2.RIGHT.rotated(TAU * n / dummies.size() + PI / 4.0) * RING)
