class_name WanderEffect
extends MetaEffect
## A meta effect that has an enemy which wanders (`EnemyBase.wanders`) come by another rule for the run: sooner, more
## often, by several (the pact Lost Flock). Written into the ruling's `wanderers` section (`WanderSection`); of two for
## one enemy the last applied holds.

## The enemy's id, and its rule.
@export var enemy: StringName = &""
@export var rule: WanderRule = null


func new_section() -> RulingSection:
	return WanderSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: WanderSection = into as WanderSection
	if section != null and rank >= 1 and rule != null:
		section.rules[enemy] = rule


func problems(owner: String) -> PackedStringArray:
	var out := PackedStringArray()
	if enemy == &"":
		out.append("%s has a wander effect of no enemy." % owner)
	if rule == null:
		out.append("%s has a wander effect with no rule." % owner)
	else:
		out.append_array(rule.problems(owner))
	return out
