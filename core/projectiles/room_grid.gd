class_name RoomGrid
extends RefCounted
## The grid of the room's cells (WALL_CELL pixels a side, over the projectile manager's bounds): the
## room's walls and the solid shots' stones on them, its mouths (connected biomes CB2, below), its
## holes, and the ground of the bodies that cannot move (their footprints); and what is asked of them:
## where a shot meets a wall (`wall_hit`, `clip_to_walls`, `line_clear`), what is in sight (`sight_clear`), where a
## body slides (`slide_body`), stands (`circle_blocked`, `nearest_ground`) or walks (`ground_clear`,
## `walk_clear`, `clear_run`, `walk_blocked`), and where it would fall (`is_hole`, `touches_hole`). The projectile
## manager's (hit batch B1, docs/milestones/hit-batch.md): it sizes the grid with its bounds
## (`size_to`), lays the walls and holes of a room as Flow hands them (`set_walls`, `add_wall_body`,
## `add_hole_body`, `set_holes_outside`; a biome's pieces as `BiomeWorld` lays them: `add_wall`,
## `add_hole`, `cut`, `add_mouth`, `wall_outside`), and marks its solid shots' cells (`lay_solid`,
## `mark_cells`). The game asks the grid itself, through `grid()` (hit batch B2); the manager's
## one-line forwards of the same names are kept for the tests.
##
## **A mouth** (connected biomes CB2, docs/milestones/connected-biomes.md, "Cells"): the doorway
## where a bridge meets a room, MOUTH_CELL in the wall grid. It is a wall to shots (`wall_hit`, and
## the native hit pass, which reads any byte but 0 as a wall), to a body not driven by a wizard and
## to whatever stands, lands or runs up (`circle_blocked`, `clear_run`) and to an AI's line of fire
## (`line_clear`: a shot ends there); it is open to a wizard's walk (`slide_body`'s
## `through_mouths`) and to sight (`sight_clear`).
##
## **The void and built walls** (Void Step, the owner, 2026-12-09): the dark between a biome's pieces
## (`wall_outside`) and a piece's ground's edge off its slab (`add_wall`'s `built` false, as `BiomeWorld`
## lays `PieceShape.edge_walls`) are the void: a room wall (ROOM_CELL) and no more. Every other wall,
## a room's own (`add_wall`), a shut mouth (`shut_mouth`) and the grid's outer ring round the void
## (`wall_outside`: nobody walks out of the bounds, where the slide finds no wall) is built as well
## (BUILT_CELL). To everything it is a wall as ever; a body that walks the void (a Void Step's wearer:
## the walks' `void_walk`, `Mover.walks_void`) minds every bit but the room's (`walk_mask`), so it
## crosses the void and stops at every built wall, a mouth as it would, and a solid shot's stone.
## A room's holes count as the void to it too (the owner, 2026-12-09): its walk minds no hole
## (`walk_body`: no WALK_HOLES handed the kernel, one slide), so it walks over them and never falls in.
## The bits are handed to the native kernel as any mask and flags are, so it needs nothing of it.
##
## **Places and seals** (connected biomes CB3, "Room life"): a biome's rooms and bridges are its
## places (`add_place`, by number: the rooms first, then the bridges, as `BiomeWorld` lays them), so
## what stands or flies anywhere knows which place it is in (`place_at`; -1 outside them all, and
## everywhere in a world with none: a row run's room). A place may be sealed (`set_sealed`: a fight
## under way in a room, Flow's state, told here again after a restore): nothing leaves a sealed place,
## a wizard's walk neither (`Actor.passes_mouths`), nor a movement spell, a swap or a portal
## (`may_cross`); from outside, a wizard still walks in (the seal is one way). A place is awake or
## asleep as Flow's room life says (`set_awake`, told each tick and again after a restore), for the
## areas that step a place's own things only while it is awake (the cover, connected biomes CB3b). A move across a mouth
## goes along a way a body could walk (`walk_way_clear`: no wall but mouths on its segment).
##
## **The room's layers are not state** (connected biomes CB2, "The wall grid"): a biome-wide grid
## would put megabytes into every hash and snapshot. The walls, mouths and holes are laid from the
## room or the biome map, which are state, by whoever lays them (Flow, `BiomeWorld`), and laid again
## by them after a snapshot where the place differs; so they are DERIVED, with the grids worked out
## from the state (the walking grid, the footprints' counts). What changes in play is state: each
## footprint (`set_footprint`) and each solid shot's cells (the manager's `Solid.cells`). After a
## restore `rebuild_derived` takes the solid shots' counts out of the wall grid and lays the
## footprints again, and the manager lays its solid shots' cells back (`relay_solid`). The native
## hit pass reads its wall cells (`ShotKernel`, `GRID_FIELDS`), and `WallSlide` is handed them for a
## body's move.
##
## **Laying** (perf plan T4-11i; core/sim/README.md, "Laying"): the room's layers (its bounds, walls,
## mouths, holes and places) are laid on the main thread with the tick parked (a world swapped inside
## `TreeLater.on_main`, a run begun at the open, a snapshot restored, between ticks), never in a step,
## so the frame may read them as they are. Each laying function begins with its check
## (`SimDoors.LAYINGS`, `SimDoors.laid`). A door shut or opened (`shut_mouth`) is no laying: it is
## state, written in the steps, and the frame asks it of the view.
##
## **A relay's window** (open-world OW10c): a biome's pieces laid or freed lay again only the cells
## they reach (`BiomeWorld.lay_pieces`). `open_relay` takes those cells' layers out (the marks and the
## solid shots' counts, the void's, the shut mouths' and the holes; the places and the footprints
## stay) and opens a window over them: until `close_relay` every layer's writer
## (`add_wall`, `add_mouth`, `shut_mouth`, `cut`, `wall_outside`, `build_unlaid`, `add_hole`,
## `relay_solid`) writes only inside it, so the whole lay told again, every piece and
## every area's layer, changes the window's cells alone. Each writer's write to a cell reads that cell
## alone, so the window's cells come out as a whole relay lays them, byte for byte
## (tests/gameplay/flow/test_relay_window.gd). The flags `has_walls` and `has_mouths` only grow in a
## window: a stale one answers as the whole relay's would (no cell has the bit it looks for).
## `has_holes` changes how a body walks, so every laying ends by telling it from the cells
## (`settle_holes`).
## The writers' cell loops run in the native module where it is loaded (`BodyKernel`'s relay,
## native/src/grid_relay.cpp: `_marks_box`, `gd_lay_one`, `gd_middle_runs`, `_drop_marks`' window),
## the GDScript kept as the reference and the fallback; a piece's lists are laid in one call each
## (`lay_rects`). tests/core/test_native_relay.gd compares the two byte for byte.
##
## **The views' copy** (perf plan T4-10f): `view` (core/projectiles/room_grid_view.gd) is what the
## drawn frame asks for the live answers (`is_sealed`, `is_awake`, `is_shut_mouth`). Attached
## (today) it is the grid's own; detached (`detach_view`, for the tick's thread) a copy the tick's
## end fills (`hand_view`, which the manager calls): the seals, the sleep and the shut mouths' cells
## (`_shut_cells`, kept beside the wall grid as its cells change), never the wall grid.

const ActorsScript := preload("res://core/actors/actors.gd")
const NativeScript := preload("res://core/native/native.gd")

const ACTORS: int = ActorsScript.ACTORS
## The cell size in pixels. Walls are rounded out to whole cells, so they are exact when their
## edges are multiples of it (room tiles are 32 px).
const WALL_CELL: float = 8.0
## How many rings of cells `nearest_ground` looks out (12 cells: 96 px).
const NEAREST_GROUND_RINGS: int = 12
## A room wall's mark in the wall grid.
const ROOM_CELL: int = 128
## A mouth's mark in the wall grid (connected biomes CB2): a wall to shots and to bodies no wizard
## drives, open to a wizard's walk and to sight.
const MOUTH_CELL: int = 64
## A built wall's mark in the wall grid (Void Step, the class doc): beside ROOM_CELL on every wall
## but the void's; a body that walks the void stops at it.
const BUILT_CELL: int = 32
## The bits below the marks count the solid shots on a cell, up to this many.
const SOLID_MOST: int = 31
## Every mark of a cell (the room's, the mouth's and the built one), the bits the counts never reach.
const MARKS: int = ROOM_CELL | MOUTH_CELL | BUILT_CELL
## ROOM_CELL and MOUTH_CELL in each of eight cells read as one number (`_change_marks`). The
## room's is past the most a whole number holds and wraps to the same eight bytes (bit 7 of each),
## which tests/core/test_room_grid_view.gd holds by the bytes laid.
const ROOM_EIGHT: int = ROOM_CELL * 0x0101010101010101
const MOUTH_EIGHT: int = MOUTH_CELL * 0x0101010101010101
const BUILT_EIGHT: int = BUILT_CELL * 0x0101010101010101
## A 1 in each of eight cells of the void's grid (`_void_cells`, `_change_marks`).
const VOID_EIGHT: int = 0x0101010101010101
## The bits a wizard's walk and sight see as walls: all but the mouth's.
const PAST_MOUTHS: int = 255 & ~MOUTH_CELL
## The bits a shot that crosses the void sees as walls (Void Step, the owner, 2026-12-09: "Spells can
## also cross if a player has the relic"; `shot_hit`): all but the room's (the void) and the mouth's
## (its wearer walks through a doorway, so its spells do): a built wall, a shut door and a solid
## shot's stone stop it.
const PAST_VOID: int = 255 & ~ROOM_CELL & ~MOUTH_CELL

## `walk_body`'s handing of the grid to the native kernel (sim-native SN1): what the grid has laid.
const WALK_WALLS: int = 1
const WALK_FOOTPRINTS: int = 2
const WALK_HOLES: int = 4
## `walk_body`'s answer (its z): the body's end is over a hole (`is_hole`), or, not over one, its
## circle of `reach` there touches a hole (`touches_hole`).
const WALKED_OVER_HOLE: int = 1
const WALKED_NEAR_HOLE: int = 2

## Not state: the room's layers (its bounds, walls, mouths and holes), laid from the room or the biome
## map by whoever lays them, and the grids worked out from the state (the footprints' counts, the
## walking grid), set up again in `rebuild_derived` (see the class doc).
## The places, their seals and their sleep too (`add_place`, `set_sealed`, `set_awake`): laid from
## the biome map and Flow's room state by whoever lays them.
const DERIVED: Array[StringName] = [&"_bounds", &"_wall_w", &"_wall_h", &"_wall_cells", &"_void_cells", &"_has_walls", &"_has_mouths", &"_ground_cells", &"_cover_cells", &"_footprint_missed", &"_hole_cells", &"_has_holes", &"_walk_cells", &"_place_rects", &"_sealed", &"_asleep", &"_awake", &"places_laid", &"_place_w", &"_place_h", &"_place_cells", &"_place_over", &"_place_mixed", &"_place_touched", &"_place_whole", &"_whole_due", &"_no_ground", &"_shut_cells", &"view", &"_window", &"_inside", &"_taken", &"_relay_kernel", &"_rim", &"_outside_cells", &"_has_outside"]
## What `place_at` answers outside every place (and everywhere in a world with none).
const NO_PLACE: int = -1
## `find_places`' mark for a body the native pass leaves to GDScript (one of another manager).
const ASK_GDSCRIPT: int = -2
## The side of a cell of the places' lookup (`place_at`), in pixels: a biome's pieces stand on the
## 32 px grid (`PieceShape.GRID`), so nearly every cell lies in one place.
const PLACE_CELL: float = 32.0
## `whole_places`' code for a square whose points `place_at` must be asked about one by one.
const WHOLE_ASK: int = 255

## The area the grid covers: the projectile manager's bounds (`size_to`).
var _bounds: Rect2 = Rect2(-1024.0, -1024.0, 2048.0, 2048.0)
## The wall grid over the bounds: one byte per WALL_CELL cell, 0 for open: ROOM_CELL for a room
## wall, plus one for every solid shot lying on it (`set_solid`).
var _wall_w: int = 1
var _wall_h: int = 1
var _wall_cells: PackedByteArray = PackedByteArray()
var _has_walls: bool = false
## True while a mouth lies in the wall grid (`add_mouth`).
var _has_mouths: bool = false
## The cells that are a shut mouth (`is_shut_mouth`: MOUTH_CELL and ROOM_CELL both), kept by the one
## writer of a cell's marks (`_change_marks`, and `_drop_marks` for all at once), whoever asks it
## (`shut_mouth`, a wall laid over a mouth, `cut`, `clear_walls`): the small live set the views'
## copy takes in place of the wall grid (`RoomGridView`). Read by no step.
var _shut_cells: Dictionary[int, bool] = {}
## By wall cell, 1 where it is a room's wall that is no mouth (its marks are ROOM_CELL alone): the
## void's own grid (perf plan T4-11i), which the frame reads every frame (`RoomGridView.is_void_wall`,
## where a laid piece shows the void: gameplay/feel/void_edges.gd). Kept by the one writer of the
## marks (`_change_marks`, `_drop_marks`), so only a laying writes it: a door (`shut_mouth`) changes
## mouth cells alone, which it never holds, and the solid shots' counts are not in it. A byte a cell
## beside the wall grid, never copied.
var _void_cells: PackedByteArray = PackedByteArray()
## What the views read of the live answers (perf plan T4-10f, core/projectiles/room_grid_view.gd):
## the grid's own arrays attached (today), a copy filled at each tick's end detached (`hand_view`).
var view: RoomGridView = null
## The ground (`set_footprint`): per wall cell, how many footprints lie on it; per actor, its
## footprint's centre and half its size (a circle: its radius twice, and `_footprint_round` 1; shots
## pass over it: `_footprint_low` 1;
## nothing laid: no size); how many are laid (the walk asks it first); and the cells a footprint
## could not count when it was laid (255 already on them), by actor, so it never takes them out
## either and the counts stay exact (empty but on a crowded cell).
var _ground_cells: PackedByteArray = PackedByteArray()
## As `_ground_cells`, of the footprints that shots stop at too: all but the low ones (`set_footprint`'s
## `low`: a pond, a low wall, a cut hedge). What a line of fire and cover read (`ground_clear`).
var _cover_cells: PackedByteArray = PackedByteArray()
var _footprint_at: PackedVector2Array = PackedVector2Array()
var _footprint_half: PackedVector2Array = PackedVector2Array()
var _footprint_round: PackedByteArray = PackedByteArray()
var _footprint_low: PackedByteArray = PackedByteArray()
var _footprints_laid: int = 0
var _footprint_missed: Dictionary = {}
## The holes (`set_holes`, hub rework HR-H1: a room's `RoomBase.HOLE_LAYER` bodies): per wall cell, 1
## where the room has a hole (a wall over one wins: walking and every move stop at the wall, and
## `is_hole` says no); whether there are any. And the grid a walk slides on (`slide_body`): per cell,
## 1 where there is ground (`_ground_cells`) or a hole, kept up to date wherever either changes, so
## the native kernel is handed one grid of each and stays as it is. All state, as the wall and
## ground grids are (Flow lays nothing again when a snapshot is restored into the room it is in).
var _hole_cells: PackedByteArray = PackedByteArray()
## The holes that are no pit of the room but the void round it (`set_holes_outside`), and whether there
## are any: what stops a body that hovers (`_floor_of`). Its size is the grid's from when it is laid.
var _outside_cells: PackedByteArray = PackedByteArray()
var _has_outside: bool = false
var _has_holes: bool = false
var _walk_cells: PackedByteArray = PackedByteArray()
## A ground grid with nothing on it, as big as the wall grid: what a body in the air slides on
## beside the walls (`fly_body`). Made when first asked for, and again when the grid's size changes.
var _no_ground: PackedByteArray = PackedByteArray()
## The places (`add_place`): each one's world rectangle, by number, and 1 where it is sealed.
var _place_rects: Array[Rect2] = []
var _sealed: PackedByteArray = PackedByteArray()
## 1 where a place sleeps (Flow's room life, `set_awake`).
var _asleep: PackedByteArray = PackedByteArray()
## The places awake, lowest first (`awake_places`): kept by `set_awake`, so an area that steps only an
## awake place's things walks these, never every place of the world (dormant pieces, the owner,
## 2026-12-13: "Far away rooms should not impact performance").
var _awake: PackedInt32Array = PackedInt32Array()
## Counts up whenever a place is added or every place goes (`add_place`, `clear_places`): a reader
## that keeps something worked out from the places' rectangles works it out again when it changed.
var places_laid: int = 0
## The places by PLACE_CELL square over the bounds (its middle's place, plus one; 0 for none), so
## `place_at` asks one cell (a body's move, every shot of a tick) and only checks that place.
var _place_w: int = 0
var _place_h: int = 0
var _place_cells: PackedByteArray = PackedByteArray()
## 1 for a place that wins where it overlaps another (`add_place`'s `over`: a bridge over a room's
## lip, connected biomes CB8), and 1 for a PLACE_CELL square such a place reaches into at all (there
## `place_at` asks those places first).
var _place_over: PackedByteArray = PackedByteArray()
var _place_mixed: PackedByteArray = PackedByteArray()
## 1 for a PLACE_CELL square any place reaches into at all: a point in a square no place reaches is in
## no place, answered at once (a shot over the void between the rooms, every tick; the performance
## pass, 2026-11-20: it walked every place twice).
var _place_touched: PackedByteArray = PackedByteArray()
## By PLACE_CELL square, what `place_at` answers for every point in it (`whole_places`): 0 no place,
## a place plus one (places 0 to 253; a later one is always asked) when the square lies wholly in the place `place_at` finds there, or
## WHOLE_ASK when its points may differ; worked out when first asked after the places changed.
var _place_whole: PackedByteArray = PackedByteArray()
var _whole_due: bool = true
## The relay's window (open-world OW10c, `open_relay`): disjoint boxes of wall cells; while any is open,
## every layer's writer writes only inside them. Empty: no relay open, the writers write anywhere.
var _window: Array[Rect2i] = []
## Scratch for `wall_outside` and `build_unlaid` (a byte a cell, kept as long as the grid), and the
## hole cells a relay's window took (`open_relay`).
var _inside: PackedByteArray = PackedByteArray()
var _taken: PackedInt32Array = PackedInt32Array()

## A rectangle's layer (`lay_rects`, the native relay's `op`): a built wall (`add_wall`), the void's wall
## (`add_wall` not built), a mouth (`add_mouth`), a cut (`cut`) or a hole (`add_hole`).
const LAY_WALL: int = 0
const LAY_VOID: int = 1
const LAY_MOUTH: int = 2
const LAY_CUT: int = 3
const LAY_HOLE: int = 4
## What a writer's call laid (`_lay_one`, the native relay's answer): a wall cell, a mouth, a hole.
const LAID_WALLS: int = 1
const LAID_MOUTHS: int = 2
const LAID_HOLES: int = 4
## The native module's `BodyKernel` for the layers' writers (the relay, open-world OW10c: `_marks_box`,
## `_lay_one`, `lay_rects`, `_drop_marks`' window, `wall_outside`'s and `build_unlaid`'s runs), checked
## to hold the grid's numbers (`relay_configure`), or null (no module, or switched off by a test): this
## machine's choice, never a result's. The GDScript is the reference it mirrors to the bit
## (tests/core/test_native_relay.gd).
static var _relay_kernel: Object = _native_relay()
## The eight ways round a circle `circle_blocked` looks along (`DMath.from_angle` of each eighth of a
## turn), worked out once (when the script loads, so no thread meets it half made): a wisp swarm asks
## it hundreds of times a step.
static var _rim: PackedVector2Array = _rim_points()

## Whether the layers' writers run in the native module's kernel.
static func native_relay_on() -> bool:
	return _relay_kernel != null


## Run the layers' writers in the native module's kernel (when it is loaded) or in GDScript.
static func use_native_relay(on: bool) -> void:
	_relay_kernel = _native_relay() if on else null


static func _native_relay() -> Object:
	var kernel: Object = NativeScript.body_kernel()
	# A library built before the relay was added runs the GDScript, as does one whose numbers differ.
	if kernel == null or not kernel.has_method(&"relay_marks") or not kernel.call(&"relay_configure", {"WALL_CELL": WALL_CELL, "ROOM_CELL": ROOM_CELL, "MOUTH_CELL": MOUTH_CELL, "BUILT_CELL": BUILT_CELL, "LAY_WALL": LAY_WALL, "LAY_VOID": LAY_VOID, "LAY_MOUTH": LAY_MOUTH, "LAY_CUT": LAY_CUT, "LAY_HOLE": LAY_HOLE, "LAID_WALLS": LAID_WALLS, "LAID_MOUTHS": LAID_MOUTHS, "LAID_HOLES": LAID_HOLES}):
		return null
	return kernel


func _init() -> void:
	view = RoomGridView.new(self)
	_footprint_at.resize(ACTORS)
	_footprint_half.resize(ACTORS)
	_footprint_round.resize(ACTORS)
	_footprint_low.resize(ACTORS)
	size_to(_bounds)


## The grid over `rect` (the manager's `set_bounds`): every wall and hole gone; the footprints laid
## again in the new grid (they keep their place in the world).
func size_to(rect: Rect2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.size_to"))
	_bounds = rect
	_wall_w = maxi(ceili(rect.size.x / WALL_CELL), 1)
	_wall_h = maxi(ceili(rect.size.y / WALL_CELL), 1)
	_drop_marks(_wall_w * _wall_h)
	_hole_cells.resize(_wall_w * _wall_h)
	_hole_cells.fill(0)
	_has_holes = false
	_has_outside = false
	_walk_cells.resize(_wall_w * _wall_h)
	clear_places()
	clear_walls()
	_ground_cells.resize(_wall_w * _wall_h)
	_ground_cells.fill(0)
	_cover_cells.resize(_wall_w * _wall_h)
	_cover_cells.fill(0)
	_walk_cells.fill(0)
	_footprint_missed.clear()
	if _footprints_laid > 0:
		for actor in ACTORS:
			if _footprint_laid(actor):
				_lay_footprint(actor)


## Every wall (and every solid shot's stone) and every hole gone: a room's holes are laid with its
## walls (`set_holes`). The manager forgets which cells its solid shots lay on (they lay themselves
## again at their next step).
func clear_walls() -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.clear_walls"))
	_drop_marks()
	_has_walls = false
	_has_mouths = false
	clear_places()
	_drop_holes()


## Every wall, stone, mouth and hole gone as `clear_walls` takes them, the places kept with their
## seals and sleep, and the footprints' ground: the room's layers laid again over the same places
## (open-world OW10a: a biome's pieces laid or freed, `BiomeWorld.lay_pieces`). The manager's solid
## shots and the gates' marks are laid back by their owners, as after a restore.
func clear_layers() -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.clear_layers"))
	_drop_marks()
	_has_walls = false
	_has_mouths = false
	_drop_holes()


## Open a relay's window over the cells any part of `rects` (world rectangles) covers (the class doc):
## their layers taken out as `clear_layers` takes them, the places and the footprints kept,
## and every layer's writer bound to them until `close_relay`. Rectangles that meet are laid as their
## box together, so no cell is in two (a solid shot's stone is counted once); a window over most of
## the grid is the whole grid. Rectangles outside the grid open an empty window: nothing is written
## until it closes.
func open_relay(rects: Array[Rect2]) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.open_relay"))
	_window.clear()
	for rect: Rect2 in rects:
		var box: Rect2i = _cell_box(rect)
		if box.size.x > 0 and box.size.y > 0:
			_window.append(box)
	var merged: bool = true
	while merged:
		merged = false
		for i in _window.size():
			for j in range(i + 1, _window.size()):
				if _window[i].intersects(_window[j]):
					_window[i] = _window[i].merge(_window[j])
					_window.remove_at(j)
					merged = true
					break
			if merged:
				break
	if _window.is_empty():
		# Open, and over no cell.
		_window.append(Rect2i())
		return
	var area: int = 0
	for box: Rect2i in _window:
		area += box.get_area()
	if area * 2 > _wall_w * _wall_h:
		# Most of the grid (a biome's first trim frees half of it): the whole grid, as one box of
		# whole rows, which the writers lay as a whole relay does (no row by row).
		_window.clear()
		_window.append(Rect2i(0, 0, _wall_w, _wall_h))
	_drop_marks(-1, true)
	if _has_holes:
		_taken.clear()
		for box: Rect2i in _window:
			_ones_in(_hole_cells, _wall_w, box, _taken)
		for cell: int in _taken:
			_hole_cells[cell] = 0
			_walk_cells[cell] = 1 if _ground_cells[cell] != 0 else 0


## The relay's window closed (`open_relay`): the writers write anywhere again.
func close_relay() -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.close_relay"))
	_window.clear()


## True while a relay's window is open (`open_relay`).
func relay_open() -> bool:
	return not _window.is_empty()


## `has_holes` told from the hole cells as they lie (a laying's end, `BiomeWorld._lay_grid`): a window
## takes holes out without lowering it, and a body's walk takes another way while it holds
## (`walk_body`, `Actor.move`'s ground), so every laying, whole or windowed, ends with it the same.
func settle_holes() -> void:
	_has_holes = _hole_cells.find(1) >= 0


## True when a writer's write over world rectangle `rect` could land in the relay's window (any part
## of it in a box of the window; with none open, always): a laying lays only what reaches the window.
func relay_touches(rect: Rect2) -> bool:
	if _window.is_empty():
		return true
	var box: Rect2i = _cell_box(rect)
	for each: Rect2i in _window:
		if box.intersects(each):
			return true
	return false


## The wall cells any part of world rectangle `rect` covers, clipped to the grid (empty: none).
func _cell_box(rect: Rect2) -> Rect2i:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Rect2i()
	var x0: int = maxi(floori((rect.position.x - _bounds.position.x) / WALL_CELL), 0)
	var y0: int = maxi(floori((rect.position.y - _bounds.position.y) / WALL_CELL), 0)
	var x1: int = mini(ceili((rect.end.x - _bounds.position.x) / WALL_CELL), _wall_w)
	var y1: int = mini(ceili((rect.end.y - _bounds.position.y) / WALL_CELL), _wall_h)
	return Rect2i(x0, y0, x1 - x0, y1 - y0) if x1 > x0 and y1 > y0 else Rect2i()


## How many boxes a writer writes (`_clipped`): the window's, or one, the grid's, with none open.
func _window_boxes() -> int:
	return maxi(_window.size(), 1)


## The cells from (`x0`, `y0`) up to (`x1`, `y1`) a writer may write in the window's box `at`: all of
## them with no window open (`_window_boxes`). Empty (no area) where none.
func _clipped(at: int, x0: int, y0: int, x1: int, y1: int) -> Rect2i:
	if x1 <= x0 or y1 <= y0:
		return Rect2i()
	var box := Rect2i(x0, y0, x1 - x0, y1 - y0)
	return box if _window.is_empty() else box.intersection(_window[at])


## True when wall cell `cell` may be written (no window open, or it lies in one of its boxes).
func _in_window(cell: int) -> bool:
	if _window.is_empty():
		return true
	var at := Vector2i(cell % _wall_w, cell / _wall_w)
	for box: Rect2i in _window:
		if box.has_point(at):
			return true
	return false


## The cells of `cells` (a byte a cell, `width` a row) in `box` that hold 1, appended to `found` in cell
## order: a run search that jumps to the box's next row when it lands outside it, so a box costs about
## its rows and the ones in it, not a pass of every cell.
static func _ones_in(cells: PackedByteArray, width: int, box: Rect2i, found: PackedInt32Array) -> void:
	if box.size.x <= 0 or box.size.y <= 0:
		return
	var last: int = (box.end.y - 1) * width + box.end.x
	var cell: int = cells.find(1, box.position.y * width + box.position.x)
	while cell >= 0 and cell < last:
		var x: int = cell % width
		var y: int = cell / width
		if x < box.position.x:
			cell = cells.find(1, y * width + box.position.x)
		elif x >= box.end.x:
			cell = cells.find(1, (y + 1) * width + box.position.x)
		else:
			found.append(cell)
			cell = cells.find(1, cell + 1)


## The marks of the cells from (`x0`, `y0`) up to (`x1`, `y1`) changed as `_change_marks` changes them,
## a row at a time, inside the relay's window when one is open. True when any cell was in reach.
func _marks_box(x0: int, y0: int, x1: int, y1: int, add: int, take: int, need: int = 0, bar: int = 0) -> bool:
	if _relay_kernel != null:
		var native: int = _relay_kernel.call(&"relay_marks", self, x0, y0, x1, y1, add, take, need, bar)
		if native >= 0:
			return native == 1
	var wrote: bool = false
	for at in _window_boxes():
		var box: Rect2i = _clipped(at, x0, y0, x1, y1)
		if box.size.x <= 0 or box.size.y <= 0:
			continue
		wrote = true
		for y in range(box.position.y, box.end.y):
			_change_marks(y * _wall_w + box.position.x, box.size.x, add, take, need, bar)
	return wrote


## The views' copy holds the live answers as they are now (perf plan T4-10f): the manager calls it
## at each tick's end (`SimArea.hands_views`), and the grid where its places or walls are laid anew.
## The places' squares are worked out here too when they are due (`whole_places`), so the frame that
## asks first writes nothing. Nothing more while the view is attached: it is the grid's own.
func hand_view() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"RoomGrid.hand_view"))
	if _whole_due:
		_whole_due = false
		_work_out_whole()
	if view.detached:
		view.copy_from(self)


## The views read a copy of the live answers from now on (`RoomGridView.detach`), filled by
## `hand_view`: for a tick on a thread of its own (perf plan T4-11). Nothing in the game detaches yet.
func detach_view() -> void:
	view.detach(self)


## After a snapshot was restored (core/sim/README.md, "Snapshots"): the grids worked out from the
## state set up again. The solid shots' counts are taken out of the wall grid (the manager lays its
## solid shots' cells back after, `relay_solid`), and the footprints' ground and the walking grid are
## laid again from the footprints. The room's layers are the restored world's own, laid by whoever
## lays the room (the same room: as they were).
func rebuild_derived() -> void:
	if _wall_cells.size() != _wall_w * _wall_h:
		size_to(_bounds)
	# The counts alone: every mark stays (`_change_marks`).
	for cell in _wall_cells.size():
		_wall_cells[cell] &= ROOM_CELL | MOUTH_CELL | BUILT_CELL
	_ground_cells.fill(0)
	_cover_cells.fill(0)
	_footprint_missed.clear()
	for cell in _walk_cells.size():
		_walk_cells[cell] = _hole_cells[cell]
	for actor in ACTORS:
		if _footprint_laid(actor):
			_lay_footprint(actor)


## Lay a solid shot's `cells` back after a restore (`rebuild_derived`): one more on each. Cells this
## grid does not have (a world still sized for another room, which whoever lays it sizes again and
## relays: `BiomeWorld`) are left out.
func relay_solid(cells: PackedInt32Array) -> void:
	if cells.is_empty():
		return
	var size: int = _wall_cells.size()
	var all: bool = _window.is_empty()
	for cell in cells:
		if cell >= 0 and cell < size and (all or _in_window(cell)):
			_wall_cells[cell] += 1
	_has_walls = true


## The area the grid covers (`size_to`).
func bounds() -> Rect2:
	return _bounds


## True while anything lies in the wall grid (a room wall, a solid shot's stone).
func has_walls() -> bool:
	return _has_walls


## The room's and the mouth's marks of the `count` wall cells from `first` (a run of cells one after another) change:
## each cell that has every mark of `need` and none of `bar` is given the marks `add` and loses the
## marks `take` (ROOM_CELL, MOUTH_CELL, both or neither each); the solid shots' count in a cell's low
## bits stays. THE ONLY WRITER of a cell's marks, with `_drop_marks` for all of them at once: it
## keeps the shut mouths' cells (`_shut_cells`: both marks) with them, which the views' copy answers
## from (`RoomGridView`), and the void's grid (`_void_cells`: the room's mark alone). A new layer's
## writer calls it and cannot miss that rule
## (tests/core/test_room_grid_view.gd reads this script for a write of the marks anywhere else).
## The writers of the counts alone (`lay_solid`, `mark_cells`, `relay_solid`, `rebuild_derived`)
## never change a mark. A run and not a cell, so a room's walls cost no call a cell; and a wall's
## run (the room's mark added, nothing asked of the cell) is written eight cells a step, the mouths
## among the eight cell by cell first, since a shut mouth can come of those alone.
func _change_marks(first: int, count: int, add: int, take: int, need: int = 0, bar: int = 0) -> void:
	var both: int = ROOM_CELL | MOUTH_CELL
	add &= MARKS
	var keep: int = 255 & ~(take & MARKS)
	var cell: int = first
	var end: int = first + count
	if (add == ROOM_CELL or add == ROOM_CELL | BUILT_CELL) and keep == 255 and need == 0 and bar == 0:
		var add_eight: int = ROOM_EIGHT | (BUILT_EIGHT if add != ROOM_CELL else 0)
		# A wall laid (`add_wall`, `wall_outside`: a room's bulk), eight cells a step: the eight
		# gain the room's mark in one write, and no cell of them becomes a shut mouth but a mouth,
		# which is asked for first; the run's last few go cell by cell below.
		var last: int = end - 8
		while cell <= last:
			var eight: int = _wall_cells.decode_s64(cell)
			var mouths: int = eight & MOUTH_EIGHT
			if mouths != 0:
				# The mouths among these eight first, a cell at a time (each becomes a shut
				# mouth, kept below); the write after gives all eight the room's mark.
				_change_marks(cell, 8, add, 0, MOUTH_CELL)
			_wall_cells.encode_s64(cell, eight | add_eight)
			# The void's: each of the eight that is no mouth is a room's wall now (a mouth's bit 6
			# shifted to its byte's bit 0; MOUTH_EIGHT leaves the sign bit alone).
			_void_cells.encode_s64(cell, VOID_EIGHT & ~(mouths >> 6))
			cell += 8
	while cell < end:
		var was: int = _wall_cells[cell]
		if (was & need) == need and (was & bar) == 0:
			var now: int = (was | add) & keep
			if now != was:
				_wall_cells[cell] = now
				if (now & both) == both:
					_shut_cells[cell] = true
				elif (was & both) == both:
					_shut_cells.erase(cell)
				# The void's, written only where its answer changes (a door's mouth cells never).
				var walled: int = 1 if (now & both) == ROOM_CELL else 0
				if walled != _void_cells[cell]:
					_void_cells[cell] = walled
		cell += 1


## Every cell's marks and counts gone (`clear_walls`), and the shut mouths' cells with them: see
## `_change_marks`. With `cells`, the wall grid is `cells` long from now on (`size_to`): a grid
## sized anew keeps no cell either. `in_window`: the relay's window's cells alone (`open_relay`).
func _drop_marks(cells: int = -1, in_window: bool = false) -> void:
	if in_window and _relay_kernel != null and int(_relay_kernel.call(&"relay_drop", self)) >= 0:
		return
	if in_window:
		for box: Rect2i in _window:
			for y in range(box.position.y, box.end.y):
				_fill_run(_wall_cells, y * _wall_w + box.position.x, box.size.x, 0)
				_fill_run(_void_cells, y * _wall_w + box.position.x, box.size.x, 0)
		if not _shut_cells.is_empty():
			for cell: int in _shut_cells.keys():
				if _in_window(cell):
					_shut_cells.erase(cell)
		return
	if cells >= 0:
		_wall_cells.resize(cells)
		_void_cells.resize(cells)
	_wall_cells.fill(0)
	_void_cells.fill(0)
	_shut_cells.clear()


## A solid shot's stone from `a` to `b`, `reach` pixels round the segment, laid on every cell whose
## centre is within it and not already full of stones: each one counted and appended to `cells`, which
## is returned (packed arrays are copied when handed over: the caller keeps what comes back).
func lay_solid(a: Vector2, b: Vector2, reach: float, cells: PackedInt32Array) -> PackedInt32Array:
	var low: Vector2 = a.min(b) - Vector2(reach, reach) - _bounds.position
	var high: Vector2 = a.max(b) + Vector2(reach, reach) - _bounds.position
	for y in range(maxi(floori(low.y / WALL_CELL), 0), mini(ceili(high.y / WALL_CELL), _wall_h)):
		for x in range(maxi(floori(low.x / WALL_CELL), 0), mini(ceili(high.x / WALL_CELL), _wall_w)):
			var centre: Vector2 = _bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * WALL_CELL
			if Geometry2D.get_closest_point_to_segment(centre, a, b).distance_squared_to(centre) > reach * reach:
				continue
			var cell: int = y * _wall_w + x
			if (_wall_cells[cell] & SOLID_MOST) < SOLID_MOST:
				_wall_cells[cell] += 1
				cells.append(cell)
	_has_walls = _has_walls or not cells.is_empty()
	return cells


## As `lay_solid`, a round wall: every cell whose centre is within `reach` pixels of the circle
## `radius` round `at`. From a cell's half diagonal of `reach` on, no cell the circle crosses is left
## open, so nothing slips through it.
func lay_round(at: Vector2, radius: float, reach: float, cells: PackedInt32Array) -> PackedInt32Array:
	var wide: Vector2 = Vector2.ONE * (radius + reach)
	var low: Vector2 = at - wide - _bounds.position
	var high: Vector2 = at + wide - _bounds.position
	var near: float = maxf(radius - reach, 0.0)
	for y in range(maxi(floori(low.y / WALL_CELL), 0), mini(ceili(high.y / WALL_CELL), _wall_h)):
		for x in range(maxi(floori(low.x / WALL_CELL), 0), mini(ceili(high.x / WALL_CELL), _wall_w)):
			var off: float = (_bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * WALL_CELL).distance_squared_to(at)
			if off < near * near or off > (radius + reach) * (radius + reach):
				continue
			var cell: int = y * _wall_w + x
			if (_wall_cells[cell] & SOLID_MOST) < SOLID_MOST:
				_wall_cells[cell] += 1
				cells.append(cell)
	_has_walls = _has_walls or not cells.is_empty()
	return cells


## Add `by` (1 or -1) to the count of every cell in `cells` (a solid shot's stone).
func mark_cells(cells: PackedInt32Array, by: int) -> void:
	for cell in cells:
		_wall_cells[cell] += by


## Make these world rectangles holes (hub rework HR-H1, docs/milestones/hub-rework.md, "Holes"),
## replacing any set before: the cells whose any part they cover, as a wall's. A walk stops at a
## hole's lip (`slide_body`); a move done to a body or a dash crosses it (`slide_body`'s `crossing`);
## shots, rays, sight and the walls' checks never see it. Parts outside the bounds are ignored.
## Call it after `set_walls` or `clear_walls`, which remove the holes.
func set_holes(rects: Array[Rect2]) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.set_holes"))
	_drop_holes()
	for rect in rects:
		add_hole(rect)


## Take every hole out: the walking grid is the ground alone again.
func _drop_holes() -> void:
	_has_outside = false
	if not _has_holes:
		return
	# Only a hole's cell walks differently once it goes (a run search, not a pass of every cell).
	var cell: int = _hole_cells.find(1)
	while cell >= 0:
		_walk_cells[cell] = 1 if _ground_cells[cell] != 0 else 0
		cell = _hole_cells.find(1, cell + 1)
	_hole_cells.fill(0)
	_has_holes = false


## The world rectangle `rect` a hole (parts outside the grid ignored).
func add_hole(rect: Rect2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.add_hole"))
	_lay_one(LAY_HOLE, rect)


## Each of `rects` moved by `place` laid as layer `op` (`LAY_WALL` ... `LAY_HOLE`: `add_wall`,
## `add_mouth`, `cut`, `add_hole`), in order: a piece's list in one call (`BiomeWorld._lay_piece`), in
## the native module's kernel when it is loaded (`relay_rects`), else rectangle by rectangle.
func lay_rects(op: int, rects: Array[Rect2], place: Vector2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.lay_rects"))
	if rects.is_empty():
		return
	var laid: int = _relay_kernel.call(&"relay_rects", self, op, rects, place) if _relay_kernel != null else -1
	if laid < 0:
		laid = 0
		for rect: Rect2 in rects:
			laid |= gd_lay_one(op, Rect2(rect.position + place, rect.size))
	_laid(laid)


## World rectangle `rect` laid as layer `op` (`lay_rects`), in the native module's kernel when it is
## loaded (`relay_rect`), else `gd_lay_one`.
func _lay_one(op: int, rect: Rect2) -> void:
	var laid: int = _relay_kernel.call(&"relay_rect", self, op, rect) if _relay_kernel != null else -1
	_laid(laid if laid >= 0 else gd_lay_one(op, rect))


## The flags told what a writer laid (`LAID_*`): they only grow (the class doc, "A relay's window").
func _laid(laid: int) -> void:
	if (laid & LAID_WALLS) != 0:
		_has_walls = true
	if (laid & LAID_MOUTHS) != 0:
		_has_mouths = true
	if (laid & LAID_HOLES) != 0:
		_has_holes = true


## World rectangle `rect` laid as layer `op` (parts outside the grid ignored; inside the relay's window
## while one is open), the flags it raises answered (`LAID_*`, set by `_laid`): the reference the native
## relay (`BodyKernel.relay_rect`, native/src/grid_relay.cpp) mirrors line by line, and the fallback.
## - `LAY_WALL`, `LAY_VOID`: a room wall, built or the void (`add_wall`).
## - `LAY_MOUTH`: a mouth on every cell that is no wall yet (`add_mouth`): a gather door opened
##   (`shut_mouth`) never opens a wall.
## - `LAY_CUT`: the room walls, mouths and holes taken out (`cut`).
## - `LAY_HOLE`: a hole (`add_hole`).
func gd_lay_one(op: int, rect: Rect2) -> int:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return 0
	var x0: int = maxi(floori((rect.position.x - _bounds.position.x) / WALL_CELL), 0)
	var y0: int = maxi(floori((rect.position.y - _bounds.position.y) / WALL_CELL), 0)
	var x1: int = mini(ceili((rect.end.x - _bounds.position.x) / WALL_CELL), _wall_w)
	var y1: int = mini(ceili((rect.end.y - _bounds.position.y) / WALL_CELL), _wall_h)
	var laid: int = 0
	if op == LAY_WALL or op == LAY_VOID:
		if x1 > x0 and _marks_box(x0, y0, x1, y1, ROOM_CELL | (BUILT_CELL if op == LAY_WALL else 0), 0):
			laid = LAID_WALLS
		return laid
	if op == LAY_MOUTH:
		if x1 <= x0:
			return 0
		_marks_box(x0, y0, x1, y1, MOUTH_CELL, 0, 0, ROOM_CELL)
	elif op == LAY_CUT:
		_marks_box(x0, y0, x1, y1, 0, MARKS)
	for at in _window_boxes():
		var box: Rect2i = _clipped(at, x0, y0, x1, y1)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var cell: int = y * _wall_w + x
				if op == LAY_MOUTH:
					if (_wall_cells[cell] & MOUTH_CELL) != 0:
						laid = LAID_WALLS | LAID_MOUTHS
				elif op == LAY_CUT:
					_hole_cells[cell] = 0
					_walk_cells[cell] = 1 if _ground_cells[cell] != 0 else 0
				else:
					_hole_cells[cell] = 1
					_walk_cells[cell] = 1
					laid = LAID_HOLES
	return laid


## Make every cell of the grid whose middle lies outside `room` a hole, in a room with holes (hub
## rework HR-H2, docs/milestones/hub-rework.md, question 9: outside the room is the void, so a long
## dash off the edge falls). Nothing in a room with no holes. Flow calls it after laying the room's
## holes; the margin round the room the bounds keep for shots is the void too.
func set_holes_outside(room: Rect2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.set_holes_outside"))
	if not _has_holes:
		return
	_outside_cells.resize(_wall_w * _wall_h)
	_outside_cells.fill(0)
	_has_outside = true
	for cy in _wall_h:
		for cx in _wall_w:
			var middle: Vector2 = _bounds.position + (Vector2(cx, cy) + Vector2(0.5, 0.5)) * WALL_CELL
			if not room.has_point(middle):
				_hole_cells[cy * _wall_w + cx] = 1
				_walk_cells[cy * _wall_w + cx] = 1
				_outside_cells[cy * _wall_w + cx] = 1


## True when `point` is in the void round the room (`set_holes_outside`), or off the grid of a room that
## has one: a hole no hover crosses.
func is_outside(point: Vector2) -> bool:
	if not _has_outside:
		return false
	var cx: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var cy: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	return cx < 0 or cx >= _wall_w or cy < 0 or cy >= _wall_h or _outside_cells[cy * _wall_w + cx] != 0


## True when the room has a hole (`set_holes`) at `point` that no wall covers (a wall over a hole
## wins: a Wall card's stones over a crack are a wall while they stand). Outside the grid: a hole in
## a room with holes (question 9: the void goes on), none in a room with none.
func is_hole(point: Vector2) -> bool:
	if not _has_holes:
		return false
	var cx: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var cy: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	if cx < 0 or cx >= _wall_w or cy < 0 or cy >= _wall_h:
		return true
	var cell: int = cy * _wall_w + cx
	return _hole_cells[cell] != 0 and _wall_cells[cell] == 0


## Where place `place` shows floor in `w` by `h` squares of `step` pixels from `rect`'s corner (world),
## each read at its middle, row by row: 1 where that point is in the place (`place_at`), on no room
## wall (`cell_at`'s ROOM_CELL) and over no hole (`is_hole`), else 0. The three asks made here, the
## cheap ones first (the party map reads every piece's floor as a world is laid:
## gameplay/feel/party_map_view.gd, `floor_of`).
func floor_mask(place: int, rect: Rect2, w: int, h: int, step: float) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(maxi(w, 0) * maxi(h, 0))
	for y in h:
		var at_y: float = rect.position.y + (float(y) + 0.5) * step
		var cy: int = floori((at_y - _bounds.position.y) / WALL_CELL)
		var py: int = floori((at_y - _bounds.position.y) / PLACE_CELL)
		for x in w:
			var at_x: float = rect.position.x + (float(x) + 0.5) * step
			var cx: int = floori((at_x - _bounds.position.x) / WALL_CELL)
			var inside: bool = cx >= 0 and cx < _wall_w and cy >= 0 and cy < _wall_h
			var wall: int = _wall_cells[cy * _wall_w + cx] if inside else 0
			if (wall & ROOM_CELL) != 0:
				continue
			if _has_holes and (not inside or (wall == 0 and _hole_cells[cy * _wall_w + cx] != 0)):
				continue
			# `place_at`'s first answer, without the call, where no bridge lies over the square.
			var at := Vector2(at_x, at_y)
			if inside and not _place_cells.is_empty():
				var square: int = py * _place_w + floori((at_x - _bounds.position.x) / PLACE_CELL)
				if _place_mixed[square] == 0 and _place_cells[square] == place + 1 and _place_rects[place].has_point(at):
					mask[y * w + x] = 1
					continue
			if place_at(at) == place:
				mask[y * w + x] = 1
	return mask


## True when a circle of `radius` at `center` reaches over a hole cell no wall covers (`is_hole`): it
## overlaps the cell, not only touches it, as the walk's slide finds an overlap (`WallSlide`).
func touches_hole(center: Vector2, radius: float) -> bool:
	if not _has_holes:
		return false
	var r: float = maxf(radius, 0.0)
	var x0: int = maxi(floori((center.x - r - _bounds.position.x) / WALL_CELL), 0)
	var x1: int = mini(floori((center.x + r - _bounds.position.x) / WALL_CELL), _wall_w - 1)
	var y0: int = maxi(floori((center.y - r - _bounds.position.y) / WALL_CELL), 0)
	var y1: int = mini(floori((center.y + r - _bounds.position.y) / WALL_CELL), _wall_h - 1)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var cell: int = cy * _wall_w + cx
			if _hole_cells[cell] == 0 or _wall_cells[cell] != 0:
				continue
			var low: Vector2 = _bounds.position + Vector2(cx, cy) * WALL_CELL
			if center.distance_squared_to(center.clamp(low, low + Vector2(WALL_CELL, WALL_CELL))) < r * r:
				return true
	return false


## True while the room has holes (`set_holes`): a body's move is then slid in two parts
## (`Actor.move`).
func has_holes() -> bool:
	return _has_holes


## The wall cell at `point` (-1 outside the grid).
func cell_of(point: Vector2) -> int:
	var x: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var y: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	return y * _wall_w + x if x >= 0 and x < _wall_w and y >= 0 and y < _wall_h else -1


## The middle of wall cell `cell`, world pixels.
func cell_middle(cell: int) -> Vector2:
	return _bounds.position + (Vector2(cell % _wall_w, cell / _wall_w) + Vector2(0.5, 0.5)) * WALL_CELL


## The world rectangle `rect` a wall (parts outside the grid ignored): built (BUILT_CELL), unless it is
## the void (`built` false: a piece's ground's edge, `BiomeWorld`; Void Step, the class doc).
func add_wall(rect: Rect2, built: bool = true) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.add_wall"))
	_lay_one(LAY_WALL if built else LAY_VOID, rect)


## The world rectangle `rect` a mouth (connected biomes CB2; parts outside the grid ignored): a wall
## to shots and to bodies no wizard drives, open to a wizard's walk and to sight (see the class doc).
func add_mouth(rect: Rect2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.add_mouth"))
	_lay_one(LAY_MOUTH, rect)


## Shut the mouth cells in the world rectangle `rect`, or open them again (connected biomes CB7: a
## gather door, Flow's state, told here again after a restore). A shut mouth is a room wall as well
## (ROOM_CELL over its MOUTH_CELL, and built): nothing walks, flies or is moved through it, a wizard
## neither, nor a body that walks the void.
## Only cells that are mouths change; parts outside the grid are ignored. The bodies' move and the
## shots read the same bytes, so the native kernels need nothing of it.
func shut_mouth(rect: Rect2, shut: bool) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var x0: int = maxi(floori((rect.position.x - _bounds.position.x) / WALL_CELL), 0)
	var y0: int = maxi(floori((rect.position.y - _bounds.position.y) / WALL_CELL), 0)
	var x1: int = mini(ceili((rect.end.x - _bounds.position.x) / WALL_CELL), _wall_w)
	var y1: int = mini(ceili((rect.end.y - _bounds.position.y) / WALL_CELL), _wall_h)
	if x1 <= x0:
		return
	_marks_box(x0, y0, x1, y1, ROOM_CELL | BUILT_CELL if shut else 0, 0 if shut else ROOM_CELL | BUILT_CELL, MOUTH_CELL)


## True when the cell at `point` is a shut mouth (`shut_mouth`).
func is_shut_mouth(point: Vector2) -> bool:
	return (cell_at(point) & (MOUTH_CELL | ROOM_CELL)) == (MOUTH_CELL | ROOM_CELL)


## True while a mouth lies in the grid (`add_mouth`).
func has_mouths() -> bool:
	return _has_mouths


## True when the cell at `point` is a room's wall that is no mouth (the void's grid, `_void_cells`:
## written by layings alone; outside the grid: no). The frame asks it through `view`
## (`RoomGridView.is_void_wall`).
func is_void_wall(point: Vector2) -> bool:
	var x: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var y: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	return x >= 0 and x < _wall_w and y >= 0 and y < _wall_h and _void_cells[y * _wall_w + x] != 0


## True when the cell at `point` is the void (Void Step, the class doc): a room wall that is neither
## built nor a mouth, whatever solid shots' stones lie on it; outside the grid: no. Where a body that
## walks the void stands over it.
func is_void(point: Vector2) -> bool:
	return (cell_at(point) & MARKS) == ROOM_CELL


## The bits of the wall grid a walk minds (`WallSlide`'s mask): all of them, all but a mouth's for a
## body that goes `through_mouths` (where the grid has mouths), and all but the room's (the void,
## Void Step) for one that walks the void (`void_walk`).
func walk_mask(through_mouths: bool, void_walk: bool) -> int:
	var minded: int = PAST_MOUTHS if through_mouths and _has_mouths else 255
	return minded & ~ROOM_CELL if void_walk else minded


## True when the cell at `point` is a mouth (`add_mouth`; outside the grid: no).
func is_mouth(point: Vector2) -> bool:
	return (cell_at(point) & MOUTH_CELL) != 0


## Where the world rectangle `rect` has mouths, `w` by `h` wall cells from its corner, row by row: 1 where the
## cell at that cell's middle is one (`is_mouth`), else 0. The rows are read eight cells at once where none is.
func mouth_mask(rect: Rect2, w: int, h: int) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(maxi(w, 0) * maxi(h, 0))
	mask.fill(0)
	var first := Vector2i(((rect.position - _bounds.position) / WALL_CELL + Vector2(0.5, 0.5)).floor())
	var x0: int = maxi(-first.x, 0)
	var x1: int = mini(_wall_w - first.x, w)
	for y in range(maxi(-first.y, 0), mini(_wall_h - first.y, h)):
		var row: int = (first.y + y) * _wall_w + first.x
		var x: int = x0
		while x < x1:
			if x + 8 <= x1 and (_wall_cells.decode_s64(row + x) & MOUTH_EIGHT) == 0:
				x += 8
				continue
			if (_wall_cells[row + x] & MOUTH_CELL) != 0:
				mask[y * w + x] = 1
			x += 1
	return mask


## Open the world rectangle `rect` (connected biomes CB2: a room's lip where a bridge meets it, laid
## before the bridge): its room walls, mouths and holes taken out, the cells whose any part it covers
## (parts outside the grid ignored). Solid shots' stones and footprints stay.
func cut(rect: Rect2) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.cut"))
	_lay_one(LAY_CUT, rect)


## Make every cell of the grid whose middle lies in none of `pieces` (world rectangles) a room wall
## (connected biomes CB2: the dark between a biome's rooms and bridges, where nothing stands or flies).
func wall_outside(pieces: Array[Rect2]) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.wall_outside"))
	# Each run of cells outside the pieces, one after another.
	if _middle_runs(pieces, [], 0, ROOM_CELL):
		_has_walls = true
	# The outer ring built (Void Step, the class doc): the void ends inside the bounds, so a body that
	# walks it never leaves the grid, where the slide finds nothing.
	# Only where it is a wall already (a piece laid to the edge stays open).
	if _has_walls:
		_marks_box(0, 0, _wall_w, 1, BUILT_CELL, 0, ROOM_CELL)
		_marks_box(0, _wall_h - 1, _wall_w, _wall_h, BUILT_CELL, 0, ROOM_CELL)
		_marks_box(0, 1, 1, _wall_h - 1, BUILT_CELL, 0, ROOM_CELL)
		_marks_box(_wall_w - 1, 1, _wall_w, _wall_h - 1, BUILT_CELL, 0, ROOM_CELL)


## Make every cell whose middle lies in one of `unlaid` (world rectangles: a biome's pieces not laid,
## open-world OW10a) and in none of `laid` a built wall (laid after `wall_outside`, which made each a
## room wall): nothing walks, falls or flies there, a body that walks the void neither.
func build_unlaid(laid: Array[Rect2], unlaid: Array[Rect2]) -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.build_unlaid"))
	# A room wall already (`wall_outside` walls every cell whose middle no laid piece holds): a wall
	# laid, eight cells a step.
	if _middle_runs(unlaid, laid, 1, ROOM_CELL | BUILT_CELL):
		_has_walls = true


## In each box the writers write (`_window_boxes`): the cells whose middle lies in one of `among` and
## in none of `but` marked (`_mark_middles`), and each run of cells whose mark is `value` (1: marked,
## 0: not) given the marks `add` (`_mark_runs`). True when any run was found. In the native module's
## kernel when it is loaded (`relay_middles`), else `gd_middle_runs`.
func _middle_runs(among: Array[Rect2], but: Array[Rect2], value: int, add: int) -> bool:
	var native: int = _relay_kernel.call(&"relay_middles", self, among, but, value, add) if _relay_kernel != null else -1
	return native == 1 if native >= 0 else gd_middle_runs(among, but, value, add)


## `_middle_runs` in GDScript: the reference the native relay mirrors, and the fallback.
func gd_middle_runs(among: Array[Rect2], but: Array[Rect2], value: int, add: int) -> bool:
	var found: bool = false
	for at in _window_boxes():
		var box: Rect2i = _clipped(at, 0, 0, _wall_w, _wall_h)
		if box.size.x <= 0 or box.size.y <= 0:
			continue
		_mark_middles(box, among, 1, true)
		_mark_middles(box, but, 0, false)
		if _mark_runs(box, value, add):
			found = true
	return found


## `_inside`, a byte a cell of `box` row by row (its scratch, made `box`'s size and cleared first
## when `fresh`), set to `value` at every cell whose middle lies in one of `rects`: from ceil(low -
## 0.5) up to ceil(high - 0.5) of each, not with it.
func _mark_middles(box: Rect2i, rects: Array[Rect2], value: int, fresh: bool) -> void:
	var width: int = box.size.x
	if fresh:
		_inside.resize(width * box.size.y)
		_inside.fill(0)
	for rect: Rect2 in rects:
		var low: Vector2 = (rect.position - _bounds.position) / WALL_CELL
		var high: Vector2 = (rect.end - _bounds.position) / WALL_CELL
		var x0: int = maxi(ceili(low.x - 0.5), box.position.x)
		var x1: int = mini(ceili(high.x - 0.5), box.end.x)
		if x1 <= x0:
			continue
		for cy in range(maxi(ceili(low.y - 0.5), box.position.y), mini(ceili(high.y - 0.5), box.end.y)):
			_fill_run(_inside, (cy - box.position.y) * width + x0 - box.position.x, x1 - x0, value)


## Each run of `box`'s cells whose `_inside` byte is `value` (0 or 1; `_mark_middles`) given the marks
## `add`, one `_change_marks` a run: a run passes a row's end only where the box is whole rows (the
## cells one after another). True when any run was found.
func _mark_runs(box: Rect2i, value: int, add: int) -> bool:
	var width: int = box.size.x
	var cells: int = width * box.size.y
	var whole_rows: bool = width == _wall_w
	var found: bool = false
	var at: int = 0
	while at < cells:
		var start: int = _inside.find(value, at)
		if start < 0 or start >= cells:
			break
		var end: int = _inside.find(1 - value, start)
		if end < 0 or end > cells:
			end = cells
		if not whole_rows:
			end = mini(end, (start / width + 1) * width)
		_change_marks((box.position.y + start / width) * _wall_w + box.position.x + start % width, end - start, add, 0)
		found = true
		at = end
	# The scratch let go (a whole grid's is megabytes).
	_inside.resize(0)
	return found


## `count` bytes of `cells` from `from` set to `value` (0 to 127), eight a write.
static func _fill_run(cells: PackedByteArray, from: int, count: int, value: int) -> void:
	var at: int = from
	var end: int = from + count
	var eight: int = value * 0x0101010101010101
	while at + 8 <= end:
		cells.encode_s64(at, eight)
		at += 8
	while at < end:
		cells[at] = value
		at += 1


## The room's walls as an image (FORMAT_L8), one pixel a WALL_CELL square from the corner of
## `bounds()`: white for a room wall, black for open (solid shots are left out). Made each call,
## for what is built once a room (Feel's floor marks).
## With `holes`, a hole is white too (hub rework HR-H2: Feel lays no floor mark over a hole).
func wall_image(holes: bool = false) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(_wall_w * _wall_h)
	bytes.fill(0)
	var holed: bool = holes and _has_holes
	var count: int = mini(bytes.size(), _wall_cells.size())
	var i: int = 0
	while i < count:
		if i + 8 <= count:
			# Eight cells at once where they are all wall, or all bare (a world has a million, nearly all so).
			var walls: int = _wall_cells.decode_s64(i) & ROOM_EIGHT
			if walls == ROOM_EIGHT:
				bytes.encode_s64(i, -1)
				i += 8
				continue
			if walls == 0 and (not holed or _hole_cells.decode_s64(i) == 0):
				i += 8
				continue
		# These eight one by one.
		for cell in range(i, mini(i + 8, count)):
			if (_wall_cells[cell] & ROOM_CELL) != 0 or (holed and _hole_cells[cell] != 0):
				bytes[cell] = 255
		i += 8
	return Image.create_from_data(_wall_w, _wall_h, false, Image.FORMAT_L8, bytes)


## Place number `place` (the next one: places are added in order) is the world rectangle `rect`
## (connected biomes CB3; see the class doc), unsealed. Returns its number. Where places overlap the
## first added holds the point, but one added `over` holds it over every other (a bridge over the lip
## of the room its end meets, past the room's mouth: a body crosses from a bridge into a room only by
## its mouth, connected biomes CB8).
func add_place(rect: Rect2, over: bool = false) -> int:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.add_place"))
	_place_rects.append(rect)
	places_laid += 1
	_sealed.append(0)
	_asleep.append(0)
	_awake.append(_asleep.size() - 1)
	_place_over.append(1 if over else 0)
	var number: int = _place_rects.size() - 1
	_whole_due = true
	if _place_cells.is_empty():
		_place_w = maxi(ceili(_bounds.size.x / PLACE_CELL), 1)
		_place_h = maxi(ceili(_bounds.size.y / PLACE_CELL), 1)
		_place_cells.resize(_place_w * _place_h)
		_place_cells.fill(0)
		_place_mixed.resize(_place_w * _place_h)
		_place_mixed.fill(0)
		_place_touched.resize(_place_w * _place_h)
		_place_touched.fill(0)
	var tx0: int = maxi(floori((rect.position.x - _bounds.position.x) / PLACE_CELL), 0)
	var ty0: int = maxi(floori((rect.position.y - _bounds.position.y) / PLACE_CELL), 0)
	var tx1: int = mini(ceili((rect.end.x - _bounds.position.x) / PLACE_CELL), _place_w)
	var ty1: int = mini(ceili((rect.end.y - _bounds.position.y) / PLACE_CELL), _place_h)
	for y in range(ty0, ty1):
		for x in range(tx0, tx1):
			_place_touched[y * _place_w + x] = 1
	if over:
		var ox0: int = maxi(floori((rect.position.x - _bounds.position.x) / PLACE_CELL), 0)
		var oy0: int = maxi(floori((rect.position.y - _bounds.position.y) / PLACE_CELL), 0)
		var ox1: int = mini(ceili((rect.end.x - _bounds.position.x) / PLACE_CELL), _place_w)
		var oy1: int = mini(ceili((rect.end.y - _bounds.position.y) / PLACE_CELL), _place_h)
		for y in range(oy0, oy1):
			for x in range(ox0, ox1):
				_place_mixed[y * _place_w + x] = 1
	if number < 255:
		var x0: int = maxi(floori((rect.position.x - _bounds.position.x) / PLACE_CELL), 0)
		var y0: int = maxi(floori((rect.position.y - _bounds.position.y) / PLACE_CELL), 0)
		var x1: int = mini(ceili((rect.end.x - _bounds.position.x) / PLACE_CELL), _place_w)
		var y1: int = mini(ceili((rect.end.y - _bounds.position.y) / PLACE_CELL), _place_h)
		for y in range(y0, y1):
			for x in range(x0, x1):
				var middle: Vector2 = _bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * PLACE_CELL
				if rect.has_point(middle) and _place_cells[y * _place_w + x] == 0:
					_place_cells[y * _place_w + x] = number + 1
	return number


## Every place gone (a row run's room has none): `place_at` is NO_PLACE everywhere.
func clear_places() -> void:
	assert(not SimDoors.watched or SimDoors.laid(&"RoomGrid.clear_places"))
	_place_rects.clear()
	places_laid += 1
	_sealed.resize(0)
	_asleep.resize(0)
	_awake.resize(0)
	_place_over.resize(0)
	_place_cells.resize(0)
	_place_mixed.resize(0)
	_place_touched.resize(0)
	_place_whole.resize(0)
	_whole_due = true
	_place_w = 0
	_place_h = 0
	hand_view()


## How many places are laid (0 in a world with none).
func places() -> int:
	return _place_rects.size()


## The world rectangle of place `place` (empty for none).
func place_rect(place: int) -> Rect2:
	return _place_rects[place] if place >= 0 and place < _place_rects.size() else Rect2()


## The places' squares (PLACE_CELL across, from `place_origin()`, `place_columns()` by
## `place_rows()`), each what `place_at` answers for every point in it: 0 for no place, a place plus
## one, or WHOLE_ASK where `place_at` must be asked (a square an `over` place reaches, one cut by a
## place's edge). For a loop over many points (every shot of a tick, `shot_places`), which asks
## `place_at` only for a WHOLE_ASK square or a point outside them. Read only.
func whole_places() -> PackedByteArray:
	if _whole_due:
		_whole_due = false
		_work_out_whole()
	return _place_whole


func place_origin() -> Vector2:
	return _bounds.position


func place_columns() -> int:
	return _place_w


func place_rows() -> int:
	return _place_h


## `_place_whole` from the places, by `place_at`'s own rules: a square no place reaches is in none;
## one no `over` place reaches, lying wholly in the place its middle is in, is in that place.
func _work_out_whole() -> void:
	_place_whole.resize(_place_cells.size())
	for y in _place_h:
		for x in _place_w:
			var at: int = y * _place_w + x
			if _place_touched[at] == 0:
				_place_whole[at] = 0
				continue
			_place_whole[at] = WHOLE_ASK
			var guess: int = _place_cells[at] - 1
			if _place_mixed[at] != 0 or guess < 0 or guess + 1 >= WHOLE_ASK:
				continue
			# The square's points run from its corner up to (not including) its far edges, in doubles
			# as `place_at` works out the square (a point's square is exact there); the rect's end in
			# single precision, as `Rect2.has_point` works it out.
			var left: float = _bounds.position.x + float(x) * PLACE_CELL
			var top: float = _bounds.position.y + float(y) * PLACE_CELL
			var rect: Rect2 = _place_rects[guess]
			var end: Vector2 = rect.end
			if rect.position.x <= left and rect.position.y <= top and left + PLACE_CELL <= end.x and top + PLACE_CELL <= end.y:
				_place_whole[at] = guess + 1


## Every open body's place made current in one native call (sim-native SN2, Flow's room life: the
## twin is `RoomLife.gd_find_places`): for each of the first `count` actor ids in `ids`, the body whose
## instance id `nodes` keeps there (the actor table's `nodes()`), its `room` set where it stands
## (`place_at` of its row of the body table, `rows`: the actor table's `places`, perf plan C6d)
## when it keeps the manager `projectiles`, and `places[n]` its `room` after (NO_PLACE for
## no body; ASK_GDSCRIPT for one of another manager). False when nothing was done (no native module,
## or arrays the kernel refused): the caller runs its twin.
func find_places(nodes: PackedInt64Array, ids: PackedInt32Array, count: int, rows: PackedVector2Array, projectiles: Object, places: PackedInt32Array) -> bool:
	if not WallSlide.native_on():
		return false
	return WallSlide.places(nodes, ids, count, rows, projectiles, _place_rects, _place_cells, _place_over, _place_mixed, _place_touched, _place_w, _place_h, PLACE_CELL, _bounds.position, places)


## The place `point` is in (the first whose rectangle holds it), or NO_PLACE.
func place_at(point: Vector2) -> int:
	if _place_rects.is_empty():
		return NO_PLACE
	var x: int = floori((point.x - _bounds.position.x) / PLACE_CELL)
	var y: int = floori((point.y - _bounds.position.y) / PLACE_CELL)
	if x >= 0 and x < _place_w and y >= 0 and y < _place_h:
		if _place_mixed[y * _place_w + x] != 0:
			for place in _place_rects.size():
				if _place_over[place] != 0 and _place_rects[place].has_point(point):
					return place
		var guess: int = _place_cells[y * _place_w + x] - 1
		if guess >= 0 and _place_rects[guess].has_point(point):
			return guess
		if _place_touched[y * _place_w + x] == 0:
			return NO_PLACE
	for place in _place_rects.size():
		if _place_over[place] != 0 and _place_rects[place].has_point(point):
			return place
	for place in _place_rects.size():
		if _place_rects[place].has_point(point):
			return place
	return NO_PLACE


## Seal place `place` or open it (Flow's room state: a fight under way; see the class doc).
func set_sealed(place: int, on: bool) -> void:
	if place >= 0 and place < _sealed.size():
		_sealed[place] = 1 if on else 0


## True while place `place` is sealed.
func is_sealed(place: int) -> bool:
	return place >= 0 and place < _sealed.size() and _sealed[place] != 0


## Wake place `place` or put it to sleep (Flow's room life; see the class doc).
func set_awake(place: int, on: bool) -> void:
	if place < 0 or place >= _asleep.size() or (_asleep[place] == 0) == on:
		return
	_asleep[place] = 0 if on else 1
	if on:
		_awake.insert(_awake.bsearch(place), place)
	else:
		_awake.remove_at(_awake.bsearch(place))


## The places awake now, lowest first (`set_awake`; every place of a world none was told of). Read only.
func awake_places() -> PackedInt32Array:
	return _awake


## True while place `place` is awake (always for a place out of them all, and in a world with none).
func is_awake(place: int) -> bool:
	return place < 0 or place >= _asleep.size() or _asleep[place] == 0


## True when `point` is in a sealed place: nothing there leaves it.
func sealed_at(point: Vector2) -> bool:
	return is_sealed(place_at(point))


## True when something at `from` may be put at `to` (a teleport, a swap, a portal's exit; connected
## biomes CB3, decision 11): always within one place and in a world with no places; across places
## only out of a place that is not sealed (into a sealed one is allowed: the seal is one way).
func may_cross(from: Vector2, to: Vector2) -> bool:
	if _place_rects.is_empty():
		return true
	var start: int = place_at(from)
	return start == place_at(to) or not is_sealed(start)


## True when the segment from `from` to `to` meets no wall but mouths (a way a body could walk
## across a doorway, decision 11: no wall, no void and no solid shot's stone on it; the ground of
## bodies that cannot move and holes are not minded, as a dash crosses them).
func walk_way_clear(from: Vector2, to: Vector2) -> bool:
	return _way_hit(from, to, PAST_MOUTHS, false, false) < 0.0


## The point where the segment from `from` to `to` first meets a wall that is no mouth (as
## `clip_to_walls`, past doorways: a teleport a wizard drives across a mouth), or `to`.
func clip_past_mouths(from: Vector2, to: Vector2) -> Vector2:
	var t: float = _way_hit(from, to, PAST_MOUTHS, false, false)
	return to if t < 0.0 else from.lerp(to, t)


## Where a shot's way from `from` to `to` first meets a wall, as t in [0, 1], or -1: `wall_hit`, or for a
## shot that crosses the void (a Void Step wearer's, `ProjectileManager.F_VOID`) the first cell with a
## bit of PAST_VOID (`_way_hit`: the native ray walk's twin past NATIVE_RAY_CELLS).
func shot_hit(from: Vector2, to: Vector2, crosses_void: bool) -> float:
	return _way_hit(from, to, PAST_VOID, false, false) if crosses_void else wall_hit(from, to)


## The point where the segment from `from` to `to` first meets a cell with a bit of `mask` (a walk's,
## `walk_mask`: a Void Step wearer's jump, `Mover.jump_goal`), or `to` when it is clear.
func clip_walk(from: Vector2, to: Vector2, mask: int) -> Vector2:
	var t: float = _way_hit(from, to, mask, false, false)
	return to if t < 0.0 else from.lerp(to, t)


## The point where the segment from `from` to `to` first meets a wall, or `to` when
## it is clear. If `from` is inside a wall, that is `from`.
func clip_to_walls(from: Vector2, to: Vector2) -> Vector2:
	var t: float = wall_hit(from, to)
	if t < 0.0:
		return to
	return from.lerp(to, t)


## True when nothing in the wall grid lies on the segment from `from` to `to`: no room wall, no
## mouth and no solid shot (a Wall card's, whoever cast it), as a shot along it would find. Walks the
## whole segment, however long (an AI's line of fire, `gameplay/ai/sight.gd`: a shot ends at a mouth,
## so the AI fires through none).
func line_clear(from: Vector2, to: Vector2) -> bool:
	return wall_hit(from, to) < 0.0


## True when nothing but a mouth in the wall grid lies on the segment from `from` to `to` (connected
## biomes CB2, "Cells": sight sees through a doorway, though no shot crosses it): for what only looks
## (a room seen past a mouth, CB3's), never a line of fire. As `line_clear` where there are no mouths.
func sight_clear(from: Vector2, to: Vector2) -> bool:
	if not _has_mouths:
		return wall_hit(from, to) < 0.0
	return _way_hit(from, to, PAST_MOUTHS, false, false) < 0.0


## True when no ground of a body that cannot move and that shots stop at (`set_footprint`: a pillar's,
## not a low one's) lies on the segment from `from` to `to`: what an AI's line of fire and cover ask
## (gameplay/ai/sight.gd); what stops feet is `walk_clear`'s. A `low` one, of a cast that keeps to the floor
## (`CastSense.keeps_low`), minds the low ones' too. Walks the whole segment.
func ground_clear(from: Vector2, to: Vector2, low: bool = false) -> bool:
	return _footprints_laid == 0 or _first_filled(_ground_cells if low else _cover_cells, from, to) < 0.0


## True when neither the ground of a body that cannot move nor a hole (`set_holes`) lies on the
## segment from `from` to `to`: where a walk along it would not stop at a pillar or a hole's lip
## (hub rework HR-H1; the AI's walking checks take it in HR-H2, its line of fire never). Walks the
## whole segment. A body that `hovers` (`_floor_of`) goes over both, not over the void.
func walk_clear(from: Vector2, to: Vector2, hovers: bool = false) -> bool:
	return _way_hit(from, to, 0, true, true, hovers) < 0.0


## How far (pixels, at most `most`) a walk from `from` along `way` goes before the first cell of a
## wall, a solid shot or a blocking body's ground (`most` when none), cell by cell: how long a move
## along that line could run (boss plan OB14, an AI's run-up). ZERO `way`: 0. A body that `hovers` runs
## over the ground of bodies and over holes (`_floor_of`).
func clear_run(from: Vector2, way: Vector2, most: float, hovers: bool = false) -> float:
	if way == Vector2.ZERO or most <= 0.0:
		return 0.0
	var t: float = _way_hit(from, from + way.normalized() * most, 255, true, hovers, hovers)
	return most if t < 0.0 else t * most


## True when a circle of `radius` at `center` is out of the bounds or touches a wall cell or
## the ground of a body that cannot move (checked at the centre and eight points on its rim, each
## in its 8-pixel cell): where a body could not stand (a teleport checks the body with it). With
## `holes` a hole cell blocks too (hub rework HR-H2: where a body could not stand without falling, the
## AI's run-up, an item laid; a teleport's back-off never minds holes). A body that `hovers` is over
## the ground of bodies and over holes, and never over the void, asked with `holes` or not (`_floor_of`).
func circle_blocked(center: Vector2, radius: float, holes: bool = false, void_walk: bool = false, hovers: bool = false) -> bool:
	var with_holes: bool = (holes or hovers) and _holes_for(hovers) and not void_walk
	var ground: PackedByteArray = _floor_of(with_holes, hovers)
	# A Void Step wearer stands on the void and over holes (`walk_mask`): only what else is in a cell blocks it.
	var walls: int = 255 & ~ROOM_CELL if void_walk else 255
	# At once when the square round the circle is in the bounds and no cell it touches blocks: each of
	# the nine points lies in that square (a wisp swarm asks it hundreds of times a step).
	if radius >= 0.0 and _square_clear(center, radius, walls, ground, with_holes):
		return false
	for n in 9:
		var point: Vector2 = center
		if n > 0:
			point += _rim[n - 1] * radius
		if not _bounds.has_point(point):
			return true
		if not _has_walls and _footprints_laid == 0 and not with_holes:
			continue
		var cx: int = floori((point.x - _bounds.position.x) / WALL_CELL)
		var cy: int = floori((point.y - _bounds.position.y) / WALL_CELL)
		if cx >= 0 and cx < _wall_w and cy >= 0 and cy < _wall_h and ((_wall_cells[cy * _wall_w + cx] & walls) != 0 or ground[cy * _wall_w + cx] != 0):
			return true
	return false


## True when the square `half` pixels either side of `center` is in the bounds and no cell it
## touches blocks a walk (as `circle_blocked` with `holes` minds: a wall of any kind, a blocking
## body's ground, a hole). Then `circle_blocked` is false for every circle wholly in that square: a
## circle of radius r is, wherever its centre is within `half` - r of `center` along either axis (a
## Saw disc's whole step rolled free at once, `CarrierSaw._roll_by`).
func square_clear(center: Vector2, half: float, holes: bool = false) -> bool:
	if not (half >= 0.0):
		return false
	var with_holes: bool = holes and _has_holes
	return _square_clear(center, half, 255, _walk_cells if with_holes else _ground_cells, with_holes)


## `square_clear` with its cells (`walls`, the bits that block; `ground`, the grid of bodies' ground
## and, `with_holes`, holes), as `circle_blocked` asks it.
func _square_clear(center: Vector2, half: float, walls: int, ground: PackedByteArray, with_holes: bool) -> bool:
	var low: Vector2 = center - Vector2(half, half)
	var high: Vector2 = center + Vector2(half, half)
	if not (_bounds.has_point(low) and _bounds.has_point(high)):
		return false
	if not _has_walls and _footprints_laid == 0 and not with_holes:
		return true
	var x0: int = maxi(floori((low.x - _bounds.position.x) / WALL_CELL), 0)
	var y0: int = maxi(floori((low.y - _bounds.position.y) / WALL_CELL), 0)
	var x1: int = mini(floori((high.x - _bounds.position.x) / WALL_CELL), _wall_w - 1)
	var y1: int = mini(floori((high.y - _bounds.position.y) / WALL_CELL), _wall_h - 1)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			if (_wall_cells[cy * _wall_w + cx] & walls) != 0 or ground[cy * _wall_w + cx] != 0:
				return false
	return true


## The eight ways round a circle (`_rim`).
static func _rim_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(8)
	for n in 8:
		out[n] = DMath.from_angle(float(n) * TAU / 8.0)
	return out


## The nearest place to `point` where a circle of `radius` stands on the ground (hub rework HR-H2):
## `point` itself when the circle is clear there (`circle_blocked` with holes on), else the middle of
## the nearest cell, ring by ring of cells out to NEAREST_GROUND_RINGS, the first clear one in a
## fixed order (the same on every machine); past them, the nearest clear cell of the whole grid (a
## body far over the void); `point` when there is none. What is put back on the ground
## asks it: the boss its jump left over a hole, an add's spot on a ring, an item dropped over one, a
## body back from a fall with no ground of its own yet. A body that `hovers` may be over the ground of
## bodies and over holes too (`_floor_of`).
func nearest_ground(point: Vector2, radius: float, hovers: bool = false) -> Vector2:
	if not circle_blocked(point, radius, true, false, hovers):
		return point
	var cx: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var cy: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	for ring in range(1, NEAREST_GROUND_RINGS + 1):
		var best: Vector2 = Vector2.INF
		var best_distance: float = INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var middle: Vector2 = _bounds.position + (Vector2(cx + dx, cy + dy) + Vector2(0.5, 0.5)) * WALL_CELL
				var distance: float = middle.distance_squared_to(point)
				if distance < best_distance and not circle_blocked(middle, radius, true, false, hovers):
					best_distance = distance
					best = middle
		if best != Vector2.INF:
			return best
	# Nothing near (a body far over the void): the nearest clear cell of the whole grid.
	var far: Vector2 = point
	var far_distance: float = INF
	for y in _wall_h:
		for x in _wall_w:
			var middle: Vector2 = _bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * WALL_CELL
			var distance: float = middle.distance_squared_to(point)
			if distance < far_distance and not circle_blocked(middle, radius, true, false, hovers):
				far_distance = distance
				far = middle
	return far


## The nearest place to `point`, in a body's ground (`over_ground`) with a circle of `radius`, that is
## clear of every body's ground and every wall and has no wall on the straight way there: the edge of a
## prop a body comes down off as its hover ends over it, whatever lies there, a pit too (the owner,
## 2026-12-22: "No safe endings"). The middle of a cell, ring by ring as `nearest_ground`; `point` when
## there is none that near.
func nearest_edge(point: Vector2, radius: float) -> Vector2:
	if not over_ground(point, radius):
		return point
	var cx: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var cy: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	var best: Vector2 = point
	var best_distance: float = INF
	for ring in range(1, NEAREST_GROUND_RINGS + 1):
		if best_distance < (ring - 1) * (ring - 1) * WALL_CELL * WALL_CELL:
			# No cell of this ring or past it is nearer.
			break
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var middle: Vector2 = _bounds.position + (Vector2(cx + dx, cy + dy) + Vector2(0.5, 0.5)) * WALL_CELL
				var distance: float = middle.distance_squared_to(point)
				if distance < best_distance and not over_ground(middle, radius) and not circle_blocked(middle, radius, false, false, true) and line_clear(point, middle):
					best_distance = distance
					best = middle
	return best


## Where a body (a circle of `radius` at `from`) ends when it moves by `motion`, sliding along the
## walls it meets, the room's and the solid shots', and the ground of the bodies that cannot move
## (online-ready N6: the actors' move, in place of the engine's physics; `WallSlide`), and, unless
## the move is `crossing` (a dash, or a move done to the body: hub rework HR-H1, `Actor.move`), the
## room's holes, whose lip a walk stops at; and, unless it goes `through_mouths` (a body a wizard
## drives: connected biomes CB2, `Actor.passes_mouths`), the mouths. The kernel is handed the walls,
## the bits of them it minds, and one other grid: the ground and the holes merged for a walk
## (`_walk_cells`), the ground alone for a crossing. Mirrored in `walk_body`'s flags and mask and in
## `BodyKernel.walk`'s `slide_on` (native/src/body_kernel.cpp): change them together. A body that
## walks the void (`void_walk`) minds no room's mark (`walk_mask`). A body that `hovers` minds no ground
## of a body and no hole; the void round the room stops it as a wall does, `crossing` or not (`_floor_of`).
func slide_body(from: Vector2, motion: Vector2, radius: float, crossing: bool = false, through_mouths: bool = false, void_walk: bool = false, hovers: bool = false) -> Vector2:
	var holes: bool = _holes_for(hovers) and not (void_walk if hovers else crossing)
	if not _has_walls and (_footprints_laid == 0 or hovers) and not holes:
		return from + motion
	var minded: int = walk_mask(through_mouths, void_walk)
	return WallSlide.slide(_wall_cells, _floor_of(holes, hovers), _wall_w, _wall_h, WALL_CELL, _bounds.position, from, motion, radius, minded)


## Where a body in the air (a circle of `radius` at `from`: a jump, `Actor.is_airborne`) ends when it
## moves by `motion`: it slides along the walls it meets (the room's and the solid shots'; the mouths
## unless it goes `through_mouths`), as `slide_body`, and crosses everything on the floor: the ground
## of the bodies that cannot move (a prop's) and the holes. The same slide as a walk's (`WallSlide`,
## native or not), handed a ground with nothing on it.
func fly_body(from: Vector2, motion: Vector2, radius: float, through_mouths: bool = false, void_walk: bool = false) -> Vector2:
	if not _has_walls:
		return from + motion
	var minded: int = walk_mask(through_mouths, void_walk)
	return WallSlide.slide(_wall_cells, _bare_floor(), _wall_w, _wall_h, WALL_CELL, _bounds.position, from, motion, radius, minded)


## The layer of the floor a body's walk stops at, beside the walls: the ground of the bodies that
## cannot move, with `holes` the holes too. For a body that `hovers` (`Actor.hovers`: it floats low over
## the floor, whatever moves it) neither a body's ground nor a hole is in it: only, with `holes`, the
## void round the room (`set_holes_outside`), as a biome's void is a wall to it (ROOM_CELL).
func _floor_of(holes: bool, hovers: bool) -> PackedByteArray:
	if hovers:
		return _outside_cells if holes and _has_outside else _bare_floor()
	return _walk_cells if holes else _ground_cells


## Whether there is any hole a body stops at or falls into: for one that `hovers` only the void round
## the room (`_floor_of`).
func _holes_for(hovers: bool) -> bool:
	return _has_outside if hovers else _has_holes


## A floor with nothing on it (made again only when the grid's size changes).
func _bare_floor() -> PackedByteArray:
	if _no_ground.size() != _wall_cells.size():
		_no_ground.resize(_wall_cells.size())
		_no_ground.fill(0)
	return _no_ground


## What the native walk is told is laid (`WALK_WALLS`, `WALK_FOOTPRINTS`, `WALK_HOLES`). A hovering body
## is handed the void round the room as the ground (`_floor_of`), and no holes: it falls into none.
func _walk_flags(void_walk: bool, hovers: bool) -> int:
	var ground: bool = _has_outside and not void_walk if hovers else _footprints_laid != 0
	var holes: bool = _has_holes and not void_walk and not hovers
	return (WALK_WALLS if _has_walls else 0) | (WALK_FOOTPRINTS if ground else 0) | (WALK_HOLES if holes else 0)


## Whether any body's ground is under a circle of `radius` at `center`: what a hovering body is drawn
## over (`Mover.over_props`).
func over_ground(center: Vector2, radius: float) -> bool:
	if _footprints_laid == 0:
		return false
	var x0: int = maxi(floori((center.x - radius - _bounds.position.x) / WALL_CELL), 0)
	var y0: int = maxi(floori((center.y - radius - _bounds.position.y) / WALL_CELL), 0)
	var x1: int = mini(floori((center.x + radius - _bounds.position.x) / WALL_CELL), _wall_w - 1)
	var y1: int = mini(floori((center.y + radius - _bounds.position.y) / WALL_CELL), _wall_h - 1)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			if _ground_cells[cy * _wall_w + cx] != 0:
				return true
	return false


## A ray crossing more cells than this (an AI's sight, line of fire and walk checks) is walked in C++
## when the module is loaded (`wall_hit`, `_way_hit`; sim-native SN4); a shorter one costs less here
## than the call. Either gives the same bits (tests/core/test_grid_rays.gd).
const NATIVE_RAY_CELLS: int = 4


## A body's whole walk over the grid (sim-native SN1, docs/milestones/sim-native.md): `Actor.move`'s
## grid work in one call. A circle of `radius` at `from` moves by `motion`, of which `crossed` crosses
## holes (the Mover's `crossing` for this move); in a room with holes what crosses is slid first, then
## the walk (`slide_body`; the rules are `gd_walk_body`'s comment), and the end is looked at for holes: the
## answer's x and y are where it ends, its z `WALKED_OVER_HOLE` when that is over a hole, else
## `WALKED_NEAR_HOLE` when a circle of `reach` there touches one, else 0 (always 0 with no holes).
## Runs the native module's `BodyKernel.walk` when it is loaded (`WallSlide.native_on`), else
## `gd_walk_body`, the reference it mirrors (tests/core/test_body_walk.gd compares them to the bit). A body
## that walks the void (`void_walk`, Void Step) is handed the kernel with the mask that says so (`walk_mask`);
## one that `hovers` the floor it minds (`_floor_of`: the kernel knows nothing of hovering).
func walk_body(from: Vector2, motion: Vector2, crossed: Vector2, radius: float, through_mouths: bool, reach: float, void_walk: bool = false, hovers: bool = false) -> Vector3:
	if not _has_walls and _footprints_laid == 0 and not _has_holes:
		# Nothing laid: the whole way, as `slide_body` goes, with no call made.
		var whole: Vector2 = from + motion
		return Vector3(whole.x, whole.y, 0.0)
	if WallSlide.native_on():
		var flags: int = _walk_flags(void_walk, hovers)
		var minded: int = walk_mask(through_mouths, void_walk)
		return WallSlide.walk(_wall_cells, _floor_of(true, hovers), _floor_of(hovers and not void_walk, hovers), _hole_cells, _wall_w, _wall_h, WALL_CELL, _bounds.position, flags, minded, from, motion, crossed, radius, reach)
	return gd_walk_body(from, motion, crossed, radius, through_mouths, reach, void_walk, hovers)


## `Actor.move`'s grid work and its room in one call (perf plan C2): `walk_body`, then the place its
## end is in (`place_at`). The answer's x, y and z are `walk_body`'s, its w the place (NO_PLACE for
## none). Runs the native module's `BodyKernel.walk_place` when it is loaded (`WallSlide.native_on`),
## straight, else `gd_walk_place`, the reference it mirrors (tests/core/test_body_move.gd compares
## them to the bit).
func walk_place(from: Vector2, motion: Vector2, crossed: Vector2, radius: float, through_mouths: bool, reach: float, void_walk: bool = false, hovers: bool = false) -> Vector4:
	var kernel: Object = WallSlide.kernel()
	if kernel == null or (not _has_walls and _footprints_laid == 0 and not _has_holes and _place_rects.is_empty()):
		# Nothing laid and no places (`gd_walk_place` goes the whole way, at no place): no call made.
		return gd_walk_place(from, motion, crossed, radius, through_mouths, reach, void_walk, hovers)
	var flags: int = _walk_flags(void_walk, hovers)
	var minded: int = walk_mask(through_mouths, void_walk)
	return kernel.call(&"walk_place", _wall_cells, _floor_of(true, hovers), _floor_of(hovers and not void_walk, hovers), _hole_cells, _wall_w, _wall_h, WALL_CELL, _bounds.position, flags, minded, from, motion, crossed, radius, reach, _place_rects, _place_cells, _place_over, _place_mixed, _place_touched, _place_w, _place_h, PLACE_CELL)


## `walk_place` in GDScript: `gd_walk_body` (the whole way with nothing laid, as `walk_body`), then
## `place_at`. The reference `BodyKernel.walk_place` mirrors, and the fallback.
func gd_walk_place(from: Vector2, motion: Vector2, crossed: Vector2, radius: float, through_mouths: bool, reach: float, void_walk: bool = false, hovers: bool = false) -> Vector4:
	var whole: Vector2 = from + motion
	var walked: Vector3 = Vector3(whole.x, whole.y, 0.0)
	if _has_walls or _footprints_laid != 0 or _has_holes:
		walked = gd_walk_body(from, motion, crossed, radius, through_mouths, reach, void_walk, hovers)
	return Vector4(walked.x, walked.y, walked.z, float(place_at(Vector2(walked.x, walked.y))))


## `walk_body` in GDScript: the reference `BodyKernel.walk` mirrors line by line, and the fallback.
func gd_walk_body(from: Vector2, motion: Vector2, crossed: Vector2, radius: float, through_mouths: bool, reach: float, void_walk: bool = false, hovers: bool = false) -> Vector3:
	if not _has_holes or void_walk or hovers:
		# One that hovers minds no hole either, and falls into none.
		# A Void Step wearer walks a room's holes as the void (the owner, 2026-12-09): one slide that
		# minds no hole (`slide_body`'s `crossing`), and nothing found (the kernel handed no WALK_HOLES).
		var slid: Vector2 = slide_body(from, motion, radius, void_walk, through_mouths, void_walk, hovers)
		return Vector3(slid.x, slid.y, 0.0)
	# In a room with holes (hub rework HR-H1, docs/milestones/hub-rework.md, "Holes" 2 and 3) the move
	# is slid in two parts: first what crosses holes (the Mover's `crossing`: its dashes and what is
	# done to it), then its own walk, which stops at a hole's lip. One slide of the sum could not tell
	# the parts apart. The walk:
	# - from over a hole crosses: it is not pushed back out, so a jump onto a hole (a teleport, a
	#   swap, a portal's exit) or a push into one keeps the body there (falling is HR-H2's);
	# - while something crosses and the circle already reaches over a lip, is slid against the ground
	#   alone, so it never pushes the body back out against the push, and is dropped if it would set
	#   the centre over a hole: it never steps in;
	# - while something crosses and the body does not walk, is not slid (a still walk would push it
	#   back off the lip it is carried over);
	# - otherwise stops at the lip, as at a wall.
	var at: Vector2 = from
	if crossed != Vector2.ZERO:
		at = slide_body(from, crossed, radius, true, through_mouths, void_walk, hovers)
	var walk: Vector2 = motion - crossed
	var to: Vector2 = at
	if walk == Vector2.ZERO and crossed != Vector2.ZERO:
		to = at
	elif is_hole(at):
		to = slide_body(at, walk, radius, true, through_mouths, void_walk, hovers)
	elif crossed != Vector2.ZERO and touches_hole(at, radius):
		var walked: Vector2 = slide_body(at, walk, radius, true, through_mouths, void_walk, hovers)
		to = at if is_hole(walked) else walked
	else:
		to = slide_body(at, walk, radius, false, through_mouths, void_walk, hovers)
	var found: int = 0
	if is_hole(to):
		found = WALKED_OVER_HOLE
	elif touches_hole(to, reach):
		found = WALKED_NEAR_HOLE
	return Vector3(to.x, to.y, float(found))


## The body of the actor `actor` cannot move, and stands on this ground from now on (props W4: its
## `Footprint`), in place of any before: a box `size` across round `centre`, or with no size a
## circle of `radius`; neither: none. The cells laid are those whose centres lie in it. Bodies that
## walk slide along it (`slide_body`) and cannot stand on it (`circle_blocked`); an AI's line of fire
## and cover mind it (`ground_clear`) unless it is `low`: shots pass over the body, so its ground stops
## feet alone. Nothing else sees it. Laying the same again changes nothing (a body made again from a snapshot). Ids outside the
## table are ignored.
func set_footprint(actor: int, centre: Vector2, size: Vector2, radius: float, low: bool = false) -> void:
	if actor < 0 or actor >= ACTORS:
		return
	if _footprint_laid(actor):
		_mark_footprint(actor, -1)
		_footprint_missed.erase(actor)
		_footprints_laid -= 1
	var is_round: bool = size == Vector2.ZERO
	var half: Vector2 = Vector2(radius, radius) if is_round else size.abs() * 0.5
	if not centre.is_finite() or not half.is_finite() or half.x <= 0.0 or half.y <= 0.0:
		half = Vector2.ZERO
	_footprint_at[actor] = centre if half != Vector2.ZERO else Vector2.ZERO
	_footprint_half[actor] = half
	_footprint_round[actor] = 1 if is_round and half != Vector2.ZERO else 0
	_footprint_low[actor] = 1 if low and half != Vector2.ZERO else 0
	if half != Vector2.ZERO:
		_footprints_laid += 1
		_lay_footprint(actor)


## The ground the body of `actor` stands on (`set_footprint`) as the box round it, empty for none.
func footprint_of(actor: int) -> Rect2:
	if not _footprint_laid(actor):
		return Rect2()
	return Rect2(_footprint_at[actor] - _footprint_half[actor], _footprint_half[actor] * 2.0)


## True while the body of `actor` has ground laid.
func _footprint_laid(actor: int) -> bool:
	return actor >= 0 and actor < ACTORS and _footprint_half[actor].x > 0.0


## Lay the footprint of `actor` (newly set, or in a new grid): one more on each of its cells,
## those it could not count kept apart (`_footprint_missed`).
func _lay_footprint(actor: int) -> void:
	var missed := PackedInt32Array()
	var covers: int = 1 - _footprint_low[actor]
	for cell in _footprint_cells(actor):
		if _ground_cells[cell] < 255:
			_ground_cells[cell] += 1
			_cover_cells[cell] += covers
			_walk_cells[cell] = 1
		else:
			missed.append(cell)
	if not missed.is_empty():
		_footprint_missed[actor] = missed


## Take the footprint of `actor` out (`by` -1) or put it back (1) on the cells it counted.
func _mark_footprint(actor: int, by: int) -> void:
	var missed: PackedInt32Array = _footprint_missed.get(actor, PackedInt32Array())
	var covers: int = by * (1 - _footprint_low[actor])
	for cell in _footprint_cells(actor):
		if missed.is_empty() or not missed.has(cell):
			_ground_cells[cell] += by
			_cover_cells[cell] += covers
			_walk_cells[cell] = 1 if _ground_cells[cell] != 0 or _hole_cells[cell] != 0 else 0


## The cells of the footprint of `actor` in the grid as it is now: those whose centres lie in its
## box, or in its circle. Made each call (a footprint is laid when a body enters or changes, never
## each step).
func _footprint_cells(actor: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	var centre: Vector2 = _footprint_at[actor]
	var half: Vector2 = _footprint_half[actor]
	var low: Vector2 = (centre - half - _bounds.position) / WALL_CELL
	var high: Vector2 = (centre + half - _bounds.position) / WALL_CELL
	# A cell's centre is at its index and a half: in the box from ceil(low - 0.5) on, up to (not
	# with) ceil(high - 0.5).
	var is_round: bool = _footprint_round[actor] != 0
	var radius_sq: float = half.x * half.x
	for y in range(maxi(ceili(low.y - 0.5), 0), mini(ceili(high.y - 0.5), _wall_h)):
		for x in range(maxi(ceili(low.x - 0.5), 0), mini(ceili(high.x - 0.5), _wall_w)):
			if is_round and (_bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * WALL_CELL).distance_squared_to(centre) >= radius_sq:
				continue
			cells.append(y * _wall_w + x)
	return cells


## How far along `from`->`to` (0 to 1) the path first enters a solid cell, or -1.0
## when it does not. Walks the cells the path crosses (Amanatides and Woo), at
## most |dx| + |dy| + 1 of them, in cells.
func wall_hit(from: Vector2, to: Vector2) -> float:
	if not _has_walls:
		return -1.0
	var start: Vector2 = (from - _bounds.position) / WALL_CELL
	var delta: Vector2 = (to - from) / WALL_CELL
	var cx: int = floori(start.x)
	var cy: int = floori(start.y)
	var end_x: int = floori(start.x + delta.x)
	var end_y: int = floori(start.y + delta.y)
	if cx == end_x and cy == end_y:
		# The usual step stays in one cell.
		if cx >= 0 and cx < _wall_w and cy >= 0 and cy < _wall_h and _wall_cells[cy * _wall_w + cx] != 0:
			return 0.0
		return -1.0
	if absi(end_x - cx) <= 1 and absi(end_y - cy) <= 1 and mini(cx, end_x) >= 0 and maxi(cx, end_x) < _wall_w and mini(cy, end_y) >= 0 and maxi(cy, end_y) < _wall_h:
		# A short path (a shot's step, a staff from the feet to its tip) only crosses the up to four
		# cells of its corners: when none is solid it meets no wall, without the walk below
		# (performance pass, 2026-10-28).
		var row0: int = cy * _wall_w
		var row1: int = end_y * _wall_w
		if _wall_cells[row0 + cx] == 0 and _wall_cells[row0 + end_x] == 0 and _wall_cells[row1 + cx] == 0 and _wall_cells[row1 + end_x] == 0:
			return -1.0
	return _first_filled(_wall_cells, from, to)


## As `wall_hit`, of the rooms' walls that are no mouth alone (`is_void_wall`'s grid, which only a laying
## writes): no door and no solid shot stops it. The frame asks it through `view` (`RoomGridView.clip_to_void_walls`).
func void_wall_hit(from: Vector2, to: Vector2) -> float:
	return _first_filled(_void_cells, from, to) if _has_walls else -1.0


## How far along `from`->`to` (0 to 1) the path first enters a cell of `cells` (a byte a cell of the wall
## grid) that is not 0, or -1.0.
func _first_filled(cells: PackedByteArray, from: Vector2, to: Vector2) -> float:
	var start: Vector2 = (from - _bounds.position) / WALL_CELL
	var delta: Vector2 = (to - from) / WALL_CELL
	var cx: int = floori(start.x)
	var cy: int = floori(start.y)
	var end_x: int = floori(start.x + delta.x)
	var end_y: int = floori(start.y + delta.y)
	if absi(end_x - cx) + absi(end_y - cy) > NATIVE_RAY_CELLS and WallSlide.native_on():
		# A long ray (an AI's sight and line of fire) in C++ (sim-native SN4), the walk below to the bit;
		# -2 only for a grid the kernel refused.
		var hit: float = WallSlide.wall_hit(cells, _wall_w, _wall_h, WALL_CELL, _bounds.position, from, to)
		if hit != -2.0:
			return hit
	var step_x: int = 1 if delta.x > 0.0 else -1
	var step_y: int = 1 if delta.y > 0.0 else -1
	var next_x: float = INF
	var next_y: float = INF
	var per_x: float = INF
	var per_y: float = INF
	if delta.x != 0.0:
		per_x = absf(1.0 / delta.x)
		next_x = (float(cx + (1 if step_x > 0 else 0)) - start.x) / delta.x
	if delta.y != 0.0:
		per_y = absf(1.0 / delta.y)
		next_y = (float(cy + (1 if step_y > 0 else 0)) - start.y) / delta.y
	var t: float = 0.0
	# Every cell the path crosses, however fast the shot (no cap: owner, 2026-11-09): a wall it
	# reaches is hit, and open air is never taken for one.
	var full: int = absi(end_x - cx) + absi(end_y - cy) + 1
	for _n in full:
		if cx >= 0 and cx < _wall_w and cy >= 0 and cy < _wall_h and cells[cy * _wall_w + cx] != 0:
			return t
		if next_x < next_y:
			t = next_x
			next_x += per_x
			cx += step_x
		else:
			t = next_y
			next_y += per_y
			cy += step_y
		if t > 1.0:
			return -1.0
	return -1.0


## The first cell of the ground (`set_footprint`) when `ground`, of the wall grid's bits in
## `wall_mask` (0: none; 255: every wall, a mouth too; PAST_MOUTHS: sight's) and with `holes` of the
## holes (`set_holes`), on the path from `from` to `to`, as `wall_hit` finds a wall: t in [0, 1] where
## the path enters it, -1 when there is none. Not a shot's (shots hit a blocking body, they do not stop
## on its ground): an AI's walk and sight (`walk_clear`, `clear_run`, `sight_clear` past
## a mouth), so it has none of `wall_hit`'s fast paths. A long way (past NATIVE_RAY_CELLS) is walked by
## the native module's `BodyKernel.way_hit` when it is loaded (sim-native SN4), this loop to the bit.
func _way_hit(from: Vector2, to: Vector2, wall_mask: int, ground: bool, holes: bool, hovers: bool = false) -> float:
	var with_holes: bool = holes and _holes_for(hovers)
	var walls: bool = wall_mask != 0 and _has_walls
	var with_ground: bool = with_holes or (ground and _footprints_laid > 0 and not hovers)
	if not walls and not with_ground:
		return -1.0
	var grid: PackedByteArray = _floor_of(with_holes, hovers)
	var start: Vector2 = (from - _bounds.position) / WALL_CELL
	var delta: Vector2 = (to - from) / WALL_CELL
	var cx: int = floori(start.x)
	var cy: int = floori(start.y)
	if absi(floori(start.x + delta.x) - cx) + absi(floori(start.y + delta.y) - cy) > NATIVE_RAY_CELLS and WallSlide.native_on():
		# A long way (an AI's walk and sight) in C++ (sim-native SN4), the walk below to the bit.
		var way: float = WallSlide.way_hit(_wall_cells, grid, _wall_w, _wall_h, WALL_CELL, _bounds.position, from, to, wall_mask, walls, with_ground)
		if way != -2.0:
			return way
	var step_x: int = 1 if delta.x > 0.0 else -1
	var step_y: int = 1 if delta.y > 0.0 else -1
	var next_x: float = INF
	var next_y: float = INF
	var per_x: float = INF
	var per_y: float = INF
	if delta.x != 0.0:
		per_x = absf(1.0 / delta.x)
		next_x = (float(cx + (1 if step_x > 0 else 0)) - start.x) / delta.x
	if delta.y != 0.0:
		per_y = absf(1.0 / delta.y)
		next_y = (float(cy + (1 if step_y > 0 else 0)) - start.y) / delta.y
	var t: float = 0.0
	var full: int = absi(floori(start.x + delta.x) - cx) + absi(floori(start.y + delta.y) - cy) + 1
	for _n in full:
		if cx >= 0 and cx < _wall_w and cy >= 0 and cy < _wall_h:
			var cell: int = cy * _wall_w + cx
			if (with_ground and grid[cell] != 0) or (walls and (_wall_cells[cell] & wall_mask) != 0):
				return t
		if next_x < next_y:
			t = next_x
			next_x += per_x
			cx += step_x
		else:
			t = next_y
			next_y += per_y
			cy += step_y
		if t > 1.0:
			return -1.0
	return -1.0


## The wall grid's byte at `point` (0 outside the grid).
func cell_at(point: Vector2) -> int:
	var x: int = floori((point.x - _bounds.position.x) / WALL_CELL)
	var y: int = floori((point.y - _bounds.position.y) / WALL_CELL)
	return _wall_cells[y * _wall_w + x] if x >= 0 and x < _wall_w and y >= 0 and y < _wall_h else 0


## True when the grid's cell (`cell_x`, `cell_y`), WALL_CELL pixels a side counted from the corner of
## the bounds, holds anything a walk stops at: a wall of any kind (a room's, a mouth, the void, a solid
## shot's stone), the ground of a body that cannot move, or a hole; outside the grid, true. As
## `circle_blocked` with holes asks of one point in it. A read for an AI's way-finding
## (gameplay/ai/ways.gd, the owner, 2026-12-10), which takes the cells two by two: the layers stay
## the grid's own, read and never handed out. A body that `hovers` stops at no body's ground and
## at no hole but the void round the room (`_floor_of`).
func walk_blocked(cell_x: int, cell_y: int, hovers: bool = false) -> bool:
	if cell_x < 0 or cell_x >= _wall_w or cell_y < 0 or cell_y >= _wall_h:
		return true
	var cell: int = cell_y * _wall_w + cell_x
	return _wall_cells[cell] != 0 or ((_has_outside and _outside_cells[cell] != 0) if hovers else _walk_cells[cell] != 0)


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state
## on the wire"): the footprints are one for each actor, as many as said, and together no more ground than bodies stand on.
static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
	for name: StringName in [&"_footprint_at", &"_footprint_half", &"_footprint_round", &"_footprint_low"]:
		if state[name].size() != ACTORS:
			return "%s has %d rows" % [name, state[name].size()]
	var laid: int = 0
	var cells: float = 0.0
	for half: Vector2 in state[&"_footprint_half"]:
		laid += 1 if half.x > 0.0 else 0
		cells += maxf(half.x, 0.0) * 2.0 / WALL_CELL * maxf(half.y, 0.0) * 2.0 / WALL_CELL
	if laid != state[&"_footprints_laid"] or not cells <= StateForm.MANY:
		return "%d footprints on %f cells, %d said" % [laid, cells, state[&"_footprints_laid"]]
	return StateForm.far_problem(state, [&"_footprint_at", &"_footprint_half"])
