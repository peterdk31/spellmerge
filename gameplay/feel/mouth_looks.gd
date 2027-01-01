extends Node2D
## A biome's bridge mouths as the view draws them (connected biomes CB12, decision 30): an open
## mouth's shimmer, flaring where a shot stops at it; a seal's bars dropping in over frames, then its
## rune lighting. View only: it reads the grid (the mouth cells, the places, their seals) and hears
## `projectile_impact`; nothing in the game reads it.
##
## **The mouths** are found on the grid once a biome is laid: the mouth cells (`RoomGrid.is_mouth`)
## on each walkway's place (a bridge's ends, where its mouths are laid), each run of them one mouth;
## the room a mouth leads into is the room place it touches. A mouth's light is that room's kind's
## (`RoomKind.light`, a palette material; the spark's by default).
##
## **The shimmer** is a dotted line along the mouth's middle with glints running along it (a loop of
## SHIMMER_FRAMES at SHIMMER_FPS, whole pixels); it shows while the mouth is open: not sealed and not
## shut (a gather or a key door's, `RoomGrid.is_shut_mouth`, whose own look stands there). It goes in
## and out through GLOW_STAGES shades, never at once. **A flare** where a shot stops at a mouth (an
## impact on no body within FLARE_REACH of it): a bright dash along the mouth that grows and shrinks
## through FLARE_STAGES (1, 2, 3, 2, 1), a second impact meanwhile climbing back from where it is.
##
## **A seal** (the room behind it sealed for a fight, `RoomGrid.is_sealed`): its bars drop in from
## above over SEAL_FRAMES, then its rune lights through RUNE_STAGES in the room's light; opening, the
## rune goes out and the bars rise again, the same frames back. Every change steps by whole pixels at
## FPS (docs/STYLE.md, "Smooth").
##
## **At the art's detail** (ART3; ArtDetail): drawn in art pixels, DETAIL a world pixel each way, at
## the same sizes: the shimmer's dots are half as thick and its glints taper to a two-pixel head; a
## flare is a lens stepping by the finer pixel; a bar is lit on its top-left side and shaded on the
## other, and the seal's rune is RUNE_2X, a lit diamond round a stone.
##
## **A join between two biomes** (open-world OW11b, Feel's room hearing: `world_joins_shown`): a main
## join's mouths are sealed the same way (bars, then the rune) while its biome's boss lives, and rise
## open as it falls; a hidden join's mouths are drawn not at all while it is hidden (its rooms' lip
## whole), and shimmer in once it shows.
##
## **The last place's door** (the wizard's castle): its bosses' skulls in a row over it, or at the place
## the room before it keeps for them (`BossSkulls.SPOT_GROUP`), on a layer of their own above the dark and the bodies, as the gates' marks are (SKULLS_Z).
##
## **Far mouths** (the owner, 2026-12-13: "Yes, throttle them"): with Feel's near places
## (`near_places.gd`), a mouth on a place near a view is read every frame, one on a far place only in
## the far places' round (`NearPlaces.far_list`: FAR_A_FRAME far places a frame, the performance pass
## of 2026-12-13), and only the near ones are drawn: a far change may
## still be stepping when its mouth comes near, and steps on from where it is, never jumping.
##
## A child of Feel, top level (world space), over the floor and under the bodies. Feel steps it once
## a frame (`step`); it redraws only while something moves or a mouth shimmers.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const StoneBarsScript := preload("res://gameplay/feel/stone_bars.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const BossSkullsScript := preload("res://gameplay/feel/boss_skulls.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")

## Over the floor and the cover's marks, under the bodies (the world's are drawn after Feel's at one z).
const Z: int = 0
## The last door's skulls: as the gates' marks (`GateWorldMarks.Z`), told over an unvisited room's dim.
const SKULLS_Z: int = UnseenDarkScript.Z - 1
## Frames a second the changes step at, and the shimmer's loop.
const FPS: float = 12.0
const SHIMMER_FPS: float = 8.0
## The shimmer's loop: its frames and how far apart its glints run (pixels).
const SHIMMER_FRAMES: int = 8
const GLINT_EVERY: int = 16
const GLINT: int = 3
## The shimmer's shades in and out (0 none ... GLOW_STAGES all of it).
const GLOW_STAGES: int = 3
## A flare's stages, frame by frame, and how near a mouth an impact must be (pixels).
const FLARE_STAGES: PackedInt32Array = [1, 2, 3, 2, 1]
const FLARE_PEAK: int = 2
const FLARE_REACH: float = 6.0
## The frames a seal's bars drop in over, then its rune's shades.
const SEAL_FRAMES: int = 5
const RUNE_STAGES: int = 3
## A bar's thickness and the gap between two (pixels).
const BAR: int = 2
const BAR_GAP: int = 4
## Art pixels a world pixel each way (ArtDetail).
const DETAIL: int = ArtDetail.DETAIL
## The rune, RUNE_SIDE world pixels a side, drawn at the art's detail: RUNE_2X, a row a line of
## RUNE_SIDE x DETAIL art pixels (`#` its shade, `+` its lit pixel, `.` none).
const RUNE_SIDE: int = 5
const RUNE_2X: PackedStringArray = [
	"....+#....",
	"...+##+...",
	"..##..##..",
	".##.+#.##.",
	"##.+##+.##",
	"##.####.##",
	".##.##.##.",
	"..##..##..",
	"...####...",
	"....##....",
]
## The light when a room's kind names none.
const DEFAULT_LIGHT: StringName = &"spark"

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal (Feel
## draws this again whenever the mask changes).
var unseen: UnseenMaskScript = null
## The pieces (Feel's room hearing: which places are walkways, each room's kind).
var pieces: RoomHearingScript = null
## The places near the views (Feel's, gathered a frame; null: every mouth read and drawn every frame).
var near_places: NearPlacesScript = null

## The colours of the bars (stone: shadow, base, light).
var bar_colours: PackedColorArray = Palette.shades_of(&"stone")

## By mouth: its area (world pixels, whole cells), the room it leads into, whether it runs across
## (wider than deep), its light's shades; what is drawn now (glow, flare frame or -1, where along it,
## seal step 0 ... SEAL_FRAMES + RUNE_STAGES).
var _areas: Array[Rect2i] = []
var _rooms: PackedInt32Array = PackedInt32Array()
## By mouth: the walkway place it is on. The mouths are found place by place, so a place's mouths
## are mouths `_first[place]` up to `_first[place + 1]` (`first_on`).
var _ways: PackedInt32Array = PackedInt32Array()
var _first: PackedInt32Array = PackedInt32Array()
## The near places' changes drawn for (-1: not yet).
var _drawn_near: int = -1
var _wide: PackedByteArray = PackedByteArray()
var _lights: Array[PackedColorArray] = []
var _glow: PackedInt32Array = PackedInt32Array()
var _flare: PackedInt32Array = PackedInt32Array()
var _flare_at: PackedInt32Array = PackedInt32Array()
var _seal: PackedInt32Array = PackedInt32Array()
## What each mouth wants this frame: shimmering (1), sealed (1).
var _open: PackedByteArray = PackedByteArray()
var _sealed: PackedByteArray = PackedByteArray()
## The mouths that may not be at rest (a glow or seal short of what it wants, or a flare playing):
## the first `_moving_count`, each once (`_listed`). Listed as a read or a flare changes a mouth, so a
## frame steps these, never every mouth (the performance pass of 2026-12-13).
var _moving: PackedInt32Array = PackedInt32Array()
var _moving_count: int = 0
var _listed: PackedByteArray = PackedByteArray()
## How many mouths glow (`_glow` above 0).
var _glowing: int = 0
## The grid the mouths were found on: its places and the world it was (`RoomHearing.world`).
var _found_places: int = -1
## What the mouths were last read by (the performance pass of 2026-12-14, "work only on change";
## `_read_if_changed`): the grid view's seals and shut mouths and the joins told (`_read_key`), and the
## near places' changes (`_read_near`); `_read_due` until the mouths found are read; and how many
## frames more they are read (`_reads_left`: a whole round of the far places after a change). A test
## sets `asks_every_frame` to read every frame as before.
var _read_key: int = 0
var _read_near: int = -1
var _read_due: bool = true
var _reads_left: int = 0
## By mouth: the key (`_key_of`) what it wants was last worked out for (UNREAD: not yet): read again under the same key,
## it wants the same.
var _key_for: PackedInt64Array = PackedInt64Array()
const UNREAD: int = -1
var asks_every_frame: bool = false
var _found_world: int = -1
var _clock: float = 0.0
var _shimmer_clock: float = 0.0
var _shimmer_frame: int = 0
## The last door's skulls and the layer they are drawn on.
var _skulls: BossSkullsScript = BossSkullsScript.new()
var _skull_layer: Node2D = null


func _ready() -> void:
	top_level = true
	z_index = Z
	_skull_layer = Node2D.new()
	_skull_layer.name = "BossSkulls"
	_skull_layer.z_as_relative = false
	_skull_layer.z_index = SKULLS_Z
	_skull_layer.draw.connect(_draw_skulls)
	add_child(_skull_layer)


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear_sent(events.projectile_impact, _on_impact, _wall_moment)
		ViewLater.hear(events.walls_struck, _on_walls_struck)
		_skulls.bind(events)
		ViewLater.hear(events.last_door_shown, _on_last_door_shown)
		ViewLater.hear(events.piece_laid, _on_piece_laid)


## How many mouths are drawn (for tests).
func mouths() -> int:
	return _areas.size()


## Mouth `mouth`'s area, the room it leads into, glow, flare stage (0: none), seal step (for tests).
func area_of(mouth: int) -> Rect2i:
	return _areas[mouth] if mouth >= 0 and mouth < _areas.size() else Rect2i()


func room_of(mouth: int) -> int:
	return _rooms[mouth] if mouth >= 0 and mouth < _rooms.size() else -1


func glow_of(mouth: int) -> int:
	return _glow[mouth] if mouth >= 0 and mouth < _glow.size() else -1


func flare_of(mouth: int) -> int:
	if mouth < 0 or mouth >= _flare.size() or _flare[mouth] < 0:
		return 0
	return FLARE_STAGES[_flare[mouth]]


func seal_of(mouth: int) -> int:
	return _seal[mouth] if mouth >= 0 and mouth < _seal.size() else -1


## The mouth whose area holds `at` grown by `reach` pixels (-1: none).
## Grown across the mouth's depth only, so a hit on the bridge's side beside it is not on it.
func mouth_at(at: Vector2, reach: float = 0.0) -> int:
	for mouth in _areas.size():
		var area := Rect2(_areas[mouth])
		area = area.grow_individual(0.0, reach, 0.0, reach) if _wide[mouth] != 0 else area.grow_individual(reach, 0.0, reach, 0.0)
		if area.has_point(at):
			return mouth
	return -1


## A world was laid on `grid` (perf plan T4-11i; core/sim/README.md, "Laying"): its mouths found now,
## at the laying's event (Feel's: `room_entered` of a new world, `rooms_seen` again after a restore),
## on the main thread with the tick parked, not in the first frame after it.
func laid(grid: RoomGrid) -> void:
	_find(grid, grid.places() if grid != null else 0)


## Once a frame, `delta` real seconds on, from `grid` (null: no mouths): what each mouth wants read,
## and every change stepped at FPS. A world laid with no laying's event told (a test's grid laid by
## hand) has its mouths found here, as before (`laid` does it in the game).
func step(delta: float, grid: RoomGrid) -> void:
	_step_skulls(delta)
	var places: int = grid.places() if grid != null else 0
	if places != _found_places or _found_world != _world_now():
		_find(grid, places)
	if _areas.is_empty():
		return
	_read_if_changed(grid)
	if near_places != null and near_places.changes != _drawn_near:
		# A mouth came near (drawn now) or went far (drawn no more).
		_drawn_near = near_places.changes
		queue_redraw()
	_shimmer_clock += delta
	var shimmer_step: float = 1.0 / SHIMMER_FPS
	var shimmering: bool = false
	while _shimmer_clock >= shimmer_step:
		_shimmer_clock -= shimmer_step
		_shimmer_frame = (_shimmer_frame + 1) % SHIMMER_FRAMES
		shimmering = true
	if not is_moving():
		_clock = 0.0
		if shimmering and _any_glow():
			queue_redraw()
		return
	_clock += delta
	var change: float = 1.0 / FPS
	while _clock >= change:
		_clock -= change
		advance()
	if shimmering:
		queue_redraw()


## The last door's skulls (for tests).
func skulls() -> BossSkullsScript:
	return _skulls


func _step_skulls(delta: float) -> void:
	if _skulls.is_moving():
		_skulls.step(delta)
		_skull_layer.queue_redraw()


func _on_last_door_shown(_room: int, _mouth: Rect2, _way: Vector2, _down: PackedByteArray, _again: bool) -> void:
	_skull_layer.queue_redraw()


## The room before the door may bring the skulls' own place with it.
func _on_piece_laid(_room_id: StringName, room: int, _layout_root: Node) -> void:
	if room == _skulls.room:
		_skull_layer.queue_redraw()


## Where the skulls stand now: the place the room laid keeps for them, or past the mouth.
func _place_skulls() -> void:
	var spot := get_tree().get_first_node_in_group(BossSkullsScript.SPOT_GROUP) as Node2D
	_skulls.spot = spot.global_position if spot != null else Vector2.INF


func _draw_skulls() -> void:
	_place_skulls()
	if _skulls.count() > 0 and (unseen == null or not unseen.hides_void(_skulls.mouth.get_center())):
		_skulls.draw_in_world(_skull_layer)


## What each mouth wants from `grid`: open (shimmering) unless sealed or shut, sealed while the room
## behind it is or while it is a main join between biomes still sealed; nothing while it is a hidden
## join not shown yet. With `near_places`, the mouths of the near places and of this frame's round of
## far places (`NearPlaces.far_list`).
func read(grid: RoomGrid) -> void:
	if not _by_place():
		_read_mouths(grid, 0, _areas.size())
		return
	for at in near_places.near_count:
		var place: int = near_places.near_list[at]
		_read_mouths(grid, _first[place], _first[place + 1])
	# This frame's round of far places (`NearPlaces.far_list`): a few a frame, never every place.
	for at in near_places.far_count:
		var place: int = near_places.far_list[at]
		_read_mouths(grid, _first[place], _first[place + 1])


## `read` as every frame did, but only while it can change something: from a frame where what it
## reads changed (the grid view's seals or shut mouths, the joins told, the near places, the mouths
## found anew) until every far place has had its turn in the round since (`NearPlaces.FAR_A_FRAME` a
## frame), so each mouth is read on the frame it was before; in a frame after that, every mouth wants
## what it wanted and nothing is read.
func _read_if_changed(grid: RoomGrid) -> void:
	if asks_every_frame:
		read(grid)
		return
	var key: int = _key_of(grid)
	var near_now: int = near_places.changes if _by_place() else -1
	if _read_due or key != _read_key or near_now != _read_near:
		_read_due = false
		_read_key = key
		_read_near = near_now
		_reads_left = (near_places.near.size() / NearPlacesScript.FAR_A_FRAME + 2) if _by_place() else 1
	if _reads_left > 0:
		_reads_left -= 1
		read(grid)


## What a mouth wants is worked out from, told as one number: the grid view's seals and shut mouths and the joins told.
func _key_of(grid: RoomGrid) -> int:
	return (grid.view.answers() if grid != null else 0) * 31 + (pieces.told() if pieces != null else 0)


## Whether the mouths are read and drawn by the near places: the places gathered are those the
## mouths were found on.
func _by_place() -> bool:
	return near_places != null and _first.size() == near_places.near.size() + 1


## The mouths on place `place`: from `first_on(place)` up to `first_on(place + 1)` (for the mouths'
## signs, `mouth_symbols.gd`; 0 for a place it does not know).
func first_on(place: int) -> int:
	return _first[place] if place >= 0 and place < _first.size() else 0


## How many places the mouths were found on (`first_on`'s places).
func found_places() -> int:
	return maxi(_first.size() - 1, 0)


## Mouth `mouth`'s place (its walkway; -1: none).
func way_of(mouth: int) -> int:
	return _ways[mouth] if mouth >= 0 and mouth < _ways.size() else -1


## What mouths `from` up to `to` want from `grid` (`read`).
func _read_mouths(grid: RoomGrid, from: int, to: int) -> void:
	if from >= to:
		return
	var key: int = _key_of(grid)
	for mouth in range(from, to):
		if _key_for[mouth] == key and not asks_every_frame:
			continue
		_key_for[mouth] = key
		var way: int = _ways[mouth]
		if pieces != null and pieces.is_join_hidden(way):
			_sealed[mouth] = 0
			_open[mouth] = 0
			_note(mouth)
			continue
		var middle: Vector2 = Rect2(_areas[mouth]).get_center()
		var join_sealed: bool = pieces != null and pieces.is_join_sealed(way)
		var shut: bool = grid != null and grid.view.is_shut_mouth(middle)
		var sealed: bool = join_sealed or (grid != null and not shut and grid.view.is_sealed(_rooms[mouth]))
		_sealed[mouth] = 1 if sealed else 0
		_open[mouth] = 0 if shut or sealed else 1
		_note(mouth)


## True while something still moves toward what it wants (the mouths listed as moving; those come to
## rest are taken off the list).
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


## How many mouths are listed as moving (a step walks these; for tests).
func moving() -> int:
	return _moving_count


## Whether mouth `mouth` has what it wants and plays no flare.
func _at_rest(mouth: int) -> bool:
	return _flare[mouth] < 0 and _glow[mouth] == _glow_wanted(mouth) and _seal[mouth] == _seal_wanted(mouth)


## Mouth `mouth` listed as moving when it is not at rest (once).
func _note(mouth: int) -> void:
	if _listed[mouth] == 0 and not _at_rest(mouth):
		_listed[mouth] = 1
		_moving[_moving_count] = mouth
		_moving_count += 1


## One step of every change (a frame at FPS): of the mouths listed as moving (every other one is at
## rest, and a step leaves it so).
func advance() -> void:
	for at in _moving_count:
		var mouth: int = _moving[at]
		var was: int = _glow[mouth]
		_glow[mouth] += signi(_glow_wanted(mouth) - _glow[mouth])
		if (was > 0) != (_glow[mouth] > 0):
			_glowing += 1 if _glow[mouth] > 0 else -1
		_seal[mouth] += signi(_seal_wanted(mouth) - _seal[mouth])
		if _flare[mouth] >= 0:
			_flare[mouth] += 1
			if _flare[mouth] >= FLARE_STAGES.size():
				_flare[mouth] = -1
	queue_redraw()


## A shot stopped at a mouth (an impact on no body there): that mouth flares where it struck, if it
## shimmers.
func _on_impact(_caster: int, _target: Variant, position: Vector2, _direction: Vector2) -> void:
	flare(position)


## Each wall struck in a tick (`walls_struck`): as `_on_impact`, which the projectile manager's own are not sent to.
func _on_walls_struck(points: PackedVector2Array, _times: PackedFloat32Array) -> void:
	for point: Vector2 in points:
		flare(point)


## The moment of a `projectile_impact` (`ViewLater.hear_at`): one on a body is not a mouth's, so it
## is left (null); one on no body is heard as it is.
func _wall_moment(args: Array) -> Variant:
	return null if args[1] != null else ViewLater.NOTHING


## A flare at `at` on the mouth there (for the impacts and tests); false when no open mouth is there.
func flare(at: Vector2) -> bool:
	var mouth: int = mouth_at(at, FLARE_REACH)
	if mouth < 0 or _glow[mouth] == 0:
		return false
	var area: Rect2i = _areas[mouth]
	if _flare[mouth] < 0:
		_flare[mouth] = 0
		_flare_at[mouth] = clampi(roundi(at.x), area.position.x, area.end.x - 1) if _wide[mouth] != 0 else clampi(roundi(at.y), area.position.y, area.end.y - 1)
	elif _flare[mouth] > FLARE_PEAK:
		# Past its peak: climb back from the stage it is at, one stage at a time.
		var stage: int = FLARE_STAGES[_flare[mouth]]
		_flare[mouth] = clampi(stage, 0, FLARE_PEAK)
	_note(mouth)
	queue_redraw()
	return true


func _glow_wanted(mouth: int) -> int:
	return GLOW_STAGES if _open[mouth] != 0 else 0


func _seal_wanted(mouth: int) -> int:
	return SEAL_FRAMES + RUNE_STAGES if _sealed[mouth] != 0 else 0


func _any_glow() -> bool:
	return _glowing > 0


## Every mouth on `grid`'s walkways, found once a biome (none in a world with no places).
func _find(grid: RoomGrid, places: int) -> void:
	_found_places = places
	_read_due = true
	_found_world = _world_now()
	_areas.clear()
	_rooms.resize(0)
	_ways.resize(0)
	_first.resize(0)
	_wide.resize(0)
	_lights.clear()
	if grid == null or not grid.has_mouths():
		_size_lists()
		return
	_first.resize(places + 1)
	for place in places:
		_first[place] = _areas.size()
		if pieces != null and not pieces.is_walkway(place):
			continue
		_find_in(grid, place, places)
	_first[places] = _areas.size()
	_size_lists()
	# A world laid (a new biome, a restore's) is drawn as it stands, never played in: every mouth read.
	_read_mouths(grid, 0, _areas.size())
	for mouth in _areas.size():
		_glow[mouth] = _glow_wanted(mouth)
		_seal[mouth] = _seal_wanted(mouth)
		if _glow[mouth] > 0:
			_glowing += 1
	# Each at what it wants: none moves.
	_listed.fill(0)
	_moving_count = 0
	queue_redraw()


## The mouths on place `place`: each run of mouth cells, by rows of whole cells.
func _find_in(grid: RoomGrid, place: int, places: int) -> void:
	var rect: Rect2 = grid.place_rect(place)
	var cell: float = RoomGrid.WALL_CELL
	var cols: int = ceili(rect.size.x / cell)
	var rows: int = ceili(rect.size.y / cell)
	# The mouth cells no run has taken yet.
	var left: PackedByteArray = grid.mouth_mask(rect, cols, rows)
	var at: int = left.find(1)
	while at >= 0:
		var x: int = at % cols
		var y: int = at / cols
		# The run: as far right as mouth cells go, then as far down as every cell of it is one.
		var x1: int = x
		while x1 + 1 < cols and left[y * cols + x1 + 1] != 0:
			x1 += 1
		var y1: int = y
		while y1 + 1 < rows and _row_is_left(left, (y1 + 1) * cols, x, x1):
			y1 += 1
		for ty in range(y, y1 + 1):
			for tx in range(x, x1 + 1):
				left[ty * cols + tx] = 0
		var area := Rect2i(Vector2i(rect.position + Vector2(x, y) * cell), Vector2i(Vector2(x1 - x + 1, y1 - y + 1) * cell))
		_areas.append(area)
		var room: int = _room_touching(grid, Rect2(area).get_center(), places)
		_rooms.append(room)
		_ways.append(place)
		_wide.append(1 if area.size.x > area.size.y else 0)
		_lights.append(_light_of(room))
		at = left.find(1, at + 1)


static func _row_is_left(left: PackedByteArray, row: int, x0: int, x1: int) -> bool:
	for x in range(x0, x1 + 1):
		if left[row + x] == 0:
			return false
	return true


## The room (not a walkway) whose place holds `at`, else one within TOUCH of it (-1: none): the
## rooms' places touch (the short bridges, 2026-12-08), so the room a mouth is in goes first.
func _room_touching(grid: RoomGrid, at: Vector2, places: int) -> int:
	var near: int = -1
	for place in places:
		if pieces != null and pieces.is_walkway(place):
			continue
		var rect: Rect2 = grid.place_rect(place)
		if rect.has_point(at):
			return place
		if near < 0 and rect.grow(RoomHearingScript.TOUCH).has_point(at):
			near = place
	return near


func _light_of(room: int) -> PackedColorArray:
	var kind: RoomKind = pieces.kind_of(room) if pieces != null else null
	var material: StringName = kind.light if kind != null and kind.light != &"" else DEFAULT_LIGHT
	var shades: PackedColorArray = Palette.shades_of(material)
	return shades if shades.size() == 3 else Palette.shades_of(DEFAULT_LIGHT)


func _size_lists() -> void:
	var n: int = _areas.size()
	_glow.resize(n)
	_glow.fill(0)
	_flare.resize(n)
	_flare.fill(-1)
	_flare_at.resize(n)
	_seal.resize(n)
	_seal.fill(0)
	_open.resize(n)
	_open.fill(0)
	_key_for.resize(n)
	_key_for.fill(UNREAD)
	_sealed.resize(n)
	_sealed.fill(0)
	_moving.resize(n)
	_moving_count = 0
	_listed.resize(n)
	_listed.fill(0)
	_glowing = 0


func _draw() -> void:
	# Feel draws this again as what is seen changes, the skulls with it.
	_skull_layer.queue_redraw()
	# Everything below is in art pixels (DETAIL a world pixel each way).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / float(DETAIL))
	if _by_place():
		# The near places' mouths alone, in their order (far past every view, `near_places`: drawn
		# again the frame it comes near).
		for at in near_places.near_count:
			var place: int = near_places.near_list[at]
			for mouth in range(_first[place], _first[place + 1]):
				_draw_mouth(mouth)
	else:
		for mouth in _areas.size():
			_draw_mouth(mouth)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_mouth(mouth: int) -> void:
	if unseen != null and unseen.hides(Rect2(_areas[mouth]).get_center()):
		return
	if _glow[mouth] > 0:
		_draw_shimmer(mouth)
	if _flare[mouth] >= 0:
		_draw_flare(mouth)
	if _seal[mouth] > 0:
		_draw_seal(mouth)


## The dotted line along the mouth's middle and its glints, in the shades its glow has come to: a dot
## an art pixel thick every 4 world pixels, a glint GLINT world pixels long, thin at its tail and two
## art pixels thick at its head, its last two art pixels lit at the full glow.
func _draw_shimmer(mouth: int) -> void:
	var area: Rect2i = _areas[mouth]
	var wide: bool = _wide[mouth] != 0
	var length: int = (area.size.x if wide else area.size.y) * DETAIL
	var lights: PackedColorArray = _lights[mouth]
	var glow: int = _glow[mouth]
	var every: int = GLINT_EVERY * DETAIL
	var glint_long: int = GLINT * DETAIL
	var shift: int = _shimmer_frame * every / SHIMMER_FRAMES
	for along in length:
		var glint: int = (along - shift + length * every) % every
		if glint < glint_long and glow >= 2:
			var head: bool = glint >= glint_long - DETAIL
			var colour: Color = lights[2] if head and glow >= GLOW_STAGES else lights[1]
			_art_pixel(area, wide, along, 0, colour)
			if glint >= DETAIL:
				_art_pixel(area, wide, along, 1, colour)
		elif along % (4 * DETAIL) < DETAIL:
			_art_pixel(area, wide, along, 0, lights[0])


## The flare: a lens along the mouth, as long and thick as its stage, its core white-hot at the peak,
## worked out at the middle of each art pixel so its ends step by the finer pixel.
func _draw_flare(mouth: int) -> void:
	var area: Rect2i = _areas[mouth]
	var wide: bool = _wide[mouth] != 0
	var stage: int = FLARE_STAGES[_flare[mouth]]
	var lights: PackedColorArray = _lights[mouth]
	var start: int = area.position.x if wide else area.position.y
	var middle: float = float(_flare_at[mouth] - start) + 0.5
	var length: int = (area.size.x if wide else area.size.y) * DETAIL
	var side: float = 1.0 / float(DETAIL)
	var thick: float = float(stage) - 0.5
	var reach: float = float(stage * 3) + 0.5
	var low: int = maxi(floori((middle - reach) * DETAIL), 0)
	var high: int = mini(ceili((middle + reach) * DETAIL), length)
	for across in range(-stage * DETAIL, stage * DETAIL):
		# How far the art row's middle is from the mouth's middle line (world pixels).
		var off: float = absf((float(across) + 0.5) * side - 0.5)
		if off >= thick:
			continue
		var half: float = float(stage * 3) - off * 2.0
		for along in range(low, high):
			var from_middle: float = absf((float(along) + 0.5) * side - middle)
			if from_middle > half + 0.5:
				continue
			var colour: Color = lights[2] if from_middle < half - 1.0 else lights[1]
			if stage == FLARE_STAGES[FLARE_PEAK] and off < 0.5 and from_middle <= 1.5:
				colour = Palette.WHITE_HOT
			_art_pixel(area, wide, along, across, colour)


## The seal's bars, dropped in from above by its step (by art pixels), each lit on its top-left side
## and shaded on the other, then its rune in the room's light.
func _draw_seal(mouth: int) -> void:
	var area := Rect2i(_areas[mouth].position * DETAIL, _areas[mouth].size * DETAIL)
	var wide: bool = _wide[mouth] != 0
	var bars: int = mini(_seal[mouth], SEAL_FRAMES)
	var bar_w: int = BAR * DETAIL
	var gap: int = BAR_GAP * DETAIL
	if wide:
		# A mouth across the screen: bars standing up its depth, growing down from its top edge.
		var down: int = (area.size.y * bars) / SEAL_FRAMES
		var at: int = gap / 2
		while at + bar_w <= area.size.x:
			StoneBarsScript.draw(self, Rect2i(area.position.x + at, area.position.y, bar_w, down), true, bar_colours)
			at += bar_w + gap
	else:
		# A mouth up the screen: a portcullis of bars across its depth, slid down from above.
		var lowered: int = area.size.y - (area.size.y * bars) / SEAL_FRAMES
		var at: int = gap / 2
		while at + bar_w <= area.size.y:
			var y: int = at - lowered
			if y >= 0:
				StoneBarsScript.draw(self, Rect2i(area.position.x, area.position.y + y, area.size.x, bar_w), false, bar_colours)
			at += bar_w + gap
	var rune: int = _seal[mouth] - SEAL_FRAMES
	if rune <= 0:
		return
	var lights: PackedColorArray = _lights[mouth]
	var colour: Color = Palette.OUTLINE if rune == 1 else lights[rune - 1]
	var lit: Color = Palette.OUTLINE if rune == 1 else lights[2]
	var corner: Vector2i = (Vector2i(Rect2(_areas[mouth]).get_center()) - Vector2i(RUNE_SIDE / 2, RUNE_SIDE / 2)) * DETAIL
	for y in RUNE_2X.size():
		var line: String = RUNE_2X[y]
		for x in line.length():
			if line[x] != ".":
				draw_rect(Rect2(corner + Vector2i(x, y), Vector2i.ONE), lit if line[x] == "+" else colour)


## One art pixel `along` the mouth's long side (art pixels from its start) and `across` its middle
## line (art rows; 0 and 1 are the world pixel of its middle line), in `colour`.
func _art_pixel(area: Rect2i, wide: bool, along: int, across: int, colour: Color) -> void:
	draw_rect(Rect2(art_point(area, wide, along, across), Vector2.ONE), colour)


## The art pixel (art coordinates) `along` the mouth `area`'s long side and `across` its middle line.
static func art_point(area: Rect2i, wide: bool, along: int, across: int) -> Vector2:
	if wide:
		return Vector2(area.position.x * DETAIL + along, (area.position.y + area.size.y / 2) * DETAIL + across)
	return Vector2((area.position.x + area.size.x / 2) * DETAIL + across, area.position.y * DETAIL + along)


## The world laid last (Feel's room hearing's count; 0 without it).
func _world_now() -> int:
	return pieces.world() if pieces != null else 0
