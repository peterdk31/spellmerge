extends "res://gameplay/rewards/rewards.gd"
## The Rewards area with one what-if of the build-steering bench in it (build_variants.gd, `works`): a chest's and an
## altar's cards lean toward those that work with what the party holds. The game's own weights, each times
## `1 + works_lean x share`: for a modifier or multicast, the share of the party's carriers it does something for (the
## compiler's word: nothing wasted); for a carrier, the share of the party's modifiers that do something for it.
## At 0 it is the area itself.

var works_lean: float = 0.0
## The compiler that says what works, and a staff to compile on.
var builder: StaffBuilder = null
var bench: ItemStack = null
## By "modifier carrier": whether the two work together.
var _works: Dictionary[String, bool] = {}


func _chest_odds(cards: RewardCards, purpose: StringName, room: int = -1, richer: int = 0) -> ChestOdds:
	var odds: ChestOdds = super(cards, purpose, room, richer)
	odds.lean = _leaned(odds.lean, cards)
	return odds


func _shop_lean() -> PackedFloat64Array:
	return _leaned(super(), _cards())


func _leaned(weights: PackedFloat64Array, cards: RewardCards) -> PackedFloat64Array:
	if works_lean <= 0.0:
		return weights
	var carriers: Array[StringName] = []
	var modifiers: Array[StringName] = []
	for card: StringName in _party_cards():
		if cards.kind_of(card) == &"carrier":
			carriers.append(card)
		elif _is_modifier(cards.kind_of(card)):
			modifiers.append(card)
	for at in weights.size():
		var id: StringName = cards.ids[at]
		var share: float = 0.0
		if _is_modifier(cards.kind_of(id)):
			share = _share(carriers, func(carrier: StringName) -> bool: return works(id, carrier))
		elif cards.kind_of(id) == &"carrier":
			share = _share(modifiers, func(modifier: StringName) -> bool: return works(modifier, id))
		weights[at] *= 1.0 + works_lean * share
	return weights


## Whether `modifier` does something for `carrier`.
func works(modifier: StringName, carrier: StringName) -> bool:
	var key: String = "%s %s" % [modifier, carrier]
	if not _works.has(key):
		_works[key] = builder.compiled([modifier, carrier] as Array[StringName], bench).wasted.is_empty()
	return _works[key]


static func _is_modifier(kind: StringName) -> bool:
	return kind == &"modifier" or kind == &"multicast" or kind == &"copy"


static func _share(among: Array[StringName], holds: Callable) -> float:
	return float(among.filter(holds).size()) / float(maxi(among.size(), 1))
