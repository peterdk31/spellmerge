extends "res://tests/support/suite.gd"
## What burning pools light the floor with (gameplay/feel/ground_glow.gd; the owner, 2027-01-01: "Let fire pools glow. An
## exception for burning pools only"): a pool whose first infusion is Fire gives one floor light, every other none; many
## together light no brighter than one; and the light never jumps as they come, end early or go.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const GroundGlowScript := preload("res://gameplay/feel/ground_glow.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const POOL := preload("res://content/spells/carriers/pool/pool.tres")
const FIRE := preload("res://content/spells/elements/fire/fire.tres")
const FRAME: float = 1.0 / 60.0
const TAG: int = 77

var mgr: ManagerScript
var glow: GroundGlowScript
var spells: SpellRuntime


func before_each() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	mgr.set_cap(200)
	root.add_child(mgr)
	spells = own(SpellsScript.new()) as SpellRuntime
	spells.registry = registry
	spells.projectiles = mgr
	spells.register_bodies()
	glow = GroundGlowScript.new()
	glow.attach(mgr.shot_view, spells)
	mgr.still_shots_drawn.connect(glow.see)


func _pour(at: Vector2, tint: Color, life: float = 5.0) -> void:
	var slot: int = mgr.spawn(0, at, Vector2.ZERO, life, POOL.radius, ManagerScript.LAYER_ENEMY, 0, TAG, ManagerScript.MOTION_STILL)
	mgr.set_core(slot, tint)
	mgr.set_carrier_card(slot, POOL.id, mgr.register_body(POOL.look_shader, ManagerScript.MESH_QUAD))


## `frames` frames on; the most any light's strength changed in one of them (lights are told apart by their place).
func _run(frames: int) -> float:
	var jump: float = 0.0
	for n in frames:
		var was: float = _total()
		mgr.step(FRAME)
		mgr.update_draw(1.0)
		glow.step(FRAME, mgr.shot_view.draws())
		jump = maxf(jump, absf(_total() - was))
	return jump


func _strength(row: int) -> float:
	return glow.rows[row * SpellLightScript.STRIDE + SpellLightScript.SPOT_ROW_STRENGTH]


func _total() -> float:
	var sum: float = 0.0
	for row in glow.count:
		sum += _strength(row)
	return sum


func test_only_a_burning_pool_lights_the_floor() -> void:
	check_equal(spells.glow_cards(), [&"pool"] as Array[StringName], "the pool alone lights the floor")
	for id: String in ["frost", "lightning", "mend", "oil", "storm", "void", "water"]:
		_pour(Vector2(100.0, 100.0), (load("res://content/spells/elements/%s/%s.tres" % [id, id]) as ElementBase).tint)
	_pour(Vector2(200.0, 100.0), Color.WHITE)
	_run(40)
	check_equal(glow.count, 0, "no other element's pool, nor a plain one, lights it")
	_pour(Vector2(300.0, 100.0), FIRE.tint)
	_run(40)
	check_equal(glow.count, 1, "one with Fire does")
	check(absf(_strength(0) - POOL.look_glow_strength) < 0.001, "at its card's strength")
	check(absf(glow.rows[SpellLightScript.ROW_X] - 300.0) < 1.5, "where it lies")


func test_a_heap_of_them_lights_as_one() -> void:
	for n in 30:
		_pour(Vector2(304.0 + n % 5, 112.0 + n % 3), FIRE.tint)
	_run(40)
	check_equal(glow.count, 1, "thirty in one place are one light")
	check(absf(_strength(0) - POOL.look_glow_strength) < 0.001, "no brighter than one")


## What the lights add up to on the floor at `at`, by the light grid's falloff.
func _lit(at: Vector2) -> float:
	var sum: float = 0.0
	for row in glow.count:
		var from: int = row * SpellLightScript.STRIDE
		var middle := Vector2(glow.rows[from + SpellLightScript.ROW_X], glow.rows[from + 7])
		sum += _strength(row) * pow(maxf(1.0 - at.distance_to(middle) / glow.rows[from], 0.0), 2.0)
	return sum


func test_a_trail_and_a_wide_heap_light_no_brighter_than_one() -> void:
	# A trail over six patches, and a heap round a corner where four meet.
	for n in 24:
		_pour(Vector2(100.0 + 8.0 * n, 100.0), FIRE.tint)
		_pour(Vector2(480.0 + 7.0 * (n % 5 - 2), 224.0 + 7.0 * (n / 5 - 2)), FIRE.tint)
	_run(60)
	check(glow.count > 6, "many lights (%d)" % glow.count)
	var most: float = 0.0
	for x in range(60, 560, 4):
		for y in range(60, 280, 4):
			most = maxf(most, _lit(Vector2(x, y)))
	check(most <= POOL.look_glow_strength * 1.1, "no place brighter than one pool's middle (%.2f)" % most)
	check(most > POOL.look_glow_strength * 0.6, "nor is a heap dim (%.2f)" % most)


func test_it_lights_nothing_before_it_lands() -> void:
	check_equal(POOL.look_glow_from, SpellLimits.POOL_LAND, "its card says when it lands")
	_pour(Vector2(304.0, 112.0), FIRE.tint)
	_run(int(SpellLimits.POOL_LAND * 60.0) - 2)
	check_equal(glow.count, 0, "none while it is in the air")
	_run(40)
	check_equal(glow.count, 1, "and then it lights")


func test_it_comes_and_goes_without_a_jump() -> void:
	# A whole change takes EASE_SECONDS at least: this much a frame.
	var most: float = POOL.look_glow_strength * FRAME / GroundGlowScript.EASE_SECONDS + 0.001
	_pour(Vector2(304.0, 112.0), FIRE.tint, 2.0)
	check(_run(60) <= most, "it comes in")
	check_equal(glow.count, 1, "and is there")
	check(_run(90) <= most, "it goes as the pool dries")
	check_equal(glow.count, 0, "and is gone with it")
	_pour(Vector2(304.0, 112.0), FIRE.tint)
	_run(60)
	mgr.remove_by_tag(TAG)
	check(_run(1) <= most and glow.count == 1, "one that ends early leaves its light going out")
	_run(20)
	check_equal(glow.count, 0, "until it is out")


func test_more_patches_than_there_is_room_for() -> void:
	for n in GroundGlowScript.MOST + 8:
		_pour(Vector2(20.0 + 40.0 * (n % 14), 20.0 + 40.0 * (n / 14)), FIRE.tint)
	_run(40)
	check_equal(glow.count, GroundGlowScript.MOST, "as many as fit are lit")
	mgr.remove_by_tag(TAG)
	_run(20)
	check_equal(glow.count, 0, "and their places are free again")


func test_a_glow_named_badly_is_a_problem() -> void:
	var card := POOL.duplicate() as CarrierCard
	check_equal(card.look_problems().size(), 0, "the pool's own is fine")
	card.look_glow = &"no_such"
	check(" ".join(card.look_problems()).contains("look_glow 'no_such'"), "a material the palette has not")
	card.look_glow = &""
	check(" ".join(card.look_problems()).contains("go together"), "a strength of nothing")
