class_name SpellComponent
extends Resource
## One spell card (M2): a carrier card (carrier), an element (infusion), a modifier, a trigger, a
## multicast or a copy. Since the staffs rework (docs/milestones/M2-staffs.md) cards are placed in a
## staff in any order and read left to right. A card is a `.tres` on one of the six
## subclasses, in its own folder under `content/spells/<kind>s/` (`copies/`).
##
## Components are shared, read-only data: the spell runtime (`core/spells`, M2 part 5)
## compiles them into per-player spells. Only `content/spells/`, `core/base/` and
## `core/spells/` read these fields; players and bots never do.
##
## Each subclass lists the allowed range of its numbers in `ranges()`, and
## `range_problems()` reports what is outside them, so the content validator (M2 part 9)
## and a contributor's agent get the same answer.

## Unique name of the component across all kinds, also its folder name; the
## registry finds it by this under `spells`.
@export var id: StringName = &""
## Name shown in the builder, for example "Frost". Original names only.
@export var display_name: String = ""
## The one line the builder shows when a player points at the card: at most 90 characters
## (`StoryValidator.MAX_DESCRIPTION_CHARS`), saying truthfully what it does and nothing else
## (docs/STORY.md, "What a card says"). A card without one only warns (the builder shows nothing).
@export var description: String = ""
## A rough measure of the card's power (1-4). There is no complexity budget since the staffs
## rework; the validator still keeps it in range, and it may come back as a price.
@export var complexity: int = 1
## Whether a foe's staff that copies (`SigilBase.copies` with `StaffBase.copies_at_most`, a boss's) may cast this card
## out of a spell it copied: no for one that only makes sense in its own wizard's hand (it heals, guards, stands in the
## way, moves its caster out of the world, waits for a second press). Every card says (`tests/core/test_copy_rules.gd`).
@export_enum("unsaid", "yes", "no") var foes_copy: int = 0
## Whether an elite's rolled staff may hold this card (`RewardCards.for_elites`).
@export var elites_roll: bool = true
## Its rarity tier when set by hand (`LootTier`: 0 common to 4 fabled; -1, the default: from its
## complexity, `LootTier.of_card`). Fabled comes only from here (docs/milestones/run-loop.md,
## "Rarity tiers"). Read through `Spells.component_tier`.
@export_range(-1, 4) var rarity: int = -1
## The themes it belongs to (`&"fire"`, `&"melee"`): what a reward line of a theme gives
## (`RewardEntry.theme`, a chamber run's themed chests, content/rewards). A card may have several or
## none. Read only by reward tables, never by the spell runtime.
@export var themes: Array[StringName] = []
## Its icon, 16 by 16 world units: at 2x detail a 32 by 32 `icon@2x.svg` (ArtDetail; ART2).
@export var icon: Texture2D
## Its icon at 1x (16 by 16 art pixels, `icon.svg`), for the HUD's small cells until the HUD is
## redrawn at 2x (`IconDetail.fitting`); null when it has none.
@export var icon_small: Texture2D
## What its level improves (run loop RL6c, `CardLevel`: a number, how, and the amount at level 2 and
## 3); empty: its kind's row (`CardLevels.rules_of`). A level never changes what a card does, only how
## much.
@export var levels: Array[CardLevel] = []
## How it is unlocked when it is not in the core set (meta progression, `BlueprintRule`: its blueprint
## and price, or a deed); null, the default: in the core set, unlocked on every save. Read only by the
## run's pool and the meta's checks, never by the spell runtime.
@export var blueprint: BlueprintRule = null

## `foes_copy` of a card a foe may copy.
const FOES_COPY_YES: int = 1

## The smallest and largest allowed complexity of one component.
const COMPLEXITY_MIN: int = 1
const COMPLEXITY_MAX: int = 4
## The allowed range of `rarity`: unset (-1) or a tier (`LootTier.COMMON` to `LootTier.FABLED`).
const RARITY_MIN: int = -1
const RARITY_MAX: int = 4


## The kind of card: &"carrier", &"element", &"modifier", &"trigger", &"multicast" or &"copy". The
## builder uses it to filter the bag by slot.
func kind() -> StringName:
	return &""


## Meta content (`MetaContent`) when it has a blueprint rule: owned whole, it is built (rank 1) and its
## blueprint found (`BlueprintRule.top_rank`, `meta_sets`). In the core set (no rule): none.
func meta_id() -> StringName:
	return id if blueprint != null else &""


func top_rank() -> int:
	return BlueprintRule.top_rank()


func meta_sets() -> Array[StringName]:
	return BlueprintRule.meta_sets()


## The allowed range of each number field, as {field name: Vector2(min, max)}, both ends
## included. Subclasses add their own fields to the base ones.
func ranges() -> Dictionary:
	return {"complexity": Vector2(COMPLEXITY_MIN, COMPLEXITY_MAX), "rarity": Vector2(RARITY_MIN, RARITY_MAX)}


## One line per field whose value is outside ranges(), as "field: value is outside
## [min, max]". Empty when every number is in range.
func range_problems() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var limits: Dictionary = ranges()
	for field: String in limits:
		var bounds: Vector2 = limits[field]
		var value: float = float(get(field))
		if value < bounds.x or value > bounds.y:
			problems.append("%s: %s is outside [%s, %s]" % [field, str(get(field)), str(bounds.x), str(bounds.y)])
	return problems
