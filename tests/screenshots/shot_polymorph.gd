extends "res://tests/support/screenshot.gd"
## The Polymorph card and its sheep (content/spells/carriers/polymorph/, gameplay/feel/sheep_look.gd; the owner,
## 2026-12-27), in the crypt's first arena, each a strip of moments left to right:
## - `polymorph_hit`: the shot flies, hits a foe, and the foe is a sheep;
## - `polymorph_walk`: a sheep walks each way, grazes and hops when it is hurt;
## - `polymorph_back`: it trembles and is itself again, its wool flying off;
## - `polymorph_player`: a wizard turned, walking by its own stick, and itself again;
## - `polymorph_elites`: elites' own heads as tails, each seen from the side, the front and behind, in their outline;
## and `polymorph_room`: the whole picture, every foe a sheep and the wizard too.

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
## The seconds it is one here.
const FOR: float = 5.0
const ELITES: Array[StringName] = [&"ember_imp", &"rime_crook", &"parasol", &"candelabra"]
const CELL: Vector2 = Vector2(110.0, 84.0)
const CELL_UP: float = 14.0
const HIT: Array[int] = [16, 28, 36, 38, 40, 43, 47, 52, 60, 80]
const BACK: Array[int] = [2, 8, 16, 30, 44, 51, 53, 56, 60, 66, 74, 90]
const PLAYER: Array[int] = [2, 6, 12, 24, 60, 90, 150, 240, 298, 303, 310, 330]

var _spells: Node = null
var _input: Node = null
var _wizard: Actor = null
var _others: Array[Actor] = []
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Actors"]):
		return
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
		return
	if not await wait_for(func() -> bool: return _foes().size() >= 3, 600):
		fail("the arena's foes did not come")
		return
	_at = _wizard.global_position
	_others = _foes()
	for body: Actor in [_wizard] + _others:
		body.health.grow(100000.0)
		if body != _wizard:
			body.drive(own_mind())
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	for body in _others:
		Actor.set_place_of(body, _at + Vector2(-500.0, 0.0))
	await _hit()
	await _walk()
	await _back()
	await _player()
	await _room()
	await _elites()


func own_mind() -> Walker:
	var mind := Walker.new()
	root.add_child(mind)
	return mind


func _hit() -> void:
	Actor.set_place_of(_others[0], _at + Vector2(62.0, 0.0))
	await settle(60)
	var ids: Array[StringName] = [&"polymorph"]
	_spells.call("install_staff", _wizard.id, 3, _spells.call("compile_staff", ids, STAFF))
	var from: Vector2 = _at + Vector2(0.0, -8.0)
	_spells.call("set_aim", _wizard.id, from, Vector2.RIGHT)
	_spells.call("cast_staff", _wizard.id, 3, from, Vector2.RIGHT, 1000.0)
	await _strip(HIT, "polymorph_hit", func() -> Vector2: return _at + Vector2(44.0, 0.0))
	if not _others[0].is_polymorphed():
		fail("the foe was not turned")


func _walk() -> void:
	var foe: Actor = _others[0]
	var mind := foe.controller as Walker
	var cells: Array[Image] = []
	Polymorph.turn(foe, SHEEP, FOR)
	for n in 8:
		_again(foe)
		mind.way = Vector2.from_angle(float(n) * TAU / 8.0)
		Actor.set_place_of(foe, _at + Vector2(40.0, 0.0) - mind.way * 12.0)
		await settle(20 + n * 3)
		cells.append(_cell(await grab(), foe.global_position))
	mind.way = Vector2.ZERO
	_again(foe)
	for wait: int in [40, 60, 60, 60]:
		await settle(wait)
		cells.append(_cell(await grab(), foe.global_position))
	root.get_node("Combat").call("hit", _wizard.id, foe, 5.0)
	for wait: int in [4, 5, 5, 8]:
		await settle(wait)
		cells.append(_cell(await grab(), foe.global_position))
	_save(cells, "polymorph_walk", 8)


func _back() -> void:
	var foe: Actor = _others[0]
	_again(foe)
	foe.polymorph.left = 0.85
	await _strip(BACK, "polymorph_back", func() -> Vector2: return foe.global_position)


func _player() -> void:
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	Actor.set_place_of(_others[0], _at + Vector2(-500.0, 0.0))
	await settle(30)
	Polymorph.turn(_wizard, SHEEP, FOR)
	await _strip(PLAYER, "polymorph_player", func() -> Vector2: return _wizard.global_position, func(step: int) -> void:
		_input.call("send_virtual", 0, &"move_right", 1.0 if step > 70 and step < 220 else 0.0))
	_input.call("send_virtual", 0, &"move_right", 0.0)


func _room() -> void:
	for n in _others.size():
		var way: Vector2 = Vector2.from_angle(float(n) * 2.4)
		Actor.set_place_of(_others[n], _at + way * Vector2(70.0, 46.0) * (0.7 + 0.18 * float(n)))
		(_others[n].controller as Walker).way = way.orthogonal() * float(n % 3)
		if _others[n].polymorph != null:
			_others[n].polymorph.drop()
	await settle(30)
	for body in _others:
		Polymorph.turn(body, SHEEP, FOR)
	if _wizard.polymorph != null:
		_wizard.polymorph.drop()
	await shot("polymorph_room_1")
	await settle(6)
	await shot("polymorph_room_2")
	Polymorph.turn(_wizard, SHEEP, FOR)
	await settle(40)
	await shot("polymorph_room_3")


func _elites() -> void:
	for body in _others:
		Actor.set_place_of(body, _at + Vector2(-500.0, 0.0))
	var cells: Array[Image] = []
	for id: StringName in ELITES:
		var data := root.get_node("Registry").call("get_resource", &"enemies", id) as EnemyBase
		if data == null:
			fail("no enemy %s" % id)
			return
		var foe := (data.elite_scene if data.elite_scene != null else data.scene).instantiate() as Actor
		foe.data = data
		foe.elite_card = &"bolt"
		foe.position = _at + Vector2(40.0, 0.0)
		_wizard.get_parent().add_child(foe)
		var mind: Walker = own_mind()
		foe.drive(mind)
		await settle(90)
		Polymorph.turn(foe, SHEEP, FOR)
		_again(foe)
		for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			mind.way = way
			Actor.set_place_of(foe, _at + Vector2(40.0, 0.0) - way * 8.0)
			await settle(20)
			cells.append(_cell(await grab(), foe.global_position))
		foe.queue_free()
	_save(cells, "polymorph_elites", 6)


## A sheep afresh, with no puff.
func _again(foe: Actor) -> void:
	foe.polymorph.kind = SHEEP
	foe.polymorph.seconds = 5.0
	foe.polymorph.left = 4.4
	foe.polymorph.age = 0.6
	foe.view_due = true


func _strip(shown: Array[int], name: String, where: Callable, each: Callable = Callable()) -> void:
	var cells: Array[Image] = []
	var start: int = Engine.get_physics_frames()
	while cells.size() < shown.size():
		var step: int = Engine.get_physics_frames() - start
		if each.is_valid():
			each.call(step)
		if step >= shown[cells.size()]:
			cells.append(_cell(await grab(), where.call()))
		else:
			await physics_frame
	_save(cells, name, 6)


func _cell(image: Image, spot: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var to_image: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var scale: float = on_screen(spot + Vector2(1.0, 0.0)).x - on_screen(spot).x
	var size := Vector2i(CELL * scale * to_image)
	var middle := Vector2i(on_screen(spot - Vector2(0.0, CELL_UP)) * to_image)
	return image.get_region(Rect2i((middle - size / 2).clamp(Vector2i.ZERO, image.get_size() - size), size))


func _save(cells: Array[Image], name: String, columns: int) -> void:
	var size: Vector2i = cells[0].get_size()
	var rows: int = ceili(float(cells.size()) / float(columns))
	var sheet := Image.create_empty((size.x + 4) * columns - 4, (size.y + 4) * rows - 4, false, cells[0].get_format())
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * (size + Vector2i(4, 4)))
	save(sheet, name)


func _foes() -> Array[Actor]:
	var out: Array[Actor] = []
	var actors: Node = root.get_node("Actors")
	var ids := PackedInt32Array()
	ids.resize(256)
	for n in int(actors.call("open_ids", ids)):
		var body := actors.call("node_of", ids[n]) as Actor
		if body != null and body.home_controller is AIController and body.prop == null:
			out.append(body)
	return out


## Walks as it is told.
class Walker:
	extends ActorController
	var way: Vector2 = Vector2.ZERO

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = way
		if way != Vector2.ZERO:
			actor.intent.aim = way
