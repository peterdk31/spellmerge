extends AIBehaviour
## A staff's aimed cast reaches the target but a wall stands in the line (a room's or a Wall
## card's, or a prop's body, a pillar's: `AISight.fire_clear`): walk to where the shot is clear
## (`AISight.flank`, else round it, `AISight.detour`) rather than shoot the wall. Not shut in
## (a bell): there is no way round.


func name() -> String:
	return "flank"


func want(brain: AIBrain) -> float:
	if brain.target == null or brain.line_clear or brain.shut_in > 0.0:
		return 0.0
	for at in brain.staff_count:
		var sense: CastSense = brain.offered(at, StaffUses.FIGHT_BIT)
		if sense != null and sense.harms() and sense.reach > 0.0 and brain.reaches(sense):
			return 0.65
	return 0.0


func act(brain: AIBrain) -> void:
	brain.reposition()
