extends "res://tests/screenshots/shot_spell_light.gd"
## Films of the rooms' low light on bodies and floor alike (gameplay/feel/shade_field.gd). `shot_spell_light.gd`'s
## words, and `--walk=x,y` (wizard 0 walks that way), `--turn=<frame>` (and back from there on), `--close=2` (that many
## times larger, round wizard 0, or `--round=x,y` from where it came in), `--tell=1` (how many shades there are, and the
## draw calls), `--cost=240` (what so many frames cost the main thread, no pictures),
## `--numbers=0` (so many sprites carry their body's number), `--effects=1` (`EffectsSetting`), `--lit=1` (what a won room lights is lit), `--candle=x,y,out,on` (all is lit,
## but the candle nearest that place from wizard 0 goes out at the one frame and is lit at the other). It films an
## older game too: nothing of the shades is named by script.

var _from: Vector2 = Vector2.INF
var _candle: Actor = null


func _start(players: int) -> bool:
	_from = Vector2.INF
	if _args.has("cost"):
		_args["bench"] = "1"
	if _args.has("numbers"):
		((root.get_node("Feel").call("spectacle") as Node).get("glow") as Object).get("bodies").set("numbers_most", int(_args["numbers"]))
	if _args.has("effects"):
		root.get_node("Feel").call("set_effects_mode", int(_args["effects"]))
	var started: bool = await super(players)
	if _args.has("lit") or _args.has("candle"):
		for node: Node in root.find_children("*", "", true, false):
			var prop := node as Actor
			if prop != null and prop.prop != null and prop.state_triggers != null and prop.state_triggers.states != null and prop.state_triggers.states.on_cleared != &"":
				prop.state_triggers.enter(prop.state_triggers.states.on_cleared)
	_candle = null
	if _args.has("candle"):
		var at: Vector2 = (_flow.call("get_wizard", 0) as Node2D).global_position + Vector2(_part("candle", 0), _part("candle", 1))
		for node: Node in root.find_children("*", "", true, false):
			var prop := node as Actor
			if prop != null and prop.prop != null and prop.state_triggers != null and prop.state_triggers.states != null and prop.state_triggers.states.on_cleared != &"":
				if _candle == null or prop.global_position.distance_to(at) < _candle.global_position.distance_to(at):
					_candle = prop
	return started


func _part(word: String, at: int) -> float:
	return float(_args[word].get_slice(",", at))


## What a frame costs the main thread, without the simulation and the drawing: every `_process`, and what is done just
## before the draw. Without one of the new code's names, so an older game says the same of itself.
func _bench(players: int) -> void:
	var first := Mark.new()
	first.process_priority = -1000000
	var last := Mark.new()
	last.process_priority = 1000000
	root.add_child(first)
	root.add_child(last)
	var drawn: Array[int] = [0]
	var pre_draw: Callable = func() -> void: drawn[0] = Time.get_ticks_usec()
	RenderingServer.frame_pre_draw.connect(pre_draw)
	var looks := PackedFloat64Array()
	var before := PackedFloat64Array()
	var all := PackedFloat64Array()
	var feel: Node = root.get_node("Feel")
	# (The pictures' are worked out on one thread, so they repeat: the game's own are not.)
	feel.call(&"set_effect_threads", true)
	feel.call(&"profile_parts", Time.get_ticks_usec)
	var frames: int = int(_args.get("cost", "1"))
	var was: PackedInt64Array = (feel.get(&"step_profile") as PackedInt64Array).duplicate()
	for n in frames:
		await _play(1, players, _args.get("fight", "0") == "1")
		await RenderingServer.frame_post_draw
		looks.append(last.at - first.at)
		before.append(drawn[0] - last.at)
		all.append(drawn[0] - first.at)
	RenderingServer.frame_pre_draw.disconnect(pre_draw)
	var parts: PackedInt64Array = feel.get(&"step_profile")
	var names: PackedStringArray = feel.get(&"PROFILE_PARTS")
	for n in names.size():
		print("COST part %-14s %.3f ms mean" % [names[n], (parts[n] - was[n]) / 1000.0 / frames])
	_say("looks", looks)
	_say("before the draw", before)
	_say("all", all)
	_tell()


class Mark:
	extends Node
	var at: int = 0

	func _process(_delta: float) -> void:
		at = Time.get_ticks_usec()


func _say(what: String, times: PackedFloat64Array) -> void:
	times.sort()
	print("COST %-16s %.3f ms median, %.3f ms 95%%" % [what, times[times.size() / 2] / 1000.0, times[times.size() * 95 / 100] / 1000.0])


func _play(frames: int, players: int, fight: bool) -> void:
	if _candle != null and frames == 1:
		if _frame == int(_part("candle", 2)):
			_candle.state_triggers.enter(&"snuffed")
		elif _frame == int(_part("candle", 3)):
			_candle.state_triggers.enter(&"lit")
	if not _args.has("walk"):
		await super(frames, players, fight)
		return
	var walk := Vector2(float(_args["walk"].get_slice(",", 0)), float(_args["walk"].get_slice(",", 1)))
	var skip: int = int(_args.get("skip", "90"))
	for n in frames:
		var way: Vector2 = walk if _frame >= skip else Vector2.ZERO
		if _args.has("turn") and _frame >= int(_args["turn"]):
			way = -walk
		_input.call("send_virtual", 0, &"move_left", maxf(-way.x, 0.0))
		_input.call("send_virtual", 0, &"move_right", maxf(way.x, 0.0))
		_input.call("send_virtual", 0, &"move_up", maxf(-way.y, 0.0))
		_input.call("send_virtual", 0, &"move_down", maxf(way.y, 0.0))
		await super(1, players, fight)


func grab() -> Image:
	var image: Image = await super()
	if _args.has("tell"):
		_tell()
	if not _args.has("close"):
		return image
	var times: int = int(_args["close"])
	var wizard := _flow.call("get_wizard", 0) as Node2D
	if _from == Vector2.INF:
		_from = wizard.global_position
	var at: Vector2 = wizard.global_position + Vector2(0, -14)
	if _args.has("round"):
		at = _from + Vector2(float(_args["round"].get_slice(",", 0)), float(_args["round"].get_slice(",", 1)))
	var half: Vector2i = image.get_size() / times / 2
	var middle: Vector2i = Vector2i(on_screen(at) * Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)).clamp(half, image.get_size() - half)
	var part: Image = image.get_region(Rect2i(middle - half, half * 2))
	part.resize(part.get_width() * times, part.get_height() * times, Image.INTERPOLATE_NEAREST)
	return part


func _tell() -> void:
	var field: Object = root.get_node("Feel").get("shade_field")
	var rows: Object = field.get("rows") if field != null else null
	var draws: int = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("SHADE things %s of %s, no room for %s | draws %d" % [rows.get("things") if rows != null else "-", rows.get("used") if rows != null else "-", rows.get("lost") if rows != null else "-", draws])
