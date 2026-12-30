extends "res://tests/support/suite.gd"
## The meta progression a run plays by (core/sim/run_meta.gd, meta progression MP3a,
## docs/milestones/meta-progression.md, "Data in the run: `RunMeta`"): its sets sorted and each once,
## there and back through bytes that name each id by its place in the content's index, the strict
## decoder refusing what is not a whole valid meta, ids the content lacks dropped before a header;
## a replay's header carrying it; the frames service taking the held meta first (a circle run's), then
## the header's while a replay records or plays, then this machine's; the Tick handing it to the run
## (`Sim.meta`); and the Run area making it from the save.

const FramesScript := preload("res://core/sim/frames.gd")
const TickScript := preload("res://core/sim/tick.gd")

const SAVE_PATH: String = "user://test_run_meta.cfg"
## A content's index, sorted: what a made-up meta names its ids by.
const INDEX: PackedStringArray = ["altar", "bolt", "deed_boss", "fire", "full_purse", "pact_glass", "perk_greed", "wright"]

var _source_meta: RunMeta = null


func _source() -> RunMeta:
	return _source_meta


func before_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


## A meta of a little of everything.
func _made() -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(345)
	meta.host_seats = 0b0011
	meta.set_rank(&"full_purse", 2)
	meta.set_rank(&"fire", 1)
	meta.add(RunMeta.DEEDS, &"deed_boss")
	meta.add(RunMeta.BLUEPRINTS, &"fire")
	meta.add(RunMeta.BLUEPRINTS, &"bolt")
	meta.add(RunMeta.FOLK, &"wright")
	meta.add(RunMeta.PACTS, &"pact_glass")
	meta.add(RunMeta.PACTS_ON, &"pact_glass")
	meta.add(RunMeta.PERKS_ON, &"perk_greed")
	return meta


func test_the_sets_are_sorted_and_each_once() -> void:
	var meta := RunMeta.new()
	check(meta.is_empty(), "a meta made holds nothing")
	check(not meta.all_unlocked, "and unlocks nothing")
	check(meta.add(RunMeta.BLUEPRINTS, &"fire"), "a blueprint found")
	check(meta.add(RunMeta.BLUEPRINTS, &"bolt"), "another")
	check(not meta.add(RunMeta.BLUEPRINTS, &"fire"), "the same one twice is once")
	check_equal(meta.ids(RunMeta.BLUEPRINTS), [&"bolt", &"fire"] as Array[StringName], "sorted")
	check(not meta.add(&"codex_seen", &"fire"), "a set the run does not carry is refused")
	check(not meta.add(RunMeta.DEEDS, &"no/id"), "and what is no id")
	check(not meta.add(RunMeta.DEEDS, &""), "and an empty one")
	check(meta.remove(RunMeta.BLUEPRINTS, &"fire") and not meta.has(RunMeta.BLUEPRINTS, &"fire"), "taken out again")
	check(not meta.remove(RunMeta.BLUEPRINTS, &"fire"), "once")
	check(meta.set_rank(&"full_purse", 3) and meta.rank_of(&"full_purse") == 3, "a thing built to a rank")
	check(meta.set_rank(&"full_purse", 1) and meta.rank_of(&"full_purse") == 1, "its rank changed")
	check(not meta.set_rank(&"full_purse", RunMeta.MAX_RANK + 1), "a rank past a byte is refused")
	check(meta.set_rank(&"altar", 2), "another")
	check_equal(meta.built().keys(), [&"altar", &"full_purse"], "the things built, sorted")
	check(meta.set_rank(&"altar", 0) and meta.rank_of(&"altar") == 0, "rank 0 takes it away")
	meta.set_runedust(-5)
	check_equal(meta.runedust, 0, "Runedust is never below 0")
	meta.set_runedust(RunMeta.MAX_RUNEDUST + 9)
	check_equal(meta.runedust, RunMeta.MAX_RUNEDUST, "nor past its most")
	check(RunMeta.everything().all_unlocked and not RunMeta.everything().is_empty(), "everything: every pool whole")
	var made: RunMeta = _made()
	var copied: RunMeta = made.copy()
	check(copied.equals(made), "a copy is equal")
	copied.add(RunMeta.ISLETS, &"wright")
	copied.set_rank(&"full_purse", 3)
	check(not made.has(RunMeta.ISLETS, &"wright") and made.rank_of(&"full_purse") == 2, "and its own")
	check(not copied.equals(made), "and no longer equal")


func test_the_bytes_come_back_by_the_index() -> void:
	var meta: RunMeta = _made()
	var bytes := PackedByteArray([7])
	check_equal(meta.encode_into(bytes, INDEX), "", "written")
	var back := RunMeta.new()
	check_equal(back.decode_at(bytes, 1, INDEX), "", "read back")
	check(back.equals(meta), "the same meta: %s" % back)
	check_equal(back.read_to, bytes.size(), "to its end")
	var checked := RunMeta.new()
	check_equal(checked.check_at(bytes, 1), "", "checked without the index")
	check_equal(checked.read_to, bytes.size(), "to the same end")
	check(checked.is_empty(), "and nothing taken by the check")
	check_equal(RunMeta.new().to_bytes(INDEX).size(), RunMeta.EMPTY_BYTES, "a meta of nothing takes its few bytes")
	check(RunMeta.everything().to_bytes(PackedStringArray()).size() == RunMeta.EMPTY_BYTES, "everything names no id, so needs no index")
	var everything := RunMeta.new()
	everything.decode_at(RunMeta.everything().to_bytes(PackedStringArray()), 0, PackedStringArray())
	check(everything.equals(RunMeta.everything()), "and comes back")
	# An id the index lacks is never written (`known_in` drops it first).
	var stray: RunMeta = _made()
	stray.add(RunMeta.ISLETS, &"gone")
	var out := PackedByteArray([1, 2])
	check(stray.encode_into(out, INDEX) != "", "an id the content has not is refused")
	check_equal(out, PackedByteArray([1, 2]), "and nothing is written")
	var known: RunMeta = stray.known_in(INDEX)
	check(known.equals(_made()), "known_in drops it, and keeps the rest")
	var gone_built: RunMeta = _made()
	gone_built.set_rank(&"gone", 1)
	check_equal(gone_built.known_in(INDEX).rank_of(&"gone"), 0, "a thing built the content no longer has too")


func test_a_runedust_and_ids_past_a_byte_take_varints() -> void:
	var index := PackedStringArray()
	for i in 300:
		index.append("id_%03d" % i)
	var meta := RunMeta.new()
	meta.set_runedust(200000)
	meta.add(RunMeta.DEEDS, &"id_005")
	meta.add(RunMeta.DEEDS, &"id_299")
	var bytes: PackedByteArray = meta.to_bytes(index)
	var back := RunMeta.new()
	check_equal(back.decode_at(bytes, 0, index), "", "read")
	check(back.equals(meta), "the same: %s" % back)


func test_the_decoder_refuses_bad_bytes() -> void:
	var good: PackedByteArray = _made().to_bytes(INDEX)
	# flags, seats, Runedust (345: two bytes), then the things built: count, then each index and rank.
	var built_at: int = 4
	var cases: Dictionary = {}
	cases["empty"] = PackedByteArray()
	cases["cut short"] = good.slice(0, good.size() - 1)
	var flags: PackedByteArray = good.duplicate()
	flags[0] = 2
	cases["an unknown flag"] = flags
	var seats: PackedByteArray = good.duplicate()
	seats[1] = 0x10
	cases["a fifth seat"] = seats
	var long_dust: PackedByteArray = PackedByteArray([0, 0, 0x81, 0x00])
	long_dust.append_array(good.slice(4))
	cases["a varint longer than it needs"] = long_dust
	var huge_dust: PackedByteArray = PackedByteArray([0, 0, 0xff, 0xff, 0xff, 0xff, 0x01])
	huge_dust.append_array(good.slice(4))
	cases["Runedust past its most"] = huge_dust
	# The things built: fire (3) at rank 1, then full_purse (4) at rank 2.
	check_equal(good.decode_u16(built_at), 2, "two things built")
	var order: PackedByteArray = good.duplicate()
	order[built_at + 2] = 4
	order[built_at + 4] = 3
	cases["ids out of order"] = order
	var twice: PackedByteArray = good.duplicate()
	twice[built_at + 4] = 3
	cases["an id named twice"] = twice
	var rank: PackedByteArray = good.duplicate()
	rank[built_at + 3] = 0
	cases["a rank of 0"] = rank
	var long_id: PackedByteArray = good.slice(0, built_at + 2)
	long_id.append_array(PackedByteArray([0x83, 0x00]))
	long_id.append_array(good.slice(built_at + 3))
	cases["an id's varint longer than it needs"] = long_id
	var past: PackedByteArray = good.duplicate()
	past[built_at + 4] = INDEX.size()
	cases["an id past the index"] = past
	var count: PackedByteArray = good.duplicate()
	count.encode_u16(built_at, 3)
	cases["more things built than there are"] = count
	for name: String in cases:
		var meta: RunMeta = _made()
		var problem: String = meta.decode_at(cases[name], 0, INDEX)
		check(problem != "", "%s is refused" % name)
		check(meta.equals(_made()), "%s changes nothing" % name)
	check(RunMeta.new().check_at(past, 0) == "", "an id past the index is only seen with it")
	check(RunMeta.new().check_at(rank, 0) != "", "a rank of 0 is seen without it")
	check(RunMeta.new().check_at(order, 0) != "", "and ids out of order")
	var no_id := PackedStringArray(INDEX)
	no_id[3] = "fi re"
	check(RunMeta.new().decode_at(good, 0, no_id) != "", "an index naming what is no id reads none")
	var too_long := PackedByteArray([0, 0, 0, 0, 0])
	too_long.encode_u16(3, RunMeta.MAX_BYTES)
	for i in RunMeta.MAX_BYTES:
		# Each index two bytes, rising: 128, 129, ...
		too_long.append(((128 + i) & 0x7f) | 0x80)
		too_long.append((128 + i) >> 7)
		too_long.append(1)
	check(RunMeta.new().check_at(too_long, 0) != "", "more than its most bytes is refused")


func test_the_content_s_index_is_every_id_sorted_once() -> void:
	var index: PackedStringArray = RunMeta.index_of(root.get_node("Registry"))
	check(index.size() > 100, "the content's ids (%d)" % index.size())
	check(index.has("full_purse") and index.has("fire"), "a hub entry's and a card's")
	var sorted: PackedStringArray = index.duplicate()
	sorted.sort()
	check_equal(index, sorted, "sorted")
	var once := {}
	for id in index:
		once[id] = true
	check_equal(once.size(), index.size(), "each once")
	check(index.size() <= RunMeta.MAX_IDS, "within two-byte counts")
	check(RunMeta.index_of(null).is_empty(), "no registry: none")


func test_a_replay_carries_the_meta_in_its_header() -> void:
	check(Replay.new().meta_of(PackedStringArray()).equals(RunMeta.everything()), "a replay made holds everything")
	var replay := Replay.new()
	replay.unlocks = RunUnlocks.of([&"deeper"] as Array[StringName])
	check_equal(replay.write_meta(_made(), INDEX), "", "set")
	var back: Replay = Replay.from_bytes(replay.to_bytes())
	check(back != null, "a valid replay")
	if back == null:
		return
	check(not back.meta_known(), "read only with the index")
	check(back.meta_of(INDEX) != null and back.meta_of(INDEX).equals(_made()), "the header's meta comes back")
	check(back.unlocks.equals(replay.unlocks), "beside the unlocks")
	var header: Replay = Replay.from_bytes(replay.header_bytes())
	check(header != null and header.meta_of(INDEX).equals(_made()), "and from the header alone (a live replay's)")
	var short: Replay = Replay.from_bytes(replay.to_bytes())
	check(short.meta_of(INDEX.slice(0, 3)) == null, "an index without its ids reads none")
	var copy: RunMeta = back.meta_of(INDEX)
	copy.add(RunMeta.ISLETS, &"wright")
	check(not back.meta_of(INDEX).has(RunMeta.ISLETS, &"wright"), "a copy each time")
	check(replay.write_meta(_made(), INDEX.slice(0, 3)) != "", "a meta naming ids the index lacks is not set")
	check(replay.meta_of(INDEX).equals(_made()), "and the header keeps its own")
	# The meta's flags byte: after the meta come the saved run's length (none) and the tick count.
	var bad: PackedByteArray = replay.to_bytes()
	var flags_at: int = bad.size() - 8 - _made().to_bytes(INDEX).size()
	check_equal(bad[flags_at], 0, "the meta's flags byte")
	bad[flags_at] = 0x02
	var refused := Replay.new()
	check(refused.decode(bad) != "", "a bad meta refuses the replay")
	check(refused.meta_of(PackedStringArray()).equals(RunMeta.everything()), "and leaves it as made")


func test_frames_take_the_held_meta_then_the_replay_s_then_the_game_s() -> void:
	var frames: FramesScript = FramesScript.new()
	check(frames.next_run_meta().equals(RunMeta.everything()), "no source: everything (a test's, a bot's)")
	_source_meta = _made()
	frames.set_meta_source(_source)
	check(frames.next_run_meta().equals(_made()), "this machine's, from the game")
	var first: RunMeta = frames.next_run_meta()
	first.add(RunMeta.ISLETS, &"wright")
	check(not frames.next_run_meta().has(RunMeta.ISLETS, &"wright"), "a copy each time")
	var replay := Replay.new()
	replay.write_meta(RunMeta.new(), INDEX)
	frames.set(&"_tape", ReplayTape.playing(replay))
	check(frames.next_run_meta().is_empty(), "the replay's: the host's save, never this machine's")
	var bought: RunMeta = _made()
	bought.set_rank(&"full_purse", 3)
	frames.hold_meta(bought)
	bought.set_rank(&"full_purse", 1)
	check_equal(frames.next_run_meta().rank_of(&"full_purse"), 3, "the hub's held meta first (a circle run's), a copy held")
	frames.hold_meta(null)
	check(frames.next_run_meta().is_empty(), "held no longer: the header's again")
	frames.set(&"_tape", null)
	frames.free()


func test_a_recording_writes_the_game_s_meta_and_drops_the_held() -> void:
	var frames: FramesScript = FramesScript.new()
	# No registry: the content's index is empty, so the game's meta names no id.
	var meta := RunMeta.new()
	meta.set_runedust(12)
	_source_meta = meta
	frames.set_meta_source(_source)
	var held: RunMeta = RunMeta.new()
	held.set_runedust(99)
	frames.hold_meta(held)
	var replay: Replay = frames.record(&"hub_requested", 0, 77)
	check_equal(replay.meta_of(PackedStringArray()).runedust, 12, "a recording begun writes the game's in its header")
	check_equal(frames.next_run_meta().runedust, 12, "and drops what was held: the hub starts again")
	frames.hold_meta(held)
	check_equal(frames.next_run_meta().runedust, 99, "held while it records: a purchase reaches the circle's run")
	_source_meta = RunMeta.new()
	frames.hold_meta(null)
	check_equal(frames.next_run_meta().runedust, 12, "while it records, the header's, though the save changed")
	frames.stop_recording()
	check_equal(frames.next_run_meta().runedust, 0, "no replay: this machine's again")
	frames.hold_meta(held)
	frames.call(&"_on_main_menu_requested", 0)
	check_equal(frames.next_run_meta().runedust, 0, "the main menu drops what was held")
	# An id the content has not never reaches a header.
	var stray := RunMeta.new()
	stray.set_runedust(3)
	stray.add(RunMeta.DEEDS, &"gone")
	_source_meta = stray
	var kept: Replay = frames.record(&"hub_requested", 0, 78)
	var header: RunMeta = kept.meta_of(PackedStringArray())
	check(header.runedust == 3 and header.ids(RunMeta.DEEDS).is_empty(), "an id the content has not is dropped, the rest kept")
	frames.stop_recording()
	# A run begun anew by the game (the hub after a run) drops what was held, recorded or not.
	frames.hold_meta(held)
	frames.restart(&"hub_requested", 0)
	frames.call(&"_begin_anew")
	check_equal(frames.next_run_meta().runedust, 3, "the hub begun anew takes the save again")
	frames.free()


func test_a_replay_naming_ids_the_content_lacks_is_not_played() -> void:
	var frames: FramesScript = FramesScript.new()
	var replay := Replay.new()
	check_equal(replay.write_meta(_made(), INDEX), "", "set by another content's index")
	var bytes: PackedByteArray = replay.to_bytes()
	check(not frames.play(Replay.from_bytes(bytes)), "here (no registry, an index of none) it is not played")
	check(not frames.is_playing(), "nothing plays")
	frames.free()


func test_the_tick_hands_the_run_its_meta() -> void:
	var frames: FramesScript = root.get_node("Frames") as FramesScript
	var tick: TickScript = root.get_node("Tick") as TickScript
	var source: Callable = frames.get(&"_meta_source")
	var meta := RunMeta.new()
	meta.set_runedust(5)
	_source_meta = meta
	frames.set_meta_source(_source)
	tick.begin_run()
	check_equal(tick.sim.meta.runedust, 5, "a run's start takes this machine's")
	var held := RunMeta.new()
	held.set_runedust(8)
	frames.hold_meta(held)
	tick.begin_run()
	check_equal(tick.sim.meta.runedust, 8, "or the held one, a circle run's")
	frames.hold_meta(null)
	var replay := Replay.new()
	replay.write_meta(RunMeta.new(), PackedStringArray())
	frames.set(&"_tape", ReplayTape.playing(replay))
	tick.begin_run()
	check(tick.sim.meta.is_empty(), "a replay's start, the header's: a guest's own save changes nothing")
	frames.set(&"_tape", null)
	frames.set_meta_source(source)
	tick.begin_run()


func test_the_run_area_makes_the_meta_from_the_save() -> void:
	var run: Node = root.get_node("Run")
	var before: SaveFile = run.get(&"save") as SaveFile
	run.set(&"save", null)
	check((run.call(&"meta_now") as RunMeta).equals(RunMeta.everything()), "no save chosen: everything (a test, a bot)")
	var save := SaveFile.new(SAVE_PATH)
	save.add_runedust(40)
	save.raise_meta_rank(&"full_purse", 2)
	save.raise_meta_rank(&"long_gone_entry", 1)
	save.add_meta_id(SaveMeta.BLUEPRINTS, &"fire")
	save.add_meta_id(SaveMeta.DEEDS, &"long_gone_deed")
	save.add_meta_id(SaveMeta.CODEX_SEEN, &"fire")
	run.set(&"save", save)
	var meta: RunMeta = run.call(&"meta_now")
	check(not meta.all_unlocked, "a save's meta unlocks only what it holds")
	check_equal(meta.runedust, 40, "its Runedust")
	check_equal(meta.rank_of(&"full_purse"), 2, "its ranks")
	check(meta.has(RunMeta.BLUEPRINTS, &"fire"), "its blueprints found")
	check_equal(meta.rank_of(&"long_gone_entry"), 0, "an entry the content no longer has is dropped")
	check(meta.ids(RunMeta.DEEDS).is_empty(), "and a deed")
	check_equal(meta.to_bytes(RunMeta.index_of(root.get_node("Registry"))).size() > RunMeta.EMPTY_BYTES, true, "what is left fits a header")
	var empty := SaveFile.new("user://test_run_meta_none.cfg")
	run.set(&"save", empty)
	check((run.call(&"meta_now") as RunMeta).is_empty(), "a new save: nothing")
	run.set(&"save", before)


## The seats that woke a run's last foe (`waking`): in the flags byte's high half, each told apart from everything unlocked.
func test_who_woke_the_last_foe_travels_with_it() -> void:
	var meta: RunMeta = _made()
	meta.waking = 0b1010
	var back := RunMeta.new()
	check_equal(back.decode_at(meta.to_bytes(INDEX), 0, INDEX), "", "read")
	check(back.equals(meta) and back.waking == 0b1010 and not back.all_unlocked, "there and back")
	check(meta.copy().waking == 0b1010 and not meta.equals(_made()), "copied, and compared")
	var alone := RunMeta.new()
	alone.waking = 1
	check(not alone.is_empty(), "it is something")
	check_equal(alone.to_bytes(INDEX).size(), RunMeta.EMPTY_BYTES, "and takes no more bytes")


func test_a_last_foe_that_waits_comes_for_a_party_that_woke_it() -> void:
	var run := RunDefinition.new()
	run.last_foe = &"wizard"
	var deed := DeedRule.new()
	deed.id = &"deed_boss"
	var deeds: Array[Resource] = [deed]
	var none := RunMeta.new()
	check_equal(run.last_foe_for(none, deeds), &"wizard", "one that waits for nobody comes")
	run.last_foe_waits = true
	check_equal(run.last_foe_for(_made(), deeds), &"", "a deed that wakes nothing")
	deed.wakes = true
	check_equal(run.last_foe_for(none, deeds), &"", "a party that never did it")
	check_equal(run.last_foe_for(null, deeds), &"", "nor with no meta")
	check_equal(run.last_foe_for(_made(), deeds), &"wizard", "the host's save has done it")
	none.waking = 0b0100
	check_equal(run.last_foe_for(none, deeds), &"wizard", "or a guest's")


func test_beating_the_favourite_is_what_wakes_it() -> void:
	var waking: Array[StringName] = []
	for resource: Resource in root.get_node("Registry").call("get_all", &"meta"):
		var deed := resource as DeedRule
		if deed != null and deed.wakes:
			waking.append(deed.id)
			check(deed.conditions.size() == 1 and deed.conditions[0].fact == &"bosses_down" and deed.conditions[0].id == &"favourite", "the Favourite downed, won or lost after it")
	check_equal(waking, [&"favourite_downed"] as Array[StringName], "one deed")
