extends RefCounted
## The figures of the build-steering bench, from the records of its runs (build_run.gd), and the tables they are
## printed in. A figure is a Vector2: the mean, and its standard error reckoned over seeds (the builds and players of one
## seed walk the same map, so they are not counted as runs apart).

const Targets := preload("res://tests/bots/build_targets.gd")
const Walk := preload("res://tests/bots/build_run.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const PLACES: int = 5
const WORST: int = 8
## The owner's target (2026-12-30): good by the end of this place for a player who steers in TARGET of the runs; about
## TOO_EASY is too easy.
const TARGET_PLACE: int = 2
const TARGET: float = 2.0 / 3.0
const TOO_EASY: float = 0.9

var records: Array[Walk.Record] = []


func _init(of: Array[Walk.Record] = []) -> void:
	records = of


## The records of one player, and of one build (empty: of all).
func only(steers: bool, target: StringName = &"") -> Array[Walk.Record]:
	return records.filter(func(record: Walk.Record) -> bool: return record.steers == steers and (target == &"" or record.target == target))


## The mean over `among` of `value` (Callable(record) -> float; NAN: the run has none).
static func mean(among: Array[Walk.Record], value: Callable) -> Vector2:
	var sums: Dictionary[int, float] = {}
	var counts: Dictionary[int, int] = {}
	for record: Walk.Record in among:
		var got: float = value.call(record)
		if not is_nan(got):
			sums[record.seed_value] = float(sums.get(record.seed_value, 0.0)) + got
			counts[record.seed_value] = int(counts.get(record.seed_value, 0)) + 1
	var total: float = 0.0
	for seed_value: int in sums:
		total += sums[seed_value] / float(counts[seed_value])
	var middle: float = total / float(maxi(sums.size(), 1))
	var spread: float = 0.0
	for seed_value: int in sums:
		spread += pow(sums[seed_value] / float(counts[seed_value]) - middle, 2.0)
	return Vector2(middle, sqrt(spread / float(maxi(sums.size() - 1, 1)) / float(maxi(sums.size(), 1))))


## The share of runs that had reached `stage` by the end of place `place` (1 to PLACES).
static func reached(among: Array[Walk.Record], stage: Targets.Stage, place: int) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float: return 1.0 if record.reached[stage] != Walk.NEVER and record.reached[stage] <= record.ends[place - 1] else 0.0)


## The room half the runs had reached `stage` in (Walk.NEVER: fewer than half ever do).
static func median_room(among: Array[Walk.Record], stage: Targets.Stage) -> int:
	var rooms := PackedInt32Array()
	for record: Walk.Record in among:
		rooms.append(record.reached[stage] if record.reached[stage] != Walk.NEVER else 1 << 30)
	rooms.sort()
	@warning_ignore("integer_division")
	var middle: int = rooms[(rooms.size() - 1) / 2] if not rooms.is_empty() else 1 << 30
	return middle if middle < 1 << 30 else Walk.NEVER


## The share of the chests of `place` (0: of every place) with something for the build.
static func useful_chests(among: Array[Walk.Record], place: int = 0) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float:
		var opened: int = 0
		var useful: int = 0
		for at in record.chests.size():
			if place == 0 or at == place - 1:
				opened += record.chests[at]
				useful += record.useful[at]
		return float(useful) / float(opened) if opened > 0 else NAN)


## The share of door choices with one door clearly best for the build.
static func clear_doors(among: Array[Walk.Record]) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float: return float(record.clear) / float(record.choices) if record.choices > 0 else NAN)


## How likely one given card of `cards` was offered by the end of `place`.
static func offered(among: Array[Walk.Record], cards: Array[StringName], place: int) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float:
		var seen: int = 0
		for card: StringName in cards:
			seen += 1 if int(record.offered.get(card, PLACES + 1)) <= place else 0
		return float(seen) / float(maxi(cards.size(), 1)))


## How likely one card of `kind` that the build wants (its core and supports, but for what its starter has) was offered by
## the end of `place`.
static func wanted(among: Array[Walk.Record], kind: StringName, place: int) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float: return _share_seen(record, record.wants.get(kind, []).map(func(card: StringName) -> Array: return [card]), place))


## How likely the card of `kind` the core lacked at the start (any card of its group) was offered by the end of `place`.
static func core_seen(among: Array[Walk.Record], kind: StringName, place: int) -> Vector2:
	return mean(among, func(record: Walk.Record) -> float: return _share_seen(record, record.lacks.get(kind, []), place))


## The share of `groups` any card of was offered by the end of `place` (NAN: no groups).
static func _share_seen(record: Walk.Record, groups: Array, place: int) -> float:
	if groups.is_empty():
		return NAN
	return float(groups.filter(func(group: Array) -> bool: return group.any(func(card: StringName) -> bool: return int(record.offered.get(card, PLACES + 1)) <= place)).size()) / float(groups.size())


## The build that is good least often by the end of `place`, and how often.
func weakest(place: int) -> String:
	var worst: String = ""
	var least: float = 2.0
	for target: Targets.Target in Targets.all():
		var among: Array[Walk.Record] = only(true, target.id)
		var share: float = reached(among, Targets.Stage.GOOD, place).x
		if not among.is_empty() and share < least:
			least = share
			worst = "%s %.0f %%" % [target.title, 100.0 * share]
	return worst


## How alike two runs of one build end: of the build's cards either holds, the share both hold.
static func alike(among: Array[Walk.Record]) -> float:
	var before: Dictionary[StringName, Walk.Record] = {}
	var sum: float = 0.0
	var pairs: int = 0
	for record: Walk.Record in among:
		if before.has(record.target):
			var mine: Array = record.holds[-1]
			var other: Array = before[record.target].holds[-1]
			var both: int = mine.filter(func(card: StringName) -> bool: return other.has(card)).size()
			sum += float(both) / float(maxi(mine.size() + other.size() - both, 1))
			pairs += 1
		before[record.target] = record
	return sum / float(maxi(pairs, 1))


## Every table of one variant. `cards`: every card of the pool, by kind.
func report(cards: Dictionary[StringName, Array]) -> String:
	var out := PackedStringArray(["", "**The target:** a player who steers has a good build by the end of place %d in %s of the runs; the aim is about %.0f %%, and about %.0f %% is too easy." % [TARGET_PLACE, _share(reached(only(true), Targets.Stage.GOOD, TARGET_PLACE)), 100.0 * TARGET, 100.0 * TOO_EASY]])
	out.append_array(_stages())
	out.append_array(_builds())
	out.append_array(_chests())
	out.append_array(_odds(cards))
	out.append_array(_sources())
	return "\n".join(out)


## The heading of the table of what-ifs, and a variant's row in it.
static func compare_head() -> String:
	var heads := PackedStringArray(["what-if", "good by place 2 (steers)", "by place 1", "by place 3", "weakest build by place 2", "any door: good by place 2", "great at the end", "a wanted modifier offered by place 2", "a wanted carrier offered by place 2", "chests with something useful", "doors clearly better", "two runs alike"])
	return "| %s |\n|%s" % [" | ".join(heads), " --- |".repeat(heads.size())]


func compare_row(id: StringName) -> String:
	var steers: Array[Walk.Record] = only(true)
	var good := Targets.Stage.GOOD
	return "| %s |" % " | ".join(PackedStringArray([
		"`%s`: %s" % [id, Variants.title_of(id)],
		_share(reached(steers, good, TARGET_PLACE)), _share(reached(steers, good, 1)), _share(reached(steers, good, 3)),
		weakest(TARGET_PLACE), _share(reached(only(false), good, TARGET_PLACE)), _share(reached(steers, Targets.Stage.GREAT, PLACES)),
		_share(wanted(steers, &"modifier", TARGET_PLACE)), _share(wanted(steers, &"carrier", TARGET_PLACE)),
		_share(useful_chests(steers)), _share(clear_doors(steers)), "%.0f %%" % (100.0 * alike(steers)),
	]))


func _stages() -> PackedStringArray:
	var out := PackedStringArray(["", "**How far the build is by the end of each place** (all builds)", "", "| player | stage | place 1 | place 2 | place 3 | place 4 | place 5 | half are there by room |", "| --- | --- | --- | --- | --- | --- | --- | --- |"])
	for steers: bool in [true, false]:
		var among: Array[Walk.Record] = only(steers)
		for stage: Targets.Stage in [Targets.Stage.ON_ITS_WAY, Targets.Stage.GOOD, Targets.Stage.GREAT]:
			var row := PackedStringArray()
			for place in range(1, PLACES + 1):
				row.append(_share(reached(among, stage, place)))
			out.append("| %s | %s | %s | %s |" % [_player(steers), _stage(stage), " | ".join(row), _room(median_room(among, stage))])
	return out


func _builds() -> PackedStringArray:
	var out := PackedStringArray(["", "**By build** (steers / any door)", "", "| build | kind | on its way by place 2 | good by place 2 | good by place 3 | good at the end | great at the end | good by room | chests useful | doors clearly better |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"])
	for target: Targets.Target in Targets.all():
		var steers: Array[Walk.Record] = only(true, target.id)
		var other: Array[Walk.Record] = only(false, target.id)
		if steers.is_empty():
			continue
		out.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % [
			target.title, target.sort,
			_pair(reached(steers, Targets.Stage.ON_ITS_WAY, 2), reached(other, Targets.Stage.ON_ITS_WAY, 2)),
			_pair(reached(steers, Targets.Stage.GOOD, 2), reached(other, Targets.Stage.GOOD, 2)),
			_pair(reached(steers, Targets.Stage.GOOD, 3), reached(other, Targets.Stage.GOOD, 3)),
			_pair(reached(steers, Targets.Stage.GOOD, PLACES), reached(other, Targets.Stage.GOOD, PLACES)),
			_pair(reached(steers, Targets.Stage.GREAT, PLACES), reached(other, Targets.Stage.GREAT, PLACES)),
			"%s / %s" % [_room(median_room(steers, Targets.Stage.GOOD)), _room(median_room(other, Targets.Stage.GOOD))],
			_pair(useful_chests(steers), useful_chests(other)), _share(clear_doors(steers)),
		])
	return out


func _chests() -> PackedStringArray:
	var out := PackedStringArray(["", "**Chests with something for the build, and doors** (while it is not great yet)", "", "| player | place 1 | place 2 | place 3 | place 4 | place 5 | all | door choices a run | one door clearly better | merges a run | coins left |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"])
	for steers: bool in [true, false]:
		var among: Array[Walk.Record] = only(steers)
		var row := PackedStringArray()
		for place in range(1, PLACES + 1):
			row.append(_share(useful_chests(among, place)))
		out.append("| %s | %s | %s | %.1f | %s | %.1f | %.0f |" % [
			_player(steers), " | ".join(row), _share(useful_chests(among)),
			mean(among, func(record: Walk.Record) -> float: return float(record.choices)).x, _share(clear_doors(among)),
			mean(among, func(record: Walk.Record) -> float: return float(record.merges)).x,
			mean(among, func(record: Walk.Record) -> float: return float(record.coins_left)).x,
		])
	return out


func _odds(cards: Dictionary[StringName, Array]) -> PackedStringArray:
	var out := PackedStringArray(["", "**One given card offered at least once** (a chest, a shop, an elite's; the player who steers)", "", "| cards | place 1 | place 2 | place 3 | place 4 | place 5 |", "| --- | --- | --- | --- | --- | --- |"])
	var among: Array[Walk.Record] = only(true)
	var rows: Dictionary[String, Array] = {"every card (%d)" % _flat(cards).size(): _flat(cards)}
	for kind: StringName in cards:
		rows["%ss (%d)" % [kind, cards[kind].size()]] = cards[kind]
	for title: String in rows:
		out.append("| %s | %s |" % [title, " | ".join(_by_place(among, rows[title]))])
	for kind: StringName in [&"modifier", &"carrier"]:
		for row: Array in [["a %s its build wants", wanted], ["the %s its core lacked", core_seen]]:
			out.append("| %s | %s |" % [row[0] % kind, " | ".join(range(1, PLACES + 1).map(func(place: int) -> String: return _share((row[1] as Callable).call(among, kind, place))))])
	var each: Array[StringName] = _flat(cards)
	var odds: Dictionary[StringName, float] = {}
	for card: StringName in each:
		odds[card] = offered(among, [card] as Array[StringName], PLACES).x
	each.sort_custom(func(a: StringName, b: StringName) -> bool: return odds[a] < odds[b] or (odds[a] == odds[b] and String(a) < String(b)))
	out.append_array(["", "Seen least by the end: %s." % ", ".join(each.slice(0, WORST).map(func(card: StringName) -> String: return "%s %.0f %%" % [card, 100.0 * odds[card]]))])
	return out


func _by_place(among: Array[Walk.Record], cards: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for place in range(1, PLACES + 1):
		out.append(_share(offered(among, Array(cards, TYPE_STRING_NAME, &"", null), place)))
	return out


func _sources() -> PackedStringArray:
	var out := PackedStringArray(["", "**Where the build's cards came from** (cards taken a run; a chest's: how many were opened a run, and how often one had something)", "", "| from | doors to it shown a place | steers | opened | useful | any door | opened | useful |", "| --- | --- | --- | --- | --- | --- | --- | --- |"])
	var names: Dictionary[StringName, float] = {}
	for record: Walk.Record in records:
		for source: StringName in record.sources:
			names[source] = float(names.get(source, 0.0)) + float(record.sources[source])
		for kind: StringName in record.chest_kinds:
			names[kind] = float(names.get(kind, 0.0))
	var sorted: Array = names.keys()
	sorted.sort_custom(func(a: StringName, b: StringName) -> bool: return names[a] > names[b] or (names[a] == names[b] and String(a) < String(b)))
	for source: StringName in sorted:
		var cells := PackedStringArray(["%.1f" % (_shown(source) / float(PLACES))])
		for steers: bool in [true, false]:
			var among: Array[Walk.Record] = only(steers)
			var opened: int = 0
			var useful: int = 0
			for record: Walk.Record in among:
				var row: PackedInt32Array = record.chest_kinds.get(source, PackedInt32Array([0, 0]))
				opened += row[0]
				useful += row[1]
			cells.append("%.2f" % mean(among, func(record: Walk.Record) -> float: return float(record.sources.get(source, 0))).x)
			cells.append("%.2f" % (float(opened) / float(among.size())) if opened > 0 else "–")
			cells.append("%.0f %%" % (100.0 * float(useful) / float(opened)) if opened > 0 else "–")
		out.append("| %s | %s |" % [source, " | ".join(cells)])
	return out


## The doors to a room of `kind` a run of the player who steers comes past.
func _shown(kind: StringName) -> float:
	return mean(only(true), func(record: Walk.Record) -> float: return record.doors.reduce(func(sum: float, place: Dictionary) -> float: return sum + float(place.get(kind, 0)), 0.0)).x


static func _flat(cards: Dictionary[StringName, Array]) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind: StringName in cards:
		out.append_array(cards[kind])
	return out


static func _share(figure: Vector2) -> String:
	return "%.0f %% ± %.0f" % [100.0 * figure.x, ceilf(100.0 * figure.y)]


static func _pair(steers: Vector2, other: Vector2) -> String:
	return "%.0f / %.0f %%" % [100.0 * steers.x, 100.0 * other.x]


static func _room(room: int) -> String:
	return "never" if room == Walk.NEVER else str(room)


static func _player(steers: bool) -> String:
	return "steers" if steers else "any door"


static func _stage(stage: Targets.Stage) -> String:
	return ["none", "on its way", "good", "great"][stage]
