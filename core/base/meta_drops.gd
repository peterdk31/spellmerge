class_name MetaDrops
extends Resource
## What a foe drops for meta progression where it falls (docs/milestones/meta-progression.md, "Where it
## comes from", 2; meta progression MP5b): a pile of Runedust, said in data of its own, one file each
## in `content/meta/drops/`, found by the registry under `meta`. The foe's data (`EnemyBase`) and the
## map's (`MapRules`) know nothing of it: the run's pool indexes the drops by the foe's id once
## (`ContentPool.drops_for`, `elite_drops_for`), and Rewards looks a dying body up by its data's id.
##
## - **Whose:** one foe by its enemy id (`enemy`: a boss, a mini boss), or every elite of a biome
##   (`elites_of`: a biome's id; an elite whose enemy data lists that biome, `EnemyBase.biomes`). One of
##   the two, never both. A foe named by a file of its own is never an elites' drop too.
## - **What:** `dust`, a pile of that much Runedust (the run's scale on it, `MetaRules.dropped_pile`),
##   the party's, shared, first come. (A blueprint's drop is MP9's.)
## - **How often:** `chance` (1: always; the run's chance under Rewards' purpose, keyed by the body).
## - **When:** `death` (where it fell), or `room_clear` for a mini boss of several bodies, which pays
##   once, as its room is cleared, where its last body fell.

## Pays where it fell, as it dies.
const WHEN_DEATH: StringName = &"death"
## Pays once, as its room is cleared (a mini boss of several bodies: its lair), where its last body fell.
const WHEN_ROOM_CLEAR: StringName = &"room_clear"
const WHENS: Array[StringName] = [WHEN_DEATH, WHEN_ROOM_CLEAR]

## Unique in the registry's `meta` folder, also its file's name.
@export var id: StringName = &""
## The enemy id whose death drops it (empty: see `elites_of`).
@export var enemy: StringName = &""
## The biome whose elites drop it (empty: see `enemy`).
@export var elites_of: StringName = &""
## The Runedust it drops, before the run's scale.
@export var dust: int = 0
## How likely it drops, 0 to 1.
@export_range(0.0, 1.0) var chance: float = 1.0
## When it pays (`WHENS`).
@export var when: StringName = WHEN_DEATH


## Whether it pays once its room is cleared rather than at the death.
func at_room_clear() -> bool:
	return when == WHEN_ROOM_CLEAR


## Whether it is a drop of the elites of one of `biomes`.
func for_elites_of(biomes: Array[StringName]) -> bool:
	return elites_of != &"" and biomes.has(elites_of)


## What is wrong with it on its own, one line each (the registry's meta validator).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The drops '%s' (%s)" % [id, resource_path]
	if id == &"":
		found.append("A drops file (%s) has no id." % resource_path)
	if (enemy == &"") == (elites_of == &""):
		found.append("%s name %s: name one foe (`enemy`) or one biome's elites (`elites_of`)." % [owner, "both a foe and a biome's elites" if enemy != &"" else "no foe and no biome"])
	if dust <= 0:
		found.append("%s drop no Runedust (dust %d)." % [owner, dust])
	if chance <= 0.0 or chance > 1.0:
		found.append("%s drop at a chance of %s: give one above 0, at most 1." % [owner, chance])
	if not WHENS.has(when):
		found.append("%s pay '%s', which is no time (%s)." % [owner, when, ", ".join(PackedStringArray(WHENS))])
	if elites_of != &"" and when == WHEN_ROOM_CLEAR:
		found.append("%s pay at a room's clear, which is a mini boss's of several bodies, never an elite's." % owner)
	return found
