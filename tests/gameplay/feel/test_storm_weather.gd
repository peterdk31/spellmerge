extends "res://tests/support/suite.gd"
## The storm over a room (`StormWeather`, `RoomWeather`): laid once on a room that has one, let go with it, and with
## the "Flashes" setting off no lightning flashes in its clouds.

const RegistryScript := preload("res://core/registry/registry.gd")
const ROOF: StringName = &"castle_roof"
const STEP: float = 1.0 / 60.0

var laying: StormWeather.Laying
var layout: Node2D


func before_each() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	laying = StormWeather.Laying.new()
	laying.registry = registry
	layout = own(Node2D.new()) as Node2D
	root.add_child(layout)


func test_a_room_with_one_gets_it_once() -> void:
	laying._on_room_built(&"castle_hall", 0, layout)
	check_equal(layout.get_child_count(), 0, "a room without one has none")
	laying._on_room_built(ROOF, 0, layout)
	laying._on_room_built(ROOF, 0, layout)
	check_equal(layout.get_child_count(), 1, "one storm")
	laying.step(STEP, 0.5, Vector2(100.0, 50.0), true)
	layout.get_child(0).free()
	laying.step(STEP, 0.0, Vector2.ZERO, true)
	check(laying._laid.is_empty(), "gone with its room")


func test_far_lightning_only_with_flashes() -> void:
	laying._on_room_built(ROOF, 0, layout)
	var storm: StormWeather = layout.get_child(0) as StormWeather
	for flashes: bool in [false, true] as Array[bool]:
		var most: float = 0.0
		for i in roundi(storm.weather.far_every.y * 1.5 / STEP):
			storm.step(STEP, 0.0, Vector2.ZERO, flashes)
			most = maxf(most, storm.far_light())
		storm.step(STEP, 0.8, Vector2.ZERO, flashes)
		for lit: Variant in [storm._roof.get_shader_parameter(&"flash"), storm._rain.get_shader_parameter(&"lit")]:
			check_equal(lit, 0.8 if flashes else 0.0, "a strike's light in the sky, flashes %s" % flashes)
		check(most > 0.5 if flashes else most == 0.0, "flashes %s: %.2f" % [flashes, most])


func test_its_clouds_tear_open_and_close_with_no_jump() -> void:
	laying._on_room_built(ROOF, 0, layout)
	var storm: StormWeather = layout.get_child(0) as StormWeather
	laying.step(STEP, 0.0, Vector2.ZERO, true, 1.0)
	check(storm.torn() > 0.0 and storm.torn() < 0.05, "it begins to tear: %.3f" % storm.torn())
	var answered: float = 0.0
	for i in roundi(2.0 / STEP):
		laying.step(STEP, 0.0, Vector2.ZERO, true, 1.0)
		answered = maxf(answered, storm.far_light())
	check_equal(storm.torn(), 1.0, "wide open")
	check(answered > 0.5, "and a far lightning answers: %.2f" % answered)
	laying.step(STEP, 0.0, Vector2.ZERO, true, 0.0)
	check(storm.torn() > 0.95, "it closes slowly")


func test_what_is_wrong_with_one_is_said() -> void:
	var storm := RoomWeather.new()
	storm.floor_box = Rect2(10.0, 10.0, 100.0, 100.0)
	storm.walls_box = Rect2(0.0, 0.0, 120.0, 120.0)
	check_equal(storm.problems(), PackedStringArray(), "a sound one")
	storm.puddles = [Vector4(200.0, 0.0, 10.0, 10.0)] as Array[Vector4]
	check_equal(storm.problems().size(), 1, "a puddle off the floor")
	storm.skylights = [Vector4(105.0, 50.0, 10.0, 10.0)] as Array[Vector4]
	check_equal(storm.problems().size(), 2, "a skylight half off it")
	storm.skylights.clear()
	storm.walls_box = Rect2(20.0, 0.0, 10.0, 10.0)
	check_equal(storm.problems().size(), 2, "and walls inside it")
	storm.walls_box = Rect2(0.0, 0.0, 120.0, 120.0)
	storm.puddles.clear()
	storm.slate = Vector2(20.0, 0.0)
	storm.far_every = Vector2(0.0, 0.2)
	check_equal(storm.problems().size(), 2, "flat slates, and lightning over lightning")
