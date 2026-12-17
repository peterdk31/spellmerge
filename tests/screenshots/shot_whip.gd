extends "res://tests/support/screenshot.gd"
## A whip's crack as frames (the owner, 2026-12-16: "The staff uncoils into a long lash: a thin,
## far-reaching crack that pulls the struck enemy toward you"): player 1 faces an ember imp far to
## its right and cracks the whip at it; the crop round them is taken every FRAME_STEP frames from the
## cast, side by side, left to right: the staff raised back as the lash comes out of its tip in a
## coil (its `form` channel), the coil unrolling as the staff snaps forward, the lash straight along
## the aim and its crack on the imp, and the imp dragged in toward the wizard as the lash coils back.
## `whip_crack` is the strip as drawn (the 2x picture); `whip_uncoil_6x` the lash half uncoiled.
## First (while the room is calm) the lash at its crack, fitted to its strike (the owner, 2026-12-17: "Make it end where it
## strikes"), as drawn: `whip_reach_base` at the card's reach with nothing on it, `whip_reach_card`
## longer with a Reach card, and `whip_reach_close` stopped on an imp close in front of the wizard.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/ember_imp/ember_imp.tres")
## The frames the strip shows (60 a second; a 0.26 s wind-up, then the crack and the pull).
const FRAME_STEP: int = 3
const FRAMES: int = 12
## The frame mid-uncoil, for the close shot.
const UNCOIL_FRAME: int = 11
## Where the wizard stands short of the wall to its right, and the imp from the wizard, in pixels.
const WIZARD_BACK: float = 180.0
const DUMMY_AT: float = 84.0
## The most frames waited for its crack (its lash whole), for the stills fitted to its strike, and
## the frames after it they are taken; and the close imp's place from the wizard.
const CRACK_FRAMES_MOST: int = 40
const HOLD_FRAMES: int = 4
const CLOSE_AT: float = 40.0
## How far either side of the lash's line the room's enemies are moved for the stills.
const LINE_CLEAR: float = 40.0
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit), and where it is from the wizard.
const HALF: Vector2i = Vector2i(120, 64)
const OFFSET: Vector2 = Vector2(42.0, -14.0)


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
	# Room to the right of where the wizard stands.
	var from: Vector2 = wizard.global_position
	var wall: Vector2 = (projectiles.call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(WIZARD_BACK, 0.0)
	Actor.set_place_of(wizard, at)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _stills(wizard, spells, at)
	var dummy := DUMMY.scene.instantiate() as Actor
	dummy.data = DUMMY
	var mind: Node = dummy.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(dummy)
	dummy.set_place(at + Vector2(DUMMY_AT, 0.0))
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"whip"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AT, 0.0))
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
	save(strip, "whip_crack")
	# Again, the lash half uncoiled.
	await settle(60)
	Actor.set_place_of(wizard, at)
	dummy.set_place(at + Vector2(DUMMY_AT, 0.0))
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in UNCOIL_FRAME:
		await physics_frame
	await snap(at + Vector2(10.0, -18.0), "whip_uncoil_6x", Vector2i(44, 26), 6)


## The lash at its crack, fitted to its strike, while the room is calm: its whole reach, longer with
## a Reach card, and on a close imp (the only body in its way).
func _stills(wizard: Actor, spells: Node, at: Vector2) -> void:
	var poses: StaffPoses = spells.call("poses") as StaffPoses
	for shot: Array in [[[&"whip"], INF, "whip_reach_base"], [[&"reach", &"whip"], INF, "whip_reach_card"], [[&"whip"], CLOSE_AT, "whip_reach_close"]]:
		var shown: Array[StringName] = []
		shown.assign(shot[0])
		spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", shown, STAFF))
		var close: float = shot[1]
		var imp: Actor = null
		if is_finite(close):
			imp = DUMMY.scene.instantiate() as Actor
			imp.data = DUMMY
			var mind: Node = imp.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
			root.add_child(imp)
		Actor.set_place_of(wizard, at)
		if imp != null:
			imp.set_place(at + Vector2(close, 0.0))
		# The camera follows the group: let it come round.
		await settle(40)
		_clear_the_line(wizard, imp, at)
		Actor.set_place_of(wizard, at)
		if imp != null:
			imp.set_place(at + Vector2(close, 0.0))
		spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
		# On its crack: the frame its lash is whole.
		for frame in CRACK_FRAMES_MOST:
			await physics_frame
			if poses.staff_form(wizard.id) >= 0.999:
				break
		# A few frames into its hold, its end eased onto what it struck.
		for frame in HOLD_FRAMES:
			await process_frame
		await snap(at + Vector2(64.0, -14.0), shot[2], Vector2i(160, 48), 2)
		if imp != null:
			imp.queue_free()
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", [&"whip"] as Array[StringName], STAFF))


## The room's own enemies stood still (their minds gone, as the imp's) and out of the lash's line, so
## a still shows the lash on nothing or on its imp only.
func _clear_the_line(wizard: Actor, imp: Actor, at: Vector2) -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other == wizard or other == imp:
			continue
		var mind: Node = other.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		var off: Vector2 = other.place() - at
		if off.x > -24.0 and off.x < 200.0 and absf(off.y) < LINE_CLEAR:
			other.set_place(at + Vector2(off.x, -LINE_CLEAR if off.y < 0.0 else LINE_CLEAR))
