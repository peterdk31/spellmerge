extends "res://tests/support/screenshot.gd"
## The two general pieces for bosses (BJ6, docs/milestones/third-place.md), on the Castaway's body in the beach's
## trial room:
##
## - `boss_front_open`: beams and bolts stopped at its open parasol, a frame a cell;
## - `boss_front_round`: the same from its side, which it does not cover; `boss_front_shut`: from its front, shut;
## - `boss_props_up`: its phase sets the thickets, from the left to the right.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const MOMENTS: BodyMoments = preload("res://content/bosses/castaway/moments.tres")
const TRIAL: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
const AT: Vector2 = Vector2(480.0, 396.0)
const HALF := Vector2i(120, 80)
const GAP: int = 4

var _flow: Node = null
var _spells: Node = null
var _wizard: Actor = null
var _boss: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Tide"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), TRIAL))
	if not _flow.call("start_run", 0):
		fail("the beach did not start")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.invincible = true
	await settle(150)
	(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	await settle(4)
	_stand_boss()
	_spells.call("install_staff", _wizard.id, 1, _spells.call("compile_staff", [&"beam"] as Array[StringName], STAFF))
	_spells.call("install_staff", _wizard.id, 2, _spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	_wizard.set_place(AT + Vector2(-105.0, 0.0))
	await settle(240)
	await _throw(Vector2(-105.0, -20.0), "boss_front_open")
	_boss.front_guard.turn_speed = 0.0
	await _throw(Vector2(100.0, -20.0), "boss_front_round")
	_boss.front_guard.take_phase(EnemyPhase.Front.SHUT)
	await settle(60)
	await _throw(Vector2(-105.0, -20.0), "boss_front_shut")
	await _raise()


func _stand_boss() -> void:
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.id = &"shot_boss_front"
	data.scene = MOMENTS.body
	data.move_speed = 0.0
	data.max_health = 1.0e6
	data.contact_damage = 0
	data.staffs = [] as Array[StaffCards]
	var entry := PhaseProps.new()
	entry.prop = &"thicket"
	entry.state = &"closing"
	entry.from = [&"cut"] as Array[StringName]
	entry.order = PhaseProps.Order.ACROSS
	entry.gap = 0.12
	var phase := EnemyPhase.new()
	phase.after_seconds = 1.0e6
	phase.look = MOMENTS.looks[0]
	phase.transition = MOMENTS.change_seconds
	phase.front = EnemyPhase.Front.OPEN
	phase.props = [entry] as Array[PhaseProps]
	data.phases = [phase] as Array[EnemyPhase]
	root.get_node("Registry").call("add", &"enemies", data)
	_boss = _flow.call("_stand_enemy", _wizard.get_parent(), data, AT) as Actor


## A beam and bolts at the boss from `off` it.
func _throw(off: Vector2, shot_name: String) -> void:
	var from: Vector2 = AT + off
	var way: Vector2 = from.direction_to(AT + Vector2(0.0, -40.0))
	_wizard.set_place(from + Vector2(0.0, 12.0))
	await settle(20)
	var images: Array[Image] = []
	_spells.call("cast_staff", _wizard.id, 2, from, way, 100.0)
	for frames: int in [6, 6, 8]:
		await settle(frames)
		images.append(crop_round(await grab(), on_screen(AT + Vector2(0.0, -45.0)), HALF))
		_spells.call("cast_staff", _wizard.id, 2, from, way, 100.0)
	_spells.call("cast_staff", _wizard.id, 1, from, way, 100.0)
	for frames: int in [3, 10, 12]:
		await settle(frames)
		images.append(crop_round(await grab(), on_screen(AT + Vector2(0.0, -45.0)), HALF))
	save(_sheet(images, 3), shot_name)
	await settle(90)


func _raise() -> void:
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"thicket":
			(body as Actor).state_triggers.enter(&"cut")
	_wizard.set_place(Vector2(600.0, 380.0))
	await settle(120)
	var images: Array[Image] = [await _whole()]
	_boss.phases.begin(0)
	for frames: int in [40, 50, 100]:
		await settle(frames)
		images.append(await _whole())
	save(_sheet(images, 2), "boss_props_up")


func _whole() -> Image:
	var image: Image = await grab()
	image.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	return image


func _sheet(images: Array[Image], columns: int) -> Image:
	var cell: Vector2i = images[0].get_size()
	var rows: int = ceili(float(images.size()) / float(columns))
	var sheet := Image.create((cell.x + GAP) * columns, (cell.y + GAP) * rows, false, images[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i((at % columns) * (cell.x + GAP), (at / columns) * (cell.y + GAP)))
	return sheet
