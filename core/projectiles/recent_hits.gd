class_name RecentHits
extends RefCounted
## The bodies one lasting thing hit a moment ago, and until when each is spared by it: what lets a beam
## that turns by itself look for bodies at every step and still hit each at most once in a while
## (`CarrierBeam`, "A beam that turns"). A ray given one (`ProjectileManager.ray_recent`) still stops at
## a body it spares, and is spent on it as ever; it only does not hit it. Bodies are known by their key
## (`ProjectileManager.key_of`).

## The slack of the clock's sums of steps: a wait that is up but for less than this is up.
const SLACK: float = 0.001
## Set by who uses it, before each use: the time now, and how long a body it hits is spared.
const DERIVED: Array[StringName] = [&"now", &"wait"]

var now: float = 0.0
var wait: float = 0.0
## The bodies hit, and until when each is spared. As long as what they hold, so two that hold the same
## are the same (the state hash); one whose wait is up is dropped as the next is added.
var _keys: PackedInt64Array = PackedInt64Array()
var _until: PackedFloat64Array = PackedFloat64Array()


## It spares nobody.
func forget() -> void:
	_keys.clear()
	_until.clear()


## True while it is as a fresh one is: the state walk then hashes it as one leaf (core/sim/state_walk.gd).
func idle() -> bool:
	return _keys.is_empty()


## True while the body of `key` is spared (never key 0, a body with none).
func spares(key: int) -> bool:
	if key == 0:
		return false
	var at: int = _keys.find(key)
	return at >= 0 and _until[at] - now > SLACK


## Each it spares is spared `seconds` longer: the clock ran on while its own time stood still.
func put_off(seconds: float) -> void:
	for at in _until.size():
		_until[at] += seconds


## Takes a hit on the body of `key` now: false while it is spared, else it is, for `wait`.
func take(key: int) -> bool:
	if spares(key):
		return false
	if key == 0:
		return true
	for at in range(_keys.size() - 1, -1, -1):
		if _until[at] - now <= SLACK:
			_keys.remove_at(at)
			_until.remove_at(at)
	_keys.append(key)
	_until.append(now + wait)
	return true
