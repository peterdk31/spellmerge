extends "res://tests/support/screenshot.gd"
## The Shears at the hedges (docs/milestones/castle-gardens.md, "The boss"), filmed in its hall (or `--room`, one with a place for an enemy): it snips a hedge a
## wizard hides behind, as a strip and as single pictures. Its AI is off: it does what is asked of it.
##
##   godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_shears.gd -- [--room=<id>] [--film=<frames>]
##
## Picture: `shears_snip` (the strip); with `--film`, every other frame of it whole instead, `shears_film/0000.jpg`.

const BotScript := preload("res://bench/bots/bot.gd")
const ToldScript := preload("res://tests/support/told_controller.gd")
const BOSS: StringName = &"shears"
const ALONE: StringName = &"shot_shears"
## Half of the world a picture shows (px), and how far over the boss's place its middle is.
const HALF: Vector2i = Vector2i(150, 110)
const UP: float = 46.0
## The frames after the button the strip shows: the opening, the shutting close together, the top in the air, the end.
const AT: Array[int] = [0, 18, 36, 50, 56, 59, 62, 66, 72, 80, 92, 120]

var _flow: Node = null
var _player: Actor = null
var _boss: Actor = null
var _told: ToldScript = null
var _film: int = 0


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "Events", "PlayerInput"]):
		return
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var room_id: StringName = &"boss_shears"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--room="):
			room_id = StringName(arg.trim_prefix("--room="))
		elif arg.begins_with("--film="):
			_film = int(arg.trim_prefix("--film="))
	SessionRules.machine().boss_intros = 0
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow):
		fail("no player")
		return
	var data := registry.call("get_resource", &"bosses", BOSS) as EnemyBase
	var kept: Array[StringName] = data.biomes
	var depth: int = data.min_depth
	data.biomes = [ALONE] as Array[StringName]
	data.min_depth = 0
	var room := (registry.call("get_resource", &"rooms", room_id) as RoomBase).duplicate() as RoomBase
	room.id = StringName("%s_%s" % [ALONE, room_id])
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, ALONE, RoomKind.FILL_BOSS))
	_flow.call("start_run", 0)
	if not await wait_for(_found, 600):
		fail("the boss did not come")
		return
	_player.health.protect(10000.0)
	# It lies asleep until a wizard comes near (`BossEntrance`).
	_player.set_place(_boss.place() + Vector2(0.0, 60.0))
	if not await wait_for(func() -> bool: return not _boss.is_spawning(), 1200):
		fail("the boss did not wake")
		return
	_told = ToldScript.new()
	root.add_child(_told)
	_boss.drive(_told)
	await settle(30)
	await _snips()
	_flow.call("stop_run")
	data.biomes = kept
	data.min_depth = depth


func _found() -> bool:
	_player = _flow.call("get_wizard", 0) as Actor
	for enemy: Node in _flow.get("_enemies"):
		var body := enemy as Actor
		if body != null and body.data != null and body.data.id == BOSS:
			_boss = body
	return _player != null and _boss != null


## It stands south of a hedge with nothing in front of it, the wizard before that hedge.
func _snips() -> void:
	var hedge: Actor = _tall_hedge()
	if hedge == null:
		fail("no tall hedge")
		return
	var ground: Rect2 = hedge.footprint.rect_at(hedge.place())
	_player.set_place(Vector2(ground.get_center().x + 52.0, ground.end.y + 12.0))
	_boss.set_place(Vector2(ground.get_center().x - 44.0, ground.end.y + 30.0))
	for hud: Node in root.find_children("*", "CanvasLayer", true, false):
		(hud as CanvasLayer).visible = false
	await settle(260)
	_told.press(_boss, 0, (_player.place() - _boss.place()).normalized())
	if _film > 0:
		DirAccess.make_dir_recursive_absolute("%s/shears_film" % SHOTS_DIR)
		for n in _film / 2:
			await settle(1)
			(await grab()).save_jpg("%s/shears_film/%04d.jpg" % [SHOTS_DIR, n], 0.95)
		return
	var pictures: Array[Image] = []
	var frame: int = 0
	for at in AT:
		while frame < at:
			await process_frame
			frame += 1
		pictures.append(crop_round(await grab(), on_screen(ground.get_center() + Vector2(0.0, -UP * 0.6)), HALF))
	var size: Vector2i = pictures[0].get_size()
	var sheet := Image.create_empty((size.x + 4) * 4, (size.y + 4) * 3, false, pictures[0].get_format())
	for i in AT.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % 4) * (size.x + 4), (i / 4) * (size.y + 4)))
	save(sheet, "shears_snip")


## The tall hedge along the room's north side with the most room in front of it.
func _tall_hedge() -> Actor:
	var best: Actor = null
	var most: float = 0.0
	for hedge: Actor in _props():
		if hedge.state_triggers == null or hedge.state_triggers.state_id() != &"tall" or hedge.prop.size.x < 100.0:
			continue
		var room: float = 400.0
		for other: Actor in _props():
			if other.prop.states != hedge.prop.states:
				room = minf(room, other.place().distance_to(hedge.place() + Vector2(-20.0, 20.0)))
		if hedge.place().y < _player.place().y and room > most:
			best = hedge
			most = room
	return best


func _props() -> Array[Actor]:
	var found: Array[Actor] = []
	for id in range(_boss.actors.ACTORS):
		var body := _boss.actors.node_of(id) as Actor
		if body != null and body.prop != null:
			found.append(body)
	return found
