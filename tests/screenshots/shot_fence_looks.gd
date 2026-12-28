extends "res://tests/support/screenshot.gd"
## What a fence is made of (gameplay/feel/fence.gdshader), in the real game, on one floor a run (`-- --floor=stone`,
## the default, or `sand`): each kind cast as two runes with the card, `fence_<floor>_<kind>` a strip of moments at
## `ZOOM` times the game's size, the last ones struck by a crate that stands in it; and `fence_<floor>_all`, the
## whole picture at the game's size with every kind laid out at once. `--kinds=fire,frost` takes only those.
## `all`, on its own (the beach has the room for it), takes that whole picture.

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const CRATE := preload("res://content/props/crate/idle@2x.svg")
## Each floor's room (the crypt's dark stone; the beach's bright sand), and where in it the fences stand.
const ROOMS: Dictionary[String, RoomBase] = {"stone": PINNED_ROOM, "sand": preload("res://content/rooms/shore/shore_trial/shore_trial.tres")}
const MIDDLES: Dictionary[String, Vector2] = {"stone": Vector2(378.0, 300.0), "sand": Vector2(290.0, 275.0)}
## The middle of the picture with all of them, on the beach.
const ALL_MIDDLE := Vector2(420.0, 300.0)
## Each kind: the cards before the rune at either end, and who casts them (a seat).
const KINDS: Dictionary[String, Array] = {
	"plain": [[], [], 0, 0],
	"plain_two": [[], [], 0, 1],
	"fire": [[&"fire"], [&"fire"], 0, 0],
	"frost": [[&"frost"], [&"frost"], 0, 0],
	"lightning": [[&"lightning"], [&"lightning"], 0, 0],
	"void": [[&"void"], [&"void"], 0, 0],
	"water": [[&"water"], [&"water"], 0, 0],
	"storm": [[&"storm"], [&"storm"], 0, 0],
	"oil": [[&"oil"], [&"oil"], 0, 0],
	"mend": [[&"mend"], [&"mend"], 0, 0],
	"fire_frost": [[&"fire"], [&"frost"], 0, 1],
	"fire_plain": [[&"fire"], [], 0, 1],
	"three": [[&"fire", &"lightning"], [&"water"], 0, 1],
}
## The way each strip's fence runs, and how long it is (px); a rune stands RUNE_OUT ahead of its caster.
const LONG: float = 84.0
const RUNE_OUT: float = 28.0
const MOMENTS: Array[int] = [8, 30, 41, 52]
const HALF := Vector2i(62, 34)
const ZOOM: int = 3

var _flow: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizards: Array[Actor] = []
var _floor: String = "stone"


func _init() -> void:
	pin_room = false
	# Its few shaders are compiled as they are first drawn.
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Registry", "Hud"]):
		return
	var only: PackedStringArray = KINDS.keys()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--floor="):
			_floor = argument.get_slice("=", 1)
		elif argument.begins_with("--kinds="):
			only = argument.get_slice("=", 1).split(",")
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	if not await _enter():
		return
	for kind: String in only:
		if kind == "all":
			await _all()
		else:
			await _strip(kind)


func _enter() -> bool:
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ROOMS[_floor], &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null, 600):
		fail("the floor did not start")
		return false
	await settle(60)
	(root.get_node("Hud") as CanvasLayer).visible = false
	if _floor == "sand":
		var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
		run.wait = 1.0e9
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		wizard.health.invincible = true
		wizard.set_place(MIDDLES[_floor] + Vector2(-90.0 + 60.0 * seat, 170.0 if _floor == "sand" else 90.0))
		_wizards.append(wizard)
	await settle(120)
	return true


## Lays a rune of `seat` with `with` before it at `at`.
func _post(seat: int, with: Array, at: Vector2) -> void:
	var cards: Array[StringName] = [&"fence"]
	cards.append_array(with)
	cards.append(&"rune")
	_spells.call("install_staff", _wizards[seat].id, 3, _spells.call("compile_staff", cards, STAFF))
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	if int(_spells.call("cast_staff", _wizards[seat].id, 3, at - Vector2(RUNE_OUT, 0.0), Vector2.RIGHT, 100.0)) < 0:
		fail("a rune was not laid")


func _fence(kind: String, from: Vector2, to: Vector2) -> void:
	var of: Array = KINDS[kind]
	_post(of[2], of[0], from)
	_post(of[3], of[1], to)


func _crate(at: Vector2) -> Sprite2D:
	var crate := Sprite2D.new()
	crate.texture = CRATE
	crate.scale = Vector2.ONE * 0.5
	_wizards[0].get_parent().add_child(crate)
	Actor.set_place_of(crate, at)
	_shots.call("add_target", crate, 10.0, 1)
	return crate


func _strip(kind: String) -> void:
	_shots.call("clear")
	await settle(20)
	var middle: Vector2 = MIDDLES[_floor]
	_fence(kind, middle - Vector2(LONG * 0.5, 0.0), middle + Vector2(LONG * 0.5, 0.0))
	var pictures: Array[Image] = []
	var crate: Sprite2D = null
	for tick: int in MOMENTS[-1] + 1:
		if tick == 34:
			crate = _crate(middle + Vector2(0.0, 6.0))
		await physics_frame
		if MOMENTS.has(tick):
			pictures.append(crop_round(await grab(), on_screen(middle), HALF))
	_shots.call("remove_target", crate)
	crate.queue_free()
	var size: Vector2i = pictures[0].get_size()
	var sheet := Image.create_empty((size.x + 4) * pictures.size() - 4, size.y, false, pictures[0].get_format())
	for n in pictures.size():
		sheet.blit_rect(pictures[n], Rect2i(Vector2i.ZERO, size), Vector2i((size.x + 4) * n, 0))
	if ZOOM > sheet_scale():
		sheet.resize(sheet.get_width() * ZOOM / sheet_scale(), sheet.get_height() * ZOOM / sheet_scale(), Image.INTERPOLATE_NEAREST)
	save(sheet, "fence_%s_%s" % [_floor, kind])


## Every kind at once, at the game's size: rows of them, each leaning its own way.
func _all() -> void:
	_shots.call("clear")
	await settle(20)
	var n: int = 0
	for kind: String in KINDS:
		@warning_ignore("integer_division")
		var at: Vector2 = ALL_MIDDLE + Vector2(-216.0 + 108.0 * (n % 5), -84.0 + 76.0 * (n / 5))
		var lean: Vector2 = Vector2.from_angle([0.0, 0.5, -0.5][n % 3]) * 32.0
		_fence(kind, at - lean, at + lean)
		n += 1
	await settle(40)
	save(await grab(), "fence_%s_all" % _floor)
