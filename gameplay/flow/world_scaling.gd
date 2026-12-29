class_name WorldScaling
extends RefCounted
## Each biome's scale in a world (open-world OW12, docs/milestones/open-world.md, decision 16: "scaling
## from both"): a base from its depth in the world (main joins from the start biome) plus a step for
## each biome whose boss is down already (`WorldBosses.places_done`: every one of several) when a wizard first enters it, fixed then (`fix`) so it never shifts
## under the party. It multiplies every fight of the biome over its own scaling (Flow's `_scale_for`:
## `run_room_scaled`, `run_room_leveled`). The steps are the world's (`WorldRules.depth_step`,
## `boss_step`, on the map as `BiomeMap.world_steps`); the scale is `WorldRules.biome_scale`.
##
## Flow's state, as its joins are (`WorldJoins`): the scales fixed, by biome. A world of one biome,
## or one whose rules have no steps, plays every biome at 1. A pocket world (open-world OW13) is a
## biome too, its scale fixed as its portal opens (`lift`): its host's and its steps up.
##
## It keeps the order the biomes were entered in too (`place_of`), counted as their scales are fixed: what comes only
## from the third place on (`WanderRule`) asks it. A pocket world is no further place: it counts as the last one entered.

## By biome: its main joins from the start biome (set as the world begins) and its scale once first
## entered (0: not entered yet).
var depths: PackedInt32Array = PackedInt32Array()
var scales: PackedFloat32Array = PackedFloat32Array()
## By biome: how many places were entered before it (NOT_ENTERED: it was not yet), and how many were entered.
var places: PackedInt32Array = PackedInt32Array()
var entered: int = 0

const NOT_ENTERED: int = -1


## A world's biomes begin from `map`: none entered.
func begin(map: BiomeMap) -> void:
	clear()
	if map == null:
		return
	depths = WorldJoins.biome_depths(map, map.biome_count())
	scales.resize(depths.size())
	scales.fill(0.0)
	places.resize(depths.size())
	places.fill(NOT_ENTERED)


## No world.
func clear() -> void:
	depths.resize(0)
	scales.resize(0)
	places.resize(0)
	entered = 0


## Biome `biome` first entered with `bosses` biomes' bosses down: its scale fixed by `map`'s steps (once:
## a biome entered before keeps its own). True when it was fixed now.
func fix(biome: int, bosses: int, map: BiomeMap) -> bool:
	if biome < 0 or biome >= scales.size() or scales[biome] > 0.0 or map == null:
		return false
	scales[biome] = scale_now(biome, bosses, map)
	places[biome] = entered
	entered += 1
	return true


## The scale of biome `biome` as it stands with `bosses` biomes' bosses down: the one fixed, or, not fixed yet (the last
## place's doorstep), the one it would be fixed at now.
func scale_now(biome: int, bosses: int, map: BiomeMap) -> float:
	if biome < 0 or biome >= scales.size() or scales[biome] > 0.0 or map == null:
		return scale_of(biome)
	return WorldRules.biome_scale(depths[biome], bosses, map.depth_step(), map.boss_step())


## Pocket world biome `biome` (open-world OW13) opened at `scale` (its host's scale and its steps up):
## fixed now, once, before any of it is entered (so `fix` keeps it).
func lift(biome: int, scale: float) -> void:
	if biome < 0 or biome >= scales.size() or scales[biome] > 0.0:
		return
	scales[biome] = maxf(scale, 1.0)
	places[biome] = maxi(entered - 1, 0)


## How many places the run had entered before biome `biome` (0: it is the first; NOT_ENTERED: not entered yet).
func place_of(biome: int) -> int:
	return places[biome] if biome >= 0 and biome < places.size() else NOT_ENTERED


## The place of the run biome `biome` is, from 1 for the first entered: its own, or, not entered yet (the last place's
## doorstep), the one it would be entered as now.
func place_now(biome: int) -> int:
	var before: int = place_of(biome)
	return (before if before != NOT_ENTERED else entered) + 1


## Biome `biome`'s depth in the world: its main joins from the start biome (0: the start biome, a
## biome of no world, or a pocket world past the biomes counted).
func depth_of(biome: int) -> int:
	return depths[biome] if biome >= 0 and biome < depths.size() else 0


## The scale biome `biome`'s fights are multiplied by: fixed at its first entry, else 1.
func scale_of(biome: int) -> float:
	if biome < 0 or biome >= scales.size() or scales[biome] <= 0.0:
		return 1.0
	return scales[biome]
