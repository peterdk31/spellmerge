extends "res://tests/support/screenshot.gd"
## A spear and a flail cast as fast as a staff allows (the owner, 2026-12-17: "When eg. A spear is cast
## in very quick succession (with eg. Faster casting), the animation cuts short. Also the flail is cut
## short when continuously casting"): player 1 holds the cast of a Curl staff of Faster Casting and the
## card, so each cast leaves the step its staff is ready again, and the crop round the wizard is taken
## every FRAME_STEP frames from the first cast, in rows, left to right, over two casts and the start of
## a third. Each animation plays faster to be over as the next winds up (`StaffPoses.leave_rates`): the
## spear goes back into the staff, the flail's ball goes all the way round and settles. `staff_rate_spear`
## and `staff_rate_flail` are the strips as drawn (the 2x picture).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## The frames each strip shows (60 a second), in rows of ROW.
const FRAME_STEP: int = 3
const FRAMES: int = 24
const ROW: int = 8
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(104, 92)
const OFFSET: Vector2 = Vector2(10.0, -6.0)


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
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _strip(spells, wizard, &"javelin", "staff_rate_spear")
	await settle(90)
	await _strip(spells, wizard, &"flail", "staff_rate_flail")


## Casts Faster Casting and `card` from staff 3 again each frame it is ready (as a held button does),
## and saves the strip of every FRAME_STEP frames as `shot_name`.
func _strip(spells: Node, wizard: Actor, card: StringName, shot_name: String) -> void:
	var cards: Array[StringName] = [&"faster_casting", card]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(40)
	var at: Vector2 = wizard.global_position
	var rows: int = ceili(float(FRAMES) / ROW)
	var strip := Image.create(HALF.x * 2 * ROW, HALF.y * 2 * rows, false, Image.FORMAT_RGBA8)
	for frame in FRAME_STEP * FRAMES:
		Actor.set_place_of(wizard, at)
		if float(spells.call("cooldown_left", wizard.id, 3)) <= 0.0:
			spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var n: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (n % ROW), HALF.y * 2 * (n / ROW)))
	save(strip, shot_name)
