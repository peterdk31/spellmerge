extends "res://tests/support/suite.gd"
## A saved run's values (run saves RS1, docs/milestones/run-saves.md): `RunKeep` keeps every kind of
## member to the bit through JSON and refuses what is wrong with nothing changed; `RunCheckpoint`'s bytes
## are read strictly; and every version's own save is still read by this build.

## Each version's save, made by the build that had it (`_as_saved`'s run). Never made again: a new
## VERSION adds a file.
const FIXTURES: String = "res://tests/core/fixtures/run_saves/"


class Inside:
	extends RefCounted
	const SAVED: Array[StringName] = [&"depth"]
	var depth: int = 0


class Every:
	extends RefCounted
	const SAVED: Array[StringName] = [&"yes", &"whole", &"part", &"id", &"text", &"at", &"area", &"bytes", &"ints", &"longs", &"floats", &"doubles", &"places", &"texts", &"ids", &"flags", &"numbers", &"parts", &"inside"]
	const ANEW: Array[StringName] = [&"other"]
	var yes: bool = false
	var whole: int = 0
	var part: float = 0.0
	var id: StringName = &""
	var text: String = ""
	var at: Vector2 = Vector2.ZERO
	var area: Rect2 = Rect2()
	var bytes: PackedByteArray = PackedByteArray()
	var ints: PackedInt32Array = PackedInt32Array()
	var longs: PackedInt64Array = PackedInt64Array()
	var floats: PackedFloat32Array = PackedFloat32Array()
	var doubles: PackedFloat64Array = PackedFloat64Array()
	var places: PackedVector2Array = PackedVector2Array()
	var texts: PackedStringArray = PackedStringArray()
	var ids: Array[StringName] = []
	var flags: Array[bool] = []
	var numbers: Array[int] = []
	var parts: Array[float] = []
	var inside: Inside = Inside.new()
	var other: int = 0

	func saved_problem() -> String:
		return "a text that says so" if text == "refuse me" else ""


class Holder:
	extends RefCounted
	const SAVED: Array[StringName] = [&"one", &"none", &"items", &"areas", &"after"]
	var one: Inside = null
	var none: Inside = Inside.new()
	var items: Array[Inside] = []
	var areas: Array[Rect2] = []
	var after: int = 0

	func saved_blank(_member: StringName) -> Object:
		return Inside.new()


class NoBlanks:
	extends RefCounted
	const SAVED: Array[StringName] = [&"one"]
	var one: Inside = null


func _filled() -> Every:
	var made := Every.new()
	made.yes = true
	made.whole = -9223372036854775807 - 1
	made.part = -0.00022137463092803956
	made.id = &"ember_2"
	made.text = "Wand \"of\" \\ Æther 🔥"
	made.at = Vector2(0.1, -7.0)
	made.area = Rect2(1.5, 2.0, 1.0 / 3.0, 4096.0)
	made.bytes = PackedByteArray([0, 255, 7])
	made.ints = PackedInt32Array([-2147483648, 0, 2147483647])
	made.longs = PackedInt64Array([9223372036854775807, 9007199254740993, -9007199254740991])
	made.floats = PackedFloat32Array([0.1, INF, -0.0])
	made.doubles = PackedFloat64Array([0.1 + 0.2, 1e-300, -INF, -0.0, 5e-324])
	made.places = PackedVector2Array([Vector2(0.3, 0.7), Vector2(-1, 1e30)])
	made.texts = PackedStringArray(["", "a b"])
	made.ids = [&"", &"bolt"]
	made.flags = [true, false]
	made.numbers = [1 << 62, -3]
	made.parts = [2.0 / 3.0]
	made.inside.depth = 12
	made.other = 9
	return made


## `object`'s kept values, to the bit.
func _bits(object: Every) -> Array:
	var out: Array = []
	for member: StringName in Every.SAVED:
		var value: Variant = object.get(member)
		out.append(object.inside.depth if member == &"inside" else var_to_bytes(value))
	return out


func _through_json(record: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(record)) as Dictionary


func test_every_kind_of_member_comes_back_to_the_bit() -> void:
	var made: Every = _filled()
	var read := Every.new()
	var inside: Inside = read.inside
	check_equal(RunKeep.read(_through_json(RunKeep.write(made)), read, "every"), "", "read back")
	check_equal(_bits(read), _bits(made), "every value to the bit")
	check(read.inside == inside, "the object inside is read in place")
	check_equal(read.other, 0, "what ANEW lists is not kept")
	var blank := Every.new()
	check_equal(RunKeep.read(_through_json(RunKeep.write(Every.new())), blank, "blank"), "", "a blank one too")


func _inside(depth: int) -> Inside:
	var made := Inside.new()
	made.depth = depth
	return made


## Objects that may be none, and lists of them: each read into a new one its holder makes.
func test_objects_that_may_be_none_come_back() -> void:
	var made := Holder.new()
	made.one = _inside(4)
	made.none = null
	made.items = [_inside(1), null, _inside(3)]
	made.areas = [Rect2(0.1, 2.0, 3.0, 4.0)]
	made.after = 6
	var read := Holder.new()
	check_equal(RunKeep.read(_through_json(RunKeep.write(made)), read, "holder"), "", "read back")
	check(read.one != null and read.one.depth == 4 and read.none == null, "one where there was none, and none where there was one")
	check(read.items.size() == 3 and read.items[0].depth == 1 and read.items[1] == null and read.items[2].depth == 3, "the list, its gap too")
	check_equal([read.areas, read.after], [made.areas, 6], "and the rest")
	for wrong: Variant in [{"items": 3.0}, {"items": [3.0]}, {"items": [{"depth": "deep"}]}, {"one": []}, {"areas": [[1.0]]}]:
		var record: Dictionary = {"after": 9}
		record.merge(wrong as Dictionary)
		check(RunKeep.read(record, read, "holder") != "", "%s is refused" % [wrong])
		check(read.after == 6 and read.items.size() == 3 and read.one.depth == 4, "%s changes nothing" % [wrong])
	var problems: Array[String] = []
	RunKeep.write(NoBlanks.new(), problems)
	check_equal(problems.size(), 1, "none is not kept where nobody makes an object to read into")


## Fractions as a run has them, many of them: JSON alone gives a quarter of these back a little off.
func test_fractions_are_exact() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var made := Every.new()
	for at in 5000:
		made.doubles.append(dice.randf_range(-1.0, 1.0) * pow(10.0, dice.randi_range(-9, 9)))
	var read := Every.new()
	check_equal(RunKeep.read(_through_json(RunKeep.write(made)), read, "every"), "", "read back")
	check(read.doubles == made.doubles, "every fraction the same")


func test_other_builds_names() -> void:
	var read := Every.new()
	read.whole = 5
	check_equal(RunKeep.read({"later": [1, 2], "id": "ice"}, read, "every"), "", "a name it does not know is passed over")
	check_equal([read.id, read.whole], [&"ice", 5], "what the save lacks stays as it was")


## Wrong types, ranges and shapes: each refused, with nothing changed.
func test_what_is_wrong_changes_nothing() -> void:
	var wrong: Array[Array] = [
		["yes", 1.0], ["yes", null], ["whole", 1.5], ["whole", 1e18], ["whole", "12x"], ["whole", "007"],
		["whole", "9223372036854775808"], ["whole", "99999999999999999999999"], ["whole", "-"], ["whole", ""], ["whole", true],
		["part", "x000000000000f87f"], ["part", "0000000000000000"], ["part", "x-00000000000000f"], ["part", "xzz00000000000000"], ["part", "nan"],
		["id", "../bolt"], ["id", "a".repeat(65)], ["id", 3.0], ["text", "a".repeat(1025)], ["text", []],
		["at", [1.0]], ["at", {"x": 1.0}], ["area", [1.0, 2.0, 3.0]], ["bytes", [256.0]], ["bytes", [-1.0]],
		["ints", [2147483648.0]], ["ints", [[1.0]]], ["ints", {}], ["longs", [0.5]], ["floats", ["0.5"]], ["places", [1.0, 2.0, 3.0]],
		["texts", [1.0]], ["ids", ["ok", "not ok"]], ["flags", [1.0]], ["inside", 4.0], ["inside", {"depth": "deep"}], ["text", "refuse me"],
	]
	for one: Array in wrong:
		var read: Every = _filled()
		var before: Array = _bits(read)
		# The first of its members is right, so a reader that set as it went would show here.
		var problem: String = RunKeep.read({"yes": false, "ints": [1.0], one[0]: one[1]}, read, "every")
		check(problem != "", "%s of %s is refused" % [one[0], str(one[1]).left(30)])
		check_equal(_bits(read), before, "%s of %s changes nothing" % [one[0], str(one[1]).left(30)])
	var long: Array = []
	long.resize(RunKeep.MAX_ITEMS + 1)
	long.fill(1.0)
	check(RunKeep.read({"ints": long}, Every.new(), "every") != "", "a list past the most is refused")
	check(RunKeep.read([], Every.new(), "every") != "", "no record at all")


func _as_saved() -> RunCheckpoint:
	var facts := RunFacts.new()
	facts.begin(2, 1)
	facts.rooms_cleared = PackedInt32Array([0, 3, 4])
	facts.boss_ids = [&"old_broom"]
	facts.boss_counts = PackedInt32Array([1])
	facts.reactions = [&"steam"]
	facts.runedust = 37
	facts.fights_on = PackedInt32Array([5])
	var loot := Loot.new()
	loot.filled(3, 7, 1.5)
	loot.begin(3, 2)
	loot._card_rolls = 4
	var finds := StaffFinds.new()
	finds.lain = [&"some_staff"]
	var made := RunCheckpoint.new()
	made.run = "run_1"
	made.build = "v1 é"
	made.keep(&"facts", facts)
	made.keep(&"loot", loot)
	made.keep(&"finds", finds)
	return made


func _check_saved(read: RunCheckpoint, what: String) -> void:
	var facts := RunFacts.new()
	var loot := Loot.new()
	var finds := StaffFinds.new()
	check_equal([read.give_back(&"facts", facts), read.give_back(&"loot", loot), read.give_back(&"finds", finds)], ["", "", ""], "%s: every record is given back" % what)
	check_equal([read.run, read.build], ["run_1", "v1 é"], "%s: the run and its build" % what)
	check_equal([facts.players, facts.rooms_cleared, facts.boss_ids, facts.boss_counts, facts.reactions, facts.runedust], [2, PackedInt32Array([0, 3, 4]), [&"old_broom"] as Array[StringName], PackedInt32Array([1]), [&"steam"] as Array[StringName], 37], "%s: the facts" % what)
	check(facts.fights_on.is_empty(), "%s: no fight is under way" % what)
	check_equal([loot.scale_of(3), loot._card_rolls, finds.lain], [1.5, 4, [&"some_staff"] as Array[StringName]], "%s: the drops and the finds" % what)


## What the reader would refuse is not written, and is named.
func test_one_put_into_another() -> void:
	var from := Every.new()
	from.whole = 7
	from.ints = PackedInt32Array([1, 2])
	from.ids = [&"a"]
	var to := Every.new()
	check(not RunKeep.put(from, to) and to.whole == 0, "lists of other lengths: nothing is changed")
	to.ints = PackedInt32Array([0, 0])
	to.ids = [&"b"]
	check(RunKeep.put(from, to), "as long: put")
	from.ints[0] = 9
	check_equal([to.whole, to.ints, to.ids], [7, PackedInt32Array([1, 2]), [&"a"] as Array[StringName]], "each a copy")


func test_what_cannot_be_read_is_not_kept() -> void:
	var made: Every = _filled()
	made.id = &"ns:thing"
	made.part = NAN
	made.text = "a\u0007"
	made.ints.resize(RunKeep.MAX_ITEMS + 1)
	made.inside.depth = 3
	var problems: Array[String] = []
	var record: Dictionary = RunKeep.write(made, problems)
	check_equal(problems.size(), 4, "each is named: %s" % [problems])
	for member: String in ["id", "part", "text", "ints"]:
		check(not record.has(member), "%s is left out" % member)
	var saved := RunCheckpoint.new()
	check(saved.keep(&"every", made) != "" and not saved.has(&"every"), "no such record is kept")
	check(saved.keep(&"no name", _filled()) != "", "nor one by no name")
	var lines: Every = _filled()
	lines.text = "a\n\tb \\u0000"
	saved.run = "r"
	check_equal(saved.keep(&"every", lines), "", "lines and tabs are kept")
	var read := RunCheckpoint.new()
	var back := Every.new()
	check_equal([read.decode(saved.encode()), read.give_back(&"every", back), back.text], ["", "", lines.text], "and come back")


func test_a_checkpoint_through_its_bytes() -> void:
	var read := RunCheckpoint.new()
	check_equal(read.decode(_as_saved().encode()), "", "read back")
	_check_saved(read, "now")
	check_equal(read.give_back(&"nothing", RunFacts.new()), "", "a record it lacks leaves a fresh one")
	var facts := RunFacts.new()
	facts.boss_ids = [&"old_broom"]
	var odd := RunCheckpoint.new()
	odd.keep(&"facts", facts)
	check(odd.give_back(&"facts", RunFacts.new()) != "", "lists that do not match are refused")


func test_every_versions_save_is_still_read() -> void:
	for version in range(1, RunCheckpoint.VERSION + 1):
		var path: String = "%sv%d.json" % [FIXTURES, version]
		check(FileAccess.file_exists(path), "%s: a save of version %d is kept" % [path, version])
		var read := RunCheckpoint.new()
		check_equal(read.decode(FileAccess.get_file_as_string(path).strip_edges().to_ascii_buffer()), "", "version %d is read" % version)
		_check_saved(read, "version %d" % version)
		# Every value of it, by its name then: a member renamed since would be passed over without a word.
		var records: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)["records"]
		var objects: Dictionary[String, Object] = {"facts": RunFacts.new(), "loot": Loot.new(), "finds": StaffFinds.new()}
		for name: String in objects:
			read.give_back(StringName(name), objects[name])
			var again: Dictionary = _through_json(RunKeep.write(objects[name]))
			for member: String in records[name]:
				check(again.has(member) and again[member] == records[name][member], "version %d: %s.%s is still read (a member of SAVED was renamed or removed: keep its name, or raise RunCheckpoint.VERSION)" % [version, name, member])


func test_hostile_bytes_are_refused_and_change_nothing() -> void:
	var whole: PackedByteArray = _as_saved().encode()
	var texts: PackedStringArray = [
		"", "[]", "1", "null", "{", "{}", "{\"version\":1}",
		"{\"version\":2,\"run\":\"a\",\"records\":{}}", "{\"version\":0,\"run\":\"a\",\"records\":{}}", "{\"version\":\"1x\",\"run\":\"a\",\"records\":{}}",
		"{\"version\":1,\"run\":\"../a\",\"records\":{}}", "{\"version\":1,\"run\":5,\"records\":{}}", "{\"version\":1,\"run\":\"a\",\"build\":[],\"records\":{}}",
		"{\"version\":1,\"run\":\"a\",\"records\":[]}", "{\"version\":1,\"run\":\"a\",\"records\":{\"a b\":{}}}", "{\"version\":1,\"run\":\"a\",\"records\":{\"a\":3}}",
		"{\"version\":1,\"run\":\"a\",\"build\":\"\\u0000\",\"records\":{}}",
		"[".repeat(5000), "{\"a\":".repeat(5000),
	]
	var hostile: Array[PackedByteArray] = []
	for text: String in texts:
		hostile.append(text.to_ascii_buffer())
	hostile.append(PackedByteArray([0, 1, 2, 255]))
	var past := PackedByteArray()
	past.resize(RunCheckpoint.MAX_BYTES + 1)
	past.fill(32)
	hostile.append(past)
	for cut in range(1, whole.size(), 37):
		hostile.append(whole.slice(0, whole.size() - cut))
	for bytes: PackedByteArray in hostile:
		var read: RunCheckpoint = _as_saved()
		check(read.decode(bytes) != "", "refused: %s" % bytes.slice(0, 40).get_string_from_ascii())
		check_equal(read.encode(), whole, "nothing changed")


## A record taken is a copy: what the object becomes after is not in it, and it is written later, one at a
## time, the same as one kept at once.
func test_a_record_taken_is_as_it_was_then() -> void:
	var made: Every = _filled()
	var at_once: Dictionary = RunKeep.write(made)
	var saved := RunCheckpoint.new()
	saved.run = "run"
	saved.take(&"every", made)
	saved.take(&"other", made)
	check(saved.has(&"every") and saved.has(&"other"), "both are there")
	made.ints.append(99)
	made.text = "later"
	var pieces: int = 0
	while saved.encode_next():
		pieces += 1
	check(pieces > 4, "made a piece at a time (%d)" % pieces)
	var read := RunCheckpoint.new()
	check_equal(read.decode(saved.encode()), "", "read")
	var back := Every.new()
	check_equal(read.give_back(&"every", back), "", "given back")
	check_equal(RunKeep.write(back), at_once, "as it was when it was taken")


## A list longer than a piece, of every kind, comes back whole and in order.
func test_a_long_list_is_written_in_pieces() -> void:
	var made: Every = _filled()
	for at in 100:
		made.ints.append(at * 7)
		made.ids.append(StringName("n%d" % at))
		made.places.append(Vector2(at, 0.25))
	var saved := RunCheckpoint.new()
	saved.run = "run"
	saved.take(&"every", made)
	saved.take(&"other", made)
	# One asked for in the middle of another's list.
	for _at in 12:
		saved.encode_next()
	check_equal(saved.give_back(&"other", Every.new()), "", "the other at once")
	var read := RunCheckpoint.new()
	check_equal(read.decode(saved.encode()), "", "read")
	var back := Every.new()
	check_equal([read.give_back(&"every", back), saved.problem], ["", ""], "given back")
	check_equal(RunKeep.write(back), RunKeep.write(made), "whole")


## The text made a member at a time is the one JSON gives of the whole.
func test_the_text_is_json_s_own() -> void:
	var saved := RunCheckpoint.new()
	saved.run = "run"
	saved.take(&"every", _filled())
	saved.take(&"inside", Inside.new())
	var text: String = saved.encode().get_string_from_ascii()
	for name: String in ["every", "inside"]:
		var whole: String = RunCheckpoint._plain(JSON.stringify((saved.get(&"_records") as Dictionary)[name]))
		check(text.contains('"%s":%s' % [name, whole]), "%s as the whole's text: %s" % [name, whole])
