extends RefCounted
## Made-up cards for the radial builder's tests and screenshots: any number of them, so a ring
## of 0, 1, 2 or hundreds of cards can be checked long before the game has that many. Each card
## is a real card class (carrier, modifier, infusion, trigger, multicast) with plain numbers and
## a real icon, behind a stand-in registry that `Spells` reads like the real one.
##
##     const FakeCards := preload("res://tests/support/fake_cards.gd")
##     var registry: Node = FakeCards.registry(300)       # card_000 .. card_299, kinds in turn
##     spells.registry = registry
##     FakeCards.announce_bag(events, 0, FakeCards.ids(300))

## The kinds in the order the cards take them: card 0 a carrier, card 1 a modifier, and so on.
const KINDS: Array[StringName] = [&"carrier", &"modifier", &"element", &"trigger", &"multicast", &"copy"]
const ICONS: Array[Texture2D] = [
	preload("res://content/spells/carriers/bolt/icon.svg"),
	preload("res://content/spells/modifiers/plus_two/icon.svg"),
	preload("res://content/spells/elements/fire/icon.svg"),
	preload("res://content/spells/triggers/on_hit/icon.svg"),
	preload("res://content/spells/multicasts/double/icon.svg"),
	preload("res://content/spells/copies/likewise/icon.svg"),
]


## A registry stand-in with the question `Spells` asks.
class FakeRegistry:
	extends Node
	var items: Dictionary = {}

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return items.get(id)


## The id of made-up card number `at`.
static func id(at: int) -> StringName:
	return StringName("card_%03d" % at)


## The ids of the first `count` made-up cards, in order.
static func ids(count: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for at in count:
		out.append(id(at))
	return out


## A registry holding `count` made-up cards; with `kind` set every card is of that kind,
## otherwise the kinds take turns (KINDS).
static func registry(count: int, kind: StringName = &"") -> FakeRegistry:
	var made := FakeRegistry.new()
	for at in count:
		var card_kind: StringName = kind if kind != &"" else KINDS[at % KINDS.size()]
		var card: SpellComponent = _card(card_kind, at)
		card.id = id(at)
		card.display_name = "Card %d" % (at + 1)
		card.icon = ICONS[KINDS.find(card_kind)]
		made.items[card.id] = card
	return made


static func _card(kind: StringName, at: int) -> SpellComponent:
	match kind:
		&"carrier":
			var carrier_card := CarrierCard.new()
			carrier_card.base_damage = 1 + at % 9
			carrier_card.mana_cost = 2.0 + float(at % 7)
			carrier_card.wind_down = 0.25
			carrier_card.speed = 200.0
			return carrier_card
		&"modifier":
			var modifier := ModifierBase.new()
			modifier.damage_mult = 1.25
			modifier.mana_mult = 1.5
			return modifier
		&"element":
			var element := ElementBase.new()
			element.status_id = &"burn"
			element.status_duration = 2.0
			return element
		&"trigger":
			var trigger := TriggerBase.new()
			trigger.event = TriggerBase.Event.HIT
			return trigger
		&"copy":
			return CopyBase.new()
	var multicast := MulticastBase.new()
	multicast.extra_draws = 1
	return multicast


## Announce `ids` as `player`'s card bag (`bag_changed`, items I3): one entry a copy, so an id
## listed twice is counted twice; no limit.
static func announce_bag(events: EventBus, player: int, ids: Array[StringName]) -> void:
	var order: Array[StringName] = []
	var counts := PackedInt32Array()
	for card_id in ids:
		var at: int = order.find(card_id)
		if at < 0:
			order.append(card_id)
			counts.append(1)
		else:
			counts[at] += 1
	events.emit_signal(&"bag_changed", player, ItemKinds.bag_of(ItemKinds.CARD), order, counts, -1, PackedInt32Array())


## Announce `player`'s card bag as stacks (`bag_changed`): `ids` with `counts` copies each, at `levels`
## (beside `ids`; run loop RL6a: one card at two levels is two stacks); no limit.
static func announce_stacks(events: EventBus, player: int, ids: Array[StringName], counts: PackedInt32Array, levels: PackedInt32Array) -> void:
	events.emit_signal(&"bag_changed", player, ItemKinds.bag_of(ItemKinds.CARD), ids, counts, -1, levels)


## Announce `plans` as `player`'s staffs on its four hands, as the player does (items I3): staff
## number `at` on hand `at`, an empty plan an empty hand (`owned_staff_changed`, `hands_changed`).
static func announce_staffs(events: EventBus, player: int, plans: Array[Dictionary]) -> void:
	var hands := PackedInt32Array()
	for at in plans.size():
		events.emit_signal(&"owned_staff_changed", player, at, plans[at])
		hands.append(at if not plans[at].is_empty() else -1)
	events.emit_signal(&"hands_changed", player, hands)
