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
var _frame: int = 0
var _flow: Node = null
var _input: Node = null
var _places: Array[Vector2] = []
var _glow: Object = null


func _init() -> void:
	pin_room = false


func take() -> void:
	for word: String in OS.get_cmdline_user_args():
		_args[word.get_slice("=", 0).trim_prefix("--")] = word.substr(word.find("=") + 1)
	if _args.has("scenes"):
		# `--scenes=room=x,...`: a scene a line of words split by `+`, scenes by `|`, over the words of all.
		var all: Dictionary[String, String] = _args.duplicate()
		for scene: String in _args["scenes"].split("|"):
			_args = all.duplicate()
			_places.clear()
			_frame = 0
			for word: String in scene.split("+"):
				_args[word.get_slice("=", 0)] = word.get_slice("=", 1)
			await _take_room()
			_flow.call("stop_run")
			await settle(4)
		return
	var shot_name: String = _args.get("name", "round")
	var rooms: PackedStringArray = _args.get("room", "gardens_avenue").split(",")
	for id: String in rooms:
		_args["room"] = id
		_args["name"] = shot_name + ("_" + id if rooms.size() > 1 else "")
		await _take_room()
		_flow.call("stop_run")
		await settle(4)


func _take_room() -> void:
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	var players: int = int(_args.get("players", "1"))
	for seat in players:
		_input.call("add_virtual_device", seat)
	var feel: Node = root.get_node("Feel")
	feel.call("set_spell_light", true)
	var show: Object = (feel.call("spectacle") as Object).get("round") as Object
	if show != null:
		var id: String = _args.get("room", "gardens_avenue")
		show.set("slow", &"evening" if id == "hub" else (&"clouds" if id.begins_with("shore") else (&"" if id.begins_with("arena") else &"branches")))
		show.set("moon_strength", 0.0 if id.begins_with("shore") else (0.5 if id == "hub" or id.begins_with("arena") else 1.0))
		show.set("moon_tint", Color(0.85, 0.95, 0.5) if id.begins_with("jungle") else (Color(1.0, 0.8, 0.45) if id == "hub" else Color(0.45, 0.6, 0.95)))
		show.call("listen", EventBus.of(root))
		for part: String in _args.get("on", "").split(",", false):
			show.call("turn_on", StringName(part))
	_glow = (feel.call("spectacle") as Object).get("glow") as Object
	_glow.call("restart")
	_glow.set("way", int(_args.get("way", "0")))
	if not await _start(players):
		return
	var fight: bool = _args.get("fight", "0") == "1"
	if _args.has("at"):
		for a: String in _args["at"].split(";"):
			_places.append(Vector2(float(a.get_slice(",", 0)), float(a.get_slice(",", 1))))
		for seat in mini(players, _places.size()):
			(_flow.call("get_wizard", seat) as Actor).set_place(_places[seat])
	if _args.has("cards"):
		var spells: Node = root.get_node("Spells")
		var cards: Array[StringName] = []
		# `--cards=bolt,fire/bolt,frost`: a spell a seat, by turns.
		var kits: PackedStringArray = _args["cards"].split("/")
		for seat in players:
			cards.clear()
			for card: String in kits[seat % kits.size()].split(","):
				cards.append(StringName(card))
			spells.call("install_staff", (_flow.call("get_wizard", seat) as Actor).id, 1, spells.call("compile_staff", cards, STAFF))
	if _args.get("crowd", "0") == "1":
		_crowd()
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
	if _args.has("bench"):
		await _bench(show, players)
		return
	if _args.has("ways"):
		await _film_ways(shot_name, players, fight)
		return
	if _args.has("sets"):
		# A draft: the same place with one set of parts after another.
		for parts: String in _args["sets"].split(";"):
			(show.get("parts") as Dictionary).clear()
			for part: String in parts.split(",", false):
				show.call("turn_on", StringName(part))
			await _play(4, players, fight)
			save(await grab(), "%s_%s" % [shot_name, parts.replace(",", "_")])
		return
	if frames == 0:
		save(await grab(), shot_name)
		return
	DirAccess.make_dir_recursive_absolute("%s/%s" % [SHOTS_DIR, shot_name])
	for at in frames / 2:
		# (Every second frame is stepped and not drawn, as the wait above.)
		RenderingServer.render_loop_enabled = false
		await _play(1, players, fight, at * 2)
		RenderingServer.render_loop_enabled = true
		if _args.has("clear") and at * 2 >= int(_args["clear"]) and at % 5 == 0:
			_clear()
		(await grab()).save_jpg("%s/%s/%04d.jpg" % [SHOTS_DIR, shot_name, at], 0.95)


## Each way of `--ways=0,1,2,3` at the very same moments of one fight: every `--step=`th frame of `--film=`, saved as
## `<name>_<way>/0000.jpg` (the moment drawn once a way, the game standing still between them).
func _film_ways(shot_name: String, players: int, fight: bool) -> void:
	var light: Object = (root.get_node("Feel").call("spectacle") as Object).get("light") as Object
	light.set("keep_rows", true)
	var ways: PackedStringArray = _args["ways"].split(",")
	var step: int = int(_args.get("step", "2"))
	var first: int = int(ways[ways.size() - 1])
	for each: String in ways:
		DirAccess.make_dir_recursive_absolute("%s/%s_%s" % [SHOTS_DIR, shot_name, each])
	_glow.set("way", first)
	for at in int(_args.get("film", "60")) / step:
		RenderingServer.render_loop_enabled = false
		await _play(step, players, fight, at * step)
		for each: String in ways:
			# Past the first drawing the tree is paused, so the light's grid stays as it was lit.
			_glow.call("again", int(each))
			paused = each != ways[0]
			_set_drawing(true)
			RenderingServer.force_draw(false)
			_set_drawing(false)
			root.get_texture().get_image().save_jpg("%s/%s_%s/%04d.jpg" % [SHOTS_DIR, shot_name, each, at], 0.95)
		paused = false
		_glow.set("way", first)
	RenderingServer.render_loop_enabled = true


## `frames` frames of the game, the wizards casting while `fight`, and the first walking `--walk=x,y` on in a film.
func _play(frames: int, players: int, fight: bool, filmed: int = -1) -> void:
	for frame in frames:
		if fight:
			for seat in players:
				_input.call("send_virtual_aim", seat, _aim(seat))
				# Each in turn, straight from its staff (mana and wind-ups aside), every `--every` frames.
				if (_frame + seat * 13) % int(_args.get("every", "40")) == 0:
					var wizard := _flow.call("get_wizard", seat) as Actor
					if wizard != null:
						var aim: Vector2 = _aim(seat)
						root.get_node("Spells").call("cast_staff", wizard.id, 1, wizard.global_position + Vector2(0.0, -12.0) + aim * 14.0, aim, 100.0)
			_frame += 1
		if filmed >= 0 and _args.has("walk"):
			var way := Vector2(float(_args["walk"].get_slice(",", 0)), float(_args["walk"].get_slice(",", 1)))
			for action: Array in [[&"move_right", way.x], [&"move_left", -way.x], [&"move_down", way.y], [&"move_up", -way.y]]:
				_input.call("send_virtual", 0, action[0], maxf(action[1], 0.0))
		await process_frame


func _start(players: int) -> bool:
	var id := StringName(_args.get("room", "gardens_avenue"))
	if id == &"hub":
		if _args.get("on", "") != "" or _args.has("sets"):
			(root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase).soft_light = 1.0
		EventBus.of(root).emit_signal("hub_requested", 0)
		if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", players - 1) != null, 600):
			fail("the hub did not start")
			return false
		await settle(20)
		for body: Actor in (_flow.get("contents") as RoomContents).bodies:
			if body.prop != null and body.prop.id == &"fire_pit":
				EventBus.of(root).prop_state_requested.emit(body.id, &"lit")
		if _args.get("on", "") != "" or _args.has("sets"):
			for lantern: Node in get_nodes_in_group(&"hub_lantern"):
				var flame := Marker2D.new()
				LightSpot.mark(flame, 95.0, 0.9, 0.05, Color(1.0, 0.72, 0.36))
				lantern.add_child(flame)
				var art := lantern as Sprite2D
				flame.position = art.offset + Vector2(24.0, 34.0) if not art.centered else art.offset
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
			root.get_node("Combat").call("hit", (_flow.call("get_wizard", 0) as Actor).id, foe, 9999.0, Vector2.RIGHT)


## Forty foes with health to last the measuring, spread over the room, and wizards that last too.
func _crowd() -> void:
	var kinds: Array[StringName] = [&"bone_scepter", &"torch"]
	for n in 40:
		var data := (_flow.call("_enemy_data_of", kinds[n % 2]) as EnemyBase).duplicate() as EnemyBase
		data.max_health = 100000.0
		var at := Vector2(80.0 + 68.0 * (n % 8), 70.0 + 50.0 * floorf(n / 8.0))
		_flow.call("_stand_enemy", (_flow.call("get_wizard", 0) as Node).get_parent(), data, at)
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.health.max_health = 100000.0
			wizard.health.health = 100000.0


func _aim(seat: int) -> Vector2:
	var wizard := _flow.call("get_wizard", seat) as Actor
	if _args.has("aim"):
		return Vector2(float(_args["aim"].get_slice(",", 0)), float(_args["aim"].get_slice(",", 1)))
	if _args.has("aims"):
		var aims: PackedStringArray = _args["aims"].split(";")
		var one: String = aims[seat % aims.size()]
		return Vector2(float(one.get_slice(",", 0)), float(one.get_slice(",", 1))).normalized()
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


## What each part of `--sets=` costs, by turns in one fight so the fight's own changes fall on all alike: the medians of
## the frames (wall time on this machine's renderer), Feel's own time for the parts, and the draw calls.
func _bench(show: Object, players: int) -> void:
	_drawn_frames.drawing = true
	draw_between = true
	var sets: PackedStringArray = _args["sets"].split(";")
	var walls: Array[PackedInt64Array] = []
	var draws: Array[PackedInt64Array] = []
	var steps := PackedInt64Array()
	var counted := PackedInt64Array()
	for k in sets.size():
		walls.append(PackedInt64Array())
		draws.append(PackedInt64Array())
	var parts_usec: Dictionary[String, int] = {}
	var lights: int = 0
	steps.resize(sets.size())
	counted.resize(sets.size())
	_crowd()
	await _play(40, players, true)
	# `--undrawn=1`: nothing is drawn, so a frame's time is the main thread's own work without its drawing.
	RenderingServer.render_loop_enabled = _args.get("undrawn", "0") != "1"
	for turn in int(_args["bench"]):
		for k in sets.size():
			_glow.set("way", int(sets[k].get_slice("-", 0)))
			_glow.set("only", StringName(sets[k].get_slice("-", 1)) if "-" in sets[k] else &"")
			for frame in 8:
				var used: Dictionary = _glow.get("step_usec")
				used.clear()
				var since: int = Time.get_ticks_usec()
				await _play(1, players, true)
				if frame < 2:
					continue
				walls[k].append(Time.get_ticks_usec() - since)
				draws[k].append(roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				for part: StringName in used:
					steps[k] += used[part]
					parts_usec["%s %s" % [sets[k], part]] = parts_usec.get("%s %s" % [sets[k], part], 0) + int(used[part])
				counted[k] += 1
				lights = maxi(lights, int(_glow.get("lit")))
	RenderingServer.render_loop_enabled = true
	var foes: int = (_flow.get("_enemies") as Array).filter(func(foe: Variant) -> bool: return is_instance_valid(foe)).size()
	for k in sets.size():
		walls[k].sort()
		draws[k].sort()
		print("BENCH %-28s frame %.2f ms  draws %d  its step %.2f ms  foes %d" % [sets[k], walls[k][walls[k].size() / 2] / 1000.0, draws[k][draws[k].size() / 2], steps[k] / 1000.0 / maxf(counted[k], 1.0), foes])
	print("BENCH most lights at once ", lights)
	for name: String in parts_usec:
		print("BENCH part %s: %.2f ms" % [name, parts_usec[name] / 1000.0 / maxf(counted[sets.find(name.get_slice(" ", 0))], 1.0)])
