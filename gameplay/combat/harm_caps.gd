class_name HarmCaps
extends RefCounted
## The most one body takes from one cast of another, and from the shots that other turned back at it
## (`ActorStats.cast_at_most`, `returned_at_most`; docs/milestones/wizard-boss.md: "One cast never costs one player more
## than 35"): of what strikes within CAST_SECONDS, so a second step onto what it left lying counts anew. Combat asks it
## of every hit (`left_of`). A hit goes on a row of its attacker, its victim and what it came by: a staff of the
## attacker's, or what it did not cast itself. The row's time runs from its first hit; once it is over the next hit
## starts it anew. State (hashed, in snapshots); a body with no cap costs one look and no row.

const ActorsScript := preload("res://core/actors/actors.gd")

## Seconds the hits of one staff count as one cast's, from the first.
const CAST_SECONDS: float = 1.0
## Seconds the shots it turned back count together, from the first.
const RETURNED_SECONDS: float = 4.0
## The place of what it did not cast itself, after its staffs.
const RETURNED: int = SpellLimits.STAFFS

## The rows: attacker, victim, what it came by, what it took so far and the clock its time is over at.
var _by: PackedInt32Array = PackedInt32Array()
var _of: PackedInt32Array = PackedInt32Array()
var _from: PackedInt32Array = PackedInt32Array()
var _took: PackedFloat64Array = PackedFloat64Array()
var _until: PackedFloat64Array = PackedFloat64Array()
## Seconds counted while there are rows.
var clock: float = 0.0


## What is left of a hit of `amount` by `attacker` (whose stats are `stats`) on the body `victim` under the shot tag
## `tag`: all of it, a part, or nothing.
func left_of(stats: Stats, attacker: int, victim: int, tag: int, amount: float) -> float:
	var own: bool = SpellTag.is_spell_tag(tag) and SpellTag.caster_of(tag) == attacker
	var most: float = stats.cast_at_most if own else stats.returned_at_most
	if most <= 0.0:
		return amount
	var row: int = _row(attacker, victim, SpellTag.staff_of(tag) if own else RETURNED)
	if clock >= _until[row]:
		_took[row] = 0.0
		_until[row] = clock + (CAST_SECONDS if own else RETURNED_SECONDS)
	var left: float = clampf(most - _took[row], 0.0, amount)
	_took[row] += left
	return left


## Time moves on; rows whose time is over go.
func step(delta: float) -> void:
	if _by.is_empty():
		return
	clock += delta
	for row in range(_by.size() - 1, -1, -1):
		if clock >= _until[row]:
			_drop(row)
	if _by.is_empty():
		clock = 0.0


## The body `id` is gone: no row of its.
func forget(id: int) -> void:
	for row in range(_by.size() - 1, -1, -1):
		if _by[row] == id or _of[row] == id:
			_drop(row)


func clear() -> void:
	_by.clear()
	_of.clear()
	_from.clear()
	_took.clear()
	_until.clear()
	clock = 0.0


func _drop(row: int) -> void:
	_by.remove_at(row)
	_of.remove_at(row)
	_from.remove_at(row)
	_took.remove_at(row)
	_until.remove_at(row)


func _row(attacker: int, victim: int, from: int) -> int:
	for row in _by.size():
		if _by[row] == attacker and _of[row] == victim and _from[row] == from:
			return row
	_by.append(attacker)
	_of.append(victim)
	_from.append(from)
	_took.append(0.0)
	_until.append(-INF)
	return _by.size() - 1
