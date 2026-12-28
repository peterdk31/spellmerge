extends Node2D
## One body drawn as a sheep (`BodyView.sheep_left`; docs/STYLE.md; the art: tools/sheep_art.py): the Loaf, long
## and low, with hooves and a bow in the body's own colour. It is still that body: its tail is the body itself, turned
## back and cut at the rump (`sheep_cut.gdshader`), and its own face (`Face`) sits on the sheep's head. The tail wags,
## and droops while it is afraid; one with a wide head (a fire bowl) sits upright on the rump.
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
const HOOVES: Texture2D = preload("res://art/vfx/sheep/hooves@2x.png")
const BOW: Texture2D = preload("res://art/vfx/sheep/bow@2x.png")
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
## Where its head is, forward and up (px), how much higher the more it faces away, and the bow on it.
const HEAD_AT: Vector2 = Vector2(10.0, 12.5)
const HEAD_UP: float = 4.0
const BOW_AT: Vector2 = Vector2(2.4, -6.3)
## The middle of its wool over its feet: it swells from there.
const MIDDLE: float = 9.0
## Its tail: how much of the top of the body it is (px), at most this share of it, and what of a tall body's more; and
## where its root is on the rump, backward and up.
const TAIL: float = 20.0
const TAIL_SHARE: float = 0.62
const TAIL_MORE: float = 0.35
const TAIL_MOST: float = 12.0
const RUMP: Vector2 = Vector2(9.0, 10.0)
## How far it leans back, seen from the side, from behind and from the front (radians); how it wags, and how much
## farther it hangs while it is afraid.
const LEANS: float = 0.85
const LEANS_BEHIND: float = 0.75
const LEANS_FRONT: float = 0.22
const WAGS: float = 0.13
const WAG_RATE: float = 1.6
const DROOPS: float = 0.75
## A body from LIGHT to HEAVY wide (px) leans less and less, down to this share, and is drawn smaller.
const LIGHT: float = 14.0
const HEAVY: float = 20.0
const HEAVY_LEANS: float = 0.15
const HEAVY_SIZE: float = 0.85
## One wider than this stands out on both sides of the wool, and stays behind it seen from behind (px).
const BROAD: float = 30.0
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
## How it was drawn as it was turned while still drawn as one (turned again just after its end): how far its body was
## its tail, how big its wool was and how clear, which it goes on from (0, 0, 1: from nothing).
var _from := Vector3(0.0, 0.0, 1.0)
## How it is drawn now, the same three, and its body's age as a sheep.
var _now := Vector3(0.0, 0.0, 1.0)
var _age: float = 0.0
## A hurt began a hop in the step just taken.
var startled: bool = false
## The hooves' and the bow's colour.
var colour: Color = Color.WHITE
var _elite: EliteLook = null
var _paint := ShaderMaterial.new()
var _wool := Sprite2D.new()
var _hooves := Sprite2D.new()
var _bow := Sprite2D.new()
var _head := Sprite2D.new()
## Eyes for a body with no face of its own (null: it has one).
var _eyes: Sprite2D = null
## The body's parts, drawn through `_paint`; those with a paint of their own are not drawn at all.
var _parts: Array[CanvasItem] = []
var _own: Array[CanvasItem] = []
var _tall: float = 0.0
## How heavy its tail is, 0 to 1, by how wide the body is; and how far it hangs, 0 to 1.
var _heavy: float = 0.0
## The body's main sprite (null: it has none, or is a staff), and the box all its sprites are drawn in, in that sprite's own frame.
var _sprite: Sprite2D = null
var _box := Rect2()
var _droop: float = 0.0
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
	for sheet: Array in [[_hooves, HOOVES], [_wool, BODY]]:
		_sheet(sheet[0], sheet[1], WALK + 2, DIRECTIONS)
		(sheet[0] as Sprite2D).offset = (Vector2.ONE * BODY_FRAME * 0.5 - BODY_FEET) * float(ArtDetail.of(BODY))
	_sheet(_head, HEAD, 5, 4)
	_sheet(_bow, BOW, 3, 1)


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
	_hooves.modulate = colour
	_bow.modulate = colour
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
	if body.data != null:
		# (A wizard's staff is slender, and stands itself up: `StaffLook`.)
		_sprite = body.get_node_or_null(^"Sprite") as Sprite2D
		_measure()
	_heavy = smoothstep(LIGHT, HEAVY, _box.size.x)
	if _elite != null:
		_elite.ring_over(ringed())


## The sprites it is made of.
func ringed() -> Array[Sprite2D]:
	return [_hooves, _wool, _head, _bow]


## The box the body's own sprites are drawn in together, as they stand upright (px, at its size).
func _measure() -> void:
	var upright: Transform2D = (_sprite if _sprite != null else body).global_transform.affine_inverse()
	_box = Rect2()
	for item in _parts:
		var sprite := item as Sprite2D
		if sprite != null and sprite.texture != null and sprite.is_visible_in_tree():
			var box: Rect2 = (upright * sprite.global_transform) * BodyPart.opaque_rect(sprite)
			_box = box if not _box.has_area() else _box.merge(box)


## A body that lies on its side (one that flies) is stood up before it is cut: how far it is turned (radians), and
## where the middle of its main sprite is, from its feet, and comes to stand.
func _stand_up(share: float, lift: float) -> void:
	var tilt: float = 0.0
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	if _sprite != null:
		var place: Transform2D = body.global_transform.affine_inverse() * _sprite.global_transform
		tilt = Vector2.UP.angle_to(place.basis_xform(Vector2.UP))
		from = place.origin
		to = from.lerp(Vector2(0.0, -_tall - _box.position.y), smoothstep(0.3, 1.0, absf(tilt)))
	var size: float = maxf(absf(body.seen.size), 0.01)
	_paint.set_shader_parameter(&"tilt", Vector2(sin(-tilt * share), cos(tilt * share)))
	_paint.set_shader_parameter(&"middle", from * size)
	_paint.set_shader_parameter(&"stood", from.lerp(to, share) * size)
	_paint.set_shader_parameter(&"feet", body.seen.place_seen() + Vector2(0.0, -lift))


## What of the body is its tail: its sprites and what hangs from them. Not what its looks draw round it (bars, a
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
		if back_for >= 0.0 or seen.sheep_age() < _age:
			_from = _now
		back_for = -1.0
		_age = seen.sheep_age()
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
	_now = Vector3(_sunk(), _swelling(), modulate.a)
	if _elite != null:
		# (Its rings went round the sprites as they stood before this frame.)
		_elite.follow()


## How far its body is in the wool: 0 as it was, 1 all of it.
func _sunk() -> float:
	if back_for >= 0.0:
		var out: float = clampf(back_for / BACK, 0.0, 1.0)
		return 1.0 - (1.0 - pow(1.0 - out, 3.0))
	return lerpf(_from.x, 1.0, smoothstep(0.0, 1.0, body.seen.sheep_age() / TURNS))


## How big its wool is: it swells past its size and settles.
func _swelling() -> float:
	if back_for >= 0.0:
		return 1.0 + 0.25 * smoothstep(0.0, 0.7, back_for / BACK)
	var way: float = clampf(body.seen.sheep_age() / TURNS, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * way * way * way + (1.2 + _from.y) * way * way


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
	_droop = move_toward(_droop, 1.0 if _afraid > 0.0 else 0.0, delta * 5.0)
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
	var clear: float = 1.0 - smoothstep(0.35, 1.0, back_for / BACK) if back_for >= 0.0 else lerpf(_from.z, 1.0, clampf(body.seen.sheep_age() / TURNS, 0.0, 1.0))
	modulate.a = clear
	# Standing, it breathes.
	var breath: float = 0.02 * sin(_clock * TAU * 0.7) if _speed < 6.0 else 0.0
	var size := Vector2(swells * (1.0 - breath), swells * (1.0 + breath))
	var middle := Vector2(0.0, -MIDDLE)
	_wool.frame_coords = Vector2i(HOPS if _hop_left > 0.0 else (int(_phase * WALK) if _speed > 6.0 else STANDS), _way)
	ArtDetail.fit(_wool, size)
	_wool.position = middle + (Vector2.ZERO - middle) * size + by
	_hooves.frame_coords = _wool.frame_coords
	_hooves.scale = _wool.scale
	_hooves.position = _wool.position
	# Seen from behind, its tail is before the wool.
	show_behind_parent = away > 0.3 and _box.size.x < BROAD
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
	_bow.frame = clampi(roundi(_swing) + 1, 0, 2)
	_place(_bow, head_at + BOW_AT - Vector2(look * 0.8, 0.0), size, by)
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


## The body `share` of the way to being the sheep's tail.
func _sink(share: float, by: Vector2, lift: float) -> void:
	var size: float = maxf(absf(body.seen.size), 0.01)
	var yaw: float = float(_way) * TAU / DIRECTIONS
	var side: float = cos(yaw)
	var near: float = sin(yaw)
	var long: float = minf(TAIL + clampf((_tall - STAFF_TALL) * TAIL_MORE, 0.0, TAIL_MOST), _tall * TAIL_SHARE)
	var pivot: float = _tall - long
	var leans: float = -side * LEANS + (maxf(-near, 0.0) * LEANS_BEHIND + maxf(near, 0.0) * LEANS_FRONT) * (1.0 - absf(side))
	leans += signf(leans) * _droop * DROOPS
	# (Seen from behind every tail hangs to the side, clear of the face.)
	leans *= lerpf(1.0, HEAVY_LEANS, _heavy * (1.0 - (maxf(-near, 0.0) if _box.size.x < BROAD else 0.0)))
	leans += WAGS * lerpf(1.0, 0.4, _heavy) * (1.0 - _droop) * sin(_clock * TAU * WAG_RATE)
	leans *= share
	var rump := Vector2(-side * RUMP.x, -near * RUMP.x * 0.5 - RUMP.y) + by
	_stand_up(share, lift)
	_paint.set_shader_parameter(&"pivot", pivot * size)
	_paint.set_shader_parameter(&"turned", Vector2(sin(leans), cos(leans)))
	_paint.set_shader_parameter(&"size", lerpf(1.0, lerpf(1.0, HEAVY_SIZE, _heavy), share))
	_paint.set_shader_parameter(&"root", Vector2(0.0, -pivot).lerp(rump, share) * size)
	_paint.set_shader_parameter(&"cut", lerpf(-24.0, pivot, share) * size)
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
