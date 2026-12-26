class_name RunContent
extends RefCounted
## What a run can be made of (run generation RG1, docs/milestones/run-generation.md, "The model"):
## the room kinds, the room templates and the enemies and bosses there are, gathered once from the
## registry's folders (`gather`), and the questions a run's rules ask of them: which templates of a
## biome host a kind, which enemies fight in a biome from a depth, which
## bosses. Every list is in id
## order, so what is asked of it is the same on every machine. It reads no file and no node: a test
## gathers made-up content the same way.

## Room kinds by id (`RoomKind`).
var kinds: Dictionary = {}
## Every room template, in id order (a room that hosts no kind is never offered).
var rooms: Array[RoomBase] = []
## Every enemy, boss and mini boss, in id order (`EnemyBase.boss` and `EnemyBase.is_mini_boss` tell
## them apart).
var enemies: Array[EnemyBase] = []
## The reward tables by id (`RewardTable`, content/rewards) and the cards a reward may give
## (`RewardCards`): what a reward room's type is decided from as the biome is made (the owner's ask
## of 2026-11-19). Empty: no room is typed.
var reward_tables: Dictionary = {}
var cards: RewardCards = RewardCards.new()


## The content in `of_kinds`, `of_rooms`, `of_enemies`, `of_tables` and `of_cards` (each what the registry's `get_all` gives
## for its folder, so in id order; for the enemies the folders of `EnemyBase.FOLDERS` one after the
## other). What is not of the folder's class is left out, and so is an id met before (an enemy and a
## boss of one id: the first folder's, as the game finds it).
static func gather(of_kinds: Array[Resource], of_rooms: Array[Resource], of_enemies: Array[Resource], of_tables: Array[Resource] = [], of_cards: Array[Resource] = []) -> RunContent:
	var made := RunContent.new()
	for item: Resource in of_tables:
		var table := item as RewardTable
		if table != null and table.id != &"" and not made.reward_tables.has(table.id):
			made.reward_tables[table.id] = table
	made.cards = RewardCards.gather(of_cards)
	for item: Resource in of_kinds:
		var kind := item as RoomKind
		if kind != null and kind.id != &"" and not made.kinds.has(kind.id):
			made.kinds[kind.id] = kind
	for item: Resource in of_rooms:
		if item is RoomBase:
			made.rooms.append(item as RoomBase)
	var seen: Dictionary = {}
	for item: Resource in of_enemies:
		var enemy := item as EnemyBase
		if enemy != null and not seen.has(enemy.id):
			seen[enemy.id] = true
			made.enemies.append(enemy)
	made.rooms.sort_custom(func(a: RoomBase, b: RoomBase) -> bool: return String(a.id) < String(b.id))
	made.enemies.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool: return String(a.id) < String(b.id))
	return made


## The ids of the room kinds there are, sorted.
func kind_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in kinds:
		ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


## The reward table `id`, or null when there is none.
func reward_table(id: StringName) -> RewardTable:
	return reward_tables.get(id) as RewardTable


## The room kind `id`, or null when there is none.
func kind(id: StringName) -> RoomKind:
	return kinds.get(id) as RoomKind


## The kind whose templates a room of kind `kind_id` stands in: its `RoomKind.hosted_as`, else itself.
## Asked by `MapRules.biome_templates` and `rooms_from`, so a biome's map and a chamber level answer alike.
func host_kind(kind_id: StringName) -> StringName:
	var of_kind: RoomKind = kind(kind_id)
	return of_kind.hosted_as if of_kind != null and of_kind.hosted_as != &"" else kind_id


## The templates of biome `biome` that can host kind `kind_id`, in id order.
func templates_for(biome: StringName, kind_id: StringName) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for room: RoomBase in rooms:
		if room.biome == biome and room.hosts(kind_id):
			found.append(room)
	return found


## The enemies (not bosses, not mini bosses) that fight in biome `biome` from depth `depth` (bridges from the start room) on, in id order.
func enemy_pool(biome: StringName, depth: int) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for enemy: EnemyBase in enemies:
		if not enemy.boss and not enemy.is_mini_boss() and enemy.fights_in(biome, depth):
			found.append(enemy)
	return found


## The bosses (not mini bosses) that fight in biome `biome` from depth `depth` on, in id order.
func boss_pool(biome: StringName, depth: int) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for enemy: EnemyBase in enemies:
		if enemy.boss and not enemy.is_mini_boss() and enemy.fights_in(biome, depth):
			found.append(enemy)
	return found


## Those of `ids` who fill a room by `fill` (`RoomKind.FILL_BOSS`: a boss, `FILL_MINI_BOSS`: a mini boss),
## in id order, whatever biomes and depth they fight at (`KindRule.foes`: a line that names its own).
func foes_named(ids: Array[StringName], fill: StringName) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for enemy: EnemyBase in enemies:
		var fills: StringName = RoomKind.FILL_MINI_BOSS if enemy.is_mini_boss() else (RoomKind.FILL_BOSS if enemy.boss else RoomKind.FILL_ENEMIES)
		if ids.has(enemy.id) and fills == fill:
			found.append(enemy)
	return found


## The mini bosses (`EnemyBase.is_mini_boss`) that fight in biome `biome` from depth `depth` on, in id
## order: what a mini boss's room (`RoomKind.FILL_MINI_BOSS`) is filled from. A mini boss is in no other
## pool. With `home_first` (`RoomKind.home_first`) only the biome's own (`EnemyBase.home_biome`), and
## those that stand in only while none of its own fights at the depth.
func mini_boss_pool(biome: StringName, depth: int, home_first: bool = false) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for enemy: EnemyBase in enemies:
		if enemy.is_mini_boss() and enemy.fights_in(biome, depth):
			found.append(enemy)
	if not home_first:
		return found
	var own: Array[EnemyBase] = found.filter(func(enemy: EnemyBase) -> bool: return enemy.home_biome() == biome)
	return own if not own.is_empty() else found
