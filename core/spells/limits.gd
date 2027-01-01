class_name SpellLimits
extends RefCounted
## The spell runtime's numbers. Since the staffs rework (docs/milestones/M2-staffs.md, "Engine
## safeguards") there are no build limits: no complexity budget, no cap on shots, modifiers or
## payload depth, no clamps on the compiled numbers, and no limit on what a card or a trigger
## does (owner, 2026-10-29: interactions are not limited, they follow the rules). What is left is
## engine pacing that spreads load over steps and never drops anything (the per-step fire pacing,
## the zap and magnet turns; the projectile pool lives in `core/projectiles`), room made at
## start that grows when needed, and tuning. If the stress benchmark
## (bench/stress_runner.gd) or the emergent combo report shows a staff that freezes
## the game, a limit, a mana cost or a cheaper effect is decided then (owner, 2026-10-26).

const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The least damage a compiled hit does (a card may go below 1, an atom's speck; health is
## decimal), so every hit still counts.
const MIN_DAMAGE: float = 0.01

## Engine pacing, never a limit (owner, 2026-10-29: interactions are not limited, they follow
## the rules): the shots the payloads of one budget's triggers (a seat's, or the shared one) may
## make in one physics step. A fire past it waits for the next step, oldest first, and nothing is
## dropped; one fire always goes in a fresh step, however many shots it makes. The window runs
## from one `Spells.step` to the next, so one frame (the manager's step, then the runtime's) can
## hold up to twice it. Measured with tests/benchmark/fire_cap.gd (docs/DECISIONS.md, 2026-10-29).
## As many as a cast's triggers let go for its cards' price (`ChainPrice.FREE`), so what one such cast sets off goes in
## one step, but for a swarm (each wisp is a shot here, one spell there) and a hole (`Carrier.fire_weight`). Four full Favourites' largest chains bursting together took one step of 85 ms at 256, 32 ms at 64, for the
## same damage; the benchmark's heaviest builds among forty foes never waited at either (2026-12-27).
const FIRE_SHOTS_PER_STEP: int = ChainPrice.FREE
## Launches (a burst's later firings, echoes, fires waiting for their step) made ready at start;
## more are made when needed, none is dropped.
const PENDING_START: int = 128
## Damage of an echo's second firing, as a share of the carrier's.
const ECHO_DAMAGE: float = 0.5
## The most copies of one relic that count (run loop RL7a: copies stack, the owner 2026-12-03): a
## trigger's graft goes one generation deeper a copy (a split shot splits again) and an echo's echoes once
## more a copy, so this bounds both. Past it a copy adds nothing.
const GRAFT_COPIES: int = 4
## Reach in pixels of a chain's jump to the next target.
const CHAIN_RANGE: float = 96.0
## Share of its shot's damage a `zap` hits for (the shot's infusions come along).
const ZAP_DAMAGE: float = 0.5
## Zaps all shots together may make in one physics step; more wait for the next.
const MAX_ZAPS_PER_STEP: int = 32
## A zap is a chance, not a clock (owner, 2026-10-30): each body that comes within a zap shot's
## reach rolls the shot's `zap_chance` once, and on a roll that wins is zapped at a random moment
## while it is in reach (ZAP_WAIT_MOST), the body its shot is about to hit too. Shots look for bodies every ZAP_EVERY steps (half of them each
## step), which is soon enough at any speed and halves the cost. Tuned at 60 ticks a second: read it
## as `zap_every()`, the same cadence a second at the run's rate (every step at 30).
const ZAP_EVERY: int = 2
## Seconds a waiting `on near` lets pass before it looks for a foe again after it found none (four
## steps at 60 a second): many mines and fuses cost a look each every few steps, not every step.
const NEAR_LOOK_AGAIN: float = 4.0 / 60.0
## World units an `on near` must be from its caster's body (its centre) before it is armed, where its
## reach is farther (the owner, 2026-12-14: two cells): a rune with a bolt arms after a short step
## away, and once armed it fires at foes across its whole reach (`SpellLasting._lc_near`). A carrier
## of `SpellLasting.NEAR_ARMED_AT_ONCE` (attached, a pulse, a bell) is armed from the start.
const NEAR_ARM_DISTANCE: float = 64.0
## A won zap waits a random moment of the time its body stays in reach (owner, 2026-10-30: "make
## this random as well"): of the shot's way through its reach circle, or until it hits that body,
## at most ZAP_WAIT_MOST seconds (a shot that stands still, a rune); a body that leaves first is
## zapped as it leaves.
const ZAP_WAIT_MOST: float = 0.6
## Seconds after a body was zapped (or lost its roll) before the same shot or beam rolls for it
## again (owner, 2026-10-31: a held zap orbit keeps zapping what stays beside it).
const ZAP_AGAIN: float = 1.0
## The share of its life a beam that runs out has left when it starts to dissolve (Feel fades it
## from here to its end). A beam zaps nothing from then on (owner, 2026-10-31: no zap from a carrier
## that is gone): a won zap still waiting is dropped, and nothing rolls.
const BEAM_FADE: float = 0.25
## Sparks a second a zap shot with nothing in its reach throws into the air, ZAP_SPARK_SHORTEST
## to ZAP_SPARK_LONGEST pixels: looks only, they hit nothing and wait for no clock.
const ZAP_SPARKS: float = 3.0
const ZAP_SPARK_SHORTEST: float = 8.0
const ZAP_SPARK_LONGEST: float = 22.0
## Fence (core/spells/spell_fences.gd): the shots of one caster that are posts at a time, its
## oldest (pacing: a post after them takes its place as they end); the steps between two looks at who
## is joined, and between two looks of an arc for what crosses it (both tuned at 60 ticks a second:
## `Tick.at_rate`); the seconds an arc grows before it can strike, and between
## its strikes (twice a beam's: a net held in the air is to cost what it does as three Pools do); how far either side of its line it
## touches; the bodies one strike passes (more than ever stand on an arc);
## and the share of its damage an arc strikes with whose shot has no element (the owner, 2026-12-28: "a bit less
## than today's lightning, so adding an element is a real step up").
const FENCE_POSTS: int = 32
const FENCE_PAIR: int = 4
const FENCE_LOOK: int = 2
const FENCE_GROW: float = 0.12
const FENCE_BEAT: float = 0.3
const FENCE_HALF_WIDTH: float = 2.0
const FENCE_PIERCE: int = 64
const FENCE_PLAIN: float = 0.8
## Magnet shots that may pull in one physics step; the others take turns.
const MAX_PULLS_PER_STEP: int = 16
## Pixels per second a `magnet` shot pulls the enemies near it toward itself.
const MAGNET_PULL: float = 200.0
## Degrees a fan of shots (+2, +3) covers when the carrier card has no spread of its own.
const SPLIT_SPREAD: float = 30.0
## The share of a spell's mana each shot a card adds (+2, +3) costs, added up over its cards: +2 costs
## twice the mana, +3 two and a half times, +2 and +3 together three and a half (the owner's decision
## of 2026-11-27: every shot at full damage, paid in mana; #972).
const SHOT_ADD_MANA: float = 0.5
## Builds of one staff (the generations) whose shots can be in the air at once.
const GENERATIONS: int = 8
## Staffs per caster, one per button for a seat: A, X, Y and B.
const STAFFS: int = 4
## Pixels ahead of the caster that the middle of a wall stands.
const WALL_REACH: float = 28.0
## Seconds a shot made sustained by `hold` lives: until it is switched off, in practice.
const HOLD_LIFETIME: float = 100000.0
## Seconds the wizard takes to be pulled (`pull`), to swap places, and to be pushed by a recoil
## (the player's move may stop early at a wall). A teleport is at once.
const PULL_SECONDS: float = 0.15
const SWAP_SECONDS: float = 0.1
const RECOIL_SECONDS: float = 0.1
## The per-step fire and chain caps count per budget (`Actors.budget_of`): one for each seat's
## actor, and one that every actor no seat drives shares (`Actors.SHARED`), so a crowd of
## enemy casters shares one budget the size of one player's (actors G3b).
const BUDGETS: int = ActorsScript.SHARED + 1
## Live beam rows made at once (more are made when every one is on: no beam ends another,
## owner 2026-10-29), and the seconds between a live beam's hits. A beam lives its carrier's
## `lifetime`, so a held staff keeps one on.
const BEAM_ROWS_START: int = 64
const BEAM_TICK: float = 0.15
## A spiral beam's wave (rules R4f): pixels along it a wave (about a spiral bolt's, 220 px/s for
## Projectiles.SPIRAL_PERIOD), and the points it is drawn and hit along per wave. 8 a wave keeps a
## 240 px beam at 19 points, well inside the 80 its shader draws (a longer path is thinned).
const BEAM_WAVE: float = 112.0
const BEAM_WAVE_STEPS: int = 8
## A curling beam bends along its length as far as a shot of this speed turns over the same way (a
## bolt's, pixels a second), in straight pieces of BEAM_CURL_STEP pixels.
const BEAM_CURL_SPEED: float = 220.0
const BEAM_CURL_STEP: float = 16.0
## A deflected shot flies this many times faster, again at every deflect, so a rally speeds up
## (melee I3; the owner's playground, 2026-10-29). Its pool and the hit pass's sweep of its whole
## path each step are the engine's limits; nothing caps the speed.
const DEFLECT_SPEEDUP: float = 1.7
## Every flying shot's speed over life, the default motion (owner, 2026-11-05: what the Drag card
## did, now every shot's, "they look like fireworks"): it bursts out at SHOT_SPEED_START times its
## speed and eases (SHOT_SPEED_EASE, above 1 most of the change early) down to SHOT_SPEED_END times
## it as its life runs out (`ProjectileManager.set_speed_curve`). The three are picked so the shot
## still goes as far as its speed x life says: start + (end - start) x ease / (ease + 1) = 1. It
## never stops dead, so its last moments still drift. A card's `speed_start`, `speed_end` and
## `speed_ease` multiply these (`CompiledSpell`); only a carrier that flies has a speed to curve.
const SHOT_SPEED_START: float = 2.2
const SHOT_SPEED_END: float = 0.2
const SHOT_SPEED_EASE: float = 1.5
## Hammer rows made at once (more when every one is on), and the share of a slam's `lifetime` its
## ring takes to grow to its radius; it holds for the rest (the playground's 0.08 s of 0.12 s).
const SLAM_ROWS_START: int = 16
## Pulse rings (`CarrierPulse`): the rows made at first; more when every one is on.
const PULSE_ROWS_START: int = 16
## A Pulse's ring is this many segments, each going out on its own line from its centre and
## stopped on its own by a wall or a body it hits (owner, 2026-11-12: "the ring should be
## 'individual' motes, that can be blocked individually").
const PULSE_SEGMENTS: int = 64
## A homing carrier that is over at once (a beam, a teleport) has no time to turn, so it bends
## toward a target as far as a homing shot turns over this many pixels of its flight (the Homing
## card's curve of 73 px bends it 43 degrees; more homing bends it further, all the way round).
const INSTANT_HOMING_REACH: float = 55.0
## Pixels per second a homing still shot (a rune) creeps toward its target (rules R4i): below the
## slowest walking enemy (30), so a rune that homes is a trap that follows, never a chaser one can
## not walk away from, and over a rune's 8 s it creeps about the Homing card's reach (160 px).
const HOMING_DRIFT: float = 24.0
## A homing teleport lands with its body's centre this far outside its target's hit circle (a
## wizard's body radius), not on it.
const LAND_CLEARANCE: float = 6.0
## A burrow is under the ground this many seconds at most, digging in included, whatever lengthens it: nothing reaches
## its caster there (the owner, 2026-12-24: "so it isn't too safe"). Its staff then rests BURROW_REST at least, and
## no other cast takes its body under again before that (`FadeAway.tired`).
const BURROW_MOST: float = 2.2
const BURROW_REST: float = 1.5
## Seconds of it that go to digging in (`Tunnel.MOVE`'s `out_seconds`): what an AI takes off its reach.
const BURROW_DIG: float = 0.25
## A dash strikes the bodies within this many pixels of its mover's way (about a body: rules
## R4c), and a teleport those within LAND_REACH of where it lands (a small circle that still
## reaches the target a homing teleport landed beside).
const PASS_REACH: float = 8.0
const LAND_REACH: float = 24.0
## A dash or teleport with `deflect` turns the shots within this many pixels of its mover: past a
## wizard's hurt circle and a step of closing speed, so it turns them before they hit the body.
const MOVE_GUARD_REACH: float = 24.0
## A dash strikes what its mover passes for this long after its own time: its body is moved,
## and its place told, a step or two after the cast.
const PASS_GRACE: float = 0.05
## Homing legs a live beam row has room for at first (it grows): a homing beam bends on to a new
## target after each hit, as many as its pierce gives (as a homing shot picks a new target after
## a hit).
const BEAM_LEGS_START: int = 8
## Each homing card after the first multiplies the turn rate (and an instant carrier's bend) by this.
const HOMING_STACK: float = 1.5
## A second look (`Projectiles.set_second_look`): how far it sees its nearest foe (pixels; a bolt's
## whole flight is 264, which it has again from where it stopped), how long before it goes on it takes
## its aim (seconds: what whoever must dodge it has to see it by), and the share of its speed it has
## crept up to that way by then.
const SECOND_LOOK_REACH: float = 280.0
const SECOND_LOOK_AIM: float = 0.25
const SECOND_LOOK_CREEP: float = 0.3
## The pieces of its flight a curling shot's lead is worked out over (`ProjectileMoves.curl_led`).
const CURL_LEAD_STEPS: int = 24
## Swing rows made at once (more are made when every one is on: no swing ends another).
const SWING_ROWS_START: int = 16
## Degrees the staff leans back past the start of the arc before a sweep and swings on past its
## end; the sweep's ease runs over the whole turn, and only the arc itself hits.
const SWING_LEAN: float = 22.5
## How wide a swing of two blades that shut strikes at most (degrees; `StaffBase.snips`).
const SNIP_ARC: float = 50.0
## Moves of shots whose end point is still to come (a dash whose caster is a shot) with room made
## at once; more is made when needed.
const SHOT_MOVES_START: int = 64

## Seconds a rune hits nothing after it is placed (owner, 2026-11-06: a trap arms): then it hits
## whatever is on it, the body whose hit cast it too (`CarrierRune`).
const RUNE_ARM: float = 1.0
## Seconds a pool's liquid is in the air, thrown out of the staff, before the pool lies where it
## lands (the owner, 2026-11-16: "the pool should wait for the landing before it hits"): it hits
## nothing and touches no floor until then (`CarrierPool`). Its look waits as long (`ARRIVE` in
## content/spells/carriers/pool/pool.gdshader, and its card's motes' `start`).
const POOL_LAND: float = 0.25
## The Bell (`CarrierBell`): seconds it falls before it lands (its shadow is everyone's warning, whoever
## cast it), and half its wall's thickness (pixels).
const BELL_FALL: float = 0.5
const BELL_RIM: float = 2.0
## Struck, it rings: at most once every BELL_GAP seconds, a ring of sound that runs out to BELL_RING
## times its radius in BELL_RING_TIME seconds (less than the gap: one ring at a time).
const BELL_GAP: float = 0.3
const BELL_RING: float = 2.6
const BELL_RING_TIME: float = 0.25
## How much it takes before it breaks: a strike from outside costs one, one from inside
## BELL_INSIDE_COST, so three from inside set free whoever is shut in.
const BELL_STRENGTH: int = 9
const BELL_INSIDE_COST: int = 3
## Seconds its look takes to lift and fade once it stops standing there (it blocks nothing then).
const BELL_LIFT: float = 0.35
## Seconds between a pool's strikes of what stands in it (`CarrierPool`): every tick it forgets the
## bodies it touches, so each is hit again, its infusion's status put on again.
const POOL_TICK: float = 0.5
## How far ahead a pool spreads when its carrier card has no `ray_length`, in pixels.
const POOL_REACH: float = 64.0
## A black hole's pull at the edge of its `pull_reach`, as a share of its `pull_strength` at its core
## (docs/milestones/black-hole-carrier.md H2): it falls in a straight line from the core to this.
const HOLE_EDGE_SHARE: float = 1.0 / 6.0
## A black hole's collapse strikes every body within half its `pull_reach` with this many times its
## damage, and throws it outward with its knockback (H6).
const HOLE_COLLAPSE: float = 3.0
## How far a black hole's collapse reaches, as a share of its pull reach (H6).
const HOLE_COLLAPSE_REACH: float = 0.5
## A black hole bends the flying shots in its reach, and the other holes drifting in it, by its
## `pull_strength` over this, in radians a second at its core (240 / 8 = 30), falling off as its pull
## does (H4; the owner, 2026-12-04: "A black hole should curve shot waaay more", 6 times the 48 it was:
## nearly a trap, a shot that comes in swings round into its core).
const HOLE_BEND_PER: float = 8.0
## The most a black hole bends a shot, in radians a second at its core, and the most it pulls a foe at
## its core, in pixels a second before mass (H2, H4): its pull grows with its size (the owner,
## 2026-12-04: "Do gravity for a bh increase with its mass?" "Yes, with size"), and a well fed hole
## (up to the room-size bound, some 17 times its full size) would turn a shot round in one step and
## throw a foe through its core and out again each step. Technical bounds, above the card's pull at
## its full size in its suck (240 / 8 x 2.5 = 75 rad/s; 240 x 2.5 = 600 px/s), so a hole up to its
## full size pulls exactly as its card's numbers: at 60 steps a second a shot turns at most 1.5 rad a
## step, a foe moves at most 20 px a step.
const HOLE_BEND_MOST: float = 90.0
## The least share of its card's pull a black hole pulls and bends with, however small it is (H2, H4;
## the owner's answer on #1170, 2026-12-04: "floor at 40%"): a just-born hole (15% of its full size)
## still curves shots clearly (240 / 8 x 0.4 = 12 rad/s). Its reach still follows its size.
const HOLE_PULL_FLOOR: float = 0.4
const HOLE_TUG_MOST: float = 1200.0
## How much a black hole grows with each thing it swallows (a shot, a prop), a share of its full size
## (H1; the owner, 2026-12-04: "A black hole can start smaller, but it can grow bigger"): with no most,
## its pull held only to the room's longer side (`ProjectileManager.room_size`, the technical bound).
const HOLE_MEAL_GROW: float = 0.05
## How fast a black hole grows at most, in shares of its full size a second: a meal or a merge swells it
## over a few frames, never in one jump (Smooth).
const HOLE_GROW_RATE: float = 1.0
## The seconds a black hole merging into a bigger one takes to spiral in (H10).
const HOLE_MERGE_TIME: float = 0.3
## Every pair of holes pulls each other as gravity does (H11; the owner, 2026-12-04: "Plain gravity"),
## at any distance: HOLE_ATTRACT (pixels cubed a second squared) times the puller's size (its share of
## its full size) and pull share (its suck, its freeze), over the cube of their distance softened by
## HOLE_ATTRACT_SOFT pixels: a hole half grown pulls one 40 px off at about 30 px/s², so a hole passing
## near another swings round it. Under the softening the pull is a spring's, so holes circling close
## keep their orbits as they grow, only a little tighter.
const HOLE_ATTRACT: float = 120000.0
const HOLE_ATTRACT_SOFT: float = 16.0
## Holes cast together (a +2's, a Multicast's) open on a ring round where they were cast, this many
## pixels between neighbours, each pushed round it at HOLE_BIRTH_SPIN times the speed that would hold
## them in a circle at their birth size (H11; the owner, 2026-12-04: "Plain gravity + birth push"). A
## little faster than a circle, as gravity grows with them: tuned so a pack of two to four card holes
## circles its middle two to three times in its life, some 8 to 30 px apart, lopsided, as it drifts
## on along the aim at the card's speed, and does not merge on its own.
const HOLE_BIRTH_GAP: float = 30.0
const HOLE_BIRTH_SPIN: float = 1.2
## Holes cast together are one such pack when their aims are within this cosine of each other (45°):
## a +2's fan or a Multicast's, not a Penta's ring aimed all round.
const HOLE_BIRTH_AIM: float = 0.7
## The most any pair of holes changes a hole's own velocity by (H11), pixels a second a second.
const HOLE_PULL_MOST: float = 400.0
## The share of the damage of each shot a black hole ate that its collapse adds (H6).
const HOLE_FEED_SHARE: float = 0.2
## The share of a beam's damage that a black hole whose core it ends at is fed on each of its ticks
## (H5, H6): HOLE_FEED_SHARE every POOL_TICK the beam stays, paid by the beam's ticks (BEAM_TICK).
const HOLE_BEAM_FEED: float = HOLE_FEED_SHARE * BEAM_TICK / POOL_TICK
## A black hole's collapse strikes with at most this many times its damage, however much it ate (H6).
const HOLE_FEED_MOST: float = 10.0
## A black hole's last suck (H6, the owner, 2026-12-03: "implode then burst"): for this many seconds
## before its freeze its pull, and its bend of shots, are HOLE_SUCK_PULL times as strong.
const HOLE_SUCK: float = 0.5
const HOLE_SUCK_PULL: float = 2.5
## Its freeze: the last seconds of its life it holds still, pulling nothing and swallowing nothing,
## before it bursts (its collapse, at its life's end). Its card's `look_fade` is HOLE_SUCK plus this
## (its look shrinks to a point over the suck and holds it over the freeze).
const HOLE_FREEZE: float = 0.15
## The most of a black hole's life its suck and freeze take together: a shorter-lived hole (a payload's,
## Point Blank's) sucks and freezes over this share of its life, the two in the same proportion.
const HOLE_END_SHARE: float = 0.25
## Its burst throws what it strikes with this many times its knockback (H6).
const HOLE_BURST_THROW: float = 1.5
## A collapse made violent (the owner, 2026-12-03: The Big Bang, content/relics/big_bang/: "When a black
## hole dies, whatever it consumed explodes violently outwards"; 2026-12-04: "Stronger, no cap"): its
## card's `collapse_bang`, one a copy of the relic (a card change), at most GRAFT_COPIES of it counted
## (`CarrierBlackHole.bang_of`). Each bang adds HOLE_BANG_BASE times its damage to its burst (a hole that
## ate nothing is a bit stronger) and counts what it ate HOLE_BANG_FEED times more; a bang's burst has
## no most (`collapse_share`).
const HOLE_BANG_BASE: float = 1.0
const HOLE_BANG_FEED: float = 1.0
## How much a bang widens its burst's reach and grows its throw (`CarrierBlackHole.bang_grow`): each
## bang HOLE_BANG_GROW, plus HOLE_BANG_GROW_PER for each thing it swallowed, with no most. Its reach is
## HOLE_COLLAPSE_REACH of its pull reach times one plus that; its throw HOLE_BURST_THROW times one plus
## HOLE_BANG_THROW_SHARE of it.
const HOLE_BANG_GROW: float = 0.2
const HOLE_BANG_GROW_PER: float = 0.1
const HOLE_BANG_THROW_SHARE: float = 0.5
## The technical bounds of a bang's burst, only so the game holds: its reach at most this many pixels
## (a screen-sized room's diagonal, 640 by 360: past it a strike only sweeps empty space and walls), and
## the push it throws with at most this many pixels a second (the top of a card's own `knockback`
## range, a push a body's walk takes).
const HOLE_BANG_REACH_PX_MOST: float = 734.0
const HOLE_BANG_PUSH_MOST: float = 2000.0
## A black hole swallows every breakable prop whose middle comes within this share of its pull reach
## (H8: `PropBase.swallowable`).
const HOLE_SWALLOW_REACH: float = 0.5
## The most wells open at once (the projectile manager's `open_well`, H7): a seventeenth black hole
## collapses the oldest early.
const WELLS_MOST: int = 16
## Pixels of slack on "a payload starts touching the body that fired it": a payload starts where
## the shot that hit was, whose centre may stand its own radius off the body, more than the
## payload's when that shot was bigger (a `bigger` bolt's 8 px against an atom's 1.5).
const SOURCE_TOUCH: float = 8.0
## How long the barrier a Barrier card's hit gives lasts, in seconds.
const BARRIER_SECONDS: float = 4.0
## Knockback of one hit in pixels per second (M1's fire bolt had 120).
const KNOCKBACK: float = 120.0
## A heavy hit's knock into a wall hurts for this share of the hit's damage (at least 1).
const SLAM_SHARE: float = 1.0
## A body a Plow hit carries, pinned against a wall, takes this share of the hit's damage (at least
## 1): twice heavy's slam (boss plan OB11, decision 10).
const PIN_SHARE: float = 2.0
## A flying shot with Plow passes through this many more of what it hits than its pierce, carrying
## the bodies (a battering ram, boss plan OB11): its pierce is raised by this many.
const PLOW_MOST: int = 8
## A carried body slips off when it is this many pixels farther aside of its carrier's way than the
## pass that struck it reaches (its own size in that), so a step's drift lets nothing go.
const PLOW_SLIP: float = 4.0
## Room for this many carries at first (`Plow`); the list doubles when it is full.
const PLOW_ROOM: int = 8
## Pixels a payload fired when a shot expires starts back along its path, so a shot that
## ended on a wall fires in front of it.
const EXPIRE_BACKOFF: float = 2.0

## Skyfall (`core/spells/skyfall.gd`): how far up the screen from its spot the hole opens (fixed:
## owner, 2026-11-09, no card changes it), and how long it is open before the carrier falls.
const SKYFALL_HEIGHT: float = 56.0
const SKYFALL_SECONDS: float = 0.6

## Totem (`core/spells/totem.gd`; the owner, 2026-12-17). How long a totem stands and casts ("4 s"),
## how many of the other teams' hits break it, whatever their damage ("3 hits"), the least time
## between two of its casts (its staff's pace, its carrier's wind-up and wind-down, is never
## quicker), how far ahead of its caster it is planted (the old Decoy's step: twice its size), and
## how far apart the totems of one cast stand in their fan (degrees between two, each shot a card
## adds being one more totem).
const TOTEM_SECONDS: float = 4.0
const TOTEM_HITS: float = 3.0
const TOTEM_LEAST_GAP: float = 0.25
const TOTEM_AHEAD: float = 16.0
const TOTEM_FAN: float = 30.0
## Taunt: how near a body that taunts must stand to an AI of another team for it to be that AI's
## first pick (`AIBrain.nearest_foe`, Entities' `ranked_for`), in pixels: past this, it picks as ever.
const TAUNT_REACH: float = 320.0

## The portal (docs/milestones/portal.md). Seconds a body that came through a portal waits before another takes it (P6).
const PORTAL_REST: float = 0.4
## Exits a portal row has room for at first; it widens for a portal with more (no cap: owner,
## 2026-11-09, "Caps are not logical").
const PORTAL_EXITS_START: int = 24
## Portal rows made at once; more are made when needed.
const PORTAL_ROWS_START: int = 8

## Penta (docs/milestones/portal.md, "Penta"). How far its ring stands from its caster's centre.
const PENTA_RING: float = 64.0
## A penta's ring stands no further out than this share of its carrier's reach (`Carrier.reach_of`),
## so a carrier that goes a short way (an atom's flight) still meets in the middle.
const PENTA_WITHIN: float = 0.8
## How fast a penta's ring turns, in radians a second (owner, 2026-11-06: "rotate continuously"):
## once round every two seconds.
const PENTA_TURN: float = PI
## How far a ring of copies (a Nova's ways, a Penta's ring) turns on from one cast of its card to
## the next, as a share of the gap between two copies (owner, 2026-11-16: "Can the nova rotate for
## each cast? I also think Penta should do this"): the golden ratio's, so casts in a row never stand
## the same and no copy keeps one way (a Nova's straight back across its caster every cast, a
## Penta's where its turning back and forth would bring it again).
const RING_STEP: float = 0.6180339887


## The steps between a zap shot's looks for bodies at the run's tick rate (ZAP_EVERY, tuned at 60;
## `Tick.at_rate`).
static func zap_every() -> int:
	return TickScript.at_rate(ZAP_EVERY)


## MAX_ZAPS_PER_STEP (tuned at 60 ticks a second) at the run's rate: the same zaps a second
## (`Tick.per_step`).
static func max_zaps_per_step() -> int:
	return TickScript.per_step(MAX_ZAPS_PER_STEP)


## MAX_PULLS_PER_STEP (tuned at 60 ticks a second) at the run's rate: the same pulls a second
## (`Tick.per_step`).
static func max_pulls_per_step() -> int:
	return TickScript.per_step(MAX_PULLS_PER_STEP)


## What passes over the floor touches it once every this many pixels of its way (the cover's cell,
## `CoverLayout.CELL`), at most PASS_MOST times a step (a blink's way is touched at its end).
const PASS_SPACING: float = 16.0
const PASS_MOST: int = 64
