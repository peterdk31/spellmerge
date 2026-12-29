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
## simulation, the cost of moving evenly (two in the threaded mode, whose frame already draws the
## tick before the one its steps run).
##
## The actor table's view holds one (`ActorsView.drawn`), and the Tick calls it:
##
##     turn    once a tick, at its close, after the views' hand-over and before the views hear what
##             it told (`Tick._turn_drawn`): each open body's previous place is the one it had, its
##             place the row's, and it is drawn at its place for the close (what a kept call reads).
##     follow  once a drawn frame, before the looks (`Tick._process`): each body's drawn place for the
##             fraction, which the views read.
##     put     once a drawn frame, as it is drawn (`RenderingServer.frame_pre_draw`, after every
##             script's process, so a scale or a look set on the node meanwhile is drawn too): each
##             followed body's canvas item put at its drawn place (`RenderingServer`), never the
##             node: the node, its `global_position` and the row stay the tick's, so nothing the
##             simulation reads moves (core/sim/README.md, "The line").
##     hold    a physics step that ran no tick (a live replay waiting, the picture's pause) or a close
##             outside the physics step (the threaded mode's `settle` called by the frame): the
##             engine's fraction no longer measures from the last turn, so each body is drawn at its
##             last tick until the next turn.
##
## A body **snaps** (drawn at its place, no line) where a line would be a lie: a body new at its id
## (its node another, a spawn), a move longer than SNAP in one tick (a teleport, a room's change) and
## a row moved between ticks (a run's start, a snapshot restored, a set-up's place). The views read
## the drawn place through `ActorsView.place_of`, so a shadow, a light or a bar over a body follows
## the body as drawn; the party's camera too (`FollowedBodies.box`).
##
## View only, no state (core/sim/README.md): nothing of the simulation reads it. `between` off (the
## performance overlay's switch, the fixed clock's benchmarks) draws every body at its last tick.

const VIEW_ONLY: bool = true
const Table := preload("res://core/actors/actors.gd")

## A move longer than this in one tick is no walk (2.5 cells: 9,600 px a second): a teleport. It
## snaps. At 60 ticks a second: a run at another rate (`Tick.rate`) snaps at the same speed (`turn`).
const SNAP: float = 80.0
const TickScript := preload("res://core/sim/tick.gd")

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
## By id: how many pixels lower than its drawn place its canvas item is put (`sort_lower`).
var lower: PackedFloat32Array = PackedFloat32Array()
## Each body drawn at its last tick until the next turn (`hold`).
var holding: bool = false
## The ids the last follow drew (its own copy, grown, never shrunk) and how many: what `put` puts.
var _followed: PackedInt32Array = PackedInt32Array()
var _followed_count: int = 0
## The canvas items put by the last follow (a test's count).
var moved: int = 0


func _init() -> void:
	was.resize(Table.ACTORS)
	now.resize(Table.ACTORS)
	at.resize(Table.ACTORS)
	node_ids.resize(Table.ACTORS)
	written.resize(Table.ACTORS)
	written.fill(Vector2.INF)
	lower.resize(Table.ACTORS)


## The tick's close: for the first `count` of `ids` (open ids of `view`), the last place becomes the
## previous one and the row's the last; a new body or a jump snaps. Each is drawn at its place until
## the next frame's follow.
func turn(view: ActorsView, ids: PackedInt32Array, count: int) -> void:
	turn_to(view, ids, count, view.places)


## `turn` to `places`, by actor id, in place of the view's rows: the tick before the last of a row of ticks
## (`Tick._turn_row`).
func turn_to(view: ActorsView, ids: PackedInt32Array, count: int, places: PackedVector2Array) -> void:
	var nodes: PackedInt64Array = view.nodes()
	var snap: float = SNAP * float(TickScript.TUNED_RATE) / float(TickScript.rate)
	for i in count:
		var id: int = ids[i]
		var place: Vector2 = places[id]
		if node_ids[id] != nodes[id] or now[id].distance_squared_to(place) > snap * snap:
			was[id] = place
			if node_ids[id] != nodes[id]:
				lower[id] = 0.0
			node_ids[id] = nodes[id]
			written[id] = Vector2.INF
		else:
			was[id] = now[id]
		if now[id] != place:
			# The close moves the node to its row (`Actor.show_places`), which puts its canvas item there.
			written[id] = Vector2.INF
		now[id] = place
		at[id] = place
	holding = false


## Each body drawn at its last tick until the next turn (see the class doc).
func hold() -> void:
	holding = true


## The body of `id` is sorted among the world's bodies (its y-sort) as if it stood `by` pixels lower,
## until told otherwise: its canvas item is put that much lower than it is drawn. Whoever asks draws its
## parts that much higher, so it looks no different (a body floating over a prop, `LeapLook`).
func sort_lower(id: int, by: float) -> void:
	if lower[id] != by:
		lower[id] = by
		written[id] = Vector2.INF


## A drawn frame: for the first `count` of `ids` (open ids of `view`), the place drawn at `fraction`
## (0: the previous tick's, 1: the last; 1 while held or `between` is off). A body not turned for its
## node, or whose row moved since its turn, snaps to its row. `put` puts their canvas items there.
func follow(view: ActorsView, ids: PackedInt32Array, count: int, fraction: float) -> void:
	var nodes: PackedInt64Array = view.nodes()
	var places: PackedVector2Array = view.places
	var f: float = clampf(fraction, 0.0, 1.0) if between and not holding else 1.0
	if _followed.size() < count:
		_followed.resize(maxi(count, Table.ACTORS))
	_followed_count = count
	for i in count:
		var id: int = ids[i]
		var place: Vector2 = places[id]
		if node_ids[id] != nodes[id] or now[id] != place:
			if node_ids[id] != nodes[id]:
				# Another body at the id: nothing told of the last one holds for it.
				lower[id] = 0.0
			was[id] = place
			now[id] = place
			node_ids[id] = nodes[id]
		_followed[i] = id
		at[id] = was[id].lerp(now[id], f)


## As the frame is drawn: each body the last follow drew has its canvas item put at its drawn place,
## where it moves (a node that sets its own transform meanwhile, a scale, puts it back at the row) or
## its place drawn changed. The node and its transform are not touched.
func put(view: ActorsView) -> void:
	var nodes: PackedInt64Array = view.nodes()
	moved = 0
	for i in _followed_count:
		var id: int = _followed[i]
		var drawn: Vector2 = at[id]
		if drawn == written[id] and was[id] == now[id] and lower[id] == 0.0:
			continue
		var body := instance_from_id(nodes[id]) as Node2D
		if body == null or not body.is_inside_tree():
			continue
		written[id] = drawn
		moved += 1
		# The node stands at its row; its canvas item is drawn at `drawn` in its parent's space.
		var xf: Transform2D = body.transform
		var parent := body.get_parent() as CanvasItem
		xf.origin = parent.get_global_transform().affine_inverse() * drawn if parent != null else drawn
		xf.origin.y += lower[id]
		RenderingServer.canvas_item_set_transform(body.get_canvas_item(), xf)


## Where the body of `id` is drawn, for the node whose instance id is `node` and its row `place`:
## the drawn place, or the row where it was not turned for that node (a body new since the last turn)
## or its row moved since (a place set between ticks).
func drawn_of(id: int, node: int, place: Vector2) -> Vector2:
	return at[id] if node_ids[id] == node and node != 0 and now[id] == place else place
