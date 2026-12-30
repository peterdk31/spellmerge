extends "res://tests/support/suite.gd"
## The replay (core/sim/replay.gd, online-ready N2): its header (with the run's rules since N11, and
## what the run takes along since the online lobby: the players' loadouts, items I4) and
## ticks there and back through bytes and a file in user://replays/, and the strict decoder rejecting
## what is not a whole valid replay.


func _frames() -> Array[InputFrame]:
	var out: Array[InputFrame] = []
	for seat in 4:
		var frame := InputFrame.new()
		frame.seat = seat
		out.append(frame)
	return out


## A player: two bolts in the card bag, `curl` with a bolt on RB and `star` in the staff bag.
func _player() -> PlayerLoadout:
	var made := PlayerLoadout.new()
	made.add_stack(&"cards", &"bolt", 2)
	made.add_staff(0, &"curl", [&"bolt", &""] as Array[StringName])
	made.add_staff(4, &"star", [&"dash"] as Array[StringName])
	made.set_hands(PackedInt32Array([0, PlayerLoadout.NO_STAFF]))
	return made


## A content's index, and a meta of a hub entry built and a deed done (meta progression MP3a).
const META_INDEX: PackedStringArray = ["deed_boss", "fire", "full_purse"]


func _meta() -> RunMeta:
	var meta := RunMeta.new()
	meta.set_rank(&"full_purse", 2)
	meta.add(RunMeta.DEEDS, &"deed_boss")
	meta.set_runedust(30)
	return meta


## A replay of three ticks: seats 0 and 2 walk and press, seat 2 sends a command on the second.
func _made() -> Replay:
	var replay := Replay.new()
	replay.build = "dev 0123abcd"
	replay.content = -42
	replay.run_seed = 0x1234_5678_9abc
	replay.start = &"hub_requested"
	replay.starter = 2
	replay.seats = 0b0101
	replay.rules.shot_cap = 750
	replay.rules.hit_work = 4000
	replay.rules.fire_shots = 0
	replay.rules.hit_stop = 0
	replay.party.put(2, _player())
	replay.unlocks = RunUnlocks.of([&"deeper"] as Array[StringName])
	replay.write_meta(_meta(), META_INDEX)
	var frames: Array[InputFrame] = _frames()
	for tick in 3:
		frames[0].set_move(Vector2(1.0, 0.0).rotated(tick))
		frames[0].press(tick % 4)
		frames[2].clear()
		frames[2].set_aim(Vector2.UP)
		if tick == 1:
			frames[2].add_command(&"reward_pick_requested", [4, 1])
		replay.add_tick(frames, 0b0101)
		frames[0].pressed_bits = 0
	return replay


func test_a_replay_comes_back_from_its_bytes() -> void:
	var replay := _made()
	var back: Replay = Replay.from_bytes(replay.to_bytes())
	check(back != null, "valid")
	if back == null:
		return
	check_equal(back.build, "dev 0123abcd", "the build")
	check_equal(back.content, -42, "the content")
	check_equal(back.run_seed, 0x1234_5678_9abc, "the seed")
	check_equal(back.start, &"hub_requested", "how it started")
	check_equal(back.starter, 2, "who started it")
	check_equal(back.seats, 0b0101, "the seats")
	check_equal(str(back.rules), str(replay.rules), "the run's rules")
	check(back.rules.equals(replay.rules), "every rule")
	check_equal(back.party.seats(), 0b0100, "what the run takes along: seat 2's loadout")
	check(back.party.of(2) != null and back.party.of(2).equals(_player()), "its bags, staffs and hands")
	check(back.unlocks.equals(replay.unlocks), "the save flags the run plays by (run generation RG6)")
	check(back.meta_of(META_INDEX) != null and back.meta_of(META_INDEX).equals(_meta()), "the meta progression it plays by (MP3a)")
	check_equal(back.tick_count(), 3, "every tick")
	var a: Array[InputFrame] = _frames()
	var b: Array[InputFrame] = _frames()
	for tick in 3:
		check_equal(back.read_tick(tick, b), replay.read_tick(tick, a), "tick %d: the same seats" % tick)
		for seat in 4:
			check_equal(b[seat].to_bytes(), a[seat].to_bytes(), "tick %d seat %d: the same frame" % [tick, seat])
	back.read_tick(1, b)
	check_equal(b[2].commands, [[&"reward_pick_requested", 4, 1]], "a command at its tick")
	check(b[1].move == Vector2i.ZERO and b[1].commands.is_empty(), "a seat with no frame reads cleared")
	check_equal(back.read_tick(3, b), -1, "no tick past the end")
	check_equal(back.to_bytes(), replay.to_bytes(), "the same bytes again")


func test_the_decoder_rejects_bad_replays() -> void:
	var good: PackedByteArray = _made().to_bytes()
	var cases: Dictionary = {}
	cases["empty"] = PackedByteArray()
	cases["cut short"] = good.slice(0, good.size() - 1)
	var longer: PackedByteArray = good.duplicate()
	longer.append(0)
	cases["a byte left over"] = longer
	var magic: PackedByteArray = good.duplicate()
	magic[0] = 0x58
	cases["not a replay"] = magic
	var format: PackedByteArray = good.duplicate()
	format[4] = Replay.FORMAT + 1
	cases["another format"] = format
	var before_ground: PackedByteArray = good.duplicate()
	before_ground[4] = 7
	cases["format 7 (before the ground)"] = before_ground
	var before_unlocks: PackedByteArray = good.duplicate()
	before_unlocks[4] = 8
	cases["format 8 (before the unlocks)"] = before_unlocks
	var before_hub_start: PackedByteArray = good.duplicate()
	before_hub_start[4] = 10
	cases["format 10 (its starts numbered as before crypt rework CR-S)"] = before_hub_start
	var before_meta: PackedByteArray = good.duplicate()
	before_meta[4] = 28
	cases["format 28 (before the meta)"] = before_meta
	# The meta ends the header, before the saved run's length and its tick count; the unlocks come before it: their count, the
	# flag's length, its text.
	var meta_at: int = _made().header_bytes().size() - 8 - _made().meta_bytes().size()
	var unlocks_at: int = meta_at - 8
	var meta_flags: PackedByteArray = good.duplicate()
	meta_flags[meta_at] = 0x02
	cases["a meta of unknown flags"] = meta_flags
	var meta_seats: PackedByteArray = good.duplicate()
	meta_seats[meta_at + 1] = 0x10
	cases["a meta of a fifth seat"] = meta_seats
	# The saved run's length, after the meta (run saves RS2): none for a start that continues none.
	var run_at: int = meta_at + _made().meta_bytes().size()
	var run_none: PackedByteArray = good.duplicate()
	run_none[run_at] = 1
	cases["a saved run with a start that continues none"] = run_none
	var run_long: PackedByteArray = good.duplicate()
	run_long.encode_u32(run_at, 0xffffffff)
	cases["a saved run longer than the file"] = run_long
	var no_run: Replay = _made()
	no_run.start = Replay.CONTINUES
	cases["a continuing start with no saved run"] = no_run.to_bytes()
	var bad_run: Replay = _made()
	bad_run.start = Replay.CONTINUES
	bad_run.checkpoint_bytes = "{\"version\":1}".to_ascii_buffer()
	cases["a saved run that is none"] = bad_run.to_bytes()
	var format_37: PackedByteArray = good.duplicate()
	format_37[4] = 37
	cases["format 37 (before the saved run)"] = format_37
	var unlock_count: PackedByteArray = good.duplicate()
	unlock_count[unlocks_at] = RunUnlocks.MAX_FLAGS + 1
	cases["more unlocks than there may be"] = unlock_count
	var unlock_text: PackedByteArray = good.duplicate()
	unlock_text[unlocks_at + 2] = 0x2f
	cases["an unlock that is no flag (a slash)"] = unlock_text
	var older: PackedByteArray = good.duplicate()
	older[4] = 1
	cases["format 1 (before the rules)"] = older
	var build_end: int = 6 + good[5]
	var start: PackedByteArray = good.duplicate()
	start[build_end + 16] = 7
	cases["an unknown start"] = start
	# The first start past the list (crypt rework CR-S took one out: format 11 has two).
	var past: PackedByteArray = good.duplicate()
	past[build_end + 16] = Replay.STARTS.size()
	cases["a start past the list"] = past
	var starter: PackedByteArray = good.duplicate()
	starter[build_end + 17] = 4
	cases["starter 4"] = starter
	# The rules: shot cap, hit work, fire shots (three 32-bit numbers).
	var rules_at: int = build_end + 19
	var no_cap: PackedByteArray = good.duplicate()
	no_cap.encode_u32(rules_at, 0)
	cases["a shot cap of 0"] = no_cap
	var huge_cap: PackedByteArray = good.duplicate()
	huge_cap.encode_u32(rules_at, SessionRules.MAX_SHOT_CAP + 1)
	cases["a shot cap past the most"] = huge_cap
	var no_work: PackedByteArray = good.duplicate()
	no_work.encode_u32(rules_at + 4, 0)
	cases["no hit work"] = no_work
	var fires: PackedByteArray = good.duplicate()
	fires.encode_u32(rules_at + 8, 0x8000_0000)
	cases["fire shots past the most"] = fires
	var bag_rule: PackedByteArray = good.duplicate()
	bag_rule.encode_u32(rules_at + 16, SessionRules.MAX_BAG + 1)
	cases["a card bag past the most"] = bag_rule
	# What is taken along: a byte of seats (only seat 2), then its loadout: the section count, then
	# the bags' tag, length (2 bytes), bag count, and the first bag's name (its length, "cards").
	# (The loadout's own decoder is tests/core/test_player_loadout.gd's.)
	var carry_at: int = rules_at + SessionRules.BYTES
	var carry_bytes := PackedByteArray()
	_made().party.encode_into(carry_bytes)
	var carry_seats: PackedByteArray = good.duplicate()
	carry_seats[carry_at] = 0x14
	cases["a loadout of a seat past the four"] = carry_seats
	var sections: PackedByteArray = good.duplicate()
	sections[carry_at + 1] = PlayerLoadout.SECTIONS.size() + 1
	cases["a loadout of more sections than it knows"] = sections
	var unknown: PackedByteArray = good.duplicate()
	unknown[carry_at + 2] = 9
	cases["a section nobody knows"] = unknown
	var not_id: PackedByteArray = good.duplicate()
	not_id[carry_at + 7] = 0x2f
	cases["a bag whose name is no id (a slash)"] = not_id
	var long_id: PackedByteArray = good.duplicate()
	long_id[carry_at + 6] = 200
	cases["a bag's name longer than the header"] = long_id
	var ticks: PackedByteArray = good.duplicate()
	ticks.encode_u32(carry_at + carry_bytes.size(), 4)
	cases["more ticks than it holds"] = ticks
	var frame_seat: PackedByteArray = good.duplicate()
	# The first tick: its seats byte, then seat 0's length (2 bytes) and frame; the frame's seat byte.
	var first: int = carry_at + carry_bytes.size() + 4
	frame_seat[first + 3 + 1] = 1
	cases["a frame under another seat"] = frame_seat
	var frame_bad: PackedByteArray = good.duplicate()
	frame_bad[first + 3] = InputFrame.VERSION + 1
	cases["a frame of another version"] = frame_bad
	var mask: PackedByteArray = good.duplicate()
	mask[first] = 0x20
	cases["an unknown bit in a tick"] = mask
	for name: String in cases:
		var replay := Replay.new()
		check(replay.decode(cases[name]) != "", "%s is rejected" % name)
		check(replay.tick_count() == 0 and replay.build == "" and replay.rules.equals(SessionRules.defaults()) and replay.party.is_empty() and replay.unlocks.is_empty() and replay.checkpoint_bytes.is_empty() and replay.meta_of(PackedStringArray()).equals(RunMeta.everything()), "%s leaves it empty" % name)
	check(Replay.from_bytes(good) != null, "the good one is not")


func test_random_bytes_never_break_the_decoder() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var good: PackedByteArray = _made().to_bytes()
	for i in 1000:
		var bytes: PackedByteArray = good.duplicate()
		bytes[rng.randi() % bytes.size()] = rng.randi() % 256
		var replay := Replay.new()
		if replay.decode(bytes) == "":
			check_equal(replay.to_bytes(), bytes, "an accepted replay is exactly its bytes")


## A replay that grows while it plays (netcode spike S1): its header alone reads back as a replay of
## no ticks, and its ticks added one by one from their bytes make the same replay again.
func test_a_replay_grows_from_its_header_and_its_ticks_bytes() -> void:
	var replay := _made()
	var live: Replay = Replay.from_bytes(replay.header_bytes())
	check(live != null, "the header alone is a replay")
	if live == null:
		return
	check_equal(live.tick_count(), 0, "of no ticks")
	check(live.build == replay.build and live.content == replay.content and live.run_seed == replay.run_seed and live.seats == replay.seats, "with the whole header")
	check(live.rules.equals(replay.rules), "and its rules")
	check(live.party.equals(replay.party), "and what the run takes along")
	for tick in replay.tick_count():
		check_equal(live.add_tick_bytes(replay.tick_bytes(tick)), "", "tick %d is added" % tick)
	check_equal(live.to_bytes(), replay.to_bytes(), "the same replay, tick for tick")
	check(replay.tick_bytes(-1).is_empty() and replay.tick_bytes(3).is_empty(), "no bytes for a tick it does not hold")


## A tick added from bytes is checked as a file's ticks are: a bad one is refused whole, and the
## replay keeps the ticks it had.
func test_a_tick_from_bytes_is_checked_as_a_files() -> void:
	var source := _made()
	var good: PackedByteArray = source.tick_bytes(1)
	var cases: Dictionary = {}
	cases["empty"] = PackedByteArray()
	cases["cut short"] = good.slice(0, good.size() - 1)
	var longer: PackedByteArray = good.duplicate()
	longer.append(0)
	cases["a byte left over"] = longer
	var mask: PackedByteArray = good.duplicate()
	mask[0] = 0x20
	cases["an unknown bit"] = mask
	var seat: PackedByteArray = good.duplicate()
	# The seats byte, seat 0's length (2 bytes), then its frame: its version, its seat.
	seat[4] = 1
	cases["a frame under another seat"] = seat
	var version: PackedByteArray = good.duplicate()
	version[3] = InputFrame.VERSION + 1
	cases["a frame of another version"] = version
	var length: PackedByteArray = good.duplicate()
	length.encode_u16(1, 0xffff)
	cases["a frame longer than its bytes"] = length
	for name: String in cases:
		var replay: Replay = Replay.from_bytes(source.header_bytes())
		replay.add_tick_bytes(source.tick_bytes(0))
		check(replay.add_tick_bytes(cases[name]) != "", "%s is refused" % name)
		check_equal(replay.tick_count(), 1, "%s: the ticks it had stay" % name)
		check_equal(replay.add_tick_bytes(good), "", "%s: a good tick is still taken after" % name)
		check_equal(replay.tick_bytes(1), good, "%s: and it is that tick" % name)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var fuzzed: Replay = Replay.from_bytes(source.header_bytes())
	for i in 1000:
		var bytes: PackedByteArray = good.duplicate()
		bytes[rng.randi() % bytes.size()] = rng.randi() % 256
		if rng.randi() % 4 == 0:
			bytes = bytes.slice(0, rng.randi() % bytes.size())
		var before: int = fuzzed.tick_count()
		if fuzzed.add_tick_bytes(bytes) == "":
			check_equal(fuzzed.tick_bytes(before), bytes, "an accepted tick is exactly its bytes")
		else:
			check_equal(fuzzed.tick_count(), before, "a refused tick adds nothing")
	check(Replay.from_bytes(fuzzed.to_bytes()) != null, "whatever it took is a valid replay")


func test_a_replay_is_saved_and_opened_in_user_replays() -> void:
	var replay := _made()
	check_equal(replay.save("test_round_trip"), OK, "saved")
	check(FileAccess.file_exists("user://replays/test_round_trip.replay"), "under user://replays/")
	var back: Replay = Replay.open("test_round_trip")
	check(back != null and back.to_bytes() == replay.to_bytes(), "opened as it was")
	check(Replay.open("no_such_replay") == null, "a missing one is null")
	check_equal(replay.save("../escape"), ERR_INVALID_PARAMETER, "a name is an id, never a path")
	check_equal(replay.save(""), ERR_INVALID_PARAMETER, "and never empty")
	check(Replay.open("../test_round_trip") == null, "nor when opening")
	var file: FileAccess = FileAccess.open("user://replays/test_broken.replay", FileAccess.WRITE)
	file.store_buffer(PackedByteArray([1, 2, 3]))
	file.close()
	check(Replay.open("test_broken") == null, "a broken file is not a replay")
	DirAccess.remove_absolute("user://replays/test_round_trip.replay")
	DirAccess.remove_absolute("user://replays/test_broken.replay")


func test_the_content_hash_follows_the_ids() -> void:
	var registry: Node = root.get_node_or_null("Registry")
	check(registry != null, "the registry")
	if registry == null:
		return
	var here: int = Replay.content_of(registry)
	check(here != 0, "the content has a hash")
	check_equal(Replay.content_of(registry), here, "the same content, the same hash")
	check(Replay.build_of() != "", "the build names itself")


func test_the_run_seed_deals_the_same_seeds() -> void:
	var replay := Replay.new()
	replay.run_seed = 77
	var tape := ReplayTape.recording(replay)
	var first: Array[int] = [tape.next_run_seed(), tape.next_run_seed()]
	var again_tape := ReplayTape.playing(replay)
	var again: Array[int] = [again_tape.next_run_seed(), again_tape.next_run_seed()]
	check_equal(again, first, "the same seeds in the same order, recorded and played")
	check(first[0] != first[1], "each run its own")
	replay.rules.shot_cap = 321
	var rules: SessionRules = tape.run_rules()
	rules.shot_cap = 5
	check_equal(tape.run_rules().shot_cap, 321, "each run takes a copy of the replay's rules")

