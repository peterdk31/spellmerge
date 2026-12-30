extends RefCounted
## A what-if of the build-steering bench (build_variants.gd, `drawn`): the rooms behind the doors ahead drawn again as
## the party stands before them, by the level's own table (`ChamberRules.lines_at`: its weights, rows and
## `max_per_run`, no kind twice before one room), a kind's weight times `1 + lean x fit`. **Fit** is the share of the
## cards the party holds that the kind's chest is narrowed to (a melee chest for a party that holds blades; a chest
## of any card fits nobody). It is the only rule of the bench that is not the game's.
##
## Only a fight that differs from the others by its chest alone is drawn again: a breather, a boss, an elites' room and the
## Magician stay where the map has them.

const PURPOSE: StringName = &"bench_door_lean"


## The kinds behind the doors of `room`, drawn into `map` (the run's own copy). `shown`: how many rooms of each kind
## the doors of the level showed before, counted on here.
static func draw(map: ChamberMap, room: int, level: ChamberRules, content: RunContent, cards: RewardCards, held: Array[StringName], lean: float, shown: Dictionary[StringName, int], sim: Sim) -> void:
	var ahead: PackedInt32Array = map.leads_to(room)
	var taken: Array[StringName] = []
	for to: int in ahead:
		if not _is_plain_fight(content.kind(map.room_kinds[to])):
			taken.append(map.room_kinds[to])
	for to: int in ahead:
		if taken.has(map.room_kinds[to]) and not _is_plain_fight(content.kind(map.room_kinds[to])):
			continue
		var kinds: Array[StringName] = []
		var weights := PackedFloat64Array()
		for line: KindRule in level.lines_at(map.row_of(to)):
			var kind: RoomKind = content.kind(line.kind)
			var full: bool = line.max_per_run > 0 and int(shown.get(line.kind, 0)) >= line.max_per_run
			if full or taken.has(line.kind) or not _is_plain_fight(kind):
				continue
			kinds.append(line.kind)
			weights.append(line.weight * (1.0 + lean * fit(content.reward_table(kind.rewards), cards, held)))
		if kinds.is_empty():
			continue
		var among := PackedInt32Array(range(kinds.size()))
		map.room_kinds[to] = kinds[LootLean.pick(weights, among, sim.chance(PURPOSE, to, 0))]
		taken.append(map.room_kinds[to])
	for to: int in ahead:
		shown[map.room_kinds[to]] = int(shown.get(map.room_kinds[to], 0)) + 1


## The share of `held` that a narrowed line of `table` could give.
static func fit(table: RewardTable, cards: RewardCards, held: Array[StringName]) -> float:
	if table == null or held.is_empty():
		return 0.0
	var fitting: int = 0
	for card: StringName in held:
		var at: int = cards.ids.find(card)
		if at >= 0 and table.entries.any(func(line: RewardEntry) -> bool: return line.is_narrowed() and cards.line_gives(line, at)):
			fitting += 1
	return float(fitting) / float(held.size())


static func _is_plain_fight(kind: RoomKind) -> bool:
	return kind != null and kind.fill == RoomKind.FILL_ENEMIES and kind.hosted_as != &""
