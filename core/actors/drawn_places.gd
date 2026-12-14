class_name DrawnPlaces
extends RefCounted
## Where each body is drawn between two ticks (the owner, 2026-12-14: "I feel like maybe the 'frame
## pacing' is making the game feel laggy"). The simulation ticks 60 times a second
## (core/sim/tick.gd) and a frame is drawn as often as the screen asks: 50 a second in a heavy room,
## 120 or 144 on a fast monitor. A body drawn where the last tick left it then stands still on a frame
## that ran no tick and jumps two ticks on one that ran two. So each body is drawn on the line from
## its previous tick's place to its last one, as far along as the time since the last tick says
## (`Engine.get_physics_interpolation_fraction()`), as the shots have been since T4-10a
## (`ProjectileDraw._draw_shots`). The picture is then up to one tick (16.7 ms) behind the
## simulation, the cost of moving evenly.
##
## The actor table's view holds one (`ActorsView.drawn`), and the Tick calls it:
##
##     turn    once a tick, at its close, after the views' hand-over and before the views hear what
##             it told (`Tick._turn_drawn`): each open body's previous place is the one it had, its
##             place the row's, and it is drawn at its place for the close (what a kept call reads).
##     follow  once a drawn frame, before the looks (`Tick._process`): each body's drawn place for the
##             fraction, and its node's canvas item put there (`RenderingServer`), never the node:
##             the node, its `global_position` and the row stay the tick's, so nothing the
##             simulation reads moves (core/sim/README.md, "The line").
##
## A body **snaps** (drawn at its place, no line) where a line would be a lie: a body new at its id
## (its node another, a spawn), a move longer than SNAP in one tick (a teleport, a room's change) and
## a row moved between ticks (a run's start, a snapshot restored, a set-up's place). The views read
## the drawn place through `ActorsView.place_of`, so a shadow, a light or a bar over a body follows
## the body as drawn; the party's camera too (`PartyCamera.party_box`).
##
## View only, no state (core/sim/README.md): nothing of the simulation reads it. `between` off (the
## performance overlay's switch, the fixed clock's benchmarks) draws every body at its last tick.

const VIEW_ONLY: bool = true
const Table := preload("res://core/actors/actors.gd")

## A move longer than this in one tick is no walk (2.5 cells: 9,600 px a second): a teleport. It
## snaps.
const SNAP: float = 80.0

## Bodies drawn between ticks (process-wide: the performance overlay's switch, the fixed clock's
## off). Off, each is drawn at its last tick's place, as before 2026-12-14.
static var between: bool = true

## By id: the previous tick's place, the last tick's, the place drawn now (the last tick's from a
## turn to the next follow), the node it was turned for (its instance id; 0: none) and the place
## its canvas item was last put at (INF: the node's own since).
var was: PackedVector2Array = PackedVector2Array()
var now: PackedVector2Array = PackedVector2Array()
var at: PackedVector2Array = PackedVector2Array()
var node_ids: PackedInt64Array = PackedInt64Array()
var written: PackedVector2Array = PackedVector2Array()
## The canvas items put by the last follow (a test's count).
var moved: int = 0


func _init() -> void:
	was.resize(Table.ACTORS)
	now.resize(Table.ACTORS)
	at.resize(Table.ACTORS)
	node_ids.resize(Table.ACTORS)
	written.resize(Table.ACTORS)
	written.fill(Vector2.INF)


## The tick's close: for the first `count` of `ids` (open ids of `view`), the last place becomes the
## previous one and the row's the last; a new body or a jump snaps. Each is drawn at its place until
## the next frame's follow.
func turn(view: ActorsView, ids: PackedInt32Array, count: int) -> void:
	var nodes: PackedInt64Array = view.nodes()
	var places: PackedVector2Array = view.places
	for i in count:
		var id: int = ids[i]
		var place: Vector2 = places[id]
		if node_ids[id] != nodes[id] or now[id].distance_squared_to(place) > SNAP * SNAP:
			was[id] = place
			node_ids[id] = nodes[id]
		else:
			was[id] = now[id]
		now[id] = place
		at[id] = place
		# The close moves the node to its row (`Actor.show_places`), which puts its canvas item there.
		written[id] = Vector2.INF


## A drawn frame: for the first `count` of `ids` (open ids of `view`), the place drawn at `fraction`
## (0: the previous tick's, 1: the last) and each node's canvas item put there where it changed. A
## body not turned for its node, or whose row moved since its turn, snaps to its row.
func follow(view: ActorsView, ids: PackedInt32Array, count: int, fraction: float) -> void:
	var nodes: PackedInt64Array = view.nodes()
	var places: PackedVector2Array = view.places
	var f: float = clampf(fraction, 0.0, 1.0) if between else 1.0
	moved = 0
	for i in count:
		var id: int = ids[i]
		var place: Vector2 = places[id]
		if node_ids[id] != nodes[id] or now[id] != place:
			was[id] = place
			now[id] = place
			node_ids[id] = nodes[id]
		var drawn: Vector2 = was[id].lerp(now[id], f)
		at[id] = drawn
		if drawn == written[id]:
			continue
		var body := instance_from_id(nodes[id]) as Node2D
		if body == null:
			continue
		written[id] = drawn
		moved += 1
		# The node stands at its row; its canvas item is drawn `drawn - row` from there (its parent a
		# room or a world: no turn or scale between, so the offset is the same in its parent's space).
		var xf: Transform2D = body.transform
		xf.origin += drawn - body.global_position
		RenderingServer.canvas_item_set_transform(body.get_canvas_item(), xf)


## Where the body of `id` is drawn, for the node whose instance id is `node` and its row `place`:
## the drawn place, or the row where it was not turned for that node (a body new since the last turn)
## or its row moved since (a place set between ticks).
func drawn_of(id: int, node: int, place: Vector2) -> Vector2:
	return at[id] if node_ids[id] == node and node != 0 and now[id] == place else place
