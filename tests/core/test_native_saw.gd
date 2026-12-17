extends "res://tests/support/suite.gd"
## The Saw disc's roll in C++ (`ShotKernel.saw_roll`, native/src/saw_roll.cpp) against its GDScript
## (`CarrierSaw._gd_roll_by` and the `_roll` and `_go` it calls), byte for byte (native/README.md: a
## kernel mirrors its GDScript to the bit). In a real fight (the card rules' world: real actors,
## Combat and the spell runtime) in a room of blocks, a hole and a pocket narrower than a disc, every
## disc rolling at each probed step is rolled once by the kernel and once by the GDScript from the same
## row, for its own step and for longer and shorter rolls, and every row the roll writes is compared;
## then rows put by hand at every place and way over that room (in a wall, in the hole, in the pocket,
## each side) reach every branch: rolling free at once, meeting a wall head-on, rounding a corner,
## letting a wall go (and, with homing, handed back to home and rolled on), a dead end and shut in.
## Skipped (with a note) where the module is not built; SPELLMERGE_NATIVE=required fails it then, as
## in ci/build/build.sh.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")

## The rows the roll writes, and those it reads, compared after each roll.
const ROWS: Array[StringName] = [&"_sd_at", &"_sd_dir", &"_sd_side", &"_sd_free_turn", &"_sd_spin", &"_sd_rolled", &"_sd_grind"]
## The rolls tried from each row (pixels): under a step, a step, a few, and a long one rolled free
## (some no float holds: their sums rounded as the rows round them).
const LENGTHS: Array[float] = [1.5, 2.3, 4.0, 7.7, 9.0, 23.0]
## The room's walls: blocks to meet and round, a long wall, and a pocket narrower than a disc (8 px
## round) between two walls with a back.
const WALLS: Array[Rect2] = [Rect2(90.0, -60.0, 30.0, 50.0), Rect2(150.0, 4.0, 40.0, 30.0), Rect2(240.0, -200.0, 20.0, 400.0),
		Rect2(-120.0, 40.0, 60.0, 10.0), Rect2(-120.0, 60.0, 60.0, 10.0), Rect2(-130.0, 40.0, 10.0, 30.0)]
## And a hole in the floor (a wall to a disc).
const HOLE: Rect2 = Rect2(40.0, 60.0, 60.0, 40.0)


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## A fight in the room: the wizard's staff `cards`, cast every 30 steps, foes round about. [world,
## the saw carrier].
func _fight(cards: Array[StringName]) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"bowler"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	for rect in WALLS:
		world.add_wall(rect)
	var holes: Array[Rect2] = [HOLE]
	world.projectiles.set_holes(holes)
	for at: Vector2 in [Vector2(140.0, -90.0), Vector2(200.0, 60.0), Vector2(-80.0, -60.0), Vector2(60.0, 140.0)]:
		world.add_enemy(&"E", at, 40.0)
	for step in range(0, 300, 30):
		world.press_at(step)
	return [world, CarrierSaw.of(world.spells)]


## Every row `ROWS` names of `saws`, as bytes.
func _rows_of(saws: CarrierSaw) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for name: StringName in ROWS:
		out.append(var_to_bytes(saws.get(name)))
	return out


## Puts back every row `ROWS` names of `saws` from `saved` (bytes): arrays of their own, as a packed
## array's copy shares its buffer until written, and the kernel writes through it.
func _put_back(saws: CarrierSaw, saved: Array[PackedByteArray]) -> void:
	for n in ROWS.size():
		saws.set(ROWS[n], bytes_to_var(saved[n]))


## Disc `at` of `saws` rolled `length` by the kernel and by the GDScript from the rows as they are
## now, compared into `met`; the rows are put back after. What the GDScript roll did is counted by
## branch.
func _compare_roll(saws: CarrierSaw, at: int, length: float, met: Dictionary, label: String) -> void:
	var saved: Array[PackedByteArray] = _rows_of(saws)
	_put_back(saws, saved)
	var side: int = saws._sd_side[at]
	var dir: Vector2 = saws._sd_dir[at]
	var free: bool = side == 0 and length > CarrierSaw.STEP and saws.kit.projectiles.square_clear(saws._sd_at[at], saws._sd_spell[at].radius + length + 1.0, true)
	# A homing pick counts the runtime's picks (`SpellLaunches.pick_target`): both rolls pick from the same count.
	var picks: int = saws.kit._rt._picks
	saws.native = true
	saws._roll_by(at, length)
	var kernel_picks: int = saws.kit._rt._picks
	met["kernel"] = met["kernel"] or saws._kernel != null
	# A refused roll (nothing written) would leave the GDScript to roll both: none may be refused.
	if saws._kernel != null and float(saws._kernel.call(&"saw_roll", saws.kit.projectiles, saws, at, 0.0, false, false, saws._sd_spell[at].radius)) != CarrierSaw.ROLL_DONE:
		met["refused"] += 1
	var by_kernel: Array[PackedByteArray] = _rows_of(saws)
	_put_back(saws, saved)
	saws.kit._rt._picks = picks
	saws.native = false
	saws._roll_by(at, length)
	var by_script: Array[PackedByteArray] = _rows_of(saws)
	met["compared"] += 1
	if kernel_picks != saws.kit._rt._picks:
		met["differ"] += 1
		if met["first"] == "":
			met["first"] = "%s, %s px: the homing picks" % [label, length]
	for n in ROWS.size():
		if by_kernel[n] != by_script[n]:
			met["differ"] += 1
			if met["first"] == "":
				met["first"] = "%s, %s px: %s" % [label, length, ROWS[n]]
	var after: int = saws._sd_side[at]
	if free:
		met["free"] += 1
	elif side == 0 and after != 0:
		met["met_wall"] += 1
	elif side != 0 and after == 0:
		met["let_go"] += 1
		if saws._sd_spell[at].homing_range > 0.0:
			met["homed"] += 1
	elif side != 0 and after == -side:
		met["dead_end"] += 1
	elif side == 0 and after == 0 and saws._sd_dir[at] == -dir:
		met["shut_in"] += 1
	elif side != 0 and after == side:
		met["along"] += 1
	_put_back(saws, saved)
	saws.kit._rt._picks = picks
	saws.native = true


func _met() -> Dictionary:
	return {"compared": 0, "refused": 0, "differ": 0, "first": "", "kernel": false, "free": 0, "met_wall": 0, "let_go": 0, "homed": 0, "dead_end": 0, "shut_in": 0, "along": 0}


## Runs the fight of `cards` for `steps` steps, comparing every disc's roll at each; what they met.
func _compare_fight(cards: Array[StringName], steps: int) -> Dictionary:
	var made: Array = _fight(cards)
	var world: World = made[0]
	var saws: CarrierSaw = made[1]
	var met: Dictionary = _met()
	for step in steps:
		world._later(step, func() -> void:
			for at in saws.disc_rows():
				if not saws.disc_on(at):
					continue
				var own_step: float = saws._sd_spell[at].speed / 60.0
				_compare_roll(saws, at, own_step, met, "step %d disc %d" % [step, at])
				for length: float in LENGTHS:
					_compare_roll(saws, at, length, met, "step %d disc %d" % [step, at]))
	world.run(float(steps) / 60.0, float(steps) / 60.0)
	world.free_all()
	return met


func test_discs_in_a_fight_roll_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	var met: Dictionary = _compare_fight([&"plus_three", &"saw"], 240)
	check(met["kernel"], "the kernel ran the roll")
	check(met["compared"] > 500, "many rolls compared (%d)" % met["compared"])
	check_equal(met["differ"], 0, "every row the same, byte for byte (first: %s)" % met["first"])
	check_equal(met["refused"], 0, "the kernel refused no roll")
	check(met["free"] > 0 and met["met_wall"] > 0 and met["along"] > 0, "rolled free, met walls and ran along them (%s)" % met)


func test_homing_discs_in_a_fight_roll_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	var met: Dictionary = _compare_fight([&"plus_two", &"homing", &"saw"], 240)
	check(met["kernel"], "the kernel ran the roll")
	check_equal(met["differ"], 0, "every row the same, byte for byte (first: %s)" % met["first"])
	check_equal(met["refused"], 0, "the kernel refused no roll")
	check(met["compared"] > 500 and met["met_wall"] > 0, "many rolls compared, walls met (%s)" % met)


## Rows put by hand over the whole room: every place on a grid over it (in the walls, the hole and the
## pocket too), eight ways and both turns, each side, rolled every length, as the kernel and the
## GDScript roll them.
func test_every_place_and_way_rolls_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	for cards: Array[StringName] in [[&"saw"] as Array[StringName], [&"homing", &"saw"] as Array[StringName]]:
		var made: Array = _fight(cards)
		var world: World = made[0]
		var saws: CarrierSaw = made[1]
		var met: Dictionary = _met()
		var done: Array[bool] = [false]
		for step in 30:
			world._later(step, func() -> void:
				var at: int = -1
				for row in saws.disc_rows():
					if saws.disc_on(row):
						at = row
						break
				if at < 0 or done[0]:
					return
				done[0] = true
				_probe(saws, at, met))
		world.run(30.0 / 60.0, 30.0 / 60.0)
		world.free_all()
		check(met["kernel"], "the kernel ran the roll (%s)" % [cards])
		check(met["compared"] > 10000, "many rolls compared (%d)" % met["compared"])
		check_equal(met["differ"], 0, "every row the same, byte for byte (%s; first: %s)" % [cards, met["first"]])
		check_equal(met["refused"], 0, "the kernel refused no roll (%s)" % [cards])
		check(met["free"] > 0 and met["met_wall"] > 0 and met["let_go"] > 0 and met["dead_end"] > 0 and met["shut_in"] > 0 and met["along"] > 0, "every branch reached (%s)" % met)
		if cards.has(&"homing"):
			check(met["homed"] > 0, "let go with homing: handed back and homed (%s)" % met)


## Disc `at` of `saws` put at every place on a grid over the room, eight ways and both turns, each
## side, and rolled every length by both.
func _probe(saws: CarrierSaw, at: int, met: Dictionary) -> void:
	for y in range(-110, 120, 13):
		for x in range(-140, 270, 13):
			for turn in 8:
				for side: int in [0, 1, -1]:
					saws._sd_at[at] = Vector2(float(x) + 0.37, float(y) - 0.21)
					saws._sd_dir[at] = DMath.from_angle(float(turn) * TAU / 8.0 + 0.1)
					saws._sd_side[at] = side
					saws._sd_free_turn[at] = 3.3 + 0.0137 * float(x & 7) if turn % 2 == 0 else 0.4 + 0.011 * float(y & 7)
					saws._sd_rolled[at] = 0.731 * float(x * 7 + y)
					saws._sd_spin[at] = 1 if turn % 3 == 0 else -1
					for length: float in LENGTHS:
						_compare_roll(saws, at, length, met, "(%d, %d) way %d side %d" % [x, y, turn, side])
