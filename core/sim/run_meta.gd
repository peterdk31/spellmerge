class_name RunMeta
extends RefCounted
## The meta progression a run plays by (docs/milestones/meta-progression.md, "Data in the run:
## `RunMeta`", MP3a): what the host's save has built, done and found, as the hub takes it, and, for a
## run from the circle, the hub's choices since. Plain data beside `RunUnlocks` that knows no save,
## no rule and no effect: the one value the meta enters a run by.
##
## - **What it holds:** the things built and their ranks (`rank_of`, `set_rank`: a hub entry's rank,
##   a blueprint built at rank 1), the id sets of `SETS` (`has`, `add`, `remove`, `ids`: the deeds
##   done, the blueprints found, the folk rescued, the islets raised, the perks and pacts unlocked,
##   and the pacts on and the perk of each group a run plays with), the Runedust balance (for the
##   hub's payments), the host's seats (a bit each: the seats the recording machine played),
##   the Heartwood, how often each boss was beaten (`beaten_of`, `set_beaten`) and the staffs on the rack
##   (`rack`, `hang`; kept staffs KS1, docs/milestones/kept-staffs.md), and
##   `all_unlocked` (every card, relic and sigil in the pools, whatever the sets say: `everything()`,
##   the default of tests and bots, and of a game with no save chosen).
## - **How it travels:** the game says what it is now (`Frames.set_meta_source`: the Run area's
##   `meta_now`, from the host's save), the frames service writes it into the header of a recording
##   it begins (`Replay.write_meta`), and a run that starts takes it (`Frames.next_run_meta`, read by
##   `Tick.begin_run` into `Sim.meta`): the meta the hub's owner holds now (`Frames.hold_meta`, a
##   circle run's), else the header's while a replay records or plays, else this machine's now. A
##   guest's machine plays the host's header and never its own save.
## - **Its bytes** (`encode_into`, `decode_at`) name every id by its place in the content's index
##   (`index_of`: every id the registry holds, sorted, each once), so a new content folder never
##   changes the format; the replay's header carries the content's hash, so both ends hold the same
##   index. A byte of flags (`FLAG_ALL_UNLOCKED`, and `waking` in its high half), a byte of the host's seats, the Runedust (a
##   varint), then the things built (two bytes of count, then each its index, a varint, and its rank,
##   a byte), then each set of `SETS` in order (two bytes of count, then each index). Each list is
##   sorted by index and names each once. Then the Heartwood (a varint), the bosses beaten (as the things built, the
##   byte how often, at most MAX_RANK) and the rack (a byte of count, then each staff, `_put_staff`). A varint takes its fewest bytes. Read as strictly as a
##   frame: anything else, or more than `MAX_BYTES` in all, refuses the whole of it, never cut.
##   `check_at` reads them without the index (a replay's decoder), `decode_at` with it.
## - **Ids the content no longer has** (a deleted entry kept in an old save) are dropped before they
##   reach a header (`known_in`), so a decoder never meets one.

## The sets, in their order in the bytes. A new kind of set changes the format: the plan names
## them all here at once (MP3a), so later steps add content, never a set.
const DEEDS: StringName = &"deeds"
const BLUEPRINTS: StringName = &"blueprints"
const FOLK: StringName = &"folk"
const ISLETS: StringName = &"islets"
const PERKS: StringName = &"perks"
const PACTS: StringName = &"pacts"
const PACTS_ON: StringName = &"pacts_on"
const PERKS_ON: StringName = &"perks_on"
## The staffs behind a deed that lay in a chest once (`StaffFinds`): the first time was sure.
const FINDS: StringName = &"finds"
const SETS: Array[StringName] = [DEEDS, BLUEPRINTS, FOLK, ISLETS, PERKS, PACTS, PACTS_ON, PERKS_ON, FINDS]

## The flags byte: every card, relic and sigil unlocked (`everything`).
const FLAG_ALL_UNLOCKED: int = 1
## Its high half: `waking`.
const WAKING_SHIFT: int = 4
const FLAGS_KNOWN: int = FLAG_ALL_UNLOCKED | 0x0f << WAKING_SHIFT
## The most ids an index may hold, and the most in one list: two-byte counts.
const MAX_IDS: int = 65535
## The highest rank, a byte.
const MAX_RANK: int = 255
## The most Runedust (a varint of four bytes at most).
const MAX_RUNEDUST: int = (1 << 28) - 1
## The most staffs sent home that the rack holds, and the most on it with those that have a hook of their own
## (`KeptStaff.is_given`: the staffs with a `StaffBase.home_from`).
const MOST_SENT: int = 12
const MOST_RACK: int = MOST_SENT + 2
## The most bytes in all: far past the content (about 150 meta ids in 2026-12, and a full rack's 6 KB at the very
## most: `tests/core/test_kept_staff.gd`).
const MAX_BYTES: int = 8192
## The bytes of a meta of nothing: the flags, the seats, a Runedust of 0, a count of none for
## the things built and each set, a Heartwood of 0, no boss beaten and no staff.
const EMPTY_BYTES: int = 3 + 2 + 2 * 9 + 1 + 2 + 1

## Every card, relic and sigil unlocked, whatever the sets say.
var all_unlocked: bool = false
## The party's Runedust, 0 to MAX_RUNEDUST.
var runedust: int = 0
## The party's Heartwood, 0 to MAX_RUNEDUST.
var heartwood: int = 0
## The staffs on the rack, in the order hung (`hang`; each never changed).
var rack: Array[KeptStaff] = []
## The seats the recording machine played (a bit each), as the header was written.
var host_seats: int = 0
## The seats (a bit each) whose player's own save has done a deed that wakes a run's last foe (`DeedRule.wakes`): an online
## guest's, told by its machine in the hub (`waking_told_requested`).
var waking: int = 0
## The things built (sorted by `String` order, each once) and their ranks (1 to MAX_RANK), by place.
var _built: Array[StringName] = []
var _ranks: PackedInt32Array = PackedInt32Array()
## The bosses beaten (sorted, each once) and how often (1 to MAX_RANK), by place.
var _bosses: Array[StringName] = []
var _beaten: PackedInt32Array = PackedInt32Array()
## Each set of `SETS`, by its place there: ids sorted by `String` order, each once.
var _sets: Array[Array] = []
## Why the last list, id or staff read was refused (scratch of a read).
var _wrong: String = ""
## Where the last `decode_at` or `check_at` stopped reading (scratch).
var read_to: int = 0


func _init() -> void:
	for kind: StringName in SETS:
		_sets.append([] as Array[StringName])


## A meta with every card, relic and sigil unlocked and nothing else: the game as it was before meta
## progression (every pool whole, no rank, no pact, no perk). The default of tests and bots.
static func everything() -> RunMeta:
	var made := RunMeta.new()
	made.all_unlocked = true
	return made


## The content's index: every id `registry` holds, in every folder, sorted (by `String` order) and
## each once. What the bytes name an id by; the replay's content hash covers the same ids.
static func index_of(registry: Object) -> PackedStringArray:
	var index := PackedStringArray()
	if registry == null:
		return index
	var seen: Dictionary[StringName, bool] = {}
	for folder: StringName in registry.call(&"get_folders"):
		for id: StringName in registry.call(&"get_ids", folder):
			if not seen.has(id):
				seen[id] = true
				index.append(String(id))
	index.sort()
	return index


## True for a text an id may be: 1 to 64 letters, digits and `_` (as a frame's).
static func is_id(id: StringName) -> bool:
	return id != &"" and InputFrame.is_id(String(id))


## The rank `id` was built to (0: never built).
func rank_of(id: StringName) -> int:
	return _number_of(_built, _ranks, id)


## `id` built to `rank` (0 takes it away). Returns false, changing nothing, for what is not an id, a
## rank past MAX_RANK or below 0, or one more thing past MAX_IDS.
func set_rank(id: StringName, rank: int) -> bool:
	return _set_number(_built, _ranks, id, rank)


## How often the boss `id` was beaten (0: never), counted to MAX_RANK.
func beaten_of(id: StringName) -> int:
	return _number_of(_bosses, _beaten, id)


## The boss `id` beaten `times` times (past MAX_RANK: that). False, changing nothing, for what is not an id or
## fewer than none.
func set_beaten(id: StringName, times: int) -> bool:
	return _set_number(_bosses, _beaten, id, mini(times, MAX_RANK))


## Every boss beaten, by id (sorted), with how often (a copy).
func beaten() -> Dictionary[StringName, int]:
	return _table(_bosses, _beaten)


## `staff` hung last on the rack. False, hanging nothing, when it is none or the rack is full.
func hang(staff: KeptStaff) -> bool:
	if staff == null or staff.saved_problem() != "" or rack.size() >= MOST_RACK:
		return false
	rack.append(staff)
	return true


## The staff of peg `peg` is `staff` from now on (the same one, grown). False, changing nothing, for no such peg.
func rehang(peg: int, staff: KeptStaff) -> bool:
	if peg < 0 or peg >= rack.size() or staff == null or staff.saved_problem() != "":
		return false
	rack[peg] = staff
	return true


## Everything built, by id (sorted), with its rank (a copy).
func built() -> Dictionary[StringName, int]:
	return _table(_built, _ranks)


## True when `id` is in the set `kind` (one of `SETS`).
func has(kind: StringName, id: StringName) -> bool:
	var at: int = SETS.find(kind)
	return at >= 0 and (_sets[at] as Array).has(id)


## `id` added to the set `kind` (one of `SETS`), in its place. Returns false, adding nothing, for a
## kind that is not one, what is not an id, one it has, or one past MAX_IDS.
func add(kind: StringName, id: StringName) -> bool:
	var at: int = SETS.find(kind)
	if at < 0 or not is_id(id):
		return false
	var list: Array = _sets[at]
	if list.has(id) or list.size() >= MAX_IDS:
		return false
	list.insert(_place_of(list, id), id)
	return true


## `id` taken out of the set `kind` (a pact turned off, a group's perk changed). False when it was
## not there.
func remove(kind: StringName, id: StringName) -> bool:
	var at: int = SETS.find(kind)
	if at < 0:
		return false
	var list: Array = _sets[at]
	var found: int = list.find(id)
	if found < 0:
		return false
	list.remove_at(found)
	return true


## The ids of the set `kind` (one of `SETS`), sorted (a copy; empty for a kind that is not one).
func ids(kind: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var at: int = SETS.find(kind)
	if at >= 0:
		out.assign(_sets[at])
	return out


## The Runedust set to `amount`, kept within 0 and MAX_RUNEDUST.
func set_runedust(amount: int) -> void:
	runedust = clampi(amount, 0, MAX_RUNEDUST)


## The Heartwood set to `amount`, kept within 0 and MAX_RUNEDUST.
func set_heartwood(amount: int) -> void:
	heartwood = clampi(amount, 0, MAX_RUNEDUST)


## True for a meta of nothing: nothing unlocked by it, built, done, found or chosen, no Runedust.
func is_empty() -> bool:
	if all_unlocked or runedust != 0 or host_seats != 0 or waking != 0 or not _built.is_empty():
		return false
	if heartwood != 0 or not _bosses.is_empty() or not rack.is_empty():
		return false
	for list: Array in _sets:
		if not list.is_empty():
			return false
	return true


func copy() -> RunMeta:
	var made := RunMeta.new()
	made.all_unlocked = all_unlocked
	made.runedust = runedust
	made.host_seats = host_seats
	made.waking = waking
	made._built = _built.duplicate()
	made._ranks = _ranks.duplicate()
	made.heartwood = heartwood
	made._bosses = _bosses.duplicate()
	made._beaten = _beaten.duplicate()
	made.rack = rack.duplicate()
	for at in SETS.size():
		(made._sets[at] as Array).assign(_sets[at])
	return made


func equals(other: RunMeta) -> bool:
	if other == null or other.all_unlocked != all_unlocked or other.runedust != runedust or other.host_seats != host_seats or other.waking != waking:
		return false
	if other._built != _built or other._ranks != _ranks:
		return false
	if other.heartwood != heartwood or other._bosses != _bosses or other._beaten != _beaten or other.rack.size() != rack.size():
		return false
	for at in rack.size():
		if not rack[at].equals(other.rack[at]):
			return false
	for at in SETS.size():
		if other._sets[at] != _sets[at]:
			return false
	return true


## A copy with only the ids `index` holds (`index_of`): what a header may carry. A deleted entry kept
## in an old save is dropped here, so no decoder meets it.
func known_in(index: PackedStringArray) -> RunMeta:
	var made := copy()
	for id: StringName in _built:
		if _index_of_id(index, id) < 0:
			made.set_rank(id, 0)
	for id: StringName in _bosses:
		if _index_of_id(index, id) < 0:
			made.set_beaten(id, 0)
	made.rack.clear()
	for staff: KeptStaff in rack:
		if _index_of_id(index, staff.id) >= 0:
			made.rack.append(_staff_known_in(staff, index))
	for list: Array in made._sets:
		for at in range(list.size() - 1, -1, -1):
			if _index_of_id(index, list[at]) < 0:
				list.remove_at(at)
	return made


## `staff`, or a copy without the sigils and the built-in cards `index` has not: such a card's place is empty, and the
## Staffsmith fills it for nothing (`Staffsmith`).
static func _staff_known_in(staff: KeptStaff, index: PackedStringArray) -> KeptStaff:
	var kept: Array[StringName] = staff.sigils.filter(func(id: StringName) -> bool: return _index_of_id(index, id) >= 0)
	var wood: Array[StringName] = []
	for card: StringName in staff.wood:
		wood.append(card if _index_of_id(index, card) >= 0 else &"")
	if kept.size() == staff.sigils.size() and wood == staff.wood:
		return staff
	return staff.known(kept, wood)


## Append the bytes to `out` (a replay's header), naming each id by its place in `index`: "" when
## they are written, else why not (an id `index` lacks, more than MAX_BYTES), and `out` is left as
## it was.
func encode_into(out: PackedByteArray, index: PackedStringArray) -> String:
	var bytes := PackedByteArray()
	bytes.append((FLAG_ALL_UNLOCKED if all_unlocked else 0) | (waking & 0x0f) << WAKING_SHIFT)
	bytes.append(host_seats & 0x0f)
	_put_varint(bytes, clampi(runedust, 0, MAX_RUNEDUST))
	var problem: String = _put_list(bytes, _built, index, _ranks)
	if problem != "":
		return problem
	for list: Array in _sets:
		problem = _put_list(bytes, list, index, PackedInt32Array())
		if problem != "":
			return problem
	_put_varint(bytes, clampi(heartwood, 0, MAX_RUNEDUST))
	problem = _put_list(bytes, _bosses, index, _beaten)
	if problem != "":
		return problem
	if rack.size() > MOST_RACK:
		return "the meta holds %d staffs" % rack.size()
	bytes.append(rack.size())
	for staff: KeptStaff in rack:
		problem = _put_staff(bytes, staff, index)
		if problem != "":
			return problem
	if bytes.size() > MAX_BYTES:
		return "the meta takes %d bytes, past %d" % [bytes.size(), MAX_BYTES]
	out.append_array(bytes)
	return ""


## Its bytes alone (`encode_into`); empty when they cannot be written.
func to_bytes(index: PackedStringArray) -> PackedByteArray:
	var out := PackedByteArray()
	encode_into(out, index)
	return out


## Read the bytes at `at`, each id by its place in `index`: "" when they are whole and valid (they end
## at `read_to`), else why not (and nothing is changed).
func decode_at(bytes: PackedByteArray, at: int, index: PackedStringArray) -> String:
	var read := RunMeta.new()
	var problem: String = read._read(bytes, at, index, true)
	if problem != "":
		return problem
	all_unlocked = read.all_unlocked
	runedust = read.runedust
	host_seats = read.host_seats
	waking = read.waking
	_built = read._built
	_ranks = read._ranks
	_sets = read._sets
	heartwood = read.heartwood
	_bosses = read._bosses
	_beaten = read._beaten
	rack = read.rack
	read_to = read.read_to
	return ""


## Check the bytes at `at` without the index (a replay's decoder, which holds no registry): "" when
## they are whole and valid but for which ids they name (each index is below MAX_IDS); they end at
## `read_to`. Nothing else is changed.
func check_at(bytes: PackedByteArray, at: int) -> String:
	var read := RunMeta.new()
	var problem: String = read._read(bytes, at, PackedStringArray(), false)
	if problem == "":
		read_to = read.read_to
	return problem


func _read(bytes: PackedByteArray, at: int, index: PackedStringArray, named: bool) -> String:
	var start: int = at
	if at < 0 or at + 3 > bytes.size():
		return "the meta is cut short"
	var flags: int = bytes[at]
	if flags & ~FLAGS_KNOWN != 0:
		return "the meta's flags %d" % flags
	all_unlocked = flags & FLAG_ALL_UNLOCKED != 0
	waking = flags >> WAKING_SHIFT
	if bytes[at + 1] > 0x0f:
		return "the meta's host seats %d" % bytes[at + 1]
	host_seats = bytes[at + 1]
	at += 2
	var dust: Vector2i = _varint(bytes, at, MAX_RUNEDUST)
	if dust.y < 0:
		return "the meta's Runedust is not a whole number of its bytes"
	runedust = dust.x
	at = dust.y
	at = _read_list(bytes, at, index, named, _built, _ranks, true)
	for list: Array in _sets:
		if at < 0:
			return _wrong
		at = _read_list(bytes, at, index, named, list, PackedInt32Array(), false)
	if at < 0:
		return _wrong
	var wood: Vector2i = _varint(bytes, at, MAX_RUNEDUST)
	if wood.y < 0:
		return "the meta's Heartwood is not a whole number of its bytes"
	heartwood = wood.x
	at = _read_list(bytes, wood.y, index, named, _bosses, _beaten, true)
	if at < 0:
		return _wrong
	if at >= bytes.size():
		return "the meta is cut short"
	var staffs: int = bytes[at]
	at += 1
	if staffs > MOST_RACK:
		return "the meta holds %d staffs" % staffs
	for i in staffs:
		at = _read_staff(bytes, at, index, named)
		if at < 0:
			return _wrong
	if at - start > MAX_BYTES:
		return "the meta takes more than %d bytes" % MAX_BYTES
	read_to = at
	return ""


## A list read at `at` into `into` (only when `named`), with a number each into `numbers` when it is `ranked`: where it ends, or -1 with the reason in `_wrong`.
func _read_list(bytes: PackedByteArray, at: int, index: PackedStringArray, named: bool, into: Array, numbers: PackedInt32Array, ranked: bool) -> int:
	if at + 2 > bytes.size():
		return _refuse("the meta is cut short")
	var start: int = at
	var count: int = bytes.decode_u16(at)
	at += 2
	var last: int = -1
	for i in count:
		var read: Vector2i = _read_id(bytes, at, index, named)
		if read.y < 0:
			return -1
		at = read.y
		if read.x <= last:
			return _refuse("the meta's ids out of order or named twice")
		last = read.x
		if ranked:
			if at >= bytes.size():
				return _refuse("the meta is cut short")
			if bytes[at] < 1:
				return _refuse("the meta's rank 0")
			if named:
				numbers.append(bytes[at])
			at += 1
		if named:
			into.append(StringName(index[read.x]))
		if at - start > MAX_BYTES:
			return _refuse("the meta takes more than %d bytes" % MAX_BYTES)
	return at


## An id's place at `at` and where it ends, or an end of -1 with the reason in `_wrong`.
func _read_id(bytes: PackedByteArray, at: int, index: PackedStringArray, named: bool) -> Vector2i:
	var read: Vector2i = _varint(bytes, at, MAX_IDS - 1)
	if read.y < 0:
		_wrong = "the meta names an id that is not a whole number of its bytes"
	elif named and read.x >= index.size():
		_wrong = "the meta names id %d of %d" % [read.x, index.size()]
	elif named and not is_id(StringName(index[read.x])):
		_wrong = "the meta names %s, which is no id" % index[read.x]
	else:
		return read
	return Vector2i(0, -1)


## A staff of the rack read at `at` (`_put_staff`) and hung (only when `named`): where it ends, or -1 with the
## reason in `_wrong`.
func _read_staff(bytes: PackedByteArray, at: int, index: PackedStringArray, named: bool) -> int:
	var staff := KeptStaff.new()
	var which: Vector2i = _read_id(bytes, at, index, named)
	if which.y < 0:
		return -1
	# Without the index any id does: what is checked is the rest.
	staff.id = StringName(index[which.x]) if named else &"staff"
	at = which.y
	var held: Array[StaffNumbers] = []
	for i in 2:
		var read: Array = GroundLoadout.decode_rolled(bytes, at, bytes.size())
		if read.is_empty():
			return _refuse("a kept staff's numbers are cut short or not plain")
		if read[0] != null and not (read[0] as StaffNumbers).built_in.is_empty():
			return _refuse("a kept staff's built-in cards where its numbers are")
		held.append(read[0])
		at = read[1]
	staff.numbers = held[0]
	staff.found = held[1]
	var spent: Vector2i = _varint(bytes, at, KeptStaff.MAX_SPENT)
	if spent.y < 0:
		return _refuse("what was spent on a kept staff is not a whole number of its bytes")
	staff.spent = spent.x
	at = spent.y
	if at + 10 > bytes.size():
		return _refuse("the meta is cut short")
	staff.run_seed = bytes.decode_s64(at)
	staff.twin = bytes[at + 8]
	var sigils: int = bytes[at + 9]
	at += 10
	if sigils > SigilBase.MOST_A_STAFF:
		return _refuse("a kept staff with %d sigils" % sigils)
	for i in sigils:
		which = _read_id(bytes, at, index, named)
		if which.y < 0:
			return -1
		staff.sigils.append(StringName(index[which.x]) if named else StringName("sigil_%d" % which.x))
		at = which.y
	at = _read_wood(bytes, at, index, named, staff)
	if at < 0:
		return -1
	var problem: String = staff.saved_problem()
	if problem != "":
		return _refuse("a kept staff: %s" % problem)
	if named:
		rack.append(staff)
	return at


## What the Staffsmith did to `staff`, read at `at` (`_put_staff`): where it ends, or -1 with the reason in `_wrong`.
func _read_wood(bytes: PackedByteArray, at: int, index: PackedStringArray, named: bool, staff: KeptStaff) -> int:
	if at + 2 > bytes.size():
		return _refuse("the meta is cut short")
	var open: int = bytes[at]
	var count: int = bytes[at + 1]
	at += 2
	if count > StaffNumbers.MOST_BUILT_IN or open > count:
		return _refuse("a kept staff with %d places open of %d" % [open, count])
	for i in count:
		var which: Vector2i = _varint(bytes, at, MAX_IDS)
		if which.y < 0 or (named and which.x > index.size()):
			return _refuse("a card built into a kept staff is none")
		at = which.y
		if which.x == 0:
			staff.wood.append(&"")
		else:
			staff.wood.append(StringName(index[which.x - 1]) if named else StringName("card_%d" % which.x))
	for i in open:
		var price: Vector2i = _varint(bytes, at, KeptStaff.MAX_SPENT)
		if price.y < 0:
			return _refuse("what a kept staff's place cost is not a whole number of its bytes")
		staff.place_prices.append(price.x)
		at = price.y
	var numbers: Array[int] = []
	for most: int in [KeptStaff.MAX_ROLLS, KeptStaff.MAX_SPENT]:
		var read: Vector2i = _varint(bytes, at, most)
		if read.y < 0:
			return _refuse("how often a kept staff drew a card is not a whole number of its bytes")
		numbers.append(read.x)
		at = read.y
	staff.rolls = numbers[0]
	staff.burned = numbers[1]
	if staff.numbers != null:
		staff.numbers = staff.numbers.with_built_in(staff.wood.slice(0, open))
	return at


func _refuse(why: String) -> int:
	_wrong = why
	return -1


## A kept staff's bytes: its id's place in `index`, its numbers now and as found (`GroundLoadout.encode_rolled`; a
## byte of 0: it never grew), what was spent on it (a varint), its run's seed (eight bytes), its `twin`
## (a byte), its sigils (a byte of count, then each one's place), and what the Staffsmith did (docs/milestones/
## staffsmith.md): how many places are open (a byte), the cards the wood remembers (a byte of count, then each one's
## place and 1, or 0 for none), what each open place cost (a varint each), how many were drawn and for how much (a varint each).
static func _put_staff(out: PackedByteArray, staff: KeptStaff, index: PackedStringArray) -> String:
	var ids: Array[StringName] = [staff.id]
	ids.append_array(staff.sigils)
	ids.append_array(staff.wood.filter(func(id: StringName) -> bool: return id != &""))
	for id: StringName in ids:
		if _index_of_id(index, id) < 0:
			return "the meta's rack names %s, which the content has not" % id
	_put_varint(out, _index_of_id(index, staff.id))
	GroundLoadout.encode_rolled(out, staff.numbers.with_built_in([]))
	GroundLoadout.encode_rolled(out, staff.found)
	_put_varint(out, staff.spent)
	var at: int = out.size()
	out.resize(at + 8)
	out.encode_s64(at, staff.run_seed)
	out.append(staff.twin)
	out.append(staff.sigils.size())
	for id: StringName in staff.sigils:
		_put_varint(out, _index_of_id(index, id))
	out.append(staff.places())
	out.append(staff.wood.size())
	for id: StringName in staff.wood:
		_put_varint(out, 0 if id == &"" else _index_of_id(index, id) + 1)
	for price: int in staff.place_prices:
		_put_varint(out, price)
	_put_varint(out, staff.rolls)
	_put_varint(out, staff.burned)
	return ""


## `id` in the sorted list `list` with `number` beside it in `numbers` (0 takes it away). False, changing nothing, for
## what is not an id, a number past MAX_RANK or below 0, or one more thing past MAX_IDS.
static func _set_number(list: Array[StringName], numbers: PackedInt32Array, id: StringName, number: int) -> bool:
	if not is_id(id) or number < 0 or number > MAX_RANK:
		return false
	var at: int = list.find(id)
	if at >= 0:
		if number == 0:
			list.remove_at(at)
			numbers.remove_at(at)
		else:
			numbers[at] = number
		return true
	if number == 0:
		return true
	if list.size() >= MAX_IDS:
		return false
	at = _place_of(list, id)
	list.insert(at, id)
	numbers.insert(at, number)
	return true


## The number beside `id` in the sorted list `list` (0: it is not there).
static func _number_of(list: Array[StringName], numbers: PackedInt32Array, id: StringName) -> int:
	var at: int = list.find(id)
	return numbers[at] if at >= 0 else 0


static func _table(list: Array[StringName], numbers: PackedInt32Array) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for at in list.size():
		out[list[at]] = numbers[at]
	return out


## A list's bytes: its count, then each id's place in `index` (a varint), and its rank from `ranks`
## when there are ranks.
static func _put_list(out: PackedByteArray, list: Array, index: PackedStringArray, ranks: PackedInt32Array) -> String:
	if list.size() > MAX_IDS:
		return "the meta holds %d ids in one list" % list.size()
	var at: int = out.size()
	out.resize(at + 2)
	out.encode_u16(at, list.size())
	for i in list.size():
		var place: int = _index_of_id(index, list[i])
		if place < 0:
			return "the meta names %s, which the content has not" % list[i]
		if place >= MAX_IDS:
			return "the content holds more than %d ids" % MAX_IDS
		_put_varint(out, place)
		if not ranks.is_empty():
			out.append(clampi(ranks[i], 1, MAX_RANK))
	return ""


## `id`'s place in `index` (sorted), or -1.
static func _index_of_id(index: PackedStringArray, id: StringName) -> int:
	var text: String = String(id)
	var at: int = index.bsearch(text)
	return at if at < index.size() and index[at] == text else -1


## Where `id` goes in `list` (sorted by `String` order).
static func _place_of(list: Array, id: StringName) -> int:
	var text: String = String(id)
	var at: int = 0
	while at < list.size() and String(list[at]) < text:
		at += 1
	return at


## A whole number 0 or more, seven bits a byte, the lowest first, the high bit set on every byte but
## the last.
static func _put_varint(out: PackedByteArray, value: int) -> void:
	while value >= 0x80:
		out.append((value & 0x7f) | 0x80)
		value >>= 7
	out.append(value)


## The varint at `at` and where it ends (`Vector2i(value, end)`), or an end of -1 when it is cut
## short, takes more bytes than its fewest, or is past `most`.
static func _varint(bytes: PackedByteArray, at: int, most: int) -> Vector2i:
	var value: int = 0
	var shift: int = 0
	while true:
		if at >= bytes.size() or shift > 28:
			return Vector2i(0, -1)
		var byte: int = bytes[at]
		at += 1
		value |= (byte & 0x7f) << shift
		if byte & 0x80 == 0:
			# A last byte of 0 after others is a longer form of a shorter number.
			if byte == 0 and shift > 0:
				return Vector2i(0, -1)
			break
		shift += 7
	if value > most:
		return Vector2i(0, -1)
	return Vector2i(value, at)


func _to_string() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if all_unlocked:
		parts.append("all unlocked")
	parts.append("runedust %d" % runedust)
	for at in _built.size():
		parts.append("%s %d" % [_built[at], _ranks[at]])
	if heartwood != 0:
		parts.append("heartwood %d" % heartwood)
	for at in _bosses.size():
		parts.append("%s beaten %d" % [_bosses[at], _beaten[at]])
	for staff: KeptStaff in rack:
		parts.append(str(staff))
	for at in SETS.size():
		if not (_sets[at] as Array).is_empty():
			parts.append("%s: %s" % [SETS[at], ", ".join(PackedStringArray(_sets[at]))])
	return "RunMeta(%s)" % "; ".join(parts)
