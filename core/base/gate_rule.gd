class_name GateRule
extends Resource
## One line of a biome's gate table (open-world OW4, docs/milestones/open-world.md, "A. Come back with
## the right build: gates"; `MapRules.gates`): which gate (`gate`), on which kinds of room (`kinds`),
## how often (`chance`) and against the other lines naming the same kind (`weight`). The generator
## (`BiomeGenerator`) places a gate before a room of one of `kinds` by this table, only where the
## gate's need is in the biome's loot (`MapRules.gate_needs`), and never before a room on the way to
## the boss (`MapRules.biome_problems` keeps gated kinds off it; `BiomeGenerator.rule_problems`
## checks every map). A sub-resource of `MapRules.gates`.
##
## **The gates** (build gates: passed by what a build holds; OW4 makes the existing ones gates by rule):
## - **`key`**, a key door (connected biomes CB11, decision 21): its need is a key (NEED_KEY), which
##   the run always drops (Flow's keys), so it is always in the run's loot.
## - **`rock`**, a cracked rock one element breaks (CB11, decision 22): its need is that element (an
##   element card's id), one the biome's reward tables give at least `MapRules.gate_need_least` cards
##   of. A secret room (`RoomKind.DOOR_SECRET`) is always behind one: its hidden way opens with it.
## - **`water`**, still water across the bridges into its room (OW5, docs/milestones/open-world.md,
##   "Still water"; Flow's `WaterGates`): its need is frost (NEED_FROST, `element_needed`), which the
##   biome's reward tables must give at least `MapRules.gate_need_least` cards of. Passed once any of
##   its water freezes (its Y map mark goes); the water comes back as the ice melts.
## - **`vines`**, thorn vines across the way into its room (OW5b; Flow's `BuildGates`): fire burns them
##   away (NEED_FIRE), and they stay burnt.
## - **`block`**, a heavy block in a gap of rubble across the way (OW5b): a push (NEED_PUSH: a card
##   that shoves, `card_meets`) slides it a cell along the way; passed once the gap is clear.
## - **`dark`**, a dark way (OW5b): never a wall, but drawn only once lit; a fire or lightning shot
##   (NEED_LIGHT) passing over one of its lamps lights it, and the lamps stay lit.
## - **`hole`**, a hole across the way at the mouth of the room it leads from (OW5b): crossed by a card
##   that crosses holes (NEED_HOLES: a carrier that moves its caster or opens a way, `card_meets`);
##   passed once anyone stands in its room.
## Puzzle gates are a later step (OW6): each one more of GATES, with its need and the behaviour it
## names, never a change to the generator.

## A key door (`RoomKind` kinds no longer say it: it is a gate by rule).
const GATE_KEY: StringName = &"key"
## A cracked rock one element breaks (a secret room's, and any room's the table puts it before).
const GATE_ROCK: StringName = &"rock"
## Still water across its bridges, frozen to pass (OW5).
const GATE_WATER: StringName = &"water"
## Thorn vines fire burns away (OW5b).
const GATE_VINES: StringName = &"vines"
## A heavy block a push slides out of its gap (OW5b).
const GATE_BLOCK: StringName = &"block"
## A dark way its lamps light (OW5b).
const GATE_DARK: StringName = &"dark"
## A hole crossed by a card that crosses holes (OW5b).
const GATE_HOLE: StringName = &"hole"
## Every gate the game knows.
const GATES: Array[StringName] = [GATE_KEY, GATE_ROCK, GATE_WATER, GATE_VINES, GATE_BLOCK, GATE_DARK, GATE_HOLE]
## The gates laid as a band across the way (Flow's `BuildGates`; water's is `WaterGates`').
const BAND_GATES: Array[StringName] = [GATE_VINES, GATE_BLOCK, GATE_DARK, GATE_HOLE]
## A key door's need (`BiomeMap.room_needs`): a key, any key.
const NEED_KEY: StringName = &"key"
## A water gate's need: the frost element's card (its ice is what crosses it).
const NEED_FROST: StringName = &"frost"
## The vines' need: the fire element's card.
const NEED_FIRE: StringName = &"fire"
## The dark way's need: a light, met by any of LIGHT_ELEMENTS' cards.
const NEED_LIGHT: StringName = &"light"
## The block's need: a card that shoves (PUSH_BEHAVIOURS, or a carrier whose knockback is PUSH_LEAST
## or more).
const NEED_PUSH: StringName = &"push"
## The hole's need: a card that crosses holes (a carrier of one of HOLE_TRAITS).
const NEED_HOLES: StringName = &"holes"
## The elements whose shots light a dark way's lamps.
const LIGHT_ELEMENTS: Array[StringName] = [&"fire", &"lightning"]
## The modifiers' behaviours that shove (`ModifierBase.behaviour_id`): any spell with one pushes a
## heavy block, as does one whose hit's knockback is PUSH_LEAST or more (Spells' `floor_shoved`).
const PUSH_BEHAVIOURS: Array[StringName] = [&"blast", &"recoil", &"pull", &"heavy"]
## The knockback a carrier's hit must have to shove on its own (a slam's, a leap's).
const PUSH_LEAST: float = 200.0
## A carrier with any of these tags crosses holes (`CarrierTraits`): a move of its caster (a dash, a
## teleport, a leap: every move but a body's own walk crosses holes, `Mover`) or a way through the
## world (a portal). No tag of its own: the tags it already has say it.
const HOLE_TRAITS: int = CarrierTraits.MOVEMENT | CarrierTraits.GATE
## The most a line's weight may be (the editor's range).
const MOST_WEIGHT: float = 100.0

## The gate (one of GATES).
@export var gate: StringName = GATE_KEY
## The kinds of room (`RoomKind` ids) it stands before.
@export var kinds: Array[StringName] = []
## The chance of a room of one of `kinds` standing behind it, once it is the line rolled for that
## room (1: always; the crypt's treasure and secret rooms, the owner's answer F: every treasure room and
## secret chest behind a gate).
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
## How often it is the line rolled for a room against the other lines naming its kind (above 0).
@export_range(0.01, 100.0, 0.01) var weight: float = 1.0


## A line of `of_gate` before rooms of `of_kinds`, by `of_chance`.
static func make(of_gate: StringName, of_kinds: Array[StringName], of_chance: float = 1.0, of_weight: float = 1.0) -> GateRule:
	var rule := GateRule.new()
	rule.gate = of_gate
	rule.kinds = of_kinds.duplicate()
	rule.chance = of_chance
	rule.weight = of_weight
	return rule


## A copy of its own, its `kinds` too (`MapRules.copied`).
func copied() -> GateRule:
	var made: GateRule = duplicate(false)
	made.kinds = kinds.duplicate()
	return made


## True when its gate's need is an element (a rock, water, vines), so the biome's loot must give that
## element.
static func needs_element(of_gate: StringName) -> bool:
	return of_gate == GATE_ROCK or of_gate == GATE_WATER or of_gate == GATE_VINES


## The one element a gate of `of_gate` needs (water: frost; vines: fire), or empty when any element
## the loot gives may be its need (a rock) or its need is no element.
static func element_needed(of_gate: StringName) -> StringName:
	if of_gate == GATE_WATER:
		return NEED_FROST
	return NEED_FIRE if of_gate == GATE_VINES else &""


## The one need a gate of `of_gate` always has (a key door's key, water's frost, the vines' fire, the
## dark's light, the block's push, the hole's crossing), or empty for a rock (its element is rolled
## among those the loot gives) and an unknown gate.
static func fixed_need(of_gate: StringName) -> StringName:
	match of_gate:
		GATE_KEY:
			return NEED_KEY
		GATE_DARK:
			return NEED_LIGHT
		GATE_BLOCK:
			return NEED_PUSH
		GATE_HOLE:
			return NEED_HOLES
	return element_needed(of_gate)


## True when the card `card` meets the need `need`: an element's need by that element's card alone,
## the light by any of LIGHT_ELEMENTS', the push by a modifier of PUSH_BEHAVIOURS or a carrier whose
## knockback is PUSH_LEAST or more, the holes by a carrier with any of HOLE_TRAITS. A key is no card.
static func card_meets(need: StringName, card: SpellComponent) -> bool:
	if card == null or need == &"" or need == NEED_KEY:
		return false
	match need:
		NEED_LIGHT:
			return card is ElementBase and LIGHT_ELEMENTS.has(card.id)
		NEED_PUSH:
			if card is ModifierBase:
				return PUSH_BEHAVIOURS.has((card as ModifierBase).behaviour_id)
			return card is CarrierCard and (card as CarrierCard).knockback >= PUSH_LEAST
		NEED_HOLES:
			var carrier := card as CarrierCard
			return carrier != null and Carriers.exists(carrier.carrier) and (Carriers.of(carrier.carrier).traits() & HOLE_TRAITS) != 0
	return card is ElementBase and card.id == need


## What is wrong with the line, one line each (empty when it is fine): a gate the game does not know,
## no kinds or a kind not in `known` (the room kinds there are), a chance outside 0 to 1, a weight of 0
## or less.
func problems(known: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	if not GATES.has(gate):
		found.append("Gate rule '%s': no such gate; one of %s." % [gate, GATES])
	if kinds.is_empty():
		found.append("Gate rule '%s': it names no kind of room to stand before." % gate)
	for kind: StringName in kinds:
		if not known.has(kind):
			found.append("Gate rule '%s': kind '%s' is no room kind." % [gate, kind])
	if not (chance >= 0.0 and chance <= 1.0):
		found.append("Gate rule '%s': its chance is %s; 0 to 1." % [gate, chance])
	if not (weight > 0.0) or weight > MOST_WEIGHT:
		found.append("Gate rule '%s': its weight is %s; above 0, %s at most." % [gate, weight, MOST_WEIGHT])
	return found
