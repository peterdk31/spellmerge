extends RefCounted
## WORK BRANCH ONLY: `today`: the hammer as it was in a wizard's hands; anything else: the card as it is.
static var CARD: CarrierCard = load("res://content/spells/carriers/hammer/hammer.tres")


static var MOVE: CarrierCard = CARD.wizard_move


static func use(name: String) -> void:
	CARD.wizard_move = MOVE
	if name == "today":
		var was: CarrierCard = CARD.duplicate() as CarrierCard
		was.wizard_move = null
		was.wizard_stagger = 3.0
		CARD.wizard_move = was
