extends "res://tests/support/screenshot.gd"
## The gardens' trial room (CG1, docs/milestones/castle-gardens.md), entered as the owner enters it: the hub, then
## the developer menu's trial run.
##
## - `gardens_menu`: the developer menu on its Trial runs; `gardens_room`: the room as the party comes in;
##   `gardens_fight`: a fight in it;
## - `gardens_shots`: a plain bolt before and after each kind of bed (top), and a foe's (below);
## - `gardens_beam`: a plain beam across two beds;
## - `gardens_states`: each bed open, burning, burnt, budding, frozen and watered;
## - `gardens_hedge`: the hedge tall, cut, its clippings burning, low, growing;
## - `gardens_elements`: every element's bolt past every bed.

const TRIAL: StringName = &"gardens_trial"
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ELEMENTS: Array[StringName] = [&"", &"fire", &"frost", &"lightning", &"storm", &"water", &"oil", &"void", &"mend"]
## Each bed's element and the middle of its west side: the tall beds of the room.
const BEDS: Array[Array] = [[&"fire", Vector2(320.0, 144.0)], [&"frost", Vector2(560.0, 192.0)], [&"lightning", Vector2(320.0, 390.0)]]
const GAP: int = 4

var _flow: Node = null
var _spells: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud", "Cover"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 300):
		fail("the hub did not start")
		return
	await settle(60)
	var menu: Node = (root.get_node("Hud").call("get_dev_menus") as Node).call("menu", 0)
	menu.call("open_menu")
	menu.call("show_tab", 2)
	for i in 40:
		if menu.call(&"picked").get("id", &"") == TRIAL:
			break
		menu.call("move", Vector2i.DOWN)
	await shot("gardens_menu")
	menu.call("accept")
	if not await wait_for(func() -> bool: return _in_trial(), 900):
		menu.call("accept")
		if not await wait_for(func() -> bool: return _in_trial(), 900):
			fail("the trial run did not start from the hub")
			return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	await settle(150)
	await shot("gardens_room")
	await _fight()
	_clear_foes()
	await _shots()
	await _beam()
	await _elements()
	await _states()
	await _hedges()


func _in_trial() -> bool:
	var biome: Variant = _flow.get("biome")
	return _flow.get("mode") == &"run" and biome != null and biome.map != null and biome.map.room_templates[0] == TRIAL and _flow.call("get_wizard", 0) != null


func _clear_foes() -> void:
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()


func _install(slot: int, cards: Array[StringName]) -> void:
	_spells.call("install_staff", _wizard.id, slot, _spells.call("compile_staff", cards, STAFF))


func _cast(slot: int, at: Vector2, way: Vector2 = Vector2.RIGHT) -> void:
	_spells.call("cast_staff", _wizard.id, slot, at, way, 100.0)


func _fight() -> void:
	_wizard.set_place(Vector2(500.0, 215.0))
	_install(1, [&"plus_two", &"bolt"] as Array[StringName])
	_install(2, [&"beam"] as Array[StringName])
	await settle(100)
	for i in 5:
		_cast(1, Vector2(510.0, 200.0), Vector2(1.0, 0.05))
		await settle(14)
	_cast(2, Vector2(510.0, 210.0), Vector2(1.0, 0.25))
	await settle(12)
	await shot("gardens_fight")
	await settle(90)


## A plain bolt a little before each bed and a little past it; then a foe's, from the other side.
func _shots() -> void:
	var images: Array[Image] = []
	for foe: bool in [false, true]:
		for bed: Array in BEDS:
			var west: Vector2 = bed[1]
			var from: Vector2 = west + (Vector2(150.0, 0.0) if foe else Vector2(-54.0, 0.0))
			var way: Vector2 = Vector2.LEFT if foe else Vector2.RIGHT
			_wizard.set_place(Vector2(west.x + 40.0, west.y + 130.0))
			await settle(100)
			var caster: int = _wizard.id
			if foe:
				var enemy: Actor = RoomContents.make_body(preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")) as Actor
				_wizard.get_parent().add_child(enemy)
				enemy.set_place(from + Vector2(10.0, 10.0))
				await settle(20)
				caster = enemy.id
				_spells.call("install_staff", caster, 1, _spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
			else:
				_install(1, [&"bolt"] as Array[StringName])
			_spells.call("cast_staff", caster, 1, from, way, 100.0)
			await settle(3)
			images.append(crop_round(await grab(), on_screen(west + Vector2(48.0, 0.0)), Vector2i(130, 56)))
			await settle(24)
			images.append(crop_round(await grab(), on_screen(west + Vector2(48.0, 0.0)), Vector2i(130, 56)))
			if foe:
				(_wizard.get_parent().get_child(-1) as Node).queue_free()
			await settle(40)
	save(_sheet(images, 2), "gardens_shots")


func _beam() -> void:
	_wizard.set_place(Vector2(200.0, 200.0))
	_install(2, [&"beam"] as Array[StringName])
	var images: Array[Image] = []
	for from: Vector2 in [Vector2(300.0, 190.0), Vector2(270.0, 390.0)]:
		await settle(110)
		_cast(2, from)
		await settle(10)
		images.append(crop_round(await grab(), on_screen(from + Vector2(140.0, 0.0)), Vector2i(180, 60)))
	save(_sheet(images, 1), "gardens_beam")


func _elements() -> void:
	var images: Array[Image] = []
	for element in ELEMENTS:
		for bed: Array in BEDS:
			var west: Vector2 = bed[1]
			_wizard.set_place(Vector2(west.x + 40.0, west.y + 130.0))
			await settle(70)
			var cards: Array[StringName] = []
			if element != &"":
				cards.append(element)
			cards.append(&"bolt")
			_install(1, cards)
			_cast(1, west + Vector2(-40.0, 0.0))
			await settle(30)
			images.append(crop_round(await grab(), on_screen(west + Vector2(90.0, 0.0)), Vector2i(90, 34)))
	save(_sheet(images, 3), "gardens_elements")


func _touch(element: StringName, at: Vector2) -> void:
	EventBus.of(root).floor_touched.emit(_wizard.id, element, at, 90.0, 0)


func _states() -> void:
	var images: Array[Image] = []
	for bed: Array in BEDS:
		var middle: Vector2 = (bed[1] as Vector2) + Vector2(48.0, 0.0)
		middle.y = 144.0 if bed[0] == &"fire" else 240.0 if bed[0] == &"frost" else 416.0
		_wizard.set_place(middle + Vector2(-90.0, 30.0))
		await settle(110)
		for step: Array in [[&"", 1], [&"fire", 14], [&"", 60], [&"", 790], [&"", 260], [&"frost", 40], [&"", 420], [&"water", 100], [&"", 800]]:
			if step[0] != &"":
				_touch(step[0], middle)
			await settle(step[1])
			if images.size() % 7 < 7 and not (step[0] == &"" and step[1] >= 800) and not (step[0] == &"" and step[1] == 420):
				images.append(crop_round(await grab(), on_screen(middle), Vector2i(60, 100)))
	save(_sheet(images, 7), "gardens_states")


func _hedges() -> void:
	var at: Vector2 = Vector2(496.0, 464.0)
	_wizard.set_place(at + Vector2(-90.0, 30.0))
	await settle(100)
	var hedges: Array[Actor] = []
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"hedge" and Actor.place_of(body as Actor).x < 500.0:
			hedges.append(body as Actor)
	var images: Array[Image] = [crop_round(await grab(), on_screen(at), Vector2i(70, 90))]
	for step: Array in [[&"cut", 40], [&"burning", 40], [&"low", 60], [&"growing", 16], [&"", 60]]:
		if step[0] != &"":
			for hedge in hedges:
				hedge.state_triggers.enter(step[0])
		await settle(step[1])
		images.append(crop_round(await grab(), on_screen(at), Vector2i(70, 90)))
	save(_sheet(images, 6), "gardens_hedge")


func _sheet(images: Array[Image], columns: int) -> Image:
	var cell: Vector2i = images[0].get_size()
	var rows: int = ceili(float(images.size()) / float(columns))
	var sheet := Image.create((cell.x + GAP) * columns, (cell.y + GAP) * rows, false, images[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i((at % columns) * (cell.x + GAP), (at / columns) * (cell.y + GAP)))
	return sheet
