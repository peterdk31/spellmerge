extends RefCounted
## The candles' flames take notice (docs/milestones/crypt-looks.md, "Small life"): a flame leans away
## as a body passes close by, streams with a shot that flies past and out from a blast's wave, then
## stands up again with a small overshoot. Feel steps it once a frame with the bodies near the views
## and the world's stirs (`stirs.gd`); it knows nothing of the light a flame gives (`spot_stirs.gd`
## leans that) nor of why a body moves.
##
## A flame is an `AnimatedSprite2D` named `Flame...` of a decal (`DecalPages.is_decal`: the candles)
## that stands on its own place, its wick, its picture above it (`offset`): it is skewed about its
## foot, so its foot stays on the wick. The flames of one decal are asked together, each following in
## its own time. The flames of every room laid are kept by room, as `room_built` and `piece_laid` tell
## of them; a room out of the views costs one look at its box, and its flames are left as they are.
##
## Nothing is allocated a frame: its arrays are written only as rooms come and go. View only.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DecalPagesScript := preload("res://gameplay/feel/decal_pages.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")

## How near a body's feet pass to stir a flame (px), and the speed at which it does so fully (px/s).
const BODY_REACH: float = 26.0
const BODY_SPEED: float = 90.0
## How near a shot passes to stir one (px).
const SHOT_REACH: float = 26.0
## The most a flame leans (radians), and the share of it one body at full speed asks for.
const LEAN_MOST: float = 0.9
const BODY_LEAN: float = 0.75
## How it follows (a spring: its pull a second squared, how much of its swing is lost a second): it
## leans within a few frames, comes back, sways past once and stands.
const PULL: float = 170.0
const DRAG: float = 13.0
## Under this lean and swing it stands still again.
const STILL: float = 0.002
## The longest step (s), so a held frame never throws a flame.
const STEP_MOST: float = 1.0 / 30.0
## How far past a view's box a flame still moves (px).
const MARGIN: float = 48.0
## The middle of a candle decal's flames from its place (px: its 32 px cell).
const MIDDLE: Vector2 = Vector2(16.0, 16.0)
## How much livelier each next flame of a candle follows than the one before.
const LIVELIER: float = 0.22

## One room's flames: its candles (each decal's middle, how many flames it has, whether any is off its
## rest) and, candle by candle, the flames with each one's lean and how fast it changes.
class RoomFlames:
	extends RefCounted
	var root: Node = null
	var candles: Array[Node2D] = []
	var counts: PackedInt32Array = PackedInt32Array()
	var awake: PackedByteArray = PackedByteArray()
	var places: PackedVector2Array = PackedVector2Array()
	var flames: Array[AnimatedSprite2D] = []
	var leans: PackedFloat32Array = PackedFloat32Array()
	var swings: PackedFloat32Array = PackedFloat32Array()
	## Round its candles; empty until they were first read (the art of a room laid mirrored is moved
	## as the same event is heard).
	var box: Rect2 = Rect2()

	## Read where its candles stand, once its room is laid.
	func settle() -> void:
		places.resize(candles.size())
		for at in candles.size():
			places[at] = candles[at].global_transform * MIDDLE
			box = box.expand(places[at]) if at > 0 else Rect2(places[at], Vector2.ZERO)
		box = box.grow(MARGIN)


## The rooms' flames, a room each. Read only.
var rooms: Array[RoomFlames] = []
## Each body's place the frame before (by actor id) and the step it was read at: its speed.
var _last_place: PackedVector2Array = PackedVector2Array()
var _last_step: PackedInt32Array = PackedInt32Array()
var _steps: int = 0
var _now: float = 0.0
## The bodies moving this frame near a view: where, and how fast (px/s).
var _moving_at: PackedVector2Array = PackedVector2Array()
var _moving: PackedVector2Array = PackedVector2Array()
var _moving_count: int = 0


func _init() -> void:
	_last_place.resize(ActorsScript.ACTORS)
	_last_step.resize(ActorsScript.ACTORS)
	_last_step.fill(-2)
	_moving_at.resize(ActorsScript.ACTORS)
	_moving.resize(ActorsScript.ACTORS)


## Hear `room_built` and `piece_laid` on `events` for the rooms' flames.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _room: int, layout_root: Node) -> void:
	take(layout_root)


## Keep the flames of the decals under `root`, and let go of the rooms that are gone.
func take(root: Node) -> void:
	for at in range(rooms.size() - 1, -1, -1):
		if not is_instance_valid(rooms[at].root) or rooms[at].root.is_queued_for_deletion() or rooms[at].root == root:
			rooms.remove_at(at)
	if root == null:
		return
	var room := RoomFlames.new()
	room.root = root
	var last: Node = null
	for node: Node in root.find_children("Flame*", "AnimatedSprite2D", true, false):
		var flame := node as AnimatedSprite2D
		var candle := flame.get_parent() as Node2D
		# One whose foot is not its place (a torch's, drawn from its corner) has nothing to lean about.
		if candle == null or not DecalPagesScript.is_decal(candle) or flame.offset.y >= 0.0:
			continue
		if candle != last:
			last = candle
			room.candles.append(candle)
			room.counts.append(0)
			room.awake.append(0)
		room.counts[room.counts.size() - 1] += 1
		room.flames.append(flame)
		room.leans.append(0.0)
		room.swings.append(0.0)
	if not room.candles.is_empty():
		rooms.append(room)


## Once a frame, at Feel's clock `now`: the flames in `seen` (null or empty: every one) lean from the
## bodies of `table` in `near` that move, and from `stirs`.
func step(table: ActorsView, near: NearBodiesScript, stirs: StirsScript, seen: ViewBoxesScript, now: float) -> void:
	var delta: float = clampf(now - _now, 0.0, STEP_MOST)
	_now = now
	if delta <= 0.0 or rooms.is_empty():
		return
	_steps += 1
	_read_bodies(table, near, stirs, delta)
	var all: bool = seen == null or seen.is_empty()
	for room in rooms:
		if not is_instance_valid(room.root) or not room.root.is_inside_tree():
			continue
		if not room.box.has_area():
			room.settle()
		if all or seen.intersects(room.box):
			_step_room(room, stirs, now, delta)


func _step_room(room: RoomFlames, stirs: StirsScript, now: float, delta: float) -> void:
	var first: int = 0
	for candle in room.counts.size():
		var count: int = room.counts[candle]
		var to: float = target(room.places[candle], stirs, now)
		if to != 0.0 or room.awake[candle] == 1:
			var stirred: int = 0
			for k in count:
				var at: int = first + k
				var pull: float = PULL * (1.0 + LIVELIER * float(k))
				var lean: float = room.leans[at]
				var swing: float = room.swings[at] + ((to - lean) * pull - room.swings[at] * DRAG) * delta
				lean = clampf(lean + swing * delta, -LEAN_MOST, LEAN_MOST)
				if to == 0.0 and absf(lean) < STILL and absf(swing) < STILL * 10.0:
					lean = 0.0
					swing = 0.0
				else:
					stirred = 1
				room.leans[at] = lean
				room.swings[at] = swing
				# Skewed about its foot: its tip to the right of it for a lean above 0.
				room.flames[at].skew = lean
			room.awake[candle] = stirred
		first += count


## The lean asked of a flame at `where` (radians, its tip to the right above 0): dragged along by the
## bodies passing within BODY_REACH, away from the shots within SHOT_REACH, out from a blast.
func target(where: Vector2, stirs: StirsScript, now: float) -> float:
	var ask: float = 0.0
	for k in _moving_count:
		var off: Vector2 = where - _moving_at[k]
		if absf(off.x) > BODY_REACH or absf(off.y) > BODY_REACH:
			continue
		var far: float = off.length()
		if far < BODY_REACH:
			# The air a body drags goes its way; one coming straight up or down pushes it aside.
			var way: float = _moving[k].x + (signf(off.x) * absf(_moving[k].y) * 0.5)
			ask += way / BODY_SPEED * (1.0 - far / BODY_REACH) * 2.0 * BODY_LEAN
	if stirs != null:
		var shots: Vector3 = stirs.shots_near(where, SHOT_REACH)
		ask += clampf(shots.x, -1.0, 1.0) * shots.z + stirs.blast_push(where, now).x
	return clampf(ask, -1.0, 1.0) * LEAN_MOST


## The bodies near the views that moved since the last frame, and how fast.
func _read_bodies(table: ActorsView, near: NearBodiesScript, stirs: StirsScript, delta: float) -> void:
	_moving_count = 0
	# With the "Moving plants and props" setting off nothing stirs them.
	if table == null or near == null or (stirs != null and not stirs.enabled):
		return
	var body_places: PackedVector2Array = table.places
	var nodes: PackedInt64Array = table.nodes()
	var drawn: DrawnPlaces = table.drawn
	var flags: PackedByteArray = table.body_flags
	for n in near.count:
		var id: int = near.ids[n]
		if flags[id] & ActorsScript.FLAG_BODY == 0:
			continue
		# Where it is drawn, between its ticks: its row stands still on a frame with no tick.
		var at: Vector2 = drawn.drawn_of(id, nodes[id], body_places[id])
		var way: Vector2 = (at - _last_place[id]) / delta if _last_step[id] == _steps - 1 else Vector2.ZERO
		_last_place[id] = at
		_last_step[id] = _steps
		# A body set down somewhere else (a teleport) stirs nothing.
		if way.length_squared() < 25.0 or way.length_squared() > 1.0e6:
			continue
		_moving_at[_moving_count] = at
		_moving[_moving_count] = way
		_moving_count += 1
