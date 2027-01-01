class_name CopyBase
extends SpellComponent
## A copy card: it does nothing of its own and stands for other cards of its staff
## (docs/milestones/copy-cards.md). `WrittenRow` writes those out in its slot before the staff is read, so
## nothing else of the compiler, the runtime or a foe knows of copies. Like every card it is a `.tres` in its
## own folder, here under `content/spells/copies/`.
##
## Not the Copycat sigil's or the Favourite's copies (`SigilBase.copies`, `CopyRules`): those cast what
## somebody else cast.

## What it stands for.
enum What {
	## The card in the nearest filled slot to its left, whatever that is.
	CARD_BEFORE,
	## The staff's last spell: its last carrier, with the modifiers, elements and triggers between that and
	## the spell before it.
	LAST_SPELL,
}

@export var what: What = What.CARD_BEFORE
## How many levels higher than the card it copies its copy is (the top is `CardLevels.TOP`).
@export var copy_levels: int = 0


func kind() -> StringName:
	return &"copy"


func ranges() -> Dictionary:
	var limits: Dictionary = super()
	limits.merge({
		"what": Vector2(0, What.size() - 1),
		"copy_levels": Vector2(0, CardLevels.TOP - CardLevels.FIRST),
	})
	return limits
