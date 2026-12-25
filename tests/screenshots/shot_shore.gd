extends "res://tests/support/screenshot.gd"
## The beach's trial room (BJ1, docs/milestones/third-place.md), entered as the owner enters it: the hub,
## then the developer menu's trial run.
##
## - `shore_menu`: the developer menu on its Trial runs; `shore_room`: the room as the party comes in;
## - `shore_wave_strip`: one wave passing, a frame a row: the foam running up, standing, the wave over
##   it, the wave past and the soaked sand it leaves;
## - `shore_thickets`: a wall of thickets catching, burning, burnt, and coming up again;
## - `shore_elements_<n>`: every element's bolt, beam and slam, a foe's bolt and a foe's lane, on the crypt's floor
##   (left), and on the sand (right).

const TRIAL: StringName = &"shore_trial"
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning", &"storm", &"oil", &"void", &"mend", &"", &"water"]
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const DUMMY: EnemyBase = preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const HALF := Vector2i(120, 62)
const GAP: int = 4
## Where the wizard stands to throw: dry sand above the tide's reach, and the arena's open floor.
const SAND_AT: Vector2 = Vector2(480.0, 396.0)

var _flow: Node = null
var _spells: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Tide", "Hud"]):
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
	menu.call("move", Vector2i.DOWN)
	menu.call("move", Vector2i.DOWN)
	menu.call("accept")
	pick_dev_row(menu, TRIAL)
	await shot("shore_menu")
	menu.call("accept")
	if not await wait_for(func() -> bool: return _in_trial(), 900):
		fail("the trial run did not start from the hub")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	await settle(150)
	await shot("shore_room")
	await _wave()
	_clear_foes()
	await _burn()
	(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	await settle(900)
	var sand: Array[Image] = await _elements(SAND_AT)
	_flow.call("stop_run")
	await settle(10)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), PINNED_ROOM, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0):
		fail("the crypt's room did not start")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	await settle(150)
	var crypt: Array[Image] = await _elements(Actor.place_of(_wizard) + Vector2(-40.0, -40.0))
	for sheet in 3:
		var images: Array[Image] = []
		for at in range(sheet * 3, sheet * 3 + (4 if sheet == 2 else 3)):
			images.append(crypt[at])
			images.append(sand[at])
		save(_sheet(images, 2), "shore_elements_%d" % (sheet + 1))


func _in_trial() -> bool:
	var biome: Variant = _flow.get("biome")
	return _flow.get("mode") == &"run" and biome != null and biome.map != null and biome.map.room_templates[0] == TRIAL and _flow.call("get_wizard", 0) != null


## Every enemy but the dummies out of the pictures.
func _clear_foes() -> void:
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()


func _wave() -> void:
	_wizard.set_place(Vector2(380.0, 300.0))
	var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
	run.clock = maxf(run.clock, run.wait - 2.0)
	if not await wait_for(func() -> bool: return run.phase == TideRun.Phase.COMING, 300):
		fail("no wave came")
		return
	var images: Array[Image] = []
	for moment: float in [0.5, 1.6, 2.35, 2.9, 3.4, 4.2, 6.5]:
		while run.clock < moment and run.phase == TideRun.Phase.COMING:
			await physics_frame
		if moment > 4.0:
			await settle(40)
		images.append(crop_round(await grab(), on_screen(Vector2(330.0, 290.0)), Vector2i(300, 80)))
	save(_sheet(images, 1), "shore_wave_strip")


func _burn() -> void:
	_wizard.set_place(Vector2(600.0, 340.0))
	await settle(90)
	var wall: Array[Actor] = []
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"thicket":
			wall.append(body as Actor)
	var images: Array[Image] = [await _of_wall()]
	wall[5].state_triggers.enter(&"burning")
	for frames: int in [25, 60, 60, 60, 120, 1080, 130, 90]:
		await settle(frames)
		images.append(await _of_wall())
	save(_sheet(images, 5), "shore_thickets")


func _of_wall() -> Image:
	return crop_round(await grab(), on_screen(Vector2(656.0, 205.0)), Vector2i(60, 110))


func _elements(at: Vector2) -> Array[Image]:
	var images: Array[Image] = []
	for element in ELEMENTS:
		_wizard.set_place(at)
		await settle(130)
		var with: Array[StringName] = []
		if element != &"":
			with.append(element)
		var foe: Actor = null
		if element == &"":
			foe = RoomContents.make_body(DUMMY) as Actor
			_wizard.get_parent().add_child(foe)
			foe.set_place(at + Vector2(150.0, 0.0))
			await settle(100)
		var slot: int = 1
		for carrier: StringName in [&"beam", &"hammer", &"bolt"]:
			_spells.call("install_staff", _wizard.id, slot, _spells.call("compile_staff", with + ([carrier] as Array[StringName]), STAFF))
			slot += 1
		await settle(4)
		_spells.call("cast_staff", _wizard.id, 2, at, Vector2.LEFT, 100.0)
		for shots in 3:
			_spells.call("cast_staff", _wizard.id, 3, at + Vector2(0.0, 26.0), Vector2.RIGHT, 100.0)
			await settle(6)
		_spells.call("cast_staff", _wizard.id, 1, at + Vector2(0.0, -26.0), Vector2.RIGHT, 100.0)
		await settle(4)
		images.append(crop_round(await grab(), on_screen(at + Vector2(55.0, -5.0)), HALF))
		if foe != null:
			foe.queue_free()
	images.append(await _lane(at))
	return images


## An imp's wind-up with its lane shown (the "Enemy attack warnings" setting on).
func _lane(at: Vector2) -> Image:
	await settle(300)
	EventBus.of(root).enemy_telegraphs_changed.emit(true)
	_wizard.set_place(at)
	var foe: Actor = RoomContents.make_body(IMP) as Actor
	_wizard.get_parent().add_child(foe)
	foe.set_place(at + Vector2(110.0, 0.0))
	if not await wait_for(func() -> bool: return foe.caster.is_winding(0), 600):
		fail("the imp did not wind up")
	await settle(14)
	var image: Image = crop_round(await grab(), on_screen(at + Vector2(55.0, -5.0)), HALF)
	EventBus.of(root).enemy_telegraphs_changed.emit(false)
	foe.queue_free()
	return image


func _sheet(images: Array[Image], columns: int) -> Image:
	var cell: Vector2i = images[0].get_size()
	var rows: int = ceili(float(images.size()) / float(columns))
	var sheet := Image.create((cell.x + GAP) * columns, (cell.y + GAP) * rows, false, images[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i((at % columns) * (cell.x + GAP), (at / columns) * (cell.y + GAP)))
	return sheet
