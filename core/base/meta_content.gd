class_name MetaContent
extends RefCounted
## What every kind of meta content is to the save (docs/milestones/meta-progression.md, "A fully
## unlocked save", answer 29, and "Adding something is a folder or a class"): a resource a save can
## own, by its meta id. GDScript has no interfaces, so this is one by its methods: a content type is
## a `MetaContent` by having them, and these statics read any resource through them.
##
## - `meta_id() -> StringName`: its id in the meta's one namespace; empty: not meta content (a card
##   in the core set, which every save has).
## - `top_rank() -> int`: the rank it is built to when owned whole (an entry's `ranks`, a blueprint's
##   1); 0: it is not built, only held in its sets (a deed done).
## - `meta_sets() -> Array[StringName]`: the save's id sets (`SaveMeta.SETS`'s names, the same as
##   `RunMeta`'s) it is held in when owned (a deed's DEEDS, a blueprint's BLUEPRINTS, a folk's FOLK).
##
## Who reads it: `SaveMeta.everything(registry)` (the fully unlocked save) walks every resource of the
## registry and owns whatever is one; so a new kind of unlock is in it by implementing these three,
## and nobody edits a list. Implemented today by `MetaEntry`, `DeedRule`, and a card, relic or sigil
## with a blueprint rule (`SpellComponent`, `ItemContent`).

const META_ID: StringName = &"meta_id"
const TOP_RANK: StringName = &"top_rank"
const META_SETS: StringName = &"meta_sets"


## True when `content` is meta content: it has the three methods and a meta id.
static func is_one(content: Object) -> bool:
	return content != null and content.has_method(META_ID) and content.has_method(TOP_RANK) \
			and content.has_method(META_SETS) and StringName(content.call(META_ID)) != &""


## The meta id of `content` (empty: none, or not meta content).
static func id_of(content: Object) -> StringName:
	return StringName(content.call(META_ID)) if is_one(content) else &""


## The rank `content` is built to when owned whole (0: not built, or not meta content).
static func top_rank_of(content: Object) -> int:
	return maxi(int(content.call(TOP_RANK)), 0) if is_one(content) else 0


## The id sets `content` is held in when owned (none for what is not meta content).
static func sets_of(content: Object) -> Array[StringName]:
	var out: Array[StringName] = []
	if is_one(content):
		out.assign(content.call(META_SETS))
	return out
