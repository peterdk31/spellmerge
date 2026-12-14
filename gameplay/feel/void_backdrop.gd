extends Node2D
## The void between a biome's slabs (the owner, 2026-11-19: "the crypt's background around the rooms
## is black"): a rectangle of pure black under everything else in the world, over the biome's bounds
## and far past them (GROW), so whatever no room, bridge or look covers shows the void, in every view
## of a split screen alike (they share the world). Its sparse drifting motes are the spectacle's
## (`Spectacle.void_air`). Outside a biome (a world with no places: the hub, a single room) it draws
## nothing and the world is as before. Nothing of a room nobody has entered is drawn (`unseen_dark.gd`'s
## mask), so this black shows there and the void's motes drift over it too (`Spectacle.void_pool`):
## the room is one with the void until it is lit.
##
## A child of Feel, top level (world space), at the lowest z there is. Nothing is allocated in a frame.
## View only.
##
## **Drawn as the clear** (the drawing audit of 2026-12-14): while it shows, the black is the
## pictures' clear colour (`RenderingServer.set_default_clear_color`), not a rect: every viewport
## clears its picture anyway, so a black rect under everything was one more draw and a whole picture
## of pixels written again for the same look. The clear is the project's again as soon as no backdrop
## shows (left the biome, hidden, freed). Past GROW the picture was the project's clear before; no
## picture reaches there, so nothing drawn changes. `rect()` stays what the black covers.

## Pure black: the void, and the dark of a room's reveal and of the floors reaching into an unseen room.
const COLOUR := Color(0.0, 0.0, 0.0, 1.0)
## Under everything in the world.
const Z: int = RenderingServer.CANVAS_ITEM_Z_MIN
## How far past the biome's bounds it reaches (pixels): past any picture's edge at the widest zoom.
const GROW: float = 2048.0

## The rectangle drawn (none: nothing).
var _rect: Rect2 = Rect2()
## Whether this backdrop holds the clear black now.
var _clearing: bool = false
## How many backdrops hold the clear black (one Feel in the game; tests may make more), and the clear
## colour before the first: put back as the last lets go.
static var _holders: int = 0
static var _clear_before: Color = Color.BLACK


func _ready() -> void:
	top_level = true
	z_index = Z


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_hold_clear(_rect.has_area() and is_visible_in_tree())
	elif what == NOTIFICATION_EXIT_TREE:
		_hold_clear(false)


## Once a frame: black over `bounds` (the biome's, `ProjectileManager.bounds`) grown by GROW while
## `grid` has places (a biome), else nothing.
func step(grid: RoomGrid, bounds: Rect2) -> void:
	var want: Rect2 = bounds.grow(GROW) if grid != null and grid.places() > 0 and bounds.has_area() else Rect2()
	if want != _rect:
		_rect = want
	_hold_clear(_rect.has_area() and is_visible_in_tree())


## The rectangle it draws now (empty: none; for tests).
func rect() -> Rect2:
	return _rect


## Whether the pictures clear to the void's black now (for tests).
func holds_clear() -> bool:
	return _clearing


## Takes the clear black (`on`) or lets it go, putting back the clear before once no backdrop holds it.
func _hold_clear(on: bool) -> void:
	if on == _clearing:
		return
	_clearing = on
	if on:
		if _holders == 0:
			_clear_before = RenderingServer.get_default_clear_color()
			RenderingServer.set_default_clear_color(COLOUR)
		_holders += 1
	else:
		_holders = maxi(_holders - 1, 0)
		if _holders == 0:
			RenderingServer.set_default_clear_color(_clear_before)
