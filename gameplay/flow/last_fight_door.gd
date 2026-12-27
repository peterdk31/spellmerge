class_name LastFightDoor
extends RefCounted
## The door into the run's last boss's fight while somebody follows that boss (`BiomeMap.last_foe`;
## docs/milestones/wizard-boss.md, "So nobody loses a win by surprise"): found, and told to the HUD as a wizard comes
## near, which says at it what the run is won by (`last_fight_door_shown`). In a world it is the way to the gate
## of the one boss still standing, until it opens: the doorway of the room before, as whoever steps on the bridge behind
## it is at the gate already, which opens then. In a chamber run it is the lit door that leads to the last room.
##
##     door.step(world, joins, gates, chambers, life, party)    # every tick of a run of rooms
##     door.forget()                                          # the map gone, or as it stands after a restore
##
## No state: all of it is read off the map, the rooms and the wizards, and kept only to tell what changed.

const EventsScript := preload("res://core/events/events.gd")

const NONE: int = -1
## How near its mouth a standing wizard is when it is told, in pixels; told until all are LEAVES further off.
const NEAR: float = 280.0
const LEAVES: float = 40.0
const DERIVED: Array[StringName] = [&"events", &"_told", &"_mouth"]

var events: EventsScript = null
## What the view was last told: whether the door is, and its mouth.
var _told: bool = false
var _mouth: Rect2 = Rect2()


func step(world: BiomeWorld, joins: WorldJoins, gates: GatherDoors, chambers: ChamberDoors, life: RoomLife, party: Array[Node2D]) -> void:
	var map: BiomeMap = world.map
	var mouth: Rect2 = Rect2()
	if map != null and map.last_foe != &"":
		mouth = _to_the_end(map as ChamberMap, chambers, life) if chambers.is_on() else _way_to_the_last(world, joins, gates, life)
	if mouth.has_area() and not _somebody_near(mouth, party):
		mouth = Rect2()
	var stands: bool = mouth.has_area()
	if stands == _told and (not stands or mouth == _mouth):
		return
	_told = stands
	_mouth = mouth
	_tell()


## Nothing is told any more; the next step says it again if it is so.
func forget() -> void:
	_told = false
	_mouth = Rect2()
	_tell()


func _tell() -> void:
	if events != null:
		# Under it, clear of the sign a chamber's door has.
		events.last_fight_door_shown.emit(_told, Vector2(_mouth.get_center().x, _mouth.end.y))


func _somebody_near(mouth: Rect2, party: Array[Node2D]) -> bool:
	var reach: float = NEAR + (LEAVES if _told else 0.0)
	var at: Vector2 = mouth.get_center()
	for wizard: Node2D in party:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null and actor.is_present() and actor.local_place().distance_squared_to(at) <= reach * reach:
			return true
	return false


## The doorway of the room before the last boss standing, whose gate is shut (no area: more than one stands, or it opened).
static func _way_to_the_last(world: BiomeWorld, joins: WorldJoins, gates: GatherDoors, life: RoomLife) -> Rect2:
	var room: int = joins.bosses.only_one_left(life)
	if room == NONE or gates.is_open(room):
		return Rect2()
	for door in gates.doors():
		if gates.door_rooms[door] == room:
			return world.mouth_rect(gates.door_bridges[door], 1 - gates.door_ends[door])
	return Rect2()


## The party's room's lit door to a room with no way on (no area: none).
static func _to_the_end(map: ChamberMap, chambers: ChamberDoors, life: RoomLife) -> Rect2:
	if not life.has(chambers.room, RoomLife.CLEARED):
		return Rect2()
	for door: int in chambers.doors_here():
		if map.is_end(map.door_to(door)):
			return chambers.zone_of(door)
	return Rect2()
