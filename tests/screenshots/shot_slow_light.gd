extends "res://tests/support/screenshot.gd"
## The slow light and the flames' halos (docs/milestones/atmosphere.md, G): one room as it is played, with them or,
## with `--off=1`, as it is without. The same seed either way, so both show the same moment.
##
## `-- --room=<id>[,<id>] --off=1 --players=1 --fight=1 --skip=90 --film=240 --walk=x,y --dark=1 --name=<name>`: with
## `--film` every second frame of so many as `<name>/0000.jpg`, else one picture `<name>`; `--dark` is the hub's
## dark; `--calm` the "Flashes" setting off.

const FIGHT_SEED: int = 5
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")

var _args: Dictionary[String, String] = {}
var _frame: int = 0
var _flow: Node = null
var _input: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	for word: String in OS.get_cmdline_user_args():
		_args[word.get_slice("=", 0).trim_prefix("--")] = word.get_slice("=", 1)
	var shot_name: String = _args.get("name", "slow")
	var rooms: PackedStringArray = _args.get("room", "gardens_avenue").split(",")
	for id: String in rooms:
		_args["room"] = id
		await _take_room(shot_name + ("_" + id if rooms.size() > 1 else ""))
		_flow.call("stop_run")
		await settle(4)


func _take_room(shot_name: String) -> void:
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	var players: int = int(_args.get("players", "1"))
	for seat in players:
		_input.call("add_virtual_device", seat)
	var feel: Node = root.get_node("Feel")
	feel.call("set_spell_light", true)
	feel.set("flash_enabled", not _args.has("calm"))
	if not await _start(players):
		return
	var fight: bool = _args.get("fight", "0") == "1"
	if fight:
		var spells: Node = root.get_node("Spells")
		var cards: Array[StringName] = [&"fire", &"bolt"]
		for seat in players:
			spells.call("install_staff", (_flow.call("get_wizard", seat) as Actor).id, 1, spells.call("compile_staff", cards, STAFF))
	if not _args.has("hud"):
		root.get_node("Hud").set("visible", false)
	var spectacle: Object = feel.call("spectacle") as Object
	if _args.has("dark"):
		spectacle.call("set_dark", true)
	if _args.has("off"):
		(spectacle.get("lamp_halos") as Node2D).visible = false
	# The game steps and nothing is drawn while it waits; it needs --fixed-fps, and must go if the game gets GPU
	# particles. Its last frames are drawn, for a floor is baked a tile a drawn frame.
	RenderingServer.render_loop_enabled = false
	await _play(maxi(int(_args.get("skip", "90")) - 24, 1), players, fight)
	RenderingServer.render_loop_enabled = true
	await _play(24, players, fight)
	var frames: int = int(_args.get("film", "0"))
	if frames == 0:
		save(await grab(), shot_name)
		return
	DirAccess.make_dir_recursive_absolute("%s/%s" % [SHOTS_DIR, shot_name])
	for at in frames / 2:
		# (Every second frame is stepped and not drawn, as the wait above.)
		RenderingServer.render_loop_enabled = false
		await _play(1, players, fight, true)
		RenderingServer.render_loop_enabled = true
		(await grab()).save_jpg("%s/%s/%04d.jpg" % [SHOTS_DIR, shot_name, at], 0.95)


## `frames` frames of the game, the wizards casting while `fight`, and the first walking `--walk` in a film.
func _play(frames: int, players: int, fight: bool, filmed: bool = false) -> void:
	for frame in frames:
		for seat in (players if fight else 0):
			var wizard := _flow.call("get_wizard", seat) as Actor
			var aim: Vector2 = _aim(wizard)
			_input.call("send_virtual_aim", seat, aim)
			if (_frame + seat * 13) % 28 == 0 and wizard != null:
				root.get_node("Spells").call("cast_staff", wizard.id, 1, wizard.global_position + Vector2(0.0, -12.0) + aim * 14.0, aim, 100.0)
		_frame += 1
		if filmed and _args.has("walk"):
			var way := Vector2(float(_args["walk"].get_slice(",", 0)), float(_args["walk"].get_slice(",", 1)))
			for action: Array in [[&"move_right", way.x], [&"move_left", -way.x], [&"move_down", way.y], [&"move_up", -way.y]]:
				_input.call("send_virtual", 0, action[0], maxf(action[1], 0.0))
		await process_frame


func _start(players: int) -> bool:
	var id := StringName(_args.get("room", "gardens_avenue"))
	var registry: Node = root.get_node("Registry")
	var named := registry.call("get_resource", &"rooms", id) as RoomBase
	if id == &"hub":
		if _args.has("off"):
			named.slow_light = null
			named.soft_light = 0.0
		EventBus.of(root).emit_signal("hub_requested", 0)
		if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", players - 1) != null, 600):
			fail("the hub did not start")
			return false
		if _args.has("off"):
			for lantern: Node in get_nodes_in_group(&"hub_lantern"):
				lantern.get_node("Flame").free()
		await settle(20)
		return true
	var room := named.duplicate() as RoomBase
	room.id = StringName("%s_slow" % id)
	if _args.has("off"):
		room.slow_light = null
	elif id.begins_with("grave_"):
		room.slow_light = load("res://content/rooms/graveyard/graveyard_slow_light.tres") as SlowLight
	var fill: StringName = RoomKind.FILL_ENEMIES if _args.get("fight", "0") == "1" else RoomKind.FILL_NONE
	seed(FIGHT_SEED)
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, &"", fill, 16))
	if not _flow.call("start_run", 0):
		fail("the run did not start")
		return false
	await settle(30)
	return true


func _aim(wizard: Actor) -> Vector2:
	var way := Vector2.UP
	var nearest: float = INF
	for foe: Variant in _flow.get("_enemies"):
		if wizard == null or not is_instance_valid(foe):
			continue
		var to: Vector2 = (foe as Node2D).global_position - wizard.global_position
		if to.length() < nearest and to.length() > 1.0:
			nearest = to.length()
			way = to.normalized()
	return way
