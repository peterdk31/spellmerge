extends AIBehaviour
## Stand among its friends before it casts (docs/milestones/crypt-enemies.md: one that trades places with whom it hits
## puts them where it stood): one whose profile asks for it (`AIProfile.stands_among`) goes beside a teammate, out of that one's
## own line of fire, with a clear shot at its target: right beside it, or, by one that stands farther off than its own
## cast reaches, before it, as far back as it can cast from. Where it stands well already it stays, and its attacks go on from
## there. On its way there its next planned attack waits (`holds_attack`), for `stands_among` seconds at most; then for
## as many it fights from where it stands. With no friend to stand by it wants nothing: it fights on as any other.
##
## The friends are the ones on its team's board (`TeamBoard`), at most MATES of them, the nearest; nobody is looked for,
## and the lines of fire it keeps out of are theirs, each to whom that one is after. Its memo is when it set out
## (-INF: it has not); its pick, which place it walks to (THERE: it stands in one; -1: none).

## Its want on its way, above a ready shot, and there: above keeping its range, below a ready shot. (A dodge comes
## before its way there only for one quick to dodge, `AIProfile.dodge` near 1: one that looks for its place is easier to hit.)
const SEEK: float = 1.2
const STAY: float = 0.75
## Its pick while it stands well.
const THERE: int = -2
## Its friends it looks at, and the places by each: on either side of that one's line to the target.
const MATES: int = 4
const SIDES: int = 2
## Pixels between its body and its friend's as it stands by it, and how much farther off still counts as by it.
const GAP: float = 8.0
const SLACK: float = 20.0
## How much farther before a friend that stands out of its own reach still counts as by it.
const BEFORE: float = 50.0
## Pixels to spare either side of a line of fire.
const SPARE: float = 3.0
## Pixels nearer the place it already walks to counts as, so it does not turn between two alike.
const KEEP: float = 30.0
## The share of its reach it counts on, and of its range band's near end it keeps off its target.
const REACH: float = 0.95
const NEAR: float = 0.75

## Not state: scratch of one `want` (the friends it looks at, the nearest first: who, how far off, where, where it
## shoots, how wide),
## the same for every AI, which think one after another.
const DERIVED: Array[StringName] = [&"_who", &"_far", &"_at", &"_aims", &"_wide"]
static var _who: PackedInt32Array = PackedInt32Array()
static var _far: PackedFloat32Array = PackedFloat32Array()
static var _at: PackedVector2Array = PackedVector2Array()
static var _aims: PackedVector2Array = PackedVector2Array()
static var _wide: PackedFloat32Array = PackedFloat32Array()


func name() -> String:
	return "stand among"


func want(brain: AIBrain) -> float:
	var walked_to: int = brain.picks[index]
	brain.picks[index] = -1
	var most: float = brain.profile.stands_among
	if most <= 0.0 or brain.target == null or brain.board == null:
		return 0.0
	var count: int = _find_mates(brain)
	if count == 0:
		brain.memo[index] = -INF
		return 0.0
	if _is_good(brain, brain.actor.place(), count, true):
		brain.memo[index] = -INF
		brain.picks[index] = THERE
		return STAY
	if brain.memo[index] > -INF and brain.clock - brain.memo[index] > most:
		if brain.clock - brain.memo[index] < most * 2.0:
			return 0.0
		brain.memo[index] = -INF
	brain.picks[index] = _best(brain, count, walked_to)
	if brain.picks[index] < 0:
		# (Nowhere to go: it fights meanwhile, and that is no time spent looking.)
		brain.memo[index] = -INF
		return 0.0
	if brain.memo[index] == -INF:
		brain.memo[index] = brain.clock
	return SEEK


func act(brain: AIBrain) -> void:
	if brain.picks[index] < 0:
		# (There: it stands.)
		return
	@warning_ignore("integer_division")
	var mate: Actor = brain.actor.actors.node_of(brain.picks[index] / SIDES) as Actor
	if mate == null:
		return
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = _beside(brain, mate.place(), _radius(mate), brain.picks[index] % SIDES)


func holds_attack(brain: AIBrain) -> bool:
	# (Its patience is counted here too: a decision may be long in coming.)
	return brain.picks[index] >= 0 and brain.clock - brain.memo[index] <= brain.profile.stands_among


## Fills the scratch with the MATES nearest teammates on the board it may stand by; returns how many.
static func _find_mates(brain: AIBrain) -> int:
	_who.resize(MATES)
	_far.resize(MATES)
	_at.resize(MATES)
	_aims.resize(MATES)
	_wide.resize(MATES)
	var actor: Actor = brain.actor
	var team: int = actor.team()
	var count: int = 0
	for slot in TeamBoard.PLACES:
		var who: int = brain.board.mate(team, slot)
		if who < 0 or who == actor.id or actor.actors.team_of(who) != team:
			continue
		var mate: Actor = actor.actors.node_of(who) as Actor
		if mate == null or mate.room != actor.room or not AIBrain.can_target(mate) or _seeks_too(mate):
			continue
		var far: float = actor.place().distance_squared_to(mate.place())
		var n: int = count
		while n > 0 and far < _far[n - 1]:
			n -= 1
		if n >= MATES:
			continue
		count = mini(count + 1, MATES)
		for later in range(count - 1, n, -1):
			_who[later] = _who[later - 1]
			_far[later] = _far[later - 1]
			_at[later] = _at[later - 1]
			_aims[later] = _aims[later - 1]
			_wide[later] = _wide[later - 1]
		_who[n] = who
		_far[n] = far
		_at[n] = mate.place()
		_aims[n] = _aim_of(mate, brain.target)
		_wide[n] = _radius(mate)
	return count


## Where `mate` shoots: at whom it is after, else, with no mind of its own or nobody yet, at `target`.
static func _aim_of(mate: Actor, target: Node2D) -> Vector2:
	var other: AIBrain = AIAttackPlans.brain_of(mate)
	return Actor.place_of(other.target if other != null and is_instance_valid(other.target) else target)


## Whether `mate` looks for friends to stand by itself: two such would walk after each other.
static func _seeks_too(mate: Actor) -> bool:
	var other: AIBrain = AIAttackPlans.brain_of(mate)
	return other != null and other.profile != null and other.profile.stands_among > 0.0


## The nearest good place beside a friend, as its pick (the friend's id and the side), -1 for none.
static func _best(brain: AIBrain, count: int, walked_to: int) -> int:
	var best: int = -1
	var best_far: float = INF
	for n in count:
		for side in SIDES:
			var pick: int = _who[n] * SIDES + side
			var spot: Vector2 = _beside(brain, _at[n], _wide[n], side)
			var far: float = spot.distance_to(brain.actor.place()) - (KEEP if pick == walked_to else 0.0)
			# The cheap test first: a place farther than the best is not looked at.
			if far < best_far and _is_good(brain, spot, count, false):
				best = pick
				best_far = far
	return best


## The place beside a friend at `mate`, `wide` round, on the side `side` of its line to the target, drawn in toward
## the target to where its cast reaches.
static func _beside(brain: AIBrain, mate: Vector2, wide: float, side: int) -> Vector2:
	var target: Vector2 = Actor.place_of(brain.target)
	var across: Vector2 = mate.direction_to(target).orthogonal()
	var spot: Vector2 = mate + across * (wide + _radius(brain.actor) + GAP) * (1.0 if side == 0 else -1.0)
	# (A little inside it, or its last steps there would be for nothing.)
	return target + (spot - target).limit_length(_reach(brain) - GAP)


## Whether `spot` is a good place to cast from: beside a friend, its target in its reach and not too near, in no
## friend's line of fire, with no friend and no wall in its own. `here`: it stands there, so its body fits.
static func _is_good(brain: AIBrain, spot: Vector2, count: int, here: bool) -> bool:
	var actor: Actor = brain.actor
	var target: Vector2 = Actor.place_of(brain.target)
	var off: float = spot.distance_to(target)
	var reach: float = _reach(brain)
	if off < brain.band_min * NEAR or off > reach:
		return false
	var own: float = _radius(actor)
	var by_one: bool = false
	for n in count:
		var near: float = _wide[n] + own + GAP + SLACK
		if off > reach - GAP - SLACK and _at[n].distance_to(target) > reach:
			# It stands as far back as it can, before one farther off.
			near += BEFORE
		by_one = by_one or spot.distance_squared_to(_at[n]) <= near * near
		if _crosses(spot, own + SPARE, _at[n], _aims[n]) or _crosses(_at[n], _wide[n] + SPARE, spot, target):
			return false
	if not by_one:
		return false
	if here:
		return brain.line_clear
	return AISight.stand_clear(actor.projectiles, spot, actor.wall_radius(), actor.hovers_on()) and AISight.fire_clear(actor.projectiles, spot + actor.body_offset, target + _middle(brain.target))


## Whether a circle `radius` round `at` lies across the line from `from` to `to`.
static func _crosses(at: Vector2, radius: float, from: Vector2, to: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(at, from, to).distance_squared_to(at) < radius * radius


## How far off its target may be for it to cast: its planned attacks' reach, else its range band's.
static func _reach(brain: AIBrain) -> float:
	var planned: float = brain.profile.attack_reach()
	return planned * REACH if planned > 0.0 else brain.band_max


static func _radius(body: Actor) -> float:
	return body.hurtbox.outer_radius() if body.hurtbox != null else body.wall_radius()


static func _middle(body: Node2D) -> Vector2:
	return (body as Actor).body_offset if body is Actor else Vector2.ZERO
