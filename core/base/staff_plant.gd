class_name StaffPlant
extends Resource
## How a body plants its staff on the floor for an attack (`AttackPlan.plants`): where its foot stands, and the
## line its casts begin along. Its rings then grow out of one point on the floor that everybody can see, and are the
## same each time: the line is fixed, and the count its rings turn by (`StaffBase.ring_turn`) starts anew.

## Where the staff's foot stands, from the body's feet (px).
@export var foot: Vector2 = Vector2.ZERO
## The line its casts begin along, in degrees clockwise from pointing right.
@export_range(-360.0, 360.0) var degrees: float = 0.0


## How fast that line turns meanwhile, in degrees a second clockwise (below 0 the other way): what is held on, a beam,
## goes round with it.
@export_range(-360.0, 360.0) var turns: float = 0.0


## The line its casts begin along.
func way() -> Vector2:
	return DMath.rotated(Vector2.RIGHT, deg_to_rad(degrees))


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not foot.is_finite() or not is_finite(degrees) or not is_finite(turns):
		found.append("foot %s, degrees %s, turns %s; all need numbers." % [foot, degrees, turns])
	return found
