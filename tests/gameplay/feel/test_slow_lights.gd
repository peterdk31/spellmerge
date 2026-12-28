extends "res://tests/support/suite.gd"
## The slow light (core/base/slow_light.gd, gameplay/feel/slow_lights.gd, room_lights.gd) and the flames' halos
## (gameplay/feel/lamp_halos.gd). How they look is checked by eye (tests/screenshots/shot_slow_light.gd):
## headless runs draw nothing.

const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const SlowLightsScript := preload("res://gameplay/feel/slow_lights.gd")
const LampHalosScript := preload("res://gameplay/feel/lamp_halos.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")

const FLAME_AT := Vector2(100.0, 50.0)

## The castle's rooms with no roof over them.
const OUTSIDE: Array[StringName] = [&"castle_doorstep"]

var _light_was: bool = false


## Rooms side by side, each its own template.
class Rooms:
	extends RoomHearingScript
	var laid: Array[RoomBase] = []

	func room_of(place: int) -> RoomBase:
		return laid[place]


func before_each() -> void:
	super.before_each()
	_light_was = _spectacle().light != null
	root.get_node("Feel").call(&"set_spell_light", true)


func after_each() -> void:
	root.get_node("Feel").call(&"set_spell_light", _light_was)
	super.after_each()


func _spectacle() -> SpectacleScript:
	return root.get_node("Feel").call(&"spectacle") as SpectacleScript


func _room(slow: SlowLight, ambient: float = 0.5) -> RoomBase:
	var room := RoomBase.new()
	room.slow_light = slow
	room.ambient = ambient
	return room


func _look(name: StringName) -> Variant:
	return _spectacle().light.targets.material.get_shader_parameter(name)


## The room lights of `rooms`, 640 px each, 64 px apart along x.
func _lights_of(rooms: Array[RoomBase]) -> RoomLightsScript:
	var lights := RoomLightsScript.new(RampTableScript.new())
	var pieces := Rooms.new()
	pieces.laid = rooms
	lights.pieces = pieces
	var rects: Array[Rect2] = []
	for k in rooms.size():
		rects.append(Rect2(704.0 * k, 0.0, 640.0, 640.0))
	lights.read_places(rects)
	return lights


## A way between rooms has their light, but one of its own that names what lights it: the castle's over its roof.
func test_a_way_that_names_its_light_is_lit_by_it() -> void:
	for named: bool in [false, true]:
		var way: RoomBase = _room(null, 1.0)
		way.walkway = true
		way.own_way = true
		way.shade_light = ShadeLight.new() if named else null
		var lights: RoomLightsScript = _lights_of([_room(null, 0.1), way, _room(null, 0.2)] as Array[RoomBase])
		var at := Vector2i(((Vector2(1024.0, 320.0) - lights.map_rect.position) / lights.map_rect.size * Vector2(lights.map.get_size())).floor())
		var shown: float = lights.map.get_image().get_pixelv(at).r
		check((shown > 0.9) == named, "%s: %s" % ["its own" if named else "the rooms' by it", shown])


func test_every_rooms_slow_light_is_sound() -> void:
	var named: int = 0
	for resource: Resource in root.get_node("Registry").call(&"get_all", &"rooms"):
		var room := resource as RoomBase
		if room == null or room.slow_light == null:
			continue
		named += 1
		check(not room.dark_hall, "%s: a dark hall has no light from above" % room.id)
		check(room.id in OUTSIDE or (room.biome != &"crypt" and room.biome != &"castle"), "%s is under a roof" % room.id)
		for line: String in room.slow_light.problems(String(room.id)):
			check(false, line)
	check(named > 0, "some room has one")
	for line: String in (load("res://content/rooms/graveyard/graveyard_slow_light.tres") as SlowLight).problems("graveyard"):
		check(false, line)


func test_problems_names_what_reads_as_a_warning() -> void:
	check(SlowLight.new().problems("a").is_empty(), "the defaults are sound")
	var dark := SlowLight.new()
	dark.shade = Color(0.3, 0.8, 0.8)
	var hard := SlowLight.new()
	hard.open_from = 0.5
	hard.open_to = 0.52
	var small := SlowLight.new()
	small.size = 64.0
	var fast := SlowLight.new()
	fast.drift = Vector2(200.0, 0.0)
	for each: SlowLight in [dark, hard, small, fast]:
		check_equal(each.problems("a").size(), 1, "one line")


func test_each_place_has_its_own_rooms_slow_light() -> void:
	var moon := SlowLight.new()
	var clouds := SlowLight.new()
	var lights: RoomLightsScript = _lights_of([_room(moon), _room(null), _room(clouds), _room(moon, 0.6)] as Array[RoomBase])
	check_equal(lights.slow_lights(), [moon, clouds] as Array[SlowLight], "each once")
	var image: Image = lights.slow_map.get_image()
	for k in 4:
		var at: Vector2 = (Vector2(704.0 * k + 320.0, 320.0) - lights.map_rect.position) / lights.map_rect.size
		var got: Color = image.get_pixelv(Vector2i(at * Vector2(image.get_size())))
		var want: Color = [Color(1, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 1, 0, 0), Color(1, 0, 0, 0)][k]
		check(got.is_equal_approx(want), "room %d: %s" % [k, got])


func test_rooms_alike_need_no_map() -> void:
	var moon := SlowLight.new()
	var lights: RoomLightsScript = _lights_of([_room(moon), _room(moon)] as Array[RoomBase])
	lights.one_slow = moon
	check(lights.slow_map == null, "one everywhere")
	check_equal(lights.slow_lights(), [moon] as Array[SlowLight], "the first room's")
	var darker: RoomLightsScript = _lights_of([_room(moon), _room(moon, 0.6)] as Array[RoomBase])
	check(darker.map != null and darker.slow_map == null, "rooms that differ in their dark alone share it whole")


func test_a_fifth_slow_light_is_left_out() -> void:
	var rooms: Array[RoomBase] = []
	for k in SlowLightsScript.MOST + 1:
		rooms.append(_room(SlowLight.new()))
	var lights: RoomLightsScript = _lights_of(rooms)
	check_equal(lights.slow_lights().size(), SlowLightsScript.MOST, "a channel each")


func test_the_light_is_handed_the_rooms_look() -> void:
	var spectacle: SpectacleScript = _spectacle()
	var clouds := SlowLight.new()
	clouds.pattern = SlowLight.Pattern.CLOUDS
	clouds.drift = Vector2(12.0, 3.0)
	spectacle.use_room(_room(clouds))
	check_equal(_look(&"slow_count"), 1, "one look")
	check_equal(_look(&"slow_mapped"), false, "everywhere")
	check_equal((_look(&"slow_drift") as PackedVector4Array)[0], Vector4(12.0, 3.0, 1.0, 0.0), "its drift and its pattern")
	spectacle.step(3.5)
	check_equal(_look(&"slow_now"), 3.5, "on Feel's clock")
	spectacle.set_dark(true)
	check_equal(_look(&"slow_count"), 0, "none in the hub's dark")
	spectacle.set_dark(false)
	check_equal(_look(&"slow_count"), 1, "and back")
	spectacle.use_room(_room(null))
	check_equal(_look(&"slow_count"), 0, "a room without one has none")


## (The shader itself is seen only in a drawn frame: what it does in which order is held here.)
func test_a_lamp_never_darkens_a_slow_lit_floor() -> void:
	var source: String = (load("res://gameplay/feel/light_apply.gdshaderinc") as ShaderInclude).code
	var held: int = source.find("dark /= mix(1.0,")
	check(held > source.find("dark *= slow_factor(") and held < source.find("unchanged = gain"), "only the dark is held at the art's light")
	check(source.contains("return dark + hue * gain;"), "and the light is added on top")


func test_the_shader_reads_as_many_looks_as_are_handed() -> void:
	var source: String = (load("res://gameplay/feel/slow_lights.gdshaderinc") as ShaderInclude).code
	check(source.contains("#define MOST_SLOW %d" % SlowLightsScript.MOST), "MOST_SLOW is SlowLights.MOST")


## A light with a flame that sleeps in the hub's dark, a rune that flickers and the crypt's moonbeam, written.
func _lit(halos: LampHalosScript) -> SpellLightScript:
	var light: SpellLightScript = _spectacle().light
	var rune := own(Marker2D.new()) as Marker2D
	LightSpot.mark(rune, 60.0, 0.8, 0.2, Color(0.4, 0.7, 1.0))
	var flame := own(Marker2D.new()) as Marker2D
	LightSpot.mark(flame, 60.0, 0.8, 0.25, Color(1.0, 0.7, 0.4), NodePath(), true)
	flame.set_meta(LightSpot.SLEEPS, true)
	flame.position = FLAME_AT
	var beam := own((load("res://content/rooms/decor/beam.tscn") as PackedScene).instantiate()) as Node2D
	for spot: Node2D in [rune, flame, beam]:
		root.add_child(spot)
	light.draw_spots()
	halos.step(light, false, true, 0.0)
	return light


func test_a_halo_a_flame_and_nothing_handed_while_they_rest() -> void:
	var halos := own(LampHalosScript.new(15)) as LampHalosScript
	var light: SpellLightScript = _lit(halos)
	check_equal(light.spot_count(), 3, "all give light")
	check_equal(halos.multimesh.visible_instance_count, 1, "only the flame has a halo, not the rune, nor the moonbeam")
	var rows: PackedFloat32Array = light.spot_rows()
	check_equal(Vector2(rows[SpellLightScript.ROW_X], rows[SpellLightScript.ROW_Y]), FLAME_AT, "its row is the first")
	var handed: int = halos.handed
	for k in 10:
		halos.step(light, false, true, 0.1 * k)
	check_equal(halos.handed, handed, "at rest only the clock moves")
	halos.step(light, true, true, 1.1)
	check_equal(halos.handed, handed + 1, "a stirred flame's halo moves with it")
	halos.step(light, false, true, 1.2)
	check_equal(halos.handed, handed + 2, "and is put back once")
	halos.step(light, false, true, 1.3)
	check_equal(halos.handed, handed + 2, "then rests")


func test_the_breath_eases_out_with_flashes_off() -> void:
	var halos := own(LampHalosScript.new(15)) as LampHalosScript
	var light: SpellLightScript = _lit(halos)
	halos.step(light, false, false, 0.1)
	check(halos.breath < 1.0 and halos.breath > 0.5, "no jump: %.2f" % halos.breath)
	for k in 10:
		halos.step(light, false, false, 0.2 + 0.1 * k)
	check_equal(halos.breath, 0.0, "still")


func test_the_hubs_dark_puts_the_lanterns_out() -> void:
	var halos := own(LampHalosScript.new(15)) as LampHalosScript
	var light: SpellLightScript = _lit(halos)
	light.set_spots_asleep(true)
	light.draw_spots()
	halos.step(light, false, true, 0.1)
	check_equal(light.spot_count(), 2, "what does not sleep still gives light (the guide's rune)")
	check_equal(halos.multimesh.visible_instance_count, 0, "no halo")
	light.set_spots_asleep(false)
	light.draw_spots()
	check_equal(light.spot_count(), 3, "lit again")
	var hub: Node = own((load("res://content/rooms/hub/hub.tscn") as PackedScene).instantiate())
	for k in range(1, 5):
		var flame: Node = hub.get_node("Scenery/Lantern%d/Flame" % k)
		check(flame.is_in_group(LightSpot.GROUP) and LightSpot.is_flame(flame) and LightSpot.sleeps(flame), "lantern %d is lit, and sleeps" % k)


func test_the_halos_come_and_go_with_the_light() -> void:
	var spectacle: SpectacleScript = _spectacle()
	check(spectacle.lamp_halos != null, "made with it")
	root.get_node("Feel").call(&"set_spell_light", false)
	check(spectacle.lamp_halos == null, "freed with it")
	root.get_node("Feel").call(&"set_spell_light", true)
	check(spectacle.lamp_halos.get_index() > spectacle.light.get_index(), "over its dark")
