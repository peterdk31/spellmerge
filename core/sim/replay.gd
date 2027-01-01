class_name Replay
extends RefCounted
## A recorded run (online-ready N2, docs/milestones/online-ready.md): how it started and every
## seat's input frame at every tick, inputs only. Played back from the same start it gives the same
## game, tick for tick (the frames service records and plays one: `Frames.record`, `Frames.play`).
## A bug report can carry one (a later intake task); the determinism tests play the real game
## through one (tests/core/test_replay_game.gd).
##
## - **The header:** the build (`build`: its version and commit), the content (`content`: a hash of
##   every content id, `content_of`), the run's seed (`run_seed`: the runs it starts deal theirs
##   from it, core/sim/replay_tape.gd), how it started (`start`, one of STARTS, and `starter`, the seat that
##   asked), the seats joined at the start (`seats`, a bit per seat) and the run's rules (`rules`:
##   the shot cap, the step budgets; core/sim/session_rules.gd, online-ready N11),
##   so it plays the same on a machine whose own settings are others, what the run takes along
##   from the play before it (`party`: each seat's player loadout, its bags, staffs and hands;
##   core/sim/party_loadout.gd, items I4), what lies on the ground (`ground`, items I6) and the save
##   flags the run plays by (`unlocks`: the recording machine's, core/sim/run_unlocks.gd, run
##   generation RG6) and the meta progression it plays by (`meta_bytes`: the host's save's meta as
##   the hub took it, core/sim/run_meta.gd, meta progression MP3a; its ids named by their place in
##   the content's index, so read with it, `meta_of`).
## - **The ticks:** per tick a byte of the seats with a frame (a bit each), then each seat's frame
##   (its length, then `InputFrame` bytes). The game's stops need no mark: they are its state
##   (online-ready N4), so a replay stands still where the recording did. Kept as bytes (`add_tick`, `read_tick`), so an hour of four seats is
##   a few megabytes and recording allocates no object per tick.
##
## Files live in `user://replays/` only (`save`, `open`), named by an id (letters, digits, `_`).
## The decoder is as strict as the frame's: every size, value and frame is checked when the
## bytes are read, and a bad file is rejected whole (`decode` says why). Nothing in it is ever
## code, a resource or a path.
##
## **A replay that grows while it plays** (netcode spike S1, docs/milestones/netcode-spike.md): the
## header alone (`header_bytes`, read back by `decode` as a replay of no ticks), then its ticks one
## by one (`tick_bytes` out, `add_tick_bytes` in, each checked by the same decoder as a file's).
## The online client plays one so (`Frames.play_live`).

const RegistryScript := preload("res://core/registry/registry.gd")

const MAGIC: PackedByteArray = [0x53, 0x4d, 0x52, 0x50]
## The file format's version (2: the run's rules in the header, N11; 3: no "paused" bit in a
## tick's byte, the stops being state, N4; 4: no horde, its start, cap and commands gone; 5: what
## the run takes along, after the rules; 6: each carried staff's own id after its cards; 7: the
## players' loadouts in place of the carried staffs, and the bags' capacities among the rules, items
## I4; 8: what lies on the ground after the players' loadouts, items I6; 9: the save flags the
## run plays by after the ground, run generation RG6; 10: the boss intros among the rules,
## docs/milestones/boss-intro.md; 11: `sandbox_requested` gone from
## STARTS with the sandbox, crypt rework CR-S, docs/DECISIONS.md 2026-11-16, `hub_requested`
## renumbered; 12: `reward_pick_requested` names its offer, connected biomes CB10; 13: the frames'
## commands without `start_depth_picked`, connected biomes CB8, `InputFrame.VERSION` 7, and every
## run a biome's; 14: the frames' commands with `shelf_buy_requested`, `InputFrame.VERSION` 8; 15:
## the frames' commands with `bag_use_requested`, `InputFrame.VERSION` 9, every reward an item; 16: the coins
## bag renamed the currency bag (its loadouts' stacks, its rule `bag_currency`) and the keys in it;
## 17: the frames' commands with `reward_reroll_requested` and `room_reroll_requested`,
## `InputFrame.VERSION` 10, the rerolls; 18: the frames' commands without `room_reroll_requested` and
## with `map_teleport_requested`, `InputFrame.VERSION` 11, the room rerolls gone; 19: the frames'
## commands with `quick_bind_requested` and `quick_use_requested`, `InputFrame.VERSION` 12, and the
## players' loadouts' quick-use slots, the d-pad's quick-use; 20: the frames' commands with
## `sigil_put_requested` and `sigil_take_requested`, `InputFrame.VERSION` 13, and the players'
## loadouts' staffs' sigils and the rule `bag_sigils`, staff-language L4; 21: the frames' commands
## with the cards' levels, `InputFrame.VERSION` 15, and the players' loadouts' LEVELS section, run loop
## RL6a; 22: the levels of what lies on the ground, a card's and a staff's cards', run loop RL6c; 23:
## the rule `relic_slots` and the frames' commands with `relic_wear_requested` and
## `relic_off_requested`, `InputFrame.VERSION` 18, the relic slots of the owner's of 2026-12-07; 24:
## the frames' commands with `dev_give_requested` and `dev_spawn_requested`, `InputFrame.VERSION` 19,
## the developer menu of the owner's of 2026-12-09; 25: the frames' commands with
## `boss_join_requested`, `InputFrame.VERSION` 20, a boss gate's invitation of open-world OW12; 26:
## the rule `hit_stop` and the frames' commands with `hit_stop_requested`, `InputFrame.VERSION` 21,
## the owner's of 2026-12-14; 27: the rule `sim_rate`, the ticks a second, the owner's trial of
## 2026-12-14; 28: the rule `screen_waits` and the frames' commands with `world_shown_requested`,
## `InputFrame.VERSION` 22, a run's start waiting for its screen, the owner's of 2026-12-15; 29: the
## run's meta after the unlocks (`RunMeta`) and the frames' commands with `place_act_requested`,
## `InputFrame.VERSION` 23, meta progression MP3a, docs/milestones/meta-progression.md; 30: the
## frames' commands with `staff_equip_moving_requested`, `InputFrame.VERSION` 24, Equipment's "Equip +
## move cards", the owner's of 2026-12-21; 31: a staff's sigils on the ground (`GroundLoadout`), a
## staff moving whole, the owner's of 2026-12-21; 32: a rolled staff's numbers on the ground
## (`GroundLoadout`), so a rolled staff left lying is laid again as rolled; 33: the rule `run`, the
## run's kind, chamber runs CH1c, docs/milestones/chamber-runs.md; 34: the frames' commands with
## `dev_run_requested`, `InputFrame.VERSION` 25, BJ1, docs/milestones/third-place.md; 35:
## the meta's set of staffs found, docs/milestones/wizard-boss.md; 36:
## the seats that woke the last foe (`RunMeta.waking`) and `waking_told_requested`, `InputFrame.VERSION` 27; 37:
## no bytes changed, but a relic is on a d-pad arm only while worn, the owner's bug of 2026-12-29, so an older
## recording's presses would use other things; 38: `run_continue_requested` among STARTS, and the saved run it
## goes on from after the meta (its length and its bytes, `RunCheckpoint`; none for any other start), run saves,
## docs/milestones/run-saves.md; 39: the frames' commands with `wizard_pick_requested`, `InputFrame.VERSION` 28;
## 40: with `run_give_up_requested`, `InputFrame.VERSION` 29; 41: with `journey_walked_requested`,
## `InputFrame.VERSION` 30; 42: with `wizard_keep_requested`, 31; 43: with the meta's Heartwood, bosses beaten and rack;
## 44: the frames' commands with `staff_send_requested`, `InputFrame.VERSION` 32; 45: a loadout's staffs lent from the
## rack, and `rack_take_requested`, 33; 46: the cards the Staffsmith built into a staff, `StaffTail`, and what its wood
## remembers, `RunMeta`).
## A replay of another format is refused.
const FORMAT: int = 46
const FOLDER: String = "user://replays/"
const EXTENSION: String = ".replay"
## The requests a run starts by (core/events): a run of rooms, the hub (online-lobby L1; the main
## menu's Play). A new one goes at the end, so the replays made before keep their start.
const STARTS: Array[StringName] = [&"play_requested", &"hub_requested", &"run_continue_requested"]
## The start that goes on from a saved run (`checkpoint_bytes`).
const CONTINUES: StringName = &"run_continue_requested"
const SEATS: int = 4
## Limits: four hours at 60 ticks a second (eight at 30, `SessionRules.sim_rate`), and the file's bytes.
const MAX_TICKS: int = 60 * 60 * 60 * 4
const MAX_BYTES: int = 64 * 1024 * 1024
const MAX_BUILD: int = 64
## The most bytes a header takes (`header_bytes`): magic, format, the build, content and seed, start,
## starter and seats, the rules, what is carried at its most, the unlocks, the meta, the saved
## run's length and the tick count. A saved run's own bytes are not counted: `net/` sends no such header yet.
const MAX_HEADER_BYTES: int = 4 + 1 + 1 + MAX_BUILD + 16 + 3 + SessionRules.BYTES + PartyLoadout.MAX_BYTES + GroundLoadout.MAX_BYTES + RunUnlocks.MAX_BYTES + RunMeta.MAX_BYTES + 4 + 4

var build: String = ""
var content: int = 0
var run_seed: int = 0
var start: StringName = &"hub_requested"
var starter: int = 0
var seats: int = 0
## The rules the run played by (`Frames.record` takes this machine's; the runs it plays take them).
var rules: SessionRules = SessionRules.defaults()
## What the run takes along from the play before it (`Frames.record` asks the game; the run it starts
## takes it, `Frames.next_run_party`).
var party: PartyLoadout = PartyLoadout.new()
## What lies on the ground as the run starts, and in which room (`Frames.record` asks the game; a run
## in that room lays it, `Frames.next_run_ground`; items I6).
var ground: GroundLoadout = GroundLoadout.new()
## The save flags the run plays by (`Frames.record` asks the game: the recording machine's, the
## host's; the runs it starts take them, `Frames.next_run_unlocks`; run generation RG6).
var unlocks: RunUnlocks = RunUnlocks.new()
## The meta progression the run plays by, as the header holds it (`RunMeta`'s bytes, checked as they
## are read): `write_meta` writes it (`Frames.record`: the host's save's, `Frames.set_meta_source`),
## `meta_of` reads it back with the content's index (`RunMeta.index_of`; the header's `content` says
## which content that is). A replay made here holds `RunMeta.everything()` until one is set.
var _meta_bytes: PackedByteArray = _everything_bytes()

## The meta `_meta_bytes` hold, once read or set (null: not read yet).
var _meta: RunMeta = RunMeta.everything()
var _data: PackedByteArray = PackedByteArray()
## The saved run it goes on from (`RunCheckpoint.encode`), only for the start CONTINUES; empty for any other.
var checkpoint_bytes: PackedByteArray = PackedByteArray()
## The number of the first tick it holds: 0, or where a machine came into a run (`JoinPoint`); its ticks keep the
## numbers they have where the run is recorded, and `seats` are those seated before it.
var first: int = 0
## Whether it goes on from a state no header says (a run recorded, or joined, from its middle): no file of it plays.
var from_state: bool = false
## Where each tick starts in `_data`.
var _offsets: PackedInt32Array = PackedInt32Array()
## Where the last tick `_check_tick` read ends in the bytes it read (scratch).
var _checked_to: int = 0
## The frame the decoder reads each tick's frames into, to check them (scratch).
var _check_frame: InputFrame = InputFrame.new()


## The bytes of `RunMeta.everything()`, which name no id.
static func _everything_bytes() -> PackedByteArray:
	return RunMeta.everything().to_bytes(PackedStringArray())


## The meta the run plays by set to `meta`, its ids named by their place in `index` (the content's,
## `RunMeta.index_of`): "" when it is, else why not (an id `index` lacks, too many bytes), and the
## header keeps the meta it had.
func write_meta(meta: RunMeta, index: PackedStringArray) -> String:
	var bytes := PackedByteArray()
	var problem: String = meta.encode_into(bytes, index)
	if problem != "":
		return problem
	_meta_bytes = bytes
	_meta = meta.copy()
	return ""


## The meta the run plays by (a copy), its ids read by their place in `index` (the content's, the
## same the header was written with: its `content` says so); null when its bytes name an id past
## `index`.
func meta_of(index: PackedStringArray) -> RunMeta:
	if _meta == null:
		var read := RunMeta.new()
		if read.decode_at(_meta_bytes, 0, index) != "" or read.read_to != _meta_bytes.size():
			return null
		_meta = read
	return _meta.copy()


## The header's meta as bytes (a copy): set only by `write_meta` and a decode.
func meta_bytes() -> PackedByteArray:
	return _meta_bytes.duplicate()


## True once the meta's bytes were read or set (`meta_of` then needs no index).
func meta_known() -> bool:
	return _meta != null


## The number of the next tick it would hold (how many it holds, for one held from its first).
func tick_count() -> int:
	return first + _offsets.size()


## Append a tick: the frame of every seat whose bit is set in `mask` (`frames` by seat).
func add_tick(frames: Array[InputFrame], mask: int) -> void:
	_offsets.append(_data.size())
	_data.append(mask & 0x0f)
	for seat in SEATS:
		if mask & (1 << seat) == 0:
			continue
		var at: int = _data.size()
		_data.resize(at + 2)
		frames[seat].encode_into(_data)
		_data.encode_u16(at, _data.size() - at - 2)


## Read tick `tick` into `frames` (four, by seat): a seat with no frame that tick is cleared.
## Returns the seats with a frame (a bit each), or -1 for a tick it does not hold.
func read_tick(tick: int, frames: Array[InputFrame]) -> int:
	if tick < first or tick >= tick_count():
		return -1
	var at: int = _offsets[tick - first]
	var mask: int = _data[at] & 0x0f
	at += 1
	for seat in SEATS:
		frames[seat].seat = seat
		if mask & (1 << seat) == 0:
			frames[seat].clear()
			continue
		var size: int = _data.decode_u16(at)
		# Checked when it was read or written, so this cannot fail.
		frames[seat].decode(_data.slice(at + 2, at + 2 + size))
		at += 2 + size
	return mask


## Tick `tick`'s bytes (the seats' byte, then each seat's frame), as `add_tick_bytes` takes them;
## empty for a tick it does not hold.
func tick_bytes(tick: int) -> PackedByteArray:
	if tick < first or tick >= tick_count():
		return PackedByteArray()
	var held: int = tick - first
	var end: int = _offsets[held + 1] if held + 1 < _offsets.size() else _data.size()
	return _data.slice(_offsets[held], end)


## Append a tick from its bytes (`tick_bytes` of another replay): "" when they are one whole valid
## tick, else why not (and nothing is added). Checked as a file's ticks are, and within the same
## limits.
func add_tick_bytes(bytes: PackedByteArray) -> String:
	if tick_count() >= MAX_TICKS:
		return "%d ticks" % (tick_count() + 1)
	if _data.size() + bytes.size() > MAX_BYTES:
		return "too long (%d bytes)" % (_data.size() + bytes.size())
	var problem: String = _check_tick(bytes, 0, tick_count())
	if problem != "":
		return problem
	if _checked_to != bytes.size():
		return "tick %d: %d bytes left over" % [tick_count(), bytes.size() - _checked_to]
	_offsets.append(_data.size())
	_data.append_array(bytes)
	return ""


## The header alone as bytes (a replay of no ticks, as `decode` reads it): what an online client is
## sent before the ticks.
func header_bytes() -> PackedByteArray:
	return _encode(false)


## The seats seated before tick `tick` plays (a bit each): the header's, then each JOIN and LEAVE
## of the ticks before it (a replay sought, `Frames.seek`).
func seats_at(tick: int) -> int:
	var mask: int = seats & 0x0f
	var frames: Array[InputFrame] = []
	for seat in SEATS:
		frames.append(InputFrame.new())
	for at in range(first, mini(tick, tick_count())):
		read_tick(at, frames)
		for seat in SEATS:
			for command: Array in frames[seat].commands:
				if command[0] == InputFrame.JOIN:
					mask |= 1 << seat
				elif command[0] == InputFrame.LEAVE:
					mask &= ~(1 << seat)
	return mask


## The whole replay as bytes: the header, the tick count, the ticks.
func to_bytes() -> PackedByteArray:
	return _encode(true)


## The header, then the tick count and the ticks (`ticks`) or a count of none.
func _encode(ticks: bool) -> PackedByteArray:
	var out := PackedByteArray(MAGIC)
	out.append(FORMAT)
	var text: PackedByteArray = build.left(MAX_BUILD).to_ascii_buffer()
	out.append(text.size())
	out.append_array(text)
	var at: int = out.size()
	out.resize(at + 16)
	out.encode_s64(at, content)
	out.encode_s64(at + 8, run_seed)
	out.append(maxi(STARTS.find(start), 0))
	out.append(starter)
	out.append(seats & 0x0f)
	rules.encode_into(out)
	party.encode_into(out)
	ground.encode_into(out)
	unlocks.encode_into(out)
	out.append_array(_meta_bytes)
	at = out.size()
	out.resize(at + 4)
	out.encode_u32(at, checkpoint_bytes.size())
	out.append_array(checkpoint_bytes)
	at = out.size()
	out.resize(at + 4)
	out.encode_u32(at, _offsets.size() if ticks else 0)
	if ticks:
		out.append_array(_data)
	return out


## The replay in `bytes`, or null when they are not a valid one (`decode` says why).
static func from_bytes(bytes: PackedByteArray) -> Replay:
	var replay := Replay.new()
	return replay if replay.decode(bytes) == "" else null


## Read `bytes` into this replay: "" when they are one whole valid replay, else why not (and it
## is left empty).
func decode(bytes: PackedByteArray) -> String:
	var problem: String = _decode(bytes)
	if problem != "":
		build = ""
		content = 0
		run_seed = 0
		starter = 0
		seats = 0
		rules = SessionRules.defaults()
		party = PartyLoadout.new()
		ground = GroundLoadout.new()
		unlocks = RunUnlocks.new()
		_meta_bytes = _everything_bytes()
		_meta = RunMeta.everything()
		checkpoint_bytes = PackedByteArray()
		_data = PackedByteArray()
		_offsets = PackedInt32Array()
	return problem


func _decode(bytes: PackedByteArray) -> String:
	if bytes.size() > MAX_BYTES:
		return "too long (%d bytes)" % bytes.size()
	if bytes.size() < MAGIC.size() + 2 or bytes.slice(0, MAGIC.size()) != MAGIC:
		return "not a replay"
	if bytes[4] != FORMAT:
		return "format %d, not %d" % [bytes[4], FORMAT]
	var size: int = bytes[5]
	var at: int = 6
	# The fixed part: 16 bytes of content and seed, 3 of start, starter and seats, the rules, a byte
	# at least of what is carried, 4 of tick count.
	if size > MAX_BUILD or at + size + 24 + SessionRules.BYTES > bytes.size():
		return "the header is cut short"
	var text: PackedByteArray = bytes.slice(at, at + size)
	for byte in text:
		if byte < 32 or byte > 126:
			return "the build is not plain text"
	build = text.get_string_from_ascii()
	at += size
	content = bytes.decode_s64(at)
	run_seed = bytes.decode_s64(at + 8)
	at += 16
	if bytes[at] >= STARTS.size():
		return "unknown start %d" % bytes[at]
	start = STARTS[bytes[at]]
	if bytes[at + 1] >= SEATS:
		return "starter %d" % bytes[at + 1]
	starter = bytes[at + 1]
	if bytes[at + 2] > 0x0f:
		return "seats %d" % bytes[at + 2]
	seats = bytes[at + 2]
	at += 3
	var read_rules := SessionRules.new()
	var rules_problem: String = read_rules.decode_at(bytes, at)
	if rules_problem != "":
		return rules_problem
	rules = read_rules
	at += SessionRules.BYTES
	var read_party := PartyLoadout.new()
	var party_problem: String = read_party.decode_at(bytes, at)
	if party_problem != "":
		return party_problem
	party = read_party
	at = read_party.read_to
	var read_ground := GroundLoadout.new()
	var ground_problem: String = read_ground.decode_at(bytes, at)
	if ground_problem != "":
		return ground_problem
	ground = read_ground
	at = read_ground.read_to
	var read_unlocks := RunUnlocks.new()
	var unlocks_problem: String = read_unlocks.decode_at(bytes, at)
	if unlocks_problem != "":
		return unlocks_problem
	unlocks = read_unlocks
	at = read_unlocks.read_to
	var read_meta := RunMeta.new()
	var meta_problem: String = read_meta.check_at(bytes, at)
	if meta_problem != "":
		return meta_problem
	_meta_bytes = bytes.slice(at, read_meta.read_to)
	_meta = null
	at = read_meta.read_to
	if at + 4 > bytes.size():
		return "the header is cut short"
	var length: int = bytes.decode_u32(at)
	at += 4
	if at + length > bytes.size() or length > RunCheckpoint.MAX_BYTES:
		return "a saved run of %d bytes" % length
	if (length > 0) != (start == CONTINUES):
		return "a saved run with a start that is none's, or a start with none"
	checkpoint_bytes = bytes.slice(at, at + length)
	if length > 0:
		var run_problem: String = RunCheckpoint.new().decode(checkpoint_bytes)
		if run_problem != "":
			return run_problem
	at += length
	if at + 4 > bytes.size():
		return "the header is cut short"
	var ticks: int = bytes.decode_u32(at)
	at += 4
	if ticks > MAX_TICKS:
		return "%d ticks" % ticks
	_data = bytes.slice(at)
	_offsets = PackedInt32Array()
	_offsets.resize(ticks)
	var read: int = 0
	for tick in ticks:
		_offsets[tick] = read
		var problem: String = _check_tick(_data, read, tick)
		if problem != "":
			return problem
		read = _checked_to
	if read != _data.size():
		return "%d bytes left over" % (_data.size() - read)
	return ""


## Check the tick (number `tick`) that starts at `at` in `data`: "" when it is one whole valid tick
## (it ends at `_checked_to`), else why not.
func _check_tick(data: PackedByteArray, at: int, tick: int) -> String:
	var read: int = at
	if read >= data.size():
		return "tick %d is missing" % tick
	var mask: int = data[read]
	if mask > 0x0f:
		return "tick %d: seats %d" % [tick, mask]
	read += 1
	for seat in SEATS:
		if mask & (1 << seat) == 0:
			continue
		if read + 2 > data.size():
			return "tick %d: seat %d is cut short" % [tick, seat]
		var length: int = data.decode_u16(read)
		if read + 2 + length > data.size():
			return "tick %d: seat %d is cut short" % [tick, seat]
		var problem: String = _check_frame.decode(data.slice(read + 2, read + 2 + length))
		if problem != "":
			return "tick %d: seat %d: %s" % [tick, seat, problem]
		if _check_frame.seat != seat:
			return "tick %d: seat %d holds seat %d's frame" % [tick, seat, _check_frame.seat]
		read += 2 + length
	_checked_to = read
	return ""


## Save it as `user://replays/<name>.replay` (`name`: letters, digits, `_`). ERR_UNAVAILABLE for one that goes on from
## a state (`from_state`).
func save(name: String) -> Error:
	if name == "" or not InputFrame.is_id(name):
		return ERR_INVALID_PARAMETER
	if from_state:
		return ERR_UNAVAILABLE
	var made: Error = DirAccess.make_dir_recursive_absolute(FOLDER)
	if made != OK:
		return made
	var file: FileAccess = FileAccess.open(FOLDER + name + EXTENSION, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(to_bytes())
	file.close()
	return OK


## The replay saved as `name` (`save`), or null when there is none or it is not a valid replay.
static func open(name: String) -> Replay:
	if name == "" or not InputFrame.is_id(name):
		return null
	var file: FileAccess = FileAccess.open(FOLDER + name + EXTENSION, FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	if length > MAX_BYTES:
		push_warning("Replay: %s is too long to be a replay (%d bytes)." % [name, length])
		return null
	var bytes: PackedByteArray = file.get_buffer(length)
	file.close()
	var replay := Replay.new()
	var problem: String = replay.decode(bytes)
	if problem != "":
		push_warning("Replay: %s is not a valid replay: %s." % [name, problem])
		return null
	return replay


## This build, as a replay names it: its version and commit (core/base/build_info.gd).
static func build_of() -> String:
	var text: String = BuildInfo.version()
	if BuildInfo.commit() != "":
		text += " " + BuildInfo.commit().left(12)
	return text.left(MAX_BUILD)


## A hash of the content `registry` holds (every folder and every id in it, in order): a replay
## of other content is another game. It does not see a changed number inside a file; with `build`
## (the commit) that is "the same nightly or the same stable".
static func content_of(registry: RegistryScript) -> int:
	if registry == null:
		return 0
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	for folder: StringName in registry.get_folders():
		context.update(String(folder).to_utf8_buffer())
		for id: StringName in registry.get_ids(folder):
			context.update(PackedByteArray([0]))
			context.update(String(id).to_utf8_buffer())
		context.update(PackedByteArray([1]))
	return context.finish().decode_s64(0)
