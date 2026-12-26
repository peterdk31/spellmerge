class_name KindRule
extends Resource
## One line of a biome's room-kind table (run generation RG1, docs/milestones/run-generation.md,
## "The model"; connected biomes CB5, docs/milestones/connected-biomes.md, decision 1): a kind of
## room (`RoomKind` id), the depths of the biome's map it may stand at, how often against the other
## kinds (`weight`), how many at least and at most in a biome, and which kinds may not lead to it. A
## sub-resource of `MapRules.kinds`. The generator (`BiomeGenerator`) follows the table as it is, so
## a new kind of room placed somewhere is one more line here and no code.
##
## A "row" here is a depth, the fewest bridges from the start room (0); a negative row counts from
## the deepest, -1 the deepest itself: the line that takes only it (`stands_deepest`, the boss) is
## the way's end, and every other room stands shallower. A biome holds `least` rooms of a line (its
## fixed kinds), each room past those up to `max_per_run` by `chance` (its chance kinds), and the rest
## of its rooms are the lines with no `max_per_run`, by `weight`. A `dead_end` line's rooms are
## reached by one bridge and lead nowhere (a secret room, the boss). (The row map's `max_per_row`
## went with it, CB8.)

## The most its weight and limits may be (the editor's ranges; a rule change, run generation RG6,
## may not pass them either).
const MOST_WEIGHT: float = 100.0
const MOST_PER_RUN: int = 64

## The kind (`RoomKind.id`).
@export var kind: StringName = &""
## The first row it may stand in (0: the first room; below 0 from the end, -1 the last).
@export var first_row: int = 0
## The last row it may stand in (below 0 from the end: -1 the map's last row).
@export var last_row: int = -1
## How often it is picked against the other kinds that may stand in a row (above 0).
@export_range(0.01, 100.0, 0.01) var weight: float = 1.0
## How many rooms of it the run may hold at most (0: no limit).
@export_range(0, 64) var max_per_run: int = 0
## The kinds that may not lead to it (a room of one of them never links to a room of this one).
@export var not_after: Array[StringName] = []
## True (the default): the run needs it, and content that cannot fill it is a problem. False: when
## the biome's content cannot fill it (no template with a socket hosts it, or its pool is empty) the
## line is left out of the map.
@export var required: bool = true
## How many rooms of it every biome's map holds (connected biomes CB5: the fixed kinds, decision 1).
## At most `max_per_run` where that is set.
@export_range(0, 64) var least: int = 0
## The chance of each room of it past `least`, up to `max_per_run`, on a biome's map (the chance
## kinds, decision 1: a fountain, a second secret room). 0: none past `least`; a line with no
## `max_per_run` fills by `weight` instead.
@export_range(0.0, 1.0, 0.01) var chance: float = 0.0
## True when a room of it on a biome's map is a dead end: one bridge leads to it and none on (a
## secret room, the boss).
@export var dead_end: bool = false
## True when a room of it stands just before the way's end: the room on the way whose bridge leads into
## the boss's room (the owner, 2026-12-08: "The fountain room should be placed right before the
## boss"). At most one room, so `max_per_run` 1; never a dead end or the way's end. A biome whose map
## holds no room of it (not rolled, no such line) keeps its way as before.
@export var before_end: bool = false
## The kind whose rooms a room of it may stand in place of (empty: none; the owner, 2026-12-08: the
## mini boss's lair is one of the secret rooms, sometimes). Each room of that line the biome rolled
## is one of this line instead by `chance`, up to `max_per_run` (and the templates hosting it); its
## `least` is 0, it never adds a room of its own, and its rooms count as that line's (its `least` and
## `max_per_run`). Where one cannot be placed (no depth its content fills, no room for it), a room of
## the line it replaces stands there instead. A biome whose content cannot fill it leaves the line
## out (`required` false), so its map is as before.
@export var replaces: StringName = &""
## True when a room of it stands only off the way to the boss (open-world OW2, decision 10: the
## treasure rooms, the Spellmerger, the shop and the challenge room), at least `off_way_least` joins
## from the nearest room on a shortest way from the start room to the boss (`BiomeMap.way_distances`),
## so a party may rush the boss past every one of them. Never the way's end or the room before it.
@export var off_way: bool = false
## True when its rooms come on top of the biome's room count (`MapRules.rooms_min` to `rooms_max`):
## they take no slot another kind would have (open-world OW6: a puzzle room never stands in a fight's
## place, so a biome keeps its fights, and their drops, as before). Its `least` and its chance rooms
## are all placed, past `rooms_max`.
@export var on_top: bool = false
## Who fills its rooms, where they are a boss's or a mini boss's (`EnemyBase` ids; `MapRules.foe_pool`):
## one of these by chance, whatever their biomes and least depth, so a place may say which boss stands
## where. Empty: the biome's own pool.
@export var foes: Array[StringName] = []
## How many joins (bridges and runes) a room of an `off_way` line stands from the way at least
## (1: any room off it).
@export_range(1, 32) var off_way_least: int = 1


## Rule `kind` from `first` to `last` (rows; below 0 from the end) at `of_weight`.
static func make(of_kind: StringName, first: int = 0, last: int = -1, of_weight: float = 1.0) -> KindRule:
	var rule := KindRule.new()
	rule.kind = of_kind
	rule.first_row = first
	rule.last_row = last
	rule.weight = of_weight
	return rule


## A copy of its own, its `not_after` too (run generation RG6, `MapRules.copied`).
func copied() -> KindRule:
	var made: KindRule = duplicate(false)
	made.not_after = not_after.duplicate()
	made.foes = foes.duplicate()
	return made


## The depth `row` as counted from the start room of a map whose deepest room stands at `depth` - 1
## (a row below 0 counts from the deepest).
static func row_at(row: int, depth: int) -> int:
	return row if row >= 0 else depth + row


## True when it may stand at depth `row` of a map whose deepest room stands at `depth` - 1.
func takes_row(row: int, depth: int) -> bool:
	return row >= 0 and row < depth and row >= row_at(first_row, depth) and row <= row_at(last_row, depth)


## True when it stands only at the deepest of a map (its first and last row -1): the way's end (the
## boss).
func stands_deepest() -> bool:
	return first_row == -1 and last_row == -1


## True when a room of it may be led to from a room of kind `before`.
func may_follow(before: StringName) -> bool:
	return not not_after.has(before)


## What is wrong with the line, one line each (empty when it is fine): no kind, a kind not in
## `known` (the room kinds there are), rows out of order, a weight of 0 or less, a negative limit.
func problems(known: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	if kind == &"":
		found.append("A kind rule names no kind.")
	elif not known.has(kind):
		found.append("Kind rule '%s': no room kind of that id." % kind)
	if (first_row >= 0) == (last_row >= 0) and first_row > last_row:
		found.append("Kind rule '%s': rows %d to %d, the first after the last." % [kind, first_row, last_row])
	if not (weight > 0.0) or weight > MOST_WEIGHT:
		found.append("Kind rule '%s': its weight is %s; above 0, %s at most." % [kind, weight, MOST_WEIGHT])
	if max_per_run < 0:
		found.append("Kind rule '%s': a limit below 0 (0 is no limit)." % kind)
	if max_per_run > MOST_PER_RUN:
		found.append("Kind rule '%s': a limit of %d a run; %d at most." % [kind, max_per_run, MOST_PER_RUN])
	if least < 0 or least > MOST_PER_RUN or (max_per_run > 0 and least > max_per_run):
		found.append("Kind rule '%s': least %d; 0 to %d, and max_per_run (%d) at most where that is set." % [kind, least, MOST_PER_RUN, max_per_run])
	if not (chance >= 0.0 and chance <= 1.0):
		found.append("Kind rule '%s': its chance is %s; 0 to 1." % [kind, chance])
	elif chance > 0.0 and max_per_run == 0:
		found.append("Kind rule '%s': a chance of %s but no max_per_run: a line with no limit fills by weight, so its chance does nothing; set max_per_run." % [kind, chance])
	if replaces != &"":
		if replaces == kind:
			found.append("Kind rule '%s': it replaces its own kind." % kind)
		elif not known.has(replaces):
			found.append("Kind rule '%s': replaces '%s', no room kind of that id." % [kind, replaces])
		if least != 0 or not (chance > 0.0) or max_per_run == 0 or stands_deepest() or before_end:
			found.append("Kind rule '%s': it stands in place of '%s' (replaces): least 0, a chance above 0 and a max_per_run, never the way's end or before it." % [kind, replaces])
	if off_way and (stands_deepest() or before_end or off_way_least < 1):
		found.append("Kind rule '%s': it stands off the way (off_way): never the way's end or the room before it, and off_way_least 1 at least." % kind)
	if before_end and (max_per_run != 1 or dead_end or stands_deepest()):
		found.append("Kind rule '%s': it stands just before the way's end (before_end): max_per_run 1, no dead end, not the way's end itself." % kind)
	for before: StringName in not_after:
		if not known.has(before):
			found.append("Kind rule '%s': not_after names '%s', no room kind of that id." % [kind, before])
	return found
