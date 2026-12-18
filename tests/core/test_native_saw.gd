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
## And the discs' step loop in C++ (`ShotKernel.saw_steps`) against the GDScript's step a disc at a
## time (`CarrierSaw._saw_step`): fights played both ways, every disc row, struck list and the
## world's trace of hits, damage and kills compared after each step, through every hand-back (a mask
## to work out, homing, fire over the floor, a strike, the caster's body spared, an end), discs cast by
## a live shot and an ended one, bodies dying under the discs, and what it cannot step or refuses.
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


## Every row the discs' step writes or reads, compared after each step of the fights played both
## ways (`_play`).
const STEP_ROWS: Array[StringName] = [&"_sd_on", &"_sd_born", &"_sd_next_born", &"_sd_tag", &"_sd_actor", &"_sd_caster", &"_sd_caster_seq", &"_sd_at", &"_sd_dir",
	&"_sd_side", &"_sd_free_turn", &"_sd_spin", &"_sd_rolled", &"_sd_age", &"_sd_life", &"_sd_chain", &"_sd_prev", &"_sd_grind", &"_sd_ages", &"_sd_age_n", &"_sd_age_room"]


## A node name the engine made up (`@Node2D@245`) has a number that counts every node made in the
## process: the second of two fights alike has others. Left out.
var _made_up: RegEx = RegEx.create_from_string("@(\\w+)@\\d+")


func _named(text: String) -> String:
	return _made_up.sub(text, "@$1", true)


## The discs' state now, as bytes: every row STEP_ROWS names, and each row's struck bodies and the
## body it spares by name.
func _step_state(saws: CarrierSaw) -> PackedByteArray:
	var rows: Array = []
	for name: StringName in STEP_ROWS:
		rows.append(saws.get(name))
	var struck: Array = []
	for at in saws.disc_rows():
		var names: Array[String] = []
		for body: Variant in saws._sd_struck[at]:
			names.append(_named(String((body as Node).name)) if is_instance_valid(body) else "freed")
		var source: Variant = saws._sd_source[at]
		names.append("spares " + (_named(String((source as Node).name)) if is_instance_valid(source) else "none"))
		struck.append(names)
	rows.append(struck)
	return var_to_bytes(rows)


## The fight of `cards` played for `steps` steps, the discs stepped by the native loop (`native`) or
## by the GDScript; `ready` is called with [world, saws] before it starts. [each step's state
## (`_step_state`), the world's trace, the count of discs the native loop handed back by `HAND_*`].
func _play(cards: Array[StringName], steps: int, native: bool, ready: Callable = Callable()) -> Array:
	var made: Array = _fight(cards)
	var world: World = made[0]
	var saws: CarrierSaw = made[1]
	saws.native = native
	if ready.is_valid():
		ready.call(made)
	var states: Array[PackedByteArray] = []
	for step in steps:
		world._later(step, func() -> void: states.append(_step_state(saws)))
	world.run(float(steps) / 60.0, float(steps) / 60.0)
	var trace := PackedStringArray()
	for line: String in world.trace:
		trace.append(_named(line))
	var handed: PackedInt32Array = saws.handed.duplicate()
	world.free_all()
	return [states, trace, handed]


## The fight of `cards` played both ways, compared step by step; the native loop's hand-backs.
func _compare_steps(cards: Array[StringName], steps: int, ready: Callable = Callable()) -> PackedInt32Array:
	var by_kernel: Array = _play(cards, steps, true, ready)
	var by_script: Array = _play(cards, steps, false, ready)
	var states: Array[PackedByteArray] = by_kernel[0]
	var script_states: Array[PackedByteArray] = by_script[0]
	check_equal(states.size(), script_states.size(), "%s: as many steps both ways" % [cards])
	var first: int = -1
	for n in mini(states.size(), script_states.size()):
		if states[n] != script_states[n]:
			first = n
			break
	check_equal(first, -1, "%s: every disc row the same after each step, byte for byte (the first step that differs)" % [cards])
	var trace: PackedStringArray = by_kernel[1]
	var script_trace: PackedStringArray = by_script[1]
	var line: int = -1
	for n in maxi(trace.size(), script_trace.size()):
		if n >= trace.size() or n >= script_trace.size() or trace[n] != script_trace[n]:
			line = n
			break
	check_equal(line, -1, "%s: the same hits, damage and kills in the same order (%d and %d lines; the first that differs)" % [cards, trace.size(), script_trace.size()])
	check(trace.size() > 20, "%s: the fight hit things (%d lines)" % [cards, trace.size()])
	var handed: PackedInt32Array = by_kernel[2]
	check(handed.size() == CarrierSaw.HANDED_REFUSED + 1, "%s: the native loop ran" % [cards])
	if handed.size() == CarrierSaw.HANDED_REFUSED + 1:
		check_equal(handed[CarrierSaw.HANDED_REFUSED], 0, "%s: the native loop refused no step" % [cards])
	return handed


func test_discs_in_a_fight_step_the_same_in_the_native_loop_and_gdscript() -> void:
	if not _native_loaded():
		return
	var handed: PackedInt32Array = _compare_steps([&"plus_three", &"saw"], 300)
	if handed.size() > CarrierSaw.HAND_END:
		check(handed[CarrierSaw.HAND_MASK] > 0 and handed[CarrierSaw.HAND_GRIND] > 0 and handed[CarrierSaw.HAND_END] > 0, "masks worked out, bodies struck and discs ended in GDScript (%s)" % handed)


## Homing discs, every one rolling free set along a wall it has nearly turned round every 20 steps:
## it lets the wall go and homes.
func test_homing_discs_step_the_same_in_the_native_loop_and_gdscript() -> void:
	if not _native_loaded():
		return
	var loosen := func(made: Array) -> void:
		var world: World = made[0]
		var saws: CarrierSaw = made[1]
		for step in range(20, 300, 20):
			world._later(step, func() -> void:
				for at in saws.disc_rows():
					if saws.disc_on(at) and saws._sd_side[at] == 0:
						saws._sd_side[at] = 1
						saws._sd_free_turn[at] = 3.4)
	var handed: PackedInt32Array = _compare_steps([&"plus_two", &"homing", &"saw"], 300, loosen)
	if handed.size() > CarrierSaw.HAND_END:
		check(handed[CarrierSaw.HAND_HOME] > 0, "a disc that let go of its wall homed in GDScript (%s)" % handed)


func test_burning_discs_step_the_same_in_the_native_loop_and_gdscript() -> void:
	if not _native_loaded():
		return
	var handed: PackedInt32Array = _compare_steps([&"fire", &"plus_two", &"saw"], 300)
	if handed.size() > CarrierSaw.HAND_END:
		check(handed[CarrierSaw.HAND_FLOOR] > 0, "a disc's fire passed over the floor in GDScript (%s)" % handed)


## Discs cast by a shot (the step's caster check): every 30 steps the wizard casts an atom from a
## second staff, and the discs rolling are set as cast by it (every other one by a birth it is not:
## a shot that has ended); the atom ends later.
func test_discs_a_shot_cast_step_the_same_in_the_native_loop_and_gdscript() -> void:
	if not _native_loaded():
		return
	var cast_by: Array[int] = [0, 0]
	var by_shots := func(made: Array) -> void:
		var world: World = made[0]
		var saws: CarrierSaw = made[1]
		for step in range(10, 300, 30):
			world.cast_other_at(step)
			world._later(step + 2, func() -> void:
				var shot: int = -1
				for slot in world.projectiles.get_count() + 64:
					if world.projectiles.is_alive(slot):
						shot = slot
						break
				if shot < 0:
					return
				for at in saws.disc_rows():
					if saws.disc_on(at):
						saws._sd_caster[at] = shot
						saws._sd_caster_seq[at] = world.projectiles.get_seq_of(shot) + (at % 2))
		for step in 300:
			world._later(step, func() -> void:
				for at in saws.disc_rows():
					if saws.disc_on(at):
						cast_by[0 if saws._sd_caster[at] >= 0 else 1] += 1)
	_compare_steps([&"plus_two", &"saw"], 300, by_shots)
	check(cast_by[0] > 0 and cast_by[1] > 0, "discs cast by a live shot, and by one ended (%s)" % [cast_by])


## Bodies under the discs that die, are freed while a disc has struck them, or come in while the
## discs step (a hit sets one down in their way: the targets' grid is filled again at the next
## sweep), and discs whose life runs out to the exact step.
func test_discs_over_changing_bodies_step_the_same_in_the_native_loop_and_gdscript() -> void:
	if not _native_loaded():
		return
	var freed: Array[int] = [0]
	var change := func(made: Array) -> void:
		var world: World = made[0]
		var saws: CarrierSaw = made[1]
		for at: Vector2 in [Vector2(70.0, 0.0), Vector2(110.0, 20.0), Vector2(90.0, -30.0)]:
			world.add_enemy(&"W", at, 3.0)
		# A hit sets a body down ahead of the discs, three times.
		var came: Array[int] = [0]
		world.bus.damage_dealt.connect(func(_caster: int, _target: Node, _amount: float, _at: Vector2) -> void:
			if came[0] < 3 and world._step >= 30:
				came[0] += 1
				world.add_enemy(&"N", Vector2(60.0 + 25.0 * float(came[0]), 8.0), 40.0))
		for step in range(45, 300, 45):
			world._later(step, func() -> void:
				# A body a disc has struck is freed, there and then.
				for at in saws.disc_rows():
					for body: Variant in saws._sd_struck[at]:
						if is_instance_valid(body) and (body as Node).name != &"wizard":
							(body as Node).free()
							freed[0] += 1
							return)
			world._later(step + 7, func() -> void:
				# Every disc's life ends at the next step, exactly.
				for at in saws.disc_rows():
					if saws.disc_on(at):
						saws._sd_life[at] = saws._sd_age[at] + 1.0 / 60.0)
	_compare_steps([&"plus_three", &"saw"], 300, change)
	check(freed[0] > 0, "struck bodies freed (%d)" % freed[0])


## A disc the loop does not step (its actor past the table) is handed back whole, nothing written;
## sizes not as it expects are refused, nothing written.
func test_the_native_loop_hands_back_what_it_cannot_step_and_refuses_bad_sizes() -> void:
	if not _native_loaded():
		return
	var made: Array = _fight([&"plus_three", &"saw"])
	var world: World = made[0]
	var saws: CarrierSaw = made[1]
	world.run(40.0 / 60.0, 40.0 / 60.0)
	var kernel: Object = saws._steps_kernel()
	check(kernel != null, "the native loop is there")
	var at: int = -1
	for row in saws.disc_rows():
		if saws.disc_on(row):
			at = row
			break
	check(at >= 0, "a disc is rolling")
	if kernel == null or at < 0:
		world.free_all()
		return
	var actor: int = saws._sd_actor[at]
	saws._know_mask(actor)
	var before: Array[PackedByteArray] = [_step_state(saws)]
	saws._sd_actor[at] = SpellRuntime.ACTORS
	var got: int = kernel.call(&"saw_steps", saws.kit.projectiles, saws, at, at + 1, saws._sd_next_born, 1.0 / 60.0, saws._masks, saws._mask_known, saws._hand)
	saws._sd_actor[at] = actor
	check_equal(got, at, "the disc is handed back")
	check_equal(int(saws._hand[0]), CarrierSaw.HAND_WHOLE, "whole")
	check(_step_state(saws) == before[0], "nothing written")
	var short := PackedInt64Array()
	short.resize(3)
	got = kernel.call(&"saw_steps", saws.kit.projectiles, saws, 0, saws.disc_rows(), saws._sd_next_born, 1.0 / 60.0, short, saws._mask_known, saws._hand)
	check_equal(got, CarrierSaw.STEPS_REFUSED, "masks of the wrong size are refused")
	check(_step_state(saws) == before[0], "nothing written")
	world.free_all()
