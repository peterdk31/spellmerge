extends "res://tests/support/screenshot.gd"
## The Castaway's parasol (the owner, 2026-12-29) on the beach's sand, as the game plays it, a wizard's bolts at it:
##
## - `castaway_parasol_ways`: levelled at each side, with a line round the wedge that stops shots in the second row;
## - `castaway_parasol_wear`: whole, and in each stage of wear, from two sides;
## - `castaway_parasol_block`: a shot stopped, frame by frame;
## - `castaway_parasol_break`: it breaks, he staggers open, the new one comes up the pole and opens.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const MOMENTS: BodyMoments = preload("res://content/bosses/castaway/moments.tres")
const TRIAL: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
const AT: Vector2 = Vector2(490.0, 462.0)
const HALF := Vector2i(105, 100)
const GAP: int = 4
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2(1.0, 1.0), Vector2.DOWN, Vector2(-1.0, 0.6), Vector2.LEFT, Vector2.UP]


class Wedge:
	extends Node2D
	var guard: FrontGuard = null

	func _draw() -> void:
		var middle: Vector2 = guard.actor.body_offset
		var arc: float = deg_to_rad(guard.half_arc)
		var way: float = guard.actor.aim.angle()
		for side: float in [-arc, arc]:
			draw_line(middle, middle + Vector2.from_angle(way + side) * guard.reach, Color.BLACK, 1.0)
		draw_arc(middle, guard.reach, way - arc, way + arc, 24, Color.BLACK, 1.0)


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
	await settle(90)
	(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	await settle(4)
	_stand_boss()
	_spells.call("install_staff", _wizard.id, 1, _spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	_wizard.set_place(AT + Vector2(-150.0, 40.0))
	await settle(200)
	if OS.get_cmdline_user_args().has("--room"):
		save(await grab(), "castaway_parasol_room")
		return
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for one: String in ["ways", "wear", "block", "break"]:
		if only == "" or only == one:
			await call("_" + one)


func _stand_boss() -> void:
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.id = &"shot_castaway"
	data.scene = MOMENTS.body
	data.move_speed = 0.0
	data.max_health = 1.0e6
	data.contact_damage = 0
	data.staffs = [] as Array[StaffCards]
	root.get_node("Registry").call("add", &"enemies", data)
	_boss = _flow.call("_stand_enemy", _wizard.get_parent(), data, AT) as Actor


func _look(way: Vector2, frames: int) -> void:
	# It turns to the wizard by itself: they stand on that side.
	_wizard.set_place(AT + _boss.body_offset + way.normalized() * 150.0)
	_boss.front_guard.turn_speed = 2000.0
	await settle(frames)


func _cut() -> Image:
	return crop_round(await grab(), on_screen(AT + Vector2(0.0, -48.0)), HALF)


func _ways() -> void:
	var images: Array[Image] = []
	var lined: Array[Image] = []
	var wedge := Wedge.new()
	wedge.guard = _boss.front_guard
	wedge.z_index = 60
	for way in WAYS:
		await _look(way, 50)
		images.append(await _cut())
		_boss.add_child(wedge)
		wedge.queue_redraw()
		lined.append(await _cut())
		_boss.remove_child(wedge)
	wedge.free()
	save(_sheet(images + lined, WAYS.size()), "castaway_parasol_ways")


func _wear() -> void:
	var images: Array[Image] = []
	for way: Vector2 in [Vector2.LEFT, Vector2(0.7, 1.0)]:
		for left: float in [1.0, 0.66, 0.4, 0.12]:
			_boss.front_guard.whole = left
			await _look(way, 60)
			images.append(await _cut())
	_boss.front_guard.whole = 1.0
	save(_sheet(images, 4), "castaway_parasol_wear")


func _block() -> void:
	await _look(Vector2.LEFT, 60)
	var from: Vector2 = AT + Vector2(-115.0, -60.0)
	var images: Array[Image] = []
	_spells.call("cast_staff", _wizard.id, 1, from, Vector2.RIGHT, 100.0)
	for i in 60:
		await settle(1)
		if _boss.front_guard.stops > 0:
			break
	if _boss.front_guard.stops == 0:
		fail("the bolt was not stopped")
		return
	for frames: int in [1, 2, 5, 7, 8, 10]:
		await settle(frames)
		images.append(await _cut())
	save(_sheet(images, 6), "castaway_parasol_block")


func _break() -> void:
	_boss.front_guard.whole = 0.0000001
	await _look(Vector2.LEFT, 60)
	_spells.call("cast_staff", _wizard.id, 1, AT + Vector2(-115.0, -60.0), Vector2.RIGHT, 100.0)
	for i in 60:
		await settle(1)
		if _boss.front_guard.broken:
			break
	if not _boss.front_guard.broken:
		fail("it did not break")
		return
	var images: Array[Image] = []
	for frames: int in [1, 3, 6, 14, 60, 126, 20, 16, 16, 16, 14, 30]:
		await settle(frames)
		images.append(await _cut())
	save(_sheet(images, 6), "castaway_parasol_break")


func _sheet(images: Array[Image], columns: int) -> Image:
	var cell: Vector2i = images[0].get_size()
	var rows: int = ceili(float(images.size()) / float(columns))
	var sheet := Image.create((cell.x + GAP) * columns, (cell.y + GAP) * rows, false, images[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i((at % columns) * (cell.x + GAP), (at / columns) * (cell.y + GAP)))
	return sheet
