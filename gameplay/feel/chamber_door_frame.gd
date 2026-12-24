extends Node2D
## The stone frame of one of a chamber run's doors (docs/milestones/chamber-runs.md, CH3), as
## `chamber_door_looks.gd` has it stand: its posts and lintel, and the doorway between them, dark, then
## filled from the threshold up with the light of the room behind it (`show_light`).
##
## **Who is over whom:** it stands among the bodies of the world (`y_sort_enabled`), sorted by where it
## stands, its place (`stand_of`). A body before it is over it, one behind it under it:
## - a door up stands on the lip: everybody on the floor is before it;
## - a door at a side is seen from its front though one goes through it sideways: who is in its doorway
##   or before it is over it, who stands farther up than its lintel is behind it;
## - a door down hangs from the lip, its lintel at the floor's edge: everybody on the floor is behind it,
##   and it covers no more of them than their feet.
##
## View only: nothing in the game reads it.

## How wide and tall it stands, its posts' width and how far a door at a side stands in over the lip, in
## pixels. (A door up has its foot on the lip, a door down its lintel.)
const FRAME: Vector2 = Vector2(48.0, 52.0)
const POST: float = 6.0
const IN: float = 12.0

var _box: Rect2 = Rect2()
var _light: float = 0.0
var _shades: PackedColorArray = PackedColorArray()
var _stone: PackedColorArray = Palette.shades_of(&"stone")


## The frame's box: standing upright on the lip, whichever way the door leads.
static func box_of(area: Rect2, way: Vector2) -> Rect2:
	var lip: Vector2 = area.get_center() + way * absf(area.size.dot(way)) * 0.5
	var over: float = IN if way.y == 0.0 else 0.0
	return Rect2(lip + way * (absf(FRAME.dot(way)) * 0.5 - over) - FRAME * 0.5, FRAME)


## The middle of a door's doorway, where its sign hangs.
static func doorway_of(area: Rect2, way: Vector2) -> Vector2:
	return box_of(area, way).get_center() + Vector2(0.0, POST * 0.5)


## Where it stands: the place it is sorted by among the bodies (the class doc).
static func stand_of(area: Rect2, way: Vector2) -> Vector2:
	var box: Rect2 = box_of(area, way)
	if way.y > 0.0:
		return Vector2(box.get_center().x, box.end.y)
	if way.y < 0.0:
		# A pixel up, so a body right on the lip is before it.
		return Vector2(box.get_center().x, box.end.y - 1.0)
	return Vector2(box.get_center().x, box.position.y)


## The frame of the door whose voting floor is `area` and which leads `way`, its light in `shades`.
func stand(area: Rect2, way: Vector2, shades: PackedColorArray) -> void:
	position = stand_of(area, way)
	_box = box_of(area, way)
	_box.position -= position
	_shades = shades


## Drawn lit so far (0 dark to 1).
func show_light(light: float) -> void:
	_light = light
	queue_redraw()


func _draw() -> void:
	if _shades.size() < 3:
		return
	var box: Rect2 = _box
	var cap := Rect2(box.position - Vector2(3.0, 0.0), Vector2(box.size.x + 6.0, POST + 2.0))
	draw_rect(box.grow(1.0), Palette.OUTLINE)
	draw_rect(cap.grow(1.0), Palette.OUTLINE)
	draw_rect(box, _stone[1])
	# Its posts' lit edges (upper left) and their joints.
	draw_rect(Rect2(box.position, Vector2(1.0, box.size.y)), _stone[2])
	draw_rect(Rect2(box.end.x - POST, box.position.y, 1.0, box.size.y), _stone[2])
	for joint in 2:
		var y: float = box.position.y + 21.0 + 15.0 * float(joint)
		draw_rect(Rect2(box.position.x, y, POST, 1.0), _stone[0])
		draw_rect(Rect2(box.end.x - POST, y, POST, 1.0), _stone[0])
	var inside := Rect2(box.position + Vector2(POST, POST), box.size - Vector2(POST * 2.0, POST))
	draw_rect(inside, Palette.OUTLINE)
	var tall: float = roundf(inside.size.y * _light)
	if tall > 0.0:
		var glow := Rect2(inside.position + Vector2(0.0, inside.size.y - tall), Vector2(inside.size.x, tall))
		draw_rect(glow, _shades[0])
		draw_rect(Rect2(glow.position, Vector2(glow.size.x, 1.0)), _shades[1])
	# The lintel over it, its keystone in the light of what waits behind.
	draw_rect(cap, _stone[1])
	draw_rect(Rect2(cap.position, Vector2(cap.size.x, 1.0)), _stone[2])
	draw_rect(Rect2(cap.position.x, cap.end.y - 1.0, cap.size.x, 1.0), _stone[0])
	var key := Rect2(box.get_center().x - 4.0, cap.position.y - 1.0, 8.0, cap.size.y + 2.0)
	draw_rect(key.grow(1.0), Palette.OUTLINE)
	draw_rect(key, _stone[0].lerp(_shades[1], _light))
	draw_rect(Rect2(key.position, Vector2(key.size.x, 1.0)), _stone[2].lerp(_shades[2], _light))
