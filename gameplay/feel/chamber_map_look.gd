extends RefCounted
## A chamber run on the held Y map (docs/milestones/chamber-runs.md, CH3), which `party_map_view.gd`
## opens, frames and draws it in. The chambers stand a world apart and nothing can be gone back to, so
## the map shows no world: it shows the room the party is in, in its own shape, with **what waits behind
## each of its doors** as a symbol outside the wall the door is in (dim while the door is shut), and
## over it **the way the party came**: a line a level, a chamber's symbol each in its shadow, the last
## one, the party's, in full light and framed.
##
## Its room's doors are the world's as drawn (`chamber_door_looks.gd`), so they light on an open map as
## they light in the room. It keeps hold of them (`follow`): the party moving on forgets the world's at
## once, and a map still shutting on the old room goes on showing that room's.

const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const DoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const KindSymbolScript := preload("res://gameplay/feel/kind_symbol.gd")

## No chamber run.
const NONE: int = -1
## The kind whose room ends a level (the line after it is the next level's).
const BOSS: StringName = &"boss"
## The least room between two chambers, in world pixels (they stand far enough apart that only the
## party's and the next are laid: gameplay/run/README.md, "The chamber map").
const APART: float = 512.0
## Map pixels: round the room for its doors' symbols, from a chamber on the way to the next, from a
## level's line to the next, and between the lines and the room.
const MARGIN: int = 10
const STEP: int = 11
const LINE: int = 12
const GAP: int = 2
## How far a chamber behind's symbol goes from its base shade to its shadow.
const BEHIND: float = 0.35
## How far outside the lip a door's symbol's middle stands, in map pixels.
const DOOR_OUT: float = 7.0
const SIDE: int = RoomKind.SYMBOL_SIDE

## The room shown (NONE: no chamber run is on).
var room: int = NONE
## The way: each chamber's symbol and its shades, its line and its place on it.
var _symbols: Array[PackedByteArray] = []
var _shades: Array[PackedColorArray] = []
var _cells: Array[Vector2i] = []
var _lines: int = 0
var _across: int = 0
## The shown room's doors (`follow`).
var _doors: Array[DoorLooksScript.Door] = []
## Scratch: a door's symbol's shades as drawn.
var _drawn: PackedColorArray = PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK])
var _stone: PackedColorArray = Palette.shades_of(&"stone")


## True when the world laid (`pieces`, standing at `rects`) is a chamber run's: rooms with no bridge at
## all, each APART from the next (a biome's stand almost wall to wall, those only a rune joins too).
static func is_chambers(pieces: RoomHearingScript, rects: Array[Rect2]) -> bool:
	if pieces == null or rects.size() < 2:
		return false
	for place in rects.size():
		if pieces.is_walkway(place) or (place > 0 and rects[place].grow(APART).intersects(rects[place - 1])):
			return false
	return true


## The rooms `entered` (in the order they were, the last the one the party is in) shown from now on.
func show_way(entered: PackedInt32Array, pieces: RoomHearingScript) -> void:
	_symbols.clear()
	_shades.clear()
	_cells.clear()
	_doors.clear()
	_across = 0
	room = entered[entered.size() - 1] if not entered.is_empty() else 0
	var at := Vector2i.ZERO
	for place: int in entered:
		var kind: RoomKind = pieces.kind_of(place)
		_symbols.append(kind.symbol_pixels() if kind != null else PackedByteArray())
		var full: PackedColorArray = KindSymbolScript.shades_of(kind)
		# What is behind keeps its shape a shade down.
		_shades.append(full if place == room else PackedColorArray([full[0], full[0], full[1].lerp(full[0], BEHIND)]))
		_cells.append(at)
		_across = maxi(_across, at.x + 1)
		at = Vector2i(0, at.y + 1) if kind != null and kind.id == BOSS else at + Vector2i(1, 0)
	_lines = _cells[_cells.size() - 1].y + 1 if not _cells.is_empty() else 0


func forget() -> void:
	room = NONE
	_doors.clear()


## The doors told now (`now`) are drawn from here on, if they are those of the shown room, which stands at
## `rect`; while there are none, or another room's, the ones it has stay.
func follow(now: Array[DoorLooksScript.Door], rect: Rect2) -> void:
	if not now.is_empty() and now != _doors and rect.has_point(now[0].area.get_center()):
		_doors.assign(now)


## The doors drawn (for tests).
func doors() -> Array[DoorLooksScript.Door]:
	return _doors


## The part of the world the map covers, for the room's rectangle `rect` at `cell` world pixels a map
## pixel: the room with its doors' symbols round it, and the lines over it.
func area_of(rect: Rect2, cell: float) -> Rect2:
	var out: Rect2 = rect.grow(MARGIN * cell)
	var short: float = float(_across * STEP + GAP) * cell - out.size.x
	if short > 0.0:
		var side: float = ceilf(short * 0.5 / cell) * cell
		out = out.grow_individual(side, 0.0, side, 0.0)
	return out.grow_individual(0.0, float(_lines * LINE + GAP) * cell, 0.0, 0.0)


## How many chambers the way holds, and the line and place of the `n`th (for tests).
func way_length() -> int:
	return _cells.size()


func cell_of(n: int) -> Vector2i:
	return _cells[n]


## Where door `door`'s symbol's middle stands (world pixels).
static func door_point(door: DoorLooksScript.Door, cell: float) -> Vector2:
	return door.area.get_center() + door.way * (absf(door.area.size.dot(door.way)) * 0.5 + DOOR_OUT * cell)


## Draw the way and the doors on `canvas`: the map's corner (world point `corner`) at `origin`, `wide`
## map pixels across, at `scale`, `cell` world pixels a map pixel.
func draw(canvas: CanvasItem, origin: Vector2, corner: Vector2, wide: int, scale: int, cell: float) -> void:
	var half := Vector2.ONE * float(SIDE * scale / 2)
	for n in _cells.size():
		var line: int = _cells[n].y
		var long: int = 0
		for other: Vector2i in _cells:
			if other.y == line:
				long += 1
		var left: int = (wide - long * STEP) / 2 + _cells[n].x * STEP
		var at: Vector2 = origin + Vector2(left + (STEP - SIDE) / 2, line * LINE + (LINE - SIDE) / 2) * scale
		if _cells[n].x > 0:
			# The step from the one before it.
			canvas.draw_rect(Rect2(at + Vector2(-(STEP - SIDE) + 1, SIDE / 2) * scale, Vector2(STEP - SIDE - 2, 1) * scale), _stone[1])
		if n == _cells.size() - 1:
			var frame := Rect2(at, Vector2.ONE * SIDE * scale).grow(2.0 * scale)
			canvas.draw_rect(frame, _stone[2])
			canvas.draw_rect(frame.grow(-1.0), Palette.OUTLINE)
		KindSymbolScript.draw(canvas, _symbols[n], _shades[n], at, SIDE, scale)
	for door: DoorLooksScript.Door in _doors:
		var middle: Vector2 = origin + ((door_point(door, cell) - corner) / cell).floor() * scale
		# The way out to it, from the lip.
		var wall: Vector2 = middle - door.way * (DOOR_OUT - 1.0) * scale
		var near: Vector2 = middle - door.way * (float(SIDE) * 0.5 + 0.5) * scale
		var across := Vector2(absf(door.way.y), absf(door.way.x)) * scale
		canvas.draw_rect(Rect2(wall.min(near) - across, (wall - near).abs() + across * 2.0), _stone[0].lerp(door.shades[1], door.light))
		_drawn[0] = door.shades[0]
		_drawn[1] = door.shades[0].lerp(door.shades[1], door.light)
		_drawn[2] = door.shades[1].lerp(door.shades[2], door.light)
		KindSymbolScript.draw(canvas, door.symbol, _drawn, middle - half, SIDE, scale)
