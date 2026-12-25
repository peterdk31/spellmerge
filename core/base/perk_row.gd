class_name PerkRow
extends PlaceRow
## One perk at the perk satchel (docs/milestones/meta-progression.md, "Perks: unlocks in groups";
## meta progression MP14): the row of one `PerkBase`, made by the satchel (`PerkSatchel.rows`) with the
## ids of its group's other perks (`rivals`), so the group rule is the row's own and no perk names
## another.
##
## - **Bought** (`apply` on a locked perk): its price paid (`price`: the perk's `cost`, and the satchel's
##   `step` for each perk of its group already unlocked: 10, 15, 20, 25 with the first content), kept as
##   built at rank 1, and set at once (buying is choosing it).
## - **Set or taken off** (`apply` on an unlocked perk): set, every rival is taken off first (one perk a
##   group; the last change wins, two seats in one tick in seat order); set already, taken off (the group
##   then has none).
##
## What it changed is told by Progression from the meta before and after (`meta_built`,
## `currency_changed`, `perks_changed`). It knows no event and no save.

## What its row says in place of a price once unlocked: set or not.
const SET_TEXT: String = "Set"
const UNSET_TEXT: String = "Off"
## What the menu's action row says A does to an unlocked perk.
const SET_WORD: String = "Set"
const UNSET_WORD: String = "Take off"
## The menu's title after a set or a take-off.
const SET_VERB: String = "Set"
const UNSET_VERB: String = "Off"
## Why a locked perk cannot be bought.
const DEED_TEXT: String = "Unlocked by a deed"

## The place that lists it (the satchel's).
var place: StringName = &""
## The perk, its group's other perks (in id order) and the Runedust each unlocked one adds to its price.
var perk: PerkBase = null
var rivals: Array[PerkBase] = []
var step: int = 0


## The row of `of_perk` at `of_place`, its group's other perks `of_rivals`, `of_step` Runedust more for
## each of them unlocked.
static func of_perk(of_perk_data: PerkBase, of_place: StringName, of_rivals: Array[PerkBase], of_step: int) -> PerkRow:
	var made := PerkRow.new()
	made.perk = of_perk_data
	made.place = of_place
	made.rivals = of_rivals.duplicate()
	made.rivals.sort_custom(func(a: PerkBase, b: PerkBase) -> bool: return String(a.id) < String(b.id))
	made.step = maxi(of_step, 0)
	return made


func row_place() -> StringName:
	return place


func row_id() -> StringName:
	return perk.id if perk != null else &""


func row_order() -> int:
	return perk.order if perk != null else 0


## Its price in Runedust with `meta`: the perk's cost and `step` for each rival unlocked there (bought,
## or free by its deed).
func price(meta: RunMeta) -> int:
	if perk == null:
		return 0
	var owned: int = 0
	for rival: PerkBase in rivals:
		if rival.is_unlocked(meta):
			owned += 1
	return perk.cost + step * owned


## Why it cannot be acted on with the hub's meta `meta` now ("" when it can): an unlocked perk can
## always be set or taken off; a locked one is its deed's alone, or too dear.
func why_not(meta: RunMeta) -> String:
	if meta == null or perk == null:
		return "No meta"
	if perk.is_unlocked(meta):
		return ""
	if perk.cost <= 0:
		return DEED_TEXT
	if meta.runedust < price(meta):
		return "Not enough Runedust"
	return ""


## What the satchel's menu shows of it with `meta`: its name, its group and words; locked, its price
## (or why not: a deed's alone); unlocked, whether it is set ("Set", "Off" in place of a price).
func view(meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(row_id(), perk.shown_name() if perk != null else "")
	if perk == null:
		made.why_not = "No perk"
		return made
	made.detail = "%s: %s" % [perk.group_name(), perk.description]
	made.icon = perk.icon
	made.why_not = why_not(meta)
	made.enabled = made.why_not == ""
	if perk.is_unlocked(meta):
		var on: bool = perk.is_set(meta)
		made.note = SET_TEXT if on else UNSET_TEXT
		made.done_verb = UNSET_VERB if on else SET_VERB
		made.act_word = UNSET_WORD if on else SET_WORD
	elif perk.cost > 0:
		made.price = price(meta)
		made.short = meta != null and meta.runedust < made.price
		made.done_verb = "Bought and set"
	return made


## Act on it in `meta` (`_arg` none): a locked perk bought (its price paid, kept as built) and set, an
## unlocked one set (its rivals taken off) or taken off. "" when done, else why not (`meta` unchanged).
func apply(meta: RunMeta, _arg: int) -> String:
	var why: String = why_not(meta)
	if why != "":
		return why
	if perk.is_unlocked(meta) and meta.has(RunMeta.PERKS_ON, perk.id):
		meta.remove(RunMeta.PERKS_ON, perk.id)
		return ""
	var paid: int = 0
	if not perk.is_unlocked(meta):
		paid = price(meta)
		if not meta.set_rank(perk.id, 1):
			return "This can't be bought"
	for rival: PerkBase in rivals:
		meta.remove(RunMeta.PERKS_ON, rival.id)
	if not meta.add(RunMeta.PERKS_ON, perk.id):
		return "This can't be chosen"
	if paid > 0:
		meta.set_runedust(meta.runedust - paid)
	return ""
