class_name WizardBoosts
extends RefCounted
## A seat's wizard's base stats raised (or, by a pact, lowered: MP13) by the meta (meta progression MP10, the tome;
## docs/milestones/meta-progression.md, `WizardEffect`): the `wizard` section of the run's ruling
## (`WizardSection`, core/base), by stat, applied to the wizard's own body where each stat lives. Each
## stat is multiplied, never set, so what else changed it (a reward of more health) is kept: going from
## `from` basis points to `to` multiplies it by `times(to) / times(from)`.
##
## - `most_health`: raised, `Health.grow` by what the most grows, so its health grows by as much (a
##   full wizard stays full); lowered (a pact's, MP13), `Health.rescale` to the smaller most, its
##   health keeping its share of it (a full wizard stays full, a hurt one as hurt).
## - `power`: `Stats.power`.
## - `move_speed`: `Mover.speed` (its walk).
## - `staff_regen`: `Caster.regen_scale` (every staff's pool, held now or later).
##
## A new stat: its name in `WizardSection.STATS` and its line in `_scale`.


## Raise `body`'s stats from the shares `from` to the shares `to` (by stat, basis points: what was
## applied to it so far and what it should have now). A stat in neither is left alone.
static func apply(body: Actor, from: Dictionary[StringName, int], to: Dictionary[StringName, int]) -> void:
	if body == null:
		return
	for stat: StringName in WizardSection.STATS:
		var was: int = from.get(stat, 0)
		var now: int = to.get(stat, 0)
		if was != now:
			_scale(body, stat, WizardSection.times(now) / WizardSection.times(was))


## Multiply `body`'s stat `stat` by `by`.
static func _scale(body: Actor, stat: StringName, by: float) -> void:
	match stat:
		WizardSection.MOST_HEALTH:
			if body.health == null:
				return
			if by >= 1.0:
				body.health.grow(body.health.max_health * by - body.health.max_health)
			else:
				body.health.rescale(body.health.max_health * by)
		WizardSection.POWER:
			if body.stats != null:
				body.stats.power *= by
		WizardSection.MOVE_SPEED:
			if body.mover != null:
				body.mover.speed *= by
		WizardSection.STAFF_REGEN:
			if body.caster != null:
				body.caster.regen_scale *= by


## The shares `to` plus `more`, by stat (a rank built in the hub added to what a wizard has).
static func added(to: Dictionary[StringName, int], more: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = to.duplicate()
	for stat: StringName in more:
		out[stat] = out.get(stat, 0) + more[stat]
	return out
