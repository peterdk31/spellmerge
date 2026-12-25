class_name SoulTurns
extends RefCounted
## Whose turn it is among the souls that share one staff's pool and cooldown (the owner, 2026-12-04:
## the Staff Souls sigil's souls cast their holder's staff from its one pool, so together they cast it
## about as often as the holder would). Kept by the holder's `Caster`, one row a hand.
##
## A soul that asks to cast while the staff is ready goes by its turn: the soul that cast longest ago (or
## never) may cast at once, and each soul that cast since it waits SOUL_GRACE seconds more of the staff
## standing ready. So the souls take turns while every one has a foe in reach, and a soul with nothing
## in reach holds up the others for SOUL_GRACE at most. Who cast is remembered by the soul's actor id
## (its caster number), the most recent last: deterministic, and it plays the same through a snapshot.
## Allocates nothing once made.

## The seconds of a ready staff each soul that cast more recently waits behind the one before it.
const SOUL_GRACE: float = 0.05
## The souls a staff remembers (its most souls).
const MOST: int = SigilBase.MOST_SOULS
const HANDS: int = SpellLimits.STAFFS

## Per hand MOST actor ids of souls that cast it, the oldest first, -1 for none.
var _order: PackedInt32Array = PackedInt32Array()
## Per hand the seconds its staff has stood ready (no soul's cast keeping it busy).
var _open_for: PackedFloat32Array = PackedFloat32Array()
## Per hand the caster number and staff of the soul that cast it last (-1: none, or it is free again):
## its own cooldown keeps the shared staff busy, a wind-up's delay set after the cast too.
var _last_caster: PackedInt32Array = PackedInt32Array()
var _last_staff: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_order.resize(HANDS * MOST)
	_order.fill(-1)
	_open_for.resize(HANDS)
	_last_caster.resize(HANDS)
	_last_caster.fill(-1)
	_last_staff.resize(HANDS)
	_last_staff.fill(-1)


## Hand `at`'s staff stood `delta` seconds more, ready (`ready`) or busy.
func step(at: int, ready: bool, delta: float) -> void:
	_open_for[at] = minf(_open_for[at] + delta, 1.0) if ready else 0.0


## The seconds soul `soul` waits for its turn once hand `at`'s staff is ready: 0 for the soul that cast
## longest ago or never, SOUL_GRACE more for each that cast after it, less what the staff stood ready.
func wait(at: int, soul: int) -> float:
	var rank: int = 0
	for i in MOST:
		var other: int = _order[at * MOST + i]
		if other == soul:
			return maxf(float(rank) * SOUL_GRACE - _open_for[at], 0.0)
		if other >= 0:
			rank += 1
	# Never cast: first in turn.
	return 0.0


## Soul `soul` (its caster number) cast hand `at`'s staff from its own staff `staff`: last in turn now.
func took(at: int, soul: int, staff: int) -> void:
	var base: int = at * MOST
	var write: int = base
	for i in MOST:
		var other: int = _order[base + i]
		if other != soul and other >= 0:
			_order[write] = other
			write += 1
	# The oldest one goes when every row is taken by others (a soul that fell is called anew).
	if write == base + MOST:
		for i in MOST - 1:
			_order[base + i] = _order[base + i + 1]
		write = base + MOST - 1
	_order[write] = soul
	for i in range(write + 1, base + MOST):
		_order[i] = -1
	_open_for[at] = 0.0
	_last_caster[at] = soul
	_last_staff[at] = staff


## The caster number of the soul that cast hand `at`'s staff last, while its cast may still keep it busy
## (-1: none).
func last_caster(at: int) -> int:
	return _last_caster[at]


## Its staff (`last_caster`).
func last_staff(at: int) -> int:
	return _last_staff[at]


## The last soul's cast keeps hand `at`'s staff busy no more.
func forget_last(at: int) -> void:
	_last_caster[at] = -1
	_last_staff[at] = -1


## Hand `at` has no souls any more: its turns start over.
func clear(at: int) -> void:
	for i in MOST:
		_order[at * MOST + i] = -1
	_open_for[at] = 0.0
	forget_last(at)
