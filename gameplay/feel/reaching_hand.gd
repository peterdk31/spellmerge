extends "res://gameplay/feel/room_creature.gd"
## His hand under the table (docs/milestones/wizards-castle.md, CS4b): now and then it comes out from under the cloth,
## feels about for the spoon he dropped, pats the carpet, pushes the spoon a little farther off, and gives up. Its art is
## the room's (content/rooms/castle/decals/reaching_hand.tscn): an `Under/Arm` that `Under` cuts off at the cloth, with
## the fingers on it, and the `Spoon`.
##
## It hurts nobody and nothing in the game reads it. It lies in the room's `Decor`, under every body, shot and warning,
## and it moves slowly, straight out and back: never like a blow. View only: its dice are its own.

## The group its scene's root is in, and its parts.
const GROUP: StringName = &"reaching_hand"
const ARM: NodePath = ^"Under/Arm"
const SPOON: NodePath = ^"Spoon"
const FINGERS: Array[NodePath] = [^"Under/Arm/Index", ^"Under/Arm/Middle", ^"Under/Arm/Ring", ^"Under/Arm/Little", ^"Under/Arm/Thumb"]

## Seconds before the first time, and between two (least, most), while the room is in the picture.
const FIRST: Vector2 = Vector2(7.0, 16.0)
const BETWEEN: Vector2 = Vector2(28.0, 60.0)
## Where the arm goes from where it rests out of sight (px), one place after the other, and the seconds each takes: out
## to the left, over to the right, back along, down on the spoon, and in again.
const STOPS: Array[Vector2] = [Vector2(24.0, 138.0), Vector2(54.0, 158.0), Vector2(8.0, 167.0), Vector2(-26.0, 146.0), Vector2(-36.0, 163.0), Vector2.ZERO]
const SECONDS: PackedFloat32Array = [2.6, 1.5, 1.7, 1.4, 1.2, 2.4]
## How long it stays at each, patting (seconds), and the stop at which it finds the spoon.
const STAYS: float = 1.1
const FINDS: int = 4
## How far a push sends the spoon (px, and turned by, radians); the next time it is pushed back again.
const PUSHED: Vector2 = Vector2(-9.0, 3.0)
const TURNED: float = -0.12
## How far a finger spreads as it pats, and lifts (its length drawn shorter by), and pats a second.
const SPREADS: float = 0.07
const LIFTS: float = 0.2
const PATS: float = 1.6
## How far the hand turns with the way it goes (radians a px to the side).
const LEANS: float = 0.0028

## The stop it is on its way to (-1: it is not out).
var stop: int = -1

var _arm: Node2D = null
var _spoon: Node2D = null
var _fingers: Array[Node2D] = []
var _finger_turns: PackedFloat32Array = PackedFloat32Array()
var _rests: Vector2 = Vector2.ZERO
var _spoon_rests: Vector2 = Vector2.ZERO
var _spoon_turn: float = 0.0
## How far the spoon is pushed (0 to 1) before and after this visit's push.
var _pushed_from: float = 0.0
var _pushed_to: float = 1.0
var _waits: float = 0.0
var _on_way: float = 0.0
var _pats: float = 0.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Takes hold of the art under `node`; false when a part is missing.
func take(node: Node2D) -> bool:
	_arm = node.get_node_or_null(ARM) as Node2D
	_spoon = node.get_node_or_null(SPOON) as Node2D
	if _arm == null or _spoon == null:
		return false
	for path in FINGERS:
		var finger := node.get_node_or_null(path) as Node2D
		if finger == null:
			return false
		_fingers.append(finger)
		_finger_turns.append(finger.rotation)
	_rests = _arm.position
	_spoon_rests = _spoon.position
	_spoon_turn = _spoon.rotation
	_waits = _dice.randf_range(FIRST.x, FIRST.y)
	_arm.visible = false
	return true


## It comes out now (a film, a test).
func set_off() -> void:
	stop = 0
	_on_way = 0.0
	_arm.visible = true


## `delta` seconds on. It hears nothing: no matter how `loud` it is.
func step(delta: float, _loud: float) -> void:
	delta = clampf(delta, 0.0, LONGEST)
	if stop < 0:
		_waits -= delta
		if _waits <= 0.0:
			set_off()
		return
	_on_way += delta
	var last: bool = stop == STOPS.size() - 1
	if _on_way >= SECONDS[stop] + (0.0 if last else STAYS):
		_on_way = 0.0
		stop += 1
		if last:
			stop = -1
			_waits = _dice.randf_range(BETWEEN.x, BETWEEN.y)
			_arm.visible = false
			_pushed_from = _pushed_to
			_pushed_to = 1.0 - _pushed_from
			return
	_show(delta)


func _show(delta: float) -> void:
	var from: Vector2 = STOPS[stop - 1] if stop > 0 else Vector2.ZERO
	var gone: float = smoothstep(0.0, 1.0, _on_way / SECONDS[stop])
	var at: Vector2 = from.lerp(STOPS[stop], gone)
	_arm.position = _rests + at
	_arm.rotation = -at.x * LEANS
	# It pats while it stays, and feels its way a little while it goes.
	_pats += delta * PATS
	var stays: float = clampf((_on_way - SECONDS[stop]) / STAYS, 0.0, 1.0)
	var pats: float = 0.25 + 0.75 * sin(stays * PI)
	for i in _fingers.size():
		var beat: float = 0.5 + 0.5 * sin(_pats * TAU + i * 0.9)
		_fingers[i].rotation = _finger_turns[i] * (1.0 + SPREADS * pats * beat * 4.0)
		_fingers[i].scale.y = _fingers[i].scale.x * (1.0 - LIFTS * pats * beat)
	_show_spoon(gone)


## The spoon goes with the hand as that finds it, and lies where it was pushed until the next time.
func _show_spoon(gone: float) -> void:
	var pushed: float = _pushed_from if stop < FINDS else lerpf(_pushed_from, _pushed_to, gone if stop == FINDS else 1.0)
	_spoon.position = _spoon_rests + PUSHED * pushed
	_spoon.rotation = _spoon_turn + TURNED * pushed
