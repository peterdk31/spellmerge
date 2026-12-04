extends "res://tests/support/suite.gd"
## The holes' looks (gameplay/feel/hole_looks.gd; docs/milestones/black-hole-carrier.md, "How it looks
## and sounds"): a still card whose shots are holes (`CarrierCard.look_hole`, the black hole) has the
## floor round each drawn in (a warp circle of the light apply's) and motes spiralling into it, read
## from where the projectile manager draws its shots (`watch_body`, `StillShotView`), by its stages.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const HoleLooksScript := preload("res://gameplay/feel/hole_looks.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const HOLE := preload("res://content/spells/carriers/black_hole/black_hole.tres")
const RUNE := preload("res://content/spells/carriers/rune/rune.tres")

var mgr: ManagerScript
var motes: MotesScript
var holes: HoleLooksScript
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
	var kinds: Array[MoteKind] = []
	for kind: Resource in registry.get_all(&"motes"):
		kinds.append(kind as MoteKind)
	motes = own(MotesScript.new(4096, 0, kinds)) as MotesScript
	root.add_child(motes)
	holes = own(HoleLooksScript.new()) as HoleLooksScript
	root.add_child(holes)
	holes.attach(mgr.shot_view, spells)
	mgr.still_shots_drawn.connect(holes.see)


## A still shot of `carrier_card`'s body at `at`, living `life` seconds.
func _place(carrier_card: CarrierCard, at: Vector2, life: float = 5.0) -> int:
	var slot: int = mgr.spawn(0, at, Vector2.ZERO, life, carrier_card.radius, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	mgr.set_carrier_card(slot, carrier_card.id, mgr.register_body(carrier_card.look_shader, ManagerScript.MESH_QUAD))
	return slot


## Step and draw `frames` frames of 1/60 s, Feel's hole step after each with `warps` lenses at most and
## `share` of the motes.
func _run(frames: int, warps: int = SpellLightScript.MAX_WARPS, share: float = 1.0) -> void:
	for n in frames:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		holes.step(mgr.sim_time, null, warps, motes, share, mgr.shot_view.draws())


func test_only_the_hole_card_is_a_hole() -> void:
	check(HOLE.look_hole, "the black hole's shots are holes")
	check(not RUNE.look_hole, "a rune's are not")
	check(spells.hole_cards().has(&"black_hole"), "Spells hands it out as a hole card")
	check(not spells.hole_cards().has(&"rune"), "and not the rune")
	check(HOLE.look_shader == preload("res://content/spells/carriers/black_hole/black_hole.gdshader"), "drawn by its folder's shader")
	check_equal(HOLE.look_open, HOLE.birth_time, "its look's birth is its carrier's (look_open, birth_time)")
	check(HOLE.look_problems().is_empty(), "its look is sound: %s" % [HOLE.look_problems()])


func test_its_stages_step_by_whole_frames() -> void:
	var birth: float = 0.4
	var fade: float = SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE
	check_equal(HoleLooksScript.stage_of(Vector2(0.1, 1.0), birth, fade), 0, "born")
	check_equal(HoleLooksScript.stage_of(Vector2(0.41, 1.0), birth, fade), 1, "its first frame open")
	check_equal(HoleLooksScript.stage_of(Vector2(0.4 + 2.5 / 12.0, 1.0), birth, fade), 3, "its third")
	check_equal(HoleLooksScript.stage_of(Vector2(1.25, 1.0), birth, fade), 4, "open")
	check_equal(HoleLooksScript.stage_of(Vector2(1.25, fade - 0.01), birth, fade), 5, "its suck: shrinking")
	check_equal(HoleLooksScript.stage_of(Vector2(1.25, SpellLimits.HOLE_FREEZE + 0.01), birth, fade), 6, "still shrinking to the freeze")
	check_equal(HoleLooksScript.stage_of(Vector2(1.25, SpellLimits.HOLE_FREEZE - 0.01), birth, fade), 7, "its point, from its freeze")
	check_equal(HoleLooksScript.stage_of(Vector2(1.25, 0.01), birth, fade), 7, "held to its end (its burst is its end cue's)")
	var last: int = 4
	for left in range(roundi(fade * 100.0), -1, -1):
		var stage: int = HoleLooksScript.stage_of(Vector2(1.25, left / 100.0), birth, fade)
		check(stage >= last and stage - last <= 1, "it steps a stage at a time as it ends: %d after %d" % [stage, last])
		last = stage


func test_its_lens_deepens_and_shallows_a_step_a_frame() -> void:
	var depths: Array[int] = []
	for stage in 11:
		depths.append(HoleLooksScript.lens_depth(10.0, stage))
	check_equal(depths, [1, 2, 3, 5, 5, 3, 2, 0, 0, 0, 0] as Array[int], "born, opening, open, imploding, its point")
	check_equal(HoleLooksScript.lens_depth(100.0, 4), HoleLooksScript.LENS_MOST, "never deeper than its most")
	check(HoleLooksScript.core_of(10.0, 6) < HoleLooksScript.core_of(10.0, 5), "its core shrinks as it collapses")


func test_an_open_hole_draws_its_lens_and_its_spiral() -> void:
	var at := Vector2(200.0, 150.0)
	_place(HOLE, at)
	_run(90)
	check_equal(holes.warps_drawn, 1, "one warp circle")
	check_equal(holes.motes_placed, HoleLooksScript.MOTES, "its arms of motes")
	var outer: float = HoleLooksScript.SPIRAL_FROM + HoleLooksScript.SPIRAL_REACH * 30.0
	for row in holes.motes_placed:
		var data: PackedFloat32Array = holes._placed.row_data(row)
		var mote := Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y])
		check(mote.distance_to(at) < outer, "a mote is within its reach: %s" % mote)


func test_its_arms_are_streams_of_motes_dense_at_the_rim() -> void:
	var count: int = HoleLooksScript.MOTES / HoleLooksScript.ARMS
	for at_time: float in [0.0, 0.37, 1.9]:
		var near: int = 0
		for index in count:
			var spot: Vector3 = HoleLooksScript.arm_spot(0, index, count, at_time, 0.5, 0.0)
			check(spot.y >= 0.0 and spot.y <= 1.0, "along the arm, from its rim to its tip: %s" % spot.y)
			check(spot.z >= 0.0 and spot.z < 1.0, "across its stream: %s" % spot.z)
			if spot.y < 1.0 / 3.0:
				near += 1
		check(near * 2 > count, "most of an arm's motes are in its inner third (dense at the rim, thinning out): %d of %d" % [near, count])


func test_its_arms_are_evenly_round_it_and_turn_with_it() -> void:
	var first: Vector3 = HoleLooksScript.arm_spot(0, 2, 12, 0.5, 0.3, 1.0)
	var second: Vector3 = HoleLooksScript.arm_spot(1, 2, 12, 0.5, 0.3, 1.0)
	check(absf(second.x - first.x - TAU / HoleLooksScript.ARMS) < 0.0001, "its arms a share of the round apart")
	check(is_equal_approx(first.y, second.y), "each the same shape")
	# The tip trails the rim as it turns (they turn the way the angle falls): the rim ARM_TWIST turns ahead.
	for index in 12:
		var spot: Vector3 = HoleLooksScript.arm_spot(0, index, 12, 0.0, 0.0, 0.0)
		var p: float = 1.0 - sqrt(spot.y)
		check(absf(spot.x + HoleLooksScript.ARM_TWIST * TAU * p * p) < 0.0001, "on its arm's curve: %s" % spot)
	var later: Vector3 = HoleLooksScript.arm_spot(0, 3, 12, 0.1, 0.0, 0.0)
	var now: Vector3 = HoleLooksScript.arm_spot(0, 3, 12, 0.0, 0.0, 0.0)
	check(later.x < now.x and later.y < now.y, "a mote goes in and round the arms' way")


func test_its_motes_are_dragged_in_and_round_by_a_few_pixels_a_frame() -> void:
	var at := Vector2(200.0, 150.0)
	_place(HOLE, at)
	_run(90)
	var last: Array[Vector2] = []
	for row in holes.motes_placed:
		var data: PackedFloat32Array = holes._placed.row_data(row)
		last.append(Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y]))
	_run(1)
	var inward: int = 0
	var jumps: int = 0
	for row in holes.motes_placed:
		var data: PackedFloat32Array = holes._placed.row_data(row)
		var mote := Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y])
		var out: float = mote.distance_to(at) - last[row].distance_to(at)
		if out > 20.0:
			# One that reached the rim, born again at its arm's tip.
			jumps += 1
			continue
		check(mote.distance_to(last[row]) <= 6.0, "a few pixels a frame: %s from %s" % [mote, last[row]])
		if out <= 1.0:
			inward += 1
		check(data[MotesScript.ROW_X] == roundf(data[MotesScript.ROW_X]), "on whole pixels")
	check(jumps * 4 < holes.motes_placed, "few reach the rim in one frame: %d" % jumps)
	check(inward + jumps == holes.motes_placed, "every other mote is dragged in: %d of %d" % [inward, holes.motes_placed - jumps])


func test_its_motes_are_white_hot_at_the_rim() -> void:
	var at := Vector2(200.0, 150.0)
	_place(HOLE, at)
	_run(90)
	var nearest: float = INF
	var farthest: float = 0.0
	var nearest_age: float = 0.0
	var farthest_age: float = 0.0
	for row in holes.motes_placed:
		var data: PackedFloat32Array = holes._placed.row_data(row)
		var d: float = Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y]).distance_to(at)
		var age: float = mgr.sim_time - data[MotesScript.ROW_BORN]
		if d < nearest:
			nearest = d
			nearest_age = age
		if d > farthest:
			farthest = d
			farthest_age = age
	check(nearest_age < farthest_age, "the nearest the hottest (youngest shade): %s, %s" % [nearest_age, farthest_age])


func test_the_effects_row_turns_it_down() -> void:
	_place(HOLE, Vector2(200.0, 150.0))
	var low := EffectsQualityScript.new(EffectsQualityScript.Level.LOW)
	_run(90, low.hole_warps, low.hole_motes)
	check_equal(holes.warps_drawn, 0, "no lens at Low: its art alone")
	check_equal(holes.motes_placed, roundi(HoleLooksScript.MOTES * low.hole_motes), "a share of its motes")
	_run(1, SpellLightScript.MAX_WARPS, 1.0)
	_run(1, SpellLightScript.MAX_WARPS, 1.0)
	check_equal(holes.warps_drawn, 1, "its lens again at High")


func test_no_more_lenses_than_the_light_draws() -> void:
	for n in SpellLightScript.MAX_WARPS + 3:
		_place(HOLE, Vector2(40.0 + 50.0 * n, 150.0))
	_run(90)
	check_equal(holes.warps_drawn, SpellLightScript.MAX_WARPS, "past them a hole is its art alone")
	check_equal(holes.motes_placed, (SpellLightScript.MAX_WARPS + 3) * HoleLooksScript.MOTES, "every hole's motes")


func test_nothing_is_drawn_once_it_is_gone() -> void:
	_place(HOLE, Vector2(200.0, 150.0), 1.5)
	_run(60)
	check(holes.warps_drawn == 1 and holes.motes_placed > 0, "drawn while it is open")
	_run(60)
	check_equal(holes.warps_drawn, 0, "no lens once it is gone")
	check_equal(holes.motes_placed, 0, "no motes")


func test_the_light_apply_holds_as_many_circles_as_the_light_hands() -> void:
	var text: String = SpellLightScript.APPLY_SHADER.code
	check(text.contains("#define MAX_WARPS %d" % SpellLightScript.MAX_WARPS), "light_apply.gdshader's MAX_WARPS is SpellLight.MAX_WARPS")


func test_the_light_is_handed_the_circles_two_lists_in_turn() -> void:
	var light: SpellLightScript = own(SpellLightScript.new(null, 0)) as SpellLightScript
	var material := light.apply.material as ShaderMaterial
	light.set_warps(PackedVector4Array(), 0)
	check_equal(light.warp_count, 0, "none")
	var many := PackedVector4Array()
	many.resize(SpellLightScript.MAX_WARPS + 1)
	light.set_warps(many, many.size())
	check_equal(light.warp_count, SpellLightScript.MAX_WARPS, "never more than the apply holds")
	check_equal(int(material.get_shader_parameter(&"warp_count")), SpellLightScript.MAX_WARPS, "the apply told")
	light.set_warps(many, 0)
	check_equal(int(material.get_shader_parameter(&"warp_count")), 0, "and told when they are gone")
	_place(HOLE, Vector2(200.0, 150.0))
	var handed: Array[PackedVector4Array] = []
	for n in 2:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		holes.step(mgr.sim_time, light, SpellLightScript.MAX_WARPS, motes, 1.0, mgr.shot_view.draws())
		handed.append(holes._warps[1 - holes._warp_turn])
	check_equal(light.warp_count, 1, "the hole's circle")
	check(not is_same(handed[0], handed[1]), "the list handed last frame is not written again")


func test_a_second_drawing_before_a_step_is_read_alone() -> void:
	_place(HOLE, Vector2(200.0, 150.0))
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	holes.step(mgr.sim_time, null, SpellLightScript.MAX_WARPS, motes, 1.0, mgr.shot_view.draws())
	check_equal(holes.warps_drawn, 1, "the hole once, not once a drawing")


func test_its_lens_starts_at_its_art_as_it_is_born() -> void:
	check_equal(HoleLooksScript.core_of(10.0, 0), 6.0, "born at 0.6 of its size, as its art")
	check_equal(HoleLooksScript.core_of(10.0, 7), HoleLooksScript.POINT, "collapsed to its point")


func test_a_hole_is_drawn_at_its_exact_size_as_it_grows() -> void:
	var slot: int = _place(HOLE, Vector2(200.0, 150.0))
	var reaches: Array[float] = []
	mgr.still_shots_drawn.connect(func(view: StillShotView) -> void: reaches.append(view.reach(0)))
	for radius: float in [2.5, 3.1, 6.0, 9.999]:
		mgr.set_radius(slot, radius)
		_run(1)
		check(absf(reaches.back() - radius) < 0.001, "drawn as large as it hits, every size: %s for %s" % [reaches.back(), radius])


func test_a_hole_that_ends_early_still_collapses() -> void:
	var slot: int = _place(HOLE, Vector2(200.0, 150.0))
	_run(90)
	mgr.end_life(slot)
	_run(1)
	check_equal(holes.ends_playing(), 1, "its collapse plays on where it was")
	check(holes._after_node.visible and holes._after_node.multimesh.visible_instance_count == 1, "drawn by its card's shader")
	var stages: Array[int] = []
	for n in 30:
		_run(1)
		if holes.ends_playing() > 0:
			stages.append(HoleLooksScript.stage_of(Vector2(ManagerScript.STILL_START, holes._after_left[0]), HOLE.look_open, HOLE.look_fade))
	check(stages.size() >= 3, "over at least a frame a stage: %d frames" % stages.size())
	check(stages.front() == 5 and stages.back() == 7 and stages.has(6), "from its shrink's first frame to its point: %s" % [stages])
	check_equal(holes.ends_playing(), 0, "then gone")
	check(not holes._after_node.visible, "and no longer drawn")


func test_an_end_code_runs_the_still_clock_on() -> void:
	var coded: float = 1.0 - (3.0 + ManagerScript.still_code(0.2, 3.0)) / ManagerScript.KIND_STEPS
	var ended: float = HoleLooksScript.end_code(coded, 0.1)
	var code: float = (1.0 - ended) * ManagerScript.KIND_STEPS
	check_equal(roundf(code), 3.0, "the kind is kept")
	check(absf(code - 3.0 - ManagerScript.still_code(ManagerScript.STILL_START, 0.1)) < 0.0001, "and its clock is its end's")


## A manager drawing natively or not (`native`), with one hole of radius `radius` at its exact size:
## its row as drawn (none without the native module, when `native`).
func _hole_row(native: bool, radius: float) -> PackedFloat32Array:
	var drawn := PackedFloat32Array()
	var manager := own(ManagerScript.new()) as ManagerScript
	manager.native = native
	manager.actors = own(ActorSeats.table()) as ActorsScript
	manager.events = own(EventsScript.new()) as EventsScript
	manager.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	manager.set_cap(64)
	root.add_child(manager)
	if native and not manager.is_native():
		return drawn
	var body: int = manager.register_body(HOLE.look_shader, ManagerScript.MESH_QUAD, true)
	manager.shot_view.watch_body(body, true)
	manager.still_shots_drawn.connect(func(view: StillShotView) -> void:
		drawn.resize(ManagerScript.DRAW_STRIDE)
		view.copy_row(0, drawn, 0))
	var slot: int = manager.spawn(0, Vector2(100.0, 80.0), Vector2.ZERO, 5.0, radius, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	manager.set_carrier_card(slot, HOLE.id, body)
	manager.step(1.0 / 60.0)
	manager.update_draw(1.0)
	return drawn


func test_its_exact_size_is_drawn_the_same_natively() -> void:
	for radius: float in [2.5, 7.3, 9.999]:
		var native: PackedFloat32Array = _hole_row(true, radius)
		var script: PackedFloat32Array = _hole_row(false, radius)
		check_equal(script.size(), ManagerScript.DRAW_STRIDE, "drawn without the native module")
		check(absf(Vector2(script[0], script[4]).length() * ManagerScript.STILL_HIT - radius) < 0.001, "at its exact size: %s" % radius)
		if native.is_empty():
			check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
			continue
		check_equal(native, script, "the native kernel draws it to the bit, radius %s" % radius)


func test_a_step_with_no_drawing_since_ends_no_hole() -> void:
	_place(HOLE, Vector2(200.0, 150.0))
	_run(30)
	holes.step(mgr.sim_time + 1.0 / 60.0, null, SpellLightScript.MAX_WARPS, motes, 1.0, mgr.shot_view.draws())
	check_equal(holes.ends_playing(), 0, "nothing drawn since is no hole ended")
	check_equal(holes.warps_drawn, 1, "its lens is still drawn")
	_run(1)
	check_equal(holes.ends_playing(), 0, "and the next drawing finds it again")


func test_of_two_holes_side_by_side_only_the_one_that_ended_collapses() -> void:
	var first: int = _place(HOLE, Vector2(200.0, 150.0))
	_place(HOLE, Vector2(205.0, 150.0))
	_run(90)
	mgr.end_life(first)
	_run(1)
	check_equal(holes.ends_playing(), 1, "one end, though the other is beside it")


func test_a_detached_view_draws_at_the_exact_size_too() -> void:
	check(ShotView.WHOLE.has(&"_body_exact"), "the bodies' exactness is copied into a detached view")


## Its look's implosion is the carrier's last suck and its freeze (H6): its card's `look_fade` is both
## together, and the point it holds is the freeze's share of it (the shader's HOLD, the same number).
func test_its_implosion_is_the_carriers_suck_and_freeze() -> void:
	check(is_equal_approx(HOLE.look_fade, SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE), "look_fade %s is the suck and the freeze" % HOLE.look_fade)
	check(is_equal_approx(HoleLooksScript.HOLD_SHARE * HOLE.look_fade, SpellLimits.HOLE_FREEZE), "its point is held for the freeze")
	var shader: String = (HOLE.look_shader as Shader).code
	check(shader.contains("const float HOLD = 0.15 / 0.65;"), "the shader holds its share as 0.15 / 0.65")
	check(is_equal_approx(SpellLimits.HOLE_FREEZE, 0.15) and is_equal_approx(SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE, 0.65), "which is the freeze over the suck and freeze (change the shader's HOLD with them)")
