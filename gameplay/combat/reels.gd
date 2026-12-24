class_name CombatReels
extends RefCounted
## The bodies the Reel card draws in (`ModifierBase.Behaviour.REEL`, `Events.reel_requested`): whoever a spell
## with it hits is drawn all the way to its caster, by the rule a hooked body is towed by (`Tow`). Combat owns
## it as it owns `CombatStagger`, and steps it with each row (`velocity_of`).
##
## - **Weight:** a body no heavier than the cards' strength comes all the way, a heavier one that share of it
##   (strength ÷ its mass). A boss does not move, nor does what stands still (a prop).
## - **A friend** a spell reaches (a healing one) comes too, at half the pace.
## - It is let go `LETS_GO` px off, before a hole, or after `LONGEST` seconds (a wall held it up). A caster
##   that goes down or is gone lets go too.
##
## State (hashed, in snapshots): every member. Allocates nothing after it is made.

const ActorsScript := preload("res://core/actors/actors.gd")

## How fast a body is drawn in (px/s), how near its caster it is let go (px), and the most seconds it is drawn.
const SPEED: float = 340.0
const LETS_GO: float = 34.0
const LONGEST: float = 1.4
## The share of SPEED a friend is drawn at.
const FRIEND_SHARE: float = 0.5

## Each row's caster (an actor id; NONE: nobody draws it), the pixels it is still to be drawn, its pace and the
## seconds it is drawn yet.
var _by: PackedInt32Array = PackedInt32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _speed: PackedFloat32Array = PackedFloat32Array()
var _time: PackedFloat32Array = PackedFloat32Array()
## How many bodies are on their way in.
var count: int = 0


func _init() -> void:
	_by.resize(ActorsScript.ACTORS)
	_by.fill(ActorsScript.NONE)
	_left.resize(ActorsScript.ACTORS)
	_speed.resize(ActorsScript.ACTORS)
	_time.resize(ActorsScript.ACTORS)


## Whether the body on `row` is being drawn in.
func holds(row: int) -> bool:
	return _by[row] != ActorsScript.NONE


## Who draws the body on `row`.
func caster_of(row: int) -> int:
	return _by[row]


## `body`, on `row`, is drawn to `caster` (standing at `to`) from now on, by cards of `strength` in all. False
## when it does not move for it.
func take(row: int, body: Actor, caster: int, to: Vector2, strength: float, friend: bool) -> bool:
	if body.is_still() or body.is_dying() or body.is_down() or (body.data != null and body.data.boss):
		return false
	var mass: float = body.stats.mass if body.stats != null else 1.0
	var far: float = maxf(body.place().distance_to(to) - LETS_GO, 0.0) * minf(strength / mass, 1.0)
	if far <= 0.0:
		return false
	if not holds(row):
		count += 1
	_by[row] = caster
	_left[row] = far
	_speed[row] = SPEED * (FRIEND_SHARE if friend else 1.0)
	_time[row] = LONGEST
	return true


## The velocity the body on `row` is drawn at this step, toward its caster at `to` (INF: it is gone); zero as
## it is let go, so it stands still at once: nobody slides on.
func velocity_of(row: int, body: Actor, to: Vector2, grid: RoomGrid, delta: float) -> Vector2:
	var velocity: Vector2 = Tow.velocity_of(body, to, _speed[row], LETS_GO, grid) if to.is_finite() else Vector2.INF
	_time[row] -= delta
	if not velocity.is_finite() or _time[row] <= 0.0 or _left[row] <= 0.0:
		let_go(row)
		return Vector2.ZERO
	_left[row] -= _speed[row] * delta
	return velocity


func let_go(row: int) -> void:
	if not holds(row):
		return
	count -= 1
	_by[row] = ActorsScript.NONE
	_left[row] = 0.0
	_speed[row] = 0.0
	_time[row] = 0.0
