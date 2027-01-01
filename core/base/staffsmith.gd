class_name Staffsmith
extends PlaceRows
## What the Staffsmith does to a staff on the hub's rack for Heartwood (docs/milestones/staffsmith.md): one file,
## `content/meta/staffsmith.tres`, with his prices and how often he draws what. He opens places for built-in cards, each
## for far more than the one before it and with no last one, draws another card for a place, and takes the last place out
## again. Each is a row of his place, done by the one place command (`place_act_requested`, its `arg` from `arg_of`).
##
## **The card is drawn by chance, and only once:** which one comes next follows from the staff itself and how many were
## drawn for it (`drawn`), so no reload and no other order of doing things changes it, and the wood remembers a place's
## card (`KeptStaff.wood`), so taking the place out and in again is no draw.

const PLACE: StringName = &"staffsmith"
## The dice's name (`Sim.chance`).
const DICE: StringName = &"staffsmith"
## Prices are whole fives.
const STEP: int = 5
## `arg_of`: the staff's peg in the low bits, the place above them.
const PEG_BITS: int = 8

const FIXED: String = "He won't touch this one"
const NO_PLACE: String = "There is no such place"
const NO_CARD: String = "He knows no card for it"

## What the first place costs, and how many times the one before it each next one does.
@export var first_price: int = 0
@export var steeper: float = 1.0
## What another card in a place costs, as a share of the place's own price.
@export_range(0.0, 1.0) var another_share: float = 0.0
## How often a card is drawn against another, by its tier (`LootTier`, common first).
@export var weights: PackedFloat64Array = PackedFloat64Array()
## The share of all carrier cards a card must do something on, by itself, to be drawn at all.
@export_range(0.0, 1.0) var fits_most: float = 0.5


func rows(registry: Object) -> Array[PlaceRow]:
	var made: Array[PlaceRow] = []
	for row: SmithRow in [OpenPlaceRow.new(), AnotherCardRow.new(), ClosePlaceRow.new()]:
		row.smith = self
		row.registry = registry
		row.order = made.size()
		made.append(row)
	return made


## The smith `registry` has (the first under `meta`); null for none.
static func of(registry: Object) -> Staffsmith:
	if registry != null:
		for found: Resource in registry.call(&"get_all", BlueprintTable.META_FOLDER):
			if found is Staffsmith:
				return found as Staffsmith
	return null


## What the `arg` of a place command says: the staff of peg `peg`, its place `at` (from 0).
static func arg_of(peg: int, at: int = 0) -> int:
	return peg | at << PEG_BITS


static func peg_in(arg: int) -> int:
	return arg & ((1 << PEG_BITS) - 1) if arg >= 0 else -1


static func place_in(arg: int) -> int:
	return arg >> PEG_BITS


## What a staff's place `at` (from 0) costs: no most, but past the most Heartwood there can be (`RunMeta.MAX_RUNEDUST`)
## it is one more than that.
func price_of(at: int) -> int:
	var price: float = float(first_price)
	for before in at:
		price *= steeper
		if price > RunMeta.MAX_RUNEDUST:
			return RunMeta.MAX_RUNEDUST + 1
	return _stepped(price)


## What another card in place `at` of `staff` costs: nothing where the game has lost the card that was there.
func another_price_of(staff: KeptStaff, at: int) -> int:
	return 0 if staff.numbers.built_in[at] == &"" else maxi(_stepped(price_of(at) * another_share), STEP)


static func _stepped(price: float) -> int:
	return roundi(price / STEP) * STEP


## The card drawn next for place `at` of `staff`, by what the save behind `meta` has unlocked; empty when there is none.
func drawn(staff: KeptStaff, at: int, meta: RunMeta, registry: Object) -> StringName:
	var cards: Array[SpellComponent] = cards_for(staff, at, meta, registry)
	var whole: float = 0.0
	for card: SpellComponent in cards:
		whole += weight_of(card)
	var left: float = Sim.seeded(staff.run_seed).chance(DICE, _key_of(staff), staff.rolls) * whole
	for card: SpellComponent in cards:
		left -= weight_of(card)
		if left < 0.0:
			return card.id
	return cards[-1].id if not cards.is_empty() else &""


## The cards that may come up for place `at` of `staff`, in id order: every modifier and infusion unlocked and worth its
## place (`fits`), but not the one in it now, nor a second of one that does no more twice (`ModifierBase.once`).
func cards_for(staff: KeptStaff, at: int, meta: RunMeta, registry: Object) -> Array[SpellComponent]:
	var out: Array[SpellComponent] = []
	for card: SpellComponent in cards_of(registry):
		if not ContentPool.is_unlocked(card.id, card.blueprint, meta):
			continue
		if at < staff.wood.size() and staff.wood[at] == card.id:
			continue
		if card is ModifierBase and ModifierBase.once((card as ModifierBase).behaviour) and staff.wood.has(card.id):
			continue
		out.append(card)
	return out


## Every card he may ever draw, in id order.
func cards_of(registry: Object) -> Array[SpellComponent]:
	var carriers: Array[CarrierCard] = []
	var found: Array[SpellComponent] = []
	for folder: StringName in ItemKinds.content_of(ItemKinds.CARD):
		for card: Resource in registry.call(&"get_all", folder):
			if card is CarrierCard:
				carriers.append(card)
			elif card is ModifierBase or card is ElementBase:
				found.append(card)
	found = found.filter(func(card: SpellComponent) -> bool: return weight_of(card) > 0.0 and fits(card, carriers))
	found.sort_custom(func(a: SpellComponent, b: SpellComponent) -> bool: return String(a.id) < String(b.id))
	return found


## Whether `card` does something, with no other card's help, on more than `fits_most` of `carriers`.
func fits(card: SpellComponent, carriers: Array[CarrierCard]) -> bool:
	var on: int = 0
	for carrier: CarrierCard in carriers:
		on += int(StaffCompiler.card_works(card, carrier.carrier, carrier))
	return on > carriers.size() * fits_most


func weight_of(card: SpellComponent) -> float:
	var tier: int = ContentPool.tier_of(card)
	return weights[tier] if tier < weights.size() else 0.0


## What tells `staff`'s dice from those of any other of its run.
static func _key_of(staff: KeptStaff) -> int:
	var found: StaffNumbers = staff.found_numbers()
	var told: Array = [String(staff.id), found.name, staff.twin]
	for field: StringName in StaffNumbers.FIELDS:
		told.append(found.value_of(field))
	return hash(told)


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if first_price < STEP or steeper <= 1.0:
		out.append("the places cost %d and %s times as much each" % [first_price, steeper])
	if weights.size() != LootTier.FABLED + 1:
		out.append("%d weights, not one a tier" % weights.size())
	return out
