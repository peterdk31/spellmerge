class_name IsletBase
extends PlaceRow
## An islet of the hub (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and
## islets"; the owner's answer 14: "Rescue raises it. But the first time a player needs to interact, to
## raise it in a cool animation"): a small slab of ground off the first island, joined to it by a bridge
## of runes, where a rescued folk keeps its place. **One folder is one islet**
## (`content/islets/<name>/`: this resource, its shape file and the ground
## `tools/ground_shape.py` draws from it); nothing else names it.
##
## - **Where:** the coast socket it names (`socket`, a `CoastSocket`'s number in the hub's scene), its
##   bridge's length over the void (`bridge`), and its landing (`landing`: the point of its own coast,
##   in its ground's pixels, the bridge meets), so it stands at `CoastSocket.islet_origin`.
## - **Ready, then raised:** its folk (`folk`) rescued in a run (the meta's `RunMeta.FOLK`, MP8) makes
##   it ready; the first seat's A at its coast socket raises it (`RunMeta.ISLETS`). The act is this
##   row's own `apply` (it is a `PlaceRow` at its own place, `row_place()` its id; one row, RAISE), so
##   the one place command raises it and no new command or switch does.
## - **Meta content** (`MetaContent`: `meta_id`, `top_rank`, `meta_sets`): the Unlocked save holds it
##   raised (`SaveMeta.everything`).
## - **Its floor** (`floor_rects`): the cells of its ground that are no hole, as rectangles in its
##   ground's pixels, worked out once from the ground's holes (what the room grid walks once it is up).

## How an islet stands in the hub (the hub's layout tells the view, `islet_shown`'s `stage`): not
## there; READY: a dark rune at its coast socket, waiting to be raised; RISING: its raising plays;
## UP: raised, its bridge lit, walked.
enum Stage { HIDDEN, READY, RISING, UP }

## The ticks an islet takes to climb out of the void (about two seconds), before its bridge's glyphs
## light one a tick from the coast outward (`lit_at`).
const RISE_TICKS: int = 120

## The group of an islet's laid ground (the hub's layout puts it there; the view finds its look by it
## and draws its rise on it: its place and its fade) and the meta naming its islet's id.
const LOOK_GROUP: StringName = &"hub_islet"
const ID_META: StringName = &"islet_id"

## Its one row's id at its place: raise it.
const RAISE: StringName = &"raise"

## Its id (the folder's name and `_islet`): its place's id and its meta id.
@export var id: StringName = &""
## Its name as the hub says it ("The Wright's islet").
@export var shown_name: String = ""
## The folk whose rescue makes it ready (a `FolkBase` id, MP8).
@export var folk: StringName = &""
## The place its folk keeps on it (the blueprint table, the tome, ...: its props, from MP9) and where
## that place stands, in its ground's pixels.
@export var place: StringName = &""
@export var place_at: Vector2 = Vector2.ZERO
## The coast socket of the first island it is joined to (`CoastSocket.number`).
@export var socket: int = 0
## Its bridge's length over the void, from the socket to its landing, in pixels.
@export var bridge: float = 64.0
## The point of its coast the bridge meets, in its ground's pixels.
@export var landing: Vector2 = Vector2.ZERO
## Its ground (`<id>_ground.tscn`, drawn by tools/ground_shape.py from its shape file).
@export var ground: PackedScene = null

## Its floor's rectangles, worked out once (`floor_rects`).
var _floor: Array[Rect2] = []
var _floor_read: bool = false
var _extent: Vector2 = Vector2.ZERO


func row_place() -> StringName:
	return id


func row_id() -> StringName:
	return RAISE


## The tick of its raising it is up at: its climb (RISE_TICKS), then a glyph of its bridge a tick.
func lit_at() -> int:
	return RISE_TICKS + CoastSocket.glyphs(bridge)


## Whether `meta` has it ready to raise: its folk rescued and it not raised yet.
func is_ready(meta: RunMeta) -> bool:
	return meta != null and folk != &"" and meta.has(RunMeta.FOLK, folk) and not meta.has(RunMeta.ISLETS, id)


## Whether `meta` has it raised.
func is_raised(meta: RunMeta) -> bool:
	return meta != null and meta.has(RunMeta.ISLETS, id)


func view(meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(RAISE, "Raise %s" % _named())
	made.detail = "Call it up out of the void, its bridge of runes lit to the coast."
	made.why_not = _why_not(meta)
	made.enabled = made.why_not == ""
	made.done = is_raised(meta)
	# Free (the owner's answer 14: no Runedust): its price is shown as nothing to pay while it can be raised.
	made.price = 0 if made.enabled else -1
	return made


func apply(meta: RunMeta, _arg: int) -> String:
	var why: String = _why_not(meta)
	if why != "":
		return why
	meta.add(RunMeta.ISLETS, id)
	return ""


func _why_not(meta: RunMeta) -> String:
	if is_raised(meta):
		return "Raised"
	if not is_ready(meta):
		return "Nobody has come for it yet"
	return ""


func _named() -> String:
	return shown_name if shown_name != "" else String(id).capitalize()


func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return 0


func meta_sets() -> Array[StringName]:
	return [RunMeta.ISLETS]


## Its ground's size, in its pixels (its floor's picture; zero with no ground).
func extent() -> Vector2:
	_read_floor()
	return _extent


## Its floor's cells as rectangles in its ground's pixels (a run of whole `RoomGrid.WALL_CELL` cells a
## row, left to right, top to bottom): every cell of its ground that no hole covers. Worked out once.
func floor_rects() -> Array[Rect2]:
	_read_floor()
	return _floor


func _read_floor() -> void:
	if _floor_read:
		return
	_floor_read = true
	if ground == null:
		return
	var layout: Node = ground.instantiate()
	var places: RoomPlaces = RoomPlaces.read(layout)
	_extent = PieceShape.extent_of(layout)
	var holes: Array[Rect2] = places.holes
	layout.free()
	var cell: float = RoomGrid.WALL_CELL
	var columns: int = ceili(_extent.x / cell)
	var rows: int = ceili(_extent.y / cell)
	for row in rows:
		var run_from: int = -1
		for column in columns + 1:
			var open: bool = column < columns and not _in_hole(Vector2(column + 0.5, row + 0.5) * cell, holes)
			if open and run_from < 0:
				run_from = column
			elif not open and run_from >= 0:
				_floor.append(Rect2(Vector2(run_from, row) * cell, Vector2(column - run_from, 1) * cell))
				run_from = -1


static func _in_hole(point: Vector2, holes: Array[Rect2]) -> bool:
	for hole: Rect2 in holes:
		if hole.has_point(point):
			return true
	return false


## The islets of `islets` that share a socket, one line each (empty when each has its own).
static func socket_problems(islets: Array[IsletBase]) -> PackedStringArray:
	var found := PackedStringArray()
	var taken: Dictionary[int, StringName] = {}
	for islet: IsletBase in islets:
		if taken.has(islet.socket):
			found.append("%s and %s are both on coast socket %d: give one a free socket." % [taken[islet.socket], islet.id, islet.socket])
		else:
			taken[islet.socket] = islet.id
	return found


## What is wrong with it, one line each (empty when nothing is): no id, no folk, no ground, a socket
## `coast` (the first island's `RoomPlaces.coast_number`) does not have.
func problems(coast: PackedInt32Array) -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("%s: an islet with no id: set `id` to its folder's name and `_islet`." % resource_path)
	if folk == &"":
		found.append("%s: an islet with no folk: name the folk whose rescue makes it ready." % id)
	if ground == null:
		found.append("%s: an islet with no ground: draw it with tools/ground_shape.py and set `ground`." % id)
	if not coast.has(socket):
		found.append("%s: the coast has no socket %d: pick one of the hub's CoastSockets." % [id, socket])
	if bridge < CoastSocket.GLYPH:
		found.append("%s: its bridge is %.0f px long: at least a glyph (%.0f)." % [id, bridge, CoastSocket.GLYPH])
	return found
