class_name BodySweep
extends Node2D
## A body that sweeps the floor as it charges (the Old Broom): put under an actor, its own moves
## (`BodyView.is_dashing`) leave a brushstroke on the floor behind it and roll dust before it, and each
## time its strands come down hard dust puffs from under them (`gameplay/feel/sweep_look.gd`, which reads
## the ones in play once a frame). What the dust is made of is cues', so a new body is only data.
##
## Its body's look tells it what the strands do: `heat` (how far they burn: its strokes are scorched
## then) and `came_down` (they were pressed on the floor).
##
## Drawn only: nothing in the game reads it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## What it stirs as it comes down (`stirred_at`): how far that is felt (px), how long one hop lasts (s) and how
## far it tips a thing meanwhile (radians).
const FELT: float = 130.0
const HOP: float = 0.3
const TIPS: float = 0.07
const QUIET: float = 1e3

## Half how wide it sweeps (world px): no wider than its moves strike (`Spells.carrier_pass`).
@export var half_width: float = 30.0
## It leaves a brushstroke behind it (off: only its dust; a body that sails).
@export var strokes: bool = true
## How far before its feet, along its way, the dust is rolled up (px).
@export var ahead: float = 14.0
## The dust rolled before it, played again each `every` px of its way; and what puffs from under it.
@export var dust_cue: StringName = &""
@export var puff_cue: StringName = &""
@export var every: float = 18.0
## The same while it burns (empty: as without).
@export var hot_dust_cue: StringName = &""
@export var hot_puff_cue: StringName = &""

## How far it burns now (0 to 1).
var heat: float = 0.0
## How often it came down on the floor so far.
var slams: int = 0
## Through a phase change it pounds the floor: every loose thing in the room feels it, near or far.
var pounding: bool = false
## Seconds of the look's clock since it came down last.
var since: float = QUIET

## The ones in play, in the order they came.
static var sweeping: Array[BodySweep] = []


func _enter_tree() -> void:
	sweeping.append(self)


func _exit_tree() -> void:
	sweeping.erase(self)


func came_down() -> void:
	slams += 1
	since = 0.0


## What a loose thing at `at` feels of the ones in play: how high it hops (0 to 1) and how far it tips
## (radians).
static func stirred_at(at: Vector2) -> Vector2:
	var most := Vector2.ZERO
	for one in sweeping:
		if one.since >= HOP:
			continue
		var felt: float = 1.0 if one.pounding else 1.0 - smoothstep(FELT * 0.4, FELT, one._drawn_at().distance_to(at))
		var high: float = felt * sin(one.since / HOP * PI)
		if high > most.x:
			most = Vector2(high, felt * TIPS * sin(one.since / HOP * TAU) * (1.0 if fposmod(at.x * 0.37 + at.y * 0.61, 2.0) < 1.0 else -1.0))
	return most


## Where it is drawn: its body's drawn place.
func _drawn_at() -> Vector2:
	var on: Actor = body()
	return BodyView.drawn_of(on if on != null else self)


## The body it is under (null: none).
func body() -> Actor:
	var above: Node = get_parent()
	while above != null and not above is Actor:
		above = above.get_parent()
	return above as Actor


## How far the one that burns the most does (0 to 1; 0 with none).
static func hottest() -> float:
	var most: float = 0.0
	for one in sweeping:
		most = maxf(most, one.heat)
	return most


func dust() -> StringName:
	return hot_dust_cue if heat > 0.5 and hot_dust_cue != &"" else dust_cue


func puff() -> StringName:
	return hot_puff_cue if heat > 0.5 and hot_puff_cue != &"" else puff_cue
