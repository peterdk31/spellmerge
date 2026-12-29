class_name StaffPlant
extends Resource
## How a body plants its staff on the floor for an attack (`AttackPlan.plants`): where its foot stands, and the
## line its casts begin along. Its rings then grow out of one point on the floor that everybody can see, and are the
## same each time: the line is fixed, and the count its rings turn by (`StaffBase.ring_turn`) starts anew.

## Where the staff's foot stands, from the body's feet (px).
@export var foot: Vector2 = Vector2.ZERO
## The line its casts begin along, in degrees clockwise from pointing right.
@export_range(-360.0, 360.0) var degrees: float = 0.0
## Marks of the attack's staffs that stand elsewhere in the room than at the foot, one a staff in their order, by turns:
## x and y a share of the room (0 to 1 each way), z the degrees its line is turned by. Empty: they all stand at the foot.
## So a pattern comes from a corner, or closes in from two walls, and nowhere in the room is out of its way.
@export var marks: PackedVector3Array = PackedVector3Array()
## How fast that line turns meanwhile, in degrees a second clockwise (below 0 the other way): what is held on, a beam,
## goes round with it.
@export_range(-360.0, 360.0) var turns: float = 0.0
## Seconds in which that turning goes over into the other way and back again, evenly, as a vane in a wind that shifts:
## `turns` is then its fastest (0: it turns on the same way).
@export_range(0.0, 60.0) var veers: float = 0.0

## Its staffs do not stand still but go round the room's lights, a cast from each (null: they stand). In a room without
## lights they stand where they would else.
@export var rounds: LightRound = null
## They stand behind whom the body aims at instead, at the room's far edge, their lines back at the body (null: they do
## not). With several players, behind one after another.
@export var beyond: StaffBeyond = null


## Whether its staffs move on between their casts (`AIStands.step`).
func moves_on() -> bool:
	return rounds != null or beyond != null


## The line its casts begin along.
func way() -> Vector2:
	return DMath.rotated(Vector2.RIGHT, deg_to_rad(degrees))


## Where the attack's staff number `number` stands, for a body at `feet`, `scaled` times its size, in the room `room`.
func place_of(number: int, feet: Vector2, scaled: float, room: Rect2) -> Vector2:
	if marks.is_empty() or not room.has_area():
		return feet + foot * scaled
	var mark: Vector3 = marks[number % marks.size()]
	return room.position + Vector2(mark.x, mark.y) * room.size


## The angle of its line (radians).
func angle_of(number: int) -> float:
	return deg_to_rad(degrees + (marks[number % marks.size()].z if not marks.is_empty() else 0.0))


## The share of its fastest turning (`turns`) a line that veers in `there_and_back` seconds has once it has stood for
## `age` (below 0: the other way).
static func turning(age: float, there_and_back: float) -> float:
	return DMath.cos(TAU * age / there_and_back) if there_and_back > 0.0 else 1.0


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not is_finite(veers) or veers < 0.0 or (veers > 0.0 and turns == 0.0):
		found.append("veers %s; 0 or more, and only for a line that turns (turns)." % veers)
	if rounds != null:
		for line: String in rounds.problems():
			found.append("rounds: %s" % line)
		if turns != 0.0 or not marks.is_empty():
			found.append("its staffs go round the lights (rounds), so neither turns nor marks say anything.")
	if beyond != null:
		for line: String in beyond.problems():
			found.append("beyond: %s" % line)
		if turns != 0.0 or not marks.is_empty() or rounds != null:
			found.append("its staffs stand beyond the target (beyond), so neither turns, marks nor rounds say anything.")
	if not foot.is_finite() or not is_finite(degrees) or not is_finite(turns):
		found.append("foot %s, degrees %s, turns %s; all need numbers." % [foot, degrees, turns])
	for mark: Vector3 in marks:
		if not mark.is_finite() or not Rect2(0.0, 0.0, 1.0, 1.0).has_point(Vector2(mark.x, mark.y)):
			found.append("mark %s; x and y are shares of the room, 0 to 1." % mark)
	return found
