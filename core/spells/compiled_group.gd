class_name CompiledGroup
extends RefCounted
## One group read from a staff (docs/milestones/M2-staffs.md, "Reading a staff"): the
## carriers that leave together, as compiled spells, and how they leave. A cast is one group;
## a trigger's payload is another. Read-only data
## made by `StaffCompiler`; nothing outside `core/spells/` and the builder view reads it.

## Made whole by the staff compiler and never changed after: the state walk hashes it once
## (core/sim/README.md).
const FROZEN: bool = true
## Worked out from the rest (core/sim/README.md).
const DERIVED: Array[StringName] = [&"fire_cost", &"fire_cost_for"]

## The carriers of the group, in slot order.
var spells: Array[CompiledSpell] = []
## How often the group fires (burst cards multiply it), `repeat_interval` seconds apart.
var repeats: int = 1
## The multicast cards read into the group, in slot order (for its name).
var multicast_ids: Array[StringName] = []
## Their slots, in the same order (for the builder's tree).
var multicast_slots: PackedInt32Array = PackedInt32Array()
var repeat_interval: float = 0.0
## Seconds the group winds up before it leaves: its carriers' `wind_up` added up (docs/milestones/
## cast-timing.md). A cast adds its staff's; a payload's winds up where its trigger fired.
var wind_up: float = 0.0
## Its wind-up's looks in turn (`CarrierCard.wind_look`, played by gameplay/feel on the staff tip;
## `cast_winding`'s `look_cards` and `look_seconds`; the owner, 2026-12-04: "each card's in turn"):
## for each of its carriers in staff order, its card's id where the card names a wind-up look (else
## `&""`: its share shows nothing), and its own share of the wind-up (its `wind_up`, seconds).
var wind_look_cards: Array[StringName] = []
var wind_look_seconds: PackedFloat32Array = PackedFloat32Array()
## The shots one firing counts for (`SpellLaunches._shots_of`, which fills it in once) at the pacing
## `fire_cost_for`; 0 for not worked out.
var fire_cost: int = 0
var fire_cost_for: int = 0


## The damage of its spells together, a hit of each: how heavy a cast looks as it leaves (a player's
## staff kicks back by it).
func whole_damage() -> float:
	var out: float = 0.0
	for spell: CompiledSpell in spells:
		out += spell.damage
	return out


func is_empty() -> bool:
	return spells.is_empty()


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state on the wire").
static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
	return StateForm.many_problem(state, [&"repeats"])
