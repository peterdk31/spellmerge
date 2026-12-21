extends "res://tests/support/suite.gd"
## Tests for what lies on the ground as a run's start takes it along (items I6,
## core/sim/ground_loadout.gd): it comes back from its bytes as it was, every place and mana to the
## bit; the writers refuse what the decoder would; the decoder refuses every cut, bad id, bad name
## and count out of range, changing nothing; a replay's header carries it (since format 8), and the
## frames service gives the replay's on the deck, else the game's. Its levels (run loop RL6c, format 22):
## a card's and a staff's cards', so a level 2 card left lying comes back at level 2.
const FramesScript := preload("res://core/sim/frames.gd")


func _sample() -> GroundLoadout:
	var made := GroundLoadout.new()
	check(made.set_room(&"hub"), "a room")
	check(made.add_item(&"staff", &"star", "Wild star", 1, Vector2(448.25, 560.125), 87.123456789, [&"lightning", &"", &"plus_two"] as Array[StringName]), "a staff")
	check(made.add_item(&"card", &"bolt", "", 1, Vector2(-3.5, 1e6), 0.0, [] as Array[StringName]), "a card")
	return made


func test_it_comes_back_from_its_bytes_as_it_was() -> void:
	var ground: GroundLoadout = _sample()
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	check_equal(bytes.size(), ground.size(), "its size is its bytes'")
	bytes.append(7)
	var read := GroundLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check_equal(read.read_to, bytes.size() - 1, "to its end")
	check(read.equals(ground), "the same")
	check_equal(read.mana_of(0), 87.123456789, "the mana to the bit")
	check_equal(read.place_of(0), Vector2(448.25, 560.125), "the place to the bit")
	check_equal(read.cards_of(0), [&"lightning", &"", &"plus_two"] as Array[StringName], "the cards, an empty slot too")
	check(ground.copy().equals(ground), "a copy is the same")
	var empty := GroundLoadout.new()
	var none := PackedByteArray()
	empty.encode_into(none)
	check_equal(none.size(), 3, "nothing lying is three bytes")


func test_the_writers_refuse_what_the_decoder_would() -> void:
	var ground := GroundLoadout.new()
	check(not ground.set_room(&"no room"), "a room that is no id")
	check(not ground.add_item(&"", &"bolt", "", 1, Vector2.ZERO, 0.0, []), "no kind")
	check(not ground.add_item(&"card", &"bo-lt", "", 1, Vector2.ZERO, 0.0, []), "an id that is no id")
	check(not ground.add_item(&"card", &"bolt", "é", 1, Vector2.ZERO, 0.0, []), "a name that is not plain text")
	check(not ground.add_item(&"card", &"bolt", "x".repeat(GroundLoadout.MAX_TITLE + 1), 1, Vector2.ZERO, 0.0, []), "a name too long")
	check(not ground.add_item(&"card", &"bolt", "", 0, Vector2.ZERO, 0.0, []), "no copies")
	check(not ground.add_item(&"card", &"bolt", "", 1, Vector2(NAN, 0.0), 0.0, []), "a place that is no number")
	check(not ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, INF, []), "a mana that is no number")
	var many: Array[StringName] = []
	for i in GroundLoadout.MAX_CARDS + 1:
		many.append(&"bolt")
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, many), "too many cards")
	for i in GroundLoadout.MAX_ITEMS:
		ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, 0.0, [])
	check(not ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, 0.0, []), "past the most items")
	check_equal(ground.count(), GroundLoadout.MAX_ITEMS, "it holds the most")


func test_the_decoder_refuses_every_cut_and_changes_nothing() -> void:
	var bytes := PackedByteArray()
	_sample().encode_into(bytes)
	for cut in bytes.size():
		var read: GroundLoadout = _sample()
		check(read.decode_at(bytes.slice(0, cut), 0) != "", "cut at %d refused" % cut)
		check(read.equals(_sample()), "cut at %d changed nothing" % cut)
	var bad: PackedByteArray = bytes.duplicate()
	bad[1] = 45
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a room id with a '-' refused")
	bad = bytes.duplicate()
	bad[4] = 0xff
	bad[5] = 0xff
	check(GroundLoadout.new().decode_at(bad, 0) != "", "too many items refused")
	# Random bytes never break it: each is refused or read whole.
	for n in 200:
		var noise := PackedByteArray()
		var state: int = n * 2654435761 + 1
		for i in 1 + n % 90:
			state = (state * 1103515245 + 12345) & 0x7fffffff
			noise.append(state & 0xff)
		var read := GroundLoadout.new()
		if read.decode_at(noise, 0) == "":
			check(read.read_to <= noise.size(), "noise %d read within its bytes" % n)


func test_a_replay_header_carries_it_and_the_frames_give_it() -> void:
	var replay := Replay.new()
	replay.ground = _sample()
	var back: Replay = Replay.from_bytes(replay.to_bytes())
	check(back != null, "the replay reads")
	check(back.ground.equals(_sample()), "its ground is the one written")
	check(Replay.FORMAT >= 8, "the ground since format 8")
	var frames := FramesScript.new()
	own(frames)
	check_equal(frames.next_run_ground().room, &"", "no source and no replay: nothing")
	frames.set_ground_source(func() -> GroundLoadout: return _sample())
	check(frames.next_run_ground().equals(_sample()), "the game's, with no replay on the deck")


## Regression (review): a recording's ground is its first run's only. A later run the same tape
## starts (the party back from a run and out again, in one recording) lays its room fresh, never the
## last run's leftovers.
func test_a_recordings_ground_goes_into_its_first_run_only() -> void:
	var replay := Replay.new()
	replay.ground = _sample()
	var tape := ReplayTape.playing(replay)
	tape.next_run_seed()
	check(tape.run_ground().equals(_sample()), "its first run lays it")
	tape.next_run_seed()
	check_equal(tape.run_ground().room, &"", "a later run takes nothing along")
	check(replay.ground.equals(_sample()), "the replay itself is as it was")


## Regression (run loop RL6c): a level 2 card left lying came back as level 1. A card's level and a
## staff's cards' levels come back from the bytes, a copy and a replay's header.
func test_levels_come_back_from_its_bytes() -> void:
	var ground := GroundLoadout.new()
	ground.set_room(&"hub")
	check(ground.add_item(&"card", &"chain", "", 2, Vector2(1, 2), 0.0, [] as Array[StringName], 2), "a level 2 card")
	check(ground.add_item(&"staff", &"star", "", 1, Vector2(3, 4), 9.0, [&"echo", &"", &"bolt"] as Array[StringName], 1, PackedInt32Array([3, 1, 2])), "a staff with its cards' levels")
	check(ground.add_item(&"staff", &"star", "", 1, Vector2(3, 4), 9.0, [&"echo", &"bolt"] as Array[StringName], 1, PackedInt32Array([2])), "levels shorter than its cards")
	check_equal(ground.levels_of(2), PackedInt32Array([2, 1]), "padded with the first level")
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	check_equal(bytes.size(), ground.size(), "its size is its bytes'")
	var read := GroundLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check(read.equals(ground), "the same")
	check_equal([read.level_of(0), read.levels_of(1)], [2, PackedInt32Array([3, 1, 2])], "the card's level and the staff's cards'")
	check_equal(ground.copy().level_of(0), 2, "a copy keeps it")
	var replay := Replay.new()
	replay.ground = ground
	var back: Replay = Replay.from_bytes(replay.to_bytes())
	check(back != null and back.ground.level_of(0) == 2, "a replay's header keeps it")
	var other: GroundLoadout = ground.copy()
	var level_one := GroundLoadout.new()
	level_one.set_room(&"hub")
	level_one.add_item(&"card", &"chain", "", 2, Vector2(1, 2), 0.0, [] as Array[StringName], 1)
	check(not level_one.equals(other), "a level 1 card is not the level 2 one")


func test_the_writers_and_the_decoder_refuse_a_level_past_the_top() -> void:
	var ground := GroundLoadout.new()
	check(not ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 0), "level 0")
	check(not ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], CardLevels.TOP + 1), "past the top")
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [&"bolt"] as Array[StringName], 1, PackedInt32Array([1, 2])), "more levels than cards")
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [&"bolt"] as Array[StringName], 1, PackedInt32Array([4])), "a card's level past the top")
	check_equal(ground.count(), 0, "nothing added")
	ground.add_item(&"card", &"bolt", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 3)
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	bytes[bytes.size() - 1] = 4
	check(GroundLoadout.new().decode_at(bytes, 0) != "", "a level 4 read off the wire refused")


## A staff moves whole (the owner, 2026-12-21: "Sigils should also drop with a staff"): a staff's
## sigils come back from the bytes and a copy (Replay format 31); the writers refuse too many or a
## sigil that is no id, as the decoder does.
func test_a_staffs_sigils_come_back_from_its_bytes() -> void:
	var ground := GroundLoadout.new()
	ground.set_room(&"hub")
	check(ground.add_item(&"staff", &"star", "", 1, Vector2(3, 4), 9.0, [&"bolt"] as Array[StringName], 1, PackedInt32Array(), [&"cast_when_hurt", &"cast_on_kill"] as Array[StringName]), "a staff with two sigils")
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [&"a", &"b", &"c", &"d"] as Array[StringName]), "more sigils than a staff holds")
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [&"no-id"] as Array[StringName]), "a sigil that is no id")
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	check_equal(bytes.size(), ground.size(), "its size is its bytes'")
	var read := GroundLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check(read.equals(ground), "the same")
	check_equal(read.sigils_of(0), [&"cast_when_hurt", &"cast_on_kill"] as Array[StringName], "its sigils")
	check_equal(ground.copy().sigils_of(0), [&"cast_when_hurt", &"cast_on_kill"] as Array[StringName], "a copy keeps them")
	# Past its sigils, the byte that says it was not rolled.
	bytes[bytes.size() - 1 - 1 - String("cast_on_kill").length() - 1 - String("cast_when_hurt").length() - 1] = GroundLoadout.MAX_SIGILS + 1
	check(read.decode_at(bytes, 0) != "", "a count past the most is refused")


func _numbers() -> StaffNumbers:
	var numbers := StaffNumbers.new()
	numbers.slots = 9
	numbers.max_mana = 240.123456789
	numbers.mana_regen = 17.5
	numbers.cooldown = 0.35
	numbers.wind_up = 0.05
	numbers.first_wait = 0.1
	numbers.spread = 2.5
	numbers.damage_mult = 1.15
	numbers.name = "Quick Wild staff"
	return numbers


func _with_rolled() -> GroundLoadout:
	var ground := GroundLoadout.new()
	ground.set_room(&"hub")
	ground.add_item(&"staff", &"star", "Quick Wild staff", 1, Vector2(3, 4), 9.0, [&"bolt", &"", &"echo"] as Array[StringName], 1, PackedInt32Array([2]), [&"cast_when_hurt"] as Array[StringName], _numbers())
	return ground


## Regression (found building #1489): a rolled staff left lying in the hub came back plain on a
## machine laying the ground again. A staff on the ground is carried whole: its rolled numbers and name
## come back from the bytes, a copy and a replay's header, every number to the bit (Replay format 32).
func test_a_rolled_staffs_numbers_come_back_from_its_bytes() -> void:
	var ground: GroundLoadout = _with_rolled()
	check_equal(ground.count(), 1, "a rolled staff")
	check(ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName]), "a premade one beside it")
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	check_equal(bytes.size(), ground.size(), "its size is its bytes'")
	var read := GroundLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check(read.equals(ground), "the same")
	check(read.rolled_of(0) != null and read.rolled_of(0).same_as(_numbers()), "its numbers and name: %s" % read.rolled_of(0))
	check_equal(read.rolled_of(0).max_mana, 240.123456789, "to the bit")
	check(read.rolled_of(1) == null, "the premade staff has none")
	check(ground.copy().rolled_of(0).same_as(_numbers()), "a copy keeps them")
	var replay := Replay.new()
	replay.ground = ground
	var back: Replay = Replay.from_bytes(replay.to_bytes())
	check(back != null and back.ground.equals(ground), "a replay's header keeps them")
	check(Replay.FORMAT >= 32, "since format 32")
	var plain := GroundLoadout.new()
	plain.set_room(&"hub")
	plain.add_item(&"staff", &"star", "Quick Wild staff", 1, Vector2(3, 4), 9.0, [&"bolt", &"", &"echo"] as Array[StringName], 1, PackedInt32Array([2]), [&"cast_when_hurt"] as Array[StringName])
	check(not plain.equals(_with_rolled()), "a plain staff is not the rolled one")
	var other: StaffNumbers = _numbers().with_damage(1.2)
	var reroll := GroundLoadout.new()
	reroll.set_room(&"hub")
	reroll.add_item(&"staff", &"star", "Quick Wild staff", 1, Vector2(3, 4), 9.0, [&"bolt", &"", &"echo"] as Array[StringName], 1, PackedInt32Array([2]), [&"cast_when_hurt"] as Array[StringName], other)
	check(not reroll.equals(_with_rolled()), "nor one rolled otherwise")
	var written: Array[StringName] = [&"slots"]
	written.append_array(GroundLoadout.ROLLED_FIELDS)
	written.sort()
	var fields: Array[StringName] = StaffNumbers.FIELDS.duplicate()
	fields.sort()
	check_equal(written, fields, "every number is written (a new one is a new format)")
	check_equal(8 * GroundLoadout.ROLLED_FIELDS.size(), 8 * 7, "seven floats, as its size counts")


func test_the_writers_refuse_rolled_numbers_the_decoder_would() -> void:
	var ground := GroundLoadout.new()
	var no_slots: StaffNumbers = _numbers()
	no_slots.slots = 0
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], no_slots), "no slots")
	var few: StaffNumbers = _numbers()
	few.slots = 2
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [&"bolt", &"bolt", &"bolt"] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], few), "more cards than its slots")
	var wild: StaffNumbers = _numbers()
	wild.cooldown = NAN
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], wild), "a number that is no number")
	var named: StaffNumbers = _numbers()
	named.name = "Staff-9"
	check(not ground.add_item(&"staff", &"star", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], named), "a name that is not letters and spaces")
	check_equal(ground.count(), 0, "nothing added")


## Bytes off the wire: every cut refused, a flag that is neither 0 nor 1, a number out of a staff's
## range, a name that is not letters and spaces, more cards than its slots; nothing changed.
func test_the_decoder_refuses_bad_rolled_numbers_and_changes_nothing() -> void:
	var bytes := PackedByteArray()
	_with_rolled().encode_into(bytes)
	for cut in bytes.size():
		var read: GroundLoadout = _sample()
		check(read.decode_at(bytes.slice(0, cut), 0) != "", "cut at %d refused" % cut)
		check(read.equals(_sample()), "cut at %d changed nothing" % cut)
	var name_length: int = _numbers().name.length()
	var flag_at: int = bytes.size() - 1 - name_length - 1 - 8 * GroundLoadout.ROLLED_FIELDS.size() - 1
	var slots_at: int = flag_at + 1
	var cooldown_at: int = slots_at + 1 + 8 * GroundLoadout.ROLLED_FIELDS.find(&"cooldown")
	var name_at: int = bytes.size() - name_length
	check_equal([bytes[flag_at], bytes[slots_at], bytes.decode_double(cooldown_at)], [1, 9, 0.35], "the bytes where the test reads them")
	var bad: PackedByteArray = bytes.duplicate()
	bad[flag_at] = 2
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a flag of 2 refused")
	bad = bytes.duplicate()
	bad[slots_at] = 0
	check(GroundLoadout.new().decode_at(bad, 0) != "", "no slots refused")
	bad = bytes.duplicate()
	bad[slots_at] = 2
	check(GroundLoadout.new().decode_at(bad, 0) != "", "fewer slots than its cards refused")
	bad = bytes.duplicate()
	bad.encode_double(cooldown_at, NAN)
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a cooldown that is no number refused")
	bad = bytes.duplicate()
	bad.encode_double(cooldown_at, 1e9)
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a cooldown out of range refused")
	bad = bytes.duplicate()
	bad[name_at] = 45
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a name with a '-' refused")
	bad = bytes.duplicate()
	bad[name_at - 1] = StaffNumbers.MOST_NAME + 1
	# Letters enough past it (a replay's header goes on), so only its length is refused.
	for i in StaffNumbers.MOST_NAME + 8:
		bad.append(65)
	check(GroundLoadout.new().decode_at(bad, 0) != "", "a name too long refused")
	bad[name_at - 1] = StaffNumbers.MOST_NAME
	check_equal(GroundLoadout.new().decode_at(bad, 0), "", "a name of the most letters read (the bytes past it are fine)")
	var read: GroundLoadout = _sample()
	bad = bytes.duplicate()
	bad[flag_at] = 7
	check(read.decode_at(bad, 0) != "" and read.equals(_sample()), "a refusal changes nothing")


## A staff with no rolled numbers is one byte past its sigils, so the item after it reads where it
## starts.
func test_an_item_after_a_staff_not_rolled_reads_where_it_starts() -> void:
	var ground := GroundLoadout.new()
	ground.set_room(&"hub")
	check(ground.add_item(&"staff", &"star", "", 1, Vector2(1, 2), 5.0, [&"bolt"] as Array[StringName]), "a premade staff")
	check(ground.add_item(&"staff", &"star", "Quick Wild staff", 1, Vector2(3, 4), 9.0, [&"echo"] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], _numbers()), "a rolled one after it")
	check(ground.add_item(&"card", &"bolt", "", 3, Vector2(5, 6), 0.0, [] as Array[StringName]), "a card after that")
	var bytes := PackedByteArray()
	ground.encode_into(bytes)
	check_equal(bytes.size(), ground.size(), "its size is its bytes'")
	var read := GroundLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check(read.equals(ground), "the same")
	check_equal([read.rolled_of(0) == null, read.rolled_of(1) != null, read.copies_of(2)], [true, true, 3], "each where it was")
