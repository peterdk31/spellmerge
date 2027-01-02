class_name ChamberRules
extends Resource
## One level of a chamber run (docs/milestones/chamber-runs.md, "The map"; `ChamberGenerator`,
## gameplay/run): rows of rooms joined by doors, row 0 its first room, its last row its boss. One entry
## of `RunDefinition.chambers`. What the level is made of is its `rules`, a biome's `MapRules`: the
## biome (and those it borrows rooms from), the first room's kind (`start_kind`), the kind table, the
## budget, spawning and elites. What a chamber level adds: its `rows`, how wide a row is and how many
## doors a room has, the rows that are no fight (`breather_rows`), and its mini boss's row
## (`mini_boss_row`), one room every party passes halfway.
##
## **The kind table is read by row** of the level (`KindRule.first_row`, `last_row`, `weight`,
## `max_per_run`, a level's), never by depth over bridges, so a line that asks for a place off the way or
## a dead end means nothing here and is a problem (`problems`), as are `least` and `chance`: a row's
## rooms are its lines by `weight`. The boss's line stands deepest, as in a biome. A line of a kind that has a
## row of its own (`has_own_row`: a breather row's, the mini boss's) is no line of the table: it is never rolled,
## and only who fills its rooms is read (`KindRule.foes`), so a line of a world's place serves here as it is.
##
## **Depth is the run's**: a room's depth is its row counted from the run's start across every level,
## which the rules' `scale_depth` and `elite_depth` and an enemy's `min_depth` are read against.
##
## Nothing of the map's space is read: `rooms_min`, `rooms_max`, `fights_on_way`, `styles`,
## `secret_ways`, `room_gap`, `longest_bridge`, `off_way_loot`, `gates` and the pockets are the biome
## map's alone.

## The least and most rows a level may have, its first room's and its boss's counted.
const LEAST_ROWS: int = 3
const MOST_ROWS: int = 16
## The most rooms in a row, and doors out of a room: a room's template has four sockets at most, one of
## them its entrance.
const MOST_DOORS: int = 3
## The different offers a kind's chest must be able to make for a run to have the kind (`leave_out_thin`):
## a chest's pick of three.
const LEAST_OFFERS: int = 3

## What the level is made of (the class doc).
@export var rules: MapRules = null
## How many rows it has, its first room's (row 0) and its boss's (the last) counted.
@export_range(3, 16) var rows: int = 11
## How many rooms a row holds and how many doors a room has, at least and at most. A row's rooms may
## have fewer: a breather row of one kind, the mini boss's row and the boss's are one room, and a room has no more doors
## than its kind's templates have sockets past the entrance.
@export_range(1, 3) var doors_least: int = 2
@export_range(1, 3) var doors_most: int = 3
## Its rows that are no fight, each with its kinds; every other row between the first and the boss's is
## the kind table's (but the mini boss's). One that names a single kind is one room every party passes, so a
## level's other bosses stand in such a row too (the wizard's castle).
@export var breather_rows: Array[BreatherRow] = []
## Its mini boss's row (the owner, 2026-12-24: "a mini boss when halfway through each biome"): one room,
## so every party passes it, counted as a breather's row is (below 0 from the end). 0: no mini boss.
@export var mini_boss_row: int = 0
## The kind of the room in it, one filled by a mini boss (`RoomKind.FILL_MINI_BOSS`). Which one stands
## there is the biome's own (`RoomKind.home_first`, `RunContent.mini_boss_pool`).
@export var mini_boss_kind: StringName = &"chamber_mini_boss"
## The rows its rescue room may stand in, from and to (both counted in it; 0: it has none): one room of one of them, by the
## run's seed, with a door to it from every room of the row before, beside another (the owner, 2027-01-02: "It should be
## its own room"; docs/milestones/rescue-room.md). Only while somebody is left to free (`RunDefinition.for_rescue`).
@export var rescue_from: int = 0
@export var rescue_to: int = 0
@export var rescue_kind: StringName = &"rescue"
## The kinds of room a folk's cage may stand in here (`FolkCages.chamber_for`): the boss's, which every
## party passes. None: a folk is caged in the level before. In a run with a rescue room only a `first_biome` folk is.
@export var cage_kinds: Array[StringName] = [&"boss"]
## A factor more on its boss's room's scale by the players, from one (its start) to four (its end), over
## the run's own (`RunScaling.per_player`; null: 1): below 1 for a boss whose health would grow faster
## than a party's strength does. It weighs whatever stands in that room, a boss's adds too.
@export var boss_per_player: ScaleCurve = null
## Its first rows whose fights each leave a chest of `early_chest` (a reward table's id) beside what their door promised, so
## a new run soon has something to build with. 0 rows: none.
@export_range(0, 16) var early_rows: int = 0
@export var early_chest: StringName = &""


## A copy of its own, down to its rules (`MapRules.copied`), for `RunDefinition.copied`.
func copied() -> ChamberRules:
	var made: ChamberRules = duplicate(false)
	made.rules = rules.copied() if rules != null else null
	made.breather_rows = breather_rows.duplicate()
	made.cage_kinds = cage_kinds.duplicate()
	return made


## Leaves out each line of the kind table whose chest cannot make LEAST_OFFERS different offers from
## what `pool`, the run's, holds: a fresh save has no trigger card yet, so no door promises triggers. Its
## boss's line, those of kinds with a row of their own (they say who stands there) and the kinds with no chest stay. Changes the level itself: call it on a copy
## (`RunDefinition.for_pool`).
func leave_out_thin(content: RunContent, pool: ContentPool) -> void:
	var kept: Array[KindRule] = []
	for line: KindRule in rules.kinds:
		if line == null or line.stands_deepest() or has_own_row(line.kind) or not _is_thin(content.kind(line.kind), content, pool):
			kept.append(line)
	rules.kinds = kept


static func _is_thin(kind: RoomKind, content: RunContent, pool: ContentPool) -> bool:
	if kind == null or kind.rewards == &"":
		return false
	var table: RewardTable = pool.table(content.reward_table(kind.rewards))
	return table != null and table.different_offers(pool.cards()) < LEAST_OFFERS


## The breather row that is the level's row `row` (null: the kind table's, the first room's,
## the mini boss's or the boss's).
func breather_at(row: int) -> BreatherRow:
	for breather: BreatherRow in breather_rows:
		if breather != null and KindRule.row_at(breather.row, rows) == row:
			return breather
	return null


## True when the level's row `row` is its mini boss's.
func is_mini_boss_row(row: int) -> bool:
	return mini_boss_row != 0 and KindRule.row_at(mini_boss_row, rows) == row


## True when the level's rescue room may stand in its row `row`.
func may_rescue_in(row: int) -> bool:
	return rescue_from > 0 and row >= rescue_from and row <= rescue_to


## The factor the level adds to the scale of its row `row` in a run of `players` players (`boss_per_player`).
func row_scale(row: int, players: int) -> float:
	return RunScaling.for_players(boss_per_player, players) if row == rows - 1 else 1.0


## The table of the chest a fight of its row `row` leaves beside `own`, its room's own table (empty: none; a room with no
## chest of its own, as the rescue room, gets none, and one whose own is that table no second).
func chest_beside(row: int, own: StringName) -> StringName:
	return early_chest if row >= 1 and row <= early_rows and own != &"" and own != early_chest else &""


## True when the level's row `row` is one room of a kind named for it: its first room's, its mini boss's
## or its boss's. Every party passes it.
func is_one_room(row: int) -> bool:
	return row == 0 or row == rows - 1 or is_mini_boss_row(row)


## The boss's line (the one standing deepest; null: none).
func boss_line() -> KindRule:
	for line: KindRule in rules.kinds:
		if line != null and line.stands_deepest():
			return line
	return null


## True when rooms of kind `kind_id` have a row of their own: the mini boss's, or a breather row's.
func has_own_row(kind_id: StringName) -> bool:
	if (mini_boss_row != 0 and kind_id == mini_boss_kind) or (rescue_from > 0 and kind_id == rescue_kind):
		return true
	return breather_rows.any(func(breather: BreatherRow) -> bool: return breather != null and breather.kinds.has(kind_id))


## The lines of the kind table that may stand in the level's row `row` (a table row's; the boss's and the kinds
## with a row of their own left out).
func lines_at(row: int) -> Array[KindRule]:
	var found: Array[KindRule] = []
	for line: KindRule in rules.kinds:
		if line != null and not line.stands_deepest() and not has_own_row(line.kind) and line.takes_row(row, rows):
			found.append(line)
	return found


## Every kind that may stand in the level's row `row`, each once: its first room's, the mini
## boss's, a breather row's, the table's lines with the rescue room's, or the boss's.
func kinds_at(row: int) -> Array[StringName]:
	if row == 0:
		return [rules.start_kind] as Array[StringName]
	if row == rows - 1:
		return [boss_line().kind] as Array[StringName]
	if is_mini_boss_row(row):
		return [mini_boss_kind] as Array[StringName]
	var breather: BreatherRow = breather_at(row)
	if breather != null:
		return breather.kinds
	var found: Array[StringName] = []
	for line: KindRule in lines_at(row):
		found.append(line.kind)
	if may_rescue_in(row):
		found.append(rescue_kind)
	return found


## The templates that may stand as a room of kind `kind_id` with `sockets` sockets at least, in id order:
## the level's biome's own or borrowed ones (`MapRules.biome_templates`) hosting the kind, or the kind it
## stands in the templates of (`RoomKind.hosted_as`).
func templates(content: RunContent, shapes: Dictionary, kind_id: StringName, sockets: int) -> Array[RoomBase]:
	return rules.biome_templates(content, shapes, kind_id, sockets)


## Those of them that may stand in the level's row `row` (`RoomBase.stands_at`).
func templates_at(content: RunContent, shapes: Dictionary, kind_id: StringName, sockets: int, row: int) -> Array[RoomBase]:
	return RoomBase.standing_at(templates(content, shapes, kind_id, sockets), row, rows - 1)


## The most sockets a template that may stand in row `row` as a room of kind `kind_id` has (0: none may).
func most_sockets(content: RunContent, shapes: Dictionary, kind_id: StringName, row: int) -> int:
	var most: int = 0
	for room: RoomBase in templates_at(content, shapes, kind_id, 1, row):
		most = maxi(most, (shapes[room.id] as PieceShape).sockets())
	return most


## What keeps the level from being made from `content` and `shapes` (template id to its unmirrored
## `PieceShape`), one line each (empty when nothing does). `depth`: its first room's depth in the run;
## `leads_on`: a level follows it, so its boss's room needs a door to that.
func problems(content: RunContent, shapes: Dictionary, depth: int = 0, leads_on: bool = false) -> PackedStringArray:
	var found := PackedStringArray()
	if rules == null:
		found.append("a chamber level has no rules (its biome's MapRules).")
		return found
	var name: String = String(rules.level_id())
	if rows < LEAST_ROWS or rows > MOST_ROWS:
		found.append("%s: %d rows; %d to %d, its first room's and its boss's counted." % [name, rows, LEAST_ROWS, MOST_ROWS])
	if doors_least < 1 or doors_least > doors_most or doors_most > MOST_DOORS:
		found.append("%s: doors %d to %d; at least 1, the least first, %d at most." % [name, doors_least, doors_most, MOST_DOORS])
	if early_rows < 0 or early_rows >= rows:
		found.append("%s: early_rows %d; 0 to %d." % [name, early_rows, rows - 1])
	if early_rows > 0 and content.reward_table(early_chest) == null:
		found.append("%s: early_chest '%s' is no reward table (content/rewards)." % [name, early_chest])
	found.append_array(rules.level_problems(content))
	found.append_array(_table_problems(content.kind_ids(), name))
	found.append_array(_mini_boss_problems(content, name))
	found.append_array(_rescue_problems(content, name))
	if boss_per_player != null:
		found.append_array(boss_per_player.problems("%s: boss_per_player" % name))
	if found.is_empty():
		found.append_array(_row_problems(content, shapes, depth, leads_on, name))
	return found


## What is wrong with the kind table and the breather rows as rows, whatever the content can fill.
func _table_problems(known: Array[StringName], name: String) -> PackedStringArray:
	var found := PackedStringArray()
	for kind_id: StringName in cage_kinds:
		if not known.has(kind_id):
			found.append("%s: cage_kinds names '%s', no room kind of that id." % [name, kind_id])
	var bosses: int = 0
	var seen: Array[StringName] = []
	for line: KindRule in rules.kinds:
		if line == null:
			found.append("%s: an empty kind rule." % name)
			continue
		if seen.has(line.kind):
			found.append("%s: kind '%s' has two lines: a level reads one line a kind." % [name, line.kind])
		seen.append(line.kind)
		for problem: String in line.problems(known):
			found.append("%s: %s" % [name, problem])
		if line.stands_deepest():
			bosses += 1
			if line.max_per_run != 1:
				found.append("%s: kind '%s' stands deepest (the boss's row): its max_per_run is 1." % [name, line.kind])
			continue
		if has_own_row(line.kind):
			continue
		var meaningless := PackedStringArray()
		for asked: Array in [["off_way", line.off_way], ["dead_end", line.dead_end], ["on_top", line.on_top], ["before_end", line.before_end], ["replaces", line.replaces != &""], ["not_after", not line.not_after.is_empty()], ["least", line.least > 0], ["chance", line.chance > 0.0]]:
			if asked[1]:
				meaningless.append(asked[0])
		if not meaningless.is_empty():
			found.append("%s: kind '%s' sets %s, which mean nothing in a chamber level's rows (its rooms are picked by weight): clear them." % [name, line.kind, ", ".join(meaningless)])
	if bosses != 1:
		found.append("%s: %d kinds stand deepest (first_row and last_row -1); a level has one, its boss." % [name, bosses])
	var taken: Array[int] = []
	for breather: BreatherRow in breather_rows:
		if breather == null:
			found.append("%s: an empty breather row." % name)
			continue
		var row: int = KindRule.row_at(breather.row, rows)
		if row < 1 or row > rows - 2:
			found.append("%s: breather row %d is not between the first room's row and the boss's (1 to %d)." % [name, breather.row, rows - 2])
		if taken.has(row):
			found.append("%s: row %d is a breather row twice." % [name, row])
		taken.append(row)
		if breather.kinds.is_empty():
			found.append("%s: breather row %d names no kind." % [name, breather.row])
		for kind_id: StringName in breather.kinds:
			if not known.has(kind_id):
				found.append("%s: breather row %d names '%s', no room kind of that id." % [name, breather.row, kind_id])
			elif breather.kinds.count(kind_id) > 1:
				found.append("%s: breather row %d names '%s' twice." % [name, breather.row, kind_id])
	return found


## What is wrong with the mini boss's row and its kind (none: nothing).
func _mini_boss_problems(content: RunContent, name: String) -> PackedStringArray:
	var found := PackedStringArray()
	if mini_boss_row == 0:
		return found
	var row: int = KindRule.row_at(mini_boss_row, rows)
	if row < 1 or row > rows - 2:
		found.append("%s: mini_boss_row %d is not between the first room's row and the boss's (1 to %d)." % [name, mini_boss_row, rows - 2])
	elif breather_at(row) != null:
		found.append("%s: row %d is the mini boss's and a breather row." % [name, row])
	var kind: RoomKind = content.kind(mini_boss_kind)
	if kind == null:
		found.append("%s: mini_boss_kind names '%s', no room kind of that id." % [name, mini_boss_kind])
	elif kind.fill != RoomKind.FILL_MINI_BOSS:
		found.append("%s: mini_boss_kind '%s' is filled with '%s', not a mini boss." % [name, mini_boss_kind, kind.fill])
	return found


## What is wrong with the rescue room's rows and its kind (none: nothing).
func _rescue_problems(content: RunContent, name: String) -> PackedStringArray:
	var found := PackedStringArray()
	if rescue_from == 0:
		return found
	if rescue_from < 1 or rescue_to < rescue_from or rescue_to > rows - 2:
		found.append("%s: its rescue room's rows %d to %d are not between the first room's row and the boss's (1 to %d)." % [name, rescue_from, rescue_to, rows - 2])
		return found
	for row in range(rescue_from, rescue_to + 1):
		if is_one_room(row) or breather_at(row) != null:
			found.append("%s: its rescue room may stand in row %d, which is the mini boss's or a breather row." % [name, row])
	if doors_least < 2:
		found.append("%s: a rescue room is never the only way on, so doors_least is 2 at least." % name)
	if content.kind(rescue_kind) == null:
		found.append("%s: rescue_kind names '%s', no room kind of that id." % [name, rescue_kind])
	return found


## What keeps a row of the level from being filled from the content: no line of the table takes it, or
## only lines that run out; a kind no template hosts with sockets for its entrance and its doors
## (`_doors_needed`); or no enemy or boss to fill it by its depth.
func _row_problems(content: RunContent, shapes: Dictionary, depth: int, leads_on: bool, name: String) -> PackedStringArray:
	var found := PackedStringArray()
	if content.kind(rules.start_kind) == null:
		found.append("%s: its first room's kind '%s' is no room kind." % [name, rules.start_kind])
		return found
	var asked: Array[StringName] = []
	for row in rows:
		if not is_one_room(row) and breather_at(row) == null and not lines_at(row).any(func(line: KindRule) -> bool: return line.max_per_run == 0):
			found.append("%s: no kind without a max_per_run takes row %d: nothing is sure to fill it (or name it in breather_rows)." % [name, row])
		for kind_id: StringName in kinds_at(row):
			if content.kind(content.host_kind(kind_id)) == null:
				found.append("%s: kind '%s' is hosted as '%s' (RoomKind.hosted_as), no room kind of that id." % [name, kind_id, content.host_kind(kind_id)])
				continue
			var why: String = _unfilled(content, content.kind(kind_id), depth + row)
			if why != "":
				found.append("%s: kind '%s' in row %d: %s." % [name, kind_id, row, why])
			var sockets: int = 1 + _doors_needed(row, leads_on)
			if templates_at(content, shapes, kind_id, sockets, row).is_empty() and not templates(content, shapes, kind_id, sockets).is_empty():
				found.append("%s: no room hosting '%s' with %d sockets stands in row %d (RoomBase.depth_from, depth_to)." % [name, content.host_kind(kind_id), sockets, row])
			if asked.has(kind_id):
				continue
			asked.append(kind_id)
			if templates(content, shapes, kind_id, sockets).is_empty():
				found.append("%s: no room of %s with %d sockets hosts '%s' (its entrance and its doors)." % [name, " or ".join(PackedStringArray(rules.rooms_from(content, content.host_kind(kind_id)))), sockets, content.host_kind(kind_id)])
	return found


## How many doors every room of the level's row `row` must have room for: `doors_least`, but one before a row of one
## room; the boss's room one where a level follows (`leads_on`), else none.
func _doors_needed(row: int, leads_on: bool) -> int:
	if row == rows - 1:
		return 1 if leads_on else 0
	if is_one_room(row + 1):
		return 1
	var breather: BreatherRow = breather_at(row + 1)
	return doors_least if breather == null else mini(doors_least, breather.kinds.size())


## Why a room of `kind` finds nothing to fill it at the run's depth `depth` (empty: it does).
func _unfilled(content: RunContent, kind: RoomKind, depth: int) -> String:
	if kind.fill == RoomKind.FILL_ELITES and rules.elite_cards.is_empty():
		return "it holds elites, but elite_cards is empty: an elite gets one of them"
	if not kind.holds_fight():
		return ""
	var pool: Array[EnemyBase] = rules.foe_pool(content, kind, depth)
	return "nothing to fill it ('%s') fights in %s by depth %d" % [kind.fill, rules.biome, depth] if pool.is_empty() else ""
