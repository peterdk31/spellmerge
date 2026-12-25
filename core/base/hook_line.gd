class_name HookLine
extends Resource
## What the lash of an attack does to what it strikes first (`AttackPlan.hooks`; docs/milestones/mini-bosses.md,
## the Fishing Rod): it hooks it. Somebody hooked comes in by the lash's own Reel card, for as long as that draws
## them; something that cannot move holds the hook, and whoever cast it is dazed. A lash that strikes nothing, or a wall, comes back. The body's `Hooks`
## carries it out.

## Seconds its caster is dazed with the hook stuck, and what each hit takes from it then (`Combat.daze`).
@export_range(0.0, 10.0) var stuck_seconds: float = 2.5
@export_range(1.0, 4.0) var stuck_takes: float = 1.0
## The moments (content/cues): it bites somebody, it sticks, it lands with nothing on it, it comes loose.
@export var bite_cue: StringName = &""
@export var stuck_cue: StringName = &""
@export var miss_cue: StringName = &""
@export var loose_cue: StringName = &""


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if stuck_seconds < 0.0 or stuck_takes < 1.0:
		found.append("stuck_seconds %s (0 or more), stuck_takes %s (1 or more)." % [stuck_seconds, stuck_takes])
	return found
