extends AIBehaviour
## A body that does not walk gets about by the moves its staffs cast (the owner, 2026-12-01: "The
## small hops should be used as movement to get into position. It should not walk by itself."). For
## a body with a Mover of speed 0 and a staff that moves it (`AIBrain.hops`) only; one that walks
## keeps walking, and closes in with a move as before (`close_in.gd`).
##
## Where it does not stand where it wants to, it presses a ready staff whose next cast moves it, to
## land there. With a range band (the profile's, from its staffs that do not move it) that is the
## middle of the band, and it hops when it is outside the band, as a walker walks (`position.gd`).
## With no band it is where the staff it gets into position for would hurt, and it hops when
## nothing it casts would hurt its target from here (`AIBrain.can_hurt`; else a fight casts or
## waits): as far from the target as that jump is long (its landing then strikes it), or inside the
## reach of one that homes or strikes along its way.
## Which staff is which is its data's to say (`StaffCards.uses`: `fight` on the strike, `hop` on
## the staff to get about by; the brain offers each behaviour only its staffs, `AIBrain.offered`).
## With no lists, the strike is the move that costs most mana (`AIBrain.strike_staff`), the only
## one of its moves a fight presses; the hop is another staff's move, so the strike's mana is
## kept, and only a body whose one move is that staff hops with it. A move's length is fixed, so the hop is turned off the line to the
## target as far as lands it at that distance (to the brain's side first, the other where a wall,
## a hole or a hazard that would hurt it is in the way: `AIBrain.move_clear`; where only hazards
## stop it, turned farther, `AROUND`), and it hops only when that brings it GAIN nearer the distance it wants.
## Its memo is the turn it found, for `act`.

## Its want: above a walk's, below a fight with a cast ready.
const HOP: float = 0.6
## Pixels nearer the distance it wants a hop must bring it.
const GAIN: float = 16.0
## How much farther off the line it turns a hop, in turn, when a hazard that would hurt it is all
## that stops it (the owner, 2026-12-12: its moves keep out of hazards); a hop that brings it no
## GAIN nearer is still not taken.
const AROUND: Array[float] = [0.0, PI * 0.25, PI * 0.5]
## A fight's margin clear of its own blast (`fight.gd`).
const BLAST_MARGIN: float = 8.0


func name() -> String:
	return "hop"


func use() -> StringName:
	return StaffUses.HOP


func want(brain: AIBrain) -> float:
	brain.picks[index] = -1
	if brain.target == null or not brain.hops():
		return 0.0
	if brain.band_max > 0.0:
		if brain.distance <= brain.band_max and brain.distance >= brain.band_min * (1.0 - brain.profile.press_on):
			return 0.0
	elif brain.can_hurt(BLAST_MARGIN):
		return 0.0
	var attack: int = brain.strike_staff
	var wanted: float = _wanted(brain, attack)
	var off_now: float = absf(brain.distance - wanted)
	var best_off: float = off_now - GAIN
	var movers: int = 0
	for at in brain.staff_count:
		if _moves(brain.offered(at, use_bit)):
			movers += 1
	var grid: RoomGrid = brain.actor.projectiles.grid() if brain.actor.projectiles != null else null
	var goal: Vector2 = Actor.place_of(brain.target)
	var from: Vector2 = brain.actor.place()
	for at in brain.staff_count:
		var sense: CastSense = brain.offered(at, use_bit)
		if not _moves(sense) or brain.ready[at] == 0 or brain.holding[at] != 0:
			continue
		if at == attack and movers > 1 and brain.uses[at] == 0:
			# With no word from its data, the strike's staff is kept for its strike.
			continue
		var turn: float = _turn(brain.distance, sense.land_reach if sense.lands else sense.move_reach, wanted)
		# Off the line by more (`AROUND`) only where a hazard is all that stopped its hops.
		for extra: float in AROUND:
			var stopped: bool = false
			var clear: bool = false
			var turned: float = turn + extra
			for way in 2:
				var side: float = 1.0 - 2.0 * way
				var end: Vector2 = brain.landing(sense, turned * side * brain.hop_side())
				if grid != null and grid.is_hole(end):
					# Never over a hole.
					continue
				if not brain.move_clear(sense, from, end):
					# Nor into or through a hazard that would hurt it.
					stopped = true
					continue
				clear = true
				var off: float = absf(end.distance_to(goal) - wanted)
				if off < best_off:
					best_off = off
					brain.picks[index] = at
					brain.memo[index] = turned * side * brain.hop_side()
				if turned == 0.0:
					break
			if clear or not stopped:
				break
	return HOP if brain.picks[index] >= 0 else 0.0


func act(brain: AIBrain) -> void:
	brain.plan_staff = brain.picks[index]
	brain.plan_hop = true
	brain.plan_turn = brain.memo[index]


## True for a cast to hop with: it moves its caster a set way (not one that homes: that goes to a
## target, not where it is sent).
func _moves(sense: CastSense) -> bool:
	return sense != null and not sense.empty and sense.moves_caster and not sense.homing and sense.move_reach > 0.0


## How far from its target it wants to stand (pixels): the middle of its range band; with none, by
## the staff `attack` (0 with none: on its target, which it hurts by touch).
func _wanted(brain: AIBrain, attack: int) -> float:
	if brain.band_max > 0.0:
		return (brain.band_min + brain.band_max) * 0.5
	if attack < 0:
		return 0.0
	var sense: CastSense = brain.senses[attack]
	if sense.lands and sense.home_reach <= 0.0:
		return sense.land_reach
	# Inside its reach, as far in as the profile's band is (`AIBrain._read_staffs`).
	return AIBrain.strike_far(sense) * (0.95 - 0.35 * brain.profile.aggression)


## How far off the line to a target `far` away (radians) a move `length` long lands `wanted` from
## it, or as near that as it gets (0: straight at it; PI: straight away).
func _turn(far: float, length: float, wanted: float) -> float:
	if far < 1.0 or length <= 0.0:
		return 0.0
	var reach: float = clampf(wanted, absf(far - length), far + length)
	return DMath.acos(clampf((far * far + length * length - reach * reach) / (2.0 * far * length), -1.0, 1.0))
