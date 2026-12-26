extends "res://tests/support/screenshot.gd"
## A picture round on lighting (a prototype, never merged): one room as it is played, with the parts of
## `LightRound` that `--on=` names (`all`, or none), calm or in a fight. The same seed either way, so a picture
## with a part and one without show the same moment.
##
## `-- --room=<id> --on=thrown,rim --players=1 --fight=1 --at=x,y --skip=90 --film=180 --name=<name>`: with
## `--film` every second frame of so many as `<name>/0000.jpg`, else one picture `<name>`.

const FIGHT_SEED: int = 5
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const KEEP: PackedStringArray = ["bolt"]

var _args: Dictionary[String, String] = {}
var _flow: Node = null
var _input: Node = null
var _places: Array[Vector2] = []


func _init() -> void:
	pin_room = false


func take() -> void:
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	for word: String in OS.get_cmdline_user_args():
		_args[word.get_slice("=", 0).trim_prefix("--")] = word.get_slice("=", 1)
	var players: int = int(_args.get("players", "1"))
	for seat in players:
		_input.call("add_virtual_device", seat)
	var feel: Node = root.get_node("Feel")
	feel.call("set_spell_light", true)
	var show: Object = (feel.call("spectacle") as Object).get("round") as Object
	if show != null:
		var id: String = _args.get("room", "gardens_avenue")
		show.set("slow", &"evening" if id == "hub" else (&"clouds" if id.begins_with("shore") else (&"" if id.begins_with("arena") else &"branches")))
		show.set("moon_strength", 0.0 if id.begins_with("shore") else (0.22 if id == "hub" or id.begins_with("arena") else 0.42))
		show.call("listen", EventBus.of(root))
		for part: String in _args.get("on", "").split(",", false):
			show.call("turn_on", StringName(part))
	if not await _start(players):
		return
	var fight: bool = _args.get("fight", "0") == "1"
	if _args.has("at"):
		for a: String in _args["at"].split(";"):
			_places.append(Vector2(float(a.get_slice(",", 0)), float(a.get_slice(",", 1))))
		for seat in mini(players, _places.size()):
			(_flow.call("get_wizard", seat) as Actor).set_place(_places[seat])
	if _args.has("cards"):
		var cards: Array[StringName] = []
		for card: String in _args["cards"].split(","):
			cards.append(StringName(card))
		var spells: Node = root.get_node("Spells")
		for seat in players:
			spells.call("install_staff", (_flow.call("get_wizard", seat) as Actor).id, 1, spells.call("compile_staff", cards, STAFF))
	if _args.get("hud", "0") == "0":
		root.get_node("Hud").set("visible", false)
	# The game steps and nothing is drawn while it waits; it needs --fixed-fps, and must go if the game gets GPU
	# particles. Its last frames are drawn, for a floor is baked a tile a drawn frame.
	RenderingServer.render_loop_enabled = false
	await _play(maxi(int(_args.get("skip", "90")) - 24, 1), players, fight)
	RenderingServer.render_loop_enabled = true
	await _play(24, players, fight)
	var shot_name: String = _args.get("name", "round")
	var frames: int = int(_args.get("film", "0"))
	if frames == 0:
		save(await grab(), shot_name)
		return
	DirAccess.make_dir_recursive_absolute("%s/%s" % [SHOTS_DIR, shot_name])
	for at in frames / 2:
		await _play(1, players, fight, at * 2)
		if _args.has("clear") and at * 2 == int(_args["clear"]):
			_clear()
		(await grab()).save_jpg("%s/%s/%04d.jpg" % [SHOTS_DIR, shot_name, at], 0.95)


## `frames` frames of the game, the wizards casting while `fight`, and the first walking `--walk=x,y` on in a film.
func _play(frames: int, players: int, fight: bool, filmed: int = -1) -> void:
	for frame in frames:
		if fight:
			for seat in players:
				_input.call("send_virtual_aim", seat, _aim(seat))
				_input.call("send_virtual", seat, &"staff_1", 1.0)
		if filmed >= 0 and _args.has("walk"):
			var way := Vector2(float(_args["walk"].get_slice(",", 0)), float(_args["walk"].get_slice(",", 1)))
			for action: Array in [[&"move_right", way.x], [&"move_left", -way.x], [&"move_down", way.y], [&"move_up", -way.y]]:
				_input.call("send_virtual", 0, action[0], maxf(action[1], 0.0))
		await process_frame


func _start(players: int) -> bool:
	var id := StringName(_args.get("room", "gardens_avenue"))
	if id == &"hub":
		EventBus.of(root).emit_signal("hub_requested", 0)
		if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", players - 1) != null, 600):
			fail("the hub did not start")
			return false
		await settle(20)
		for body: Actor in (_flow.get("contents") as RoomContents).bodies:
			if body.prop != null and body.prop.id == &"fire_pit":
				EventBus.of(root).prop_state_requested.emit(body.id, &"lit")
		return true
	var registry: Node = root.get_node("Registry")
	var room := (registry.call("get_resource", &"rooms", id) as RoomBase).duplicate() as RoomBase
	room.id = StringName("%s_round" % id)
	var fill: StringName = RoomKind.FILL_ENEMIES if _args.get("fight", "0") == "1" else RoomKind.FILL_NONE
	if _args.get("fill", "") != "":
		fill = StringName(_args["fill"])
	seed(FIGHT_SEED)
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, &"", fill, int(_args.get("budget", "18"))))
	if not _flow.call("start_run", 0):
		fail("the run did not start")
		return false
	await settle(30)
	return true


## Every foe standing dies.
func _clear() -> void:
	for foe: Variant in _flow.get("_enemies"):
		if is_instance_valid(foe):
			root.get_node("Combat").call("kill", (foe as Actor).id)


func _aim(seat: int) -> Vector2:
	var wizard := _flow.call("get_wizard", seat) as Actor
	if _args.has("aim"):
		return Vector2(float(_args["aim"].get_slice(",", 0)), float(_args["aim"].get_slice(",", 1)))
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
