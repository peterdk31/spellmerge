class_name LodgerGifts
extends RefCounted
## What the lodger of the castle's cup gives (docs/milestones/wizards-castle.md, "Who lives in the cup"): each player
## their own small pick from the lodger's own table (`LodgerBase.gift`). Every roll is under purposes of its own, keyed
## by the seat and counted by the room alone, so nothing else of the run shifts by who came near when.

const PURPOSE: StringName = &"lodger_gift"
const CARD_PURPOSE: StringName = &"lodger_gift_card"
const TIER_PURPOSE: StringName = &"lodger_gift_tier"


## `offer` filled as seat `seat`'s gift in room `room`: `count` choices from `table` by `odds`.
static func roll(offer: RewardOffer, table: RewardTable, count: int, sim: Sim, seat: int, room: int, cards: RewardCards, odds: ChestOdds) -> void:
	RewardRoll.fill(offer, table, count, sim, seat, room, cards, PURPOSE, CARD_PURPOSE, [], odds)
