extends AIBehaviour
## Cast at the target: of the staffs whose next cast hurts and reaches it now (along a clear line
## for an aimed one; round itself for one that is not; round where it would land for a jump that
## strikes there, `AIBrain.lands_on`; never a blast that would catch itself), the
## one that is ready and deals most. With one in reach that is not ready yet it stands and waits,
## so a telegraph only ever shows a cast that comes. A profile that presses on
## (`AIProfile.press_on`) wants an aimed cast beyond its band and close in too, as a person keeps
## firing while walking in; the executor walks it toward the target where an enemy stands.
## A cast that pulls foes in (`CastSense.pulls`, a black hole) is cast into a crowd: it is worth
## PULL_ALONE as much at a lone target, and PULL_CROWD more for each other foe within its pull of the
## target (`AIBrain.foes_round`), up to PULL_CROWD_MOST of them
## (docs/milestones/black-hole-carrier.md, BH6).
## A cast that places a wall (`CastSense.place_walls`) raised from range across the line to
## the target (`AIBrain.places_on`) is cover more than a hit: worth COVER_WORTH as much, so it goes up
## while its harder hitting staffs rest (gameplay/ai/README.md, "Placing").
## A cast that turns its target into a sheep (`CastSense.turns`) goes before any that only hurts, but not at one
## that is a sheep already.

## Its want with a cast ready, plus a little for the damage it deals.
const READY: float = 0.8
const WAITING: float = 0.4
## Pixels clear of its own blast a target must stand (the brain's, which skips by it too).
const BLAST_MARGIN: float = AIBrain.BLAST_MARGIN
## A pulling cast's worth at a lone target, and what each other foe in its pull adds (at most so many).
const PULL_ALONE: float = 0.5
const PULL_CROWD: float = 0.5
const PULL_CROWD_MOST: int = 3
## A wall raised from range between it and the target, against a cast that hits.
const COVER_WORTH: float = 0.6

## What a cast that turns its target (`CastSense.turns`, a Polymorph) is worth over its damage, and against one
## that is turned already.
const TURNS_WORTH: float = 0.4
const TURNED_WORTH: float = 0.4


func name() -> String:
	return "fight"


func use() -> StringName:
	return StaffUses.FIGHT


func want(brain: AIBrain) -> float:
	brain.picks[index] = -1
	if brain.target == null:
		return 0.0
	var best: float = 0.0
	var waiting: int = -1
	var press_on: float = brain.profile.press_on
	var near: float = brain.band_min * (1.0 - press_on)
	for at in brain.staff_count:
		var sense: CastSense = brain.offered(at, use_bit)
		if not brain.can_fire(sense, at, BLAST_MARGIN):
			continue
		if brain.ready[at] == 0:
			if waiting < 0:
				waiting = at
			continue
		var value: float = READY + minf(sense.damage, 30.0) / 100.0 + (0.05 if sense.status else 0.0)
		if sense.reach > 0.0 and brain.band_max > 0.0 and brain.distance > brain.band_max:
			# In reach but beyond its band: it would rather walk in first (pressing on, fire too).
			value *= 0.25 + 0.75 * press_on
		elif sense.reach > 0.0 and near > 0.0 and brain.distance < near:
			# Too close for an aimed cast to be its best: a cautious one steps back first.
			value *= 0.4 + 0.6 * brain.distance / near
		if sense.pulls:
			value *= crowd_worth(brain, sense)
		if brain.places_cover(sense):
			value *= COVER_WORTH
		if sense.turns:
			value = turning_worth(value, brain.target as Actor)
		if value > best:
			best = value
			brain.picks[index] = at
	if brain.picks[index] >= 0:
		return (best + brain.spread_bonus()) * brain.team_beat()
	if waiting >= 0 and brain.distance >= near:
		# Waiting in its range band; too close, it would rather step back first.
		brain.picks[index] = waiting
		return WAITING
	return 0.0


func act(brain: AIBrain) -> void:
	brain.plan_staff = brain.picks[index]
	# A jump is pressed for its landing's strike: only while that still reaches (`AIBrain.lands_on`).
	brain.plan_strike = true


## What a pulling cast (`sense.pulls`) is worth at the brain's target against one that does not: PULL_ALONE
## with no other foe within its pull of the target, PULL_ALONE plus PULL_CROWD for each (at most
## PULL_CROWD_MOST).
static func crowd_worth(brain: AIBrain, sense: CastSense) -> float:
	var others: int = brain.foes_round(Actor.place_of(brain.target), sense.pull_reach) - 1
	return PULL_ALONE + PULL_CROWD * float(clampi(others, 0, PULL_CROWD_MOST))


## What a cast that turns its target is worth at `it`, worth `value` by its harm: more than any that only hurts
## (READY and at most 0.35), or less than any, at one that is turned already.
static func turning_worth(value: float, it: Actor) -> float:
	return value * TURNED_WORTH if it != null and it.is_polymorphed() else value + TURNS_WORTH
