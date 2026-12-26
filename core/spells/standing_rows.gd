class_name StandingRows
extends RefCounted
## What of the spells stands still while its caster's time does (`StoppedTime`), said once for every
## carrier: the runtime hands this to each (`Carrier.stand`) just before its step, and the carrier names
## its rows by it. No card's own code asks about time.
##
## - `park` sets the rows of casters that stand aside for the step: a carrier's step passes over a row born
##   during it (`_xx_born[at] < first_new`, in GDScript and in the native kernels alike), so a row parked
##   has a birth past every other's until `unpark`, right after that step.
## - `put_off` moves a moment kept of the clock (when a zap is due, when a beam last hit) on by the step,
##   so as much of it is left as before.
## - A carrier that keeps its rows by its shots asks `CarrierKit.shot_stands` as it walks them, for a shot
##   struck back goes on with its new team.
##
## Scratch: it holds nothing between two steps.

const DERIVED: Array[StringName] = [&"stopped", &"actors", &"delta", &"_parked"]
const ActorsScript := preload("res://core/actors/actors.gd")
## Past every birth a run can count.
const PARKED: int = 1 << 60

## Set by the runtime as its step begins (`SpellStanding.begin`): null while no time stands still.
var stopped: StoppedTime = null
var actors: ActorsScript = null
## The step's seconds.
var delta: float = 0.0
## The births `park` changed: the carriers' own arrays (shared, never copies).
var _parked: Array = []


## True while the time of the actor `actor` stands still (one gone since stands too).
func holds(actor: int) -> bool:
	return stopped != null and stopped.stands(actors.team_of(actor))


## The rows on (`on`) cast by those (`of`) that stand are passed over by the step to come.
func park(on: PackedByteArray, of: PackedInt32Array, born: PackedInt64Array) -> void:
	for at in on.size():
		if on[at] != 0 and holds(of[at]):
			born[at] += PARKED
	_parked.append(born)


## Their step is over: every row parked has its birth back. (One another cast took meanwhile has its own.)
func unpark() -> void:
	for births: PackedInt64Array in _parked:
		for at in births.size():
			if births[at] >= PARKED:
				births[at] -= PARKED
	_parked.clear()


## `moments` of those rows, `each` a row, put off by the step.
func put_off(on: PackedByteArray, of: PackedInt32Array, moments: PackedFloat64Array, each: int = 1) -> void:
	for at in on.size():
		if on[at] != 0 and holds(of[at]):
			for n in range(at * each, (at + 1) * each):
				moments[n] += delta


## `put_off` for moments kept in 32 bits.
func put_off_32(on: PackedByteArray, of: PackedInt32Array, moments: PackedFloat32Array) -> void:
	for at in on.size():
		if on[at] != 0 and holds(of[at]):
			moments[at] += delta
