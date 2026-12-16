class_name MetaEffect
extends Resource
## One change a piece of meta content makes, as data (docs/milestones/meta-progression.md, "An unlock
## or an upgrade is one folder"): an entry (`MetaEntry.effects`), a pact and a perk each hold a list of
## them, applied once per rank built. Abstract: each kind of effect is its own subclass in its own file
## (a stat row changed, a run rule changed, a wizard's stat, ...), so nothing anywhere switches on a
## kind and a new kind never edits this script or a list.
##
## This is the shared interface. Its application to a run (`apply(into, rank)` and `new_section()`,
## into a `RulingSection` of the run's `MetaRuling`) comes with the first effect classes (step MP3b);
## until then an effect is only data, checked by `problems()`.


## What is wrong with this effect, one line each, named with `owner` (the content that holds it, for
## people). Empty when all is well; a subclass adds its own checks.
func problems(_owner: String) -> PackedStringArray:
	return PackedStringArray()
