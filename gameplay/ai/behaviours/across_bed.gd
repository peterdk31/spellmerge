extends AIBehaviour
## Shoot across a bed (docs/milestones/castle-gardens.md, "Enemies"): one whose profile looks for it
## (`AIProfile.seeks_beds`) walks to where the line from its hand to its target crosses floor that lends an
## element (`FloorLends`), so its plain shot arrives with that. On such a line it wants nothing here, and its
## fight goes on from there (`fight.gd`). It looks for so many seconds at most, then for as many it shoots
## from where it stands: beds all burnt, or a target that keeps stepping off the line, never leave it idle.
##
## Its memo is when it began to look (-INF: it does not), or, still to come, when it looks again (no place was any good); its pick, which of the places round its target.

## Its want while it walks there: above a ready shot.
const SEEK: float = 1.2
## The places it looks at: so many ways round its target, at these shares of its range band.
const WAYS: int = 16
const SHARES: PackedFloat32Array = [0.85, 0.5]
## Pixels nearer the place it already walks to counts as, so it does not turn between two alike.
const KEEP: float = 40.0
## Seconds until it looks again after no place was any good.
const AGAIN: float = 1.0

## Not state: scratch of `FloorLends.crossed`, one for every AI (they think one after another).
const DERIVED: Array[StringName] = [&"_shares", &"_numbers"]
static var _shares: PackedFloat64Array = PackedFloat64Array()
static var _numbers: PackedByteArray = PackedByteArray()


func name() -> String:
	return "across a bed"


func want(brain: AIBrain) -> float:
	var walked_to: int = brain.picks[index]
	brain.picks[index] = -1
	var most: float = brain.profile.seeks_beds
	if most <= 0.0 or brain.target == null or not _any_open(brain) or not _shoots(brain):
		return 0.0
	var target: Vector2 = _middle(brain.target)
	var hand: Vector2 = brain.actor.aim_pivot()
	if brain.line_clear and brain.distance <= brain.band_max and _crosses(brain, hand, target):
		brain.memo[index] = -INF
		return 0.0
	if brain.memo[index] > brain.clock:
		return 0.0
	if brain.memo[index] > -INF and brain.clock - brain.memo[index] > most:
		if brain.clock - brain.memo[index] < most * 2.0:
			return 0.0
		brain.memo[index] = -INF
	brain.picks[index] = _best(brain, target, walked_to)
	if brain.picks[index] < 0:
		brain.memo[index] = brain.clock + AGAIN
		return 0.0
	if brain.memo[index] == -INF:
		brain.memo[index] = brain.clock
	return SEEK


func act(brain: AIBrain) -> void:
	if brain.picks[index] < 0:
		return
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = _place(brain, brain.picks[index])


## The place nearest it whose line to `target` crosses a bed and is clear, -1 for none.
func _best(brain: AIBrain, target: Vector2, walked_to: int) -> int:
	var actor: Actor = brain.actor
	var best: int = -1
	var best_far: float = INF
	for at in WAYS * SHARES.size():
		var feet: Vector2 = _place(brain, at)
		var far: float = feet.distance_to(actor.place()) - (KEEP if at == walked_to else 0.0)
		# The cheap test first: a place farther than the best is not looked at.
		if far >= best_far or not _crosses(brain, feet + actor.hand_offset, target):
			continue
		if AISight.stand_clear(actor.projectiles, feet, actor.wall_radius(), actor.hovers_on()) and AISight.fire_clear(actor.projectiles, feet + actor.hand_offset, target):
			best = at
			best_far = far
	return best


## Where place `at` round the target is, for its feet.
static func _place(brain: AIBrain, at: int) -> Vector2:
	return Actor.place_of(brain.target) + DMath.rotated(Vector2.RIGHT, TAU * float(at % WAYS) / float(WAYS)) * brain.band_max * SHARES[at / WAYS]


## The element a plain shot of its takes on its way to its target now, &"" for none: the last bed's it crosses.
static func lent(brain: AIBrain) -> StringName:
	if brain.target == null or not is_instance_valid(brain.target):
		return &""
	var found: StringName = &""
	for floor_map in brain.floors():
		var many: int = floor_map.crossed(brain.actor.aim_pivot(), _middle(brain.target), _shares, _numbers)
		for at in many:
			if _numbers[at] != 0:
				found = floor_map.elements[_numbers[at] - 1]
	return found


static func _crosses(brain: AIBrain, from: Vector2, to: Vector2) -> bool:
	for floor_map in brain.floors():
		if floor_map.crossed(from, to, _shares, _numbers) > 0:
			return true
	return false


static func _any_open(brain: AIBrain) -> bool:
	for floor_map in brain.floors():
		if floor_map.open > 0:
			return true
	return false


## Whether some staff a fight may press shoots along its aim and hurts.
static func _shoots(brain: AIBrain) -> bool:
	for at in brain.staff_count:
		var sense: CastSense = brain.offered(at, StaffUses.FIGHT_BIT)
		if sense != null and not sense.empty and sense.reach > 0.0 and sense.harms():
			return true
	return false


static func _middle(body: Node2D) -> Vector2:
	return Actor.place_of(body) + ((body as Actor).body_offset if body is Actor else Vector2.ZERO)
