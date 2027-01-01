extends Node2D
## The projectile manager: one autoload ("Projectiles") that simulates every
## spell projectile in bulk and draws them all in one batch. Projectiles are
## rows in packed arrays, never nodes, so thousands cost little (caps: 1,000 on
## the web, 6,000 on desktop; DEFAULT_CAP_WEB, DEFAULT_CAP_DESKTOP).
##
##     Projectiles.add_target(enemy, 10.0, Projectiles.LAYER_ENEMY, actor_id)
##     Projectiles.spawn(caster, origin, direction * 300.0, 1.5, 4.0, Projectiles.ACTOR_LAYERS)
##
## Targets are Node2Ds registered with a radius, a layer and their owner actor. A projectile
## hits the targets on the layers in its `hit_layers` mask and on both actor layers
## (ACTOR_LAYERS: everything hurts everything, actors G3c). A hit sends
## `Events.projectile_hit(caster, target, position, tag)`; the projectile then
## ends, unless it has `pierce` left, and `combat` turns the event into damage.
## The `tag` is the opaque int given to `spawn()`: the manager stores it and
## sends it back unread, so whoever spawned the shot (a spell) can look up its
## damage and effects from it. The manager knows nothing about damage, spells
## or gameplay.
##
## Hits are found with a spatial grid of the targets (cells of GRID_CELL
## pixels, each target in the cell of its centre). The path a projectile covered
## this step is checked as a segment, and the cells searched are those the
## segment touches, widened by the projectile's radius and the largest target
## radius registered. So fast shots and big targets (bosses) are both found, at
## any speed; the cost only grows with the length of the step. When a segment
## touches several targets, the one nearest the start of the path is hit first,
## and the event carries the point on the path closest to it. A piercing
## projectile hits every target its path passes through in one step (a fast shot
## through a crowd), nearest first, as its pierce allows. It hits a target once
## while it touches it, and again only after it has left it (owner, 2026-10-29:
## an orbit ring hits a target each time it comes round): it remembers the targets
## it is touching, as many as they are, and forgets one its path no longer touches.
##
## The hit work of one step is bounded (WORK_PER_STEP), so a burst of hits in a
## crowd is spread over a few steps instead of stalling one frame. When the
## budget runs out, the projectiles not yet tested still move, but are not
## hit-tested this step; the next step starts with them, so nobody is starved.
## No damage is lost to it (shot scale H2): a deferred shot keeps the start of
## the path it was not tested on (`_untested`), and its next test sweeps the
## whole path since then, so a fast shot skips no target, and a shot that ends
## (its life out, a wall, out of bounds) is tested first whatever the budget.
## The budget is fixed work, never measured time, so every machine defers the
## same shots (online-ready, rule T1). It is per `step` call, not per frame: if
## the engine runs several physics steps in one frame to catch up, each has its own.
##
## Drawing: a shot is built by the shot shaders on a pixel grid (staffs B6a; the glow look,
## 2026-10-27): a small white-hot core in the ramp of its first infusion's colour (`set_core`;
## its caster's ramp for a plain shot), a soft glow round it, and particles given off in the styles
## of all its cards (`set_look`), mixed at random. Its tail and particles are motes left in the
## world where the shot was (see SPARK_TAIL and SPARK_BIRTH_STRIDE; the owner, 2026-10-28, and
## tails as motes, 2026-11-05), so they bend with any path and cool where it ended (a dash's streaks
## are Feel's, a `stream` cue part). It is drawn about its hit size (`look_size`). Shots in
## the enemy ramp (`Actors.RAMP_ENEMY`, and a shot of no actor) are drawn by the same shaders
## (`ramp_look`), one layer above, so a dangerous shot never hides under a friendly one (staffs
## F9b: the old enemy shot's own texture is gone). One shader per kind of thing drawn, each in a
## batch of its own (the owner, 2026-10-29; core/README.md, "The shot shaders"): a flying shot
## (its core and the core's light; the tail is motes) by `shot_head.gdshader`, as small quads its
## vertex stage places (`head_mesh`, so the fragment stage stays small), a still shot by its card's
## own shader (`register_body`: a rune's, a wall's stones, a pool's puddle) or, when its card names
## none, the plain `shot_still.gdshader`.
##
## Casters (actors G3a, docs/milestones/M2-actors.md): a shot's caster is an actor id (0 to
## ACTORS - 1, `core/actors`) or NO_PLAYER (`Actors.NONE`, a shot of no actor). Nothing here
## asks whether a caster is a wizard or an enemy; the actor table answers four questions, read
## once when a shot is spawned and kept with it (a shot keeps the caster it was cast by):
## - **team** (`team_of`), only for aim: homing and `nearest_target`'s team skip pick foes
##   (`Actors.is_foe`: another team, never the world's props), and a shield stops other teams' shots. Never for whether a hit lands: every shot and
##   beam hits both actor layers (ACTOR_LAYERS, actors G3c, owner 2026-10-28: "Everything should
##   be able to damage everything."), its own caster's body too: a shot spares only the body it
##   started on, until it has left it (`exclude`; owner, 2026-11-06: "a players own spells should
##   hurt the player"), a ray the same along its path, and a sweep spares the body it is cast from
##   (their `exclude`).
## - **ramp** (`ramp_of`): which batch draws it and in which colours (`look_color`, `tint_of`).
## - **budget** (`budget_of`): whose share of the pool the cap drops from first: one bucket per
##   seat and one that every actor no seat drives shares (`Actors.SHARED`).
## - **body**: targets name their owner actor (`add_target`, `set_target_owner`).
## The table is `actors` (tests set their own), else the `Actors` autoload; with none, every
## caster is no actor (no team, the enemy ramp, the shared budget).
##
## Walls: `set_walls(rects)` (or `add_wall_body(body)` for a room's static body) gives
## the solid parts of the room. They are rasterised into a grid of WALL_CELL
## pixel cells, so a wall check is a walk over the cells the step's path crosses
## (a few for a normal shot, all of them for a very fast one) and needs no physics query. A
## projectile whose path enters a solid cell ends there, even a piercing one,
## unless `set_bounce` gave it bounces (then it turns back). It is checked as a
## point, not a circle. The step is cut at the wall first, so a target in front of the wall is still hit by a fast
## shot, and one behind it is not. The wall walk is not charged to the work
## budget above (its length is capped instead). `wall_hits` counts these ends.
## `clip_to_walls(from, to)` shortens a segment to the first wall.
##
## Ground (props W4, docs/milestones/props.md): `set_footprint(actor, centre, size, radius, low)` lays the
## ground a body that cannot move stands on (a prop's, a training dummy's: `Footprint`) into a grid
## of its own over the same cells, which bodies walking see (`slide_body`, `circle_blocked`) and, unless
## it is `low`, an AI's line of fire (`ground_clear`):
## shots, rays and lines of sight pass it, and hit the body as any other, by its hurt circle.
## `spawn` refuses
## (-1, counted in `wall_hits`) a shot that starts inside a wall, so it takes no
## pool slot and evicts nobody at the cap. Each wall end, and each hit on a
## target, also sends `Events.projectile_impact(caster, target, position,
## direction)` (target `null` for a wall), so a listener can show dust or a spray
## without asking the manager anything; it changes nothing here.
## A solid shot (`set_solid`, the Wall card, rules R4 F6) is a wall too while it lives: a
## segment across it that lies in the wall grid (shots end on it or bounce off it, a ghost passes)
## that bodies cannot walk through (`slide_body`). It hits along that segment.
##
## The global cap (`get_cap()`, set by platform: DEFAULT_CAP_WEB or
## DEFAULT_CAP_DESKTOP) degrades gracefully. When it is full, a new projectile
## is never refused: the oldest projectile of the budget that owns the most of them
## is dropped (in constant time: each budget's projectiles are a list in spawn
## order). The budgets are one per seat and one every actor no seat drives shares
## (`Actors.budget_of`), so nobody is starved, a seat that floods the screen only
## loses its own old shots, and a crowd of enemies only its own. `dropped` counts
## these. Spell limits (projectiles per cast, trigger depth) keep the cap from
## being reached often.
##
## Expiry: a shot that ends because its life ran out, or on a wall, sends
## `Events.projectile_expired(caster, position, tag)` once, after it is removed (so a
## handler may spawn at that spot). A shot that ends on a hit (`projectile_hit`), that
## leaves the bounds, or that the cap drops sends nothing: those did not run out.
##
## Motion: `MOTION_STRAIGHT` (default) flies on its velocity; `MOTION_STILL` (the
## rune) does not fly: its velocity is ignored and it waits for a target to enter its
## circle (homing creeps it toward one). It still ends by life or by a hit, as any shot does.
##
## Queries: `nearest_target(point, radius, layers, exclude)` and `targets_in(point,
## radius, layers, out)` use the same grid as hits, so chain, homing and area effects
## never loop over every enemy. A target counts when its hit shape (`HitShape`: a circle, or a
## box for a long body) overlaps the circle (point, radius). They see the target positions of the start of the latest
## step (a query after `add_target` and before the next step refreshes the grid
## first), so inside a hit handler they are exact for that step.
##
## Orbit: `set_orbit` turns a live shot into one that circles its caster's body (or a shot or a
## point, see "Casters" below), the Orbit card (core/spells/orbit.gd). The body's position comes
## from a per-actor anchor that `set_anchor(caster, position)` is given every physics step (by the
## body), so the manager never looks up a node. The shot's place is the anchor plus a turning
## offset, so it follows a walking wizard; it turns by its drift plus its own speed over its radius
## (its speed curve still acting), and its velocity is the tangent. Nothing else about it changes:
## it keeps its body and look, ends on a room wall as any shot does (a ghost one passes), and the
## threat asks see it. It ends quietly, with no event, when its owner's anchor is cleared
## (`clear_anchor`: the wizard left or fell). A step in which the anchor jumped far makes a long
## path, which the hit-work budget bounds as it does for any fast shot.
##
## Homing: `set_homing(slot, turn_rate, within)` makes a straight shot turn toward a
## target no further than `within` pixels from it (picked at random and kept while it can), at most `turn_rate` radians a
## second at its speed then (`set_homing_curve(slot, curve, within)`: on a curve of that radius),
## keeping its speed and its curve whatever its speed later; a still shot creeps toward it at SpellLimits.HOMING_DRIFT. The caller says how far (`CompiledSpell.homing_range`); there
## is no default here, so a new caller cannot quietly get another carrier card's reach.
## The search runs on the grid and only every HOMING_PERIOD-th step of a shot (slots take
## turns, so the cost is spread); in between the shot keeps turning toward the point it
## found. It homes only on a foe (`Actors.is_foe`: never on its shooter's own body, a body of its
## shooter's team or a prop of the world's) and never on targets it just hit. The search
## is charged to the step's hit-work budget (1 per target examined); when the budget is
## spent the search waits for the shot's next turn. `homing_aim` does the same for a ray.
##
## An orbit shot is an ordinary shot: `pierce` is how many hits it survives, and it hits a target
## again each time it comes round to it (after leaving it), however big the crowd.
##
## The projectile kit (staffs B1): behaviours a card gives a flying shot, set with `set_*`
## right after `spawn` (the spell runtime does it from the compiled card numbers). A plain
## shot has none and is in no behaviour's list, so no behaviour pass looks at it (see "The step").
##   bounce (`set_bounce`)  reflects off the wall face it met, `times` times; `expired_on_wall`
##                          is true while a wall end's `projectile_expired` is sent
##   ghost                  ignores walls
##   spiral (`set_spiral`)  a sine wave of the given width round the straight path
##   return                 out for half its life, then back to its owner's anchor (an
##                          expiry there); it can hit again on the way back
##   linger                 hangs still for N seconds at half its life, without using it up
##   second look            hangs still half way, turns once to the nearest foe in reach and flies
##                          a whole flight on (`set_second_look`)
##   curl (`set_curl`)      its heading turns by a fixed angle a second, always the same way
##   growth                 radius x factor per second, up to the room's size; `get_growth_of`
##   sticky                 the first hit keeps it on the target for N seconds, then it expires
##   shield                 stops N shots of other teams that touch it (`shot_blocked`)
##   deflect                turns every shot of another team that touches it and makes it its
##                          caster's, 1.7x faster (`deflect_shot`, `shot_deflected`); before a shield
## No shot spares its caster (owner, 2026-11-06): it spares the body it started on until it has
## left it (`exclude`, which the spell runtime gives every launch), then hits it as any other.
##
## Rays: `ray(...)` is an instant beam, `ray_curve(...)` a bent one, `ray_points(...)` one along
## any path of points (a live beam, which a homing one bends from target to target). They hold
## no row; see their comments. The spell runtime keeps a live beam on by casting one every step.
##
## Casters: every shot has a caster, its actor's anchor unless `set_caster_shot` (a payload's
## shot, cast by the shot whose trigger fired it) or `set_caster_point` says otherwise. An orbit
## circles its caster and a returning shot flies back to it; a caster shot that ends leaves the
## point where it was last. `move_shot` moves a shot by a card (a payload's dash, pull, recoil).
##
## Ends: `shot_ended(tag)`, a signal of the manager itself (not on the event bus), is sent
## once for every shot with a non-zero tag when it ends for any reason: a hit that spends it,
## its life, a wall, the bounds, the cap dropping it, a cleared anchor, `clear()`. It is sent
## after that shot's `projectile_hit` or `projectile_expired` handlers have run, so a handler
## can spawn children first. `remove_by_tag` is the exception: it is silent, because its
## caller is the one that revoked the tag. Every event of a shot (`projectile_hit`,
## `projectile_expired`, `shot_blocked`, `shot_deflected`, `wall_met`) names its slot as `shot`
## (-1 for a ray), so a listener can read per-shot state with `get_seq_of` and `get_velocity_of`
## while it is sent; a slot that just ended is not reused until the next spawn. `exclude(slot, node, seconds)`
## keeps one shot from hitting one target for a while.
##
## The step (shots stepped by behaviour, 2026-10-28): every shot moves on in one short common
## pass, then each behaviour's pass steps only the shots that have it, then one hit pass tests
## every shot in turn and sends the events, in the order they were always sent; see `step` and
## "Shot behaviours, stepped in passes" below, and core/README.md for how to add a behaviour.
## A hit handler sees every shot already moved for this step, also those whose turn in the hit
## pass has not come yet (the caster of an orbit or returning shot is the exception: it is read
## as it was before its turn). So a handler's change to another shot (a pull moving its carrier,
## a blink) takes effect from that shot's next step whatever the slot order, where it used to
## take effect in this step for a shot in a later slot.
##
## Nothing here allocates per frame: the arrays are sized when the cap is set,
## and the grid is reused. Coordinates are world coordinates (the manager sits
## at the origin). A handler of `projectile_hit` may spawn more projectiles;
## those start moving on the next step. Tests call `step()` directly.
##
## The code is split by job (core/README.md, "The projectile manager"; the owner, 2026-11-26), the
## state is not: every member and constant is here, with the public API, the lifecycle, `step` and a
## shot's end and its events. The rest is in one script per job, `projectile_<job>.gd` (rows, targets,
## moves, hits, walls, guards, places, rays, batches, draw), an object this manager makes, links to
## its own arrays (`_link_jobs`) and frees; a moved public function keeps a one-line wrapper here.
## The drawing reads the shots through `shot_view` (`ShotView`, core/projectiles/shot_view.gd; perf
## plan T4-10a), never these arrays in place: the view is these arrays until it is detached.

const TickScript := preload("res://core/sim/tick.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const DrawRegionsScript := preload("res://core/projectiles/draw_regions.gd")
const NativeScript := preload("res://core/native/native.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const NativePoolScript := preload("res://core/projectiles/native_pool.gd")

## The two signals the steps send. They are an object's that is no Node, so a step may send and
## connect them on the tick's thread, which the engine refuses of a Node in the tree (perf plan
## T4-11, docs/milestones/perf-t4-11-signals.md). Each is read through the property of its name
## below (`shot_ended.connect(...)`, `shot_ended.emit(tag)`), never by name on the manager; the
## manager's own sends, and its helper scripts', go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter). Listeners are called in the order they
## connected. The object keeps no reference to the manager: do not connect a lambda that captures
## it to its own signal (a cycle, never freed).
class Signals extends RefCounted:
	## A shot with a non-zero tag ended (see "Ends").
	@warning_ignore("unused_signal")
	signal shot_ended(tag: int)
	## Something met a wall and was not over (`wall_met`).
	@warning_ignore("unused_signal")
	signal wall_met(caster: int, position: Vector2, heading: Vector2, tag: int, shot: int)


## Not state: the object of its signals (`Signals`), made with the manager and freed with it; a
## snapshot's restore keeps it, so listeners hear on. The two properties below hand its signals
## and are no members (core/sim/README.md).
var _signals: Signals = Signals.new()

## A shot with a non-zero tag ended; see "Ends" above. `shot_ended.connect(...)` and
## `shot_ended.emit(tag)` are written as for a signal declared here.
var shot_ended: Signal:
	get:
		return _signals.shot_ended
## Something met a wall and was not over (for `on wall`, which also fires on a shot's last wall
## through `projectile_expired` and `expired_on_wall`): a shot bounced off one, or a ray (sent
## with `hit`) turned at one or ended on one. `position` is just out of the wall and `heading`
## the way it goes on (at a ray's end, the way it came). `shot` is the shot's slot; a ray's is -1.
## (`wall_met(caster: int, position: Vector2, heading: Vector2, tag: int, shot: int)`.)
var wall_met: Signal:
	get:
		return _signals.wall_met

## Every caster number there is: the actor ids (see "Casters").
const ACTORS: int = ActorsScript.ACTORS
## The drop buckets (`_owned`): one per seat and the shared one (`Actors.budget_of`).
const BUDGETS: int = ActorsScript.SHARED + 1
## Motion modes of a shot (see the class doc).
const MOTION_STRAIGHT: int = 0
const MOTION_STILL: int = 1
## Only `set_orbit` makes this one, from a straight shot.
const MOTION_ORBIT: int = 2
## `_caster_slot` values that are no slot: the casting actor's own body (its anchor; any actor, a
## player's or an enemy's), or a fixed point.
const CASTER_BODY: int = -1
const CASTER_POINT: int = -2
## Per-shot flags (`_flags`), set by the `set_*` calls below.
## Bit 1 is F_FALLING (`set_floor`: a shot falling onto its floor line, Skyfall); bit 2 was
## F_SELF_LIVE (a shot that may hit its caster once it has left it), gone 2026-11-06.
const F_FALLING: int = 1
## Bit 4 was F_ALLY (a mend shot that hits teammates), gone in actors G3c: every shot does.
const F_GHOST: int = 8
const F_STUCK: int = 16
const F_RETURN: int = 32
const F_TURNED: int = 64
const F_WAVE: int = 128
## Passed over by the hit-work budget (WORK_PER_STEP): its path from `_untested` on is still to test.
const F_DEFERRED: int = 256
## Its body is a quad (a rune's, a stone's, a card's still body): it was spawned still, and keeps
## that body whatever its motion later (Orbit sets it circling: carrier-modifiers 5B). Its drawing,
## kind and tail read this, never its motion.
const F_QUAD: int = 512
## Its hits are never merged with other shots' (`set_hits_alone`: it hits with a profile of its own).
const F_ALONE: int = 1024
## Spent by a hit in the hit pass (`_finding`): it takes no more hits, and is ended with the
## pass's other spent shots at the pass's end (`_end_spent`), its slot held until its hits are sent.
const F_SPENT: int = 2048
## It is a field (`set_field`; the `field` carrier, docs/milestones/field.md): the field pass never
## hands it back as a shot that came into a field.
const F_FIELD: int = 4096
## It is a black hole's own shot (`set_hole`; the `black_hole` carrier, docs/milestones/black-hole-carrier.md):
## the well pass neither bends nor eats it (its carrier moves holes round one another and merges
## them), and flying (`MOTION_STRAIGHT`) at a wall with no bounce left it halts just short of it,
## still, instead of ending (`ProjectileMoves.halt`); one circling its caster ends there as any shot does.
const F_HOLE: int = 8192
## It crosses the void (Void Step, the owner, 2026-12-09: "Spells can also cross if a player has the
## relic"): its caster walked the void as it was cast (`set_void_caster`, `crosses_void`), so its way
## meets walls through `RoomGrid.PAST_VOID` (`RoomGrid.shot_hit`): over the void and through a doorway's
## mouth, stopped by a built wall, a shut door and a stone. Kept for its life, as its layers are.
const F_VOID: int = 16384

## How far short of a wall a black hole's shot halts (`F_HOLE`, `ProjectileMoves.halt`), pixels.
const HALT_GAP: float = 2.0
## Seconds one sine wave of a spiral shot takes.
const SPIRAL_PERIOD: float = 0.5
## How much farther off its caster's body than it was cast a shot cast from it may be, or its line
## pass, coming at it, and still be leaving it (`exclude`, `_still_spares`): what a walking body steps
## toward its own shot as it crosses (owner, 2026-11-16: a moving wizard was hit by its own nova).
## `exclude` adds it into `_skip_near`, which the native kernel reads.
const SPARE_DRIFT: float = 4.0

## Default global caps on live projectiles for each platform. The web cap was 1,000 (the PLAN
## budget) until the first web stress run: a physics step of 14 to 20 ms made the engine
## catch up with up to 8 steps per frame (docs/DECISIONS.md, 2026-10-23), so it went to 500,
## and desktop's was 3,000. With the native kernel (native/, 2026-11-02) the manager at 6,000
## shots costs less than its GDScript did at 3,000, so both doubled: what more shots cost now is
## the hits they make (the handlers in Combat, Spells and Feel are GDScript), which is what holds
## the web at 1,000 (docs/DECISIONS.md, 2026-11-02, "Projectile caps doubled"). The GDScript
## fallback is not sized for them; every build has the module.
const DEFAULT_CAP_WEB: int = 1000
const DEFAULT_CAP_DESKTOP: int = 6000
## How many recently hit targets a piercing projectile remembers; also the most
## hits one projectile can register in a single step.
## Remembered hits (see `_remember`) made room for at first; more are made when needed.
const HIT_MEMORY_START: int = 1024
## Moves under way (see `move_shot`) made room for at first; more are made when needed.
const MOVES_START: int = 64
## The most hit-test work one step does, in units: each target examined costs 1,
## each hit costs HIT_WORK. Once it is spent, the remaining projectiles are tested
## in a later step, losing no damage (see the class doc). A fixed number, never
## measured at run time (rule T1). Sized once (shot scale H2, 2026-11-05) for a
## full crowd at the desktop cap: it asks about 93,500 a step (some 200 hits) in
## the median step and more in a busy one, and at 150,000 no shot there waited more
## than one step (tests/core/test_hit_budget.gd; at 120,000 thousands do). With the
## hits merged (hit batch A3a, the owner, 2026-11-17) a pass frees its slots in
## another order, so the shots the budget reaches first differ, and at 150,000 a few
## hundred waited two steps; at 157,500 (5% more) none waits more than one. Normal
## play uses a tiny part of it. No lost damage means the hits a step average what
## the shots make whatever the budget, so the budget only spreads a burst of them:
## the caps bound the cost.
const WORK_PER_STEP: int = 157500
## The parts of `step_profile` (shot scale H0): microseconds of `step()`'s passes in its order, the
## native kernel's own share of the hit pass, the hand-backs to GDScript (native `hits` calls) and
## the shots the hit-work budget left for a later step.
const PROF_REFRESH: int = 0
const PROF_COMMON: int = 1
const PROF_BEFORE: int = 2
const PROF_HITS: int = 3
const PROF_KERNEL: int = 4
const PROF_HANDBACKS: int = 5
const PROF_PAST_BUDGET: int = 6
const PROF_AFTER: int = 7
const PROF_PARTS: int = 8

## The work one hit counts for: the event, its handlers and the bookkeeping. A unit is one target
## examined by the native hit pass (about 0.13 us); a hit's listeners cost about 400 of them (about
## 50 us; shot scale H2, measured with H0's crowd, docs/DECISIONS.md 2026-11-05).
const HIT_WORK: int = 400
## The side of a floor cell the trail pass counts in, px (the cover's cell, `CoverLayout.CELL`).
const TRAIL_CELL: float = 16.0
## A trail's cell before its first: no cell is this.
const TRAIL_NONE: int = -2147483648
## How far above its floor line a falling shot (`set_floor`) is an ordinary shot: above it, it is in
## the air and touches nothing; within it, it hits what stands close to the line (owner,
## 2026-11-09: "only hit, if they stand close to the fake floor wall").
const FALL_BAND: float = 12.0
## The most a returning homing shot's way home bends off the line to its caster (radians): under
## a right angle, so it always closes in (`_pass_return`).
const RETURN_BEND: float = PI / 3.0
## A homing shot looks for a target one step in this many (slots take turns).
const HOMING_PERIOD: int = 4
## The threat grid (see `threat`): built from this many live shots (below, one pass is cheaper),
## its cells at least THREAT_CELL pixels and at most THREAT_GRID_MAX a side, and a shot whose path
## covers more than THREAT_SPAN_MAX cells is tried by every query instead of filed.
const THREAT_GRID_FROM: int = 256
const THREAT_CELL: float = 128.0
const THREAT_GRID_MAX: int = 64
const THREAT_SPAN_MAX: int = 16
## The behaviours that keep a flying shot from going on along its velocity as it is, so `threat`
## foresees it by more than that (`ProjectileGuards._threat_bent`): those that stop it, and curl.
const THREAT_BENT: int = (1 << B_LINGER) | (1 << B_SECOND) | (1 << B_CURL)
## The straight pieces a curling shot's way ahead is foreseen as.
const THREAT_CURL_PIECES: int = 8
## The grid pays from about this many asks in a step (its build is about two passes'): fewer asks
## in this step and the last, and each is one pass.
const THREAT_GRID_ASKS: int = 3
## The straight pieces a bent beam (`ray_curve`) is walked as.
const RAY_SEGMENTS: int = 8
## The most targets the native search of a ray's path keeps (`ShotKernel.ray_search`, its
## RAY_WALK_KEEP): a ray that wants more (its pierce + 1) is searched in GDScript.
const RAY_SEARCH_KEEP: int = 64
## The most points of its last step a swing's or beam's guard tests a shot at (`_guard_samples`).
const GUARD_PATH_SAMPLES: int = 16
## Rows `sweep`'s results hold at first; they grow when a sweep finds more.
const SWEEP_START: int = 32
## Points a ray's path holds at first; it grows when a path is longer (a homing beam bending on
## from target to target, a beam turning at many walls), so nothing limits a ray (owner,
## 2026-10-29: a beam hits every target its pierce gives, is as long as its card says, turns at
## every wall its bounces give, and nests as deep as its payloads go). Rays are not charged to
## the hit-work budget.
const RAY_PATH_START: int = 80
## Floats per projectile in the MultiMesh buffer: 8 transform, 4 colour, 4 custom data
## (the colour of the shot's core, read by the shot shaders).
const DRAW_STRIDE: int = 16
## The smallest a batch's MultiMesh buffer gets, in shots. A batch holds as many shots
## as the busiest recent frame needed, rounded up to a power of two (never above the
## cap), so a quiet batch uploads a few KB a frame rather than cap x 16 floats.
const MIN_BATCH: int = 64
## The draw batches by ramp: bolts (flying or circling) and runes (still) in the four hat ramps, and the
## shots in the enemy ramp (`Actors.RAMP_ENEMY`, and a shot of no actor), flying ones and runes
## apart (each batch has one shader), drawn above the others. (Lightning's shots and the dashes had
## batches of their own while trails drew a jagged line and streaks; since tails are motes,
## 2026-11-05, every shot draws the same mesh, and a dash draws nothing.) Their nodes are made in
## BATCH_ORDER, so at one z the bolts draw before the runes.
##
## After them come the card bodies' batches, as many as the cards ask for (`register_body`): a
## shot whose card names a shader of its own (`CarrierCard.look_shader`, in the card's folder: a
## wall's stones, a pool's puddle, a bolt's head) is drawn by it, in a pair of batches made with that
## shader and the mesh its shots are written as (MESH_QUAD, one quad a shot as a rune is, for a still
## carrier; MESH_HEAD, the shots' `head_mesh`, for one that flies or orbits): the hat ramps', then
## the enemy ramp's one layer up. Body `n` draws in BATCH_BODY_FIRST + 2 (n - 1), and + 1 for the
## enemy ramp. A body is a shader and a mesh: the same shader under both meshes is two bodies. A
## shot is drawn in its body's pair only while it is written as the body's mesh (`mesh_of`: a quad
## for a shot of a still body, `F_QUAD`, a head for any other); otherwise in its own body's plain
## batch (`_batch_of`). A body's nodes
## keep the first batches' draw order (`ProjectileBatchNodes.place_body_node`): a head body's after the bolts', a quad
## body's after the runes'. `batch_count()` says how many there are now; `batches_grown` tells when
## there are more.
const BATCH_BOLT: int = 0
const BATCH_STILL: int = 1
const BATCH_ENEMY: int = 2
const BATCH_ENEMY_STILL: int = 3
const BATCH_BODY_FIRST: int = 4
## The meshes a batch draws (`batch_mesh`): the shots' head (`head_mesh`, placed by the shader's
## vertex stage), or one quad a shot (a rune's, a stone's, a card's still body).
const MESH_HEAD: int = 0
const MESH_QUAD: int = -1
## The most card bodies: a slot's body and its batch are a byte each, so 2 x MOST_BODIES + 4 batches
## at most. A shader past them is drawn by its shots' motion's plain batch (an error names it).
const MOST_BODIES: int = 125
## The order the first batches' nodes are made in (their draw order at one z); a body's pair is made
## after them, when it is numbered.
const BATCH_ORDER: Array[int] = [BATCH_BOLT, BATCH_STILL, BATCH_ENEMY, BATCH_ENEMY_STILL]
## `_draw_out`: the totals of a drawing first (the particles asked for, the players' giants found, the
## shots drawn, the enemy shots drawn, the tail births laid, the tail asked for), then each batch's
## instances written from DRAW_OUT_FIRST on, so the totals stay put as batches are added.
const DRAW_ASKED: int = 0
const DRAW_GIANTS: int = 1
const DRAW_SHOTS: int = 2
const DRAW_ENEMY: int = 3
const DRAW_BIRTHS: int = 4
const DRAW_TAIL: int = 5
const DRAW_OUT_FIRST: int = 6
## The bodies a shot is drawn as (the shot shaders build them on a pixel grid; staffs B6a): a
## bolt's head (`shot_head.gdshader`; its tail is motes) and a still shot (its card's shader, or the
## plain `shot_still.gdshader`).
## Kind 0 is no body. A still shot is KIND_RUNE to the world (`impact_body`) whatever draws it: a
## card's own body is its batch's shader and mesh (`register_body`), not a kind.
const KIND_BOLT: int = 1
const KIND_RUNE: int = 2
## The kind travels in the alpha of the custom data as 1 - (kind + code) / KIND_STEPS, so it
## has room for kinds 0 to KIND_MAX, and the code beside it (below 0.5) rounds away when it is read.
const KIND_STEPS: float = 16.0
const KIND_MAX: int = 15
## A still shot's clock, the code beside its kind (`still_code`), so its card's shader can draw its
## coming and its going (the owner's carrier looks, 2026-11-09: a rune's crystal drops in and fills
## while it arms, a pool spills in and dries out): over its first STILL_START seconds the code is
## TRACE_FROM + TRACE_SPAN x how far through them it is, over its last STILL_END seconds of life the
## same negated (how far through its end), and 0 between. STILL_START covers a rune's arming
## (`SpellLimits.RUNE_ARM`, 1 s) and a little more; the shaders hold the same numbers
## (`still_since`, `still_left` in shot_palette.gdshaderinc).
const STILL_START: float = 1.25
const STILL_END: float = 1.0
const TRACE_FROM: float = 0.02
const TRACE_SPAN: float = 0.42
## A still shot's hit size as drawn, as a share of its quad (LOOK_GRID x zoom): the unit a still
## card's shader shapes its look in (`CarrierCard.look_shape`) and its motes leave by
## (`StillShotView.reach`). The shaders hold the same number (`STILL_HIT` in shot_palette.gdshaderinc;
## test_projectile_looks compares them).
const STILL_HIT: float = 0.15
## The look kinds a card can give a shot (`look_layer` on infusions and modifiers; see
## `set_look`). The body stays plain; each kind is a style of particle the shot gives off along
## its path (births for Feel's motes, `_give_off_sparks`), and a shot shows every kind its cards
## bring, mixed at random: the look is a set, one bit per kind. WEAVE and STREAKS also change the
## head (a weave, a longer core; `shot_head.gdshader`). A new kind of effect is a new number here
## (up to LOOK_MAX_KINDS), its rate in SPARK_RATES and a branch in `particle`
## (`shot_particle.gdshaderinc`, for still shots); a new card with an old kind needs none.
const LOOK_NONE: int = 0
const LOOK_EMBERS: int = 1
const LOOK_FLECKS: int = 2
const LOOK_GUSTS: int = 3
const LOOK_PULL: int = 4
const LOOK_SPARKS: int = 5
const LOOK_MOTES: int = 6
const LOOK_GLINTS: int = 7
const LOOK_STREAKS: int = 8
const LOOK_BURST: int = 9
const LOOK_ORBITERS: int = 10
const LOOK_WEAVE: int = 11
const LOOK_GLITTER: int = 12
const LOOK_HOPS: int = 13
const LOOK_WAKE: int = 14
const LOOK_WEIGHT: int = 15
const LOOK_RIPPLE: int = 16
const LOOK_CURL: int = 17
const LOOK_ZIG: int = 18
const LOOK_DOUBLE: int = 19
const LOOK_CONVERGE: int = 20
const LOOK_DRIFT: int = 21
## Water: drops shaken off the path that fall and splash (kind 22, Feel's poof flag until the poof
## became a flash kind of its own: flash kinds F2). 29 is the enemy ramp and 30 the exact colour:
## not kinds.
const LOOK_DROPS: int = 22
## Oil: a dark drip that hangs under the shot, stretches and falls, its sheen catching the light
## (docs/milestones/oil-spill.md; the look slots widened for it, the owner, 2026-11-26).
const LOOK_SLICK: int = 23
const LOOK_COUNT: int = 24
## The most kinds the instance data has room for: three channels of LOOK_CHANNEL_BITS bits
## (`look_color`), the two flags at the top (the enemy ramp, and Feel's EXACT past it).
const LOOK_MAX_KINDS: int = 30
## Bits a channel of the instance colour carries (green, blue, alpha), as n / (2^bits - 1): ten, so
## the look holds 30 (the owner, 2026-11-26: room for Oil's own look). A colour channel keeps ten
## bits whole on both renderers (stored as floats; `test_projectile_looks` holds every value).
const LOOK_CHANNEL_BITS: int = 10
const LOOK_CHANNEL_MAX: int = (1 << LOOK_CHANNEL_BITS) - 1
## A flag in the look, not a kind (kind 29 of the shader): drawn in the enemy ramp (Blight
## ochre, docs/STYLE.md) wherever a hat colour would show (staffs F2). Set by `ramp_look` for
## any ramp that is not a hat ramp (0-3): the shader's ramp field is two bits and this flag;
## kind 30 is Feel's EXACT.
const LOOK_ENEMY_RAMP: int = 1 << 28
## A flag just past the kinds (kind LOOK_COUNT of the shader, CLOD), so a birth's float still holds it: the shot is a
## clod of earth with grass on it (`StaffBase.throws_clods`). And the colour of one no card infuses: the palette's Oil
## light, whose ramp is earth's.
const LOOK_CLOD: int = 1 << (LOOK_COUNT - 1)
const CLOD_TINT: Color = Color("b88a3e")
## An orb (`StaffBase.throws_orbs`): the clod's flag and the weave's together, for the look has no bit left in a birth's
## float. A clod never weaves (`clod_look`), so the two are told apart by it.
const LOOK_ORB: int = LOOK_CLOD | (1 << (LOOK_WEAVE - 1))
## An orb that is a leaf (`StaffBase.throws_leaves`): a flag just past the clod's (LEAF of the shader). A birth's float
## holds it whole while no element's layer is beside it, and an infused shot is never one (`StaffCompiler`, `SpellBeds.lend_shot`).
const LOOK_LEAF: int = LOOK_ORB | LOOK_LEAF_FLAG
const LOOK_LEAF_FLAG: int = 1 << LOOK_COUNT
## A leaf that drips (LOOK_DROPS) is a fish out of the sea (`StaffBase.throws_fish`), and with a ripple beside that a coral
## one: a leaf is never infused, so nothing else is told by the two, and they give off drops and rings as water does.
const LOOK_FISH: int = LOOK_LEAF | (1 << (LOOK_DROPS - 1))
const LOOK_FISH_CORAL: int = LOOK_FISH | (1 << (LOOK_RIPPLE - 1))
## One past the greatest look a shot is given (`set_look`): the kinds, the clod's flag and the leaf's.
const LOOK_END: int = 1 << (LOOK_COUNT + 1)
## The colour of its glow and its trace.
const LEAF_TINT: Color = Color("c6d46e")
const FISH_TINT: Color = Color("52d5cf")
const FISH_CORAL_TINT: Color = Color("ff6b4c")
## A shot is drawn in a quad of LOOK_GRID x zoom screen pixels across: a rune's is
## square round its centre, a bolt's LOOK_LENGTH x zoom long with the shot
## LOOK_GRID / 2 x zoom from its front, for its tail (48 px at zoom 1), the particles it gives off
## and its glow. Its core is about 3 x zoom pixels across, and every line stays one pixel. The
## zoom is this many per pixel of hit radius, rounded and at least one (at most LOOK_ZOOM_MAX),
## so a bolt (radius 5) has zoom 1, a bigger one 2 and a rune 4: a shot is drawn smaller than
## its hit size and hits wider than it looks.
const LOOK_GRID: int = 24
const LOOK_LENGTH: int = 72
const LOOK_CELL_PER_RADIUS: float = 0.25
## The most zoom a look carries (its red channel holds ten bits, LOOK_CHANNEL_MAX: a hat ramp and
## the zoom x 4). Radius ~1,020 px, past the whole picture (640 x 360 world pixels) each way, so a shot
## bigger still is drawn covering the screen as it hits it: a stack of size cards is drawn as big as
## it hits, however many (the owner, 2026-12-19, in place of 15, where six Bigger stopped growing).
const LOOK_ZOOM_MAX: int = (LOOK_CHANNEL_MAX + 1) / 4 - 1
## A bolt-like shot of hit radius below this is a speck (an atom): its core is one pixel, no
## cross. It travels as zoom 0 in the look (`look_core_zoom`); every other shape of it, and every
## shader but the head's core, reads zoom 1 (`look_from_color` never goes below 1).
const SPECK_RADIUS: float = 2.0
## The spark pool (staffs B6b): the sparks, embers and the rest that all the shots give off come
## from one pool with a global count, `tailless_particle_cap` (a visual budget; never a build
## rule). A shot with `n` emitting kinds asks for `particles_of(look)` of them (4 + 2n, at most 12).
## Under the count everything is given off; over it the births thin by group (GROUPS): every
## caster's staff gets a fair share, and the shots of one staff thin alike within it.
## The pool's count (S5: the tails' budget went to the motes when the tails went): the births a
## frame thin only past this many particles asked, so a fight of thousands of shots keeps more of
## the look of a fight of tens. Set from the shot benchmark (`tests/benchmark/shot_gpu.gd`; DECISIONS, 2026-11-04, "Do shots need
## tails?"); the "Particles without tails" dev slider sets it (`set_tailless_pool`).
const TAILLESS_PARTICLE_CAP: int = 2048
## A teleport: a shot that moves more than this many pixels between two frames lays no tail across
## the gap (`_lay_tail`).
const TAIL_JUMP: float = 96.0
## A shot's flags in its instance (the shader's HF_*): its shot is alive (the core is drawn).
const HEAD_LIVE: int = 1
## A player's giants (`ShotGiants`; the shader's BIG_FROM): from this hit radius on. One kindles over its first
## GIANT_KINDLE seconds: how much of them is left travels in its flags' fraction, up to GIANT_YOUNG. The drawing keeps
## the slots of the first GIANTS_MOST each frame (`_giant_slots`), to draw the enemies' shots over them so they are seen.
const GIANT_FROM: float = 14.0
const GIANT_KINDLE: float = 0.35
const GIANT_YOUNG: float = 0.4
const GIANTS_MOST: int = 16
## The quad kinds of a shot's mesh (`head_mesh`; the shader's Q_*): the core's light, the core.
const HEAD_Q_LIGHT: int = 0
const HEAD_Q_CORE: int = 1
## Vertices a quad of a shot's mesh has (one triangle round its box; see `head_mesh`).
const HEAD_QUAD_VERTICES: int = 3
## The quads of a shot's mesh in draw order: the light first (void's dark heart dims what is under
## it), then the core.
const HEAD_QUAD_KINDS: Array[int] = [HEAD_Q_LIGHT, HEAD_Q_CORE]
## A shot's particles are motes (spell spectacle P1d, and since S3 the only way they are drawn;
## docs/milestones/spell-spectacle-2.md): a shot's mesh has no particle slots, and the
## particles a shot gives off are handed out as births (`spark_births`) for Feel's motes
## to throw, while something takes them (`ShotView.spark_motes`). A birth is SPARK_BIRTH_STRIDE floats:
## where (x, y), the way back along the shot (x, y), the look kind it is of (LOOK_*; 0 a plain
## shot's twinkle), the caster's ramp, the shot's look, its core colour (r, g, b) and its tag (so
## the motes can take its spell's cards' kinds; spell-spectacle-2.md, S2).
## The pool's share thins them, so the births a frame stay about as many as the pool's particles
## live (TAILLESS_PARTICLE_CAP over their life), whatever the shot count. Measured (DECISIONS, 2026-11-04,
## "Trail particles as motes"): cheaper than the shader's at 60, 400 and 3,000 shots.
const SPARK_BIRTH_STRIDE: int = 12
## Where a birth's numbers are: where (x, y), the way back (x, y), the look kind, the caster's
## ramp, the shot's look, the core colour (r, g, b from SPARK_CORE), and the shot's tag in two
## floats (SPARK_TAG its low SPARK_TAG_BITS bits, SPARK_TAG + 1 the rest: a float holds every
## integer only up to 2^24, and a spell's tag is above it; `spark_tag` reads it back).
const SPARK_X: int = 0
const SPARK_Y: int = 1
const SPARK_BACK_X: int = 2
const SPARK_BACK_Y: int = 3
const SPARK_KIND: int = 4
const SPARK_RAMP: int = 5
const SPARK_LOOK: int = 6
const SPARK_CORE: int = 7
const SPARK_TAG: int = 10
const SPARK_TAG_BITS: int = 12
## The births a frame holds at most (more moments than this a frame are a stall: they are dropped).
const SPARK_BIRTHS_MAX: int = 1024
## How often each look kind gives off a particle at a moment (by look kind; 0 the plain shot's
## twinkle, 11 the weave none).
const SPARK_RATES: PackedFloat32Array = [0.18, 0.45, 0.32, 0.4, 0.55, 0.45, 0.25, 0.25, 0.25, 0.25, 0.25, 0.0, 0.25, 1.0, 0.7, 0.4, 1.0, 1.0, 0.5, 0.5, 1.0, 0.4, 0.45, 0.4]
## A dash's speed streak: a birth of this look kind is one of the motes' dash path kinds
## (`MoteKind.dash_path`). The manager lays none: a dash's streaks are a `stream` part of its cue,
## which Feel gives off in this format (gameplay/feel/streams.gd; spell-spectacle-2.md, S5).
const SPARK_STREAK: int = -1
## Tails as motes (spell-spectacle-2.md, S5 step 4; the owner, 2026-11-05: "if only the motes could
## look more like a tail"): with the tails off, every flying shot lays its tail as births of the
## look kinds SPARK_TAIL on (the motes' kinds that are a shot's tail, `MoteKind.tail`), by distance,
## not by moment: one every TAIL_SPACING pixels of the path it was drawn along since the last
## frame on average, each gap a random 0.5 to 1.5 of the spacing, from a phase of its own
## (`_lay_tail`), so a fast shot's tail is as whole as a slow one's and a held stream of shots
## never lines its motes up. TAIL_BIRTHS a frame at most with the default births' pool (the
## "Particles without tails" slider scales it, `tail_births_cap`): past that the tails are shared out by
## group (GROUPS: a caster's staff), and the spacing of each group's tails grows by its ask over its
## share (`_group_spacing`, planned from the last frame's ask), so a fight of thousands of shots
## keeps a thinner tail on every shot of a crowded staff, never a whole tail on some of them.
## TAIL_PLAYER_SHARE of an infused shot's tail is its caster's colours, as the tail shader's
## quarter was. Its numbers: a birth's (SPARK_BIRTH_STRIDE), the way back along the shot.
##
## **Each shot its own tail kind** (the owner, 2026-11-05: "keep all three and make the shots randomly
## pick one"): a shot's births are SPARK_TAIL + one of TAIL_KINDS codes (60, 61, 62), picked once from
## its sequence (`tail_code`: the same die every frame, and in the native kernel), and the mote pool
## lays each code in its own tail kind (`MoteKind.tail`, in id order: A, B, C), so every tail is all
## of a piece and the shots of a fight vary.
const SPARK_TAIL: int = 60
const TAIL_KINDS: int = 3
const TAIL_SPACING: float = 2.0
const TAIL_BIRTHS: int = 256
## An orb's tail (`LOOK_ORB`) is thinner: a trace of where it came from.
const ORB_TAIL_SPACING: float = 18.0
const TAIL_PLAYER_SHARE: float = 0.25
## **The births are shared by staff** (the owner, 2026-11-05: a Storm that keeps splitting took
## every tail, so a Fireball cast through it had none, while the Storm's own tails were too dense
## to tell apart): every shot is in a group, its caster's staff (`group_of`: the spell tag's staff,
## the caster's first for a shot of no spell; a payload's shots are its staff's too), and the
## frame's tail births (`tail_births_cap`) and particles (`tailless_particle_cap`) are shared out
## fairly among the groups that ask (`fair_level`): a group that asks for less than an even share
## gets all it asks for, and the rest share what is left alike. So a lone Fireball keeps its whole
## tail and its embers beside a Storm of thousands of shots, which thins as before, and two Storms
## thin alike. A group is a staff, not a cast: a held Storm's many casts are one group.
## The tails are shared out of TAIL_FRESH less than `tail_births_cap`, so a cast new since the last
## frame (whose ask is not known yet) always finds room for its first frame's tail; the thinned
## groups stop at what they were given together (`tail_thin_most`; past it their tails are cut, in
## slot order), and the groups given their whole tails stop only at `tail_births_cap`. So a frame
## never lays more than the most, and a Fireball drawn after a Storm that laid past its share is
## not cut for it.
const TAIL_FRESH: float = 0.125
const GROUP_STAFFS: int = 4
const GROUPS: int = ACTORS * GROUP_STAFFS
## Particle moments a second.
const SPARK_MOMENTS: float = 60.0
## An orbit shot spirals out from its caster to its circle over this many seconds.
const ORBIT_GROW: float = 0.25
## Particles a shot keeps in the air at most (the same number as `shot_particle.gdshaderinc`'s).
const PARTICLES_PER_SHOT_MAX: int = 12
## The look bits of the kinds that give off particles: all of them but the weave.
const EMITTING_MASK: int = ((1 << (LOOK_COUNT - 1)) - 1) & ~(1 << (LOOK_WEAVE - 1))
## Build the shots from their looks (see "Drawing" above): flying shots' heads, runes.
const HEAD_SHADER: Shader = preload("res://core/projectiles/shot_head.gdshader")
const STILL_SHADER: Shader = preload("res://core/projectiles/shot_still.gdshader")
## Draw order of the shots: above the room and the wizards. The autoload is drawn
## before the current scene, so at z_index 0 the room's floor hid every shot.
const DRAW_Z: int = 50
## Draw order of a card body that lies on the floor (`set_body_ground`: a pool): over the floor's
## marks (`RoomBase.FLOOR_Z` + 1) at the bodies' z 0, a tie that the manager, an autoload before
## the world and the other areas in the tree, loses, so it draws under every body.
const FLOOR_DRAW_Z: int = RoomBase.FLOOR_Z + 2
## A shot is drawn this many times wider than its hit circle (the art has empty
## margins and a pixel-art bolt is small on a 640x360 view).
const DRAW_SCALE: float = 3.0
## How much of the caster's ramp colour tints the art (the rest stays white): a full
## multiply turned the orange bolt of a blue wizard nearly black.
const TINT_STRENGTH: float = 0.45
## The room grid's cell size (`RoomGrid`; others read it here, and the native kernel checks it here)
## and a room wall's mark in it (the manager's own checks of a shot born in a wall).
const WALL_CELL: float = RoomGrid.WALL_CELL
## The bits a shot that crosses the void sees as walls (`F_VOID`, `RoomGrid.PAST_VOID`; the native
## kernel checks it here).
const PAST_VOID: int = RoomGrid.PAST_VOID
## The room grid's place squares and its code for a square whose points `place_at` is asked about
## one by one (`shot_places`; the native kernel holds copies, checked as it is switched on).
const PLACE_CELL: float = RoomGrid.PLACE_CELL
const PLACE_ASK: int = RoomGrid.WHOLE_ASK
const ROOM_CELL: int = RoomGrid.ROOM_CELL
## Spatial grid cell size in pixels.
const GRID_CELL: float = 64.0
## Projectiles that leave the bounds by more than this are removed.
const BOUNDS_MARGIN: float = 128.0
## Target layers (bit mask): the hurtboxes of wizards' and enemies' bodies, kept apart for now
## (actors G3a); every spell hits both (ACTOR_LAYERS). They say nothing about aim: teams do.
## LAYER_PLAYER is a body of the wizards' team that is no seat's own (a totem, a possessed foe); a
## seat's own wizard is on its seat's layer (`seat_layer`, run loop RL7c), so the spells of a caster
## whose relics pass through it (`set_pass_through`) leave that layer out (`hits_of`): a mask, never a
## test of its own, so the native kernels pass it by as they pass any layer a shot does not hit.
const LAYER_ENEMY: int = 1
const LAYER_PLAYER: int = 2
## The first seat's layer; seat `s`'s is this shifted up by `s` (`seat_layer`).
const LAYER_SEAT_FIRST: int = 4
## Every seat's layer together.
const SEAT_LAYERS: int = LAYER_SEAT_FIRST * 15
## Every layer of the wizards' team.
const PLAYER_LAYERS: int = LAYER_PLAYER | SEAT_LAYERS
## A body every spell of its own side passes through, of the wizards' team and of the others (a
## totem: the owner, 2026-12-17, "Your own and allies' spells pass through it"): `hits_of` leaves its
## caster's own side's out, so only the other side's spells meet it. Neither is in PLAYER_LAYERS (the
## native kernel's list stays as it is): a totem's team is its owner's (`_team_of_target`), so aim
## and the AI find it as any body of that team; the AI ranks it last (`AIBrain.nearest_foe`), while
## the other side's homing shots may still bend to it as to any foe.
const LAYER_POST: int = LAYER_SEAT_FIRST << 4
const LAYER_ENEMY_POST: int = LAYER_POST << 1
## A body flat on the floor (one that lies in wait, `Ambush`): it is in no caster's hits of itself (ACTOR_LAYERS), so
## shots, rays, homing and aim pass over it, and only what strikes along the floor or comes down on it asks for it too
## (LOW_LAYERS: melee, pools, runes, blasts).
const LAYER_LOW: int = LAYER_ENEMY_POST << 1
## What every shot and beam hits, added to the layers it was given (actors G3c), less the layers its
## caster passes through (`hits_of`).
const ACTOR_LAYERS: int = LAYER_ENEMY | LAYER_POST | LAYER_ENEMY_POST | PLAYER_LAYERS
## What reaches a body on the floor hits (LAYER_LOW).
const LOW_LAYERS: int = ACTOR_LAYERS | LAYER_LOW
## What a caster's spells pass through (`set_pass_through`, run loop RL7c, a relic's): its own seat's
## wizard, and every other seat's.
## A hit mask (`hits_of`) holds its target layers in its low bits and, from bit SPARE_SHIFT up, one
## actor id plus one it spares whatever their layer (0 there: none): that actor's own body
## (`set_pass_actor`: a soul spares its summoner) or, with SPARE_OWNED set, every body that belongs
## to it but its own (`set_pass_owned`: a summoner spares its souls). Every target layer stays below
## SPARE_OWNED, so a test of layers alone reads it as before; each hit test also asks `spares` of the
## target's key (its own actor, `Actors.key_of`) and owner (`_target_owner`: who it belongs to). The
## native kernel mirrors it (`SPARE_SHIFT`, `SPARE_OWNED`).
const SPARE_SHIFT: int = 16
const SPARE_OWNED: int = 1 << (SPARE_SHIFT - 1)
const PASS_SELF: int = 1
const PASS_TEAM: int = 2
## The base colour of each ramp (docs/STYLE.md), by `Actors.ramp_of`: the four hat colours, then
## the enemy ramp (Blight ochre, `Actors.RAMP_ENEMY`). The one home of these colours.
const RAMP_COLORS: Array[Color] = [
	Color("#3b73c9"), Color("#d9477a"), Color("#3f8f4f"), Color("#8a4fc4"), Color("#a68a2a"),
]
## The light shade of each ramp (docs/STYLE.md), in the same order: a wizard's reticle, staff gem
## and rings (`StaffLook`), Feel's flashes in a player's colours.
const RAMP_LIGHT_COLORS: Array[Color] = [
	Color("#7fc0f0"), Color("#f59ab8"), Color("#8fd46a"), Color("#c99af0"), Color("#e3cf6b"),
]

## How a card body lies (`set_body_ground`): on the floor, under the bodies; its overlapping shots
## drawn as one.
const GROUND_FLOOR: int = 1
const GROUND_MERGES: int = 2

## There are more draw batches now (`register_body` numbered a card body): `count` in all. Sent
## where the body is numbered, which may be a step, so no view hears it: a view asks its
## `ShotView.batch_count()` each frame (Feel's still motes, perf plan T4-10f).
signal batches_grown(count: int)
## The still shots of a watched card body's batch (`ShotView.watch_body`) were drawn this frame: `view` says
## where each is, its size, colours and still clock (read from the rows by `row_*`), read now and not
## kept (it is the manager's, and lets the rows go as soon as this returns). Feel gives off a still card's motes from where its shots are
## drawn (`gameplay/feel/still_motes.gd`): view only, nothing the simulation reads.
signal still_shots_drawn(view: StillShotView)

## Not state: services, caches and scratch, set up again (core/sim/README.md); the native switch,
## which gives the same game either way (native/README.md), and the hit test's scratch, which only
## the native pass sizes ahead (both found by N2b's platform runs); `_target_id`, each target's
## node by instance id, a lookup from the node (equality only: a target's identity is its key, N5);
## a ray's scratch per nesting level (`_ray_level`) and a sweep's results (`sweep`), refilled by
## each, which a run's start must keep whole: they grow together, by the size of the first (found by
## N3c's stress runs). The target grid (`_cell_head`, `_target_next`, the cells' counts and boxes) and
## the shots' grid of a step (`_shot_head`, `_shot_next`, `_shot_reach`, `_scan_step`): filled again
## from the state before they are read (connected biomes CB3: they grow with a biome's area, about
## 190 KB for a full one), linked again by `rebuild_derived`.
const DERIVED: Array[StringName] = [&"_signals", &"breaks", &"_body_asks", &"_view_cleared", &"_slots_used", &"_cell_head", &"_target_next", &"_cell_count", &"_cell_box", &"_cell_filled", &"_shot_head", &"_shot_next", &"_shot_reach", &"_scan_step", &"events", &"actors", &"_auto_actors", &"_services_found", &"_passes", &"_pass_through", &"_void_casters", &"_targets", &"_ray_nodes", &"_ray_along", &"_ray_points", &"_ray_heads", &"_ray_walks", &"_ray_turns", &"sweep_nodes", &"sweep_points", &"sweep_heads", &"sweep_rows", &"_kernel", &"native", &"_target_mark", &"_target_entry", &"_cand_target", &"_cand_along", &"_cand_point", &"_cand_found", &"_target_id", &"_head_mesh", &"doors_watched", &"step_profile", &"profile_clock", &"native_threads", &"_finding", &"_hit_batch", &"_stopped", &"hit_table", &"hit_view", &"draw_log", &"shot_view", &"merged_turns", &"merged_opens", &"_freeing_now", &"_sent", &"_places_found", &"_one", &"_kernel_nearest", &"_kernel_near", &"_kernel_refresh", &"_refresh_counts", &"_kernel_rays", &"_kernel_wisps", &"_kernel_saw", &"_kernel_portal", &"_kernel_hazards", &"_kernel_births", &"_kernel_asks", &"_walls_at", &"_walls_when", &"_bind_stamp", &"_kernel_sweep", &"_kernel_search", &"_search_rows", &"_search_along", &"_search_points", &"_search_heads", &"_search_skip", &"_walk_skips", &"_trail_out", &"_trail_count", &"_field_out", &"_field_out_field", &"_well_out", &"_well_out_well", &"_hazard_marked", &"_hazard_grid", &"_hazard_near", &"_well_count", &"well_hit", &"_job_rows", &"_job_targets", &"_job_moves", &"_job_hits", &"_job_walls", &"_job_guards", &"_job_places", &"_job_rays", &"_job_batches", &"_job_draw", &"_batch_nodes"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_stuck_to"]
## Not state: what only the drawing reads and writes, and the functions that draw (core/sim/README.md;
## the frame's `_process`, `update_draw` and the sparks it gives off, on real time and the drawing's
## own generator).
const VIEW: Array[StringName] = [&"_process", &"update_draw", &"_catch_up_batches", &"_batch_nodes_due", &"_restyle_bodies", &"_give_off_sparks", &"_give_off_spark", &"_body", &"_body_shaders", &"_body_meshes", &"_body_exact", &"_batch_total", &"_nodes", &"_buffers", &"_mirrors", &"_still_views", &"_body_shapes", &"_body_ground", &"_merges", &"_draw_node", &"_still_node", &"_enemy_node", &"_enemy_still_node", &"_rooms", &"_batch_counts", &"_draw_out", &"drawn", &"draws", &"particle_demand", &"particle_share", &"drawn_enemy", &"_drawn_seq", &"_drawn_radius", &"_drawn_look", &"_drawn_batch", &"_drawn_color", &"_drawn_size", &"_drawn_particles", &"spark_births", &"spark_birth_count", &"giants", &"_giant_slots", &"tail_births_on", &"tail_thin_most", &"tail_spacing", &"tail_births", &"tail_demand", &"_tail_from", &"_tail_carry", &"_tail_n", &"_tail_wanted", &"_tail_thin", &"_end_births", &"_end_count", &"_end_wanted", &"_spark_moment", &"_spark_rng", &"_by_group", &"_group_start", &"_group_end", &"_group_tail", &"_group_ask", &"_group_spacing", &"_group_wide", &"_group_share", &"_group_want", &"_group_frame", &"_group_seen", &"_group_sort", &"_draw_frame", &"tailless_particle_cap", &"tail_births_cap", &"_draw_regions", &"_no_rows"]
## The run's rules a new run keeps (`begin_run`): the cap and the hit-test work a step may do, set
## from the session's rules just before (`take_rules`, online-ready N11). The tailless motes' pool,
## its tail births and whether something takes the births are this machine's look (VIEW): they
## only write what is drawn.
const RUN_KEEPS: Array[StringName] = [&"_cap", &"work_per_step"]

var events: EventsScript = null
## How many projectiles were dropped because the cap was full, since start.
var dropped: int = 0
## The slot of the shot whose event is being sent, else -1: inside the manager only (a shot that
## just ended still answers its own event's handlers). Listeners get it as the event's `shot`.
var _event_slot: int = -1
## The carrier card of the shot whose `projectile_impact` is being sent: its card's id (`set_carrier_card`; `&"bolt"`,
## `&"rune"` or `&"orbit"` by its body for a shot no card set), a strike's card, or `&"beam"` for a
## ray's hits (the manager knows no card for a ray: they are told as the beam card's) (any time
## outside these: `&""`). For looks only.
var impact_carrier_card: StringName = &""
## The carrier (its id, not its card's) that blocked, while `block_shot` sends `shot_blocked`: a
## swing's block is a parry (any time outside it: `&""`). For looks only.
var impact_carrier: StringName = &""
## The body (KIND_*) of the shot whose `projectile_impact` or `projectile_expired` is being sent, 0
## for none (a ray, a strike) and outside them: a still body goes off in its own way. For looks only.
var impact_body: int = 0
## The core colour and the look (`set_core`, `set_look`) of the shot whose `projectile_impact`
## is being sent, so its flare can take the shot's colours and card effects (white and 0 for a
## beam and outside an impact). For looks only.
var impact_core: Color = Color.WHITE
var impact_look: int = 0
## The tag of that shot (0 for a beam, a strike and outside an impact), so its motes and marks can
## be its spell's cards' (spell-spectacle-2.md, S2). For looks only.
var impact_tag: int = 0
## How many hits the `projectile_impact` and `projectile_hit` being sent stand for (1 outside them):
## a step's hits of one spell's shots on one body go out as one (`_send_merged`, the hit batch's entries). For Combat's damage.
var impact_count: int = 1
## While the hit pass finds its hits (`_pass_hits`, before it sends them). A step's hits are merged
## (the one hit model, the owner, 2026-11-17; hit batch A3b): in the pass the shots that hit are
## spent, pierce and stick at once, but their events wait for its end, one `projectile_impact` and
## `projectile_hit` for each caster, body and spell tag (at its first hit's point, by its first shot,
## `impact_count` the hits), in the order of their first hits; then each spent shot's `shot_ended`.
## A handler sees the pass's every hit made.
var _finding: bool = false
## The pass's merged hits, the bodies' tallies and its spent shots, held slots and kept ends
## (`HitBatch`, hit batch A1): emptied within the step (`_send_merged`). The native hit pass reads
## and writes its arrays (`BATCH_FIELDS`).
var _hit_batch: HitBatch = HitBatch.new()
## `damage_of`'s own.
var _stopped: HitDamage = HitDamage.new()
## The hits sent since the step began, one row each in the order sent (`HitTable`, perf plan H1):
## every `projectile_hit` the manager sends is a row's, and the table's applier (Combat) applies
## the row once its listeners have heard it (`_send_hit_row`). The tick's table: the simulation's
## alone, its rows forgotten as each step begins.
var hit_table: HitTable = HitTable.new()
## The view's hit table (perf plan T4-10b): the rows of `hit_table` a reader shows after the tick
## (Feel, which holds it), handed over at the tick's end (`hand_hits`). The drawing reads and
## forgets these rows, never the tick's.
var hit_view: HitTable = HitTable.new()
## What the steps tell the drawing of its own per-slot state (a shot born, jumped, ended, restyled),
## a row each, taken at the start of the drawing's frame (`ShotDrawLog`, perf plan T4-10a).
var draw_log: ShotDrawLog = ShotDrawLog.new()
## The shots a cleared air broke since the drawing last read them (`ShotBreaks`).
var breaks: ShotBreaks = ShotBreaks.new()
## What the drawing reads of the shots (`ShotView`, perf plan T4-10a): this manager's own arrays
## while attached (today), copies of its own once detached (`detach_shot_view`), filled by
## `shot_view.copy_from(self)` at a tick's end. `update_draw` and the native draw read the shots
## there, never here.
var shot_view: ShotView = ShotView.new()
## The shot turns the native hit pass merged itself, every hit of them adding to a merged hit the
## pass already had or opening one it may (no hand-back to GDScript). A count for benchmarks and tests; nothing reads it.
var merged_turns: int = 0
## The merged hits the native hit pass opened itself (hit batch A4: a body's room and its spell's
## damage told in the pass, so it asks nothing). A count for benchmarks and tests; nothing reads it.
var merged_opens: int = 0
## True while `_drop_one` makes room at the cap: that slot is freed at once, inside a pass or not.
var _freeing_now: bool = false
## The hit batch's asks, as constants of the manager's own (a constant of another class is looked up
## at each use).
const ASK_ROOM: int = HitBatch.ASK_ROOM
const ASK_DAMAGE: int = HitBatch.ASK_DAMAGE
## Every event the manager sends counts one (before it goes out): a room or a spell's damage the hit
## batch was told before the count moved is asked again, since a handler may have changed it.
var _sent: int = 0
## The way the shot was flying, while a `projectile_expired` is sent (with `impact_carrier_card`,
## `impact_core` and `impact_look`, so Feel can show where its life ran out).
var impact_heading: Vector2 = Vector2.ZERO
## How many projectiles ended on a wall, since start.
var wall_hits: int = 0
## Projectiles written into the batch by the last update_draw().
var drawn: int = 0
## How many times the shots were drawn (`update_draw`), with or without any shot: a viewer tells a
## frame that drew no still shot of a body from one that drew nothing (`ShotView.draws`).
var draws: int = 0
## What the drawn shots asked of the pool in the last update_draw(): particles.
var particle_demand: int = 0
## The share of the particles the pool gave off in the last update_draw() (1.0 is all of them).
var particle_share: float = 1.0
## Shots in the enemy ramp written into their batch by the last update_draw().
var drawn_enemy: int = 0
## The actor table (see "Casters"); tests set their own. Null uses the `Actors` autoload.
var actors: ActorsScript = null
var _auto_actors: ActorsScript = null
## True once `find_services` ran.
var _services_found: bool = false

var _cap: int = 0
var _count: int = 0
## Seconds of simulation stepped so far; shots animate from it (not from the
## engine's clock), so a hand-stepped run draws the same frames every time.
var sim_time: float = 0.0
## One past the highest slot in use.
var _high: int = 0
## One past the highest slot a shot was ever written into since the arrays were fresh (a run's start,
## `begin_run`), past which every per-slot array holds its zeros: as far as a detached shots' view
## copies (`ShotView.copy_from`, perf plan T4-11i2). Raised with `_high` (`ProjectileRows._write_row`),
## lowered only by fresh arrays (0) and a smaller cap (`set_cap`); the cap after a snapshot restored
## (its rows may lie anywhere, so a detached view copies them whole until the next run).
## Not state: the view's bound, which the state's arrays hold.
var _slots_used: int = 0
var _next_seq: int = 0
var _bounds: Rect2 = Rect2(-1024.0, -1024.0, 2048.0, 2048.0)
## What a growing shot grows to at most, set apart from the bounds (`set_room_size`; 0: the bounds').
var _room_size: float = 0.0

# One row per slot.
var _pos: PackedVector2Array = PackedVector2Array()
var _prev: PackedVector2Array = PackedVector2Array()
## Where the path of a shot the hit-work budget passed over starts (read only with F_DEFERRED).
var _untested: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
## The way a still shot was thrown (`set_facing`: a pool, spat out ahead), a unit vector, or zero:
## its quad turns by it (by its velocity without one), so its card's shader knows it.
var _facing: PackedVector2Array = PackedVector2Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
## The caster's actor id, and its team, ramp and budget when the shot was spawned.
var _actor: PackedInt32Array = PackedInt32Array()
var _team: PackedInt32Array = PackedInt32Array()
var _ramp: PackedInt32Array = PackedInt32Array()
var _budget: PackedByteArray = PackedByteArray()
var _layers: PackedInt32Array = PackedInt32Array()
var _pierce: PackedInt32Array = PackedInt32Array()
## The opaque value given to spawn(), sent with every hit.
var _tag: PackedInt64Array = PackedInt64Array()
## MOTION_STRAIGHT or MOTION_STILL per slot.
var _motion: PackedByteArray = PackedByteArray()
## The body a card asked for per slot (`set_carrier_card`: a shader `register_body`
## numbered, drawn when the shot is still; 0 for its motion's own), and the id of the card it is
## (`&""` for none), for its looks. VIEW: only the drawing reads it, and the numbers are this
## machine's (in the order it first met each card's shader, Feel's among them), so a world restored
## from a snapshot numbers them again (`set_body`, from Spells' `rebuild_derived`; online-ready N12).
var _body: PackedByteArray = PackedByteArray()
var _carrier_card_ids: Array[StringName] = []
## Orbit shots: radius from the anchor, current angle, and the drift (rad/s) it turns by on top of
## its speed over its radius (`_orbit_turn`).
var _orbit_radius: PackedFloat32Array = PackedFloat32Array()
var _orbit_angle: PackedFloat32Array = PackedFloat32Array()
var _orbit_drift: PackedFloat32Array = PackedFloat32Array()
## Which way an orbit shot goes round: 1 the way it set out, -1 back (each bounce off a wall turns it), or the other way round for a cast that turns back (`set_orbit`'s `way`).
var _orbit_way: PackedFloat32Array = PackedFloat32Array()
## The angle an orbit shot set out from (`set_orbit`), for how far it has gone round (`_turned`).
var _orbit_from: PackedFloat32Array = PackedFloat32Array()
## Where an orbit shot's caster was at its last step (INF before its first), for `_drawn_at`.
var _orbit_centre: PackedVector2Array = PackedVector2Array()
## Homing: how far it turns in radians a pixel flown (the same curve at any speed; 0 for none)
## and the point last found (INF for none).
var _turn: PackedFloat32Array = PackedFloat32Array()
var _home_at: PackedVector2Array = PackedVector2Array()
var _home_range: PackedFloat32Array = PackedFloat32Array()
## The key (`_target_key`) of the target each homing shot keeps, 0 for none.
var _home_target: PackedInt64Array = PackedInt64Array()
## Spawn order, so "oldest" is the lowest.
var _seq: PackedInt64Array = PackedInt64Array()
## What `update_draw` worked out for the shot in each slot (its batch, look colour, quad size and
## particles), kept with the spawn (`_seq`), radius and look it was worked out for: those change
## seldom (a new shot, growth, `set_look`), and working them out for every shot every frame was
## a dozen calls each (performance pass, 2026-10-28).
var _drawn_seq: PackedInt64Array = PackedInt64Array()
var _drawn_radius: PackedFloat32Array = PackedFloat32Array()
var _drawn_look: PackedInt32Array = PackedInt32Array()
var _drawn_batch: PackedByteArray = PackedByteArray()
var _drawn_color: PackedColorArray = PackedColorArray()
var _drawn_size: PackedFloat32Array = PackedFloat32Array()
var _drawn_particles: PackedInt32Array = PackedInt32Array()
# Behaviours of the projectile kit (B1), all reset in `_spawn_row`; a plain shot has flags 0.
var _flags: PackedInt32Array = PackedInt32Array()
var _bounce: PackedInt32Array = PackedInt32Array()
var _shield: PackedInt32Array = PackedInt32Array()
## 1 for a shot that deflects the shots of other teams it touches (`set_deflect`).
var _deflect: PackedByteArray = PackedByteArray()
var _span: PackedFloat32Array = PackedFloat32Array()
var _radius0: PackedFloat32Array = PackedFloat32Array()
var _growth: PackedFloat32Array = PackedFloat32Array()
## Speed over life (`set_speed_curve`): the factors on its speed when it leaves and as its life runs
## out, the power of the ease between them, and the speed they are factors of.
var _curve_from: PackedFloat32Array = PackedFloat32Array()
## A falling shot's floor line, its y (`set_floor`; read only with F_FALLING).
var _floor: PackedFloat32Array = PackedFloat32Array()
## Whether the shot touches the floor as it passes (`set_trail`, 1; the floor's first slice,
## docs/milestones/floor.md), and the floor cell it last touched (TRAIL_CELL px, world; TRAIL_NONE
## for none yet): the trail pass hands it back each time it enters another.
var _trail: PackedByteArray = PackedByteArray()
var _trail_x: PackedInt32Array = PackedInt32Array()
var _trail_y: PackedInt32Array = PackedInt32Array()
## Scratch: the trail pass's shots that entered a new cell this step, in slot order (`trail_slot`),
## and how many (`trail_count`). Written in place; the pass sizes it to the cap once.
var _trail_out: PackedInt32Array = PackedInt32Array()
var _trail_count: int = 0
## Scratch: what the last field pass found (`shots_into_fields`): each shot in a field, in slot
## order, and the index of that field in the list it was handed. Sized to the
## cap once; written in place.
var _field_out: PackedInt32Array = PackedInt32Array()
var _field_out_field: PackedInt32Array = PackedInt32Array()
var _curve_to: PackedFloat32Array = PackedFloat32Array()
var _curve_ease: PackedFloat32Array = PackedFloat32Array()
var _curve_speed: PackedFloat32Array = PackedFloat32Array()
var _wave: PackedFloat32Array = PackedFloat32Array()
var _wave_age: PackedFloat32Array = PackedFloat32Array()
var _base: PackedVector2Array = PackedVector2Array()
var _linger: PackedFloat32Array = PackedFloat32Array()
var _hold: PackedFloat32Array = PackedFloat32Array()
## The share of its life a shot that stops (`_linger`) has left when it does: half, but for a second
## look's, which stops half way along its path (`set_second_look`).
var _stop_at: PackedFloat32Array = PackedFloat32Array()
## How far a second look sees (`set_second_look`): above 0 until it looks, below 0 from then until
## the shot goes on, 0 after that and for a shot with none.
var _second: PackedFloat32Array = PackedFloat32Array()
## Radians a second a curling shot's heading turns (`set_curl`; below 0 the other way).
var _curl: PackedFloat32Array = PackedFloat32Array()
## Seconds a shot is held by a local stop (`freeze_shot`); 0 for a shot that flies on.
var _freeze: PackedFloat32Array = PackedFloat32Array()
var _stick: PackedFloat32Array = PackedFloat32Array()
var _stuck_to: Array = []
var _stuck_off: PackedVector2Array = PackedVector2Array()
var _speed: PackedFloat32Array = PackedFloat32Array()
## The shot's caster, which an orbit circles and a returning shot flies back to: its actor's
## anchor (CASTER_BODY), a fixed point in `_caster_at` (CASTER_POINT), or the shot in that slot
## while it is the one with `_caster_seq` (a payload's carrier); once that shot is gone, the
## point where it was last seen.
var _caster_slot: PackedInt32Array = PackedInt32Array()
var _caster_seq: PackedInt64Array = PackedInt64Array()
var _caster_at: PackedVector2Array = PackedVector2Array()
## The moves cards asked for (`move_shot`) that are still under way: a list per slot
## (`_move_head`, -1 for none) through one growing pool, as the hit memory. Each has its seconds
## left, the velocity it adds meanwhile, a homing move's turn rate, reach and the target it keeps
## (0 for none), its speed curve and whole time (`MoveCurve`; NONE for an even one), and the link
## (`_move_free` heads the free entries). The moves of a shot add up.
var _move_head: PackedInt32Array = PackedInt32Array()
var _move_left: PackedFloat32Array = PackedFloat32Array()
var _move_vel: PackedVector2Array = PackedVector2Array()
var _move_turn: PackedFloat32Array = PackedFloat32Array()
var _move_range: PackedFloat32Array = PackedFloat32Array()
var _move_home: PackedInt64Array = PackedInt64Array()
var _move_curve: PackedVector3Array = PackedVector3Array()
var _move_total: PackedFloat32Array = PackedFloat32Array()
var _move_next: PackedInt32Array = PackedInt32Array()
var _move_free: int = -1
## Shot behaviours (see "Shot behaviours, stepped in passes"): each behaviour's list of the shots
## that have it (BEHAVIOURS lists of up to `_cap` slots, one after the other), how many each has,
## where each shot is in each list, and per shot a bit per behaviour it has.
var _members: PackedInt32Array = PackedInt32Array()
var _member_count: PackedInt32Array = PackedInt32Array()
var _member_at: PackedInt32Array = PackedInt32Array()
var _kinds: PackedInt32Array = PackedInt32Array()
## Each behaviour's pass, by B_* (from BEHAVIOUR_PASSES).
var _passes: Array[Callable] = []
## What each shot is doing in this step (S_*), and for a waiting one what it was doing and from
## which pass it goes on (see `_wait`).
var _state: PackedByteArray = PackedByteArray()
var _wait_state: PackedByteArray = PackedByteArray()
var _wait_from: PackedByteArray = PackedByteArray()
## The one-shot list `_catch_up` hands the passes (scratch, DERIVED: the native hit pass catches a
## homing shot up itself and never writes it, so as state it parted a run with the module from one
## without).
var _one: PackedInt32Array = PackedInt32Array([0])
## `_pass_shield`'s list in slot order.
var _shield_order: PackedInt32Array = PackedInt32Array()
## True while `_catch_up` runs a waiting shot's passes (they do not make it wait again).
var _catching_up: bool = false
## The live shots on the target grid's cells, made once a step the first time a shield needs
## them (see `_shield_block`): the first shot in each cell (-1 for none), the next in its chain
## (slot order), and the most any of them reaches from where it is (its radius and its step's
## path).
var _shot_head: PackedInt32Array = PackedInt32Array()
var _shot_next: PackedInt32Array = PackedInt32Array()
var _shot_reach: float = 0.0
var _scan_step: int = -1
## True while a `projectile_expired` is sent for a shot that ended on a wall (the `on wall`
## trigger reads it); false for every other end.
var expired_on_wall: bool = false
## The targets each shot is touching and has hit, so it hits them once until it leaves them: a
## list per slot (`_mem_head`, -1 for none) through one growing pool (`_mem_id` the target's
## key, `_target_key`, `_mem_seen` the step its path last touched it, `_mem_next` the link; `_mem_free`
## heads the free entries). `_mem_step` counts the steps.
var _mem_head: PackedInt32Array = PackedInt32Array()
var _mem_id: PackedInt64Array = PackedInt64Array()
## The target's index when it was hit: a hint, checked against its key (`_mark_memory`).
var _mem_target: PackedInt32Array = PackedInt32Array()
var _mem_seen: PackedInt32Array = PackedInt32Array()
var _mem_next: PackedInt32Array = PackedInt32Array()
var _mem_free: int = -1
var _mem_step: int = 0
## Per target, set by `_mark_memory`: the stamp of the last marking that found it remembered, and
## its memory entry then.
var _target_mark: PackedInt32Array = PackedInt32Array()
var _target_entry: PackedInt32Array = PackedInt32Array()
var _mark_stamp: int = 0
## The hit test's candidates, nearest first (`_keep_candidate`).
var _cand_target: PackedInt32Array = PackedInt32Array()
var _cand_along: PackedFloat32Array = PackedFloat32Array()
var _cand_point: PackedVector2Array = PackedVector2Array()
## Per-budget list of live slots in spawn order (oldest at the head), indexed
## like _owned: head and tail slot per budget (-1 for none), and the links.
var _own_head: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1, -1])
var _own_tail: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1, -1])
var _own_prev: PackedInt32Array = PackedInt32Array()
var _own_next: PackedInt32Array = PackedInt32Array()
var _alive: PackedByteArray = PackedByteArray()
## Stack of free slots.
var _free_slots: PackedInt32Array = PackedInt32Array()
var _free_count: int = 0
## Live projectiles per budget (`Actors.budget_of` of the caster when the shot was spawned):
## 0-3 the seats', SHARED every other actor's and a shot of no actor's.
var _owned: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])

# Targets, one row each.
var _targets: Array = []
## Each target's hit shape (`HitShape`): a box `_target_half` either way of its centre, rounded by
## `_target_radius`; a circle is the box of no size (props, box hurt shapes).
var _target_radius: PackedFloat32Array = PackedFloat32Array()
var _target_half: PackedVector2Array = PackedVector2Array()
var _target_layer: PackedInt32Array = PackedInt32Array()
var _target_pos: PackedVector2Array = PackedVector2Array()
## Where each target's hit shape is centred, relative to its node (the body, not the feet).
var _target_offset: PackedVector2Array = PackedVector2Array()
var _target_id: PackedInt64Array = PackedInt64Array()
## Each target's identity (online-ready N5): its actor's key (`Actors.key_of`, handed over by Combat),
## else one the manager gives it (`_minted_keys`, below 0). What a shot keeps of a target (its homing
## target, what it hit, the body it spares) is this key, the same on every machine; never 0.
var _target_key: PackedInt64Array = PackedInt64Array()
## Keys given to targets registered without one (tests' plain nodes): -1, -2, ...
var _minted_keys: int = 0
var _target_owner: PackedInt32Array = PackedInt32Array()
## Each target's team, read from its owner actor when the grid is filled (see `_team_of_target`).
var _target_team: PackedInt32Array = PackedInt32Array()
## The grid: first target in each cell (-1 for none), and the next in its chain; where it starts
## (the bounds' corner, kept as two numbers for the hit test).
var _grid_x: float = 0.0
var _grid_y: float = 0.0
var _grid_w: int = 1
var _grid_h: int = 1
var _cell_head: PackedInt32Array = PackedInt32Array()
## The rows of the world's targets (props), in row order, filled with the grid (`world_near_line`).
var _world_rows: PackedInt32Array = PackedInt32Array()
## The rows of the targets drawn over a wall (`ProjectileTargets.drawn_over_wall`: a body standing in
## front of a wall, its hit shape up inside the wall's cells), in row order, filled with the grid: a
## hit cut short at a wall's foot still reaches them (`ProjectileTargets.past_wall`). Few or none.
var _over_rows: PackedInt32Array = PackedInt32Array()
## How many targets each cell holds, and the box round their hit shapes (min x, min y, max x,
## max y), so a hit test passes a cell its path cannot touch without a look at each target. Taken
## for a cell only when a hit test first reaches it after a filling (`_cell_info`; most cells of a
## big room are never tested in a step): valid while `_cell_filled` holds `_grid_fill`.
var _cell_count: PackedInt32Array = PackedInt32Array()
var _cell_box: PackedVector4Array = PackedVector4Array()
var _cell_filled: PackedInt32Array = PackedInt32Array()
## Counts the grid's fillings (`_refresh_targets`).
var _grid_fill: int = 0
var _target_next: PackedInt32Array = PackedInt32Array()
## The most any registered target's shape reaches from its centre along an axis (`HitShape.axis_reach`);
## sets how far hits are searched.
var _max_target_reach: float = 0.0
## Not state (DERIVED, run loop RL7c): by actor id, what its spells pass through (PASS_SELF, PASS_TEAM),
## worked out from its relics bag (the state) and told by Combat from the relics' summary
## (`RelicEffects.passes`, `relics_changed`) on every change of it and after a snapshot.
var _pass_through: PackedByteArray = PackedByteArray()
## Not state (DERIVED, Void Step): by actor id, 1 for a caster whose spells cross the void, told by
## Combat from its relics' summary (`RelicEffects.walks_void`) on every change and after a snapshot.
## A shot keeps what it was cast with (`F_VOID`, state).
var _void_casters: PackedByteArray = PackedByteArray()
## By actor id, 1 for a caster whose spells pass through every body of the wizards' side
## (`set_pass_allies`: a soul's, gameplay/ai/README.md, "Souls"). State: told as the soul is placed,
## and kept as it stands.
var _pass_allies: PackedByteArray = PackedByteArray()
## By actor id, the one actor (plus one; 0: none) a caster's spells pass through, whatever its
## layers (`set_pass_actor`: a soul spares its summoner, gameplay/ai/README.md, "Souls"). State: told
## as the soul is placed, and kept as it stands; carried in each shot's hit mask (`hits_of`).
var _pass_actor: PackedInt32Array = PackedInt32Array()
## By actor id, 1 for a caster whose spells pass every body that belongs to it but its own
## (`set_pass_owned`: a summoner spares its souls, gameplay/ai/README.md, "Souls"). State: told by
## Entities while it has souls standing; carried in each shot's hit mask (`hits_of`).
var _pass_owned: PackedByteArray = PackedByteArray()
## True when targets were added since the grid was filled (a query refreshes it).
var _grid_stale: bool = false

## The solid shots (`set_solid`) by slot, and whether there are any (a field: the hot loops ask
## it for every shot).
var _solids: Dictionary = {}
var _any_solid: bool = false
## The room's grid of walls, holes and footprints, and what is asked of it (`RoomGrid`, hit batch B1):
## state, walked with the manager. The forwards below (`set_walls`, `slide_body`, `line_clear` and the
## rest) ask it; `grid()` hands it out.
var _room_grid: RoomGrid = RoomGrid.new()
## The shot that cast the next ray (`ray_cast_by`), and its number then; -1 for none.
var _ray_caster: int = -1
var _ray_caster_seq: int = -1


## A solid shot's wall (`set_solid`): `stones` stones `gap` radii apart across `across`, laid at
## `at` with `radius` (where it lay last: it is laid again when the shot moves or grows).
class Solid:
	var across: Vector2 = Vector2.RIGHT
	## Its row as it was laid: a shot carried round its caster turns it by as much (`_turned`).
	var across_from: Vector2 = Vector2.RIGHT
	var stones: int = 1
	var gap: float = 0.0
	var at: Vector2 = Vector2.INF
	var radius: float = 0.0
	var cells: PackedInt32Array = PackedInt32Array()
	## A round one (`set_round_solid`: the Bell): half the thickness of its wall, a closed ring as wide
	## as its shot's radius (0: a row of stones). What struck it since its carrier last asked
	## (`STRUCK_*`, `take_struck`), and where it was struck first.
	var rim: float = 0.0
	## False for one that never lies in the grid, so nothing meets it (a bell stacked under another).
	var lies: bool = true
	var struck: int = 0
	var struck_at: Vector2 = Vector2.INF
	## Where a body it cannot hold came up or down in it (`ProjectileWalls.stand_clear`; INF: none).
	var heaved_at: Vector2 = Vector2.INF

	## What is wrong with this state another machine sent (`StateReader`): a row nobody could lay.
	static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
		for name: StringName in [&"gap", &"radius", &"rim"]:
			if not (state[name] >= 0.0 and state[name] <= StateForm.FAR):
				return "%s is %f" % [name, state[name]]
		var across: Vector2 = state[&"across"]
		if not across.is_finite() or across.length() > StateForm.FAR or state[&"stones"] < 0 or state[&"stones"] > StateForm.MANY:
			return "%d stones along %s" % [state[&"stones"], across]
		return ""

## What struck a round solid shot (`Solid.struck`): something from outside it, something from inside.
const STRUCK_OUTSIDE: int = 1
const STRUCK_INSIDE: int = 2

## The colour of each shot's core (white for a plain shot), see `set_core`.
var _core: PackedColorArray = PackedColorArray()
## The packed look layers of each shot (0 none), see `set_look`.
var _look: PackedInt32Array = PackedInt32Array()
## The simulation time each shot was born at (`sim_time`), for the rune's trace: never after it
## (`ProjectileRows.born_at`), so no shot is drawn with an age below 0.
var _born: PackedFloat32Array = PackedFloat32Array()
## The batches (BATCH_*): each one's node, the shots its MultiMesh and buffer have room for now
## (see `_fit_batch`) and its buffer (the GDScript's; the native kernel writes its own).
var _nodes: Array[MultiMeshInstance2D] = []
var _rooms: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var _buffers: Array[PackedFloat32Array] = []
## A second MultiMesh per batch (BATCH_*; null for none) that draws the batch's rows again with a
## mesh of its own (`mirror_batch`; none asks for one now). Each frame it is handed the very buffer
## the batch uploads, so no row is written twice.
var _mirrors: Array[MultiMesh] = []
## The view of each watched batch's still shots (`ShotView.watch_body`, `still_shots_drawn`), by batch: null
## for one not watched.
var _still_views: Array[StillShotView] = []
## While the room grid has places (a biome), each batch's rows drawn by the room they are in, a
## batch a room under the batch's node, so a view draws only the rooms it shows (`draw_regions.gd`;
## the performance pass, 2026-11-20).
var _draw_regions: DrawRegionsScript = DrawRegionsScript.new()
## The rows of a batch with none this frame (kept: nothing is made a frame; never written).
var _no_rows: PackedFloat32Array = PackedFloat32Array()
## The first batches' nodes by name: the hat ramps' bolts and runes, the enemy ramp's
## flying shots and runes (drawn one layer above the others).
var _draw_node: MultiMeshInstance2D = null
var _still_node: MultiMeshInstance2D = null
var _enemy_node: MultiMeshInstance2D = null
var _enemy_still_node: MultiMeshInstance2D = null
## Live shots per batch this frame (BATCH_*), refilled by _count_batches; a member so no array is made per frame.
var _batch_counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## The card bodies' shaders, body `n` at `n - 1` (`register_body`), and how many batches there are
## with theirs (`batch_count`; the native kernel reads it).
var _body_shaders: Array[Shader] = []
## Each card body's mesh (MESH_HEAD or MESH_QUAD), body `n` at `n - 1` (`register_body`).
var _body_meshes: PackedInt32Array = PackedInt32Array()
## Whether each card body's still shots are drawn at their exact size (1) or at a whole zoom (0),
## body `n` at `n - 1` (`register_body`'s `exact`; `exact_size`): a hole that grows smoothly.
var _body_exact: PackedByteArray = PackedByteArray()
## The card bodies shaped by their card (`set_body_shape`: its `look_shape`, and its `look_open` and
## `look_fade`), handed to their batches' shader as `look_shape` and `look_clock`: {body: [shape,
## clock]}. A body never shaped leaves its shader's own defaults alone.
var _body_shapes: Dictionary = {}
## The card bodies whose card says how they lie (`set_body_ground`): {body: GROUND_* bits}. A body
## not in it is drawn as a shot, over everyone, and never merged.
var _body_ground: Dictionary = {}
## What a merging body tells both its batches' shader of its shots (`StillMerge`): {body:
## StillMerge}.
var _merges: Dictionary = {}
var _batch_total: int = BATCH_BODY_FIRST
## What the drawing wrote (`_draw_shots`, `ShotKernel.draw_shots`): the instances of each batch
## (BATCH_*), then the particles asked for, the players' giants, the shots drawn, the enemy shots drawn,
## the tail births laid (`spark_births`' first) and the tail asked for (`tail_demand`).
var _draw_out: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
## The shots' mesh (`head_mesh`), made once.
static var _head_mesh: ArrayMesh = null
## `SimDoors.watched` for this script's doors, kept here because they are hot: a static of the
## door's own class costs a tenth of another class's to test (core/sim/sim_doors.gd; perf plan
## T4-11f). Written by `SimDoors.watch` alone.
static var doors_watched: bool = false
## The length of the last step, so the drawing knows when its heads are (see `update_draw`).
var _last_delta: float = 0.0
## True inside step(): the grid is in use, so a target removed then is only
## switched off (layer 0) and swept at the start of the next step.
var _stepping: bool = false
## Hit-test work left in this step, and the slot the next step starts from
## (the first one that went untested when the budget ran out).
var _work_left: int = 0
var _resume: int = 0
## The hit-test work one step may do (WORK_PER_STEP unless a benchmark sets another: shot scale
## measures the crowd with every shot tested).
var work_per_step: int = WORK_PER_STEP
## Each step's parts, timed (PROF_*; shot scale H0, tests/benchmark/shot_scale.gd). Empty in the
## game, where `step()` reads no clock and pays one check a pass. A benchmark sizes it to
## PROF_PARTS and hands the clock (`profile_clock`, microseconds): the manager never reads real
## time itself (core/sim/README.md), so the same step is timed in the headless benchmark and in a
## runner on the real GPU.
var step_profile: PackedInt64Array = PackedInt64Array()
var profile_clock: Callable = Callable()
## Steps taken so far (staggers the homing searches).
var _step_index: int = 0
## Per slot: the key (`_target_key`) of the body a payload must not hit (the one that fired it,
## `exclude`), and above 0 while that holds: until a hit test finds the shot clear of that body where its step starts.
var _skip_id: PackedInt64Array = PackedInt64Array()
var _skip_on: PackedFloat32Array = PackedFloat32Array()
## Per slot: when the body is its own caster's (the staff tip stands off it), how far off that body's
## hit shape the shot may be, and its line pass, coming at it, while it is still leaving it: how far
## off it was cast and SPARE_DRIFT; 0 for any other body (`_still_spares`).
var _skip_near: PackedFloat32Array = PackedFloat32Array()
## Where each actor's orbit shots circle (INF for no anchor), see `set_anchor`; ACTORS of them.
var _anchors: PackedVector2Array = PackedVector2Array()
## Scratch for `ray`, one set per nesting level (a hit handler may fire a ray of its own, as deep
## as the payloads go; `_ray_depth` is how many are in progress): the best hits so far, nearest
## first, and the path walked, kept while its hit handlers run. Plain Arrays, shared by
## reference, so a level grows in place and a busy frame allocates only the first time.
var _ray_nodes: Array[Array] = []
var _ray_along: Array[Array] = []
var _ray_points: Array[Array] = []
var _ray_heads: Array[Array] = []
var _ray_walks: Array[Array] = []
## The indices of a ray's turns at walls in its path, one list per nesting level.
var _ray_turns: Array[Array] = []
var _ray_depth: int = 0
## The path of the ray being found (`ray`, `ray_curve`): up to RAY_SEGMENTS pieces.
var _path: PackedVector2Array = PackedVector2Array()
var _path_heading: Vector2 = Vector2.ZERO
## The piece of `_path` that the last `_path_point` ended on.
var _path_piece: int = 0
## The path the last `ray`, `ray_points` or `ray_curve` walked, from its start to `ray_end`
## (`ray_path_count` points, 0 when it did nothing): straight on, it is its start and end; a
## beam that turned at walls has a point at every turn. Read right after the call, like `ray_end`.
var ray_path: PackedVector2Array = PackedVector2Array()
var ray_path_count: int = 0
## Where the last `ray` or `ray_curve` ended, and the beam's heading there (INF and zero when it
## did nothing). Read right after the call: a nested ray in a hit handler changes them.
var ray_end: Vector2 = Vector2.INF
var ray_end_heading: Vector2 = Vector2.ZERO
## The gates (the `portal` carrier, docs/milestones/portal.md): circles in the world that what goes
## in comes out of elsewhere. A row each: on or not, where, the way it faces, how big, its portal
## (`_gate_group`, the portal's own number), its portal's spell tag and whether it is the portal's mouth (1) or an exit (0).
## The portal carrier opens and closes them; rays (`ray_gates`), shots (`shots_into_gates`) and
## bodies read them here, as they read the walls. `_gate_live` counts the rows on.
var _gate_on: PackedByteArray = PackedByteArray()
var _gate_pos: PackedVector2Array = PackedVector2Array()
var _gate_face: PackedVector2Array = PackedVector2Array()
var _gate_radius: PackedFloat32Array = PackedFloat32Array()
var _gate_group: PackedInt64Array = PackedInt64Array()
var _gate_tag: PackedInt64Array = PackedInt64Array()
var _gate_mouth: PackedByteArray = PackedByteArray()
var _gate_live: int = 0
## The wells (the `black_hole` carrier, docs/milestones/black-hole-carrier.md H4 and H7): circles that
## bend the flying shots in reach toward their middle and eat the ones that come into their core.
## A row each: on or not, its middle, its core's radius, its reach, its bend at the core and at the
## reach (radians a second; it falls in a straight line between). The carrier that opens one moves
## it each step (`move_well`) and closes it; the well pass (`_pass_wells`, after every step's moves
## and hits) reads them here. `_well_live` counts the rows on; with none nothing is walked.
var _well_on: PackedByteArray = PackedByteArray()
var _well_pos: PackedVector2Array = PackedVector2Array()
var _well_core: PackedFloat32Array = PackedFloat32Array()
var _well_reach: PackedFloat32Array = PackedFloat32Array()
var _well_bend: PackedFloat32Array = PackedFloat32Array()
var _well_edge: PackedFloat32Array = PackedFloat32Array()
## What the beams that stopped at each well's core fed it since its opener last took it (H5, H6:
## `feed_well`, `take_feed`), in damage already its feed's share.
var _well_feed: PackedFloat64Array = PackedFloat64Array()
var _well_live: int = 0
## The fronts bodies hold up that stop rays (`ShotFronts`).
var fronts: ShotFronts = ShotFronts.new()
## What the native questions of the hazards near (`hazard_kernel`) answer when they refuse: the
## hazard grid is not built for this step, or an array is not as they expect (GDScript asks, which
## builds it).
const HAZARDS_REFUSED: int = -2
## The hazards (gameplay/ai/README.md, "Hazards"): the lasting still shots that hurt what stands in
## them (a rune, a pool, a wall), as the spells mark them as they land (`mark_hazard`): each one's
## slot and birth, in the order marked, the first `_hazard_live`. A row whose shot has ended, or
## no longer stands still, is dropped at the end of a step (`_drop_ended_hazards`); with none nothing
## is walked. An AI reads them (`hazards_hurting`) to keep its walk out of them.
var _hazard_slot: PackedInt32Array = PackedInt32Array()
var _hazard_seq: PackedInt64Array = PackedInt64Array()
var _hazard_live: int = 0
## Worked out from those (DERIVED, `_rebuild_hazards`): the birth each marked slot was marked at, so a
## mark is one look (`mark_hazard`), and the rows by cell (`HazardGrid`), so an AI's question of a
## spot or a walk looks at the hazards near it (`hazards_hurting_in`), built again as it goes stale.
var _hazard_marked: Dictionary = {}
var _hazard_grid: HazardGrid = HazardGrid.new()
var _hazard_near: PackedInt32Array = PackedInt32Array()
## Scratch: what the last step's well pass found (`wells_eaten`): each shot that came into a core,
## in slot order, and the well it came into. Sized to the cap once; written in place.
var _well_out: PackedInt32Array = PackedInt32Array()
var _well_out_well: PackedInt32Array = PackedInt32Array()
var _well_count: int = 0
## With `ray_gates` set, the next rays stop where they enter a gate (a beam, which goes on from the
## other side: `CarrierBeam`); every other ray (a zap, a jump, a sweep) passes gates by. After a ray
## that stopped at one, `ray_gate` is that gate (-1 for none), `ray_gate_at` where it went in,
## `ray_gate_heading` its way in and `ray_gate_left` the length it had left. Read right after the
## call, like `ray_end`.
var ray_gates: bool = false
## Pixels at the start of the next ray that are in the air (a falling beam, Skyfall): it walks them
## touching nothing, then hits and meets walls as usual. Used up by that ray, like `ray_gates`.
var ray_air: float = 0.0
## With `ray_wells` set, the next ray stops where it comes into a well's core (a beam, H5: it feeds the
## hole); every other ray passes wells by. Used up by that ray, like `ray_gates`. After a ray,
## `ray_well` is the well it stopped at (-1 for none, or one spent on a target before it got there).
## Read right after the call, like `ray_end`.
var ray_wells: bool = false
var ray_well: int = -1
## What the next ray hits is noted in `ray_recent`, and a body that spares it is not hit (it still stops
## the ray, and spends it): a beam that turns, which looks for bodies at every step. Null: every body
## is hit. With `ray_quiet` it hits bodies but says nothing of the walls it meets (no spark, no
## `wall_met`). Both used up by that ray, like `ray_gates`.
var ray_recent: RecentHits = null
var ray_quiet: bool = false
## How far along its path the ray being sent is at the body it is hitting (pixels): what a hit's
## listeners may ask while they hear it (a beam that crossed a flower bed hits with more past it,
## `RayHit.hit_now`).
var ray_along: float = 0.0
## The well the last `well_cut` found (-1 for none). Scratch, read right after the call.
var well_hit: int = -1
var ray_gate: int = -1
var ray_gate_at: Vector2 = Vector2.INF
var ray_gate_heading: Vector2 = Vector2.ZERO
var ray_gate_left: float = 0.0
## The gate the last `gate_cut` found (-1 for none).
var gate_hit: int = -1
## What the last `shots_into_gates` found: each shot's slot and the gate it went into (reused).
var gate_shots: PackedInt32Array = PackedInt32Array()
var gate_shot_gates: PackedInt32Array = PackedInt32Array()
## What the last `sweep` found (reused; grows when a sweep finds more): the bodies, where the
## wedge meets each, and the sweep's way there. Read right after the call: a hit handler's sweep changes them.
var sweep_nodes: Array = []
var sweep_points: PackedVector2Array = PackedVector2Array()
var sweep_heads: PackedVector2Array = PackedVector2Array()
## The target rows the native sweep found (`ShotKernel.sweep`), before they are made bodies.
var sweep_rows: PackedInt32Array = PackedInt32Array()
## The shots the last `shots_in_wedge` or `shots_on_segment` found (reused; grows). Read right
## after the call: deflecting or blocking them can start other queries.
var guard_slots: PackedInt32Array = PackedInt32Array()
## The shot `threat` found last (-1 for none), and the way off its line (unit; ZERO for none).
var threat_slot: int = -1
var threat_away: Vector2 = Vector2.ZERO
## The spark pool's count (TAILLESS_PARTICLE_CAP; the "Particles without tails" dev slider).
var tailless_particle_cap: int = TAILLESS_PARTICLE_CAP
## A shot's particles as motes (see SPARK_BIRTH_STRIDE), while something takes the births (the
## frame's switch, `ShotView.spark_motes`: no births are rolled while nothing does). `spark_births`
## holds `spark_birth_count` births of the last `update_draw` (reused; read before the next one).
var spark_births: PackedFloat32Array = PackedFloat32Array()
var spark_birth_count: int = 0
## The players' giants, and the slots of those the last drawing drew (`_draw_out`'s DRAW_GIANTS of them).
var giants: ShotGiants = ShotGiants.new()
var _giant_slots: PackedInt32Array = PackedInt32Array()
## Tails as motes (see SPARK_TAIL): whether the shots lay them this frame (the tails off and
## something takes the births), the most a frame (`set_tailless_pool` scales TAIL_BIRTHS), the
## most the thinned groups lay together this frame (see TAIL_FRESH), the widest spacing a group's
## are laid at this frame (TAIL_SPACING, wider when a group asks for more than its share;
## `_group_spacing`), and what the last frame laid and asked for (births at
## TAIL_SPACING; for the tests and the benchmarks). All the frame's own, written and read by the
## drawing alone (`ProjectileDraw.update_draw`, `_plan_groups`, `_lay_end` as it takes the steps'
## rows; `set_tailless_pool`, a menu's): no step reads one, since no step takes the rows (perf plan
## T4-11g), so nothing of them is told to the steps.
var tail_births_on: bool = false
var tail_births_cap: int = TAIL_BIRTHS
var tail_thin_most: int = TAIL_BIRTHS
var tail_spacing: float = TAIL_SPACING
var tail_births: int = 0
var tail_demand: int = 0
## Per shot: where its tail was laid to (its drawn point last frame), the pixels of path before
## its next tail mote, and the tail motes it has laid (the dice of each: `tail_hash`).
var _tail_from: PackedVector2Array = PackedVector2Array()
var _tail_carry: PackedFloat32Array = PackedFloat32Array()
var _tail_n: PackedInt32Array = PackedInt32Array()
## The tail asked for while drawing (births at TAIL_SPACING), and the births of thinned groups laid.
var _tail_wanted: float = 0.0
var _tail_thin: int = 0
## Tails' ends (`_end_tail`): the births of the last stretch of every shot that ended in flight since
## the last frame (from where it was drawn last to where it ended), SPARK_BIRTH_STRIDE floats each,
## `_end_count` of them, and the tail they asked for; the next frame lays them after the drawn
## shots' tails (`_lay_ends`).
var _end_births: PackedFloat32Array = PackedFloat32Array()
var _end_count: int = 0
var _end_wanted: float = 0.0
## The groups (see GROUPS). Per slot: its group (`group_of`, set at its spawn). Per group: its live
## shots; and the groups with any, the first `_group_live` of `_groups` (`_group_at`: a group's
## place there).
var _group: PackedInt32Array = PackedInt32Array()
var _group_count: PackedInt32Array = PackedInt32Array()
var _groups: PackedInt32Array = PackedInt32Array()
var _group_at: PackedInt32Array = PackedInt32Array()
var _group_live: int = 0
## The drawing's, per group (`_plan_groups`): its first place in `_by_group` and the place after
## its last (the drawn slots of each group together, in slot order, for its particles), the tail
## and the particles it asked for this frame (births at TAIL_SPACING; `particles_of`, and one for a
## plain shot, whose twinkle asks the pool for none), the spacing
## its tail is laid at and the share of its particles given off, the tail it is expected to ask
## for, and the frame it was last planned in (`_draw_frame`) with its shots then. `_group_sort` is
## the scratch `fair_level` reads, sorted.
var _by_group: PackedInt32Array = PackedInt32Array()
var _group_start: PackedInt32Array = PackedInt32Array()
var _group_end: PackedInt32Array = PackedInt32Array()
var _group_tail: PackedFloat32Array = PackedFloat32Array()
var _group_ask: PackedFloat32Array = PackedFloat32Array()
var _group_spacing: PackedFloat32Array = PackedFloat32Array()
var _group_wide: PackedFloat32Array = PackedFloat32Array()
var _group_share: PackedFloat32Array = PackedFloat32Array()
var _group_want: PackedFloat32Array = PackedFloat32Array()
var _group_frame: PackedInt32Array = PackedInt32Array()
var _group_seen: PackedInt32Array = PackedInt32Array()
var _group_sort: PackedFloat32Array = PackedFloat32Array()
var _draw_frame: int = 0
## The last particle moment handed out, and the dice the births are rolled with.
var _spark_moment: int = -1
var _spark_rng := RandomNumberGenerator.new()
## The threat grid (see `threat`): the step and horizon it was built for (-1: none; any spawn,
## deflection or card move throws it away), its cells (THREAT_CELL or wider), each cell's shots as a
## list (`_threat_head` per cell, then `_threat_slot` and `_threat_next` per entry, -1 ends it), the
## shots whose paths cover too many cells (checked by every query), and which shots a query
## already tried (`_threat_seen`, stamped).
var _threat_step: int = -1
## Asks in the step `_threat_ask_step` and in the one before it (whether the grid pays).
var _threat_ask_step: int = -1
var _threat_asks: int = 0
var _threat_asks_before: int = 0
var _threat_horizon: float = 0.0
var _threat_cell: float = THREAT_CELL
var _threat_x: float = 0.0
var _threat_y: float = 0.0
var _threat_w: int = 0
var _threat_h: int = 0
var _threat_head: PackedInt32Array = PackedInt32Array()
var _threat_slot: PackedInt32Array = PackedInt32Array()
var _threat_next: PackedInt32Array = PackedInt32Array()
var _threat_over: PackedInt32Array = PackedInt32Array()
var _threat_over_count: int = 0
var _threat_seen: PackedInt32Array = PackedInt32Array()
var _threat_stamp: int = 0
## The native module's kernel (`ShotKernel`, core/native, native/README.md): the step's common and
## hit passes in C++, or null to run them here. Each of its methods does what the GDScript it
## stands for does, to the bit, on these same arrays (it writes them in place for the length of a
## call); the GDScript stays the reference and the fallback where the module is not built.
## `native` switches it off and on (tests step both and compare: test_native_kernel.gd).
var native: bool = true:
	set = set_native
var _kernel: Object = null
## Whether `_kernel` has `nearest_target` (a library built before it has not), and `targets_near`
## (a zap's look: `ProjectileTargets.targets_near`).
var _kernel_nearest: bool = false
var _kernel_near: bool = false
## Whether `_kernel` has the portals' gate walk (`portal_bodies`, which searches as `targets_near`).
var _kernel_portal: bool = false
## Whether `_kernel` has `refresh_targets` (the targets' grid filled each step in C++,
## `ProjectileTargets._refresh_targets`), and that call's counts (the world's and the over-wall rows).
var _kernel_refresh: bool = false
var _refresh_counts: PackedInt32Array = PackedInt32Array([0, 0])
## Whether `_kernel` has `ray_walks` (a library built before it has not), and that call's scratch: the
## rows of the bodies its rays are cast from (`ProjectileRays.ray_walks`).
var _kernel_rays: bool = false
## Whether `_kernel` has the wisps' first pass (`wisps_move`, the Wisp Swarm's carrier: `wisps_kernel`).
var _kernel_wisps: bool = false
## The kernel has the Saw disc's roll (`saw_roll`, `saw_check`).
var _kernel_saw: bool = false
## The kernel answers an AI's questions of the hazards near (`hazard_in_near`, `hazard_along_near`:
## `hazard_kernel`), its members and constants checked (`hazards_check`).
var _kernel_hazards: bool = false
## Turned whenever the manager's arrays are assigned anew (`_link_jobs`: made, a run's start,
## a restore) and at each step's end: what a kernel keeps of the manager between its calls (its arrays,
## shared by reference, and the step they are of) is read again when it has turned (native/README.md,
## "Kept members"; the owner, 2026-12-18).
var _bind_stamp: int = 0
## Whether the kernel writes a launch's rows and ends a shot's (`ProjectileRows.spawn_batch`, `_end_row`),
## and answers the guards' wedge and the floor's ways (`ProjectileGuards.shots_in_wedge`, `trail_ways`).
var _kernel_births: bool = false
var _kernel_asks: bool = false
## Where the walls were struck since the views were last told, and when (`_tell_walls`): empty
## between ticks.
var _walls_at: PackedVector2Array = PackedVector2Array()
var _walls_when: PackedFloat32Array = PackedFloat32Array()
## Whether `_kernel` has `sweep` (`ProjectileRays.sweep` in C++, native/src/sweep.cpp).
var _kernel_sweep: bool = false
var _walk_skips: PackedInt32Array = PackedInt32Array()
## Whether `_kernel` has `ray_search` (`ProjectileRays._ray_path`'s search of the targets' grid in
## C++), and its scratch: the targets it keeps (RAY_SEARCH_KEEP at most) and the row it spares last.
var _kernel_search: bool = false
var _search_rows: PackedInt32Array = PackedInt32Array()
var _search_along: PackedFloat64Array = PackedFloat64Array()
var _search_points: PackedVector2Array = PackedVector2Array()
var _search_heads: PackedVector2Array = PackedVector2Array()
var _search_skip: PackedInt32Array = PackedInt32Array([-1])
## `shot_places`' scratch for the native kernel: 1 for each place it found a shot in.
var _places_found: PackedByteArray = PackedByteArray()
## The threads the native kernel's loops run on: 0 for its own choice (the machine's cores less
## one; 1 on the web). This machine's, never a run's: the kernel gives the same bits on one thread
## or many (shot scale H5, rule T2), and tests compare the two. The kernel's one number that both a
## step's loops and the drawing's read, so it is set only between ticks (tests and benchmarks do;
## no menu sets it): a setting that did would be applied at a tick's open (perf plan T4-11g).
var native_threads: int = 0:
	set = set_native_threads
## The first shot the hit pass left untested (the budget ran out), and how many targets the native
## hit pass found for the shot it handed back (`_hit_found`).
var _starved_at: int = -1
var _cand_found: int = 0

## The jobs the manager's code is split into, one script each (core/README.md, "The projectile manager"):
## each works on this manager's members, its arrays through aliases of its own (`_link_jobs`). Not
## state: they hold none of their own.
var _job_rows: ProjectileRows = ProjectileRows.new()
var _job_targets: ProjectileTargets = ProjectileTargets.new()
var _job_moves: ProjectileMoves = ProjectileMoves.new()
var _job_hits: ProjectileHits = ProjectileHits.new()
var _job_walls: ProjectileWalls = ProjectileWalls.new()
var _job_guards: ProjectileGuards = ProjectileGuards.new()
var _job_places: ProjectilePlaces = ProjectilePlaces.new()
var _job_rays: ProjectileRays = ProjectileRays.new()
var _job_batches: ProjectileBatches = ProjectileBatches.new()
var _job_draw: ProjectileDraw = ProjectileDraw.new()
## The batch nodes, the view's (perf plan change 4, T4-5).
var _batch_nodes: ProjectileBatchNodes = ProjectileBatchNodes.new()
## True when the batch nodes are behind the card bodies, their looks or the art
## (`_batch_nodes_changed`): `ProjectileBatchNodes.catch_up` brings them up to date. Drawn only.
var _batch_nodes_due: bool = false
## The card bodies whose look was set (`set_body_ground`, `set_body_shape`) since the batch nodes last caught up: their
## nodes' z and merging set again. Drawn only.
var _restyle_bodies: PackedInt32Array = PackedInt32Array()
## The card bodies' looks asked in a tick's steps (`set_body_shape`, `set_body_ground`), each a row
## of `ProjectileBatches.ASK_*`, its body and its two values, in the order asked: the steps' to add
## to, the close's to put in place and forget (`ProjectileBatches.fit_drawing`, perf plan T4-11g).
## Empty between ticks, so not state.
var _body_asks: Array[Array] = []
## The shots were all removed in a tick's steps (`clear`): the close's hand-over has a detached view
## forget what it held before it copies (`ShotView.cleared`, perf plan T4-11h). False between ticks,
## so not state.
var _view_cleared: bool = false


func _init() -> void:
	hit_table.view = hit_view
	_link_jobs()
	for pass_name in BEHAVIOUR_PASSES:
		_passes.append(Callable(_job_moves, pass_name))
	assert(_passes.size() == BEHAVIOURS, "one pass per behaviour, in the order of B_*")
	_spark_rng.seed = 20261104
	_member_count.resize(BEHAVIOURS)
	_path.resize(RAY_PATH_START)
	ray_path.resize(RAY_PATH_START)
	sweep_nodes.resize(SWEEP_START)
	sweep_points.resize(SWEEP_START)
	sweep_heads.resize(SWEEP_START)
	sweep_rows.resize(SWEEP_START)
	_anchors.resize(ACTORS)
	_anchors.fill(Vector2.INF)
	_group_count.resize(GROUPS)
	_groups.resize(GROUPS)
	_group_at.resize(GROUPS)
	_group_start.resize(GROUPS)
	_group_end.resize(GROUPS)
	_group_frame.resize(GROUPS)
	_group_seen.resize(GROUPS)
	_group_tail.resize(GROUPS)
	_group_ask.resize(GROUPS)
	_group_spacing.resize(GROUPS)
	_group_share.resize(GROUPS)
	_group_want.resize(GROUPS)
	_group_spacing.fill(TAIL_SPACING)
	_group_wide.resize(GROUPS)
	_group_wide.fill(TAIL_SPACING)
	_group_share.fill(1.0)
	set_cap(DEFAULT_CAP_WEB if OS.has_feature("web") else DEFAULT_CAP_DESKTOP)
	set_bounds(_bounds)
	set_native(native)


## Hands each job this manager's arrays and the other jobs (their `link`): when it is made, and again
## after its arrays may have been replaced by others (a snapshot restored, `rebuild_derived`; a run's
## start, `begin_run`). Its own code only ever resizes them in place, which every alias sees.
func _link_jobs() -> void:
	# Arrays assigned anew: what a kernel kept of them is read again.
	_bind_stamp += 1
	_job_rows.link(self)
	_job_targets.link(self)
	_job_moves.link(self)
	_job_hits.link(self)
	_job_walls.link(self)
	_job_guards.link(self)
	_job_places.link(self)
	_job_rays.link(self)
	_job_batches.link(self)
	# The view first: the draw job takes its arrays from it.
	shot_view.link(self)
	_job_draw.link(self)
	_batch_nodes.link(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The jobs are plain objects (a call into one costs less than into a counted one): freed with it.
		_job_rows.free()
		_job_targets.free()
		_job_moves.free()
		_job_hits.free()
		_job_walls.free()
		_job_guards.free()
		_job_places.free()
		_job_rays.free()
		_job_batches.free()
		_job_draw.free()
		_batch_nodes.free()


## Use the native kernel when `on` and the module is loaded (see `native`). A kernel built against
## other constants or members than these is refused with an error, and the GDScript runs.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	_kernel_births = false
	_kernel_asks = false
	if not on:
		return
	var kernel: Object = NativeScript.shot_kernel()
	if kernel == null:
		return
	# The kernel holds copies of constants: every one must be this script's (and a few from other
	# scripts), and every member it reads must be here, of its type; it lists any that is not.
	var wrong: PackedStringArray = kernel.call(&"check", native_constants()) + kernel.call(&"check_fields", self)
	if not wrong.is_empty():
		push_error("Projectiles: the native ShotKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel
	# A library built before the nearest-target search runs its GDScript (sim-native SN3).
	_kernel_nearest = kernel.has_method(&"nearest_target")
	_kernel_near = kernel.has_method(&"targets_near")
	_kernel_refresh = kernel.has_method(&"refresh_targets")
	_kernel_rays = kernel.has_method(&"ray_walks")
	_kernel_wisps = kernel.has_method(&"wisps_move") and kernel.has_method(&"wisps_actors") and kernel.has_method(&"wisps_check")
	_kernel_saw = kernel.has_method(&"saw_roll") and kernel.has_method(&"saw_check")
	_kernel_portal = _kernel_near and kernel.has_method(&"portal_bodies") and kernel.has_method(&"portal_check")
	_kernel_hazards = kernel.has_method(&"hazard_in_near") and kernel.has_method(&"hazard_along_near") and kernel.has_method(&"hazards_along") and kernel.has_method(&"close_hazards") and kernel.has_method(&"hazard_grid_build") and kernel.has_method(&"keep_out_steer") and kernel.has_method(&"hazards_check")
	if _kernel_hazards:
		var hazards_wrong: PackedStringArray = kernel.call(&"hazards_check", native_constants(), self)
		if not hazards_wrong.is_empty():
			_kernel_hazards = false
			push_error("Projectiles: the native hazard questions do not match this script (%s); running the GDScript" % ", ".join(hazards_wrong))
	_kernel_births = _kernel_matches(kernel, [&"spawn_rows", &"end_row"], &"births_check")
	_kernel_asks = _kernel_matches(kernel, [&"shots_in_wedge", &"trail_ways"], &"asks_check")
	_kernel_sweep = kernel.has_method(&"sweep")
	_kernel_search = kernel.has_method(&"ray_search")
	if _kernel_search:
		_search_rows.resize(RAY_SEARCH_KEEP)
		_search_along.resize(RAY_SEARCH_KEEP)
		_search_points.resize(RAY_SEARCH_KEEP)
		_search_heads.resize(RAY_SEARCH_KEEP)
	set_native_threads(native_threads)
	# The module's pool of threads is made here, by the main thread, before any loop is wide.
	NativePoolScript.make()


## Whether `kernel` has every one of `methods` and its `check` of this script's constants and members
## finds nothing wrong (a library built before them runs their GDScript; a mismatch is an error, and does too).
func _kernel_matches(kernel: Object, methods: Array[StringName], check: StringName) -> bool:
	for method: StringName in methods:
		if not kernel.has_method(method):
			return false
	var wrong: PackedStringArray = kernel.call(check, native_constants(), self)
	if not wrong.is_empty():
		push_error("Projectiles: the native %s does not match this script (%s); running the GDScript" % [methods[0], ", ".join(wrong)])
	return wrong.is_empty()


## The threads the native kernel's loops run on now (0 without the kernel).
func native_thread_count() -> int:
	return _kernel.get(&"threads") if _kernel != null else 0


## Run the native kernel's loops on `threads` threads (see `native_threads`).
func set_native_threads(threads: int) -> void:
	native_threads = maxi(threads, 0)
	if _kernel != null:
		_kernel.set(&"threads", native_threads)


## The constants the native kernel checks its own copies against: this script's (with those of the
## manager it extends, for a script that extends it), and the few it takes from other scripts, by
## the names the kernel gives them.
func native_constants() -> Dictionary:
	var constants: Dictionary = {}
	var script: Script = get_script() as Script
	while script != null:
		constants.merge(script.get_script_constant_map())
		script = script.get_base_script()
	# The hit batch's mix in two halves, each exact as a double (a typed value, shifted at run time:
	# GDScript refuses to fold a shift of a negative constant).
	var mix: int = HitBatch.SPELL_MIX
	constants.merge({"PI": PI, "TAU": TAU, "HOMING_DRIFT": SpellLimits.HOMING_DRIFT,
			"SECOND_LOOK_AIM": SpellLimits.SECOND_LOOK_AIM, "SECOND_LOOK_CREEP": SpellLimits.SECOND_LOOK_CREEP,
			"SPELL_MIX_HIGH": (mix >> 32) & 0xFFFFFFFF, "SPELL_MIX_LOW": mix & 0xFFFFFFFF,
			"RAMP_ENEMY": ActorsScript.RAMP_ENEMY, "TEAM_NONE": ActorsScript.NONE, "TEAM_WORLD": ActorsScript.TEAM_WORLD,
			"TEAM_WIZARDS": ActorsScript.TEAM_WIZARDS, "TEAM_ENEMIES": ActorsScript.TEAM_ENEMIES, "FLAG_BODY": ActorsScript.FLAG_BODY,
			"FLOAT32_STEP": ProjectileRows.FLOAT32_STEP, "LOG_BORN": ShotDrawLog.BORN, "COVER_CELL": CoverLayout.CELL,
			"PASS_SPACING": SpellLimits.PASS_SPACING, "PASS_MOST": SpellLimits.PASS_MOST, "WAYS_ROW_BITS": WAYS_ROW_BITS,
			"REGION_SPAN_MOST": DrawRegionsScript.SPAN_MOST, "REGION_MOST": DrawRegionsScript.MOST,
			"KERNEL_YIELD_BITS": ProjectileHits.KERNEL_YIELD_BITS, "KERNEL_YIELD_FOUND": ProjectileHits.KERNEL_YIELD_FOUND,
			"KERNEL_YIELD_ASK": ProjectileHits.KERNEL_YIELD_ASK, "KERNEL_YIELD_WALL": ProjectileHits.KERNEL_YIELD_WALL})
	return constants


## Whether the native kernel runs the step (`native` is on and the module is loaded).
func is_native() -> bool:
	return _kernel != null


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	SimArea.join(self, &"Projectiles").steps(&"Projectiles", step).renewed_by(begin_run).takes_rules(take_rules).hands_views(hand_views).hands_laid(hand_laid).detaches_views(detach_views)
	if events == null:
		events = EventBus.of(self)
	if events != null and not events.tailless_motes_changed.is_connected(set_tailless_pool):
		events.tailless_motes_changed.connect(set_tailless_pool)
	find_services()
	# The batch nodes, and the card bodies' numbered before it was in the tree (the view's).
	_batch_nodes.make_first()
	_job_batches._fit_draw_bounds()


## The drawing is behind a card body numbered, its look or the art: brought up to date at once
## outside the tick's steps, else at the tick's close (`hand_views`), so the steps touch no node
## (perf plan change 4, T4-5; `ProjectileBatchNodes`) and resize no array the frame draws by
## (T4-11g).
func _batch_nodes_changed() -> void:
	_batch_nodes_due = true
	if not TreeLater.holding:
		_catch_up_batches()


## The drawing's side of the card bodies brought up to date, when it is behind (`_batch_nodes_due`):
## the drawing's arrays and the looks asked (`ProjectileBatches.fit_drawing`), then the batch nodes
## (`ProjectileBatchNodes.catch_up`, once the manager is ready). The main thread's, outside the
## steps: where a body is numbered outside them, at a tick's close, and at the start of a drawing
## that shares the manager's arrays (a step by hand under the steps' flag, with no close).
func _catch_up_batches() -> void:
	if not _batch_nodes_due:
		return
	_job_batches.fit_drawing()
	_batch_nodes.catch_up()


## See `ProjectileBatches.register_body`.
func register_body(shader: Shader, mesh: int = MESH_QUAD, exact: bool = false) -> int:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.register_body"))
	return _job_batches.register_body(shader, mesh, exact)


## See `ProjectileBatches.body_of`.
func body_of(shader: Shader, mesh: int = MESH_QUAD) -> int:
	return _job_batches.body_of(shader, mesh)


## See `ProjectileBatches.set_body_shape`.
func set_body_shape(body: int, shape: Vector2, clock: Vector2) -> void:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.set_body_shape"))
	_job_batches.set_body_shape(body, shape, clock)


## See `ProjectileBatches.set_body_ground`.
func set_body_ground(body: int, on_floor: bool, merges: bool) -> void:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.set_body_ground"))
	_job_batches.set_body_ground(body, on_floor, merges)


## Whether card body `body` lies on the floor (`set_body_ground`), and whether it merges.
func body_on_floor(body: int) -> bool:
	return (int(_body_ground.get(body, 0)) & GROUND_FLOOR) != 0


func body_merges(body: int) -> bool:
	return (int(_body_ground.get(body, 0)) & GROUND_MERGES) != 0


## The z card body `body`'s batch draws at (the enemy ramp's with `enemy`): a shot's, or the
## floor's for a body that lies on it (`set_body_ground`).
func _body_z(body: int, enemy: bool) -> int:
	return FLOOR_DRAW_Z if body_on_floor(body) else _batch_z(body_batch(body, enemy))


## The mesh the shot in `slot` is written as (`_write_stones` or `_write_head`): MESH_QUAD for a
## shot of a still body (`F_QUAD`: spawned still, circling or not), MESH_HEAD for any other. A card
## body draws a shot only while this is its mesh.
func mesh_of(slot: int) -> int:
	return MESH_QUAD if (_flags[slot] & F_QUAD) != 0 else MESH_HEAD


## How many draw batches there are now: the first four and a pair for each card body.
func batch_count() -> int:
	return _batch_total


## See `ProjectileBatches.batch_mesh`.
func batch_mesh(batch: int) -> int:
	return _job_batches.batch_mesh(batch)


## The mesh of one of the first batches (BATCH_BOLT to BATCH_ENEMY_STILL), which every manager has.
static func first_batch_mesh(batch: int) -> int:
	return MESH_HEAD if batch == BATCH_BOLT or batch == BATCH_ENEMY else MESH_QUAD


## True for a batch on the enemy ramp's layer, one above the others: its flying shots, its runes,
## and the enemy half of each card body's pair.
static func batch_on_enemy_layer(batch: int) -> bool:
	if batch >= BATCH_BODY_FIRST:
		return (batch - BATCH_BODY_FIRST) % 2 == 1
	return batch == BATCH_ENEMY or batch == BATCH_ENEMY_STILL


## True for a batch given the shot art (`ShotView.texture`): the hat ramps' bolts and runes.
static func batch_textured(batch: int) -> bool:
	return batch == BATCH_BOLT or batch == BATCH_STILL


## The z its batch's node draws at.
static func _batch_z(batch: int) -> int:
	return DRAW_Z + (1 if batch_on_enemy_layer(batch) else 0)


## The shader of card body `body` (from 1), or null.
func body_shader(body: int) -> Shader:
	return _body_shaders[body - 1] if body >= 1 and body <= _body_shaders.size() else null


## The mesh of card body `body` (from 1; MESH_HEAD or MESH_QUAD), MESH_QUAD for none.
func body_mesh(body: int) -> int:
	return _body_meshes[body - 1] if body >= 1 and body <= _body_meshes.size() else MESH_QUAD


## The batch a shot of card body `body` draws in: its hat ramps' or, with
## `enemy`, its enemy ramp's.
static func body_batch(body: int, enemy: bool) -> int:
	return BATCH_BODY_FIRST + 2 * (body - 1) + (1 if enemy else 0)


## See `ProjectileBatches.mirror_batch`.
func mirror_batch(batch: int, multimesh: MultiMesh) -> void:
	_job_batches.mirror_batch(batch, multimesh)


## The MultiMesh mirroring batch `batch` (`mirror_batch`), or null.
func batch_mirror(batch: int) -> MultiMesh:
	return _mirrors[batch] if batch < _mirrors.size() else null


## See `ProjectileBatches.head_mesh`.
static func head_mesh() -> ArrayMesh:
	return ProjectileBatches.head_mesh()


func _process(_delta: float) -> void:
	_job_draw.update_draw()


## Set the global cap and remove every projectile. Not for use mid-fight. The shots are removed
## first, while the arrays still have the old size: a smaller cap than the shots' highest slot
## then ends them all (`shot_ended`) instead of reading past the shrunk arrays.
func set_cap(value: int) -> void:
	_threat_step = -1
	if _cap > 0 and _alive.size() == _cap:
		clear()
	_cap = maxi(value, 1)
	_slots_used = mini(_slots_used, _cap)
	_pos.resize(_cap)
	_prev.resize(_cap)
	_untested.resize(_cap)
	_vel.resize(_cap)
	_facing.resize(_cap)
	_life.resize(_cap)
	_radius.resize(_cap)
	_actor.resize(_cap)
	_team.resize(_cap)
	_ramp.resize(_cap)
	_budget.resize(_cap)
	_layers.resize(_cap)
	_pierce.resize(_cap)
	_tag.resize(_cap)
	_motion.resize(_cap)
	_body.resize(_cap)
	_carrier_card_ids.resize(_cap)
	_orbit_radius.resize(_cap)
	_orbit_angle.resize(_cap)
	_orbit_drift.resize(_cap)
	_orbit_way.resize(_cap)
	_orbit_from.resize(_cap)
	_orbit_centre.resize(_cap)
	_turn.resize(_cap)
	_home_at.resize(_cap)
	_home_range.resize(_cap)
	_home_target.resize(_cap)
	_seq.resize(_cap)
	_flags.resize(_cap)
	_bounce.resize(_cap)
	_shield.resize(_cap)
	_deflect.resize(_cap)
	_span.resize(_cap)
	_radius0.resize(_cap)
	_growth.resize(_cap)
	_curve_from.resize(_cap)
	_floor.resize(_cap)
	_trail.resize(_cap)
	_trail_x.resize(_cap)
	_trail_y.resize(_cap)
	_trail_out.resize(_cap)
	_field_out.resize(_cap)
	_field_out_field.resize(_cap)
	_well_out.resize(_cap)
	_well_out_well.resize(_cap)
	_curve_to.resize(_cap)
	_curve_ease.resize(_cap)
	_curve_speed.resize(_cap)
	_wave.resize(_cap)
	_wave_age.resize(_cap)
	_base.resize(_cap)
	_linger.resize(_cap)
	_hold.resize(_cap)
	_stop_at.resize(_cap)
	_second.resize(_cap)
	_curl.resize(_cap)
	_freeze.resize(_cap)
	_stick.resize(_cap)
	_stuck_to.resize(_cap)
	_stuck_off.resize(_cap)
	_speed.resize(_cap)
	_caster_slot.resize(_cap)
	_caster_seq.resize(_cap)
	_caster_at.resize(_cap)
	var move_heads: int = _move_head.size()
	_move_head.resize(_cap)
	for slot in range(move_heads, _cap):
		_move_head[slot] = -1
	if _move_left.is_empty():
		_job_moves._grow_moves(MOVES_START)
	_shot_next.resize(_cap)
	_members.resize(_cap * BEHAVIOURS)
	_member_at.resize(_cap * BEHAVIOURS)
	_kinds.resize(_cap)
	_state.resize(_cap)
	_wait_state.resize(_cap)
	_wait_from.resize(_cap)
	_shield_order.resize(_cap)
	_drawn_seq.resize(_cap)
	_drawn_seq.fill(-1)
	_drawn_radius.resize(_cap)
	_drawn_look.resize(_cap)
	_drawn_batch.resize(_cap)
	_drawn_color.resize(_cap)
	_drawn_size.resize(_cap)
	_drawn_particles.resize(_cap)
	_skip_id.resize(_cap)
	_skip_on.resize(_cap)
	_skip_near.resize(_cap)
	var heads: int = _mem_head.size()
	_mem_head.resize(_cap)
	for slot in range(heads, _cap):
		_mem_head[slot] = -1
	if _mem_id.is_empty():
		_job_hits._grow_memory(HIT_MEMORY_START)
	_own_prev.resize(_cap)
	_own_next.resize(_cap)
	_core.resize(_cap)
	_look.resize(_cap)
	_tail_from.resize(_cap)
	_giant_slots.resize(GIANTS_MOST)
	_tail_carry.resize(_cap)
	_tail_n.resize(_cap)
	_group.resize(_cap)
	_by_group.resize(_cap)
	_born.resize(_cap)
	while _buffers.size() < _batch_total:
		_buffers.append(PackedFloat32Array())
	for buffer in _buffers:
		buffer.resize(0)
	_rooms.fill(0)
	_alive.resize(_cap)
	_free_slots.resize(_cap)
	clear()
	for node in _nodes:
		node.multimesh.instance_count = 0
	for mirror in _mirrors:
		if mirror != null:
			mirror.instance_count = 0


func get_cap() -> int:
	return _cap


## The "Max shots" setting (`projectile_cap_changed`): a new cap applies at once, which ends the
## shots in the air (`set_cap`); the same cap changes nothing.
## The run's rules (core/sim/session_rules.gd; the Tick hands them over at a run's start, before
## `begin_run`, and when a seat changes the cap in a run): the cap (`set_cap` when it differs: the
## shots in the air end) and the hit-test work a step may do.
func take_rules(rules: SessionRules) -> void:
	if rules == null:
		return
	if rules.shot_cap != _cap:
		set_cap(rules.shot_cap)
	work_per_step = TickScript.per_step(rules.hit_work)


## The spark pool while the tails are off (`tailless_particle_cap`; the "Particles without tails" dev
## slider, `tailless_motes_changed`, `TaillessMotes` in core/settings). Read each frame.
func set_tailless_pool(pool: int) -> void:
	tailless_particle_cap = maxi(pool, 0)
	tail_births_cap = clampi(TAIL_BIRTHS * tailless_particle_cap / TAILLESS_PARTICLE_CAP, 0, SPARK_BIRTHS_MAX / 2)


## The target grid's cells over `length`.
static func grid_cells(length: float) -> int:
	return maxi(ceili(length / GRID_CELL), 1)


## What is wrong with this state another machine sent, before `now` takes it (`StateReader`).
static func state_problem(state: Dictionary[StringName, Variant], now: Object) -> String:
	return ProjectileStateCheck.problem(state, now)


## The area the projectiles live in. Also sizes the target grid.
func set_bounds(rect: Rect2) -> void:
	_bounds = rect
	_hazard_grid.stale()
	_room_size = 0.0
	_threat_step = -1
	_job_batches._fit_draw_bounds()
	_grid_x = rect.position.x
	_grid_y = rect.position.y
	_grid_w = grid_cells(rect.size.x)
	_grid_h = grid_cells(rect.size.y)
	_cell_head.resize(_grid_w * _grid_h)
	_cell_head.fill(-1)
	_cell_count.resize(_grid_w * _grid_h)
	_cell_count.fill(0)
	_cell_box.resize(_grid_w * _grid_h)
	_cell_filled.resize(_grid_w * _grid_h)
	_cell_filled.fill(-1)
	_shot_head.resize(_grid_w * _grid_h)
	_scan_step = -1
	_grid_stale = true
	# The room grid over the same area: its walls and holes gone, its footprints laid again.
	_room_grid.size_to(rect)
	_job_walls._forget_solid_cells()


## The longer side of the room (`set_bounds`, or `set_room_size`: a biome's biggest room): what a
## growing shot or beam grows to at most.
func room_size() -> float:
	return _room_size if _room_size > 0.0 else maxf(_bounds.size.x, _bounds.size.y)


## What a growing shot grows to at most from now on, in place of the bounds' longer side (connected
## biomes CB3: a biome's bounds are the whole biome, its rooms a screen or two): `size` pixels; 0
## (as `set_bounds` leaves it): the bounds' again.
func set_room_size(size: float) -> void:
	_room_size = maxf(size, 0.0)


## The room grid (`RoomGrid`): its walls, holes and footprints, for who asks it directly.
func grid() -> RoomGrid:
	return _room_grid


## The room's bounds (`set_bounds`), in world pixels.
func bounds() -> Rect2:
	return _bounds


## As `RoomGrid.wall_image` (the room grid, `grid()`).
func wall_image(holes: bool = false) -> Image:
	return _room_grid.wall_image(holes)


## Make these world rectangles solid, replacing any walls set before. Parts outside
## the bounds are ignored. Call it after `set_bounds()`, which removes the walls.
func set_walls(rects: Array[Rect2]) -> void:
	clear_walls()
	for rect in rects:
		_room_grid.add_wall(rect)


## Remove every wall, and every hole (a room's holes are laid with its walls: `set_holes`). A solid
## shot lays itself again at its next step.
func clear_walls() -> void:
	_room_grid.clear_walls()
	_job_walls._forget_solid_cells()


## See `ProjectileWalls.relay_solids`.
func relay_solids() -> void:
	_job_walls.relay_solids()


## Add the rectangle shapes of a body (a room's static body) as walls. The body must
## be in the tree. Shapes that are not rectangles are ignored; a turned rectangle
## counts as its bounding box.
func add_wall_body(body: CollisionObject2D) -> void:
	for rect in RoomBase.shape_rects(body):
		_room_grid.add_wall(rect)


## As `RoomGrid.set_holes` (the room grid, `grid()`).
func set_holes(rects: Array[Rect2]) -> void:
	_room_grid.set_holes(rects)


## Add the rectangle shapes of a body (a room's static body on the hole layer) as holes, as
## `add_wall_body` adds a wall's. The body must be in the tree.
func add_hole_body(body: CollisionObject2D) -> void:
	for rect in RoomBase.shape_rects(body):
		_room_grid.add_hole(rect)


## As `RoomGrid.set_holes_outside` (the room grid, `grid()`).
func set_holes_outside(room: Rect2) -> void:
	_room_grid.set_holes_outside(room)


## As `RoomGrid.is_hole` (the room grid, `grid()`).
func is_hole(point: Vector2) -> bool:
	return _room_grid.is_hole(point)


## As `RoomGrid.touches_hole` (the room grid, `grid()`).
func touches_hole(center: Vector2, radius: float) -> bool:
	return _room_grid.touches_hole(center, radius)


## As `RoomGrid.has_holes` (the room grid, `grid()`).
func has_holes() -> bool:
	return _room_grid.has_holes()


## The still shot in `slot` was thrown along `facing` (a pool spat out ahead): its quad turns by it,
## so its card's shader draws which way it was thrown. Only the look: nothing it does follows it.
## False for an empty slot, a shot that is not still or no direction.
func set_facing(slot: int, facing: Vector2) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _motion[slot] != MOTION_STILL or facing.is_zero_approx() or not facing.is_finite():
		return false
	_facing[slot] = facing.normalized()
	return true


## The way the still shot in `slot` was thrown (`set_facing`), or zero.
func get_facing_of(slot: int) -> Vector2:
	return _facing[slot] if slot >= 0 and slot < _cap else Vector2.ZERO


## See `ProjectileWalls.set_solid`.
func set_solid(slot: int, across: Vector2, stones: int, gap: float) -> bool:
	_hazard_moved(slot)
	return _job_walls.set_solid(slot, across, stones, gap)


## See `ProjectileWalls.set_round_solid`.
func set_round_solid(slot: int, rim: float, lies: bool = true) -> bool:
	return _job_walls.set_round_solid(slot, rim, lies)


## See `ProjectileWalls.take_struck`.
func take_struck(slot: int) -> int:
	return _job_walls.take_struck(slot)


## Where the round solid shot in `slot` was first struck, as `take_struck` last read it.
func struck_at_of(slot: int) -> Vector2:
	return (_solids[slot] as Solid).struck_at if _any_solid and _solids.has(slot) else Vector2.INF


## True once the solid shot in `slot` lies in the wall grid (one held in the air does not yet).
func is_laid(slot: int) -> bool:
	return _any_solid and _solids.has(slot) and (_solids[slot] as Solid).at.is_finite()


## See `ProjectileWalls.strike_ring`.
func strike_ring(centre: Vector2, from: float, to: float) -> void:
	if _any_solid:
		_job_walls.strike_ring(centre, from, to)


## The point of the target `node` a wall must not stand between a hit and (`ProjectileTargets.sight_point`:
## its feet, for a body drawn over a wall); INF for one not registered.
func sight_point_of(node: Object) -> Vector2:
	var row: int = _target_row(node)
	return _job_targets.sight_point(row) if row >= 0 else Vector2.INF


## See `ProjectileWalls.stand_clear`.
func stand_clear(point: Vector2, size: float, heaves: bool = false) -> Vector2:
	return _job_walls.stand_clear(point, size, heaves) if _any_solid else point


## Where a body the round solid shot in `slot` cannot hold came up or down in it (INF for none).
func heaved_at_of(slot: int) -> Vector2:
	return (_solids[slot] as Solid).heaved_at if _any_solid and _solids.has(slot) else Vector2.INF


## See `ProjectileWalls.clear_of_rim`.
func clear_of_rim(at: Vector2, radius: float, rim: float, point: Vector2, size: float) -> Vector2:
	return _job_walls.clear_of_rim(at, radius, rim, point, size)


## See `ProjectileWalls.shut_in`.
func shut_in(point: Vector2) -> float:
	return _job_walls.shut_in(point) if _any_solid else 0.0


## See `ProjectileWalls.clear_past_solid`.
func clear_past_solid(slot: int, from: Vector2, to: Vector2) -> bool:
	return _job_walls.clear_past_solid(slot, from, to)


## See `ProjectileWalls.shots_clear`.
func shots_clear(a: int, b: int) -> bool:
	return _job_walls.shots_clear(a, b)


## The next ray (`ray`, `ray_points`, `ray_curve`) was cast by the shot in `slot` (a payload's
## carrier, as `set_caster_shot` says for a shot): a wall's own ray walks out of it, as its shots
## fly out of it. It holds for that one ray.
func ray_cast_by(slot: int) -> void:
	_ray_caster = slot if slot >= 0 and slot < _cap and _alive[slot] != 0 else -1
	_ray_caster_seq = _seq[_ray_caster] if _ray_caster >= 0 else -1


## As `RoomGrid.clip_to_walls` (the room grid, `grid()`).
func clip_to_walls(from: Vector2, to: Vector2) -> Vector2:
	return _room_grid.clip_to_walls(from, to)


## As `RoomGrid.line_clear` (the room grid, `grid()`).
func line_clear(from: Vector2, to: Vector2) -> bool:
	return _room_grid.line_clear(from, to)


## As `RoomGrid.ground_clear` (the room grid, `grid()`).
func ground_clear(from: Vector2, to: Vector2) -> bool:
	return _room_grid.ground_clear(from, to)


## True when no hit shape of the world's (a prop's: a pillar's foot, a crate) lies within `width` of
## the segment from `from` to `to`: where a shot that wide along it would not be spent on a prop
## first. A hit lands on every team, the world's too (Actors), so a pillar stops a shot by its hurt
## box (`PropBase.hurt_rect`), not only by its ground (`ground_clear`): what an AI's line of fire
## asks. Only the props near the line are looked at (`Targets.world_near_line`); nothing is allocated.
func props_clear(from: Vector2, to: Vector2, width: float = 0.0) -> bool:
	if not from.is_finite() or not to.is_finite():
		return true
	return not _job_targets.world_near_line(from, to, width)


## As `RoomGrid.walk_clear` (the room grid, `grid()`).
func walk_clear(from: Vector2, to: Vector2) -> bool:
	return _room_grid.walk_clear(from, to)


## As `RoomGrid.clear_run` (the room grid, `grid()`).
func clear_run(from: Vector2, way: Vector2, most: float) -> float:
	return _room_grid.clear_run(from, way, most)

## As `RoomGrid.circle_blocked` (the room grid, `grid()`).
func circle_blocked(center: Vector2, radius: float, holes: bool = false) -> bool:
	return _room_grid.circle_blocked(center, radius, holes)


## As `RoomGrid.square_clear` (the room grid, `grid()`).
func square_clear(center: Vector2, half: float, holes: bool = false) -> bool:
	return _room_grid.square_clear(center, half, holes)


## As `RoomGrid.nearest_ground` (the room grid, `grid()`).
func nearest_ground(point: Vector2, radius: float) -> Vector2:
	return _room_grid.nearest_ground(point, radius)


## As `RoomGrid.slide_body` (the room grid, `grid()`).
func slide_body(from: Vector2, motion: Vector2, radius: float, crossing: bool = false, through_mouths: bool = false) -> Vector2:
	return _room_grid.slide_body(from, motion, radius, crossing, through_mouths)


## As `RoomGrid.set_footprint` (the room grid, `grid()`).
func set_footprint(actor: int, centre: Vector2, size: Vector2, radius: float, low: bool = false) -> void:
	_room_grid.set_footprint(actor, centre, size, radius, low)


## As `RoomGrid.footprint_of` (the room grid, `grid()`).
func footprint_of(actor: int) -> Rect2:
	return _room_grid.footprint_of(actor)


## Remove every projectile (targets stay registered).
func clear() -> void:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.clear"))
	# What a pass merged and holds (never set between steps; a handler may clear mid-pass).
	_finding = false
	_hit_batch.empty()
	for slot in _high:
		if _alive[slot] != 0 and _tag[slot] != 0:
			_sent += 1
			_signals.shot_ended.emit(_tag[slot])
	for slot: int in _solids.keys():
		_job_walls._drop_solid(slot)
	_alive.fill(0)
	_state.fill(S_IDLE)
	_member_count.fill(0)
	_kinds.fill(0)
	for i in _cap:
		_free_slots[i] = _cap - 1 - i
	_free_count = _cap
	_count = 0
	_high = 0
	_trail_count = 0
	_owned.fill(0)
	_own_head.fill(-1)
	_own_tail.fill(-1)
	_group_count.fill(0)
	_group_live = 0
	_gate_on.fill(0)
	_gate_live = 0
	_well_on.fill(0)
	_well_live = 0
	_well_count = 0
	fronts.clear()
	_hazard_slot.fill(0)
	_hazard_seq.fill(0)
	_hazard_live = 0
	_rebuild_hazards()
	_end_count = 0
	_end_wanted = 0.0
	draw_log.clear()
	breaks.clear()
	# A detached view copies again at once (`ShotView.cleared`): the drawing reads no shot that is gone.
	# In a tick's steps the close does it (R3: the view is handed over by the main thread alone).
	if TreeLater.held():
		_view_cleared = true
	else:
		shot_view.cleared(self)
	# `drawn` stays: the next update_draw() must still empty the batch.


## A run starts (`Tick.begin_run`, online-ready N3b): every shot ends (`clear`), and the manager is
## a fresh one's state (core/sim/sim_fresh.gd): its clock, sequence numbers, groups, grid and every
## dead slot's leftovers, with this session's settings (RUN_KEEPS, the cap) and the room's bounds.
func begin_run() -> void:
	clear()
	# The target table's nodes are kept (DERIVED) and its numbers renewed: a body still registered
	# would lose its row. The last run's bodies have left by now (Flow's world, and Entities' totems:
	# Tick renews Entities first), so none is. A body freed since the last step (an enemy killed in
	# the frame the run ended) has left too, though its row waits for the next step to drop it: it is
	# dropped here, or the renewed rows would be shorter than the table and every later step would
	# read past them (found by the split-view stress run, connected biomes CB1).
	for i in range(_targets.size() - 1, -1, -1):
		if _target_layer[i] == 0 or not is_instance_valid(_targets[i]):
			_job_targets._remove_target_at(i)
	if not _targets.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for target in _targets:
			names.append(str(target.get_path()) if is_instance_valid(target) and target.is_inside_tree() else str(target))
		push_error("ProjectileManager.begin_run: %d targets are still registered (%s); the last run's bodies must leave before a run starts" % [_targets.size(), ", ".join(names)])
		# Dropped all the same: their numbers are renewed below and the rows would be left short.
		for i in range(_targets.size() - 1, -1, -1):
			_job_targets._remove_target_at(i)
	var bounds: Rect2 = _bounds
	# The blank's arrays as big as this one's: the cap is kept (RUN_KEEPS).
	SimFresh.renew(self, func(blank: Object) -> void: blank.call(&"set_cap", _cap))
	# Fresh arrays: no slot written yet.
	_slots_used = 0
	_link_jobs()
	_forget_marks()
	set_bounds(bounds)


## No mark of another timeline (the last run's, or the one a snapshot was restored over) may match a
## stamp to come: `_mark_stamp` is state and goes back with it, the marks are DERIVED and would not.
## A match reads as "already hit", so the shot would pass that body by. Stamps start at 1.
func _forget_marks() -> void:
	_target_mark.fill(0)


## Live projectiles.
func get_count() -> int:
	return _count


## One past the highest slot that may hold a live shot: a walk over the live shots (`is_alive`)
## stops here (the stress run's count of each staff's shots, bench/stress_runner.gd).
func get_high() -> int:
	return _high


## Live projectiles in the drop bucket of `caster`'s budget (`Actors.budget_of`): a seat's
## actor counts its seat's shots; every actor no seat drives, and NO_PLAYER, the shared count.
func get_count_for(caster: int) -> int:
	if not is_caster(caster):
		return 0
	return _owned[_budget_of(caster)]


## Live projectiles in one budget's drop bucket (0-3 a seat's, `Actors.SHARED`).
func get_count_for_budget(budget: int) -> int:
	return _owned[budget] if budget >= 0 and budget < BUDGETS else 0


## True for a caster number a shot may have: an actor id or NO_PLAYER (no actor).
static func is_caster(caster: int) -> bool:
	return caster >= ActorsScript.NONE and caster < ACTORS


## True for a ramp drawn in a hat colour (0-3); anything else is drawn in the enemy ramp.
static func is_hat_ramp(ramp: int) -> bool:
	return ramp >= 0 and ramp < ActorsScript.RAMP_ENEMY


## The actor table: `actors`, else the `Actors` autoload (found once, `find_services`), else null.
func actor_table() -> ActorsScript:
	if actors != null:
		return actors if is_instance_valid(actors) else null
	if not _services_found or (not TreeLater.holding and (_auto_actors == null or not is_instance_valid(_auto_actors))):
		# A manager never readied (a test's, out of the tree), or whose table was freed (a game made
		# again): found here, outside the tick's steps only. The game's is found in its `_ready`,
		# before it joins the Tick, so its steps never look.
		find_services()
	return _auto_actors if _auto_actors != null and is_instance_valid(_auto_actors) else null


## The services it falls back on, found once, never in the tick's steps (perf plan change 4): the
## `Actors` autoload.
func find_services() -> void:
	_services_found = true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	_auto_actors = tree.root.get_node_or_null(^"Actors") as ActorsScript if tree != null and tree.root != null else null


## A snapshot restored (online-ready N10, core/sim/snapshot.gd): each target's node is found again
## by its key (an actor's, `Actors.id_of_key`, as Combat registers it), with its instance id; the
## hit test's scratch is sized to the table again (the grid is state, filled as the snapshot's).
## A target of a minted key (a test's plain node) names no node, so it is dropped at its next filling.
## The room grid's layers are not state (connected biomes CB2, `RoomGrid`): the grid, restored first,
## took the solid shots' counts out, and each solid shot's cells (state) are laid back in it here.
func rebuild_derived() -> void:
	# The restored arrays may hold rows in any slot: a detached view copies them whole.
	_slots_used = _cap
	_link_jobs()
	_job_walls.relay_solids()
	var table: ActorsScript = actor_table()
	var rows: int = _target_key.size()
	_targets.resize(rows)
	_target_id.resize(rows)
	for i in rows:
		var node: Node = table.node_of(table.id_of_key(_target_key[i])) if table != null else null
		_targets[i] = node
		_target_id[i] = node.get_instance_id() if node != null else 0
	_target_mark.resize(rows)
	_target_entry.resize(rows)
	_forget_marks()
	_job_targets._relink_targets()
	_rebuild_hazards()


## The team `caster` aims for (NONE for no actor).
func _team_of(caster: int) -> int:
	var table: ActorsScript = actor_table()
	return table.team_of(caster) if table != null else ActorsScript.NONE


## The ramp `caster`'s spells are drawn in (NONE for no actor: drawn in the enemy ramp).
func _ramp_of(caster: int) -> int:
	var table: ActorsScript = actor_table()
	return table.ramp_of(caster) if table != null else ActorsScript.NONE


## The budget (and drop bucket) `caster` spends: its seat's, or SHARED.
func _budget_of(caster: int) -> int:
	var table: ActorsScript = actor_table()
	return table.budget_of(caster) if table != null else ActorsScript.SHARED


## See `ProjectileTargets.add_target`.
func add_target(node: Node2D, radius: float, layer: int = LAYER_ENEMY, owner: int = EventsScript.NO_PLAYER, offset: Vector2 = Vector2.ZERO, key: int = 0, half: Vector2 = Vector2.ZERO) -> void:
	_job_targets.add_target(node, radius, layer, owner, offset, key, half)


## See `ProjectileTargets.set_target_owner`.
func set_target_owner(node: Node2D, owner: int) -> bool:
	return _job_targets.set_target_owner(node, owner)


## The target layer of seat `seat`'s own wizard (0-3; any other: LAYER_PLAYER).
static func seat_layer(seat: int) -> int:
	return LAYER_SEAT_FIRST << seat if seat >= 0 and seat < ActorsScript.SEATS else LAYER_PLAYER


## Caster `actor`'s spells pass through its own seat's wizard (`self_too`) and every other seat's
## (`team_too`), from now (run loop RL7c: the self and team wards, told by Combat from its relics' summary). Its
## shots in the air keep what they hit as they were cast; what it casts from now hits as said here.
func set_pass_through(actor: int, self_too: bool, team_too: bool) -> void:
	if actor < 0 or actor >= ActorsScript.ACTORS:
		return
	if _pass_through.size() < ActorsScript.ACTORS:
		_pass_through.resize(ActorsScript.ACTORS)
	_pass_through[actor] = (PASS_SELF if self_too else 0) | (PASS_TEAM if team_too else 0)


## Caster `actor`'s spells cross the void from now (`on`; Void Step, told by Combat from its relics'
## summary), or no longer. Its shots in the air keep what they were cast with (`F_VOID`).
func set_void_caster(actor: int, on: bool) -> void:
	if actor < 0 or actor >= ActorsScript.ACTORS:
		return
	if _void_casters.size() < ActorsScript.ACTORS:
		_void_casters.resize(ActorsScript.ACTORS)
	_void_casters[actor] = 1 if on else 0


## Whether caster `actor`'s spells cross the void (`set_void_caster`).
func crosses_void(actor: int) -> bool:
	return actor >= 0 and actor < _void_casters.size() and _void_casters[actor] != 0


## Caster `actor`'s spells pass through every body of the wizards' side (PLAYER_LAYERS: every wizard,
## and the other bodies of their team) while `on`: a soul's (Entities, gameplay/ai/README.md, "Souls"),
## which fights for its holder and never hurts it or its friends. Its shots in the air keep what they
## hit as they were cast.
func set_pass_allies(actor: int, on: bool) -> void:
	if actor < 0 or actor >= ActorsScript.ACTORS:
		return
	if _pass_allies.size() < ActorsScript.ACTORS:
		_pass_allies.resize(ActorsScript.ACTORS)
	_pass_allies[actor] = 1 if on else 0


## Caster `actor`'s spells pass through actor `spared`'s own body (the target whose key is that
## actor's, `Actors.key_of`; never the bodies that belong to it, as its other souls) whatever its
## layer, from now; a negative `spared` ends it. A soul spares the one who summoned it
## (Entities, gameplay/ai/README.md, "Souls"; the owner, 2026-12-04): every other body is hit as
## before. What it casts (triggers, children: their caster is the same) spares it too; its shots in
## the air keep what they hit as they were cast.
func set_pass_actor(actor: int, spared: int) -> void:
	if actor < 0 or actor >= ActorsScript.ACTORS:
		return
	if _pass_actor.size() < ActorsScript.ACTORS:
		_pass_actor.resize(ActorsScript.ACTORS)
	_pass_actor[actor] = spared + 1 if spared >= 0 and spared < ActorsScript.ACTORS else 0


## Caster `actor`'s spells pass through every body that belongs to it (a target whose owner is it,
## `set_target_owner`: its souls, its totems) but its own, whatever their layers, while `on`: a
## summoner and its souls never hit each other (the owner, 2026-12-04). A caster that spares an actor
## (`set_pass_actor`) spares that one only. Its shots in the air keep what they hit as they were cast.
func set_pass_owned(actor: int, on: bool) -> void:
	if actor < 0 or actor >= ActorsScript.ACTORS:
		return
	if _pass_owned.size() < ActorsScript.ACTORS:
		_pass_owned.resize(ActorsScript.ACTORS)
	_pass_owned[actor] = 1 if on else 0


## Whether caster `actor`'s spells pass the bodies that belong to it (`set_pass_owned`).
func passes_owned(actor: int) -> bool:
	return actor >= 0 and actor < _pass_owned.size() and _pass_owned[actor] != 0


## The actor caster `actor`'s spells pass through whatever its layers (`set_pass_actor`), or -1.
func spared_by(actor: int) -> int:
	if actor < 0 or actor >= _pass_actor.size():
		return -1
	return _pass_actor[actor] - 1


## Whether hit mask `layers` (`hits_of`) passes through the target of key `key` and owner `owner`
## whatever its layer (SPARE_SHIFT): an actor's own body has its actor's key (`Actors.key_of`, birth *
## ACTORS + id; a body that is no actor's, a key of the manager's own below 0) and names who it
## belongs to (`_target_owner`). The spared actor's own body, or with SPARE_OWNED every body that
## belongs to it but its own. The hot loops read `(layers >> SPARE_SHIFT) - 1` first and call this
## only when it is 0 or more.
static func spares(layers: int, key: int, owner: int) -> bool:
	var spare: int = (layers >> SPARE_SHIFT) - 1
	if spare < 0:
		return false
	var own: int = key % ActorsScript.ACTORS if key > 0 else ActorsScript.NONE
	if (layers & SPARE_OWNED) != 0:
		return owner == spare and own != spare
	return own == spare


## The layers caster `actor`'s spells pass through (`set_pass_through`): its seat's layer for its own
## wizard, the other seats' for its team. Only a seat's own wizard is passed through, so a caster that
## is no seat's own body passes through nothing (0, also with nothing set). A caster that passes its
## allies (`set_pass_allies`) passes every layer of the wizards' side.
func passed_by(actor: int) -> int:
	if actor >= 0 and actor < _pass_allies.size() and _pass_allies[actor] != 0:
		return PLAYER_LAYERS
	if actor < 0 or actor >= _pass_through.size():
		return 0
	var bits: int = _pass_through[actor]
	if bits == 0:
		return 0
	var table: ActorsScript = actor_table()
	var seat: int = table.home_seat_of(actor) if table != null else ActorsScript.NONE
	if seat == ActorsScript.NONE:
		return 0
	var own: int = seat_layer(seat)
	var passed: int = own if (bits & PASS_SELF) != 0 else 0
	if (bits & PASS_TEAM) != 0:
		passed |= SEAT_LAYERS & ~own
	return passed


## What a spell of caster `actor` given `layers` hits: those and ACTOR_LAYERS, less what it passes
## through (`passed_by`) and its own side's posts (`own_post`: a totem), with the actor it spares above them (`set_pass_actor`, `set_pass_owned`,
## SPARE_SHIFT). Every shot, beam, sweep and homing pick of the manager is masked by it.
func hits_of(actor: int, layers: int = ACTOR_LAYERS) -> int:
	var mask: int = (layers | ACTOR_LAYERS) & ~passed_by(actor) & ~own_post(actor) & (SPARE_OWNED - 1)
	# The actor it spares, above the layers (SPARE_SHIFT); none on a mask that hits nothing.
	if mask == 0:
		return mask
	var spared: int = spared_by(actor)
	if spared >= 0:
		return mask | ((spared + 1) << SPARE_SHIFT)
	if passes_owned(actor):
		return mask | ((actor + 1) << SPARE_SHIFT) | SPARE_OWNED
	return mask


## The layer of the bodies every spell of caster `actor`'s side passes through (LAYER_POST for the
## wizards' team, LAYER_ENEMY_POST for any other; 0 for no actor or one closed).
func own_post(actor: int) -> int:
	var table: ActorsScript = actor_table()
	if table == null or actor < 0 or actor >= ActorsScript.ACTORS:
		return 0
	var team: int = table.team_of(actor)
	if team == ActorsScript.NONE:
		return 0
	return LAYER_POST if team == ActorsScript.TEAM_WIZARDS else LAYER_ENEMY_POST


## The target layer of a body every spell of its own side, team `team`, passes through (a totem).
static func post_layer(team: int) -> int:
	return LAYER_POST if team == ActorsScript.TEAM_WIZARDS else LAYER_ENEMY_POST


## Whether a spell of caster `actor` passes through a body on target layer `layer` (`passed_by`).
func passes_layer(actor: int, layer: int) -> bool:
	return layer != 0 and (layer & passed_by(actor)) == layer


## Whether the registered target `node` lies flat on the floor (LAYER_LOW).
func lies_low(node: Object) -> bool:
	var row: int = _target_row(node)
	return row >= 0 and _target_layer[row] == LAYER_LOW


## Whether a spell of caster `actor` passes through the registered target `node`: by its layer, or as
## a body it spares (`spares_target`). False for one not registered.
func passes_target(actor: int, node: Object) -> bool:
	var row: int = _target_row(node)
	return row >= 0 and (spares_target(actor, node) or passes_layer(actor, _target_layer[row]))


## Whether a spell of caster `actor` spares the registered target `node` whatever its layer
## (`set_pass_actor`, `set_pass_owned`). False for one not registered.
func spares_target(actor: int, node: Object) -> bool:
	var row: int = _target_row(node)
	return row >= 0 and spares(hits_of(actor), _target_key[row], _target_owner[row])


## See `ProjectileTargets.remove_target`.
func remove_target(node: Node2D) -> void:
	_job_targets.remove_target(node)


func get_target_count() -> int:
	return _targets.size()


## Start a projectile for `caster` (an actor id, or Events.NO_PLAYER for no actor) at
## `origin`, moving `velocity` pixels per second for `lifetime` seconds.
## `pierce` is how many targets it passes through before it ends. Returns its
## slot, or -1 for bad arguments or an origin inside a wall.
## `motion` is MOTION_STRAIGHT or MOTION_STILL (then `velocity` is ignored).
## `tag` is stored and sent back with every hit of this projectile. A full cap never refuses: see the class doc.
func spawn(caster: int, origin: Vector2, velocity: Vector2, lifetime: float, radius: float = 4.0, hit_layers: int = LAYER_ENEMY, pierce: int = 0, tag: int = 0, motion: int = MOTION_STRAIGHT) -> int:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.spawn"))
	if motion != MOTION_STRAIGHT and motion != MOTION_STILL:
		return -1
	if not is_caster(caster):
		return -1
	if not (lifetime > 0.0) or not origin.is_finite() or not velocity.is_finite():
		return -1
	return _spawn_row(caster, origin, velocity, lifetime, radius, hit_layers, pierce, tag, motion)


## See `ProjectileMoves.set_orbit`.
func set_orbit(slot: int, orbit_radius: float, angle: float, drift: float, centre: Vector2 = Vector2.INF, way: float = 1.0) -> bool:
	return _job_moves.set_orbit(slot, orbit_radius, angle, drift, centre, way)


## Tell the manager where the body of the actor `caster` is, for its orbit shots. Call it
## every physics step before the manager's (the owner of the body does).
func set_anchor(caster: int, position: Vector2) -> void:
	if caster >= 0 and caster < ACTORS and position.is_finite():
		_anchors[caster] = position


## `set_anchor(caster, anchor)` and `clip_to_walls(from, to)` in one call: what every actor's
## caster does every step (performance pass, 2026-10-28). Returns the clipped point.
func place_caster(caster: int, anchor: Vector2, from: Vector2, to: Vector2) -> Vector2:
	if caster >= 0 and caster < ACTORS and anchor.is_finite():
		_anchors[caster] = anchor
	if not _room_grid.has_walls():
		return to
	var t: float = _room_grid.shot_hit(from, to, crosses_void(caster))
	return to if t < 0.0 else from.lerp(to, t)


## The body is gone: its orbit shots end at the next step, quietly.
func clear_anchor(caster: int) -> void:
	if caster >= 0 and caster < ACTORS:
		_anchors[caster] = Vector2.INF


## The shot in `slot` was cast by the shot in `caster` (a payload's carrier): an orbit circles
## it and a returning shot flies back to it while it lives, then to where it was last seen.
## Returns false for an empty slot or a caster that is not a live shot.
func set_caster_shot(slot: int, caster: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or caster < 0 or caster >= _cap or _alive[caster] == 0 or caster == slot:
		return false
	_caster_slot[slot] = caster
	_caster_seq[slot] = _seq[caster]
	_caster_at[slot] = _pos[caster]
	return true


## The shot in `slot` was cast from a point that does not move (a payload whose carrier is
## gone): an orbit circles it and a returning shot flies back to it.
func set_caster_point(slot: int, point: Vector2) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not point.is_finite():
		return false
	_caster_slot[slot] = CASTER_POINT
	_caster_at[slot] = point
	return true


## Where the caster of the shot in `slot` is now: its actor's anchor (INF without one), the
## shot that cast it, or a point. INF for an empty slot.
func get_caster_of(slot: int) -> Vector2:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return Vector2.INF
	return _job_moves._caster_position(slot)


## The slot of the live shot that cast the shot in `slot`, or -1 when its caster is the wizard,
## a point, or a shot that has ended. It still answers for a shot ended by the hit being sent
## (a pull's), until its slot is used again.
func caster_shot_of(slot: int) -> int:
	if slot < 0 or slot >= _cap:
		return -1
	var caster: int = _caster_slot[slot]
	if caster >= 0 and _alive[caster] != 0 and _seq[caster] == _caster_seq[slot] and (_flags[caster] & F_SPENT) == 0:
		return caster
	return -1


## True when the shot in `slot` was cast by its actor's body (not by another shot or from a
## point). Like `caster_shot_of`, it still answers for a shot ended by the hit being sent.
func is_cast_by_wizard(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _caster_slot[slot] == CASTER_BODY


## See `ProjectileMoves.set_flying`.
func set_flying(slot: int, velocity: Vector2) -> bool:
	return _job_moves.set_flying(slot, velocity)


## See `ProjectileMoves.set_still`.
func set_still(slot: int) -> bool:
	_hazard_moved(slot)
	return _job_moves.set_still(slot)


## The motion of the shot in `slot` (MOTION_*), -1 for an empty slot.
func motion_of(slot: int) -> int:
	return _motion[slot] if is_alive(slot) else -1


## The shot in `slot` is a black hole's (`F_HOLE`): wells pass it by, and a wall halts it. False for a
## dead slot.
func set_hole(slot: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_flags[slot] |= F_HOLE
	return true


## The shot in `slot` counts as spawned to live `span` seconds (its life left stays): a copy keeps its
## original's whole life, so what reads its share of it (its speed curve, a return, a black hole's
## growth and ending) goes on where the original's was. False for a dead slot or a span below its life left.
func set_span(slot: int, span: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not is_finite(span) or span < _life[slot]:
		return false
	_span[slot] = span
	return true


## See `ProjectileMoves.move_shot`.
func move_shot(slot: int, offset: Vector2, seconds: float, turn_rate: float = 0.0, within: float = 0.0, curve: Vector3 = MoveCurve.NONE) -> bool:
	_hazard_moved(slot)
	return _job_moves.move_shot(slot, offset, seconds, turn_rate, within, curve)


## Make the shot in `slot` home on the curve of radius `curve` pixels (`CompiledSpell.homing_curve`:
## the same curve at any speed, faster or slower later too). See `set_homing`.
func set_homing_curve(slot: int, curve: float, within: float) -> bool:
	if not is_finite(curve) or curve < 0.0:
		return false
	return _job_moves._set_homing(slot, 0.0 if curve == 0.0 else 1.0 / curve, within)


## Make the shot in `slot` home on targets no further than `within` pixels from it: a straight
## shot turns at most `turn_rate` radians a second at the speed it has now, so on that curve
## whatever its speed later (it keeps the radians a pixel flown, `_turn`), a still one (a rune) creeps toward its
## target at SpellLimits.HOMING_DRIFT. Returns false for an empty slot, an orbit shot (held on
## its circle), a rate that is negative or not finite, or a `within` that is not above 0 and
## finite; true when the rate was applied, 0 included (0 stops homing).
func set_homing(slot: int, turn_rate: float, within: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not is_finite(turn_rate) or turn_rate < 0.0:
		return false
	var pace: float = _vel[slot].length()
	# (A still shot creeps at HOMING_DRIFT: any bend above 0 homes it.)
	return _job_moves._set_homing(slot, turn_rate / pace if pace > 0.0 else turn_rate, within)


## Give the shot in `slot` the colour of its core: the element's tint (`CompiledSpell.tint`).
## A plain shot keeps white. Returns false for an empty slot or a colour that is not finite.
func set_core(slot: int, color: Color) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	if not (is_finite(color.r) and is_finite(color.g) and is_finite(color.b)):
		return false
	_core[slot] = Color(color.r, color.g, color.b, 1.0)
	return true


## `set_core`, `set_look` and `set_carrier_card` for each of the first `count` shots in `slots` (-1
## for none), from what one launch's shots share (`launch`, a `LaunchLook`), checked once.
func set_looks(slots: PackedInt32Array, count: int, launch: LaunchLook) -> void:
	var color: Color = launch.core
	var look: int = launch.look
	var carrier_card: StringName = launch.carrier_card
	var core_ok: bool = is_finite(color.r) and is_finite(color.g) and is_finite(color.b)
	var core: Color = Color(color.r, color.g, color.b, 1.0)
	var look_ok: bool = look >= 0 and look < LOOK_END
	var kind: int = clampi(launch.body, 0, _body_shaders.size())
	for n in count:
		var slot: int = slots[n]
		if slot < 0 or slot >= _cap or _alive[slot] == 0:
			continue
		if core_ok:
			_core[slot] = core
		if look_ok:
			_look[slot] = look
		_carrier_card_ids[slot] = carrier_card
		_set_body(slot, kind)


## The shot in `slot` draws as the card body `body` (`register_body`'s number on this machine, 0 for
## its motion's own): a snapshot restored gives its live shots theirs again (VIEW, see `_body`).
## False for an empty slot.
func set_body(slot: int, body: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_set_body(slot, clampi(body, 0, _body_shaders.size()))
	return true


## The card shader the shot in `slot` draws as (its card body's, `register_body`), or null for a shot
## drawn by its motion's own, and for an empty slot. Drawing only (the looks, tests).
func get_body_shader_of(slot: int) -> Shader:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _body[slot] == 0:
		return null
	return _body_shaders[_body[slot] - 1]


## Slot `slot`'s card body is `body` now: drawn again from its batch on (`_remember_drawn`), since
## the batch it draws in follows its body.
func _set_body(slot: int, body: int) -> void:
	if _body[slot] != body:
		_body[slot] = body
		draw_log.restyle(slot)


## Give the shot in `slot` its look, packed by `pack_look` (0 for none): the particles it gives
## off and what its head shows (`shot_head.gdshader`). Returns false for an empty slot or a look with a
## bit for a kind that does not exist.
func set_look(slot: int, look: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or look < 0 or look >= LOOK_END:
		return false
	_look[slot] = look
	return true


## Name the card the shot in `slot` is (`carrier_card`: its impacts are told as it, `impact_carrier_card`) and the
## body it asks for (`body`: a card body `register_body` numbered, 0 for its motion's own; a shot
## draws it only while its motion is written as the body's mesh). False for an empty slot.
func set_carrier_card(slot: int, carrier_card: StringName, body: int = 0) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_carrier_card_ids[slot] = carrier_card
	_set_body(slot, clampi(body, 0, _body_shaders.size()))
	return true


## The packed look of the shot in `slot`, 0 for an empty slot or a plain shot.
func get_look_of(slot: int) -> int:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return 0
	return _look[slot]


## Pack layer kinds (LOOK_*) into one int for `set_look`: bit `kind - 1` for each kind, so
## any number of cards combine and a kind brought twice shows once. LOOK_NONE and unknown
## kinds are skipped.
static func pack_look(kinds: PackedInt32Array) -> int:
	var look: int = 0
	for kind in kinds:
		if kind > LOOK_NONE and kind < LOOK_COUNT:
			look |= 1 << (kind - 1)
	return look


## True when the packed `look` has `kind`.
static func look_has(look: int, kind: int) -> bool:
	return kind > LOOK_NONE and kind < LOOK_COUNT and (look >> (kind - 1)) & 1 == 1


## The core colour of the shot in `slot`, white for an empty slot or a plain shot.
func get_core_of(slot: int) -> Color:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return Color.WHITE
	return _core[slot]


# --- Behaviours of the projectile kit (staffs B1) -------------------------------------
# Each setter takes the slot `spawn` returned, right after spawning, and returns false (and
# does nothing) for an empty slot, a bad number, or a shot that cannot do it (rules R4h): what
# turns or steers a flight (return, curl) needs a straight shot; what changes a motion or its speed
# (bounce, linger, second look, spiral, sticky, ghost, the speed curve) needs a shot that moves, an orbit too;
# homing any shot but an orbit (a rune creeps, R4i); growth takes any shot.

func _is_flyer(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and _motion[slot] == MOTION_STRAIGHT


## A live shot that moves: a straight shot or an orbit (a still shot does not move).
func _moves(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and _motion[slot] != MOTION_STILL


## The shot bounces off walls `times` times instead of ending on the first (a bounce may hit
## what it hit before; the impact is shown each time): a flying shot turns off the wall's face, a
## circling one turns back round its circle the way it came (`_wall_end`).
func set_bounce(slot: int, times: int) -> bool:
	if not _moves(slot) or times < 0:
		return false
	_bounce[slot] = times
	return true


## The shot falls onto the floor line at `y` (Skyfall, docs/milestones/carrier-modifiers.md Part
## 2): it is in the air until its step comes within FALL_BAND of the line (it hits nothing and
## passes over walls), an ordinary shot within the band, and it ends at the line as it would at
## the end of its life. Only a shot that flies.
func set_floor(slot: int, y: float) -> bool:
	if not _is_flyer(slot) or not is_finite(y):
		return false
	_floor[slot] = y
	_flags[slot] |= F_FALLING
	return true


## A falling shot's floor line (`set_floor`), or INF for a shot that is not falling.
func get_floor_of(slot: int) -> float:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or (_flags[slot] & F_FALLING) == 0:
		return INF
	return _floor[slot]


## The shot ignores walls: it neither ends nor bounces on one. Any shot that moves (a circling one too).
## The shot in `slot` hits with a profile of its own (Spells' echoes and infusions): its hits in a step
## are sent alone, never merged with its spell's other shots'. False for a dead slot.
func set_hits_alone(slot: int) -> bool:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0:
		return false
	_flags[slot] |= F_ALONE
	return true


func set_ghost(slot: int) -> bool:
	if not _moves(slot):
		return false
	_flags[slot] |= F_GHOST
	return true


## The shot weaves a sine wave `width` pixels wide (SPIRAL_PERIOD seconds a wave) round its path:
## a flying shot round its straight line, an orbit shot in and out round its circle (`_pass_orbit`).
func set_spiral(slot: int, width: float) -> bool:
	if not _moves(slot) or not (width > 0.0) or not is_finite(width):
		return false
	_wave[slot] = width * 0.5
	_flags[slot] |= F_WAVE
	if _motion[slot] == MOTION_STRAIGHT:
		_job_moves._join(slot, B_SPIRAL)
	return true


## The shot flies out for half its life, then back to its owner's anchor, hitting again on
## the way; it ends (as an expiry) when it gets there.
func set_return(slot: int) -> bool:
	if not _is_flyer(slot):
		return false
	_flags[slot] |= F_RETURN
	_job_moves._join(slot, B_RETURN)
	return true


## The shot stops for `seconds` when half its life is gone, then goes on: a flying shot hangs in
## mid-air, an orbit shot stops circling (it keeps to its caster).
func set_linger(slot: int, seconds: float) -> bool:
	if not _moves(slot) or not (seconds > 0.0) or not is_finite(seconds):
		return false
	_linger[slot] = seconds
	_job_moves._join(slot, B_LINGER)
	return true


## The shot stops half way along its path, `seconds` longer than it lingers already (`set_linger`
## before this), and turns once to the nearest foe within `reach` pixels: it takes its aim
## SpellLimits.SECOND_LOOK_AIM seconds before it goes on, then flies a whole flight from there (its
## life and speed curve start again). With no foe in reach it goes straight on. An orbit shot goes on
## the way round that brings it nearer that foe; a falling one keeps falling. After `set_speed_curve`,
## which says where half its path is.
func set_second_look(slot: int, seconds: float, reach: float) -> bool:
	if not _moves(slot) or not (seconds > 0.0) or not is_finite(seconds) or not (reach > 0.0) or not is_finite(reach):
		return false
	if _hold[slot] == 0.0:
		# It has stopped once already (a field gave it this since): that stop is spent, this is another.
		_hold[slot] = -1.0
		_linger[slot] = 0.0
	_linger[slot] += seconds
	_second[slot] = reach
	_stop_at[slot] = _job_moves.half_way_left(_curve_from[slot], _curve_to[slot], _curve_ease[slot])
	_job_moves._join(slot, B_LINGER)
	_job_moves._join(slot, B_SECOND)
	return true


## The shot flies in a curve: its heading turns `rate` radians every second it flies out, always the
## same way (below 0 the other way). Homing with a target in sight steers it instead; a returning shot
## flies straight home; a falling one turns no further than it still falls. A shot that stands still
## keeps the rate for when it flies (`set_flying`); false for one that circles.
func set_curl(slot: int, rate: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _motion[slot] == MOTION_ORBIT or rate == 0.0 or not is_finite(rate):
		return false
	_curl[slot] = rate
	if _motion[slot] == MOTION_STRAIGHT:
		_job_moves._join(slot, B_CURL)
	return true


## The shot in `slot`, made as a copy of the one in `from` with its cards on (one out of another way out
## of a portal), goes on as that one goes: it curls the same way, and has no second look before it when
## that one has taken its own.
func take_way_of(slot: int, from: int) -> void:
	if not is_alive(slot) or not is_alive(from):
		return
	if _curl[from] != 0.0:
		set_curl(slot, _curl[from])
	if _second[slot] > 0.0 and _second[from] <= 0.0:
		_second[slot] = 0.0
		_hold[slot] = 0.0


## True while the shot in `slot` has a second look before it (`set_second_look`).
func looks_again(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and _second[slot] > 0.0


## Radians a second the shot in `slot` curls by, or will once it flies (`set_curl`), 0 for one that does not.
func get_curl_of(slot: int) -> float:
	return _curl[slot] if slot >= 0 and slot < _cap and _alive[slot] != 0 else 0.0


## The shot's radius grows by `factor` each second it lives, until it is as big as the room
## (`set_bounds`; nothing is bigger): a wider hit circle (a rune's trigger circle), the same damage. `get_growth_of` tells how much bigger it is.
func set_growth(slot: int, factor: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not (factor > 1.0) or not is_finite(factor):
		return false
	_growth[slot] = factor
	_job_moves._join(slot, B_GROWTH)
	return true


## The shot's speed changes over its life (speed over life, a card's `speed_start`, `speed_end` and
## `speed_ease`): it leaves at `start` times its speed now and goes to `end` times it as its life runs
## out, `start + (end - start) x (1 - (life left / its life) ^ ease)`: with an ease above 1 most of
## the change comes early (every spell shot's default, SpellLimits.SHOT_SPEED_*: start 2.2, end 0.2, ease 1.5),
## below 1 late. Homing and spiral turn and weave the speed it has; a deflect speeds the whole curve
## up and starts it again with its life. Only a shot that flies or circles (the orbit pass turns it by
## the curve's speed, `_orbit_turn`); false otherwise, or for bad numbers.
## Any finite numbers count as given, however many cards multiplied them (no cap: owner, 2026-11-09).
func set_speed_curve(slot: int, start: float, end: float, ease_power: float) -> bool:
	if not _moves(slot) or not (start > 0.0) or not (end >= 0.0) or not (ease_power > 0.0):
		return false
	if not is_finite(start) or not is_finite(end) or not is_finite(ease_power):
		return false
	_curve_from[slot] = start
	_curve_to[slot] = end
	_curve_ease[slot] = ease_power
	if _motion[slot] == MOTION_ORBIT:
		# Its speed (`set_orbit`) stays; the orbit pass reads the curve.
		return true
	_curve_speed[slot] = _vel[slot].length()
	_vel[slot] = _vel[slot] * _curve_from[slot]
	_job_moves._join(slot, B_CURVE)
	return true


## How many times bigger the shot in `slot` is than when it started (1.0 for a plain shot).
func get_growth_of(slot: int) -> float:
	# The shot whose hit is being sent counts even when that hit spent it (it is gone already).
	if slot < 0 or slot >= _cap or (_alive[slot] == 0 and slot != _event_slot) or _radius0[slot] <= 0.0:
		return 1.0
	return _radius[slot] / _radius0[slot]


## The shot sticks to the first target it hits for `seconds`, then ends there (an expiry); an
## orbit shot leaves its circle for it. The hit is sent as usual, and a stuck shot hits nothing more.
func set_sticky(slot: int, seconds: float) -> bool:
	if not _moves(slot) or not (seconds > 0.0) or not is_finite(seconds):
		return false
	_stick[slot] = seconds
	return true


## The shot stops `charges` shots of other teams that touch it (each costs one charge and sends
## `shot_blocked`). A zero or negative count takes the shield away. A shot of no actor has none.
func set_shield(slot: int, charges: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _actor[slot] < 0:
		return false
	_shield[slot] = maxi(charges, 0)
	if charges > 0:
		_job_moves._join(slot, B_SHIELD)
	else:
		_job_moves._leave(slot, B_SHIELD)
	return true


## How many more times the shot in `slot` bounces off a wall (`set_bounce`; 0 for a dead slot).
func get_bounce_of(slot: int) -> int:
	return _bounce[slot] if slot >= 0 and slot < _cap and _alive[slot] != 0 else 0


## The seconds the shot in `slot` sticks to what it hits (`set_sticky`; 0 for none or a dead slot).
func get_sticky_of(slot: int) -> float:
	return _stick[slot] if slot >= 0 and slot < _cap and _alive[slot] != 0 else 0.0


## True when the shot in `slot` is alive and has every one of `flags` (F_*: `set_return`'s F_RETURN,
## `set_spiral`'s F_WAVE, ...).
func has_flags(slot: int, flags: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and (_flags[slot] & flags) == flags


## True when the shot in `slot` homes (`set_homing`, `set_homing_curve`).
func is_homing(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and ((_kinds[slot] >> B_HOMING) & 1) != 0


## How many shield charges the shot in `slot` has left.
func get_shield_of(slot: int) -> int:
	return _shield[slot] if slot >= 0 and slot < _cap and _alive[slot] != 0 else 0


## The shots that guard now (a shield or a deflect: `set_shield`, `set_deflect`): how many, and the
## slot of the `n`th, in no order (for looks, read in one pass: Feel draws a shield's shell).
func guarded_count() -> int:
	return _member_count[B_SHIELD]


func guarded_slot(n: int) -> int:
	return _members[B_SHIELD * _cap + n] if n >= 0 and n < _member_count[B_SHIELD] else -1


## Half of a solid shot's row (`set_solid`: from its middle to its end stone's centre, along it),
## zero for any other shot (for looks: a wall's shell is a capsule round its row).
func get_solid_half_of(slot: int) -> Vector2:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not _solids.has(slot):
		return Vector2.ZERO
	return _job_walls._solid_half(slot, _solids[slot])


## The shot turns every shot of another team that touches it and makes it its caster's
## (`deflect_shot`; melee I3), as many as touch it while it lives. Deflect goes before a shield
## (owner, 2026-10-29): a touching shot is turned, and the shield keeps its charge. A shot of no
## actor has none.
func set_deflect(slot: int, on: bool) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _actor[slot] < 0:
		return false
	_deflect[slot] = 1 if on else 0
	if on:
		_job_moves._join(slot, B_SHIELD)
	elif _shield[slot] <= 0:
		_job_moves._leave(slot, B_SHIELD)
	return true


func is_deflecting(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and _deflect[slot] != 0


## See `ProjectileGuards.deflect_shot`.
func deflect_shot(slot: int, by: int, normal: Vector2, by_tag: int) -> bool:
	return _job_guards.deflect_shot(slot, by, normal, by_tag)


## See `ProjectileGuards.block_shot`.
func block_shot(slot: int, by: int, by_tag: int, carrier: StringName = &"") -> bool:
	return _job_guards.block_shot(slot, by, by_tag, carrier)


## What one hit of the spell `tag` does (`hit_damage_asked`; `slot`: of that shot of it), for what stops it before it hits.
func damage_of(tag: int, slot: int = -1) -> float:
	_stopped.clear()
	if events != null:
		events.hit_damage_asked.emit(tag, slot, _stopped)
	return _stopped.damage


## See `ProjectileGuards.shots_in_wedge`.
func shots_in_wedge(caster: int, origin: Vector2, direction: Vector2, side: int, from_angle: float, to_angle: float, reach: float, ahead: float = 0.0) -> int:
	return _job_guards.shots_in_wedge(caster, origin, direction, side, from_angle, to_angle, reach, ahead)


## Whether the shot in `slot` returns (`set_return`) and is on its way home.
func is_coming_home(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and (_kinds[slot] >> B_RETURN) & 1 != 0 and _flags[slot] & F_TURNED != 0


## See `ProjectileGuards.shots_coming_back`.
func shots_coming_back(caster: int, origin: Vector2, reach: float, ahead: float = 0.0) -> int:
	return _job_guards.shots_coming_back(caster, origin, reach, ahead)


## See `ProjectileGuards.shots_on_segment`.
func shots_on_segment(caster: int, a: Vector2, b: Vector2, width: float, first: int = 0) -> int:
	return _job_guards.shots_on_segment(caster, a, b, width, first)


## See `ProjectileGuards.threat`.
func threat(point: Vector2, radius: float, team: int, own: int = -1, horizon: float = 1.0) -> float:
	return _job_guards.threat(point, radius, team, own, horizon)


## See `ProjectileGuards._threat_try`.
func _threat_try(slot: int, point: Vector2, radius: float, team: int, own: int, horizon: float, best: float) -> float:
	return _job_guards._threat_try(slot, point, radius, team, own, horizon, best)


func _spawn_row(caster: int, origin: Vector2, velocity: Vector2, lifetime: float, radius: float, hit_layers: int, pierce: int, tag: int, motion: int) -> int:
	# One born in a solid shot's row is made: it ends on that wall at its first step, unless the
	# wall cast it (`_own_solid`).
	if (_room_grid.cell_at(origin) & (RoomGrid.BUILT_CELL if crosses_void(caster) else ROOM_CELL)) != 0:
		# Born inside a room wall it would end in the next step (a void crosser's: a built one): count it as ended, but
		# take no pool slot (at the cap that would evict another shot).
		# No shot existed, so no impact is shown (the staff tip is inside the wall).
		wall_hits += 1
		return -1
	if _free_count == 0 and not _job_hits._take_back_slot():
		_job_rows._drop_one()
	_free_count -= 1
	var slot: int = _free_slots[_free_count]
	# What the actor table says of the caster now; the shot keeps it for its life. A caster that
	# is no open actor has no team, the enemy ramp and the shared budget.
	var table: ActorsScript = actors if actors != null else _auto_actors
	if table == null or not is_instance_valid(table):
		table = actor_table()
	var layers: int = hits_of(caster, hit_layers)
	var group: int = group_of(caster, tag)
	var flags: int = _job_rows._flags_of(caster, motion)
	if table != null and table.is_open(caster):
		_job_rows._write_row(slot, caster, origin, velocity, lifetime, radius, layers, pierce, tag, motion, table.team_of(caster), table.ramp_of(caster), table.budget_of(caster), group, flags)
	else:
		_job_rows._write_row(slot, caster, origin, velocity, lifetime, radius, layers, pierce, tag, motion, ActorsScript.NONE, ActorsScript.NONE, ActorsScript.SHARED, group, flags)
	return slot


## See `ProjectileRows.has_room_for`.
func has_room_for(count: int) -> bool:
	return _job_rows.has_room_for(count)


## See `ProjectileRows.spawn_batch`.
func spawn_batch(caster: int, origin: Vector2, velocities: PackedVector2Array, lifetime: float, radius: float, hit_layers: int, pierce: int, tag: int, slots: PackedInt32Array) -> int:
	assert(not doors_watched or SimDoors.called(&"ProjectileManager.spawn_batch"))
	return _job_rows.spawn_batch(caster, origin, velocities, lifetime, radius, hit_layers, pierce, tag, slots)


## Move every projectile by `delta` seconds, find hits and send the events.
##
## The step runs in passes (shots stepped by behaviour, 2026-10-28), so each loop is short and only
## visits the shots it has work for:
## 1. `_pass_common`: every live shot's life runs down (a shot whose life ran out is marked to
##    expire) and every straight shot flies straight on along its velocity.
## 2. One pass per behaviour, in the order of BEHAVIOUR_PASSES, over the list of the shots that have
##    it (see "Shot behaviours" below): each changes what the common pass did for its shots (a
##    homing shot turns and flies on along its new velocity, a lingering one stays where it was).
##    No pass sends an event: a shot that ends there (back at its caster, its anchor gone) is only
##    marked, and ends in the hit pass.
## 3. `_pass_hits`, over every shot in the order the step always took (from where the last step's
##    hit-work budget ran out): it sends the ends marked above, then cuts each path at the walls,
##    tests it for hits and sends those events. So every event is sent in the same order as when
##    each shot was moved and tested in turn.
## 4. The behaviours whose passes come after the hits (shields: every shot's path is this step's).
## The few shots whose motion reads something a hit handler may change, or the hit-work budget,
## wait for their turn in the hit pass (see `_wait`), so they see the same as before.
func step(delta: float) -> void:
	# A benchmark times the parts (`step_profile`); in the game the marks below do nothing. A new
	# pass goes between two marks, and gets a PROF_ part of its own when it is worth timing alone.
	var at: int = _profile_start()
	sim_time += delta
	_mem_step += 1
	_last_delta = delta
	# The tick's first step: its rows begin (the last ticks' are the view's table's by now, where a
	# reader keeps them until it reads them). In a tick's steps nothing is handed to the view's table
	# (R3, perf plan T4-11h: the close hands the rows); a step by hand, with no Tick, hands them here.
	hit_table.begin_tick(not TreeLater.holding)
	if draw_log.rows >= ShotDrawLog.MOST_HELD and not shot_view.detached and not TreeLater.holding:
		# A step by hand, with no Tick and no frame (a test, a benchmark): its caller's thread is the
		# drawing's, and nothing else would take the rows, so the step does past the log's most. Never
		# in a tick's steps (perf plan T4-11g): there the close takes them (`hand_views`).
		_job_draw.take_log()
	_job_targets._refresh_targets()
	at = _profiled(PROF_REFRESH, at)
	var top: int = _high
	_stepping = true
	_work_left = work_per_step
	var stood: int = _job_moves._stand(top, delta)
	if _kernel != null:
		_kernel.call(&"pass_common", self, top, delta)
	else:
		_job_moves._pass_common(top, delta)
	if stood > 0:
		_job_moves._stood(stood)
	at = _profiled(PROF_COMMON, at)
	for kind in AFTER_HITS:
		if _member_count[kind] > 0:
			# The native kernel runs the passes that need nothing of GDScript (growth, linger, second look,
			# orbit, curve, curl, return, homing, spiral); it says false for the others.
			if _kernel == null or not _kernel.call(&"run_pass", self, kind, kind * _cap, _member_count[kind], delta):
				_passes[kind].call(_members, kind * _cap, _member_count[kind], delta)
	at = _profiled(PROF_BEFORE, at)
	_job_hits._pass_hits(top, delta)
	at = _profiled(PROF_HITS, at)
	for kind in range(AFTER_HITS, BEHAVIOURS):
		if _member_count[kind] > 0:
			_passes[kind].call(_members, kind * _cap, _member_count[kind], delta)
	if stood > 0:
		_job_moves._hold_stood(stood)
	# The shots that touch the floor as they pass, once every move of the step is made (timed with
	# the passes after the hits).
	if _kernel != null:
		_trail_count = _kernel.call(&"trail_pass", self, _high)
		if _trail_count < 0:
			_trail_count = _job_moves._pass_trail(_high)
	else:
		_trail_count = _job_moves._pass_trail(_high)
	# The wells bend the shots in reach and list the ones their cores ate, once every move and hit of
	# the step is made (the carrier that opened them ends those after the step).
	_well_count = 0
	if _well_live > 0:
		_well_count = _kernel.call(&"well_pass", self, delta) if _kernel != null else -1
		if _well_count < 0:
			_well_count = _job_places._pass_wells(delta)
	# The hazards whose shots ended in the step leave the list (outside the kernels' loops).
	if _hazard_live > 0:
		_drop_ended_hazards()
	_step_index += 1
	_bind_stamp += 1
	_stepping = false
	_profiled(PROF_AFTER, at)


## A timed step's start (`step_profile`): its parts cleared and the clock's now. 0, and nothing
## else, in the game.
func _profile_start() -> int:
	if step_profile.is_empty():
		return 0
	step_profile.fill(0)
	return profile_clock.call()


## Sets part `part` of `step_profile` to the microseconds since `since` and returns now. Nothing in
## the game (no profile): the step reads no clock.
func _profiled(part: int, since: int) -> int:
	if step_profile.is_empty():
		return 0
	var now: int = profile_clock.call()
	step_profile[part] = now - since
	return now


## See `ProjectileMoves._pass_trail`.
func _pass_trail(top: int) -> int:
	return _job_moves._pass_trail(top)


## The shot in `slot` touches the floor as it passes (`on`; the floor's first slice): the trail pass
## hands it back each time it enters a new floor cell, its first cell too. False for a dead slot.
func set_trail(slot: int, on: bool) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	if on and _trail[slot] == 0:
		_trail_x[slot] = TRAIL_NONE
		_trail_y[slot] = TRAIL_NONE
	_trail[slot] = 1 if on else 0
	return true


## `set_trail` on for each of the first `count` shots in `slots` (-1 for none).
func set_trails(slots: PackedInt32Array, count: int) -> void:
	_job_rows.set_trails(slots, count)


## `set_speed_curve` by `curve` (start, end, ease) for each of the first `count` shots in `slots` (-1 for none).
func set_speed_curves(slots: PackedInt32Array, count: int, curve: Vector3) -> void:
	_job_rows.set_speed_curves(slots, count, curve)


## `set_caster_shot` to `caster` for each of the first `count` shots in `slots` (-1 for none).
func set_caster_shots(slots: PackedInt32Array, count: int, caster: int) -> void:
	_job_rows.set_caster_shots(slots, count, caster)


## `set_caster_point` where it stands for each of the first `count` shots in `slots` (-1 for none) its
## actor's own body would else be the caster of (`is_cast_by_wizard`).
func set_caster_places(slots: PackedInt32Array, count: int) -> void:
	_job_rows.set_caster_places(slots, count)


## True when the shot in `slot` touches the floor as it passes (`set_trail`).
func trails(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0 and _trail[slot] != 0


## Where the shot in `slot` was before the last step moved it (its position for a dead slot).
func get_prev_of(slot: int) -> Vector2:
	return _prev[slot]


## How many shots the last step's trail pass handed back (each entered a new floor cell).
func trail_count() -> int:
	return _trail_count


## The `n`th shot the last step's trail pass handed back (its slot; in slot order). Its position is
## where it touches.
func trail_slot(n: int) -> int:
	return _trail_out[n]


## Whether the native kernel answers `trail_ways`.
func knows_trail_ways() -> bool:
	return _kernel_asks


## What the shots the last step's trail pass handed back pass over the floor with, from the `from`th on
## (`SpellStrikes._trail_shot` for each): rows of the spells' elements into `casters`, `tags`, `elements`
## and `at` from their `used`th on, up to a shot the caller must see to itself: one a bed of `floors`
## gives an element, one of `ray_tag`, or one they have no room for. `own_hits` is each slot's own hit,
## where `own_seqs` is its shot's number.
## Returns that shot's number (`trail_count()` for none) above the rows used (the low WAYS_ROW_BITS
## bits), or below 0 without the native kernel (every one is the caller's).
func trail_ways(from: int, spells: Dictionary, own_hits: Array, own_seqs: PackedInt64Array, ray_tag: int, floors: Array, used: int, casters: PackedInt32Array, tags: PackedInt64Array, elements: Array, at: PackedVector2Array) -> int:
	if not _kernel_asks:
		return -1
	return _kernel.call(&"trail_ways", self, from, _trail_count, spells, own_hits, own_seqs, ray_tag, floors, used, casters, tags, elements, at)


## `n` wrapped round `top` once (the hit pass starts at `_resume`).
static func _wrapped(n: int, top: int) -> int:
	return n - top if n >= top else n


# --- Shot behaviours, stepped in passes (2026-10-28) ---------------------------------------
# A behaviour that changes how a shot moves is one pass: a function that steps only the shots that
# have it, from a list kept up to date as shots get and lose it. The passes run in the order of
# their numbers (B_*) and of BEHAVIOUR_PASSES, which must match: the one place that says which
# behaviours there are and in which order they run. Behaviours that act only at a wall or a hit
# (bounce, ghost, sticky before it sticks, pierce) have no pass: `_pass_hits`,
# `_wall_end` and `_register_hit` read their numbers.
#
# A pass gets (list, first, count, delta): the shots are list[first] to list[first + count - 1].
# It looks at each shot's `_state` (S_*) for this step and changes it when it takes the shot
# over: it never ends a shot or sends an event (it marks S_EXPIRE or S_GONE and the hit pass ends
# it), and never adds a shot to a list or takes one off (only a setter, a hit and `_kill` do).
#
# The order, and why:
# - stuck first: a stuck shot moves with its target and nothing else of it runs.
# - growth before linger and return: a lingering shot still grows, and a returning one reaches
#   its caster with the radius it has now.
# - linger before return, homing and spiral: a shot that hangs still does none of them.
# - second look after linger, whose stop it aims in, and before orbit, whose way round it picks.
# - orbit after linger: a lingering orbit stops turning; it weaves its own spiral (no spiral pass).
# - return before homing: a shot on its way back heads for its caster, bent toward the target its
#   homing found (`_pass_return`); the homing pass only searches for it.
# - speed curve after return and before homing and spiral: it sets the speed only of a shot flying
#   out (one on its way home keeps the speed it turned with), and homing and spiral then turn and
#   weave that velocity.
# - curl after the speed curve, whose speed it turns, and before homing, which steers what it turned.
# - homing before spiral: a spiral weaves round the line it turned to.
# - a card's move last: it carries the shot on from wherever its own motion put it.
# - shield after the hits: it checks every shot's whole path of this step.
#
# Adding one: see core/README.md, "How to add a shot behaviour".

const B_STUCK: int = 0
const B_GROWTH: int = 1
const B_LINGER: int = 2
const B_SECOND: int = 3
const B_ORBIT: int = 4
const B_RETURN: int = 5
const B_CURVE: int = 6
const B_CURL: int = 7
const B_HOMING: int = 8
const B_SPIRAL: int = 9
const B_MOVE: int = 10
const B_SHIELD: int = 11
## How many behaviours there are; the passes of B_* below AFTER_HITS run before the hit pass.
const BEHAVIOURS: int = 12
const AFTER_HITS: int = B_SHIELD
## The behaviours after homing that run before the hits: a waiting homing shot with none of them is
## caught up by the native hit pass itself (`_kernel_hands_back`).
const AFTER_HOMING_MASK: int = ((1 << AFTER_HITS) - 1) & ~((1 << (B_HOMING + 1)) - 1)
## The pass of each behaviour, by B_* (`_init` makes `_passes` from it).
const BEHAVIOUR_PASSES: Array[StringName] = [
	&"_pass_stuck", &"_pass_growth", &"_pass_linger", &"_pass_second", &"_pass_orbit", &"_pass_return",
	&"_pass_curve", &"_pass_curl", &"_pass_homing", &"_pass_spiral", &"_pass_move", &"_pass_shield",
]

## What a shot is doing in this step (`_state`), set by the common pass and the behaviour passes and
## read by the hit pass: not stepped (ended, or spawned during the step), flying, held still
## (linger), flying back (return), done (its turn in the hit pass came), and the rare ones, from
## S_STUCK on: riding its target (stuck), to expire, to vanish quietly, waiting for its turn (see
## `_wait`).
## `trail_ways`'s answer: the rows used are its low bits, the shot's number the rest.
const WAYS_ROW_BITS: int = 32
const S_IDLE: int = 0
const S_MOVING: int = 1
const S_HELD: int = 2
const S_RETURNING: int = 3
const S_DONE: int = 4
const S_STUCK: int = 5
const S_EXPIRE: int = 6
const S_GONE: int = 7
const S_WAITING: int = 8
## Held by a local stop (`freeze_shot`): nothing of it runs and it tests no hits this step.
const S_FROZEN: int = 9


## See `ProjectileMoves._leave`.
func _leave(slot: int, kind: int) -> void:
	_job_moves._leave(slot, kind)


## See `ProjectileMoves._pass_stuck`.
func _pass_stuck(list: PackedInt32Array, first: int, count: int, _delta: float) -> void:
	_job_moves._pass_stuck(list, first, count, _delta)


## See `ProjectileMoves._pass_growth`.
func _pass_growth(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_growth(list, first, count, delta)


## See `ProjectileMoves._pass_linger`.
func _pass_linger(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_linger(list, first, count, delta)


## See `ProjectileMoves._pass_second`.
func _pass_second(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_second(list, first, count, delta)


## See `ProjectileMoves._pass_orbit`.
func _pass_orbit(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_orbit(list, first, count, delta)


## See `ProjectileMoves._pass_return`.
func _pass_return(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_return(list, first, count, delta)


## See `ProjectileMoves._pass_curve`.
func _pass_curve(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_curve(list, first, count, delta)


## See `ProjectileMoves._pass_curl`.
func _pass_curl(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_curl(list, first, count, delta)


## See `ProjectileMoves._pass_homing`.
func _pass_homing(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_homing(list, first, count, delta)


## See `ProjectileMoves._pass_spiral`.
func _pass_spiral(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_spiral(list, first, count, delta)


## See `ProjectileMoves._pass_move`.
func _pass_move(list: PackedInt32Array, first: int, count: int, delta: float) -> void:
	_job_moves._pass_move(list, first, count, delta)


## See `ProjectileMoves._pass_shield`.
func _pass_shield(list: PackedInt32Array, first: int, count: int, _delta: float) -> void:
	_job_moves._pass_shield(list, first, count, _delta)


## See `ProjectileMoves._drawn_at`.
func _drawn_at(slot: int, at: Vector2) -> Vector2:
	return _job_moves._drawn_at(slot, at)


## See `ProjectileMoves.speed_factor`.
static func speed_factor(start: float, end: float, ease_power: float, left: float) -> float:
	return ProjectileMoves.speed_factor(start, end, ease_power, left)


## See `ProjectileMoves._curve_factor`.
func _curve_factor(slot: int, delta: float) -> float:
	return _job_moves._curve_factor(slot, delta)


## See `ProjectileMoves.turned_toward`.
static func turned_toward(velocity: Vector2, want: Vector2, most: float) -> Vector2:
	return ProjectileMoves.turned_toward(velocity, want, most)


## See `ProjectileMoves.home_velocity`.
func home_velocity(caster: int, from: Vector2, velocity: Vector2, turn_rate: float, within: float, delta: float, keep: int, pick_seed: int, layers: int = ACTOR_LAYERS) -> Vector2:
	return _job_moves.home_velocity(caster, from, velocity, turn_rate, within, delta, keep, pick_seed, layers)


## See `ProjectileMoves._homing_point`.
func _homing_point(slot: int, from: Vector2) -> Vector2:
	return _job_moves._homing_point(slot, from)


## See `ProjectileMoves.homing_aim`.
func homing_aim(caster: int, origin: Vector2, direction: Vector2, max_angle: float, layers: int, within: float, keep: int, pick_seed: int) -> Vector2:
	return _job_moves.homing_aim(caster, origin, direction, max_angle, layers, within, keep, pick_seed)


## See `ProjectileMoves.homing_point`.
func homing_point(caster: int, origin: Vector2, direction: Vector2, max_angle: float, layers: int, within: float, keep: int, pick_seed: int) -> Vector2:
	return _job_moves.homing_point(caster, origin, direction, max_angle, layers, within, keep, pick_seed)


## An instant beam from `origin` along `direction` for `length` pixels, fired by the actor
## `caster`. It holds no row in the pool. It stops at the first wall (or, with `bounces`, turns
## off it as a bouncing shot does, that many times, and goes on for the length it has left) and
## hits the nearest `pierce + 1` targets on `layers` whose circle the beam touches (`width`
## pixels either side of the line; `exclude` is the body the beam is cast from, its caster's own or
## the one whose hit fired it, which it spares until a piece of its path starts off that body: one
## that bounces or bends back into it hits it, as a shot that comes back does). For each, nearest first, it sends `projectile_impact` and
## `projectile_hit(caster, target, point, tag)`, the point being where the beam passes closest
## to the target; a beam that ends on a wall sends an impact with a `null` target there, and one
## that turns at a wall one at every turn (each wall also sends `wall_met`, after the hits).
## Its caster's own body is hit like any other (but as `exclude`) and, as in `spawn`, it hits ACTOR_LAYERS
## whatever `layers` says. Returns how far the beam got in pixels: the length, the distance to
## the wall, or the distance to the last target it could hit. 0.0 for bad arguments or an origin
## inside a wall. The hits are found before any event is sent, so a handler may remove or free
## targets, or fire another ray, as deep as it likes. Nothing caps a ray (RAY_PATH_START). Where
## it ended and its heading there are left in `ray_end` and `ray_end_heading`, and the path it
## walked in `ray_path`. A `ghost` ray passes through walls (it never turns or ends at one). It
## allocates only when a ray is bigger than any before it.
# --- Gates (the portal carrier; docs/milestones/portal.md) -----------------------------------

## See `ProjectilePlaces.open_gate`.
func open_gate(group: int, tag: int, at: Vector2, face: Vector2, radius: float, mouth: bool) -> int:
	return _job_places.open_gate(group, tag, at, face, radius, mouth)


## See `ProjectilePlaces.close_gate`.
func close_gate(gate: int) -> void:
	_job_places.close_gate(gate)


## How many gate rows there are (open or not), for `gate_open`.
func gate_rows() -> int:
	return _gate_on.size()


## True when there is at least one open gate.
func has_gates() -> bool:
	return _gate_live > 0


func gate_open(gate: int) -> bool:
	return gate >= 0 and gate < _gate_on.size() and _gate_on[gate] != 0


func gate_position(gate: int) -> Vector2:
	return _gate_pos[gate] if gate_open(gate) else Vector2.INF


func gate_face(gate: int) -> Vector2:
	return _gate_face[gate] if gate_open(gate) else Vector2.ZERO


func gate_radius(gate: int) -> float:
	return _gate_radius[gate] if gate_open(gate) else 0.0


func gate_group(gate: int) -> int:
	return _gate_group[gate] if gate_open(gate) else -1


## The spell tag of gate `gate`'s portal (0 when it is not open).
func gate_tag(gate: int) -> int:
	return _gate_tag[gate] if gate_open(gate) else 0


## Gate `gate` is `radius` pixels round from now on (a portal that grows).
func set_gate_radius(gate: int, radius: float) -> void:
	if gate_open(gate) and radius > 0.0 and is_finite(radius):
		_gate_radius[gate] = radius


func gate_is_mouth(gate: int) -> bool:
	return gate_open(gate) and _gate_mouth[gate] != 0


## See `ProjectilePlaces.gate_outs`.
func gate_outs(gate: int, out: PackedInt32Array) -> int:
	return _job_places.gate_outs(gate, out)


## See `ProjectilePlaces.gate_turn`.
func gate_turn(from: int, to: int, way: Vector2) -> Vector2:
	return _job_places.gate_turn(from, to, way)


## See `ProjectilePlaces.gate_cut`.
func gate_cut(a: Vector2, b: Vector2, pad: float = 0.0) -> float:
	return _job_places.gate_cut(a, b, pad)


## See `ProjectilePlaces.shots_into_gates`.
func shots_into_gates() -> int:
	return _job_places.shots_into_gates()


## See `ProjectilePlaces.open_well`.
func open_well(at: Vector2, core: float, reach: float, bend: float, edge: float) -> int:
	return _job_places.open_well(at, core, reach, bend, edge)


## See `ProjectilePlaces.move_well`.
func move_well(well: int, at: Vector2, core: float, reach: float, bend: float, edge: float) -> bool:
	return _job_places.move_well(well, at, core, reach, bend, edge)


## See `ProjectilePlaces.close_well`.
func close_well(well: int) -> void:
	_job_places.close_well(well)


## See `ProjectilePlaces.well_cut`.
func well_cut(a: Vector2, b: Vector2) -> float:
	return _job_places.well_cut(a, b)


## Well `well` is fed `amount` (a beam's tick into its core, already its feed's share): its opener
## takes it with `take_feed`. Nothing for a well not open or a bad amount.
func feed_well(well: int, amount: float) -> void:
	if well_open(well) and amount > 0.0 and is_finite(amount):
		_well_feed[well] += amount


## What well `well` was fed since this was last asked (0 for one not open); it starts again from 0.
func take_feed(well: int) -> float:
	if not well_open(well):
		return 0.0
	var fed: float = _well_feed[well]
	_well_feed[well] = 0.0
	return fed


## True while well `well` is open.
func well_open(well: int) -> bool:
	return well >= 0 and well < _well_on.size() and _well_on[well] != 0


## How many wells are open.
func well_count() -> int:
	return _well_live


## Where well `well`'s middle is (INF for one not open).
func well_position(well: int) -> Vector2:
	return _well_pos[well] if well_open(well) else Vector2.INF


## How many well rows there are (open or not): `well_open` of each of 0 to this.
func well_rows() -> int:
	return _well_on.size()


## Well `well`'s core and its reach (pixels from its middle; 0 for one not open): what an AI keeps out
## of and shoots round (gameplay/ai, `AISight.wells_clear`).
func well_core(well: int) -> float:
	return _well_core[well] if well_open(well) else 0.0


func well_reach(well: int) -> float:
	return _well_reach[well] if well_open(well) else 0.0


## The still shot in `slot` is a hazard (`_hazard_slot`): a spell that lasts on the floor and hurts
## what stands in it (a rune, a pool, a wall; never one that only heals), as `SpellLaunches` lands
## it. Nothing for a dead slot, one that does not stand still, or one marked already.
func mark_hazard(slot: int) -> void:
	if not is_alive(slot) or _motion[slot] != MOTION_STILL:
		return
	if _hazard_marked.get(slot, -1) == _seq[slot]:
		return
	if _hazard_live == _hazard_slot.size():
		var grown: int = maxi(_hazard_live * 2, 8)
		_hazard_slot.resize(grown)
		_hazard_seq.resize(grown)
	_hazard_slot[_hazard_live] = slot
	_hazard_seq[_hazard_live] = _seq[slot]
	_hazard_marked[slot] = _seq[slot]
	if not _hazard_grid.stale_at(_step_index):
		_box_hazard(_hazard_live)
	_hazard_live += 1


## How many hazards are listed (some may have ended in this step, until its end): 0 means none, so an
## AI asks nothing more.
func hazard_count() -> int:
	return _hazard_live


## The hazards that would hurt the registered target `node` (a body standing in them now), their
## slots written to `out` (grown when needed) in the order marked: how many. A hazard hurts it when it
## is live, still, not spent, hits its layer and does not spare it (`spares`): the hit pass's own test
## (`ProjectileHits`). A field or a black hole's shot is no hazard (a field hits nothing; a hole is a
## well, `AISight.in_well`). 0 for a body that is no target (down, or in the air).
func hazards_hurting(node: Object, out: PackedInt32Array) -> int:
	if _hazard_live == 0:
		return 0
	var row: int = _target_row(node)
	if row < 0:
		return 0
	var found: int = 0
	for i in _hazard_live:
		if _hazard_hurts(i, row):
			found = _put_hazard(out, found, _hazard_slot[i])
	return found


## `hazards_hurting` of only the hazards that may reach into `area` (world pixels): every one whose
## core (its middle, or a wall's row) grown by its radius meets `area`, in the order marked, so a
## question asked of `area` grown by how far the asker keeps out past a hazard's radius
## (`AISight.HAZARD_MARGIN` and its own reach) answers what the full list would. It reads the hazards
## by cell (`HazardGrid`, built again once a step has run since), so it costs what is near, not the
## room's every hazard (the owner, 2026-12-17).
func hazards_hurting_in(node: Object, out: PackedInt32Array, area: Rect2) -> int:
	if _hazard_live == 0:
		return 0
	var row: int = _target_row(node)
	if row < 0:
		return 0
	if _hazard_grid.stale_at(_step_index):
		_build_hazard_grid()
	# A pixel more: no hazard is missed for a rounding of the boxes.
	var near: int = _hazard_grid.rows_in(area.grow(1.0), _hazard_near)
	var found: int = 0
	for k in near:
		var i: int = _hazard_near[k]
		if _hazard_hurts(i, row):
			found = _put_hazard(out, found, _hazard_slot[i])
	return found


## True when some hazard would hurt the registered target `node` (`hazards_hurting` is not 0): it
## stops at the first.
func hazard_hurts_any(node: Object) -> bool:
	if _hazard_live == 0:
		return false
	var row: int = _target_row(node)
	if row < 0:
		return false
	for i in _hazard_live:
		if _hazard_hurts(i, row):
			return true
	return false


## Whether hazard row `i` would hurt target row `row`: it is still one (`_hazard_on`), hits its layer
## and does not spare it (the hit pass's own test, `ProjectileHits`).
func _hazard_hurts(i: int, row: int) -> bool:
	if not _hazard_on(i):
		return false
	var layers: int = _layers[_hazard_slot[i]]
	return (layers & _target_layer[row]) != 0 and not ((layers >> SPARE_SHIFT) > 0 and spares(layers, _target_key[row], _target_owner[row]))


## Writes `slot` to `out` at `found` (grown when needed): the count after.
static func _put_hazard(out: PackedInt32Array, found: int, slot: int) -> int:
	if found == out.size():
		out.resize(maxi(found * 2, 8))
	out[found] = slot
	return found + 1


## The marks and the grid worked out again from the list (a restore, a clear, a drop): the grid is
## built at the next ask.
func _rebuild_hazards() -> void:
	_hazard_marked.clear()
	for i in _hazard_live:
		_hazard_marked[_hazard_slot[i]] = _hazard_seq[i]
	_hazard_grid.stale()


## The hazards by cell, for this step, over the room's bounds.
func _build_hazard_grid() -> void:
	_hazard_grid.begin(_bounds, _step_index)
	var kernel: Object = hazard_kernel()
	if kernel != null and _hazard_grid.build_native(kernel, self, _hazard_live):
		return
	_gd_build_hazard_grid()


## `_build_hazard_grid` after the grid's `begin`, in GDScript: the reference
## `ShotKernel.hazard_grid_build` mirrors line by line, and the fallback.
func _gd_build_hazard_grid() -> void:
	for i in _hazard_live:
		_box_hazard(i)
	_hazard_grid.index()


## Hazard row `i`'s box in the grid: its middle grown by its half row and its radius (nothing for a
## row whose shot is dead: it is no hazard).
func _box_hazard(i: int) -> void:
	var slot: int = _hazard_slot[i]
	if _alive[slot] == 0:
		_hazard_grid.box(i, Vector2.ZERO, -Vector2.ONE)
		return
	var half: Vector2 = get_solid_half_of(slot)
	var radius: float = _radius[slot]
	_hazard_grid.box(i, _pos[slot], Vector2(absf(half.x) + radius, absf(half.y) + radius))


## The shot in `slot` was moved, grown or turned outside a step: when it is a hazard, the grid is
## built again at the next ask.
func _hazard_moved(slot: int) -> void:
	if _hazard_live > 0 and slot >= 0 and slot < _cap and _hazard_marked.get(slot, -1) == _seq[slot]:
		_hazard_grid.stale()


## Hazard `slot`'s middle (INF for a dead slot). It hurts within its radius (`hazard_radius`) of the
## segment from its middle less its half row (`hazard_half`) to its middle plus it.
func hazard_position(slot: int) -> Vector2:
	return _pos[slot] if is_alive(slot) else Vector2.INF


## How far round its core hazard `slot` hurts: its radius (0 for a dead slot).
func hazard_radius(slot: int) -> float:
	return _radius[slot] if is_alive(slot) else 0.0


## Half a wall's row (`set_solid`, `get_solid_half_of`): ZERO for a hazard that is one circle.
func hazard_half(slot: int) -> Vector2:
	return get_solid_half_of(slot)


## Whether row `i` of the hazards still is one: its shot lives (the same birth), stands still and is
## not spent, a field or a hole.
func _hazard_on(i: int) -> bool:
	var slot: int = _hazard_slot[i]
	return _alive[slot] != 0 and _seq[slot] == _hazard_seq[i] and _motion[slot] == MOTION_STILL and (_flags[slot] & (F_SPENT | F_FIELD | F_HOLE)) == 0


## Drops the hazards that are no longer (`_hazard_on`), keeping the others in their order.
func _drop_ended_hazards() -> void:
	var kept: int = 0
	for i in _hazard_live:
		if _hazard_on(i):
			_hazard_slot[kept] = _hazard_slot[i]
			_hazard_seq[kept] = _hazard_seq[i]
			kept += 1
	for i in range(kept, _hazard_live):
		_hazard_slot[i] = 0
		_hazard_seq[i] = 0
	if kept != _hazard_live:
		_hazard_live = kept
		_rebuild_hazards()


## See `ProjectilePlaces._pass_wells`.
func _pass_wells(delta: float) -> int:
	return _job_places._pass_wells(delta)


## How many steps the manager has taken (what tells one step's well list from the next).
func step_count() -> int:
	return _step_index


## How many shots the last step's well pass found in a core (each once).
func wells_eaten() -> int:
	return _well_count


## The `n`th shot the last step's well pass found in a core (its slot; in slot order).
func eaten_shot(n: int) -> int:
	return _well_out[n]


## The well the `n`th shot the last step's well pass found came into.
func eaten_by(n: int) -> int:
	return _well_out_well[n]


## The shot in `slot` is swallowed now (a well's core ate it, H4): it ends where it is with no end
## point (no expiry event, so no blast and no `on expire`; no hit), only its spell told its shot
## ended. Not in a step. False when there is no such shot.
func swallow(slot: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _stepping:
		return false
	_end_tail(slot, _pos[slot])
	_kill(slot)
	return true


## The life of the shot in `slot` runs out at the next step, which ends it as any shot whose life ran
## out (its expiry event: a blast, `on expire`). False when there is no such shot.
func end_life(slot: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_life[slot] = 0.0
	return true


## The flying shot in `slot` turns to fly `velocity` from where it is (a chain flies it on to its next
## target, `SpellHits._fly_on`), with at least `life` seconds left (its whole life, what its speed
## curve and a return read, at least as long). A curling one leads its aim so it comes `distance` pixels
## out that way (`ProjectileMoves.curl_led`; 0: it leaves as it is told). False, and nothing changes, for a shot that does not fly
## straight (still, circling), is stuck to a body or is on its way home (a return), or for no velocity.
func fly_on(slot: int, velocity: Vector2, life: float, distance: float = 0.0) -> bool:
	if not _is_flyer(slot) or (_flags[slot] & (F_STUCK | F_TURNED)) != 0:
		return false
	if not velocity.is_finite() or velocity.is_zero_approx() or not is_finite(life):
		return false
	_life[slot] = maxf(_life[slot], life)
	_span[slot] = maxf(_span[slot], _life[slot])
	_vel[slot] = _job_moves.curl_led(slot, velocity, distance, _life[slot])
	_threat_step = -1
	return true


## The shot in `slot` pierces `more` bodies more (a chain's jumps: each of its hits that flies on is
## one it passes). False for a dead slot.
func add_pierce(slot: int, more: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_pierce[slot] = maxi(_pierce[slot] + more, 0)
	return true


## The shot in `slot` pierces `fewer` bodies fewer (a chain that found no next target gives back what
## it pierced for its jumps); below none it is spent now, where it is, as a hit spends a shot (its tail
## there, its end told). Only after a pass's hits are found (in a hit handler, `_stepping`): as a shot
## its hit spent, its slot is held and its `shot_ended` kept until the pass's hits are all sent
## (`ProjectileHits._send_merged`), so what the hit fires still finds the slot its own. True when it
## ended it.
func drop_pierce(slot: int, fewer: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or _finding or not _stepping:
		return false
	_pierce[slot] -= fewer
	if _pierce[slot] >= 0:
		return false
	_pierce[slot] = 0
	_end_tail(slot, _pos[slot])
	# Held as the pass's spent shots are (`_kill` while the pass finds hits).
	_finding = true
	_kill(slot)
	_finding = false
	return true


## The bodies the shot in `slot` may still pass (its pierce), 0 for a dead slot.
func get_pierce_of(slot: int) -> int:
	return _pierce[slot] if is_alive(slot) else 0


## See `ProjectilePlaces.set_field`.
func set_field(slot: int) -> bool:
	return _job_places.set_field(slot)


## See `ProjectilePlaces.shots_into_fields`.
func shots_into_fields(fields: PackedInt32Array, count: int) -> int:
	return _job_places.shots_into_fields(fields, count)


## See `ProjectilePlaces._pass_fields`.
func _pass_fields(fields: PackedInt32Array, count: int) -> int:
	return _job_places._pass_fields(fields, count)


## Set the hit radius of the live shot in `slot` to `radius` (a black hole opening up), at most the
## room's size, as growth keeps it (`set_growth`); `get_growth_of` reads it against the radius it was
## made with. False for an empty slot or a radius that is not above 0 and finite.
func set_radius(slot: int, radius: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or not (radius > 0.0) or not is_finite(radius):
		return false
	_radius[slot] = minf(radius, maxf(room_size(), _radius0[slot]))
	_hazard_moved(slot)
	return true


## See `ProjectilePlaces.set_field_radius`.
func set_field_radius(slot: int, radius: float) -> bool:
	return _job_places.set_field_radius(slot, radius)


## The `n`th shot the last field pass handed back (its slot), and the index of the field it came
## into in the list the pass was handed.
func field_shot(n: int) -> int:
	return _field_out[n]


## See `ProjectilePlaces.field_of`.
func field_of(n: int) -> int:
	return _job_places.field_of(n)


## See `ProjectilePlaces.shot_places`.
func shot_places(grid: RoomGrid, out: PackedByteArray, listed: PackedInt32Array = PackedInt32Array()) -> int:
	return _job_places.shot_places(grid, out, listed)


## See `ProjectilePlaces.pass_shot`.
func pass_shot(slot: int, at: Vector2, velocity: Vector2) -> bool:
	_hazard_moved(slot)
	return _job_places.pass_shot(slot, at, velocity)


## See `ProjectileRays.ray`.
func ray(caster: int, origin: Vector2, direction: Vector2, length: float, pierce: int = 0, layers: int = LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, bounces: int = 0, ghost: bool = false) -> float:
	return _job_rays.ray(caster, origin, direction, length, pierce, layers, tag, width, exclude, bounces, ghost)


## See `ProjectileRays.ray_points`.
func ray_points(caster: int, points: PackedVector2Array, offset: int, count: int, length: float, pierce: int = 0, layers: int = LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, hit: bool = true, bounces: int = 0, steer: Callable = Callable(), ghost: bool = false) -> float:
	return _job_rays.ray_points(caster, points, offset, count, length, pierce, layers, tag, width, exclude, hit, bounces, steer, ghost)


## See `ProjectileRays.ray_walks`.
func ray_walks(rays: int, actors: PackedInt32Array, points: PackedVector2Array, offsets: PackedInt32Array, counts: PackedInt32Array, lengths: PackedFloat64Array, pierces: PackedInt32Array, widths: PackedFloat64Array, ghosts: PackedByteArray, sources: Array[Node], layers: int, got: PackedFloat64Array, ends: PackedVector2Array, headings: PackedVector2Array) -> void:
	_job_rays.ray_walks(rays, actors, points, offsets, counts, lengths, pierces, widths, ghosts, sources, layers, got, ends, headings)


## See `ProjectileRays.walks_batch`.
func walks_batch() -> bool:
	return _job_rays.walks_batch()


## See `ProjectileRays.ray_curve`.
func ray_curve(caster: int, origin: Vector2, bend: Vector2, end: Vector2, pierce: int = 0, layers: int = LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, hit: bool = true, bounces: int = 0) -> float:
	return _job_rays.ray_curve(caster, origin, bend, end, pierce, layers, tag, width, exclude, hit, bounces)


## The native kernel for the wisps' first pass (`CarrierWisps._move_all`: `wisps_move`), or null
## when the GDScript runs (no module, `native` off, or a library built before it).
func wisps_kernel() -> Object:
	return _kernel if _kernel != null and _kernel_wisps else null


## The native kernel for an AI's questions of the hazards near a spot or a walk (`AISight.in_hazard_near`,
## `hazard_along_near`: `ShotKernel.hazard_in_near`, `hazard_along_near`), or null: the GDScript asks.
func hazard_kernel() -> Object:
	return _kernel if _kernel != null and _kernel_hazards else null


## The native kernel for the Saw disc's roll (`CarrierSaw._roll_by`), or null: the GDScript rolls it.
func saw_kernel() -> Object:
	return _kernel if _kernel != null and _kernel_saw else null


## The native kernel for the portals' gate walk (`CarrierPortal._pass_bodies`), or null: the GDScript
## walks it.
func portal_kernel() -> Object:
	return _kernel if _kernel != null and _kernel_portal else null


## See `ProjectileRays.touches_near`.
func touches_near(origin: Vector2, reach: float) -> bool:
	return _job_rays.touches_near(origin, reach)


## See `ProjectileRays.sweep`. A swing, a slam, a lash or a blast also strikes the round solid shots it
## reaches (a bell, `ProjectileWalls.strike_solids`); without `strikes` it only finds bodies: what
## touches by rolling or flying by (a saw disc, a wisp: their native steps sweep only near a body), a
## pulse, whose walls are its segments' (`strike_ring`), and
## a beam's zap, whose line strikes for it.
func sweep(caster: int, origin: Vector2, direction: Vector2, side: int, from_angle: float, to_angle: float, reach: float, layers: int = LAYER_ENEMY, exclude: Node = null, walls: bool = true, inner: float = 0.0, strikes: bool = true) -> int:
	if strikes and _any_solid:
		_job_walls.strike_solids(origin, direction, side, from_angle, to_angle, reach, walls, inner)
	return _job_rays.sweep(caster, origin, direction, side, from_angle, to_angle, reach, layers, exclude, walls, inner)


## See `ProjectileRays.strike`.
func strike(caster: int, target: Node, point: Vector2, heading: Vector2, tag: int, carrier_card: StringName) -> bool:
	return _job_rays.strike(caster, target, point, heading, tag, carrier_card)


## See `ProjectileDraw.update_draw`.
func update_draw(fraction: float = -1.0) -> void:
	_job_draw.update_draw(fraction)


## The drawing reads copies of the shots from now on (`ShotView.detach`): `shot_view.copy_from(self)`
## fills them, at a tick's end (`hand_views`, perf plan T4-11h).
func detach_shot_view() -> void:
	shot_view.detach(self)
	_job_draw.link(self)


## Every view of the manager reads copies of its own from now on (`Tick.detach_views`, perf plan
## T4-11h): the shots' (`detach_shot_view`) and the room grid's live answers (`RoomGrid.detach_view`).
## The hit rows always are (`hit_view`, T4-10b). Each is filled at a tick's end by `hand_views`.
func detach_views() -> void:
	detach_shot_view()
	_room_grid.detach_view()


## The drawing reads this manager's own arrays again (`ShotView.attach`).
func attach_shot_view() -> void:
	shot_view.attach(self)
	_job_draw.link(self)


## See `ProjectileDraw._give_off_sparks` (called alone, outside a frame's drawing: the view's
## numbers are told first, as `update_draw` tells them).
func _give_off_sparks(fraction: float) -> void:
	shot_view.publish(self)
	_job_draw._give_off_sparks(fraction)


## See `ProjectileDraw._give_off_spark`.
func _give_off_spark(slot: int, fraction: float, span: float) -> bool:
	shot_view.publish(self)
	return _job_draw._give_off_spark(slot, fraction, span)


## A birth's look float holds its layers only: a float keeps whole numbers to 2^24, and the look's
## flags (the enemy ramp, Feel's EXACT) sit at bits 28 and 29 since the look widened to 30. Its
## flags ride in its ramp float instead, `ramp + SPARK_FLAG_STEP x flags` (`birth_ramp`), read back
## by `birth_ramp_of` and `birth_look_of` (the motes, in GDScript and natively).
const SPARK_FLAG_STEP: int = 16
## The look's first flag's bit (LOOK_ENEMY_RAMP's).
const SPARK_FLAG_SHIFT: int = 28
const SPARK_LAYER_MASK: int = (1 << SPARK_FLAG_SHIFT) - 1


## A birth's ramp float: `ramp` (-1 to 7) and the flags of `look`.
static func birth_ramp(ramp: int, look: int) -> float:
	return float(ramp + SPARK_FLAG_STEP * (look >> SPARK_FLAG_SHIFT))


## A birth's look float: the layers of `look`.
static func birth_look(look: int) -> float:
	return float(look & SPARK_LAYER_MASK)


## The ramp a birth's ramp float `ramp_value` carries.
static func birth_ramp_of(ramp_value: float) -> int:
	var whole: int = int(ramp_value)
	return whole - SPARK_FLAG_STEP * floori(float(whole + SPARK_FLAG_STEP / 2) / float(SPARK_FLAG_STEP))


## The whole look a birth carries: the layers of its look float and the flags of its ramp float.
static func birth_look_of(ramp_value: float, look_value: float) -> int:
	var whole: int = int(ramp_value)
	return int(look_value) | (floori(float(whole + SPARK_FLAG_STEP / 2) / float(SPARK_FLAG_STEP)) << SPARK_FLAG_SHIFT)


## The tag of the birth that starts at `i` in `births` (SPARK_TAG's two floats).
static func spark_tag(births: PackedFloat32Array, i: int) -> int:
	return int(births[i + SPARK_TAG]) | (int(births[i + SPARK_TAG + 1]) << SPARK_TAG_BITS)


## See `ProjectileDraw._lay_tail`.
func _lay_tail(slot: int, at: Vector2) -> void:
	_job_draw._lay_tail(slot, at)


## The tail code of the shot of sequence `seq` (SPARK_TAIL + 0 to TAIL_KINDS - 1): its tail kind,
## the same every frame (`tail_hash` of its sequence alone; the kernel's `tail_code`).
static func tail_code(seq: int) -> int:
	return SPARK_TAIL + mini(floori(ProjectileDraw.tail_hash(seq, -1) * TAIL_KINDS), TAIL_KINDS - 1)


## Whether `kind` (a birth's SPARK_KIND) is a tail's: SPARK_TAIL to SPARK_TAIL + TAIL_KINDS - 1.
static func is_tail_code(kind: int) -> bool:
	return kind >= SPARK_TAIL and kind < SPARK_TAIL + TAIL_KINDS


## See `ProjectileDraw.tail_hash`.
static func tail_hash(a: int, b: int) -> float:
	return ProjectileDraw.tail_hash(a, b)


## The group of a shot of the actor `caster` with `tag` (see GROUPS): the caster's staff for a
## spell's shot (`SpellTag.staff_of`), the caster's first for a shot of no spell.
static func group_of(caster: int, tag: int) -> int:
	var staff: int = SpellTag.staff_of(tag) if SpellTag.is_spell_tag(tag) else 0
	return clampi(caster, 0, ACTORS - 1) * GROUP_STAFFS + staff


## The level that shares `cap` out fairly among the asks in `sorted` (smallest first): every ask
## up to it is given whole, every larger one this much, and all of them together `cap`. INF when
## all of them fit.
static func fair_level(sorted: PackedFloat32Array, cap: float) -> float:
	var left: float = cap
	var count: int = sorted.size()
	for i in count:
		var level: float = left / float(count - i)
		if sorted[i] > level:
			return level
		left -= sorted[i]
	return INF


## See `ProjectileDraw.particles_of`.
## Whether a shot of the look `look` is a clod of earth (`StaffBase.throws_clods`), an orb none.
static func is_clod(look: int) -> bool:
	return look & LOOK_ORB == LOOK_CLOD


## Whether a shot of the look `look` is a candle's flame: a clod with fire in it, and no void (`StaffBase.throws_clods`).
static func is_flame(look: int) -> bool:
	return is_clod(look) and look & (1 << (LOOK_EMBERS - 1)) != 0 and look & (1 << (LOOK_PULL - 1)) == 0


static func particles_of(look: int) -> int:
	return ProjectileDraw.particles_of(look)


## See `ProjectileDraw._batch_of`.
func _batch_of(slot: int) -> int:
	return _job_draw._batch_of(slot)


## The body a shot has to the world (KIND_BOLT or KIND_RUNE): a shot of a still body (`F_QUAD`) is
## a rune however it is drawn (a card body is its batch's shader) and however it moves, any other a
## bolt, circling or not (its motion is not its body).
func _kind_of(slot: int) -> int:
	return KIND_RUNE if (_flags[slot] & F_QUAD) != 0 else KIND_BOLT


## The zoom of a shot of hit radius `radius` (see LOOK_CELL_PER_RADIUS).
static func look_zoom(radius: float) -> int:
	return clampi(roundi(radius * LOOK_CELL_PER_RADIUS), 1, LOOK_ZOOM_MAX)


## The zoom a shot of hit radius `radius` tells its shaders: its `look_zoom`, or 0 for a speck
## (below SPECK_RADIUS), whose core the head shader draws as one pixel.
static func look_core_zoom(radius: float) -> int:
	return 0 if radius < SPECK_RADIUS else look_zoom(radius)


## The drawn size in pixels of a shot of hit radius `radius`.
static func look_size(radius: float) -> float:
	return float(LOOK_GRID * look_zoom(radius))


## The drawn size in pixels of a still shot of hit radius `radius` of a card body drawn at its exact
## size (`register_body`'s `exact`): its quad's hit size as drawn (STILL_HIT) is its radius, whatever
## it is, so it grows by every pixel and is drawn as large as it hits (the native kernel's, alike).
static func exact_size(radius: float) -> float:
	return radius / STILL_HIT


## The drawn length in pixels of a bolt or orbit shot of hit radius `radius`: the shot and its tail.
static func look_length(radius: float) -> float:
	return float(LOOK_LENGTH * look_zoom(radius))


## How far behind a bolt of hit radius `radius` the middle of its quad is (the
## quad reaches look_size / 2 ahead of the shot and the rest behind it).
static func look_back(radius: float) -> float:
	return (look_length(radius) - look_size(radius)) * 0.5


## See `ProjectileDraw.still_code`.
static func still_code(age: float, left: float) -> float:
	return ProjectileDraw.still_code(age, left)


## The instance colour the shot shaders read as data, ten bits a channel (LOOK_CHANNEL_MAX): the
## hat ramp and the zoom in red (`look_red`), the look's bits in green, blue and alpha
## (`ramp_look` adds the enemy ramp's flag). For a shot or effect in `ramp` (`Actors.
## ramp_of` of its caster: 0-3 a hat ramp, anything else the enemy ramp) at `zoom` (or a dash's
## length in steps; up to LOOK_ZOOM_MAX) with the packed `look`. Feel's effects use
## it too, so the encoding lives in one place.
static func look_color(ramp: int, zoom: int, look: int) -> Color:
	var bits: int = ramp_look(ramp, look)
	var m: float = float(LOOK_CHANNEL_MAX)
	return Color(float(look_red(ramp, zoom)) / m, float(bits & LOOK_CHANNEL_MAX) / m, float((bits >> LOOK_CHANNEL_BITS) & LOOK_CHANNEL_MAX) / m, float((bits >> (2 * LOOK_CHANNEL_BITS)) & LOOK_CHANNEL_MAX) / m)


## The look bits an instance colour's green, blue and alpha carry (`look_color`'s inverse).
static func look_of_channels(g: float, b: float, a: float) -> int:
	var m: float = float(LOOK_CHANNEL_MAX)
	return roundi(g * m) | (roundi(b * m) << LOOK_CHANNEL_BITS) | (roundi(a * m) << (2 * LOOK_CHANNEL_BITS))


## `look_color` for the actor `caster`'s ramp (a shot or an effect of its).
func look_color_for(caster: int, zoom: int, look: int) -> Color:
	return look_color(_ramp_of(caster), zoom, look)


## The red channel of the instance colour, as a whole number (over LOOK_CHANNEL_MAX): the hat ramp
## (0-3; 0 for the enemy ramp, which is a look flag) plus the zoom x 4.
static func look_red(ramp: int, zoom: int) -> int:
	return (ramp if is_hat_ramp(ramp) else 0) + clampi(zoom, 0, LOOK_ZOOM_MAX) * 4


## `look_red` back from an instance colour's red channel.
static func red_of(red: float) -> int:
	return roundi(red * float(LOOK_CHANNEL_MAX))


## `look` with the enemy ramp's flag for any ramp that is not a hat ramp (the enemy ramp, or no
## actor's), without it for a hat ramp.
static func ramp_look(ramp: int, look: int) -> int:
	return look & ~LOOK_ENEMY_RAMP if is_hat_ramp(ramp) else look | LOOK_ENEMY_RAMP


## See `ProjectileDraw._write_quad`.
func _write_quad(buffer: PackedFloat32Array, i: int, dir: Vector2, diameter: float, at: Vector2, color: Color, core: Color, kind: int, length: float = 0.0, code: float = 0.0) -> void:
	_job_draw._write_quad(buffer, i, dir, diameter, at, color, core, kind, length, code)


## Still shot `n`'s row of `rows` read back (as `_write_stones` writes it, with `_write_quad`; the
## native kernel writes the same, byte for byte): where it is drawn, the way its quad turns, its hit
## size as drawn (STILL_HIT), its ramp, its look bits, its core and its still clock's code. The one
## place a row is read back off the GPU's layout, beside the code that writes it; `StillShotView`
## reads through them, so a viewer never decodes a row.
static func row_place(rows: PackedFloat32Array, n: int) -> Vector2:
	var i: int = n * DRAW_STRIDE
	return Vector2(rows[i + 3], rows[i + 7])


static func row_across(rows: PackedFloat32Array, n: int) -> Vector2:
	var i: int = n * DRAW_STRIDE
	var x_axis := Vector2(rows[i], rows[i + 4])
	return x_axis.normalized() if x_axis.length_squared() > 0.0 else Vector2.RIGHT


## A flying shot's way in head row `n` (as `ProjectileDraw._write_head` writes it: its way in the
## basis's second column), a unit vector (RIGHT for none).
static func row_way(rows: PackedFloat32Array, n: int) -> Vector2:
	var i: int = n * DRAW_STRIDE
	var way := Vector2(rows[i + 1], rows[i + 4])
	return way.normalized() if way.length_squared() > 0.0 else Vector2.RIGHT


static func row_reach(rows: PackedFloat32Array, n: int) -> float:
	var i: int = n * DRAW_STRIDE
	return Vector2(rows[i], rows[i + 4]).length() * STILL_HIT


static func row_ramp(rows: PackedFloat32Array, n: int) -> int:
	return red_of(rows[n * DRAW_STRIDE + 8]) % 4


## Shot `n`'s zoom as its shaders read it (`look_red`; 0 a speck's core).
static func row_zoom(rows: PackedFloat32Array, n: int) -> int:
	return red_of(rows[n * DRAW_STRIDE + 8]) / 4


static func row_look(rows: PackedFloat32Array, n: int) -> int:
	var i: int = n * DRAW_STRIDE
	return look_of_channels(rows[i + 9], rows[i + 10], rows[i + 11])


static func row_core(rows: PackedFloat32Array, n: int) -> Color:
	var i: int = n * DRAW_STRIDE
	return Color(rows[i + 12], rows[i + 13], rows[i + 14])


## The still clock's code beside the kind in row `n` (`still_code`; read with `still_since` and
## `still_left`).
static func row_code(rows: PackedFloat32Array, n: int) -> float:
	var coded: float = (1.0 - rows[n * DRAW_STRIDE + 15]) * KIND_STEPS
	return coded - roundf(coded)


## A still shot's seconds since it was placed, from its clock's code (`still_code`): STILL_START once
## past them. As `still_since` in shot_palette.gdshaderinc.
static func still_since(code: float) -> float:
	return clampf((code - TRACE_FROM) / TRACE_SPAN, 0.0, 1.0) * STILL_START if code > 0.01 else STILL_START


## A still shot's seconds of life left, from its clock's code (`still_code`): STILL_END while it has
## more. As `still_left` in shot_palette.gdshaderinc.
static func still_left(code: float) -> float:
	return (1.0 - clampf((-code - TRACE_FROM) / TRACE_SPAN, 0.0, 1.0)) * STILL_END if code < -0.01 else STILL_END


## Position of a live projectile, or Vector2.INF if the slot is empty.
func get_position_of(slot: int) -> Vector2:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return Vector2.INF
	return _pos[slot]


func is_alive(slot: int) -> bool:
	return slot >= 0 and slot < _cap and _alive[slot] != 0


## The tint of the bone body of the actor `caster`'s shots, by its ramp (the enemy ramp's for
## no actor), also used for the beams and rings `feel` draws.
func tint_of(caster: int) -> Color:
	return ramp_tint(_ramp_of(caster))


## The tint of `ramp` (see `tint_of`): a hat ramp's, or the enemy ramp's for any other.
static func ramp_tint(ramp: int) -> Color:
	return Color.WHITE.lerp(ramp_color(ramp), TINT_STRENGTH)


## The base colour of `ramp` (`RAMP_COLORS`): a hat colour, or Blight ochre for any other.
static func ramp_color(ramp: int) -> Color:
	return RAMP_COLORS[ramp] if is_hat_ramp(ramp) else RAMP_COLORS[ActorsScript.RAMP_ENEMY]


## The light shade of `ramp` (`RAMP_LIGHT_COLORS`): a hat colour's, or Blight's for any other.
static func ramp_light(ramp: int) -> Color:
	return RAMP_LIGHT_COLORS[ramp] if is_hat_ramp(ramp) else RAMP_LIGHT_COLORS[ActorsScript.RAMP_ENEMY]


func _kill(slot: int, announce: bool = true) -> void:
	if _any_solid and _solids.has(slot):
		_job_walls._drop_solid(slot)
	if announce and _tag[slot] != 0:
		if _finding:
			_hit_batch.keep_end(_tag[slot])
		else:
			_sent += 1
			_signals.shot_ended.emit(_tag[slot])
	if not _kernel_births or not _kernel.call(&"end_row", self, slot):
		_gd_end_row(slot)
	if _finding and not _freeing_now:
		_hit_batch.hold(slot)
	else:
		_free_slots[_free_count] = slot
		_free_count += 1


## The row of the shot in `slot`, which ended, comes off every list it is on: what it remembers, its
## moves, its behaviours, its group and its budget. The native kernel's `end_row`
## (native/src/shot_births.cpp) is this to the bit (tests/core/test_native_births.gd).
func _gd_end_row(slot: int) -> void:
	_job_hits._forget_all(slot)
	_job_moves._drop_moves(slot)
	if _kinds[slot] != 0:
		_job_moves._leave_all(slot)
	_alive[slot] = 0
	_state[slot] = S_IDLE
	_leave_group(slot)
	_count -= 1
	_leave_budget(slot)
	while _high > 0 and _alive[_high - 1] == 0:
		_high -= 1


## The shot in `slot` is the budget `budget`'s from now on, the youngest of its list.
func _join_budget(slot: int, budget: int) -> void:
	_budget[slot] = budget
	_owned[budget] += 1
	var last: int = _own_tail[budget]
	_own_prev[slot] = last
	_own_next[slot] = -1
	if last >= 0:
		_own_next[last] = slot
	else:
		_own_head[budget] = slot
	_own_tail[budget] = slot


## The shot in `slot` leaves its budget's list.
func _leave_budget(slot: int) -> void:
	var budget: int = _budget[slot]
	_owned[budget] -= 1
	var before: int = _own_prev[slot]
	var after: int = _own_next[slot]
	if before >= 0:
		_own_next[before] = after
	else:
		_own_head[budget] = after
	if after >= 0:
		_own_prev[after] = before
	else:
		_own_tail[budget] = before


## The last stretch of the tail of the shot in `slot`, which ends in flight at `to` (a hit, a wall,
## its life run out, a block): from where it was drawn last to where it ended, which no frame draws
## it along (the owner, 2026-11-06: an Atom fired at a target close by left its tail a step or two
## short, the gap between its last drawn point and the hit). Laid into `_end_births` as the drawing
## takes its row (`ProjectileDraw._lay_end`); the frame lays them after the drawn shots' tails (`_lay_ends`).
## A rune (a still body, circling or not) lays no tail, and an orbit shot ends where it would have
## been drawn. The steps' side of it: the tails' state is the drawing's own, so the stretch is told
## as a row (`ShotDrawLog.ended`, with what it reads of the shot while its slot is still its own)
## and laid when the drawing takes the rows (`ProjectileDraw._lay_end`).
func _end_tail(slot: int, to: Vector2) -> void:
	if (_flags[slot] & F_QUAD) != 0:
		return
	if _motion[slot] == MOTION_ORBIT:
		to = _job_moves._drawn_at(slot, to)
	draw_log.ended(slot, to, _seq[slot], _core[slot], _group[slot], _ramp[slot], _look[slot], _tag[slot], _radius[slot], _body[slot])


## The shot in `slot` joins `group` (see GROUPS).
func _join_group(slot: int, group: int) -> void:
	_group[slot] = group
	if _group_count[group] == 0:
		_group_at[group] = _group_live
		_groups[_group_live] = group
		_group_live += 1
	_group_count[group] += 1


## The shot in `slot` leaves its group; a group with no shots left leaves the live ones.
func _leave_group(slot: int) -> void:
	var group: int = _group[slot]
	_group_count[group] -= 1
	if _group_count[group] == 0:
		var at: int = _group_at[group]
		_group_live -= 1
		var last: int = _groups[_group_live]
		_groups[at] = last
		_group_at[last] = at


## End a shot whose life ran out or that met a wall, and say so.
func _expire(slot: int) -> void:
	var caster: int = _actor[slot]
	var at: Vector2 = _pos[slot]
	var tag: int = _tag[slot]
	_end_tail(slot, at)
	_kill(slot, false)
	if events != null:
		_event_slot = slot
		impact_carrier_card = _job_hits._carrier_card_of(slot)
		impact_body = _kind_of(slot)
		impact_core = _core[slot]
		impact_look = _look[slot]
		impact_tag = tag
		impact_heading = _vel[slot].normalized()
		_sent += 1
		# A wall's end shows by its impact: the views are not told of it again.
		var outer_apart: bool = ViewLater.apart
		ViewLater.apart = expired_on_wall
		events.projectile_expired.emit(caster, at, tag, slot)
		ViewLater.apart = outer_apart
		impact_carrier_card = &""
		impact_body = 0
		impact_core = Color.WHITE
		impact_look = 0
		impact_tag = 0
		impact_heading = Vector2.ZERO
		_event_slot = -1
	if tag != 0:
		if _finding:
			# After its hits of this pass, merged and still to send (spells.gd: a shot's end
			# comes after its hits' handlers).
			_hit_batch.keep_end(tag)
		else:
			_sent += 1
			_signals.shot_ended.emit(tag)


## See `ProjectileRows.remove_by_tag`.
func remove_by_tag(tag: int) -> int:
	return _job_rows.remove_by_tag(tag)


## See `ProjectileRows.remove_by_actor`.
func remove_by_actor(actor: int, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> int:
	return _job_rows.remove_by_actor(actor, shatter, from)


## See `ProjectileRows.remove_left`.
func remove_left(area: Rect2, left: Callable, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> int:
	return _job_rows.remove_left(area, left, shatter, from)


## See `ProjectileRows.remove_against`.
func remove_against(area: Rect2, team: int, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> PackedInt32Array:
	return _job_rows.remove_against(area, team, shatter, from)


## A local stop (hit-stop in co-op, melee I7): the shot in `slot` holds where it is for `seconds` of
## simulation, its life and motion paused, while every other shot flies on. The longer of two
## stops stands. Returns false for a shot that is not alive.
func freeze_shot(slot: int, seconds: float) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0 or seconds <= 0.0:
		return false
	_freeze[slot] = maxf(_freeze[slot], seconds)
	return true


## True while the time of the live shot in `slot` stands still (`StoppedTime`), by the team it has now.
func stands_still(slot: int) -> bool:
	var table: ActorsScript = actor_table()
	return table != null and table.stopped.left > 0.0 and slot >= 0 and slot < _cap and _alive[slot] != 0 and table.stopped.stands(_team[slot])


## The shot in `slot` is let go of its local stop now (a field's hold that ended early; the field
## carrier). False for a shot that is not alive.
func release_shot(slot: int) -> bool:
	if slot < 0 or slot >= _cap or _alive[slot] == 0:
		return false
	_freeze[slot] = 0.0
	return true


## Seconds left of the local stop on the shot in `slot` (0 when it flies).
func freeze_left_of(slot: int) -> float:
	return _freeze[slot] if slot >= 0 and slot < _cap and _alive[slot] != 0 else 0.0


## See `ProjectileTargets.touches_target`.
func touches_target(node: Node, point: Vector2, radius: float) -> bool:
	return _job_targets.touches_target(node, point, radius)


## See `ProjectileTargets.exclude`.
func exclude(slot: int, node: Node) -> void:
	_job_targets.exclude(slot, node)


## The spawn number of the shot in `slot`: it changes when the slot is reused, so a
## listener can tell a shot it knows from a newer one in the same slot.
func get_seq_of(slot: int) -> int:
	return _seq[slot] if slot >= 0 and slot < _cap else -1


## The tag of the shot in `slot` (kept after it ended, until the slot is reused).
func get_tag_of(slot: int) -> int:
	return _tag[slot] if slot >= 0 and slot < _cap else 0


## The actor whose shot the shot in `slot` is now (a deflect changes it), -1 for none.
func get_actor_of(slot: int) -> int:
	return _actor[slot] if slot >= 0 and slot < _cap else -1


## The team the shot in `slot` is of now (a deflect changes it; it outlives its actor), `NONE` for none.
func get_team_of(slot: int) -> int:
	return _team[slot] if slot >= 0 and slot < _cap else ActorsScript.NONE


## The seconds the shot in `slot` has left to live, 0 for an empty slot.
func get_life_of(slot: int) -> float:
	return _life[slot] if is_alive(slot) else 0.0


## The seconds the shot in `slot` was spawned to live (its whole life), 0 for an empty slot.
func get_span_of(slot: int) -> float:
	return _span[slot] if is_alive(slot) else 0.0


## The hit radius of the shot in `slot` now (growth included), or 0 for an empty slot.
func get_radius_of(slot: int) -> float:
	return _radius[slot] if is_alive(slot) else 0.0


## The velocity of the shot in `slot` (kept after it ended, until the slot is reused).
func get_velocity_of(slot: int) -> Vector2:
	return _vel[slot] if slot >= 0 and slot < _cap else Vector2.ZERO


## Where the actor `caster`'s anchor is (see `set_anchor`), or `Vector2.INF` when it has none.
func get_anchor(caster: int) -> Vector2:
	return _anchors[caster] if caster >= 0 and caster < ACTORS else Vector2.INF


## The actor a registered target belongs to (`add_target`'s `owner`), or `Events.NO_PLAYER`
## for a target no actor owns, an unknown node or null.
func target_owner_of(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return EventsScript.NO_PLAYER
	var at: int = _target_row(node)
	return EventsScript.NO_PLAYER if at < 0 else _target_owner[at]


## Where `node` stands (global, room pixels): an actor's row of the body table (`Actors.place_of`,
## perf plan C6d), else its node's; its node's with no actor table.
func place_of(node: Node2D) -> Vector2:
	var table: ActorsScript = actor_table()
	return table.place_of(node) if table != null else ActorsScript.node_place(node)


## Where the hit shape of the registered target `node` is centred now (its node's place and offset),
## and INF for a node that is not registered: what a ring judges a body by (`CarrierPulse`).
func target_centre(node: Node) -> Vector2:
	if node == null or not is_instance_valid(node) or not node is Node2D:
		return Vector2.INF
	var at: int = _target_row(node)
	return place_of(node as Node2D) + _target_offset[at] if at >= 0 else Vector2.INF


## The hit shape of the registered target `node` (`HitShape`): its box's half size (zero for a
## circle) and the radius it is rounded by; zero and 0 for a node that is not registered.
func target_half(node: Node) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	var at: int = _target_row(node)
	return _target_half[at] if at >= 0 else Vector2.ZERO


func target_round(node: Node) -> float:
	if node == null or not is_instance_valid(node):
		return 0.0
	var at: int = _target_row(node)
	return _target_radius[at] if at >= 0 else 0.0


## The identity of the registered target `node` (`_target_key`, online-ready N5: its actor's key),
## or 0 for a node that is not registered. What the simulation keeps for "that body" (a chain's last
## body, a zap's roll for it) is this, never an instance id.
func key_of(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	var at: int = _target_row(node)
	return _target_key[at] if at >= 0 else 0


## See `ProjectileTargets.target_of_key`.
func target_of_key(key: int) -> Node2D:
	return _job_targets.target_of_key(key)


## The key (`_target_key`) of the target the last `homing_point`, `homing_aim` or `home_velocity`
## picked, 0 for none: hand it back as `keep` so a homing thing stays on one target. And how far
## that target's hit shape reaches from its centre toward where the search was made
## (`HitShape.reach_toward`: a circle's radius; 0 for none), for something that stops at its edge (a
## teleport).
var homing_target: int = 0
var homing_target_reach: float = 0.0

## Where the target `nearest_target` last returned is (its hit shape's centre).
var nearest_point: Vector2 = Vector2.INF


## See `ProjectileTargets._refresh_targets`.
func _refresh_targets() -> void:
	_job_targets._refresh_targets()


## See `ProjectileTargets.nearest_target`.
func nearest_target(point: Vector2, radius: float, layers: int, exclude: Node2D = null, exclude_also: Node2D = null, team: int = ActorsScript.NONE) -> Node2D:
	return _job_targets.nearest_target(point, radius, layers, exclude, exclude_also, team)


## See `ProjectileTargets.has_foe_near`.
func has_foe_near(point: Vector2, radius: float, layers: int, team: int, refresh: bool = false) -> bool:
	return _job_targets.has_foe_near(point, radius, layers, team, refresh)


## See `ProjectileTargets._gd_nearest_row`.
func _gd_nearest_row(point: Vector2, radius: float, layers: int, skip: int, skip_also: int, team: int) -> int:
	return _job_targets._gd_nearest_row(point, radius, layers, skip, skip_also, team)


## See `ProjectileTargets.targets_near`.
func targets_near(point: Vector2, radius: float, layers: int, team: int, out: Array[Node2D], centres: PackedVector2Array, radii: PackedFloat32Array, to: Vector2 = Vector2.INF, keep: bool = false) -> int:
	return _job_targets.targets_near(point, radius, layers, team, out, centres, radii, to, keep)


## See `ProjectileTargets.bodies_near`.
func bodies_near(point: Vector2, radius: float, layers: int, team: int, out: Array[Node2D], centres: PackedVector2Array, radii: PackedFloat32Array) -> int:
	return _job_targets.bodies_near(point, radius, layers, team, out, centres, radii)


## See `ProjectileTargets.targets_in`.
func targets_in(point: Vector2, radius: float, layers: int, out: Array[Node2D], to: Vector2 = Vector2.INF) -> int:
	return _job_targets.targets_in(point, radius, layers, out, to)


## The row of `node` in the target table, or -1 (none, or not registered): found by its instance
## id, a lookup only (`_target_id` is DERIVED; online-ready N9). Rows are renumbered when the table
## is refreshed (`_query_ready`), so a query takes its rows after that.
func _target_row(node: Object) -> int:
	return _target_id.find(node.get_instance_id()) if node != null else -1


## See `ProjectileHits._hit_test`.
func _hit_test(slot: int) -> bool:
	return _job_hits._hit_test(slot)


## See `ProjectileHits._cell_info`.
func _cell_info(cell: int) -> void:
	_job_hits._cell_info(cell)


## See `ProjectileHits.forget_hits`.
func forget_hits(slot: int) -> bool:
	return _job_hits.forget_hits(slot)


## See `ProjectileHits.spare`.
func spare(slot: int, node: Node) -> void:
	_job_hits.spare(slot, node)


## True once the shot in `slot` has turned for home (`set_return`).
func is_returning(slot: int) -> bool:
	return is_alive(slot) and _flags[slot] & F_TURNED != 0


## Tell listeners the shot in `slot` ended on a wall where it stands, flying along `velocity`.
func _emit_wall_impact(slot: int, velocity: Vector2) -> void:
	if events != null and not velocity.is_zero_approx():
		impact_carrier_card = _job_hits._carrier_card_of(slot)
		impact_body = _kind_of(slot)
		impact_core = _core[slot]
		impact_look = _look[slot]
		impact_tag = _tag[slot]
		_sent += 1
		var heading: Vector2 = velocity.normalized()
		# Its row, for the drawing: an impact on no body (`HitTable.ROW_WALL`), never applied.
		var row: int = hit_table.write(_actor[slot], null, _pos[slot], heading, _tag[slot], slot, 0, impact_carrier_card, impact_body, impact_core, impact_look)
		_send_impact(row, _actor[slot], null, _pos[slot], heading)
		impact_carrier_card = &""
		impact_body = 0
		impact_core = Color.WHITE
		impact_look = 0
		impact_tag = 0


## The impact the hit table's row `row` tells is sent (`projectile_impact`; `node` null: on a wall).
## The views read it in the row, and the walls' own looks where each struck (`walls_struck`), so none
## hears it as it is sent (`ViewLater.apart`).
func _send_impact(row: int, caster: int, node: Variant, at: Vector2, heading: Vector2) -> void:
	var outer: int = hit_table.told
	var outer_apart: bool = ViewLater.apart
	hit_table.told = row
	ViewLater.apart = true
	events.projectile_impact.emit(caster, node, at, heading)
	ViewLater.apart = outer_apart
	hit_table.told = outer
	if node == null:
		_walls_at.append(at)
		_walls_when.append(sim_time)
		if _walls_at.size() == 1:
			ViewLater.call_later(_tell_walls, [])


## The walls struck since the last are told to the views (`Events.walls_struck`).
func _tell_walls() -> void:
	if events != null:
		events.walls_struck.emit(_walls_at, _walls_when)
	_walls_at.clear()
	_walls_when.clear()


## See `ProjectileHits._carrier_card_of`.
func _carrier_card_of(slot: int) -> StringName:
	return _job_hits._carrier_card_of(slot)


## A merged hit (`count` hits of one spell's shots on one body) on `node`: its row of the hit
## table, its `projectile_impact` with the shot's look, then its `projectile_hit` and the row applied
## (`_send_hit_row`).
func _send_hit(caster: int, node: Variant, at: Vector2, heading: Vector2, tag: int, slot: int, card: StringName, body: int, core: Color, look: int, count: int) -> void:
	var row: int = hit_table.write(caster, node, at, heading, tag, slot, count, card, body, core, look)
	impact_carrier_card = card
	impact_body = body
	impact_core = core
	impact_look = look
	impact_tag = tag
	impact_count = count
	_sent += 1
	_send_impact(row, caster, node, at, heading)
	impact_carrier_card = &""
	impact_body = 0
	impact_core = Color.WHITE
	impact_look = 0
	impact_tag = 0
	_event_slot = slot
	_send_hit_row(row)
	_event_slot = -1
	impact_count = 1


## A tick's end (`SimArea.hands_views`): what the views read of the manager is handed over, the hit
## table's rows (`hand_hits`) and the room grid's live answers (`RoomGrid.hand_view`, perf plan
## T4-10f). Then the drawing's side of what the steps left for it (perf plan T4-11g), the main
## thread's work with the tick parked: the card bodies numbered and the looks asked in the steps
## (`_catch_up_batches`); a detached shots' view copies the shots after it (`ShotView.copy_from`,
## T4-11h: it takes the bodies' meshes and the batches' count, and the steps' rows of the draw log),
## or forgets what it held first where the shots were all removed in the steps (`clear`); and the
## rows the steps told the drawing, taken past the log's most (`ShotDrawLog.MOST_HELD`: no frame
## took them, a headless run or a storm of ticks in one frame), so they never pile up and no step
## does the drawing's work. The main thread's alone (R3, core/sim/README.md "The hand-over").
func hand_views() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"ProjectileManager.hand_views"))
	hand_hits()
	_room_grid.hand_view()
	_catch_up_batches()
	if _view_cleared:
		_view_cleared = false
		shot_view.cleared(self)
	else:
		shot_view.copy_from(self)
	if shot_view.draw_log.rows >= ShotDrawLog.MOST_HELD:
		_job_draw.take_log()


## After a laying (`SimArea.hands_laid`): the grid's answers and the actors' anchors alone, the
## hits and the shots are as the tick's end handed them.
func hand_laid() -> void:
	_room_grid.hand_view()
	shot_view.copy_anchors(self)


## The hit table's rows handed to the view's table (`HitTable.hand`, perf plan T4-10b): the Tick
## calls it at each tick's end, after the steps (`SimArea.hands_views`). No reader calls it (perf
## plan T4-10f): whoever writes rows outside a tick hands them over itself (a test's rows written by
## hand), or the next tick's start does.
func hand_hits() -> void:
	hit_table.hand()


## The row `row` of the hit table sent: its `projectile_hit` (the row named `sending` meanwhile, so
## the applier's own listener leaves it), then the row handed to the table's applier (Combat), after
## every listener, with the sender's `impact_count` and `_event_slot` still set as they heard it.
## A handler's hit sent meanwhile is a row of its own, applied inside.
func _send_hit_row(row: int) -> void:
	var table: HitTable = hit_table
	var outer: int = table.sending
	table.sending = row
	_sent += 1
	events.projectile_hit.emit(table.caster[row], table.target[row], table.at[row], table.tag[row], table.shot[row])
	table.sending = outer
	table.apply(row)


## See `ProjectileHits._end_spent`.
func _end_spent() -> void:
	_job_hits._end_spent()


## See `ProjectileHits._send_merged`.
func _send_merged() -> void:
	_job_hits._send_merged()
