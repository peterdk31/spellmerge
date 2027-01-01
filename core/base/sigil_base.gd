class_name SigilBase
extends ItemContent
## A sigil (docs/milestones/staff-language.md, L4; the owner, 2026-11-25): an item put on a whole
## staff, not a card in it, that makes the staff cast by itself while its condition holds, along its
## holder's aim, at the staff's own cooldown and mana (its holder may still press it). Kept in the
## sigils bag (`ItemKinds.SIGIL`) until put on one of its holder's staffs in the inventory menu
## (`ItemStack.sigils`, at most `MOST_A_STAFF`, no two the same), and taken off again freely. An
## enemy's staff entry may name some too (`StaffCards.sigils`). One folder each, `content/sigils/<id>/`,
## found by the registry under `sigils`. It has no use from the bag: its point is its staff.
##
## **A sigil that summons** (`when` SUMMONS, `summons()`; the owner, 2026-12-04): a kind of its own.
## While its staff is on a hand, its holder cannot cast that staff at all (`Caster.may_cast`); instead
## the staff calls its souls, one every `amount` seconds, up to MOST_SOULS of its own: pale ghosts of the staff
## that keep near the holder, fight by the enemies' AI on the holder's side and cast its cards at their own cooldown and mana. The
## Caster asks for each (`entity_spawn_requested` of kind SOUL, its tag the hand); gameplay/ai's
## Entities makes, steps and ends them (gameplay/ai/README.md, "Souls").
##
## **A sigil that copies** (`when` COPIES, `copies()`; the owner, 2026-12-24): a kind of its own too. Its
## staff's own cards do nothing while it is on; the staff casts the last spell the closest foe within
## `amount` pixels and in sight cast, as its holder's own (`Caster`, "A copied spell"). It casts nothing
## by itself: another sigil on the staff may make it.
##
## **A sigil that leaves its staff behind** (`when` LEAVES; kept staffs, KS12): as its holder's own dash,
## teleport, leap or burrow begins, from any staff, a ghost of its staff stays where the holder stood and
## casts the staff's next spell there once, along the holder's aim then, at the staff's own cooldown and
## mana (`Caster`, "Left behind"). It saves nothing up: a staff that is not ready casts nothing.
##
## **A sigil that shapes** (`when` SHAPES, `shapes()`; the owner, 2027-01-01: "everything that changes HOW a staff works
## is a sigil"): it changes every spell its staff makes, whoever casts it, and casts nothing by itself. It adds cards to
## each as a relic's grafts do (`grafts`), makes them hit harder for each empty slot
## (`empty_slot_damage`), or sends its strikes' edges flying (`edge`);
## `StaffShaping` hands that to the compiler.

## What a sigil may wait for, by name (docs/milestones/run-loop.md, "Sigils found, and new
## conditions"): `hurt`, its holder's health below `amount` of its most (0.5: below half); `close`, a
## foe's hit shape within `amount` pixels of its holder's body; `kill`, for `amount` seconds after its
## holder killed a foe; `still`, its holder has not moved for `amount` seconds; `move`, for `amount`
## seconds after a move its holder's spell made ended; `full`, its staff's pool full (`amount` unused);
## `drained`, its staff's pool below `amount` of its most; `beat`, once each `amount` seconds of its
## staff's own (since its last cast by itself, or since its sigils were put on or changed); `souls`
## (SUMMONS), never casts by itself: its staff calls a soul each `amount` seconds while it has fewer than
## MOST_SOULS out (above); `copy` (COPIES), never casts by itself: its staff casts the closest foe's last
## spell, a foe within `amount` pixels (above); `leave` (LEAVES), as its holder's own move begins, once, from
## where it began (`amount` unused; above); `shapes` (SHAPES), never casts by itself: what it does is in every
## spell of its staff (above; `amount` unused). A new condition is a name here, its amount's bounds in
## `AMOUNTS` and a line in `Caster.sigil_holds`, never a sigil's script.
const WHENS: Array[StringName] = [&"hurt", &"close", &"kill", &"still", &"move", &"full", &"drained", &"beat", &"souls", &"copy", &"leave", &"shapes"]
## The condition of a sigil that summons: its staff's souls cast it, its holder never does.
const SUMMONS: StringName = &"souls"
## The condition of a sigil that copies: its staff casts the closest foe's last spell, not its own cards.
const COPIES: StringName = &"copy"
## The condition of a sigil that leaves its staff behind: it casts once from where its holder's move began.
const LEAVES: StringName = &"leave"
## The moves it hears (`caster_move_requested`'s modes): those its holder makes, not what moves it (a
## pull, a swap, a recoil).
const LEAVING_MOVES: Array[StringName] = [&"dash", &"teleport", &"leap", &"burrow"]
## The condition of a sigil that shapes: it is in every spell its staff makes.
const SHAPES: StringName = &"shapes"
## The kind of entity a soul is (`entity_spawn_requested`, Entities).
const SOUL: StringName = &"soul"
## The most souls one staff that summons has out at once: each such staff calls its own, so two give
## up to eight (the owner, 2026-12-04, "4 per staff").
const MOST_SOULS: int = 4
## Each condition's amount: above its first number and at most its second, and what it is.
const AMOUNTS: Dictionary = {
	&"hurt": [0.0, 1.0, "a health share"],
	&"close": [0.0, 512.0, "pixels"],
	&"kill": [0.0, 10.0, "seconds"],
	&"still": [0.0, 10.0, "seconds"],
	&"move": [0.0, 10.0, "seconds"],
	&"full": [-INF, INF, "nothing"],
	&"drained": [0.0, 1.0, "a mana share"],
	&"beat": [0.05, 60.0, "seconds"],
	&"souls": [0.25, 60.0, "seconds between souls"],
	&"copy": [0.0, 512.0, "pixels"],
	&"leave": [-INF, INF, "nothing"],
	&"shapes": [-INF, INF, "nothing"],
}
## The most sigils one staff holds (the owner, 2026-11-25).
const MOST_A_STAFF: int = 3

## What it waits for (one of `WHENS`).
@export var when: StringName = &"hurt"
## Its condition's amount (`WHENS`): a share for `hurt` and `drained`, pixels for `close`, seconds for
## `kill`, `still`, `move` and `beat`, seconds between its souls for `souls`, how far off a foe it
## copies may be, in pixels, for `copy`; unused for `full`, `leave` and `shapes`.
@export var amount: float = 0.5
## Its rarity tier (`LootTier`: a sigil is uncommon or rare; docs/milestones/run-loop.md, "Rarity
## tiers"), what its look on the ground and in a chest shows.
@export_range(1, 2) var tier: int = 1
## Its words for the HUD and the builder, after "By itself" ("when hurt"); a sigil that summons, copies or shapes, its
## whole line ("Only its ghosts can cast it").
@export var words: String = ""
## A sigil that shapes: the cards it adds to every spell of its staff, free of mana and in no slot (`CardGraft`).
@export var grafts: Array[CardGraft] = []
## A sigil that shapes: how much more every spell of its staff deals for each of its slots with no card in it, as a
## share, beside the staff's own damage.
@export_range(0.0, 2.0, 0.01) var empty_slot_damage: float = 0.0
## A sigil that shapes: what every strike from the hand its staff makes sends flying ahead, null for nothing (`FlyingEdge`).
@export var edge: FlyingEdge = null


## Its words for the HUD and the builder: `words`, else "when " and its condition.
func shown_words() -> String:
	return words if words != "" else "when %s" % when


## True for a sigil that summons (SUMMONS): its staff's souls cast it, and its holder cannot.
func summons() -> bool:
	return when == SUMMONS


## True for a sigil that copies (COPIES): its staff casts the closest foe's last spell.
func copies() -> bool:
	return when == COPIES


## True for a sigil that shapes (SHAPES): it is in every spell its staff makes.
func shapes() -> bool:
	return when == SHAPES


## True for a sigil whose words are a whole line, not a condition after "By itself".
func says_own_line() -> bool:
	return summons() or copies() or shapes()


## What is wrong with it, one line each: its item's, a condition it does not know, an amount that
## means nothing, a tier no sigil has.
func problems() -> PackedStringArray:
	var found: PackedStringArray = super.problems()
	if not WHENS.has(when):
		found.append("The sigil '%s' waits for '%s', which is no condition (%s)." % [id, when, ", ".join(WHENS)])
	else:
		var bounds: Array = AMOUNTS[when]
		if not (amount > float(bounds[0]) and amount <= float(bounds[1])):
			found.append("The sigil '%s' waits for '%s' with %s %s; it must be above %s and at most %s." % [id, when, bounds[2], amount, bounds[0], bounds[1]])
	if shapes() == (grafts.is_empty() and empty_slot_damage <= 0.0 and edge == null):
		found.append("The sigil '%s' %s." % [id, "shapes its staff's spells and has no grafts, empty_slot_damage or edge: give it one" if shapes() else "has grafts, an empty_slot_damage or an edge, which only one that shapes may: make its when '%s'" % SHAPES])
	if edge != null:
		found.append_array(edge.problems("The sigil '%s'" % id))
	if tier < 1 or tier > 2:
		found.append("The sigil '%s' has tier %d; a sigil is uncommon (1) or rare (2)." % [id, tier])
	return found


## What is wrong with the cards it adds against the spell cards there are (`known`: a card id to its kind), one line each
## (`CardGraft.problems`; `Registry.validate_items`).
func graft_problems(known: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	for graft: CardGraft in grafts:
		found.append_array(graft.problems("The sigil '%s'" % id, known) if graft != null else PackedStringArray(["The sigil '%s': an empty graft." % id]))
	return found
