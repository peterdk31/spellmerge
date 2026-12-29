extends CanvasLayer
## The Y map (connected biomes CB9, decision 28: "Holding Y shows the map over that player's own
## view; nobody else stops"): while a player of this machine holds `map` (Y; M on the keyboard), the
## party's map of the biome opens over that player's own view, inside its cell of the split screen
## (`ScreenViews`), once held past PEEK_AFTER (a tap's time), and closes as it is let go: the small peek. A tap opens the large map instead
## (the owner, 2026-12-08: the HUD's `map_full.gd` tells it, `map_full_shown`): the same drawing at up
## to FULL_SCALE, as large as fits in the middle of that player's cell, where the player picks a room
## to teleport to (the HUD's pick, `map_pick_changed`). Nobody else stops and nothing in the game
## waits: the hold is read from the device here and never reaches the simulation, and what is drawn is
## the party's map as Flow tells it (`rooms_seen`, its state). View only; nothing in the game reads it.
##
## **What it shows:** every room the party has entered (the floor's light stone) and every room only
## shown (the run stat `map_reveal`: the stone's shadow), each in its own shape (its floor at
## MAP_CELL world pixels a map pixel, read once from the grid as the biome is laid); each bridge with a
## seen room at an end, and the room at its other end in the stone's shadow too, so no bridge ends in
## the dark (the owner, 2026-11-20: "There should be no dead ends!"; a secret room not yet found, and
## its bridge, stay undrawn); each room's icon (`RoomKind.icon`, `kind_icon.gd`:
## the same as on a chamber run's doors, the owner, 2026-12-29; at the size drawn for the map's scale,
## `icon_side`) on the rooms seen and on those a drawn bridge leads to (their mouth tells it already,
## `mouth_symbols.gd`); and every wizard, a dot in
## its hat colour. **A player's own sense** (the run stat `secret_sense`, told for each seat by
## `run_stats_told`; the owner's answer of 2026-11-19): on that player's map only, each secret
## room (a kind whose door is `RoomKind.DOOR_SECRET`) not otherwise drawn whose rectangle lies within
## `secret_sense` pixels of a room the party entered is drawn too, in a look of its own so it reads
## as secret (the owner, 2026-11-19): a faint void light, the palette's Void shadow and base
## (`SENSED_STAGES`). It is worked out each frame from the party's map, the pieces and the seat's stat, so it is
## the same on every machine and needs nothing of its own saved: per player, and view only.
##
## **Where:** the peek is a frame round the map, centred on the anchor of the player's view (where its
## wizards are drawn), as large as fits inside that view's cell EDGE layout pixels in (a convex cell:
## a rectangle whose corners are inside it is inside it) and no more than PEEK_SHARE of the cell's box
## each way (it stays small beside the large map), the map at a whole scale (1 to MAX_SCALE); a
## cell too small for it all shows the part round the player's wizard, cut at the frame. The large map
## is centred on the middle of the cell (`cell_middle`), at a whole scale up to FULL_SCALE; one too big
## for the cell even at 1 fills as much of it as fits and shows the part round the pick (else the
## wizard), scrolling there eased (SCROLL_RATE) as the pick moves. With one picture the cell is the
## screen.
##
## **Smooth** (docs/STYLE.md): it opens from its middle row out through OPEN_STAGES heights at FPS and
## closes the same way back. While it is open, a piece newly drawn comes in through the stone's shades
## (none, shadow, base, light; a room only shown stops at its shadow, a bridge at its base; a sensed
## secret room through the stone's shadow, the void's shadow and the void's base), a room
## entered climbs from its shadow to its light, and an icon rises in by rows, each a step a frame at
## FPS; and a piece's shape comes in by IN_STAGES too (the owner, 2026-11-20: a room only known through
## a bridge never pops in): a quarter of its pixels, then half (keeping the quarter), then all, a stage
## a frame beside its shades; with every map shut they are drawn as they stand. A frame whose size or scale must change (the
## screen split or merged under it) closes and opens again at its new size; it never jumps. Whole
## pixels; nothing fades.
##
## **A done room** (the owner, 2026-11-20, #883 and #888): a room that is done (Feel's room hearing,
## `is_done`: a fight's cleared, a fountain drawn dry, a reward, treasure or secret room's rewards
## taken; `KindIcon.done_by`, never a shop) shows its icon in the calm done look
## (`kind_icon.gd`: dimmed, a tick over it), as its doorway signs do; on an open map it steps in a
## stage a frame at FPS, with every map shut (or told again after a restore) drawn as it stands. A
## secret room's icon is drawn only once the room is found (its rock broken: `is_opened`).
##
## **A gate's need mark** (open-world OW4, `gate_marks.gd`): over a room behind a gate not passed yet whose
## icon is drawn, a small mark of what passes it (a key; a rock's element as a gem in its tint), lit
## while any seat holds the answer and dimmed while none does, a shade a frame at FPS either way; it
## rises in by rows as an icon does, and sinks out by rows once its gate is passed. With every map shut
## (or told again after a restore) it is drawn as it stands.
##
## **The portal home** (`home_mark.gd`): over the icon of the room it stands open in, a small ring in
## the void's light, rising in by rows from the moment it opens (drawn as it stands with every map shut or
## told again).
##
## **Joins between biomes** (open-world OW11b, Feel's room hearing: Flow's `world_joins_shown`): a
## hidden join is never drawn while hidden (as if there were none), and draws as any bridge once shown;
## a main join still sealed carries a small seal over its middle (SEAL_SIDE map pixels, the stone's
## shadow round its light), which rises in by rows and sinks out by rows as it opens, a row a frame at
## FPS (drawn as it stands with every map shut or told again).
##
## **The last place's door** (`boss_skulls.gd`, `GateMarks.skulls`): over the door, once its room is drawn, a
## skull a boss that keeps it shut, lit as that boss falls.
##
## **A chamber run** (docs/milestones/chamber-runs.md, CH3; `chamber_map_look.gd`): its rooms stand a
## world apart and nothing can be gone back to, so its map shows only the party's room, in its shape, with
## what waits behind each door, and the way the party came over it. Every map open as the party moves
## on shuts and opens again on the next room.
##
## **The pick** (the large map's only): the room the HUD picked is outlined in the seat's colour
## (PICK_STAGES), and beside it, on each side whose d-pad arm leads somewhere (`map_pick_changed`'s
## `ways`), a small arrow pointing that arm's way, slid along that side toward the room it leads to,
## growing in by rows with the outline; a new pick or new arms step the old out first.
##
## **Told to the HUD:** each seat's frame and whether it is fully open (`map_frame_shown`, as either
## changes), so the HUD's legend sits inside it, and where the pick is outlined once whole
## (`map_pick_shown`), so the HUD's A "Teleport" tag sits by it (`hud/panels/map_legend.gd`).
##
## Feel's: a canvas layer under the HUD's (`LAYER`), a frame (a Control that clips) a seat; stepped once
## a frame (`step`). Nothing is allocated while it is drawn.

const ActorsScript := preload("res://core/actors/actors.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")
const PixelMarkScript := preload("res://gameplay/feel/pixel_mark.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const LootMarkersScript := preload("res://gameplay/feel/loot_markers.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
const HomeMarkScript := preload("res://gameplay/feel/home_mark.gd")
const ChamberMapLookScript := preload("res://gameplay/feel/chamber_map_look.gd")
const ChamberDoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")

## Under the HUD's panels and menus (layer 10, `hud/panels/panels.tscn`), over the world's views.
const LAYER: int = 9
## The action held (project.godot: Y on a pad, M on the keyboard).
const ACTION: StringName = &"map"
## World pixels a map pixel.
const MAP_CELL: float = 16.0
## Places' floors read in one slice of a run's start (`_read_floors`).
const FLOORS_A_SLICE: int = 8
## How wide the floors' sheet is (`_lay_sheet`), in map pixels.
const SHEET_WIDE: int = 512
## The opening's heights (0 shut ... OPEN_STAGES open) and the frames a second it steps at.
const OPEN_STAGES: int = 4
const FPS: float = 12.0
## The most a map pixel grows to (screen pixels): on the peek, and on the large map.
const MAX_SCALE: int = 3
const FULL_SCALE: int = 6
## How long `map` must be held before the peek opens, in real seconds: a tap's time, as the HUD's
## (`MapFull.TAP_SECONDS`, hud/panels/map_full.gd; a test keeps the two the same).
const PEEK_AFTER: float = 0.25
## The most of its cell's box the peek takes each way (the large map takes all of it that fits).
const PEEK_SHARE: float = 0.6
## How fast a cut large map scrolls to its pick (the share of the way left a second, eased).
const SCROLL_RATE: float = 10.0
## A pick's arrow: its rows (tip first) and its gap from the outline (layout pixels); its pixel is the
## band's (`band_of`).
const ARROW_ROWS: int = 3
const ARROW_GAP: float = 2.0
## The map scale from which the pick's band and arrows are drawn two layout pixels wide.
const BOLD_FROM: int = 3
## Screen pixels kept between the frame and its cell's edge, and between the frame and the map.
const EDGE: float = 4.0
const PAD: int = 4
## A room's level in `rooms_seen`.
const SHOWN: int = 1
const ENTERED: int = 2
## The most a room's icon takes, in map pixels (`icon_side`): inside the smallest room.
const ICON_SIDE: int = 12
## A wizard's dot, its side in map pixels (inside its dark edge of a screen pixel).
const DOT: int = 2
## One art pixel, in layout pixels (ART4: the dots and the pick are drawn at the art's detail).
const ART: float = PixelShape.ART_PIXEL
## The pick's outline round a room (`map_pick_changed`, the HUD's; the owner, 2026-11-19): its stages
## at FPS, 0 none, then its four corners' dots, then brackets of BRACKET map pixels, then the whole
## outline, in the seat's own colour, a screen pixel wide outside the room's box.
const PICK_STAGES: int = 3
const BRACKET: int = 3

## The pieces (Feel's room hearing: which places are walkways, each room's kind) and the input manager
## (`core/input`, the "PlayerInput" autoload; null: nothing is held).
var pieces: RoomHearingScript = null
## The loot lying this frame (`loot_markers.gd`'s spots; null: none): each chest and each item of rare
## or better in a room the seat's map reveals (`reveals_loot`) gets an icon (docs/milestones/run-loop.md,
## RL1), its tier's colour over the Outline, a chest's a small chest.
var loot: LootMarkersScript = null
## The gates and their needs (`gate_marks.gd`, Feel's; null: no mark is drawn).
var marks: GateMarksScript = null
## The open portal home (`home_mark.gd`, Feel's; null: no mark is drawn).
var home: HomeMarkScript = null
var input: InputManagerScript = null
## A chamber run's doors as the world draws them (Feel's; null: none on the map), and its map.
var chamber_doors: ChamberDoorLooksScript = null
var _chambers: ChamberMapLookScript = ChamberMapLookScript.new()

## The biome as the map draws it, by place: its rectangle (world pixels), its floor (a white mask at
## MAP_CELL), whether it is a room, a walkway's two rooms (-1: none), a room's icon on the sheet.
var _rects: Array[Rect2] = []
var _floors: Array[ImageTexture] = []
## How many of them are read (`_read_floors`).
var _floors_read: int = 0
## Every floor on one sheet (`_lay_sheet`, once the last is read; null before), so a map draws them all in
## one call, and by place where its floor lies on it.
## The floors' pictures are kept only until it is laid, so none is read back from the GPU.
var _floor_sheet: ImageTexture = null
var _floor_images: Array[Image] = []
var _sheet_at: PackedVector2Array = PackedVector2Array()
## By place, its floor thinned to each stage before whole (`thinned`: IN_STAGES - 1 of them; null until
## first drawn, `_thinned_floor`: a world's places are many and few are drawn thinned), and the stage its
## shape is drawn at (0 none ... IN_STAGES whole).
var _floors_in: Array = []
var _in: PackedInt32Array = PackedInt32Array()
var _room: PackedByteArray = PackedByteArray()
var _ends: PackedInt32Array = PackedInt32Array()
var _icons: Array[Rect2] = []
## The pieces' box (world pixels).
var _area: Rect2 = Rect2()
## The party's map as told last (`rooms_seen`).
var _seen: PackedByteArray = PackedByteArray()
## By place: a secret room (1). By seat: its `secret_sense` (pixels; `run_stats_told`).
var _secret: PackedByteArray = PackedByteArray()
var _sense: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## By seat and place (seat * places + place): a secret room sensed by that seat drawn (0 none, then
## its stage of `_sensed_shades`, up to SENSED_STAGES).
var _sense_shade: PackedInt32Array = PackedInt32Array()
## By seat and place: sensed now (1), worked out again only when the party's map, a seat's stat or
## the biome changes (`_sensed_stale`).
var _sensed: PackedByteArray = PackedByteArray()
var _sensed_stale: bool = true
## True while every map is shut and the pieces' looks were not yet settled to what they want: they
## are only drawn once a map opens, so they are settled when read (`_settled`), not every frame (the
## performance pass, 2026-11-21: half a millisecond a frame in a biome, the map shut).
var _unsettled: bool = false
## How many secret rooms were found (opened) when last read: a change works the senses out again.
var _found_secrets: int = 0
## By seat: held now, the opening's stage, its frame (screen pixels) and scale, and where the map's
## corner sits in its frame (screen pixels).
var _held: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## Place and tell every seat's frame every frame, shut or not (`step`; for tests), and how many
## frames did none of it (for tests).
var asks_every_frame: bool = false
var skipped_frames: int = 0
var _stage: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _frame: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
var _scale: PackedInt32Array = PackedInt32Array([1, 1, 1, 1])
var _origin: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _maps: Array[SeatMap] = []
## By seat: its frame closing to open again at a new size or scale (1).
var _reopen: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## By seat: the views it was laid out in while open (their count and its view): a frame keeps its size
## while it stays in them and still fits (a moving player or camera never closes it), and reopens
## only when the split changes under it or it no longer fits.
var _laid_views: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _laid_view: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## By seat: the room outlined on its map, the room picked next (`map_pick_changed`; -1 none: the
## outline steps out of the old room before it steps into the new) and the outline's stage.
var _pick: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _pick_next: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _pick_stage: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: the room each d-pad arm leads to, drawn and next (`map_pick_changed`'s `ways`).
var _ways: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _ways_next: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
## By seat: its large map open (1, `map_full_shown`), and whether the frame open now was laid out as
## the large map (1): a change of the two closes it to open again as the other.
var _full: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## By seat: how long `map` has been held free (real seconds; 0 while captured or on the large map),
## and how long it must be before the peek opens (PEEK_AFTER; tests that step by no time set 0).
var _hold_for: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var peek_after: float = PEEK_AFTER
var _laid_full: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## By seat: where a cut large map's corner is scrolling (frame pixels, unrounded).
var _scroll: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## By seat: the pick's box told to the HUD last (`map_pick_shown`).
var _told_pick: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
## By place: the stone's shade drawn (0 none, 1 shadow, 2 base, 3 light) and its icon's rows shown.
var _shade: PackedInt32Array = PackedInt32Array()
var _icon_rows: PackedInt32Array = PackedInt32Array()
## By place: a room whose kind shows the done look once done (1), and that look's stage drawn; the room
## hearing's `done_again` read last.
var _tells_done: PackedByteArray = PackedByteArray()
var _done: PackedInt32Array = PackedInt32Array()
var _read_again: int = 0
## By place: its need mark's rows shown (0 ... GateMarks.MARK_SIDE) and its light stage (0 dimmed ...
## GateMarks.LIT); the marks' `told_again` read last.
var _mark_rows: PackedInt32Array = PackedInt32Array()
## By place: a sealed join's seal rows shown (0 ... SEAL_SIDE), and the joins' telling again read last.
var _seal_rows: PackedInt32Array = PackedInt32Array()
var _joins_again: int = 0
var _mark_lit: PackedInt32Array = PackedInt32Array()
var _marks_again: int = 0
## The portal home's place (-1: none), its mark's rows shown, and the telling of it read last.
var _home_place: int = -1
var _home_rows: int = 0
var _home_told: int = 0
## The wizards' places and colours this frame (world pixels; INF: none), by seat.
var _wizard_at: PackedVector2Array = PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
var _wizard_colour: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
## The bus (`map_frame_shown`, told to the HUD's legend) and, by seat, the frame told last and whether
## it was open then.
var _events: EventBus = null
var _told_frame: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
var _told_open: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _laid_places: int = -1
var _laid_world: int = -1
var _clock: float = 0.0
## The stone's shades (shadow, base, light).
var _stone: PackedColorArray = Palette.shades_of(&"stone")
## A sensed secret room's stages, coming in: as a room only shown (the stone's shadow), then the
## void's shadow, then its faint light (the void's base; the owner, 2026-11-19).
const SENSED_STAGES: int = 3
## The stages a piece's shape comes in by on an open map: a quarter of its pixels, half, all.
const IN_STAGES: int = 3
## A sealed join's seal on the map, map pixels a side (open-world OW11b).
const SEAL_SIDE: int = 3
var _sensed_shades: PackedColorArray = PackedColorArray([Palette.shades_of(&"stone")[0], Palette.shades_of(&"void")[0], Palette.shades_of(&"void")[1]])


## One seat's frame: a Control that clips, drawing its seat's map.
class SeatMap extends Control:
	var seat: int = 0
	var view: Object = null
	## Its frame's rows hidden above it while it opens.
	var top: int = 0

	func _draw() -> void:
		view.call(&"draw_map", self, seat)


func _init() -> void:
	layer = LAYER
	for seat in ActorsScript.SEATS:
		var map := SeatMap.new()
		map.name = "Map%d" % (seat + 1)
		map.seat = seat
		map.view = self
		map.clip_contents = true
		map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.visible = false
		_maps.append(map)
		add_child(map)


func bind(events: EventBus) -> void:
	# Laid out in layout pixels and drawn at the picture's scale (core/display/picture_grid.gd); Feel
	# hands it the views in layout pixels.
	PictureGrid.keep_fitted(self)
	_events = events
	if events != null:
		ViewLater.hear(events.rooms_seen, _on_rooms_seen)
		ViewLater.hear(events.run_stats_told, _on_run_stats_told)
		ViewLater.hear(events.map_pick_changed, _on_map_pick_changed)
		ViewLater.hear(events.map_full_shown, _on_map_full_shown)


## The room seat `seat` picked on its map and where each d-pad arm leads from it (the HUD's
## `map_pick_changed`): the old outline and arrows step out to nothing, then the new ones step in
## (from its corners), never a jump.
func _on_map_pick_changed(seat: int, room: int, ways: PackedInt32Array) -> void:
	if seat < 0 or seat >= ActorsScript.SEATS:
		return
	_pick_next[seat] = room
	_ways_next[seat] = ways


## Seat `seat`'s large map opened or closed (the HUD's `map_full_shown`).
func _on_map_full_shown(seat: int, open: bool) -> void:
	if seat >= 0 and seat < ActorsScript.SEATS:
		_full[seat] = 1 if open else 0


## True while seat `seat`'s frame is the large map's (for tests).
func is_full(seat: int) -> bool:
	return seat >= 0 and seat < ActorsScript.SEATS and _laid_full[seat] != 0 and _maps[seat].visible


## The room each arm leads to that seat `seat`'s arrows are drawn for now (for tests).
func ways_drawn(seat: int) -> PackedInt32Array:
	return _ways[seat]


## The room seat `seat` has picked (the one outlined next) and its outline's stage (for tests).
func pick_of(seat: int) -> int:
	return _pick_next[seat]


## The room seat `seat`'s outline is drawn round now (for tests).
func outlined_of(seat: int) -> int:
	return _pick[seat]


func pick_stage_of(seat: int) -> int:
	return _pick_stage[seat]


func _on_rooms_seen(seen: PackedByteArray, _again: bool) -> void:
	_seen = seen
	_sensed_stale = true
	_settle_later()


func _on_run_stats_told(player: int, stats: Dictionary) -> void:
	if player < 0 or player >= _sense.size():
		return
	_sense[player] = float(stats.get(&"secret_sense", 0.0))
	_sensed_stale = true
	_settle_later()


## With every map shut, the pieces' looks are settled when next read (`_settled`: a map opening, a
## test), not here: settling walks every place of the world, 5 to 10 ms in a biome laid whole, and the
## party's map is told at every room entered (the frame-dips task of 2026-12-13).
func _settle_later() -> void:
	if not _any_open():
		_unsettled = true


## Seat `seat`'s opening (0 shut ... OPEN_STAGES), its frame (screen pixels) and its map's scale (for
## tests).
func stage_of(seat: int) -> int:
	return _stage[seat] if seat >= 0 and seat < _stage.size() else 0


func frame_of(seat: int) -> Rect2i:
	return _frame[seat] if seat >= 0 and seat < _frame.size() else Rect2i()


func scale_of(seat: int) -> int:
	return _scale[seat] if seat >= 0 and seat < _scale.size() else 1


## The part of the screen seat `seat`'s map covers now (its frame as far as it has opened).
func shown_rect(seat: int) -> Rect2i:
	var map: SeatMap = _maps[seat] if seat >= 0 and seat < _maps.size() else null
	if map == null or not map.visible:
		return Rect2i()
	return Rect2i(Vector2i(map.position), Vector2i(map.size))


## Place `place`'s shade drawn now (0 none, 1 the stone's shadow, 2 its base, 3 its light) and its
## icon's rows shown (for tests).
func shade_of(place: int) -> int:
	_settled()
	return _shade[place] if place >= 0 and place < _shade.size() else 0


## Room `place`'s icon's done look's stage (0 none ... `KindIcon.DONE_STAGES`; for tests).
func done_of(place: int) -> int:
	_settled()
	return _done[place] if place >= 0 and place < _done.size() else 0


func icon_rows_of(place: int) -> int:
	_settled()
	return _icon_rows[place] if place >= 0 and place < _icon_rows.size() else 0


## Room `place` as sensed on seat `seat`'s map now (0 not drawn, then its stage: 1 the stone's
## shadow, 2 the void's shadow, 3 the void's base; for tests).
func sense_shade_of(seat: int, place: int) -> int:
	_settled()
	var at: int = seat * _rects.size() + place
	return _sense_shade[at] if seat >= 0 and place >= 0 and place < _rects.size() and at < _sense_shade.size() else 0


## The colour place `place` is drawn in on seat `seat`'s map now (transparent: not drawn). A secret
## room the seat senses is drawn in its own look while its stage is past the stone's shadow, so as
## the party's map takes it over (entered, shown) it steps down through the void's shadow, never
## jumping from the void's light to the stone (the review's).
func drawn_colour(seat: int, place: int) -> Color:
	_settled()
	var shade: int = _shade[place] if place >= 0 and place < _shade.size() else 0
	var sensed: int = sense_shade_of(seat, place)
	if sensed > 1 or (shade <= 0 and sensed > 0):
		return _sensed_shades[sensed - 1]
	return _stone[shade - 1] if shade > 0 else Color.TRANSPARENT


func _drawn(seat: int, place: int) -> bool:
	_settled()
	return (place < _shade.size() and _shade[place] > 0) or sense_shade_of(seat, place) > 0


## True when seat `seat`'s own map draws secret room `place`, which the party's map does not, by the
## seat's `secret_sense`: it lies within that many pixels (slab to slab, `sense_gap`) of a room entered.
func senses(seat: int, place: int) -> bool:
	if seat < 0 or seat >= _sense.size() or _sense[seat] <= 0.0 or place < 0 or place >= _rects.size():
		return false
	if _secret[place] == 0 or draws(place):
		return false
	var reach: float = _sense[seat]
	for room in _rects.size():
		if _room[room] != 0 and _level(room) >= ENTERED and sense_gap(_rects[place], _rects[room]) <= reach:
			return true
	return false


## How far apart two rooms of place rectangles `a` and `b` stand for a secret sense: their slabs'
## distance (each rectangle less its void frame, `RoomBase.VOID_FRAME`), since the places touch (the
## short bridges, 2026-12-08: a bridge's two rooms 64 px apart).
static func sense_gap(a: Rect2, b: Rect2) -> float:
	return gap_between(a.grow(-RoomBase.VOID_FRAME), b.grow(-RoomBase.VOID_FRAME))


## The distance between rectangles `a` and `b` (0 when they touch or overlap).
static func gap_between(a: Rect2, b: Rect2) -> float:
	var x: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var y: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(x, y).length()


## How many places the map knows.
func places() -> int:
	return _rects.size()


## True when the map draws place `place` now: a room seen, or led to by a bridge drawn (in the shown
## room's shadow); a bridge with a seen room at one end and a room the map may draw at the other. So
## no bridge on the map ends in the dark (the owner, 2026-11-20: "There should be no dead ends!"): a
## secret room not yet found is never drawn for its bridge, and so neither is its bridge. A secret
## room is drawn only once found, whichever way it is reached (the owner, 2026-11-20): never for being
## shown on the party's map (`map_reveal`), and a found one reached by a rune, with no bridge to draw
## it for, in the shown room's shadow.
func draws(place: int) -> bool:
	if place < 0 or place >= _rects.size():
		return false
	if in_chambers():
		return place == _chambers.room
	if _room[place] == 0:
		return _bridge_drawn(place)
	if _secret[place] != 0:
		return _level(place) >= ENTERED or (pieces != null and pieces.is_opened(place))
	if _level(place) >= SHOWN:
		return true
	if not _may_draw(place):
		return false
	for other in _rects.size():
		if _room[other] == 0 and (_ends[other * 2] == place or _ends[other * 2 + 1] == place) and _bridge_drawn(other):
			return true
	return false


## The place whose rectangle holds `at` (world pixels), or -1 (none, or no biome laid).
func place_at(at: Vector2) -> int:
	for place in _rects.size():
		if _rects[place].has_point(at):
			return place
	return -1


## True when loot lying at `at` (world pixels) may be given away to the seats of `seats` (a bit a
## seat): by an edge marker, a label or a Y map icon (docs/milestones/run-loop.md, RL1). Only in a room
## the party has entered or the map shows (`map_reveal`), a walkway whose bridge is drawn, and a secret
## room only once found or sensed by one of those seats (`secret_sense`): the dimmed unvisited rooms
## never give a chest or loot away. With no biome laid (the hub, a single room) all is seen.
func reveals_loot(at: Vector2, seats: int) -> bool:
	if _rects.is_empty():
		return true
	var place: int = place_at(at)
	if place < 0:
		return false
	if _room[place] == 0:
		return _bridge_drawn(place)
	if _secret[place] != 0:
		if _level(place) >= ENTERED or (pieces != null and pieces.is_opened(place)):
			return true
		for seat in ActorsScript.SEATS:
			if seats & (1 << seat) != 0 and senses(seat, place):
				return true
		return false
	return _level(place) >= SHOWN


## How many secret rooms are opened now (a cheap count, read once a frame).
func _secrets_found() -> int:
	var count: int = 0
	if pieces == null:
		return count
	for place in _secret.size():
		if _secret[place] != 0 and pieces.is_opened(place):
			count += 1
	return count


## True when bridge `bridge` is drawn: a seen room at one end, and both its rooms ones the map may
## draw (a secret room only once found, however it was seen).
func _bridge_drawn(bridge: int) -> bool:
	if pieces != null and pieces.is_join_hidden(bridge):
		return false
	var a: int = _ends[bridge * 2]
	var b: int = _ends[bridge * 2 + 1]
	return (_level(a) >= SHOWN or _level(b) >= SHOWN) and _may_draw(a) and _may_draw(b)


## True when room `room` may be drawn for a bridge leading to it: seen, or no secret room still
## hidden (its rock not broken).
func _may_draw(room: int) -> bool:
	if room < 0 or room >= _rects.size():
		return false
	if _secret[room] == 0:
		return true
	# A secret room only once found, as `draws` (shown by `map_reveal` is not found).
	return _level(room) >= ENTERED or (pieces != null and pieces.is_opened(room))


## True when the map draws room `place`'s icon now (seen, or led to by a drawn bridge).
func draws_icon(place: int) -> bool:
	if place < 0 or place >= _rects.size() or _room[place] == 0 or not _icons[place].has_area() or in_chambers():
		return false
	if _secret[place] != 0 and (pieces == null or not pieces.is_opened(place)):
		# A secret room's icon only once it is discovered (its rock broken; the owner, #888).
		return false
	if _secret[place] != 0:
		# Found: drawn with its room, however it is reached (a rune's has no bridge to draw it for).
		return true
	if _level(place) >= SHOWN:
		return true
	for other in _rects.size():
		if _room[other] == 0 and draws(other) and (_ends[other * 2] == place or _ends[other * 2 + 1] == place):
			return true
	return false


## True while the map is a chamber run's, and that map (for tests).
func in_chambers() -> bool:
	return _chambers.room != ChamberMapLookScript.NONE


func chambers() -> ChamberMapLookScript:
	return _chambers


## A chamber run's map on the room the party is in: at once with every map shut, else as soon as those
## open have shut (they open again on it).
func _follow_chambers() -> void:
	if _chamber_now() != _chambers.room:
		if _any_open():
			_reopen.fill(1)
		else:
			_show_chamber(_chambers_entered())
	if chamber_doors != null:
		_chambers.follow(chamber_doors.all(), _rects[_chambers.room])


## The room the party is in: the last it entered (its first before any is told).
func _chamber_now() -> int:
	for room in range(_rects.size() - 1, 0, -1):
		if _level(room) >= ENTERED:
			return room
	return 0


func _show_chamber(entered: PackedInt32Array) -> void:
	_chambers.show_way(entered, pieces)
	_area = _chambers.area_of(_rects[_chambers.room], MAP_CELL)
	_settle()


## The rooms the party has entered, in order (a chamber map's are numbered row by row); its first
## before any is told.
func _chambers_entered() -> PackedInt32Array:
	var out := PackedInt32Array()
	for room in _rects.size():
		if _level(room) >= ENTERED:
			out.append(room)
	return out if not out.is_empty() else PackedInt32Array([0])


## A world was laid on `grid` (perf plan T4-11i; core/sim/README.md, "Laying"): its places' floors read
## now, at the laying's event (Feel's: `room_entered` of a new world, `rooms_seen` again after a
## restore), on the main thread with the tick parked, before a step may shut or open a door's mouth
## (`RoomGrid.shut_mouth` writes the room's mark `floor_image_of` reads).
func laid(grid: RoomGrid) -> void:
	_lay(grid, grid.places() if grid != null else 0, pieces.world() if pieces != null else 0)


## Once a frame, `delta` real seconds on: the biome read again when a new one is laid with no laying's
## event told (a test's grid laid by hand; `laid` does it in the game) (`grid`), each of
## this machine's seats (`seats_here`) held or not, each opening stepped at FPS, and each open map put
## inside its seat's view's cell of `views` (the screen's views now), its wizards from `table`.
func step(delta: float, table: ActorsScript, seats_here: int, grid: RoomGrid, views: ScreenViewsScript) -> void:
	var places: int = grid.places() if grid != null else 0
	var world_now: int = pieces.world() if pieces != null else 0
	if places != _laid_places or world_now != _laid_world:
		_lay(grid, places, world_now)
	var found: int = _secrets_found()
	if found != _found_secrets:
		# A secret room found draws it for its bridge, so no seat senses it any more (the review's).
		_found_secrets = found
		_sensed_stale = true
	var again: int = pieces.done_again() if pieces != null else 0
	if again != _read_again:
		# The rooms done (cleared, opened, rewards left, fountains) told again after a restore: drawn as
		# they stand, a secret room's icon found or lost by it too.
		_read_again = again
		for place in _done.size():
			_done[place] = _done_wanted(place)
			if _secret[place] != 0:
				_icon_rows[place] = _rows_wanted(place)
	var marks_again: int = marks.told_again if marks != null else 0
	if marks_again != _marks_again:
		# The gates told again after a restore: their marks drawn as they stand.
		_marks_again = marks_again
		for place in _mark_rows.size():
			_mark_rows[place] = _mark_rows_wanted(place)
			_mark_lit[place] = _mark_lit_wanted(place)
	_read_home(grid)
	var joins_again: int = pieces.joins_again() if pieces != null else 0
	if joins_again != _joins_again:
		# The joins told again (a world begun, a restore): their seals drawn as they stand.
		_joins_again = joins_again
		for place in _seal_rows.size():
			_seal_rows[place] = _seal_rows_wanted(place)
	for seat in ActorsScript.SEATS:
		# The peek opens only once the button is held past a tap's time: a tap is the large map's, so
		# it never flashes the peek first (the review's, 2026-12-08).
		_hold_for[seat] = _hold_for[seat] + delta if _holds(seat) and _full[seat] == 0 else 0.0
		var peeks: bool = _holds(seat) and _hold_for[seat] >= peek_after
		_held[seat] = 1 if not _rects.is_empty() and seats_here & (1 << seat) != 0 and (_full[seat] != 0 or peeks) else 0
	if in_chambers():
		_follow_chambers()
	if not _any_open():
		_unsettled = true
	_clock += delta
	var change: float = 1.0 / FPS
	if not is_moving():
		_clock = 0.0
	while _clock >= change:
		_clock -= change
		advance()
	# Every seat's map shut and told shut (the performance pass of 2026-12-14, "work only on change"):
	# placing and telling each seat's frame changes nothing (`_place` hides a shut map, the frame and
	# the pick told are empty already), so a frame of play with the map shut does none of it. A test
	# sets `asks_every_frame` to do it every frame.
	if not asks_every_frame and _shut_and_told():
		skipped_frames += 1
		return
	_place_and_tell(table, views, delta)


## The portal home read where it was told anew: its mark rises in by rows, or stands (told after a restore).
func _read_home(grid: RoomGrid) -> void:
	if home == null or grid == null or home.told == _home_told:
		return
	_home_told = home.told
	_home_place = grid.place_at(home.at) if home.at.is_finite() else -1
	_home_rows = _home_rows_wanted() if home.again else 0
	home.read()


## The wizards read, and each seat's frame placed in its view and told (`step`'s last part).
func _place_and_tell(table: ActorsScript, views: ScreenViewsScript, delta: float) -> void:
	_read_wizards(table)
	for seat in ActorsScript.SEATS:
		_place(seat, views, delta)
		_tell_frame(seat)
		_tell_pick(seat)


## True while every seat's map is shut and hidden, and told so: its frame and pick told empty.
func _shut_and_told() -> bool:
	for seat in ActorsScript.SEATS:
		if _stage[seat] > 0 or _maps[seat].visible or _told_frame[seat] != Rect2i() or _told_open[seat] != 0 or _told_pick[seat] != Rect2i():
			return false
	return true


## Tell the HUD seat `seat`'s frame and whether it is fully open (`map_frame_shown`), as it changes.
func _tell_frame(seat: int) -> void:
	var shown: bool = _maps[seat].visible
	var frame: Rect2i = _frame[seat] if shown else Rect2i()
	var open: int = 1 if shown and _stage[seat] >= OPEN_STAGES else 0
	if frame == _told_frame[seat] and open == _told_open[seat]:
		return
	_told_frame[seat] = frame
	_told_open[seat] = open
	if _events != null:
		# Told in the picture's pixels: the frame is laid out in layout pixels, on a layer drawn at
		# the picture's scale (PictureGrid).
		var by: int = roundi(transform.get_scale().x)
		_events.map_frame_shown.emit(seat, Rect2i(frame.position * by, frame.size * by), open == 1)


## Tell the HUD where seat `seat`'s pick is outlined, once whole on its open large map
## (`map_pick_shown`, picture pixels; empty while none), as it changes.
func _tell_pick(seat: int) -> void:
	var box := Rect2i()
	var room: int = _pick[seat]
	if is_full(seat) and _stage[seat] >= OPEN_STAGES and _pick_stage[seat] >= PICK_STAGES and room >= 0 and room < _rects.size():
		var frame: Rect2i = _frame[seat]
		var inside := Rect2i(frame.position + Vector2i(pick_box(seat, room).position), Vector2i(pick_box(seat, room).size))
		box = inside.intersection(frame)
	if box == _told_pick[seat]:
		return
	_told_pick[seat] = box
	if _events != null:
		var by: int = roundi(transform.get_scale().x)
		_events.map_pick_shown.emit(seat, Rect2i(box.position * by, box.size * by))


## True while an opening still opens or closes, or a piece's look still changes on an open map.
func is_moving() -> bool:
	for seat in ActorsScript.SEATS:
		if _stage[seat] != _stage_wanted(seat) or _pick_stage[seat] != _pick_wanted(seat) or (_pick_changes(seat) and _pick_wanted_next(seat) > 0):
			return true
	if _any_open():
		if marks != null and marks.skulls.is_map_moving(draws(marks.skulls.room)):
			return true
		if _home_rows != _home_rows_wanted():
			return true
		for place in _shade.size():
			if _shade[place] != _shade_wanted(place) or _in[place] != _in_wanted(place) or _icon_rows[place] != _rows_wanted(place) or _done[place] != _done_wanted(place):
				return true
			if _mark_rows[place] != _mark_rows_wanted(place) or _mark_lit[place] != _mark_lit_wanted(place) or _seal_rows[place] != _seal_rows_wanted(place):
				return true
		for at in _sense_shade.size():
			if _sense_shade[at] != _sense_wanted(at):
				return true
	return false


## One stage of every opening and every piece's look (a frame at FPS).
func advance() -> void:
	# A map opening steps from the looks settled now, as a frame of it shut settled them.
	_settled()
	for seat in ActorsScript.SEATS:
		_stage[seat] += signi(_stage_wanted(seat) - _stage[seat])
		if _stage[seat] == 0:
			_reopen[seat] = 0
		if _pick_stage[seat] == 0 and _pick_changes(seat):
			_pick[seat] = _pick_next[seat]
			_ways[seat] = _ways_next[seat]
		_pick_stage[seat] += signi(_pick_wanted(seat) - _pick_stage[seat])
	_home_rows += signi(_home_rows_wanted() - _home_rows)
	if marks != null:
		marks.skulls.step_map(1.0 / FPS, draws(marks.skulls.room))
	for place in _shade.size():
		_shade[place] += signi(_shade_wanted(place) - _shade[place])
		_in[place] += signi(_in_wanted(place) - _in[place])
		_icon_rows[place] += signi(_rows_wanted(place) - _icon_rows[place])
		_done[place] += signi(_done_wanted(place) - _done[place])
		_mark_rows[place] += signi(_mark_rows_wanted(place) - _mark_rows[place])
		_mark_lit[place] += signi(_mark_lit_wanted(place) - _mark_lit[place])
		_seal_rows[place] += signi(_seal_rows_wanted(place) - _seal_rows[place])
	for at in _sense_shade.size():
		_sense_shade[at] += signi(_sense_wanted(at) - _sense_shade[at])


## The sensed shade wanted at `at` (seat * places + place).
func _sense_wanted(at: int) -> int:
	if _sensed_stale:
		_sensed_stale = false
		var places: int = _rects.size()
		_sensed.resize(places * ActorsScript.SEATS)
		for each in _sensed.size():
			_sensed[each] = SENSED_STAGES if senses(each / places, each % places) else 0
	return _sensed[at] if at < _sensed.size() else 0


## A picked room's outline is drawn while its map is open, the room is one of the map's and no
## other room is picked next (then it steps out first).
func _pick_wanted(seat: int) -> int:
	if _pick_changes(seat):
		return 0
	return _pick_wanted_next(seat)


## True while the pick or its arms drawn are not the ones told last.
func _pick_changes(seat: int) -> bool:
	return _pick[seat] != _pick_next[seat] or _ways[seat] != _ways_next[seat]


func _pick_wanted_next(seat: int) -> int:
	var room: int = _pick_next[seat]
	return PICK_STAGES if _stage[seat] > 0 and _laid_full[seat] != 0 and room >= 0 and room < _rects.size() else 0


func _stage_wanted(seat: int) -> int:
	return OPEN_STAGES if _held[seat] != 0 and _reopen[seat] == 0 else 0


func _shade_wanted(place: int) -> int:
	if not draws(place):
		return 0
	if _room[place] == 0:
		return 2
	return 3 if _level(place) >= ENTERED else 1


## Whole once the party's map draws it (its sense alone draws a secret room whole, in its own shades).
func _in_wanted(place: int) -> int:
	return IN_STAGES if draws(place) else 0


func _rows_wanted(place: int) -> int:
	return KindIconScript.ROWS if draws_icon(place) else 0


## A need mark's rows: whole over a room behind a gate not passed whose icon is drawn.
func _mark_rows_wanted(place: int) -> int:
	return GateMarksScript.MARK_SIDE if marks != null and marks.shows(place) and draws_icon(place) else 0


## The portal home's mark's rows: whole while the icon of the room it stands in is drawn.
func _home_rows_wanted() -> int:
	return GateMarksScript.MARK_SIDE if _home_place >= 0 and _home_place < _rects.size() and draws_icon(_home_place) else 0


## The room the portal home is marked over (-1: none) and its mark's rows shown (for tests).
func home_place() -> int:
	return _home_place


func home_rows() -> int:
	_settled()
	return _home_rows


## A sealed join's seal rows: whole over a main join between biomes still sealed whose bridge is drawn.
func _seal_rows_wanted(place: int) -> int:
	return SEAL_SIDE if pieces != null and pieces.is_join_sealed(place) and draws(place) else 0


## Join `place`'s seal rows shown (for tests).
func seal_rows_of(place: int) -> int:
	_settled()
	return _seal_rows[place] if place >= 0 and place < _seal_rows.size() else 0


## A need mark lit while any seat holds what passes its gate, else dimmed.
func _mark_lit_wanted(place: int) -> int:
	return GateMarksScript.LIT if marks != null and marks.held(place) else 0


## Room `place`'s need mark: its rows shown and its light stage (for tests).
func mark_rows_of(place: int) -> int:
	_settled()
	return _mark_rows[place] if place >= 0 and place < _mark_rows.size() else 0


func mark_lit_of(place: int) -> int:
	_settled()
	return _mark_lit[place] if place >= 0 and place < _mark_lit.size() else 0


func _done_wanted(place: int) -> int:
	if _tells_done[place] == 0 or pieces == null or not pieces.is_done(place):
		return 0
	return KindIconScript.DONE_STAGES


func _any_open() -> bool:
	for seat in ActorsScript.SEATS:
		if _stage[seat] > 0:
			return true
	return false


## True while every map is shut and the pieces' looks wait to be settled when read (for tests).
func waits_to_settle() -> bool:
	return _unsettled


## The pieces' looks settled if they wait to be (`_unsettled`).
func _settled() -> void:
	if _unsettled:
		_unsettled = false
		_settle()


## Every piece's look as it stands (with every map shut, nothing is seen changing).
func _settle() -> void:
	_home_rows = _home_rows_wanted()
	if marks != null:
		marks.skulls.settle_map(draws(marks.skulls.room))
	for place in _shade.size():
		_shade[place] = _shade_wanted(place)
		_in[place] = _in_wanted(place)
		_icon_rows[place] = _rows_wanted(place)
		_done[place] = _done_wanted(place)
		_mark_rows[place] = _mark_rows_wanted(place)
		_mark_lit[place] = _mark_lit_wanted(place)
		_seal_rows[place] = _seal_rows_wanted(place)
	for at in _sense_shade.size():
		_sense_shade[at] = _sense_wanted(at)


## Seat `seat` holds the map's button, and no menu of its holds its input (its builder's Y is its own).
func _holds(seat: int) -> bool:
	if input == null:
		return false
	return not input.is_captured(seat) and input.is_held(seat, ACTION)


func _level(room: int) -> int:
	return _seen[room] if room >= 0 and room < _seen.size() else 0


func _read_wizards(actor_table: ActorsScript) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	for seat in ActorsScript.SEATS:
		_wizard_at[seat] = Vector2.INF
		if table == null:
			continue
		var id: int = table.home_of_seat(seat)
		var body := table.node_of(id) as Node2D
		if body != null and is_instance_valid(body) and body.is_inside_tree():
			_wizard_at[seat] = table.place_of(body)
			_wizard_colour[seat] = ProjectileManagerScript.ramp_color(table.ramp_of(id))


## Seat `seat`'s frame put in its view's cell, as far open as its stage (hidden while shut), `delta`
## real seconds on (a cut large map's scroll).
func _place(seat: int, views: ScreenViewsScript, delta: float) -> void:
	var map: SeatMap = _maps[seat]
	if _stage[seat] <= 0 or views == null or views.count <= 0:
		map.visible = false
		return
	var view: int = views.view_of_seat(seat)
	if view < 0 and views.count == 1:
		view = 0
	if view < 0:
		# No view holds the seat (its wizard is not in the world): never over another player's view.
		map.visible = false
		_stage[seat] = 0
		return
	# A frame open keeps the kind it was laid out as (the peek or the large map) until it shuts: a
	# change of the two closes it to open again as the other, never a jump.
	if not map.visible:
		_laid_full[seat] = _full[seat]
	elif _laid_full[seat] != _full[seat]:
		_reopen[seat] = 1
	var full: bool = _laid_full[seat] != 0
	var anchor: Vector2 = cell_middle(views, view) if full else views.anchor[view]
	var content: Vector2 = (_area.size / MAP_CELL).ceil()
	var want: Vector2 = content + Vector2(PAD, PAD) * 2.0
	var fit: float = fit_scale(views, view, anchor, want, float(FULL_SCALE if full else MAX_SCALE))
	if not full:
		fit = minf(fit, peek_limit(views, view, want))
	var scale: int = maxi(floori(fit), 1)
	var size: Vector2i = Vector2i(want * scale)
	if fit < 1.0:
		size = Vector2i(_room_in(views, view, anchor, want).floor()) if full else Vector2i((want * fit).floor())
	var was: Rect2i = _frame[seat]
	if map.visible and (size != was.size or scale != _scale[seat]):
		# Moving (its anchor and the camera's zoom shift a little every frame) never closes it: it
		# keeps its size while the split is the same and it still fits its cell where it stands now.
		# Only a split changed under it, or a cell it no longer fits, closes it at the size it has to
		# open again at the new one.
		var same_split: bool = views.count == _laid_views[seat] and view == _laid_view[seat]
		if not (same_split and _fits_at(views, view, views.anchor[view], Vector2(was.size))):
			_reopen[seat] = 1
		size = was.size
		scale = _scale[seat]
	elif not map.visible:
		_laid_views[seat] = views.count
		_laid_view[seat] = view
	if size.x <= PAD * 2 or size.y <= PAD * 2:
		map.visible = false
		_stage[seat] = 0
		return
	var corner: Vector2i = Vector2i((anchor - Vector2(size) * 0.5).round())
	var laid_now: bool = not map.visible
	_frame[seat] = Rect2i(corner, size)
	_scale[seat] = scale
	# The map's corner in its frame: centred, or, cut by a small frame, round the seat's wizard (on
	# the large map round its pick, scrolled there eased).
	var origin := Vector2(PAD, PAD)
	var cut: bool = fit < 1.0
	var around: Vector2 = _wizard_at[seat]
	if full and _pick_next[seat] >= 0 and _pick_next[seat] < _rects.size():
		around = _rects[_pick_next[seat]].get_center()
	if cut and around != Vector2.INF:
		var at: Vector2 = (around - _area.position) / MAP_CELL * scale
		origin = Vector2(size) * 0.5 - at
		origin.x = clampf(origin.x, float(size.x - PAD) - content.x * scale, float(PAD))
		origin.y = clampf(origin.y, float(size.y - PAD) - content.y * scale, float(PAD))
	if full and not laid_now:
		_scroll[seat] += (origin - _scroll[seat]) * minf(1.0, delta * SCROLL_RATE)
	else:
		_scroll[seat] = origin
	_origin[seat] = _scroll[seat].round() if full else origin.round()
	# Open from its middle row out.
	var tall: int = maxi((size.y * _stage[seat]) / OPEN_STAGES, 2)
	var top: int = (size.y - tall) / 2
	map.position = Vector2(corner.x, corner.y + top)
	map.size = Vector2(size.x, tall)
	map.top = top
	map.visible = true
	map.queue_redraw()


## The middle of view `view`'s cell of `views` (its corners' mean: inside it, the cells being convex).
static func cell_middle(views: ScreenViewsScript, view: int) -> Vector2:
	var corners: int = views.corners(view)
	if corners <= 0:
		return views.anchor[view]
	var sum := Vector2.ZERO
	for at in corners:
		sum += views.corner(view, at)
	return sum / float(corners)


## The most the peek of `want` (screen pixels) may be scaled by in view `view`'s cell of `views`: no
## more than PEEK_SHARE of the cell's box each way, so the peek stays small beside the large map.
static func peek_limit(views: ScreenViewsScript, view: int, want: Vector2) -> float:
	var box: Vector2 = _cell_box(views, view).size * PEEK_SHARE
	if box.x <= 0.0 or box.y <= 0.0 or want.x <= 0.0 or want.y <= 0.0:
		return INF
	return minf(box.x / want.x, box.y / want.y)


## The box round view `view`'s cell of `views` (empty with no corners).
static func _cell_box(views: ScreenViewsScript, view: int) -> Rect2:
	var corners: int = views.corners(view)
	if corners <= 0:
		return Rect2()
	var box := Rect2(views.corner(view, 0), Vector2.ZERO)
	for at in corners:
		box = box.expand(views.corner(view, at))
	return box


## The largest frame, at most `want` each way, that lies centred on `anchor` inside view `view`'s
## cell of `views`, EDGE pixels in: as wide and as tall as the cell's box allows, shrunk alike till it
## fits (a large map too big for the cell fills as much of it as fits).
static func _room_in(views: ScreenViewsScript, view: int, anchor: Vector2, want: Vector2) -> Vector2:
	var most: Vector2 = want if views.corners(view) <= 0 else want.min(_cell_box(views, view).size)
	return most * fit_scale(views, view, anchor, most, 1.0)


## The most `want` (screen pixels) may be scaled by, up to `most`, and still lie, centred on `anchor`,
## inside view `view`'s cell of `views`, EDGE pixels in (0 when even a point does not).
static func fit_scale(views: ScreenViewsScript, view: int, anchor: Vector2, want: Vector2, most: float) -> float:
	if _fits(views, view, anchor, want * most):
		return most
	var low: float = 0.0
	var high: float = most
	for _try in 16:
		var middle: float = (low + high) * 0.5
		if _fits(views, view, anchor, want * middle):
			low = middle
		else:
			high = middle
	return low


## True when a frame of `size` (screen pixels), centred on `anchor`, still lies inside view `view`'s
## cell (no margin: a frame kept open may come to its edge, never past it).
static func _fits_at(views: ScreenViewsScript, view: int, anchor: Vector2, size: Vector2) -> bool:
	var half: Vector2 = size * 0.5
	return views.cell_holds(view, anchor - half, 0.0) and views.cell_holds(view, anchor + Vector2(half.x, -half.y), 0.0) \
		and views.cell_holds(view, anchor + half, 0.0) and views.cell_holds(view, anchor + Vector2(-half.x, half.y), 0.0)


static func _fits(views: ScreenViewsScript, view: int, anchor: Vector2, size: Vector2) -> bool:
	var half: Vector2 = size * 0.5
	return views.cell_holds(view, anchor - half, -EDGE) and views.cell_holds(view, anchor + Vector2(half.x, -half.y), -EDGE) \
		and views.cell_holds(view, anchor + half, -EDGE) and views.cell_holds(view, anchor + Vector2(-half.x, half.y), -EDGE)


## Draw seat `seat`'s map on `canvas` (its frame, opened as far as its stage: its top `top` rows hidden).
func draw_map(canvas: SeatMap, seat: int) -> void:
	var size: Vector2 = Vector2(_frame[seat].size)
	var shift := Vector2(0.0, -canvas.top)
	# Its dark field with no frame round it, its corners cut by a pixel (ART4, the owner, 2026-11-27:
	# "The border is too much"; the HUD's menus are drawn the same way).
	canvas.draw_rect(Rect2(shift + Vector2(1.0, 0.0), size - Vector2(2.0, 0.0)), Palette.OUTLINE)
	canvas.draw_rect(Rect2(shift + Vector2(0.0, 1.0), size - Vector2(0.0, 2.0)), Palette.OUTLINE)
	var scale: int = _scale[seat]
	var origin: Vector2 = _origin[seat] + shift
	var places: int = _rects.size()
	for place in places:
		if not _drawn(seat, place):
			continue
		var colour: Color = drawn_colour(seat, place)
		var at: Vector2 = origin + ((_rects[place].position - _area.position) / MAP_CELL).floor() * scale
		var texture: ImageTexture = _floors[place]
		var stage: int = _in[place]
		if _shade[place] > 0 and stage > 0 and stage < IN_STAGES and texture != null:
			texture = _thinned_floor(stage - 1, place)
		if texture == null:
			continue
		var on := Rect2(at, texture.get_size() * scale)
		if texture == _floors[place] and _floor_sheet != null:
			canvas.draw_texture_rect_region(_floor_sheet, on, Rect2(_sheet_at[place], texture.get_size()), colour)
		else:
			canvas.draw_texture_rect(texture, on, false, colour)
	# Every icon, then every mark: the icons are one draw call.
	var icon: float = icon_side(scale)
	for place in places:
		if _icon_rows[place] > 0:
			KindIconScript.draw_told(canvas, _icons[place], _middle_of(origin, scale, place) - Vector2(icon, icon) * 0.5, icon, _icon_rows[place], _done[place])
	for place in places:
		if _mark_rows[place] > 0 and marks != null:
			PixelMarkScript.draw(canvas, marks.pixels_of(place), marks.shades_of(place, _mark_lit[place]), mark_corner(origin, scale, place), _mark_rows[place], scale, GateMarksScript.MARK_SIDE)
		if _seal_rows[place] > 0:
			_draw_seal(canvas, origin, scale, place)
	if marks != null and marks.skulls.map_rows > 0:
		marks.skulls.draw_on_map(canvas, origin + ((marks.skulls.mouth.get_center() - _area.position) / MAP_CELL).floor() * scale, scale)
	if home != null and _home_rows > 0 and _home_place >= 0 and _home_place < _rects.size():
		PixelMarkScript.draw(canvas, home.pixels, home.shades, mark_corner(origin, scale, _home_place), _home_rows, scale, GateMarksScript.MARK_SIDE)
	if in_chambers():
		_chambers.draw(canvas, origin, _area.position, ceili(_area.size.x / MAP_CELL), scale, MAP_CELL)
	_draw_loot(canvas, seat, origin, scale)
	_draw_pick(canvas, seat, origin, scale)
	for wizard in ActorsScript.SEATS:
		if _wizard_at[wizard] == Vector2.INF:
			continue
		var side: int = DOT * scale
		var dot: Vector2 = origin + ((_wizard_at[wizard] - _area.position) / MAP_CELL).floor() * scale - Vector2(side / 2, side / 2)
		_draw_pip(canvas, Rect2(dot, Vector2(side, side)), _wizard_colour[wizard])


## A sealed join's seal over bridge `place`'s middle on a map at `origin` and `scale`: its rows shown
## so far, the stone's shadow round its light.
func _draw_seal(canvas: Control, origin: Vector2, scale: int, place: int) -> void:
	var middle: Vector2 = origin + ((_rects[place].get_center() - _area.position) / MAP_CELL).floor() * scale
	var corner: Vector2 = middle - Vector2(SEAL_SIDE / 2, SEAL_SIDE / 2) * scale
	for row in _seal_rows[place]:
		for column in SEAL_SIDE:
			var middle_pixel: bool = row == SEAL_SIDE / 2 and column == SEAL_SIDE / 2
			canvas.draw_rect(Rect2(corner + Vector2(column, row) * scale, Vector2(scale, scale)), _stone[2] if middle_pixel else Palette.OUTLINE)


## Where room `place`'s need mark's corner is drawn on a map at `origin` and `scale`: centred over its
## icon, a map pixel above it.
func mark_corner(origin: Vector2, scale: int, place: int) -> Vector2:
	var half: int = GateMarksScript.MARK_SIDE / 2
	return _middle_of(origin, scale, place) - Vector2(half, 1 + GateMarksScript.MARK_SIDE) * scale - Vector2(0.0, icon_side(scale) * 0.5)


## A room's icon's side, in layout pixels, on a map at `scale`: the largest size drawn that fits in
## ICON_SIDE map pixels, and never larger than a sign's (a small world's map stays calm).
static func icon_side(scale: int) -> float:
	return minf(KindIconScript.side_for(float(ICON_SIDE * scale)), KindIconScript.SIDE)


## Where the middle of room `place` is drawn on a map at `origin` and `scale`.
func _middle_of(origin: Vector2, scale: int, place: int) -> Vector2:
	return origin + ((_rects[place].get_center() - _area.position) / MAP_CELL).floor() * scale


## The loot icons on seat `seat`'s map: each chest of that seat and each item of rare or better
## (`LootLooks.on_map`) lying in a room its map reveals (`reveals_loot`), in its tier's colour over the
## Outline (a chest a small chest, an item a diamond), 4 map pixels across.
func _draw_loot(canvas: Control, seat: int, origin: Vector2, scale: int) -> void:
	if loot == null:
		return
	for spot in loot.spot_count:
		var chest: bool = loot.spot_chest[spot] != 0
		var tier: int = loot.spot_tier[spot]
		if chest and loot.spot_player[spot] != seat:
			continue
		if not LootLooksScript.on_map(tier, chest) or not reveals_loot(loot.spot_at[spot], 1 << seat):
			continue
		var middle: Vector2 = origin + ((loot.spot_at[spot] - _area.position) / MAP_CELL).floor() * scale
		var ramp: PackedColorArray = LootLooksScript.ramp(tier, 0.0)
		var px: float = float(scale)
		if chest:
			canvas.draw_rect(Rect2(middle - Vector2(2.0, 2.0) * px, Vector2(4.0, 4.0) * px), Palette.OUTLINE)
			canvas.draw_rect(Rect2(middle - Vector2(1.0, 1.0) * px, Vector2(2.0, 2.0) * px), ramp[1])
			canvas.draw_rect(Rect2(middle - Vector2(1.0, 1.0) * px, Vector2(2.0, 1.0) * px), ramp[2])
		else:
			canvas.draw_rect(Rect2(middle - Vector2(1.0, 2.0) * px, Vector2(2.0, 4.0) * px), Palette.OUTLINE)
			canvas.draw_rect(Rect2(middle - Vector2(2.0, 1.0) * px, Vector2(4.0, 2.0) * px), Palette.OUTLINE)
			canvas.draw_rect(Rect2(middle - Vector2(1.0, 1.0) * px, Vector2(2.0, 2.0) * px), ramp[1])
			canvas.draw_rect(Rect2(middle - Vector2(1.0, 1.0) * px, Vector2(1.0, 1.0) * px), ramp[2])


## A wizard's dot over `rect` at the art's detail (ART4): its hat colour lit along its top and left
## art pixels and shaded along its bottom and right, the Outline an art pixel round it with its
## corners cut.
static func _draw_pip(canvas: Control, rect: Rect2, colour: Color) -> void:
	# As `PixelShape` shades: an art pixel with nothing above or left of it lit (so the top-right and
	# bottom-left corners are lit too), the rest of the bottom and right edges in shadow.
	_outline_round(canvas, rect)
	canvas.draw_rect(rect, PixelShape.shadow_of(colour))
	canvas.draw_rect(Rect2(rect.position, rect.size - Vector2(ART, ART)), colour)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, ART)), PixelShape.light_of(colour))
	canvas.draw_rect(Rect2(rect.position, Vector2(ART, rect.size.y)), PixelShape.light_of(colour))


## Seat `seat`'s picked room's outline on `canvas` at its stage (the class doc's PICK_STAGES): a band a
## screen pixel wide outside the room's box on the map, in the seat's own colour (lit along its top
## and left, its base along its bottom and right), the Outline an art pixel either side of it, its
## corners cut (ART4: the HUD's cursor at the art's detail).
func _draw_pick(canvas: SeatMap, seat: int, origin: Vector2, scale: int) -> void:
	var stage: int = _pick_stage[seat]
	var room: int = _pick[seat]
	if stage <= 0 or room < 0 or room >= _rects.size():
		return
	var box: Rect2 = _pick_rect(origin, scale, room)
	var corner: Vector2 = box.position
	var size: Vector2 = box.size
	var colour: Color = _wizard_colour[seat]
	var light: Color = PixelShape.light_of(colour)
	var wide: float = band_of(scale)
	var arm: float = size.x if stage >= PICK_STAGES else (wide if stage == 1 else float(mini(BRACKET * scale, int(minf(size.x, size.y) * 0.5))))
	var tall: float = size.y if stage >= PICK_STAGES else arm
	# Its Outline first, all round, then its band's base, then its light over it: one corner's Outline
	# never covers another's band, and where a lit side meets a base one the light wins, as
	# `PixelShape` shades.
	for band in 3:
		for x in 2:
			for y in 2:
				var at: Vector2 = corner + Vector2(size.x - arm if x == 1 else 0.0, size.y - wide if y == 1 else 0.0)
				var down: Vector2 = corner + Vector2(size.x - wide if x == 1 else 0.0, size.y - tall if y == 1 else 0.0)
				var across := Rect2(at, Vector2(arm, wide))
				var upright := Rect2(down, Vector2(wide, tall))
				if band == 0:
					_outline_round(canvas, across)
					_outline_round(canvas, upright)
				elif band == 1:
					if y == 1:
						canvas.draw_rect(across, colour)
					if x == 1:
						canvas.draw_rect(upright, colour)
				else:
					if y == 0:
						canvas.draw_rect(across, light)
					if x == 0:
						canvas.draw_rect(upright, light)
	_draw_arrows(canvas, seat, origin, scale, box, mini(stage, ARROW_ROWS))


## Seat `seat`'s pick's box on its frame (frame pixels, the map's corner at `_origin`): the outline's
## outer edge round room `room` (for `map_pick_shown` and tests).
func pick_box(seat: int, room: int) -> Rect2:
	return _pick_rect(_origin[seat], _scale[seat], room)


## The outline's outer edge round room `room` on a map whose corner is at `origin` at `scale`: its band
## (`band_of`) a pixel clear of the room's box.
func _pick_rect(origin: Vector2, scale: int, room: int) -> Rect2:
	var out: float = band_of(scale) + 1.0
	var corner: Vector2 = origin + ((_rects[room].position - _area.position) / MAP_CELL).floor() * scale - Vector2(out, out)
	return Rect2(corner, (_rects[room].size / MAP_CELL).ceil() * scale + Vector2(out, out) * 2.0)


## How wide the pick's band and its arrows' pixel are on a map at `scale` (layout pixels): one, two
## from BOLD_FROM up, so the cursor reads on the large map.
static func band_of(scale: int) -> float:
	return 2.0 if scale >= BOLD_FROM else 1.0


## Seat `seat`'s arrows round its pick's box `box` (the class doc's "The pick"), `rows` rows of each
## drawn (tip first): one on each side whose d-pad arm leads to a room, pointing that arm's way, slid
## along the side toward that room's middle (to the side's end when the room lies past it), in the
## seat's colour, its tip lit, the Outline an art pixel round each row.
func _draw_arrows(canvas: SeatMap, seat: int, origin: Vector2, scale: int, box: Rect2, rows: int) -> void:
	var ways: PackedInt32Array = _ways[seat]
	if rows <= 0 or ways.size() < InputManagerScript.QUICK_WAYS.size():
		return
	var colour: Color = _wizard_colour[seat]
	var px: float = band_of(scale)
	var middle: Vector2 = box.get_center()
	var half: Vector2 = box.size * 0.5
	for arm in InputManagerScript.QUICK_WAYS.size():
		var room: int = ways[arm]
		if room < 0 or room >= _rects.size():
			continue
		var way: Vector2 = InputManagerScript.QUICK_WAYS[arm]
		var across := Vector2(absf(way.y), absf(way.x))
		var to: Vector2 = origin + ((_rects[room].get_center() - _area.position) / MAP_CELL).floor() * scale - middle
		var along: float = to.dot(way)
		var side: float = to.dot(across)
		# Where the line to the room crosses this side (its end when it never does).
		var reach: float = half.dot(across) - px * float(ARROW_ROWS)
		var slide: float = clampf(side * half.dot(way.abs()) / along if along > 0.0 else signf(side) * reach, -maxf(reach, 0.0), maxf(reach, 0.0))
		var base: Vector2 = middle + way * (half.dot(way.abs()) + ARROW_GAP) + across * floorf(slide)
		for band in 2:
			for row in rows:
				var tip_row: int = row
				var out: float = float(ARROW_ROWS - 1 - tip_row) * px
				var wide: float = (float(tip_row) + 0.5) * px
				var a: Vector2 = base + way * out - across * wide
				var b: Vector2 = base + way * (out + px) + across * wide
				var rect := Rect2(a.min(b), (b - a).abs())
				if band == 0:
					_outline_round(canvas, rect)
				else:
					canvas.draw_rect(rect, PixelShape.light_of(colour) if tip_row == 0 else colour)


## The Outline an art pixel round `rect`, its corners cut (the two rects of its four-way edge).
static func _outline_round(canvas: Control, rect: Rect2) -> void:
	canvas.draw_rect(Rect2(rect.position.x - ART, rect.position.y, rect.size.x + 2.0 * ART, rect.size.y), Palette.OUTLINE)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y - ART, rect.size.x, rect.size.y + 2.0 * ART), Palette.OUTLINE)


## A new biome's pieces as the map draws them: each place's floor read from `grid` at MAP_CELL (once a
## biome), its walkway's rooms and its room's icon.
func _lay(grid: RoomGrid, places: int, world_now: int) -> void:
	_laid_places = places
	_laid_world = world_now
	_rects.clear()
	_floors.clear()
	_floors_read = 0
	_floor_sheet = null
	_floor_images.clear()
	_floors_in.clear()
	for stage in IN_STAGES - 1:
		_floors_in.append([])
	_in.resize(places)
	_icons.clear()
	_room.resize(places)
	_secret.resize(places)
	_sense_shade.resize(places * ActorsScript.SEATS)
	_sense_shade.fill(0)
	_sensed_stale = true
	_shade.resize(places)
	_icon_rows.resize(places)
	_tells_done.resize(places)
	_done.resize(places)
	_done.fill(0)
	_read_again = pieces.done_again() if pieces != null else 0
	_mark_rows.resize(places)
	_mark_rows.fill(0)
	_mark_lit.resize(places)
	_mark_lit.fill(0)
	_seal_rows.resize(places)
	_seal_rows.fill(0)
	_joins_again = pieces.joins_again() if pieces != null else 0
	_marks_again = marks.told_again if marks != null else 0
	# Read again on the new pieces (`_read_home`).
	_home_place = -1
	_home_told = -1
	_ends.resize(places * 2)
	_ends.fill(-1)
	_area = Rect2()
	for place in places:
		var rect: Rect2 = grid.place_rect(place)
		_rects.append(rect)
		_area = rect if place == 0 else _area.merge(rect)
		_room[place] = 0 if pieces != null and pieces.is_walkway(place) else 1
		_floors.append(null)
		for stage in IN_STAGES - 1:
			(_floors_in[stage] as Array).append(null)
		var kind: RoomKind = pieces.kind_of(place) if pieces != null and _room[place] != 0 else null
		_secret[place] = 1 if KindIconScript.hidden_until_opened(kind) else 0
		_tells_done[place] = 1 if KindIconScript.shows_done(kind) else 0
		_icons.append(KindIconScript.region_of(kind))
	for place in places:
		if _room[place] != 0 or pieces == null:
			continue
		# Its real ends, as Flow put them on its layout (a room merely touching it is none of them:
		# the review's, 2026-11-20).
		for end in 2:
			_ends[place * 2 + end] = pieces.end_room(place, end)
	_chambers.forget()
	if ChamberMapLookScript.is_chambers(pieces, _rects):
		_show_chamber(_chambers_entered())
	# A biome laid is drawn as it stands, every map shut (a new world opens nothing already open).
	_stage.fill(0)
	_reopen.fill(0)
	for map in _maps:
		map.visible = false
	_settle()
	TreeLater.add_slice(_read_floors.bind(grid, world_now))
	for map in _maps:
		map.queue_redraw()


## The next FLOORS_A_SLICE places' floors read (`floor_image_of`), in a run's start the slices after the one that
## laid the map: true while there are more of the world laid then. After the last, their sheet is laid.
func _read_floors(grid: RoomGrid, world_now: int) -> bool:
	if world_now != _laid_world or _floors_read >= _floors.size():
		return false
	for n in mini(FLOORS_A_SLICE, _floors.size() - _floors_read):
		var image: Image = floor_image_of(grid, _floors_read)
		_floor_images.append(image)
		_floors[_floors_read] = ImageTexture.create_from_image(image) if image != null else null
		_floors_read += 1
	if _floors_read < _floors.size():
		return true
	_lay_sheet()
	return false


## Every floor read put on one sheet, side by side in rows SHEET_WIDE pixels wide (more for a wider floor),
## a clear pixel between any two.
func _lay_sheet() -> void:
	var images: Array[Image] = _floor_images
	_floor_images = []
	var wide: int = SHEET_WIDE
	for image: Image in images:
		wide = maxi(wide, image.get_width() if image != null else 0)
	_sheet_at.resize(images.size())
	var pen := Vector2i.ZERO
	var row: int = 0
	for place in images.size():
		var size: Vector2i = images[place].get_size() if images[place] != null else Vector2i.ZERO
		if pen.x + size.x > wide:
			pen = Vector2i(0, pen.y + row + 1)
			row = 0
		_sheet_at[place] = Vector2(pen)
		pen.x += size.x + 1
		row = maxi(row, size.y)
	if pen.y + row <= 0:
		return
	var sheet: Image = Image.create_empty(wide, pen.y + row, false, Image.FORMAT_RGBA8)
	for place in images.size():
		if images[place] != null:
			sheet.blit_rect(images[place], Rect2i(Vector2i.ZERO, images[place].get_size()), Vector2i(_sheet_at[place]))
	_floor_sheet = ImageTexture.create_from_image(sheet)


## Place `place`'s floor thinned to stage `stage` + 1 (`thinned`), made the first time it is drawn so.
func _thinned_floor(stage: int, place: int) -> ImageTexture:
	var thin: Array = _floors_in[stage]
	if thin[place] == null and _floors[place] != null:
		thin[place] = thinned(_floors[place], stage + 1)
	return thin[place] as ImageTexture


## `texture` (a floor, `floor_image_of`) at coming-in stage `stage` (1 to IN_STAGES - 1): stage 1 only its
## pixels at even columns of even rows (a quarter), stage 2 those whose column and row add up even
## (half, the quarter among them). Null for none.
static func thinned(texture: ImageTexture, stage: int) -> ImageTexture:
	if texture == null:
		return null
	var image: Image = texture.get_image()
	for y in image.get_height():
		for x in image.get_width():
			var kept: bool = (x % 2 == 0 and y % 2 == 0) if stage <= 1 else (x + y) % 2 == 0
			if not kept:
				image.set_pixel(x, y, Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)


## The stage place `place`'s shape is drawn at (0 none ... IN_STAGES whole; for tests).
func in_stage_of(place: int) -> int:
	_settled()
	return _in[place] if place >= 0 and place < _in.size() else 0


## Place `place`'s floor on `grid` as a white mask, a pixel a MAP_CELL square (open ground of the
## place: no wall, no hole), or null when it has none.
static func floor_image_of(grid: RoomGrid, place: int) -> Image:
	var rect: Rect2 = grid.place_rect(place)
	var w: int = ceili(rect.size.x / MAP_CELL)
	var h: int = ceili(rect.size.y / MAP_CELL)
	if w <= 0 or h <= 0:
		return null
	# White where the place's floor is (`RoomGrid.floor_mask`), clear elsewhere: its bytes written,
	# then made one image.
	var mask: PackedByteArray = grid.floor_mask(place, rect, w, h, MAP_CELL)
	var cell: int = mask.find(1)
	if cell < 0:
		return null
	var pixels := PackedInt32Array()
	pixels.resize(w * h)
	pixels.fill(0)
	while cell >= 0:
		pixels[cell] = -1
		cell = mask.find(1, cell + 1)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
