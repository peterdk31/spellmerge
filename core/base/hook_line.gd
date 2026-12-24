class_name HookLine
extends Resource
## What the lash of an attack does to what it strikes first (`AttackPlan.hooks`; docs/milestones/mini-bosses.md,
## the Fishing Rod): it hooks it. Somebody hooked is towed all the way in; something that cannot move holds the
## hook, and whoever cast it is dazed. A lash that strikes nothing, or a wall, comes back. The body's `Hooks`
## carries it out.

## Seconds from the bite to the tow: the line is drawn taut first.
@export_range(0.0, 1.0) var bite: float = 0.15
## How fast it tows (px/s), and how near its caster's feet it lets go (px).
@export_range(1.0, 1000.0) var tow_speed: float = 300.0
@export_range(8.0, 200.0) var lets_go: float = 34.0
## The most seconds it tows.
@export_range(0.1, 5.0) var longest: float = 1.4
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
	if not (tow_speed > 0.0) or not (longest > 0.0) or bite < 0.0 or not (lets_go > 0.0):
		found.append("bite %s (0 or more), tow_speed %s, longest %s, lets_go %s (above 0)." % [bite, tow_speed, longest, lets_go])
	if stuck_seconds < 0.0 or stuck_takes < 1.0:
		found.append("stuck_seconds %s (0 or more), stuck_takes %s (1 or more)." % [stuck_seconds, stuck_takes])
	return found
