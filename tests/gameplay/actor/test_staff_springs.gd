extends "res://tests/support/suite.gd"
## The living staffs' springs (`StaffSprings`): the native module's `BodyKernel.staff_step` and
## `staff_swing` leave the bytes their twins `gd_step` and `gd_swing` leave, for every manner, through
## walks, wind-ups, casts, hits, broken wind-ups, dazes and long steps; and a look's parts swing in one call.

const MANNERS: String = "res://content/enemies/manners/"
const STEPS: int = 900
const PARTS: int = 5
## A frame's lengths: mostly those of play, now and then a late one, or one longer than a part catches up.
const DELTAS: Array[float] = [1.0 / 120.0, 1.0 / 120.0, 1.0 / 60.0, 1.0 / 60.0, 1.0 / 60.0, 1.0 / 60.0, 1.0 / 30.0, 1.0 / 30.0, 0.09, 0.25]


func after_each() -> void:
	StaffSprings.native = true


## (Without the module there is only the twin to run: nothing to compare.)
func _has_kernel() -> bool:
	StaffSprings.native = true
	return StaffSprings.kernel() != null


func _manners() -> Array[StaffManner]:
	var made: Array[StaffManner] = []
	for file in DirAccess.get_files_at(MANNERS):
		if file.trim_suffix(".remap").ends_with(".tres"):
			made.append(load(MANNERS + file.trim_suffix(".remap")) as StaffManner)
	return made


## One run of a body and its loose parts, the same for the same seed: every byte of their rows and every
## part's turn, a step after the other.
func _run(manner: StaffManner, planted: bool, with_module: bool) -> Array[PackedByteArray]:
	StaffSprings.native = with_module
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var motion := StaffMotion.new(manner)
	motion.time = 3.7
	var springs := StaffSprings.new()
	var parts: Array[StaffPart] = []
	for n in PARTS:
		var part := own(StaffPart.new()) as StaffPart
		part.hang = rng.randf_range(0.0, 1.5)
		part.whip = rng.randf_range(0.0, 14.0)
		part.opens = 30.0 * float(n % 2)
		part.opens_from_aim = n % 3 == 1
		part.snap = rng.randf_range(0.0, 500.0)
		part.flinch = rng.randf_range(0.0, 500.0)
		part.flutter = 6.0 * float(n % 2)
		part.phase = 0.2 * float(n)
		part.rotation = rng.randf_range(-1.0, 1.0)
		part.take_rest()
		part.swing_in(springs)
		springs.rows[n * StaffSprings.Part.SIZE + StaffSprings.Part.ODD] = float(n & 1)
		springs.rows[n * StaffSprings.Part.SIZE + StaffSprings.Part.ALWAYS] = 1.0 if n == 4 else 0.0
		parts.append(part)
	var said: Array[PackedByteArray] = []
	var progress: float = -1.0
	var velocity := Vector2.ZERO
	var aim := Vector2.RIGHT
	for step in STEPS:
		var delta: float = DELTAS[rng.randi_range(0, DELTAS.size() - 1)]
		if rng.randf() < 0.05:
			velocity = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 260.0) if rng.randf() < 0.7 else Vector2.ZERO
			aim = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.9 else Vector2.DOWN
		if progress < 0.0:
			progress = 0.0 if rng.randf() < 0.04 else -1.0
		else:
			progress += delta * 1.4
			if rng.randf() < 0.02:
				# Broken by a hit.
				motion.struck(aim)
				progress = -1.0
			elif progress > 1.0:
				motion.release(aim)
				progress = -1.0
		if rng.randf() < 0.03:
			motion.struck(Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.8 else Vector2.ZERO)
		if step == 40:
			motion.land()
		motion.step(delta, velocity, aim, progress, step % 300 > 250, step % 200 > 60, planted, step < 40)
		if step % 100 == 50:
			springs.rows[StaffSprings.Part.HIDDEN] = 1.0 - springs.rows[StaffSprings.Part.HIDDEN]
		springs.rows[4 * StaffSprings.Part.SIZE + StaffSprings.Part.EXTRA] = 40.0 * absf(progress)
		springs.swing(0, 2, motion.row, aim.x)
		springs.swing(2, PARTS - 2, motion.row, aim.x)
		var turns := PackedFloat64Array()
		for part in parts:
			turns.append(part.rotation)
		said.append(motion.row.to_byte_array() + springs.rows.to_byte_array() + turns.to_byte_array())
	return said


func test_the_kernel_leaves_the_twins_bytes() -> void:
	if not _has_kernel():
		return
	var manners: Array[StaffManner] = _manners()
	check(manners.size() > 5, "the manners are found (%d)" % manners.size())
	for manner in manners:
		for planted: bool in [false, true]:
			var native: Array[PackedByteArray] = _run(manner, planted, true)
			var twin: Array[PackedByteArray] = _run(manner, planted, false)
			var differs: int = -1
			for step in STEPS:
				if native[step] != twin[step]:
					differs = step
					break
			check_equal(differs, -1, "%s, planted %s: the first step that differs" % [manner.resource_path.get_file(), planted])


func test_the_kernel_takes_only_rows_that_fit() -> void:
	if not _has_kernel():
		return
	var kernel: Object = StaffSprings.kernel()
	var row := PackedFloat64Array()
	row.resize(StaffSprings.Body.SIZE - 1)
	var part := PackedFloat64Array([1.0])
	# As bytes: a copy of an array shares its buffer, which the kernel writes.
	var row_was: PackedByteArray = row.to_byte_array()
	var part_was: PackedByteArray = part.to_byte_array()
	var numbers: PackedFloat64Array = StaffSprings.numbers_of(StaffManner.new())
	check(not kernel.call(&"staff_step", row, numbers, 0.1, Vector2.ZERO, Vector2.ZERO, -1.0, 0), "a short body's row")
	check(row.to_byte_array() == row_was, "nothing written to it")
	row.resize(StaffSprings.Body.SIZE)
	check(not kernel.call(&"staff_swing", part, PackedInt64Array([0]), 0, 1, row, 1.0), "a short part's row")
	check(part.to_byte_array() == part_was, "nothing written to it")
	check(not kernel.call(&"staff_swing", PackedFloat64Array(), PackedInt64Array(), 0, 1, row, 1.0), "parts there are not")


func test_other_numbers_are_refused() -> void:
	if not _has_kernel():
		return
	var kernel: Object = StaffSprings.kernel()
	var row := PackedFloat64Array()
	row.resize(StaffSprings.Body.SIZE)
	for name: String in StaffSprings.NUMBERS:
		var others: Dictionary = StaffSprings.NUMBERS.duplicate()
		others[name] += 1.0
		check(not kernel.call(&"staff_configure", others), "another %s" % name)
		check(not kernel.call(&"staff_step", row, StaffSprings.numbers_of(StaffManner.new()), 0.1, Vector2.ZERO, Vector2.ZERO, -1.0, 0), "and it steps nothing")
	check(kernel.call(&"staff_configure", StaffSprings.NUMBERS), "its own")


func test_a_part_drawn_by_itself_swings_as_one_among_others() -> void:
	var motion := StaffMotion.new(StaffManner.new())
	motion.awake = 1.0
	var body := BodyPose.new()
	body.motion = motion
	body.aim = Vector2.RIGHT
	var alone := own(StaffPart.new()) as StaffPart
	var among := own(StaffPart.new()) as StaffPart
	var springs := StaffSprings.new()
	for part: StaffPart in [alone, among]:
		part.hang = 1.0
		part.snap = 400.0
		part.take_rest()
	(own(StaffPart.new()) as StaffPart).swing_in(springs)
	among.swing_in(springs)
	var moved: bool = false
	for step in 90:
		if step == 20:
			motion.release(Vector2.RIGHT)
		motion.step(1.0 / 60.0, Vector2(80.0, 0.0), Vector2.RIGHT, -1.0, false, true, false, false)
		alone.show_pose(body)
		springs.swing(0, 2, motion.row, body.aim.x)
		check_equal(alone.rotation, among.rotation, "step %d" % step)
		moved = moved or absf(alone.rotation_degrees) > 3.0
	check(moved, "it swung")
