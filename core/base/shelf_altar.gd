class_name ShelfAltar
extends Resource
## One altar of a shop (docs/milestones/run-loop.md, RL4, "Altars: buying toward a build"; the owner,
## 2026-12-02: "altars and shops sell by type so players buy toward a build"): a few of the shop's
## shelf spots, together, that sell one type of item from the shop's table (`RewardTable.altars`,
## `content/rewards/shelf.tres`). A carrier altar sells carriers, a modifier and trigger altar those
## cards, an element altar one element (rolled as the shop opens, leaning toward the party's) and then
## other elements, a sigil altar sigils, a general altar potions and the reward reroll.
##
## - `kinds`: the item kinds (rows of `ItemKinds.RULES`) of the table's lines it sells; empty: any.
## - `card_kinds`: for a card line, the card kinds (`SpellComponent.kind`) it sells; empty: any.
## - `random_element`: its element is rolled as the shop opens (an element card, `RewardType.ELEMENT`),
##   its first spot that element's card and the rest other elements' (`RewardRoll`'s widening).
## - `spots`: how many of the shop's spots it takes, in order (a shop with fewer spots than its altars
##   ask leaves the last altars out).
## - `first_kind`: the item kind its first spot is rolled among first (the staff and sigil altar's
##   sigil); empty: none.
##
## Read-only content, a sub-resource of its table. The Rewards area (gameplay/rewards/altars.gd)
## rolls and keeps the altars.

## The words its hint shows ("Carrier altar").
@export var title: String = ""
## The item kinds of the lines it sells (empty: any).
@export var kinds: Array[StringName] = []
## The card kinds of a card line's cards it sells (empty: any).
@export var card_kinds: Array[StringName] = []
## Whether its element is rolled as the shop opens (an element altar).
@export var random_element: bool = false
## The shop's spots it takes.
@export_range(1, 8) var spots: int = 1
## The item kind its first spot is rolled among first, as it is stocked and restocked (the staff and
## sigil altar's sigil, docs/milestones/run-loop.md, RL5b: every shop has one); empty: none.
@export var first_kind: StringName = &""


## True when it sells the table line `entry`.
func sells_line(entry: RewardEntry) -> bool:
	return entry != null and (kinds.is_empty() or kinds.has(entry.kind))


## True when it sells a card of kind `card_kind`.
func sells_card(card_kind: StringName) -> bool:
	return card_kinds.is_empty() or card_kinds.has(card_kind)


## What is wrong with it, one line each, named by `what`: no title, no spot, a kind that is no item
## kind, an element altar that sells no cards.
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	if title == "":
		found.append("%s: an altar has no title." % what)
	if spots < 1:
		found.append("%s: the altar '%s' takes %d spots; at least 1." % [what, title, spots])
	for kind: StringName in kinds:
		if not ItemKinds.has(kind):
			found.append("%s: the altar '%s' sells '%s', which is none of the item kinds %s." % [what, title, kind, ItemKinds.kinds()])
	if first_kind != &"" and not (kinds.is_empty() or kinds.has(first_kind)):
		found.append("%s: the altar '%s' rolls its first spot among '%s' lines, which it does not sell." % [what, title, first_kind])
	if random_element and not kinds.is_empty() and not kinds.has(ItemKinds.CARD):
		found.append("%s: the altar '%s' rolls an element but sells no cards." % [what, title])
	return found
