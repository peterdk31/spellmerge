extends "res://tests/support/screenshot.gd"
## Films of the healing fountains and the gardens' statue, a picture every third frame into `user://film/<part>/`. Run
## once on one look and once on another, the two lie side by side frame for frame: nothing in the game reads a look.
##
## `-- --part=<a part of ROOMS>[,<another>]`: `crypt`, `graveyard`, `gardens`, `beach` (a pool full, someone in it as it
## is drunk to half, still, then to dry; `beach_mirrored`: its other basin), `statue` (the wizard who pours).
## `--every=3`: how many frames apart; `--frames=`: only so many; `--low`: the effects' Low row; `--spell`: spells cast past
## the pool while it is full. What lies round the pool or the statue is saved from the same picture into `<part>_close`, CLOSE px, to be drawn bigger.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ROOMS: Dictionary[String, StringName] = {
	"crypt": &"crypt_fountain",
	"graveyard": &"grave_fountain",
	"gardens": &"gardens_fountain",
	"beach": &"shore_fountain",
	"beach_mirrored": &"shore_fountain",
	"statue": &"gardens_fountain",
}
## When what happens at a pool happens (frames): it stands full, is drunk to half, stands, is drunk to dry, stands.
const FULL: int = 150
const DRINK: int = 90
const HOLD: int = 81
const LAST: int = FULL + (DRINK + HOLD) * 2
const STATUE_FRAMES: int = 180
## Where whoever drinks stands from the pool's middle, and where they wait (world px).
const IN_IT := Vector2(16.0, 10.0)
const BESIDE := Vector2(-20.0, 62.0)
## How much of the picture a close film shows (px).
const CLOSE := Vector2i(320, 180)

var _flow: Node = null
var _wizard: Actor = null
var _part: String = ""
var _taken: int = 0
var _every: int = 3
var _most: int = 1 << 30
## The middle of the close film (world px).
var _close: Vector2 = Vector2.ZERO


func _init() -> void:
	pin_room = false
	# Its few shaders are compiled as they are first drawn, before the film begins.
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Spells", "Hud"]):
		return
	var parts: String = ""
	var low: bool = false
	var spell: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			parts = argument.get_slice("=", 1)
		elif argument.begins_with("--every="):
			_every = int(argument.get_slice("=", 1))
		elif argument.begins_with("--frames="):
			_most = int(argument.get_slice("=", 1))
		low = low or argument == "--low"
		spell = spell or argument == "--spell"
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var feel: Node = root.get_node("Feel")
	feel.call("set_spell_light", true)
	if low:
		feel.call("set_effects_mode", EffectsSetting.LOW)
	for part: String in parts.split(",", false):
		_part = part
		_taken = 0
		if not await _enter(ROOMS[part], 1 if part == "beach_mirrored" else 0):
			return
		if part == "statue":
			await _statue()
		else:
			await _pool(spell)
		_flow.call("stop_run")
		await settle(10)


func _enter(room: StringName, mirror: int) -> bool:
	var map := BiomeMap.new()
	map.add_room(room, Vector2.ZERO, mirror, &"fountain")
	map.work_out_depths()
	if not _flow.call("start_biome", 0, map, [RoomFight.new()] as Array[RoomFight]):
		fail("%s did not start" % room)
		return false
	await _wait(60)
	_wizard = _flow.call("get_wizard", 0) as Actor
	root.get_node("Hud").set("visible", false)
	return true


func _statue() -> void:
	var statue: Node2D = null
	for body: Node in root.find_children("*", "", true, false):
		var prop: Variant = body.get("prop")
		if body is Actor and prop is PropBase and (prop as PropBase).id == &"garden_spout":
			statue = body as Node2D
	if statue == null:
		fail("no statue")
		return
	var at: Vector2 = statue.global_position
	_wizard.set_place(at + Vector2(70.0, 34.0))
	await _wait(90)
	_close = at + Vector2(6.0, -26.0)
	await _roll(STATUE_FRAMES, func(_at: int) -> void: pass)


func _pool(spell: bool) -> void:
	var pool: Node = root.get_node("Feel").call("special_rooms").call("pool_of", 0)
	if pool == null:
		fail("no pool")
		return
	var middle: Vector2 = (pool.get("area") as Rect2).get_center()
	_wizard.set_place(middle + BESIDE)
	await _wait(90)
	_close = middle
	var spells: Node = root.get_node("Spells")
	if spell:
		spells.call("install_staff", _wizard.id, 1, spells.call("compile_staff", [&"fire", &"bolt"] as Array[StringName], STAFF))
	await _roll(LAST, func(at: int) -> void:
		if spell and at < FULL and at % 40 == 20:
			spells.call("cast_staff", _wizard.id, 1, middle + Vector2(-90.0, -20.0), Vector2.RIGHT, 100.0)
		var drunk: float = 0.5 * (clampf(float(at - FULL) / DRINK, 0.0, 1.0) + clampf(float(at - FULL - DRINK - HOLD) / DRINK, 0.0, 1.0))
		pool.set("wanted", 1.0 - drunk)
		var into: float = clampf(float(at - FULL + 40) / 40.0, 0.0, 1.0)
		_wizard.set_place(middle + BESIDE.lerp(IN_IT, into)))


## `frames` frames go by, only the last of them drawn (needs --fixed-fps 60, as `_roll`).
func _wait(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	await settle(maxi(frames - 20, 0))
	RenderingServer.render_loop_enabled = true
	await settle(mini(frames, 20))


## `frames` frames of the film, `each` called before each with the frame's number.
func _roll(frames: int, each: Callable) -> void:
	for at in mini(frames, _most):
		each.call(at)
		if at % _every == 0:
			var image: Image = await grab()
			image.convert(Image.FORMAT_RGB8)
			_save(image, _part)
			var corner: Vector2i = Vector2i(on_screen(_close) * Vector2(image.get_size()) / root.get_visible_rect().size) - CLOSE / 2
			_save(image.get_region(Rect2i(corner.clamp(Vector2i.ZERO, image.get_size() - CLOSE), CLOSE)), _part + "_close")
			_taken += 1
			# The picture is taken within its frame: on to the next, as below.
			await settle(1)
		else:
			# Only what is saved is drawn, but for the frame before it (what is handed to the drawing server a frame late).
			# Needs --fixed-fps 60: a frame not drawn takes no time of its own.
			RenderingServer.render_loop_enabled = at % _every >= _every - 2
			await settle(1)
			RenderingServer.render_loop_enabled = true


func _save(image: Image, folder: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://film/%s" % folder)
	image.save_jpg("user://film/%s/%04d.jpg" % [folder, _taken], 0.98)
