extends "res://tests/support/screenshot.gd"
## The staffs that fly lying down (gameplay/actor/staff_flight.gd), each in the light of its place:
##
## - `flyers_<id>`: strips of frames from left to right: flying right, turning round to the left, up the
##   screen, down it; winding up at the wizard and casting; dazed.
## - `flyers_<id>_room`: three of them in play, as a player sees it.

const FLYERS: Array[EnemyBase] = [
	preload("res://content/enemies/moth_rod/moth_rod.tres"),
	preload("res://content/enemies/parasol/parasol.tres"),
]
const ROOMS: Dictionary[StringName, RoomBase] = {
	&"moth_rod": preload("res://content/rooms/graveyard/grave_open/grave_open.tres"),
	&"parasol": preload("res://content/rooms/shore/shore_trial/shore_trial.tres"),
}

const COLUMNS: int = 8
const HALF: Vector2i = Vector2i(38, 34)
const MIDDLE: Vector2 = Vector2(0.0, -20.0)
const ZOOM: int = 2

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	for data in FLYERS:
		if not await _start(ROOMS[data.id]):
			return
		await _strips(data)
		await _room(data)


func _start(room: RoomBase) -> bool:
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % room.id)
		return false
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	await settle(150)
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	if room.biome == &"shore":
		_wizard.set_place(Vector2(700.0, 260.0))
		(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	await settle(60)
	return true


func _strips(data: EnemyBase) -> void:
	var rows: Array = []
	var from: Vector2 = _wizard.global_position + Vector2(-110.0, 20.0)
	var body: Actor = _foe(data, from)
	var pilot := Pilot.new()
	root.add_child(pilot)
	body.drive(pilot)
	pilot.way = Vector2.RIGHT
	await settle(40)
	rows.append(await _strip(body, 5))
	pilot.way = Vector2.LEFT
	rows.append(await _strip(body, 5))
	var climbs: Array[Image] = []
	for way: Vector2 in [Vector2(-0.5, -1.0), Vector2(-0.5, 1.0), Vector2(0.5, -1.0), Vector2(0.5, 1.0)]:
		pilot.way = way.normalized()
		await settle(35)
		climbs.append_array(await _strip(body, 6, 2))
	rows.append(climbs)
	body.queue_free()
	for side: float in [-1.0, 1.0]:
		body = _foe(data, _wizard.global_position + Vector2(side * 48.0, 6.0))
		body.mover.speed = 0.0
		if not await wait_for(func() -> bool: return body.seen.is_telegraphing(), 900):
			fail("%s wound nothing up" % data.id)
			return
		rows.append(await _windup(body))
		if side > 0.0:
			root.get_node("Combat").call("daze", body.id, 2.0)
			await settle(20)
			rows.append(await _strip(body, 8))
		body.queue_free()
		await settle(120)
	save(_sheet(rows), "flyers_%s" % data.id)


func _room(data: EnemyBase) -> void:
	var foes: Array[Actor] = []
	for at: Vector2 in [Vector2(-80.0, -20.0), Vector2(75.0, -45.0), Vector2(60.0, 50.0)]:
		foes.append(_foe(data, _wizard.global_position + at))
	await wait_for(func() -> bool: return foes.any(func(foe: Actor) -> bool: return foe.seen.is_telegraphing() and foe.seen.telegraph_progress() > 0.7), 900)
	await shot("flyers_%s_room" % data.id)


func _strip(body: Actor, every: int, count: int = COLUMNS) -> Array[Image]:
	var frames: Array[Image] = []
	for i in count:
		frames.append(await _cell(body))
		await settle(every - 1)
	return frames


func _cell(body: Actor) -> Image:
	return crop_round(await grab(), on_screen(body.global_position + MIDDLE), HALF)


## Five frames of the wind-up `body` is in and the three after its cast.
func _windup(body: Actor) -> Array[Image]:
	var frames: Array[Image] = []
	for share: float in [0.05, 0.2, 0.4, 0.65, 0.9]:
		await wait_for(func() -> bool: return not body.seen.is_telegraphing() or body.seen.telegraph_progress() >= share, 120)
		frames.append(await _cell(body))
	await wait_for(func() -> bool: return not body.seen.is_telegraphing(), 120)
	frames.append_array(await _strip(body, 6, 3))
	return frames


func _sheet(rows: Array) -> Image:
	var cell: Vector2i = (rows[0] as Array[Image])[0].get_size()
	var sheet := Image.create_empty((cell.x + 2) * COLUMNS, (cell.y + 2) * rows.size(), false, (rows[0] as Array[Image])[0].get_format())
	for r in rows.size():
		var row: Array[Image] = rows[r]
		for i in row.size():
			sheet.blit_rect(row[i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + 2) * i, (cell.y + 2) * r))
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	return sheet


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var body := RoomContents.make_body(data) as Actor
	_wizard.get_parent().add_child(body)
	body.set_place(at)
	return body


## Flies its body `way`, and does nothing else.
class Pilot:
	extends ActorController

	var way: Vector2 = Vector2.ZERO

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = way
