extends "res://tests/support/suite.gd"
## The waves' look (BJ1, gameplay/feel/tides.gd): drawn from what the tide area told, on the game's time.

const TidesScript := preload("res://gameplay/feel/tides.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const EventsScript := preload("res://core/events/events.gd")
const DT: float = 1.0 / 60.0

var _bus: EventsScript
var _tides: TidesScript
var _tide: RoomTide


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_tides = own(TidesScript.new(-1)) as TidesScript
	_tides.events = _bus
	root.add_child(_tides)
	_tide = RoomTide.new()


func _tell(seconds: float = 0.0) -> void:
	_bus.tide_told.emit(0, _tide, Vector2(10.0, 20.0), Vector2.LEFT, Vector2.DOWN, PackedFloat32Array([100.0, 120.0]), seconds)


func test_it_lies_where_the_tide_runs() -> void:
	check_equal(_tides.showing(), 0, "none before a wave")
	_tell()
	check_equal(_tides.showing(), 1, "one with it")
	var sprite: Sprite2D = _tides.look_of(0).sprite
	check_equal(sprite.transform * Vector2(100.0, 32.0), Vector2(-90.0, 52.0), "its right is inland, its down along the shore")
	check_equal(sprite.region_rect.size, Vector2(120.0, 32.0), "as big as its lanes and the longest of them")


func test_it_keeps_the_games_time() -> void:
	_tell()
	for i in 30:
		_tides.step(DT)
	check(_tides.look_of(0).clock <= TidesScript.TICK, "a game that stands still holds it (%s)" % _tides.look_of(0).clock)
	_bus.tide_moved.emit(0, 1.0)
	_tides.step(DT)
	check(_tides.look_of(0).clock >= 1.0 and _tides.look_of(0).clock <= 1.0 + TidesScript.TICK, "and it is where the game says")


func test_its_last_water_thins_and_it_goes() -> void:
	_tell()
	var past: float = _tide.warn + _tide.seconds_past(120.0)
	_bus.tide_moved.emit(0, past)
	_tides.step(DT)
	check_equal(_tides.showing(), 1, "past, what is left of it still shows")
	for i in ceili((TidesScript.LEAVE + 0.2) / DT):
		_tides.step(DT)
	check_equal(_tides.showing(), 0, "then nothing")
	var wet: Sprite2D = _tides.look_of(0).wet
	check(wet.visible, "but the sand it wetted, drying")
	for i in ceili(TidesScript.DRY / DT):
		_tides.step(DT)
	check(not wet.visible, "until that is dry")
	_tell()
	check_equal(_tides.showing(), 1, "the next wave takes the same sprite")
	check_equal(_tides.get_child_count(), 1, "none made anew")


func test_a_new_world_takes_it_away() -> void:
	_tell()
	_bus.room_built.emit(&"none", EventsScript.FIRST_ROOM, null)
	check_equal(_tides.showing(), 0, "the last world's wave is gone")


func test_a_restore_to_a_sea_at_rest_takes_it_away() -> void:
	_tell()
	_bus.tide_told.emit(0, _tide, Vector2.ZERO, Vector2.LEFT, Vector2.DOWN, PackedFloat32Array(), 0.0)
	check_equal(_tides.showing(), 0, "no wave stands still on the sand")
	check(not _tides.look_of(0).wet.visible, "and it wets none")


func test_it_breaks_once_on_who_stands_in_it() -> void:
	var world := Fixture.new(root)
	var met: Array[Vector2] = []
	_tides.play_cue = func(cue: StringName, _actor: int, at: Vector2, _way: Vector2, _size: float) -> void:
		if cue == TidesScript.BREAKS:
			met.append(at)
	_tell()
	var place := Vector2(-40.0, 30.0)
	world.players[0].set_local_place(place)
	var near := NearBodiesScript.new()
	for tick in 240:
		_bus.tide_moved.emit(0, tick * DT)
		near.gather(world.actors.view, ViewBoxesScript.new())
		_tides.step(DT, world.actors.view, near)
	check_equal(met.size(), 1, "one wave breaks on it once")
	world.players[0].set_local_place(Vector2(-300.0, 30.0))
	_tell()
	for tick in 240:
		_bus.tide_moved.emit(0, tick * DT)
		near.gather(world.actors.view, ViewBoxesScript.new())
		_tides.step(DT, world.actors.view, near)
	check_equal(met.size(), 1, "past where it reaches it never does")
	world.free_all()
