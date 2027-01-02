class_name StancePlayer
extends RefCounted
## A body's stances as they are drawn now (`StaffStance`, `CreatureLook.stances`): each eased in and out by itself, and
## what they come to together (`turn`, `moved`, `stretch`), which its look lays over its motion's. Drawn only, on the
## looks' clock; nothing here allocates.

const VIEW_ONLY: bool = true
## A shake this far round is at its far side: its cue comes there.
const FAR: float = 0.25
## How much narrower it is seen side on as it whirls (a share).
const SIDE_ON: float = 0.42

## What they come to: radians about its tip, px, and shares of its width and height.
var turn: float = 0.0
var moved: Vector2 = Vector2.ZERO
var stretch: Vector2 = Vector2.ONE
## The mood its face shows (`Face.Mood`; -1: its own).
var mood: int = -1

var _stances: Array[StaffStance] = []
## How much of each shows (eased), how far through its moment it was last, how far round its shake is, and whether it is on.
var _shown: PackedFloat32Array = PackedFloat32Array()
var _into: PackedFloat32Array = PackedFloat32Array()
var _round: PackedFloat32Array = PackedFloat32Array()
var _on: PackedByteArray = PackedByteArray()
## Whether its body was in its moment as it was last drawn: one that begins while the last still eases out is a new one.
var _under: PackedByteArray = PackedByteArray()
## Its body's casts as each came on: a wind-up broken off strikes nothing.
var _casts: PackedInt32Array = PackedInt32Array()
## The side it faced then (-1 or 1), for one that topples.
var _side: PackedFloat32Array = PackedFloat32Array()
## Nothing was drawn of its body yet, or not since a snapshot's restore: what it is in now began before.
var _fresh: bool = true


func _init(stances: Array[StaffStance]) -> void:
	_stances = stances
	_shown.resize(stances.size())
	_into.resize(stances.size())
	_round.resize(stances.size())
	_on.resize(stances.size())
	_under.resize(stances.size())
	_casts.resize(stances.size())
	_side.resize(stances.size())


## Forget what it stood in (a snapshot gave its body its state back).
func forget() -> void:
	_shown.fill(0.0)
	_into.fill(0.0)
	_round.fill(0.0)
	_on.fill(0)
	_under.fill(0)
	_fresh = true
	_clear()


## Move on by `delta` seconds: `motion` is the body's, `wound` how far its wind-up has come (`telegraphing`).
func step(delta: float, body: Actor, motion: StaffMotion, telegraphing: bool, wound: float) -> void:
	_clear()
	if motion.held:
		delta = 0.0
	var seen: BodyView = body.seen
	var sink: float = 0.0
	var narrow: float = 1.0
	for at in _stances.size():
		var one: StaffStance = _stances[at]
		var into: float = one.progress(seen, telegraphing, wound, motion.since_cast())
		if into >= 0.0 and _under[at] == 0 and not _fresh:
			LookCues.ask(one.start_cue, body.id, BodyView.drawn_of(body) + seen.aim * one.cue_ahead - Vector2(0.0, one.cue_up), seen.aim)
		_under[at] = 1 if into >= 0.0 else 0
		if into >= 0.0:
			if _on[at] == 0:
				_on[at] = 1
				_round[at] = 0.0
				_casts[at] = motion.casts
				_side[at] = -1.0 if seen.aim.x < 0.0 else 1.0
			_into[at] = into
			var goal: float = smoothstep(0.0, 1.0, into) if one.when == StaffStance.When.WINDS else 1.0
			_shown[at] = move_toward(_shown[at], goal, delta / one.comes)
		elif _shown[at] > 0.0 or _on[at] != 0:
			_shown[at] = move_toward(_shown[at], 0.0, delta / one.goes)
			if _shown[at] <= 0.0 and _on[at] != 0:
				_on[at] = 0
				if one.when != StaffStance.When.WINDS or motion.casts != _casts[at]:
					motion.tall_speed -= one.squash
					LookCues.ask(one.end_cue, body.id, BodyView.drawn_of(body) + seen.aim * one.cue_ahead, seen.aim)
		var share: float = _shown[at]
		if share <= 0.0:
			continue
		motion.slow = false
		var hard: float = one.shaking(_into[at]) * share
		var swing: float = 0.0
		if hard > 0.0 and (one.shakes != 0.0 or one.tugs != 0.0):
			var before: float = _round[at]
			_round[at] += delta * one.rate
			swing = sin(_round[at] * TAU) * hard
			if floorf(before - FAR) != floorf(_round[at] - FAR) and into >= 0.0:
				LookCues.ask(one.shake_cue, body.id, BodyView.drawn_of(body) + seen.aim * one.cue_ahead - Vector2(0.0, one.cue_up), -seen.aim)
		turn += deg_to_rad(one.lean * (_side[at] if one.topples else seen.aim.x) * share + one.shakes * swing)
		moved += seen.aim * (one.shift * share - one.tugs * maxf(swing, 0.0)) - Vector2(0.0, one.rises * share)
		sink += one.sinks * share
		if one.whirls > 0.0:
			_round[at] += delta * one.whirls * (0.4 + _into[at])
			var side_on: float = sin(_round[at] * PI)
			narrow *= 1.0 - SIDE_ON * side_on * side_on * share
		if one.mood >= 0 and into >= 0.0:
			mood = one.mood
	stretch = Vector2((1.0 + sink * 0.5) * narrow, 1.0 - sink)
	_fresh = false


func _clear() -> void:
	turn = 0.0
	moved = Vector2.ZERO
	stretch = Vector2.ONE
	mood = -1
