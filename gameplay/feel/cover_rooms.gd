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
## walks only those that reach its cells (`cover_reach.gd`, sorted once a frame). A view switched off
## that no body found reaches (`found_box`) walks none of them and takes them only when shown again,
## and a room far out of the picture rolls no motes (`CoverMotes.give_off`).
##
## **At rest far away** (the performance pass of 2026-12-13: "Far away rooms should not impact
## performance"): a view switched off whose cells lie wholly outside the picture grown by REST_MARGIN
## and that no body walks rests (`Cover.rests_outside`): nothing of it can be seen or give off motes.
## A frame walks only the views that may not rest: those whose rooms meet that box (by square of the
## world, `RectBuckets`), those a body walks, those stepped last frame (one stays stepped while it is
## shown), and those laid or shown since. A view that rests is told so once (`rest_with`); shown again
## while at rest, it is handed what it would have kept this frame first (`on_visibility`), so it draws
## as if it had rested every frame. A view switched off nearer than that, but past the motes' reach of
## the picture, rests too but one frame in IDLE_EVERY (the performance pass of 2026-12-14). The floor's lights are written by the views shown
## alone.
##
## **Asleep** (web performance, 2026-12-25: a wizard standing still in a run stepped 25 views and rested
## 20 more a frame, and the picture met 2): a view that gives off nothing and whose bodies stand still
## (a pillar in the grass is one) is not called at all while it is switched off or, though shown, its
## cells lie off the picture (DRAW_MARGIN) and no water of it still eases (`Cover.may_sleep`). It wakes
## when a body in it moves, comes or goes, the picture meets it, it is shown or hidden, laid, or a cell
## of it changes (`_wake`: brought to the last frame's clock first), and draws then as if it had been
## stepped every frame.
##
## Pure view: nothing here is the game's, and nothing here is read by the simulation.

const CoverClockScript := preload("res://gameplay/feel/cover_clock.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const CoverMotesScript := preload("res://gameplay/feel/cover_motes.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")
const CoverLightsScript := preload("res://gameplay/feel/cover_lights.gd")
const BedAimScript := preload("res://gameplay/feel/bed_aim.gd")
const CoverReachScript := preload("res://gameplay/feel/cover_reach.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")
## How far round the picture a switched-off view is still stepped (world px): far past where the rooms
## are shown again (`unseen_rooms.gd`'s MARGIN) and where cover gives off motes (`CoverMotes.VIEW_MARGIN`),
## so a view is stepped for many frames before it can be shown, and rests only out of sight (`step`).
const REST_MARGIN: float = 640.0
## A view switched off near the picture that no body walks, whose cells lie wholly outside the picture
## grown by CoverMotes.VIEW_MARGIN (so it gives off no mote: `CoverMotes.give_off` only keeps what it
## owes), is stepped one frame in this many, its turn by its number, and rests between (the
## performance pass of 2026-12-14): nothing of it is drawn or given off, and shown again it is handed
## what it kept as a far view is (`rest_with`).
const IDLE_EVERY: int = 4
## How far past its cells a view may draw (world px): a tuft's height over its foot, its sway and lean. A
## view shown whose cells lie further than this off the picture draws nothing on it, and may sleep.
const DRAW_MARGIN: float = 48.0
## `_asleep`: stepped as it must be; asleep switched off; asleep though shown, off the picture.
const AWAKE: int = 0
const ASLEEP_HIDDEN: int = 1
const ASLEEP_SHOWN: int = 2

## The bus and the registry (Feel's).
var events: EventsScript = null
var registry: RegistryScript = null
## Where a later piece's view waits for its frame (Feel's `laid_looks.gd`; null: laid as heard).
var later: LaidLooksScript = null

## Each piece's view, by its number; the first (FIRST_ROOM's) is always there.
var _views: Array[CoverScript] = []
## The cover last asked whether it is water somewhere (`water_at`).
var _asked: CoverScript = null
## The z every view draws at (Feel's MARK_Z).
var _z: int = 0
## The spectacle's ramps, which every view's motes cool through (GC8; null until Feel sets them).
var _ramps: RampTableScript = null
## The spectacle's smoke plumes, which burning cells raise (null until Feel sets them).
var _plumes: PlumesScript = null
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
## Whether a view may sleep (the class doc); a test switches it off to compare the two.
var lets_sleep: bool = true
## How many views (but the first) the last `step` walked (for tests).
var walked_last: int = 0
## `step`'s count, for the switched-off views' turns (`IDLE_EVERY`).
var _beat: int = 0
## The views' layings counted (`flats_version`: each laying of a view adds one).
var _flats_sum: int = 0
## The views' rooms by square of the world, for the views laid as `flats_version` was `_buckets_for`.
var _buckets: RectBuckets = RectBuckets.new()
var _buckets_for: int = -1
## The views stepped last frame (not at rest; those asleep that must be looked at too, `_keep_listed`), and those laid or shown since (each listed once:
## `_fresh_listed`), by number.
var _awake: PackedInt32Array = PackedInt32Array()
var _awake_count: int = 0
var _fresh: PackedInt32Array = PackedInt32Array()
var _fresh_listed: PackedByteArray = PackedByteArray()
## By number: 1 while the view rests (told `rest_with`) or sleeps (`_asleep`), not stepped since.
var _resting: PackedByteArray = PackedByteArray()
## By number: whether the view sleeps (the class doc), and its cells' box, kept as `_buckets` was built.
var _asleep: PackedByteArray = PackedByteArray()
var _rects: Array[Rect2] = []
## The views a frame walks (scratch, `_walked_count` of them; `_walk_listed` by number) and the
## squares' finds.
var _walked: PackedInt32Array = PackedInt32Array()
var _walk_listed: PackedByteArray = PackedByteArray()
var _found: PackedInt32Array = PackedInt32Array()
## The views shown (laid and visible), worked out again when one is shown, hidden or laid.
var _shown: PackedInt32Array = PackedInt32Array()
var _shown_due: bool = true
## The beds of the views shown (`CoverBeds.lends`; most often none), listed with them (`_list_shown`).
## Read only.
var beds: Array[FloorLends] = []
## This frame's clock and stirs, for a view at rest that is shown (`_on_view_visibility`).
var _frame_now: float = 0.0
var _frame_stirs_version: int = -1
var _frame_hand_stirs: Callable = Callable()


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
	if events != null and not ViewLater.hears(events.floor_drained, _on_floor_drained):
		ViewLater.hear(events.floor_drained, _on_floor_drained)
	if events != null and not ViewLater.hears(events.floor_touched, _on_floor_touched):
		ViewLater.hear_sent(events.floor_touched, _on_floor_touched, Callable())
		ViewLater.hear(events.floors_touched, _on_floors_touched)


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


## The spectacle's smoke plumes, which every view's burning cells raise (`CoverMotes.plumes`).
func set_plumes(made: PlumesScript) -> void:
	_plumes = made
	for view in _views:
		view.motes.plumes = made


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
				# Woken while the cells its bodies stood on are still laid.
				_wake(other)
				_views[other].lay(CoverLayout.new())
	while _views.size() <= number:
		_views.append(_view(_views.size()))
	_wake(number)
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
	_wake(number)
	_views[number].lay(first().laid_at(waits[0], waits[1], waits[2]))


## Whether the floor at the world point `at` shows as water, in the room it is in.
func water_at(at: Vector2) -> bool:
	var view: CoverScript = _view_over(at)
	return view != null and view.water_at(at)


## The view of the room the world point `at` is in (null for none).
func _view_over(at: Vector2) -> CoverScript:
	# The next mark falls near the last: its room is asked first (settling motes ask hundreds a frame).
	if is_instance_valid(_asked) and _asked.lies_at(at):
		return _asked
	for view in _views:
		if view != null and view.lies_at(at):
			_asked = view
			return view
	return null


## A shot's end or a blast met the floor (`floor_touched`), in whichever room: a ring where that is water.
func _on_floor_touched(_caster: int, _element: StringName, at: Vector2, radius: float, _tag: int) -> void:
	var view: CoverScript = _view_over(at)
	if view != null:
		view.ring_at(at, radius)


## A tick's touches together (Spells' own, `floors_touched`): as `_on_floor_touched` each.
func _on_floors_touched(_elements: Array[StringName], points: PackedVector2Array, radii: PackedFloat32Array) -> void:
	for n in points.size():
		_on_floor_touched(0, &"", points[n], radii[n], 0)


## The cover area's changes (`cover_changed`): its room's cells show their new states.
func _on_cover_changed(room: int, cells: PackedInt32Array, states: PackedInt32Array) -> void:
	var view: CoverScript = view_of(room)
	if view != null:
		_wake(room)
		view.show_states(cells, states)


## The sea draws back from a room's floor (`floor_drained`).
func _on_floor_drained(room: int, _element: StringName, at: PackedVector2Array) -> void:
	var view: CoverScript = view_of(room)
	if view != null:
		_wake(room)
		view.drain(at)


## Once a frame (`cover.gd`'s `step`, its arguments the same): the first view finds the bodies, and
## every other view with cover draws with them.
func step(now: float, table: ActorsScript = null, focus: Vector2 = Vector2.INF, pool: MotesScript = null, view: Rect2 = Rect2(), stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	# Told even where no view is seen: a prop's fire runs on it too (gameplay/actor/prop_fire.gdshader).
	CoverClockScript.hand(now)
	var lead: CoverScript = first()
	lead.find(table, focus, near)
	# The bodies found sorted to the views whose cells they can walk, once for all (perf plan F3).
	if flats_version() != _reach_version:
		_reach_version = flats_version()
		_reach.lay(_views)
	_reach.sort(lead.found_bodies(), lead.found_count())
	lead.walk_only(_reach.bodies, 0, _reach.counts[EventsScript.FIRST_ROOM])
	lead.draw(now, pool, view, stirs_version, hand_stirs)
	_beat += 1
	_frame_stirs_version = stirs_version
	_frame_hand_stirs = hand_stirs
	# A view switched off whose cells lie far from the picture and that no body found walks rests (the
	# performance pass of 2026-12-13: a run's world has a view for every piece ever laid).
	var far: Rect2 = view.grow(REST_MARGIN) if view.has_area() else Rect2()
	# Nearer than `far`: a view off this box gives off no mote, and may rest but for its turn.
	var idle: Rect2 = view.grow(CoverMotesScript.VIEW_MARGIN) if view.has_area() else Rect2()
	var drawn: Rect2 = view.grow(DRAW_MARGIN) if view.has_area() else Rect2()
	var walked: int = _views_to_walk(far)
	walked_last = walked
	_awake_count = 0
	for at in walked:
		var number: int = _walked[at]
		if _asleep[number] != AWAKE:
			if far.has_area() and _reach.same_for(number) and (_asleep[number] == ASLEEP_HIDDEN or not drawn.intersects(_rects[number])):
				_keep_listed(number)
				continue
			_wake(number, _reach.was_bodies(), _reach.was_counts())
		var other: CoverScript = _views[number]
		if other.layout != null and not other.batches().is_empty():
			if lets_sleep and far.has_area() and other.may_sleep(drawn) and _reach.same_for(number):
				other.sleep(now, _reach.counts[number] > 0)
				_resting[number] = 1
				_asleep[number] = ASLEEP_SHOWN if other.is_visible_in_tree() else ASLEEP_HIDDEN
				_keep_listed(number)
				continue
			# Far off, or switched off near the picture but for its turn (`IDLE_EVERY`): it rests.
			if _reach.counts[number] == 0 and far.has_area() and (other.rests_outside(far) or ((_beat + number) % IDLE_EVERY != 0 and other.rests_outside(idle))):
				other.rest_with(lead.bodies(), lead.body_count(), now, stirs_version, hand_stirs)
				_resting[number] = 1
				continue
			_resting[number] = 0
			_awake[_awake_count] = number
			_awake_count += 1
			other.walk_only(_reach.bodies, number * CoverScript.BODIES, _reach.counts[number])
			other.step_with(lead.bodies(), lead.body_count(), now, pool, view, stirs_version, hand_stirs, lead.found_box())
	# The last frame's until here (`_wake`).
	_frame_now = now
	lights.begin()
	if _shown_due:
		_list_shown()
	for number: int in _shown:
		_views[number].write_lights(lights, now)


## The views (but the first) a frame walks, by number, lowest first, into `_walked`; how many. With no
## picture (`far` empty), every one; else those that may not rest (the class doc), never every view.
func _views_to_walk(far: Rect2) -> int:
	var size: int = _views.size()
	if _walked.size() < size:
		_walked.resize(size)
		_awake.resize(size)
	var count: int = 0
	if not far.has_area():
		for number in range(1, size):
			_walked[count] = number
			count += 1
	else:
		if _buckets_for != flats_version():
			_buckets_for = flats_version()
			_rects.resize(size)
			for number in size:
				_rects[number] = _views[number].layout.rect() if _views[number].layout != null else Rect2()
			_buckets.build(_rects)
		var found: int = _buckets.find(far, _found)
		for n in found:
			count = _walk_add(_found[n], count)
		for at in _reach.reached_count:
			count = _walk_add(_reach.reached[at], count)
		for at in _awake_count:
			count = _walk_add(_awake[at], count)
		for at in _fresh.size():
			count = _walk_add(_fresh[at], count)
		for at in count:
			_walk_listed[_walked[at]] = 0
		RectBuckets.sort_first(_walked, count)
	for number: int in _fresh:
		_fresh_listed[number] = 0
	_fresh.resize(0)
	return count


## View `number` (but the first) added to `_walked`'s first `count` once; the new count.
func _walk_add(number: int, count: int) -> int:
	if number <= 0 or number >= _views.size() or _walk_listed[number] != 0:
		return count
	_walk_listed[number] = 1
	_walked[count] = number
	return count + 1


## The views shown worked out again (laid and visible), lowest first, and their beds.
func _list_shown() -> void:
	_shown_due = false
	_shown.resize(0)
	beds.clear()
	for number in _views.size():
		var each: CoverScript = _views[number]
		if each.layout != null and each.is_visible_in_tree():
			_shown.append(number)
			if each.beds.lends != null:
				beds.append(each.beds.lends)


## The seats' aim lines to the views with beds (`Cover.hand_aim`).
func hand_aim(aim: BedAimScript) -> void:
	if beds.is_empty():
		return
	for number: int in _shown:
		_views[number].hand_aim(aim)


## View `number` was laid: walked at the next frame, and the views' lists worked out again.
func _on_view_laid(number: int) -> void:
	_flats_sum += 1
	_shown_due = true
	_mark_fresh(number)


## View `number` was shown or hidden: the views shown worked out again; one shown while at rest is
## handed what `rest_with` would have kept this frame first, and walked at the next frame.
func _on_view_visibility(number: int) -> void:
	_shown_due = true
	if number >= _views.size():
		return
	var view: CoverScript = _views[number]
	if number < _asleep.size() and _asleep[number] != AWAKE:
		var was: int = _asleep[number]
		_asleep[number] = AWAKE
		_wake_view(number, was, _reach.bodies, _reach.counts)
		if was == ASLEEP_SHOWN:
			# Stepped once switched off, as any other, before it may rest.
			_resting[number] = 0
	if view.is_visible_in_tree():
		if number < _resting.size() and _resting[number] != 0:
			_resting[number] = 0
			view.rest_with(first().bodies(), first().body_count(), _frame_now, _frame_stirs_version, _frame_hand_stirs)
		_mark_fresh(number)


## View `number`, asleep, among those the next frame walks (`_awake`) if it must be looked at wherever it
## lies: one shown, which a picture that jumps may meet, and one a body stands in, which may leave it.
func _keep_listed(number: int) -> void:
	if _asleep[number] == ASLEEP_SHOWN or _reach.counts[number] > 0:
		_awake[_awake_count] = number
		_awake_count += 1


## View `number` sleeps no more: brought to the last frame's clock, as if stepped until then (so what
## changes in it now changes at the right time, and a cell a body leaves was walked until it left), and
## walked at the next frame. `bodies` and `counts`: the last frame's (`cover_reach.gd`).
func _wake(number: int, bodies: PackedVector2Array = _reach.bodies, counts: PackedInt32Array = _reach.counts) -> void:
	if number >= _asleep.size() or _asleep[number] == AWAKE:
		return
	var was: int = _asleep[number]
	_asleep[number] = AWAKE
	_resting[number] = 0
	_wake_view(number, was, bodies, counts)
	_mark_fresh(number)


## View `number`, asleep as `was` until now, brought to the last frame's clock (`Cover.wake`).
func _wake_view(number: int, was: int, bodies: PackedVector2Array, counts: PackedInt32Array) -> void:
	_views[number].wake(_frame_now, was == ASLEEP_SHOWN, bodies, number * CoverScript.BODIES, counts[number] if number < counts.size() else 0)


func _mark_fresh(number: int) -> void:
	if number < _fresh_listed.size() and _fresh_listed[number] == 0:
		_fresh_listed[number] = 1
		_fresh.append(number)


## The effects' row for the flat kinds (EffectsQuality `floor_motes`, `floor_shimmer`), every view's.
func set_floor_quality(motes_share: float, shimmer: bool) -> void:
	_floor_motes = motes_share
	_floor_shimmer = shimmer
	for view in _views:
		view.set_floor_quality(motes_share, shimmer)


## A number that changes whenever a view lays its flat looks anew (so their materials are handed to
## the light again: `flat_materials`).
func flats_version() -> int:
	return _views.size() + _flats_sum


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
	made.motes.plumes = _plumes
	made.set_floor_quality(_floor_motes, _floor_shimmer)
	made.on_laid = _on_view_laid.bind(number)
	made.on_visibility = _on_view_visibility.bind(number)
	_resting.resize(number + 1)
	_asleep.resize(number + 1)
	_fresh_listed.resize(number + 1)
	_walk_listed.resize(number + 1)
	_mark_fresh(number)
	_shown_due = true
	add_child(made)
	return made
