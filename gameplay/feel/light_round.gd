extends Node2D
## A picture round on lighting: prototypes only, never merged as they are. The spectacle's (`round`), stepped
## after its light; every part is off until `turn_on`. View only.
##
## - `spells`: the shots near the view light the floor (the SHOTS largest, each keeping its place while it flies);
## - `thrown`: what stands near a lamp, a staff's light, a shot or a cue's light throws a shadow from it;
## - `lamps`: flames breathe and sway instead of stepping, reach further and glow;
## - `rim`: bodies and props lit along the side that faces a light, and faintly along the moon's;
## - `slow`: cloud shadows, or the moon through branches, drifting over the dark;
## - `mood`: the dark warms from where the last foe fell, and closes in as a boss is shown.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RIM_SHADER: Shader = preload("res://gameplay/feel/light_round_rim.gdshader")
const GLOW_SHADER: Shader = preload("res://gameplay/feel/light_round_glow.gdshader")
const CLOUDS: Texture2D = preload("res://gameplay/feel/light_round_clouds.png")
const BRANCHES: Texture2D = preload("res://gameplay/feel/light_round_branches.png")
const STRIDE: int = SpellLightScript.STRIDE
const SHOTS: int = 10
## Lightning from the sky: at most this many bolts light the whole room, each this far, going out over STRIKE_GOES s.
const STRIKES: int = 2
const STRIKE_REACH: float = 420.0
const STRIKE_GOES: float = 0.55
const STRIKE_COLOUR := Color(0.62, 0.78, 1.0)
const SHOT_REACH: float = 165.0
const LIGHTS: int = 20
const CASTERS: int = 96
const SHADE := Color(0.012, 0.02, 0.075)
const SHADE_MOST: float = 0.8
## A light still throws a shadow this many times as far as it lights the floor.
const THROW_REACH: float = 1.4
## How strong the moon's rim is, and where it comes from.
const MOON := Color(0.45, 0.6, 0.95)
const SUN := Vector2(0.9487, 0.3162)
const MOON_WAY := Vector2(-0.8, -0.6)

class Lamp:
	var at: Vector2 = Vector2.ZERO
	var foot: Vector2 = Vector2.ZERO
	var reach: float = 0.0
	var strength: float = 0.0
	var colour: Color = Color.WHITE
	var owner: int = -1

var parts: Dictionary[StringName, bool] = {}
## Which slow light the room has: "clouds", "branches", "evening" or none.
var flashes: bool = true
## The bolts from the sky there are (Feel hands them).
var bolts: ThunderboltView = null
var slow: StringName = &""
var _lamps: Array[Lamp] = []
var _lamp_count: int = 0
var _shot_seq: PackedInt32Array = PackedInt32Array()
var _shot_slot: PackedInt32Array = PackedInt32Array()
var _shot_at: PackedVector2Array = PackedVector2Array()
var _shot_strength: PackedFloat32Array = PackedFloat32Array()
var _shot_colour: PackedColorArray = PackedColorArray()
var _shot_reach: PackedFloat32Array = PackedFloat32Array()
var _rows: PackedFloat32Array = PackedFloat32Array()
var _moved: PackedFloat32Array = PackedFloat32Array()
var _floor: RID = RID()
var _glow: RID = RID()
var _glow_material := ShaderMaterial.new()
var _rims: Dictionary[int, Sprite2D] = {}
var _last: float = 0.0
var _mood: float = 0.0
## A foe has fallen: a room that never held one has no fight to breathe out after.
var _fell: bool = false
var _mood_from: Vector2 = Vector2.ZERO
var _mood_radius: float = 0.0
var _boss: float = 0.0
var _boss_want: float = 0.0
var _events: EventsScript = null
var shadows_drawn: int = 0
var step_usec: Dictionary[StringName, int] = {}


func _init() -> void:
	top_level = true
	for i in LIGHTS:
		_lamps.append(Lamp.new())
	_shot_seq.resize(SHOTS)
	_shot_slot.resize(SHOTS)
	_shot_at.resize(SHOTS)
	_shot_strength.resize(SHOTS)
	_shot_colour.resize(SHOTS)
	_shot_reach.resize(SHOTS)
	_shot_seq.fill(-1)
	_glow_material.shader = GLOW_SHADER


func turn_on(part: StringName) -> void:
	if part == &"all":
		for each: StringName in [&"spells", &"thrown", &"lamps", &"rim", &"slow", &"mood"]:
			parts[each] = true
	else:
		parts[part] = true


func has(part: StringName) -> bool:
	return parts.has(part)


func listen(events: EventsScript) -> void:
	if _events == events or events == null:
		return
	_events = events
	events.enemy_died.connect(func(_killer: int, _enemy: Node, at: Vector2, _shot: int) -> void:
		_mood_from = at
		_fell = true)
	events.room_cleared.connect(func(_id: StringName, _room: int) -> void:
		if not _fell:
			return
		_mood = maxf(_mood, 0.001)
		_mood_radius = 0.0)
	events.boss_shown.connect(func(_a: int, _n: String, _l: String, _m: PackedFloat32Array, _i: bool) -> void: _boss_want = 1.0)
	events.boss_hidden.connect(func(_a: int) -> void: _boss_want = 0.0)


func step(spectacle: Node, light: SpellLightScript, carried: CarriedLightsScript, manager: ManagerScript, table: ActorsScript, near: NearBodiesScript, now: float) -> void:
	if parts.is_empty() or light == null or table == null or near == null:
		return
	var delta: float = clampf(now - _last, 0.0, 0.1)
	_last = now
	if not _floor.is_valid():
		_floor = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_floor, get_canvas_item())
		RenderingServer.canvas_item_set_z_index(_floor, RoomBase.FLOOR_Z + 1)
		_glow = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_glow, get_canvas_item())
		RenderingServer.canvas_item_set_z_index(_glow, 16)
		RenderingServer.canvas_item_set_material(_glow, _glow_material.get_rid())
	var view: Rect2 = spectacle.call("view_rect")
	_lamp_count = 0
	var began: int = Time.get_ticks_usec()
	_step_spots(light, view, now)
	for i in carried.count:
		var at: int = i * STRIDE
		var row: PackedFloat32Array = carried.rows
		var middle := Vector2(row[at + 3], row[at + 7])
		_add_lamp(middle, middle + Vector2(row[at + 14], row[at + 15]), row[at] * 1.6, row[at + 11] * 0.55, Color(row[at + 8], row[at + 9], row[at + 10]), carried.owners[i])
	if has(&"spells"):
		_step_shots(light, carried, manager, view, delta)
	_add_cues(light, view)
	began = _took(&"lights", began)
	RenderingServer.canvas_item_clear(_floor)
	shadows_drawn = 0
	if has(&"thrown") or (slow == &"evening" and has(&"slow")):
		_throw(table.view, near, view)
	began = _took(&"thrown", began)
	RenderingServer.canvas_item_clear(_glow)
	_draw_glows(light, view, now)
	began = _took(&"lamps", began)
	if has(&"rim"):
		_step_rims(table.view, near, view)
	began = _took(&"rim", began)
	_step_factor(light, spectacle, now, delta)
	_took(&"factor", began)


func _took(part: StringName, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	step_usec[part] = step_usec.get(part, 0) + now - since
	return now


func _add_lamp(at: Vector2, foot: Vector2, reach: float, strength: float, colour: Color, owner: int = -1) -> void:
	if strength <= 0.02:
		return
	var slot: int = _lamp_count
	if slot >= LIGHTS:
		slot = 0
		for i in LIGHTS:
			if _lamps[i].strength < _lamps[slot].strength:
				slot = i
		if _lamps[slot].strength >= strength:
			return
	else:
		_lamp_count += 1
	var lamp: Lamp = _lamps[slot]
	lamp.at = at
	lamp.foot = foot
	lamp.reach = reach
	lamp.strength = strength
	lamp.colour = colour
	lamp.owner = owner


## The room's own lamps: breathing and swaying with `lamps`, as they were without.
func _step_spots(light: SpellLightScript, view: Rect2, now: float) -> void:
	_moved = light.spot_rows_shown().duplicate()
	var alive: bool = has(&"lamps")
	for i in light.spot_count():
		var at: int = i * STRIDE
		var middle := Vector2(_moved[at + 3], _moved[at + 7])
		var flame: bool = _moved[at + 12] > 0.0
		if alive and flame:
			var seed: float = _moved[at + 13] * TAU
			var breath: float = 0.5 + 0.28 * sin(now * 2.3 + seed) + 0.14 * sin(now * 5.9 + seed * 3.0) + 0.08 * sin(now * 13.0 + seed * 7.0)
			_moved[at + 12] = 0.0
			var swing := Vector2(sin(now * 1.35 + seed) * 5.0, cos(now * 2.7 + seed) * 1.5)
			_moved[at + 3] += swing.x
			_moved[at + 7] += swing.y
			var far: float = _moved[at] * (1.3 + 0.16 * breath) * (1.0 + 0.35 * _mood)
			_moved[at] = far
			_moved[at + 5] = far
			_moved[at + 11] = clampf(_moved[at + 11] * (0.86 + 0.34 * breath) * (1.0 + 0.3 * _mood) * (1.0 - 0.55 * _boss), 0.0, 1.0)
			middle += swing
		if view.grow(_moved[at]).has_point(middle) and flame:
			# Where its flame stands on the floor: a lamp hangs over its foot.
			_add_lamp(middle, middle + Vector2(0.0, _hang_of(middle)), _moved[at], _moved[at + 11], Color(_moved[at + 8], _moved[at + 9], _moved[at + 10]))
	if alive:
		light.show_spots(_moved)


func _hang_of(_at: Vector2) -> float:
	return 14.0


## The SHOTS largest shots near the view, each in the row it began in until it ends, coming in and going out over
## a few frames.
func _step_shots(light: SpellLightScript, carried: CarriedLightsScript, manager: ManagerScript, view: Rect2, delta: float) -> void:
	var shots: Object = manager.shot_view
	var held: Dictionary[int, bool] = {}
	var near: Rect2 = view.grow(60.0)
	for k in SHOTS:
		var slot: int = _shot_slot[k]
		var lives: bool = _shot_seq[k] >= 0 and shots.is_alive(slot) and shots.get_seq_of(slot) == _shot_seq[k]
		if lives:
			_shot_at[k] = shots.get_position_of(slot)
			held[slot] = true
			_shot_strength[k] = move_toward(_shot_strength[k], 0.95, delta * 9.0)
		else:
			_shot_strength[k] = move_toward(_shot_strength[k], 0.0, delta * 6.0)
			if _shot_strength[k] <= 0.0:
				_shot_seq[k] = -1
	for slot in shots.slot_high():
		if not shots.is_alive(slot) or held.has(slot) or not near.has_point(shots.get_position_of(slot)):
			continue
		var free: int = _shot_seq.find(-1)
		if free < 0:
			break
		_shot_seq[free] = shots.get_seq_of(slot)
		_shot_slot[free] = slot
		_shot_at[free] = shots.get_position_of(slot)
		_shot_strength[free] = 0.0
		_shot_reach[free] = SHOT_REACH * clampf(0.7 + shots.get_radius_of(slot) / 14.0, 0.8, 1.6)
		var actor: int = shots.get_actor_of(slot)
		var data: Color = manager.look_color_for(actor, 1, shots.get_look_of(slot))
		var core: Color = shots.get_core_of(slot)
		var row := PackedFloat32Array()
		row.resize(STRIDE)
		row[8] = data.r
		row[9] = data.g
		row[10] = data.b
		row[11] = data.a
		row[12] = core.r
		row[13] = core.g
		row[14] = core.b
		var glow: Vector3 = light.grid.glow_of(row, 0)
		_shot_colour[free] = Color(glow.x, glow.y, glow.z)
	_rows = carried.rows.slice(0, carried.count * STRIDE)
	_rows.resize((carried.count + SHOTS + STRIKES) * STRIDE)
	var count: int = carried.count
	for k in SHOTS:
		if _shot_strength[k] <= 0.0:
			continue
		var foot: Vector2 = _shot_at[k] + Vector2(0.0, 12.0)
		SpellLightScript.write_spot_row(_rows, count, _shot_at[k], _shot_reach[k], _shot_colour[k], _shot_strength[k], 0.0, 0.0, Vector2(0.0, 12.0))
		count += 1
		_add_lamp(_shot_at[k], foot, _shot_reach[k] * 1.25, _shot_strength[k], _shot_colour[k])
	# Lightning from the sky: the whole room's light and shadows for a moment, in over two frames and out slowly, faint
	# and slower with the "Flashes" setting off.
	var struck: int = 0
	for r in (bolts.bolts if bolts != null else 0):
		if struck >= STRIKES or bolts.age[r] >= STRIKE_GOES * 2.0:
			continue
		var goes: float = STRIKE_GOES if flashes else STRIKE_GOES * 2.0
		var out: float = 1.0 - clampf(bolts.age[r] / goes, 0.0, 1.0)
		var strength: float = out * out * (3.0 - 2.0 * out) * smoothstep(0.0, 0.035 if flashes else 0.3, bolts.age[r]) * (1.0 if flashes else 0.35)
		if strength <= 0.0:
			continue
		var foot: Vector2 = bolts.at[r]
		SpellLightScript.write_spot_row(_rows, count, foot, STRIKE_REACH, STRIKE_COLOUR, strength, 0.0, 0.0, Vector2.ZERO)
		count += 1
		struck += 1
		_add_lamp(foot, foot, STRIKE_REACH * 1.3, strength * 1.4, STRIKE_COLOUR)
	light.light_carried(_rows, count)


func _add_cues(light: SpellLightScript, view: Rect2) -> void:
	var rows: PackedFloat32Array = light.cue_rows()
	for i in light.cue_light_count():
		var at: int = i * STRIDE
		var middle := Vector2(rows[at + 3], rows[at + 7])
		if view.grow(rows[at]).has_point(middle):
			var glow: Vector3 = light.grid.glow_of(rows, at)
			_add_lamp(middle, middle, rows[at] * 1.5, rows[at + 15], Color(glow.x, glow.y, glow.z))


## The thrown shadows: for each light and each thing near it a strip from the thing's ground away from the light,
## widening, dark at its foot and gone at its end; all of them one triangle list on the floor.
func _throw(table: ActorsView, near: NearBodiesScript, view: Rect2) -> void:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var cast: int = 0
	for n in near.count:
		var id: int = near.ids[n]
		var body := table.node_of(id) as Actor
		if body == null or not body.is_visible_in_tree() or body.seen.is_falling():
			continue
		var feet: Vector2 = table.place_of(body)
		if not view.grow(90.0).has_point(feet):
			continue
		var half := Vector2(6.0, 3.0)
		var middle: Vector2 = feet
		var tall: float = 26.0
		if body.prop != null:
			var box: Rect2 = body.prop.body_rect()
			if box.size.y < 14.0 or body.prop.id in [&"garden_pond", &"open_grave", &"dug_grave", &"hub_altar", &"rune_circle", &"fire_pit"]:
				continue
			var ground: Rect2 = body.prop.ground_rect()
			if ground.has_area():
				half = ground.size * 0.5
				middle = feet + ground.get_center()
			else:
				half = Vector2(box.size.x * 0.5, 4.0)
			tall = box.size.y
		elif body.seen.fade_shown() < 0.5:
			continue
		else:
			half = Vector2.ONE * maxf(body.seen.foot_radius(), 4.0) * Vector2(1.0, 0.5)
			tall = maxf(26.0, half.x * 3.6)
		cast += 1
		if cast > CASTERS:
			break
		if slow == &"evening" and has(&"slow"):
			# The low sun's: one way for everything.
			_strip(points, colours, indices, middle, SUN, maxf(half.y, 3.0) + half.x * 0.25, minf(tall * 1.5, 110.0), 1.0, 0.4)
		var all: float = 0.0
		for k in (_lamp_count if has(&"thrown") else 0):
			all += _weight(_lamps[k], middle, half, id)
		if all <= 0.02:
			continue
		for k in _lamp_count:
			var lamp: Lamp = _lamps[k]
			var weight: float = _weight(lamp, middle, half, id)
			if weight <= 0.025:
				continue
			var from: Vector2 = lamp.foot
			var way: Vector2 = middle - from
			var far: float = way.length()
			way /= far
			var side := Vector2(-way.y, way.x)
			var wide: float = maxf(absf(side.x) * half.x + absf(side.y) * half.y, 2.5)
			var length: float = clampf(tall * 1.15 * (0.55 + far / 46.0), 18.0, 120.0)
			var spread: float = clampf((far + length) / maxf(far, 14.0), 1.0, 1.75)
			var dark: float = SHADE_MOST * smoothstep(0.0, 0.4, weight) * (sqrt(weight / all) if all > 0.0 else 1.0)
			if body.prop == null:
				dark *= 0.85
			_strip(points, colours, indices, middle, way, wide, length, spread, dark)
			shadows_drawn += 1
	if not points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_floor, indices, points, colours)


func _strip(points: PackedVector2Array, colours: PackedColorArray, indices: PackedInt32Array, middle: Vector2, way: Vector2, wide: float, length: float, spread: float, dark: float) -> void:
	var side := Vector2(-way.y, way.x)
	var first: int = points.size()
	for s in 4:
		var t: float = [0.0, 0.3, 0.68, 1.0][s]
		var at: Vector2 = middle + way * length * t
		var w: float = wide * lerpf(1.0, spread, t)
		points.append(at - side * w)
		points.append(at + side * w)
		var c := Color(SHADE, dark * [1.0, 0.82, 0.36, 0.0][s])
		colours.append(c)
		colours.append(c)
		if s < 3:
			var a: int = first + s * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])


func _weight(lamp: Lamp, at: Vector2, half: Vector2, id: int) -> float:
	if lamp.owner == id:
		return 0.0
	var far: float = lamp.foot.distance_to(at)
	# A lamp throws no shadow of its own post.
	if far < maxf(half.x, 6.0) + 3.0:
		return 0.0
	var fall: float = 1.0 - far / (lamp.reach * THROW_REACH)
	return lamp.strength * fall if fall > 0.0 else 0.0


## A warm soft disc round every flame, over the dark.
func _draw_glows(light: SpellLightScript, view: Rect2, _now: float) -> void:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in (SHOTS if has(&"spells") else 0):
		if _shot_strength[k] > 0.0:
			var tint: Color = _shot_colour[k] * (_shot_strength[k] * 0.3)
			_add_disc(points, colours, uvs, indices, _shot_at[k] + Vector2(0.0, 8.0), _shot_reach[k] * 0.62, tint)
	for i in (light.spot_count() if has(&"lamps") else 0):
		var at: int = i * STRIDE
		if light.spot_rows()[at + 12] <= 0.0:
			continue
		var middle := Vector2(_moved[at + 3], _moved[at + 7])
		var reach: float = _moved[at] * 0.78
		if not view.grow(reach).has_point(middle):
			continue
		var c := Color(_moved[at + 8], _moved[at + 9], _moved[at + 10]) * (_moved[at + 11] * 0.36)
		_add_disc(points, colours, uvs, indices, middle, reach, c)
	if not points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_glow, indices, points, colours, uvs)


static func _add_disc(points: PackedVector2Array, colours: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array, middle: Vector2, reach: float, colour: Color) -> void:
	colour.a = 1.0
	var first: int = points.size()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		points.append(middle + corner * reach)
		uvs.append(corner)
		colours.append(colour)
	indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## A twin of each shown sprite of the bodies in view, drawn just over it: only the pixels at its edge toward
## the light (`light_round_rim.gdshader`). Built for good, this is a few lines in the bodies' own shader.
func _step_rims(table: ActorsView, near: NearBodiesScript, view: Rect2) -> void:
	for key: int in _rims.keys():
		if not is_instance_valid(_rims[key]) or not is_instance_id_valid(key):
			_rims.erase(key)
		else:
			_rims[key].visible = false
	for n in near.count:
		var id: int = near.ids[n]
		var body := table.node_of(id) as Actor
		if body == null or not body.is_visible_in_tree():
			continue
		var feet: Vector2 = table.place_of(body)
		if not view.grow(40.0).has_point(feet):
			continue
		var tall: float = 26.0 if body.prop == null else clampf(body.prop.body_rect().size.y, 8.0, 60.0)
		if body.prop != null and body.prop.body_rect().size.y < 14.0:
			continue
		var chest: Vector2 = feet - Vector2(0.0, tall * 0.4)
		var pull := Vector2.ZERO
		var lit := Color(0, 0, 0)
		for k in _lamp_count:
			var lamp: Lamp = _lamps[k]
			var to: Vector2 = lamp.at - chest
			var far: float = to.length()
			var fall: float = 1.0 - far / (lamp.reach * 1.1)
			if fall <= 0.0 or far < 1.0:
				continue
			# A body's own light is over its head: it rims it faintly from above.
			var weight: float = lamp.strength * fall * (0.35 if lamp.owner == id else 1.0)
			pull += to / far * weight
			lit += lamp.colour * weight
		var strength: float = minf(pull.length(), 1.0)
		var most: float = maxf(lit.r, maxf(lit.g, lit.b))
		var way: Vector2 = pull / maxf(pull.length(), 0.001)
		var colour: Color = lit / maxf(most, 0.001)
		_rim_sprites(body, way, colour, minf(strength * 1.8, 1.5))


func _rim_sprites(node: Node, way: Vector2, colour: Color, strength: float) -> void:
	for child in node.get_children():
		if child.has_meta(&"round_rim") or (child is CanvasItem and not (child as CanvasItem).visible):
			continue
		if child.is_in_group(LightSpot.DRAWN_SHADOW) or child.is_in_group(LightSpot.PAINTED):
			continue
		var frame: Texture2D = null
		var plain := child as Sprite2D
		var moving := child as AnimatedSprite2D
		if plain != null:
			frame = plain.texture
		elif moving != null and moving.sprite_frames != null and moving.sprite_frames.has_animation(moving.animation):
			frame = moving.sprite_frames.get_frame_texture(moving.animation, moving.frame)
		if frame != null and (child as Node2D).z_index >= 0 and frame.get_height() >= 16:
			var key: int = child.get_instance_id()
			var twin: Sprite2D = _rims.get(key)
			if twin == null:
				twin = Sprite2D.new()
				twin.set_meta(&"round_rim", true)
				var material := ShaderMaterial.new()
				material.shader = RIM_SHADER
				twin.material = material
				child.add_child(twin, false, Node.INTERNAL_MODE_BACK)
				_rims[key] = twin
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
			# The light's way in the sprite's own frame, its flips taken out.
			var turned: Vector2 = (child as Node2D).global_transform.affine_inverse().basis_xform(way).normalized()
			var moon: Vector2 = (child as Node2D).global_transform.affine_inverse().basis_xform(MOON_WAY).normalized()
			var flips := Vector2(-1.0 if twin.flip_h else 1.0, -1.0 if twin.flip_v else 1.0)
			var material := twin.material as ShaderMaterial
			material.set_shader_parameter(&"way", turned * flips)
			material.set_shader_parameter(&"moon_way", moon * flips)
			material.set_shader_parameter(&"lit", Vector4(colour.r, colour.g, colour.b, strength))
			material.set_shader_parameter(&"moon", Vector4(moon_tint.r, moon_tint.g, moon_tint.b, moon_strength))
			_rim_sprites(child, way, colour, strength)
		elif child is Node2D:
			_rim_sprites(child, way, colour, strength)


## How strong the moon's rim is here (none by day).
var moon_strength: float = 0.4
var moon_tint: Color = MOON


## The slow light and the room's mood, on the factor's own pass (half the picture's size; no draw of their own).
func _step_factor(light: SpellLightScript, _spectacle: Node, now: float, delta: float) -> void:
	var on: ShaderMaterial = light.targets.material
	if _mood > 0.0:
		_mood = minf(_mood + delta / 1.6, 1.0)
		_mood_radius += delta * 260.0
	_boss = move_toward(_boss, _boss_want, delta / 1.4)
	var kind: int = 0
	if has(&"slow"):
		kind = 1 if slow == &"clouds" else (2 if slow == &"branches" else (3 if slow == &"evening" else 0))
		on.set_shader_parameter(&"round_map", CLOUDS if kind != 2 else BRANCHES)
	on.set_shader_parameter(&"round_kind", kind)
	on.set_shader_parameter(&"round_now", now)
	on.set_shader_parameter(&"round_mood", Vector4(_mood_from.x, _mood_from.y, _mood_radius, _mood) if has(&"mood") else Vector4.ZERO)
	on.set_shader_parameter(&"round_boss", _boss if has(&"mood") else 0.0)
