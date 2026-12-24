class_name FloatingOff
extends PartLeaving
## How a body with a canopy goes when it dies (`CanopyBody.floats_off`): a last swell comes up under it, it
## tips right over, and it floats off out of the picture upside down in its own parasol, its foot for a mast,
## what sat on its top gone up there to look out, wearing its last face.
##
## It holds copies of its body's parts (`BodyPart.goes_along`) as they were drawn. Drawn only; it allocates
## nothing once made.

## Seconds it stands taken by surprise, until it is right over, and until it is gone; and its last ones, over
## which it fades wherever it is.
const STANDS: float = 0.35
const OVER: float = 1.5
const SECONDS: float = 8.0
const FADES: float = 0.7
## How high it is thrown as it tips, how far its top sinks under the swell, and how fast it sails at last
## (px a second) and comes to that (a second).
const THROWN: float = 34.0
const DRAWS: float = 4.0
const SAILS: float = 125.0
const COMES_TO: float = 55.0
## How it rides the swell: how far up and down, how far over (radians), how often (a second).
const RIDES: float = 2.5
const ROCKS: float = 0.09
const RIDE_RATE: float = 0.55
## Its canopy, a boat's hull.
const HULL: Vector2 = Vector2(1.5, 0.25)
## How much of the way it is seen from above is left then: low on the water, its hull is what is seen.
const LOW: float = 0.35
## Half how wide and how high the swell under it is (px), its hull's shade on it, how far ahead its bow is, and
## how far its wake is drawn out; how many rings of foam run out from it, and their flecks and the wake's.
const SWELL: Vector2 = Vector2(66.0, 15.0)
const HULL_SHADE: Vector2 = Vector2(46.0, 6.0)
const BOW: float = 48.0
const WAKE: float = 190.0
const RINGS: int = 3
const RING_FLECKS: int = 26
const WAKE_FLECKS: int = 132
const ROW: float = 1.0

var _age: float = 0.0
var _side: float = 1.0
var _start: Vector2 = Vector2.ZERO
var _feet: float = 0.0
var _long: float = 0.0
var _sailed: float = 0.0
var _speed: float = 0.0
var _boat: Node2D = null
var _foam: Node2D = null
var _shade: ShaderMaterial = null
var _shape: Vector4 = Vector4.ZERO
var _sway: Vector4 = Vector4.ZERO
var _tilt: float = 0.0
var _canopy: Sprite2D = null
var _lookouts: Array[Sprite2D] = []
var _lookout_rests: PackedVector2Array = PackedVector2Array()
var _lookout_turns: PackedFloat32Array = PackedFloat32Array()
## Its pole, cut at the floor as it was till it is out of it (null: it was whole).
var _cut: Sprite2D = null
## What hangs from its pole: it hangs on, whichever way up that is.
var _hangers: Array[Sprite2D] = []
var _hanger_turns: PackedFloat32Array = PackedFloat32Array()
var _face: Node2D = null
var _face_at: Vector2 = Vector2.ZERO
var _water: PackedColorArray = PackedColorArray()


## The leaving of the whole body `canopy` is a part of.
static func of(canopy: CanopyBody) -> FloatingOff:
	var going := FloatingOff.new()
	going._water = Palette.shades_of(&"water")
	going._water.append(Palette.WHITE_HOT)
	going._boat = Node2D.new()
	going.add_child(going._boat)
	var pole := canopy.get_parent() as Sprite2D
	var top: Transform2D = Transform2D(pole.global_rotation, canopy.global_position)
	going._tilt = pole.global_rotation
	if pole.texture != null:
		going._long = (pole.texture.get_height() * 0.5 + pole.offset.y - canopy.position.y) / float(ArtDetail.of(pole.texture))
	var after: bool = false
	for part: BodyPart in _along(canopy):
		var copy: Sprite2D = _copy_of(part)
		copy.transform = top.affine_inverse() * part.global_transform
		if part == canopy:
			going._canopy = copy
			after = true
		elif after:
			# What sat on it: it comes upright, so it hangs from no turned boat.
			copy.transform = Transform2D(part.global_rotation, part.global_transform.get_scale(), 0.0, part.global_position - canopy.global_position)
			going._lookouts.append(copy)
			going._lookout_rests.append(copy.position)
			going._lookout_turns.append(part.global_rotation)
			going.add_child(copy)
			continue
		elif part != pole:
			going._hangers.append(copy)
			going._hanger_turns.append(part.global_rotation)
		elif part.ground_cut() != null:
			copy.material = part.ground_cut()
			going._cut = copy
		going._boat.add_child(copy)
	going._shade = going._canopy.material as ShaderMaterial
	if going._shade != null:
		# None yet for a body gone before its first frame was drawn: the shader's own.
		var shape: Variant = going._shade.get_shader_parameter(&"shape")
		var sway: Variant = going._shade.get_shader_parameter(&"sway")
		going._shape = shape if shape is Vector4 else Vector4(1.5, 0.55, 0.42, 0.0)
		going._sway = sway if sway is Vector4 else Vector4.ZERO
		going._shade.set_shader_parameter(&"state", Vector4.ZERO)
		going._shade.set_shader_parameter(&"dents", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
	going._put_face_on(canopy)
	going._foam = Node2D.new()
	going._foam.draw.connect(going._draw_foam)
	going.add_child(going._foam)
	return going


## The parts that go along with `canopy`, itself among them, in the order they are drawn.
static func _along(canopy: CanopyBody) -> Array[BodyPart]:
	var root: Node = canopy
	while root.get_parent() is BodyPart:
		root = root.get_parent()
	var all: Array[BodyPart] = []
	BodyPart.parts_of(root.get_parent() if root.get_parent() != null else root, all)
	return all.filter(func(part: BodyPart) -> bool: return part.texture != null and (part == canopy or part.goes_along))


static func _copy_of(part: BodyPart) -> Sprite2D:
	var copy := Sprite2D.new()
	copy.texture = part.texture
	copy.hframes = part.hframes
	copy.vframes = part.vframes
	copy.frame = part.last_frame if part.last_frame >= 0 else part.frame
	copy.offset = part.offset
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if part is CanopyBody and part.material != null:
		copy.material = part.material.duplicate()
	return copy


func _put_face_on(canopy: CanopyBody) -> void:
	_face_at = canopy.face_at
	if canopy.last_face == null:
		return
	_face = Node2D.new()
	add_child(_face)
	var art: FaceArt = canopy.last_face
	for sheet: Texture2D in [art.eyes, art.brows]:
		var layer := Sprite2D.new()
		layer.centered = false
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		Face._draw_sheet(layer, sheet, art.eyes_origin if sheet == art.eyes else art.brows_origin, art.frame)
		layer.frame_coords = Vector2i(4 if sheet == art.eyes else Face.Mood.RAISED, mini(canopy.last_row, layer.vframes - 1))
		layer.position = -Vector2(art.frame) * 0.5 / float(ArtDetail.of(sheet))
		_face.add_child(layer)


func step(delta: float) -> bool:
	if _age == 0.0:
		_start = global_position
		_feet = feet if feet < INF else _start.y + _long * cos(_tilt)
		_side = -1.0 if _tilt < 0.0 else 1.0
		global_rotation = 0.0
		global_scale = Vector2.ONE
	_age += delta
	if _age >= SECONDS:
		return false
	var over: float = smoothstep(STANDS, OVER, _age)
	over = over * over * (3.0 - 2.0 * over)
	if _age > OVER:
		_speed = move_toward(_speed, SAILS, COMES_TO * delta)
		_sailed += _speed * delta
	var ride: float = sin(_age * RIDE_RATE * TAU)
	var rides: float = smoothstep(OVER - 0.3, OVER + 0.6, _age)
	var turn: float = lerpf(_tilt, PI * _side, over) + ROCKS * rides * sin(_age * RIDE_RATE * TAU + 1.1)
	var down: float = _feet + DRAWS + RIDES * rides * ride
	global_position = Vector2(_start.x + _side * _sailed, lerpf(_start.y, down, over) - THROWN * sin(over * PI))
	_boat.rotation = turn
	for n in _hangers.size():
		_hangers[n].rotation = lerp_angle(_hanger_turns[n], 0.0, over) - turn
	if _cut != null and over > 0.5:
		_cut.material = null
		_cut = null
	if _shade != null:
		var ribs: Vector2 = Vector2(_shape.x, _shape.y).lerp(HULL, over)
		_shade.set_shader_parameter(&"shape", Vector4(ribs.x, ribs.y, lerpf(_shape.z, -CanopyBody.HIGH * LOW, over), _shape.w * (1.0 - over)))
		_shade.set_shader_parameter(&"sway", Vector4(-_side * 0.1 * _speed, 0.0, _sway.z, lerpf(_sway.w, 0.0, over)))
		_shade.set_shader_parameter(&"floor_y", _waterline() if over > 0.6 else CanopyBody.NO_FLOOR)
	_canopy.rotation = lerpf(_sway.w, 0.0, over)
	# Up the pole as it goes over: from its top, over its side, to its foot, which is its top now.
	var climbs: float = smoothstep(0.2, 0.95, over)
	for n in _lookouts.size():
		var foot: Vector2 = Vector2(0.0, _long).rotated(turn)
		_lookouts[n].rotation = lerp_angle(_lookout_turns[n], 0.0, over)
		_lookouts[n].position = _lookout_rests[n].lerp(foot, climbs) - Vector2(-_side * 26.0, 14.0) * sin(climbs * PI)
	if _face != null:
		_face.position = _face_at.rotated(turn).round()
	modulate.a = 1.0 - smoothstep(SECONDS - FADES, SECONDS, _age)
	queue_redraw()
	_foam.queue_redraw()
	return true


## Where the swell meets its hull (the world's y).
func _waterline() -> float:
	return _feet + SWELL.y * 0.35


## How far the swell is up (0 to 1).
func _swell() -> float:
	return smoothstep(0.1, OVER * 0.75, _age)


## The swell that lifts it, in the sea's own colour (so on the sea only its foam is seen, and on sand it
## brings its water), its hull's shade on it, rings running out while it floats, and its wake as it sails.
func _draw() -> void:
	var up: float = _swell()
	if up <= 0.0:
		return
	var middle: Vector2 = Vector2(0.0, _feet - global_position.y)
	_oval(middle, SWELL * up + Vector2(7.0, 3.0), Color(_water[1], 0.35))
	_oval(middle, SWELL * up, Color(_water[1], 0.8))
	_oval(middle + Vector2(0.0, 2.0), HULL_SHADE * up, Color(_water[0], 0.45))
	var sails: float = clampf(_speed / SAILS, 0.0, 1.0)
	_draw_rings(middle, up * (1.0 - sails))
	if sails > 0.0:
		_draw_wake(middle, sails)


func _oval(middle: Vector2, half: Vector2, colour: Color) -> void:
	var y: float = -half.y
	while y <= half.y:
		var wide: float = half.x * sqrt(maxf(1.0 - (y * y) / (half.y * half.y), 0.0)) + sin(y * 1.7 + _age * 5.0)
		if wide > 0.5:
			draw_rect(Rect2(Vector2(middle.x - wide, middle.y + y).snappedf(0.5), Vector2(wide * 2.0, ROW)), colour)
		y += ROW


## Broken rings of foam that run out from it and thin.
func _draw_rings(middle: Vector2, shown: float) -> void:
	for ring in RINGS:
		var out: float = fposmod(_age * 0.5 + float(ring) / float(RINGS), 1.0)
		var half: Vector2 = SWELL * (0.62 + 0.62 * out)
		var seen: float = smoothstep(0.0, 0.15, out) * (1.0 - out) * shown
		for n in RING_FLECKS:
			var on: float = (float(n) + _noise(n, ring)) / float(RING_FLECKS) * TAU
			var flat: float = 1.0 + 4.0 * absf(sin(on)) * _noise(n, ring + 5)
			draw_rect(Rect2((middle + Vector2(cos(on), sin(on)) * half).snappedf(0.5), Vector2(flat, 1.0)), Color(_water[3], seen * 0.8))


## The bow wave, two arms of foam off its bow that spread and thin behind it, and the water churned between.
func _draw_wake(middle: Vector2, sails: float) -> void:
	var bow: float = middle.x + _side * BOW
	for n in WAKE_FLECKS:
		var gone: float = fposmod(_age * 0.75 + _noise(n, 1), 1.0)
		var arm: float = float(n % 3) - 1.0
		var strays: float = _noise(n, 2) - 0.5
		var at := Vector2(bow - _side * WAKE * gone, middle.y + 3.0)
		at.y += (3.0 + 17.0 * sqrt(gone)) * arm + strays * (3.0 + 7.0 * gone) * (1.0 if arm != 0.0 else 2.2)
		var seen: float = (1.0 - gone) * smoothstep(0.0, 0.06, gone) * sails * (1.0 if arm != 0.0 else 0.6)
		var size: float = lerpf(4.5, 1.5, gone)
		draw_rect(Rect2(at.snappedf(0.5), Vector2(size * 1.5, size * 0.5).snappedf(0.5)), Color(_water[3 if n % 4 != 0 else 2], seen))


## A fixed roll (0 to 1) for its fleck `n` of the kind `of`.
static func _noise(n: int, of: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + float(of) * 78.233) * 43758.5453, 1.0)


## The foam where the hull cuts the swell, over the hull.
func _draw_foam() -> void:
	if _age < OVER * 0.7:
		return
	var up: float = smoothstep(OVER * 0.7, OVER, _age)
	var line: float = _waterline() - global_position.y
	# Its pole's end is under the water.
	_foam.draw_rect(Rect2(-5.0, line + 2.0, 10.0, 7.0 * up), _water[1])
	for n in 13:
		var x: float = (float(n) - 6.0) * 5.6
		var high: float = (1.5 + 1.5 * sin(_age * 7.0 + n * 1.9)) * up
		draw_foam_at(Vector2(x, line - high + 2.0 * (1.0 - (x * x) / 1300.0)), n)


func draw_foam_at(at: Vector2, n: int) -> void:
	_foam.draw_rect(Rect2(at.snappedf(0.5), Vector2(5.0, 2.0)), _water[3] if n % 3 != 0 else _water[2])
