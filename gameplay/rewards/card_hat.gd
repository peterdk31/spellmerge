class_name CardHat
extends RefCounted
## The Magician's hat in his card trick (docs/milestones/magician.md, "A card in the hat"): who may give it a
## card now, and the board of six things that may come out for a card, each one in six (`TrickLook.Way`). A
## part of the Rewards area (gameplay/rewards/rewards.gd), which hears who may give (`card_hat_told`), checks
## and moves the cards; state like the area's (core/sim/README.md).
##
## **The board** (`board_of`) is the same each time it is asked for one seat, card and level in one room, so
## what a player is shown is what they may get. A card comes from the run's own pool (`RewardCards`), of the
## given one's rarity tier (`ContentPool.tier_of`) or the next. With no such card the picture is the card given,
## coming back. Of the highest tier the rarer card is another of its own; at the top level the card comes
## back twice in place of a level up.
##
## It reads no node and says nothing: the cards and the chance are handed in.

## Chance: which cards are on a board, and which of the six comes out.
const BOARD_PURPOSE: StringName = &"card_hat_board"
const WAY_PURPOSE: StringName = &"card_hat"
const SEATS: int = 4
## Why a card was refused (`card_give_refused`): not at the hat, its turn had or the hat shut; no such card in
## the bag.
const REFUSED_REACH: StringName = &"reach"
const REFUSED_NO_CARD: StringName = &"no_card"
## How many rolls a board takes, for one level of a card.
const ROLLS: int = 3

## The room the hat is in (-1: none), its zone's middle (world pixels), the seats that may give (a bit each)
## and how many cards it was given.
var room: int = -1
var middle: Vector2 = Vector2.ZERO
var seats: int = 0
var given: int = 0


func clear() -> void:
	room = -1
	middle = Vector2.ZERO
	seats = 0
	given = 0


## The hat of room `at_room` takes a card from the seats of `may_give` (a bit each); none: it is shut and
## forgotten.
func open(at_room: int, at_middle: Vector2, may_give: int) -> void:
	if may_give == 0:
		if at_room == room:
			clear()
		return
	if at_room != room:
		given = 0
	room = at_room
	middle = at_middle
	seats = may_give


## True when seat `seat`, its body's feet at `feet`, may give a card now.
func takes_from(seat: int, feet: Vector2) -> bool:
	return room >= 0 and seats & (1 << seat) != 0 and TrickLook.at_hat(feet, middle)


## What may come out for seat `seat`'s card `card` (of tier `tier`) at `level`, by `TrickLook.Way`: null for the
## rabbit's nothing.
func board_of(seat: int, card: StringName, tier: int, level: int, cards: RewardCards, sim: Sim) -> Array[ItemStack]:
	var same := PackedInt32Array()
	var rarer := PackedInt32Array()
	for at in cards.size():
		var its: int = ContentPool.tier_of(cards.cards[at])
		if its == tier and cards.ids[at] != card:
			same.append(at)
		elif its == tier + 1:
			rarer.append(at)
	var key: int = room * SEATS + seat
	var known: int = cards.ids.find(card)
	var base: int = ((known if known >= 0 else cards.size()) * CardLevels.TOP + level - CardLevels.FIRST) * ROLLS
	var own := ItemStack.card(card, 1, level)
	var other: ItemStack = _one_of(same, cards, level, sim, key, base)
	if other != null and same.size() > 1:
		# The second picture is another card than the first.
		same.remove_at(same.find(cards.ids.find(other.id)))
	var other_too: ItemStack = _one_of(same, cards, level, sim, key, base + 1)
	var better: ItemStack = _one_of(same if tier >= LootTier.FABLED else rarer, cards, level, sim, key, base + 2)
	var twice := ItemStack.card(card, 2, level)
	var out: Array[ItemStack] = []
	out.resize(TrickLook.WAYS)
	out[TrickLook.Way.OTHER] = other if other != null else own
	out[TrickLook.Way.OTHER_TOO] = other_too if other_too != null else own
	out[TrickLook.Way.RARER] = better if better != null else own
	out[TrickLook.Way.TWICE] = twice
	out[TrickLook.Way.LEVEL_UP] = ItemStack.card(card, 1, level + 1) if level < CardLevels.TOP else twice
	return out


## Which of the six comes out for seat `seat`'s card now.
func roll(seat: int, sim: Sim) -> int:
	return sim.chance_int(WAY_PURPOSE, room * SEATS + seat, given, TrickLook.WAYS)


static func _one_of(among: PackedInt32Array, cards: RewardCards, level: int, sim: Sim, key: int, counter: int) -> ItemStack:
	if among.is_empty():
		return null
	return ItemStack.card(cards.ids[among[sim.chance_int(BOARD_PURPOSE, key, counter, among.size())]], 1, level)
