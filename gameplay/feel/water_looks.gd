extends Node2D
## Still water, its ice and lightning along it, as the view draws them (open-world OW5,
## docs/milestones/open-world.md, "Still water"). It reads the room grid's view (`RoomGridView`:
## `water_layer`, laid with the room, and `water_look`, each cell's ice as the grid has it) and hears
## the arcs (`water_arced`); nothing in the game reads it.
##
## **The water** is a sheet over the floor, cell by cell (`RoomGrid.WALL_CELL`), in the palette's
## water: its deep shade with a lighter rim where it meets dry ground, and slow ripples of its middle
## shade drifting across (smooth: sub-pixel drift is allowed, docs/STYLE.md "Smooth").
## **Freezing** (`RoomWater.LOOK_FREEZING`, FREEZE_FRAMES stepped frames, from the touch outward as
## the grid freezes it): crystals spread from the cell's corners in the palette's ice until the sheet
## is ice. **Ice**: the ice's middle shade with its light streaks and a pale rim. **Melting** (MELT_FRAMES
## frames): the ice breaks into floes that shrink back into water. Each stage ends where the next
## begins, as the grid's stepped frames say.
## **An arc** (`water_arced`): sparks in the palette's spark, revealed cell by cell in the order it ran
## over ARC_FRAMES stepped frames, then dimming out over FADE_FRAMES.
##
## A child of Feel, top level (world space), under the bodies, its arcs over the spell light (ARC_Z);
## stepped by Feel's view (`feel_view.gd`). Allocates nothing a frame once warm.

const EventsScript := preload("res://core/events/events.gd")

## Over the floor (RoomBase.FLOOR_Z) and under the bodies (0).
const Z: int = -1
const CELL: float = RoomGrid.WALL_CELL
## A freezing or melting cell's blend: of SHARES + 1 stages, water at 0 and ice at SHARES (a frame a
## stage between; RoomWater's frames are 3 each way).
const SHARES: int = 4
## The ripples: how fast they drift (pixels a second) and how far apart (pixels).
const RIPPLE_SPEED: float = 3.0
const RIPPLE_GAP: float = 13.0
## An arc's stepped frames: revealed over ARC_FRAMES at ARC_FPS, then fading over FADE_FRAMES.
const ARC_FPS: float = 20.0
const ARC_FRAMES: int = 4
const FADE_FRAMES: int = 4
## The most arcs drawn at once (more: the oldest gives way).
const ARCS_MOST: int = 8
## The arcs' z: over the spell light (`Spectacle.LIGHT_Z`, 15), so a spark is as bright as it is
## drawn, as the motes and flashes are.
const ARC_Z: int = 16

var water: PackedColorArray = Palette.shades_of(&"water")
var ice: PackedColorArray = Palette.shades_of(&"ice")
var spark: PackedColorArray = Palette.shades_of(&"spark")

## The grid's view as last stepped (null: no grid), and the water cells laid in it (rebuilt as the
## layer is laid anew, `RoomGridView.water_layings`, or its corner moves).
var _view: RoomGridView = null
var _cells: PackedInt32Array = PackedInt32Array()
var _laid_count: int = -1
var _laid_layings: int = -1
var _laid_origin: Vector2 = Vector2.INF
var _columns: int = 1
var _origin: Vector2 = Vector2.ZERO
var _time: float = 0.0
## The arcs: each one's points (the cells' middles, in the order it ran) and its age in seconds.
var _arc_points: Array[PackedVector2Array] = []
var _arc_age: PackedFloat32Array = PackedFloat32Array()
## Where the arcs are drawn (a child at ARC_Z).
var _arc_layer: Node2D = null


func _ready() -> void:
	top_level = true
	z_index = Z
	_arc_layer = Node2D.new()
	_arc_layer.name = "Arcs"
	_arc_layer.z_as_relative = false
	_arc_layer.z_index = ARC_Z
	add_child(_arc_layer)
	_arc_layer.draw.connect(_draw_arcs)


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.water_arced, _on_water_arced)


## One drawn frame on `grid` (null: nothing to draw), `delta` seconds on.
func step(delta: float, grid: RoomGrid) -> void:
	_time += delta
	for at in _arc_age.size():
		_arc_age[at] += delta
	while not _arc_age.is_empty() and arc_frame(_arc_age[0]) >= ARC_FRAMES + FADE_FRAMES:
		_arc_age.remove_at(0)
		_arc_points.remove_at(0)
	_view = grid.view if grid != null else null
	var count: int = _view.water_count() if _view != null else 0
	var layings: int = _view.water_layings() if _view != null else -1
	if count != _laid_count or layings != _laid_layings or (_view != null and _view.origin() != _laid_origin):
		_laid_layings = layings
		_lay(count)
	visible = not _cells.is_empty() or not _arc_age.is_empty()
	if visible:
		queue_redraw()
		if _arc_layer != null:
			_arc_layer.queue_redraw()


## How many water cells it draws, and arcs (tests).
func cells() -> int:
	return _cells.size()


func arcs() -> int:
	return _arc_age.size()


## The stepped frame of an arc `age` seconds old (0 to ARC_FRAMES + FADE_FRAMES - 1 while drawn).
static func arc_frame(age: float) -> int:
	return floori(age * ARC_FPS)


## The water cells laid (a new room or biome, `count` of them).
func _lay(count: int) -> void:
	_laid_count = count
	_cells.clear()
	if _view == null or count == 0:
		_laid_origin = Vector2.INF
		return
	_laid_origin = _view.origin()
	_origin = _laid_origin
	_columns = _view.columns()
	# A run search, not a pass of every cell: a world's layer is millions of cells, its water few.
	var layer: PackedByteArray = _view.water_layer()
	var cell: int = layer.find(1)
	while cell >= 0:
		_cells.append(cell)
		cell = layer.find(1, cell + 1)


func _on_water_arced(_caster: int, points: PackedVector2Array) -> void:
	if points.is_empty():
		return
	if _arc_age.size() >= ARCS_MOST:
		_arc_age.remove_at(0)
		_arc_points.remove_at(0)
	_arc_points.append(points.duplicate())
	_arc_age.append(0.0)
	visible = true


func _draw() -> void:
	if _view != null:
		_draw_water()


func _draw_arcs() -> void:
	for at in _arc_age.size():
		_draw_arc(_arc_points[at], arc_frame(_arc_age[at]))


func _draw_water() -> void:
	var shown: Rect2 = _shown_rect()
	for cell in _cells:
		var corner: Vector2 = _origin + Vector2(cell % _columns, cell / _columns) * CELL
		if not shown.intersects(Rect2(corner, Vector2(CELL, CELL))):
			continue
		var look: int = _view.water_look(cell)
		if look == RoomWater.NOT_WATER:
			continue
		_draw_cell(cell, corner, look)


## The part of the world on screen (all of it outside a viewport: tests).
func _shown_rect() -> Rect2:
	if not is_inside_tree():
		return Rect2(-1.0e9, -1.0e9, 2.0e9, 2.0e9)
	return get_canvas_transform().affine_inverse() * get_viewport_rect()


## One cell in its look; its rim on the sides where the next cell is no water. Freezing and melting
## are blends of the two sheets in stepped frames: specks of the one look on the other, more each frame
## (where in a cell by the cell's own number, so the sheet never shows a grid).
func _draw_cell(cell: int, corner: Vector2, look: int) -> void:
	var box := Rect2(corner, Vector2(CELL, CELL))
	var ice_share: int = 0
	if look == RoomWater.LOOK_WATER:
		ice_share = 0
	elif look < RoomWater.LOOK_ICE:
		ice_share = look - RoomWater.LOOK_FREEZING + 1
	elif look == RoomWater.LOOK_ICE:
		ice_share = SHARES
	else:
		ice_share = RoomWater.MELT_FRAMES - (look - RoomWater.LOOK_MELTING)
	if ice_share >= SHARES:
		draw_rect(box, ice[1])
		# A light streak every few cells, on the diagonal, so the sheet reads as one.
		if ((cell % _columns) + (cell / _columns)) % 3 == 0:
			draw_rect(Rect2(corner + Vector2(1.0, 5.0), Vector2(3.0, 1.0)), ice[2])
			draw_rect(Rect2(corner + Vector2(4.0, 4.0), Vector2(2.0, 1.0)), ice[2])
		_draw_rim(cell, corner, ice[2])
		return
	draw_rect(box, water[1] if ice_share == 0 else water[1].lerp(ice[1], float(ice_share) / float(SHARES + 1)))
	if ice_share == 0:
		_draw_ripple(corner)
	else:
		# Crystals: `ice_share` of the cell's four quarters, picked by its number, then a light fleck.
		var turn: int = (cell * 7) % 4
		for q in ice_share:
			var quarter: int = (turn + q) % 4
			draw_rect(Rect2(corner + Vector2(float(quarter % 2), float(quarter / 2)) * CELL * 0.5, Vector2(CELL * 0.5, CELL * 0.5)), ice[1])
		draw_rect(Rect2(corner + Vector2(float(turn % 2) * 4.0 + 1.0, float(turn / 2) * 4.0 + 1.0), Vector2(2.0, 1.0)), ice[2])
	_draw_rim(cell, corner, water[2] if ice_share == 0 else ice[2])


## A ripple's line across `corner`'s cell where one drifts through it.
func _draw_ripple(corner: Vector2) -> void:
	var phase: float = fposmod(corner.x + corner.y * 0.5 + _time * RIPPLE_SPEED, RIPPLE_GAP)
	if phase < CELL:
		draw_rect(Rect2(corner + Vector2(phase, 3.0), Vector2(minf(3.0, CELL - phase), 1.0)), water[2])


## A pixel's rim on each side of `cell` the next cell of which is no water.
func _draw_rim(cell: int, corner: Vector2, colour: Color) -> void:
	var layer: PackedByteArray = _view.water_layer()
	var x: int = cell % _columns
	if cell - _columns < 0 or layer[cell - _columns] == 0:
		draw_rect(Rect2(corner, Vector2(CELL, 1.0)), colour)
	if cell + _columns >= layer.size() or layer[cell + _columns] == 0:
		draw_rect(Rect2(corner + Vector2(0.0, CELL - 1.0), Vector2(CELL, 1.0)), water[0].darkened(0.3))
	if x == 0 or layer[cell - 1] == 0:
		draw_rect(Rect2(corner, Vector2(1.0, CELL)), colour)
	if x == _columns - 1 or layer[cell + 1] == 0:
		draw_rect(Rect2(corner + Vector2(CELL - 1.0, 0.0), Vector2(1.0, CELL)), colour)


## An arc's sparks at its stepped `frame`: the share of its cells reached so far, each a small zigzag,
## dimming through its fade.
func _draw_arc(points: PackedVector2Array, frame: int) -> void:
	var reached: int = points.size() if frame >= ARC_FRAMES else ceili(float(points.size()) * float(frame + 1) / float(ARC_FRAMES))
	var fade: int = maxi(frame - ARC_FRAMES + 1, 0)
	var colour: Color = spark[2] if fade == 0 else spark[maxi(2 - fade, 0)]
	colour.a = 1.0 - float(fade) / float(FADE_FRAMES + 1)
	for n in mini(reached, points.size()):
		var at: Vector2 = points[n]
		# The zigzag turns with the cell and the frame (a stepped flicker).
		var flip: float = 1.0 if (n + frame) % 2 == 0 else -1.0
		_arc_layer.draw_line(at + Vector2(-4.0, -2.0 * flip), at + Vector2(0.0, 2.0 * flip), colour, 2.0)
		_arc_layer.draw_line(at + Vector2(0.0, 2.0 * flip), at + Vector2(4.0, -1.0 * flip), colour, 2.0)
