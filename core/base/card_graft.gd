class_name CardGraft
extends Resource
## A card a relic adds to every cast that matches (docs/milestones/run-loop.md, "Relics": RL7a), or that a staff
## has built in (`StaffBase.built_in`, docs/milestones/kept-staffs.md, "Unique staffs"), or that a sigil on it adds
## (`SigilBase.grafts`), as if
## it stood in the staff, free of mana: on which carriers (`on_traits`, `on_carriers`, `where`), which
## card (`card`: a modifier or an infusion rides on that carrier; a trigger rides on it with a payload after it,
## `payload` and a copy of the carrier, `copy_shots`). The compiler reads a graft by the ordinary rules
## (`StaffCompiler`): it does what its card does on that carrier and is wasted where the card is
## (docs/CARRIERS.md). Each copy of its relic stacks (the owner, 2026-12-03): a modifier's is one more
## card (an echo one more echo), a trigger's one more generation (a split shot splits again), up to
## `SpellLimits.GRAFT_COPIES`; nothing else grafts onto what a graft added.
## Read-only content, shared like a card: a relic's list holds these (`RelicBase.grafts`).
##
## Splitting Seed's: on every projectile, `on_expire` with one copy of the carrier, smaller and split in
## two. Echoing Bell's: `echo` on every payload's carrier.

## The relic a built-in card names as its own (`CompiledSpell.graft_relics`): the staff itself. No relic may have it as id.
const BUILT_IN: StringName = &"built_in"

## Which casts a graft goes on.
enum Where {
	## Every carrier that matches, a cast's own and a payload's.
	EVERY,
	## Only the carriers a staff casts itself (no trigger's payload).
	CAST,
	## Only the carriers a trigger's payload fires.
	PAYLOAD,
}

## The carriers it goes on: those with every one of these tags (`CarrierTraits`, bit for bit in the
## order there: projectile, ray, object, ...; `tests/core/test_relic_grafts.gd` checks the names); 0:
## any carrier.
@export_flags("projectile", "ray", "object", "duration", "wave", "hit", "steerable", "guard", "movement", "travel", "attached", "repeating", "grants", "minion", "gate", "airborne", "well", "arc", "stays", "flies", "sky", "under", "shuts", "sways") var on_traits: int = 0
## Only these carriers (`Carrier.id`, a carrier card's `carrier`), as well as the tags; empty: any.
@export var on_carriers: Array[StringName] = []
## A cast's own carriers, a payload's, or both.
@export var where: Where = Where.EVERY
## The card it adds (a spell card's id): a modifier, an infusion, or a trigger with its payload below.
@export var card: StringName = &""
## A trigger's payload: these cards (ids, read as a staff's are), then the copy of the carrier.
@export var payload: Array[StringName] = []
## A trigger's payload's copy of the carrier it rides on: its shots (0: no copy). A copy with more than
## one shot fans them as a split does (`SpellLimits.SPLIT_SPREAD`).
@export_range(0, 8) var copy_shots: int = 0
## The copy's size and damage, as a share of the carrier card's own (its radius and its damage).
@export_range(0.1, 1.0) var copy_size: float = 1.0
## A trigger casts the very spell it rides on again, whole, with its cards and its triggers, this one too: each time it
## fires, so only for `on kill`, where every further cast takes a foe (`AGAIN_EVENTS`).
@export var again: bool = false

## The triggers that may cast their spell again: any other would never end.
const AGAIN_EVENTS: Array[StringName] = [&"on_kill"]


## The modifier or infusion `id` on every carrier: a card built into a staff.
static func every(id: StringName) -> CardGraft:
	var made := CardGraft.new()
	made.card = id
	return made


## True when it goes on a carrier with tags `traits` and id `carrier`, in a payload (`in_payload`) or not.
func fits(traits: int, carrier: StringName, in_payload: bool) -> bool:
	if (where == Where.CAST and in_payload) or (where == Where.PAYLOAD and not in_payload):
		return false
	if on_traits & traits != on_traits:
		return false
	return on_carriers.is_empty() or on_carriers.has(carrier)


## True when its card fires a payload (a trigger's graft).
func has_payload() -> bool:
	return again or copy_shots > 0 or not payload.is_empty()


## What is wrong with it, one line each, named by `what`: no card, an unknown card (`known`: a card id
## to its kind, `SpellComponent.kind`), a payload on a card that is no trigger, a trigger with nothing to
## fire, a payload card that is a trigger.
func problems(what: String, known: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if card == &"":
		found.append("%s: a graft adds no card; name one in its card." % what)
		return found
	var kind: StringName = known.get(card, &"")
	if kind == &"":
		found.append("%s: the graft's card '%s' is no spell card." % [what, card])
	elif kind == &"trigger" and not has_payload():
		found.append("%s: the graft's trigger '%s' fires nothing; give it a payload, a copy (copy_shots) or its spell again (again)." % [what, card])
	elif not [&"trigger", &"modifier", &"element"].has(kind):
		found.append("%s: the graft's card '%s' is a %s; a graft adds a modifier, an infusion or a trigger." % [what, card, kind])
	elif kind != &"trigger" and has_payload():
		found.append("%s: the graft's card '%s' is no trigger, so it fires no payload." % [what, card])
	if again and (not AGAIN_EVENTS.has(card) or copy_shots > 0 or not payload.is_empty()):
		found.append("%s: the graft's card '%s' casts its spell again: only %s may, and with no payload beside it." % [what, card, AGAIN_EVENTS])
	for id: StringName in payload:
		if not known.has(id):
			found.append("%s: the graft's payload card '%s' is no spell card." % [what, id])
		elif known[id] == &"trigger":
			found.append("%s: the graft's payload card '%s' is a trigger; a graft's payload holds none." % [what, id])
	return found
