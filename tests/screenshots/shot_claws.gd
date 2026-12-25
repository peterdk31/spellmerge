extends "res://tests/support/screenshot.gd"
## Claws' rakes as frames (the owner, 2026-12-17: "The staff splits into three talons: three quick
## rakes in a row, each a narrow arc a little further out"): player 1 stands before three bone husks,
## one near, one past the first rake's reach and one beside, and rakes to the right; the crop round
## the wizard is taken every FRAME_STEP frames from the cast, in two rows, left to right: the staff
## splitting into talons, the three rakes back and forth (each pushing further out) and the talons
## closing back into the staff. `claws_rakes` is the strip as drawn (the 2x picture); `claws_talons_6x`
## the talons whole mid-rake; `claws_echoes_6x` a Plus Two's, its two echoes beside the staff.
## `claws_marks_three` three casts in a row, a row each (the owner, 2026-12-17: "Add claw-mark
## trails", "Alternate sides like Swing"): each rake's three thin slashes fading behind it, and each
## cast starting from the side the last one ended on.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows (60 a second; a 0.08 s wind-up, 0.27 s of rakes, 0.34 s to settle).
const FRAME_STEP: int = 3
const FRAMES: int = 12
const ROW: int = 6
## The frame mid-rake (the second), for the close shot.
const WHIRL_FRAME: int = 9
## The three casts' strip: a row a cast, MARK_FRAMES frames each, MARK_STEP frames apart from just
## before its first rake, the casts CAST_GAP frames apart.
const MARK_STEP: int = 3
const MARK_FRAMES: int = 8
const CAST_GAP: int = 60
## Where the husks stand round the wizard (pixels).
const HUSKS: Array[Vector2] = [Vector2(28.0, 6.0), Vector2(44.0, -12.0), Vector2(20.0, 26.0)]
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(112, 96)
const OFFSET: Vector2 = Vector2(14.0, -6.0)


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
	var cards: Array[StringName] = [&"claws"]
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
	save(strip, "claws_rakes")
	# Again, the talons whole mid-rake.
	await settle(60)
	_place(wizard, at, husks)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in WHIRL_FRAME:
		await physics_frame
	await snap(at + OFFSET, "claws_talons_6x", Vector2i(56, 52), 4)
	# And a Plus Two's three casts: the staff rakes one, its two echoes (the stand-ins' ghost batch)
	# the others beside it, talons and all.
	var three: Array[StringName] = [&"plus_two", &"claws"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", three, STAFF))
	await settle(60)
	_place(wizard, at, husks)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in WHIRL_FRAME:
		await physics_frame
	await snap(at + OFFSET, "claws_echoes_6x", Vector2i(56, 52), 4)
	# Three casts in a row, with no husks to hide the marks: a row each.
	for husk in husks:
		if is_instance_valid(husk):
			husk.queue_free()
	husks.clear()
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The echoes' casts and the husks' ends long over.
	await settle(180)
	var marks := Image.create(HALF.x * 2 * MARK_FRAMES, HALF.y * 2 * 3, false, Image.FORMAT_RGBA8)
	for cast in 3:
		_place(wizard, at, husks)
		spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
		for frame in MARK_STEP * MARK_FRAMES + 3:
			var image: Image = await grab()
			if frame < 3 or (frame - 3) % MARK_STEP != 0:
				continue
			image.convert(Image.FORMAT_RGBA8)
			var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
			var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
			var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
			marks.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * ((frame - 3) / MARK_STEP), HALF.y * 2 * cast))
		await settle(CAST_GAP)
	save(marks, "claws_marks_three")


## The wizard and the husks back where they stood (the rakes push them out).
func _place(wizard: Actor, at: Vector2, husks: Array[Actor]) -> void:
	Actor.set_place_of(wizard, at)
	for i in husks.size():
		if is_instance_valid(husks[i]):
			husks[i].set_place(at + HUSKS[i])
