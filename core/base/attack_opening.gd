class_name AttackOpening
extends Resource
## What a body is open for after an attack (`AttackPlan.opening`): it stands where it is for a while, does nothing, and
## each hit counts for more. How a boss that bows for applause, or stumbles over its own throw, can be got at.

## The gesture it does meanwhile (`BodyGesture.cue`), its wind-up as long as this lasts.
@export var cue: StringName = &""
## Seconds it lasts, and what each hit takes from it then, in shares of its damage.
@export_range(0.1, 10.0) var seconds: float = 1.5
@export_range(1.0, 4.0) var takes: float = 1.0
## It is open only if the attack's own move ended at something hard (a wall, a pillar, any body that stands fast), and
## from that moment on: a run that sticks in what it struck. One that met nothing ends with its pause alone.
@export var at_wall: bool = false


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not (seconds > 0.0) or not is_finite(seconds) or not (takes >= 1.0) or not is_finite(takes):
		found.append("seconds %s (above 0), takes %s (1 or more)." % [seconds, takes])
	return found
