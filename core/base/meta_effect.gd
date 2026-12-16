class_name MetaEffect
extends Resource
## One change a piece of meta content makes, as data (docs/milestones/meta-progression.md, "An unlock
## or an upgrade is one folder"): an entry (`MetaEntry.effects`), a pact and a perk each hold a list of
## them, applied once per rank built. Abstract: each kind of effect is its own subclass in its own file
## (`StatEffect`, `RuleEffect`, ...), with its own `RulingSection` beside it, so nothing anywhere
## switches on a kind and a new kind never edits this script, `MetaRuling` or a list.
##
## The interface, three small parts:
## - `new_section()`: a fresh section of the kind this effect writes into (its id names it in the
##   run's `MetaRuling`; `MetaRuling.section_for` makes it the first time an effect asks).
## - `apply(into, rank)`: write itself into that section, once per rank built (`rank`, 1 or more).
## - `problems(owner)`: what is wrong with it as data.
##
## The run's ruling is made once at its start (`MetaEffects.of`, `Sim.meta_ruling`), and each reader
## takes only its own section.


## A fresh section of the kind this effect writes into; null for the abstract base (nothing applied).
func new_section() -> RulingSection:
	return null


## Write itself into `into` (the section `new_section` made, shared with every effect of its kind)
## once for each of `rank` ranks built. The base writes nothing.
func apply(_into: RulingSection, _rank: int) -> void:
	pass


## What is wrong with this effect, one line each, named with `owner` (the content that holds it, for
## people). Empty when all is well; a subclass adds its own checks.
func problems(_owner: String) -> PackedStringArray:
	return PackedStringArray()
