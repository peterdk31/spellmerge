extends "res://tests/support/screenshot.gd"
## The looks of the seven statuses (gameplay/feel/statuses/), each on a body in a real room.
##
## - `status_looks_all`: a wizard, a stray and a tall stray, a row each, with nothing on them and then
##   each status in turn, at 2x.
## - `status_looks_time_<status>`: a status from its start to past its end, on the stray and on the wizard.
## - `status_looks_chill`: one, then two chills, then frozen.
## - `status_looks_two`: two and three statuses at once.
## - `status_looks_moving`: each on a wizard walking right.
## - `status_looks_boss`: each on the Old Broom, and `status_looks_flyer`: on a staff flying lying down.
## - `status_looks_crowd`: a fight with every status in it.
##
## `-- --only=all,crowd` takes those alone; `--tag=old` puts a tag on each name (old beside new).

const POST: AIProfile = preload("res://content/enemies/profiles/post.tres")
const IDS: Array[StringName] = [&"burn", &"chill", &"freeze", &"soak", &"static", &"gust", &"hex"]
## Strengths as the element cards give them.
const STRENGTHS: Dictionary[StringName, float] = {&"burn": 0.02, &"chill": 40.0, &"soak": 50.0, &"static": 60.0, &"gust": 100.0, &"hex": 25.0}
const PAIRS: Array = [[&"burn", &"hex"], [&"chill", &"static"], [&"gust", &"burn"], [&"soak", &"static"], [&"hex", &"gust"], [&"chill", &"hex", &"gust"], [&"soak", &"static", &"hex"]]
const HALF: Vector2i = Vector2i(32, 42)
const MIDDLE: Vector2 = Vector2(0.0, -26.0)
const STAY: float = 3.0
const CROWD: int = 24

var _flow: Node = null
var _combat: Node = null
var _tag: String = ""
var _only: PackedStringArray = PackedStringArray()
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
		elif arg.begins_with("--tag="):
			_tag = "_" + arg.trim_prefix("--tag=")
	_flow = root.get_node("Flow")
	_combat = root.get_node("Combat")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), PINNED_ROOM, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0):
		fail("no run")
		return
	await settle(90)
	_wizard = _flow.call("get_wizard", 0) as Actor
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2(0.8, -0.6))
	if _wants("all"):
		await _all()
	for id in IDS:
		if _wants("time_%s" % id):
			await _time(id)
	if _wants("chill"):
		await _chill()
	if _wants("two"):
		await _two()
	if _wants("moving"):
		await _moving()
	if _wants("flyer"):
		await _on_one("flyer", "enemies", &"paddle", Vector2i(40, 34), MIDDLE)
	if _wants("boss"):
		await _on_one("boss", "bosses", &"old_broom", Vector2i(80, 90), Vector2(0.0, -56.0))
	if _wants("behind"):
		await _behind()
	if _wants("crowd"):
		await _crowd()


func _wants(name: String) -> bool:
	return _only.is_empty() or _only.has(name) or (name.begins_with("time_") and _only.has("time"))


func _afflict(body: Node2D, id: StringName, seconds: float) -> void:
	if id == &"freeze":
		# Three chills freeze for a second; what is left after it is Combat's own.
		for k in 3:
			_combat.call("apply_status", _wizard.id, body, &"chill", seconds, 30.0)
	elif id != &"":
		_combat.call("apply_status", _wizard.id, body, id, seconds, STRENGTHS[id])


func _foe(folder: String, id: StringName, at: Vector2, idle: bool = true) -> Actor:
	var data := root.get_node("Registry").call("get_resource", StringName(folder), id) as EnemyBase
	var body := data.scene.instantiate() as Actor
	body.data = data
	if idle:
		body.get_node(^"AIController").free()
	_wizard.get_parent().add_child(body)
	body.set_place(at)
	if idle:
		body.health.protect(100000.0)
	return body


func _cell(body: Node2D, half: Vector2i = HALF, middle: Vector2 = MIDDLE) -> Image:
	return crop_round(await grab(), on_screen(body.global_position + middle), half)


## Images side by side, rows under each other, `zoom` times.
func _sheet(rows: Array, shot_name: String, zoom: int = 2) -> void:
	var cell: Vector2i = (rows[0] as Array[Image])[0].get_size()
	var columns: int = 0
	for row: Array[Image] in rows:
		columns = maxi(columns, row.size())
	var sheet := Image.create_empty((cell.x + 2) * columns, (cell.y + 2) * rows.size(), false, (rows[0] as Array[Image])[0].get_format())
	for r in rows.size():
		for i in (rows[r] as Array[Image]).size():
			sheet.blit_rect((rows[r] as Array[Image])[i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + 2) * i, (cell.y + 2) * r))
	if zoom > 1:
		sheet.resize(sheet.get_width() * zoom, sheet.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	save(sheet, "status_looks_%s%s" % [shot_name, _tag])


## Each status alone in turn on each of the three bodies.
func _all() -> void:
	var bodies: Array[Node2D] = [_wizard, _foe("enemies", &"splinter", _wizard.global_position + Vector2(-90.0, -10.0)), _foe("enemies", &"rime_crook", _wizard.global_position + Vector2(90.0, -10.0))]
	await settle(40)
	var rows: Array = []
	for body in bodies:
		rows.append([] as Array[Image])
	for id: StringName in [&""] + IDS:
		for body in bodies:
			_afflict(body, id, STAY)
		await settle(26 if id == &"freeze" else 45)
		for i in bodies.size():
			(rows[i] as Array[Image]).append(await _cell(bodies[i]))
		await settle(ceili(STAY * 60.0) + 30)
	for i in range(1, bodies.size()):
		bodies[i].queue_free()
	_sheet(rows, "all")


func _time(id: StringName) -> void:
	var foe: Actor = _foe("enemies", &"rime_crook", _wizard.global_position + Vector2(80.0, -10.0))
	await settle(30)
	_afflict(foe, id, 1.4)
	_afflict(_wizard, id, 1.4)
	var rows: Array = [[] as Array[Image], [] as Array[Image]]
	var every: int = 8 if id == &"freeze" else 10
	for i in 12:
		await settle(2 if i == 0 else every)
		if id == &"freeze" and i == 4:
			_combat.call("hit", _wizard.id, foe, 1.0, Vector2.LEFT, 0.0)
		(rows[0] as Array[Image]).append(await _cell(foe))
		(rows[1] as Array[Image]).append(await _cell(_wizard))
	foe.queue_free()
	await settle(60)
	_sheet(rows, "time_%s" % id)


func _chill() -> void:
	var foe: Actor = _foe("enemies", &"bone_husk", _wizard.global_position + Vector2(80.0, -10.0))
	await settle(30)
	var row: Array[Image] = [await _cell(foe)]
	for k in 3:
		_combat.call("apply_status", _wizard.id, foe, &"chill", STAY, 40.0)
		await settle(40)
		row.append(await _cell(foe))
	foe.queue_free()
	await settle(60)
	_sheet([row], "chill")


func _two() -> void:
	var rows: Array = [[] as Array[Image], [] as Array[Image]]
	for ids: Array in PAIRS:
		var foe: Actor = _foe("enemies", &"rime_crook", _wizard.global_position + Vector2(80.0, -10.0))
		await settle(20)
		for id: StringName in ids:
			_afflict(foe, id, STAY)
			_afflict(_wizard, id, STAY)
		await settle(45)
		(rows[0] as Array[Image]).append(await _cell(foe))
		(rows[1] as Array[Image]).append(await _cell(_wizard))
		foe.queue_free()
		await settle(ceili(STAY * 60.0))
	_sheet(rows, "two")


func _moving() -> void:
	var row: Array[Image] = []
	var from: Vector2 = _wizard.global_position
	for id in IDS:
		if id == &"freeze":
			continue
		_wizard.set_place(from + Vector2(-60.0, 0.0))
		root.get_node("PlayerInput").call("send_virtual", 0, &"move_right", 1.0)
		await settle(10)
		_afflict(_wizard, id, 1.0)
		await settle(30)
		row.append(await _cell(_wizard))
		root.get_node("PlayerInput").call("send_virtual", 0, &"move_right", 0.0)
		await settle(70)
	_wizard.set_place(from)
	_sheet([row], "moving")


func _on_one(shot_name: String, folder: String, kind: StringName, half: Vector2i, middle: Vector2) -> void:
	var body: Actor = _foe(folder, kind, _wizard.global_position + Vector2(0.0, -70.0))
	await settle(90)
	var row: Array[Image] = []
	for id in IDS:
		_afflict(body, id, 6.0)
		await settle(18 if id == &"freeze" else 40)
		row.append(await _cell(body, half, middle))
		await settle(400)
	body.queue_free()
	await settle(30)
	_sheet([row], shot_name, 1)


## Every status on a body behind a pillar, and beside it.
func _behind() -> void:
	var data := root.get_node("Registry").call("get_resource", &"props", &"crypt_pillar") as PropBase
	var at: Vector2 = _wizard.global_position + Vector2(0.0, -40.0)
	var pillar: Actor = PropBody.make(data)
	_wizard.get_parent().add_child(pillar)
	pillar.set_place(at)
	var row: Array[Image] = []
	for id in IDS:
		var hidden: Actor = _foe("enemies", &"splinter", at + Vector2(4.0, -30.0))
		var beside: Actor = _foe("enemies", &"splinter", at + Vector2(48.0, 6.0))
		await settle(30)
		_afflict(hidden, id, 6.0)
		_afflict(beside, id, 6.0)
		await settle(50)
		row.append(await _cell(pillar, Vector2i(80, 60), Vector2(16.0, -34.0)))
		hidden.queue_free()
		beside.queue_free()
		await settle(20)
	pillar.queue_free()
	await settle(20)
	_sheet([row], "behind", 1)


func _crowd() -> void:
	var kinds: Array[StringName] = [&"splinter", &"rime_crook", &"ember_imp", &"bone_husk", &"storm_fork", &"spitter"]
	var foes: Array[Actor] = []
	for i in CROWD:
		var way: Vector2 = Vector2.from_angle(TAU * float(i) / float(CROWD) + 0.2)
		foes.append(_foe("enemies", kinds[i % kinds.size()], _wizard.global_position + way * Vector2(80.0 + 38.0 * float(i % 4), 55.0 + 26.0 * float(i % 4)), false))
	await settle(60)
	for i in foes.size():
		if is_instance_valid(foes[i]):
			_afflict(foes[i], IDS[i % IDS.size()], 4.0)
	await settle(30)
	save(await grab(), "status_looks_crowd%s" % _tag)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	await settle(30)
