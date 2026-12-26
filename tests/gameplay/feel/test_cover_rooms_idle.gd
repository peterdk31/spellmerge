extends "res://tests/support/suite.gd"
## A switched-off ground cover view near the picture (gameplay/feel/cover_rooms.gd, the performance
## pass of 2026-12-14): one no body walks, past the reach of its motes (`CoverMotes.VIEW_MARGIN`), is
## stepped one frame in IDLE_EVERY, its turn by its number, and rests between; one within that reach,
## which may give off motes into the picture, and one shown are stepped every frame. That holds while its
## cells give off motes; one with nothing to give off sleeps (`test_cover_rooms_sleep.gd`).
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const CoverMotesScript := preload("res://gameplay/feel/cover_motes.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
var fixture_grass: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

const FIGHT: StringName = &"arena_04"
const START: StringName = &"crypt_start"
const FRAMES: int = 16

var _registry: RegistryScript
var _events: EventsScript
var _rooms: CoverRoomsScript
var _grass_sheet: Texture2D = null
## A picture beside the second piece, well inside REST_MARGIN of it.
var _picture: Rect2 = Rect2()


func before_each() -> void:
	_grass_sheet = fixture_grass.sheet
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_events = own(EventsScript.new()) as EventsScript
	_rooms = own(CoverRoomsScript.new(0)) as CoverRoomsScript
	_rooms.events = _events
	_rooms.registry = _registry
	root.add_child(_rooms)
	var room: RoomBase = _registry.get_resource(&"rooms", FIGHT) as RoomBase
	var kind := fixture_grass.duplicate(true) as CoverKind
	kind.biomes = [room.biome] as Array[StringName]
	kind.fill_density = 0.08
	var look := MoteSource.new()
	look.kind = &"source_test"
	look.rate = 1.0
	look.colours = [&"fire"] as Array[StringName]
	kind.states[0].motes = [look] as Array[MoteSource]
	_rooms.first().use_kinds([kind])
	_events.room_built.emit(START, EventsScript.FIRST_ROOM, _piece(START, Vector2.ZERO))
	_events.room_built.emit(FIGHT, 1, _piece(FIGHT, Vector2(2048.0, 0.0)))


func after_each() -> void:
	fixture_grass.sheet = _grass_sheet


func _piece(template: StringName, place: Vector2) -> Node2D:
	var room: RoomBase = _registry.get_resource(&"rooms", template) as RoomBase
	var layout := own(room.build()) as Node2D
	layout.position = place
	return layout


## How many of FRAMES steps stepped view 1 (it did not rest after them).
func _stepped(from: float) -> int:
	var stepped: int = 0
	for frame in FRAMES:
		_rooms.step(from + frame / 60.0, null, Vector2.INF, null, _picture)
		stepped += 1 if _rooms._resting[1] == 0 else 0
	return stepped


func test_a_switched_off_view_near_the_picture_steps_on_its_turn() -> void:
	var view: CoverScript = _rooms.view_of(1)
	check(view != null and view.layout != null, "the second piece's view is laid")
	var cells: Rect2 = view.layout.rect()
	_picture = Rect2(cells.end.x + 200.0, cells.position.y, 640.0, 360.0)
	check(cells.grow(CoverRoomsScript.REST_MARGIN).intersects(_picture) and not cells.intersects(_picture), "its cells are off the picture, within REST_MARGIN of it")
	check_equal(_stepped(0.0), FRAMES, "shown, it is stepped every frame")
	view.visible = false
	var stepped: int = _stepped(1.0)
	# Its first frame switched off is a step (never stepped so), then one in IDLE_EVERY.
	check(stepped >= FRAMES / CoverRoomsScript.IDLE_EVERY and stepped <= FRAMES / CoverRoomsScript.IDLE_EVERY + 1, "switched off, one frame in %d (%d of %d)" % [CoverRoomsScript.IDLE_EVERY, stepped, FRAMES])
	# Shown again while it rests: it takes what it kept, and is stepped every frame again.
	view.visible = true
	check_equal(_stepped(2.0), FRAMES, "shown again, every frame")
	# Switched off within its motes' reach of the picture: every frame, so its motes never thin.
	view.visible = false
	_picture.position.x = cells.end.x + CoverMotesScript.VIEW_MARGIN * 0.5
	check_equal(_stepped(3.0), FRAMES, "switched off within its motes' reach of the picture, every frame")
