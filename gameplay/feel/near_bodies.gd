extends RefCounted
## The open bodies near what this machine shows, gathered once a frame (the performance pass of
## 2026-12-13: a run's world of many biomes stands ~200 bodies, most of them the props of rooms far
## out of view, and each of Feel's per-body looks walked every one of them a frame). The looks that
## only change what a view can show (a body lifted in a jump, its shadow, a prop blocking light, a
## body hidden under the dark) walk these instead of every open body.
##
## A body is near while its place (the table's, `ActorsView.places`; a node no body is, its node's
## place) is within MARGIN of a view's box (`ViewBoxes`). MARGIN is far past what any of those looks
## reaches beyond a view (a shadow's VIEW_MARGIN, a light's reach, a jump's height), so on screen
## nothing changes: a body leaves the list only far out of sight, and is drawn as it stands again the
## frame it comes back within MARGIN. **`movers`** are those of them that may ever move, jump, hover, fade
## or be tied to another: all but the still props (`is_still`, a fact of a body, `BodyFacts`), which are most of
## a room's bodies (the owner, 2026-12-23: a room at rest costs next to nothing). A look of what a body does
## walks `movers`; one of where it stands walks `ids`. With no view box (a headless test, a frame before the first
## camera) every open body is near.
##
## The ids keep the table's order (lowest first), as `open_ids` gives them. View only: it reads the
## table's view and changes nothing. Nothing is made a frame.

const ActorsScript := preload("res://core/actors/actors.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const BodyFactsScript := preload("res://gameplay/feel/body_facts.gd")

## How far past a view's box a body is still near, in world pixels (two 320 px screens: far more
## than the looks reach past a view; see the class doc).
const MARGIN: float = 640.0

## The near bodies' ids: the first `count` of `ids`. Read only.
var ids: PackedInt32Array = PackedInt32Array()
var count: int = 0
## Those of them that are no still prop: the first `mover_count` of `movers`. Read only.
var movers: PackedInt32Array = PackedInt32Array()
var mover_count: int = 0
## Counted on whenever the near bodies are not the last gathering's (another id, or another node under one).
var changes: int = 0
var _still: BodyFactsScript = BodyFactsScript.new(is_still)
## The last gathering's nodes, beside `ids`, and how many.
var _was: PackedInt64Array = PackedInt64Array()
var _was_count: int = 0
var _open: PackedInt32Array = PackedInt32Array()
var _grown: Array[Rect2] = []


func _init() -> void:
	ids.resize(ActorsScript.ACTORS)
	movers.resize(ActorsScript.ACTORS)
	_was.resize(ActorsScript.ACTORS)
	_open.resize(ActorsScript.ACTORS)
	_grown.resize(ViewBoxesScript.MOST)


## The bodies of `table` (null: none) near `seen` (null or empty: every open body).
func gather(table: ActorsView, seen: ViewBoxesScript) -> void:
	count = 0
	if table != null:
		_find(table, seen)
	_sort_out(table)


## `ids` told apart: the movers listed, and whether the gathering is the last one's.
func _sort_out(table: ActorsView) -> void:
	mover_count = 0
	var other: bool = count != _was_count
	_was_count = count
	if count > 0:
		var nodes: PackedInt64Array = table.nodes()
		for at in count:
			var id: int = ids[at]
			var node: int = nodes[id]
			if _was[at] != node:
				_was[at] = node
				other = true
			if not _still.of(id, node):
				movers[mover_count] = id
				mover_count += 1
	if other:
		changes += 1


## Whether `body` is a prop that never moves by itself or is moved: no Mover, nothing to fade it. Never
## changes once a body is set up, and one not set up yet (`BodyView.is_made`) is no still prop: nothing is
## known of it. Read from its view row, as a tick may be writing the body itself beside the frame.
static func is_still(body: Actor) -> bool:
	return body.prop != null and body.seen.is_made and not body.seen.has_mover and not body.seen.has_fade


func _find(table: ActorsView, seen: ViewBoxesScript) -> void:
	var open: int = table.open_ids(_open)
	var boxes: int = 0
	if seen != null and not seen.is_empty():
		for k in seen.count:
			if seen.boxes[k].has_area():
				_grown[boxes] = seen.boxes[k].grow(MARGIN)
				boxes += 1
	if boxes == 0:
		for n in open:
			ids[n] = _open[n]
		count = open
		return
	# The table's columns read once (a call a body cost more than the test).
	var flags: PackedByteArray = table.body_flags
	var places: PackedVector2Array = table.places
	for n in open:
		var id: int = _open[n]
		var at: Vector2 = places[id] if flags[id] & ActorsScript.FLAG_BODY != 0 else _node_place(table, id)
		var inside: bool = false
		for k in boxes:
			if _grown[k].has_point(at):
				inside = true
				break
		if inside:
			ids[count] = id
			count += 1


## Where a node no body is (no row of the table's places) stands: its node's place.
static func _node_place(table: ActorsView, id: int) -> Vector2:
	var node := table.node_of(id) as Node2D
	return node.global_position if node != null and node.is_inside_tree() else Vector2.ZERO

