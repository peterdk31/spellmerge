class_name MetaEffects
extends RefCounted
## A run's `MetaRuling` worked out from its `RunMeta` (docs/milestones/meta-progression.md, "Data in
## the run: `RunMeta`"): every effect the meta holds applied into its section, rank by rank. Pure:
## `Tick.begin_run` calls it once at the run's start (`Sim.meta_ruling`), and again after a restore,
## so the ruling is derived from `Sim.meta` and never stored.
##
## What it holds: each hub entry built (`RunMeta.built`, in id order), each effect of the entry
## (`MetaEntry.effects`, in order) applied with the rank built, at most the entry's `ranks`. A built id that is no entry (a
## blueprint built) holds none. Then each perk the run plays with (`ContentPool.perks_on`: set and
## unlocked, one a group, in id order; MP14), its effects applied once; then each pact the run plays with
## (`ContentPool.pacts_on`: on in the meta and unlocked, in id order; MP13), its effects applied once,
## last (so a pact's × 0.7 of a run stat takes the boons' and the perks' + first).

## The ruling of `meta`, whose built ids are looked up in `pool` (the run's `ContentPool`, made from
## the same meta: `ContentPool.entry`; null: none). Empty for no meta or no pool.
static func of(meta: RunMeta, pool: ContentPool) -> MetaRuling:
	var ruling := MetaRuling.new()
	if meta == null or pool == null:
		return ruling
	var built: Dictionary[StringName, int] = meta.built()
	for id: StringName in built:
		var entry: MetaEntry = pool.entry(id)
		if entry == null:
			continue
		# Never past the entry's ranks (an old save's, built before the content was cut).
		apply_all(entry.effects, mini(built[id], entry.ranks), ruling)
	for perk: PerkBase in pool.perks_on():
		apply_all(perk.effects, 1, ruling)
	for pact: PactBase in pool.pacts_on():
		apply_all(pact.effects, 1, ruling)
	return ruling


## The gifts of the folk `gifts` (ids, in the order they were freed; `Sim.gifts`) added to `ruling`, each effect once: the
## folk are `content`'s (anything that answers `get_resource(folder, id)`), one it has not gives nothing.
static func add_gifts(ruling: MetaRuling, gifts: Array[StringName], content: Object) -> void:
	for id: StringName in gifts:
		var folk: FolkBase = content.call(&"get_resource", FolkBase.FOLDER, id) as FolkBase if content != null else null
		if folk != null and folk.gift != null:
			apply_all(folk.gift.effects, 1, ruling)


## Each of `effects` applied into its section of `ruling` with `rank` ranks (none for a rank below 1).
static func apply_all(effects: Array[MetaEffect], rank: int, ruling: MetaRuling) -> void:
	if rank < 1:
		return
	for effect: MetaEffect in effects:
		var section: RulingSection = ruling.section_for(effect)
		if section != null:
			effect.apply(section, rank)
