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
const HoleArmsScript := preload("res://gameplay/feel/hole_arms.gd")
const WarpLensScript := preload("res://gameplay/feel/warp_lens.gd")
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


func test_its_look_opens_and_implodes_smoothly() -> void:
	var birth: float = 0.4
	var fade: float = SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE
	check_equal(HoleLooksScript.state_of(Vector2(0.1, 1.0), birth, fade), Vector2(-1.0, 0.0), "born")
	check(is_equal_approx(HoleLooksScript.state_of(Vector2(birth + HoleLooksScript.OPEN_TIME * 0.5, 1.0), birth, fade).x, 0.5), "half open half way through its opening")
	check_equal(HoleLooksScript.state_of(Vector2(1.25, 1.0), birth, fade), Vector2(1.0, 0.0), "open")
	check(HoleLooksScript.state_of(Vector2(1.25, fade - 0.01), birth, fade).y > 0.0, "its suck: shrinking")
	check_equal(HoleLooksScript.state_of(Vector2(1.25, SpellLimits.HOLE_FREEZE - 0.01), birth, fade).y, 1.0, "its point, from its freeze")
	check_equal(HoleLooksScript.state_of(Vector2(1.25, 0.01), birth, fade).y, 1.0, "held to its end (its burst is its end cue's)")
	# Every frame a little: its core and lens never jump, opening or imploding.
	var last_core: float = HoleLooksScript.core_of(10.0, HoleLooksScript.state_of(Vector2(birth, 1.0), birth, fade))
	for frame in 30:
		var core: float = HoleLooksScript.core_of(10.0, HoleLooksScript.state_of(Vector2(birth + frame / 60.0, 1.0), birth, fade))
		check(core >= last_core and core - last_core < 1.0, "it opens a little a frame: %s after %s" % [core, last_core])
		last_core = core
	check(is_equal_approx(last_core, 10.0), "to its size")
	var last_depth: float = HoleLooksScript.lens_depth(10.0, Vector2(1.0, 0.0))
	var changed: int = 0
	for frame in 40:
		var state: Vector2 = HoleLooksScript.state_of(Vector2(1.25, fade - frame / 60.0), birth, fade)
		var core: float = HoleLooksScript.core_of(10.0, state)
		var depth: float = HoleLooksScript.lens_depth(10.0, state)
		check(core <= last_core and last_core - core < 2.0, "it implodes a little a frame: %s after %s" % [core, last_core])
		check(depth <= last_depth and last_depth - depth < 1.5, "its lens shallows a little a frame: %s after %s" % [depth, last_depth])
		if core < last_core:
			changed += 1
		last_core = core
		last_depth = depth
	check(changed > 10, "over many frames, not three steps: %d" % changed)
	check(is_equal_approx(last_core, HoleLooksScript.POINT) and last_depth == 0.0, "down to its point, no lens")


func test_its_implosion_is_slow_then_all_at_once() -> void:
	check(HoleLooksScript.ease_implode(0.5) < 0.5, "eased in")
	check(HoleLooksScript.ease_open(0.5) > 0.5, "its opening eased out")
	check(HoleLooksScript.ease_implode(1.0) == 1.0 and HoleLooksScript.ease_open(1.0) == 1.0, "each reaching its end")


func test_its_lens_deepens_and_shallows() -> void:
	check_equal(HoleLooksScript.lens_depth(10.0, Vector2(-1.0, 0.0)), HoleLooksScript.LENS_LEAST, "a pixel at its birth")
	check_equal(HoleLooksScript.lens_depth(10.0, Vector2(1.0, 0.0)), 5.0, "its share of its size open")
	check_equal(HoleLooksScript.lens_depth(100.0, Vector2(1.0, 0.0)), HoleLooksScript.LENS_MOST, "never deeper than its most")
	check_equal(HoleLooksScript.lens_depth(10.0, Vector2(1.0, 1.0)), 0.0, "none at its point")


func test_an_open_hole_draws_its_lens_and_its_arms() -> void:
	var at := Vector2(200.0, 150.0)
	_place(HOLE, at)
	_run(90)
	check_equal(holes.warps_drawn, 1, "one warp circle")
	check(holes.motes_placed > HoleArmsScript.MOTES / 2 and holes.motes_placed <= HoleArmsScript.MOTES, "about its motes: %d" % holes.motes_placed)
	var outer: float = HoleArmsScript.emit_of(HOLE.radius) + 2.0 * HoleArmsScript.JITTER + 1.0
	var between: int = 0
	for row in holes.motes_placed:
		var data: PackedFloat32Array = holes._placed.row_data(row)
		var mote := Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y])
		check(mote.distance_to(at) <= outer, "a mote is no further out than its spots: %s" % mote)
		if mote != mote.round():
			between += 1
	check(between > 0, "placed where they are, not on whole pixels (moving smoothly)")


func test_a_hole_is_born_already_sucking_motes_in() -> void:
	_place(HOLE, Vector2(200.0, 150.0))
	_run(1)
	check(holes.motes_placed > HoleArmsScript.MOTES / 4, "its first frame has motes falling in: %d" % holes.motes_placed)


func test_its_spots_are_evenly_round_it_and_turn_with_it() -> void:
	var first: float = HoleArmsScript.spot_angle(0, 1.0, 0.5)
	var second: float = HoleArmsScript.spot_angle(1, 1.0, 0.5)
	check(absf(second - first - TAU / HoleArmsScript.ARMS) < 0.0001, "its spots a share of the round apart")
	var later: float = HoleArmsScript.spot_angle(0, 1.0, 1.5)
	check(absf(first - later - HoleArmsScript.ARM_SPIN * TAU) < 0.0001, "turning ARM_SPIN turns a second, the angle falling")
	var offset := Vector2(10.0, 0.0)
	check(HoleArmsScript.spin_way(offset).dot(Vector2(cos(-0.01), sin(-0.01)) * 10.0 - offset) > 0.0, "its way round is its spots' way")


func test_a_mote_is_thrown_from_a_spot_and_falls_in_to_the_core() -> void:
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	var at := Vector2(100.0, 100.0)
	var emit: float = HoleArmsScript.emit_of(10.0)
	arms.see(track, at, 10.0, emit, true, false, 0, Color.WHITE, 0.0)
	arms.step(0.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	var thrown: Vector4 = arms.mote(track, 0)
	check(absf(Vector2(thrown.x, thrown.y).distance_to(at) - emit) <= HoleArmsScript.JITTER * 1.5, "born at a spot, a little jitter: %s" % thrown)
	var last: float = Vector2(thrown.x, thrown.y).distance_to(at)
	var frames: int = 0
	while frames < 300:
		frames += 1
		arms.see(track, at, 10.0, emit, false, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.step(frames / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
		var now: Vector4 = arms.mote(track, 0)
		if now.x == INF:
			break
		var distance: float = Vector2(now.x, now.y).distance_to(at)
		check(distance <= last + 0.5, "it never goes out: %s after %s" % [distance, last])
		check(Vector2(now.x, now.y).distance_to(Vector2(thrown.x, thrown.y)) < 200.0, "it stays near")
		last = distance
		thrown = now
	check(frames < 300, "in at its core at last")
	check(frames > 20, "falling in over a while, not in a jump: %d frames" % frames)


func test_a_still_turning_hole_trails_curved_arms() -> void:
	# Its spots turn on while each mote falls in near where it was thrown: so the older motes (nearer
	# the rim) are left behind round it, and its arms curve. Each mote, measured against where its spots
	# were as it was thrown, has turned far less than they have since.
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	var at := Vector2(100.0, 100.0)
	var emit: float = HoleArmsScript.emit_of(10.0)
	var now: float = 0.0
	for frame in 120:
		now = frame / 60.0
		arms.see(track, at, 10.0, emit, true, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.step(now, 1.0 / 60.0, HoleArmsScript.MOTES)
	var share: float = TAU / HoleArmsScript.ARMS
	var old: int = 0
	for m in HoleArmsScript.MOTES:
		var mote: Vector4 = arms.mote(track, m)
		var age: float = now - arms._born[track * HoleArmsScript.MOTES + m]
		if mote.x == INF or age < 0.3:
			continue
		old += 1
		var offset: Vector2 = Vector2(mote.x, mote.y) - at
		var spot: float = HoleArmsScript.spot_angle(0, arms._phase[track], now - age)
		var turned: float = absf(wrapf(atan2(offset.y, offset.x) - spot, -share * 0.5, share * 0.5))
		check(turned < HoleArmsScript.ARM_SPIN * TAU * age * 0.5, "a mote turns far less than its spots: %s in %s s" % [turned, age])
	check(old > 10, "with old motes to see: %d" % old)


func test_a_moving_hole_leaves_its_arms_behind_it() -> void:
	var arms := HoleArmsScript.new(2)
	var still: int = arms.open(0.0, 0.0)
	var moving: int = arms.open(0.0, 0.0)
	var emit: float = HoleArmsScript.emit_of(10.0)
	var at := Vector2(100.0, 100.0)
	var going := Vector2(100.0, 300.0)
	for frame in 150:
		going.x += 40.0 / 60.0
		arms.see(still, at, 10.0, emit, true, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.see(moving, going, 10.0, emit, true, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.step(frame / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	check(absf(_mean_x(arms, still, at)) < 4.0, "a still hole's arms all round it: %s" % _mean_x(arms, still, at))
	check(_mean_x(arms, moving, going) < -3.0, "a moving one's behind it: %s" % _mean_x(arms, moving, going))


## The mean x of track `track`'s motes from `at`.
func _mean_x(arms: HoleArmsScript, track: int, at: Vector2) -> float:
	var sum: float = 0.0
	var count: int = 0
	for m in HoleArmsScript.MOTES:
		var mote: Vector4 = arms.mote(track, m)
		if mote.x != INF:
			sum += mote.x - at.x
			count += 1
	return sum / maxf(count, 1.0)


func test_a_hole_drawn_again_where_it_was_keeps_its_speed() -> void:
	# Feel faster than the game: every other frame draws the hole where it was.
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	var at := Vector2(100.0, 100.0)
	for frame in 20:
		if frame % 2 == 0:
			at.x += 40.0 / 60.0
		arms.see(track, at, 10.0, 30.0, true, false, 0, Color.WHITE, 1.0 / 120.0)
		arms.step(frame / 120.0, 1.0 / 120.0, HoleArmsScript.MOTES)
		if frame > 2:
			check(absf(arms._speed[track].x - 40.0) < 0.5, "40 px/s every frame: %s" % arms._speed[track])


func test_one_slow_mote_never_stops_its_hole_throwing() -> void:
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	var at := Vector2(100.0, 100.0)
	arms.see(track, at, 10.0, 30.0, true, false, 0, Color.WHITE, 0.0)
	arms.step(0.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	# Its first mote held far out (as one slow to fall), its ring's next turn back at its place.
	arms._place[0] = at + Vector2(29.0, 0.0)
	arms._velocity[0] = Vector2.ZERO
	arms._ring[track] = 0
	arms.see(track, at, 10.0, 30.0, true, false, 0, Color.WHITE, 1.0 / 60.0)
	var before: int = arms._thrown[track]
	arms.step(1.0 / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	check(arms._thrown[track] > before, "it throws into the next free place")


func test_two_holes_opened_together_turn_each_its_own_way() -> void:
	var arms := HoleArmsScript.new(2)
	var first: int = arms.open(1.0, 0.0)
	var second: int = arms.open(1.0, 0.0)
	check(absf(arms._phase[first] - arms._phase[second]) > 0.01, "not in step")


func test_a_falling_mote_is_steered_in_and_drawn_in_hard_as_it_implodes() -> void:
	var offset := Vector2(20.0, 0.0)
	var free: Vector2 = HoleArmsScript.fall(offset, Vector2.ZERO, Vector2.ZERO, 10.0, 30.0, 1.0, false)
	check(free.x < 0.0 and absf(free.y) > 0.0, "in and round: %s" % free)
	var tight: Vector2 = HoleArmsScript.fall(offset, Vector2.ZERO, Vector2.ZERO, 10.0, 30.0, 1.0, true)
	check(tight.x < free.x and is_zero_approx(tight.y), "straight in and harder: %s" % tight)
	var kept: Vector2 = HoleArmsScript.fall(offset, Vector2(0.0, 50.0), Vector2.ZERO, 10.0, 30.0, 0.1, false)
	check(kept.y > 30.0, "it keeps its own speed a while: %s" % kept)
	var dragged: Vector2 = HoleArmsScript.fall(offset, Vector2.ZERO, Vector2(40.0, 0.0), 10.0, 30.0, 1.0, false)
	check(is_equal_approx(dragged.x - free.x, 40.0), "and is carried on with its hole in the end")


func test_an_imploding_hole_throws_no_more_and_its_motes_fall_in() -> void:
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	var at := Vector2(100.0, 100.0)
	var emit: float = HoleArmsScript.emit_of(10.0)
	for frame in 90:
		arms.see(track, at, 10.0, emit, true, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.step(frame / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	check(arms.alive > 0, "open, it has motes")
	var frames: int = 0
	var last: int = arms.alive
	while arms.alive > 0 and frames < 60:
		frames += 1
		arms.see(track, at, HoleLooksScript.POINT, emit, false, true, 0, Color.WHITE, 1.0 / 60.0)
		arms.step((90 + frames) / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
		check(arms.alive <= last, "none thrown: %d after %d" % [arms.alive, last])
		last = arms.alive
	check(arms.alive == 0 and frames >= 3, "all in at its point, over a few frames: %d" % frames)
	check(frames <= 39, "within its suck and freeze: %d frames" % frames)


func test_a_gone_holes_motes_fall_in_where_it_was_then_its_track_is_let_go() -> void:
	var arms := HoleArmsScript.new(1)
	var track: int = arms.open(0.0, 0.0)
	for frame in 60:
		arms.see(track, Vector2(100.0, 100.0), 10.0, HoleArmsScript.emit_of(10.0), true, false, 0, Color.WHITE, 1.0 / 60.0)
		arms.step(frame / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	var frames: int = 0
	while arms.is_open(track) and frames < 120:
		frames += 1
		arms.step((60 + frames) / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
	check(not arms.is_open(track), "let go once its last mote is in")
	check(frames > 1, "its motes fell on a while first: %d" % frames)
	check_equal(arms.open(2.0, 0.0), track, "free for the next hole")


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
	var most: int = roundi(HoleArmsScript.MOTES * low.hole_motes)
	check(holes.motes_placed > most / 2 and holes.motes_placed <= most, "a share of its motes: %d of %d" % [holes.motes_placed, most])
	_run(1, SpellLightScript.MAX_WARPS, 1.0)
	_run(1, SpellLightScript.MAX_WARPS, 1.0)
	check_equal(holes.warps_drawn, 1, "its lens again at High")


func test_no_more_lenses_than_the_light_draws() -> void:
	var count: int = SpellLightScript.MAX_WARPS + 3
	for n in count:
		_place(HOLE, Vector2(40.0 + 50.0 * n, 150.0))
	_run(90)
	check_equal(holes.warps_drawn, SpellLightScript.MAX_WARPS, "past them a hole is its art alone")
	check(holes.motes_placed > count * HoleArmsScript.MOTES / 2 and holes.motes_placed <= count * HoleArmsScript.MOTES, "every hole's motes: %d" % holes.motes_placed)


func test_nothing_is_drawn_once_it_is_gone() -> void:
	_place(HOLE, Vector2(200.0, 150.0), 1.5)
	_run(60)
	check(holes.warps_drawn == 1 and holes.motes_placed > 0, "drawn while it is open")
	_run(60)
	check_equal(holes.warps_drawn, 0, "no lens once it is gone")
	check_equal(holes.motes_placed, 0, "no motes")


func test_the_lens_shader_reaches_as_far_as_its_script() -> void:
	var text: String = WarpLensScript.SHADER.code
	check(text.contains("#define WARP_REACH %s" % str(WarpLensScript.REACH)), "warp_lens.gdshader's WARP_REACH is WarpLens.REACH")
	check(text.contains("#define WARP_REACH_LEAST %s" % str(WarpLensScript.REACH_LEAST)), "and its least")
	check_equal(SpellLightScript.MAX_WARPS, WarpLensScript.MOST, "the light holds as many circles as the lens draws")
	check(not SpellLightScript.APPLY_SHADER.code.contains("hint_screen_texture"), "the light's pass reads no screen (the owner, 2026-12-14)")


## Split, each view is a target of its own and the one copy's rect (target pixels) covers the lens in
## every view drawn, and only those counted.
func test_a_lens_copy_covers_it_in_every_view() -> void:
	var lens := WarpLensScript.new(own(Node.new()), 0)
	var left := SubViewport.new()
	left.size = Vector2i(400, 300)
	var right := SubViewport.new()
	right.size = Vector2i(400, 300)
	own(left)
	own(right)
	root.add_child(left)
	root.add_child(right)
	left.canvas_transform = Transform2D(0.0, Vector2(20.0, 30.0))
	right.canvas_transform = Transform2D(0.0, Vector2(150.0, 150.0))
	var circle := Vector4(100.0, 50.0, 10.0, 5.0)
	lens.set_circles(PackedVector4Array([circle]), 1)
	var views: Array[Viewport] = [left, right]
	var r: float = WarpLensScript.radius_of(circle)
	var box := Rect2(circle.x - r, circle.y - r, r * 2.0, r * 2.0)
	lens.follow(views, 1)
	var in_left: Rect2 = left.canvas_transform * box
	check(lens.copies[0].rect.encloses(in_left) and not lens.copies[0].rect.encloses(right.canvas_transform * box), "one view: its pixels alone (%s)" % lens.copies[0].rect)
	lens.follow(views, 2)
	check(lens.copies[0].rect.encloses(in_left) and lens.copies[0].rect.encloses(right.canvas_transform * box), "two: both views' (%s)" % lens.copies[0].rect)


func test_the_light_is_handed_the_circles_two_lists_in_turn() -> void:
	var light: SpellLightScript = own(SpellLightScript.new(0)) as SpellLightScript
	var lens: WarpLensScript = light.lens
	light.set_warps(PackedVector4Array(), 0)
	check_equal(light.warp_count, 0, "none")
	var many := PackedVector4Array()
	many.resize(SpellLightScript.MAX_WARPS + 1)
	for k in many.size():
		many[k] = Vector4(100.0 + 50.0 * k, 100.0, 10.0, 5.0)
	light.set_warps(many, many.size())
	check_equal(light.warp_count, SpellLightScript.MAX_WARPS, "never more than the lens holds")
	var views: Array[Viewport] = [root]
	var was: Transform2D = root.canvas_transform
	root.canvas_transform = Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2(-50.0, -20.0))
	lens.follow(views, 1)
	check_equal(lens.shown, SpellLightScript.MAX_WARPS, "each drawn")
	check(lens.rects[0].visible and lens.copies[0].visible, "a lens's rect and its copy shown")
	check_equal(lens.copies[0].copy_mode, BackBufferCopy.COPY_MODE_RECT, "the copy is of its rect alone")
	var r: float = WarpLensScript.radius_of(many[0])
	check(lens.rects[0].position.is_equal_approx(Vector2(100.0 - r, 100.0 - r)) and lens.rects[0].size.is_equal_approx(Vector2(r, r) * 2.0), "the rect round its circle")
	# Godot takes a copy's rect as the target's pixels, through no transform: the lens's place in the view.
	var to_pixels: Transform2D = root.get_final_transform() * root.global_canvas_transform * root.canvas_transform
	var pixels: Rect2 = (to_pixels * Rect2(100.0 - r, 100.0 - r, r * 2.0, r * 2.0)).intersection(root.get_final_transform() * root.get_visible_rect())
	check(lens.copies[0].position == Vector2.ZERO and lens.copies[0].rect.encloses(pixels) and lens.copies[0].rect.grow(-1.0).size.x < pixels.size.x, "the copy is of the rect's pixels in the view (%s, %s)" % [lens.copies[0].rect, pixels])
	check(r >= 10.0 + 10.0 * WarpLensScript.REACH, "it covers the lens and what it reads")
	check_equal((lens.rects[1].material as ShaderMaterial).get_shader_parameter(&"warp"), many[1], "each rect told its circle")
	root.canvas_transform = Transform2D(0.0, Vector2(-8000.0, -8000.0))
	lens.follow(views, 1)
	check_equal(lens.shown, 0, "a lens out of every view is not drawn")
	check(not lens.rects[0].visible and not lens.copies[0].visible, "nor copied")
	root.canvas_transform = was
	light.set_warps(many, 0)
	lens.follow(views, 1)
	check_equal(lens.shown, 0, "and none once they are gone")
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
	check_equal(HoleLooksScript.core_of(10.0, Vector2(-1.0, 0.0)), 6.0, "born at 0.6 of its size, as its art")
	check_equal(HoleLooksScript.core_of(10.0, Vector2(1.0, 1.0)), HoleLooksScript.POINT, "collapsed to its point")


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
	var shares: Array[float] = []
	for n in 30:
		_run(1)
		if holes.ends_playing() > 0:
			shares.append(HoleLooksScript.state_of(Vector2(ManagerScript.STILL_START, holes._after_left[0]), HOLE.look_open, HOLE.look_fade).y)
	check(shares.size() >= 8, "over many frames: %d" % shares.size())
	check(shares.front() < 0.3 and shares.back() == 1.0, "from its shrink's start to its point: %s" % [shares])
	for n in range(1, shares.size()):
		check(shares[n] >= shares[n - 1] and shares[n] - shares[n - 1] < 0.25, "a little a frame: %s" % [shares])
	check_equal(holes.ends_playing(), 0, "then gone")
	check(not holes._after_node.visible, "and no longer drawn")


func test_a_hole_let_go_as_it_opens_shrinks_from_the_size_it_had() -> void:
	var slot: int = _place(HOLE, Vector2(200.0, 150.0))
	# Its birth is look_open (0.4 s): a little into its opening.
	_run(roundi((HOLE.look_open + HoleLooksScript.OPEN_TIME * 0.3) * 60.0))
	var before: float = HoleLooksScript.core_of(10.0, holes._last_state[0])
	check(holes._last_state[0].x > 0.0 and holes._last_state[0].x < 1.0, "opening: %s" % holes._last_state[0])
	mgr.end_life(slot)
	_run(1)
	check_equal(holes.ends_playing(), 1, "it shrinks on where it was")
	var opened: float = HoleLooksScript.state_of(Vector2(holes._after_since[0], holes._after_left[0]), HOLE.look_open, HOLE.look_fade).x
	check(absf(opened - holes._last_state[0].x) < 0.0001 or opened < 1.0, "never first opened fully: %s" % opened)
	check(HoleLooksScript.core_of(10.0, Vector2(opened, 0.0)) <= before + 0.0001, "no bigger than it was")
	check(is_equal_approx(HoleLooksScript.since_of(0.5, 0.4), 0.4 + HoleLooksScript.OPEN_TIME * 0.5), "the clock of half open")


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
	check(shader.contains("const float OPEN_TIME = %s;" % HoleLooksScript.OPEN_TIME), "the shader opens over OPEN_TIME, as here")
	check(is_equal_approx(SpellLimits.HOLE_FREEZE, 0.15) and is_equal_approx(SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE, 0.65), "which is the freeze over the suck and freeze (change the shader's HOLD with them)")


## A step moves each falling mote by `fall` (written out in the step, for its cost; the owner's storm of
## holes, 2026-12-16): its speed is `fall`'s from where it was, and it goes on by that speed, steered and
## drawn in hard alike.
func test_a_step_falls_each_mote_as_fall_says() -> void:
	for tight: bool in [false, true]:
		var arms := HoleArmsScript.new(1)
		var track: int = arms.open(0.0, 3.0)
		var at := Vector2(100.0, 100.0)
		var emit: float = HoleArmsScript.emit_of(10.0)
		arms.see(track, at, 10.0, emit, true, false, 0, Color.WHITE, 0.0)
		for frame in 30:
			arms.step(frame / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
			arms.see(track, at + Vector2(frame, 0.0), 10.0, emit, true, false, 0, Color.WHITE, 1.0 / 60.0)
		# Seen where it was (its speed kept), throwing no more, drawn in hard or not.
		arms.see(track, at + Vector2(29.0, 0.0), 10.0, emit, false, tight, 0, Color.WHITE, 1.0 / 60.0)
		var delta: float = 1.0 / 60.0
		var steer: float = 1.0 - exp(-HoleArmsScript.STEER * delta * (HoleArmsScript.TIGHT if tight else 1.0))
		var was: Array[Vector4] = []
		for m in HoleArmsScript.MOTES:
			was.append(arms.mote(track, m))
		var place: Vector2 = arms._at[track]
		var speed: Vector2 = arms._speed[track]
		arms.step(0.5, delta, HoleArmsScript.MOTES)
		var moved: int = 0
		for m in HoleArmsScript.MOTES:
			var now: Vector4 = arms.mote(track, m)
			if was[m].x == INF or now.x == INF:
				continue
			var offset: Vector2 = Vector2(was[m].x, was[m].y) - place
			var velocity: Vector2 = HoleArmsScript.fall(offset, Vector2(was[m].z, was[m].w), speed, 10.0, emit, steer, tight)
			check_equal(Vector2(now.z, now.w), velocity, "mote %d's speed is fall's (tight %s)" % [m, tight])
			check_equal(Vector2(now.x, now.y), Vector2(was[m].x, was[m].y) + velocity * delta, "mote %d goes on by it" % m)
			moved += 1
		check(moved > 10, "motes fell (%d, tight %s)" % [moved, tight])


## Its count of motes alive is the count of its motes on, as they are thrown and fall in, and once its
## motes are cleared it has none; each mote keeps its own twinkle.
func test_a_tracks_motes_alive_are_counted_as_they_come_and_go() -> void:
	var arms := HoleArmsScript.new(2)
	var track: int = arms.open(0.0, 1.0)
	var at := Vector2(100.0, 100.0)
	var emit: float = HoleArmsScript.emit_of(10.0)
	arms.see(track, at, 10.0, emit, true, false, 0, Color.WHITE, 0.0)
	var peak: int = 0
	for frame in 240:
		arms.step(frame / 60.0, 1.0 / 60.0, HoleArmsScript.MOTES)
		arms.see(track, at, 10.0, emit, frame < 120, false, 0, Color.WHITE, 1.0 / 60.0)
		var on: int = 0
		for m in HoleArmsScript.MOTES:
			on += 1 if arms.mote(track, m).x != INF else 0
		check_equal(arms.alive_of(track), on, "frame %d: its count is its motes on" % frame)
		peak = maxi(peak, on)
		if frame == 60:
			_check_twinkles(arms, track)
	check(peak > HoleArmsScript.MOTES / 2, "it held about its motes: %d" % peak)
	arms.clear_motes()
	check_equal(arms.alive_of(track), 0, "cleared, none")
	check_equal(arms.alive, 0, "and none of every track")


## Each mote on in `track` of `arms` twinkles by its own seed (`_hash` of its ring place and its track's
## turn), kept as a float of 32 bits, as a draw's row keeps it.
func _check_twinkles(arms: HoleArmsScript, track: int) -> void:
	var twinkled: int = 0
	for m in HoleArmsScript.MOTES:
		var i: int = track * HoleArmsScript.MOTES + m
		if arms._on[i] == 1:
			var twinkle: float = PackedFloat32Array([HoleArmsScript._hash(float(m), arms._phase[track], 3.0)])[0]
			check_equal(arms._twinkle[i], twinkle, "mote %d twinkles its own way" % m)
			twinkled += 1
	check(twinkled > 0, "motes were on to twinkle")


## The arms' shared budget (the owner, 2026-12-17: "Shared budget"; one hole looks the same): up to
## SHARED_HOLES holes each throw all their motes, more share SHARED_MOST between them evenly.
func test_many_holes_share_their_arms_motes() -> void:
	var many: int = HoleArmsScript.MOTES
	for holes in range(1, HoleArmsScript.SHARED_HOLES + 1):
		check_equal(HoleArmsScript.share_of(many, holes), many, "%d holes: each its own" % holes)
	for holes in range(HoleArmsScript.SHARED_HOLES + 1, 33):
		var each: int = HoleArmsScript.share_of(many, holes)
		check(each < many and each > 0, "%d holes: each fewer (%d)" % [holes, each])
		check(each * holes <= HoleArmsScript.SHARED_MOST, "%d holes: %d together, within the budget" % [holes, each * holes])
	check_equal(HoleArmsScript.share_of(many / 2, 16), many / 4, "the Effects row's share, shared out too")


## Sixteen holes drawn at once throw no more motes together than the shared budget.
func test_a_storm_of_holes_draws_its_budget_of_arm_motes() -> void:
	for n in 16:
		_place(HOLE, Vector2(40.0 + 36.0 * n, 180.0 + 30.0 * float(n % 3)))
	_run(90)
	check(holes.motes_placed > 0, "arms drawn")
	check(holes.motes_placed <= HoleArmsScript.SHARED_MOST + HoleArmsScript.MOTES, "within the shared budget: %d" % holes.motes_placed)
