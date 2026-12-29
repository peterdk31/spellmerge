class_name BodyPose
extends RefCounted
## What a body is doing, for its look (boss plan OB8, docs/milestones/boss-old-broom.md, "Poses and
## layered bodies"): its pose, read from states the game already has, and how it moves, which the
## parts of a layered body (`BodyPart`) are drawn by. Any look may keep one and step it last in its
## step (`CreatureLook` does, for every enemy and boss): the look tells it what only the look knows
## (whether its AI telegraphs, stands through a phase change, was just hurt), and it reads the rest
## off the body.
##
## The poses, the first that holds winning (`choose`):
##
## | Pose | When |
## | --- | --- |
## | TRANSITION | a boss stands through a phase change (its AI's TRANSITION) |
## | WALL | its own move (a dash, `Mover.is_dashing`) met a wall: the body went less than WALL_SHARE of the way its move would have taken it, once each time it is held up (a move grinding along a wall hits it once); held WALL_TIME |
## | HURT | a hit landed on it within the look's hurt time |
## | WINDUP | its AI winds up a cast it telegraphs |
## | MOVE | its own move carries it (a dash; not a pull or a push done to it) |
## | CAST | its cast's staff animation plays (`Spells.poses()`, a swing's half turn) |
## | IDLE | anything else |
##
## How it moves: `going` (its speed as a share of the look's full speed, eased), `drive` (where the
## parts lean and trail to, a spring that follows the way it goes as a share of full speed, so a
## body that brakes swings back past upright before it settles; winding up it rears back from its
## aim, casting it leans into it), the swish's and the sway's turns, and the wall hit's way and how
## much of it is left. A pose is read from state alone (the body's place, velocity, moves, aim, its
## AI's state and the hits it heard), so it is the same on every machine; all of it is drawn only,
## and nothing in the game reads it.
##
## Nothing here allocates.

const ActorsScript := preload("res://core/actors/actors.gd")

enum Pose { IDLE, WINDUP, MOVE, WALL, HURT, CAST, TRANSITION }

## The drive's spring: how hard it pulls toward where the body goes, and how much it is damped
## (below critical, about 0.55 of it, so a stop swings back once).
const SPRING: float = 90.0
const DAMPING: float = 10.0
## Winding up it rears back from its aim by this share; casting it leans into it by this one.
const REAR: float = 0.7
const LUNGE: float = 0.5
## How fast `going` follows the body's speed (shares a second).
const GOING_RATE: float = 5.0
## A wall hit: its own move, at least WALL_MIN_SPEED px/s, went less than WALL_SHARE of the way; the
## pose and the parts' squash and shudder last WALL_TIME seconds.
const WALL_MIN_SPEED: float = 40.0
const WALL_SHARE: float = 0.5
const WALL_TIME: float = 0.4

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The pose now.
var pose: Pose = Pose.IDLE
## The parts' lean and trail: a share of full speed along the way it goes (may overshoot).
var drive: Vector2 = Vector2.ZERO
## The body's speed as a share of full speed, eased (0-1).
var going: float = 0.0
## Seconds of the swish's turn (it runs while the body goes, as fast as it goes) and of the look's
## own clock (the sway and the shudder).
var swish_time: float = 0.0
var time: float = 0.0
## The wall hit: seconds left of it, and the way the body went into the wall.
var wall_left: float = 0.0
var wall_dir: Vector2 = Vector2.RIGHT

## How far its wind-up is (0 to 1; 0 while it winds up nothing), told by the look.
var progress: float = 0.0
## A living staff's whole-body motion, which its loose parts follow (`StaffPart`; null: it has none).
var motion: StaffMotion = null
## How it lies in wait, falls and whips up (`Ambush`; null: it never has).
var lying: LyingPose = null
## Whose pose it is (an actor id), and how it puts a light out with its cap (`Snuffing`): the stage, how far through that
## it is and where the flame is (the world).
var actor_id: int = ActorsScript.NONE
var snuff_stage: int = Snuffing.Stage.NONE
var snuff_share: float = 0.0
var snuff_at: Vector2 = Vector2.ZERO
## Whether no light shines in its room (told of a body that puts them out).
var dark: bool = false
## Struck a moment ago, whatever pose it shows (a steady body winds up through its hits).
var hurting: bool = false
## How much of its health is left (0 to 1; 1 for a body with none).
var whole: float = 1.0
## The way it aims (for a body whose eyes follow it).
var aim: Vector2 = Vector2.DOWN
## How dazed it is, eased (0 to 1: a full stagger meter's daze, gameplay/combat/README.md), and
## whether a live beam of its own is out.
var daze: float = 0.0
var beaming: bool = false
## How far it has faded away, as its fade says and eased no further (0 here, 1 gone; `BodyView.fade_shown`).
## The body is drawn coming apart already (gameplay/feel/fade_look.gd), but for a body of light, which does so itself.
var faded: float = 0.0
## How far up what it carries before it is (0 to 1; `FrontGuard.up`).
var guard: float = 1.0
## How far shut that is (0 to 1; `FrontGuard.shut`).
var shut: float = 0.0
## Whether it is put aside for a cast, how much of its own health is left, and how far a new one has come up since it
## broke (0 broken, 1 there; `FrontGuard.aside`, `whole`, `risen`).
var guard_aside: bool = false
var guard_whole: float = 1.0
var guard_risen: float = 1.0
## How many charges it holds (a weathercock's raised feathers, `VaneBody`; 0: none, or it holds none).
var charges: int = 0
## The cards of the spell it copied last (`BodyView.copied`), for `PinnedCards`.
var copied: Array[StringName] = []
## Where the body stands it took it from (INF: not known).
var copied_from: Vector2 = Vector2.INF
## How many shots it has stopped so far, and where the last was (the world; `FrontGuard.stops`).
var drummed: int = 0
var drum_at: Vector2 = Vector2.ZERO
## How it comes in or is buried, and how many seconds into that it is (`GroundPassage`; null: it stands).
var passage: GroundPassage = null
var into: float = 0.0
## How far under the ground it is of itself (0 to 1; `BurrowMove`).
var under: float = 0.0
## The floor's line under it (the world's y), for what comes up out of the ground.
var floor_y: float = 0.0
## What its parts wear while the floor's line cuts them (`floor_cut`; null: none was cut yet).
var _floor_cut: ShaderMaterial = null
## What its gesture has it do now (`BodyGesture`, `gesture`): tipped (degrees), lifted and quivering (px).
var tipped: float = 0.0
## The point of the body it is tipped round (px from its feet; `BodyGesture.points_round`).
var tips_round: Vector2 = Vector2.ZERO
## How far it was tipped to point along its aim, in the last wind-up that points.
var _pointed: float = 0.0
var lifted: float = 0.0
var quivers: float = 0.0
## Where it has it thrown from its place, and how deep driven into the floor (px).
var thrown: Vector2 = Vector2.ZERO
## How far its staff is bent (degrees, `BodyGesture.bends`), on a loose spring of its own.
var bent: float = 0.0
## How much of the way a blow that `lands` is down (0 to 1), held through its follow-through: what its body leans by
## the while is taken back, so it lies where it strikes.
var landed: float = 0.0
var dug: float = 0.0
## The gesture taken up or followed through now (null: none), how far its wind-up is (0 to 1) and how much of
## its follow-through is left (1 as the cast leaves, 0 while it winds up).
var acting: BodyGesture = null
var acted: float = 0.0
var struck: float = 0.0
## How far short of its full reach what it does lands, for a wall in its way (px; `land`).
var lands_short: float = 0.0
## How fast a gesture is taken up and let go of (its spring: how hard it pulls, how much it is damped).
const GESTURE: Vector2 = Vector2(210.0, 15.0)
## The same for where it throws the body: a stab is quicker than a turn.
const THROW: Vector2 = Vector2(620.0, 36.0)
## The same for its bend: it quivers a few times before it is still.
const BEND: Vector2 = Vector2(900.0, 13.0)
## The springs of a body that struck with a `blow` or a swing, as it comes back: slow and heavy.
const HEAVY: Vector2 = Vector2(105.0, 16.0)
const HEAVY_THROW: Vector2 = Vector2(150.0, 22.0)
## How a blow comes: faster and faster (the power it grows by), there at this share of its time, and how much of its
## speed it keeps past where it strikes (the turn, which a longer way makes fast, less than the thrust).
const BLOW_GROWS: float = 2.2
const BLOW_THERE: float = 0.8
const KEEPS: Vector2 = Vector2(0.12, 0.3)
## The most a swing's speed carries a body on once it lets go of its staff (degrees a second).
const SWING_KEEPS: float = 420.0
## The share of its fall by which a blow that `lands` is down: before the cast leaves, as the strike's stop holds it there.
const LANDED: float = 0.75
## How fast `landed` is let go of (shares a second).
const LETS_GO: float = 5.0
## The shares of a wind-up a body that points turns its head in, and how far round (degrees) it goes on by the
## side it came by, so an aim about straight down does not flip it from one side to the other.
const POINTS_IN: Vector2 = Vector2(0.25, 0.8)
const POINTS_ROUND: float = 120.0
## How far a wind-up has come (a share) when its end is its cast.
const CAST_AT: float = 0.75
## A stuck strike (`BodyGesture.tugs`): the share of its follow-through it tugs in, how much of its thrust a
## tug wins back, and how hard it shakes at it (px).
const STUCK: float = 0.75
const TUGGED: float = 0.42
const TUG_QUIVER: float = 1.6
## How far up a tug has one that lies where its blow came down (`BodyGesture.lands`; a share).
const PULLED_UP: float = 0.16
## How fast `daze` follows (shares a second).
const DAZE_RATE: float = 3.5
## How fast the point it tips round moves to its gesture's (shares a second).
const TIPS_ROUND_RATE: float = 14.0
## Seconds a dead body on its way into the ground flinches from the blow that killed it (`settle`).
const FLINCH: float = 0.25

## How far it is spun (degrees, 0 at rest) and round what point (px over its foot), and how far it is pressed
## down (a share of its height; below 0: drawn out).
var spun: float = 0.0
var spun_at: float = 0.0
var pressed: float = 0.0
## Its other half stands beside it (`Actor.half_of`): it is drawn without what came off.
var halved: bool = false
## Seconds since it came apart into two halves (INF: it is whole): on one leg now, it hops to find its balance, each
## hop (seconds, px high) lower than the last, and teeters so far (degrees) at first.
var parted: float = INF
const HOPS: Array[Vector2] = [Vector2(0.36, 22.0), Vector2(0.3, 13.0), Vector2(0.24, 6.0)]
const TEETERS: float = 15.0
const TEETER_RATE: float = 1.7
const BALANCED: float = 1.3
## The spring it is pressed on, and how fast a spin cut short comes round to upright (degrees a second).
const PRESS: Vector2 = Vector2(520.0, 17.0)
const SPIN_HOME: float = 900.0

## True for the one step in which a gesture's follow-through begins, and the way it goes.
var strikes: bool = false
var strikes_way: Vector2 = Vector2.ZERO

var _tip_speed: float = 0.0
var _press_speed: float = 0.0
var _lift_speed: float = 0.0
var _throw_speed: Vector2 = Vector2.ZERO
var _bend_speed: float = 0.0
## How much shorter it looks as a blow that `lands` falls away up the picture, where a turn alone shows nothing (a share
## of its height).
var away: float = 0.0
const AWAY: float = 0.45
## Where the blow that `lands` began (degrees); NAN while none falls.
var _falls_from: float = NAN
## Which way it lies then (degrees): it stays there, wherever its body looks meanwhile.
var _lies_at: float = 0.0
var _point_side: float = 1.0
## How a body goes round that is the weapon its cast swings (the look tells it where the staff is).
var swing: BodySwing = BodySwing.new()
## Whether it goes with its staff now; whether a blow comes now, and how it stood as that began (its turn, lift and
## press, and where it was thrown); and whether it comes back heavily from one.
var _rides: bool = false
## Whether it went with it at all in this blow: its staff gone, it is upright again, and struck nothing of its own.
var _rode: bool = false
var _blows: bool = false
var _blow_from: Vector3 = Vector3.ZERO
var _blow_thrown: Vector2 = Vector2.ZERO
## How far over it strikes (degrees), settled as the blow began.
var _blow_to: float = 0.0
var _heavy: bool = false
## The gesture followed through, which way it was aimed (-1 to 1) and the seconds left of it.
var _through: BodyGesture = null
var _through_side: float = 0.0
var _through_way: Vector2 = Vector2.ZERO
## Whether it is followed through along its aim (it was done no other way).
var _through_aims: bool = true
## Whether it twirled in the last step, and from and to where (degrees).
var _spins: bool = false
var _spins_from: float = 0.0
var _spins_to: float = 0.0
var _through_left: float = 0.0
var _drive_speed: Vector2 = Vector2.ZERO
## The body at the last step: where it was, the velocity it was to move by, whether a dash carried
## it, and the step's length (a wall is found by comparing them with where the move left it).
var _last_at: Vector2 = Vector2.ZERO
var _last_velocity: Vector2 = Vector2.ZERO
var _last_dashing: bool = false
var _last_delta: float = 0.0
var _has_last: bool = false
## True while its move is held up by a wall (found, and not yet free of it): a move grinding along a
## wall hits it once.
var _against: bool = false


## The pose the states give, the first that holds (see the class doc).
static func choose(transition: bool, wall: bool, hurt: bool, winding: bool, moving: bool, casting: bool) -> Pose:
	if transition:
		return Pose.TRANSITION
	if wall:
		return Pose.WALL
	if hurt:
		return Pose.HURT
	if winding:
		return Pose.WINDUP
	if moving:
		return Pose.MOVE
	if casting:
		return Pose.CAST
	return Pose.IDLE


## Read the body after its step (`delta` seconds): its pose and motion. A step of 0 (the one a local
## stop shows, its hit's moment) reads the pose only: nothing moves and no wall is looked for. The look says what only it knows: `winding` (its AI telegraphs a cast), `transition`
## (it stands through a phase change), `hurt` (a hit within its hurt time); `cast_dir` is the aim of
## its staff animation (`ActorLook.pose_dir`; zero for none) and `full_speed` the speed (px/s) at
## which its motion is whole.
func step(actor: Actor, delta: float, full_speed: float, winding: bool, transition: bool, hurt: bool, cast_dir: Vector2) -> void:
	if actor == null:
		return
	# The body's view row (`Actor.seen`, perf plan T4-10d): its moves, velocity and aim; its node for
	# where it is drawn.
	var seen: BodyView = actor.seen
	var dashing: bool = seen.is_dashing() and not seen.is_down()
	_read_entrance(actor, seen)
	if delta <= 0.0:
		pose = choose(transition, wall_left > 0.0, hurt, winding, dashing, not cast_dir.is_zero_approx())
		return
	time += delta
	parted += delta
	aim = seen.aim
	whole = clampf(seen.health / seen.max_health, 0.0, 1.0) if seen.max_health > 0.0 else 1.0
	daze = move_toward(daze, 1.0 if is_dazed(actor) else 0.0, DAZE_RATE * delta)
	beaming = _has_beam(actor)
	under = 1.0 - seen.fade_shown() if seen.is_under() else 0.0
	faded = 1.0 - seen.fade_shown() if under == 0.0 else 0.0
	guard = seen.guard_up()
	shut = seen.guard_shut()
	guard_aside = seen.guard_aside()
	guard_whole = seen.guard_whole()
	guard_risen = seen.guard_risen()
	charges = maxi(seen.charges(), 0)
	copied = seen.copied()
	copied_from = seen.copied_from() if not copied.is_empty() else Vector2.INF
	drummed = seen.guard_stops()
	drum_at = seen.guard_stop_at()
	actor_id = actor.id
	snuff_stage = seen.snuff_stage()
	snuff_share = seen.snuff_share()
	snuff_at = seen.snuff_at()
	dark = seen.in_the_dark()
	var ambush: int = seen.ambush_stage()
	if ambush != Ambush.Stage.NONE and lying == null:
		lying = LyingPose.new()
	if lying != null:
		lying.step(ambush, seen.ambush_share(), progress, seen.ambush_way(), is_dazed(actor), seen.ambush_near(), delta)
	wall_left = maxf(wall_left - delta, 0.0)
	_find_wall(actor)
	pose = choose(transition, wall_left > 0.0, hurt, winding, dashing, not cast_dir.is_zero_approx())
	var velocity: Vector2 = seen.velocity
	move(velocity, full_speed, cast_dir, delta)
	_last_at = actor.global_position
	_last_velocity = velocity
	_last_dashing = dashing
	_last_delta = delta
	_has_last = true


## How it moves, `delta` on, going at `velocity` in the pose it has (`step`'s last part; a review that poses a
## body by hand calls it alone).
func move(velocity: Vector2, full_speed: float, cast_dir: Vector2, delta: float) -> void:
	var full: float = maxf(full_speed, 1.0)
	going = move_toward(going, minf(velocity.length() / full, 1.0), GOING_RATE * delta)
	swish_time += delta * going
	var target: Vector2 = (velocity / full).limit_length(1.0)
	match pose:
		Pose.WINDUP:
			target = -aim * REAR
		Pose.CAST:
			target = cast_dir.normalized() * LUNGE
		Pose.TRANSITION:
			target = Vector2.ZERO
	_spring(target, delta)


## `delta` on with the gesture `one` of the cast it winds up (null: it winds up none that has one): taken up
## as the wind-up goes (`share`, 0 to 1), thrown over as the cast leaves and let go of, all on a spring, so it
## never jumps. `way` is the way it is done (none: its aim).
func gesture(one: BodyGesture, delta: float, share: float = progress, way: Vector2 = Vector2.ZERO) -> void:
	var toward: Vector2 = way if not way.is_zero_approx() else aim
	var press: float = 0.0
	var spins: bool = false
	strikes = false
	var tip: float = 0.0
	var lift: float = 0.0
	var quiver: float = 0.0
	var throw := Vector2.ZERO
	var dig: float = 0.0
	var bend: float = 0.0
	var falls: bool = false
	var straightens: bool = false
	# How hard it tugs at where it is stuck now.
	var held: float = 0.0
	var fresh: bool = acting == null
	var begins: bool = fresh or struck > 0.0
	var blows: bool = false
	var rides: bool = false
	acting = null
	acted = 0.0
	struck = 0.0
	if one != null and share > 0.0:
		_heavy = false
		_rode = false
		blows = one.blow > 0.0 and share >= 1.0 - one.blow
		straightens = blows
		var far: float = 1.0 if one.begins_wound else smoothstep(0.0, 0.7, share)
		var side: float = clampf(toward.x * 1.6, -1.0, 1.0)
		tip = -one.back * side * far + one.rock * sin(minf(share / (1.0 - one.holds), 1.0) * one.rocks * TAU) * far
		if one.reaches != 0.0 and share < one.reaches_for:
			tip += one.reaches * side * sin(share / one.reaches_for * PI)
		if (one.points or one.lands > 0.0 or one.foot_first) and fresh and not is_zero_approx(aim.x):
			_point_side = signf(aim.x)
		if one.lands > 0.0:
			_way_to_aim()
			side = _point_side
			tip = -one.back * side * far
			falls = share >= 1.0 - one.lands
			straightens = share >= 1.0 - one.lands * 0.6
		if one.points:
			_pointed = _way_to_aim()
			tip = lerpf(tip, _pointed, 1.0 if one.begins_wound else smoothstep(POINTS_IN.x, POINTS_IN.y, share))
		if one.swings and swing.has_staff():
			if begins:
				swing.let_go()
			if one.back <= 0.0:
				tip = swing.wound() * far
			elif blows:
				rides = true
				tip = swing.run(tipped, _blow_into(one, share))
			else:
				swing.let_go()
				tip = -one.back * swing.side * far
		lift = one.lift * far
		quiver = one.quiver * smoothstep(0.35, 1.0, share)
		throw = -toward * one.draw * far
		press = one.gathers * far
		if one.twirls != 0.0:
			spins = true
			if not _spins:
				# It goes on the way it began, whoever crosses over it, and from however far round it still was.
				_spins_to = 360.0 * one.twirls * (-1.0 if toward.x < 0.0 else 1.0)
				_spins_from = spun
			spun_at = one.twirl_at
			spun = lerpf(_spins_from, _spins_to, smoothstep(one.twirl_in.x, one.twirl_in.y, share))
		dig = one.digs * far
		bend = -one.bends * side * far if not straightens else 0.0
		_through = one
		_through_side = side
		_through_way = toward
		_through_aims = way.is_zero_approx()
		# One cut short (a stagger) struck nothing: only a wind-up at its end is followed through.
		_through_left = one.follows if share >= CAST_AT else 0.0
		acting = one
		acted = share
	elif daze > 0.0:
		# Cut short late, it strikes nothing either.
		_through_left = 0.0
	elif _through_left > 0.0 and _through != null:
		strikes = _through_left >= _through.follows
		strikes_way = _through_way
		_through_left -= delta
		_heavy = _through.blow > 0.0 or _through.swings
		tip = _through.strike * _through_side if _through.blow <= 0.0 else _blow_to
		if _through.lands > 0.0:
			tip = _lies_at
		elif _through.points:
			tip = _way_to_aim() if _through.points_round == Vector2.ZERO else _pointed
		# One that turned round its hand stays where it struck, in its lane, whoever it aims at by now.
		throw = (aim if _through_aims and _through.points_round == Vector2.ZERO else _through_way) * _through.thrust
		if _through.swings and swing.has_staff():
			rides = true
			tip = swing.ride(tipped, _through.back > 0.0, delta)
			throw = Vector2.UP.rotated(deg_to_rad(tip)) * _through.thrust
			_rode = true
		elif _rode:
			tip = 0.0
			throw = Vector2.ZERO
		if strikes:
			quivers = maxf(quivers, _through.jolt)
		press = _through.slams
		acting = _through
		struck = clampf(_through_left / maxf(_through.follows, 0.001), 0.001, 1.0)
		if _through.tugs > 0 and struck < STUCK:
			# Stuck: it heaves back, and is held.
			var pull: float = absf(sin((STUCK - struck) / STUCK * PI * float(_through.tugs)))
			throw *= 1.0 - TUGGED * pull
			quiver = TUG_QUIVER * pull
			held = pull
	if acting != null:
		tips_round = tips_round.lerp(acting.points_round, 1.0 - exp(-delta * TIPS_ROUND_RATE))
	if not falls:
		_falls_from = NAN
	elif is_nan(_falls_from):
		_falls_from = tipped
	quivers = lerpf(quivers, quiver, 1.0 - exp(-delta * 16.0))
	if _rides and not rides:
		_let_go()
	if blows and not _blows:
		_blow_from = Vector3(tipped, lifted, pressed)
		_blow_thrown = thrown
		_blow_to = _way_to_aim() - 180.0 * _point_side if one.foot_first else one.strike * _through_side
	var comes_back: bool = _heavy and (acting == null or (_rode and not rides))
	var turns: Vector2 = HEAVY if comes_back else GESTURE
	var throws: Vector2 = HEAVY_THROW if comes_back else THROW
	var stood: float = tipped
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		_bend_speed += ((bend - bent) * BEND.x - _bend_speed * BEND.y) * dt
		bent += _bend_speed * dt
		left -= dt
		if blows:
			# (Its blow says where it is.)
			continue
		_tip_speed += ((tip - tipped) * turns.x - _tip_speed * turns.y) * dt
		tipped += _tip_speed * dt
		_lift_speed += ((lift - lifted) * GESTURE.x - _lift_speed * GESTURE.y) * dt
		lifted += _lift_speed * dt
		_throw_speed += ((throw - thrown) * throws.x - _throw_speed * throws.y) * dt
		thrown += _throw_speed * dt
		_press_speed += ((press - pressed) * PRESS.x - _press_speed * PRESS.y) * dt
		pressed += _press_speed * dt
	if blows:
		_come_down(one, (toward if not rides else Vector2.UP.rotated(deg_to_rad(tip))) * one.thrust, _blow_into(one, share), delta)
	_blows = blows
	if rides:
		_tip_speed = clampf((tip - stood) / delta, -SWING_KEEPS, SWING_KEEPS) if delta > 0.0 else _tip_speed
		tipped = tip
	_rides = rides
	if falls:
		var into_blow: float = clampf((share - 1.0 + one.lands) / (one.lands * LANDED), 0.0, 1.0)
		landed = pow(into_blow, one.lands_late)
		_lies_at = _way_to_aim()
		away = AWAY * sin(PI * landed) * pow(maxf(-aim.y, 0.0), 2.0)
		tipped = lerpf(_falls_from, _lies_at, landed)
		_tip_speed = 0.0
	elif one == null and _through_left > 0.0 and _through.lands > 0.0:
		# The floor holds it.
		landed = 1.0 - PULLED_UP * held
		away = 0.0
		tipped = _lies_at
		_tip_speed = 0.0
	else:
		landed = move_toward(landed, 0.0, delta * LETS_GO)
		away = 0.0
	_spins = spins
	if not spins and spun != 0.0:
		# (A whole turn is upright again.)
		spun = move_toward(fmod(spun, 360.0), 0.0 if absf(fmod(spun, 360.0)) < 180.0 else 360.0 * signf(spun), SPIN_HOME * delta)
		if absf(spun) >= 360.0:
			spun = 0.0
	dug = lerpf(dug, dig, 1.0 - exp(-delta * 14.0))
	if dug < 0.05 and dig == 0.0:
		dug = 0.0


## How far a blow of `one` has come (0 to 1), `share` of its wind-up gone by.
static func _blow_into(one: BodyGesture, share: float) -> float:
	return clampf((share - 1.0 + one.blow) / (one.blow * BLOW_THERE), 0.0, 1.0)


## The blow of `one`, `into` (0 to 1) of it: from how the body was wound to how it strikes, thrown out to `out`.
func _come_down(one: BodyGesture, out: Vector2, into: float, delta: float) -> void:
	var share: float = pow(into, BLOW_GROWS)
	var was: float = tipped
	var was_thrown: Vector2 = thrown
	if not one.points and not (one.swings and swing.has_staff()):
		tipped = lerpf(_blow_from.x, _blow_to, share)
	lifted = lerpf(_blow_from.y, 0.0, share)
	pressed = lerpf(_blow_from.z, one.slams, share)
	thrown = _blow_thrown.lerp(out, share)
	_lift_speed = 0.0
	_press_speed = 0.0
	if delta > 0.0 and into < 1.0:
		_tip_speed = (tipped - was) / delta * KEEPS.x
		_throw_speed = (thrown - was_thrown) / delta * KEEPS.y


## Whether its blow comes now (one that `lands`: all its fall), or it goes round with one: the only time it turns this
## fast.
func is_striking() -> bool:
	return _blows or _rides or not is_nan(_falls_from)


## It lets go of the staff it went round with, as many whole turns on as it went: upright is upright.
func _let_go() -> void:
	swing.let_go()
	tipped -= 360.0 * roundf(tipped / 360.0)


## Whether it still follows a cast through.
func is_following_through() -> bool:
	return _through_left > 0.0


## It came apart (`apart`), or is whole again.
func part(apart: bool) -> void:
	parted = 0.0 if apart else INF


## How high it hops for its balance now (px).
func hopped() -> float:
	var into: float = parted
	for hop in HOPS:
		if into < hop.x:
			return hop.y * 4.0 * (into / hop.x) * (1.0 - into / hop.x)
		into -= hop.x
	return 0.0


## How far it teeters now (degrees), the whole to the left first and what came off it to the right.
func teetered() -> float:
	if parted >= BALANCED:
		return 0.0
	return TEETERS * (-1.0 if halved else 1.0) * sin(parted * TEETER_RATE * TAU) * (1.0 - parted / BALANCED)


## It stands as the wind-up of `one` ends, done `way`, at once.
func take_up(one: BodyGesture, way: Vector2) -> void:
	tipped = -one.back * clampf(way.x * 1.6, -1.0, 1.0)
	lifted = one.lift
	thrown = -way * one.draw
	pressed = one.gathers


## How far it turns to point its head along its aim (degrees, the way round it is already going).
func _way_to_aim() -> float:
	var way: float = rad_to_deg(angle_difference(-PI * 0.5, aim.angle()))
	if absf(way) > POINTS_ROUND and signf(way) != _point_side:
		return way + 360.0 * _point_side
	_point_side = -1.0 if way < 0.0 else 1.0
	return way


## The drive's spring toward `target`, stepped in parts no longer than 1/60 s, so a long frame does not
## blow it up.
func _spring(target: Vector2, delta: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 60.0)
		_drive_speed += ((target - drive) * SPRING - _drive_speed * DAMPING) * dt
		drive += _drive_speed * dt
		left -= dt


## How much of what comes or goes in the stage `stage` is there (0 to 1; 1 for a body that stands).
func came(stage: StringName) -> float:
	return minf(passage.came(stage, into), 1.0 - under) if passage != null else 1.0 - under


## The one material all its parts wear that the floor's line cuts (`BodyPart._cut_at_floor`): one draw call for those
## one after another on its page, where a material each was a call each.
func floor_cut() -> ShaderMaterial:
	if _floor_cut == null:
		_floor_cut = ShaderMaterial.new()
	return _floor_cut


## How freely what comes or goes in the stage `stage` floats by now (`GroundPassage.loosened`; 1 for a
## body that stands).
func loosened(stage: StringName) -> float:
	return passage.loosened(stage, into) if passage != null else 1.0


## A dead body's step (`burial`, `seconds` into it, over the floor's line `floor_line`): it does nothing
## any more, and what it did as it died lets go, eased.
func settle(burial: BossBurial, seconds: float, floor_line: float, delta: float) -> void:
	passage = burial
	into = seconds
	# (`under` stays: one that fell half in the ground goes on down from there.)
	floor_y = floor_line
	pose = Pose.HURT if seconds < FLINCH else Pose.IDLE
	progress = 0.0
	beaming = false
	time += delta
	wall_left = maxf(wall_left - delta, 0.0)
	daze = move_toward(daze, 0.0, DAZE_RATE * delta)
	faded = move_toward(faded, 0.0, DAZE_RATE * delta)
	going = move_toward(going, 0.0, GOING_RATE * delta)
	_spring(Vector2.ZERO, delta)


func _read_entrance(actor: Actor, seen: BodyView) -> void:
	floor_y = BodyView.drawn_of(actor).y
	passage = actor.data.entrance if seen.is_spawning() and seen.spawn_style == BossEntrance.STYLE and actor.data != null else null
	if passage != null:
		into = seen.spawn_share() * passage.seconds


## True while the body stands dazed (Combat's view: nothing here reads the meter itself).
static func is_dazed(actor: Actor) -> bool:
	return actor.combat != null and actor.id != ActorsScript.NONE and actor.combat.view.stagger_row(actor.id).z > 0.0


## True while a live beam of the body's own is out (the beams' rows as Feel reads them, `BeamView`).
static func _has_beam(actor: Actor) -> bool:
	if actor.spells == null or actor.id == ActorsScript.NONE:
		return false
	var beams: BeamView = actor.spells.view.beams()
	for at in beams.rows:
		if beams.on[at] != 0 and beams.caster[at] == actor.id:
			return true
	return false


## Forget the last step (after a snapshot gave the body its state back): nothing is found from
## where it was before.
func forget() -> void:
	lying = null
	_has_last = false
	_against = false
	wall_left = 0.0


## How flat it lies (0 to 1; `LyingPose`).
func flat() -> float:
	return lying.flat if lying != null else 0.0


## How much of the wall hit is left (1 as it hits, down to 0).
func wall_share() -> float:
	return wall_left / WALL_TIME


## How far through the wall hit it is (0 as it hits, 1 when it is over; 1 with none).
func wall_through() -> float:
	return 1.0 - wall_share()


## Its blow lands `from_hand` off its hand, as the simulation says (`StaffPoses.staff_land_point`; INF: nowhere).
func land(from_hand: Vector2) -> void:
	var stops: bool = acting != null and acting.stops_at_walls > 0.0 and from_hand.is_finite()
	lands_short = maxf(acting.stops_at_walls - from_hand.length(), 0.0) if stops else 0.0


## A wall met since the last step: its own move went less than WALL_SHARE of the way it would have,
## and it was not held up at the step before (a move grinding along a wall hits it once). A step a local stop
## shortened only goes farther than its velocity says, so it never reads as a wall.
func _find_wall(actor: Actor) -> void:
	if not _has_last or not _last_dashing or _last_delta <= 0.0:
		_against = false
		return
	var speed: float = _last_velocity.length()
	if speed < WALL_MIN_SPEED:
		_against = false
		return
	var way: Vector2 = _last_velocity / speed
	var went: float = (actor.global_position - _last_at).dot(way) / _last_delta
	if went >= speed * WALL_SHARE:
		_against = false
		return
	if not _against:
		wall_left = WALL_TIME
		wall_dir = way
	_against = true
