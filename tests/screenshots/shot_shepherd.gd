extends "res://tests/support/screenshot.gd"
## The Shepherd (content/enemies/shepherd/) in the real game, in a room of `--biome=` (default: the gardens):
## - `shepherd_throw`: wool gathers at its hook, the ball flies slowly, and the wizard who stood is a sheep: it is pleased;
## - `shepherd_dodged`: the same ball, walked out of;
## - `shepherd_hook`: its hook's shot, and the wizard drawn to it;
## - `shepherd_wool`: the wool growing back in its hook from its throw to its next wind-up;
## - `shepherd_room_<biome>`: the whole picture as it gathers wool (`--room` takes this alone).
## Its other moves (idle, walk, hurt, daze, death): `shot_enemy_looks.gd -- --enemies=shepherd --no-crowd`.

const SHEPHERD: EnemyBase = preload("res://content/enemies/shepherd/shepherd.tres")
const HOOK: int = 0
const WOOL: int = 1
const CELL: Vector2 = Vector2(210.0, 92.0)
const BODY: Vector2 = Vector2(64.0, 72.0)
const APART: float = 120.0
## Where the two stand, from where the wizard comes in.
const INTO_THE_ROOM: Vector2 = Vector2(110.0, 0.0)
## Frames after its wind-up begins.
const TURNED: Array[int] = [6, 20, 36, 52, 66, 72, 78, 110, 140, 152, 158, 170]
const DODGED: Array[int] = [40, 90, 120, 150, 180, 210]
const HOOKED: Array[int] = [6, 24, 44, 52, 62, 72, 80, 88, 96]
const GROWS: Array[int] = [56, 62, 64, 68, 100, 200, 260, 320, 380, 440, 500, 540]

var _flow: Node = null
var _input: Node = null
var _wizard: Actor = null
var _body: Actor = null
var _at: Vector2 = Vector2.ZERO
var _biome: StringName = &"gardens"


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Actors", "Registry"]):
		return
	var room_alone: bool = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--biome="):
			_biome = StringName(arg.trim_prefix("--biome="))
		room_alone = room_alone or arg == "--room"
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	if not await _start():
		return
	if room_alone:
		await _winds(WOOL)
		for step in 44:
			_hold_places()
			await physics_frame
		await shot("shepherd_room_%s" % _biome)
		return
	await _moments(WOOL, TURNED, "shepherd_throw", false)
	if not _wizard.is_polymorphed():
		fail("the wizard who stood was not turned")
	await wait_for(func() -> bool: return not _wizard.is_polymorphed(), 600)
	await _moments(WOOL, DODGED, "shepherd_dodged", true)
	if _wizard.is_polymorphed():
		fail("the wizard who walked was turned")
	await _moments(HOOK, HOOKED, "shepherd_hook", false)
	await _moments(WOOL, GROWS, "shepherd_wool", true, true)


## A run of one room of the biome with nobody else in it, the wizard and the Shepherd in its middle.
func _start() -> bool:
	for item: Resource in root.get_node("Registry").call("get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != _biome or not room.hosts(&"fight"):
			continue
		_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
		if not _flow.call("start_run", 0):
			break
		await settle(90)
		_wizard = _flow.call("get_wizard", 0) as Actor
		if _wizard == null:
			break
		_wizard.health.grow(100000.0)
		_at = _wizard.projectiles.grid().nearest_ground(_wizard.global_position + INTO_THE_ROOM, 12.0)
		_body = _flow.call("_stand_enemy", _flow.get("world"), SHEPHERD, _at + Vector2(APART, 0.0)) as Actor
		if _body == null:
			break
		_body.health.grow(100000.0)
		return true
	fail("no Shepherd in a %s room" % _biome)
	return false


## Until its staff `hand` winds up, the two held in their places.
func _winds(hand: int) -> void:
	var waited: int = 0
	while not _body.caster.is_winding(hand):
		_hold_places()
		await physics_frame
		waited += 1
		if waited > 1800:
			fail("its staff %d wound nothing up" % hand)
			return


## Its next cast of its staff `hand`, a cell at each of `moments` (of its body `alone`); the wizard walks up once wool
## has left, if it `dodges`.
func _moments(hand: int, moments: Array[int], file: String, dodges: bool, alone: bool = false) -> void:
	await _winds(hand)
	var start: int = Engine.get_physics_frames()
	var cells: Array[Image] = []
	while cells.size() < moments.size():
		var step: int = Engine.get_physics_frames() - start
		if step < (80 if hand == WOOL else 50):
			_hold_places()
		elif alone:
			Actor.set_place_of(_body, _at + Vector2(APART, 0.0))
		_input.call("send_virtual", 0, &"move_up", 1.0 if dodges and step >= 90 and step < 170 else 0.0)
		if step < moments[cells.size()]:
			await physics_frame
			continue
		cells.append(_cell(await grab(), BODY if alone else CELL, Vector2(APART, -24.0) if alone else Vector2(APART * 0.5, -16.0)))
	_input.call("send_virtual", 0, &"move_up", 0.0)
	_save(cells, file, 6 if alone else 3)


func _hold_places() -> void:
	Actor.set_place_of(_wizard, _at)
	Actor.set_place_of(_body, _at + Vector2(APART, 0.0))


func _cell(image: Image, span: Vector2, from: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var to_image: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var scale: float = on_screen(_at + Vector2(1.0, 0.0)).x - on_screen(_at).x
	var size := Vector2i(span * scale * to_image)
	var middle := Vector2i(on_screen(_at + from) * to_image)
	return image.get_region(Rect2i((middle - size / 2).clamp(Vector2i.ZERO, image.get_size() - size), size))


func _save(cells: Array[Image], file: String, columns: int) -> void:
	var size: Vector2i = cells[0].get_size()
	var rows: int = ceili(float(cells.size()) / float(columns))
	var sheet := Image.create_empty((size.x + 4) * columns - 4, (size.y + 4) * rows - 4, false, cells[0].get_format())
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * (size + Vector2i(4, 4)))
	save(sheet, file)
