extends AIBehaviour
## Something that shuts a place in stands round it (a bell, `AIBrain.shut_in`) and its target is not in
## there with it: strike the wall from inside until it breaks, with the staff that is ready and strikes
## soonest again (its wind-up and its delay), whichever way it aims, as the wall is all round it. Never a
## blast that would catch itself in there, nor a cast that moves it, only leaves something on the floor or
## comes down on its target from above: those strike no wall. With none ready it stands and waits; with none that serves, the wall's
## own end lets it out.

const READY: float = 1.0
## More than `flank` and `chase` want: there is no way round.
const WAITING: float = 0.7


func name() -> String:
	return "break_out"


func use() -> StringName:
	return StaffUses.FIGHT


func want(brain: AIBrain) -> float:
	brain.picks[index] = -1
	if brain.shut_in <= 0.0 or brain.target == null or brain.line_clear:
		return 0.0
	var waiting: int = -1
	var soonest: float = INF
	for at in brain.staff_count:
		var sense: CastSense = brain.offered(at, use_bit)
		if not _strikes(brain, sense, at):
			continue
		if brain.ready[at] == 0:
			if waiting < 0:
				waiting = at
			continue
		var again: float = sense.wind_up + sense.delay
		if again < soonest:
			soonest = again
			brain.picks[index] = at
	if brain.picks[index] >= 0:
		return READY
	brain.picks[index] = waiting
	return WAITING if waiting >= 0 else 0.0


func act(brain: AIBrain) -> void:
	brain.plan_staff = brain.picks[index]


## True when a cast of `sense` from staff `at` strikes the wall round the brain's body.
static func _strikes(brain: AIBrain, sense: CastSense, at: int) -> bool:
	if sense == null or sense.empty or not sense.harms() or brain.holding[at] != 0 or sense.moves_caster:
		return false
	if sense.from_above or (sense.places and sense.reach <= 0.0):
		return false
	if sense.blast_on_caster or (sense.blast > 0.0 and brain.shut_in < sense.blast + AIBrain.BLAST_MARGIN):
		return false
	return maxf(sense.reach, sense.close_reach) >= brain.shut_in
