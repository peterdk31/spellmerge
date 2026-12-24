class_name PactBase
extends PlaceRow
## A pact (docs/milestones/meta-progression.md, "Pacts", decision 5 and answers 12, 22, 25; meta
## progression MP13): an optional harder setting for the next run, which pays in richer Runedust piles.
## **One folder is one pact** (`content/pacts/<id>/<id>.tres`, with its icon and its own test), found by
## the registry under `pacts`; the pact stone lists every pact, so nothing else names one.
##
## - **What it does** is its `effects` (`MetaEffect`s, applied once while it is on: a `RuleEffect`
##   making foes stronger, a `StatEffect` dropping fewer coins, a `WizardEffect` below 0 taking some of
##   a wizard's most health...) and **what it pays** is a `DustEffect` among them, every pile of the run
##   that much richer; pacts stack, their effects and bonuses added (answer 22). A new kind of price is
##   a new `MetaEffect` class, never a line here.
## - **Unlocked** (`is_unlocked`) by its `cost` in Runedust, bought at the pact stone (then kept as
##   built at rank 1, as a blueprint built is: `RunMeta.rank_of`, written by the save keeper from
##   `meta_built`), or free by its `deed` done (`RunMeta.DEEDS`; a deed named and no cost: the deed's
##   alone).
## - **On or off** (`is_on`): the hub's meta's `RunMeta.PACTS_ON` (kept in the save, so a landing has
##   them on again: MP13b, the owner's "Stay on"), toggled by any seat at the pact stone
##   (a row of its place: `apply` buys a locked one and turns it on, else toggles it; the last change wins, two seats in
##   one tick in seat order). Stepping into the circle is each player's consent (the door rule, answer
##   12): the run from the circle takes the hub's meta with the pacts on (`Frames.hold_meta`), and its
##   ruling applies their effects (`MetaEffects.of`, through `ContentPool.pacts_on`).
##
## Read-only content, shared like a card: pure questions on a `RunMeta`, nothing stored.

## The registry folder of the pacts (content/pacts), and the place they are chosen at (the Binder's,
## `FolkBase.place`).
const FOLDER: StringName = &"pacts"
const PLACE: StringName = &"pact_stone"
## What its row says in place of a price once unlocked: on or off.
const ON_TEXT: String = "On"
const OFF_TEXT: String = "Off"
## What the menu's action row says A does to an unlocked pact.
const TURN_ON_TEXT: String = "Turn on"
const TURN_OFF_TEXT: String = "Turn off"
## Why a locked pact cannot be bought.
const DEED_TEXT: String = "Unlocked by a deed"

## Its id: its folder's name, unique among every id of the content (a meta id: never reuse a deleted
## pact's, a save that bought it keeps the id).
@export var id: StringName = &""
## Its name for people ("Thin Veil"); empty: its id in words.
@export var display_name: String = ""
## What it changes and what it pays, plainly ("Foes +25% health. Piles +25%.").
@export_multiline var description: String = ""
## Its icon, as a card's (16 by 16 world units, `icon@2x.svg`).
@export var icon: Texture2D = null
## The Runedust it is bought for at the pact stone (0: not for sale, its `deed` alone unlocks it).
@export_range(0, 10000) var cost: int = 0
## A deed's id (`content/meta/deeds/<id>.tres`): done, the pact is unlocked free. Empty: none.
@export var deed: StringName = &""
## What it does while on (`MetaEffect`s, a `DustEffect` among them: its reward).
@export var effects: Array[MetaEffect] = []
## Its place in the pact stone's menu, lowest first.
@export var order: int = 0


## Every pact of `registry` (anything that answers `get_all(folder)`), in id order.
static func all_of(registry: Object) -> Array[PactBase]:
	var found: Array[PactBase] = []
	if registry == null:
		return found
	for resource: Resource in registry.call(&"get_all", FOLDER):
		var pact := resource as PactBase
		if pact != null and pact.id != &"":
			found.append(pact)
	found.sort_custom(func(a: PactBase, b: PactBase) -> bool: return String(a.id) < String(b.id))
	return found


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## Whether `meta` has it unlocked: bought (built), or its deed done.
func is_unlocked(meta: RunMeta) -> bool:
	if meta == null:
		return false
	if meta.rank_of(id) > 0:
		return true
	return deed != &"" and meta.has(RunMeta.DEEDS, deed)


## Whether it is on in `meta` (and unlocked there: a pact on but locked, which no act makes, is off).
func is_on(meta: RunMeta) -> bool:
	return meta != null and meta.has(RunMeta.PACTS_ON, id) and is_unlocked(meta)


## The Runedust shares its `DustEffect`s add, in basis points (its bonus, for people and tests).
func dust_bp() -> int:
	var paid: Array[MetaEffect] = []
	for effect: MetaEffect in effects:
		if effect is DustEffect:
			paid.append(effect)
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(paid, 1, ruling)
	return DustSection.shares_of(ruling)


## As a row (`PlaceRow`): the pact stone, its id, its order.
func row_place() -> StringName:
	return PLACE


func row_id() -> StringName:
	return id


func row_order() -> int:
	return order


## Why it cannot be acted on with the hub's meta `meta` now ("" when it can): an unlocked pact can
## always be toggled; a locked one is its deed's alone, or too dear.
func why_not(meta: RunMeta) -> String:
	if meta == null:
		return "No meta"
	if is_unlocked(meta):
		return ""
	if cost <= 0:
		return DEED_TEXT
	if meta.runedust < cost:
		return "Not enough Runedust"
	return ""


## What the pact stone's menu shows of it with `meta`: its name and words; locked, its price (or why
## not: a deed's alone); unlocked, whether it is on ("On", "Off" in place of a price).
func view(meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(id, shown_name())
	made.detail = description
	made.icon = icon
	made.why_not = why_not(meta)
	made.enabled = made.why_not == ""
	if is_unlocked(meta):
		var on: bool = is_on(meta)
		made.note = ON_TEXT if on else OFF_TEXT
		# The menu's title after the act: the pact as it is then.
		made.done_verb = OFF_TEXT if on else ON_TEXT
		made.act_word = TURN_OFF_TEXT if on else TURN_ON_TEXT
	elif cost > 0:
		made.price = cost
		made.short = meta != null and meta.runedust < cost
	return made


## Act on it in `meta` (`_arg` none): a locked pact bought (its cost paid, kept as built) and turned on
## (MP13b), an unlocked one turned on or off. "" when done, else why not (`meta` unchanged).
func apply(meta: RunMeta, _arg: int) -> String:
	var why: String = why_not(meta)
	if why != "":
		return why
	if is_unlocked(meta):
		if meta.has(RunMeta.PACTS_ON, id):
			meta.remove(RunMeta.PACTS_ON, id)
		elif not meta.add(RunMeta.PACTS_ON, id):
			return "This can't be chosen"
		return ""
	if not meta.set_rank(id, 1) or not meta.add(RunMeta.PACTS_ON, id):
		return "This can't be bought"
	# Bought is on (MP13b, the owner's "Buying turns it on"); a second press turns it off.
	meta.set_runedust(meta.runedust - cost)
	return ""


## Meta content (`MetaContent`): owned whole, a pact for sale is bought (built at rank 1); one its deed
## alone unlocks is held in no set (the deed is).
func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return 1 if cost > 0 else 0


func meta_sets() -> Array[StringName]:
	return []


## What is wrong with the pact on its own, one line each: no id, no words, no way to unlock it (no
## cost and no deed), no reward (no `DustEffect`), an effect's problems. Whether its deed exists is the
## content's (tests/core/test_pacts.gd).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The pact '%s' (%s)" % [id, resource_path]
	if id == &"":
		found.append("A pact (%s) has no id." % resource_path)
	if description.strip_edges() == "":
		found.append("%s says nothing of what it does." % owner)
	if cost < 0:
		found.append("%s costs %d; costs are 0 or more." % [owner, cost])
	if cost <= 0 and deed == &"":
		found.append("%s has no cost and no deed: give it a price in Runedust, or the deed that unlocks it." % owner)
	var pays: bool = false
	for effect: MetaEffect in effects:
		if effect == null:
			found.append("%s has an empty effect." % owner)
			continue
		if effect is DustEffect:
			pays = true
		found.append_array(effect.problems(owner))
	if not pays:
		found.append("%s pays nothing: a pact's reward is richer piles, a DustEffect among its effects." % owner)
	return found
