extends "res://tests/support/suite.gd"
## A biome's later pieces' ground cover looks laid as their frame comes (gameplay/feel/cover_rooms.gd,
## open-world OW10c, the run's start): with Feel's laid looks (`later`), a later piece's view waits
## (no node of it kept) and is laid by its job, or at once when it is read (`view_of`) or told its
## cells (`cover_changed`: nothing it is told is lost), the same cover `laid_from` lays from its node;
## the first room's is laid as it is heard; a new world drops what waits; a view only shown or hidden
## (`node_of`) is not laid by it.
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
var fixture_grass: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

const FIGHT: StringName = &"arena_04"
const START: StringName = &"crypt_start"
## A picture far from every piece (the second pass's: one job a frame at least).
const FAR := Rect2(-90000.0, -90000.0, 640.0, 360.0)

var _registry: RegistryScript
var _events: EventsScript
var _looks: LaidLooksScript
var _rooms: CoverRoomsScript
var _grass_sheet: Texture2D = null


func before_each() -> void:
	_grass_sheet = fixture_grass.sheet
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_events = own(EventsScript.new()) as EventsScript
	_looks = own(LaidLooksScript.new()) as LaidLooksScript
	_looks.events = _events
	root.add_child(_looks)
	_rooms = own(CoverRoomsScript.new(0)) as CoverRoomsScript
	_rooms.events = _events
	_rooms.registry = _registry
	_rooms.later = _looks
	root.add_child(_rooms)
	var room: RoomBase = _registry.get_resource(&"rooms", FIGHT) as RoomBase
	_rooms.first().use_kinds([_grass(room.biome)])


func after_each() -> void:
	fixture_grass.sheet = _grass_sheet


func _grass(biome: StringName) -> CoverKind:
	var kind := fixture_grass.duplicate(true) as CoverKind
	kind.biomes = [biome] as Array[StringName]
	kind.fill_density = 0.08
	var image := Image.create_empty(96, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.5, 0.2))
	kind.sheet = ImageTexture.create_from_image(image)
	return kind


## Template `template`'s layout as a biome lays it, at `place`, mirrored on x.
func _piece(template: StringName, place: Vector2) -> Node2D:
	var room: RoomBase = _registry.get_resource(&"rooms", template) as RoomBase
	var layout := own(room.build()) as Node2D
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(1, 0))
	layout.position = place
	return layout


## A covered cell of `laid` (-1: none).
static func _covered(laid: CoverLayout) -> int:
	for cell in laid.cells.size():
		if laid.cells[cell] != 0:
			return cell
	return -1


func test_a_later_piece_waits_and_is_laid_by_its_job_the_same() -> void:
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	check(_rooms.first().layout != null, "the first room's view is laid as it is heard")
	var piece: Node2D = _piece(FIGHT, Vector2(2048.0, 0.0))
	var expected: CoverLayout = _rooms.first().laid_from(FIGHT, piece)
	check(expected.count() > 0, "the fight room has cover")
	_events.room_built.emit(FIGHT, 1, piece)
	check_equal(_rooms.waiting(), 1, "a later piece's view waits")
	check(_rooms.node_of(1) != null and (_rooms.node_of(1).layout == null or _rooms.node_of(1).layout.cells.is_empty()), "with nothing laid")
	check_equal(_rooms.waiting(), 1, "showing or hiding it lays nothing")
	piece.free()
	_looks.step(FAR)
	check_equal(_rooms.waiting(), 0, "its job lays it, though its node is gone")
	var laid: CoverLayout = _rooms.node_of(1).layout
	check(laid != null and laid.cells == expected.cells and laid.origin == expected.origin and laid.blocked == expected.blocked, "the cover laid from its node")


func test_a_view_read_or_told_its_cells_is_laid_first() -> void:
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(2048.0, 0.0)))
	_events.room_built.emit(FIGHT, 2, _piece(FIGHT, Vector2(4096.0, 0.0)))
	check_equal(_rooms.waiting(), 2, "both wait")
	check(_rooms.view_of(1).layout.count() > 0, "a view read is laid first")
	check_equal(_rooms.waiting(), 1, "the other still waits")
	var cell: int = _covered(_rooms.first().laid_from(FIGHT, _piece(FIGHT, Vector2(4096.0, 0.0))))
	_events.cover_changed.emit(2, PackedInt32Array([cell]), PackedInt32Array([1]))
	check_equal(_rooms.waiting(), 0, "a view told its cells is laid first")
	check_equal(_rooms.node_of(2).shown_state(cell), 1, "and shows what it was told")
	check_equal(_looks.step(FAR) >= 0, true, "the jobs left lay nothing again")
	check_equal(_rooms.node_of(2).shown_state(cell), 1, "and leave what it shows")


func test_a_new_world_drops_what_waits() -> void:
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(2048.0, 0.0)))
	check_equal(_rooms.waiting(), 1, "one waits")
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	check_equal(_rooms.waiting(), 0, "a new world: nothing of the last waits")
	check_equal(_looks.waiting(), 0, "nor any job of it")
	check(_rooms.node_of(1).layout == null or _rooms.node_of(1).layout.cells.is_empty(), "the last world's piece shows nothing")


func test_without_laid_looks_every_view_is_laid_as_heard() -> void:
	_rooms.later = null
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(2048.0, 0.0)))
	check_equal(_rooms.waiting(), 0, "nothing waits")
	check(_rooms.node_of(1).layout.count() > 0, "the later piece is laid at once")


## A view switched off far from the picture rests (the performance pass of 2026-12-13: "Far away rooms
## should not impact performance"): a frame walks only the views that may not rest (near the picture,
## stepped last frame, laid or shown since), never every view; one shown while at rest is walked again.
func test_views_far_from_the_picture_rest_and_are_not_walked() -> void:
	_rooms.later = null
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	for k in range(1, 7):
		_events.room_built.emit(FIGHT, k, _piece(FIGHT, Vector2(4096.0 * k, 0.0)))
		_rooms.node_of(k).visible = false
	var picture := Rect2(0.0, 0.0, 640.0, 360.0)
	_rooms.step(0.0, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 6, "each view laid is walked once")
	_rooms.step(0.02, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 6, "and the frame after, when each comes to rest")
	_rooms.step(0.04, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 0, "at rest far away: none walked")
	# The picture by piece 3: its view is walked again (it may be shown), no other.
	var by_three := Rect2(4096.0 * 3.0, 0.0, 640.0, 360.0)
	_rooms.step(0.06, null, Vector2.INF, null, by_three)
	check_equal(_rooms.walked_last, 1, "the view by the picture alone")
	_rooms.step(0.08, null, Vector2.INF, null, picture)
	_rooms.step(0.1, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 0, "back at rest once the picture left")
	# Shown while at rest (`unseen_rooms.gd` shows a place near a view): walked from the next frame.
	_rooms.node_of(5).visible = true
	_rooms.step(0.12, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 1, "a view shown is walked")
	_rooms.step(0.14, null, Vector2.INF, null, picture)
	check_equal(_rooms.walked_last, 1, "every frame while shown (a view shown never rests)")
	# With no picture nothing can be told apart: every view is walked.
	_rooms.step(0.16, null, Vector2.INF, null, Rect2())
	check_equal(_rooms.walked_last, 6, "no picture: every view")


## The Castaway's floor (docs/milestones/third-place.md): what lands on water leaves no mark on it.
func test_it_says_where_the_floor_shows_as_water() -> void:
	var room: RoomBase = _registry.get_resource(&"rooms", FIGHT) as RoomBase
	var kind: CoverKind = _grass(room.biome)
	kind.states[1].flat_surface = CoverState.FlatSurface.WATER
	_rooms.first().use_kinds([kind])
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(1200.0, 0.0)))
	var layout: CoverLayout = _rooms.view_of(1).layout
	var cell: int = _covered(layout)
	var at: Vector2 = layout.cell_rect(cell).get_center()
	check(not _rooms.water_at(at), "dry at rest")
	_events.cover_changed.emit(1, PackedInt32Array([cell]), PackedInt32Array([1]))
	check(_rooms.water_at(at), "water once it is told")
	check(not _rooms.water_at(Vector2(-5000.0, 0.0)), "none outside every room")


## The sea draws back (`floor_drained`, then `cover_changed` for the cells that dry): the view of the
## first room and of a later one hear it, and that water goes as the sea's.
func test_every_view_hears_the_sea_draw_back() -> void:
	var floor_kind: CoverKind = (_registry.get_resource(&"cover", &"floor") as CoverKind).duplicate() as CoverKind
	floor_kind.biomes = [] as Array[StringName]
	_rooms.first().use_kinds([floor_kind])
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(1200.0, 0.0)))
	var drying: int = -1
	for at in floor_kind.states.size():
		if floor_kind.states[at].state_id == &"drying":
			drying = at
	for room: int in [EventsScript.FIRST_ROOM, 1]:
		var view: Node2D = _rooms.view_of(room)
		var layout: CoverLayout = view.get(&"layout")
		var cell: int = _covered(layout)
		_events.floor_drained.emit(room, &"water", PackedVector2Array([layout.cell_rect(cell).get_center()]))
		_events.cover_changed.emit(room, PackedInt32Array([cell]), PackedInt32Array([drying]))
		var flats: Array = view.get(&"_flats")
		check(flats.size() == 1 and flats[0] != null, "room %d: a flat floor" % room)
		if flats.size() != 1 or flats[0] == null:
			continue
		flats[0].call(&"hand", 0.0)
		check((flats[0].call(&"depth_of", cell) as Vector2).y < 0.0, "room %d: its water goes with the sea's" % room)
