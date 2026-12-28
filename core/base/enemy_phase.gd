class_name EnemyPhase
extends Resource
## One phase of a boss (docs/milestones/M2-enemy-ai.md, "The enemy's data"): when it starts, and
## what it changes. The `Phases` component (gameplay/actor) runs them in order: the first whose
## condition holds starts, once.

## What a phase says of what its body carries before it that stops shots (gameplay/actor `FrontGuard`): as it was,
## open, shut, or gone (it stops nothing, and being shut costs nothing), from this phase on until a later one says
## otherwise.
enum Front { KEEP, OPEN, SHUT, GONE }

## Starts when health falls to this fraction of the most (0: not by health).
@export_range(0.0, 1.0) var health_below: float = 0.0
## Seconds the body's health waits at `health_below` (0: it does not), from the phase's first attack on: hits land and
## take nothing under it, and the next phase waits too. Its health never falls past the mark before the phase starts,
## so however hard a hit is, no phase that waits is skipped. The boss bar shows it.
@export_range(0.0, 60.0) var health_waits: float = 0.0
## Starts this many seconds after the body appeared (0: not by time).
@export var after_seconds: float = 0.0
## Starts when a partner of the body falls (`EnemyBase.partners`): the one left takes up its staff.
@export var partner_falls: bool = false
## As it starts, the body is healed to this share of its most health if it has less (0: not healed).
@export_range(0.0, 1.0) var heals_to: float = 0.0
## Its staffs (1-4; empty: keep the ones it has).
@export var staffs: Array[StaffCards] = []
## How it plays (null: keep).
@export var profile: AIProfile = null
## Its stats from this phase on (boss plan OB7; null: keep the last).
@export var stats: ActorStats = null
## The adds it brings (boss plan OB13, `EnemyAdds`): a burst as it starts, then waves while it
## lasts, asked of Flow by the body's `Phases` (`adds_requested`).
@export var adds: Array[EnemyAdds] = []
## The room's props it sets, each entry a kind, a state, an order and a time (`PhaseProps`).
@export var props: Array[PhaseProps] = []
## The waves of its room from this phase on, in place of the room's own, one after another in turn, the first as it
## starts (`RoomTide`; empty: as they were). Only in a room that has a tide.
@export var tides: Array[RoomTide] = []
## The parts of its room's floor that give way from this phase on (null: none). Only in the room they were made for.
@export var breaks: FloorBreak = null
## What the body carries before it from this phase on.
@export var front: Front = Front.KEEP
## How many charges it has as the phase starts, for a body the storm charges (gameplay/actor `SkyCall`; below 0: as
## it was).
@export_range(-1, 8) var charges: int = -1
## The intensity of the body's music from this phase on (boss plan OB15, `MusicTrack`: how many of
## its layers play, or which entry or mix): 0, one more than the phase before (the body starts at 1).
@export_range(0, 4) var intensity: int = 0
## How it looks (null: keep).
@export var look: PhaseLook = null
## Seconds it stands, protected, while it changes (0: at once).
@export var transition: float = 1.0
## The moment (content/cues) as its transition ends (none: nothing).
@export var done_cue: StringName = &""
## The most seconds its adds that hold it (`EnemyAdds.holds`) keep it unhurt (0: until they fell):
## then they crumble by themselves and it is free, with no daze.
@export var held_most: float = 0.0
## Seconds it is dazed as the last of its adds that daze it falls (`EnemyAdds.dazes`), and what each
## hit takes from it meanwhile, in shares of its damage (1.5: half as much again). The stagger meter's
## own daze is not changed. The next phase waits for the end of a hold and of this daze.
@export var daze_seconds: float = 0.0
@export var daze_takes: float = 1.0
## The moments (content/cues) as one of the adds that hold it falls, and as the last that daze it does and
## the daze begins (none: only what any fall and any daze shows).
@export var holder_falls_cue: StringName = &""
@export var daze_cue: StringName = &""
## It clears the air as it starts: every live spell of the body ends quietly (shots, beams, totems, a
## cast winding up or still leaving) and the adds of its earlier phases crumble.
@export var clears_air: bool = false
## It throws off a daze as it starts, its stagger meter emptied with it (`Combat.undaze`), so the change is seen.
@export var ends_daze: bool = false
## The body bursts into its adds (a mini boss shattering into smaller ones): its adds are called as
## its `transition` ends, not as it starts, and the body then crumbles (its death told as any other,
## its parts flying apart), so the fight goes on with what it burst into. An entry that `stays`
## outlives it; one that does not would crumble with it. The last phase only, and no waves
## (`EnemyBase.problems`). Flow stands the pieces and crumbles the body (`burst_requested`); when
## none can stand (a body Flow did not stand, no room up) the body lives on and never bursts. Its
## death at the burst is a plain crumble (`burst_sound`); its payoff (its coins, its death's stop and
## sound) comes as the last of its pieces falls (`burst_paid`).
@export var bursts: bool = false
## The sound the body's burst crumbles with (`&""`: the plain enemy death's): its death at the burst
## is a plain one, and its own `death_sound` waits for the last of its pieces.
@export var burst_sound: StringName = &""


## True when it bursts into adds that outlive the body.
func bursts_into_any() -> bool:
	for entry: EnemyAdds in adds:
		if entry != null and entry.stays and entry.count + entry.per_player > 0:
			return true
	return false


## How many staffs every add that circles the body has to play its attacks with (`AttackPlan.by_circle`):
## its entries' own (`EnemyAdds.staffs`), the fewest of several; 0 with none.
func circle_staffs() -> int:
	var fewest: int = -1
	for entry: EnemyAdds in adds:
		if entry != null and entry.circles() and (fewest < 0 or entry.staffs.size() < fewest):
			fewest = entry.staffs.size()
	return maxi(fewest, 0)


## What is wrong with its hold and its daze, one line each (empty when they are fine).
func hold_problems() -> PackedStringArray:
	var found := PackedStringArray()
	var holds: bool = false
	var dazes: bool = false
	for entry: EnemyAdds in adds:
		holds = holds or (entry != null and entry.holds)
		dazes = dazes or (entry != null and entry.dazes)
	if not is_finite(held_most) or held_most < 0.0:
		found.append("held_most is %s; 0 (no limit) or more seconds." % held_most)
	elif held_most > 0.0 and not holds:
		found.append("held_most, but none of its adds holds it.")
	if not is_finite(daze_seconds) or daze_seconds < 0.0:
		found.append("daze_seconds is %s; 0 or more." % daze_seconds)
	elif (daze_seconds > 0.0) != dazes:
		found.append("a daze takes both daze_seconds and an adds entry that dazes.")
	if not is_finite(daze_takes) or daze_takes < 1.0:
		found.append("daze_takes is %s; 1 (a hit's own damage) or more." % daze_takes)
	elif daze_takes > 1.0 and not (daze_seconds > 0.0):
		found.append("daze_takes with no daze_seconds.")
	if (holder_falls_cue != &"" and not holds) or (daze_cue != &"" and not dazes):
		found.append("a cue of its holders' falls or of its daze, but no adds entry that holds or dazes it.")
	if bursts and (holds or dazes):
		found.append("it bursts, so its adds neither hold nor daze it.")
	return found


## What is wrong with the wait of its health, one line each.
func wait_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not is_finite(health_waits) or health_waits < 0.0:
		found.append("health_waits is %s; 0 or more seconds." % health_waits)
	elif health_waits > 0.0 and not (health_below > 0.0):
		found.append("health_waits, but no health_below to wait at.")
	return found


## True when the phase has a condition to start by.
func has_condition() -> bool:
	return health_below > 0.0 or after_seconds > 0.0 or partner_falls
