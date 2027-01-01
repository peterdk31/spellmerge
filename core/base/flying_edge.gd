class_name FlyingEdge
extends Resource
## What a strike from the hand sends flying ahead (the sigil Flying Edge, `SigilBase.edge`; docs/milestones/kept-staffs.md,
## KS12): a real shot of the staff's spell, as wide as the strike, with its infusions, triggers and every shot card that
## did nothing on the strike. Which of these a strike throws, and what of its cards goes along, is `StrikeEdge`'s
## (core/spells/strike_edge.gd); their `id`, name, damage and a shot's size come from the strike. Read-only content.

## The edge of a strike.
@export var shot: CarrierCard = null
## The edge of a burst of cuts (a wizard's Katana): one for the whole burst.
@export var crossed: CarrierCard = null
## The edge of a whole turn (a Scythe): a ring out from where the turn ended.
@export var ring: CarrierCard = null
## What it deals, as a share of all its strike deals one body.
@export_range(0.05, 2.0, 0.05) var share: float = 0.5


## What is wrong with it, one line each, named by `what`.
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	for name: StringName in [&"shot", &"crossed", &"ring"]:
		var card: CarrierCard = get(name) as CarrierCard
		if card == null:
			found.append("%s: its edge has no `%s` card." % [what, name])
		elif card.speed <= 0.0 or card.lifetime <= 0.0:
			found.append("%s: its edge's `%s` needs a speed and a lifetime above 0." % [what, name])
	return found
