class_name ActPlayer
extends RefCounted
## Which of its `BodyActs` a body does now, and how far into it it is: stepped by the body's look, which hands the
## answer to `BodyPose.gesture`. It knows no body: it is told what it needs.
##
## Nothing here allocates.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How long it waits for its partner before it opens alone (s).
const PARTNER_WAIT: float = 0.1

var acts: BodyActs = null
## The act being done (null: none), how far its wind-up is (0 to 1; 0 once it struck) and the way it is done.
var act: BodyGesture = null
var share: float = 0.0
var way: Vector2 = Vector2.ZERO

var _into: float = 0.0
var _times_left: int = 0
var _new: bool = false
var _opened: bool = false
var _waited: float = 0.0
var _idle_for: float = 0.0
var _idle_next: int = 0
var _beside_wait: float = 0.0
var _passing_wait: float = 0.0
var _was_near: bool = false


func _init(what: BodyActs) -> void:
	acts = what


## Its partner was hit: it starts, if it is free and has not just done so.
func partner_hit(toward: Vector2) -> void:
	if act == null and _opened and _beside_wait <= 0.0:
		_begin(acts.beside_hit, toward)
		_beside_wait = acts.beside_every


## `delta` on. `free`: it has nothing else to show (it winds nothing up, casts nothing, stands undazed);
## `standing`: it does not walk either; `partner`: where the body beside it is from it (INF: none).
func step(delta: float, free: bool, standing: bool, aim: Vector2, partner: Vector2) -> void:
	_new = false
	_beside_wait = maxf(_beside_wait - delta, 0.0)
	_passing_wait = maxf(_passing_wait - delta, 0.0)
	var toward: Vector2 = partner.normalized() if partner.is_finite() else aim
	if not _opened:
		# It is found with its partner, which may stand a step later than it does.
		_waited += delta
		if partner.is_finite() or _waited > PARTNER_WAIT:
			_opened = true
			_begin(acts.opening, toward)
	var near: bool = partner.is_finite() and partner.length() < acts.passing_near
	if not free:
		stop()
		_idle_for = 0.0
		_was_near = near
		return
	if act != null:
		if not _new:
			_go_on(delta)
	elif near and not _was_near and _passing_wait <= 0.0:
		_begin(acts.passing, toward)
		_passing_wait = acts.passing_every
	elif standing and not acts.idle.is_empty():
		_idle_for += delta
		if _idle_for >= acts.idle_every:
			_begin(acts.idle[_idle_next % acts.idle.size()], aim)
			_idle_next += 1
	_was_near = near


## True in the step its act began in.
func is_new() -> bool:
	return act != null and _new


## It leaves off what it does.
func stop() -> void:
	act = null
	share = 0.0


## It stands in the middle of its fight: it opens no more (a snapshot's body).
func forget() -> void:
	stop()
	_opened = true


func _begin(what: BodyGesture, toward: Vector2) -> void:
	_idle_for = 0.0
	if what == null:
		return
	act = what
	_new = true
	way = toward
	_into = 0.0
	_times_left = maxi(what.times, 1)
	share = 0.001


func _go_on(delta: float) -> void:
	var before: float = _into
	_into += delta
	if _into < act.seconds:
		share = maxf(_into / act.seconds, 0.001)
		return
	if before < act.seconds:
		# One step at its end, so that it is followed through (`BodyPose.gesture`).
		share = 1.0
		return
	share = 0.0
	if _into >= act.seconds + act.follows:
		_times_left -= 1
		_into = 0.0
		if _times_left <= 0:
			stop()
