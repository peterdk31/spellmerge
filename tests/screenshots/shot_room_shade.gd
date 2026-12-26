extends "res://tests/screenshots/shot_spell_light.gd"
## Films of the rooms' low light on bodies and floor alike (gameplay/feel/shade_field.gd). `shot_spell_light.gd`'s
## words, and `--walk=x,y` (wizard 0 walks that way), `--turn=<frame>` (and back from there on), `--close=2` (that many
## times larger, round wizard 0, or `--round=x,y` from where it came in), `--tell=1` (how many shades there are, and the
## draw calls). It names nothing of the shades by script, so it films an older game too.

var _from: Vector2 = Vector2.INF


func _start(players: int) -> bool:
	_from = Vector2.INF
	return await super(players)


func _play(frames: int, players: int, fight: bool) -> void:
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
