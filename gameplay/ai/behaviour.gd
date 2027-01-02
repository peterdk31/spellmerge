class_name AIBehaviour
extends RefCounted
## One thing an AI may want to do (docs/milestones/M2-enemy-ai.md, "Behaviours"): fight, dodge,
## keep its range... Each is one file in `gameplay/ai/behaviours/`, listed once in
## `behaviours.gd`. It holds no state: one copy serves every AI, and what it must remember per AI
## goes in the brain's `memo` and `picks` at its `index`, so nothing is allocated per step.
##
## The brain asks every behaviour `want` on its decision timer, keeps the highest (the running one
## gets a bonus, `AIProfile.commitment`) and calls its `act`, which writes the brain's plan:
## `plan_staff` (which staff to wind up and cast, -1 for none), `plan_move` and `plan_way` (how to
## walk), `plan_urgent` (dash that way if a staff's next cast moves the caster). It reads only
## what the brain perceived and what each staff casts next (`CastSense`), never a card. One that
## presses a staff says what for (`use`) and reads its staffs through `AIBrain.offered`, so a staff
## its enemy's data keeps for other uses is not its to press (gameplay/ai/README.md, "Uses").

## Made whole and never changed after (core/sim/README.md, "Made once"): one copy serves every
## AI, and a brain knows its running behaviour by which copy it is, so a snapshot keeps it as
## itself (core/sim/snapshot.gd), never a copy.
const FROZEN: bool = true

## Its place in the brain's list (set once by `AIBehaviours`), for `memo` and `picks`.
var index: int = -1
## The bit of its `use` (`StaffUses.bit`; set once by `AIBehaviours`): what it hands the brain to
## be offered a staff (`AIBrain.offered`). 0 for one that presses no staff.
var use_bit: int = 0


## The game's copies, by `index`: what another machine is told instead of a copy (`StateForm.copies_of`).
static func shared_copies() -> Array:
	return AIBehaviours.all()


## A short name, for the tests.
func name() -> String:
	return "behaviour"


## What it presses a staff for (`StaffUses`; `&""` for one that presses none): a staff whose data
## lists uses is offered to it only when they name this (`AIBrain.offered`).
func use() -> StringName:
	return &""


## How much it wants to act now: 0 for not at all; about 0.1 for a fallback, 1 for a clear chance.
## It may note a staff in `brain.picks[index]` for `act`.
func want(_brain: AIBrain) -> float:
	return 0.0


## Write the brain's plan (it starts empty: no staff, standing, not urgent).
func act(_brain: AIBrain) -> void:
	pass


## Whether the brain's next planned attack (`AttackPlan`) waits while this is its behaviour: it is on its way to where
## that attack is best made from. It must end by itself.
func holds_attack(_brain: AIBrain) -> bool:
	return false
