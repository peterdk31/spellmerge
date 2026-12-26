extends Node2D
## The spell light film round: a prototype only, never merged as it is. View only.
##
## Three ways (`way`; 0 off) for the shots, hits and blasts near the view to light the world, none of them a pool:
## 1 THINGS: what stands is lit on the side that faces the light, the floor hardly;
## 2 GROUND: the baked floor's own drawing catches it, brighter ahead, a wake cooling behind;
## 3 ELEMENTS: both, fire, frost and lightning each its own way.
##
## This writes a row a light into one small texture (`_rows`); the shaders do the rest: a quad a light on the
## floor (`spell_glow_floor.gdshader`), and the bodies' sprites, which sum the lights at their own corners
## (`spell_glow_thing.gdshader`; here on a twin of each sprite, built for good in the bodies' shader).

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const FLOOR_SHADER: Shader = preload("res://gameplay/feel/spell_glow_floor.gdshader")
const THING_SHADER: Shader = preload("res://gameplay/feel/spell_glow_thing.gdshader")

const THINGS: int = 1
const GROUND: int = 2
const ELEMENTS: int = 3
## The most lights at once, and floats a light's row holds.
const LIGHTS: int = 48
const ROW: int = 16
const HEIGHT: float = 12.0
const PLAIN: int = 0
const FIRE: int = 1
const FROST: int = 2
const LIGHTNING: int = 3
## How long a light takes to come (s), how fast its wake's end follows (a share a second), and how long it takes to go.
const COMES: float = 0.09
const GOES: float = 0.4
const WAKE: PackedFloat32Array = [3.4, 2.2, 5.0, 9.0]
## A light this dark a place needs its floor uncovered through the grid (a dark hall).
const HALL_DARK: float = 0.1
const HALL_REACH: float = 78.0

var way: int = 0
## The bench's: `floor` or `things` draws that part alone.
var only: StringName = &""
var bolts: ThunderboltView = null
var step_usec: Dictionary[StringName, int] = {}
## How many lights and floor quads were drawn (for the bench).
var lit: int = 0

var _seq: PackedInt32Array = PackedInt32Array()
var _slot: PackedInt32Array = PackedInt32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _end: PackedVector2Array = PackedVector2Array()
var _dir: PackedVector2Array = PackedVector2Array()
var _strength: PackedFloat32Array = PackedFloat32Array()
var _most: PackedFloat32Array = PackedFloat32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedInt32Array = PackedInt32Array()
var _colour: PackedColorArray = PackedColorArray()
var _pop: PackedFloat32Array = PackedFloat32Array()
var _rows: PackedFloat32Array = PackedFloat32Array()
var _shared: PackedFloat32Array = PackedFloat32Array()
var _image: Image = null
var _texture: ImageTexture = null
var _thing: ShaderMaterial = ShaderMaterial.new()
var _twins: Dictionary[int, Sprite2D] = {}
var _floors: Dictionary[int, RID] = {}
var _floor_materials: Dictionary[int, ShaderMaterial] = {}
var _grid_rows: PackedFloat32Array = PackedFloat32Array()
var _last: float = 0.0
var _args: Array = []
var _again: bool = false
var _crowding: float = 1.0
## The floors' bakes there are (looked for again now and then).
var _known: Array[Node] = []


func _init() -> void:
	top_level = true
	_seq.resize(LIGHTS)
	_seq.fill(-1)
	_slot.resize(LIGHTS)
	_at.resize(LIGHTS)
	_end.resize(LIGHTS)
	_dir.resize(LIGHTS)
	_strength.resize(LIGHTS)
	_most.resize(LIGHTS)
	_reach.resize(LIGHTS)
	_kind.resize(LIGHTS)
	_colour.resize(LIGHTS)
	_pop.resize(LIGHTS)
	_rows.resize(LIGHTS * ROW)
	_shared.resize(LIGHTS)
	_image = Image.create_empty(4, LIGHTS, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)
	_thing.shader = THING_SHADER


func _took(part: StringName, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	step_usec[part] = step_usec.get(part, 0) + now - since
	return now


func step(spectacle: Node, light: SpellLightScript, carried: CarriedLightsScript, rooms: RoomLightsScript, manager: ManagerScript, table: ActorsScript, near: NearBodiesScript, now: float) -> void:
	var delta: float = clampf(now - _last, 0.0, 0.1)
	_last = now
	_args = [spectacle, light, carried, rooms, manager, table, near, now]
	if way == 0 or light == null or table == null or near == null or manager == null:
		_hide_all()
		if _again:
			light.light_carried(carried.rows, carried.count)
		return
	var view: Rect2 = spectacle.call("view_rect")
	var began: int = Time.get_ticks_usec()
	if delta > 0.0 or not _again:
		_step_shots(light, manager, view, delta)
	var count: int = _write_rows(light, view)
	lit = count
	# Many at once each give a little less, eased, so a full fight is no brighter than a few shots are.
	if not _again:
		_crowding = lerpf(_crowding, 1.0 / (1.0 + maxf(float(count) - 6.0, 0.0) * 0.03), 1.0 - exp(-3.0 * delta))
	_share(count)
	_image.set_data(4, LIGHTS, false, Image.FORMAT_RGBAF, _rows.to_byte_array())
	_texture.update(_image)
	var dark: float = _dark_at(light, rooms, view.get_center())
	if dark < HALL_DARK:
		_uncover(light, carried, count)
	began = _took(&"lights", began)
	_draw_floors(view, 0 if only == &"things" else count, dark, now)
	began = _took(&"floor", began)
	_thing.set_shader_parameter(&"lights", _texture)
	_thing.set_shader_parameter(&"count", count)
	_thing.set_shader_parameter(&"now", now)
	_thing.set_shader_parameter(&"way", way)
	_thing.set_shader_parameter(&"dark", maxf(dark, 0.3) if dark >= HALL_DARK else 0.6)
	_thing.set_shader_parameter(&"strength", _daylight(dark) * [0.0, 11.0, 1.8, 7.5][way])
	_step_twins(table.view, near, view, 0 if only == &"floor" else count)
	_took(&"things (twins)", began)


## Lights that stand close share what they give: a dozen fires on one spot are hardly brighter there than two. By how
## strong and how near each is, so it goes up and down as they come and go, never at once.
func _share(count: int) -> void:
	for k in count:
		var at := Vector2(_rows[k * ROW], _rows[k * ROW + 1])
		var others: float = 0.0
		for j in count:
			if j != k:
				var i: int = j * ROW
				others += _rows[i + 7] * maxf(1.0 - at.distance_to(Vector2(_rows[i], _rows[i + 1])) / (_rows[i + 8] * 1.6), 0.0)
		_shared[k] = _crowding / (1.0 + 0.5 * others)
	for k in count:
		_rows[k * ROW + 7] *= _shared[k]


## The film's: the same moment drawn another way.
func again(another: int) -> void:
	way = another
	_again = true
	if _args.size() == 8:
		step(_args[0], _args[1], _args[2], _args[3], _args[4], _args[5], _args[6], _args[7])
	_again = false


func _hide_all() -> void:
	for key: int in _floors:
		RenderingServer.canvas_item_clear(_floors[key])
	for key: int in _twins:
		if is_instance_valid(_twins[key]):
			_twins[key].visible = false


## How bright the room's own dark is at `at` (its brightest channel).
func _dark_at(light: SpellLightScript, rooms: RoomLightsScript, at: Vector2) -> float:
	if rooms != null and rooms.map != null:
		var image: Image = rooms.map.get_image()
		var share: Vector2 = ((at - rooms.map_rect.position) / rooms.map_rect.size).clamp(Vector2.ZERO, Vector2(0.999, 0.999))
		var c: Color = image.get_pixelv(Vector2i(share * Vector2(image.get_size())))
		return maxf(c.r, maxf(c.g, c.b))
	return light.ambient * maxf(light.shade.r, maxf(light.shade.g, light.shade.b))


## By day a spell's light is faint beside the sun's.
static func _daylight(dark: float) -> float:
	return lerpf(1.0, 0.4, smoothstep(0.65, 1.0, dark))


## The shots near the view, each in the row it began in until it ends; one that ends flares and goes, its wake with it.
func _step_shots(light: SpellLightScript, manager: ManagerScript, view: Rect2, delta: float) -> void:
	var shots: Object = manager.shot_view
	var held: Dictionary[int, bool] = {}
	for k in LIGHTS:
		if _seq[k] == -1:
			continue
		var slot: int = _slot[k]
		if _seq[k] >= 0 and shots.is_alive(slot) and shots.get_seq_of(slot) == _seq[k]:
			var to: Vector2 = shots.get_position_of(slot)
			var moved: Vector2 = to - _at[k]
			if moved.length() > 90.0:
				# It jumped (a portal, a swap): its wake does not cross the room.
				_end[k] = to
			elif moved.length() > 0.2:
				_dir[k] = _dir[k].lerp(moved.normalized(), minf(delta * 14.0, 1.0))
			_at[k] = to
			held[slot] = true
			_strength[k] = move_toward(_strength[k], _most[k], delta * _most[k] / COMES)
		else:
			if _seq[k] >= 0:
				_seq[k] = -2
				_pop[k] = 1.0
			_pop[k] = maxf(_pop[k] - delta / GOES, 0.0)
			_strength[k] = move_toward(_strength[k], 0.0, delta * _most[k] / GOES)
			if _strength[k] <= 0.0:
				_seq[k] = -1
		var follow: float = 1.0 - exp(-WAKE[_kind[k] if way == ELEMENTS else PLAIN] * delta)
		_end[k] = _end[k].lerp(_at[k], follow)
	var near: Rect2 = view.grow(70.0)
	var free: int = 0
	for slot in shots.slot_high():
		if not shots.is_alive(slot) or held.has(slot) or not near.has_point(shots.get_position_of(slot)):
			continue
		while free < LIGHTS and _seq[free] != -1:
			free += 1
		if free >= LIGHTS:
			break
		_begin(light, manager, shots, free, slot)


func _begin(light: SpellLightScript, manager: ManagerScript, shots: Object, k: int, slot: int) -> void:
	_seq[k] = shots.get_seq_of(slot)
	_slot[k] = slot
	_at[k] = shots.get_position_of(slot)
	_end[k] = _at[k]
	_dir[k] = Vector2.ZERO
	_strength[k] = 0.0
	_pop[k] = 0.0
	# A small quick shot is weak, a big slow one strong.
	var size: float = shots.get_radius_of(slot)
	var big: float = clampf((size - 1.5) / 7.0, 0.0, 1.0)
	_most[k] = lerpf(0.62, 1.25, big)
	_reach[k] = lerpf(46.0, 92.0, big)
	var look: int = shots.get_look_of(slot)
	_kind[k] = FIRE if look & 1 != 0 else (FROST if look & 2 != 0 else (LIGHTNING if look & 16 != 0 else PLAIN))
	var data: Color = manager.look_color_for(shots.get_actor_of(slot), 1, look)
	var core: Color = shots.get_core_of(slot)
	_colour[k] = _glow_of(light, data, core)


static func _glow_of(light: SpellLightScript, data: Color, core: Color) -> Color:
	var row := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, data.r, data.g, data.b, data.a, core.r, core.g, core.b, 0])
	var glow: Vector3 = light.grid.glow_of(row, 0)
	return Color(glow.x, glow.y, glow.z)


## Every light's row: the shots', then the cues' (hits and blasts, the strongest) and the bolts from the sky.
func _write_rows(light: SpellLightScript, view: Rect2) -> int:
	var count: int = 0
	var most: float = 0.0
	for k in LIGHTS:
		if _seq[k] == -1:
			continue
		# It flares as it ends: up over the first fifth of its going, then out.
		var flare: float = sin(clampf((1.0 - _pop[k]) * 5.0, 0.0, 1.0) * PI * 0.5) * _pop[k] * _pop[k] if _pop[k] > 0.0 else 0.0
		_row(count, _at[k], _end[k], _dir[k], _colour[k], _strength[k] + flare * 0.6 * _most[k], _reach[k] * (1.0 + 0.35 * flare), _kind[k], float(_seq[k] if _seq[k] >= 0 else k) , flare)
		count += 1
	# By their own slots, not their rows: how old each is tells how far it has come in (never at once).
	for slot in SpellLightScript.CUE_LIGHTS:
		if count >= LIGHTS:
			break
		var lasts: float = light._cue_seconds[slot]
		var age: float = _last - light._cue_from[slot]
		if lasts <= 0.0 or age >= lasts or light._cue_live == 0:
			continue
		var middle: Vector2 = light._cue_at[slot]
		var reach: float = light._cue_reach[slot]
		if not view.grow(reach * 1.4).has_point(middle):
			continue
		var colour: Color = _glow_of(light, light._cue_data[slot], light._cue_core[slot])
		var out: float = 1.0 - maxf(age, 0.0) / lasts
		most = light._cue_strength[slot] * out * smoothstep(-0.017, minf(0.09, lasts * 0.4), age)
		_row(count, middle, middle, Vector2.ZERO, colour, most * 1.7, maxf(reach * 1.5, 70.0), _kind_of(colour), float(slot), 1.0)
		count += 1
	for r in (bolts.bolts if bolts != null else 0):
		if count >= LIGHTS or bolts.age[r] >= 0.5:
			continue
		var out: float = 1.0 - bolts.age[r] / 0.5
		_row(count, bolts.at[r], bolts.at[r], Vector2.ZERO, Color(0.7, 0.85, 1.0), out * out * 2.2 * smoothstep(0.0, 0.035, bolts.age[r]), 210.0, LIGHTNING, float(bolts.id[r] % 97), 1.0)
		count += 1
	return count


## A cue tells no element: by its colour.
static func _kind_of(colour: Color) -> int:
	if colour.r > colour.b * 1.8 and colour.r > colour.g * 1.25:
		return FIRE
	return FROST if colour.b > colour.r * 1.4 else PLAIN


func _row(k: int, at: Vector2, end: Vector2, dir: Vector2, colour: Color, strength: float, reach: float, kind: int, seed: float, burst: float) -> void:
	var i: int = k * ROW
	_rows[i] = at.x
	_rows[i + 1] = at.y + HEIGHT
	_rows[i + 2] = end.x
	_rows[i + 3] = end.y + HEIGHT
	_rows[i + 4] = colour.r
	_rows[i + 5] = colour.g
	_rows[i + 6] = colour.b
	_rows[i + 7] = strength
	_rows[i + 8] = reach
	_rows[i + 9] = kind
	_rows[i + 10] = fposmod(seed * 0.6180339, 1.0)
	_rows[i + 11] = burst
	_rows[i + 12] = dir.x
	_rows[i + 13] = dir.y
	_rows[i + 14] = 0.85
	_rows[i + 15] = HEIGHT


## In a dark hall nothing is seen that the light's grid leaves black: a small faint light each, so what the floor and
## the things catch shows.
func _uncover(light: SpellLightScript, carried: CarriedLightsScript, count: int) -> void:
	_grid_rows = carried.rows.slice(0, carried.count * SpellLightScript.STRIDE)
	_grid_rows.resize((carried.count + count) * SpellLightScript.STRIDE)
	for k in count:
		var i: int = k * ROW
		var foot := Vector2(_rows[i], _rows[i + 1])
		var reach: float = minf(_rows[i + 8] * 1.35, HALL_REACH if _rows[i + 11] <= 0.0 else 130.0)
		SpellLightScript.write_spot_row(_grid_rows, carried.count + k, foot, reach, Color(_rows[i + 4], _rows[i + 5], _rows[i + 6]), minf(_rows[i + 7] * 0.2, 0.4), 0.0, 0.0)
	light.light_carried(_grid_rows, carried.count + count)


## A quad a light over each baked floor it reaches.
func _draw_floors(view: Rect2, count: int, dark: float, now: float) -> void:
	for key: int in _floors:
		RenderingServer.canvas_item_clear(_floors[key])
	if _known.is_empty() or Engine.get_process_frames() % 10 == 0:
		_known = get_tree().root.find_children(String(FloorBakeScript.SHOWN), "Sprite2D", true, false)
		# A floor that is not baked shows its own art.
		for bare: Node in get_tree().root.find_children(String(FloorBakeScript.FLOOR), "Sprite2D", true, false):
			if bare.get_node_or_null(NodePath(FloorBakeScript.SHOWN)) == null:
				_known.append(bare)
	for root: Variant in _known:
		if not is_instance_valid(root):
			continue
		var shown := root as Sprite2D
		var box: Rect2 = shown.global_transform * shown.get_rect()
		if not shown.is_visible_in_tree() or shown.texture == null or not box.intersects(view):
			continue
		var key: int = shown.get_instance_id()
		if not _floors.has(key):
			var made: RID = RenderingServer.canvas_item_create()
			RenderingServer.canvas_item_set_parent(made, get_canvas_item())
			RenderingServer.canvas_item_set_z_index(made, RoomBase.FLOOR_Z + 1)
			var fresh := ShaderMaterial.new()
			fresh.shader = FLOOR_SHADER
			RenderingServer.canvas_item_set_material(made, fresh.get_rid())
			_floors[key] = made
			_floor_materials[key] = fresh
		var material: ShaderMaterial = _floor_materials[key]
		material.set_shader_parameter(&"lights", _texture)
		material.set_shader_parameter(&"ground", shown.texture)
		material.set_shader_parameter(&"ground_at", Vector4(box.position.x, box.position.y, 1.0 / box.size.x, 1.0 / box.size.y))
		material.set_shader_parameter(&"now", now)
		material.set_shader_parameter(&"way", way)
		material.set_shader_parameter(&"dark", maxf(dark, 0.3) if dark >= HALL_DARK else 0.6)
		material.set_shader_parameter(&"strength", _daylight(dark) * [0.0, 0.9, 1.7, 1.6][way])
		var points := PackedVector2Array()
		var colours := PackedColorArray()
		var indices := PackedInt32Array()
		for k in count:
			var i: int = k * ROW
			var from := Vector2(_rows[i], _rows[i + 1])
			var reach: float = _rows[i + 8] * 2.2
			var quad: Rect2 = Rect2(from, Vector2.ZERO).expand(Vector2(_rows[i + 2], _rows[i + 3])).grow(reach).intersection(view.grow(8.0)).intersection(box)
			if not quad.has_area():
				continue
			var first: int = points.size()
			points.append_array([quad.position, Vector2(quad.end.x, quad.position.y), quad.end, Vector2(quad.position.x, quad.end.y)])
			var c := Color(float(k) / 255.0, 0.0, 0.0, 1.0)
			colours.append_array([c, c, c, c])
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
		if not points.is_empty():
			RenderingServer.canvas_item_add_triangle_array(_floors[key], indices, points, colours)


func _step_twins(table: ActorsView, near: NearBodiesScript, view: Rect2, count: int) -> void:
	for key: int in _twins.keys():
		if not is_instance_valid(_twins[key]):
			_twins.erase(key)
		else:
			_twins[key].visible = false
	if count == 0:
		return
	for n in near.count:
		var body := table.node_of(near.ids[n]) as Actor
		if body == null or not body.is_visible_in_tree():
			continue
		var feet: Vector2 = table.place_of(body)
		if not view.grow(60.0).has_point(feet):
			continue
		var foot: float = feet.y
		if body.prop != null:
			var box: Rect2 = body.prop.body_rect()
			if box.size.y < 10.0:
				continue
			var ground: Rect2 = body.prop.ground_rect()
			foot += ground.end.y if ground.has_area() else 0.0
		_twin_sprites(body, foot)


func _twin_sprites(node: Node, foot: float) -> void:
	for child in node.get_children():
		if child.has_meta(&"glow_twin") or (child is CanvasItem and not (child as CanvasItem).visible):
			continue
		if child.is_in_group(LightSpot.DRAWN_SHADOW) or child.is_in_group(LightSpot.PAINTED):
			continue
		var plain := child as Sprite2D
		var moving := child as AnimatedSprite2D
		var frame: Texture2D = null
		if plain != null:
			frame = plain.texture
		elif moving != null and moving.sprite_frames != null and moving.sprite_frames.has_animation(moving.animation):
			frame = moving.sprite_frames.get_frame_texture(moving.animation, moving.frame)
		if frame != null and (child as Node2D).z_index >= 0 and frame.get_height() >= 16:
			var key: int = child.get_instance_id()
			var twin: Sprite2D = _twins.get(key)
			if twin == null:
				twin = Sprite2D.new()
				twin.set_meta(&"glow_twin", true)
				var made := ShaderMaterial.new()
				made.shader = THING_SHADER
				twin.material = made
				child.add_child(twin, false, Node.INTERNAL_MODE_BACK)
				_twins[key] = twin
			twin.visible = true
			twin.texture = frame
			if plain != null:
				twin.centered = plain.centered
				twin.offset = plain.offset
				twin.flip_h = plain.flip_h
				twin.flip_v = plain.flip_v
				twin.hframes = plain.hframes
				twin.vframes = plain.vframes
				twin.frame = plain.frame
				twin.region_enabled = plain.region_enabled
				twin.region_rect = plain.region_rect
			else:
				twin.centered = moving.centered
				twin.offset = moving.offset
				twin.flip_h = moving.flip_h
				twin.flip_v = moving.flip_v
			var on := twin.material as ShaderMaterial
			on.set_shader_parameter(&"foot", foot)
			for shared: StringName in [&"lights", &"count", &"now", &"way", &"dark", &"strength"]:
				on.set_shader_parameter(shared, _thing.get_shader_parameter(shared))
		if child is Node2D:
			_twin_sprites(child, foot)


## Every light out at once (the picture script's, between two scenes).
func restart() -> void:
	_seq.fill(-1)
	_known.clear()
