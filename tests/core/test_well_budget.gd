extends "res://tests/support/suite.gd"
## What wells cost (docs/milestones/black-hole-carrier.md, "The cost at scale"): the well pass
## (`ProjectileManager._pass_wells`, natively `ShotKernel.well_pass`) over SHOTS shots in flight
## against SpellLimits.WELLS_MOST wells, each step. Each step lists every shot at most once, only shots
## that came into a core, and natively within WELL_BUDGET_REFERENCES native references a step (the
## GDScript fallback's time is printed, not held). The whole step with the wells open is printed
## beside the same storm with none (`BUDGET:` lines, for the PR), and with no well open the pass is
## never run.
##
## Real time is read here, in a test, never in the game.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")
const WallClock := preload("res://tests/support/wall_clock.gd")

const SHOTS: int = 4096
const DT: float = 1.0 / 60.0
const STEPS: int = 30
## A storm of split beams (#972: a beam split four times is 81).
const BEAMS: int = 81
## In native references (tests/support/wall_clock.gd), so it holds on any machine and beside other
## tests. The native pass measured 0.079 to 0.083 of its reference, 570 to 600 us a step (4096
## shots, 16 wells: most shots are in some well's reach, each turn a DMath atan2 and sincos), under
## the shared bench lock on a 4-core container, 2026-12-03 (see the BUDGET lines); this is that times
## the usual slack of 1.5 (tests/README.md).
const WELL_BUDGET_REFERENCES: float = 0.12


## A manager with SHOTS straight shots flying every way over a screen and, with `wells`, the most
## wells open on it.
func _manager(native: bool, wells: bool) -> ManagerScript:
	var m := ManagerScript.new()
	m.native = native
	m.set_cap(SHOTS)
	m.set_bounds(Rect2(-2000.0, -2000.0, 4000.0, 4000.0))
	root.add_child(m)
	m.set_native_threads(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	if wells:
		for n in SpellLimits.WELLS_MOST:
			var row: int = m.open_well(Vector2(rng.randf_range(0.0, 640.0), rng.randf_range(0.0, 360.0)), 10.0, 72.0, 5.0, 5.0 / 6.0)
			check(row >= 0, "well %d opens" % n)
		check_equal(m.open_well(Vector2.ZERO, 10.0, 72.0, 5.0, 1.0), -1, "no well past the most")
	for n in SHOTS:
		m.spawn(0, Vector2(rng.randf_range(0.0, 640.0), rng.randf_range(0.0, 360.0)), Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 600.0), 30.0, 3.0, ManagerScript.LAYER_ENEMY)
	return m


## Steps STEPS times checking each step's list (and swallowing it, as a hole does), then times the
## well pass alone against `reference`.
func _well_cost(m: ManagerScript, reference: Callable) -> WallClock.Timed:
	var eaten: int = 0
	for step in STEPS:
		m.step(DT)
		var seen := {}
		for n in m.wells_eaten():
			var slot: int = m.eaten_shot(n)
			check(not seen.has(slot), "step %d: shot %d listed once" % [step, slot])
			seen[slot] = true
			var centre: Vector2 = m.well_position(m.eaten_by(n))
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(centre, m.get_prev_of(slot), m.get_position_of(slot))
			check(near.distance_to(centre) <= 10.01, "step %d: shot %d came into well %d's core" % [step, slot, m.eaten_by(n)])
		eaten += m.wells_eaten()
		for n in m.wells_eaten():
			m.swallow(m.eaten_shot(n))
	check(eaten > STEPS, "shots were eaten (%d)" % eaten)
	var kernel: Object = m._kernel
	if kernel != null:
		return WallClock.against(func() -> void: kernel.call(&"well_pass", m, DT), reference, STEPS)
	return WallClock.against(func() -> void: m._pass_wells(DT), reference, STEPS)


func test_the_well_pass_is_within_its_budget() -> void:
	var gd: ManagerScript = _manager(false, true)
	var gd_cost: WallClock.Timed = _well_cost(gd, WallClock.gdscript_reference)
	print("BUDGET: well pass, GDScript, %d shots, %d wells: %d us a step" % [SHOTS, SpellLimits.WELLS_MOST, gd_cost.work_usec])
	gd.free()
	if not NativeScript.loaded():
		print("NOTE: the native module is not built; its budget is not held")
		return
	var native: ManagerScript = _manager(true, true)
	check(native.is_native(), "the kernel runs it")
	var native_cost: WallClock.Timed = _well_cost(native, WallClock.native_reference)
	print("BUDGET: well pass, native, %d shots, %d wells: %d us a step (%.3f native references)" % [SHOTS, SpellLimits.WELLS_MOST, native_cost.work_usec, native_cost.multiple])
	check(native_cost.multiple <= WELL_BUDGET_REFERENCES, "the native pass within %.2f native references (%.3f)" % [WELL_BUDGET_REFERENCES, native_cost.multiple])
	native.free()


## The whole step of the storm with no well and with the most, natively and in GDScript: printed for
## the PR (what holes add to a shot storm), not held.
func test_the_storms_step_with_and_without_wells() -> void:
	var sides: Array[bool] = [false]
	if NativeScript.loaded():
		sides.append(true)
	for native: bool in sides:
		var took: Array[int] = []
		for wells: bool in [false, true]:
			var m: ManagerScript = _manager(native, wells)
			# Warmed up, then the fastest of several steps (the shots fly on, so each step is new work).
			for step in 5:
				m.step(DT)
			took.append(WallClock.fastest_usec(func() -> void: m.step(DT), STEPS))
			m.free()
		print("BUDGET: a step of %d shots, %s: %d us with no well, %d us with %d wells" % [SHOTS, "native" if native else "GDScript", took[0], took[1], SpellLimits.WELLS_MOST])


## A beam storm's rays walked together between their hits (`ProjectileRays.ray_walks`, natively
## `ShotKernel.ray_walks`): BEAMS rays fanned over the screen, with no well and with the most, each ray
## stopping at the first core it comes into (H5): printed for the PR (what holes add to a beam storm),
## not held. The holes stop rays short, so with them a walk has less to search for targets.
func test_a_beam_storms_walk_with_and_without_wells() -> void:
	var sides: Array[bool] = [false]
	if NativeScript.loaded():
		sides.append(true)
	var rays: int = BEAMS
	var actors := PackedInt32Array()
	var points := PackedVector2Array()
	var offsets := PackedInt32Array()
	var counts := PackedInt32Array()
	var lengths := PackedFloat64Array()
	var pierces := PackedInt32Array()
	var widths := PackedFloat64Array()
	var ghosts := PackedByteArray()
	var sources: Array[Node] = []
	for n in rays:
		var from: Vector2 = Vector2(float(n % 9) * 70.0, float(n / 9) * 40.0)
		actors.append(0)
		points.append(from)
		points.append(from + Vector2.from_angle(float(n) * 0.37) * 400.0)
		offsets.append(n * 2)
		counts.append(2)
		lengths.append(400.0)
		pierces.append(0)
		widths.append(3.0)
		ghosts.append(0)
		sources.append(null)
	var got := PackedFloat64Array()
	var ends := PackedVector2Array()
	var headings := PackedVector2Array()
	got.resize(rays)
	ends.resize(rays)
	headings.resize(rays)
	for native: bool in sides:
		var took: Array[int] = []
		var walked: Array[float] = []
		for wells: bool in [false, true]:
			var m: ManagerScript = _manager(native, wells)
			var imps: Array[Node2D] = []
			for n in 40:
				var imp: Node2D = own(Node2D.new()) as Node2D
				root.add_child(imp)
				imp.global_position = Vector2(float(n % 8) * 80.0 + 20.0, float(n / 8) * 70.0 + 10.0)
				m.add_target(imp, 10.0)
				imps.append(imp)
			m.nearest_target(Vector2.ZERO, 1.0, ManagerScript.ACTOR_LAYERS)
			var walk := func() -> void: m.ray_walks(rays, actors, points, offsets, counts, lengths, pierces, widths, ghosts, sources, ManagerScript.LAYER_ENEMY, got, ends, headings)
			walk.call()
			var sum: float = 0.0
			for n in rays:
				sum += got[n]
			walked.append(sum)
			took.append(WallClock.fastest_usec(walk, STEPS))
			m.free()
		check(walked[1] < walked[0], "the holes stop rays short (%.0f against %.0f pixels)" % [walked[1], walked[0]])
		print("BUDGET: %d beams' rays walked together, %s: %d us with no well, %d us with %d wells" % [rays, "native" if native else "GDScript", took[0], took[1], SpellLimits.WELLS_MOST])


func test_no_well_costs_nothing() -> void:
	var m: ManagerScript = _manager(true, false)
	m.step(DT)
	check_equal(m.well_count(), 0, "no well open")
	check_equal(m.wells_eaten(), 0, "with no well the pass lists nothing and runs no loop")
	var velocity: Vector2 = m.get_velocity_of(0)
	m.step(DT)
	check_equal(m.get_velocity_of(0), velocity, "and turns nothing")
	m.free()
