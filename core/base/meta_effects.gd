class_name MetaEffects
extends RefCounted
## A run's `MetaRuling` worked out from its `RunMeta` (docs/milestones/meta-progression.md, "Data in
## the run: `RunMeta`"): every effect the meta holds applied into its section, rank by rank. Pure:
## `Tick.begin_run` calls it once at the run's start (`Sim.meta_ruling`), and again after a restore,
## so the ruling is derived from `Sim.meta` and never stored.
##
## What it holds: each hub entry built (`RunMeta.built`, in id order), each effect of the entry
## (`MetaEntry.effects`, in order) applied with the rank built, at most the entry's `ranks`. A built id that is no entry (a
## blueprint built) holds none. Pacts and perks join with their own steps.

## The registry's folder of the hub entries (`Registry.META_FOLDER`).
const ENTRY_FOLDER: StringName = &"meta"


## The ruling of `meta`, whose ids are looked up in `content` (the registry, or anything that
## answers `get_resource(folder, id)`; null: none). Empty for no meta or no content.
static func of(meta: RunMeta, content: Object) -> MetaRuling:
	var ruling := MetaRuling.new()
	if meta == null or content == null:
		return ruling
	var built: Dictionary[StringName, int] = meta.built()
	for id: StringName in built:
		var entry: MetaEntry = content.call(&"get_resource", ENTRY_FOLDER, id) as MetaEntry
		if entry == null:
			continue
		# Never past the entry's ranks (an old save's, built before the content was cut).
		apply_all(entry.effects, mini(built[id], entry.ranks), ruling)
	return ruling


## Each of `effects` applied into its section of `ruling` with `rank` ranks (none for a rank below 1).
static func apply_all(effects: Array[MetaEffect], rank: int, ruling: MetaRuling) -> void:
	if rank < 1:
		return
	for effect: MetaEffect in effects:
		var section: RulingSection = ruling.section_for(effect)
		if section != null:
			effect.apply(section, rank)
