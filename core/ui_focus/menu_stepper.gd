extends RefCounted
## One seat's menu stepper: turns that seat's left stick, d-pad and move keys into menu steps, one
## rule for every menu (the owner, 2026-12-16). UIFocus keeps one per seat and moves its focus by
## it; a menu that steers by itself (the builder's marker, the map's flick) makes one of its own
## (`MenuStepper.new()`, primed when the menu opens), never polling UIFocus's.
##
##     var step: Vector2i = stepper.poll(PlayerInput, player, delta)
##     if step != Vector2i.ZERO: ... stepper.is_repeat() says whether it was a held repeat
##
## The direction is the dominant axis of the stick and the d-pad added together
## (`PlayerInput.menu_steer`), so a diagonal is one step, never two or none. It arms once that
## axis is pushed to ARM and lets go once it falls below REARM, so a stick resting near the
## threshold does not chatter; while held, the other axis takes over only when it is clearly the
## stronger (SWITCH_MARGIN). A push steps once at once, then again after REPEAT_DELAY seconds held,
## and every REPEAT_EVERY after that (FAST_EVERY once held FAST_AFTER). A tap that went down and
## up between two polls (a key tapped within one frame) still steps once, from the press counts
## of the digital directions (`PlayerInput.menu_tap_actions`): never from the stick, whose press
## counts tick at its dead zone. One step per poll at most.
##
## Real time, for drawing-side UI only: `delta` is the frame's, never the simulation's. Nothing
## here allocates per poll.

const InputManagerScript := preload("res://core/input/input_manager.gd")

## How far the dominant axis must be pushed to step, and how far back it must fall to let go.
const ARM: float = 0.5
const REARM: float = 0.3
## While a direction is held, the other axis takes over only when it is this much stronger.
const SWITCH_MARGIN: float = 0.15
## Seconds held before the first repeat, between repeats, and (after FAST_AFTER held) between
## the faster repeats.
const REPEAT_DELAY: float = 0.35
const REPEAT_EVERY: float = 0.09
const FAST_AFTER: float = 1.0
const FAST_EVERY: float = 0.06
## The way each axis may be read: both (a 2-D menu), or only one (a list, `UIFocus.Axis`).
const BOTH := Vector2(1.0, 1.0)
const VERTICAL := Vector2(0.0, 1.0)
const HORIZONTAL := Vector2(1.0, 0.0)

## The direction held now (zero when let go).
var _held: Vector2i = Vector2i.ZERO
## True while `_held` was already held when the stepper was primed: it does not step or repeat.
var _stale: bool = false
## Seconds `_held` has been held, and when its next repeat is due.
var _held_for: float = 0.0
var _next_repeat: float = REPEAT_DELAY
## Whether the last step `poll` returned was a held repeat.
var _repeat: bool = false
## Per tap action: its press count at the last poll.
var _seen: Dictionary = {}


## Forget what came before: the press counts are taken as seen, and a direction held now (the
## push that opened the menu) does nothing until it is let go.
func prime(input: InputManagerScript, player: int) -> void:
	for action: StringName in input.menu_tap_actions(player):
		_seen[action] = input.get_press_count(player, action)
	_held = _dominant(input.menu_steer(player), Vector2i.ZERO)
	_stale = _held != Vector2i.ZERO
	_held_for = 0.0
	_next_repeat = REPEAT_DELAY
	_repeat = false


## The step of this poll for `player` (a unit Vector2i, or zero), `delta` seconds after the last.
## `axes` leaves out an axis a list does not use (BOTH, VERTICAL or HORIZONTAL).
func poll(input: InputManagerScript, player: int, delta: float, axes: Vector2 = BOTH) -> Vector2i:
	_repeat = false
	var tapped: Vector2i = _taps(input, player, axes)
	var steer: Vector2 = input.menu_steer(player) * axes
	var want: Vector2i = _dominant(steer, _held)
	if want == Vector2i.ZERO:
		_held = Vector2i.ZERO
		_stale = false
		return tapped
	if want != _held or tapped == want:
		# A new push, or the key let go and pressed again between two polls.
		_held = want
		_stale = false
		_held_for = 0.0
		_next_repeat = REPEAT_DELAY
		return want
	if _stale:
		return Vector2i.ZERO
	_held_for += maxf(delta, 0.0)
	if _held_for < _next_repeat:
		return Vector2i.ZERO
	# On the beat, not from this poll, so the frame rate does not stretch it; after a hitch (a beat
	# already gone by) the beat restarts from now rather than catching up.
	var every: float = FAST_EVERY if _held_for >= FAST_AFTER else REPEAT_EVERY
	_next_repeat += every
	if _next_repeat <= _held_for:
		_next_repeat = _held_for + every
	_repeat = true
	return want


## Whether the step the last poll returned was a held repeat (false for a fresh push or a tap).
func is_repeat() -> bool:
	return _repeat


## The direction of the digital presses since the last poll (the dominant one, or zero).
func _taps(input: InputManagerScript, player: int, axes: Vector2) -> Vector2i:
	var sum := Vector2.ZERO
	for action: StringName in input.menu_tap_actions(player):
		var count: int = input.get_press_count(player, action)
		if count != int(_seen.get(action, count)):
			sum += Vector2(InputManagerScript.MENU_WAYS[action])
		_seen[action] = count
	sum *= axes
	if sum == Vector2.ZERO:
		return Vector2i.ZERO
	return _dominant(sum, Vector2i.ZERO, 0.0)


## The direction `steer` points, given the direction `held` now: the dominant axis once pushed to
## ARM; `held` kept while its own axis stays at REARM and the other is not clearly stronger.
## `arm` is ARM but for taps, which have no threshold.
static func _dominant(steer: Vector2, held: Vector2i, arm: float = ARM) -> Vector2i:
	var ax: float = absf(steer.x)
	var ay: float = absf(steer.y)
	if held != Vector2i.ZERO:
		var along: float = Vector2(held).dot(steer)
		var across: float = ay if held.y == 0 else ax
		if along >= REARM and across <= along + SWITCH_MARGIN:
			return held
	if maxf(ax, ay) < arm or (ax == 0.0 and ay == 0.0):
		return Vector2i.ZERO
	if ax > ay:
		return Vector2i(int(signf(steer.x)), 0)
	return Vector2i(0, int(signf(steer.y)))
