class_name ContentPool
extends RefCounted
## What may enter a run (docs/milestones/meta-progression.md, "The pool filter", MP4): the run's
## cards, relics and sigils, the ones its meta has unlocked. The one seam every roll site reads its
## pools from (foes' cards, chest and altar lines, staff rolls, the relic gathers, elites' staffs, the
## bots' shopping), so no site sees the meta or a blueprint rule.
##
## - **Unlocked** (`is_unlocked`): an item with no blueprint rule (the core set, `core_of`), a meta of
##   everything (`RunMeta.all_unlocked`: tests, bots, no save), a blueprint built (`RunMeta.rank_of`),
##   or its rule's deed done (`RunMeta.DEEDS`).
## - **Made once at the run's start** (`of`, by `Sim.rule_meta` from `Sim.meta` and the registry):
##   derived state of the sim, never hashed, made again after a restore. Pure: it reads the content it
##   is handed (anything that answers `get_all(folder)` and `get_resource(folder, id)`) and nothing else.
## - **What it gives:** the cards (`cards`, a `RewardCards` in the registry's order), the relics and
##   sigils (`relics`, `sigils`), whether an id may enter (`allows`), a list or a reward table with what
##   may not left out (`kept`, `table`: a line naming a locked item weighs as a tier with nothing in
##   it), the hub entries built (`entry`, for `MetaEffects.of`), the pacts the run plays with
##   (`pacts_on`: on in its meta and unlocked there, MP13, for `MetaEffects.of`), the perks it plays
##   with (`perks_on`: set and unlocked, one a group, MP14) and the blueprints still to find
##   (`blueprints_unfound` and each one's tier, `blueprint_tier`: the drops of MP9). With nothing locked, `kept` and `table` give back
##   what they were handed: the game before meta progression, roll for roll.
## - **Runedust's data** (MP5b), indexed once whatever the meta: the foes' drops (`MetaDrops`,
##   content/meta/drops: `drops_for` a foe's id, `elite_drops_for` an elite's biomes) and the numbers
##   (`meta_rules`, `MetaRules`: content/meta/meta_rules.tres, else the code's defaults), so Rewards
##   reads them from the pool and no foe's data names a drop.
##
##     var cards: RewardCards = sim.pool_of(registry).cards()

## The registry's folder of the hub entries (`Registry.META_FOLDER`) and of the reward tables.
const ENTRY_FOLDER: StringName = &"meta"
const TABLE_FOLDER: StringName = &"rewards"
## The kinds of item a meta locks.
const KINDS: Array[StringName] = [ItemKinds.CARD, ItemKinds.RELIC, ItemKinds.SIGIL]

## The content it was made from (`Sim.pool_of` makes it again for other content).
var source: Object = null
var _cards: RewardCards = RewardCards.new()
var _relics: Array[RelicBase] = []
var _sigils: Array[SigilBase] = []
## The ids of the content's cards, relics and sigils its meta leaves locked, by kind (a card and a
## sigil may share an id).
var _locked: Dictionary = {}
## How many are locked, of every kind.
var _locked_count: int = 0
## The hub entries its meta built, by id.
var _entries: Dictionary[StringName, MetaEntry] = {}
## The pacts its meta has on and unlocked, in id order (MP13).
var _pacts: Array[PactBase] = []
## The perks its meta has set and unlocked, one a group (the first by id of a group named twice), in id
## order (MP14).
var _perks: Array[PerkBase] = []
## The locked items whose blueprint drops and is not found yet, in id order, and the tier of each
## (`tier_of`, by id: a blueprint is drawn in it, MP9).
var _unfound: Array[StringName] = []
var _unfound_tiers: Dictionary[StringName, int] = {}
## The staffs behind a deed its meta has done, in id order (`StaffBase.deed`), and which of them never lay on its save.
var _finds: Array[StaffBase] = []
## The meta it was made for.
var _meta: RunMeta = null
var _new_finds: Array[StringName] = []
## The foes' drops by the enemy id they name, and the elites' drops (by a biome), in id order.
var _drops: Dictionary[StringName, MetaDrops] = {}
var _elite_drops: Array[MetaDrops] = []
## Runedust's numbers (the content's, else the defaults).
var _rules: MetaRules = null
## Each reward table of the content as the pool leaves it (its lines naming a locked item left out),
## by the table (made with the pool, so a roll site on any thread only reads it).
var _tables: Dictionary = {}


## The pool of `content` (the registry) for a run of `meta` (null: everything). Empty for no content.
static func of(content: Object, meta: RunMeta) -> ContentPool:
	var made := ContentPool.new()
	made.source = content
	if content == null:
		return made
	if meta == null:
		meta = RunMeta.everything()
	made._meta = meta
	var cards: Array[Resource] = []
	for kind: StringName in KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in content.call(&"get_all", folder):
				if not ItemKinds.is_content(kind, item):
					continue
				var id := StringName(str(item.get(&"id")))
				var rule := item.get(&"blueprint") as BlueprintRule
				if not is_unlocked(id, rule, meta):
					if not made._locked.has(kind):
						made._locked[kind] = {}
					(made._locked[kind] as Dictionary)[id] = true
					made._locked_count += 1
					if rule.deed == &"" and not meta.has(RunMeta.BLUEPRINTS, id):
						made._unfound.append(id)
						made._unfound_tiers[id] = tier_of(item)
					continue
				if kind == ItemKinds.CARD:
					cards.append(item)
				elif kind == ItemKinds.RELIC:
					made._relics.append(item as RelicBase)
				else:
					made._sigils.append(item as SigilBase)
	made._gather_finds(content, meta)
	made._cards = RewardCards.gather(cards)
	made._unfound.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	made._index_meta(content.call(&"get_all", ENTRY_FOLDER))
	var built: Dictionary[StringName, int] = meta.built()
	for id: StringName in built:
		var entry := content.call(&"get_resource", ENTRY_FOLDER, id) as MetaEntry
		if entry != null:
			made._entries[id] = entry
	# The pacts on (sorted ids), each only while unlocked in the same meta (a header naming a locked one
	# plays as if it were off).
	for id: StringName in meta.ids(RunMeta.PACTS_ON):
		var pact := content.call(&"get_resource", PactBase.FOLDER, id) as PactBase
		if pact != null and pact.is_on(meta):
			made._pacts.append(pact)
	# The perks set (sorted ids), each only while unlocked, one a group: a header naming two of a group
	# (which no act at the satchel makes) plays with the first.
	var groups: Dictionary[StringName, bool] = {}
	for id: StringName in meta.ids(RunMeta.PERKS_ON):
		var perk := content.call(&"get_resource", PerkBase.FOLDER, id) as PerkBase
		if perk != null and perk.is_set(meta) and not groups.has(perk.group):
			groups[perk.group] = true
			made._perks.append(perk)
	if made._locked_count > 0:
		# Every table of the content, kept whole or not, so a roll site's ask makes nothing.
		for found: Resource in content.call(&"get_all", TABLE_FOLDER):
			var table := found as RewardTable
			if table != null:
				made._tables[table] = made._without_locked(table)
	return made


## A pool of nothing (no content).
static var _empty: ContentPool = null


## The pool of no content, shared.
static func empty() -> ContentPool:
	if _empty == null:
		_empty = ContentPool.new()
	return _empty


## Every card, relic and sigil of `content`, whatever is locked: the cheat code's, and what a test
## or a bot plays with.
static func whole(content: Object) -> ContentPool:
	return of(content, RunMeta.everything())


## True when the item `id`, with the blueprint rule `rule` (null: none), may enter a run of `meta`.
static func is_unlocked(id: StringName, rule: BlueprintRule, meta: RunMeta) -> bool:
	if rule == null or meta == null or meta.all_unlocked or meta.rank_of(id) > 0:
		return true
	return rule.deed != &"" and meta.has(RunMeta.DEEDS, rule.deed)


## The tier (`LootTier`) of the card, relic or sigil `item` as it drops: a card's from its rarity and
## complexity (`LootTier.of_card`, at level 1), anything else's its own `tier`; common for none.
static func tier_of(item: Resource) -> int:
	if item is SpellComponent:
		var card := item as SpellComponent
		return LootTier.of_card(card.rarity, card.complexity)
	if item != null and "tier" in item:
		return LootTier.clamp_tier(int(item.get(&"tier")))
	return LootTier.COMMON


## The core set of `content`: the ids of every card, relic and sigil with no blueprint rule, unlocked
## on every save, in id order (`Registry.core_set`).
static func core_of(content: Object) -> Array[StringName]:
	var out: Array[StringName] = []
	if content == null:
		return out
	for kind: StringName in KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in content.call(&"get_all", folder):
				if ItemKinds.is_content(kind, item) and item.get(&"blueprint") == null:
					out.append(StringName(str(item.get(&"id"))))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The run's cards, in the registry's order, each with its kind and complexity.
func cards() -> RewardCards:
	return _cards


## The run's relics, in the registry's order.
func relics() -> Array[RelicBase]:
	return _relics


## The run's sigils, in the registry's order.
func sigils() -> Array[SigilBase]:
	return _sigils


## False only for a card, relic or sigil (`kind`) of the content that the meta leaves locked.
func allows(kind: StringName, id: StringName) -> bool:
	var of_kind: Variant = _locked.get(kind)
	return of_kind == null or not (of_kind as Dictionary).has(id)


## True when the meta leaves nothing locked.
func is_whole() -> bool:
	return _locked_count == 0


## The staffs that lie in this run's chests by themselves (`StaffFinds`), in id order.
func staff_finds() -> Array[StaffBase]:
	return _finds


## True when the save the run plays by did the deed `id`.
func has_done(id: StringName) -> bool:
	return _meta != null and _meta.has(RunMeta.DEEDS, id)


## True while the find `id` never lay in a chest on the save the run plays by: its first is sure.
func is_new_find(id: StringName) -> bool:
	return _new_finds.has(id)


func _gather_finds(content: Object, meta: RunMeta) -> void:
	for folder: StringName in ItemKinds.content_of(ItemKinds.STAFF):
		for item: Resource in content.call(&"get_all", folder):
			var staff := item as StaffBase
			if staff == null or staff.deed == &"" or not meta.has(RunMeta.DEEDS, staff.deed):
				continue
			_finds.append(staff)
			if not meta.has(RunMeta.FINDS, staff.id):
				_new_finds.append(staff.id)
	_finds.sort_custom(func(a: StaffBase, b: StaffBase) -> bool: return String(a.id) < String(b.id))


## The ids of `ids` (of the item kind `kind`) that may enter, in order: `ids` itself when none is
## locked.
func kept(ids: Array[StringName], kind: StringName) -> Array[StringName]:
	if not _locked.has(kind):
		return ids
	var out: Array[StringName] = []
	for id: StringName in ids:
		if allows(kind, id):
			out.append(id)
	return out


## `table` with every line naming a locked item left out (a tier with nothing in it); `table` itself
## when none does, or for none.
func table(of: RewardTable) -> RewardTable:
	if of == null or _locked_count == 0:
		return of
	if _tables.has(of):
		return _tables[of] as RewardTable
	# A table the content does not hold (a test's): left out anew.
	return _without_locked(of)


## `of` without its lines naming a locked item; `of` itself when it has none.
func _without_locked(of: RewardTable) -> RewardTable:
	if of == null:
		return of
	var lines: Array[RewardEntry] = []
	for line: RewardEntry in of.entries:
		if line == null or line.id == &"" or allows(line.kind, line.id):
			lines.append(line)
	if lines.size() == of.entries.size():
		return of
	var made := of.duplicate() as RewardTable
	made.entries = lines
	return made


## The hub entry `id` its meta built (null: none built, or no entry).
func entry(id: StringName) -> MetaEntry:
	return _entries.get(id) as MetaEntry


## The pacts the run plays with (on in its meta and unlocked there), in id order (MP13).
func pacts_on() -> Array[PactBase]:
	return _pacts


## The perks the run plays with (set in its meta and unlocked there, one a group), in id order (MP14).
func perks_on() -> Array[PerkBase]:
	return _perks


## The drops of the foe of enemy id `enemy` (null: none of its own).
func drops_for(enemy: StringName) -> MetaDrops:
	return _drops.get(enemy, null) as MetaDrops


## The first elites' drops (in id order) of a biome among `biomes` (an elite's `EnemyBase.biomes`);
## null: none.
func elite_drops_for(biomes: Array[StringName]) -> MetaDrops:
	for drops: MetaDrops in _elite_drops:
		if drops.for_elites_of(biomes):
			return drops
	return null


## Runedust's numbers: the content's `MetaRules`, else the code's defaults (shared: read-only).
func meta_rules() -> MetaRules:
	if _rules == null:
		_rules = MetaRules.new()
	return _rules


## The meta folder's drops and rules (`meta`: its resources, in id order), indexed.
func _index_meta(meta: Array) -> void:
	for found: Variant in meta:
		if found is MetaRules:
			if _rules == null:
				_rules = found as MetaRules
		elif found is MetaDrops:
			var drops := found as MetaDrops
			if drops.enemy != &"":
				if not _drops.has(drops.enemy):
					_drops[drops.enemy] = drops
			elif drops.elites_of != &"":
				_elite_drops.append(drops)


## The locked items whose blueprint drops (no deed) and is not found yet, in id order.
func blueprints_unfound() -> Array[StringName]:
	return _unfound


## The tier of the thing the unfound blueprint `id` draws (`tier_of`); common for none.
func blueprint_tier(id: StringName) -> int:
	return int(_unfound_tiers.get(id, LootTier.COMMON))
