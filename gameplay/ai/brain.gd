class_name AIBrain
extends RefCounted
## The AI every enemy, minion, boss and test bot plays by (docs/milestones/M2-enemy-ai.md): it
## reads the world and what each of its staffs casts next (`CastSense`, never a card), lets its
## behaviours (`AIBehaviours`) weigh what to do, and carries out the winner's plan by writing an
## `ActorIntent`: where to walk, where to aim, which staff to press or hold. An enemy's
## `AIController` owns one and hands it the actor's own intent; a test bot owns one, hands it a
## spare intent and turns that into virtual buttons.
##
## **Perceiving and deciding** run on the profile's `reaction` timer (staggered per brain), and at
## once when an attack is over or the target was lost, never every step. Targeting is as before:
## the nearest actor of another team that can be hit now (`Projectiles.nearest_target`; a totem
## is one, chased when it is the nearest), a teammate that hurt it for GRUDGE_TIME (infighting; never one's it fights beside, `Actor.fights_beside`).
##
## **The steps of the executor** (`state`): CHASE (walk as planned, aim at the target, wind up the
## planned staff once it is ready), WINDUP (it presses the staff at once and stands while the
## cast winds up in Spells, its staff's and cards' `wind_up`: docs/milestones/cast-timing.md; it
## keeps aiming at the target, with lead and the profile's aim error drawn once, as a player's aim
## follows the stick (owner, 2026-11-06); the telegraph shows it), CHANNEL (a cast that goes on while held: hold the button while the target
## stays in its lane, the mana lasts and `channel_max` is not up, turning after the target at
## `track_speed`), RECOVER (stand, the aim locked; a shot about to hit may still make it dodge),
## REPOSITION (walk round a wall for REPOSITION_TIME or until the line is clear), TRANSITION (a
## boss changing phase: stand) and CALL (before a windup, with teamwork, a teammate near: it
## glances at the teammate for `TeamBoard.CALL_TIME`, its Face's brows raised, and the board's call
## makes the teammates near keener to join in; then it winds up). A profile that presses on
## (`AIProfile.press_on`, a test bot's) walks toward its target wherever an enemy stands in a
## fight, and with no rest goes on at once. The windup starts only when the staff can cast now
## (`Caster.cast_ready`), and nothing but being downed stops a wind-up, so a telegraph is always
## followed by its cast. An urgent plan (a dodge,
## an escape) presses a staff whose next cast moves the caster once (after that staff's wind-up,
## so a dodging enemy holds its dash on a staff with none), and the move goes the way it walks.
## Its own timers slow by `Combat.pace`; a cast's wind-up is the staff's and does not.
##
## **A jump of its own** (the owner, 2026-12-01; gameplay/ai/README.md, "Moves"): a cast that jumps
## its body and strikes only where it lands (`CastSense.lands`: a leap, a teleport) is judged by its
## landing, not its length: `lands_on()` asks its Mover where a press now would set it down
## (`Mover.jump_goal`, short of a wall) and whether that is within its strike of where the target
## will be (led as its aim is, over the wind-up and the flight); one that homes is judged by its
## homing reach. A fight presses it only then (`plan_strike`, asked again at the press). A body that
## does not walk (`hops()`: a Mover of speed 0, and a staff that moves it) gets about by such casts (`behaviours/hop.gd`):
## the plan's `plan_hop` and `plan_turn` send the move off the aim by the walk the press carries.
##
## **Harmful floor** (ground cover GC7, docs/milestones/ground-cover.md, rule 8): it asks the floor
## round it through the bus (`cover_danger_looked`, a `CoverSight`), never the cover area. At each
## decision it notes whether it stands in harmful cover and the nearest cell out of it its body can
## stand on and walk to (`in_harm`, `harm_exit`: `evade` walks there; with none, evade wants nothing
## and it fights or walks as it would). Still in it `HARM_GIVE_UP` seconds on, it looks for no way
## out until it is clear of it, so no way it cannot walk holds it for ever. Every step it walks, it
## probes the cells along its move (every cell to `HARM_PROBE` ahead, past the cell it stands in)
## and, if one harms, turns to the nearest of the eight ways (`AISight.DIRECTIONS`) whose cells do
## not, whose line is clear of walls and whose end its body can stand on, keeping to the side it
## turned last; with none free it walks on as it would. This is steering, after the way it
## walks (`walk_round`, below).
## **Wells** (a black hole, docs/milestones/black-hole-carrier.md BH6): every step, standing in an open
## well's keep-out circle (`AISight.in_well`: its core and the inner part of its pull, whoever cast
## it) it walks straight out of it, or the nearest of the eight ways out whose line is clear; walking,
## a move that would come into one (`AISight.well_along`, `HARM_PROBE` ahead) turns to the nearest of
## the eight ways that does not, keeping to the side it turned last, as off harmful floor. Its line of
## fire is not clear through one (`AISight.fire_clear`).
## **Hazards** (the owner, 2026-12-12): the lasting spells on the floor that would hurt its body (a
## rune, a pool, a wall, its own as anyone's: `ProjectileManager.hazards_hurting`) are kept out of
## as the wells are, in the same step (`_steer_off_keep_outs`, `AISight.in_hazard`, `hazard_along`).
## Read once a step at its start (`_look_hazards`), they hold its own moves too (the owner,
## 2026-12-12): a dash is not pressed whose way runs into one or that ends in one, nor a jump that
## lands in one (it is out of reach in the air; `move_clear`, asked in `move_ends_well`, `lands_on`
## and by the behaviours that pick a move), and its way search closes their cells (`AIWays.toward`).
## A fight values a cast that pulls
## (`CastSense.pulls`) by the foes standing within its pull of its target (`foes_round`).
## **The aim lock** (boss plan OB14, decision 26): with the profile's `aim_lock` above 0 its aim
## stops following the target once the cast it winds up has no more than that left in Spells
## (`Caster.wind_left`), and it tells the lane so (`aim_locked`). **Turns** (`AIProfile.turns`):
## after an attack it may turn to the foe it aimed at longest ago, and keeps that one its target
## until its next attack. **Round blocking props** (decision 36): a pillar's ground stands in its
## line as a wall does (`AISight.ground_clear`, feet to feet; not what shots pass over), and a walk at the target or to a
## point that would meet one goes round it instead.
## **Ways** (the owner, 2026-12-10): a walk at the target or to a point that a wall, a prop's ground
## or a hole would hold up goes its way over the ground (`walk_round`: `AIWays`, an A* over the room
## grid's cells), heading at the farthest point of the way it walks to in a line (`plan_via`), kept
## from one decision to the next until it is reached, blocked or the goal has moved; with no way
## found, the nearest of the eight probed ways (`AISight.detour`).
##
## **Enemies telegraph, allies don't** (owner, 2026-11-01): a telegraph is a warning for the
## players. How long a cast winds up is its staff's data (an enemy's staff has a `wind_up`, a
## player's none; cast-timing, owner 2026-11-06), whoever holds it; only a brain driving an actor
## of another team than the players' shows it (`warns()`, `is_telegraphing`). It follows the driven
## actor's team, which is its driver's: a bot, a minion, and an enemy body a player's side drives
## show none; an enemy's AI possessing a wizard still warns.
##
## **A ward** (the owner, 2026-12-04: a soul plays by this brain on its holder's side): a brain whose
## driver names a body to keep by (`ward`, a soul's holder) and whose profile has a `leash` stays within
## that many pixels of it, downed or not. Its walk never goes farther out (`_keep_leash`, every step;
## harmful floor and wells are steered off after it, so they win), a move of its own is pressed only when it ends within the leash or
## nearer its ward than it stands (`move_ends_well`), it walks back to its spot by its ward
## (`ward_spot`) when nothing calls it away (`behaviours/keep_by.gd`), and its ward hurt is a teammate
## to heal (`hurt_mate`), though no brain reports it on the board (a wizard).
##
## Nothing here allocates per step.

const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

enum State { CHASE, WINDUP, RECOVER, REPOSITION, CHANNEL, TRANSITION, CALL, ATTACK, CIRCLE, LIE, OPEN }
## How a plan walks: stand, toward or away from the target, a set way (`plan_way`), or to a point
## (`plan_point`: an item to take, items I9; walked to with or without a target).
enum Move { STAND, TOWARD, AWAY, WAY, POINT }

## Seconds until it looks again for a place to come back from a relic's use when none was free.
const RELIC_RETRY: float = 1.0
## Seconds between looking for the nearest target again.
const RETARGET_TIME: float = 0.5
## Seconds it chases a teammate that hurt it before going back to its team's targets.
const GRUDGE_TIME: float = 3.0
## How far it looks for a target: farther than any room, so the nearest anywhere.
const SIGHT: float = 100000.0
## The rings it looks in, nearest first, before the whole room: a target is most often near, and
## a small ring reads a few cells of the target grid where the whole room reads all of them (enemy
## AI L1: the lookup was two thirds of a staffed enemy's step). The nearest of all is the same.
const LOOKS: Array[float] = [160.0, 480.0, SIGHT]
## Closer than this to its target it stops walking (an actor with nothing to cast, on top of it).
const CLOSE_ENOUGH: float = 1.0
## How far ahead (pixels) a way round a wall, or to cover, is probed.
const DETOUR_PROBE: float = 40.0
## Within this of a way's point (`plan_via`) it walks on as it was going until its next decision.
const VIA_NEAR: float = 4.0
## A body that burrows comes up once its target is this near over it (`_steer_under`).
const UP_NEAR: float = 12.0
## A way found is kept from one decision to the next (`walk_round`) until its point is within
## WAY_REACHED, is no longer walked to in a line, or the goal has moved more than WAY_GOAL_MOVE, or
## WAY_GOAL_SHARE of the way to it, from where the way was found for.
const WAY_REACHED: float = 16.0
const WAY_GOAL_MOVE: float = 48.0
const WAY_GOAL_SHARE: float = 0.25
## With no way found (a goal walled off), it does not look again for this many seconds while the goal
## stays near the one it looked for: it steers (`AISight.detour`) meanwhile.
const WAY_RETRY: float = 1.0
## The widest its line of fire is taken either side (pixels; `_fire_width`).
const FIRE_WIDTH_MOST: float = 8.0
const COVER_PROBE: float = 48.0
## Seconds it walks one way round a wall before it looks again.
const REPOSITION_TIME: float = 0.4
## The rest after a cast: REST_BASE plus half its delay (at most a second), times `rest_scale`.
const REST_BASE: float = 0.6
## Rests are whole sixteenths of a second, so they read the same on every frame rate and a test's
## fixed step meets them exactly.
const TIME_GRAIN: float = 0.0625
## The enemies' aim tuning (`AimTuning`: depth, elites and the global knobs), a balance file.
const AIM_TUNING: AimTuning = preload("res://content/enemies/profiles/aim_tuning.tres")
## Dodging: shots within this many pixels of its hurt circle, arriving within the horizon, count;
## one arriving sooner than URGENT_TIME makes the dodge urgent.
const DODGE_MARGIN: float = 6.0
const DODGE_HORIZON: float = 0.9
const URGENT_TIME: float = 0.35
## A target winding up a cast aimed within this (dot of its aim and the way to it) counts as a
## threat this many seconds off (`_read_telegraph`).
const TELEGRAPH_AIM: float = 0.9
const TELEGRAPH_THREAT: float = 0.45
## Seconds it remembers a hit (for guarding).
const HURT_MEMORY: float = 2.0
## Pixels beyond its lane a held cast's target may stray before it lets go.
const LANE_MARGIN: float = 10.0
## The decision timer is the profile's `reaction` times a random factor this far either side, so
## a crowd does not decide in one step.
const REACTION_JITTER: float = 0.2
## Spreading round a target: the most it turns round the target toward its slot in one plan, and
## the bonus Fight gets alone on a target (times teamwork, shared by its attackers).
## The target key of a body that is no open actor (a test's plain node): a target, of no identity.
const NO_KEY: int = -1
const SLOT_TURN: float = deg_to_rad(50.0)
const SPREAD_BONUS: float = 0.1
## Harmful floor (GC7): how far ahead along its move it probes (every cell on the way), how far round it
## it looks each step and at a decision (for the way out), and the bonus the side it turned last gets
## (above any difference of two ways' dots: that side's free ways come first while its way is blocked).
const HARM_PROBE: float = 24.0
const HARM_LOOK: float = 32.0
const HARM_EXIT_LOOK: float = 64.0
const HARM_SIDE_KEEP: float = 2.0
## What `_keep_out_answer` says to do (its Vector3's z; `ShotKernel.keep_out_steer`'s too): the kernel
## refused, walk out along x and y, let the side go, nothing, or turn to the way x and y.
const KEEP_REFUSED: int = 0
const KEEP_WALK_OUT: int = 1
const KEEP_CLEAR: int = 2
const KEEP_STAY: int = 3
const KEEP_TURN: int = 4
## Seconds it may stand in harmful cover looking for a way out: then it stops looking until it is
## clear of it (the Old Broom by a wall in the cobwebs walked at a way out for ever, 2026-11-29).
const HARM_GIVE_UP: float = 3.0
## Turns (boss plan OB14): how many foes it remembers aiming at, and when.
const TURN_MEMORY: int = 8
## Pixels past a target's own ground a walk at it heads for (`_walk_goal`): a wall cell and more.
const GROUND_MARGIN: float = 12.0
## Placing (`places_on`; README, "Placing"): a cast that stops shots (a wall) is raised across the
## line to a target at least PLACE_GAP pixels past where it rises (past its body), and no farther
## than PLACE_COVER_REACH or its range band's far edge (`band_max`), where shots worth stopping come
## from. While a rune that creeps is ready, its band's far edge comes in to PLACE_STEP_IN of where the
## rune serves from (`place_far`), so a body that keeps its distance steps in to lay it.
const PLACE_GAP: float = 24.0
const PLACE_COVER_REACH: float = 240.0
## `uses` of a staff its attack plans have: no use's bit (`StaffUses`), so no behaviour is offered it, presses
## it or stands waiting for it.
const PLANNED: int = 1 << 30
## The share of its planned attacks' reach (`AIProfile.attack_reach`) it keeps within.
const PLANS_REACH: float = 0.85
## How wide the band is a body keeps that only `stands_off` (px).
const STANDS_OFF: float = 12.0
const PLACE_STEP_IN: float = 0.85
## A shot that carries a rune or a wall to its end (`CastSense.drops`, `drop_far`): a wall serves a
## target up to DROP_WALL_FAR past where it rises, a rune one within DROP_NEAR of where it lands.
const DROP_WALL_FAR: float = 120.0
const DROP_NEAR: float = 24.0
## Pixels clear of its own blast a target must stand for a cast to be fired at it (`can_fire`).
const BLAST_MARGIN: float = 8.0
## Seconds a ready staff's next cast may stay unusable from where it stands, while the cast after it
## would serve, before it passes that cast over (`_skip_stuck`; README, "Skipping").
const SKIP_AFTER: float = 2.0
## Lying in wait (`AIProfile.wakes_within`): seconds it takes to stand up, in which it does nothing yet, and
## how long after it lay down it first asks whether its team is all gone (they report as they come in).
const RISE_TIME: float = 0.6
const LIE_ALONE: float = 3.0
const NO_FLOORS: Array[FloorLends] = []

## Not state: services, caches and scratch, set up again (core/sim/README.md); the team board is
## Entities' (hashed there), handed over by the controller.
const DERIVED: Array[StringName] = [&"entities", &"board", &"_face", &"_ground", &"_open_ids", &"_cover", &"_hazards", &"_hazard_any", &"_hazard_round", &"aim_tuning", &"_attack_lead", &"_tide"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"actor", &"target", &"grudge", &"plan_target", &"_target_actor", &"_turn_to", &"ward"]

## The actor it drives, the profile it plays by and Entities (its team board; null: none).
var actor: Actor = null
var profile: AIProfile = null
## How an enemy's aim is tuned (`AimTuning`; tests set their own, otherwise `AIM_TUNING`).
var aim_tuning: AimTuning = AIM_TUNING
var entities: EntitiesScript = null
## The team board (gameplay/ai/team_board.gd), or null: staggered fire, calls, and where its
## teammates stand and how hurt they are (it reports itself at each decision).
var board: TeamBoard = null
## The body it keeps by (a soul's holder), or null: within its profile's `leash` of it, at `ward_spot`
## from its feet when nothing calls it away. Its driver names it; a setup or a reset keeps it.
var ward: Node2D = null
var ward_spot: Vector2 = Vector2.ZERO
## Its chance (online-ready N3c): its rolls are named by this key (`setup`: per actor, so a test
## repeats) and counted, from the actor's `sim` (`_roll`).
var dice: int = 0
var rolls: int = 0

# What it perceived at its last decision.
## What it chases (an actor, a totem), or null.
var target: Node2D = null
## The teammate that hurt it last, chased while `grudge_left()` > 0, or null.
var grudge: Node2D = null
## From its body to the target's, and how far.
var to_target: Vector2 = Vector2.ZERO
var distance: float = 0.0
## No wall and no prop's body (a pillar's) between its body and the target's, and no blocking
## body's ground between their feet: an aimed shot would reach it.
var line_clear: bool = true
## No blocking body's ground (a pillar's) nor a hole (hub rework HR-H2) between its feet and the
## target's: a walk at it is not held up by one (boss plan OB14).
var ground_clear: bool = true
## How far off the wall that shuts it in is at most (a bell over it, `ProjectileManager.shut_in`); 0 when
## nothing does (`behaviours/break_out.gd`).
var shut_in: float = 0.0
## Seconds until the soonest shot coming at it arrives (-1 for none), and the way off its line.
var threat_time: float = -1.0
var threat_away: Vector2 = Vector2.ZERO
## It stands in harmful cover (GC7), and the middle of the nearest cell out of it with no wall between
## (Vector2.INF for none in sight).
var in_harm: bool = false
var harm_exit: Vector2 = Vector2.INF
## When (its `clock`) it last stood clear of harmful cover: its stay in it is counted from there.
var harm_clear_at: float = 0.0
## Seconds since a hit it still remembers (counting down from HURT_MEMORY; 0 for none).
var hurt_left: float = 0.0
## Its health as a fraction of the most (1 without Health).
var health_fraction: float = 1.0
## The range its staffs give (reach × (0.75 - 0.6 aggression) to reach × (0.95 - 0.35
## aggression)): closer than `band_min` it steps back, farther than `band_max` it walks in (both 0 when nothing it casts hurts: it walks into its target).
var band_min: float = 0.0
var band_max: float = 0.0
## True while a ready placing has set its band (`lay_window`): it walks to it keenly (`keep range`).
## `fight_far` is its band's far edge as its staffs' reach alone gives it, which a wall's cover keeps
## to (`places_cover`).
var laying: bool = false
var fight_far: float = 0.0
## Its staffs now: how many, what each casts next, whether it is ready (within its windup) and
## whether its sustained cast is on (a press would switch it off, so it is left alone).
var staff_count: int = 0
var senses: Array[CastSense] = [null, null, null, null]
var ready: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var holding: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## What each staff is for by its enemy's data (`StaffCards.uses`, a mask of `StaffUses` bits); 0:
## no list, any behaviour may press it (a bot's, a staff taken off the ground, every enemy that
## lists none), PLANNED alone for one its attack plans have. Behaviours are offered a staff through
## `offered`.
var uses: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Per staff: since when (`clock`) its next cast has been stuck (`_skip_stuck`), INF while it is not.
var _stuck_since: PackedFloat64Array = PackedFloat64Array([INF, INF, INF, INF])
## Of its staffs whose next cast moves it and hurts and that a fight may press, the one a body that
## hops gets into position for, or -1: one its data lists for fighting before one with no list,
## then the one that costs most mana (then deals most, then reaches farthest: `_strikes_more`).
## With no lists its other moves are for getting about (`behaviours/hop.gd`), not strikes (`can_fire`).
var strike_staff: int = -1
## Spreading round its target (teamwork above 0; `TeamBoard`): how many of its team attacked its
## target at the board's last count (itself too; 0 for none) and the angle (from the target) of
## its own slot round it.
var attackers: int = 0
var slot_angle: float = 0.0
## Seconds this brain has thought (for behaviours' memos).
var clock: float = 0.0

# What it decided.
var behaviour: AIBehaviour = null
## Its mind while its body is a sheep (`Polymorph`; null: it is itself).
var grazing: AIGrazing = null
var plan_staff: int = -1
var plan_move: Move = Move.STAND
var plan_way: Vector2 = Vector2.ZERO
## Where a WAY plan heads while it has one (room pixels; Vector2.INF: none, it walks `plan_way`): the
## point of a way found over the ground (`walk_round`, `AIWays`), walked at each step until it is
## within VIA_NEAR of it.
var plan_via: Vector2 = Vector2.INF
## The way kept between decisions (`walk_round`): its point (Vector2.INF: none) and the goal it was
## found for.
var _way_via: Vector2 = Vector2.INF
var _way_goal: Vector2 = Vector2.INF
## When (its `clock`) it last found no way to `_way_goal`.
var _way_missed_at: float = -INF
## Where a POINT plan walks to (room pixels).
var plan_point: Vector2 = Vector2.ZERO
## Where the run-up (boss plan OB14) found to start its move, between its `want` and its `act`
## (Vector2.INF: cast it from here).
var run_up_point: Vector2 = Vector2.INF
## When (its `clock`) the run-up under way started.
var run_up_since: float = 0.0
var plan_urgent: bool = false
## The planned staff is pressed for the strike of its landing (a fight's; `CastSense.lands`): only
## while that landing would still reach the target (`lands_on`, asked again at the press).
var plan_strike: bool = false
## The planned staff is pressed to get about (`behaviours/hop.gd`): its move goes `plan_turn`
## radians off its aim at the target, as a walk that way at the press sends it.
var plan_hop: bool = false
var plan_turn: float = 0.0
## What the planned staff is aimed at when not `target` (a teammate to heal); null for `target`.
var plan_target: Node2D = null
## A spot on the floor the plan's staff is thrown at instead of a body (INF: none).
var plan_spot: Vector2 = Vector2.INF
## Per behaviour: a staff it picked in `want` for `act`, and a number it keeps (`AIBehaviour`).
var picks: PackedInt32Array = PackedInt32Array()
var memo: PackedFloat32Array = PackedFloat32Array()

# Carrying it out.
var state: State = State.CHASE
## The staff wound up, channelled or cast last (-1 before the first).
var chosen: int = -1
## The windup and rest of the attack under way (0 before the first).
var windup_time: float = 0.0
var recover_time: float = 0.0
## How often it looked for a target (tests count it).
var lookup_count: int = 0

## Its attacks one after another (`AIProfile.attack_plans`, `AIAttackPlans`): which is under way or next
## (-1: none drawn yet), and when (its `clock`) that is due.
var attack_next: int = -1
var attack_due: float = 0.0
## Where in its fixed order it is (`AIProfile.attack_order`; 0 with none).
var attack_step: int = 0
## Whether it has made an attack of its plans since its profile came into force (`EnemyPhase.health_waits` runs from there).
var attack_began: bool = false
## Draws since each attack was last drawn, by its place in the profile's list.
var attack_waits: PackedInt32Array = PackedInt32Array()
## The clock each of its attacks may be made from (`AttackPlan.every`).
var attack_from: PackedFloat64Array = PackedFloat64Array()
## Its big attacks (`AttackPlan.takes_turn`): whether it made the last one among its partners, the time
## (its clock) until which that one's opening lasts, and since when it waits for a partner to take a turn.
var went_last: bool = false
var opening_until: float = -INF
var turn_since: float = 0.0
## What it is open for in State.OPEN (`AttackPlan.opening`): the gesture it does, and for how long in all.
var opened_by: StringName = &""
var opened_for: float = 0.0
## Whom its attack under way has aimed at (`key_of`), a staff each (`AttackPlan.each_another`).
var attack_aimed: PackedInt64Array = PackedInt64Array()
## Which staffs of that attack have begun to wind up, a bit each by their place in it: one that waits (its cooldown)
## has not left yet.
var attack_wound: int = 0
## It takes other stagger than its own while this attack is under way (`AttackPlan.takes_stagger`).
var braced: bool = false
## When (its `clock`) its attacks last held each hand's staff.
var attack_used: PackedFloat64Array = PackedFloat64Array([-INF, -INF, -INF, -INF])
## The staffs it planted that cast on from where they stand (`AIStands`), by hand: the seconds each still does (0: none;
## INF: as long as the attack that planted it goes on), where, along which angle, how fast that turns at the most (radians),
## in what time the turning goes there and back (`StaffPlant.veers`; 0: ever on), for how long it has stood, and the most
## casts it makes there (0: as many as its time allows).
var stand_left: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var stand_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var stand_angle: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var stand_turns: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var stand_veers: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var stand_age: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var stand_casts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## And of those that go round the lights (`LightRound`): which of the profile's attacks each is of (-1: it stands still),
## its place in that attack's staffs, and the cast (from 0) it is at the light for (-1: at none yet),
## and that light (an actor id).
var stand_plan: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var stand_number: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var stand_cast: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var stand_light: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])

var _chosen_sense: CastSense = null
## The intent `think` wrote last (the actor's own, or a bot's spare one), for letting go of holds.
var _last_intent: ActorIntent = null
var _locked_aim: Vector2 = Vector2.DOWN
## How far the attack under way leads its target: `aim_lead()`, read once as it starts winding up
## (its inputs, the profile, the tuning, the room's level and elite or not, hold through an attack),
## and again after a snapshot (`rebuild_derived`).
var _attack_lead: float = 0.0
## The attack under way stopped following its target (its profile's `aim_lock`).
var _aim_locked: bool = false
## Turns: the keys of the foes it aimed at (0: a free row) and when (its `clock`), whether it turns
## after the attack under way, and the foe it turned to (null: none), kept its target until its
## next attack.
var _aimed_keys: PackedInt64Array = PackedInt64Array()
var _aimed_at: PackedFloat32Array = PackedFloat32Array()
var _turn_due: bool = false
var _turn_to: Node2D = null
## Scratch: the open actors' ids, read when it turns.
var _open_ids: PackedInt32Array = PackedInt32Array()
var _state_left: float = 0.0
var _channel_left: float = 0.0
var _decide_left: float = 0.0
var _retarget_left: float = 0.0
var _retarget_offset: float = 0.0
var _grudge_left: float = 0.0
var _looked: bool = false
var _decide_now: bool = true
var _tapped: bool = false
## It lay in wait and was woken (`AIProfile.wakes_within`): it never lies down again.
var _woken: bool = false
var _strafe_side: float = 1.0
## The key of `target` when it was chosen (`Actors.key_of`, N5; NO_KEY for a body of no actor), or 0
## for none; `target` typed when an actor.
var _target_id: int = 0
var _target_actor: Actor = null
## The actor's Face (the actor kit's), for the call's glance; null without one.
var _face: Face = null
## What it saw lying round it at its last look (`look_ground`), made once: scratch, filled and read
## within one decision.
var _ground: GroundSight = GroundSight.new()
## Where the floor round it harms (`look_harm`), made once: scratch, filled and read within one step.
var _cover: CoverSight = CoverSight.new()
## Scratch: the next wave as it was last looked out for (`look_tide`).
var _tide: TideLook = TideLook.new()
## The side (the sign of the cross of its move and the way it turned to) it last turned off harmful
## floor, 0 before the first and once its way is clear again: kept while it walks round a fire, so it
## goes round one way and does not swing between two.
var _steer_side: float = 0.0
## The same for the wells and hazards it last turned round (`_steer_off_keep_outs`), 0 once its way
## is clear of them.
var _keep_side: float = 0.0
## Whether a hazard would hurt it (`ProjectileManager.hazard_hurts_any`), looked at once a step at
## its start (`_look_hazards`), and how far round its middle a hit takes it (`_hazard_round`: its hurt
## shape's, at least its footprint's). Each question then reads only the hazards near what it asks
## (`AISight.in_hazard_near`, `hazard_along_near`, `AIWays.hazard_area`; the owner, 2026-12-17) into
## `_hazards`: scratch, grown once.
var _hazards: PackedInt32Array = PackedInt32Array()
var _hazard_any: bool = false
var _hazard_round: float = 0.0
## When (its `clock`) it may use each relic again by its profile's plans (none yet: the plan's `every`),
## the one it used last, and until when it casts nothing after it.
var _relic_at: Dictionary[StringName, float] = {}
var _relic_used: StringName = &""
var _quiet_until: float = 0.0
## Where it steers its glow while its body is gone (Vector2.INF: it stays), and whether it has looked.
var _landing: Vector2 = Vector2.INF
var _landing_sought: bool = false
## The last call of its team it has heard (`TeamBoard.called_at`).
var _heard_call: float = -INF
## Its slot on the board at its last report and at its last noted attack (-1 for none).
var _report_slot: int = -1
var _attack_slot: int = -1


## Start driving `with_actor` by `with_profile` (null: the shared default). `seed_value` names its
## rolls and staggers its timers.
func setup(with_actor: Actor, with_profile: AIProfile, seed_value: int) -> void:
	actor = with_actor
	profile = with_profile if with_profile != null else AIProfile.fallback()
	dice = seed_value
	rolls = 0
	_retarget_offset = RETARGET_TIME * float(absi(seed_value) % 8) / 8.0
	_strafe_side = 1.0 if seed_value % 2 == 0 else -1.0
	# A body set up knows its face (a possession's end starts its own controller again in a step,
	# and a body in play is asked for no child: perf plan T4-11e); one not set up yet (a test's,
	# out of the tree) is looked through.
	_face = actor.face() if actor.is_set_up() else null
	if not actor.is_set_up():
		for child in actor.get_children():
			if child is Face:
				_face = child as Face
				break
	var count: int = AIBehaviours.all().size()
	if picks.size() != count:
		picks.resize(count)
		memo.resize(count)
	reset()


## After a snapshot gave it its state back: the lead of the attack under way, read again.
func rebuild_derived() -> void:
	_attack_lead = aim_lead() if actor != null and profile != null else 0.0


## A fresh start: no target, no grudge, no attack, no plan; holds let go.
func reset() -> void:
	state = State.LIE if profile != null and profile.wakes_within > 0.0 and not _woken else State.CHASE
	target = null
	_target_id = 0
	_target_actor = null
	grudge = null
	_grudge_left = 0.0
	_turn_due = false
	_turn_to = null
	_aimed_keys.resize(TURN_MEMORY)
	_aimed_at.resize(TURN_MEMORY)
	_aimed_keys.fill(0)
	_aimed_at.fill(0.0)
	_state_left = 0.0
	_looked = false
	_retarget_left = _retarget_offset
	_decide_now = true
	in_harm = false
	harm_exit = Vector2.INF
	harm_clear_at = clock
	_steer_side = 0.0
	_keep_side = 0.0
	_way_via = Vector2.INF
	_way_goal = Vector2.INF
	_way_missed_at = -INF
	_relic_used = &""
	_landing = Vector2.INF
	_landing_sought = false
	behaviour = null
	_stuck_since.fill(INF)
	_clear_plan()
	AIStands.end_all(self)
	AIAttackPlans.unbrace(self)
	_let_go()
	if actor != null:
		actor.lift_staff()
	chosen = -1
	AIAttackPlans.restart(self)
	for i in memo.size():
		memo[i] = -INF


## Think one step of `delta` seconds and write `intent` (the actor's own, or a bot's spare one).
func think(delta: float, intent: ActorIntent) -> void:
	_last_intent = intent
	clock += delta
	_retarget_left -= delta
	_decide_left -= delta
	hurt_left = maxf(hurt_left - delta, 0.0)
	if _grudge_left > 0.0:
		_grudge_left -= delta
		if _grudge_left <= 0.0 or not _is_valid_target(grudge) or _spares(grudge):
			_drop_grudge()
	_track_target()
	_look_hazards()
	intent.move = Vector2.ZERO
	if actor.is_polymorphed():
		if grazing == null:
			# Whatever it was at is over: its attack, its plan, its place among its team's.
			woken()
			reset()
			grazing = AIGrazing.new()
		grazing.step(self, delta, intent)
		return
	grazing = null
	if actor.fade != null and actor.fade.is_tunnelling():
		_steer_under(intent)
		return
	if actor.fade != null and actor.fade.is_fading():
		var used: RelicPlan = _plan_of(_relic_used)
		if used != null:
			# Its quiet begins once it is whole (`_may_press`).
			_quiet_until = clock + delta + used.quiet_seconds
		if actor.is_gone():
			_steer_glow(delta, intent)
			return
	var leader: AIBrain = AICircle.leader(self)
	if leader != null:
		# It circles a body that has it play its attacks: nothing else is its to decide.
		if state != State.CIRCLE:
			_let_go()
			state = State.CIRCLE
		AICircle.play(self, leader, intent)
		return
	if state == State.CIRCLE:
		_let_go()
		_to_chase()
	match state:
		State.LIE:
			_lie()
			return
		State.CHASE:
			if board != null and profile.teamwork > 0.0 and board.called_at(actor.team()) > _heard_call:
				# A teammate called: decide at once whether to join in.
				_heard_call = board.called_at(actor.team())
				_decide_now = true
			if _decide_left <= 0.0 or _decide_now:
				_perceive()
				if _use_relic():
					return
				_decide()
			if AIAttackPlans.begin(self):
				_attack(0.0, intent)
			else:
				_chase(intent)
		State.WINDUP:
			# The cast winds up in Spells; the aim follows the target until it leaves, or until its
			# profile's lock (measured against the wind-up the cast has left, so a chill moves it).
			if not _aim_locked and profile.aim_lock > 0.0 and actor.caster != null and actor.caster.is_winding(chosen) and actor.caster.wind_left(chosen) <= profile.aim_lock:
				_aim_locked = true
				if warns() and actor.events != null:
					actor.events.aim_locked.emit(actor.id, chosen)
			var aimed: Node2D = _aim_node()
			if aimed != null and not _aim_locked:
				_locked_aim = _aim_for(_chosen_sense, Actor.place_of(aimed) - actor.place(), _attack_lead)
			intent.aim = _locked_aim
			_press_on(intent)
			# Its own clock only shows the telegraph's progress, slowed as the wind-up is (a chill,
			# a freeze: `Caster` holds the cast in Spells); the attack goes on once the cast left.
			_state_left = maxf(_state_left - delta * _pace(), 0.0)
			if actor.caster == null or not actor.caster.is_winding(chosen):
				_release(intent)
		State.CHANNEL:
			_channel(delta, intent)
		State.RECOVER:
			intent.aim = _locked_aim
			_press_on(intent)
			_state_left -= delta * _pace()
			if _decide_left <= 0.0 and (profile.dodge > 0.0 or _can_block()):
				# Resting is no promise: a shot about to hit may still make it move.
				_decide_left = _reaction()
				_perceive_threat()
				if threat_time >= 0.0 and threat_time < URGENT_TIME * 2.0:
					_state_left = 0.0
			if _state_left <= 0.0:
				_attack_over()
		State.REPOSITION:
			_state_left -= delta
			# Over once it is shut in (no way round), or can shoot (a hole is no wall to a shot, HR-H2). A planned attack that is due waits for no
			# clear line: against a wall it might look for one for good.
			if AIAttackPlans.begin(self):
				_attack(0.0, intent)
			elif target == null or _state_left <= 0.0 or (shut_in <= 0.0 and _shut_in_now() > 0.0) or (_ground_clear_now(false) and _line_clear()):
				_to_chase()
				_perceive()
				_decide()
				_chase(intent)
			else:
				intent.move = _way_now()
				intent.aim = to_target
		State.TRANSITION:
			_state_left -= delta
			if _state_left <= 0.0:
				_to_chase()
		State.OPEN:
			intent.aim = _locked_aim
			if actor.combat == null or actor.combat.open_left(actor.id) <= 0.0:
				_attack_over()
		State.CALL:
			_call(delta, intent)
		State.ATTACK:
			_attack(delta, intent)
	AIStands.step(self, delta, intent)
	if state != State.OPEN and (profile.most_below != 0.0 or profile.stays_in.has_area() or profile.has_rest() or profile.drives_in or AIStation.goes_next(self)):
		AIStation.steer(self, intent)
	_keep_leash(intent)
	if actor.lies_flat():
		# (It drags itself the way it lies, or not at all.)
		return
	_steer_off_harm(intent)
	_steer_off_keep_outs(intent)


## Another drives its body: found out, it lies down no more.
func woken() -> void:
	_woken = _woken or state == State.LIE


## Lying in wait: nothing is written but the wait, until it wakes; then it stands up (TRANSITION).
func _lie() -> void:
	if _decide_left > 0.0 and hurt_left <= 0.0:
		return
	_decide_left = _reaction()
	if hurt_left > 0.0 or foe_within(actor.place(), profile.wakes_within) or (clock > LIE_ALONE and _is_last_up()):
		_woken = true
		transition(RISE_TIME, null)


## Whether no teammate of its own is up. What belongs to somebody (a soul, a totem) is none: it stands no longer
## than its owner, and an elite's own souls would let it lie for ever.
func _is_last_up() -> bool:
	if board == null or actor.actors == null:
		return true
	for slot in TeamBoard.PLACES:
		var who: int = board.mate(actor.team(), slot)
		var mate: Actor = actor.actors.node_of(who) as Actor if who != actor.id else null
		if mate != null and mate.belongs_to == ActorsScript.NONE:
			return false
	return true


## Use a relic its profile plans for (`AIProfile.relic_plans`, `RelicPlan`), the first the body it drives
## may use now: it has a target, no cast of its is under way (`Caster.is_casting`), and, for one that
## takes it somewhere (`UseEffect.reach`), there is a place to come back (`AILanding`). Returns whether it
## did.
func _use_relic() -> bool:
	if profile.relic_plans.is_empty() or target == null or actor.inventory == null or (actor.caster != null and actor.caster.is_casting()):
		return false
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for plan: RelicPlan in profile.relic_plans:
		if clock < float(_relic_at.get(plan.relic, plan.every)) or ItemUses.refusal(actor, bag, plan.relic) != "":
			continue
		var effect: UseEffect = actor.inventory.use_of(bag, plan.relic).effect
		if effect != null and effect.reach() > 0.0 and not _land(plan, effect.reach(), effect.takes()).is_finite():
			_relic_at[plan.relic] = clock + RELIC_RETRY
			continue
		ItemUses.use(actor, bag, plan.relic, actor.events)
		_relic_at[plan.relic] = clock + plan.every
		_relic_used = plan.relic
		_landing = Vector2.INF
		_landing_sought = false
		_clear_plan()
		return true
	return false


## While its body is gone (`FadeAway`): steer its glow straight to where it comes back, picked as it goes
## from where everyone is then; with nowhere free it stays where it is.
func _steer_glow(delta: float, intent: ActorIntent) -> void:
	intent.move = Vector2.ZERO
	if not _landing_sought:
		_landing_sought = true
		var plan: RelicPlan = _plan_of(_relic_used)
		if plan != null:
			_landing = _land(plan, actor.fade.reach_left(), actor.fade.left + actor.fade.move.in_seconds)
	if _landing.is_finite():
		intent.move = ((_landing - actor.place()) / maxf(actor.fade.gone_speed * delta, 0.0001)).limit_length(1.0)


## While a card has it under the ground (`Tunnel`): it goes for its target's feet and comes up there, letting the
## button go. A body that dodged goes the way it dodged, for as long as it can stay down, when its target is too far.
func _steer_under(intent: ActorIntent) -> void:
	var staff: int = actor.fade.tunnel.staff()
	var up: bool = false
	if target != null:
		var way: Vector2 = Actor.place_of(target) - actor.place()
		if not plan_urgent or not actor.is_gone() or way.length() <= actor.fade.reach_left():
			up = actor.is_gone() and way.length_squared() <= UP_NEAR * UP_NEAR
			intent.move = Vector2.ZERO if up else way.normalized()
		else:
			intent.move = _way_now()
	intent.hold(staff, not up)


## Where a relic used by `plan` takes it, at most `reach` pixels off and `seconds` until it is back: its
## resting place when that is where it goes next, else where a roll says (`AILanding`); Vector2.INF for nowhere.
func _land(plan: RelicPlan, reach: float, seconds: float) -> Vector2:
	var rest: Vector2 = AIStation.rest_spot(self)
	if rest.is_finite() and AIStation.goes_next(self):
		var far: float = actor.place().distance_squared_to(rest)
		var there: bool = far >= AILanding.LEAST_WAY * AILanding.LEAST_WAY and far <= reach * reach and AILanding.serves(actor, rest, plan, profile.most_below, seconds)
		return rest if there else Vector2.INF
	return AILanding.find(actor, plan, profile.most_below, reach, seconds, _roll())


## Its profile's plan for `relic`, or null.
func _plan_of(relic: StringName) -> RelicPlan:
	for plan: RelicPlan in profile.relic_plans:
		if plan.relic == relic:
			return plan
	return null


## True when it may press staff `at` with `within` seconds of wind-up now: the staff is ready, it casts at
## all now, and no attack plan has the staff (`AIAttackPlans`).
func _may_press(within: float, at: int) -> bool:
	return casts_now() and not AIAttackPlans.has(self, at) and actor.caster.cast_ready(within, at)


## Whether a foe of the players may wind up a cast that turns whom it hits: while no player is turned, and no other of
## its team began one a moment ago (`TeamBoard.may_turn`). Whoever turns foes may always.
func may_turn() -> bool:
	if not warns():
		return true
	if actor.actors != null:
		for seat in actor.actors.SEATS:
			var body := actor.actors.node_of(actor.actors.home_of_seat(seat)) as Actor
			if body != null and body.is_polymorphed():
				return false
	return board == null or board.may_turn(actor.team(), actor.id)


## Its profile casts at all, and the quiet after a relic's use (`RelicPlan.quiet_seconds`) is over.
func casts_now() -> bool:
	return clock >= _quiet_until and not profile.holds_fire


## True from the start of a windup until its cast leaves: the attack is coming.
func is_telegraphing() -> bool:
	# Read from the cast itself, so the warning ends the step the cast leaves.
	if state == State.ATTACK or state == State.CIRCLE:
		return warns() and actor.caster != null and (_planned_winding() >= 0 or _digging() >= 0.0)
	return state == State.WINDUP and warns() and actor.caster != null and actor.caster.is_winding(chosen)


## 0.0 at the start of the telegraph, 1.0 when the cast leaves; 0.0 when not telegraphing.
func telegraph_progress() -> float:
	if not is_telegraphing():
		return 0.0
	if state == State.ATTACK or state == State.CIRCLE:
		var at: int = _planned_winding()
		if at < 0:
			return maxf(_digging(), 0.0)
		var whole: float = windup_for(at)
		return clampf(1.0 - actor.caster.wind_left(at) / whole, 0.0, 1.0) if whole > 0.0 else 0.0
	if windup_time <= 0.0:
		return 0.0
	return clampf(1.0 - _state_left / windup_time, 0.0, 1.0)


## The staff the telegraph is for: the one wound up, else the one planned, else 0.
func telegraph_staff() -> int:
	# No actor yet: asked while a snapshot of it in an attack is put back.
	if (state == State.ATTACK or state == State.CIRCLE) and actor != null and actor.caster != null:
		return maxi(_planned_winding(), 0)
	if chosen >= 0:
		return chosen
	return maxi(plan_staff, 0)


## The gesture it does while it is open after an attack (`AttackOpening.cue`; empty: it is not), and how far through
## it it is (0 to 1).
func opens_by() -> StringName:
	return opened_by if state == State.OPEN else &""


func open_progress() -> float:
	if state != State.OPEN or opened_for <= 0.0 or actor == null or actor.combat == null:
		return 0.0
	return clampf(1.0 - actor.combat.open_left(actor.id) / opened_for, 0.0, 1.0)


## The gesture of the dig it winds up now (`PropDig.wind_cue`; empty: none).
func digs_by() -> StringName:
	return AIAttackPlans.current(self).digs.wind_cue if is_digging() else &""


## Whether it winds up an attack that only digs, no staff's.
func is_digging() -> bool:
	return _digging() >= 0.0


## How far an attack that only digs has wound up (0 to 1), below 0 while none does.
func _digging() -> float:
	var plan: AttackPlan = AIAttackPlans.current(self) if state == State.ATTACK else null
	if plan == null or plan.digs == null or not plan.staffs.is_empty() or plan.digs_for <= 0.0:
		return -1.0
	var share: float = attack_since() / plan.digs_for
	return share if share < 1.0 else -1.0


## The hand that winds up now of a planned attack, its own or its leader's (`AICircle`), or -1.
func _planned_winding() -> int:
	return AICircle.winding(self) if state == State.CIRCLE else AIAttackPlans.winding(self)


## False while the actor it drives is on the players' team: an ally gives no warning.
func warns() -> bool:
	return actor == null or actor.team() != ActorsScript.TEAM_WIZARDS


## The windup the next attack of staff `at` would take (seconds): its cast's wind-up, its staff's
## and its cards' (`CastSense.wind_up`; docs/milestones/cast-timing.md), whoever drives it.
func windup_for(at: int) -> float:
	var sense: CastSense = _sense_of(at)
	return sense.wind_up if sense != null else 0.0


## The rest after a cast of staff `at` (seconds).
func rest_for(at: int) -> float:
	return _rest_of(_sense_of(at))


## The rest after a cast of `sense` (seconds; null: none). Before its profile is given (a body a snapshot
## makes again reads its AI's `recover_time` as it writes its state back) at the plain rest scale.
func _rest_of(sense: CastSense) -> float:
	var delay: float = sense.delay if sense != null else 0.0
	var scale: float = profile.rest_scale if profile != null else 1.0
	return snappedf((REST_BASE + minf(delay, 1.0) * 0.5) * scale, TIME_GRAIN)


## Seconds the grudge still lasts (0 for none).
func grudge_left() -> float:
	return maxf(_grudge_left, 0.0) if grudge != null else 0.0


## The actor it drives was hurt by the actor `caster` (any hit): remembered for guarding, and an
## actor of its own team (not itself) earns a grudge, but for the one it belongs to or one that
## belongs to it (a soul and its summoner: their spells spare each other, `set_pass_actor` and
## `set_pass_owned`, but for a cast that only heals) or one its spells pass through: it could never
## hurt it back.
func hurt_by(caster: int) -> void:
	hurt_left = HURT_MEMORY
	if actor == null or caster < 0 or caster == actor.id or actor.actors == null:
		return
	if actor.actors.team_of(caster) != actor.team():
		return
	var attacker: Node2D = actor.actors.node_of(caster) as Node2D
	if attacker == null or attacker == actor or not _is_valid_target(attacker):
		return
	if caster == actor.belongs_to or (attacker is Actor and (attacker as Actor).belongs_to == actor.id):
		return
	if actor.projectiles != null and actor.projectiles.passes_target(actor.id, attacker):
		return
	carry_grudge(attacker, GRUDGE_TIME)


## Chase `attacker` for `seconds`, as if hurt by it just now. Never one it fights beside (`Actor.fights_beside`): those
## hit each other now and then, and go on at the players.
func carry_grudge(attacker: Node2D, seconds: float) -> void:
	if seconds <= 0.0 or not _is_valid_target(attacker) or _spares(attacker):
		return
	grudge = attacker
	_grudge_left = seconds
	_retarget_left = 0.0


## A boss changes phase: stand `seconds`, no attack; the profile `next` from now on (null: keep).
func transition(seconds: float, next: AIProfile) -> void:
	if next != null:
		profile = next
	AIStands.end_all(self)
	AIAttackPlans.unbrace(self)
	_let_go()
	actor.lift_staff()
	AIAttackPlans.restart(self)
	if state == State.OPEN and actor.combat != null:
		actor.combat.open_guard(actor.id, 0.0)
	state = State.TRANSITION
	_state_left = seconds
	_decide_now = true


## Its staffs changed (a new build, a boss's phase): decide again at once.
func staffs_changed() -> void:
	_decide_now = true


## Behaviours ask: does the next cast `sense` reach the target from here (or `other`, when
## given: a teammate)?
func reaches(sense: CastSense, other: Node2D = null) -> bool:
	var far: float = distance if other == null else actor.place().distance_to(Actor.place_of(other))
	var radius: float = _target_radius() if other == null else _radius_of(other)
	if sense.lands and other == null:
		# A jump strikes where it lands, not along its way.
		return lands_on(sense)
	if sense.places and sense.reach <= 0.0 and other == null:
		# What it leaves on the floor serves where it appears, or where it creeps to (a cast that
		# also flies along its aim is judged by its flight).
		return places_on(sense)
	if sense.drops and other == null:
		# A shot that carries a rune or a wall to its end: it hits on the way, or what it carries
		# lands short of the target (`drop_far`); a wall PLACE_GAP short of it at least, across its
		# way, never on it.
		if sense.strikes_at(far, radius):
			return true
		return far >= sense.strikes_from - radius and far <= drop_far(sense) + radius and (not sense.drop_walls or far >= sense.drop_reach + radius + PLACE_GAP)
	if sense.reach > 0.0:
		return sense.strikes_at(far, radius)
	return far <= maxf(sense.close_reach, 24.0) + radius


## Behaviours ask: of its teammates the board has under `TeamBoard.HURT` (itself not), the most
## hurt that a cast of `sense` reaches along a clear line, or null.
func hurt_mate(sense: CastSense) -> Actor:
	if actor.actors == null:
		return null
	var team: int = actor.team()
	var best: Actor = null
	var lowest: float = TeamBoard.HURT
	# Its ward first (no brain reports a wizard on the board): a teammate as any other.
	var kept: Actor = ward_body() as Actor
	if kept != null and kept != actor and _is_valid_target(kept) and kept.team() == team and health_of(kept) < lowest and _heals_to(sense, kept):
		best = kept
		lowest = health_of(kept)
	if board == null:
		return best
	for slot in TeamBoard.PLACES:
		var who: int = board.mate(team, slot)
		if who < 0 or who == actor.id or board.mate_health(team, slot) >= TeamBoard.HURT:
			continue
		if actor.actors.team_of(who) != team:
			continue
		var mate: Actor = actor.actors.node_of(who) as Actor
		if mate == null or not _is_valid_target(mate):
			continue
		var share: float = health_of(mate)
		if share >= lowest or not _heals_to(sense, mate):
			continue
		best = mate
		lowest = share
	return best


## Whether a cast of `sense` reaches the teammate `mate` from here, along a clear line for an aimed one.
func _heals_to(sense: CastSense, mate: Actor) -> bool:
	if not reaches(sense, mate):
		return false
	var width: float = minf(sense.radius, FIRE_WIDTH_MOST)
	return sense.reach <= 0.0 or AISight.fire_clear(actor.projectiles, actor.place() + actor.body_offset, mate.place() + mate.body_offset, width, _fire_short(mate, width))


## Behaviours ask: its ward (`ward`) while it is a body in play (downed too: it stays by it) and its
## profile keeps a leash, else null.
func ward_body() -> Node2D:
	if ward == null or profile == null or profile.leash <= 0.0 or not TreeLater.in_play(ward):
		return null
	return ward


## Behaviours ask: whether `point` is within its leash of its ward, or no farther from it than it
## stands now (a way back is always fine); true with no ward.
func within_leash(point: Vector2) -> bool:
	var by: Node2D = ward_body()
	if by == null:
		return true
	var feet: Vector2 = Actor.place_of(by)
	var far: float = point.distance_squared_to(feet)
	return far <= profile.leash * profile.leash or far <= actor.place().distance_squared_to(feet)


## Its walk goes no farther from its ward once it is at its leash: the part of it going out is taken off.
func _keep_leash(intent: ActorIntent) -> void:
	if intent.move == Vector2.ZERO:
		return
	var by: Node2D = ward_body()
	if by == null:
		return
	var out: Vector2 = actor.place() - Actor.place_of(by)
	if out.length_squared() < profile.leash * profile.leash:
		return
	var way: Vector2 = out.normalized()
	var along: float = intent.move.dot(way)
	if along > 0.0:
		intent.move -= way * along


## Behaviours ask: whether a cast of `sense` would hurt the target from here now: it harms, is not
## held, reaches the target along a clear line (an aimed one), and is no blast that would catch
## itself (`blast_on_caster`, a Pulse's; or one going off nearer than `blast_margin` past its rim).
## For a body that hops (`hops()`) whose staffs list no uses, of its casts that move it only its
## `strike_staff`'s.
## Whether the staff is ready is the caller's question (`ready`).
func can_fire(sense: CastSense, at: int, blast_margin: float) -> bool:
	if target == null or sense == null or sense.empty or not sense.harms() or holding[at] != 0:
		return false
	if sense.moves_caster and uses[at] == 0 and at != strike_staff and hops():
		# A body that hops keeps its lesser moves for getting about (`behaviours/hop.gd`), unless its
		# data says what the staff is for.
		return false
	if not reaches(sense):
		return false
	if sense.blast_on_caster or (sense.blast > 0.0 and not sense.moves_caster and distance < sense.blast + blast_margin):
		return false
	return sense.reach <= 0.0 or line_clear


## Behaviours ask: the floors that lend elements to spells (`Entities.floors`), none without the service.
func floors() -> Array[FloorLends]:
	return entities.floors if entities != null else NO_FLOORS


## Behaviours ask: what staff `at` casts next, when it is for the behaviour whose use has the bit
## `use_bit` (`AIBehaviour.use_bit`): the staff's data lists no uses, or names that one
## (`StaffCards.uses`); null for a staff kept for other uses. The one place a staff's uses are
## asked: every behaviour that presses a staff reads its staffs through here, then judges the cast
## itself (reach, mana, a landing that hits).
func offered(at: int, use_bit: int) -> CastSense:
	return senses[at] if uses[at] == 0 or uses[at] & use_bit != 0 else null


## Behaviours ask: whether some staff a fight may press would hurt the target from here
## (`can_fire`), ready or not.
func can_hurt(blast_margin: float) -> bool:
	for at in staff_count:
		if can_fire(offered(at, StaffUses.FIGHT_BIT), at, blast_margin):
			return true
	return false


## Behaviours ask: true for a body that has a Mover but does not walk (its speed is 0, an enemy's
## `move_speed`) and holds a staff whose next cast moves it, and that may be used to hop
## (`offered`): it gets about by those moves (`behaviours/hop.gd`), as read at its last decision.
func hops() -> bool:
	if actor == null or actor.mover == null or actor.mover.speed > 0.0:
		return false
	for at in staff_count:
		var sense: CastSense = offered(at, StaffUses.HOP_BIT)
		if sense != null and not sense.empty and sense.moves_caster:
			return true
	return false


## True when staff `at`'s move is more of a strike than staff `than`'s: one its data lists uses for
## (it is for fighting, or it would not be asked) before one with no list; then the one that costs
## more mana (a cast's cost counts all its cards, what its triggers fire too, which its `damage` does
## not), then the one that deals more, then the one that reaches farther (`strike_far`).
func _strikes_more(at: int, than: int) -> bool:
	if (uses[at] != 0) != (uses[than] != 0):
		return uses[at] != 0
	var sense: CastSense = senses[at]
	var other: CastSense = senses[than]
	if sense.mana != other.mana:
		return sense.mana > other.mana
	if sense.damage != other.damage:
		return sense.damage > other.damage
	return strike_far(sense) > strike_far(other)


## Behaviours ask: how far a cast that moves its caster and hurts reaches a target from where it is
## cast: its homing reach, else its way.
static func strike_far(sense: CastSense) -> float:
	return sense.home_reach if sense.home_reach > 0.0 else maxf(sense.move_reach, sense.close_reach)


## Behaviours ask: the side (1 or -1) it turns a hop to first, its own for good (as it strafes).
func hop_side() -> float:
	return _strafe_side


## Behaviours ask: where a jump of `sense` (`CastSense.lands`; a move's whole way for any other)
## pressed now would set its body down: its length along its aim at the target turned by `turn`
## radians, short of a wall and never out of a sealed fight (`Mover.jump_goal`).
func landing(sense: CastSense, turn: float = 0.0) -> Vector2:
	var from: Vector2 = actor.place()
	var way: Vector2 = _then(sense) - from
	way = way.normalized() if way.length_squared() > 1.0 else actor.aim
	var goal: Vector2 = from + DMath.rotated(way, turn) * (sense.land_reach if sense.lands else sense.move_reach)
	return actor.mover.jump_goal(from, goal) if actor.mover != null else goal


## Behaviours ask: whether the strike of a jump of `sense` (`CastSense.lands`) pressed now would
## reach the target: its landing within its strike of where the target will be then (`_then`; the
## slack is `reaches`' own, 0.95 of the strike plus the target's body). One that homes lands on a
## target within its homing reach, so that reach is the question. Never one that lands in a hazard
## that would hurt it (`move_clear`). Read from where the two stand now, not from the last decision:
## it is asked again at the press.
func lands_on(sense: CastSense) -> bool:
	if target == null or sense == null or not sense.lands:
		return false
	var from: Vector2 = actor.place()
	if sense.steers and (not _is_rested_under() or not _ground_clear_now()):
		# Its way under the ground is a walk: not into a wall, a pit or a prop.
		return false
	if sense.home_reach > 0.0:
		# One that homes sets it down by the target: not where that is in a hazard that hurts it.
		return from.distance_to(Actor.place_of(target)) <= sense.home_reach * 0.95 and move_clear(sense, from, Actor.place_of(target))
	var end: Vector2 = landing(sense)
	return end.distance_to(_then(sense)) <= sense.land_radius * 0.95 + _target_radius() and move_clear(sense, from, end)


## Behaviours ask: whether a cast of `sense` that leaves a still thing on the floor a step ahead of it
## (`CastSense.places`: a rune, a wall) serves against the target from here (README, "Placing").
## Never without a clear line to the target (`line_clear`): with a wall near, the thing would be
## put down at its own feet (`SpellLaunches._placed_at`). A wall (`CastSense.place_walls`) serves on
## the target (it rises within its `place_reach` of it, as before), or across the line between the
## two (`places_cover`): it stops the target's shots. Any other
## (a rune) serves on a target within its `place_reach`, or homing within that and its
## `creep_reach`: it creeps on toward the target.
func places_on(sense: CastSense) -> bool:
	if target == null or sense == null or not sense.places or not line_clear:
		return false
	if sense.place_walls:
		return distance <= maxf(sense.place_reach, 24.0) + _target_radius() or places_cover(sense)
	return distance <= place_far(sense) * 0.95 + _target_radius()


## Behaviours ask: whether a cast of `sense` that places a wall (`CastSense.place_walls`) would rise
## across the line between it and the target, the target PLACE_GAP past it and within
## PLACE_COVER_REACH or its band's far edge: cover, not a hit (`places_on`).
func places_cover(sense: CastSense) -> bool:
	if sense == null or not sense.place_walls:
		return false
	return distance >= sense.place_reach + _target_radius() + PLACE_GAP and distance <= maxf(PLACE_COVER_REACH, fight_far)


## How far from its caster a cast of `sense` that places (`CastSense.places`) still serves against
## a target: where it appears, and how far it then creeps (`places_on`); at least 24 px, as any
## cast that is not aimed.
static func place_far(sense: CastSense) -> float:
	return maxf(sense.place_reach + sense.creep_reach, 24.0)


## How far off a target may stand for what a shot of `sense` carries to its end (`CastSense.drops`)
## to serve, the shot flying straight at it (README, "Placing"): a wall within DROP_WALL_FAR past
## where it rises (across the shot's way, between the two); a rune within DROP_NEAR of where it lands,
## or farther by its creep. Nearer than the shot's end the shot hits the target instead.
static func drop_far(sense: CastSense) -> float:
	if sense.drop_walls:
		return sense.drop_reach + DROP_WALL_FAR
	return sense.drop_reach + maxf(sense.drop_creep * 0.95, DROP_NEAR)


## Where a body holding a ready cast of `sense` that places would stand from its target, near and
## far (pixels; ZERO for a cast that sets no such place): a rune that creeps within PLACE_STEP_IN of
## where it serves; a shot that carries a wall where the wall rises PLACE_GAP short of the target and
## no more than PLACE_STEP_IN of DROP_WALL_FAR; one that carries a rune about where it lands, out to
## PLACE_STEP_IN of its creep.
static func lay_window(sense: CastSense) -> Vector2:
	if sense == null:
		return Vector2.ZERO
	if sense.drops:
		if sense.drop_walls:
			# DROP_NEAR more for the target's body, so its near edge is where the wall serves.
			return Vector2(sense.drop_reach + PLACE_GAP + DROP_NEAR, sense.drop_reach + DROP_WALL_FAR * PLACE_STEP_IN)
		return Vector2(maxf(sense.drop_reach - DROP_NEAR, 0.0), sense.drop_reach + maxf(sense.drop_creep * PLACE_STEP_IN, DROP_NEAR))
	if sense.places and sense.reach <= 0.0 and not sense.place_walls and sense.creep_reach > 0.0:
		return Vector2(0.0, place_far(sense) * PLACE_STEP_IN)
	return Vector2.ZERO


## Where the target's feet will be when a jump of `sense` pressed now comes down: where they are,
## led by its walk over the cast's wind-up and flight as far as this brain leads (`aim_lead()`).
func _then(sense: CastSense) -> Vector2:
	var at: Vector2 = Actor.place_of(target)
	if _target_actor != null and sense != null:
		at += _target_actor.velocity * (sense.wind_up + sense.land_time) * aim_lead()
	return at


## Behaviours ask: of its teammates (the actor table's, on its team; itself not), the nearest that
## is downed (`Actor.is_downed`: a revive's to bring back, not one only falling), or null. The
## table's ids are walked lowest first, so a tie goes to the lowest id on every machine.
func downed_mate() -> Actor:
	var table: ActorsScript = actor.actors
	if table == null:
		return null
	var team: int = actor.team()
	var count: int = table.open_ids(_open_ids)
	var best: Actor = null
	var best_far: float = INF
	# The places read once for the loop (the body table's rows: an Actor's row is its place).
	var here: Vector2 = actor.place()
	var places: PackedVector2Array = table.places
	for n in count:
		var id: int = _open_ids[n]
		if id == actor.id or table.team_of(id) != team:
			continue
		var mate: Actor = table.node_of(id) as Actor
		if mate == null or not TreeLater.in_play(mate) or not mate.is_downed() or mate.is_dying():
			continue
		var far: float = here.distance_squared_to(places[id])
		if far < best_far:
			best = mate
			best_far = far
	return best


## Behaviours ask: how many foes it may target (open actors of another team, `Actors.is_foe`, that
## `can_target`; a totem among them) stand within `radius` of `point` (their place, the body table's
## row), its target among them: how many a pull round there would drag (a fight's `pulls`). The
## table's ids are walked lowest first.
func foes_round(point: Vector2, radius: float) -> int:
	var table: ActorsScript = actor.actors
	if table == null:
		return 0
	var team: int = actor.team()
	var count: int = table.open_ids(_open_ids)
	var places: PackedVector2Array = table.places
	var reach_squared: float = radius * radius
	var found: int = 0
	for n in count:
		var id: int = _open_ids[n]
		if id == actor.id or not ActorsScript.is_foe(team, table.aim_team_of(id)):
			continue
		var node: Node2D = table.node_of(id) as Node2D
		if node == null:
			continue
		# The row first (cheap; an Actor's place), then whether it is a target at all.
		var at: Vector2 = places[id] if node is Actor else Actor.place_of(node)
		if at.distance_squared_to(point) <= reach_squared and can_target(node):
			found += 1
	return found


## Behaviours ask: whether an actor of another team stands within `radius` of `point` (a body's
## middle; `Projectiles.nearest_target`, as the target is found). One still spawning in counts (it
## is a foe a moment later), one dying does not.
func foe_within(point: Vector2, radius: float) -> bool:
	if actor.projectiles == null:
		return false
	var found: Node2D = actor.projectiles.nearest_target(point, radius, ProjectileManagerScript.ACTOR_LAYERS, actor, null, actor.team())
	if found == null or not is_instance_valid(found):
		return false
	var other: Actor = found as Actor
	return other == null or not other.is_dying()


## Behaviours ask: the health of `body` now, a share of its most (1 without Health).
static func health_of(body: Actor) -> float:
	var life: Health = body.health_hit() if body != null else null
	if life == null or life.max_health <= 0.0:
		return 1.0
	return life.health / life.max_health


## Behaviours ask: a way to cover from the target within reach (a wall between), or ZERO.
func cover_from_target() -> Vector2:
	if actor == null or target == null:
		return Vector2.ZERO
	return AISight.cover(actor.projectiles, actor.place(), Actor.place_of(target), COVER_PROBE, actor.hovers_on())


## Behaviours ask: how keen the team leaves it to start an attack now (1: as keen as it is; less
## just after a teammate started one, so a barrage reads as a sequence: `TeamBoard`).
func team_beat() -> float:
	if board == null or actor == null:
		return 1.0
	return board.beat(actor.team(), actor.id, profile.teamwork, actor.place())


## Behaviours ask: how far round its target its slot is from where it stands (radians, 0 to PI);
## 0 with no slot to keep (alone on it, or no teamwork).
func slot_off() -> float:
	if attackers < 2 or target == null or to_target == Vector2.ZERO:
		return 0.0
	return absf(angle_difference(DMath.angle(-to_target), slot_angle))


## Behaviours ask: the way to its slot round the target, at the middle of its band (turning round
## the target at most SLOT_TURN at a time, so it walks round and not through), or ZERO with no
## slot to keep.
func slot_way() -> Vector2:
	if attackers < 2 or target == null or band_max <= 0.0 or to_target == Vector2.ZERO:
		return Vector2.ZERO
	var now: float = DMath.angle(-to_target)
	var turn: float = clampf(angle_difference(now, slot_angle), -SLOT_TURN, SLOT_TURN)
	var point: Vector2 = Actor.place_of(target) + DMath.from_angle(now + turn) * (band_min + band_max) * 0.5
	var way: Vector2 = point - actor.place()
	return way.normalized() if way.length_squared() > 1.0 else Vector2.ZERO


## Behaviours ask: how far a move of `sense` (one that runs it along, a dash) would run from where
## it stands at the target before a wall or a blocking body's ground holds it up (pixels, at most
## its `move_reach`; boss plan OB14, the run-up).
func run_here(sense: CastSense) -> float:
	if target == null or sense == null:
		return 0.0
	return AISight.run_along(actor.projectiles, actor.place(), to_target, sense.move_reach, actor.wall_radius(), actor.hovers_on())


## Behaviours ask: where to stand to run a move of `sense` at the target the longest way (a wall's
## foot facing the open room, `AISight.run_up_spot`), and how far it would run from there: a
## Vector3 of the place (x, y) and the run (z); z is -1 when there is no such place.
func run_up(sense: CastSense) -> Vector3:
	if target == null or sense == null:
		return Vector3(0.0, 0.0, -1.0)
	var radius: float = actor.wall_radius()
	var spot: Vector2 = AISight.run_up_spot(actor.projectiles, actor.place(), Actor.place_of(target), sense.move_reach, radius, actor.hovers_on())
	if spot == Vector2.INF:
		return Vector3(0.0, 0.0, -1.0)
	var run: float = AISight.run_along(actor.projectiles, spot, Actor.place_of(target) - spot, sense.move_reach, radius, actor.hovers_on())
	return Vector3(spot.x, spot.y, run)


## Behaviours ask: a little more keenness to fight a target few of its team attack (teamwork).
func spread_bonus() -> float:
	if attackers <= 0:
		return 0.0
	return profile.teamwork * SPREAD_BONUS / float(attackers)


## Behaviours ask: what lies within `reach` of its feet (items I9: a `GroundSight`, the nearest
## first, each with whether it is in reach to take), asked of the ground through the bus
## (`ground_looked`), never of the Items area; empty with no bus. Filled anew at each look.
func look_ground(reach: float) -> GroundSight:
	_ground.clear()
	if actor != null and actor.events != null:
		actor.events.ground_looked.emit(actor.id, actor.place(), reach, _ground)
	return _ground


## Behaviours ask: what its last look saw (`look_ground`'s sight, as it was filled), without looking
## again: a behaviour's `act` reads what its `want` looked at in the same decision.
func seen_ground() -> GroundSight:
	return _ground


## Behaviours ask: where the floor within `reach` of its feet would harm it (GC7: a `CoverSight`),
## asked of the cover through the bus (`cover_danger_looked`), never of the cover area; empty with no
## bus. Filled anew at each look.
func look_harm(reach: float) -> CoverSight:
	_cover.clear()
	if actor != null and actor.events != null:
		actor.events.cover_danger_looked.emit(actor.id, actor.place(), reach, _cover)
	return _cover


## When the next wave of its room's tide is where it stands, and which way it runs (`tide_looked`). Filled anew at
## each look.
func look_tide() -> TideLook:
	_tide.clear()
	if actor != null and actor.events != null:
		actor.events.tide_looked.emit(actor.id, actor.place(), _tide)
	return _tide


## Behaviours ask: take the item `item` off the ground now (`actor_take_requested`: the Items area
## gives it to its Inventory as the pickup rule says, if it lies in reach and there is room).
func take_item(item: int) -> void:
	if actor != null and actor.events != null:
		actor.events.actor_take_requested.emit(actor.id, item)


## Behaviours ask: walk round the wall or prop in the line for a while (REPOSITION): to a step
## near from which a shot would reach the target (`AISight.flank`), else its way to it over the
## ground (`walk_round`).
func reposition() -> void:
	plan_move = Move.WAY
	plan_way = Vector2.ZERO
	if target != null:
		var width: float = _fire_width()
		plan_way = AISight.flank(actor.projectiles, actor.place(), _walk_goal(), _target_body(), actor.body_offset, DETOUR_PROBE, width, _fire_short(target, width), actor.hovers_on(), _fires_low())
	if plan_way == Vector2.ZERO:
		walk_round(_walk_goal())
	state = State.REPOSITION
	_state_left = REPOSITION_TIME


# --- perceiving ---


func _track_target() -> void:
	var lost: bool = false
	if _target_id != 0:
		if _target_actor != null:
			# (Lost too: one it fights beside, that a player possessed until now.)
			lost = TreeLater.is_gone(_target_actor) or _target_actor.is_down() or _target_actor.is_dying() or _target_actor.is_hidden() or _spares(_target_actor)
		else:
			lost = not _is_valid_target(target)
	if _retarget_left <= 0.0 or lost or not _looked:
		_retarget_left = RETARGET_TIME if _looked else _retarget_offset
		_looked = true
		var before: int = _target_id
		target = _find_target()
		_target_id = key_of(target)
		_target_actor = target as Actor
		if _target_id != before:
			_decide_now = true


## The identity of the body `body` (online-ready N5): its actor's key (`Actors.key_of`), NO_KEY for a
## body that is no open actor, 0 for none.
func key_of(body: Node2D) -> int:
	if body == null:
		return 0
	var as_actor: Actor = body as Actor
	if as_actor != null and actor != null and actor.actors != null:
		var key: int = actor.actors.key_of(as_actor.id)
		if key != 0:
			return key
	return NO_KEY


func _perceive() -> void:
	_decide_left = _reaction()
	_decide_now = false
	# Its staffs first: the line of fire is as wide as its shots (`_fire_width`).
	_read_staffs()
	if target != null:
		to_target = Actor.place_of(target) - actor.place()
		distance = to_target.length()
		ground_clear = _ground_clear_now()
		# A hole or a pond is no wall to a shot (HR-H2): the line of fire minds only ground shots stop at.
		line_clear = ((ground_clear and not actor.hovers_on()) or _ground_clear_now(false)) and _line_clear()
		_note_attack()
		if _skip_stuck():
			# A staff moved on: what it casts now, and the band that gives.
			_read_staffs()
	else:
		to_target = Vector2.ZERO
		distance = 0.0
		# No foe: nothing is stuck, and a stuck time starts again with the next one.
		_stuck_since.fill(INF)
		line_clear = true
		ground_clear = true
		attackers = 0
	shut_in = _shut_in_now()
	health_fraction = health_of(actor)
	if board != null:
		_report_slot = board.report(actor.team(), actor.id, actor.place(), health_fraction, _report_slot)
	_perceive_threat()
	_perceive_harm()


## `shut_in` now.
func _shut_in_now() -> float:
	return actor.projectiles.shut_in(actor.place()) if actor.projectiles != null else 0.0


func _perceive_threat() -> void:
	threat_time = -1.0
	threat_away = Vector2.ZERO
	if actor.projectiles == null or (profile.dodge <= 0.0 and not _can_block()):
		return
	var radius: float = (actor.hurtbox.outer_radius() if actor.hurtbox != null else 8.0) + DODGE_MARGIN
	threat_time = actor.projectiles.threat(actor.place() + actor.body_offset, radius, actor.team(), actor.id, DODGE_HORIZON)
	threat_away = actor.projectiles.threat_away
	if threat_time < 0.0:
		_read_telegraph()
	if threat_time >= 0.0 and profile.dodge > 0.0 and profile.randomness > 0.0 and _roll() < profile.randomness * 0.3:
		# Sometimes it sees the shot late.
		threat_time = -1.0


## Whether it stands in harmful cover, and the nearest cell's middle out of it that its body can
## stand on and walk to in a line (`harm_exit`, `AISight.stand_clear` and `walk_clear`; on a tie the
## first in row order, the topmost). A cell by a wall whose middle its body cannot reach is no exit:
## a big body in cobwebs in a corner would walk into the wall for ever, keener than any fight
## (`evade`). In it longer than HARM_GIVE_UP, none: it fights or walks as it would.
func _perceive_harm() -> void:
	in_harm = false
	harm_exit = Vector2.INF
	var at: Vector2 = actor.place()
	var sight: CoverSight = look_harm(HARM_EXIT_LOOK)
	if not sight.harms(at):
		harm_clear_at = clock
		return
	in_harm = true
	if clock - harm_clear_at > HARM_GIVE_UP:
		return
	var radius: float = actor.wall_radius()
	var best: float = INF
	for y in range(sight.origin.y, sight.origin.y + sight.rows):
		for x in range(sight.origin.x, sight.origin.x + sight.columns):
			var cell := Vector2i(x, y)
			if sight.harms_cell(cell):
				continue
			var middle: Vector2 = sight.world_middle(cell)
			var far: float = middle.distance_squared_to(at)
			if far < best and AISight.stand_clear(actor.projectiles, middle, radius, actor.hovers_on()) and AISight.walk_clear(actor.projectiles, at, middle, actor.hovers_on()):
				best = far
				harm_exit = middle


## With teamwork, it notes its target on the board and reads its slot round it (`TeamBoard`).
func _note_attack() -> void:
	if board == null or profile.teamwork <= 0.0:
		attackers = 0
		return
	var team: int = actor.team()
	_attack_slot = board.note_attack(team, actor.id, _target_id, Actor.place_of(target), actor.place(), _attack_slot)
	attackers = board.attackers(team, _attack_slot, actor.id)
	slot_angle = board.slot_angle(team, _attack_slot) if attackers > 0 else 0.0


## Its target winds up a cast aimed at it (a telegraph is there to be read, as a person reads it):
## a threat about TELEGRAPH_THREAT seconds off, the way off its line on the side it already is.
func _read_telegraph() -> void:
	if _target_actor == null or _target_actor.controller == null or not _target_actor.controller.is_telegraphing():
		return
	var from_it: Vector2 = actor.place() - _target_actor.place()
	if from_it == Vector2.ZERO or _target_actor.aim.dot(from_it.normalized()) < TELEGRAPH_AIM:
		return
	threat_time = TELEGRAPH_THREAT
	var side: Vector2 = from_it - _target_actor.aim * from_it.dot(_target_actor.aim)
	threat_away = side.normalized() if side.length_squared() > 1.0 else _target_actor.aim.orthogonal() * _strafe_side


## True when some staff's next cast stops shots (so shots coming are worth looking for).
func _can_block() -> bool:
	for at in staff_count:
		if senses[at] != null and senses[at].blocks:
			return true
	return false


## A ready staff a fight may press whose next cast hurts but does not serve from where it stands
## (`serves_here`: out of its reach, or a payload its shot carries would land past the target) while
## the cast after it would (`Caster.sense_after_next`) is stuck; stuck SKIP_AFTER seconds (time to
## walk where it serves, `lay_window`), it passes that cast over (`Caster.skip_cast`, as if cast: its
## delay runs, the staff's cooldown too when it ends the cycle, nothing leaves or is paid) and casts
## the next once that is ready (README, "Skipping"). True when a staff moved on. Asked at each decision.
func _skip_stuck() -> bool:
	var caster: Caster = actor.caster
	var moved: bool = false
	for at in _stuck_since.size():
		var sense: CastSense = offered(at, StaffUses.FIGHT_BIT) if at < staff_count else null
		var stuck: bool = sense != null and ready[at] != 0 and sense.harms() and not serves_here(sense, at)
		if stuck:
			stuck = serves_here(caster.sense_after_next(at), at)
		if not stuck:
			_stuck_since[at] = INF
		elif _stuck_since[at] == INF:
			_stuck_since[at] = clock
		elif clock - _stuck_since[at] >= SKIP_AFTER and caster.skip_cast(at):
			_stuck_since[at] = INF
			moved = true
	return moved


## Behaviours ask: whether a cast of `sense` by staff `at` serves against the target from where it
## stands: it can be fired at it (`can_fire`), and what its shot carries to its end
## (`CastSense.drops`) would land short of the target, not past it (`lay_window`'s near edge).
func serves_here(sense: CastSense, at: int) -> bool:
	if not can_fire(sense, at, BLAST_MARGIN):
		return false
	return not sense.drops or distance >= lay_window(sense).x


## What each staff casts next, which are ready and the range band they give.
func _read_staffs() -> void:
	var caster: Caster = actor.caster
	staff_count = caster.staff_count if caster != null else 0
	band_min = 0.0
	band_max = 0.0
	laying = false
	fight_far = 0.0
	var best: float = 0.0
	# Where the farthest-reaching begins to strike and its blow comes down (`CastSense.blow_at`).
	var from: float = 0.0
	var blow: float = 0.0
	var blast: float = 0.0
	# Where a ready placing would have it stand (`lay_window`; ZERO for none): the farthest one.
	var lay: Vector2 = Vector2.ZERO
	strike_staff = -1
	var fight: int = StaffUses.FIGHT_BIT
	for at in senses.size():
		var sense: CastSense = caster.next_cast_sense(at) if at < staff_count else null
		senses[at] = sense
		holding[at] = 1 if sense != null and caster.is_holding(at) else 0
		var entry: StaffCards = EnemyBase.entry_in(actor.staff_entries(), at, caster.staff_of(at)) if sense != null and actor.data != null else null
		uses[at] = PLANNED if sense != null and AIAttackPlans.has(self, at) else (entry.use_mask() if entry != null else 0)
		# The sense just read is the one `windup_for` would read again.
		ready[at] = 1 if sense != null and not sense.empty and _may_press(sense.wind_up, at) and (not sense.turns or may_turn()) else 0
		if sense == null or sense.empty or not sense.harms() or (uses[at] != 0 and uses[at] & fight == 0):
			# Nothing a fight may press, or an attack's own (`AIAttackPlans`), whatever the distance: it
			# gives no range band and is no strike.
			continue
		if sense.moves_caster:
			if holding[at] == 0 and (strike_staff < 0 or _strikes_more(at, strike_staff)):
				strike_staff = at
			continue
		var reach: float = sense.reach if sense.reach > 0.0 else sense.close_reach
		if sense.places and sense.reach <= 0.0 and not sense.place_walls and sense.creep_reach > 0.0:
			# A rune that creeps serves from farther off (`places_on`).
			reach = maxf(reach, place_far(sense))
		if ready[at] != 0 and holding[at] == 0 and lay_window(sense).y > lay.y:
			# What its shot carries serves past its end (`drop_far`): its band, while it is ready.
			lay = lay_window(sense)
		if reach > best:
			best = reach
			from = sense.stands_from
			blow = sense.blow_at
		blast = maxf(blast, sense.blast)
	if best > 0.0:
		# The bolder, the nearer it fights: a slow shot from afar is easy to dodge.
		band_max = best * (0.95 - 0.35 * profile.aggression)
		band_min = clampf(best * (0.75 - 0.6 * profile.aggression), 0.0, band_max * 0.9)
		if blow > 0.0:
			# A blow that comes down on one spot: it need come no nearer than that, and steps back from who is
			# nearer than the blow and its burst strike.
			band_max = maxf(band_max, blow)
			band_min = clampf(from - _target_radius(), band_min, band_max * 0.9)
		fight_far = band_max
		if lay.y > 0.0 and (band_max > lay.y or lay.x > 0.0):
			# A ready placing it would lay from nearer than it keeps: it steps in to lay it, and back
			# out once it is down; one its shot carries, from where it lands short of the target
			# (README, "Placing").
			band_max = lay.y
			band_min = clampf(maxf(minf(band_min, band_max * 0.75), lay.x), 0.0, band_max * 0.9)
			laying = true
		if blast > 0.0:
			band_min = minf(maxf(band_min, blast + 12.0), band_max)
		# It keeps no farther off than its planned attacks reach, or it would never make one.
		var plans_reach: float = profile.attack_reach() * PLANS_REACH
		if plans_reach > 0.0 and band_max > plans_reach:
			band_max = plans_reach
			band_min = minf(band_min, band_max * 0.75)
	elif profile.stands_off > 0.0:
		band_min = profile.stands_off
		band_max = band_min + STANDS_OFF


# --- deciding ---


func _decide() -> void:
	var list: Array[AIBehaviour] = AIBehaviours.all()
	var best: AIBehaviour = null
	var best_want: float = 0.0
	var second: AIBehaviour = null
	var second_want: float = 0.0
	for candidate: AIBehaviour in list:
		var wanted: float = candidate.want(self)
		if wanted <= 0.0:
			continue
		if candidate == behaviour:
			wanted += profile.commitment * 0.3
		if wanted > best_want:
			second = best
			second_want = best_want
			best = candidate
			best_want = wanted
		elif wanted > second_want:
			second = candidate
			second_want = wanted
	# Standing in harmful cover with a way out, it takes no chance (GC7): it does not roll.
	if second != null and not (in_harm and harm_exit != Vector2.INF) and second_want >= best_want * 0.7 and _roll() < profile.randomness * 0.5:
		best = second
	behaviour = best
	_clear_plan()
	if best != null:
		best.act(self)
	_steer()


## A walk at the target, or to a point while it has one, that a wall, a blocking body's ground (a
## pillar) or a hole would hold up goes its way over the ground instead (`walk_round`; boss plan OB14,
## decision 36; the owner, 2026-12-10), looked at again at its next decision. An urgent one (a dodge)
## goes as it is.
func _steer() -> void:
	if plan_urgent or target == null or actor.projectiles == null:
		return
	var goal: Vector2 = Vector2.INF
	if plan_move == Move.TOWARD and (not ground_clear or not AISight.walk_clear(actor.projectiles, actor.place(), _walk_goal(), actor.hovers_on())):
		goal = _walk_goal()
	elif plan_move == Move.POINT and not AISight.walk_clear(actor.projectiles, actor.place(), plan_point, actor.hovers_on()):
		goal = plan_point
	if goal == Vector2.INF:
		return
	walk_round(goal)


## Behaviours ask: walk to `goal` over the ground (a WAY plan): at the point of its way found round
## walls, props' ground, holes, the void and the hazards that would hurt it (`AIWays.toward`), else, with no way found, the way of the
## eight probed that heads nearest it (`AISight.detour`). The way found last is kept while it still
## serves (`_way_serves`), so a way is looked for again only now and then.
func walk_round(goal: Vector2) -> void:
	plan_move = Move.WAY
	var from: Vector2 = actor.place()
	if not _way_serves(from, goal):
		var count: int = 0
		if _hazard_any:
			count = actor.projectiles.hazards_hurting_in(actor, _hazards, AIWays.hazard_area(actor.projectiles, from, goal, actor.wall_radius(), _hazard_round, actor.body_offset))
		_way_via = AIWays.toward(actor.projectiles, from, goal, actor.wall_radius(), _hazards, count, _hazard_round, actor.body_offset, actor.hovers_on())
		_way_goal = goal
		if _way_via == Vector2.INF:
			_way_missed_at = clock
	plan_via = _way_via
	if plan_via != Vector2.INF and plan_via.distance_squared_to(from) > VIA_NEAR * VIA_NEAR:
		plan_way = (plan_via - from).normalized()
	else:
		plan_via = Vector2.INF
		plan_way = AISight.detour(actor.projectiles, from, goal, DETOUR_PROBE, actor.hovers_on())


## The walk of this step along the way round to `goal` (`walk_round`), for a walk its plan did not make
## (`AIStation`).
func way_round(goal: Vector2) -> Vector2:
	walk_round(goal)
	return _way_now()


## True when the way kept (`_way_via`) still serves a walk from `from` to `goal`: `goal` is near the
## goal it was found for, and its point is farther than WAY_REACHED and walked to in a line; or no way
## was found to it less than WAY_RETRY ago (looked for again only then).
func _way_serves(from: Vector2, goal: Vector2) -> bool:
	if _way_goal == Vector2.INF:
		return false
	var moved: float = maxf(WAY_GOAL_MOVE, from.distance_to(goal) * WAY_GOAL_SHARE)
	if goal.distance_squared_to(_way_goal) > moved * moved:
		return false
	if _way_via == Vector2.INF:
		return clock - _way_missed_at < WAY_RETRY
	if from.distance_squared_to(_way_via) <= WAY_REACHED * WAY_REACHED:
		return false
	if _hazard_any and AISight.hazard_along_near(actor.projectiles, actor, _hazards, from + actor.body_offset, _way_via + actor.body_offset, maxf(actor.wall_radius(), _hazard_round)):
		# A hazard has come to lie across it since: looked for again, round it.
		return false
	return AIWays.walk_line(actor.projectiles, from, _way_via, actor.wall_radius(), actor.hovers_on())


## The walk of a WAY plan this step: at its way's point while it is farther than VIA_NEAR, else its way.
func _way_now() -> Vector2:
	if plan_via != Vector2.INF:
		var way: Vector2 = plan_via - actor.place()
		if way.length_squared() > VIA_NEAR * VIA_NEAR:
			return way.normalized()
	return plan_way


func _clear_plan() -> void:
	plan_staff = -1
	plan_move = Move.STAND
	plan_way = Vector2.ZERO
	plan_via = Vector2.INF
	plan_point = Vector2.ZERO
	plan_urgent = false
	plan_strike = false
	plan_hop = false
	plan_turn = 0.0
	plan_target = null
	plan_spot = Vector2.INF


# --- carrying it out ---


func _chase(intent: ActorIntent) -> void:
	if plan_move == Move.POINT:
		# A walk to a point (an item to take) goes on whether or not there is a target to aim at.
		intent.move = _to_point()
	var aimed: Node2D = _aim_node()
	if aimed == null:
		return
	var now: Vector2 = Actor.place_of(aimed) - actor.place()
	if now != Vector2.ZERO:
		intent.aim = now
	var aim_way: Vector2 = now
	if plan_spot != Vector2.INF:
		aim_way = plan_spot - actor.aim_pivot()
		intent.aim = aim_way
	elif aimed != target:
		# The plan aims at a teammate; it walks as planned by its target.
		now = Actor.place_of(target) - actor.place() if target != null else Vector2.ZERO
	match plan_move:
		Move.TOWARD:
			if now.length_squared() > CLOSE_ENOUGH * CLOSE_ENOUGH:
				intent.move = now.normalized()
		Move.AWAY:
			intent.move = -now.normalized() if now != Vector2.ZERO else Vector2.ZERO
		Move.WAY:
			intent.move = _way_now()
		Move.STAND:
			_press_on(intent)
	if plan_urgent:
		if not _tapped and intent.move != Vector2.ZERO:
			var mover: int = _ready_mover()
			if mover >= 0 and move_ends_well(mover, intent.move):
				intent.press(mover)
				_tapped = true
	else:
		_tapped = false
	if plan_staff < 0 or actor.caster == null:
		return
	if not _may_press(0.0, plan_staff):
		# Not ready yet: wait as planned, so the telegraph only ever shows a cast that comes.
		return
	# Read once: nothing between here and the press changes what the staff casts next.
	var sense: CastSense = _sense_of(plan_staff)
	if sense != null and sense.turns and not may_turn():
		# Another of its team began one since the decision, or somebody was just turned: not now.
		return
	var windup: float = sense.wind_up if sense != null else 0.0
	var move_way: Vector2 = intent.move if intent.move != Vector2.ZERO else aim_way
	if plan_hop and aim_way != Vector2.ZERO:
		move_way = DMath.rotated(aim_way.normalized(), plan_turn)
	if sense != null and sense.moves_caster and not move_ends_well(plan_staff, move_way):
		# Its own move would leave it over a hole (HR-H2), past its leash or in a hazard: not cast;
		# it walks as planned.
		return
	if plan_strike and sense != null and sense.lands and not lands_on(sense):
		# Its landing would no longer reach the target (it walked on since the decision): not pressed.
		return
	if _begin_call(sense, windup, intent):
		return
	_begin_windup(plan_staff, sense, windup, aim_way, intent)


## Before an attack on its target that winds up, with teamwork (as often as `teamwork`), its team not calling
## lately and a teammate within `TeamBoard.CALL_REACH` on the board: it calls (CALL). Returns
## whether it did.
func _begin_call(sense: CastSense, windup: float, intent: ActorIntent) -> bool:
	if board == null or profile.teamwork <= 0.0 or windup <= 0.0 or plan_target != null or plan_spot != Vector2.INF:
		return false
	var team: int = actor.team()
	if not board.can_call(team) or board.is_calling(team):
		return false
	if sense == null or not sense.harms():
		return false
	var mate: Vector2 = board.nearest_mate(team, actor.id, actor.place(), TeamBoard.CALL_REACH)
	if mate == Vector2.INF or _roll() >= profile.teamwork:
		return false
	state = State.CALL
	_state_left = TeamBoard.CALL_TIME
	intent.move = Vector2.ZERO
	board.call_attack(team, actor.id, actor.place())
	_heard_call = board.called_at(team)
	if _face != null and is_instance_valid(_face):
		_face.glance(mate - actor.place(), TeamBoard.CALL_TIME)
	return true


## Calling: stand, aim at the target, then wind up the planned staff if it is still ready.
func _call(delta: float, intent: ActorIntent) -> void:
	if target == null:
		_to_chase()
		return
	var now: Vector2 = Actor.place_of(target) - actor.place()
	if now != Vector2.ZERO:
		intent.aim = now
	_state_left -= delta * _pace()
	if _state_left > 0.0:
		return
	var sense: CastSense = _sense_of(plan_staff) if plan_staff >= 0 else null
	if plan_staff >= 0 and actor.caster != null and _may_press(0.0, plan_staff) and (sense == null or not sense.turns or may_turn()):
		_begin_windup(plan_staff, sense, sense.wind_up if sense != null else 0.0, now, intent)
	else:
		_to_chase()


## The attack starts: the staff is pressed now and its cast winds up in Spells for `windup`
## seconds (docs/milestones/cast-timing.md); with none it leaves this step. `sense` is what staff `at`
## casts next (`_sense_of`), read by the caller this step.
func _begin_windup(at: int, sense: CastSense, windup: float, now: Vector2, intent: ActorIntent) -> void:
	chosen = at
	_chosen_sense = sense
	_aim_locked = false
	_note_aimed()
	windup_time = windup
	recover_time = _rest_of(sense)
	state = State.WINDUP
	_state_left = windup
	_attack_lead = aim_lead()
	if plan_spot != Vector2.INF:
		# A spot on the floor stays where it is: its aim is locked from the start.
		_aim_locked = true
		_locked_aim = now.normalized()
	elif sense != null and sense.turns and warns():
		# A foe's cast that turns who it hits goes to where its target stands as it begins, with no lead: who
		# starts to walk then is clear of it, however chilled.
		_aim_locked = true
		_locked_aim = _aim_for(_chosen_sense, now, 0.0)
	else:
		_locked_aim = _aim_for(_chosen_sense, now, _attack_lead)
	intent.aim = _locked_aim
	intent.press(at)
	_press_on(intent)
	if plan_hop and at == plan_staff:
		# A hop goes off the aim by the walk its press carries (`Caster.cast`, staffs A6a); the cast
		# keeps that turn through its wind-up, and so does its telegraph's ring.
		intent.move = DMath.rotated(_locked_aim, plan_turn)
	if board != null:
		board.started(actor.team(), actor.id)
		if sense != null and sense.turns and warns():
			board.turning(actor.team(), actor.id)
	if windup <= 0.0:
		_release(intent)


## The windup is over and the cast has left: it channels or rests.
func _release(intent: ActorIntent) -> void:
	var sense: CastSense = _chosen_sense
	if sense != null and sense.repeats_held and not sense.sustained and profile.channel_max > 0.0:
		state = State.CHANNEL
		_channel_left = profile.channel_max
		intent.hold(chosen, true)
		return
	if recover_time <= 0.0:
		# No rest (rest_scale 0): it goes on at once.
		_attack_over()
		return
	state = State.RECOVER
	_state_left = recover_time


func _channel(delta: float, intent: ActorIntent) -> void:
	_channel_left -= delta * _pace()
	var sense: CastSense = _chosen_sense
	var aimed: Node2D = _aim_node()
	var keep: bool = _channel_left > 0.0 and aimed != null and sense != null and actor.caster != null
	if keep:
		var now: Vector2 = Actor.place_of(aimed) - actor.place()
		if profile.track_speed > 0.0 and now != Vector2.ZERO:
			var turn: float = deg_to_rad(profile.track_speed) * delta * _pace()
			var off: float = DMath.angle_to(_locked_aim, now)
			_locked_aim = DMath.rotated(_locked_aim, clampf(off, -turn, turn))
		keep = _in_lane(sense, now, _radius_of(aimed)) and actor.caster.free_mana(chosen) >= sense.mana
	intent.aim = _locked_aim
	_press_on(intent)
	if keep:
		intent.hold(chosen, true)
		return
	intent.hold(chosen, false)
	state = State.RECOVER
	_state_left = recover_time


## True while what it aims at (`now` away, `radius` round) stands where a held cast along the aim
## still meets it.
func _in_lane(sense: CastSense, now: Vector2, radius: float) -> bool:
	var reach: float = sense.reach if sense.reach > 0.0 else sense.close_reach
	var along: float = now.dot(_locked_aim)
	if along < -LANE_MARGIN or along > reach + LANE_MARGIN + radius:
		return false
	if sense.reach <= 0.0:
		return true
	var across: float = absf(now.cross(_locked_aim))
	return across <= sense.radius + radius + LANE_MARGIN


## An attack of its plans starts (`AIAttackPlans.begin`), `seconds` long, aimed at its target.
func begin_attack(seconds: float) -> void:
	state = State.ATTACK
	_state_left = seconds
	attack_began = true
	_note_aimed()
	if AIAttackPlans.current(self).each_another:
		# The first staff keeps whom it starts at as the next do, whoever is nearer.
		_turn_to = target
	_attack_lead = aim_lead()
	_aim_locked = false
	attack_aimed.clear()
	attack_wound = 0
	attack_aimed.append(_target_id)
	_aim_attack()


## One step of the attack under way; over, it lets go and the next is due after the pause.
func _attack(delta: float, intent: ActorIntent) -> void:
	var plan: AttackPlan = AIAttackPlans.current(self)
	AIAttackPlans.brace(self, plan)
	if plan.burrows != null and actor.fade.is_fading():
		# It goes under the ground first; it aims anew as it is up.
		_aim_attack()
		return
	if plan.lies != null and _lies_there(intent):
		return
	if plan.snuffs != null:
		# It turns to its light, and is over as its cap is back.
		_locked_aim = actor.place().direction_to(actor.snuffing.at)
		intent.aim = _locked_aim
		if actor.snuffing.is_busy():
			AIAttackPlans.hold(self, _state_left, intent)
			return
		_state_left = 0.0
	_state_left -= delta * _pace()
	if AIAttackPlans.has_stuck(self) or AIAttackPlans.has_lost_front(self):
		_state_left = 0.0
	if _state_left <= 0.0 or not casts_now() or (plan.by_circle and actor.circled_by == 0):
		AIStands.leave(self, plan)
		_let_go()
		if casts_now() and _sees_out(delta, intent):
			return
		AIStands.lift(self)
		AIAttackPlans.unbrace(self)
		actor.lift_staff()
		if plan.turns_on:
			_turn_by_seat()
		if plan.each_another:
			# The next attack is drawn for who is nearest now, not for the last one it took.
			_turn_to = null
			_retarget_left = 0.0
			_track_target()
		var opening: AttackOpening = AIAttackPlans.opening_now(self)
		AIAttackPlans.finish(self)
		if opening != null and casts_now() and actor.combat != null:
			opened_by = opening.cue
			opened_for = opening.seconds
			state = State.OPEN
			actor.combat.open_guard(actor.id, opened_for, opening.takes)
			return
		_attack_over()
		return
	if plan.shuts > 0.0:
		AIShut.meet(self)
	if plan.casts_once():
		_note_wound(plan)
	if plan.each_another and attack_aimed.size() < plan.staffs.size() and attack_since() >= plan.gap * attack_aimed.size() and _leaves_none():
		_aim_at_another()
	if plan.follows and target != null and not _attack_locked() and not AIAttackPlans.has_set_off(self):
		_aim_attack(delta)
	intent.aim = _locked_aim
	AIAttackPlans.hold(self, _state_left, intent)


## Its attack turned on (`AttackPlan.turns_on`): the next player by seat is its target from now on; alone, or with a foe
## it holds a grudge against or none else standing, nothing changes.
func _turn_by_seat() -> void:
	var other: Actor = AIAttackPlans.next_by_seat(self)
	if other == null or other == target:
		return
	_turn_to = other
	_retarget_left = 0.0


## An attack that lies in wait (`AttackPlan.lies`): its body falls, lies and creeps, casting only what its plan has for
## those who stay away (`AIStands.lie`), and is up again as its blow leaves (`Ambush`). Returns true while there is nothing to wind up; one nobody trod on is over at once.
func _lies_there(intent: ActorIntent) -> bool:
	var ambush: Ambush = actor.ambush
	_locked_aim = ambush.way
	intent.aim = _locked_aim
	intent.move = ambush.creep()
	AIStands.lie(self, AIAttackPlans.current(self), intent)
	if ambush.holds():
		return true
	if ambush.gave_up:
		_state_left = 0.0
	return false


## The staffs of its attack that wind up now, noted.
func _note_wound(plan: AttackPlan) -> void:
	for n in plan.staffs.size():
		var hand: int = AIAttackPlans.hand_of(self, plan.staffs[n])
		if hand >= 0 and actor.caster.is_winding(hand):
			attack_wound |= 1 << n


## Whether every staff of its attack that has aimed has let its cast go: one that has still to wind up, or winds
## up now, keeps whom it aims at.
func _leaves_none() -> bool:
	var plan: AttackPlan = AIAttackPlans.current(self)
	for n in attack_aimed.size():
		if attack_wound & (1 << n) == 0:
			return false
		var hand: int = AIAttackPlans.hand_of(self, plan.staffs[n])
		if hand >= 0 and actor.caster.is_winding(hand):
			return false
	return true


## The next staff of its attack starts: at a player it has not aimed at yet, if there is one.
func _aim_at_another() -> void:
	var other: Actor = AIAttackPlans.another(self, attack_aimed)
	if other != null:
		# Kept till its next attack begins, whoever is nearer.
		_turn_to = other
		target = other
		_target_actor = other
		_target_id = key_of(other)
	attack_aimed.append(_target_id)
	_aim_attack()


## Its time over, an attack whose profile locks its aim sees a wind-up already begun out before it ends: walking
## off, its brain would turn the aim, and the lane, after its target to the last.
func _sees_out(delta: float, intent: ActorIntent) -> bool:
	if AIAttackPlans.current(self).plants != null and AIAttackPlans.winding(self) >= 0:
		# What still winds up leaves from where its staff stands, with it.
		intent.move = Vector2.ZERO
		intent.aim = _locked_aim
		return true
	if profile.aim_lock <= 0.0 or AIAttackPlans.winding(self) < 0:
		return false
	if AIAttackPlans.current(self).follows and target != null and not _attack_locked():
		_aim_attack(delta)
	intent.move = Vector2.ZERO
	intent.aim = _locked_aim
	return true


## Whether the aim of an attack that follows its target stands still now: for the last `aim_lock` seconds of
## each wind-up (its profile's; told once each, as a fight's own is), so the lane it shows is where it goes.
func _attack_locked() -> bool:
	var hand: int = AIAttackPlans.winding(self) if profile.aim_lock > 0.0 else -1
	var locked: bool = hand >= 0 and actor.caster.wind_left(hand) <= profile.aim_lock
	if locked and not _aim_locked and warns() and actor.events != null:
		actor.events.aim_locked.emit(actor.id, hand)
	_aim_locked = locked
	return locked


## Seconds since the attack under way started, at its body's pace, or -1 with none under way.
func attack_since() -> float:
	return AIAttackPlans.current(self).seconds - _state_left if state == State.ATTACK else -1.0


## Aims the attack under way at its target, by its first staff's cast: at once, or, one that drags its aim
## (`AttackPlan.drags`), so far as it turns in `delta` seconds (0: it begins). With its target gone meanwhile (down, or
## through a door) and nobody else to aim at, it keeps the way it had.
func _aim_attack(delta: float = 0.0) -> void:
	if AIAttackPlans.current(self).plants != null:
		_locked_aim = AIAttackPlans.current(self).plants.way()
		return
	if target == null:
		return
	var now: Vector2 = Actor.place_of(target) - actor.place()
	if now == Vector2.ZERO:
		return
	if AIAttackPlans.current(self).shuts > 0.0:
		_locked_aim = AIShut.way(self)
	elif AIAttackPlans.current(self).on_wave > 0.0:
		_locked_aim = look_tide().way
	elif AIAttackPlans.current(self).by_circle or AIAttackPlans.current(self).staffs.is_empty():
		_locked_aim = now.normalized()
	else:
		var drags: float = AIAttackPlans.current(self).drags
		var way: Vector2 = _aim_for(actor.caster.next_cast_sense(maxi(AIAttackPlans.hand_of(self, AIAttackPlans.current(self).staffs[0]), 0)), now, _attack_lead if drags <= 0.0 else 0.0)
		if drags > 0.0 and delta > 0.0:
			var most: float = deg_to_rad(drags) * delta * _pace()
			way = DMath.rotated(_locked_aim, clampf(DMath.angle_to(_locked_aim, way), -most, most))
		_locked_aim = way


## Lets go of the staff on hand `hand`.
func let_go_of(hand: int) -> void:
	if _last_intent != null:
		_last_intent.hold(hand, false)


## Lets go of every staff it holds down.
func _let_go() -> void:
	if _last_intent == null:
		return
	for at in ActorIntent.STAFFS:
		if not AIStands.goes_on(self, at):
			_last_intent.hold(at, false)


func _to_chase() -> void:
	state = State.CHASE
	_decide_now = true


## Every step it walks: the cells along its move (every cell to HARM_PROBE ahead, past the one it stands in) are
## probed, and when one harms its move turns to the nearest of the eight ways whose cells do not and
## whose line is clear of walls (on the side it turned last first, while it walks round), at the same
## speed; with no such way it walks on as it would. Looks only while it walks, and costs one ask when no cell harms.
func _steer_off_harm(intent: ActorIntent) -> void:
	var move: Vector2 = intent.move
	if move == Vector2.ZERO or actor == null or actor.events == null:
		return
	var at: Vector2 = actor.place()
	var sight: CoverSight = look_harm(HARM_LOOK)
	if sight.count == 0:
		_steer_side = 0.0
		return
	var way: Vector2 = move.normalized()
	if _clear_of_harm(sight, at, way):
		_steer_side = 0.0
		return
	var best: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	for other: Vector2 in AISight.DIRECTIONS:
		# The score first: a way that cannot beat the best so far is not probed (the same pick).
		var score: float = other.dot(way)
		if _steer_side != 0.0 and signf(way.cross(other)) == _steer_side:
			score += HARM_SIDE_KEEP
		if score <= best_score or not _clear_of_harm(sight, at, other):
			continue
		var end: Vector2 = at + other * HARM_PROBE
		if AISight.line_clear(actor.projectiles, at, end) and AISight.stand_clear(actor.projectiles, end, actor.wall_radius(), actor.hovers_on()):
			best_score = score
			best = other
	if best == Vector2.ZERO:
		return
	var side: float = way.cross(best)
	if absf(side) > 0.001:
		_steer_side = signf(side)
	intent.move = best * move.length()


## Every step: standing in an open well's keep-out circle (`AISight.in_well`) or a hazard's that
## would hurt it (`AISight.in_hazard`: a rune, a pool, a wall, whoever cast it), it walks out of it at
## full speed, straight away from its middle (a wall's row) or the nearest of the eight ways to that
## whose line is clear of walls (none clear: it walks straight out as it can); walking, a move whose
## next HARM_PROBE pixels come into one (`_kept_out_along`) turns to the nearest of the eight ways that
## does not and whose line is clear, on the side it turned last first, at the same speed (none: it
## walks on). Not in a phase's turn (TRANSITION). Costs two counts while no well or hazard is open.
## What to do is asked of `_keep_out_answer` (in C++ when the module is loaded) and done here.
func _steer_off_keep_outs(intent: ActorIntent) -> void:
	var projectiles: ProjectileManagerScript = actor.projectiles
	if projectiles == null or (projectiles.well_count() == 0 and not _hazard_any) or state == State.TRANSITION:
		# A phase's turn (a boss's) stands where it is put.
		_keep_side = 0.0
		return
	var answer: Vector3 = _keep_out_answer(intent.move)
	match int(answer.z):
		KEEP_WALK_OUT:
			intent.move = Vector2(answer.x, answer.y)
		KEEP_CLEAR:
			_keep_side = 0.0
		KEEP_TURN:
			var best := Vector2(answer.x, answer.y)
			var side: float = intent.move.normalized().cross(best)
			if absf(side) > 0.001:
				_keep_side = signf(side)
			intent.move = best * intent.move.length()


## What `_steer_off_keep_outs` does with a move of `move` (`_gd_keep_out_answer`'s answer). In C++ when
## the module is loaded (the owner, 2026-12-17: `ShotKernel.keep_out_steer`, native/src/hazards_near.cpp,
## the whole probe in one call: the wells' and hazards' questions and the walks' wall tests of the up
## to ten ways it tries); else, or when it refuses (the hazard grid not built this step), the GDScript.
## A body that hovers always asks the GDScript: the kernel's walks mind a prop's ground.
func _keep_out_answer(move: Vector2) -> Vector3:
	var kernel: Object = actor.projectiles.hazard_kernel()
	if kernel != null and not actor.hovers_on():
		var answer: Vector3 = _cpp_keep_out_answer(kernel, move)
		if int(answer.z) != KEEP_REFUSED:
			return answer
	return _gd_keep_out_answer(move)


## `_keep_out_answer` asked of `kernel` (`ShotKernel.keep_out_steer`): KEEP_REFUSED when it refuses.
func _cpp_keep_out_answer(kernel: Object, move: Vector2) -> Vector3:
	return kernel.call(&"keep_out_steer", actor.projectiles, actor, actor.place(), actor.body_offset, actor.wall_radius(), _hazard_any, _hazard_round, move, _keep_side, HARM_PROBE, HARM_SIDE_KEEP, AISight.HAZARD_MARGIN, AISight.WELL_KEEP_SHARE)


## `_keep_out_answer` in GDScript: the reference `ShotKernel.keep_out_steer` mirrors line by line, and
## the fallback. Reads only (the hazard grid built when stale, its scratch `_hazards`): the way to walk
## out (KEEP_WALK_OUT, x and y), its side let go (KEEP_CLEAR), the way to turn to (KEEP_TURN) or
## nothing to do (KEEP_STAY), as Vector3(x, y, what).
func _gd_keep_out_answer(move: Vector2) -> Vector3:
	var projectiles: ProjectileManagerScript = actor.projectiles
	var feet: Vector2 = actor.place()
	var middle: Vector2 = feet + actor.body_offset
	var radius: float = actor.wall_radius()
	var out: Vector2 = _keep_out_way(middle, radius)
	if out != Vector2.ZERO:
		var walk: Vector2 = _keep_way(out, feet)
		return Vector3(walk.x, walk.y, KEEP_WALK_OUT)
	if move == Vector2.ZERO:
		return Vector3(0.0, 0.0, KEEP_CLEAR)
	var way: Vector2 = move.normalized()
	if not _kept_out_along(middle, middle + way * HARM_PROBE, radius):
		return Vector3(0.0, 0.0, KEEP_CLEAR)
	var best: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	for other: Vector2 in AISight.DIRECTIONS:
		var score: float = other.dot(way)
		if _keep_side != 0.0 and signf(way.cross(other)) == _keep_side:
			score += HARM_SIDE_KEEP
		if score <= best_score or _kept_out_along(middle, middle + other * HARM_PROBE, radius):
			continue
		if AISight.walk_clear(projectiles, feet, feet + other * HARM_PROBE, actor.hovers_on()):
			best_score = score
			best = other
	if best == Vector2.ZERO:
		return Vector3(0.0, 0.0, KEEP_STAY)
	return Vector3(best.x, best.y, KEEP_TURN)


## The unit way out of the well or hazard (`_hazards`) a body of `radius` with its middle at `middle`
## stands in (away from a well's middle, or a hazard's nearest core point); ZERO in none. A well
## first: its pull is the worse.
func _keep_out_way(middle: Vector2, radius: float) -> Vector2:
	var projectiles: ProjectileManagerScript = actor.projectiles
	var from: Vector2 = Vector2.INF
	var well: int = AISight.in_well(projectiles, middle, radius)
	if well >= 0:
		from = projectiles.well_position(well)
	elif _hazard_any:
		var hazard: int = AISight.in_hazard_near(projectiles, actor, _hazards, middle, maxf(radius, _hazard_round))
		if hazard >= 0:
			from = AISight.hazard_core(projectiles, hazard, middle)
	if from == Vector2.INF:
		return Vector2.ZERO
	var out: Vector2 = middle - from
	return out.normalized() if out != Vector2.ZERO else Vector2.RIGHT


## True when a body of `radius` walking its middle from `from` to `to` comes into a well's keep-out
## circle (`AISight.well_along`) or a hazard's that would hurt it (`AISight.hazard_along`).
func _kept_out_along(from: Vector2, to: Vector2, radius: float) -> bool:
	var projectiles: ProjectileManagerScript = actor.projectiles
	return AISight.well_along(projectiles, from, to, radius) or (_hazard_any and AISight.hazard_along_near(projectiles, actor, _hazards, from, to, maxf(radius, _hazard_round)))


## The way out of a well or a hazard along `out` (a unit way from its middle): `out` when a walk of
## HARM_PROBE that way from `feet` is clear, else the clear one of the eight ways nearest it (the
## first in `AISight.DIRECTIONS` on a tie), else `out`.
func _keep_way(out: Vector2, feet: Vector2) -> Vector2:
	if AISight.walk_clear(actor.projectiles, feet, feet + out * HARM_PROBE, actor.hovers_on()):
		return out
	var best: Vector2 = out
	var best_score: float = 0.0
	for other: Vector2 in AISight.DIRECTIONS:
		var score: float = other.dot(out)
		if score > best_score and AISight.walk_clear(actor.projectiles, feet, feet + other * HARM_PROBE, actor.hovers_on()):
			best_score = score
			best = other
	return best


## True when no cell along `way` from `at` (every cell to HARM_PROBE ahead, `CoverSight.harms_along`),
## but the one `at` is in, harms.
func _clear_of_harm(sight: CoverSight, at: Vector2, way: Vector2) -> bool:
	return not sight.harms_along(at, at + way * HARM_PROBE)
## The attack is over (its rest, or none): back to CHASE, and if it rolled a turn (`AIProfile.turns`)
## it turns to the foe it aimed at longest ago. Only here: a stand, a call or a detour ending turns
## nobody.
func _attack_over() -> void:
	_to_chase()
	if _turn_due:
		_turn_due = false
		_turn_to = _longest_ago_foe()
		_retarget_left = 0.0


## Turns (boss plan OB14): the attack starting is aimed at the target (remembered with the time),
## the foe it turned to is let go, and whether it turns after this one is rolled.
func _note_aimed() -> void:
	if not AIAttackPlans.in_order(self):
		# (In a fixed order it stays on whom it turned to: `AttackPlan.turns_on`.)
		_turn_to = null
	if profile.turns <= 0.0:
		return
	var key: int = _target_id if _aim_node() == target else 0
	if key != 0 and key != NO_KEY:
		# Its own row, else a free one, else the oldest.
		var row: int = _aimed_keys.find(key)
		if row < 0:
			row = _aimed_keys.find(0)
		if row < 0:
			row = 0
			for i in TURN_MEMORY:
				if _aimed_at[i] < _aimed_at[row]:
					row = i
		_aimed_keys[row] = key
		_aimed_at[row] = clock
	_turn_due = _roll() < profile.turns


## Of the foes it can target now (every open actor of another team it may aim at, `Actors.is_foe`),
## the one it aimed at longest ago (one never aimed at before any), the nearest of those; null for
## none.
func _longest_ago_foe() -> Node2D:
	var table: ActorsScript = actor.actors
	if table == null:
		return null
	var team: int = actor.team()
	var count: int = table.open_ids(_open_ids)
	var best: Node2D = null
	var best_at: float = INF
	var best_far: float = INF
	var here: Vector2 = actor.place()
	var places: PackedVector2Array = table.places
	for n in count:
		var id: int = _open_ids[n]
		if id == actor.id or not ActorsScript.is_foe(team, table.aim_team_of(id)):
			continue
		var node: Node2D = table.node_of(id) as Node2D
		if node == null or not can_target(node):
			continue
		var key: int = table.key_of(id)
		var at: float = -INF
		for i in TURN_MEMORY:
			if _aimed_keys[i] == key and key != 0:
				at = _aimed_at[i]
				break
		# An Actor's place is its row; a plain body's, its node's.
		var far: float = here.distance_squared_to(places[id] if node is Actor else Actor.place_of(node))
		if at < best_at or (at == best_at and far < best_far):
			best = node
			best_at = at
			best_far = far
	return best


## The way to `plan_point`, ZERO once there.
func _to_point() -> Vector2:
	var way: Vector2 = plan_point - actor.place()
	return way.normalized() if way.length_squared() > CLOSE_ENOUGH * CLOSE_ENOUGH else Vector2.ZERO


## Where an enemy stands in a fight: a profile that presses on walks toward its target instead, at
## `press_on` of its speed, until their hurt circles touch.
func _press_on(intent: ActorIntent) -> void:
	intent.move = Vector2.ZERO
	if profile.press_on <= 0.0 or target == null:
		return
	var now: Vector2 = Actor.place_of(target) - actor.place()
	var touch: float = _target_radius() + (actor.hurtbox.outer_radius() if actor.hurtbox != null else 0.0)
	if now.length_squared() > touch * touch:
		intent.move = now.normalized() * profile.press_on


## Where to aim a cast of `sense` at what the plan aims at (`_aim_node`), `now` away: ahead of a
## moving one by its flight (`lead`; a shot's, or a jump's time in the air), leading by `lead` (`aim_lead()`, read once an attack: `_attack_lead`).
func _aim_for(sense: CastSense, now: Vector2, lead: float) -> Vector2:
	var point: Vector2 = now
	var aimed: Node2D = _aim_node()
	var aimed_actor: Actor = aimed as Actor
	if sense != null and sense.lands:
		# A jump goes feet to feet, ahead of a moving target by its time on the way.
		if aimed_actor != null and lead > 0.0:
			point += aimed_actor.velocity * sense.land_time * lead
	elif aimed_actor != null:
		# From where the cast leaves: the hand, which a tall body may hold far over its middle (a move is its body's).
		point += aimed_actor.body_offset - (actor.body_offset if sense != null and sense.moves_caster else actor.hand_offset)
		if sense != null and sense.places and sense.reach <= 0.0 and not sense.place_walls and lead > 0.0:
			# A rune is laid where the target is heading: ahead of it by the time it takes to arm.
			point += aimed_actor.velocity * SpellLimits.RUNE_ARM * lead
	if sense != null and sense.speed > 0.0 and lead > 0.0:
		if aimed_actor != null:
			point += aimed_actor.velocity * (point.length() / sense.speed) * lead
	if point == Vector2.ZERO:
		point = actor.aim
	return point.normalized()


## How sharp its aim is, 0-1 (`AimTuning.sharpness`: its room's level, an elite nearer 1); 1 for a
## brain that does not `warns()` (a test bot, an AI possessing a wizard), whose aim is not tuned.
func aim_sharpness() -> float:
	if not warns() or aim_tuning == null:
		return 1.0
	if actor == null:
		return aim_tuning.sharpness(1.0, false)
	return aim_tuning.sharpness(actor.room_level, actor.is_elite())


## How far it aims ahead of a moving target, 0-1: its profile's `lead`, tuned (`AimTuning.lead_for`)
## for an enemy.
func aim_lead() -> float:
	if not warns() or aim_tuning == null:
		return profile.lead
	return aim_tuning.lead_for(profile.lead, aim_sharpness())


## A staff whose next cast moves the caster and can leave now, and that the behaviour running may
## press (`StaffCards.uses`), or -1.
func _ready_mover() -> int:
	var caster: Caster = actor.caster
	if caster == null:
		return -1
	for at in caster.staff_count:
		if behaviour != null and at < uses.size() and uses[at] != 0 and uses[at] & behaviour.use_bit == 0:
			# Its data keeps the staff for other uses than the one running (a dodge, an escape).
			continue
		var sense: CastSense = caster.next_cast_sense(at)
		if sense != null and sense.moves_caster and not caster.is_holding(at) and _may_press(0.0, at):
			return at
	return -1


## Behaviours ask: true unless staff `at`'s next cast moves the body (a dash, a teleport;
## `CastSense.moves_caster`) along `way` to end over a hole (hub rework HR-H2, "Holes" 5: the AI never
## ends a move of its own over one), past its leash (`within_leash`, with a ward) or in or through a
## hazard that would hurt it (`move_clear`): its end is its reach along the way (a dash walks the way
## it is cast, staffs A6a), or, homing, the target's feet when they are nearer, short of the first
## wall either way.
func move_ends_well(at: int, way: Vector2) -> bool:
	if not _is_rested_under() and _sense_of(at) != null and _sense_of(at).steers:
		return false
	if way == Vector2.ZERO:
		return true
	var projectiles: ProjectileManagerScript = actor.projectiles
	var holes: bool = projectiles != null and projectiles.grid().has_holes()
	if not holes and ward_body() == null and not _hazard_any:
		return true
	var sense: CastSense = _sense_of(at)
	if sense == null or not sense.moves_caster:
		return true
	var from: Vector2 = actor.place()
	var end: Vector2 = move_end(sense, way)
	if holes and not sense.steers and actor.would_fall_at(end):
		return false
	return within_leash(end) and move_clear(sense, from, end)


## Whether a burrow would take it under now: one so soon after another only strikes where it stands (`FadeAway.tired`).
func _is_rested_under() -> bool:
	return actor.fade == null or actor.fade.tired <= 0.0


## Behaviours ask: where a move of its own of `sense` (`CastSense.moves_caster`) pressed now along
## `way` ends (`move_ends_well`): its reach along the way, or, homing, the target's feet when they are
## nearer, short of the first wall either way.
func move_end(sense: CastSense, way: Vector2) -> Vector2:
	var from: Vector2 = actor.place()
	var reach: float = sense.move_reach
	if sense.homing and target != null:
		reach = minf(reach, from.distance_to(Actor.place_of(target)))
	var end: Vector2 = from + way.normalized() * reach
	if actor.projectiles != null:
		end = actor.projectiles.grid().clip_to_walls(from, end)
	return end


## Behaviours ask: true unless a move of its own of `sense` (`CastSense.moves_caster`) from feet at
## `from` to feet at `end` would hurt it on a hazard it reads this step (`_look_hazards`: a rune, a
## pool, a wall that would hurt it, whoever cast it; the owner, 2026-12-12): its body ends in one's
## keep-out (`AISight.in_hazard`), or, a dash (`CastSense.moves_along`: it runs the way on the floor),
## its way comes into one it does not stand in (`AISight.hazard_along`; a dash out of one it stands in
## is how it gets out). A jump or a teleport is out of reach on its way: only where it ends counts.
func move_clear(sense: CastSense, from: Vector2, end: Vector2) -> bool:
	if not _hazard_any or sense == null:
		return true
	var projectiles: ProjectileManagerScript = actor.projectiles
	var round_it: float = maxf(actor.wall_radius(), _hazard_round)
	var end_middle: Vector2 = end + actor.body_offset
	if AISight.in_hazard_near(projectiles, actor, _hazards, end_middle, round_it) >= 0:
		return false
	return not sense.moves_along or not AISight.hazard_along_near(projectiles, actor, _hazards, from + actor.body_offset, end_middle, round_it)


## Whether an open well or a hazard that would hurt it keeps it from standing at `at` (its feet).
func kept_off(at: Vector2) -> bool:
	var projectiles: ProjectileManagerScript = actor.projectiles
	var middle: Vector2 = at + actor.body_offset
	if AISight.in_well(projectiles, middle, actor.wall_radius()) >= 0:
		return true
	return _hazard_any and AISight.in_hazard_near(projectiles, actor, _hazards, middle, maxf(actor.wall_radius(), _hazard_round)) >= 0


## Whether a hazard would hurt it now (`_hazard_any`) and how far round its middle a hit takes it
## (`_hazard_round`), read once a step before it thinks: its steering, its moves and its way search
## then ask the hazards near what they ask. Costs one count while no hazard is marked.
func _look_hazards() -> void:
	_hazard_any = false
	var projectiles: ProjectileManagerScript = actor.projectiles
	if projectiles == null or projectiles.hazard_count() == 0:
		return
	_hazard_any = projectiles.hazard_hurts_any(actor)
	if _hazard_any:
		# A hazard hits its hurt shape, which may be wider than its footprint (a boss's).
		_hazard_round = maxf(actor.wall_radius(), projectiles.target_round(actor) + projectiles.target_half(actor).length())


## `senses[at]` from the last decision, else asked now.
func _sense_of(at: int) -> CastSense:
	if at < 0:
		return null
	if at < senses.size() and senses[at] != null:
		return senses[at]
	return actor.caster.next_cast_sense(at) if actor != null and actor.caster != null else null


func _reaction() -> float:
	return profile.reaction * (1.0 + REACTION_JITTER * (_roll() * 2.0 - 1.0))


## `_roll`, for its parts kept in scripts of their own (`AIAttackPlans`).
func next_roll() -> float:
	return _roll()


## Its next roll in [0, 1), from its actor's sim (core/sim/sim.gd).
func _roll() -> float:
	var game: Sim = actor.sim if actor != null and actor.sim != null else Sim.found(actor)
	var roll: float = game.chance(&"brain", dice, rolls)
	rolls += 1
	return roll


func _target_radius() -> float:
	return _target_actor.hurtbox.outer_radius() if _target_actor != null and _target_actor.hurtbox != null else 0.0


func _radius_of(node: Node2D) -> float:
	if node == target:
		return _target_radius()
	var other: Actor = node as Actor
	return other.hurtbox.outer_radius() if other != null and other.hurtbox != null else 0.0


## What the plan aims at: `plan_target` while it can be aimed at (let go once it cannot), else
## the target.
func _aim_node() -> Node2D:
	if plan_target != null:
		if _is_valid_target(plan_target):
			return plan_target
		plan_target = null
	return target


## No blocking body's ground between its feet and the target's, nor with `holes` a hole (HR-H2:
## `AISight.feet_clear`, a walk; without, `AISight.ground_clear`, the line of fire), up to the edge
## of the target's own ground when it stands on some (a body that cannot move lays it under its own
## feet: `_walk_goal`).
func _ground_clear_now(holes: bool = true) -> bool:
	if target == null:
		return true
	var goal: Vector2 = _walk_goal()
	if goal.distance_squared_to(actor.place()) <= 1.0:
		return true
	if holes:
		return AISight.feet_clear(actor.projectiles, actor.place(), goal, actor.hovers_on())
	return AISight.ground_clear(actor.projectiles, actor.place(), goal, _fires_low())


## Where a walk at the target heads: its feet, or for a target standing on its own ground (a body
## with no Mover, a training dummy) the point on the way to them just outside that ground, so its
## own footprint never stands between the two.
func _walk_goal() -> Vector2:
	var feet: Vector2 = Actor.place_of(target)
	if _target_actor == null or actor.projectiles == null or _target_actor.id < 0:
		return feet
	var box: Rect2 = actor.projectiles.grid().footprint_of(_target_actor.id)
	if not box.has_area() or not box.has_point(feet):
		return feet
	var back: Vector2 = actor.place() - feet
	if back == Vector2.ZERO:
		return feet
	var out: float = box.size.length() * 0.5 + GROUND_MARGIN
	return feet + back.normalized() * minf(out, back.length())


## True when a shot from the actor's body would reach its target's: no wall and no prop's body (a
## pillar's) in the way, minding its shots' width (`AISight.fire_clear`).
func _line_clear() -> bool:
	if target == null:
		return true
	var width: float = _fire_width()
	return AISight.fire_clear(actor.projectiles, actor.place() + actor.body_offset, _target_body(), width, _fire_short(target, width))


## How wide its line of fire is either side: the widest hit width of its aimed staffs that hurt
## (`CastSense.radius`, as last read), at most FIRE_WIDTH_MOST (a spray's cone is wide, and a few of
## its drops on a pillar are no waste). A shot that grazes a pillar is spent on it.
func _fire_width() -> float:
	var width: float = 0.0
	for at in staff_count:
		var sense: CastSense = offered(at, StaffUses.FIGHT_BIT)
		if sense != null and not sense.empty and sense.harms() and sense.reach > 0.0:
			width = maxf(width, sense.radius)
	return minf(width, FIRE_WIDTH_MOST)


## True when one of its aimed staffs that hurt casts what the ground of a pond or a low wall stops
## (`CastSense.keeps_low`): its line of fire minds them then, as it is as wide as its widest shot.
func _fires_low() -> bool:
	for at in staff_count:
		var sense: CastSense = offered(at, StaffUses.FIGHT_BIT)
		if sense != null and sense.keeps_low and sense.harms():
			return true
	return false


## How far short of `body`'s centre a shot `width` either side (`_fire_width` when negative) meets
## it: its hit shape's reach (`HitShape.outer_radius`) plus the width. A prop past that point
## is no cover (`AISight.fire_clear`).
func _fire_short(body: Node2D, width: float = -1.0) -> float:
	if width < 0.0:
		width = _fire_width()
	if actor.projectiles == null or body == null:
		return width
	return HitShape.outer_radius(actor.projectiles.target_half(body), actor.projectiles.target_round(body)) + width


## Where the target's body is (its feet and its body offset): what a shot at it aims for.
func _target_body() -> Vector2:
	var to: Vector2 = Actor.place_of(target)
	if _target_actor != null:
		to += _target_actor.body_offset
	return to


## The grudge, else the nearest standing actor of another team.
func _find_target() -> Node2D:
	lookup_count += 1
	if grudge != null and _grudge_left > 0.0:
		return grudge
	if _turn_to != null:
		if can_target(_turn_to) and not _spares(_turn_to):
			return _turn_to
		_turn_to = null
	if _target_actor != null and can_target(_target_actor) and _target_actor.is_gone():
		# It follows the earth of one that burrows: nothing else finds it there.
		return _target_actor
	var found: Node2D = nearest_foe(actor, entities)
	return _parted(found) if profile.parts_targets and found != null and not actor.partners.is_empty() else found


## `found`, or the nearest other foe when a partner is after it (`AIProfile.parts_targets`): both go for one
## only with no other to go for. What taunts is gone for by all.
func _parted(found: Node2D) -> Node2D:
	var body := found as Actor
	if body != null and body.target_rank == Actor.RANK_TAUNTS:
		return found
	for partner: Node2D in actor.partners:
		var mind: AIController = (partner as Actor).controller as AIController if is_instance_valid(partner) else null
		if mind == null or mind.brain == null or mind.brain.target != found:
			continue
		var other: Node2D = _nearest_in(actor, actor.place() + actor.body_offset, SIGHT, found)
		return other if other != null and not is_shunned(other) and can_target(other) else found
	return found


## The nearest standing actor of another team than `from_actor`'s (a totem among them), or null:
## looked for in the rings of LOOKS, nearest first. A totem aims by it too (`AimController`).
## Ranked (`Actor.target_rank`; gameplay/ai/README.md, "Targets"): a body that taunts within
## `SpellLimits.TAUNT_REACH` comes first, and a shunned one (a totem) only when no other foe is found
## past it; both are Entities' bodies (`lures`: `ranked_for`, `nearest_unshunned`).
static func nearest_foe(from_actor: Actor, lures: EntitiesScript = null) -> Node2D:
	if from_actor.projectiles == null:
		return null
	if lures != null:
		var lure: Node2D = lures.ranked_for(from_actor, Actor.RANK_TAUNTS, SpellLimits.TAUNT_REACH)
		if lure != null:
			return lure
	var from: Vector2 = from_actor.place() + from_actor.body_offset
	var shunned: Node2D = null
	for ring: float in LOOKS:
		var found: Node2D = _nearest_in(from_actor, from, ring, shunned)
		if found != null and is_shunned(found) and shunned == null:
			# A totem: the nearest past it, if any, in this ring or a wider one.
			shunned = found
			found = _nearest_in(from_actor, from, ring, shunned)
		if found != null and is_shunned(found) and lures != null:
			# Two such or more: the nearest foe in the ring that is none (Entities' scan).
			found = lures.nearest_unshunned(from_actor, from, ring)
		if found != null and not is_shunned(found):
			return found if can_target(found) else null
	if shunned == null and lures != null:
		shunned = lures.ranked_for(from_actor, Actor.RANK_SHUNNED, SIGHT)
	return shunned if can_target(shunned) else null


## The nearest target of another team than `from_actor`'s within `ring` of `from` but `past`
## (a shunned one looked past), or null. Found with its centre inside the ring, nothing outside it
## is nearer; a big body only touching the ring is checked again in the next.
static func _nearest_in(from_actor: Actor, from: Vector2, ring: float, past: Node2D) -> Node2D:
	var found: Node2D = from_actor.projectiles.nearest_target(from, ring, ProjectileManagerScript.ACTOR_LAYERS, from_actor, past, from_actor.team())
	if found != null and (ring >= SIGHT or from_actor.projectiles.nearest_point.distance_squared_to(from) <= ring * ring):
		return found
	return null


## True for a body the other teams pick only when no other foe is found: a totem, and one that others
## hold unhurt (`EnemyAdds.holds`), whose holders are the ones to hit.
static func is_shunned(node: Node2D) -> bool:
	var body := node as Actor
	return body != null and (body.target_rank == Actor.RANK_SHUNNED or (body.health != null and body.health.held))


## A freed node may still sit in `target` or `grudge`, hence the Variant. A downed wizard, a down
## actor, one that is dying, one that has vanished (`Actor.is_hidden`; a Burrow's earth shows its way) and one out of the world (a totem that ended) are no targets.
static func can_target(node: Variant) -> bool:
	if TreeLater.is_gone(node):
		return false
	if node is Actor:
		var other: Actor = node as Actor
		return TreeLater.in_play(other) and not other.is_down() and not other.is_dying() and not other.is_hidden()
	return not (node.has_method("is_downed") and node.is_downed())


func _is_valid_target(node: Variant) -> bool:
	return can_target(node)


## Whether `node` is a body it fights beside, which it never goes for.
func _spares(node: Node2D) -> bool:
	return node is Actor and actor.fights_beside(node as Actor)


func _drop_grudge() -> void:
	grudge = null
	_grudge_left = 0.0
	_retarget_left = 0.0


## Chill slows the attack timers, freeze stops them (the Mover slows the walk by the same pace).
func _pace() -> float:
	return actor.combat.own_pace(actor, actor.id) if actor.combat != null else 1.0
