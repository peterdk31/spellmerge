extends "res://tests/support/suite.gd"
## Staffs kept between runs, in the save and in what a run starts with (kept staffs KS1,
## docs/milestones/kept-staffs.md): `KeptStaff`, the Heartwood, the bosses beaten and the rack of `SaveMeta`, `SaveFile`
## and `RunMeta`, there and back; what is refused; nothing counted, paid or hung twice; saves from before and from later.

const SAVE_PATH: String = "user://test_kept_staff.cfg"
const INDEX: PackedStringArray = ["bolt", "ember", "moon", "old_broom", "shears", "swift"]


func before_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


## A staff found in the run `run_seed`, of `slots` slots.
func _staff(run_seed: int, slots: int = 14) -> KeptStaff:
	var staff := KeptStaff.new()
	staff.id = &"moon"
	staff.numbers = _numbers(slots)
	staff.sigils = [&"swift", &"ember"] as Array[StringName]
	staff.run_seed = run_seed
	return staff


func _numbers(slots: int) -> StaffNumbers:
	var numbers := StaffNumbers.new()
	numbers.slots = slots
	numbers.max_mana = 430.0
	numbers.mana_regen = 52.5
	numbers.cooldown = 0.15
	numbers.spread = 3.5
	numbers.damage_mult = 2.35
	numbers.name = "Mighty Moon staff"
	return numbers


## `_staff` grown to `slots` for `spent`.
func _grown(run_seed: int, slots: int, spent: int) -> KeptStaff:
	var staff: KeptStaff = _staff(run_seed)
	staff.found = staff.numbers
	staff.numbers = _numbers(slots)
	staff.spent = spent
	return staff


func _save() -> SaveFile:
	return SaveFile.new(SAVE_PATH)


func test_a_staff_is_made_of_a_stack_without_its_cards() -> void:
	var registry: Object = root.get_node("Registry")
	var head := ItemKinds.content(ItemKinds.STAFF, &"favourite_staff", registry) as StaffBase
	check(head != null, "the starter staff")
	var stack: ItemStack = ItemStack.of_rolled(head, _numbers(9), [&"bolt"] as Array[StringName])
	stack.sigils.append(&"swift")
	var staff: KeptStaff = KeptStaff.of(stack, 77)
	check_equal([staff.id, staff.run_seed, staff.spent], [head.id, 77, 0], "its look and where it is from")
	check(staff.numbers.same_as(stack.rolled) and staff.found_numbers().same_as(stack.rolled), "its numbers, now and as found")
	stack.sigils.clear()
	check_equal(staff.sigils, [&"swift"] as Array[StringName], "its sigils, its own")
	check_equal(staff.saved_problem(), "", "well made")
	check(KeptStaff.of(null, 1) == null and KeptStaff.of(ItemStack.card(&"bolt"), 1) == null, "no staff: none")


func test_the_rack_comes_back_from_the_save_to_the_bit() -> void:
	check(_save().is_new(), "a new save")
	check(_save().hang_staff(_staff(-9223372036854775807)) and _save().hang_staff(_grown(2, 25, 510)), "two hung")
	check(not _save().is_new(), "no longer new")
	var rack: Array[KeptStaff] = _save().meta().rack
	check_equal(rack.size(), 2, "both there")
	check(rack[0].equals(_staff(-9223372036854775807)), "the first: %s" % rack[0])
	check(rack[1].equals(_grown(2, 25, 510)) and rack[1].found_numbers().slots == 14, "the second, and as it was found")


func test_a_staff_hangs_once_though_its_run_is_played_again() -> void:
	check(_save().hang_staff(_staff(5)), "hung")
	check(not _save().hang_staff(_staff(5)), "not again")
	check(not _save().hang_staff(_grown(5, 20, 100)), "nor as what it became")
	check(_save().hang_staff(_staff(6)) and _save().hang_staff(_staff(5, 13)), "one of another run, or other numbers, is another")
	check_equal(_save().meta().rack.size(), 3, "three")
	check(not _save().hang_staff(null), "none is none")
	var second: KeptStaff = _staff(5)
	second.twin = 1
	check(second.is_like(_staff(5)) and not second.is_from(_staff(5)), "its twin, sent home after it, is another")
	check(_save().hang_staff(second) and not _save().hang_staff(second), "and hangs once too")


func test_one_hung_in_anothers_place_gives_back_what_was_spent() -> void:
	_save().hang_staff(_grown(1, 20, 60))
	_save().hang_staff(_staff(2))
	check(not _save().hang_staff(_staff(2), _staff(1)), "one there already takes no other's place")
	check(_save().hang_staff(_staff(3), _staff(1)), "in the first's place")
	var meta: SaveMeta = _save().meta()
	check(meta.rack.size() == 2 and meta.rack[0].is_from(_staff(3)) and meta.rack[1].is_from(_staff(2)), "in its place")
	check_equal(meta.heartwood, 60, "its Heartwood back, as the save had it")
	check(_save().hang_staff(_staff(4), _staff(9)), "in the place of one that is not there: last, never lost")
	meta = _save().meta()
	check(meta.rack.size() == 3 and meta.rack[2].is_from(_staff(4)) and meta.heartwood == 60, "nothing taken down for it")


func test_a_boss_is_counted_and_paid_once_a_run() -> void:
	check(_save().beat_boss(11, &"old_broom", 0), "the first time")
	check(not _save().beat_boss(11, &"old_broom", 10), "played again from a saved run: nothing")
	check(_save().beat_boss(11, &"shears", 25), "another boss of the run")
	check(not _save().beat_boss(11, &"old_broom", 10), "the first still counted")
	check(_save().beat_boss(12, &"old_broom", 10), "the next run")
	check(not _save().beat_boss(12, &"", 10), "no boss")
	var meta: SaveMeta = _save().meta()
	check_equal([meta.beaten_of(&"old_broom"), meta.beaten_of(&"shears"), meta.beaten_of(&"rake")], [2, 1, 0], "how often")
	check_equal(meta.heartwood, 35, "and what they left")
	check(_save().beat_boss(13, &"rake", 5, 1), "one an old save's deed says was beaten")
	check_equal(_save().meta().beaten_of(&"rake"), 2, "counted after that")
	var other := ConfigFile.new()
	_save().meta().add_to(other)
	check_equal(SaveMeta.read(other).beaten(), _save().meta().beaten(), "written into another save, the same")


func test_a_save_from_before_has_none_and_a_later_one_keeps_what_is_unknown() -> void:
	_save().add_runedust(5)
	var old: SaveMeta = _save().meta()
	check(old.heartwood == 0 and old.beaten().is_empty() and old.rack.is_empty(), "from before: none")
	var later := ConfigFile.new()
	var strange: Dictionary = {"id": "moon", "numbers": {"slots": 999}}
	later.set_value(SaveMeta.SECTION, SaveMeta.RACK, [strange, "what", _staff(4).to_record()])
	later.set_value(SaveMeta.SECTION, SaveMeta.HEARTWOOD, "many")
	later.set_value(SaveMeta.SECTION, SaveMeta.BEATEN, [1])
	check_equal(later.save(SAVE_PATH), OK, "a file of wrong things")
	var meta: SaveMeta = _save().meta()
	check(meta.heartwood == 0 and meta.beaten().is_empty(), "wrong types read as nothing")
	check(meta.rack.size() == 1 and meta.rack[0].equals(_staff(4)), "only the staff that is one")
	check(_save().hang_staff(_staff(8)), "one more")
	var after := ConfigFile.new()
	after.load(SAVE_PATH)
	var records: Array = after.get_value(SaveMeta.SECTION, SaveMeta.RACK)
	check(records.size() == 4 and records[0] == strange and records[1] == "what", "what it cannot read is kept")


func test_a_wrong_staff_is_refused() -> void:
	for wrong: Callable in [
		func(staff: KeptStaff) -> void: staff.id = &"no/id",
		func(staff: KeptStaff) -> void: staff.numbers = null,
		func(staff: KeptStaff) -> void: staff.numbers.slots = 65,
		func(staff: KeptStaff) -> void: staff.numbers.cooldown = NAN,
		func(staff: KeptStaff) -> void: staff.spent = -1,
		func(staff: KeptStaff) -> void: staff.twin = 256,
		func(staff: KeptStaff) -> void: staff.sigils.append(&"swift"),
		func(staff: KeptStaff) -> void: staff.sigils.assign([&"a", &"b", &"c", &"d"]),
	]:
		var staff: KeptStaff = _staff(1)
		wrong.call(staff)
		check(staff.saved_problem() != "", "wrong: %s" % staff)
		check(not RunMeta.new().hang(staff), "hung in no run")
		check(not _save().hang_staff(staff), "nor in the save")


func _meta() -> RunMeta:
	var meta := RunMeta.new()
	meta.set_heartwood(300)
	meta.set_beaten(&"shears", 1)
	meta.set_beaten(&"old_broom", 1000)
	meta.hang(_staff(-3))
	meta.hang(_grown(2, 25, 510))
	return meta


func test_a_run_s_start_carries_them() -> void:
	var meta: RunMeta = _meta()
	check_equal(meta.beaten(), {&"old_broom": 255, &"shears": 1} as Dictionary[StringName, int], "the bosses, counted to a byte")
	check(not meta.is_empty() and meta.copy().equals(meta), "something, and a copy is equal")
	var back := RunMeta.new()
	var bytes: PackedByteArray = meta.to_bytes(INDEX)
	check_equal(back.decode_at(bytes, 0, INDEX), "", "read")
	check(back.equals(meta) and back.read_to == bytes.size(), "the same: %s" % back)
	check_equal(RunMeta.new().check_at(bytes, 0), "", "and checked without the index")
	for cut in range(RunMeta.EMPTY_BYTES, bytes.size()):
		if RunMeta.new().decode_at(bytes.slice(0, cut), 0, INDEX) == "" or RunMeta.new().check_at(bytes.slice(0, cut), 0) == "":
			check(false, "cut at %d it is refused" % cut)
	for change: Callable in [
		func(other: RunMeta) -> void: other.set_heartwood(1),
		func(other: RunMeta) -> void: other.set_beaten(&"shears", 2),
		func(other: RunMeta) -> void: other.rack[1] = _grown(2, 24, 510),
		func(other: RunMeta) -> void: other.rack.pop_back(),
	]:
		var other: RunMeta = meta.copy()
		change.call(other)
		check(not other.equals(meta), "told apart: %s" % other)


func test_a_wrong_rack_in_the_bytes_is_refused() -> void:
	var meta := RunMeta.new()
	meta.hang(_staff(1))
	var good: PackedByteArray = meta.to_bytes(INDEX)
	# The rack's count, then the staff: its id (a byte here), its numbers (a flag, its slots, seven floats, its name's
	# length and letters), the found ones' flag, what was spent, the seed (eight), the twin, the sigils' count and each, then
	# the Staffsmith's four: no place open, no card remembered, none drawn, for nothing.
	var rack_at: int = RunMeta.EMPTY_BYTES - 1
	check_equal(good[rack_at], 1, "one staff")
	var sigils_at: int = good.size() - 7
	check_equal(good[sigils_at], 2, "of two sigils")
	var cases: Dictionary[String, PackedByteArray] = {}
	for put: Array in [["too many staffs", rack_at, 13], ["an id past any", rack_at + 1, 0x80], ["no numbers", rack_at + 2, 0], ["no slots", rack_at + 3, 0], ["too many slots", rack_at + 3, 65], ["too many sigils", sigils_at, 4], ["a sigil twice", sigils_at + 2, good[sigils_at + 1]], ["a place open of none", sigils_at + 3, 1], ["a card past any", sigils_at + 4, 33]]:
		var bytes: PackedByteArray = good.duplicate()
		bytes[put[1]] = put[2]
		cases[put[0]] = bytes
	for what: String in cases:
		check(RunMeta.new().check_at(cases[what], 0) != "", "%s: refused without the index" % what)
		var into: RunMeta = _meta()
		check(into.decode_at(cases[what], 0, INDEX) != "" and into.equals(_meta()), "%s: and with it, changing nothing" % what)


func test_what_the_content_has_not_goes_no_further() -> void:
	var index: PackedStringArray = INDEX.duplicate()
	index.remove_at(index.find("swift"))
	index.remove_at(index.find("shears"))
	check(RunMeta.new().to_bytes(index).size() > 0 and _meta().to_bytes(index).is_empty(), "not written as it is")
	var known: RunMeta = _meta().known_in(index)
	check_equal(known.beaten().keys(), [&"old_broom"], "a boss that is gone")
	check(known.rack.size() == 2 and known.rack[0].sigils == ([&"ember"] as Array[StringName]), "a sigil that is gone, the staff kept")
	check(known.rack[1].spent == 510 and known.rack[1].is_from(_staff(2)), "with the rest of it")
	index.remove_at(index.find("moon"))
	check(_meta().known_in(index).rack.is_empty(), "a staff that is gone")


func test_a_full_rack_at_its_largest_leaves_room_in_the_header() -> void:
	var meta := RunMeta.new()
	for i in RunMeta.MOST_RACK:
		var staff: KeptStaff = _grown(i, 64, KeptStaff.MAX_SPENT)
		staff.numbers.name = "M".repeat(StaffNumbers.MOST_NAME)
		staff.found.name = "F".repeat(StaffNumbers.MOST_NAME)
		staff.sigils.append(&"bolt")
		staff.wood.resize(StaffNumbers.MOST_BUILT_IN)
		staff.wood.fill(&"bolt")
		staff.numbers = staff.numbers.with_built_in(staff.wood)
		for place in StaffNumbers.MOST_BUILT_IN:
			staff.place_prices.append(KeptStaff.MAX_SPENT / StaffNumbers.MOST_BUILT_IN)
		staff.rolls = KeptStaff.MAX_ROLLS
		staff.burned = KeptStaff.MAX_SPENT
		check(meta.hang(staff), "hung")
	check(not meta.hang(_staff(99)), "no more than the rack holds")
	# An id's place may take two bytes in the game's content (here one): a staff, its three sigils and its
	# built-in cards.
	var size: int = meta.to_bytes(INDEX).size() + (4 + StaffNumbers.MOST_BUILT_IN) * RunMeta.MOST_RACK
	check(size < RunMeta.MAX_BYTES - 1024, "%d bytes of %d" % [size, RunMeta.MAX_BYTES])


func test_a_saved_run_starts_with_them_again() -> void:
	var sim := Sim.new()
	sim.meta = _meta()
	var made := RunCheckpoint.new()
	made.run = "run"
	check_equal(made.keep(RunStart.RECORD, RunStart.of(sim, &"chambers")), "", "kept")
	var read := RunCheckpoint.new()
	check_equal(read.decode(made.encode()), "", "read")
	var other := Sim.new()
	RunStart.in_checkpoint(read).apply_to(other)
	check(other.meta.equals(sim.meta), "the same: %s" % other.meta)


func test_the_run_area_makes_them_from_the_save() -> void:
	var run: Node = root.get_node("Run")
	var before: Variant = run.get(&"save")
	var save: SaveFile = _save()
	save.beat_boss(1, &"shears", 25)
	save.add_meta_id(SaveMeta.DEEDS, &"old_broom_downed")
	var staff: KeptStaff = _staff(3)
	staff.id = (ItemKinds.content(ItemKinds.STAFF, &"favourite_staff", root.get_node("Registry")) as StaffBase).id
	staff.sigils.clear()
	save.hang_staff(staff)
	run.set(&"save", save)
	var meta: RunMeta = run.call(&"meta_now")
	run.set(&"save", before)
	check_equal(meta.heartwood, 25, "the Heartwood")
	check_equal(meta.beaten_of(&"shears"), 1, "a boss counted")
	check_equal(meta.beaten_of(&"old_broom"), 1, "and one a deed of an older save says was beaten")
	check_equal(meta.beaten_of(&"favourite"), 0, "no other")
	check(meta.rack.size() == 1 and meta.rack[0].equals(staff), "the rack")


## Lent to a run it is what it was, on its peg (KS4): a copy of it, with no card and its pool full.
func test_it_is_lent_as_it_was_left() -> void:
	var head := ItemKinds.content(ItemKinds.STAFF, &"moon", root.get_node("Registry")) as StaffBase
	var staff: KeptStaff = _grown(5, 20, 30)
	var lent: ItemStack = staff.to_stack(head, 3)
	check(lent.numbers().same_as(staff.numbers), "its numbers, grown")
	check_equal([lent.id, lent.sigils, lent.peg, lent.is_lent()], [&"moon", staff.sigils, 3, true], "its look, its sigils and its peg")
	check_equal(lent.cards.count(&""), 20, "no card in its slots")
	check_equal(lent.copy().peg, 3, "a copy of it is lent too")
	lent.sigils.clear()
	check_equal(staff.sigils.size(), 2, "what the run does to it is not the rack's")
	check(not ItemStack.of_rolled(head, _numbers(4)).is_lent(), "any other staff is not")


## Growing one (kept staffs KS6) changes its record and the Heartwood in one write, and undoing it gives all back.
func test_one_grown_is_paid_for_in_the_save() -> void:
	var save: SaveFile = _save()
	save.hang_staff(_staff(1))
	save.hang_staff(_staff(2))
	save.beat_boss(5, &"old_broom", 30, 1)
	var grown: KeptStaff = _staff(2).grown(&"slots", 15.0, 12)
	check(save.rehang_staff(grown), "written")
	var meta: SaveMeta = _save().meta()
	check(meta.rack[0].equals(_staff(1)) and meta.rack[1].equals(grown), "that one alone, at its place")
	check_equal(meta.heartwood, 18, "paid")
	check(not save.rehang_staff(grown.grown(&"slots", 16.0, 19)), "more than there is: nothing written")
	check(not save.rehang_staff(_staff(3)), "nor one that hangs not there")
	check_equal(_save().meta().heartwood, 18, "nothing changed")
	check(save.rehang_staff(grown.as_found()), "undone")
	meta = _save().meta()
	check(meta.rack[1].equals(_staff(2)) and meta.heartwood == 30, "as it was found, all given back")


## Regression: the hub knows no sigil its content has not, so growing a staff must not write the save's away.
func test_growing_keeps_a_sigil_this_build_does_not_know() -> void:
	var save: SaveFile = _save()
	var staff: KeptStaff = _staff(1)
	var had: KeptStaff = staff.as_found()
	had.sigils = [&"gone_sigil"] as Array[StringName]
	save.hang_staff(had)
	save.beat_boss(5, &"old_broom", 30, 1)
	check(save.rehang_staff(staff.grown(&"slots", 15.0, 12)), "written")
	var hung: KeptStaff = _save().meta().rack.back()
	check_equal([hung.sigils, hung.spent, hung.numbers.slots], [[&"gone_sigil"] as Array[StringName], 12, 15], "grown, its sigil kept")
