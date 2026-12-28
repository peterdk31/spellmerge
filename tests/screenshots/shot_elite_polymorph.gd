extends "res://tests/support/screenshot.gd"
## The elite Rime Crook that turns players into sheep (content/enemies/rime_crook/, gameplay/feel/wool_winds.gd), in
## the crypt's first arena:
## - `elite_polymorph`: wool gathers at its crook, the ball flies slowly, and the wizard who stood still is a sheep;
## - `elite_polymorph_dodged`: the same ball, walked out of;
## - `elite_polymorph_room`: the whole picture as it gathers.

const CROOK: EnemyBase = preload("res://content/enemies/rime_crook/rime_crook.tres")
const HAND: int = 2
const CELL: Vector2 = Vector2(210.0, 92.0)
const APART: float = 120.0
## Frames after its wind-up begins.
const TURNED: Array[int] = [6, 20, 36, 52, 66, 72, 78, 110, 140, 152, 158, 170]
const DODGED: Array[int] = [40, 90, 120, 150, 180, 210]

var _flow: Node = null
var _input: Node = null
var _wizard: Actor = null
var _crook: Actor = null
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Actors"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	_flow.call("start_run", 0)
	await settle(30)
	_wizard = _flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	if not await wait_for(func() -> bool: return _foes().size() >= 3, 600):
		fail("the arena's foes did not come")
		return
	_at = _wizard.global_position
	_wizard.health.grow(100000.0)
	for foe in _foes():
		foe.health.grow(100000.0)
		# (The body's child, so it is freed with it: a node left at the exit is an error in the daily build.)
		var still := Still.new()
		foe.add_child(still)
		foe.drive(still)
		Actor.set_place_of(foe, _at + Vector2(-500.0, 0.0))
	_crook = _flow.call("_stand_enemy", _flow.get("world"), CROOK, _wizard.position + Vector2(APART, 0.0), false, &"bigger") as Actor
	if _crook == null or not _crook.has_elite_staff:
		fail("no elite with its wool stands")
		return
	_crook.health.grow(100000.0)
	await _throw(TURNED, "elite_polymorph", false)
	if not _wizard.is_polymorphed():
		fail("the wizard who stood was not turned")
	await wait_for(func() -> bool: return not _wizard.is_polymorphed(), 600)
	await _throw(DODGED, "elite_polymorph_dodged", true)
	if _wizard.is_polymorphed():
		fail("the wizard who walked was turned")


## Its next throw, a cell at each of `moments`; the wizard walks up once it has left, if it `dodges`.
func _throw(moments: Array[int], file: String, dodges: bool) -> void:
	var waited: int = 0
	while not _crook.caster.is_winding(HAND):
		_hold_places()
		await physics_frame
		waited += 1
		if waited > 1500:
			fail("it gathered no wool")
			return
	var start: int = Engine.get_physics_frames()
	var cells: Array[Image] = []
	while cells.size() < moments.size():
		var step: int = Engine.get_physics_frames() - start
		if step < 80:
			_hold_places()
		_input.call("send_virtual", 0, &"move_up", 1.0 if dodges and step >= 90 and step < 170 else 0.0)
		if step < moments[cells.size()]:
			await physics_frame
			continue
		cells.append(_cell(await grab()))
		if not dodges and cells.size() == 3:
			await shot("elite_polymorph_room")
	_save(cells, file, 3)


## The two where the picture wants them, and none of its other spells.
func _hold_places() -> void:
	Actor.set_place_of(_wizard, _at)
	Actor.set_place_of(_crook, _at + Vector2(APART, 0.0))


func _foes() -> Array[Actor]:
	var out: Array[Actor] = []
	for node: Node in _flow.get("_enemies"):
		if node is Actor:
			out.append(node as Actor)
	return out


func _cell(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var to_image: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var scale: float = on_screen(_at + Vector2(1.0, 0.0)).x - on_screen(_at).x
	var size := Vector2i(CELL * scale * to_image)
	var middle := Vector2i(on_screen(_at + Vector2(APART * 0.5, -16.0)) * to_image)
	return image.get_region(Rect2i((middle - size / 2).clamp(Vector2i.ZERO, image.get_size() - size), size))


func _save(cells: Array[Image], file: String, columns: int) -> void:
	var size: Vector2i = cells[0].get_size()
	var rows: int = ceili(float(cells.size()) / float(columns))
	var sheet := Image.create_empty((size.x + 4) * columns - 4, (size.y + 4) * rows - 4, false, cells[0].get_format())
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * (size + Vector2i(4, 4)))
	save(sheet, file)


## Stands.
class Still:
	extends ActorController

	func think(_actor: Actor, _delta: float) -> void:
		pass
