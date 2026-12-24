extends MultiMeshInstance2D
## What a sweeping body (`BodySweep`, gameplay/actor) does to the floor: a brushstroke behind each of its
## own moves, drawn as it goes and worn away again after it, and its dust (cues), rolled up before it and
## puffing from under it as it comes down.
##
## - **A stroke** is one quad of one batch: straight, from where its move began to where it is, as wide
##   as the body sweeps, never wider than the move strikes. A move that turns begins a new one. Made while
##   the body burns it is scorched, its embers cooling behind it (`floor_stroke.gdshader`).
## - **Smooth** (docs/STYLE.md): it grows with the body and wears off strand by strand, never at once.
## - On the floor, under every body, its warnings and the shots, lit by the room as the floor is.
##
## View only: it reads the bodies' view rows once a frame, so a machine that joins in the middle of a move
## draws it from there. Allocates nothing once made.

const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER := preload("res://gameplay/feel/floor_stroke.gdshader")

## The most strokes on the floor at once (the oldest gives way), and the floats of a batch's row.
const MOST: int = 20
const STRIDE: int = 16
## Seconds a stroke lies whole after its move, and then wears off in.
const LIES: float = 1.6
const WEARS: float = 3.2
## A stroke's embers cool to char in this many seconds after its move.
const COOLS: float = 1.1
## A move turned by more than this (radians), or gone farther in a frame than JUMP (px), is another.
const TURNED: float = 0.12
const JUMP: float = 90.0
## Room round a stroke for its ragged ends (px).
const PAD: float = 14.0
const NONE: int = -1

## A body followed: its stroke (NONE: it sweeps nothing), where it was, its way, how far it went since its
## last dust, and its slams seen.
class Track:
	extends RefCounted
	var stroke: int = NONE
	var at: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.RIGHT
	var gone: float = 0.0
	var slams: int = 0
	var seen: int = 0

## Plays a cue: (cue: StringName, actor: int, at: Vector2, way: Vector2, size: float). Set by Feel.
var play_cue: Callable = Callable()

var _tracks: Dictionary[int, Track] = {}
var _frame: int = 0
var _next: int = 0
var _used: int = 0
var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _half: PackedFloat32Array = PackedFloat32Array()
var _heat: PackedFloat32Array = PackedFloat32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
## Seconds since its move ended (below 0: it still goes; past LIES + WEARS: a free place).
var _age: PackedFloat32Array = PackedFloat32Array()
var _rows: PackedFloat32Array = PackedFloat32Array()


func _init(z: int = 0) -> void:
	name = "Sweeps"
	top_level = true
	z_index = z
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var made: MultiMesh = BatchesScript.multimesh()
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = square
	made.instance_count = MOST
	multimesh = made
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	material = shading
	for column: Variant in [_from, _to, _half, _heat, _seed, _age]:
		column.resize(MOST)
	_age.fill(LIES + WEARS)
	_rows.resize(MOST * STRIDE)
	visible = false


func _ready() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## Once a frame, `delta` real seconds on.
func step(delta: float) -> void:
	_frame += 1
	for body: BodySweep in BodySweep.sweeping:
		_follow(body)
	for key: int in _tracks:
		var track: Track = _tracks[key]
		if track.seen != _frame:
			_end(track)
			# One a frame at most.
			_tracks.erase(key)
			break
	_wear(delta)


## Every stroke gone at once (a new room).
func clear() -> void:
	_age.fill(LIES + WEARS)
	_tracks.clear()
	visible = false


## How many strokes lie on the floor, and the newest's length and half its width (tests).
func lying() -> int:
	var found: int = 0
	for n in MOST:
		if _age[n] < LIES + WEARS:
			found += 1
	return found


func newest() -> Vector2:
	var n: int = posmod(_next - 1, MOST)
	return Vector2(_from[n].distance_to(_to[n]), _half[n])


func _follow(sweep: BodySweep) -> void:
	var body: Actor = sweep.body()
	if body == null or not body.is_visible_in_tree():
		return
	var key: int = sweep.get_instance_id()
	var at: Vector2 = BodyView.drawn_of(body)
	var track: Track = _tracks.get(key)
	if track == null:
		track = Track.new()
		track.at = at
		track.slams = sweep.slams
		_tracks[key] = track
	track.seen = _frame
	if sweep.slams != track.slams:
		track.slams = sweep.slams
		_play(sweep.puff(), body.id, at, body.seen.aim, sweep.half_width)
	var gone: Vector2 = at - track.at
	track.at = at
	if not body.seen.is_dashing() or body.seen.is_airborne() or gone.length() > JUMP:
		_end(track)
		return
	if gone.length_squared() < 0.04:
		return
	var way: Vector2 = gone.normalized()
	if not sweep.strokes:
		_roll_dust(track, sweep, body, at, way, gone.length())
		return
	if track.stroke == NONE or absf(way.angle_to(track.way)) > TURNED:
		_end(track)
		track.stroke = _begin(at - gone, sweep, way)
		track.way = way
		track.gone = sweep.every
	var n: int = track.stroke
	if _age[n] >= 0.0:
		# Its place was given to a newer one.
		track.stroke = NONE
		return
	_to[n] = at
	_heat[n] = maxf(_heat[n], sweep.heat)
	_roll_dust(track, sweep, body, at, way, gone.length())


## The dust rolled up before it, each `every` px of its way.
func _roll_dust(track: Track, sweep: BodySweep, body: Actor, at: Vector2, way: Vector2, gone: float) -> void:
	track.gone += gone
	if track.gone >= sweep.every:
		track.gone = fmod(track.gone, sweep.every)
		_play(sweep.dust(), body.id, at + way * sweep.ahead, way, sweep.half_width)


func _begin(at: Vector2, sweep: BodySweep, _way: Vector2) -> int:
	var n: int = _next
	_next = (_next + 1) % MOST
	_from[n] = at
	_to[n] = at
	_half[n] = sweep.half_width
	_heat[n] = sweep.heat
	# From its place, so a picture is the same each time.
	_seed[n] = fposmod(at.x * 0.137 + at.y * 0.071, 1.0)
	_age[n] = -1.0
	return n


func _end(track: Track) -> void:
	if track.stroke != NONE and _age[track.stroke] < 0.0:
		_age[track.stroke] = 0.0
	track.stroke = NONE


func _play(cue: StringName, actor: int, at: Vector2, way: Vector2, size: float) -> void:
	if cue != &"" and play_cue.is_valid():
		play_cue.call(cue, actor, at, way, size)


## The strokes `delta` older, and their rows as they are now.
func _wear(delta: float) -> void:
	var any: bool = false
	for n in MOST:
		var i: int = n * STRIDE
		if _age[n] >= LIES + WEARS:
			_rows[i] = 0.0
			_rows[i + 1] = 0.0
			_rows[i + 4] = 0.0
			_rows[i + 5] = 0.0
			continue
		any = true
		if _age[n] >= 0.0:
			_age[n] += delta
		var way: Vector2 = _to[n] - _from[n]
		var long: float = way.length()
		way = way / long if long > 0.01 else Vector2.RIGHT
		var middle: Vector2 = (_from[n] + _to[n]) * 0.5
		var across: float = 2.0 * _half[n]
		var along: float = long + PAD * 2.0
		_rows[i] = way.x * along
		_rows[i + 1] = -way.y * across
		_rows[i + 2] = 0.0
		_rows[i + 3] = middle.x
		_rows[i + 4] = way.y * along
		_rows[i + 5] = way.x * across
		_rows[i + 6] = 0.0
		_rows[i + 7] = middle.y
		_rows[i + 8] = _heat[n]
		_rows[i + 9] = clampf(1.0 - maxf(_age[n], 0.0) / COOLS, 0.0, 1.0)
		_rows[i + 10] = 1.0 if _age[n] < 0.0 else 0.0
		_rows[i + 11] = 1.0
		_rows[i + 12] = clampf((_age[n] - LIES) / WEARS, 0.0, 1.0)
		_rows[i + 13] = long
		_rows[i + 14] = _half[n]
		_rows[i + 15] = _seed[n]
	if any:
		multimesh.buffer = _rows
	visible = any
