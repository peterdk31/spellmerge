extends Node2D
## What a bridge's mouth tells of what lies behind it (connected biomes CB9, "What the players see":
## "A bridge mouth tells what lies behind it (a kind symbol)"): the icon of the kind of the room the
## mouth leads into (`RoomKind.icon`, drawn by `kind_icon.gd`: the same as on a chamber run's doors; the
## owner, 2026-12-29: "Yes, the same icons"), on the bridge just outside the mouth, centred along it; on a
## short bridge beside it (`corner_beside`). A kind with no icon tells nothing. View only: it reads Feel's mouths
## (`mouth_looks.gd`: each mouth's area and room), the rooms' kinds (Feel's room hearing) and where
## this machine's wizards stand; nothing in the game reads it.
##
## **Big and lit** (the owner, 2026-11-19: "room types must be much easier to see"): the sign is
## the icon as large as it is drawn (`KindIcon.SIDE`), the mark of a fight on its corner as on a door's sign
## (`KindIcon.wears_mark`), and lit: a light spot of the kind's light stands on it (`LightSpot`, a
## marker a sign that tells; the spell light draws it while "Dynamic lighting" is on), so it reads in
## a dark crypt from the far side of a room. It rises in by rows (`KindIcon.ROWS`), a row a frame at FPS, while one of
## this machine's wizards (`Frames.seats_here`, a seat's own body) is within SHOW_REACH of the mouth or
## on its bridge, but not from inside the room it leads into, and sinks out the same way once none is
## (the owner, 2026-11-19); its light dims and brightens with its rows.
##
## **Done** (the owner, 2026-11-20, #883 and #888): once the room a mouth leads into is done (Feel's
## room hearing, `is_done`: a fight's cleared, `rooms_cleared`; a fountain drawn dry; a reward,
## treasure or secret room's rewards taken: `KindIcon.done_by`; never a shop), its sign steps to
## the calm done look (`kind_icon.gd`: the icon dimmed, a tick drawn over it along its stroke), a stage a frame at FPS through `KindIcon.DONE_STAGES`, and its light dims with it
## (to DONE_LIGHT of its own); on every mouth into that room. A secret room's sign stays down until
## the room is found, its rock broken (`KindIcon.hidden_until_opened`, the room hearing's
## `is_opened`), and then rises as any sign does.
##
## **Smooth** (docs/STYLE.md): a biome laid (a new one, a restore's) and the rooms done told again
## after a restore are drawn as they stand. Whole pixels; nothing fades.
##
## **Far mouths** (the owner, 2026-12-13: "Yes, throttle them"): with Feel's near places
## (`near_places.gd`), the signs on a place near a view are read every frame (what they want: shown,
## done), those on a far place only in the far places' round (`NearPlaces.far_list`: FAR_A_FRAME far
## places a frame, so a world's every far place in turn, whatever its size); between reads a
## sign steps toward what it wanted when last read. A sign that comes near is read that frame and
## steps on from where it is, never jumping (a sign only rises with a wizard near, so far ones are down).
##
## A child of Feel, top level (world space), over the mouths' looks and under the bodies. Feel steps it
## once a frame (`step`).

const ActorsScript := preload("res://core/actors/actors.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## Over the mouths' looks (Feel adds it after them), under the bodies.
const Z: int = 0
## Frames a second it rises and sinks at, a row a frame.
const FPS: float = 12.0
## A sign's side, in world pixels.
const SIDE: int = int(KindIconScript.SIDE)
## How near a mouth one of this machine's wizards must stand for its sign to rise in (pixels).
const SHOW_REACH: float = 320.0
## The gap between a mouth's edge and its sign (pixels).
const GAP: int = 4
## A bridge shorter than this along its way puts its signs beside it, not on it (`corner_beside`).
const SHORT_BRIDGE: float = 128.0
## A sign's light: how far it reaches and how bright it is at its middle (`LightSpot`).
const LIGHT_REACH: float = 56.0
const LIGHT_STRENGTH: float = 0.6
## A done room's sign's light, a share of LIGHT_STRENGTH (reached by the done look's stages).
const DONE_LIGHT: float = 0.5

## The pieces (Feel's room hearing: each room's kind) and the mouths (Feel's mouth looks).
var pieces: RoomHearingScript = null
var mouths: MouthLooksScript = null
## The places near the views (Feel's, gathered a frame; null: every sign read every frame).
var near_places: NearPlacesScript = null

## By mouth: its icon on the sheet (no area: tells nothing), whether it wears the mark of a fight, its light's shades, box corner (world pixels), the
## mouth's middle, and the rows shown now.
var _icons: Array[Rect2] = []
var _marked: PackedByteArray = PackedByteArray()
var _shades: Array[PackedColorArray] = []
var _at: PackedVector2Array = PackedVector2Array()
var _middle: PackedVector2Array = PackedVector2Array()
## By mouth: the walkway (place) it lies on.
var _walkway: PackedInt32Array = PackedInt32Array()
var _rows: PackedInt32Array = PackedInt32Array()
## By mouth: whether its room's kind shows the done look once done (1), and the done look's stage drawn.
var _tells_done: PackedByteArray = PackedByteArray()
## By mouth: the secret room its sign waits for (-1: none): its own room's when that is a secret room
## (`KindIcon.hidden_until_opened`), else, on a secret room's bridge (hidden until found, the owner,
## 2026-11-20), the secret room at the bridge's other end, so neither the sign nor its light shows
## over a doorway nobody can see.
var _waits_on: PackedInt32Array = PackedInt32Array()
var _done: PackedInt32Array = PackedInt32Array()
## The room hearing's `done_again` as read last (a change: the rooms done drawn as they stand).
var _read_again: int = 0
## By mouth: the light spot on its sign (null: it tells nothing).
var _lights: Array[Marker2D] = []
## What each mouth wants this frame (1: shown).
var _near: PackedByteArray = PackedByteArray()
## By mouth: the rows and the done look's stage it wanted when last read (`_see`).
var _want_rows: PackedInt32Array = PackedInt32Array()
var _want_done: PackedInt32Array = PackedInt32Array()
## The signs that may still rise or sink (rows or done short of what they want): the first
## `_moving_count`, each once (`_listed`). Listed as a sign is read, so a frame steps these, never
## every sign (the performance pass of 2026-12-13).
var _moving: PackedInt32Array = PackedInt32Array()
var _moving_count: int = 0
var _listed: PackedByteArray = PackedByteArray()
## Where this machine's wizards stand this frame (the first `_wizards`) and the place each is on.
var _wizard_at: PackedVector2Array = PackedVector2Array()
var _wizard_on: PackedInt32Array = PackedInt32Array()
var _wizards: int = 0
## What the signs were last seen by (the performance pass of 2026-12-14, "work only on change";
## `_see_if_changed`): the wizards' places and the places they stand in, the rooms told
## (`RoomHearing.told`) and the near places' changes; `_see_due` until a world read is seen again; and
## how many frames more the signs are seen (`_sees_left`: a whole round of the far places after a
## change). A test sets `asks_every_frame` to see every frame as before.
var _seen_at: PackedVector2Array = PackedVector2Array()
var _seen_on: PackedInt32Array = PackedInt32Array()
var _seen_wizards: int = -1
var _seen_told: int = -1
var _seen_near: int = -1
var _see_due: bool = true
var _sees_left: int = 0
## By mouth: the rooms told (`RoomHearing.told`) as what its sign wants was last worked out (UNREAD: never in this world). It
## changes only with those and with whether a wizard is near, so a sign seen again with both the same wants what it did.
var _wanted_for: PackedInt32Array = PackedInt32Array()
const UNREAD: int = -2
var asks_every_frame: bool = false
## The mouths read last: how many and the world they were found in (`RoomHearing.world`).
var _read_mouths: int = -1
var _read_world: int = -1
var _read_places: int = -1
var _clock: float = 0.0


func _init() -> void:
	_wizard_at.resize(ActorsScript.SEATS)
	_wizard_on.resize(ActorsScript.SEATS)


func _ready() -> void:
	top_level = true
	z_index = Z


## How many mouths it knows, mouth `mouth`'s rows shown (0 ... `KindIcon.ROWS`; -1: none) and its box's
## corner (for tests).
func count() -> int:
	return _rows.size()


func rows_of(mouth: int) -> int:
	return _rows[mouth] if mouth >= 0 and mouth < _rows.size() else -1


## Mouth `mouth`'s done look's stage (0 none ... `KindIcon.DONE_STAGES`; for tests).
func done_of(mouth: int) -> int:
	return _done[mouth] if mouth >= 0 and mouth < _done.size() else 0


func corner_of(mouth: int) -> Vector2:
	return _at[mouth] if mouth >= 0 and mouth < _at.size() else Vector2.INF


## True when mouth `mouth` has an icon to tell.
func tells(mouth: int) -> bool:
	return mouth >= 0 and mouth < _icons.size() and _icons[mouth].has_area()


## Once a frame, `delta` real seconds on: the mouths read again for a new biome (from `grid`), each
## mouth told whether one of this machine's wizards (`seats_here` of `table`) is near, and each
## sign stepped a row toward it at FPS.
func step(delta: float, table: ActorsScript, seats_here: int, grid: RoomGrid) -> void:
	var found: int = mouths.mouths() if mouths != null else 0
	var world_now: int = pieces.world() if pieces != null else 0
	var places: int = grid.places() if grid != null else 0
	if found != _read_mouths or world_now != _read_world or places != _read_places:
		_read_places = places
		_read(grid, found, world_now, table, seats_here)
	if _rows.is_empty():
		return
	_see_if_changed(table, seats_here, grid)
	var again: int = pieces.done_again() if pieces != null else 0
	if again != _read_again:
		# After `_see`, so a hidden sign settled is drawn as this frame's wizards stand.
		_read_again = again
		_settle_done()
	if not is_moving():
		_clock = 0.0
		return
	_clock += delta
	var change: float = 1.0 / FPS
	while _clock >= change:
		_clock -= change
		advance()


## True while a sign still rises or sinks (toward what it wanted when last read): of the signs
## listed as moving; those come to rest are taken off the list.
func is_moving() -> bool:
	var kept: int = 0
	for at in _moving_count:
		var mouth: int = _moving[at]
		if _at_rest(mouth):
			_listed[mouth] = 0
		else:
			_moving[kept] = mouth
			kept += 1
	_moving_count = kept
	return _moving_count > 0


func _at_rest(mouth: int) -> bool:
	return _rows[mouth] == _want_rows[mouth] and _done[mouth] == _want_done[mouth]


## Sign `mouth` listed as moving when it is not at rest (once).
func _note(mouth: int) -> void:
	if _listed[mouth] == 0 and not _at_rest(mouth):
		_listed[mouth] = 1
		_moving[_moving_count] = mouth
		_moving_count += 1


## One row of every change (a frame at FPS): of the signs listed as moving (every other one is at
## rest, and a step leaves it so).
func advance() -> void:
	for at in _moving_count:
		var mouth: int = _moving[at]
		var was: int = _rows[mouth]
		var was_done: int = _done[mouth]
		_rows[mouth] += signi(_want_rows[mouth] - _rows[mouth])
		_done[mouth] += signi(_want_done[mouth] - _done[mouth])
		if _rows[mouth] != was or _done[mouth] != was_done:
			# Its light dims and brightens with its rows (made again only while a sign moves).
			_light(mouth)
	queue_redraw()


func _wanted(mouth: int) -> int:
	if _near[mouth] == 0 or not _icons[mouth].has_area() or not _shown(mouth):
		return 0
	return KindIconScript.ROWS


## False while mouth `mouth`'s sign waits for a secret room not yet opened (`_waits_on`), and while
## it is on a hidden join between biomes not shown yet (open-world OW11b).
func _shown(mouth: int) -> bool:
	if pieces != null and pieces.is_join_hidden(_walkway[mouth]):
		return false
	return _waits_on[mouth] < 0 or (pieces != null and pieces.is_opened(_waits_on[mouth]))


func _done_wanted(mouth: int) -> int:
	if _tells_done[mouth] == 0 or pieces == null or not pieces.is_done(mouths.room_of(mouth)):
		return 0
	return KindIconScript.DONE_STAGES


## Every mouth's done look as it stands (a restore's rooms done, told again), its light with it.
func _settle_done() -> void:
	for mouth in _done.size():
		var wanted: int = _done_wanted(mouth)
		var rows: int = _rows[mouth] if _waits_on[mouth] < 0 else _wanted(mouth)
		_want_done[mouth] = wanted
		_want_rows[mouth] = _wanted(mouth)
		if _done[mouth] != wanted or _rows[mouth] != rows:
			# A secret room's sign found or lost by the restore is drawn as it stands too.
			_done[mouth] = wanted
			_rows[mouth] = rows
			_light(mouth)
		_note(mouth)
	queue_redraw()


## Whether one of this machine's wizards stands within SHOW_REACH of each mouth or on its bridge, and
## not inside the room it leads into (that tells nothing new); with none here, anyone's. With
## `near_places`, only the mouths of the places due this frame (all of them when `every`), each
## one's wanted rows and done look read with it.
func _see(actor_table: ActorsScript, seats_here: int, grid: RoomGrid, every: bool = false) -> void:
	_find_wizards(actor_table, seats_here, grid)
	_see_mouths(every)


## `_see` as every frame did, but only while it can change something: from a frame where what it
## reads changed (a wizard's place, the rooms told, the near places, a world read) until every far
## place has had its turn in the round since (`NearPlaces.FAR_A_FRAME` a frame), so each sign is seen
## on the frame it was before; in a frame after that, every sign wants what it wanted and none is seen.
func _see_if_changed(actor_table: ActorsScript, seats_here: int, grid: RoomGrid) -> void:
	if asks_every_frame:
		_see(actor_table, seats_here, grid)
		return
	_find_wizards(actor_table, seats_here, grid)
	var told_now: int = pieces.told() if pieces != null else 0
	var near_now: int = near_places.changes if near_places != null else -1
	if _see_due or told_now != _seen_told or near_now != _seen_near or _wizards_moved():
		_see_due = false
		_seen_told = told_now
		_seen_near = near_now
		_seen_wizards = _wizards
		if _seen_at.size() < _wizards:
			_seen_at.resize(_wizards)
			_seen_on.resize(_wizards)
		for w in _wizards:
			_seen_at[w] = _wizard_at[w]
			_seen_on[w] = _wizard_on[w]
		_sees_left = (near_places.near.size() / NearPlacesScript.FAR_A_FRAME + 2) if near_places != null else 1
	if _sees_left > 0:
		_sees_left -= 1
		_see_mouths(false)


## True when the wizards found this frame stand elsewhere than when the signs were last seen.
func _wizards_moved() -> bool:
	if _wizards != _seen_wizards:
		return true
	for w in _wizards:
		if _wizard_at[w] != _seen_at[w] or _wizard_on[w] != _seen_on[w]:
			return true
	return false


## Each sign of the mouths due seen (`_see`), the wizards found.
func _see_mouths(every: bool) -> void:
	if every or near_places == null or mouths == null or mouths.found_places() != near_places.near.size():
		for mouth in _rows.size():
			_see_mouth(mouth)
		return
	for at in near_places.near_count:
		var place: int = near_places.near_list[at]
		for mouth in range(mouths.first_on(place), mouths.first_on(place + 1)):
			_see_mouth(mouth)
	# This frame's round of far places (`NearPlaces.far_list`): a few a frame, never every place.
	for at in near_places.far_count:
		var place: int = near_places.far_list[at]
		for mouth in range(mouths.first_on(place), mouths.first_on(place + 1)):
			_see_mouth(mouth)


## Where this machine's wizards stand (`_wizard_at`, `_wizard_on`; none without `actor_table`).
func _find_wizards(actor_table: ActorsScript, seats_here: int, grid: RoomGrid) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	_wizards = 0
	if table == null:
		return
	# With no seat here that has a wizard (a recording, a machine waiting for its seat), everyone's
	# wizards tell, as the party camera then holds everyone.
	var seats: int = seats_here
	for seat in ActorsScript.SEATS:
		if seats_here & (1 << seat) != 0 and table.node_of(table.home_of_seat(seat)) is Node2D:
			break
		if seat == ActorsScript.SEATS - 1:
			seats = (1 << ActorsScript.SEATS) - 1
	for seat in ActorsScript.SEATS:
		if seats & (1 << seat) == 0:
			continue
		var body := table.node_of(table.home_of_seat(seat)) as Node2D
		if body == null or not is_instance_valid(body) or not body.is_inside_tree():
			continue
		_wizard_at[_wizards] = body.global_position
		_wizard_on[_wizards] = grid.place_at(body.global_position) if grid != null else RoomGrid.NO_PLACE
		_wizards += 1


## Mouth `mouth` read: whether a wizard is near it, and what it wants.
func _see_mouth(mouth: int) -> void:
	var near: int = 0
	for w in _wizards:
		var on: int = _wizard_on[w]
		if on != RoomGrid.NO_PLACE and on == mouths.room_of(mouth):
			continue
		if _wizard_at[w].distance_to(_middle[mouth]) <= SHOW_REACH or (on != RoomGrid.NO_PLACE and on == _walkway[mouth]):
			near = 1
			break
	var told_now: int = pieces.told() if pieces != null else 0
	if near == _near[mouth] and _wanted_for[mouth] == told_now and not asks_every_frame:
		return
	_near[mouth] = near
	_wanted_for[mouth] = told_now
	_want_rows[mouth] = _wanted(mouth)
	_want_done[mouth] = _done_wanted(mouth)
	_note(mouth)


## Every mouth's sign from the mouths found (`mouths`), each on its bridge's side of its mouth; drawn
## as it stands (a world laid is never played in).
func _read(grid: RoomGrid, found: int, world_now: int, table: ActorsScript, seats_here: int) -> void:
	_read_mouths = found
	_read_world = world_now
	_icons.clear()
	_marked.resize(found)
	_shades.clear()
	_at.resize(found)
	_middle.resize(found)
	_walkway.resize(found)
	_rows.resize(found)
	_near.resize(found)
	_wanted_for.resize(found)
	_wanted_for.fill(UNREAD)
	_want_rows.resize(found)
	_want_done.resize(found)
	_tells_done.resize(found)
	_waits_on.resize(found)
	_done.resize(found)
	_moving.resize(found)
	_moving_count = 0
	_listed.resize(found)
	_listed.fill(0)
	_read_again = pieces.done_again() if pieces != null else 0
	_see_due = true
	for mouth in found:
		var room: int = mouths.room_of(mouth)
		var kind: RoomKind = pieces.kind_of(room) if pieces != null else null
		_icons.append(KindIconScript.region_of(kind))
		_marked[mouth] = 1 if KindIconScript.wears_mark(kind) else 0
		_tells_done[mouth] = 1 if KindIconScript.shows_done(kind) else 0
		_waits_on[mouth] = room if KindIconScript.hidden_until_opened(kind) else -1
		_shades.append(KindIconScript.shades_of(kind))
		var area: Rect2i = mouths.area_of(mouth)
		var middle: Vector2 = Rect2(area).get_center()
		_middle[mouth] = middle
		_walkway[mouth] = grid.place_at(middle) if grid != null else RoomGrid.NO_PLACE
		var secret_end: int = pieces.secret_end(_walkway[mouth]) if pieces != null and _waits_on[mouth] < 0 else -1
		if secret_end >= 0:
			_waits_on[mouth] = pieces.end_room(_walkway[mouth], secret_end)
		var walkway: Rect2 = grid.place_rect(_walkway[mouth]) if grid != null and _walkway[mouth] != RoomGrid.NO_PLACE else Rect2()
		_at[mouth] = corner_beside(area, grid.place_rect(room) if grid != null else Rect2(), walkway)
	_see(table, seats_here, grid, true)
	for mouth in found:
		_rows[mouth] = _want_rows[mouth]
		_done[mouth] = _want_done[mouth]
	# Each as it wants: none moves.
	_listed.fill(0)
	_moving_count = 0
	for light in _lights:
		if light != null:
			light.queue_free()
	_lights.clear()
	_lights.resize(found)
	for mouth in found:
		_light(mouth)
	queue_redraw()


## The light spot on mouth `mouth`'s sign made again in its kind's light, as bright as the share of
## its rows shown (none when it tells nothing or shows no row), so a sign rising or sinking
## brightens or dims its light by its rows (Smooth), and dimmed toward DONE_LIGHT by its done
## look's stage. Made only as a world is read or a sign moves, never in a still frame.
func _light(mouth: int) -> void:
	if _lights[mouth] != null:
		_lights[mouth].queue_free()
		_lights[mouth] = null
	if not _icons[mouth].has_area() or _rows[mouth] <= 0:
		return
	var light := Marker2D.new()
	light.name = "SignLight%d" % mouth
	light.position = _at[mouth] + Vector2.ONE * (SIDE * 0.5)
	LightSpot.mark(light, LIGHT_REACH, light_strength(_rows[mouth], _done[mouth]), 0.0, _shades[mouth][1])
	_lights[mouth] = light
	add_child(light)


## A sign's light's strength with `rows` of its rows shown and its done look at stage `done`.
static func light_strength(rows: int, done: int) -> float:
	var dim: float = lerpf(1.0, DONE_LIGHT, float(done) / float(KindIconScript.DONE_STAGES))
	return LIGHT_STRENGTH * dim * float(rows) / float(KindIconScript.ROWS)


## The light spot on mouth `mouth`'s sign (null: none; for tests).
func light_of(mouth: int) -> Marker2D:
	return _lights[mouth] if mouth >= 0 and mouth < _lights.size() else null


## The corner of a sign's box beside a mouth of area `area` into a room of rect `room`: on the far
## side of the mouth from the room's middle (the bridge's), GAP from its edge and from the room's,
## centred along it, in whole pixels. On a short bridge (`walkway` shorter than SHORT_BRIDGE along
## its way: the crypt's 64 px necks, the owner 2026-12-08) the two signs of its two mouths would stand
## side by side on it, crowding whoever crosses: there each stands beside the bridge instead, GAP off
## its mouth's side (a way in going south or west: the east or north side; north or east: the west or
## south), so the bridge's two signs stand on its two sides, each by the end it tells of.
static func corner_beside(area: Rect2i, room: Rect2, walkway: Rect2 = Rect2()) -> Vector2:
	var side: int = SIDE
	var middle: Vector2i = area.position + area.size / 2
	var towards: Vector2 = room.get_center() - Vector2(middle) if room.has_area() else Vector2.DOWN
	# Clear of the room's own rectangle too (its dark covers it whole until it is entered).
	var near: Rect2i = area.merge(Rect2i(room)) if room.has_area() else area
	var across_x: bool = area.size.x > area.size.y
	var length: float = walkway.size.y if across_x else walkway.size.x
	if walkway.has_area() and length < SHORT_BRIDGE:
		if across_x:
			var y: int = near.position.y - GAP - side if towards.y > 0.0 else near.end.y + GAP
			return Vector2(area.end.x + GAP if towards.y > 0.0 else area.position.x - GAP - side, y)
		var x: int = near.position.x - GAP - side if towards.x > 0.0 else near.end.x + GAP
		return Vector2(x, area.position.y - GAP - side if towards.x > 0.0 else area.end.y + GAP)
	if across_x:
		var x: int = middle.x - side / 2
		return Vector2(x, near.position.y - GAP - side) if towards.y > 0.0 else Vector2(x, near.end.y + GAP)
	var y: int = middle.y - side / 2
	return Vector2(near.position.x - GAP - side, y) if towards.x > 0.0 else Vector2(near.end.x + GAP, y)


func _draw() -> void:
	for mouth in _rows.size():
		if _rows[mouth] > 0:
			KindIconScript.draw_told(self, _icons[mouth], _at[mouth], SIDE, _rows[mouth], _done[mouth], _marked[mouth] != 0)
