class_name LightSnuff
extends Resource
## Putting out a light with a cap (`AttackPlan.snuffs`; docs/milestones/wizards-castle.md, the Snuffer): the body walks to
## the nearest thing in its room that shines and that `element` puts out (`PropBase.put_out_by`), stands beside it and
## lowers its cap over the flame. As the cap is down the light is out, and until it is lifted off again the body is bare:
## each hit on it counts for more (`Combat.open_guard`). Which props those are is their data; nothing here names one. The
## body's `Snuffing` carries it out.

## The most staffs its attack has (`AttackPlan.snuffs`): one while the cap is down, one as it is lifted.
const STAFFS: int = 2

## What it puts the light out as: one of the elements that do by the prop's own rows.
@export var element: StringName = &"void"
## Where it stands for it: so many px to the side of the light nearer to it, and so many below it.
@export var beside: Vector2 = Vector2(74.0, 10.0)
## Seconds its cap comes down for, stays down, and goes back for.
@export_range(0.1, 10.0) var lower_seconds: float = 0.8
@export_range(0.1, 10.0) var cover_seconds: float = 1.4
@export_range(0.1, 10.0) var raise_seconds: float = 0.6
## Seconds more its cap stays down while one player plays alone: a longer opening for a lone wizard.
@export_range(0.0, 5.0) var alone_adds: float = 0.0
## The last so many it put out it leaves alone though they are lit again, while any other shines: so it goes on round its
## room, and a stray shot at the one behind it does not hold it there.
@export_range(0, 12) var leaves: int = 0
## Once its whole room has been dark it puts none out till so many shine again: it is not dark twice running by its doing
## alone. 0: it goes on with the first lit.
@export_range(0, 12) var rekindled: int = 0
## What each hit takes from it while the cap is down, in shares of its damage.
@export_range(1.0, 4.0) var takes: float = 1.0
## The moments (content/cues): its cap comes off, it is down over the flame, it is lifted off again.
@export var lower_cue: StringName = &""
@export var cover_cue: StringName = &""
@export var raise_cue: StringName = &""


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if element == &"":
		found.append("it names no element.")
	for part: Array in [["lower_seconds", lower_seconds], ["cover_seconds", cover_seconds], ["raise_seconds", raise_seconds]]:
		if not is_finite(part[1]) or part[1] <= 0.0:
			found.append("%s is %s; above 0." % part)
	if not beside.is_finite() or beside.x <= 0.0:
		found.append("beside %s; so many px to a side, above 0." % beside)
	if not is_finite(alone_adds) or alone_adds < 0.0:
		found.append("alone_adds %s; 0 or more." % alone_adds)
	if leaves < 0:
		found.append("leaves %d; 0 or more." % leaves)
	if rekindled < 0:
		found.append("rekindled %d; 0 or more." % rekindled)
	if not is_finite(takes) or takes < 1.0:
		found.append("takes %s; 1 or more." % takes)
	return found
