extends "res://tests/support/suite.gd"
## The spells' light on the world (gameplay/feel/spell_glow.gd, glow_field.gd; the owner, 2026-12-26): a light
## comes, goes and gives way softly, the sum is capped, "Flashes" off holds it still, and the native kernel
## (`LightKernel.glow_follow`, `glow_rows`, `glow_field`) does what the GDScript does, to the byte.

const GlowScript := preload("res://gameplay/feel/spell_glow.gd")
const FieldScript := preload("res://gameplay/feel/glow_field.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const NativeScript := preload("res://core/native/native.gd")
const WorldGlowScript := preload("res://gameplay/feel/world_glow.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")

const FRAME: float = 1.0 / 60.0
const COLUMNS: Array[StringName] = [&"source", &"id", &"index", &"held", &"at", &"end", &"way", &"strength", &"most", &"reach", &"pop", &"age", &"seconds", &"kind", &"colour", &"gain", &"gain_to", &"hall", &"hall_to", &"rows", &"taken"]
const VIEW: PackedVector4Array = [Vector4(0.0, 0.0, 640.0, 360.0)]
const TWO: PackedVector4Array = [Vector4(0.0, 0.0, 320.0, 360.0), Vector4(500.0, 100.0, 1220.0, 460.0)]


## One shot at `at` (or none: `there` false) followed and written a frame on.
static func _shoot(glow: GlowScript, at: Vector2, there: bool = true, size: float = 4.0, kind: int = GlowScript.PLAIN, now: float = 1.0) -> void:
	var places := PackedVector2Array([at])
	glow.begin()
	glow.follow(GlowScript.SHOT, PackedInt64Array([7]), places, places, PackedByteArray([1 if there else 0]), PackedFloat32Array([size]), 1, 1.0, VIEW, FRAME)
	for b in glow.begun_count:
		var slot: int = glow.begun[b]
		glow.colour[slot] = Color(1.0, 0.5, 0.2)
		glow.kind[slot] = kind
		glow.gain[slot] = 1.0
		glow.gain_to[slot] = 1.0
	glow.write(now, FRAME)


static func _strength(glow: GlowScript) -> float:
	var sum: float = 0.0
	for k in glow.count:
		sum += glow.rows[k * GlowScript.ROW + GlowScript.R_STRENGTH]
	return sum


func test_a_light_comes_and_goes_softly() -> void:
	var glow := GlowScript.new()
	var last: float = 0.0
	var most: float = 0.0
	for frame in 90:
		_shoot(glow, Vector2(100.0 + float(frame) * 3.0, 100.0), frame < 40)
		var now: float = _strength(glow)
		check(absf(now - last) < 0.27, "frame %d: %s after %s is no jump" % [frame, now, last])
		most = maxf(most, now)
		last = now
	check(most > 0.7, "it lit (%s)" % most)
	check_equal(glow.count, 0, "and is out")
	check_equal(glow.source[0], GlowScript.NONE, "its slot is free again")


func test_a_small_shot_is_weak_and_a_blast_strongest() -> void:
	var small := GlowScript.new()
	var large := GlowScript.new()
	for frame in 20:
		_shoot(small, Vector2(100.0, 100.0), true, 1.5)
		_shoot(large, Vector2(100.0, 100.0), true, 9.0)
	check(_strength(small) < _strength(large) * 0.6, "a small shot gives less")
	var blast := GlowScript.new()
	blast.burst(Vector2(100.0, 100.0), 60.0, 1.0, 0.4, Color(1.0, 0.5, 0.2))
	var most: float = 0.0
	for frame in 30:
		blast.write(0.0, FRAME)
		most = maxf(most, _strength(blast))
	check(most > _strength(large), "a blast gives more")
	check_equal(blast.count, 0, "and is over")


func test_flashes_off_holds_every_light_still() -> void:
	for kind in [GlowScript.FIRE, GlowScript.LIGHTNING]:
		var glow := GlowScript.new()
		glow.flashes = false
		var last: float = -1.0
		for frame in 60:
			_shoot(glow, Vector2(100.0, 100.0), true, 4.0, kind, float(frame) * FRAME)
			if frame > 20:
				check(last < 0.0 or is_equal_approx(_strength(glow), last), "kind %d holds still" % kind)
				last = _strength(glow)
		_shoot(glow, Vector2(100.0, 100.0), false, 4.0, kind)
		check(_strength(glow) < last, "and does not flare as it ends")


## With every slot taken a stronger light still comes, once the least one has gone out for it.
func test_a_strong_light_takes_a_weak_ones_place_softly() -> void:
	var glow := GlowScript.new()
	var ids := PackedInt64Array()
	var places := PackedVector2Array()
	var sizes := PackedFloat32Array()
	for k in GlowScript.MOVING + 1:
		ids.append(k + 1)
		places.append(Vector2(20.0 + float(k % 10) * 5.0, 20.0 + float(k / 10) * 5.0))
		sizes.append(1.5)
	places[GlowScript.MOVING] = Vector2(320.0, 180.0)
	sizes[GlowScript.MOVING] = 9.0
	var none := PackedByteArray()
	var held: bool = false
	for frame in 90:
		glow.begin()
		glow.follow(GlowScript.SHOT, ids, places, places, none, sizes, GlowScript.MOVING if frame < 30 else GlowScript.MOVING + 1, 1.0, VIEW, FRAME)
		glow.write(1.0, FRAME)
		check(glow.count <= GlowScript.MOVING, "never more than there is room for")
		held = held or glow.id.has(GlowScript.MOVING + 1)
	check(held, "the strong one is lit")


func test_the_sum_is_capped() -> void:
	var field := FieldScript.new()
	var glow := GlowScript.new()
	for k in 14:
		glow.burst(Vector2(300.0 + float(k) * 30.0, 180.0), 300.0, 4.0, 1.0, Color(1.0, 0.6, 0.6, 1.0))
	for frame in 6:
		glow.write(1.0, FRAME)
	field.fit(VIEW)
	field.work(glow.rows, glow.count)
	var top: int = 0
	for at in range(0, FieldScript.SLOT_WIDTH * FieldScript.SLOT_HEIGHT * 4, 4):
		top = maxi(top, field.bytes[at])
	check(top > 200 and top <= 255, "many lights bend to one's (%d)" % top)
	check(field.lit, "lit")
	field.work(glow.rows, 0)
	check(not field.lit, "none: the shaders are told so")


func test_a_worker_thread_makes_the_same_picture() -> void:
	var jobs := FeelJobsScript.new()
	jobs.threaded = true
	var beside := FieldScript.new()
	var here := FieldScript.new()
	var glow := GlowScript.new()
	for frame in 12:
		_shoot(glow, Vector2(100.0 + 20.0 * frame, 100.0))
		here.fit(TWO)
		here.work(glow.rows, glow.count, 1.0)
		beside.fit(TWO)
		beside.begin(glow.rows, glow.count, 1.0, jobs)
		beside.finish()
		check_equal(beside.bytes, here.bytes, "frame %d" % frame)
	beside.begin(glow.rows, glow.count, 1.0, jobs)
	beside.dark()
	check(not beside.lit, "let go with a picture on its way")
	beside.finish()
	check(not beside.lit, "and dark still once it is done")


## Every worker of the pool at long work until `gate` is opened (or, so that a frame that waits fails and does not
## stand for ever, for two seconds); its tasks.
static func _fill_pool(gate: Array[bool]) -> PackedInt64Array:
	var work := func() -> void:
		var until: int = Time.get_ticks_msec() + 2000
		while not gate[0] and Time.get_ticks_msec() < until:
			OS.delay_msec(1)
	var tasks := PackedInt64Array()
	for n in OS.get_processor_count() * 2 + 4:
		tasks.append(WorkerThreadPool.add_task(work, true, "long work"))
	return tasks


static func _open(gate: Array[bool], tasks: PackedInt64Array) -> void:
	gate[0] = true
	for task in tasks:
		WorkerThreadPool.wait_for_task_completion(task)


## The web's few workers may all be at long work: a frame once stood until its light was made (2026-12-26).
func test_no_frame_waits_for_a_full_pool() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	glow.jobs = FeelJobsScript.new()
	glow.jobs.threaded = true
	var seen := ViewBoxesScript.new()
	seen.add(Rect2(0.0, 0.0, 640.0, 360.0))
	var near := NearBodiesScript.new()
	glow.flash(Vector2(100.0, 100.0), 80.0, 1.0, 5.0, Color(1.0, 0.5, 0.2), 0, 0)
	for frame in 10:
		glow.step(float(frame) * FRAME, FRAME, null, null, near, seen)
		glow.field.finish()
	check(glow.field.lit, "a hit lights the world")
	# A hash: the kernel writes in place, into a copy that still shares the bytes too.
	var before: int = hash(glow.field.bytes)
	var age: float = glow.lights.age[_burst(glow.lights)]
	var gate: Array[bool] = [false]
	var tasks: PackedInt64Array = _fill_pool(gate)
	for frame in 40:
		glow.step(1.0 + float(frame) * FRAME, FRAME, null, null, near, seen)
		glow.hand_over()
		check(glow.field.busy(), "no worker is free, and the frame goes on")
	_open(gate, tasks)
	while glow.field.busy():
		OS.delay_msec(1)
	glow.step(2.0, FRAME, null, null, near, seen)
	check(glow.lights.age[_burst(glow.lights)] - age <= FRAME * 2.0 + WorldGlowScript.LATE_MOST + 0.001, "a hit's light does not run out unseen meanwhile")
	# The step handed over the late one: the frame's one upload is spent, so the one just begun is the next frame's.
	while glow.field.busy():
		OS.delay_msec(1)
	glow.hand_over()
	check(glow.field.begun(), "one picture a frame")
	glow.hand_over()
	check(not glow.field.begun(), "and the next one after it")
	check(hash(glow.field.bytes) != before, "a new picture once there is a worker")
	glow.let_go()


static func _burst(lights: GlowScript) -> int:
	return lights.source.find(GlowScript.BURST)


func test_a_new_world_shows_nothing_of_the_last_ones_light_and_waits_for_no_worker() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	glow.jobs = FeelJobsScript.new()
	glow.jobs.threaded = true
	var seen := ViewBoxesScript.new()
	seen.add(Rect2(0.0, 0.0, 640.0, 360.0))
	var near := NearBodiesScript.new()
	glow.flash(Vector2(100.0, 100.0), 80.0, 1.0, 5.0, Color(1.0, 0.5, 0.2), 0, 0)
	glow.step(0.0, FRAME, null, null, near, seen)
	glow.field.finish()
	var gate: Array[bool] = [false]
	var tasks: PackedInt64Array = _fill_pool(gate)
	glow.step(FRAME, FRAME, null, null, near, seen)
	glow.new_world()
	check(glow.field.busy(), "nothing is waited for")
	check_equal(glow.field._keys[0], Vector4.ZERO, "dark at once")
	_open(gate, tasks)
	glow.field.finish()
	check_equal(glow.field._keys[0], Vector4.ZERO, "and still, with the late picture done")
	glow.let_go()


func test_a_views_slot_lies_on_the_worlds_grid_and_holds_its_box() -> void:
	var field := FieldScript.new()
	field.fit(TWO)
	for k in 2:
		var corner: Vector2 = field.corners[k]
		check_equal(corner, (corner / field.cell).round() * field.cell, "on the grid")
		var end: Vector2 = corner + Vector2(FieldScript.SLOT_WIDTH, FieldScript.SLOT_HEIGHT) * field.cell
		check(corner.x < TWO[k].x and corner.y < TWO[k].y and end.x > TWO[k].z and end.y > TWO[k].w, "round its box")
	field.fit(PackedVector4Array([Vector4(0.0, 0.0, 2000.0, 1200.0)]))
	check(field.cell > FieldScript.CELL, "a view that shows more has larger cells")


## Seeded lists of shots that come, move, jump and end, bursts and a beam, over `frames` frames.
static func _play(glow: GlowScript, field: FieldScript, frames: int, flashes: bool, told: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	glow.flashes = flashes
	const SHOTS: int = 90
	var ids := PackedInt64Array()
	var places := PackedVector2Array()
	var was := PackedVector2Array()
	var alive := PackedByteArray()
	var sizes := PackedFloat32Array()
	for k in SHOTS:
		ids.append(k)
		places.append(Vector2(rng.randf_range(-100.0, 1300.0), rng.randf_range(-80.0, 520.0)))
		alive.append(1 if rng.randf() < 0.7 else 0)
		sizes.append(rng.randf_range(0.5, 11.0))
	was = places.duplicate()
	var none := PackedByteArray()
	for frame in frames:
		for k in SHOTS:
			was[k] = places[k]
			places[k] += Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0))
			if rng.randf() < 0.01:
				places[k] += Vector2(200.0, 0.0)
			if rng.randf() < 0.03:
				alive[k] = 1 - alive[k]
				ids[k] += 1000
		var delta: float = rng.randf_range(0.004, 0.05)
		glow.begin()
		for list in 2:
			var from: int = [GlowScript.SHOT, GlowScript.SAW][list]
			var of: int = SHOTS if list == 0 else 5 + frame % 4
			glow.follow(from, ids, places, was, alive if list == 0 else none, sizes, of, 0.37, TWO, delta)
			for b in glow.begun_count:
				var slot: int = glow.begun[b]
				glow.colour[slot] = Color(rng.randf(), rng.randf(), rng.randf())
				glow.kind[slot] = rng.randi_range(0, 3)
				glow.gain[slot] = rng.randf_range(0.3, 3.5)
				glow.gain_to[slot] = rng.randf_range(0.3, 3.5)
				glow.hall_to[slot] = float(rng.randi_range(0, 1))
		var beam: int = glow.hold(GlowScript.BEAM, 5)
		if beam >= 0:
			glow.at[beam] = Vector2(40.0, 60.0 + float(frame))
			glow.end[beam] = Vector2(260.0, 200.0)
			glow.most[beam] = 0.75
			glow.reach[beam] = 56.0
		if rng.randf() < 0.3:
			glow.burst(Vector2(rng.randf_range(0.0, 1200.0), rng.randf_range(0.0, 460.0)), rng.randf_range(20.0, 120.0), rng.randf_range(0.2, 1.4), rng.randf_range(0.1, 0.8), Color(rng.randf(), rng.randf(), rng.randf()))
		glow.write(float(frame) * 0.0173, delta)
		if frame % 12 == 11:
			field.fit(TWO)
			field.work(glow.rows, glow.count)
		told.call(frame)


func test_a_fight_full_of_blasts_cuts_none_off() -> void:
	var glow := GlowScript.new()
	glow.flashes = false
	var last: float = 0.0
	for frame in 60:
		# One a frame, each far from the others: soon more than there is room for.
		glow.burst(Vector2(100.0 * frame, 0.0), 60.0, 1.0, 0.5, Color(1.0, 0.5, 0.2))
		glow.write(1.0, FRAME)
		var least: float = INF
		for k in glow.count:
			least = minf(least, glow.rows[k * GlowScript.ROW + GlowScript.R_STRENGTH])
		check(_strength(glow) > last - 1.6 * 0.25 * GlowScript.BURST_STRENGTH, "frame %d: %s after %s" % [frame, _strength(glow), last])
		last = _strength(glow)


func test_a_blast_lit_again_does_not_jump() -> void:
	var glow := GlowScript.new()
	for frame in 12:
		if frame == 0:
			glow.burst(Vector2.ZERO, 60.0, 1.0, 0.5, Color(1.0, 0.5, 0.2))
		glow.write(1.0, FRAME)
	var before: float = glow.rows[GlowScript.R_STRENGTH]
	var slot: int = glow.burst(Vector2(4.0, 0.0), 60.0, 0.5, 0.5, Color(1.0, 0.5, 0.2))
	check_equal(slot, GlowScript.MOVING, "a like one near is the same light")
	glow.write(1.0, 0.0001)
	check(absf(glow.rows[GlowScript.R_STRENGTH] - before) < 0.02, "as bright as it was (%s, %s)" % [glow.rows[GlowScript.R_STRENGTH], before])
	check(glow.burst(Vector2(4.0, 0.0), 60.0, 4.0, 0.5, Color(1.0, 0.5, 0.2)) != slot, "a much brighter one is its own, and rises softly")


func test_a_view_at_the_edge_of_a_cell_size_does_not_flicker() -> void:
	var field := FieldScript.new()
	field.fit(PackedVector4Array([Vector4(0.0, 0.0, 833.0, 400.0)]))
	check_equal(field.cell, FieldScript.CELL * 2.0, "just too wide")
	field.fit(PackedVector4Array([Vector4(0.0, 0.0, 831.0, 400.0)]))
	check_equal(field.cell, FieldScript.CELL * 2.0, "just not: it stays")
	field.fit(PackedVector4Array([Vector4(0.0, 0.0, 700.0, 400.0)]))
	check_equal(field.cell, FieldScript.CELL, "well within: fine again")


## Three lamps' rows.
static func _lamps() -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	rows.resize(3 * GlowScript.ROW)
	for k in 3:
		var i: int = k * GlowScript.ROW
		rows[i] = 60.0 + 210.0 * k
		rows[i + 1] = 90.0 + 33.0 * k
		rows[i + GlowScript.R_END] = rows[i]
		rows[i + GlowScript.R_END + 1] = rows[i + 1]
		rows[i + GlowScript.R_COLOUR] = 1.0
		rows[i + GlowScript.R_COLOUR + 1] = 0.7
		rows[i + GlowScript.R_STRENGTH] = 0.4
		rows[i + GlowScript.R_REACH] = 70.0
		rows[i + GlowScript.R_GAIN] = 1.3
	return rows


func test_a_lamp_that_stands_costs_nothing_a_frame() -> void:
	var field := FieldScript.new()
	field.fit(VIEW)
	field.hold_still(_lamps(), 3)
	var none := PackedFloat32Array()
	field.work(none, 0)
	check(field.lit, "the lamps light")
	check_equal(field.still_summed, 1, "summed once")
	var lit: PackedByteArray = field.bytes.duplicate()
	field.bytes.fill(9)
	for frame in 5:
		field.fit(VIEW)
		field.work(none, 0)
	check_equal(field.still_summed, 1, "and not again")
	check_equal(field.bytes[0], 9, "nor is the picture worked out")
	field.fit(PackedVector4Array([Vector4(16.0, 0.0, 656.0, 360.0)]))
	field.work(none, 0)
	check_equal(field.still_summed, 2, "the view moved to another cell")
	field.fit(VIEW)
	var glow := GlowScript.new()
	_shoot(glow, Vector2(300.0, 100.0))
	field.work(glow.rows, glow.count)
	check(field.bytes != lit, "a shot adds to them")
	field.work(none, 0)
	check_equal(field.bytes, lit, "gone, only they are left")
	field.hold_still(none, 0)
	field.work(none, 0)
	check(not field.lit, "none held: dark")


func test_the_native_kernel_lights_as_the_gdscript_to_the_byte() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "the native module is loaded")
		return
	for flashes: bool in [true, false]:
		var seen: Array[Dictionary] = [{}, {}]
		for native in 2:
			var glow := GlowScript.new()
			var field := FieldScript.new()
			check_equal(glow.use_native(native == 1), native == 1, "the lights' kernel knows the script")
			check_equal(field.use_native(native == 1), native == 1, "the field's kernel knows the script")
			var into: Dictionary = seen[native]
			_play(glow, field, 60, flashes, func(frame: int) -> void:
				var all: Array = [glow.count, glow.begun_count]
				for column: StringName in COLUMNS:
					var values: Variant = glow.get(column)
					all.append(values.to_byte_array().hex_encode() if not values is PackedByteArray else values.hex_encode())
				if frame == 30:
					field.hold_still(_lamps(), 3)
				all.append(field.bytes.hex_encode() if frame % 12 == 11 else "")
				into[frame] = all)
		for frame: int in seen[0]:
			for part in seen[0][frame].size():
				if seen[0][frame][part] != seen[1][frame][part]:
					check(false, "frame %d: %s differs" % [frame, COLUMNS[part - 2] if part >= 2 and part - 2 < COLUMNS.size() else str(part)])
					return
	check(true, "the same")


## A fence lights the floor in its ends' colours, takes no light from a shot, and one that stands keeps its light
## however many come before it with no room left for theirs.
func test_fences_light_the_floor_from_the_room_that_is_left() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	var view := SpellsView.new()
	view.detached = true
	glow.spells = view
	glow._boxes.append(Vector4(0.0, 0.0, 640.0, 360.0))
	var fences: FenceView = view.fences()
	fences.hold(2)
	_fence_at(fences, 0, 7, Vector2(100.0, 100.0))
	fences.arcs = 1
	glow.lights.begin()
	glow._follow_fences(1.0)
	var beams: int = _count(glow.lights, GlowScript.BEAM)
	check_equal(beams, 2, "a light a half")
	var free: int = GlowScript.MOVING - beams
	for n in free:
		check(glow.lights.hold(GlowScript.SHOT, n) >= 0, "a shot's light")
	# An older one comes before it, and there is no room for it.
	_fence_at(fences, 0, 3, Vector2(100.0, 200.0))
	_fence_at(fences, 1, 7, Vector2(100.0, 100.0))
	fences.arcs = 2
	glow.lights.begin()
	for n in free:
		glow.lights.hold(GlowScript.SHOT, n)
	glow._follow_fences(1.0)
	check_equal(_count(glow.lights, GlowScript.SHOT), free, "the shots keep theirs")
	var held: int = 0
	for k in GlowScript.MOVING:
		if glow.lights.source[k] == GlowScript.BEAM and glow.lights.held[k] == 1:
			held += 1
	check_equal(held, 2, "and the fence that stood its own")
	glow.let_go()


static func _count(lights: GlowScript, from: int) -> int:
	var found: int = 0
	for k in GlowScript.MOVING:
		if lights.source[k] == from:
			found += 1
	return found


static func _fence_at(view: FenceView, n: int, seq: int, at: Vector2) -> void:
	view.a_seq[n] = seq
	view.b_seq[n] = seq + 1
	view.a_was[n] = at
	view.a_at[n] = at
	view.b_was[n] = at + Vector2(80.0, 0.0)
	view.b_at[n] = at + Vector2(80.0, 0.0)
	view.age[n] = 1.0
	view.a_core[n] = Color.WHITE
	view.b_core[n] = Color.WHITE
