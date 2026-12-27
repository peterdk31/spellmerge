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
##   hub's payments), the host's seats (a bit each: the seats the recording machine played) and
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
##   sorted by index and names each once; a varint takes its fewest bytes. Read as strictly as a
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
## The most bytes in all: far past the content (about 150 meta ids in 2026-12).
const MAX_BYTES: int = 4096
## The bytes of a meta of nothing: the flags, the seats, a Runedust of 0, and a count of none for
## the things built and each set.
const EMPTY_BYTES: int = 3 + 2 + 2 * 9

## Every card, relic and sigil unlocked, whatever the sets say.
var all_unlocked: bool = false
## The party's Runedust, 0 to MAX_RUNEDUST.
var runedust: int = 0
## The seats the recording machine played (a bit each), as the header was written.
var host_seats: int = 0
## The seats (a bit each) whose player's own save has done a deed that wakes a run's last foe (`DeedRule.wakes`): an online
## guest's, told by its machine in the hub (`waking_told_requested`).
var waking: int = 0
## The things built (sorted by `String` order, each once) and their ranks (1 to MAX_RANK), by place.
var _built: Array[StringName] = []
var _ranks: PackedInt32Array = PackedInt32Array()
## Each set of `SETS`, by its place there: ids sorted by `String` order, each once.
var _sets: Array[Array] = []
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
	var at: int = _built.find(id)
	return _ranks[at] if at >= 0 else 0


## `id` built to `rank` (0 takes it away). Returns false, changing nothing, for what is not an id, a
## rank past MAX_RANK or below 0, or one more thing past MAX_IDS.
func set_rank(id: StringName, rank: int) -> bool:
	if not is_id(id) or rank < 0 or rank > MAX_RANK:
		return false
	var at: int = _built.find(id)
	if at >= 0:
		if rank == 0:
			_built.remove_at(at)
			_ranks.remove_at(at)
		else:
			_ranks[at] = rank
		return true
	if rank == 0:
		return true
	if _built.size() >= MAX_IDS:
		return false
	at = _place_of(_built, id)
	_built.insert(at, id)
	_ranks.insert(at, rank)
	return true


## Everything built, by id (sorted), with its rank (a copy).
func built() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for at in _built.size():
		out[_built[at]] = _ranks[at]
	return out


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


## True for a meta of nothing: nothing unlocked by it, built, done, found or chosen, no Runedust.
func is_empty() -> bool:
	if all_unlocked or runedust != 0 or host_seats != 0 or waking != 0 or not _built.is_empty():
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
	for at in SETS.size():
		(made._sets[at] as Array).assign(_sets[at])
	return made


func equals(other: RunMeta) -> bool:
	if other == null or other.all_unlocked != all_unlocked or other.runedust != runedust or other.host_seats != host_seats or other.waking != waking:
		return false
	if other._built != _built or other._ranks != _ranks:
		return false
	for at in SETS.size():
		if other._sets[at] != _sets[at]:
			return false
	return true


## A copy with only the ids `index` holds (`index_of`): what a header may carry. A deleted entry kept
## in an old save is dropped here, so no decoder meets it.
func known_in(index: PackedStringArray) -> RunMeta:
	var made := copy()
	for at in range(made._built.size() - 1, -1, -1):
		if _index_of_id(index, made._built[at]) < 0:
			made._built.remove_at(at)
			made._ranks.remove_at(at)
	for list: Array in made._sets:
		for at in range(list.size() - 1, -1, -1):
			if _index_of_id(index, list[at]) < 0:
				list.remove_at(at)
	return made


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
	var lists: Array[Array] = [_built]
	lists.append_array(_sets)
	for list_at in lists.size():
		var ranked: bool = list_at == 0
		if at + 2 > bytes.size():
			return "the meta is cut short"
		var count: int = bytes.decode_u16(at)
		at += 2
		var last: int = -1
		for i in count:
			var read: Vector2i = _varint(bytes, at, MAX_IDS - 1)
			if read.y < 0:
				return "the meta names an id that is not a whole number of its bytes"
			at = read.y
			if read.x <= last:
				return "the meta's ids out of order or named twice"
			last = read.x
			if named and read.x >= index.size():
				return "the meta names id %d of %d" % [read.x, index.size()]
			if ranked:
				if at >= bytes.size():
					return "the meta is cut short"
				var rank: int = bytes[at]
				at += 1
				if rank < 1:
					return "the meta's rank 0"
				_ranks.append(rank)
			if named:
				var id := StringName(index[read.x])
				if not is_id(id):
					return "the meta names %s, which is no id" % index[read.x]
				lists[list_at].append(id)
			if at - start > MAX_BYTES:
				return "the meta takes more than %d bytes" % MAX_BYTES
	if at - start > MAX_BYTES:
		return "the meta takes more than %d bytes" % MAX_BYTES
	read_to = at
	return ""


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
	for at in SETS.size():
		if not (_sets[at] as Array).is_empty():
			parts.append("%s: %s" % [SETS[at], ", ".join(PackedStringArray(_sets[at]))])
	return "RunMeta(%s)" % "; ".join(parts)
