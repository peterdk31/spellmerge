extends "res://tests/support/screenshot.gd"
## The Katana's storm of cuts in a player's hands (the owner, 2026-12-31: "Hold the button and fast,
## straight cuts flash right in front of you, ten a second, while you walk at full speed into the crowd."):
## player 1 holds the button and walks to the right into a crowd of bone husks, by its own input. Strips of the
## crop round where it started, every STEP frames from the press, ROW a row, left to right and down:
## `katana_storm` the plain card; `katana_storm_bolts` Fire and On Hit with a Bolt in it, struck from each
## body once a burst; `katana_storm_claws` the Claws, the nearest weapon, held the same way.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## A picture every STEP frames (60 a second), PICTURES of them, ROW a row; the button is let go at frame
## LET_GO, and the wizard walks from WALK_FROM on.
const STEP: int = 6
const PICTURES: int = 16
const ROW: int = 4
const WALK_FROM: int = 12
const LET_GO: int = 78
## Where the husks stand from where the wizard starts, in pixels.
const HUSKS: Array[Vector2] = [Vector2(46.0, -14.0), Vector2(58.0, 14.0), Vector2(84.0, -26.0), Vector2(92.0, 4.0), Vector2(80.0, 34.0)]
## The crop, half its size each way in layout pixels, and its middle from where the wizard starts.
const HALF: Vector2i = Vector2i(100, 56)
const OFFSET: Vector2 = Vector2(64.0, -4.0)
const HAND: int = 0

var _input: Node = null
var _wizard: Actor = null
var _husks: Array[Actor] = []
## Every frame's crop, not only the strip's (`user://screenshots/<name>_<frame>.png`), for a film of it.
var film: bool = false


func take() -> void:
	if not await stage():
		return
	await strip([&"katana"], "katana_storm")
	await strip([&"fire", &"on_hit", &"katana", &"bolt"], "katana_storm_bolts")
	await strip([&"claws"], "katana_storm_claws")


## A run with player 1 in its first arena, and the crowd.
func stage() -> bool:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return false
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return false
	_wizard.health.invincible = true
	for n in HUSKS.size():
		var husk := DUMMY.scene.instantiate() as Actor
		husk.data = DUMMY
		var mind: Node = husk.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(husk)
		husk.health.max_health = 100000.0
		husk.health.health = 100000.0
		_husks.append(husk)
	return true


## The staff of `cards` held from here while the wizard walks into the crowd, saved as `shot_name`.
func strip(cards: Array[StringName], shot_name: String) -> void:
	var at: Vector2 = _wizard.global_position
	for n in _husks.size():
		_husks[n].set_place(at + HUSKS[n])
	_wizard.caster.set_staff(HAND, cards)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(40)
	var size: Vector2i = HALF * 2 * sheet_scale()
	var sheet := Image.create(size.x * ROW, size.y * ceili(float(PICTURES) / ROW), false, Image.FORMAT_RGBA8)
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	for frame in STEP * PICTURES:
		if frame == WALK_FROM:
			_input.call("send_virtual", 0, &"move_right", 1.0)
		if frame == LET_GO:
			_input.call("send_virtual", 0, &"staff_1", 0.0)
			_input.call("send_virtual", 0, &"move_right", 0.0)
		if not film and frame % STEP != 0:
			await physics_frame
			continue
		var crop: Image = crop_round(await grab(), on_screen(at + OFFSET), HALF)
		crop.convert(Image.FORMAT_RGBA8)
		if film:
			save(crop, "%s_%03d" % [shot_name, frame])
		if frame % STEP == 0:
			var shown: int = frame / STEP
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (shown % ROW), size.y * (shown / ROW)))
	save(sheet, shot_name)
	_wizard.set_place(at)
	await settle(40)
