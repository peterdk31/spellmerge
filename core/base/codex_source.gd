class_name CodexSource
extends Resource
## What a codex page records (meta progression MP12, docs/milestones/meta-progression.md, "The codex",
## "Adding something is a folder or a class"): abstract. A page holds one (`CodexPage.source`), so a
## new kind of entry is a new subclass and a page folder naming it, never a switch:
##
## - `kind()`: the kind of find it records (KINDS: a reaction fired, a foe downed, a combo made).
##   The HUD's codex keeper hears each find as its kind and an id, and every page of that kind with
##   that id among its entries records it.
## - `entries(registry) -> Array[CodexEntry]`: everything it can record, in the order it lists them,
##   from the content (anything that answers `get_all(folder)`), never from a list.
##
## Pure data with pure questions: it knows no area, no save and no event.

## The kinds of find a source records (the codex keeper's finds; a new kind is one more name here and
## the find the keeper hears for it).
const REACTION: StringName = &"reaction"
const FOE: StringName = &"foe"
const COMBO: StringName = &"combo"
const KINDS: Array[StringName] = [REACTION, FOE, COMBO]


## The kind of find it records. The base: none.
func kind() -> StringName:
	return &""


## Everything it can record, in its order. The base: nothing.
func entries(_registry: Object) -> Array[CodexEntry]:
	return [] as Array[CodexEntry]
