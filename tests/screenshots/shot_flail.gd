extends "res://tests/support/screenshot.gd"
## The Flail's two moves. In a player's hands (the owner, 2026-12-31: "The ball flies over your head, slams down almost four
## tiles away and is hauled back through enemies."): player 1 holds the button by its own input and steps up the screen while
## the ball is hauled home, so its way bends, with a crowd of bone husks four tiles off. Strips of the crop round where it
## stands, every STEP frames from the press, ROW a row, left to right and down: `flail_smash` the plain card;
## `flail_smash_up` flung up the screen; `flail_smash_fire`, `flail_smash_plus_two` and `flail_smash_bigger` with that card.
## In a foe's hands (`CompiledSpell.foe`) it is still the whirl: `flail_whirl`.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## A picture every STEP frames (60 a second), PICTURES of them, ROW a row.
const STEP: int = 7
const PICTURES: int = 16
const ROW: int = 4
## The frames it steps aside from and to.
const WALK_FROM: int = 36
const WALK_TO: int = 84
## Where the husks stand from where the wizard starts, flung to the right (pixels), and round it for the whirl.
const HUSKS: Array[Vector2] = [Vector2(104.0, -18.0), Vector2(122.0, 12.0), Vector2(140.0, -12.0), Vector2(78.0, 12.0), Vector2(58.0, -16.0), Vector2(150.0, 26.0)]
const ROUND: Array[Vector2] = [Vector2(36.0, 8.0), Vector2(-30.0, 22.0), Vector2(-8.0, -36.0), Vector2(30.0, -26.0), Vector2(8.0, 38.0), Vector2(-38.0, -8.0)]
## The crop, half its size each way in layout pixels, and its middle from where the wizard starts, flung right and up.
const HALF: Vector2i = Vector2i(118, 72)
const OFFSET: Vector2 = Vector2(58.0, -16.0)
const HALF_UP: Vector2i = Vector2i(70, 112)
const OFFSET_UP: Vector2 = Vector2(0.0, -70.0)
const HAND: int = 0

var _input: Node = null
var _spells: Node = null
var _wizard: Actor = null
var _husks: Array[Actor] = []
## Every frame's crop, not only the strip's (`user://screenshots/<name>_<frame>.png`), for a film of it.
var film: bool = false


func take() -> void:
	if not await stage():
		return
	await strip([&"flail"], "flail_smash", Vector2.RIGHT)
	await strip([&"flail"], "flail_smash_up", Vector2.UP)
	await strip([&"fire", &"flail"], "flail_smash_fire", Vector2.RIGHT)
	await strip([&"plus_two", &"flail"], "flail_smash_plus_two", Vector2.RIGHT)
	await strip([&"bigger", &"flail"], "flail_smash_bigger", Vector2.RIGHT)
	await whirl()


## A run with player 1 in its first arena, and the crowd.
func stage() -> bool:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return false
	_input = root.get_node("PlayerInput")
	_spells = root.get_node("Spells")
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


## Every enemy of the room's own far off and mindless, so only the crowd is in the picture.
func _clear() -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other == _wizard or _husks.has(other) or not other.data is EnemyBase:
			continue
		other.set_place(_wizard.global_position + Vector2(-900.0, -900.0))
		var mind: Node = other.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()


## The staff of `cards` held along `way` from here, the wizard stepping aside as the ball comes home, saved as `shot_name`.
func strip(cards: Array[StringName], shot_name: String, way: Vector2) -> void:
	var at: Vector2 = _wizard.global_position
	for n in _husks.size():
		_husks[n].set_place(at + HUSKS[n].rotated(way.angle()))
	_wizard.caster.set_staff(HAND, cards)
	_input.call("send_virtual_aim", 0, way)
	_clear()
	await settle(40)
	var up: bool = absf(way.y) > absf(way.x)
	var step_aside: StringName = &"move_right" if up else &"move_up"
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	await _roll(shot_name, at + (OFFSET_UP if up else OFFSET), HALF_UP if up else HALF, step_aside)
	_input.call("send_virtual", 0, &"staff_1", 0.0)
	_wizard.set_place(at)
	await settle(90)


## The whirl a foe keeps: the same card compiled as a foe's.
func whirl() -> void:
	var at: Vector2 = _wizard.global_position
	for n in _husks.size():
		_husks[n].set_place(at + ROUND[n])
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_clear()
	await settle(40)
	var cards: Array[StringName] = [&"flail"]
	_spells.call("install_staff", _wizard.id, 3, _spells.call("compile_staff", cards, STAFF, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], true))
	_spells.call("cast_staff", _wizard.id, 3, at, Vector2.RIGHT, 100.0)
	await _roll("flail_whirl", at, HALF, &"")


## PICTURES crops of `half` round `middle` from now on, a strip saved as `shot_name`; the button of `walk` held meanwhile
## from WALK_FROM to WALK_TO (`&""`: none).
func _roll(shot_name: String, middle: Vector2, half: Vector2i, walk: StringName) -> void:
	var size: Vector2i = half * 2 * sheet_scale()
	var sheet := Image.create(size.x * ROW, size.y * ceili(float(PICTURES) / ROW), false, Image.FORMAT_RGBA8)
	for frame in STEP * PICTURES:
		if walk != &"" and (frame == WALK_FROM or frame == WALK_TO):
			_input.call("send_virtual", 0, walk, 1.0 if frame == WALK_FROM else 0.0)
		if not film and frame % STEP != 0:
			await physics_frame
			continue
		var crop: Image = crop_round(await grab(), on_screen(middle), half)
		crop.convert(Image.FORMAT_RGBA8)
		if film:
			save(crop, "%s_%03d" % [shot_name, frame])
		if frame % STEP == 0:
			var shown: int = frame / STEP
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (shown % ROW), size.y * (shown / ROW)))
	save(sheet, shot_name)
