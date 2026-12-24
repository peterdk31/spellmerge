class_name BurrowMove
extends FadeMove
## Going under the ground at one prop and coming up at another (`AttackPlan.burrows`; docs/milestones/mini-bosses.md,
## the Spade's graves): a `FadeMove` nobody steers. The doors are the props its body dug (`Digs`) that are in the
## state `door`. While it is under, one is drawn; the ground there shakes for `warns` seconds, then it is up. A door shut
## meanwhile is changed for another, warned of as long. With none left it is stuck: it comes up where it is, dazed.

## The state a dug prop is a door in.
@export var door: StringName = &""
## How many doors there are at least as it goes under, so there is another to come up at.
@export_range(1, 8) var least_doors: int = 2
## Where it goes under and comes up, from the prop's feet (px).
@export var beside: Vector2 = Vector2.ZERO
## Seconds the ground shakes where it comes up.
@export_range(0.1, 5.0) var warns: float = 0.9
## Seconds it is dazed with no door left, and what each hit takes from it then (`Combat.daze`).
@export_range(0.0, 10.0) var stuck_seconds: float = 3.0
@export_range(1.0, 4.0) var stuck_takes: float = 1.0
## The moments (content/cues) as the ground starts to shake, and as it comes up stuck (none: nothing).
@export var warn_cue: StringName = &""
@export var stuck_cue: StringName = &""
## The palette's material the earth is of where it comes up (`Palette.shades_of`; none: the floor's own).
@export var earth: StringName = &""


func problems() -> PackedStringArray:
	var found: PackedStringArray = super.problems()
	if door == &"":
		found.append("it names no state that is a door.")
	if not is_finite(warns) or warns > glow_seconds:
		found.append("it warns for %s s, but is under for %s." % [warns, glow_seconds])
	if earth != &"" and not Palette.has(earth):
		found.append("its earth '%s' is no material of the palette." % earth)
	return found
