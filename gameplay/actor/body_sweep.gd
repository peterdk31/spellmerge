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

## Half how wide it sweeps (world px): no wider than its moves strike (`Spells.carrier_pass`).
@export var half_width: float = 30.0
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

## The ones in play, in the order they came.
static var sweeping: Array[BodySweep] = []


func _enter_tree() -> void:
	sweeping.append(self)


func _exit_tree() -> void:
	sweeping.erase(self)


func came_down() -> void:
	slams += 1


func dust() -> StringName:
	return hot_dust_cue if heat > 0.5 and hot_dust_cue != &"" else dust_cue


func puff() -> StringName:
	return hot_puff_cue if heat > 0.5 and hot_puff_cue != &"" else puff_cue
