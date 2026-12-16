class_name MetaRuling
extends RefCounted
## What a run's meta progression rules for it (docs/milestones/meta-progression.md, "An unlock or an
## upgrade is one folder"): a container of `RulingSection`s keyed by their ids, worked out once at the
## run's start from `Sim.meta` (`MetaEffects.of`, `Sim.meta_ruling`: derived state, never hashed apart
## from the meta it follows). Each effect writes into its kind's section (`section_for`), made by the
## effect the first time, so a new kind of effect never edits this script; each reader takes its own
## section by id (`section`, or the section class's own `of(ruling)`).

## The sections, by id.
var _sections: Dictionary[StringName, RulingSection] = {}


## The section `effect` writes into: the one of its kind's id, made by `effect.new_section()` the
## first time. Null for an effect that makes none (the abstract base).
func section_for(effect: MetaEffect) -> RulingSection:
	var made: RulingSection = effect.new_section() if effect != null else null
	if made == null:
		return null
	var key: StringName = made.id()
	if _sections.has(key):
		return _sections[key]
	_sections[key] = made
	return made


## The section of id `id`, or null when no effect wrote one.
func section(id: StringName) -> RulingSection:
	return _sections.get(id, null) as RulingSection


## True when no effect wrote anything (the game as it is with no meta).
func is_empty() -> bool:
	return _sections.is_empty()
