extends Node2D
## One body drawn as a sheep (`BodyView.sheep_left`; docs/STYLE.md; the art: tools/sheep_art.py): a cloud of wool on
## four legs, a head and a scarf in the body's own colour. It is still that body: what stands out of the wool on its
## back is the body itself, sunk into it and cut at the wool (`sheep_cut.gdshader`), and its own face (`Face`) sits on
## the sheep's head.
##
## Drawn from the body's state, so one first seen half way through is drawn as it stands. It turns in by TURNS seconds
## of its age (the wool swells round the body as the body sinks into it) and back in BACK seconds after its time
## is up (the wool swells once more and comes apart as the body rises), and trembles before that.
##
## A child of the body among its parts, under its face, so whatever draws a body lifted, shaded or lit draws this too.
## `sheep_looks.gd` makes, steps and frees it. It writes the face's node place, and the body's parts' materials on the
## rendering server only, both given back at the end (`let_go`). View only.

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const CUT: Shader = preload("res://gameplay/feel/sheep_cut.gdshader")
const BODY: Texture2D = preload("res://art/vfx/sheep/body@2x.png")
const HEAD: Texture2D = preload("res://art/vfx/sheep/head@2x.png")
const SCARF: Texture2D = preload("res://art/vfx/sheep/scarf@2x.png")
const EYES: Texture2D = preload("res://art/faces/eyes@2x.svg")

const VIEW_ONLY: bool = true

const TURNS: float = 0.3
const BACK: float = 0.32
## The sheets (tools/sheep_art.py): directions clockwise from facing right, a step's frames, then standing and a hop.
const DIRECTIONS: int = 8
const WALK: int = 8
const STANDS: int = 8
const HOPS: int = 9
const BODY_FEET: Vector2 = Vector2(22.0, 38.0)
const BODY_FRAME: float = 44.0
## The head's states: still, chewing to either side, its ears back.
const STILL: int = 0
const CHEWS: int = 1
const EARS_BACK: int = 3
## Where its head and its scarf are, forward and up (px), and how much higher the head is the more it faces away.
const HEAD_AT: Vector2 = Vector2(9.0, 14.5)
const HEAD_UP: float = 3.0
const SCARF_AT: Vector2 = Vector2(7.0, 14.0)
## The middle of its wool over its feet: it swells from there.
const MIDDLE: float = 13.0
## How high the body reaches out of it, and what of a tall body's more; how far back on it the body stands; and where the
## wool cuts it.
const OUT: float = 35.0
const OUT_MORE: float = 0.35
const OUT_MOST: float = 16.0
const BACKWARD: float = 3.0
const CUT_AT: float = 15.0
## How tall a player's staff stands: none told it (`BodyView.drawn_tall`).
const STAFF_TALL: float = 36.0
## The widest eyes its head has room for (px).
const FACE_WIDE: float = 11.0
## A step's length (px): faster, its legs go faster.
const STRIDE: float = 13.0
## A hop: how high (px), how long, and how long its ears stay back; running, it bounds.
const HOP: float = 7.0
const HOP_TIME: float = 0.34
const AFRAID: float = 0.9
const RUNS_FROM: float = 42.0
const BOUND: float = 3.0
## Standing, it lowers its head to the grass every so often, and chews.
const GRAZE_EVERY: float = 3.6
const GRAZES: float = 1.7
const GRAZE_DOWN: float = 6.0
const CHEW_RATE: float = 3.5
## It trembles so far (px) and so fast as it is about to be itself, more and more.
const TREMBLE: float = 1.0
const TREMBLE_RATE: float = 17.0

var body: Actor = null
var face: Face = null
## Seconds since its time was up (below 0: it is not).
var back_for: float = -1.0
## A hurt began a hop in the step just taken.
var startled: bool = false
## The scarf's colour.
var colour: Color = Color.WHITE
var _elite: EliteLook = null
var _paint := ShaderMaterial.new()
var _wool := Sprite2D.new()
var _scarf := Sprite2D.new()
var _head := Sprite2D.new()
## Eyes for a body with no face of its own (null: it has one).
var _eyes: Sprite2D = null
## The body's parts, drawn through `_paint`; those with a paint of their own are not drawn at all.
var _parts: Array[CanvasItem] = []
var _own: Array[CanvasItem] = []
var _tall: float = 0.0
var _way: int = 2
var _at: Vector2 = Vector2.ZERO
var _phase: float = 0.0
var _speed: float = 0.0
var _clock: float = 0.0
var _hop_left: float = 0.0
var _afraid: float = 0.0
var _health: float = 0.0
var _still_for: float = 0.0
var _down: float = 0.0
var _swing: float = 0.0


static func warm() -> void:
	ShaderWarmupScript.want(CUT, ShaderWarmupScript.RECT)


func _init() -> void:
	name = &"SheepLook"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paint.shader = CUT
	_sheet(_wool, BODY, WALK + 2, DIRECTIONS)
	_wool.offset = (Vector2.ONE * BODY_FRAME * 0.5 - BODY_FEET) * float(ArtDetail.of(BODY))
	_sheet(_scarf, SCARF, 3, 1)
	_sheet(_head, HEAD, 5, 4)


func _sheet(sprite: Sprite2D, texture: Texture2D, columns: int, rows: int) -> void:
	sprite.texture = texture
	sprite.hframes = columns
	sprite.vframes = rows
	ArtDetail.fit(sprite)
	add_child(sprite)


## Drawn on `of` from now on: added to it among its parts, under its face.
func wear(of: Actor) -> void:
	body = of
	_at = body.seen.place_seen()
	_health = body.seen.health
	_clock = float(body.id) * 0.61
	_tall = body.seen.drawn_tall if body.seen.drawn_tall > 0.0 else STAFF_TALL
	colour = ProjectileManagerScript.ramp_light(body.ramp)
	if body.data != null:
		colour = body.data.hit_color.lerp(Color.WHITE, 0.15)
	_scarf.modulate = colour
	_way = _way_of(body.seen.aim if body.seen.aim != Vector2.ZERO else Vector2.DOWN)
	body.add_child(self)
	for child in body.get_children():
		if child is Face:
			face = child as Face
		elif child is EliteLook:
			_elite = child as EliteLook
	if face != null:
		body.move_child(self, face.get_index())
	else:
		_eyes = Sprite2D.new()
		_sheet(_eyes, EYES, Face.BLINK_COLUMN + 1, Face.Style.size())
	_gather(body)
	if _elite != null:
		_elite.ring_over(ringed())


## The sprites it is made of.
func ringed() -> Array[Sprite2D]:
	return [_wool, _head, _scarf]


## What of the body stands in the wool: its sprites and what hangs from them. Not what its looks draw round it (bars, a
## timer, numbers, marks), nor the shadow it draws on the floor.
func _gather(node: Node) -> void:
	for child in node.get_children():
		var item := child as CanvasItem
		if child == self or item == null or child is StaffMarks or child.is_in_group(LightSpot.DRAWN_SHADOW):
			continue
		if node == body and child is ActorLook and child != _elite:
			continue
		if item.material == null or item.material.has_meta(StaffForms.HIT_FLASH) or item.material.has_meta(ActorLook.PASSING):
			_parts.append(item)
		else:
			_own.append(item)
		_gather(child)


## Its body's time as a sheep goes on, or (`back_for`) it is over: one frame of `delta` seconds, `lift` px over the floor.
func step(delta: float, lift: float) -> void:
	_clock += delta
	var seen: BodyView = body.seen
	if seen.sheep_left() > 0.0:
		back_for = -1.0
	else:
		back_for = maxf(back_for, 0.0) + delta
	_walk(delta)
	_feel(delta)
	var swells: float = _swelling()
	var hop: float = _hop()
	var shakes := Vector2.ZERO
	if seen.sheep_warns():
		var near: float = 1.0 - clampf(seen.sheep_left() / 0.8, 0.0, 1.0)
		shakes.x = sin(_clock * TAU * TREMBLE_RATE) * TREMBLE * (0.4 + 0.6 * near)
		swells *= 1.0 + 0.05 * near * sin(_clock * TAU * 6.0)
	_pose(Vector2(shakes.x, -hop), swells)
	_sink(_sunk(), Vector2(shakes.x, -hop), lift)


## How far its body is in the wool: 0 as it was, 1 all of it.
func _sunk() -> float:
	if back_for >= 0.0:
		var out: float = clampf(back_for / BACK, 0.0, 1.0)
		return 1.0 - (1.0 - pow(1.0 - out, 3.0))
	return smoothstep(0.0, 1.0, body.seen.sheep_age() / TURNS)


## How big its wool is: it swells past its size and settles.
func _swelling() -> float:
	if back_for >= 0.0:
		return 1.0 + 0.25 * smoothstep(0.0, 0.7, back_for / BACK)
	var way: float = clampf(body.seen.sheep_age() / TURNS, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * way * way * way + 1.2 * way * way


func _walk(delta: float) -> void:
	var at: Vector2 = body.seen.place_seen()
	var went: Vector2 = at - _at
	_at = at
	var pace: float = went.length() / delta if delta > 0.0 else 0.0
	# A jump of its place is no step.
	if pace > 400.0:
		pace = 0.0
	_speed = lerpf(_speed, pace, 1.0 - exp(-delta * 14.0))
	var wants: Vector2 = body.seen.intent_move
	if wants.length_squared() > 0.01:
		_way = _way_of(wants, _way)
		_still_for = 0.0
	else:
		_still_for += delta
	_phase = fposmod(_phase + pace * delta / STRIDE, 1.0)


## What a hurt does to it, and what it does with its time.
func _feel(delta: float) -> void:
	startled = false
	var health: float = body.seen.health
	_hop_left = maxf(_hop_left - delta, 0.0)
	_afraid = maxf(_afraid - delta, 0.0)
	if health < _health:
		_afraid = AFRAID
		if _hop_left <= 0.0:
			_hop_left = HOP_TIME
			startled = true
	_health = health
	var grazes: bool = _still_for > 0.6 and _afraid <= 0.0 and fposmod(_clock, GRAZE_EVERY) < GRAZES and back_for < 0.0
	_down = move_toward(_down, 1.0 if grazes else 0.0, delta * 4.0)
	_swing = sin(_clock * TAU * 0.9) if _speed < 6.0 else sin(_phase * TAU) * 1.6


func _hop() -> float:
	var high: float = HOP * sin(PI * (1.0 - _hop_left / HOP_TIME)) if _hop_left > 0.0 else 0.0
	if _speed > RUNS_FROM:
		high = maxf(high, BOUND * absf(sin(_phase * TAU)))
	return high


func _pose(by: Vector2, swells: float) -> void:
	var yaw: float = float(_way) * TAU / DIRECTIONS
	var look: float = cos(yaw)
	var away: float = maxf(0.0, -sin(yaw))
	var clear: float = 1.0 - smoothstep(0.35, 1.0, back_for / BACK) if back_for >= 0.0 else 1.0
	modulate.a = clear
	# Standing, it breathes.
	var breath: float = 0.02 * sin(_clock * TAU * 0.7) if _speed < 6.0 else 0.0
	var size := Vector2(swells * (1.0 - breath), swells * (1.0 + breath))
	var middle := Vector2(0.0, -MIDDLE)
	_wool.frame_coords = Vector2i(HOPS if _hop_left > 0.0 else (int(_phase * WALK) if _speed > 6.0 else STANDS), _way)
	ArtDetail.fit(_wool, size)
	_wool.position = middle + (Vector2.ZERO - middle) * size + by
	var nods: float = 0.6 * sin(_phase * TAU * 2.0) if _speed > 6.0 else 0.0
	var head_at := Vector2(look * HEAD_AT.x, sin(yaw) * HEAD_AT.x * 0.5 - HEAD_AT.y - away * HEAD_UP + _down * GRAZE_DOWN + nods)
	_place(_head, head_at, size, by)
	var column: int = roundi(look * 2.0) + 2
	var state: int = STILL
	if _afraid > 0.0:
		state = EARS_BACK
	elif _still_for > 0.6 and fposmod(_clock, GRAZE_EVERY) > 0.5 and fposmod(_clock, GRAZE_EVERY) < 3.0:
		state = CHEWS + int(_clock * CHEW_RATE) % 2
	_head.frame_coords = Vector2i(column, state)
	_scarf.visible = away < 0.3
	_scarf.frame = clampi(roundi(_swing) + 1, 0, 2)
	_place(_scarf, Vector2(look * SCARF_AT.x, sin(yaw) * SCARF_AT.x * 0.5 - SCARF_AT.y + 5.8), size, by)
	_put_eyes(_head.position, size.x)


func _place(sprite: Sprite2D, at: Vector2, size: Vector2, by: Vector2) -> void:
	var middle := Vector2(0.0, -MIDDLE)
	ArtDetail.fit(sprite, size)
	sprite.position = middle + (at - middle) * size + by


## The body's own face, on the way from where it was to the middle of the head `at`.
func _put_eyes(at: Vector2, size: float) -> void:
	if face == null:
		_eyes.frame_coords = Vector2i(Face.BLINK_COLUMN if fposmod(_clock, 3.1) < 0.1 else 4, Face.Style.STRAY)
		_eyes.position = at + Vector2(3.0, 1.0) * size
		ArtDetail.fit(_eyes, Vector2.ONE * size)
		return
	var there: float = _sunk()
	var middle: Vector2 = face.anchor + face.body_offset + face.middle_drawn()
	var small: float = 1.0
	if face.art != null:
		var eyes: Rect2 = face.eyes_box()
		if eyes.has_area():
			middle = eyes.get_center()
			small = minf(1.0, FACE_WIDE / eyes.size.x)
	small = lerpf(1.0, small, there)
	face.scale = Vector2.ONE * small
	face.position = (at - middle * small) * there


## The body `share` of the way into the wool.
func _sink(share: float, by: Vector2, lift: float) -> void:
	var size: float = maxf(absf(body.seen.size), 0.01)
	var yaw: float = float(_way) * TAU / DIRECTIONS
	var out: float = OUT + minf(maxf(_tall - STAFF_TALL, 0.0) * OUT_MORE, OUT_MOST)
	var to := Vector2(cos(yaw), sin(yaw) * 0.5) * -BACKWARD + Vector2(0.0, maxf(_tall - out, 0.0)) + by
	_paint.set_shader_parameter(&"feet", body.seen.place_seen() + Vector2(0.0, (by.y * size - lift)))
	_paint.set_shader_parameter(&"moved", to * share * size)
	_paint.set_shader_parameter(&"cut", lerpf(-24.0, CUT_AT, share) * size)
	_paint.set_shader_parameter(&"wide", 9.0 * size)
	var paint: RID = _paint.get_rid()
	# Each frame: a hit's flash that ends puts the sprite's own material back.
	for item in _parts:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), paint)
	for item in _own:
		if is_instance_valid(item):
			var tint: Color = item.self_modulate
			tint.a *= 1.0 - share
			RenderingServer.canvas_item_set_self_modulate(item.get_canvas_item(), tint)


## Whether it is itself again and nothing of this is left to draw.
func is_over() -> bool:
	return back_for >= BACK


## The middle of its wool, in the world.
func wool_at() -> Vector2:
	return body.seen.place_seen() + (_wool.position + Vector2(0.0, -MIDDLE)) * body.seen.size


## The body is drawn by its own looks again.
func let_go() -> void:
	for item in _parts:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_material(item.get_canvas_item(), item.material.get_rid() if item.material != null else RID())
			LitArt.again(item)
	for item in _own:
		if is_instance_valid(item):
			RenderingServer.canvas_item_set_self_modulate(item.get_canvas_item(), item.self_modulate)
	_parts.clear()
	_own.clear()
	if is_instance_valid(face):
		face.position = Vector2.ZERO
		face.scale = Vector2.ONE
	if is_instance_valid(_elite):
		_elite.ring_off(ringed())
	queue_free()


## The direction nearest `way`; one that is nearly as near keeps `before`, so it never flickers between two.
static func _way_of(way: Vector2, before: int = -1) -> int:
	var turns: float = way.angle() / TAU * DIRECTIONS
	if before >= 0 and absf(wrapf(turns - before, -DIRECTIONS * 0.5, DIRECTIONS * 0.5)) < 0.62:
		return before
	return posmod(roundi(turns), DIRECTIONS)


## What it shows now (tests): the way it faces, its frame, how high it hops and how far its body is in the wool.
func way() -> int:
	return _way


func hop() -> float:
	return _hop()


func sunk() -> float:
	return _sunk()
