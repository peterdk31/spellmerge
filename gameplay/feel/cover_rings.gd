extends RefCounted
## The rings on one flat look's water (`cover_flat.gdshader`'s `rings`): one soft ring where a shot or a blast touched
## it (`touch`) and one a step of a body walking in it (`walk`). MOST at once, a new one in place of the oldest.
##
## A body is known by its place in the list it is found in (`Cover`'s bodies): one that jumps farther than a body
## walks is another one, and starts anew. It leaves a ring each STRIDE it walked, a half ring's life apart, so
## at most two of a body's run at once, and none while it stands.
##
## Pure view, on Feel's clock. Allocates nothing a frame.

const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")
## The shader's RINGS and RING_SECONDS.
const MOST: int = 12
const SECONDS: float = 1.1
## How far one runs (world px): a step's, and the least and most of a touch's.
const STEP_REACH: float = 9.0
const TOUCH_LEAST: float = 9.0
const TOUCH_MOST: float = 24.0
## How far (px) a body walks between two of its rings, and farther than it ever goes in a frame.
const STRIDE: float = 9.0
const JUMP: float = 12.0
const NEVER: float = -1.0e6

var _rows: PackedVector4Array = PackedVector4Array()
var _next: int = 0
## `_rows` as they are handed over, in two copies, and which of them the material holds.
var _sent: Array[PackedVector4Array] = []
var _turn: int = 0
## Whether the shader has rings to draw, and whether they changed since it was handed them.
var _shown: bool = false
var _changed: bool = false
## Each body's place last frame, where its last ring is and when it began.
var _was: PackedVector2Array = PackedVector2Array()
var _ringed: PackedVector2Array = PackedVector2Array()
var _ringed_at: PackedFloat32Array = PackedFloat32Array()


func _init(bodies: int) -> void:
	_rows.resize(MOST)
	_rows.fill(Vector4(0.0, 0.0, NEVER, 0.0))
	_sent = [_rows.duplicate(), _rows.duplicate()]
	_was.resize(bodies)
	_was.fill(Vector2.INF)
	_ringed.resize(bodies)
	_ringed_at.resize(bodies)
	_ringed_at.fill(NEVER)


## Something `radius` wide touched the water at the world point `at` at `now`.
func touch(at: Vector2, radius: float, now: float) -> void:
	_add(at, clampf(radius * 1.2, TOUCH_LEAST, TOUCH_MOST), now)


## The body in place `body` of the list stands at `at` at `now`, in water or not (`wet`).
func walk(body: int, at: Vector2, wet: bool, now: float) -> void:
	var was: Vector2 = _was[body]
	_was[body] = at
	if not was.is_finite() or was.distance_squared_to(at) > JUMP * JUMP:
		_ringed[body] = at
		return
	if not wet or now - _ringed_at[body] < SECONDS * 0.5 or _ringed[body].distance_squared_to(at) < STRIDE * STRIDE:
		return
	_ringed[body] = at
	_ringed_at[body] = now
	_add(at, STEP_REACH, now)


## Whether a ring still runs, or the shader still has to be told it ended.
func is_running() -> bool:
	return _shown or _changed


## How many run at `now` (for tests).
func running(now: float) -> int:
	var found: int = 0
	for row in _rows:
		found += 1 if now - row.z < SECONDS else 0
	return found


## The rings to `material` when they changed, and none once the last ended.
func hand(material: ShaderMaterial, now: float) -> void:
	if _changed:
		_changed = false
		_shown = true
		# Handed in turn from two copies: writing the one the material holds would copy it anew.
		_turn = 1 - _turn
		var sent: PackedVector4Array = _sent[_turn]
		_sent[_turn] = PackedVector4Array()
		for at in MOST:
			sent[at] = _rows[at]
		_sent[_turn] = sent
		ViewReadersScript.set_uniform(material, &"rings", sent)
		ViewReadersScript.set_uniform(material, &"ring_count", MOST)
	elif _shown and running(now) == 0:
		_shown = false
		ViewReadersScript.set_uniform(material, &"ring_count", 0)


func _add(at: Vector2, reach: float, now: float) -> void:
	_rows[_next] = Vector4(at.x, at.y, now, reach)
	_next = (_next + 1) % MOST
	_changed = true
