extends "res://tests/support/suite.gd"
## A fountain's pool as the view draws it (gameplay/feel/fountain_pool.gd, made by
## special_room_looks.gd from `fountain_changed`): it fades in as its room opens, and as it is drunk
## dry its look runs down through stages, a little a frame (docs/STYLE.md, "Smooth"), to the dry
## puddle; it goes with its world and is kept through a restore that says it again.

const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/special_room_looks.gd")
const PoolScript := preload("res://gameplay/feel/fountain_pool.gd")
const WarmupScript := preload("res://core/projectiles/shader_warmup.gd")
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


func test_its_light_is_added_over_the_room_light() -> void:
	_bus.fountain_changed.emit(ROOM, AREA, 30.0, 30.0)
	var pool: PoolScript = _looks.pool_of(ROOM)
	check(pool.light != null and pool.light.get_parent() == pool, "its light is a sprite of its own")
	check(not pool.light.z_as_relative and pool.light.z_index == PoolScript.GLOW_Z, "at the motes' z, over the room's light")
	check(bool((pool.light.material as ShaderMaterial).get_shader_parameter(&"glow_layer")), "drawing the light layer")
	check(not bool((pool.material as ShaderMaterial).get_shader_parameter(&"glow_layer")), "the basin drawing the basin")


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
