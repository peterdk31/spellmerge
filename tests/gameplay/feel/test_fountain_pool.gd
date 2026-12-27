extends "res://tests/support/suite.gd"
## A fountain's pool as the view draws it (gameplay/feel/fountain_pool.gd, made by
## special_room_looks.gd from `fountain_changed`): it fades in as its room opens, and as it is drunk
## dry its look runs down through stages, a little a frame (docs/STYLE.md, "Smooth"), to the dry
## puddle; it goes with its world and is kept through a restore that says it again.

const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/special_room_looks.gd")
const PoolScript := preload("res://gameplay/feel/fountain_pool.gd")
const WarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const UnseenScript := preload("res://gameplay/feel/unseen_mask.gd")

const ROOM: int = 4
const AREA := Rect2(184, 152, 80, 64)
const FRAME: float = 1.0 / 60.0

var _bus: EventsScript
var _looks: LooksScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(_looks)
	own(_looks)
	_looks.bind(_bus)


func test_its_shader_is_warmed_before_play() -> void:
	check(WarmupScript.shaders().has(PoolScript.SHADER), "the pool's shader is in the warm-up")


func test_a_pool_fades_in_full() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	check_equal(_looks.pools(), 1, "its pool drawn")
	var pool: PoolScript = _looks.pool_of(ROOM)
	check_equal(pool.shown, 1.0, "full at once: it opens full")
	check_equal(pool.come(), 0.0, "and starts to fade in")
	var last: float = 0.0
	var steps: int = 0
	while pool.come() < 1.0 and steps < 100:
		_looks._process(FRAME)
		check(pool.come() > last and pool.come() - last < 0.5, "it fades in a little a frame (%s to %s)" % [last, pool.come()])
		last = pool.come()
		steps += 1
	check(steps >= 3, "over frames (%d)" % steps)
	check(pool.position.x < AREA.position.x and pool.position.y < AREA.position.y, "its sprite covers the rim round the pool")


func test_the_drained_look_is_reached_through_stages() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	check_equal(pool.glow(), 1.0, "full, it glows its brightest")
	# Drunk dry at once (a big draw): the look still sinks through the levels between.
	_bus.fountain_changed.emit(ROOM, AREA, 0.0, 30.0)
	check_equal(pool.shown, 1.0, "the look does not jump when it is drunk")
	var levels: PackedFloat32Array = [pool.shown]
	var frames: int = 0
	while pool.shown > 0.0 and frames < 1000:
		_looks._process(FRAME)
		levels.append(pool.shown)
		frames += 1
	check_equal(pool.shown, 0.0, "it reaches the dry look")
	check_equal(pool.glow(), 0.0, "its glow and motes gone")
	check(frames >= 30, "over half a second at least (%d frames)" % frames)
	for at in range(1, levels.size()):
		var step: float = levels[at - 1] - levels[at]
		check(step >= 0.0 and step <= PoolScript.DRAIN_STEP + 0.0001, "frame %d sinks a little (%s)" % [at, step])
	check(_any_between(levels, 0.6, 0.9) and _any_between(levels, 0.3, 0.6) and _any_between(levels, 0.01, 0.3), "it is shown at the stages between full and dry")


func test_a_little_drawn_sinks_a_little() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	_bus.fountain_changed.emit(ROOM, AREA, 24.0, 30.0)
	for i in 300:
		_looks._process(FRAME)
	check(absf(pool.shown - 0.8) < 0.0001, "it settles at the level it holds (%s)" % pool.shown)
	check(pool.glow() > 0.5 and pool.glow() < 1.0, "a little dimmer (%s)" % pool.glow())


func test_it_fades_out_with_its_world_and_is_kept_through_a_restore() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 12.0, 30.0)
	for i in 30:
		_looks._process(FRAME)
	var pool: PoolScript = _looks.pool_of(ROOM)
	_bus.fountain_changed.emit(-1, Rect2(), 0.0, 0.0)
	_bus.fountain_changed.emit(ROOM, AREA, 12.0, 30.0)
	_looks._process(FRAME)
	check(_looks.pool_of(ROOM) == pool, "forgotten and said again (a restore): the same pool kept")
	check(absf(pool.shown - 0.4) < 0.0001, "at its level")
	check_equal(pool.come(), 1.0, "still whole")
	_bus.fountain_changed.emit(-1, Rect2(), 0.0, 0.0)
	_looks._process(FRAME)
	check(_looks.pool_of(ROOM) == pool and pool.come() < 1.0, "forgotten and not said again: it starts to fade out")
	var last: float = pool.come()
	var frames: int = 1
	while _looks.pools() > 0 and frames < 100:
		_looks._process(FRAME)
		if _looks.pools() > 0:
			check(pool.come() < last, "a little fainter each frame")
			last = pool.come()
		frames += 1
	check(frames >= 3, "over frames, not at once (%d)" % frames)
	check_equal(_looks.pools(), 0, "then gone")
	check_equal(_looks.fill_of(ROOM), -1.0, "no pool there")
	check(pool.is_queued_for_deletion(), "its node freed")


func test_a_small_bubble_is_as_faint_rising_as_opening() -> void:
	# Else a small one loses most of its light in the one frame it opens in.
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var code: String = _paints(_looks.pool_of(ROOM))[0].shader.code
	var stages: String = code.get_slice("if (life < 0.72) {", 1).get_slice("return found;", 0)
	check_equal(stages.count("* seen);"), 2, "one fade by its size, in both stages")


func test_its_light_is_added_over_the_room_light() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	check(pool.light != null and pool.light.get_parent() == pool, "its light is a sprite of its own")
	check(not pool.light.z_as_relative and pool.light.z_index == PoolScript.GLOW_Z, "at the motes' z, over the room's light")
	check(bool((pool.light.material as ShaderMaterial).get_shader_parameter(&"glow_layer")), "drawing the light layer")
	check(not bool((pool.material as ShaderMaterial).get_shader_parameter(&"glow_layer")), "the basin drawing the basin")


func test_at_low_effects_it_comes_to_rest_and_still_sinks() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	_looks._process(FRAME)
	check(pool.clock > 0.0 and pool.stir == 1.0, "it moves")
	_looks.pools_move = false
	var last: float = pool.stir
	var frames: int = 0
	while pool.stir > 0.0 and frames < 200:
		_looks._process(FRAME)
		check(pool.stir < last and last - pool.stir < 0.1, "a little calmer each frame")
		last = pool.stir
		frames += 1
	check(frames >= 10, "over frames, not at once (%d)" % frames)
	var stood: float = pool.clock
	_bus.fountain_changed.emit(ROOM, AREA, 15.0, 30.0)
	for i in 300:
		_looks._process(FRAME)
	check_equal(pool.clock, stood, "it lies still")
	check(absf(pool.shown - 0.5) < 0.0001, "and is still drunk (%s)" % pool.shown)
	_bus.fountain_changed.emit(ROOM + 1, AREA, 30.0, 30.0)
	check_equal(_looks.pool_of(ROOM + 1).stir, 0.0, "one met at Low lies still from the first")
	_looks.pools_move = true
	_looks._process(FRAME)
	check(pool.clock > stood, "it stirs again, from where it stood")


func test_the_darker_its_room_the_more_light_it_gives() -> void:
	check_equal(PoolScript.own_light_in(0.5), 1.0, "all of it in the dark")
	check(is_equal_approx(PoolScript.own_light_in(1.0), PoolScript.BY_DAY), "less by day")
	check(PoolScript.own_light_in(0.6) < 1.0 and PoolScript.own_light_in(0.6) > PoolScript.BY_DAY, "between them in between")


func test_it_is_hidden_where_nobody_has_seen() -> void:
	var mask := UnseenScript.new()
	mask.lay([AREA.grow(10.0)] as Array[Rect2])
	_looks.unseen = mask
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	check(not pool.visible, "hidden while its place is unseen")
	mask.lay([] as Array[Rect2])
	_looks._process(FRAME)
	check(pool.visible, "shown once seen")


func test_next_shown_eases_and_never_overshoots() -> void:
	check_equal(PoolScript.next_shown(0.5, 0.5, 1.0), 0.5, "settled stays")
	check_equal(PoolScript.next_shown(0.001, 0.0, 1.0), 0.0, "never past where it runs to")
	check_equal(PoolScript.next_shown(0.0, 1.0, 1.0), PoolScript.DRAIN_STEP, "a big change at most DRAIN_STEP a frame")
	check(PoolScript.next_shown(0.5, 0.49, 1.0) < 0.5, "a small one still moves")
	check_equal(PoolScript.share_of(5.0, 0.0), 0.0, "a pool of nothing is dry")


func _any_between(levels: PackedFloat32Array, low: float, high: float) -> bool:
	for level in levels:
		if level > low and level < high:
			return true
	return false


## A room's own basin (`RoomBase.basin`) is its pool's, turned as the room is laid; every other pool lies in cut stone.
func test_a_room_brings_its_own_basin() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var bus := own(EventsScript.new()) as EventsScript
	var looks := own(LooksScript.new()) as LooksScript
	root.add_child(looks)
	looks.bind(bus, registry)
	var basin: RoomBasin = (registry.get_resource(&"rooms", &"shore_fountain") as RoomBase).basin
	check(basin != null, "the shore's fountain has a basin of its own")
	for mirror in PieceShape.MIRRORINGS:
		var layout := own(Node2D.new()) as Node2D
		layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(mirror & 1, mirror >> 1))
		bus.room_built.emit(&"shore_fountain", ROOM + mirror, layout)
		bus.fountain_changed.emit(ROOM + mirror, AREA, 30.0, 30.0)
		for paint in _paints(looks.pool_of(ROOM + mirror)):
			check_equal(paint.get_shader_parameter(&"own_basin"), true, "mirrored %d: its own basin" % mirror)
			check_equal(paint.get_shader_parameter(&"basin_art"), basin.art, "mirrored %d: the room's picture" % mirror)
			check_equal(paint.get_shader_parameter(&"basin_turn"), float(mirror), "mirrored %d: the frame drawn for it" % mirror)
			check(is_equal_approx(float(paint.get_shader_parameter(&"own_light")), PoolScript.BY_DAY), "mirrored %d: in the shore's daylight" % mirror)
	var plain := own(Node2D.new()) as Node2D
	# The next world's room of the same number has none: its pool goes back to cut stone.
	bus.room_built.emit(&"crypt_fountain", ROOM, plain)
	for paint in _paints(looks.pool_of(ROOM)):
		check_equal(paint.get_shader_parameter(&"own_basin"), false, "a room that brings none: cut stone")
		check_equal(paint.get_shader_parameter(&"own_light"), 1.0, "and all of its light in the crypt's dark")


func _paints(pool: PoolScript) -> Array[ShaderMaterial]:
	return [pool.material as ShaderMaterial, pool.light.material as ShaderMaterial]


func test_a_basin_says_what_is_wrong_with_it() -> void:
	var basin := RoomBasin.new()
	check_equal(basin.problems("a").size(), 1, "no picture")
	basin.art = ImageTexture.create_from_image(Image.create(6, 4, false, Image.FORMAT_RGBA8))
	basin.bed = ImageTexture.create_from_image(Image.create(6, 6, false, Image.FORMAT_RGBA8))
	check_equal(basin.problems("a").size(), 1, "a bed of another size")
	basin.bed = basin.art
	check_equal(basin.problems("a").size(), 0, "one frame for every mirroring is fine")
	basin.turns = true
	check_equal(basin.problems("a").size(), 1, "a width that is not four frames")
	basin.turns = false
	basin.sinks = basin.deep
	check_equal(basin.problems("a").size(), 1, "no puddle left")
