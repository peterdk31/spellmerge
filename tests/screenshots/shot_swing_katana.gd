extends "res://tests/support/screenshot.gd"
## A swing as frames (the owner, 2026-12-18: "Swing needs a morph. It shoud be a katana. And its
## effect should also look more like a katana slash"): player 1 stands among four bone husks and
## swings to the right. `swing_katana_morph` is the whole swing, every MORPH_STEP frames from the
## cast in rows: the staff reshaping into the katana as it winds up, the slash, and the katana going
## back into the staff. `swing_katana_slash` and `swing_katana_slash_fire` are the frames round the
## sweep one by one (SLASH_FROM on, SLASH_FRAMES of them), plain and with a fire infusion (its card's
## colour). All at the 2x picture's pixels.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The morph's strip: a picture every MORPH_STEP frames (60 a second), MORPH_FRAMES of them,
## PER_ROW a row.
const MORPH_STEP: int = 2
const MORPH_FRAMES: int = 24
const PER_ROW: int = 8
## The slash's strips: the frames from SLASH_FROM (the sweep starts after a 0.12 s wind-up), one by one.
const SLASH_FROM: int = 7
const SLASH_FRAMES: int = 8
## How far each husk stands from the wizard, in pixels: inside its 48 px reach.
const RING: float = 34.0
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(112, 112)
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
	var plain: Array[StringName] = [&"katana"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", plain, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	await _strip(spells, wizard, at, dummies, 0, MORPH_STEP, MORPH_FRAMES, "swing_katana_morph")
	await settle(60)
	await _strip(spells, wizard, at, dummies, SLASH_FROM, 1, SLASH_FRAMES, "swing_katana_slash")
	var fire: Array[StringName] = [&"fire", &"katana"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", fire, STAFF))
	await settle(60)
	await _strip(spells, wizard, at, dummies, SLASH_FROM, 1, SLASH_FRAMES, "swing_katana_slash_fire")


## A swing cast from `at`, the crop round the wizard every `step` frames from frame `from`, `count`
## of them in rows of PER_ROW, saved as `name`.
func _strip(spells: Node, wizard: Actor, at: Vector2, dummies: Array[Actor], from: int, step: int, count: int, name: String) -> void:
	var across: int = mini(count, PER_ROW)
	var rows: int = (count + PER_ROW - 1) / PER_ROW
	var strip := Image.create(HALF.x * 2 * across, HALF.y * 2 * rows, false, Image.FORMAT_RGBA8)
	_place(wizard, at, dummies)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in from + step * count:
		var image: Image = await grab()
		if frame < from or (frame - from) % step != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var shown: int = (frame - from) / step
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (shown % PER_ROW), HALF.y * 2 * (shown / PER_ROW)))
	save(strip, name)


## The wizard at `at` and a husk each way round it, RING out.
func _place(wizard: Actor, at: Vector2, dummies: Array[Actor]) -> void:
	Actor.set_place_of(wizard, at)
	for n in dummies.size():
		dummies[n].set_place(at + Vector2.RIGHT.rotated(TAU * n / dummies.size() + PI / 4.0) * RING)
