class_name StoppedTime
extends RefCounted
## The one place that says whose time stands still (the Pocket Watch; the owner, 2026-12-26): for a
## while, only one team's time goes on (`side`), and everything else in play stands: every body that is
## not its, whatever they cast (shots, beams, pools, runes, lobs in the air, what is wound up or waits its
## turn), what lies on them (statuses, a daze, a barrier) and the tides. The actor table owns it
## (`Actors.stopped`); the Tick steps it as its steps begin, so everyone who asks in a tick gets one answer.
##
## **Who asks, each once, for all it steps:** the Tick for the bodies (so their AI, wind-ups, moves and
## phases), Combat for what counts down on them and their touch, the projectile manager for the shots, the
## spell runtime for the rest (`StandingRows`), Entities for souls and totems, the tides. No card, enemy or
## boss knows of it: a new one stands still by itself.
##
## What stands is still there: it is hit, hurt, killed and given statuses as ever, and a push waits on it
## (Combat keeps the last one, as always) and throws it as its time goes on. It harms nobody meanwhile.
## Everything goes on exactly where it stopped: a time kept as a moment of the clock is put off by each step
## that passes over it.
##
## Seconds of the simulation, spent by its ticks: a pause, a hit-stop of the whole game and a menu stop it too.

const ActorsScript := preload("res://core/actors/actors.gd")

## Less than this left is none (a sum of steps is not a whole second to the bit).
const SLACK: float = 0.0001

## The seconds left, and how long it was from its start (what a view shows it by); 0: no time stands still.
var left: float = 0.0
var whole: float = 0.0
## The team whose time goes on.
var side: int = ActorsScript.NONE
## Where in the world it was stopped (what a view opens the watch's face at).
var at: Vector2 = Vector2.ZERO
## The seconds asked since the last tick's steps, for `_asked_side`: they begin with the next steps.
var _asked: float = 0.0
var _asked_side: int = ActorsScript.NONE
var _asked_at: Vector2 = Vector2.ZERO


## Everything not of `team` stands still for `seconds`, from the next tick's steps on, stopped by somebody at
## `where`. Asked again while it lasts, the longer of the two stands.
func stop_all_but(team: int, seconds: float, where: Vector2 = Vector2.ZERO) -> void:
	if seconds > _asked:
		_asked = seconds
		_asked_side = team
		_asked_at = where


## Whether time stands still, or will from the next steps on.
func is_on() -> bool:
	return left > 0.0 or _asked > 0.0


## The Tick's, as its steps of `delta` begin.
func step(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= SLACK:
			clear_running()
	if _asked > 0.0:
		if _asked > left:
			left = _asked
			whole = _asked
			side = _asked_side
			at = _asked_at
		_asked = 0.0


## Whether the time of what `team` has in play stands still now; NONE's (a caster gone since) does.
func stands(team: int) -> bool:
	return left > 0.0 and team != side


## A view's copy takes `other` as it is (`ActorsView.copy_from`).
func copy_from(other: StoppedTime) -> void:
	left = other.left
	whole = other.whole
	side = other.side
	at = other.at


func clear_running() -> void:
	left = 0.0
	whole = 0.0
	side = ActorsScript.NONE
	at = Vector2.ZERO


func clear() -> void:
	clear_running()
	_asked = 0.0
	_asked_side = ActorsScript.NONE
	_asked_at = Vector2.ZERO
