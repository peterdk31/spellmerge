class_name LookCues
extends RefCounted
## The cues a body's look asks for as it moves (a foot driven into the sand, a canopy snapping open): what is
## seen of its own motion and is no moment of the game's. A look `ask`s, Feel plays them once a frame (`play`).
##
## Drawn only: nothing in the game reads it. Allocates nothing once made; past MOST a frame the rest are left out.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
const MOST: int = 24

static var _cues: Array[StringName] = []
static var _actors: PackedInt32Array = PackedInt32Array()
static var _at: PackedVector2Array = PackedVector2Array()
static var _way: PackedVector2Array = PackedVector2Array()
static var _size: PackedFloat32Array = PackedFloat32Array()
static var _count: int = 0


## The cue `cue` of actor `actor` at `at`, along `way`, `size` px big (empty: nothing).
static func ask(cue: StringName, actor: int, at: Vector2, way: Vector2 = Vector2.ZERO, size: float = 0.0) -> void:
	if cue == &"" or _count >= MOST:
		return
	if _cues.is_empty():
		_cues.resize(MOST)
		_actors.resize(MOST)
		_at.resize(MOST)
		_way.resize(MOST)
		_size.resize(MOST)
	_cues[_count] = cue
	_actors[_count] = actor
	_at[_count] = at
	_way[_count] = way
	_size[_count] = size
	_count += 1


## Hands each one asked for since the last call to `player` ((cue, actor, at, way, size) -> void), in order.
static func play(player: Callable) -> void:
	var count: int = _count
	_count = 0
	for n in count:
		player.call(_cues[n], _actors[n], _at[n], _way[n], _size[n])


## How many wait to be played (for tests), and none any more.
static func waiting() -> int:
	return _count


static func clear() -> void:
	_count = 0
