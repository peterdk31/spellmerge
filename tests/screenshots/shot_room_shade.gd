extends "res://tests/screenshots/shot_spell_light.gd"
## TRIAL films of the rooms' low light on bodies and floor alike (gameplay/feel/shade_field.gd). `shot_spell_light.gd`'s
## words, and `--shade=0` (today's shades), `--walk=x,y` (wizard 0 walks that way), `--turn=<frame>` (and back from
## there on), `--close=2` (that many times larger, round wizard 0, or `--round=x,y` from where it came in),
## `--shade_bench=1` (what the field's step costs, and the draw calls).

const ShadeFieldScript := preload("res://gameplay/feel/shade_field.gd")
const GARDEN_CASTS: Dictionary[String, float] = {
	"res://content/props/bush_cone/bush_cone.tres": 46.0,
	"res://content/props/garden_statue/garden_statue.tres": 62.0,
	"res://content/props/garden_lamp/garden_lamp.tres": 50.0,
	"res://content/props/garden_lamp_dead/garden_lamp_dead.tres": 50.0,
}

var _from: Vector2 = Vector2.INF


func _start(players: int) -> bool:
	ShadeFieldScript.on = _args.get("shade", "1") == "1"
	_from = Vector2.INF
	var id := StringName(_args.get("room", "gardens_avenue"))
	if String(id).begins_with("gardens"):
		_gardens(root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase)
	return await super(players)


## The gardens by the same rule: their sun is a `ShadeLight`, their bushes, statue and lamps say how high they stand, and
## the shades baked under those are taken out.
func _gardens(room: RoomBase) -> void:
	# Packed anew on both sides, so all else in the two films is the same.
	var new: bool = ShadeFieldScript.on
	var sun := ShadeLight.new()
	sun.way = Vector2(1.5, 0.5)
	sun.long = sun.way.length()
	sun.colour = Color8(6, 10, 30, 130)
	sun.fade = 0.25
	if new:
		room.shade_light = sun
	for path: String in GARDEN_CASTS if new else {}:
		for look: PropStateLook in (load(path) as PropBase).looks:
			look.casts = GARDEN_CASTS[path]
			look.casts_shape = true
	var scene: Node = room.scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	for node: Node in scene.get_node("Lying").get_children():
		if new and node.name.begins_with("Shade"):
			node.free()
	var packed := PackedScene.new()
	packed.pack(scene)
	scene.free()
	room.scene = packed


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
	if _args.has("shade_bench"):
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
	var field: ShadeFieldScript = root.get_node("Feel").get("shade_field")
	print("SHADE things %d bodies' %d lost %d most in a square %d | us: things %d bodies %d upload %d | draws %d" % [field.things, field.rows_used - field.things, field.lost, field.most_in_cell, field.usec_things, field.usec_bodies, field.usec_upload, RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
