class_name FrontWear
extends Resource
## How what a body carries before it wears out and breaks (`FrontGuard.wears`, gameplay/actor; the owner, 2026-12-29, of
## the Castaway's parasol): it has a health of its own, spent by the damage that what it stops would have done. It is
## seen to wear in stages; spent, it breaks, its body is dazed, and then brings a new one up.

## Its health, in shares of its body's most health (which counts the players already).
@export_range(0.01, 2.0, 0.01) var health_share: float = 0.15
## The shares of it left at which it is one stage more worn, falling.
@export var stages: PackedFloat32Array = PackedFloat32Array([0.66, 0.33])
## Seconds its body is dazed as it breaks, and how many times over each hit counts then (`Combat.daze`).
@export_range(0.0, 10.0) var daze_seconds: float = 3.5
@export_range(1.0, 4.0) var daze_takes: float = 1.0
## Seconds the new one takes to come up once the daze is over; it stops nothing until then.
@export_range(0.0, 10.0) var raise_seconds: float = 1.2
## The moments (content/cues; empty: none): a stage more worn, broken, a new one coming, and taken for good by a phase.
@export var wear_cue: StringName = &""
@export var break_cue: StringName = &""
@export var raise_cue: StringName = &""
@export var gone_cue: StringName = &""


## How many stages worn one is with the share `left` of its health.
func stage_at(left: float) -> int:
	var stage: int = 0
	while stage < stages.size() and left <= stages[stage]:
		stage += 1
	return stage


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not (health_share > 0.0) or not is_finite(health_share):
		found.append("health_share %s; above 0." % health_share)
	for at in stages.size():
		if not (stages[at] > 0.0 and stages[at] < (stages[at - 1] if at > 0 else 1.0)):
			found.append("stages %s; falling, between 1 and 0." % [stages])
			break
	if not (daze_seconds >= 0.0) or not (daze_takes >= 1.0) or not (raise_seconds >= 0.0):
		found.append("daze_seconds %s, raise_seconds %s (0 or more), daze_takes %s (1 or more)." % [daze_seconds, raise_seconds, daze_takes])
	return found
