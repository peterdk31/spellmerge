extends Node2D
## Ground cover's look in every room of the world (connected biomes CB3b, docs/milestones/connected-biomes.md):
## one view a piece (`cover.gd`, by the piece's number as `room_built` gives it: a row run's one room,
## a biome's rooms then bridges), each drawing its room's tufts at the room's place, mirrored with it.
## Feel's own script (`Feel.cover_rooms()`; `Feel.cover()` is the first room's view), never more of
## feel.gd.
##
## **Heard here, handed to the views:** `room_built` lays its piece's view (`CoverLayout.of_piece`,
## worked out with the first view's kinds, so a test's `Feel.cover().use_kinds` holds for every room);
## a new world's first piece (FIRST_ROOM) lays every other view empty first, so a room of the last
## world never shows in this one. `cover_changed` shows its room's cells. Feel hears both before the
## cover area does (an earlier autoload), so a room is laid at rest before it is told what burns.
##
## **Laid as its frame comes** (open-world OW10c, the run's start): a biome's later pieces' views are
## laid by Feel's laid looks (`later`, `laid_looks.gd`): at once where the picture reaches, the rest
## over the frames after, nearest first. Until then a view waits (`_waiting`: its template, place and
## mirroring, no node, so a piece freed meanwhile is laid all the same); a view read (`view_of`) or
## told its cells (`cover_changed`) is laid at once first, so nothing it is told is lost.
##
## **A frame** (`step`): the first view finds the bodies (the nearest the camera's middle, as ever);
## every other view with cover takes the same ones (`step_with`), so they are gathered once, and each
## walks only those that reach its cells (`cover_reach.gd`, sorted once a frame). Every
## view steps, wherever its room lies: the wind and a trample are look only, and cheap at rest. A
## view switched off that no body found reaches (`found_box`) walks none of them and takes them only
## when shown again, and a room far out of the picture rolls no motes (`CoverMotes.give_off`).
##
## Pure view: nothing here is the game's, and nothing here is read by the simulation.

const CoverScript := preload("res://gameplay/feel/cover.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const CoverLightsScript := preload("res://gameplay/feel/cover_lights.gd")
const CoverReachScript := preload("res://gameplay/feel/cover_reach.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
## How far round the picture a switched-off view is still stepped (world px): far past where the rooms
## are shown again (`unseen_rooms.gd`'s MARGIN) and where cover gives off motes (`CoverMotes.VIEW_MARGIN`),
## so a view is stepped for many frames before it can be shown, and rests only out of sight (`step`).
const REST_MARGIN: float = 640.0

## The bus and the registry (Feel's).
var events: EventsScript = null
var registry: RegistryScript = null
## Where a later piece's view waits for its frame (Feel's `laid_looks.gd`; null: laid as heard).
var later: LaidLooksScript = null

## Each piece's view, by its number; the first (FIRST_ROOM's) is always there.
var _views: Array[CoverScript] = []
## The z every view draws at (Feel's MARK_Z).
var _z: int = 0
## The spectacle's ramps, which every view's motes cool through (GC8; null until Feel sets them).
var _ramps: RampTableScript = null
## The floor's lights of every shown room this frame (`step`; the spectacle hands them to the spell
## light). Read only.
var lights: CoverLightsScript = CoverLightsScript.new()
## The effects' row for the flat kinds (`set_floor_quality`), for every view, a new one too.
var _floor_motes: float = 1.0
var _floor_shimmer: bool = true
## Which views each body found walks (`cover_reach.gd`), worked out again when a view is laid
## (`flats_version`).
var _reach: CoverReachScript = CoverReachScript.new()
var _reach_version: int = -1
## By piece number, a view waiting for its frame (`later`): [its template's id, its place, its
## mirroring (`PieceShape.MIRROR_X`, `MIRROR_Y`)].
var _waiting: Dictionary = {}
## The bodies near the views this frame (Feel's, gathered before `step`; null: every open body), the
## only ones the first view finds.
var near: NearBodiesScript = null


## Views drawn at `z` (Feel's MARK_Z).
func _init(z: int) -> void:
	_z = z
	_views.append(_view(EventsScript.FIRST_ROOM))


func _ready() -> void:
	for view in _views:
		view.registry = registry
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
	if events != null and not ViewLater.hears(events.cover_changed, _on_cover_changed):
		ViewLater.hear(events.cover_changed, _on_cover_changed)


## The first room's view (a row run's room, a biome's start room).
func first() -> CoverScript:
	return _views[EventsScript.FIRST_ROOM]


## The view of piece `number` (null for none made), laid first if it waits for its frame.
func view_of(number: int) -> CoverScript:
	if number < 0 or number >= _views.size():
		return null
	_lay_waiting(number)
	return _views[number]


## The view of piece `number` as it stands (null for none made), laid or still waiting for its frame:
## for what only shows or hides it (`unseen_rooms.gd`).
func node_of(number: int) -> CoverScript:
	return _views[number] if number >= 0 and number < _views.size() else null


## How many views wait for their frame (`later`).
func waiting() -> int:
	return _waiting.size()


## How many views there are (laid or empty).
func count() -> int:
	return _views.size()


## The spectacle's ramps, for every view's motes (`CoverMotes.ramp_table`).
func set_ramp_table(ramps: RampTableScript) -> void:
	_ramps = ramps
	for view in _views:
		view.motes.ramp_table = ramps


## A piece was laid out (`room_built`): its view laid from its layout at its place.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number < 0:
		return
	if number == EventsScript.FIRST_ROOM:
		# A new world: no room of the last one shows in it.
		_waiting.clear()
		for other in range(1, _views.size()):
			if _views[other].layout != null and not _views[other].layout.cells.is_empty():
				_views[other].lay(CoverLayout.new())
	while _views.size() <= number:
		_views.append(_view(_views.size()))
	var piece := layout_root as Node2D
	if later == null or number == EventsScript.FIRST_ROOM or piece == null or not piece.has_meta(PieceShape.GROUND_MIRROR_META):
		_waiting.erase(number)
		_views[number].lay(first().laid_from(room_id, layout_root))
		return
	# Laid empty now (no tufts of a world gone), its cover as its frame comes.
	if _views[number].layout != null and not _views[number].layout.cells.is_empty():
		_views[number].lay(CoverLayout.new())
	_waiting[number] = [room_id, piece.position, PieceShape.mirror_of(piece)]
	later.want(GroundLayoutScript.box_of(layout_root), _lay_waiting.bind(number))


## Piece `number`'s view laid, if it waits for its frame (`_waiting`).
func _lay_waiting(number: int) -> void:
	var waits: Array = _waiting.get(number, [])
	if waits.is_empty():
		return
	_waiting.erase(number)
	_views[number].lay(first().laid_at(waits[0], waits[1], waits[2]))


## The cover area's changes (`cover_changed`): its room's cells show their new states.
func _on_cover_changed(room: int, cells: PackedInt32Array, states: PackedInt32Array) -> void:
	var view: CoverScript = view_of(room)
	if view != null:
		view.show_states(cells, states)


## Once a frame (`cover.gd`'s `step`, its arguments the same): the first view finds the bodies, and
## every other view with cover draws with them.
func step(now: float, table: ActorsScript = null, focus: Vector2 = Vector2.INF, pool: MotesScript = null, view: Rect2 = Rect2(), stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	var lead: CoverScript = first()
	lead.find(table, focus, near)
	# The bodies found sorted to the views whose cells they can walk, once for all (perf plan F3).
	if flats_version() != _reach_version:
		_reach_version = flats_version()
		_reach.lay(_views)
	_reach.sort(lead.found_bodies(), lead.found_count())
	lead.walk_only(_reach.bodies, 0, _reach.counts[EventsScript.FIRST_ROOM])
	lead.draw(now, pool, view, stirs_version, hand_stirs)
	# A view switched off whose cells lie far from the picture and that no body found walks rests (the
	# performance pass of 2026-12-13: a run's world has a view for every piece ever laid).
	var far: Rect2 = view.grow(REST_MARGIN) if view.has_area() else Rect2()
	for number in range(1, _views.size()):
		var other: CoverScript = _views[number]
		if other.layout != null and not other.batches().is_empty():
			if far.has_area() and _reach.counts[number] == 0 and other.rests_outside(far):
				other.rest_with(lead.bodies(), lead.body_count(), now, stirs_version, hand_stirs)
				continue
			other.walk_only(_reach.bodies, number * CoverScript.BODIES, _reach.counts[number])
			other.step_with(lead.bodies(), lead.body_count(), now, pool, view, stirs_version, hand_stirs, lead.found_box())
	lights.begin()
	for each in _views:
		if each.layout != null and each.is_visible_in_tree():
			each.write_lights(lights, now)


## The effects' row for the flat kinds (EffectsQuality `floor_motes`, `floor_shimmer`), every view's.
func set_floor_quality(motes_share: float, shimmer: bool) -> void:
	_floor_motes = motes_share
	_floor_shimmer = shimmer
	for view in _views:
		view.set_floor_quality(motes_share, shimmer)


## A number that changes whenever a view lays its flat looks anew (so their materials are handed to
## the light again: `flat_materials`).
func flats_version() -> int:
	var sum: int = _views.size()
	for view in _views:
		sum += view.flats_laid
	return sum


## Every view's flat looks' materials, into `into`.
func flat_materials(into: Array[ShaderMaterial]) -> void:
	for view in _views:
		view.flat_materials(into)


## A view for piece `number`, a child of this node.
func _view(number: int) -> CoverScript:
	var made := CoverScript.new(_z)
	made.name = "Cover" if number == EventsScript.FIRST_ROOM else "Cover%d" % number
	made.registry = registry
	if _ramps != null:
		made.motes.ramp_table = _ramps
	made.set_floor_quality(_floor_motes, _floor_shimmer)
	add_child(made)
	return made
