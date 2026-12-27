extends "res://tests/support/suite.gd"
## The light, the shade and the air of the place stood in (gameplay/feel/room_lights.gd,
## nearest_rooms.gd, room_air.gd), on the real autoloads: worlds of two biomes, the crypt's own (every
## room lit alike: nothing by place) and the Vaults with the made-up moor
## (tests/support/borrowing_biome.gd: a light and an air of its own, and rooms borrowed from the crypt).
## How it looks is checked by eye (tests/screenshots/shot_room_lights.gd): headless runs draw nothing.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const BorrowingBiome := preload("res://tests/support/borrowing_biome.gd")
const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const RoomAirScript := preload("res://gameplay/feel/room_air.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const SplitScreenScript := preload("res://gameplay/feel/split_screen.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const SEED: int = 1
const DT: float = 1.0 / 60.0
## How far a colour may be from what it is meant to be: half floats; and in a room's middle, where a small
## room's walls are near enough for a little of its neighbour's (a tenth of what is between the two).
const NEAR: float = 0.002
const NEAR_IN_ROOM: float = 0.02
## The same tenth, of a softness that goes from none to whole.
const SOFT_NEAR: float = 0.1

var flow: FlowScript
var registry: Node
var input: Node
var feel: Node
var walk: WorldWalk
var _light_was: bool = false


func before_each() -> void:
	super.before_each()
	flow = root.get_node("Flow") as FlowScript
	registry = root.get_node("Registry")
	input = root.get_node("PlayerInput")
	feel = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_light_was = _spectacle().light != null
	feel.call(&"set_spell_light", true)
	input.call(&"add_virtual_device", 0)
	walk = WorldWalk.new(root)


func after_each() -> void:
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.call(&"leave", 0)
	root.get_node("Tick").call(&"begin_run")
	super.after_each()


func _spectacle() -> SpectacleScript:
	return feel.call(&"spectacle") as SpectacleScript


## The later rooms' mists worked out: a worker thread makes one Image for each, and the engine's
## count of objects is the whole process's.
func _wait_for_masks() -> void:
	var left: int = 5000
	while left > 0 and not (_spectacle().get(&"_later_masks") as Array).all(func(ahead: SpectacleScript.MaskAhead) -> bool: return ahead == null or ahead.is_ready()):
		OS.delay_msec(1)
		left -= 1
	check(left > 0, "the later rooms' masks are worked out")


## The spectacle's lights of the world of `run`, laid by its frame.
func _begin(run: RunDefinition) -> RoomLightsScript:
	check(walk.begin(SEED, 2, run), "the world starts")
	_spectacle().step(0.0)
	return _spectacle().room_lights


## As `_begin`, the Vaults then the moor.
func _begin_moor() -> RoomLightsScript:
	var lights: RoomLightsScript = _begin(BorrowingBiome.add_to(registry))
	BorrowingBiome.remove_from(registry)
	return lights


## The crypt's run before the graveyard: a world whose rooms are all lit alike.
func _alike() -> RunDefinition:
	return WorldHashes.pinned_run(registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition)


func _middle(room: int) -> Vector2:
	return flow.biome.room_rect(room).get_center()


## The dark at world point `at`, as the shader reads the map (between the texels round it).
func _dark_at(lights: RoomLightsScript, image: Image, at: Vector2) -> Color:
	var texel: Vector2 = (at - lights.map_rect.position) / lights.map_rect.size * Vector2(image.get_size()) - Vector2(0.5, 0.5)
	var from := Vector2i(texel.floor())
	var part: Vector2 = texel - Vector2(from)
	var most: Vector2i = image.get_size() - Vector2i.ONE
	var read: Callable = func(x: int, y: int) -> Color: return image.get_pixelv((from + Vector2i(x, y)).clamp(Vector2i.ZERO, most))
	return (read.call(0, 0) as Color).lerp(read.call(1, 0), part.x).lerp((read.call(0, 1) as Color).lerp(read.call(1, 1), part.x), part.y)


func _is_dark(got: Color, ambient: float, shade: Color) -> bool:
	return absf(got.r - ambient * shade.r) < NEAR_IN_ROOM and absf(got.g - ambient * shade.g) < NEAR_IN_ROOM and absf(got.b - ambient * shade.b) < NEAR_IN_ROOM


func test_a_part_of_the_world_is_its_nearest_rooms() -> void:
	var rects: Array[Rect2] = [Rect2(0, 0, 640, 640), Rect2(1024, 0, 640, 640)]
	var nearest := NearestRoomsScript.new(rects, PackedInt32Array([0, 1]))
	check_equal(nearest.at(Vector2(320, 320)), 0, "in the first room")
	check_equal(nearest.at(Vector2(1300, 320)), 1, "in the second")
	check_equal(nearest.at(Vector2(740, 320)), 0, "between them, nearer the first")
	check_equal(nearest.at(Vector2(930, 320)), 1, "and nearer the second")
	check_equal(nearest.at(Vector2(1300, -300)), 1, "the void beside a room")
	check_equal(nearest.at(Vector2(1.0e6, 1.0e6)), nearest.at(nearest.covers().end - Vector2.ONE), "past the cells: the nearest cell's")
	# A world wider than the most cells: bigger cells, no more of them.
	var far := NearestRoomsScript.new([Rect2(0, 0, 640, 640), Rect2(90000, 0, 640, 640)] as Array[Rect2], PackedInt32Array([0, 254]))
	check(far.columns <= NearestRoomsScript.MOST + 2, "%d columns" % far.columns)
	check_equal(far.at(Vector2(90320, 320)), 254, "and each room still told")


func test_one_look_runs_softly_into_the_next() -> void:
	var rects: Array[Rect2] = [Rect2(0, 0, 640, 640), Rect2(704, 0, 640, 640)]
	var nearest := NearestRoomsScript.new(rects, PackedInt32Array([0, 1]))
	var image: Image = nearest.softened(PackedColorArray([Color(0.25, 0.25, 0.25), Color(0.75, 0.75, 0.75)]))
	var row: int = floori((320.0 - nearest.corner.y) / nearest.cell)
	var was: float = image.get_pixel(0, row).r
	var steepest: float = 0.0
	for x in range(1, image.get_width()):
		var now: float = image.get_pixel(x, row).r
		check(now >= was, "the ramp only rises (column %d)" % x)
		steepest = maxf(steepest, now - was)
		was = now
	check(steepest > 0.0 and steepest <= 0.5 * 0.5 + NEAR, "no cell takes more than half the change: %.3f of 0.5" % steepest)
	for at: Vector2 in [Vector2(320, 320), Vector2(1024, 320)]:
		var cell := Vector2i(((at - nearest.corner) / nearest.cell).floor())
		check_equal(image.get_pixelv(cell).r, 0.25 if at.x < 640.0 else 0.75, "a room's middle keeps its own, whole")


func test_a_world_lit_alike_has_no_map() -> void:
	var lights: RoomLightsScript = _begin(_alike())
	check(lights.map == null and lights.airs.is_empty(), "a world of the crypt alone: one light, one air")
	var light: SpellLightScript = _spectacle().light
	check(not light.dark_mapped, "the light's pass reads its one ambient")
	var first := registry.call(&"get_resource", &"rooms", walk.map.room_templates[0]) as RoomBase
	check(is_equal_approx(light.ambient, first.ambient) and light.shade.is_equal_approx(first.shade), "the first room's")
	check_equal(lights.one_lift, first.body_lift, "and its bodies are lifted as it says")


func test_each_room_is_lit_by_its_own_template() -> void:
	var lights: RoomLightsScript = _begin_moor()
	check(lights.map != null, "the moor's world is lit by place")
	if lights.map == null:
		return
	var image: Image = lights.map.get_image()
	var own_rooms: int = 0
	var borrowed: int = 0
	var crypt := registry.call(&"get_resource", &"rooms", walk.map.room_templates[0]) as RoomBase
	for room in walk.map.rooms():
		var got: Color = _dark_at(lights, image, _middle(room))
		if String(walk.map.room_templates[room]).begins_with(BorrowingBiome.PREFIX):
			own_rooms += 1
			check(_is_dark(got, BorrowingBiome.AMBIENT, BorrowingBiome.SHADE), "room %d (%s) is the moor's: %s" % [room, walk.map.room_templates[room], got])
			check(absf(got.a - BorrowingBiome.SOFT) < SOFT_NEAR and lights.lift_at(_middle(room)) == BorrowingBiome.LIFT, "its light in bands and its bodies lifted: %.2f, %.2f" % [got.a, lights.lift_at(_middle(room))])
		else:
			borrowed += 1 if walk.map.biome_of(room) == 1 else 0
			check(_is_dark(got, crypt.ambient, crypt.shade), "room %d (%s) is the crypt's: %s" % [room, walk.map.room_templates[room], got])
			check(absf(got.a - crypt.soft_light) < SOFT_NEAR and is_equal_approx(lights.lift_at(_middle(room)), crypt.body_lift), "its light and its bodies as its own template says: %.2f, %.2f" % [got.a, lights.lift_at(_middle(room))])
	check(not is_equal_approx(crypt.soft_light, BorrowingBiome.SOFT) and not is_equal_approx(crypt.body_lift, BorrowingBiome.LIFT), "the two are lit apart")
	check(own_rooms > 0 and borrowed > 0, "%d of the moor's own, %d borrowed" % [own_rooms, borrowed])


## Across the main join no step of a walk changes the light in a jump, and each end is its own room's.
func test_the_light_changes_softly_across_a_join() -> void:
	var lights: RoomLightsScript = _begin_moor()
	var image: Image = lights.map.get_image()
	var piece: int = walk.map.rooms() + walk.main_join()
	var hearing := feel.call(&"room_hearing") as RoomHearingScript
	var way := PackedVector2Array([_middle(hearing.end_room(piece, 0)), hearing.end_at(piece, 0), hearing.end_at(piece, 1), _middle(hearing.end_room(piece, 1))])
	var from: Color = _dark_at(lights, image, way[0])
	var whole: float = absf(_dark_at(lights, image, way[3]).r - from.r)
	check(whole > 0.1, "two lights: %.2f apart" % whole)
	var most: float = 0.0
	for leg in range(1, way.size()):
		var steps: int = ceili(way[leg - 1].distance_to(way[leg]) / 4.0)
		for step in steps:
			var now: Color = _dark_at(lights, image, way[leg - 1].lerp(way[leg], float(step + 1) / float(steps)))
			most = maxf(most, absf(now.r - from.r))
			from = now
	check(most < whole * 0.05, "4 px of the way changes it by %.4f of %.2f at most" % [most, whole])


func test_the_light_reads_the_map_and_the_hubs_dark_goes_first() -> void:
	var lights: RoomLightsScript = _begin_moor()
	var light: SpellLightScript = _spectacle().light
	var look: ShaderMaterial = light.targets.material
	check(light.dark_mapped and look.get_shader_parameter(&"dark_map") == lights.map, "the light's pass reads the map")
	var at: Vector4 = look.get_shader_parameter(&"dark_map_at")
	check(Vector2(at.x, at.y) == lights.map_rect.position and is_equal_approx(at.z * lights.map_rect.size.x, 1.0) and is_equal_approx(at.w * lights.map_rect.size.y, 1.0), "over the world it covers")
	_spectacle().set_dark(true)
	check(not light.dark_mapped, "the hub's dark is one dark")
	_spectacle().set_dark(false)
	check(light.dark_mapped, "and the rooms' come back after it")
	feel.call(&"set_spell_light", false)
	feel.call(&"set_spell_light", true)
	check(_spectacle().light.dark_mapped, "a light made anew has it too")
	flow.stop_run()
	_spectacle().step(0.1)
	check(lights.map == null and lights.airs.is_empty() and not _spectacle().light.dark_mapped, "a world gone takes it along")


## A snapshot of one world restored while another, lit apart from it, is played: the light and the airs are
## the restored world's, both ways between a world lit by place and one lit alike, and between two of the
## first with their rooms elsewhere.
func test_a_snapshot_brings_its_own_worlds_light() -> void:
	var moor: RunDefinition = BorrowingBiome.add_to(registry)
	var tick: Node = root.get_node("Tick")
	var taken: Array[Snapshot] = []
	var maps: Array[PackedByteArray] = []
	var worlds: Array = [[SEED, moor], [SEED, _alike()], [SEED + 1, moor]]
	for world: Array in worlds:
		flow.stop_run()
		check(walk.begin(world[0], 2, world[1]), "the world starts")
		_spectacle().step(0.0)
		taken.append(Snapshot.take(tick.call(&"state_areas"), root))
		maps.append(_map_now())
	check(not maps[0].is_empty() and maps[1].is_empty() and not maps[2].is_empty() and maps[0] != maps[2], "three worlds, each lit another way")
	for at: int in [0, 1, 2, 0]:
		taken[at].restore(tick.call(&"state_areas"), root)
		_spectacle().step(0.0)
		check(_map_now() == maps[at], "world %d's light is back" % at)
		check_equal(_spectacle().room_lights.airs.size(), 0 if maps[at].is_empty() else 2, "world %d's airs" % at)
		check_equal(_spectacle().light.dark_mapped, not maps[at].is_empty(), "and the light's pass reads it")
	BorrowingBiome.remove_from(registry)


## The map the light reads now and the world it covers, as bytes (none: empty).
func _map_now() -> PackedByteArray:
	var lights: RoomLightsScript = _spectacle().room_lights
	return lights.map.get_image().get_data() + var_to_bytes(lights.map_rect) if lights.map != null else PackedByteArray()


## Two players parted, one in the Vaults and one in the moor: the screen splits, and each view's light and
## air are those of the place it shows.
func test_each_view_of_a_split_shows_its_own_places_light() -> void:
	input.call(&"add_virtual_device", 1)
	var lights: RoomLightsScript = _begin_moor()
	var rooms: Array[int] = [0, _own_room()]
	for seat in 2:
		(flow.get_wizard(seat) as Actor).set_local_place(_middle(rooms[seat]))
	var before: Array[int] = [lights.airs[0].given, lights.airs[1].given]
	for frame in 240:
		root.get_node("Tick").call(&"run", DT)
		feel.call(&"step", DT)
	var views: ScreenViews = (feel.get(&"split_screen") as SplitScreenScript).camera.views
	check_equal(views.count, 2, "the screen is split")
	check_equal(_spectacle().light.view_count(), 2, "the light draws each view")
	check(_spectacle().light.dark_mapped, "from the one map")
	var image: Image = lights.map.get_image()
	var crypt := registry.call(&"get_resource", &"rooms", walk.map.room_templates[0]) as RoomBase
	for seat in 2:
		var shown: Vector2 = views.view_world_box(views.view_of_seat(seat)).get_center()
		var got: Color = _dark_at(lights, image, shown)
		if seat == 0:
			check(_is_dark(got, crypt.ambient, crypt.shade), "the Vaults' view: %s" % got)
		else:
			check(_is_dark(got, BorrowingBiome.AMBIENT, BorrowingBiome.SHADE), "the moor's view: %s" % got)
		check(lights.airs[seat].given > before[seat], "air %d drifts in one of the views" % seat)
	input.call(&"leave", 1)


## The last of the moor's own rooms.
func _own_room() -> int:
	var own_room: int = -1
	for room in range(walk.map.first_room(1), walk.map.rooms()):
		if String(walk.map.room_templates[room]).begins_with(BorrowingBiome.PREFIX):
			own_room = room
	return own_room


func test_each_air_drifts_in_its_own_rooms() -> void:
	var lights: RoomLightsScript = _begin_moor()
	check_equal(lights.airs.size(), 2, "two airs: the crypt's and the moor's")
	if lights.airs.size() != 2:
		return
	var kinds: Array[MoteKind] = []
	for kind: Resource in registry.call(&"get_all", &"motes"):
		kinds.append(kind as MoteKind)
	var pool := own(MotesScript.new(4096, 0, kinds)) as MotesScript
	root.add_child(pool)
	var own_room: int = _own_room()
	var seen := ViewBoxesScript.new()
	var clock: float = 0.0
	for room: int in [0, own_room]:
		var before: Array[int] = [lights.airs[0].given, lights.airs[1].given]
		seen.set_one(Rect2(_middle(room) - Vector2(80, 60), Vector2(160, 120)))
		for frame in 600:
			lights.give_off_in(clock, pool, seen, Rect2(), 0.125)
			clock += DT
		for i in 2:
			var is_here: bool = (lights.airs[i].look.kind == &"air_glimmer") == (room == own_room)
			check_equal(lights.airs[i].given > before[i], is_here, "room %d: %s gives off %d" % [room, lights.airs[i].look.kind, lights.airs[i].given - before[i]])
	_wait_for_masks()
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for frame in 100:
		lights.lay(flow.projectiles.grid())
		lights.give_off_in(clock, pool, seen, Rect2(), 0.125)
		clock += DT
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "100 frames make no object")
