extends "res://tests/support/screenshot.gd"
## Every boss's entrance (`BossEntrance`, core/base/boss_entrance.gd): each boss of the registry that has
## one, asleep in the ground, woken by a wizard that walks up to it, through its stages, then its intro.
## It plays in a copy of a crypt arena, or in the room `-- --room=<id>`.
##
## With `-- --burial` its death instead (`BossBurial`), if it has one: it stands, is killed and goes.
##
## Saves a still a moment (`entrance_<id>_<nn>_<stage>`: a stage nine tenths done; 3x). `-- --clip` saves
## every CLIP_EVERY-th frame of the whole picture instead (`clip_entrance_<id>_<n>`), the intro with it.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_boss_entrance.gd

const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const ALONE: StringName = &"shot_entrance_alone"
const HALF: Vector2i = Vector2i(110, 80)
const ZOOM: int = 3
const CLIP_EVERY: int = 2
## How far from it the wizard starts to walk, how close it comes (px), and the ticks it is watched
## asleep first.
const WALKS_FROM: float = 190.0
const WALKS_TO: float = 92.0
const ASLEEP_TICKS: int = 110
## And how long a boss killed for its burial stands first.
const BANNER_TICKS: int = 240

var _flow: Node = null
var _input: Node = null
var _events: EventBus = null
var _boss: Actor = null
var _clip: bool = false
var _burial: bool = false
var _frames: int = 0


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Hud", "Projectiles"]):
		return
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	var registry: Node = root.get_node("Registry")
	var template: RoomBase = ARENA
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--clip":
			_clip = true
		if arg == "--burial":
			_burial = true
		if arg.begins_with("--room="):
			template = registry.call("get_resource", &"rooms", StringName(arg.trim_prefix("--room="))) as RoomBase
	SessionRules.machine().boss_intros = 1
	for id: StringName in registry.call("get_ids", &"bosses"):
		var data := registry.call("get_resource", &"bosses", id) as EnemyBase
		if data.entrance != null and (data.burial != null or not _burial):
			await _play(registry, data, template)


func _play(registry: Node, data: EnemyBase, template: RoomBase) -> void:
	var kept: Array[StringName] = data.biomes
	data.biomes = [ALONE] as Array[StringName]
	# (A run of one room is at the first depth.)
	var depth: int = data.min_depth
	data.min_depth = 0
	var parts_kept: Array = [data.entrance, data.boss_intro]
	if _burial:
		data.entrance = null
		data.boss_intro = null
	var room := template.duplicate() as RoomBase
	room.id = StringName("%s_%s" % [ALONE, data.id])
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, ALONE, RoomKind.FILL_MINI_BOSS if data.is_mini_boss() else RoomKind.FILL_BOSS))
	_flow.call("start_run", 0)
	if await wait_for(_find.bind(data.id), 600):
		if _burial:
			await _film_burial(data)
		else:
			await _film(data)
	else:
		fail("the boss '%s' did not come" % data.id)
	_flow.call("stop_run")
	await settle(3)
	data.biomes = kept
	data.min_depth = depth
	data.entrance = parts_kept[0]
	data.boss_intro = parts_kept[1]


func _find(id: StringName) -> bool:
	for enemy: Node in _flow.get("_enemies"):
		var actor := enemy as Actor
		if actor != null and actor.data != null and actor.data.id == id:
			_boss = actor
	return _boss != null and _flow.call("get_wizard", 0) != null


func _film(data: EnemyBase) -> void:
	var wizard := _flow.call("get_wizard", 0) as Actor
	var home: Vector2 = _boss.place()
	var side: float = -1.0 if wizard.place().x < home.x else 1.0
	var start: Vector2 = (root.get_node("Projectiles").call("grid") as RoomGrid).nearest_ground(home + Vector2(side * maxf(WALKS_FROM, data.entrance.near + 24.0), 26.0), 12.0)
	wizard.set_place(start)
	await settle(40)
	for tick in ASLEEP_TICKS:
		await _frame(data)
	if not _clip:
		await snap(home + Vector2(0.0, -40.0), "entrance_%s_00_asleep" % data.id, HALF, ZOOM)
	var stages: Array[EntranceStage] = data.entrance.stages.duplicate()
	stages.sort_custom(func(a: EntranceStage, b: EntranceStage) -> bool: return a.to < b.to)
	var at: int = 0
	while _boss.is_spawning():
		var away: Vector2 = home - wizard.place()
		_walk(away.normalized() if away.length() > WALKS_TO else Vector2.ZERO)
		await _frame(data)
		var into: float = _boss.spawn_share() * data.entrance.seconds
		while not _clip and at < stages.size() and into >= lerpf(stages[at].from, stages[at].to, 0.9):
			await snap(home + Vector2(0.0, -40.0), "entrance_%s_%02d_%s" % [data.id, at + 1, stages[at].id], HALF, ZOOM)
			at += 1
	_walk(Vector2.ZERO)
	if data.boss_intro != null:
		await _film_intro(data)
	for tick in 90:
		await _frame(data)
	if not _clip:
		await snap(home + Vector2(0.0, -40.0), "entrance_%s_99_stands" % data.id, HALF, ZOOM)


## Killed as it stands, its light given back, into the ground.
func _film_burial(data: EnemyBase) -> void:
	var wizard := _flow.call("get_wizard", 0) as Actor
	var middle: Vector2 = _boss.place()
	wizard.set_place(middle + Vector2(-WALKS_FROM * 0.6, 30.0))
	# Its banner is gone by then.
	await settle(BANNER_TICKS)
	_boss.set_place(middle)
	wizard.set_place(middle + Vector2(-WALKS_FROM * 0.6, 30.0))
	for tick in 60:
		await _frame(data)
	var home: Vector2 = _boss.place()
	_boss.combat.call("hit", wizard.id, _boss, data.max_health * 10.0, Vector2.RIGHT)
	var stages: Array[EntranceStage] = data.burial.stages.duplicate()
	stages.sort_custom(func(a: EntranceStage, b: EntranceStage) -> bool: return a.to < b.to)
	var at: int = 0
	var lasts: float = maxf(data.burial.seconds, data.burial.leaves_after if data.burial.leaves != &"" else 0.0) + 3.5
	for tick in ceili(lasts * 60.0):
		await _frame(data)
		while not _clip and at < stages.size() and float(tick) / 60.0 >= lerpf(stages[at].from, stages[at].to, 0.7):
			await snap(home + Vector2(0.0, -40.0), "burial_%s_%02d_%s" % [data.id, at + 1, stages[at].id], HALF, ZOOM)
			at += 1
	if not _clip:
		await snap(home + Vector2(0.0, -40.0), "burial_%s_99_gone" % data.id, HALF, ZOOM)


## Its pages, each read for a moment.
func _film_intro(data: EnemyBase) -> void:
	var intro: Node = root.get_node("Hud").call("get_boss_intro")
	for page in data.boss_intro.pages():
		var read: int = 0
		for tick in 60 * 12:
			await _frame(data)
			if int(intro.call("shown_page")) == page and float(intro.call("time")) >= BossIntro.LINES_AT and bool(intro.call("is_line_written")):
				read += 1
			if read > 45:
				break
		_events.boss_intro_next_requested.emit(0, page)


func _walk(way: Vector2) -> void:
	_input.call("send_virtual", 0, &"move_left", maxf(-way.x, 0.0))
	_input.call("send_virtual", 0, &"move_right", maxf(way.x, 0.0))
	_input.call("send_virtual", 0, &"move_up", maxf(-way.y, 0.0))
	_input.call("send_virtual", 0, &"move_down", maxf(way.y, 0.0))


func _frame(data: EnemyBase) -> void:
	await physics_frame
	if _clip and _frames % CLIP_EVERY == 0:
		save(await grab(), "clip_%s_%s_%04d" % ["burial" if _burial else "entrance", data.id, _frames / CLIP_EVERY])
	_frames += 1
