extends "res://tests/support/screenshot.gd"
## Films of the spells' light on the world (gameplay/feel/world_glow.gd): rooms as they are played, the same moments
## with it and without (`--glow=0`), one seed. With --fixed-fps 60 only.
##
## `-- --scenes=name=gardens+room=gardens_avenue+at=x,y+cards=bolt,fire|...` over the words given for all:
## `--room` (a room's id, `hub`), `--players`, `--fight=1` (foes come), `--budget`, `--crowd=40` (so many foes) of `--foes=torch,...`,
## `--cards=bolt,fire/bolt,frost` (a spell a seat, by turns), `--at=x,y;x,y` (how far from where they come in they stand), `--aim=x,y` (else the
## nearest foe), `--every` (frames between casts), `--skip`, `--film` (frames, every `--step`th saved as
## `<name>/0000.jpg`), `--split=1`, `--mirror=1..3`, `--pause=1`, `--flashes=0`, `--still=1` (lamps light the world too), `--light=0` (Dynamic lighting off), `--glow=0..2` (every room's `spell_glow`), `--bench=<turns>` (no pictures: what it costs).

const WorldGlowScript := preload("res://gameplay/feel/world_glow.gd")
const FIGHT_SEED: int = 5
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")

var _args: Dictionary[String, String] = {}
var _frame: int = 0
var _flow: Node = null
var _input: Node = null
var _places: Array[Vector2] = []


func _init() -> void:
	pin_room = false


func take() -> void:
	for word: String in OS.get_cmdline_user_args():
		_args[word.get_slice("=", 0).trim_prefix("--")] = word.substr(word.find("=") + 1)
	var all: Dictionary[String, String] = _args.duplicate()
	for scene: String in all.get("scenes", "name=spell_light").split("|"):
		_args = all.duplicate()
		_places.clear()
		_frame = 0
		for word: String in scene.split("+"):
			_args[word.get_slice("=", 0)] = word.substr(word.find("=") + 1)
		await _take_room()
		_flow.call("stop_run")
		await settle(4)


func _take_room() -> void:
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	var players: int = int(_args.get("players", "1"))
	for seat in players:
		_input.call("add_virtual_device", seat)
	root.get_node("Feel").call("set_spell_light", _args.get("light", "1") == "1")
	if _args.has("split"):
		root.get_node("Feel").call("set_split_mode", SplitScreenSetting.EQUAL)
	if _args.has("flashes"):
		root.get_node("Feel").set("flash_enabled", _args["flashes"] == "1")
	if not await _start(players):
		return
	var fight: bool = _args.get("fight", "0") == "1"
	if _args.has("at"):
		for a: String in _args["at"].split(";"):
			_places.append(Vector2(float(a.get_slice(",", 0)), float(a.get_slice(",", 1))))
		for seat in mini(players, _places.size()):
			var wizard := _flow.call("get_wizard", seat) as Actor
			wizard.set_place(wizard.global_position + _places[seat])
	if _args.get("still", "0") == "1":
		(root.get_node("Feel").call("spectacle").get("glow") as Object).set("still_on", true)
	_arm(players)
	if int(_args.get("crowd", "0")) > 0:
		_crowd()
	root.get_node("Hud").set("visible", false)
	# The game steps and nothing is drawn while it waits; it needs --fixed-fps, and must go if the game gets GPU
	# particles. Its last frames are drawn, for a floor is baked a tile a drawn frame.
	RenderingServer.render_loop_enabled = false
	await _play(maxi(int(_args.get("skip", "90")) - 24, 1), players, fight)
	RenderingServer.render_loop_enabled = true
	await _play(24, players, fight)
	if _args.has("bench"):
		await _bench(players)
		return
	var shot_name: String = _args.get("name", "spell_light")
	DirAccess.make_dir_recursive_absolute("%s/%s" % [SHOTS_DIR, shot_name])
	var step: int = int(_args.get("step", "2"))
	paused = _args.get("pause", "0") == "1"
	for at in int(_args.get("film", "2")) / step:
		RenderingServer.render_loop_enabled = false
		await _play(maxi(step - 1, 1), players, fight)
		RenderingServer.render_loop_enabled = true
		(await grab()).save_jpg("%s/%s/%04d.jpg" % [SHOTS_DIR, shot_name, at], 0.95)
	paused = false


## A spell a seat, by turns (`--cards`).
func _arm(players: int) -> void:
	if not _args.has("cards"):
		return
	var spells: Node = root.get_node("Spells")
	var kits: PackedStringArray = _args["cards"].split("/")
	for seat in players:
		var cards: Array[StringName] = []
		for card: String in kits[seat % kits.size()].split(","):
			cards.append(StringName(card))
		spells.call("install_staff", (_flow.call("get_wizard", seat) as Actor).id, 1, spells.call("compile_staff", cards, STAFF))


## `frames` frames of the game, each wizard casting in turn, straight from its staff (mana and wind-ups aside).
func _play(frames: int, players: int, fight: bool) -> void:
	var every: int = int(_args.get("every", "40"))
	for frame in frames:
		for seat in players if fight or _args.has("aim") else 0:
			var wizard := _flow.call("get_wizard", seat) as Actor
			if wizard == null:
				continue
			var aim: Vector2 = _aim(wizard)
			_input.call("send_virtual_aim", seat, aim)
			if (_frame + seat * 13) % every == 0:
				root.get_node("Spells").call("cast_staff", wizard.id, 1, wizard.global_position + Vector2(0.0, -12.0) + aim * 14.0, aim, 100.0)
		_frame += 1
		await process_frame


func _start(players: int) -> bool:
	var id := StringName(_args.get("room", "gardens_avenue"))
	var registry: Node = root.get_node("Registry")
	var room := registry.call("get_resource", &"rooms", id) as RoomBase
	if room == null:
		fail("no room %s" % id)
		return false
	seed(FIGHT_SEED)
	if id == &"hub":
		room.spell_glow = float(_args.get("glow", str(room.spell_glow)))
		EventBus.of(root).emit_signal("hub_requested", 0)
		if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", players - 1) != null, 600):
			fail("the hub did not start")
			return false
		await settle(20)
		return true
	room = room.duplicate() as RoomBase
	room.id = StringName("%s_lit" % id)
	room.spell_glow = float(_args.get("glow", str(room.spell_glow)))
	var fill: StringName = RoomKind.FILL_ENEMIES if _args.get("fight", "0") == "1" else RoomKind.FILL_NONE
	if _args.get("fill", "") != "":
		fill = StringName(_args["fill"])
	if _args.has("mirror"):
		return await _start_mirrored(room.id, registry, room)
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, &"", fill, int(_args.get("budget", "18"))))
	if not _flow.call("start_run", 0):
		fail("the run did not start")
		return false
	await settle(30)
	return true


## `room` alone, turned over (`--mirror`: 1 across, 2 down, 3 both).
func _start_mirrored(id: StringName, registry: Node, room: RoomBase) -> bool:
	PinnedRun.pin(registry, room, &"", RoomKind.FILL_NONE)
	var map := BiomeMap.new()
	map.add_room(PinnedRun.room_id(room), Vector2.ZERO, int(_args["mirror"]))
	map.work_out_depths()
	if not _flow.call("start_biome", 0, map, [] as Array[RoomFight]) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % id)
		return false
	await settle(30)
	return true


## Forty foes with health to last the measuring, spread over the room, and wizards that last too.
func _crowd() -> void:
	var kinds: PackedStringArray = str(_args.get("foes", "bone_scepter,torch")).split(",")
	for n in int(_args.get("crowd", "0")):
		var data := (_flow.call("_enemy_data_of", StringName(kinds[n % kinds.size()])) as EnemyBase).duplicate() as EnemyBase
		data.max_health = 100000.0
		var at := Vector2(80.0 + 68.0 * (n % 8), 70.0 + 50.0 * floorf(n / 8.0))
		_flow.call("_stand_enemy", (_flow.call("get_wizard", 0) as Node).get_parent(), data, at)
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.health.max_health = 100000.0
			wizard.health.health = 100000.0


## Toward `--aim`, else the nearest foe.
func _aim(wizard: Actor) -> Vector2:
	if _args.has("aim"):
		return Vector2(float(_args["aim"].get_slice(",", 0)), float(_args["aim"].get_slice(",", 1))).normalized()
	var way := Vector2.UP
	var nearest: float = INF
	for foe: Variant in _flow.get("_enemies"):
		if not is_instance_valid(foe):
			continue
		var to: Vector2 = (foe as Node2D).global_position - wizard.global_position
		if to.length() < nearest and to.length() > 1.0:
			nearest = to.length()
			way = to.normalized()
	return way


## What each part costs, by turns in one fight, each turn begun with another part, so its own changes fall on all alike (four turns or a multiple; `lamps`: all, and the lights that stand): the medians of the frames (wall
## time, this machine's renderer), the draw calls, and its step alone on the main thread.
func _bench(players: int) -> void:
	_drawn_frames.drawing = true
	draw_between = true
	var spectacle: Node = root.get_node("Feel").call("spectacle")
	var glow: Object = spectacle.get("glow")
	var parts: PackedStringArray = ["off", "things", "all", "lamps"]
	var walls: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), PackedInt64Array()]
	var draws: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), PackedInt64Array()]
	var steps := PackedInt64Array()
	var most: int = 0
	for turn in int(_args["bench"]):
		for place in parts.size():
			var k: int = (place + turn) % parts.size()
			glow.set("on", k > 0)
			glow.call("light_floors", k >= 2)
			glow.set("still_on", k == 3)
			RenderingServer.render_loop_enabled = false
			await _play(20, players, true)
			RenderingServer.render_loop_enabled = true
			await _play(1, players, true)
			for frame in 4:
				var since: int = Time.get_ticks_usec()
				await _play(1, players, true)
				walls[k].append(Time.get_ticks_usec() - since)
				draws[k].append(roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			if k == 2:
				most = maxi(most, int((glow.get("lights") as Object).get("count")))
				var table: ActorsView = (root.get_node("Actors").get("view")) as ActorsView
				for again in 40:
					var since: int = Time.get_ticks_usec()
					(glow as WorldGlowScript).field.finish()
					glow.call("step", float(again), 0.0, root.get_node("Projectiles"), table, spectacle.get("near"), spectacle.call("view_boxes"))
					steps.append(Time.get_ticks_usec() - since)
	_bench_parts(spectacle, glow as WorldGlowScript)
	for k in parts.size():
		walls[k].sort()
		draws[k].sort()
		print("BENCH %-7s frame %.1f ms  draws %d" % [parts[k], walls[k][walls[k].size() / 2] / 1000.0, draws[k][draws[k].size() / 2]])
	steps.sort()
	print("BENCH its step %.3f ms (median), %.3f ms (95%%), lights at most %d" % [steps[steps.size() / 2] / 1000.0, steps[steps.size() * 95 / 100] / 1000.0, most])


## The step's parts by themselves, 200 times each on the last frame: ms a frame.
func _bench_parts(spectacle: Node, glow: WorldGlowScript) -> void:
	var table: ActorsView = (root.get_node("Actors").get("view")) as ActorsView
	var manager := root.get_node("Projectiles") as WorldGlowScript.ProjectileManagerScript
	var seen: Variant = spectacle.call("view_boxes")
	var near: Variant = spectacle.get("near")
	var parts: Dictionary[String, Callable] = {
		"shots": func() -> void: glow._follow_shots(manager.shot_view, 0.0),
		"beams": func() -> void: glow._follow_beams(),
		"other spells": func() -> void: glow._follow_spells(0.0),
		"places": glow._ask_places,
		"rows": func() -> void: glow.lights.write(1.0, 0.0),
		"field": func() -> void: glow.field.work(glow.lights.rows, glow.lights.count, 1.0),
		"its kernel": func() -> void: glow.field._kernel.call(&"glow_field", glow.field, glow.lights.rows, glow.lights.count),
		"its upload": func() -> void: glow.field._upload.hand(glow.field._image),
		"bodies": func() -> void: glow.bodies.step(table, near),
		"uncover": func() -> void: glow.uncover(spectacle.get("carried_lights")),
		"all": func() -> void: glow.step(1.0, 0.0, manager, table, near, seen),
	}
	for part: String in parts:
		var since: int = Time.get_ticks_usec()
		for again in 200:
			parts[part].call()
		print("BENCH   %-13s %.4f ms" % [part, (Time.get_ticks_usec() - since) / 200000.0])
	# As in a frame: begun, the frame's other work for 2 ms, then waited for and handed over.
	var begun: int = 0
	var waited: int = 0
	for again in 200:
		var since: int = Time.get_ticks_usec()
		glow.step(1.0, 0.0, manager, table, near, seen)
		begun += Time.get_ticks_usec() - since
		while Time.get_ticks_usec() - since < 2000:
			pass
		since = Time.get_ticks_usec()
		glow.field.finish()
		waited += Time.get_ticks_usec() - since
	print("BENCH   in a frame    %.4f ms to begin, %.4f ms to hand over (threads %s)" % [begun / 200000.0, waited / 200000.0, glow.jobs.threaded])
