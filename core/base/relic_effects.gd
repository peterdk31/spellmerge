class_name RelicEffects
extends RefCounted
## What a holder's relics do, worked out once from them, each copy counted (run loop RL7c, the owner's
## ask of 2026-12-03: one summary, one channel; docs/milestones/run-loop.md, "Relics"). A pure value,
## of the relics its holder wears (the owner's relic slots of 2026-12-07: a relic carried in the bag and
## not worn does nothing): its Inventory makes it on every change of what is worn (`Inventory.relic_effects`) and
## tells it in one event (`relics_changed(actor, effects)`), and each consumer reads only its part:
##
## - `shaping` and `key`: the holder's own Caster, handed the same summary by its Inventory
##   (`Caster.set_relic_effects`), and Spells through it (the grafts and card changes the staffs compile
##   with, and the compile caches' key);
## - `wards`: Combat (its element wards, RL7b);
## - `passes`: Combat, which hands the projectile manager its mask (`set_pass_through`, the self and
##   team wards);
## - `stat_changes`: Rewards' run stats (`RunStats.value_of`, after the run's changes);
## - `walks_void`: the holder's Mover (`Mover.sense_relics`, handed by its Inventory), which its body's
##   move reads (Void Step: `Actor.move`, `RoomGrid.walk_mask`), and Combat, which tells the projectile
##   manager its spells cross the void too (`set_void_caster`, `ProjectileManager.F_VOID`);
## - `hovers`: the holder's Mover, handed the same way (`Mover.hover_worn`);
## - `sign_bits()`: the HUD's corner panel; `covers_self_hits` the loot lean (`LootLean.ward_lean`).
##
## A new kind of relic effect is one field here, filled in `of`, and its one consumer.

## The relics that shape spells (grafts or card changes, `RelicBase.shapes_spells`), each copy, in
## the order given (a holder's relic slots'): what Spells compiles its holder's staffs with.
var shaping: Array[RelicBase] = []
## The elements warded (`RelicBase.ward_bits`; copies count once).
var wards: int = 0
## What its holder's spells pass through (`RelicBase.PASS_SELF`, `PASS_TEAM`; copies count once).
var passes: int = 0
## Whether its holder's body walks the void between a biome's pieces (`RelicBase.walks_void`, Void Step;
## copies count once).
var walks_void: bool = false
## Whether its holder's body hovers while they are worn (`RelicBase.hovers`; copies count once).
var hovers: bool = false
## Every relic's run stat changes, each copy, in the bag's order (`RunStats.value_of` applies them after
## the run's own).
var stat_changes: Array[StatChange] = []
## A stable key of what compiling reads: the shaping relics' ids, each copy, in order, joined by commas
## ("" for none). The Caster's compile caches key on it (`Caster._key`).
var key: String = ""


## The summary of `relics` (a holder's, each copy, in the bag's order; null entries skipped).
static func of(relics: Array[RelicBase]) -> RelicEffects:
	var out := RelicEffects.new()
	var ids := PackedStringArray()
	for relic: RelicBase in relics:
		if relic == null:
			continue
		if relic.shapes_spells():
			out.shaping.append(relic)
			ids.append(String(relic.id))
		out.wards |= RelicBase.bit_of(relic.ward)
		out.passes |= RelicBase.pass_bit_of(relic.passes)
		out.walks_void = out.walks_void or relic.walks_void
		out.hovers = out.hovers or relic.hovers
		for change: StatChange in relic.stat_changes:
			if change != null:
				out.stat_changes.append(change)
	out.key = ",".join(ids)
	return out


## A summary of the bits alone, no relic behind it (a body's wards or passes told by hand: tests, tools).
static func of_bits(ward_bits: int, pass_bits: int = 0) -> RelicEffects:
	var out := RelicEffects.new()
	out.wards = ward_bits
	out.passes = pass_bits
	return out


## Whether its holder's spells pass through the holder (a self ward).
func passes_self() -> bool:
	return (passes & RelicBase.PASS_SELF) != 0


## Whether its holder's spells pass through the other seats' wizards (a team ward).
func passes_team() -> bool:
	return (passes & RelicBase.PASS_TEAM) != 0


## The corner panel's slots (`RelicBase.SIGNS`): the warded elements, then the passes.
func sign_bits() -> int:
	return wards | (passes << RelicBase.WARD_ELEMENTS.size())


## Whether it keeps its holder whole from casts that hit them with `caster_wards` (`CastSense.caster_wards`,
## ward bits): it wards one of those elements, or nothing its holder casts touches them (a self ward).
func covers_self_hits(caster_wards: int) -> bool:
	return caster_wards != 0 and ((wards & caster_wards) != 0 or passes_self())


## Whether it says the same as `other` (null: none).
func same_as(other: RelicEffects) -> bool:
	if other == null:
		return shaping.is_empty() and wards == 0 and passes == 0 and not walks_void and not hovers and stat_changes.is_empty()
	return key == other.key and wards == other.wards and passes == other.passes and walks_void == other.walks_void and hovers == other.hovers and stat_changes == other.stat_changes
