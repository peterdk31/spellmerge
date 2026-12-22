class_name RelicPlan
extends Resource
## How an AI uses one active relic its body wears (`AIProfile.relic_plans`; the owner, 2026-12-22: the
## profile keeps only how a body uses a relic, never the ability). It is used between two casts, as soon
## as the relic has recharged and `every` has passed, while the body has a target. What the relic does,
## how far it goes and how long it recharges are the relic's own.

## The relic (its id in content/relics), one the enemy wears (`EnemyBase.relics`).
@export var relic: StringName = &""
## The least seconds from one use to the next, and from its first step in play to its first. A relic that
## recharges longer is used as it is ready.
@export var every: float = 8.0
## Seconds after a use is over in which it still casts nothing (it walks).
@export var quiet_seconds: float = 0.0

@export_group("Where it comes back")
## For a relic that lets its body go somewhere (`UseEffect.reach`): the least pixels from there to every
## wizard, and the most a wizard may be below there (0: no limit). With no such place it is not used.
@export var clearance: float = 96.0
@export var most_below: float = 0.0


## What is wrong with it, one line each (empty when it is fine); `worn`: the relics its enemy wears.
func problems(worn: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	if not worn.has(relic):
		found.append("plans to use the relic '%s', which it does not wear (relics)." % relic)
	for part: Array in [["every", every], ["quiet_seconds", quiet_seconds], ["clearance", clearance], ["most_below", most_below]]:
		if not is_finite(part[1]) or part[1] < 0.0:
			found.append("%s is %s; 0 or more." % [part[0], part[1]])
	return found
