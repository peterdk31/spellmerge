extends Node
## Combat: the damage pipeline. One autoload ("Combat") turns hits into damage, knockback,
## statuses, reactions and deaths. It is the only sender of `damage_dealt` and `enemy_died`.
##
##     Combat.register_actor(imp, 20, 11.0, 1, Vector2(0, -12))   # health, hurt circle, touch
##     Combat.apply_status(caster, imp.id, Combat.BURN, 3.0, 2.0)
##     Combat.pace(imp)                                           # 0.0 while frozen
##
## One body model (actors G5, docs/milestones/M2-actors.md, "Combat: one rule"): every body that
## can be hurt is a row of packed arrays sized `Actors.ACTORS` and indexed by its actor id, a
## wizard's and an enemy's alike, and every rule below is written once and applied to every
## row. Finding a row is an array read (by id) or one dictionary read (by node); freeing it
## is O(1). A body's id is its own (`id` of a kit Actor; `actor_id` or `caster` of a plain
## body) or, for a body that has none, one Combat opens for it in the actor table (the enemies' team, the enemy ramp) and
## closes when it goes, so every body has an owner; the projectile manager is told it
## (`add_target`'s owner).
##
## Parameters: everything that names one actor takes `actor: Variant`, either its actor id
## (an int) or its node; both find the same row. The two calls a body makes about itself every
## step, `pace` and `consume_knockback`, take its node (`pace_of` takes either). Attackers
## (`caster`, `by`) are actor ids, `Events.NO_PLAYER` for none, passed through as they came.
##
## Health: a kit Actor's is its Health component (Combat calls `take(amount, killer)` and
## `heal`; at 0 the actor dies, `die(killer)`, unless something downs it instead: a wizard's
## Downed). A plain body without the kit (tests' stand-ins) has its health in Combat's row. A
## kit Actor is not hurt while down, dying or protected.
##
## A spell's hit (`projectile_hit`; a blast's too, rules R4 F2) is looked up in Spells' hit profiles
## (`Spells.hit_profile(tag, shot)`) and runs `_apply_spell`: a heal for whatever it hits (a mend:
## heal only, friend or foe, owner 2026-11-12), else damage and a push (a pull while hexed;
## harder while gusted), the static discharge, then each element's reaction or status. Plain hits
## (`hit`, contact, reactions, burn) run `_hit`: a barrier takes the hit whole, then hex adds its share, static goes off, health goes down,
## `hit_landed`, `damage_dealt` (and the actor's own `Actor.damaged`) and `actor_hurt` are sent,
## and a body at 0 dies: `kill_landed` (a spell's own hit only), `enemy_died` (for every foe of
## the wizards, a kit actor by its own team so a possessed enemy still counts and a prop of the
## world's never does; flow counts the room's fight by it), and the body is freed.
##
## The one rules (owner, 2026-10-28), the same on every actor:
##  - **gust:** a spell hit shoves it harder (its power in per cent more), and a gusted body
##    knocked into a wall takes a slam, as a heavy hit's; the storm hit that gusts it shoves so too;
##  - **static:** any hit (not a burn tick) sets it off: one random body within STATIC_RANGE, of
##    any team, takes its share (`_discharge`), and the charge is always spent;
##  - **hex:** extra damage, and a spell hit pulls the victim toward it instead of pushing;
##  - **pull:** moves every actor in the circle;
##  - **barriers:** on any actor (`wizard_shield_requested` gives the caster's actor one; a Barrier
##    card's hit gives the body it hits one after the hit, `HitProfile.barrier`);
##  - **several elements:** every element of a hit acts in turn, later statuses too;
##  - **burn ticks** are quiet for everyone: no event unless the tick kills;
##  - **contact:** an actor with contact damage hurts every actor of another team it touches,
##    once per CONTACT_COOLDOWN per victim (an imp walking through imps hurts none).
##  - **carry** (Plow, boss plan OB11): a spell hit whose body Spells now carries (`Plow`) pushes
##    nothing at once; it arms a pin (its `HitProfile.pin` × the caster's power) and keeps its push.
##    When the carry ends (`carry_ended`), pinned against a wall the body takes the pin, else it is
##    shoved on with the push along the way it was carried (÷ its mass; none when it slipped off).
##    While a body carries it, the carried body touches that body for contact damage, wherever it
##    rides in its pass. A carried hit a barrier takes whole is no carry: the body is let go;
##  - **stats** (boss plan OB7, the body's `Stats`): a spell hit's damage, its slam and the burn it
##    puts on are × its caster's power (read at the hit from the caster's body, `_power_of`; not
##    contact, not heals, not reactions; a static discharge is a share of the hit, so it follows); a shove (a hit's push, a pull) is ÷ the body's mass; a
##    status lasts (1 - the body's resist) as long, a freeze as a chill; a hit of fire, frost or
##    lightning does less to a body that resists its element, more to one weak to it (`_element_times`).
##
## Knockback: Combat only keeps each actor's push. It never moves a body: whoever moves it adds
## `consume_knockback(actor, delta)` to its own velocity each physics step and multiplies its
## pace by `pace(actor)` (chill slows, freeze stops, a daze stops).
##
## Stagger (the owner's decision of 2026-12-07; `stagger.gd`, `CombatStagger`): every hit that
## lands fills the body's meter with its damage and its shove, a freeze fills it too; past its
## interrupt mark a winding cast breaks, and a full meter dazes a body whose kind dazes.
##
## Nothing here allocates per hit or per frame. Listeners of the events Combat sends may call
## hit(), register or unregister: rows are looked up again after every send.

const TickScript := preload("res://core/sim/tick.gd")
const EventsScript := preload("res://core/events/events.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
## The element reactions, loaded by their literal path (the registry skips the table).
const REACTIONS: ReactionTable = preload("res://content/spells/reactions.tres")

## The statuses an element can put on an actor (`ElementBase.status_id`), and `freeze`,
## which three stacks of chill make.
const BURN: StringName = &"burn"
const CHILL: StringName = &"chill"
const FREEZE: StringName = &"freeze"
const GUST: StringName = &"gust"
const HEX: StringName = &"hex"
const STATIC: StringName = &"static"
const SOAK: StringName = &"soak"
## Every status by its index (`ST_*`): a row keeps each one's seconds left and power in
## `_status_left` and `_status_power`, at `row * STATUS_COUNT + ST_*`. A plain status (gust, hex,
## static) is only its name, its index and its row in each table below; burn and chill have rules of
## their own, in the few places that name them (`_apply_status_row`, `_extend`, `_remove_status`,
## `_tick`), and soak (water's) two: a soaked body takes no burn and a soak puts a burn out
## (`_apply_status_row`), and heals on it are its power in per cent stronger (`_heal`). What a status
## does to a hit is where the hit is dealt (`_hit`, `_apply_spell`, `_pace`).
const STATUSES: Array[StringName] = [BURN, CHILL, FREEZE, GUST, HEX, STATIC, SOAK]
const ST_BURN: int = 0
const ST_CHILL: int = 1
const ST_FREEZE: int = 2
const ST_GUST: int = 3
const ST_HEX: int = 4
const ST_STATIC: int = 5
const ST_SOAK: int = 6
const STATUS_COUNT: int = 7
## A status's index by its name.
const STATUS_AT: Dictionary[StringName, int] = {BURN: ST_BURN, CHILL: ST_CHILL, FREEZE: ST_FREEZE, GUST: ST_GUST, HEX: ST_HEX, STATIC: ST_STATIC, SOAK: ST_SOAK}
## By ST_*: whether `apply_status` puts it on (freeze only comes from chill).
const STATUS_APPLIED: Array[bool] = [true, true, false, true, true, true, true]
## By ST_*: what `apply_status`'s strength is in its power (its power is the strength over this):
## burn's damage a second, chill's share of speed (its strength a percent), gust's, hex's,
## static's and soak's percent (soak's: how much more a heal on it heals); freeze has none.
const STATUS_STRENGTH_PER_POWER: Array[float] = [1.0, 100.0, 0.0, 1.0, 1.0, 1.0, 1.0]
## The id a discharge is announced with on `reaction_triggered`, at the one body it hits.
const DISCHARGE: StringName = &"discharge"
## The element of each status an element puts on (its `ElementBase.status_id`; freeze, three chills),
## for a reaction's wards (run loop RL7b, `_reaction_wards`).
const STATUS_ELEMENTS: Dictionary[StringName, StringName] = {BURN: &"fire", CHILL: &"frost", FREEZE: &"frost", STATIC: &"lightning", GUST: &"storm", HEX: &"void", SOAK: &"water"}
## The ward bits of a burn's tick (fire, `RelicBase.WARD_ELEMENTS`' first) and a static discharge's
## (lightning, its third): Ember Ward and Spark Ward take them.
const BURN_WARDS: int = 1
const DISCHARGE_WARDS: int = 4

## The kinds of a hit (M2-staffs.md, "Self-harm and hits"). A shot, beam or swing of a spell, a
## slam's squash (`burst`), a reaction's damage, damage over time, and a heal.
const KIND_SHOT: StringName = &"shot"
## The cues of a barrier's block (played on the shielded actor, turned back the way the hit came)
## and of a body caught by a pull (on the body, the way it is pulled, as the puller's); content's
## looks (content/cues; S6, item 13).
const SHIELD_BLOCK_CUE: StringName = &"shield_block"
## And on a body a hit with Snip finished (`_snipped`).
const SNIP_CUE: StringName = &"snip"
## And where a reaction breaks out to the foes near (`_outbreak`), as wide as it reaches.
const OUTBREAK_CUE: StringName = &"outbreak"
const PULL_CUE: StringName = &"pull"
## The line a body newly drawn in by Reel hangs on, from it to its caster.
const REEL_CUE: StringName = &"reel"
## A body pulled within this many steps of its last pull is still caught: no new PULL_CUE (a
## magnet that pulls every other step, `SpellLimits.MAX_PULLS_PER_STEP`, catches it once). Tuned at 60
## ticks a second (`Tick.at_rate`).
const PULL_GAP_STEPS: int = 6
const KIND_RAY: StringName = &"ray"
const KIND_SWING: StringName = &"swing"
const KIND_CUT: StringName = &"cut"
const KIND_BURST: StringName = &"burst"
const KIND_REACTION: StringName = &"reaction"
const KIND_STATUS: StringName = &"status"
const KIND_HEAL: StringName = &"heal"
## A fall's cost (hub rework HR-H2, `take_fall`), and a pull's mark on who moved a body last (`pull`).
const KIND_FALL: StringName = &"fall"
const KIND_PULL: StringName = &"pull"
## The floor's strike (live water: `floor_strike_requested`, the floor's first slice).
const KIND_FLOOR: StringName = &"floor"
## The kinds of damage that are no foe's attack, for a body that counts hits (`Health.per_hit`).
const NOT_HITS: Array[StringName] = [KIND_STATUS, KIND_FLOOR, KIND_FALL, KIND_PULL]

## What "downed by your own ..." calls a hit when its spell has no name of its own.
const KIND_NAMES: Dictionary = {
	KIND_SHOT: "Shot",
	KIND_RAY: "Beam",
	KIND_SWING: "Swing",
	KIND_CUT: "Cut",
	KIND_BURST: "Blast",
	KIND_REACTION: "Reaction",
	KIND_STATUS: "Burn",
	KIND_FALL: "fall",
	KIND_PULL: "Pull",
	KIND_FLOOR: "Floor",
}

## How many rows there are: one per actor id.
const ACTORS: int = ActorsScript.ACTORS
## Seats: `home_actor_of` finds a wizard by its home seat.
const PLAYER_SLOTS: int = ActorsScript.SEATS
## A barrier given for less than this many seconds lasts this long (a dash is shorter).
const SHIELD_MIN_TIME: float = 0.5
## How long the barrier a world's start gives a wizard lasts (meta progression MP14, the perk Warded
## Start: its charges, `start_barrier`, are taken by hits; this only ends one never hit).
const START_BARRIER_SECONDS: float = 600.0
## An actor knocked at least this fast into a wall (one step ahead of it) takes the slam of a
## heavy hit, once.
const SLAM_MIN_SPEED: float = 60.0
const SLAM_REACH: float = 2.0
## Seconds an actor is safe from contact damage after one contact hit.
const CONTACT_COOLDOWN: float = 1.0
## Up to this many actors that contact can hurt are checked against every toucher directly;
## more (a crowd of two teams that both touch) are found with the projectile manager's grid.
const CONTACT_DIRECT: int = 16
## How fast knockback speed falls, in pixels per second per second.
const KNOCKBACK_DECAY: float = EventsScript.PUSH_FADE
## Chill stacks that freeze, how long the freeze lasts, and the largest share of speed
## chill can take away.
const CHILL_STACKS_TO_FREEZE: int = 3
const FREEZE_TIME: float = 1.0
const CHILL_SLOW_MAX: float = 0.9
## A gusted actor's spell hit arms a slam of this share of the hit's damage (at least 1), unless
## the hit is heavy and arms its own: knocked into a wall, it takes it (`_check_slam`).
const GUST_SLAM_SHARE: float = 0.5
## A spell hit on a hexed actor pulls it toward the hit point with this share of the push it
## would have had away from it.
const HEX_PULL_SHARE: float = 0.5
## A charged (static) actor that is hit discharges to one random actor within this many pixels of
## it, once: the discharge is plain damage, so it sets off nothing else.
const STATIC_RANGE: float = 96.0
## The statuses a reaction can start from, in the order they are looked at: a hit reacts with the
## first the target has that has a row for the hit's element (a frozen target counts as chilled).
## The one list of that order (`_status_bits`).
const REACTING_STATUSES: Array[StringName] = [BURN, CHILL, GUST, HEX, STATIC, SOAK]
## `_hit`'s `team` when its caller has not read the row's team (it reads it then).
const TEAM_UNREAD: int = -2
## A consume reaction does this many times its damage to a frozen actor.
const FROZEN_BONUS: int = 2
## An actor reacts at most once per this many seconds; a hit inside the wait does its own
## status instead. Keeps fast spells from setting the same reaction off on every hit.
const REACTION_WAIT: float = 0.5
## No bodies (`_outbreak_to` with no outbreak).
const NOBODY: Array[Node2D] = []

## What a row holds: nothing, a kit Actor (health in its Health), or a plain body (health in the
## row).
const BODY_NONE: int = 0
const BODY_ACTOR: int = 1
const BODY_PLAIN: int = 3
## Where a body without the kit keeps its actor id, looked at in this order.
const OWN_ID_PROPERTIES: Array[StringName] = [&"actor_id", &"caster"]

## Not state: services, caches and scratch, set up again (core/sim/README.md); `_node_id` and
## `_row_by_node`, a lookup from a body's node to its row (by instance id, equality only: a row is
## its actor id, and the row's identity is its actor's key, N5).
const DERIVED: Array[StringName] = [&"told_crush", &"_floor_hits", &"_floor_striking", &"events", &"projectiles", &"registry", &"spells", &"actors", &"_due_node", &"_slam_due_node", &"_touch_node", &"_auto_table", &"_found_registry", &"_services_found", &"_node_id", &"_row_by_node", &"_reacting_at", &"view", &"_wards", &"_dormancy_seen"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_nodes"]

## The seconds the hit being told (`Actor.damaged`) presses its body flat (`_crush_of`), for its look; 0 between hits.
var told_crush: float = 0.0
## The session's settings a new run keeps (`begin_run`): the reaction table.
const RUN_KEEPS: Array[StringName] = [&"reactions"]

## The event bus, the projectile manager and the registry. Only tests set these, before
## adding the node; otherwise the "Events", "Projectiles" and "Registry" autoloads are used.
var events: EventsScript = null
var projectiles: ProjectileManagerScript = null
var registry: RegistryScript = null
## The spell runtime, which tells what a spell's shot does (`hit_profile`). Same rule.
var spells: SpellsScript = null
## The floor's hits by element (`_on_floor_strike_requested`), made once each: a cache.
var _floor_hits: Dictionary = {}
## True while the floor's strike is dealt (scratch within it): its reactions' kills are its lighter's.
var _floor_striking: bool = false
## The reaction table. Tests may set another one; null means REACTIONS.
var reactions: ReactionTable = null
## Hit-stop, the game's rule (online-ready N4): which moments hold which bodies, and the game-wide
## stop. State (its step count and its reactions' repeat clocks); its services are Combat's
## (`_bind_hit_stop`).
var hit_stop: HitStop = HitStop.new()
## The stagger meter of every body (`stagger.gd`; the owner's decision of 2026-12-07): its one owner.
## Combat tells it what fills a meter (a hit's damage, a shove, a freeze) and steps it with the
## statuses; it breaks a winding cast at its mark and dazes a body that dazes when it is full.
var stagger: CombatStagger = CombatStagger.new()
## The bodies the Reel card draws in to its casters (`reels.gd`).
var reels: CombatReels = CombatReels.new()
## The actor table. Null uses the projectile manager's, else the `Actors` autoload, else one
## of Combat's own (a scene with neither).
var actors: ActorsScript = null

# The rows, by actor id. `_live` lists the ids in use (order not kept), the first `_in_play` of them
# the rows in play and the rest dormant (`_follow_dormancy`), `_live_at` where each is in it,
# `_row_by_node` the id of each registered node (by instance id).
var _body: PackedByteArray = PackedByteArray()
var _owned: PackedByteArray = PackedByteArray()
var _nodes: Array[Node2D] = []
var _node_id: PackedInt64Array = PackedInt64Array()
var _row_by_node: Dictionary[int, int] = {}
var _live: PackedInt32Array = PackedInt32Array()
var _live_at: PackedInt32Array = PackedInt32Array()
## How many of `_live`, from its start, are rows in play: every loop of a step or a frame over the
## rows walks these alone; a dormant body's row (its piece not laid: `Actors.is_dormant`) is kept as it
## is, after them, and is no projectile target (dormant pieces, gameplay/flow/README.md).
var _in_play: int = 0
## The actor table's dormancy count (`Actors.dormancy_changes`) the rows last followed (-1: follow
## at the next step).
var _dormancy_seen: int = -1
# The row of the actor whose home controller has each seat (a wizard body), or NONE.
var _seat_row: PackedInt32Array = PackedInt32Array()

# The body: health (plain bodies only), its most, the damage of its touch, its hurt shape
# (`HitShape`: a box `_hurt_half` either way of its centre, rounded by `_hurt_radius`; a circle has
# no box), its push, and seconds before contact may hurt it again.
var _health: PackedFloat64Array = PackedFloat64Array()
var _max_health: PackedFloat64Array = PackedFloat64Array()
var _contact_damage: PackedInt32Array = PackedInt32Array()
var _hurt_radius: PackedFloat32Array = PackedFloat32Array()
var _hurt_half: PackedVector2Array = PackedVector2Array()
var _hurt_offset: PackedVector2Array = PackedVector2Array()
var _knock: PackedVector2Array = PackedVector2Array()
## The step (`_steps`) each row was last pulled in (`pull`), so a body newly caught plays PULL_CUE.
var _pulled_at: PackedInt32Array = PackedInt32Array()
## How hard (pixels per second, before the body's mass) the pull that holds each row this step pulls
## it, while `_pulled_at` is this step: the next pull in the same step takes it only if stronger
## (`_take_pull`).
var _pull_force: PackedFloat32Array = PackedFloat32Array()
## Steps taken (`step`).
var _steps: int = 0
var _contact_left: PackedFloat32Array = PackedFloat32Array()
## AIR_JUMP while the row's body is in the air (a jump, `Actor.is_airborne`; `reach_changed`): out of reach.
## No hit hurts or marks it, nothing touches it and it touches nothing; shots fly past (its target
## is removed, so a healing shot or blast finds it no more than a hurting one). What was on it stays
## and goes on: its statuses run (a burn ticks, a chill slows its jump: the Mover), its barrier and
## its push; and what it takes itself still lands (a potion's heal, `health_gift_requested`).
## AIR_GONE while it is faded out (`FadeAway`, graveyard GY13): out of reach the same way, and what was on
## it stands still, its clocks and its burn, until it is back; so while it arrives somewhere (`arrives`).
const AIR_JUMP: int = 1
const AIR_GONE: int = 2
var _air: PackedByteArray = PackedByteArray()
## Each actor's wards (run loop RL7b, `RelicBase.ward_bits`: a bit an element it takes no damage of),
## by actor id. Not state (DERIVED): worked out from the relics it wears (its relic slots), which are the state; told by its
## Inventory (`relics_changed`), asked again as a body is registered and after a snapshot
## (`relics_asked`), and 0 once its row is freed.
var _wards: PackedInt32Array = PackedInt32Array()

# Statuses, STATUS_COUNT a row (`row * STATUS_COUNT + ST_*`): seconds left (0: off) and power
# (burn's damage a second, chill's share of speed taken, the percent more a gust shoves, a hex
# adds, a static charge discharges; freeze has none).
var _status_left: PackedFloat32Array = PackedFloat32Array()
var _status_power: PackedFloat32Array = PackedFloat32Array()
# Burn's own: the fraction of a point not yet dealt, and who set it. Chill's: its stacks.
var _burn_carry: PackedFloat32Array = PackedFloat32Array()
var _burn_by: PackedInt32Array = PackedInt32Array()
## Who put each row's static charge on (run loop RL7c): its discharge passes through what that
## caster's spells pass through (`_discharge`).
var _static_by: PackedInt32Array = PackedInt32Array()
## The discharges that looked for a body to jump to so far: names each one's roll (`_discharge_target`).
var _discharge_rolls: int = 0
var _chill_stacks: PackedInt32Array = PackedInt32Array()
## REACTING_STATUSES as ST_* (`_status_bits`). Not state: made from the constants.
var _reacting_at: PackedInt32Array = _reacting_indices()
# Seconds until the actor may react again.
var _react_wait: PackedFloat32Array = PackedFloat32Array()
# The barrier: blocked hits left, seconds left and the card's tag; and, for a barrier a Barrier
# card's hit gave (`give_barrier`), that spell's tag, whose hits it lets through (0 for an own
# shield's, which blocks every hit and sets off `on block`).
var _shield: PackedInt32Array = PackedInt32Array()
var _shield_left: PackedFloat32Array = PackedFloat32Array()
var _shield_tag: PackedInt32Array = PackedInt32Array()
var _shield_spares: PackedInt32Array = PackedInt32Array()
# Plow's carries (boss plan OB11): the pin waiting for a wall, who dealt it, the spell's tag, the
# push the carry's end shoves with, and the body that carries it (its row; NONE for a shot or none).
var _pin: PackedInt32Array = PackedInt32Array()
var _pin_by: PackedInt32Array = PackedInt32Array()
var _pin_tag: PackedInt32Array = PackedInt32Array()
var _pin_push: PackedFloat32Array = PackedFloat32Array()
var _carried_by: PackedInt32Array = PackedInt32Array()
# Heavy hits armed: the slam damage waiting for a wall, who dealt it and the spell's tag.
var _slam: PackedInt32Array = PackedInt32Array()
var _slam_by: PackedInt32Array = PackedInt32Array()
var _slam_tag: PackedInt32Array = PackedInt32Array()
# Who hurt the actor last, for "downed by ...": the actor (or NO_PLAYER), the hit kind and the
# spell's name.
var _last_by: PackedInt32Array = PackedInt32Array()
var _last_kind: Array[StringName] = []
var _last_name: PackedStringArray = PackedStringArray()

## The share of a wizard's most health a fall costs in the room it is in (hub rework HR-H2: set as a
## room is entered, `room_entered`; 0 where the room's falls are free, `RoomBase.falls_free`).
var fall_cost: float = HoleRules.FALL_COST
## The barrier charges each seat's wizard is given as a world of the run begins (the run stat
## `start_barrier`, the meta's and the run's own changes, `run_stats_ruled`: meta progression MP14, the
## perk Warded Start; 0 in the hub), and the seats still to be given them in this world (a bit each, as
## each seat's wizard stands).
var _start_barrier: int = 0
var _barrier_due: int = 0

## True while a discharge is being dealt, so nothing it causes can start another.
var _discharging: bool = false
## True when the last `_hit` set a static charge off (a spell's hit then puts no first status on).
var _discharged: bool = false
## The tag of the spell hit being dealt now (0 for none): `kill_landed`, `reaction_landed` and
## `actor_hurt` carry it. Set around a spell's hit, restored after, so hits inside hits are right.
var _tag: int = 0
## The spell whose hit is being dealt now, its slam's too (0 for none): a barrier its Barrier card
## gave lets it through (`_blocks`). Unlike `_tag` it stays set for the slam a spell's hit armed.
var _hit_spell: int = 0
## The shot that hit (the projectile manager's slot from `projectile_hit`), -1 for none: what the
## hit sets off names it as its `shot`, as `_tag` its tag.
var _slot: int = -1
## How many of a step's shot hits the spell hit being dealt stands for (the projectile manager's
## `impact_count`, merged hits; 1 for any other): its damage and its heal are that many times one's;
## its push, statuses, reactions and everything else the hit sets off (payloads, chains, siphon) one
## hit's.
var _hit_count: int = 1
## The share of one hit in the amount the next `_hit` deals (1 / its merged hits, set by `_strike`
## right before it; 1 for any other): its static discharge is one hit's, as one by one only the
## first hit discharges. Read and put back to 1 at the top of `_hit`, so a hit its events set off
## counts whole.
var _merged_one: float = 1.0

# Burn damage due this step, sent after the status loop (hits can free rows): body, who, points.
var _due_node: Array[Node2D] = []
var _due_by: PackedInt32Array = PackedInt32Array()
var _due_amount: PackedInt32Array = PackedInt32Array()
# Hammers due this step, the same way.
var _slam_due_node: Array[Node2D] = []
var _slam_due_by: PackedInt32Array = PackedInt32Array()
var _slam_due_amount: PackedInt32Array = PackedInt32Array()
var _slam_due_tag: PackedInt32Array = PackedInt32Array()
# Contact hits due this step: the body touched, who touched it, damage.
var _touch_node: Array[Node2D] = []
var _touch_by: PackedInt32Array = PackedInt32Array()
var _touch_amount: PackedInt32Array = PackedInt32Array()
# The actors contact may hurt this step and their teams; the teams that touch, as bits.
var _victims: PackedInt32Array = PackedInt32Array()
var _victim_team: PackedInt32Array = PackedInt32Array()
## Where each victim's hurt circle is this step (the direct check, `_touch`).
var _victim_at: PackedVector2Array = PackedVector2Array()
## The actor table's teams (`Actors.teams`, taken in `step`; its own array, always current):
## what `_team` answers for each row, without a call.
var _teams: PackedInt32Array = PackedInt32Array()
var _toucher_teams: int = 0
# Scratch lists for grid queries, one per nesting depth (a hit set off by another hit's burst
# gets its own), so nothing is allocated once the deepest nesting was seen.
var _pool: Array = []
var _pool_depth: int = 0

## The `Actors` autoload once found, or Combat's own table when there is none.
var _auto_table: ActorsScript = null
## The Registry autoload, found as Combat is set up (`find_services`).
var _found_registry: RegistryScript = null
## True once `find_services` ran.
var _services_found: bool = false
## What the views read of Combat (perf plan T4-10f, gameplay/combat/combat_view.gd): the drawn
## frame asks it the statuses and the health, never Combat. Attached (today) it asks Combat;
## detached (`detach_view`) it holds a copy, filled at each tick's end (`hand_view`).
var view: CombatView = null


func _init() -> void:
	_body.resize(ACTORS)
	_owned.resize(ACTORS)
	_nodes.resize(ACTORS)
	_node_id.resize(ACTORS)
	_live_at.resize(ACTORS)
	_live_at.fill(-1)
	_seat_row.resize(PLAYER_SLOTS)
	_seat_row.fill(ActorsScript.NONE)
	view = CombatView.new(self)
	# (Packed arrays are values: each is resized by name.)
	_health.resize(ACTORS)
	_max_health.resize(ACTORS)
	_contact_damage.resize(ACTORS)
	_burn_by.resize(ACTORS)
	_static_by.resize(ACTORS)
	_static_by.fill(EventsScript.NO_PLAYER)
	_chill_stacks.resize(ACTORS)
	_shield.resize(ACTORS)
	_shield_tag.resize(ACTORS)
	_shield_spares.resize(ACTORS)
	_slam.resize(ACTORS)
	_slam_by.resize(ACTORS)
	_slam_tag.resize(ACTORS)
	_pin.resize(ACTORS)
	_pin_by.resize(ACTORS)
	_pin_by.fill(EventsScript.NO_PLAYER)
	_pin_tag.resize(ACTORS)
	_pin_push.resize(ACTORS)
	_carried_by.resize(ACTORS)
	_carried_by.fill(ActorsScript.NONE)
	_last_by.resize(ACTORS)
	_last_by.fill(EventsScript.NO_PLAYER)
	_hurt_radius.resize(ACTORS)
	_hurt_half.resize(ACTORS)
	_contact_left.resize(ACTORS)
	_air.resize(ACTORS)
	_wards.resize(ACTORS)
	_status_left.resize(ACTORS * STATUS_COUNT)
	_status_power.resize(ACTORS * STATUS_COUNT)
	_burn_carry.resize(ACTORS)
	_react_wait.resize(ACTORS)
	_shield_left.resize(ACTORS)
	_hurt_offset.resize(ACTORS)
	_knock.resize(ACTORS)
	_pulled_at.resize(ACTORS)
	_pulled_at.fill(-(1 << 30))
	_pull_force.resize(ACTORS)
	_last_kind.resize(ACTORS)
	_last_name.resize(ACTORS)


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	SimArea.join(self, &"Combat").steps(&"Combat", step).renewed_by(begin_run).hands_views(hand_view).hands_laid(hand_view).hands_back(hand_back_view, trade_view).detaches_views(detach_view)
	setup()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Give back the ids Combat opened.
		var table: ActorsScript = _table()
		for n in _live.size():
			var row: int = _live[n]
			if _owned[row] != 0 and table != null and table.is_open(row):
				table.close(row)


## Find what is not set yet and listen to the events. `_ready` calls it; a scene that builds
## combat outside the tree (a test, the clip recorder) calls it after setting the fields.
func setup() -> void:
	# Absolute paths only work inside the tree (tests build combat outside it).
	var in_tree: bool = is_inside_tree()
	if events == null and in_tree:
		events = EventBus.of(self)
		if events == null:
			push_warning("Combat: the Events autoload is missing, so combat hears and sends nothing.")
	if projectiles == null and in_tree:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectileManagerScript
	if registry == null and in_tree:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if spells == null and in_tree:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	if reactions == null:
		reactions = REACTIONS
	find_services()
	_bind_hit_stop()
	if events == null:
		return
	if not events.projectile_hit.is_connected(_on_projectile_hit):
		events.projectile_hit.connect(_on_projectile_hit)
	if projectiles != null:
		# Every hit the manager sends is a row of its hit table, applied here after its listeners.
		projectiles.hit_table.applier = apply_hit_row
	if not events.player_downed.is_connected(_on_player_downed):
		events.player_downed.connect(_on_player_downed)
	if not events.player_revived.is_connected(_on_player_revived):
		events.player_revived.connect(_on_player_revived)
	if not events.wizard_shield_requested.is_connected(_on_wizard_shield_requested):
		events.wizard_shield_requested.connect(_on_wizard_shield_requested)
	if not events.pull_requested.is_connected(_on_pull_requested):
		events.pull_requested.connect(_on_pull_requested)
	if not events.well_pulled.is_connected(_on_well_pulled):
		events.well_pulled.connect(_on_well_pulled)
	if not events.status_requested.is_connected(_on_status_requested):
		events.status_requested.connect(_on_status_requested)
	if not events.body_washed.is_connected(_on_body_washed):
		events.body_washed.connect(_on_body_washed)
	if not events.floor_strike_requested.is_connected(_on_floor_strike_requested):
		events.floor_strike_requested.connect(_on_floor_strike_requested)
	if not events.carry_ended.is_connected(_on_carry_ended):
		events.carry_ended.connect(_on_carry_ended)
	if not events.reel_requested.is_connected(_on_reel_requested):
		events.reel_requested.connect(_on_reel_requested)
	if not events.crumble_requested.is_connected(_on_crumble_requested):
		events.crumble_requested.connect(_on_crumble_requested)
	if not events.burst_paid.is_connected(_on_burst_paid):
		events.burst_paid.connect(_on_burst_paid)
	if not events.health_gift_requested.is_connected(_on_health_gift_requested):
		events.health_gift_requested.connect(_on_health_gift_requested)
	if not events.room_entered.is_connected(_on_room_entered):
		events.room_entered.connect(_on_room_entered)
	if not events.run_stats_ruled.is_connected(_on_run_stats_ruled):
		events.run_stats_ruled.connect(_on_run_stats_ruled)
		events.run_checkpoint_asked.connect(_on_run_checkpoint_asked)
		events.run_checkpoint_given.connect(_on_run_checkpoint_given)
		events.run_checkpoint_tried.connect(_on_run_checkpoint_tried)
	# The moments of other areas that hold bodies (online-ready N4, `hit_stop.gd`).
	if not events.shot_blocked.is_connected(_on_shot_blocked):
		events.shot_blocked.connect(_on_shot_blocked)
	if not events.carrier_ended.is_connected(_on_carrier_ended):
		events.carrier_ended.connect(_on_carrier_ended)
	if not events.cue_shown.is_connected(_on_cue_shown):
		events.cue_shown.connect(_on_cue_shown)
	if not events.projectile_impact.is_connected(_on_projectile_impact):
		events.projectile_impact.connect(_on_projectile_impact)
	if not events.hit_room_asked.is_connected(_on_hit_room_asked):
		events.hit_room_asked.connect(_on_hit_room_asked)
	if not events.hit_damage_asked.is_connected(_on_hit_damage_asked):
		events.hit_damage_asked.connect(_on_hit_damage_asked)
	if not events.relics_changed.is_connected(_on_relics_changed):
		events.relics_changed.connect(_on_relics_changed)


## What `target` can still take from hits, for the projectile manager's merged hits
## (`hit_room_asked`, hit batch A2): its health, its hex and its barrier (charges and the spell it
## spares), whatever spell hits it; a spell's damage a hit is `_on_hit_damage_asked`'s. A reaction's
## extra damage is not foreseen, so a body may still take a shot or two after it dies. A body it
## cannot hurt, or whose health no hit takes (invincible), leaves the room unknown: every shot hits
## as it comes.
##
## The body is looked up once and each of its facts read once (perf plan H4a: 27 asks a tick at the
## web's caps); the answer is `_can_hurt`'s, then `health_of`'s, as before.
func _on_hit_room_asked(target: Node, room: HitRoom) -> void:
	if room == null or target == null or not is_instance_valid(target) or spells == null:
		return
	var row: int = _row_of_node(target)
	# A warded body (RL7b) takes less than a spell's damage, which the pass cannot foresee: unknown.
	# So is one in a daze that takes more.
	if row == ActorsScript.NONE or _wards[row] != 0 or stagger.takes(row) != 1.0:
		return
	var health: float = _health[row]
	if _body[row] == BODY_ACTOR:
		var kit: Actor = _nodes[row] as Actor
		var life: Health = kit.health
		# A body that cannot be hurt now (down, dying, depleted, protected), or whose health no hit
		# takes (an invincible prop: the fountain, the hub's stones; or none at all), is never killed
		# by the pass, whatever its health says.
		if kit.is_down() or kit.is_dying() or _air[row] != 0 or life == null or life.is_depleted() or life.is_protected() or life.invincible:
			return
		health = life.health
		# What it resists is not foreseen either (the room is any spell's): the room of the least any
		# hit does, so no shot flies on past a body that still stands.
		if kit.stats != null and kit.stats.has_elements():
			health /= kit.stats.least_times()
	elif health <= 0.0:
		return
	room.known = true
	room.health = health
	var at: int = row * STATUS_COUNT
	if _status_left[at + ST_HEX] > 0.0:
		room.hexed = true
		room.hex = _status_power[at + ST_HEX]
	# Its barrier's charges, each a hit it takes whole, and the spell they let through (`_blocks`).
	if _shield[row] > 0 and _shield_left[row] > 0.0:
		room.charges = _shield[row]
		room.spares = _shield_spares[row]


## One hit's damage of the spell `tag` (shot `shot`, for a shot with a hit profile of its own) before
## the body's hex, as `_strike` deals it before reactions, for the manager's merged hits
## (`hit_damage_asked`, hit batch A2): 0 for a heal or a spell with no profile.
func _on_hit_damage_asked(tag: int, shot: int, answer: HitDamage) -> void:
	if answer == null or spells == null:
		return
	var profile: HitProfile = spells.hit_profile(tag, shot)
	if profile == null or profile.heal > 0:
		return
	answer.damage = profile.damage * _power_of(tag, profile.own_harm)


## A blade's block (`Carrier.parries`; the projectile manager's `impact_carrier` while it is sent, no shot of its own)
## is a parry: its stop.
func _on_shot_blocked(caster: int, _position: Vector2, _tag: int, shot: int) -> void:
	if shot < 0 and projectiles != null and Carriers.of(projectiles.impact_carrier).parries():
		hit_stop.parried(caster)


## A shot struck (the projectile manager's `impact_carrier_card` while it is sent names its card).
func _on_projectile_impact(caster: int, _target: Node, _position: Vector2, _direction: Vector2) -> void:
	if projectiles != null:
		hit_stop.impact(caster, projectiles.impact_carrier_card)


func _on_carrier_ended(caster: int, carrier_card: StringName, _at: Vector2, _direction: Vector2, _size: float, _tint: Color, _look: int) -> void:
	hit_stop.carrier_ended(caster, carrier_card)


func _on_cue_shown(caster: int, cue: StringName, _at: Vector2, _direction: Vector2, _size: float, _tint: Color, _look: int) -> void:
	hit_stop.cue(cue, caster)


## A run starts (`Tick.begin_run`, online-ready N3b): any body still registered leaves, and Combat
## is a fresh one's state (core/sim/sim_fresh.gd): its step count, rows, pools and scratch, with
## the session's reaction table (RUN_KEEPS).
func begin_run() -> void:
	for row in _nodes.size():
		var node: Variant = _nodes[row]
		if node != null and is_instance_valid(node):
			unregister_actor(node)
	# Its caches by node (DERIVED) went with the rows.
	SimFresh.renew(self)
	hand_view()


## The views' copy holds Combat as it is now (perf plan T4-10f): the Tick calls it at each tick's
## end, after the steps and before the views hear what the tick told (`SimArea.hands_views`), and
## Combat where its rows change outside a tick's steps (a run's start, a snapshot restored).
## Nothing while the view is attached: it asks Combat.
func hand_view() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"Combat.hand_view"))
	if view.detached:
		view.copy_from(self)


## The back view filled (perf plan T4-11l: the Tick's threaded mode, on the tick's thread at its steps'
## end, `SimArea.hands_back`), and put in front at the close (`trade_view`).
func hand_back_view() -> void:
	view.copy_back(self)


func trade_view() -> void:
	view.trade(self)


## The views read a copy of Combat's rows from now on (`CombatView.detach`), filled by `hand_view`:
## for a tick on a thread of its own (perf plan T4-11). Nothing in the game detaches yet.
func detach_view() -> void:
	view.detach()


# --- Bodies ------------------------------------------------------------------

## Make `actor` something that can be hurt (the kit's Hurtbox calls it): its hurt shape
## (`radius` at `offset` from the feet; with a `half`, a box that far either way, `HitShape`) is a
## projectile target every spell can hit, and its touch
## does `contact_damage` to other teams. `health` is used only by a body without the kit (a kit
## Actor's is its Health). Returns the actor id its row is kept under (see the top), or
## Actors.NONE when it could not be registered. Registering again resets its numbers.
func register_actor(actor: Node2D, health: float = 1.0, radius: float = 8.0, contact_damage: int = 0, offset: Vector2 = Vector2.ZERO, half: Vector2 = Vector2.ZERO) -> int:
	var body: int = BODY_ACTOR if actor is Actor else BODY_PLAIN
	return _register(actor, body, maxf(health, Health.EMPTY), radius, half, contact_damage, offset, ActorsScript.NONE, ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY, ActorsScript.NONE)


## The body `actor` left the floor or came back to it (`Actor.air_changed`; a jump): in the air it is
## out of reach (`_air`), its target gone so shots, strikes, pulls and homing pass it by; back on the
## floor it is a target again. Its row, and what is on it, stays.
func reach_changed(actor: Node2D) -> void:
	var row: int = _row_of_node(actor)
	var kit: Actor = actor as Actor
	if row == ActorsScript.NONE or kit == null:
		return
	var now: int = _reach_of(kit)
	if now == _air[row]:
		return
	var was: int = _air[row]
	_air[row] = now
	if (now != 0) == (was != 0):
		return
	if now != 0:
		_drop_reel(row)
		if projectiles != null:
			projectiles.remove_target(actor)
	else:
		_add_target(row)


## The body `actor` is somewhere new and spawns in there (`Actor.spawn`: a wizard through a chamber's door,
## a teleport on the map). What its foes did to it stays behind: its statuses, push and stagger are off.
## **Its barrier comes with it**, and its row is out of reach (`reach_changed`) until it stands. Nothing
## for a body not registered (one that spawns in for the first time).
func arrives(actor: Node2D) -> void:
	var row: int = _row_of_node(actor)
	if row == ActorsScript.NONE:
		return
	_clear_marks(row)
	_forget_hits(row)
	reach_changed(actor)


## Whether `kit` is out of reach now, as `_air` keeps it: AIR_JUMP in the air, AIR_GONE faded out or
## spawning in.
static func _reach_of(kit: Actor) -> int:
	if kit.is_gone() or kit.is_spawning():
		return AIR_GONE
	return AIR_JUMP if kit.is_airborne() else 0


## The body `actor` can be hit elsewhere from now on (`Hurtbox.lie`, `Hurtbox.stand`): `offset` from its feet, a circle of
## `radius` or a box `half` either way, on the target layer it asks for (`_target_layer_of`). What is on it stays.
func reshape(actor: Node2D, radius: float, offset: Vector2, half: Vector2) -> void:
	var row: int = _row_of_node(actor)
	if row == ActorsScript.NONE:
		return
	_hurt_radius[row] = radius
	_hurt_half[row] = half.max(Vector2.ZERO)
	_hurt_offset[row] = offset
	_add_target(row)


## Forget `actor` (an id or its node) without killing it (no event).
func unregister_actor(actor: Variant) -> void:
	var row: int = _row_of(actor)
	if row != ActorsScript.NONE:
		_free_row(row)


## The actor id the body `node` is kept under, or Actors.NONE when it is not registered.
func actor_of(node: Node) -> int:
	return _row_of(node)


## True while `actor` (an id or its node) is registered.
func is_registered(actor: Variant) -> bool:
	return _row_of(actor) != ActorsScript.NONE


## How many bodies are registered.
func actor_count() -> int:
	return _live.size()


## Health left of `actor` (parts of a point too), or -1 if it is not registered (or dead).
func health_of(actor: Variant) -> float:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return -1.0
	match _body[row]:
		BODY_ACTOR:
			var kit: Actor = _nodes[row] as Actor
			return kit.health_hit().health if kit.health_hit() != null else -1.0
	return _health[row]


## The push on `actor` now (zero when none). It is not faded by reading it.
func knockback_of(actor: Variant) -> Vector2:
	var row: int = _row_of(actor)
	return _knock[row] if row != ActorsScript.NONE else Vector2.ZERO


## How hard the push on `actor` now was made, whatever it weighs (px a second; 0 when none).
func push_on(actor: Variant) -> float:
	var row: int = _row_of(actor)
	return _knock[row].length() * _mass(row) if row != ActorsScript.NONE else 0.0


## For whoever moves the body `actor` (its node: the one call a body makes about itself every
## step, with `pace`): the push (pixels per second) to add to its movement this step. Call it
## once per physics step; it then fades the stored push by `KNOCKBACK_DECAY * delta`. Zero when
## there is none.
func consume_knockback(actor: Node2D, delta: float) -> Vector2:
	return _consume_knockback(_row_of_node(actor), delta)


## For whoever moves the body `actor` (its node): the share of its walking pace it keeps. 1.0
## free, less chilled, 0.0 frozen or dazed (a full stagger meter, `CombatStagger`). It scales walking and an enemy's attack timers, not its
## knockback. By id: `pace_of`.
func pace(actor: Node2D) -> float:
	return _pace(_row_of_node(actor))


## `pace` for `actor` given as an id or a node.
func pace_of(actor: Variant) -> float:
	return _pace(_row_of(actor))


## `pace` and `consume_knockback` for a body asking about itself with its own actor `id` (a kit
## Actor's row is its id): the cheap way for an actor's own step, which asks every physics step
## (no node lookup; performance pass, 2026-10-28). The same answer as by node: a body kept under
## another row (or none) is looked up by node.
func own_pace(actor: Node2D, id: int) -> float:
	if id < 0 or id >= ACTORS or _nodes[id] != actor or _body[id] == BODY_NONE:
		return _pace(_row_of_node(actor))
	# `_pace`, written out: this runs for every actor every step.
	var at: int = id * STATUS_COUNT
	if _status_left[at + ST_FREEZE] > 0.0 or stagger.is_dazed(id):
		return 0.0
	if _status_left[at + ST_CHILL] > 0.0:
		return 1.0 - _status_power[at + ST_CHILL]
	return 1.0


func own_knockback(actor: Node2D, id: int, delta: float) -> Vector2:
	if id < 0 or id >= ACTORS or _nodes[id] != actor or _body[id] == BODY_NONE:
		return _consume_knockback(_row_of_node(actor), delta)
	# `_consume_knockback`, written out: this runs for every actor every step.
	var push: Vector2 = _knock[id]
	if push != Vector2.ZERO:
		_knock[id] = push.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	return push


## True while the body `actor` (its node), asking about itself with its own actor `id`, is dazed by a
## full stagger meter (`CombatStagger`): it acts no more (the actor kit drops its driver's intent).
func own_dazed(actor: Node2D, id: int) -> bool:
	if id < 0 or id >= ACTORS or _nodes[id] != actor or _body[id] == BODY_NONE:
		var row: int = _row_of_node(actor)
		return row != ActorsScript.NONE and stagger.is_dazed(row)
	return stagger.is_dazed(id)


## The body `actor` (an id or its node) is dazed for `seconds`, each hit taking `takes` times its damage
## meanwhile (`CombatStagger.daze`; a phase's daze, `EnemyPhase.daze_seconds`). False for a body with no row.
func daze(actor: Variant, seconds: float, takes: float = 1.0) -> bool:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return false
	stagger.daze(row, seconds, takes)
	return true


## `actor` (an id or its node) is open for `seconds` from now on, each hit on it taking `takes` times its damage
## (`CombatStagger.open_guard`, `AttackOpening`); 0: no longer.
func open_guard(actor: Variant, seconds: float, takes: float = 1.0) -> void:
	var row: int = _row_of(actor)
	if row != ActorsScript.NONE:
		stagger.open_guard(row, seconds, takes)


## Seconds `actor` (an id or its node) is still open for (0: it is not).
func open_left(actor: Variant) -> float:
	var row: int = _row_of(actor)
	return stagger.open_left(row) if row != ActorsScript.NONE else 0.0


## Any daze of the body `actor` (an id or its node) ends now and its stagger meter empties (`EnemyPhase.ends_daze`).
func undaze(actor: Variant) -> void:
	var row: int = _row_of(actor)
	if row != ActorsScript.NONE:
		stagger.empty(row)


## What fills the stagger meter of `actor` (an id or its node) counts `rate` times from now on (1: as it is; a
## body whose front is shut, `FrontGuard.shut_stagger`), until it says otherwise or is registered again.
func set_stagger_rate(actor: Variant, rate: float) -> void:
	var row: int = _row_of(actor)
	if row != ActorsScript.NONE:
		stagger.set_rate(row, rate)


## The touch of `actor` (an id or its node) hurts `damage` from now on (0: nobody; a sheep's, `Polymorph`),
## until it says otherwise or is registered again.
func set_contact(actor: Variant, damage: int) -> void:
	var row: int = _row_of(actor)
	if row != ActorsScript.NONE:
		_contact_damage[row] = damage


## `own_dazed` for `actor` given as an id or a node: seconds of its daze left (0: none).
func dazed_left(actor: Variant) -> float:
	var row: int = _row_of(actor)
	return stagger.dazed_left(row) if row != ActorsScript.NONE else 0.0


## The stagger meter of `actor` (an id or its node) as [its whole's share full, the share where the
## next wind-up breaks], (0, 1) for none.
func stagger_of(actor: Variant) -> Vector2:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return Vector2(0.0, 1.0)
	return Vector2(stagger.share_of(row), stagger.mark_share_of(row))


func _pace(row: int) -> float:
	if row == ActorsScript.NONE:
		return 1.0
	var at: int = row * STATUS_COUNT
	if _status_left[at + ST_FREEZE] > 0.0 or stagger.is_dazed(row):
		return 0.0
	if _status_left[at + ST_CHILL] > 0.0:
		return 1.0 - _status_power[at + ST_CHILL]
	return 1.0


func _consume_knockback(row: int, delta: float) -> Vector2:
	if row == ActorsScript.NONE:
		return Vector2.ZERO
	var push: Vector2 = _knock[row]
	if push != Vector2.ZERO:
		_knock[row] = push.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	return push


# --- Statuses ----------------------------------------------------------------

## Put `status_id` (burn, chill, gust, hex or static) on `actor` (an id or its node) for
## `duration` seconds. `strength` is burn damage per second, the percent of speed chill takes,
## the percent more a gust shoves, the percent of extra damage a hex adds, or the
## percent of a hit a static charge discharges. `caster` is credited with burn damage. A second
## application refreshes the time and keeps the stronger number (a status that ran out keeps none:
## put on again it has its new one); the third chill in a row
## freezes (`freeze`, FREEZE_TIME seconds) and clears the chill, and a frozen actor takes no
## chill. The body's resist (its `Stats`, boss plan OB7) shortens the time, a freeze's as a chill's
## (1 - share as long; a share of 1 takes none). Sends `status_applied`. Returns false for an
## unknown status, a time of 0 (resisted whole too), an actor that is not registered or is down, or
## a chill on a frozen actor.
func apply_status(caster: int, actor: Variant, status_id: StringName, duration: float, strength: float) -> bool:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return false
	return _apply_status_row(caster, row, status_id, duration, strength)


## `apply_status` on a row already known to hold a body (a spell's hit, which has its row): the
## same, less the lookup of the actor.
func _apply_status_row(caster: int, row: int, status_id: StringName, duration: float, strength: float) -> bool:
	if duration <= 0.0 or not is_instance_valid(_nodes[row]) or _is_down(row) or _air[row] != 0 or _passes(caster, row):
		return false
	var st: int = STATUS_AT.get(status_id, -1)
	if st < 0 or not STATUS_APPLIED[st]:
		push_warning("Combat: unknown status '%s'." % status_id)
		return false
	# The body's resist shortens it (boss plan OB7): a share of 1 never takes it.
	duration *= 1.0 - _resist(row, st)
	if duration <= 0.0:
		return false
	var at: int = row * STATUS_COUNT
	# Soak (water's): a soaked body does not catch fire, and a soak puts a burn out.
	if st == ST_BURN and _status_left[at + ST_SOAK] > 0.0:
		return false
	if st == ST_SOAK:
		_remove_status(row, BURN)
	var power: float = strength / STATUS_STRENGTH_PER_POWER[st]
	var froze: bool = false
	# A fresh status starts from its own strength; one still on keeps the stronger.
	if _status_left[at + st] <= 0.0:
		_status_power[at + st] = 0.0
		if st == ST_BURN:
			_burn_carry[row] = 0.0
	if st == ST_BURN:
		_burn_by[row] = caster
	elif st == ST_STATIC:
		_static_by[row] = caster
	elif st == ST_CHILL:
		# A frozen actor takes no chill; the third in a row freezes it.
		if _status_left[at + ST_FREEZE] > 0.0:
			return false
		power = clampf(power, 0.0, CHILL_SLOW_MAX)
	# Every status: the longer time and the stronger power.
	_status_left[at + st] = maxf(_status_left[at + st], duration)
	_status_power[at + st] = maxf(_status_power[at + st], power)
	if st == ST_CHILL:
		_chill_stacks[row] += 1
		if _chill_stacks[row] >= CHILL_STACKS_TO_FREEZE:
			_status_left[at + ST_CHILL] = 0.0
			_status_power[at + ST_CHILL] = 0.0
			_chill_stacks[row] = 0
			_status_left[at + ST_FREEZE] = FREEZE_TIME * (1.0 - _resist(row, ST_FREEZE))
			froze = _status_left[at + ST_FREEZE] > 0.0
	var node: Node2D = _nodes[row]
	_tell_status(caster, node, status_id)
	if froze:
		_tell_status(caster, node, FREEZE)
		# Being frozen staggers (`CombatStagger.froze`).
		if _same(row, node):
			stagger.rescale(row, _most_health(row))
			stagger.froze(row)
	return true


## `status_id` from `by` was put on `node`: the bus's `status_applied`, and the actor's own
## `Actor.status_gained` for its own listeners (a prop's reactions, props W6), as `damaged` is.
func _tell_status(by: int, node: Node2D, status_id: StringName) -> void:
	if events != null:
		events.status_applied.emit(by, node, status_id)
	if node is Actor and is_instance_valid(node):
		(node as Actor).status_gained.emit(by, status_id)


## Seconds left of `status_id` (burn, chill, freeze, gust, hex, static or soak) on `actor`; 0 when
## it is off or the actor is not registered.
func status_left(actor: Variant, status_id: StringName) -> float:
	var row: int = _row_of(actor)
	var st: int = STATUS_AT.get(status_id, -1)
	if row == ActorsScript.NONE or st < 0:
		return 0.0
	return _status_left[row * STATUS_COUNT + st]


func has_status(actor: Variant, status_id: StringName) -> bool:
	return status_left(actor, status_id) > 0.0


## Chill stacks on `actor` (0 up to CHILL_STACKS_TO_FREEZE - 1; the last one freezes).
func chill_stacks(actor: Variant) -> int:
	var row: int = _row_of(actor)
	return _chill_stacks[row] if row != ActorsScript.NONE else 0


# --- Barriers, pulls, notes --------------------------------------------------

## A barrier on `actor` (an id or its node) from its own shield (a move's, a totem's): `charges`
## more blocked hits for `seconds` (at least SHIELD_MIN_TIME). Charges add up; the longer time is
## kept. It is the card `tag`'s now (its blocks set off that card's `on block`), and it blocks
## every hit. A down actor gets none.
func give_shield(actor: Variant, charges: int, seconds: float, tag: int = 0) -> void:
	var row: int = _row_of(actor)
	if not _add_barrier(row, charges, seconds):
		return
	_shield_tag[row] = tag
	_shield_spares[row] = 0
	_send_barrier(row, Vector2.ZERO)


## A barrier a Barrier card's hit gives `actor` (owner, 2026-11-12): as `give_shield`, but it lets
## the hits of the spell `tag` through (its blast, its slam, its beam's next ticks, its jumps: it
## never stops the spell that gave it) and its blocks set off no `on block`. On a body with a
## barrier already, it adds its charges and time to that one, which stays as it was.
func give_barrier(actor: Variant, charges: int, seconds: float, tag: int) -> void:
	var row: int = _row_of(actor)
	var live: bool = row != ActorsScript.NONE and _shield_left[row] > 0.0 and _shield[row] > 0
	if not _add_barrier(row, charges, seconds):
		return
	if not live:
		_shield_tag[row] = tag
		_shield_spares[row] = tag
	_send_barrier(row, Vector2.ZERO)


## `charges` more blocked hits for at least `seconds` on the row `row`; false when it gets none
## (no row, no charges, down).
func _add_barrier(row: int, charges: int, seconds: float) -> bool:
	if row == ActorsScript.NONE or charges <= 0 or _is_down(row):
		return false
	_shield[row] = (_shield[row] if _shield_left[row] > 0.0 else 0) + charges
	_shield_left[row] = maxf(_shield_left[row], maxf(seconds, SHIELD_MIN_TIME))
	return true


## True when the barrier on `row` stops the hit being dealt now: it is up, and it is not a Barrier
## card's barrier meeting the spell that gave it (`_hit_spell`).
func _blocks(row: int) -> bool:
	if _shield[row] <= 0 or _shield_left[row] <= 0.0:
		return false
	return _shield_spares[row] == 0 or _shield_spares[row] != _hit_spell


## `barrier_changed` for the barrier on `row` as it is now; `way` the way a hit it blocked flew
## (zero for no block).
func _send_barrier(row: int, way: Vector2) -> void:
	if events != null:
		var left: float = _shield_left[row]
		events.barrier_changed.emit(_cast_id(row), _shield[row] if left > 0.0 else 0, left, _shield_tag[row], way, HitShape.outer_radius(_hurt_half[row], _hurt_radius[row]))


## Hits the barrier on `actor` still blocks; 0 when none.
func shield(actor: Variant) -> int:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE or _shield_left[row] <= 0.0:
		return 0
	return _shield[row]


## Pull every actor whose hurt circle is within `radius` of `position` toward it at `strength`
## pixels per second, through the push Combat keeps (whoever moves the actor already adds it).
## With a finite `to`, within `radius` of the line from `position` to `to`, toward the nearest
## point of the line (a beam's magnet). A pull replaces the push an actor had, so a magnet each
## step does not pile speed up; where two pulls reach a body in one step, the stronger at that body
## wins (ties: the last, as a magnet always had it, `_take_pull`; shared with `pull_well`). `caster` is who pulls (a pull does
## no damage); a body it newly catches (not pulled in the last PULL_GAP_STEPS steps) plays PULL_CUE.
## With `foes_only`, only the caster's foes are pulled (`Actors.is_foe`): actors on its team (the
## caster too) and the world's props are left alone, their push and slam arming included; a caster
## with no team pulls every team but the world's.
func pull(caster: int, position: Vector2, radius: float, strength: float, foes_only: bool = false, to: Vector2 = Vector2.INF) -> void:
	_pull_round(caster, position, radius, strength, strength, foes_only, to)


## A well's pull (`Events.well_pulled`: a black hole): every foe of `caster` whose hurt circle is
## within `reach` of `position` is pulled toward it as `pull` pulls, at `core_strength` pixels per
## second at its middle, falling in a straight line to `edge_strength` at `reach` from its middle (no
## curve, the same on every machine); the stronger of this and any other pull at a body this step
## wins (`_take_pull`).
func pull_well(caster: int, position: Vector2, reach: float, core_strength: float, edge_strength: float) -> void:
	_pull_round(caster, position, reach, core_strength, edge_strength, true, Vector2.INF)


## `pull` and `pull_well`: the strength at a body falls from `core` at the line (or point) to `edge`
## at `radius` from it, by the distance of the body's middle (the same where they are equal).
func _pull_round(caster: int, position: Vector2, radius: float, core: float, edge: float, foes_only: bool, to: Vector2) -> void:
	if projectiles == null or radius <= 0.0 or maxf(core, edge) <= 0.0:
		return
	var table: ActorsScript = _table()
	var own_team: int = table.team_of(caster) if table != null else ActorsScript.NONE
	var near: Array[Node2D] = _take_scratch()
	var end: Vector2 = to if to.is_finite() else position
	var count: int = projectiles.targets_in(position, radius, projectiles.hits_of(caster), near, end)
	for i in count:
		var row: int = _row_of_node(near[i])
		if row == ActorsScript.NONE:
			continue
		if foes_only and not ActorsScript.is_foe(own_team, _aim_team(row)):
			continue
		var body: Vector2 = _position_of(_nodes[row]) + _hurt_offset[row]
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(body, position, end)
		var strength: float = core
		if edge != core:
			strength = lerpf(core, edge, clampf(body.distance_to(nearest) / radius, 0.0, 1.0))
		_take_pull(row, caster, body, (nearest - body).normalized(), strength)
	_give_scratch()


## The actor `caster` draws `body` in (Reel): it goes at `velocity` this step, in place of what pushed it,
## whatever it weighs. Asked every step; it arms no slam.
func tow(caster: int, body: Node2D, velocity: Vector2) -> void:
	var row: int = _row_of_node(body)
	if row == ActorsScript.NONE:
		return
	_knock[row] = velocity
	_slam[row] = 0
	_last_by[row] = caster
	_last_kind[row] = KIND_PULL
	_last_name[row] = ""


## Reel (`reel_requested`): the body `target` a card of the actor `caster` hit is drawn in to it (`CombatReels`).
func _on_reel_requested(caster: int, target: Node, strength: float, tint: Color, look: int) -> void:
	var row: int = _row_of(target)
	if row == ActorsScript.NONE or _body[row] != BODY_ACTOR or row == caster or _air[row] != 0:
		return
	var to: Vector2 = _reeled_to(caster)
	var body := _nodes[row] as Actor
	var caught: bool = reels.holds(row) and reels.caster_of(row) == caster
	if not to.is_finite() or not reels.take(row, body, caster, to, strength, not ActorsScript.is_foe(_team(caster), _team(row))):
		return
	if not caught and events != null:
		var at: Vector2 = body.place() + _hurt_offset[row]
		events.cue_shown.emit(caster, REEL_CUE, at, at.direction_to(to), at.distance_to(to), tint, look)


## Whether a card of the actor `caster` draws `body` in now (Reel).
func draws_in(caster: int, body: Node2D) -> bool:
	var row: int = _row_of_node(body)
	return row != ActorsScript.NONE and reels.caster_of(row) == caster


## The actor `caster` lets go of `body`, if a card of its draws it in: it stands still at once.
func stop_drawing(caster: int, body: Node2D) -> void:
	if draws_in(caster, body):
		_drop_reel(_row_of_node(body))


## A step of the body on `row` on its way in (`CombatReels`): asked with its other clocks, every step.
func _reel_in(row: int, delta: float) -> void:
	var caster: int = reels.caster_of(row)
	var table: ActorsScript = _table()
	if table != null and table.stopped.stands(table.team_of(caster)):
		# Who draws it in stands still: it draws nothing.
		return
	var body := _nodes[row] as Actor
	tow(caster, body, reels.velocity_of(row, body, _reeled_to(caster), projectiles.grid() if projectiles != null else null, delta))


## The body on `row` is let go and stands still, if it is on its way in.
func _drop_reel(row: int) -> void:
	if reels.holds(row):
		reels.let_go(row)
		_knock[row] = Vector2.ZERO


## Where the caster on `row` draws bodies in to; INF when it is gone or down: it lets them go.
func _reeled_to(row: int) -> Vector2:
	if row < 0 or row >= ACTORS or _body[row] == BODY_NONE or not is_instance_valid(_nodes[row]) or _is_down(row):
		return Vector2.INF
	return _position_of(_nodes[row])


## The pull of `caster` at `strength` (pixels per second, before mass) along `toward` takes the
## body on `row` (its middle at `body`), unless a stronger pull took it already this step: the one
## compare every pull shares, so the answer never depends on which is sent first but for a tie, which
## the last sent takes (as a magnet's pulls always had it: each replaced the one before).
func _take_pull(row: int, caster: int, body: Vector2, toward: Vector2, strength: float) -> void:
	if strength <= 0.0:
		return
	if _pulled_at[row] == _steps and strength < _pull_force[row]:
		return
	_knock[row] = toward * strength / _mass(row)
	_slam[row] = 0
	_pull_force[row] = strength
	# Who moved it last (hub rework HR-H2: a body pulled into a hole is the puller's kill).
	_last_by[row] = caster
	_last_kind[row] = KIND_PULL
	_last_name[row] = ""
	# A body caught by a pull it was not in lately: the moment's cue (S6, item 13).
	if _pulled_at[row] < _steps - TickScript.at_rate(PULL_GAP_STEPS) and events != null:
		events.cue_shown.emit(caster, PULL_CUE, body, toward, 0.0, Color.WHITE, 0)
	_pulled_at[row] = _steps


## Why `actor` went down, in plain words, for the screen: "downed by your own Blast" when its
## own spell did it, "downed by player 2's Frost Nova" for an actor seat 2 drives, and an empty
## string for an actor no seat drives or when nothing is known.
func downed_note_of(actor: Variant) -> String:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return ""
	var who: int = _last_by[row]
	if who < 0:
		return ""
	var what: String = _last_name[row]
	if what.is_empty():
		what = KIND_NAMES.get(_last_kind[row], "spell") as String
	if who == row or who == _cast_id(row):
		return "downed by your own %s" % what
	var seat: int = _seat_of(who)
	if seat == ActorsScript.NONE:
		return ""
	return "downed by player %d's %s" % [seat + 1, what]


## The registered actor whose home controller has seat `seat` (the wizard body that seat plays,
## also while the seat drives another actor), or Actors.NONE. Feel finds a downed wizard by it.
func home_actor_of(seat: int) -> int:
	return _seat_row_of(seat)


# --- The pipeline ------------------------------------------------------------

## The seconds the hit `profile` presses `body` flat (`HitProfile.crush`): a foe's (`Actor.data`), never a boss's, a
## wizard's or a thing's.
static func _crush_of(profile: HitProfile, body: Actor) -> float:
	if profile == null or body == null or body.prop != null or body.data == null or body.data.boss:
		return 0.0
	return profile.crush


## The damage pipeline for a hit that does not come from a spell. The actor `caster` (or
## Events.NO_PLAYER) dealt `amount` to `target` (an id or its node), pushing it along
## `direction` (unit length, or zero) at `strength` pixels per second. Returns true if the hit
## counted (`damage_dealt` was sent). A hit on an unknown body, a dead or down one, a protected
## one, or for 0 or less does nothing; a barrier takes it whole (false).
## `kind` is the hit kind (`KIND_*`), told to Feel by `hit_landed`.
func hit(caster: int, target: Variant, amount: float, direction: Vector2 = Vector2.ZERO, strength: float = 0.0, kind: StringName = KIND_SHOT) -> bool:
	var row: int = _row_of(target)
	if row == ActorsScript.NONE:
		return false
	return _hit(caster, row, amount, direction, strength, kind, null, false)


## One hit on the row `row` (see `hit`). A `quiet` hit (a burn tick) takes the whole pipeline,
## deaths included, but sends no event for an actor that survives, so Feel and the AI do not
## stutter, shake or flinch twice a second per burning actor; a status tick is no hit for a
## barrier, a hex, a static charge or `actor_hurt`. `amount` may be part of a point (an atom's
## speck takes 0.3 health). `team` is the row's team when the caller read it already (a spell's
## hit, `_apply_spell`), else TEAM_UNREAD. Sets `_discharged`.
##
## **A ward** (run loop RL7b, `_ward_share`): the share of the damage of the elements the body wards
## is 0 (a spell's by its profile's elements, a hit with no profile by `elements`, ward bits: a burn's
## tick, a discharge, a reaction); the hit still lands whole: its push, events, stop, discharge and,
## after it, its statuses. `actor_hurt` (`on hurt`) only when some damage was left; a hit warded whole
## tells its actor a hit of 0 in the ward's element, which its number shows as the ward's sign.
func _hit(by: int, row: int, amount: float, direction: Vector2, strength: float, kind: StringName, profile: HitProfile, quiet: bool, team: int = TEAM_UNREAD, elements: int = 0) -> bool:
	var one_share: float = _merged_one
	_merged_one = 1.0
	_discharged = false
	# In the air nothing from outside lands (`_air`); what is already on the body goes on: a
	# burn's tick is the body's own (the owner, 2026-11-30: "Burn should obviously still tick!").
	if amount <= 0.0 or not _can_hurt(row) or _air[row] == AIR_GONE or (_air[row] != 0 and kind != KIND_STATUS) or _passes(by, row):
		return false
	var node: Node2D = _nodes[row]
	var where: Vector2 = _position_of(node)
	var actor: int = _cast_id(row)
	var tick: bool = kind == KIND_STATUS
	# A barrier takes the hit whole: no damage, no status, no push.
	if not tick and _blocks(row):
		_shield[row] -= 1
		if _shield[row] == 0:
			_shield_left[row] = 0.0
		if events != null:
			# A Barrier card's block is no block of a carrier's: it names no card, so no `on block`.
			events.shield_blocked.emit(actor, where, _shield_tag[row] if _shield_spares[row] == 0 else 0)
			# Its look is content's (S6, item 13): turned back the way the hit came.
			events.cue_shown.emit(actor, SHIELD_BLOCK_CUE, where + _hurt_offset[row], -direction, 0.0, Color.WHITE, 0)
			# A hit with no way of its own (contact) is drawn as one from straight above.
			_send_barrier(row, direction if direction != Vector2.ZERO else Vector2.DOWN)
		return false
	var discharge_share: float = 0.0
	var charger: int = EventsScript.NO_PLAYER
	if team == TEAM_UNREAD:
		team = _team(row)
	var centre: Vector2 = where + _hurt_offset[row]
	if not tick:
		var at: int = row * STATUS_COUNT
		if _status_left[at + ST_HEX] > 0.0:
			amount += amount * _status_power[at + ST_HEX] / 100.0
		# A charge goes off on any hit and is always spent (not by a discharge's own damage).
		if _status_left[at + ST_STATIC] > 0.0 and not _discharging:
			discharge_share = _status_power[at + ST_STATIC]
			charger = _static_by[row]
			_remove_status(row, STATIC)
	# The ward's share is taken out of what it takes, never out of the hit (RL7b).
	# In a phase's daze it takes more of anything, a status's tick too; its charge gives no more.
	var kept: float = amount * stagger.takes(row)
	var element: StringName = profile.element_id if profile != null else &""
	if _wards[row] != 0:
		var share: float = _ward_share(row, profile, elements)
		if share > 0.0:
			kept = 0.0 if share >= 1.0 else kept * (1.0 - share)
			if kept == 0.0:
				element = _warded_element(row, profile, elements)
	# What the body resists of it, or is weak to.
	var times: float = _element_times(row, profile, elements)
	kept *= times
	if by >= 0 and not (profile != null and profile.breaks_own) and _spares(row, by):
		kept = 0.0
	if profile != null and profile.snips > 0.0 and kept > 0.0:
		var whole_hit: float = _snipped(row, kept, profile.snips)
		if whole_hit > kept and events != null:
			events.cue_shown.emit(actor, SNIP_CUE, centre, direction if direction != Vector2.ZERO else Vector2.RIGHT, 0.0, Color.WHITE, 0)
		kept = whole_hit
	if strength > 0.0:
		_knock[row] = direction * strength / _mass(row)
	_last_by[row] = by
	_last_kind[row] = kind
	_last_name[row] = profile.source_name if profile != null else ""
	var left: float = _take(row, by, kept, quiet) if kept > 0.0 else _left_of(row)
	# The stagger meter (`CombatStagger.hit`): a hit's damage and its shove fill it, before anyone
	# hears the hit, so a wind-up a listener starts on this body is not broken by this same hit. Not
	# a burn's tick (no hit), not the killing hit (its row goes).
	if not tick and left != 0.0:
		stagger.rescale(row, _most_health(row))
		stagger.hit(row, kept, strength / _mass(row) if strength > 0.0 else 0.0, profile.stagger if profile != null else 1.0)
	# Nobody hears a quiet hit that does not kill (a wizard's went to it directly, `_take`).
	if events != null and not (quiet and left != 0.0):
		var card: StringName = profile.card if profile != null else &""
		# Its row first, for the drawing (`HitTable.ROW_DAMAGE`, perf plan H2), named while it is told.
		var rows: HitTable = _view_rows()
		var outer: int = rows.told if rows != null else -1
		if rows != null:
			rows.told = rows.write_damage(by, node, _actor_of(node), where, kept, kind, _slot, card, _own_colour(node), profile.element_ids if profile != null else HitTable.NO_ELEMENTS)
		events.hit_landed.emit(by, node, kept, where, kind, _slot, card)
		events.damage_dealt.emit(by, node, kept, where)
		if rows != null:
			rows.told = outer
		# Its stop (online-ready N4): the attacker, this body (its row is its actor id) and the shot.
		hit_stop.hit(by if profile == null or not profile.runs_through else ActorsScript.NONE, row, kind, _slot)
		var crushed: float = _crush_of(profile, node as Actor)
		if crushed > 0.0:
			hit_stop.crush(row, crushed)
			(node as Actor).show_stop_anew()
		if profile != null and profile.cuts and node is Actor and (node as Actor).prop != null:
			events.prop_cut.emit(by, actor, direction)
		if node is Actor:
			# The actor's own listeners (its AI's grudge, its look's hurt pose) hear it directly.
			# (A hit its ward took whole is one of 0 in the ward's element: its number is the ward's sign.)
			var stats: Stats = (node as Actor).stats
			# What an outer hit is telling, if a listener of it hit this body again: put back after.
			var outer_times: float = stats.told_times if stats != null else 1.0
			var outer_elements: int = stats.told_elements if stats != null else 0
			if stats != null:
				stats.told_times = times
				# (Nothing told of a hit that took nothing: the boss's bar shows only what was felt.)
				stats.told_elements = stats.marked(_elements_of(profile, elements)) if kept > 0.0 and stats.has_elements() else 0
			var outer_crush: float = told_crush
			told_crush = crushed
			(node as Actor).damaged.emit(by, kept, element)
			told_crush = outer_crush
			if is_instance_valid(stats):
				stats.told_times = outer_times
				stats.told_elements = outer_elements
		# A burn tick is not a hit: cards that fire on hurt are not set off by it; nor a hit that hurt
		# nothing (a ward took it all).
		if not tick and kept > 0.0:
			events.actor_hurt.emit(actor, kept, where, _tag, kind)
	# A listener may have forgotten the body: it is not killed by Combat then.
	if left == 0.0 and _same(row, node):
		_die(row, by, where, team)
	var whole: Actor = (node as Actor).half_of if node is Actor else null
	if whole != null and is_instance_valid(whole) and whole.health.is_depleted() and _row_of_node(whole) != ActorsScript.NONE:
		# The last of the health they share: the whole falls, and its half with it.
		_die(_row_of_node(whole), by, _position_of(whole), team)
	if discharge_share > 0.0:
		# A charged actor is a lightning rod: the charge leaves in one step to someone near.
		_discharge(actor, node, centre, amount * one_share * discharge_share / 100.0, charger)
	_discharged = discharge_share > 0.0
	return true


## The row's body's most health now (a kit Actor's Health, after its scaling; a plain body's row),
## what its stagger marks are shares of; 0 for a kit Actor with no Health.
func _most_health(row: int) -> float:
	if _body[row] == BODY_ACTOR:
		var kit: Actor = _nodes[row] as Actor
		return kit.health.max_health if kit.health != null else 0.0
	return _max_health[row]


## What the row's body has left now, as `_take` would return it (-1 for a kit Actor with no Health).
func _left_of(row: int) -> float:
	if _body[row] == BODY_ACTOR:
		var kit: Actor = _nodes[row] as Actor
		return kit.health.health if kit.health != null else -1.0
	return _health[row]


## What a hit of `amount` takes with Snip (`HitProfile.snips`): all the body has left when it would leave it with
## `share` of its most health or less, else `amount`. Nothing more of a body nothing hurts (`Health.invincible`) or that counts hits (`Health.per_hit`), of a
## body with a phase by its health still to come (`Phases.health_to_come`: it begins as ever), nor past the mark
## its health waits at (`Health.mark`).
func _snipped(row: int, amount: float, share: float) -> float:
	var left: float = _left_of(row)
	var most: float = _most_health(row)
	var least: float = 0.0
	if _body[row] == BODY_ACTOR:
		var kit: Actor = _nodes[row] as Actor
		if kit.half_of != null and is_instance_valid(kit.half_of):
			kit = kit.half_of
		var health: Health = kit.health
		if health == null or health.invincible or health.per_hit > 0.0 or (kit.phases != null and kit.phases.health_to_come()):
			return amount
		left = health.health
		most = health.max_health
		least = most * health.mark
	if left - amount > most * share or amount >= left - least:
		return amount
	return left - least


## How many times a hit's damage the row's body takes for what it resists and is weak to
## (docs/milestones/resistances.md): the one place it is worked out, for a spell's shots, beams, swings,
## blasts and pools, the floor's strike, a burn's tick, a discharge and a reaction. A spell's hit
## (`profile`): the mean over its elements, each an equal share as for a ward (`_ward_share`), so a mixed
## hit loses or gains only that element's part (of those a ward has not taken already); a hit with no profile: the mean over its `elements`
## (ward bits), 1 with none (a contact, a slam, a fall).
func _element_times(row: int, profile: HitProfile, elements: int) -> float:
	if _body[row] != BODY_ACTOR or (profile == null and elements == 0):
		return 1.0
	var stats: Stats = (_nodes[row] as Actor).stats
	if stats == null or not stats.has_elements():
		return 1.0
	if profile != null and profile.element_ids.is_empty():
		return stats.times_of(profile.element_id)
	var sum: float = 0.0
	var count: int = 0
	if profile != null:
		for id: StringName in profile.element_ids:
			if RelicBase.bit_of(id) & _wards[row] == 0:
				count += 1
				sum += stats.times_of(id)
	else:
		for at in RelicBase.WARD_ELEMENTS.size():
			if elements & (1 << at) != 0:
				count += 1
				sum += stats.times_of(RelicBase.WARD_ELEMENTS[at])
	return sum / float(count) if count > 0 else 1.0


## The ward bits of a hit's elements: its profile's, else `elements` themselves.
static func _elements_of(profile: HitProfile, elements: int) -> int:
	if profile == null:
		return elements
	var bits: int = RelicBase.bit_of(profile.element_id)
	for id: StringName in profile.element_ids:
		bits |= RelicBase.bit_of(id)
	return bits


## Whether nothing the actor `by` does hurts the row's kit body (`Health.spared_by`: what it dug itself;
## `Stats.spares_itself`: its own spells).
func _spares(row: int, by: int) -> bool:
	if _body[row] != BODY_ACTOR:
		return false
	var actor := _nodes[row] as Actor
	if by == row and actor.stats != null and actor.stats.spares_itself:
		return true
	return actor.health != null and actor.health.spared_by == by


## Whether the row is a prop's body (a pattern that spares them does it nothing, `StaffBase.spares_own`).
func _is_prop(row: int) -> bool:
	return _body[row] == BODY_ACTOR and (_nodes[row] as Actor).prop != null


# --- Wards (run loop RL7b) -----------------------------------------------------

## The share (0 to 1) of a hit's damage the row's wards take: a spell's hit (`profile`) its warded
## elements' share of its elements (each element an equal share, so a mixed hit loses only the warded
## one's); a hit with no profile all of it when any of its `elements` (ward bits) is warded.
func _ward_share(row: int, profile: HitProfile, elements: int) -> float:
	var wards: int = _wards[row]
	if profile == null:
		return 1.0 if (elements & wards) != 0 else 0.0
	var count: int = profile.element_ids.size()
	if count == 0:
		return 1.0 if (RelicBase.bit_of(profile.element_id) & wards) != 0 else 0.0
	var warded: int = 0
	for id: StringName in profile.element_ids:
		if (RelicBase.bit_of(id) & wards) != 0:
			warded += 1
	return float(warded) / float(count)


## The element of the ward that took a hit whole (its first warded element), for its number's sign.
func _warded_element(row: int, profile: HitProfile, elements: int) -> StringName:
	var wards: int = _wards[row]
	if profile != null:
		if (RelicBase.bit_of(profile.element_id) & wards) != 0:
			return profile.element_id
		for id: StringName in profile.element_ids:
			if (RelicBase.bit_of(id) & wards) != 0:
				return id
		return &""
	var both: int = elements & wards
	return RelicBase.element_of_bit(both & -both)


## The ward bits of a reaction's damage: of the element that set it off and of the status's element
## it reacted with (a reaction with fire in it is fire: overload is warded by Ember Ward and by Spark
## Ward, Current by Spark Ward, a shatter of a chill by Rime Ward).
static func _reaction_wards(reaction: ReactionRow) -> int:
	return RelicBase.bit_of(reaction.element_id) | RelicBase.bit_of(StringName(STATUS_ELEMENTS.get(reaction.status_id, &"")))


## What the actor `actor`'s relics do now (its Inventory's `relics_changed`, `RelicEffects`): Combat's
## parts, its wards (RL7b) and what its spells pass through (RL7c), which it hands the projectile
## manager's mask (`set_pass_through`). Both DERIVED, told again after a snapshot (`relics_asked`).
func _on_relics_changed(actor: int, effects: RelicEffects) -> void:
	if actor < 0 or actor >= _wards.size() or effects == null:
		return
	_wards[actor] = effects.wards
	if projectiles != null:
		projectiles.set_pass_through(actor, effects.passes_self(), effects.passes_team())
		# And whether they cross the void (Void Step), as its body walks it.
		projectiles.set_void_caster(actor, effects.walks_void)


## The wards of the body `actor` (its relics' elements, as bits), 0 for none.
func wards_of(actor: Variant) -> int:
	var row: int = _row_of(actor)
	return _wards[row] if row != ActorsScript.NONE else 0


## Take `amount` off the body's health; returns what is left (-1 for a kit Actor with no
## Health, which never dies of hits).
func _take(row: int, by: int, amount: float, quiet: bool) -> float:
	match _body[row]:
		BODY_ACTOR:
			var kit: Actor = _nodes[row] as Actor
			if kit.health == null:
				return -1.0
			if kit.health.per_hit > 0.0:
				# A body that counts hits (a totem): each hit takes `per_hit`, whatever its damage; a
				# status's tick, the floor's, a fall and a pull are no attack of a foe's.
				if NOT_HITS.has(_last_kind[row]):
					return kit.health.health
				amount = kit.health.per_hit
			if kit.half_of != null:
				# Its hits are its whole's (`Actor.half_of`); that one's death is told by `_hit`.
				kit.health_hit().take(amount, by)
				return kit.health.health
			kit.health.take(amount, by)
			return kit.health.health
	_health[row] = maxf(_health[row] - amount, 0.0)
	if _health[row] < Health.EMPTY:
		_health[row] = 0.0
	return _health[row]


## The body at row `row` died, killed by `by`: forget it, tell (`kill_landed` for a spell's own
## hit, `enemy_died` for a foe of the wizards, a kit actor by its own team, `Actor.own_team`, so a
## possessed enemy still counts and a prop of the world's never does) and free it. A kit Actor that something downs instead
## (`downable`) stays.
func _die(row: int, by: int, where: Vector2, team: int) -> void:
	var node: Node2D = _nodes[row]
	var kit: Actor = node as Actor if _body[row] == BODY_ACTOR else null
	if kit != null and kit.downable:
		return
	_free_row(row)
	if events != null:
		if _tag != 0:
			events.kill_landed.emit(by, node, where, _tag, _slot)
		# A possessed enemy is on its driver's team while it lasts, but its death is an enemy's
		# (the room's fight counts on it): an actor counts by its own team. Its depletion already ended the
		# possession, so `team` (read before the hit) is the driver's. A prop is nobody's foe.
		var own_team: int = kit.own_team() if kit != null else team
		if ActorsScript.is_foe(ActorsScript.TEAM_WIZARDS, own_team):
			var rows: HitTable = _view_rows()
			var outer: int = rows.told if rows != null else -1
			if rows != null:
				var shot_look: int = projectiles.get_look_of(_slot) if _slot >= 0 else 0
				var shot_core: Color = projectiles.get_core_of(_slot) if _slot >= 0 else Color.WHITE
				rows.told = rows.write_death(by, node, where, _slot, shot_core, shot_look, _own_colour(node), projectiles.get_tag_of(_slot))
			events.enemy_died.emit(by, node, where, _slot)
			if rows != null:
				rows.told = outer
			hit_stop.killed(by, node, _slot)
	if kit != null:
		kit.die(by)
	elif is_instance_valid(node) and TreeLater.in_play(node):
		# Freed after the tick's steps, which change no node (perf plan change 4).
		TreeLater.free_node(node)


## The body `target` (an actor id or its node) dies with no hit and nobody's kill (boss plan OB13: an
## add whose caller died crumbles): its health goes to 0 and its death is told as any other
## (`enemy_died` with NO_PLAYER for a foe of the wizards, its stop), with no hit, damage or
## `kill_landed`; protection does not keep it. Returns true if it died. Nothing for a body that is not
## registered, a dead one, or one something downs instead (`downable`: a wizard).
func crumble(target: Variant) -> bool:
	var row: int = _row_of(target)
	if row == ActorsScript.NONE or _body[row] == BODY_NONE:
		return false
	var node: Node2D = _nodes[row]
	var kit: Actor = node as Actor if _body[row] == BODY_ACTOR else null
	if kit != null and (kit.downable or kit.is_dying() or kit.health == null or kit.health.is_depleted()):
		return false
	if kit == null and _health[row] <= 0.0:
		return false
	var team: int = _team(row)
	var where: Vector2 = _position_of(node)
	if kit != null:
		kit.health.reset(0.0)
	else:
		_health[row] = 0.0
	# Nobody's spell: no tag and no shot while its death is told.
	var saved_tag: int = _tag
	var saved_slot: int = _slot
	_tag = 0
	_slot = -1
	_die(row, ActorsScript.NONE, where, team)
	_tag = saved_tag
	_slot = saved_slot
	return true


func _on_crumble_requested(actor: int) -> void:
	crumble(actor)


## The last piece of a burst fell (`burst_paid`): the stop its body's death held back, a boss's when
## its data says so, for `killer`.
func _on_burst_paid(_caller: int, data: EnemyBase, killer: int, _position: Vector2) -> void:
	if hit_stop != null and data != null:
		hit_stop.cue(CueBase.BOSS_DEATH_CUE if data.boss else CueBase.ENEMY_DEATH_CUE, killer)


## A gift of health to `actor` (a fountain's draw, CB11; a potion drunk, the owner's of 2026-11-19): `more_most` more most health (and
## as much health while it stands, `Health.grow`), then a heal of `heal` as any heal is (told by
## nobody). A body Combat does not keep, or one with no Health, gains nothing.
func _on_health_gift_requested(actor: int, heal: float, more_most: float) -> void:
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE or _body[row] != BODY_ACTOR:
		return
	var kit: Actor = _nodes[row] as Actor
	if kit == null or kit.health == null:
		return
	if more_most > 0.0:
		kit.health.grow(more_most)
	if heal > 0.0:
		_heal(EventsScript.NO_PLAYER, row, heal)


# --- Falls (hub rework HR-H2, docs/milestones/hub-rework.md, "Holes" 4, question 10) -----------

## Whom a fall of `target` (an actor id or its node) is put down to: whoever last hit or pulled it
## (`_last_by`), NO_PLAYER for nobody or a body that is not registered. The actor asks as it starts
## to fall, while its row is still there (a falling body's hurtbox is off).
func fall_blame(target: Variant) -> int:
	var row: int = _row_of(target)
	return _last_by[row] if row != ActorsScript.NONE else EventsScript.NO_PLAYER


## A wizard `target` back from a fall pays for it: `fall_cost` of its most health, taken whole (no
## barrier, hex or charge has a say, nor protection: it is no hit, `Health.lose`), told as damage of
## KIND_FALL by nobody. At 0 it is downed as by any hit. Nothing where falls are free, for a body down,
## dying or not registered.
func take_fall(target: Variant) -> void:
	var row: int = _row_of(target)
	if row == ActorsScript.NONE or fall_cost <= 0.0 or _body[row] != BODY_ACTOR:
		return
	var kit: Actor = _nodes[row] as Actor
	if kit.health == null or kit.is_down() or kit.is_dying() or kit.health.is_depleted():
		return
	var amount: float = kit.health.max_health * fall_cost
	var where: Vector2 = _position_of(kit)
	var team: int = _team(row)
	_last_by[row] = EventsScript.NO_PLAYER
	_last_kind[row] = KIND_FALL
	_last_name[row] = ""
	kit.health.lose(amount, EventsScript.NO_PLAYER)
	var left: float = kit.health.health
	if events != null:
		var rows: HitTable = _view_rows()
		var outer: int = rows.told if rows != null else -1
		if rows != null:
			rows.told = rows.write_damage(EventsScript.NO_PLAYER, kit, kit.id, where, amount, KIND_FALL, -1, &"", _own_colour(kit))
		events.hit_landed.emit(EventsScript.NO_PLAYER, kit, amount, where, KIND_FALL, -1, &"")
		events.damage_dealt.emit(EventsScript.NO_PLAYER, kit, amount, where)
		if rows != null:
			rows.told = outer
		kit.damaged.emit(EventsScript.NO_PLAYER, amount, &"")
	if left == 0.0 and _same(row, kit):
		_die(row, EventsScript.NO_PLAYER, where, team)


## The body `target` does not come back from its fall: it dies of it, killed by `by` (its
## `fall_blame`), told as any death (`enemy_died` for a foe of the wizards, so a room can be cleared
## by sweeping strays into a crack), with no hit; protection and `invincible` do not keep it. A body
## something else ends at 0 health (`downable`: a totem, a prop's death triggers) is emptied
## (`Health.empty`) and ended that way. A kit Actor with no row (no hurt shape, or one switched off) is
## registered for its death, so a foe's is still told. Returns true if it died or was ended; false for
## a body that is no kit Actor or is dying already.
func die_of_fall(target: Variant, by: int) -> bool:
	var row: int = _row_of(target)
	if row == ActorsScript.NONE and target is Actor:
		row = register_actor(target as Actor, 1.0, 0.0)
	if row == ActorsScript.NONE or _body[row] != BODY_ACTOR:
		return false
	var kit: Actor = _nodes[row] as Actor
	if kit.is_dying() or kit.is_leaving():
		return false
	if kit.downable and kit.health != null:
		kit.health.empty(by)
		return true
	var team: int = _team(row)
	var where: Vector2 = _position_of(kit)
	if kit.health != null:
		kit.health.reset(0.0)
	var saved_tag: int = _tag
	var saved_slot: int = _slot
	_tag = 0
	_slot = -1
	_die(row, by, where, team)
	_tag = saved_tag
	_slot = saved_slot
	return true


## A room is entered: what a fall costs there (`RoomBase.falls_free`; HoleRules.FALL_COST, the
## default, for a room the registry does not know).
func _on_room_entered(room_id: StringName, number: int) -> void:
	# A world's fall cost is its first room's (a biome's start room's; connected biomes CB3).
	if number != EventsScript.FIRST_ROOM:
		return
	# A world of the run begun: every seat's wizard gets its start barrier as it stands (MP14).
	_barrier_due = 0b1111 if _start_barrier > 0 else 0
	var room: RoomBase = registry.get_resource(&"rooms", room_id) as RoomBase if registry != null else null
	fall_cost = 0.0 if room != null and room.falls_free else HoleRules.FALL_COST


## The run's stats ruled as a run of rooms begins (`run_stats_ruled`, Run's: the run's own changes),
## after the meta's (`StatsSection` of `Sim.meta_ruling`): the start barrier's charges (MP14).
func _on_run_stats_ruled(changes: Array[StatChange]) -> void:
	var game: Sim = Sim.found(self)
	var meta: Array[StatChange] = StatsSection.changes_of(game.meta_ruling if game != null else null)
	_start_barrier = RunStats.whole_of(&"start_barrier", meta + changes)


## A new room is entered: each wizard's barrier, for a save (`KeptShields`).
func _on_run_checkpoint_asked(checkpoint: RunCheckpoint) -> void:
	var kept := KeptShields.new()
	for seat in KeptShields.SEATS:
		var row: int = _seat_row_of(seat)
		if row != ActorsScript.NONE and _shield_left[row] > 0.0:
			kept.hits[seat] = _shield[row]
			kept.left[seat] = _shield_left[row]
	checkpoint.take(KeptShields.RECORD, kept)


## Whether a saved run's record can be read, before it is started.
func _on_run_checkpoint_tried(checkpoint: RunCheckpoint) -> void:
	checkpoint.try_on(KeptShields.RECORD, KeptShields.new())


## A saved run goes on: each wizard has the barrier it had, and its start barrier not again.
func _on_run_checkpoint_given(checkpoint: RunCheckpoint) -> void:
	var kept := KeptShields.new()
	if not checkpoint.has(KeptShields.RECORD) or checkpoint.give_back(KeptShields.RECORD, kept) != "":
		return
	_barrier_due = 0
	for seat in KeptShields.SEATS:
		var row: int = _seat_row_of(seat)
		if row != ActorsScript.NONE and kept.hits[seat] > 0:
			# (Set, not given: it still materializes, and `give_shield` passes over a body that does.)
			_shield[row] = kept.hits[seat]
			_shield_left[row] = kept.left[seat]
			_send_barrier(row, Vector2.ZERO)


## Each seat still due its start barrier whose wizard stands now is given it (`give_shield`, its own:
## it blocks every hit), once a world (MP14's Warded Start).
func _give_start_barriers(table: ActorsScript) -> void:
	if table == null:
		return
	for seat in 4:
		if _barrier_due & (1 << seat) == 0:
			continue
		var id: int = table.home_of_seat(seat)
		if id == ActorsScript.NONE or _row_of(id) == ActorsScript.NONE or _is_down(_row_of(id)):
			# (Arriving in the new world it is registered but stands not yet: `give_shield` would pass it over.)
			continue
		_barrier_due &= ~(1 << seat)
		give_shield(id, _start_barrier, START_BARRIER_SECONDS)


## A heal hit: `amount` health for the row `row` from `by`'s spell. A down or dead actor is not
## healed. A wizard's own code adds it (`heal_dealt`).
func _heal(by: int, row: int, amount: float) -> bool:
	if amount <= 0.0 or not _can_heal(row):
		return false
	# A soaked body is healed its soak's power in per cent more (water and mend).
	var at: int = row * STATUS_COUNT
	if _status_left[at + ST_SOAK] > 0.0:
		amount += amount * _status_power[at + ST_SOAK] / 100.0
	var node: Node2D = _nodes[row]
	match _body[row]:
		BODY_ACTOR:
			var kit: Actor = node as Actor
			var life: Health = kit.health_hit()
			var before: float = life.health if life != null else 0.0
			if life != null and life.heal(amount):
				# Its own listeners (its damage numbers) hear the health it was given.
				kit.healed.emit(by, life.health - before)
		BODY_PLAIN:
			_health[row] = minf(_health[row] + amount, _max_health[row])
	var where: Vector2 = _position_of(node)
	if events != null:
		events.hit_landed.emit(by, node, amount, where, KIND_HEAL, _slot, &"")
		events.heal_dealt.emit(by, node, amount, where)
	return true


## The table this bus's damages, deaths, reactions and arcs are written to for the drawing (the
## projectile manager's `hit_table`, the tick's: its rows are handed to the view's table at the
## tick's end, perf plan H2 and T4-10b), or null for a manager on another bus.
func _view_rows() -> HitTable:
	return projectiles.hit_table if projectiles != null and projectiles.events == events else null


## The actor id of a hit body (a kit Actor's `id`), or Actors.NONE for any other body.
static func _actor_of(node: Node) -> int:
	return (node as Actor).id if node is Actor else ActorsScript.NONE


## A body's own colour, for its hit's and death's look (its enemy data's `hit_color`; the default
## for a body with none), read while it is there.
static func _own_colour(node: Node) -> Color:
	if node is Actor and (node as Actor).data != null:
		return (node as Actor).data.hit_color
	return EnemyBase.DEFAULT_HIT_COLOR


## A hit sent on the bus by hand (a test's): applied as a row of the hit table would be, as
## `impact_count` hits. A row's own `projectile_hit` is left to `apply_hit_row`.
func _on_projectile_hit(caster: int, target: Node, position: Vector2, tag: int, shot: int) -> void:
	if projectiles != null and projectiles.hit_table.applied_by(self):
		return
	_apply_hit(caster, target, position, tag, shot, maxi(projectiles.impact_count, 1) if projectiles != null else 1)


## The row `row` of the projectile manager's hit table (perf plan H1): a hit the manager sent,
## applied once its `projectile_hit` listeners have heard it (Spells' first, which may change what
## the hit's profile is), in the order the manager sends them. Every hit Combat applies comes here,
## but for one sent by hand (`_on_projectile_hit`). A manager sending on another bus than Combat's
## is not heard (as its `projectile_hit` would not be).
func apply_hit_row(table: HitTable, row: int) -> void:
	if projectiles == null or projectiles.events != events:
		return
	_apply_hit(table.caster[row], table.target[row], table.at[row], table.tag[row], table.shot[row], table.count[row])


## A spell's `count` hits landed (a merged hit's; 1 for any other). Every shot is a spell's,
## described by `Spells.hit_profile(tag)` (damage, knockback, status); a shot with no profile, or on
## a body Combat does not know (a totem), does nothing.
func _apply_hit(caster: int, target: Node, position: Vector2, tag: int, shot: int, count: int) -> void:
	if target == null or not is_instance_valid(target):
		return
	var row: int = _row_of_node(target)
	if row == ActorsScript.NONE:
		return
	var profile: HitProfile = spells.hit_profile(tag, shot) if spells != null else null
	if profile == null or _passes(caster, row) or (profile.spares_own and (caster == row or _is_prop(row))):
		return
	# A shot never hits a body it carries again (Plow, `Plow.rides_on`).
	if shot >= 0 and spells.plow().carried_count() > 0 and spells.plow().rides_on(row, shot):
		return
	var saved_tag: int = _tag
	var saved_slot: int = _slot
	var saved_spell: int = _hit_spell
	var saved_count: int = _hit_count
	_tag = tag
	_slot = shot
	_hit_spell = tag
	_hit_count = maxi(count, 1)
	_apply_spell(caster, row, position, profile, profile.kind)
	_tag = saved_tag
	_slot = saved_slot
	_hit_spell = saved_spell
	_hit_count = saved_count


## A spell's hit on the row `row`, struck at `position`: a mend heals whatever it hits, of any
## team, with no damage, push or status (owner 2026-11-12: heal only, friend or foe); otherwise it
## strikes (`_strike`). Then a Barrier card's barrier (`HitProfile.barrier`) goes on the body, if
## it is still there: after the hit, so it never blocks the hit that brings it.
func _apply_spell(by: int, row: int, position: Vector2, profile: HitProfile, kind: StringName) -> void:
	var node: Node2D = _nodes[row]
	if profile.heal > 0:
		_heal(by, row, profile.heal * _hit_count)
	else:
		_strike(by, row, position, profile, kind)
	if profile.barrier > 0 and _same(row, node):
		give_barrier(node, profile.barrier, profile.barrier_seconds, _tag)


## A spell's hit that is not a heal, on the row `row` struck at `position`: damage and a push away
## from the hit (a pull toward it while hexed; harder while gusted, `_gust_power`),
## the static discharge (in `_hit`), then every element in order: each reacts with what the ones
## before it left, or puts its own status on, later statuses too (`fire · frost · bolt` thaws on
## its own hit).
func _strike(by: int, row: int, position: Vector2, profile: HitProfile, kind: StringName) -> void:
	var node: Node2D = _nodes[row]
	# The actor table, found once for the caster's power and the target's team (perf plan H3b).
	var table: ActorsScript = _table()
	# The caster's power (boss plan OB7), read now from its body: its hit, its slam and its burn.
	var power: float = _power_in(table, _tag, profile.own_harm) if _caster_open(_tag) else 1.0
	if power <= 0.0:
		_powerless_touch(by, node, profile)
		return
	var damage: float = profile.damage * power
	var strength: float = profile.knockback
	# Away from the hit, measured to the hurt circle's centre (shots, beams and swings strike it at
	# hand height), not the feet: a swing up at a body pushes it up, not down onto the caster. A
	# hit on the very spot the body stands (a blast it sets off where its dash ends) has no way to
	# push it.
	var feet: Vector2 = _position_of(node)
	var direction: Vector2 = Vector2.ZERO if feet.is_equal_approx(position) else (feet + _hurt_offset[row] - position).normalized()
	var at: int = row * STATUS_COUNT
	if _status_left[at + ST_HEX] > 0.0:
		direction = -direction
		strength *= HEX_PULL_SHARE
	var gust: float = _gust_power(row, profile)
	if gust > 0.0:
		strength *= 1.0 + gust / 100.0
	if profile.knock_reach >= 0.0:
		# Never thrown farther than its reach (a whip's pull): a push of v slides v² / (2 decay).
		strength = minf(strength, sqrt(2.0 * KNOCKBACK_DECAY * profile.knock_reach) * _mass(row))
	# (Read now: a body the hit kills has no row, and so no team, after it.)
	var team: int = table.team_of(row) if table != null else ActorsScript.NONE
	# The reaction is chosen from the statuses the target had when the hit arrived.
	var reaction: ReactionRow = null
	if profile.element_id != &"" and _react_wait[row] <= 0.0:
		reaction = _reaction_for(row, profile.element_id)
	# A body Plow now carries (Spells heard the hit first) is moved by the carry, not pushed at once.
	var carried: bool = spells != null and spells.plow().carried_count() > 0 and spells.plow().carrying(row, _tag)
	var push: float = strength
	if carried:
		strength = 0.0
	# A merged hit (`_hit_count`): a barrier takes each of its hits whole, one charge each, as it
	# would have one by one; the rest land as one hit of their damage together.
	var landing: int = _hit_count
	while landing > 1 and _blocks(row):
		_hit(by, row, damage, direction, strength, kind, profile, false, team)
		landing -= 1
	var one_hit: float = damage
	damage *= float(landing)
	_merged_one = 1.0 / float(landing)
	if not _hit(by, row, damage, direction, strength, kind, profile, false, team):
		if carried and _same(row, node):
			# A barrier took the hit whole: nothing of it carries the body either.
			spells.plow().drop(row)
		return
	var discharged: bool = _discharged
	if _same(row, node):
		if carried:
			_pin[row] = maxi(roundi(profile.pin * power), 1)
			_pin_by[row] = by
			_pin_tag[row] = _tag
			_pin_push[row] = push
			_carried_by[row] = spells.plow().carrier_body_of(row)
		elif strength > 0.0:
			# A push replaces the knockback, so it replaces the slam too.
			# One hit's slam, whatever its count (each of its hits would set it anew).
			_slam[row] = _slam_of(profile, one_hit, gust, power)
			_slam_by[row] = by
			_slam_tag[row] = _hit_spell
	if profile.turns_into != null and _same(row, node) and node is Actor and not _is_down(row):
		if Polymorph.turn(node as Actor, profile.turns_into, profile.turned_seconds):
			Polymorph.spare(node as Actor, (table.node_of(by) if table != null else null) as Actor, profile.turns_into)
	# What the reactions kill is not the spell's own kill: no `kill_landed`.
	# (One reaction per hit on a target, but within a hit the chain goes on: `reacted` lets the
	# next element read what is left.)
	var reacted: bool = false
	var elements: int = maxi(profile.element_ids.size(), profile.later_status_ids.size() + 1)
	# A hit of one element or none, with no reaction and no status of its own, has nothing more to do.
	if elements == 1 and reaction == null and profile.status_id == &"":
		return
	for i in elements:
		if not _same(row, node) or _is_down(row):
			return
		var step_reaction: ReactionRow = reaction
		var status_id: StringName = profile.status_id
		var duration: float = profile.status_duration
		var status_power: float = profile.status_strength
		if i > 0:
			var element: StringName = profile.element_ids[i] if i < profile.element_ids.size() else &""
			step_reaction = _reaction_for(row, element) if element != &"" and (reacted or _react_wait[row] <= 0.0) else null
			status_id = profile.later_status_ids[i - 1] if i - 1 < profile.later_status_ids.size() else &""
			duration = profile.later_status_durations[i - 1] if i - 1 < profile.later_status_durations.size() else 0.0
			status_power = profile.later_status_strengths[i - 1] if i - 1 < profile.later_status_strengths.size() else 0.0
		if step_reaction != null:
			# The reaction runs instead of the status, and only on a target that lived.
			_react(by, row, step_reaction, profile.outbreak)
			reacted = true
		elif status_id != &"" and not (i == 0 and discharged):
			# (A discharge replaces the first status, so a lightning hit does not charge again at once.)
			# A burn is the hit's damage over time: as strong as the caster's power makes its hit.
			_apply_status_row(by, row, status_id, duration, status_power * power if status_id == BURN else status_power)


## A spell's hit by a caster of no power (its `Stats.power` 0: the Runekeeper's rings, hub awakening
## HA2) only touches the body it strikes: no damage, push, status or reaction, no event on the bus,
## and no barrier charge spent. Only the body's own listeners hear it, as a hit of 0 of its element
## (`Actor.damaged`), so a prop's `element_hit` fires and a wizard inside the ring feels nothing.
func _powerless_touch(by: int, node: Node2D, profile: HitProfile) -> void:
	if node is Actor:
		(node as Actor).damaged.emit(by, 0.0, profile.element_id)


## The slam a spell hit of `profile` dealing `damage` (its caster's `power` in it) arms on a body it
## shoves, `gust` per cent harder: a heavy hit's own times the power, else GUST_SLAM_SHARE of its
## damage (at least 1) while it is gusted, else none.
static func _slam_of(profile: HitProfile, damage: float, gust: float, power: float = 1.0) -> int:
	if profile.slam > 0:
		return maxi(roundi(profile.slam * power), 1) if power != 1.0 else profile.slam
	return maxi(roundi(damage * GUST_SLAM_SHARE), 1) if gust > 0.0 else 0


## The power of the caster of the spell `tag` (boss plan OB7: `Actor.hits_with`, its body's `Stats.power` × its
## place's `Actor.harm`), read at
## the hit, so compiled spells stay shared between bodies and a change counts at once. 1 when the
## caster is gone or its id is another body's now (`Spells.cast_by_open`), when it has no stats, or
## for no spell (a plain hit). With `own_harm` (`HitProfile.own_harm`) its place has no part in it.
func _power_of(tag: int, own_harm: bool) -> float:
	return _power_in(_table(), tag, own_harm) if _caster_open(tag) else 1.0


## Whether the spell `tag`'s caster is still the one that cast it (`Spells.cast_by_open`): false for
## no spell, so its power is 1.
func _caster_open(tag: int) -> bool:
	return tag != 0 and spells != null and spells.cast_by_open(tag)


## `_power_of` with the actor table already found (`_table()`), for a spell whose caster is open
## (`_caster_open`).
func _power_in(table: ActorsScript, tag: int, own_harm: bool) -> float:
	var body: Actor = table.node_of(SpellTag.caster_of(tag)) as Actor if table != null else null
	return body.hits_with(own_harm) if body != null else 1.0


## The row's body's share resisted of the status `st` (its `Stats`, boss plan OB7), 0 for a plain
## body or one with no stats.
func _resist(row: int, st: int) -> float:
	if _body[row] != BODY_ACTOR:
		return 0.0
	var stats: Stats = (_nodes[row] as Actor).stats
	return stats.resist_of(st) if stats != null else 0.0


## The row's body's mass (its `Stats`, boss plan OB7): what a shove on it is divided by; 1 for a
## plain body or one with no stats.
func _mass(row: int) -> float:
	if _body[row] != BODY_ACTOR:
		return 1.0
	var stats: Stats = (_nodes[row] as Actor).stats
	return stats.mass if stats != null else 1.0


## How much harder a spell hit of `profile` shoves the row `row`, in per cent: its gust's power
## while it is gusted, or the gust the hit itself puts on (a storm hit shoves at once); the larger.
## 0 when neither.
func _gust_power(row: int, profile: HitProfile) -> float:
	var at: int = row * STATUS_COUNT + ST_GUST
	var power: float = _status_power[at] if _status_left[at] > 0.0 else 0.0
	if profile.status_id == GUST:
		power = maxf(power, profile.status_strength)
	for i in profile.later_status_ids.size():
		if profile.later_status_ids[i] == GUST and i < profile.later_status_strengths.size():
			power = maxf(power, profile.later_status_strengths[i])
	return power


## A charged actor (`actor`, the body `victim`) was hit: one random body near (`_discharge_target`)
## takes `amount`, credited to the charged actor, and `reaction_triggered(actor, &"discharge", ...)`
## and `discharge_arc(actor, from, to)` are sent for it; with nobody in reach nothing happens. One
## step: the damage sets off nothing else (`_discharging`), and is no spell's kill. Its arc passes
## through what the spells of `charger` (who put the charge on) pass through (run loop RL7c).
func _discharge(actor: int, victim: Node2D, from: Vector2, amount: float, charger: int = EventsScript.NO_PLAYER) -> void:
	if projectiles == null or _discharging:
		return
	var zapped_row: int = _discharge_target(actor, victim, from, charger)
	if zapped_row == ActorsScript.NONE:
		return
	_discharging = true
	var spell_tag: int = _tag
	_tag = 0
	if events != null:
		# Feel shows a burst on the actor zapped and a jagged arc from the struck one.
		var node: Node2D = _nodes[zapped_row]
		var zapped: Vector2 = _position_of(node) + _hurt_offset[zapped_row]
		_tell_reaction(actor, DISCHARGE, zapped)
		hit_stop.reaction(actor, DISCHARGE, _slot)
		_tell_arc(actor, from, zapped)
		# A listener may have changed the registrations.
		zapped_row = _row_of_node(node)
	if zapped_row != ActorsScript.NONE:
		_hit(actor, zapped_row, amount, Vector2.ZERO, 0.0, KIND_REACTION, null, false, TEAM_UNREAD, DISCHARGE_WARDS)
	_tag = spell_tag
	_discharging = false


## The row a discharge of `actor` (its body `victim`, struck at `from`) jumps to: any body within
## STATIC_RANGE that a hit would land on now, whoever it is, the caster and the charged body's own
## side too, each as likely (the owner, 2026-12-23: "a random valid target in reach! And that could
## be anyone!"); never the charged body, nor a prop or what passes for one (the world's team is no one, `Actors.aim_team_of`). NONE with nobody.
## Each body draws a roll named by its row and the highest wins, so the order they are found in
## does not matter.
func _discharge_target(actor: int, victim: Node2D, from: Vector2, charger: int) -> int:
	var found: int = ActorsScript.NONE
	var best: int = -1
	var chance: Sim = Sim.found(self)
	var near: Array[Node2D] = _take_scratch()
	var count: int = projectiles.targets_in(from, STATIC_RANGE, projectiles.hits_of(charger), near)
	for i in count:
		var row: int = _row_of_node(near[i])
		if row == ActorsScript.NONE or near[i] == victim or _aim_team(row) == ActorsScript.TEAM_WORLD:
			continue
		if not _can_hurt(row) or _air[row] != 0 or _passes(actor, row):
			continue
		var roll: int = chance.bits(&"discharge", row, _discharge_rolls)
		if roll > best or (roll == best and row < found):
			best = roll
			found = row
	_give_scratch()
	_discharge_rolls += 1
	return found


# --- Reactions ---------------------------------------------------------------

## The reaction a hit of `element_id` sets off on the row `row`: the row of the first of
## REACTING_STATUSES the target has that has one for that element; null when none does.
## Allocation-free: the element's rows come lined up with REACTING_STATUSES from the table, and the
## target's statuses as one mask (shot scale H3: a lookup by status cost more than the rest of an
## elemental hit's own work). The mask first: a body with none of them reacts to nothing, and the
## table is not asked (perf plan H3b).
func _reaction_for(row: int, element_id: StringName) -> ReactionRow:
	var on: int = _status_bits(row)
	if on == 0:
		return null
	var table: ReactionTable = reactions if reactions != null else REACTIONS
	var in_order: Array[ReactionRow] = table.in_order(element_id, REACTING_STATUSES)
	for at in in_order.size():
		if (on >> at) & 1 != 0 and in_order[at] != null:
			return in_order[at]
	return null


## Which of REACTING_STATUSES the row has: bit `i` for `REACTING_STATUSES[i]`; a frozen actor counts
## as chilled (a row for `chill` matches a frozen target). The one place a reaction reads them.
func _status_bits(row: int) -> int:
	var at: int = row * STATUS_COUNT
	var on: int = 0
	for i in _reacting_at.size():
		var st: int = _reacting_at[i]
		if _status_left[at + st] > 0.0 or (st == ST_CHILL and _status_left[at + ST_FREEZE] > 0.0):
			on |= 1 << i
	return on


## REACTING_STATUSES as ST_* (`_reacting_at`).
static func _reacting_indices() -> PackedInt32Array:
	var found := PackedInt32Array()
	for status in REACTING_STATUSES:
		found.append(STATUS_AT[status])
	return found


## Run `reaction` on the row `row`: announce it (`reaction_triggered` at the actor, and
## `reaction_landed` for the caster's `on reaction`), then do its effect kind. Reactions only
## start from a spell's hit; the damage they deal sets off no more and is no spell's kill. With an
## `outbreak` (`HitProfile.outbreak`) it strikes the foes within so many pixels too.
func _react(by: int, row: int, reaction: ReactionRow, outbreak: float = 0.0) -> void:
	var node: Node2D = _nodes[row]
	var centre: Vector2 = _position_of(node) + _hurt_offset[row]
	_react_wait[row] = REACTION_WAIT
	if events != null:
		_tell_reaction(by, reaction.reaction_id, centre)
		hit_stop.reaction(by, reaction.reaction_id, _slot)
		if _tag != 0:
			events.reaction_landed.emit(by, reaction.reaction_id, node, centre, _tag, _slot)
		if not _same(row, node):
			_tell_reacted(by, node, reaction.reaction_id)
			return
	var spell_tag: int = _tag
	# A reaction's kills are no spell's own, but for the floor's (the owner, 2026-11-25): a foe killed
	# by the Current of a live lake is the lighter's kill (`kill_landed` with its tag: on kill).
	if not _floor_striking:
		_tag = 0
	# Whom it breaks out to, and the status it may carry, are read before its effect changes either.
	var beyond: Array[Node2D] = _outbreak_to(by, row, centre, reaction, outbreak) if outbreak > 0.0 else NOBODY
	var carried_left: float = status_left(row, reaction.status_id) if outbreak > 0.0 else 0.0
	var carried_strength: float = _strength_of(row, reaction.status_id) if outbreak > 0.0 else 0.0
	match reaction.effect:
		ReactionRow.Effect.CONSUME:
			_consume(by, row, reaction)
		ReactionRow.Effect.BURST:
			if reaction.consume_status:
				_remove_status(row, reaction.status_id)
			_burst(by, row, centre, reaction)
		ReactionRow.Effect.EXTEND:
			_extend(by, row, reaction)
		ReactionRow.Effect.SPREAD:
			_spread(by, row, centre, reaction)
		ReactionRow.Effect.REMOVE:
			_remove_status(row, reaction.status_id)
		ReactionRow.Effect.FREEZE:
			_remove_status(row, reaction.status_id)
			_freeze(by, row, reaction.duration)
		ReactionRow.Effect.CONDUCT:
			_remove_status(row, reaction.status_id)
			_conduct(by, row, centre, reaction, spell_tag)
	if outbreak > 0.0:
		_outbreak(by, centre, reaction, outbreak, beyond, carried_left, carried_strength)
		_give_scratch()
	_tag = spell_tag
	_tell_reacted(by, node, reaction.reaction_id)


## The bodies a reaction on `row` breaks out to (`HitProfile.outbreak`): `by`'s other foes within `reach`, but those
## its own circle strikes already and those that reacted a moment ago (`REACTION_WAIT`), so nobody is struck twice.
## Nobody once `by` is gone: whose friend a body is can no longer be told. A scratch list: give it back.
func _outbreak_to(by: int, row: int, centre: Vector2, reaction: ReactionRow, reach: float) -> Array[Node2D]:
	var near: Array[Node2D] = _take_scratch()
	var team: int = _team(by) if by >= 0 else ActorsScript.NONE
	if projectiles == null or team == ActorsScript.NONE:
		return near
	var own_circle: Array[Node2D] = _take_scratch()
	if reaction.radius > 0.0:
		projectiles.targets_in(centre, reaction.radius, projectiles.hits_of(by), own_circle)
	projectiles.targets_in(centre, reach, projectiles.hits_of(by), near)
	var kept: int = 0
	for node in near:
		var other: int = _row_of_node(node) if is_instance_valid(node) else ActorsScript.NONE
		if other == ActorsScript.NONE or other == row or other == by or _react_wait[other] > 0.0 or not ActorsScript.is_foe(team, _aim_team(other)):
			continue
		var at: int = other * STATUS_COUNT
		if (reaction.effect != ReactionRow.Effect.CONDUCT or _status_left[at + ST_SOAK] > 0.0) and own_circle.has(node):
			continue
		near[kept] = node
		kept += 1
	near.resize(kept)
	_give_scratch()
	return near


## The reaction strikes each of `nodes` once (`_outbreak_to`), by what it does (`ReactionRow.Effect`): its damage
## and its pull toward the `centre`, or what it does to a status; a spread's status as it was on the body it began
## on (`left` seconds of `strength`). A barrier keeps out what is no hit (a hit spends it, as ever). Each is shown as the reaction, and none of it is one more `on reaction`.
func _outbreak(by: int, centre: Vector2, reaction: ReactionRow, reach: float, nodes: Array[Node2D], left: float, strength: float) -> void:
	if nodes.is_empty():
		return
	if events != null:
		events.cue_shown.emit(by, OUTBREAK_CUE, centre, Vector2.RIGHT, reach, Color.WHITE, 0)
	var strikes: bool = reaction.effect == ReactionRow.Effect.CONSUME or reaction.effect == ReactionRow.Effect.BURST or reaction.effect == ReactionRow.Effect.CONDUCT
	for node in nodes:
		var row: int = _row_of_node(node) if is_instance_valid(node) else ActorsScript.NONE
		if row == ActorsScript.NONE or _is_down(row) or (not strikes and (_blocks(row) or _passes(by, row))):
			continue
		_react_wait[row] = REACTION_WAIT
		if events != null:
			_tell_reaction(by, reaction.reaction_id, _position_of(node) + _hurt_offset[row])
			# A listener may have changed the registrations.
			row = _row_of_node(node) if is_instance_valid(node) else ActorsScript.NONE
			if row == ActorsScript.NONE:
				continue
		match reaction.effect:
			ReactionRow.Effect.CONSUME:
				_consume(by, row, reaction)
			ReactionRow.Effect.BURST, ReactionRow.Effect.CONDUCT:
				var toward: Vector2 = (centre - _position_of(node)).normalized() if reaction.pull > 0.0 else Vector2.ZERO
				_hit(by, row, reaction.damage, toward, reaction.pull, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))
			ReactionRow.Effect.EXTEND:
				if reaction.status_id == CHILL or status_left(row, reaction.status_id) > 0.0:
					_extend(by, row, reaction)
				else:
					_apply_status_row(by, row, reaction.status_id, reaction.duration, reaction.strength * STATUS_STRENGTH_PER_POWER[STATUS_AT[reaction.status_id]])
			ReactionRow.Effect.SPREAD:
				_apply_status_row(by, row, reaction.status_id, left, strength)
			ReactionRow.Effect.REMOVE:
				_remove_status(row, reaction.status_id)
			ReactionRow.Effect.FREEZE:
				_remove_status(row, reaction.status_id)
				_freeze(by, row, reaction.duration)
		_tell_reacted(by, node, reaction.reaction_id)


## CONSUME: the status goes for the reaction's damage, `FROZEN_BONUS` times it on a frozen body, which thaws.
func _consume(by: int, row: int, reaction: ReactionRow) -> void:
	var amount: float = reaction.damage
	if _status_left[row * STATUS_COUNT + ST_FREEZE] > 0.0:
		amount *= FROZEN_BONUS
		_remove_status(row, CHILL)
	_remove_status(row, reaction.status_id)
	_hit(by, row, amount, Vector2.ZERO, 0.0, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))


## The reaction `reaction_id` set off by `by` at `at`, by the shot `_slot`: its row first, for the
## drawing (`HitTable.ROW_REACTION`, perf plan H3d: Feel's look after the tick, with the shot's spell
## tag and look read now, while the shot is in its slot), named while `reaction_triggered` is told.
func _tell_reaction(by: int, reaction_id: StringName, at: Vector2) -> void:
	var rows: HitTable = _view_rows()
	var outer: int = rows.told if rows != null else -1
	if rows != null:
		var spell: int = projectiles.get_tag_of(_slot) if _slot >= 0 else 0
		rows.told = rows.write_reaction(by, reaction_id, at, _slot, spell, projectiles.get_look_of(_slot) if _slot >= 0 else 0)
	events.reaction_triggered.emit(by, reaction_id, at, _slot)
	if rows != null:
		rows.told = outer


## `by`'s discharge jumped from `from` to `to`: its row first (`HitTable.ROW_ARC`, perf plan H3d),
## named while `discharge_arc` is told.
func _tell_arc(by: int, from: Vector2, to: Vector2) -> void:
	var rows: HitTable = _view_rows()
	var outer: int = rows.told if rows != null else -1
	if rows != null:
		rows.told = rows.write_arc(by, from, to)
	events.discharge_arc.emit(by, from, to)
	if rows != null:
		rows.told = outer


## The reaction `reaction_id` set off by `by` happened on `node`: the actor's own listeners (a prop's
## reactions, props W6) hear it directly, as `damaged`, once its effect is done (a prop that breaks
## on it still takes its damage and its burst still reaches the bodies round it).
func _tell_reacted(by: int, node: Node2D, reaction_id: StringName) -> void:
	if node is Actor and is_instance_valid(node):
		(node as Actor).reacted.emit(by, reaction_id)


## BURST: `reaction.damage` to every actor in the circle, the struck one included, and a pull
## toward the centre when the row has one.
func _burst(by: int, row: int, centre: Vector2, reaction: ReactionRow) -> void:
	if projectiles == null:
		_hit(by, row, reaction.damage, Vector2.ZERO, 0.0, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))
		return
	var near: Array[Node2D] = _take_scratch()
	# Less what `by`'s spells pass through (run loop RL7c), as every reaction's circle.
	var count: int = projectiles.targets_in(centre, reaction.radius, projectiles.hits_of(by), near)
	for i in count:
		var other_node: Node2D = near[i]
		if not is_instance_valid(other_node):
			continue
		var other: int = _row_of_node(other_node)
		if other == ActorsScript.NONE:
			continue
		var toward: Vector2 = (centre - _position_of(other_node)).normalized() if reaction.pull > 0.0 else Vector2.ZERO
		_hit(by, other, reaction.damage, toward, reaction.pull, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))
	_give_scratch()


## EXTEND: the status lasts longer and is stronger. A chilled actor freezes for the row's
## duration; a frozen one stays frozen that much longer. Every reaction adds its whole duration
## and strength (no cap: owner, 2026-11-09, "Caps are not logical"); REACTION_WAIT paces them.
func _extend(by: int, row: int, reaction: ReactionRow) -> void:
	var st: int = STATUS_AT.get(reaction.status_id, -1)
	if st < 0 or st == ST_FREEZE:
		return
	var at: int = row * STATUS_COUNT
	if st == ST_CHILL:
		_freeze(by, row, reaction.duration)
		return
	_status_left[at + st] += reaction.duration * (1.0 - _resist(row, st))
	_status_power[at + st] += reaction.strength


## The row `row` freezes for `seconds` more (EXTEND on a chill, FREEZE): its chill and stacks go, and
## a body not frozen yet is told it froze. The body's resist shortens it (boss plan OB7), a freeze
## as a chill.
func _freeze(by: int, row: int, seconds: float) -> void:
	var at: int = row * STATUS_COUNT
	var newly: bool = _status_left[at + ST_FREEZE] <= 0.0
	_status_left[at + ST_CHILL] = 0.0
	_status_power[at + ST_CHILL] = 0.0
	_chill_stacks[row] = 0
	_status_left[at + ST_FREEZE] += seconds * (1.0 - _resist(row, ST_FREEZE))
	if newly and _status_left[at + ST_FREEZE] > 0.0:
		var node: Node2D = _nodes[row]
		_tell_status(by, node, FREEZE)
		if _same(row, node):
			stagger.rescale(row, _most_health(row))
			stagger.froze(row)


## CONDUCT: `reaction.damage` to the struck row and to every other soaked body within the circle,
## each losing its soak, with an arc from the struck body to each (Feel draws a discharge's).
## Reaction damage, so it sets off no reaction (a charged body it strikes still discharges, static's
## rule, as a burst's strike does); the soaked bodies of every team, as a hit's.
func _conduct(by: int, row: int, centre: Vector2, reaction: ReactionRow, spell_tag: int = 0) -> void:
	var node: Node2D = _nodes[row]
	if projectiles != null:
		var near: Array[Node2D] = _take_scratch()
		var count: int = projectiles.targets_in(centre, reaction.radius, projectiles.hits_of(by), near)
		for i in count:
			var other_node: Node2D = near[i]
			if other_node == node or not is_instance_valid(other_node):
				continue
			var other: int = _row_of_node(other_node)
			if other == ActorsScript.NONE or _status_left[other * STATUS_COUNT + ST_SOAK] <= 0.0:
				continue
			_remove_status(other, SOAK)
			if events != null:
				var zapped: Vector2 = _position_of(other_node) + _hurt_offset[other]
				_tell_reaction(by, reaction.reaction_id, zapped)
				hit_stop.reaction(by, reaction.reaction_id, _slot)
				_tell_arc(by, centre, zapped)
				# A listener may have changed the registrations.
				other = _row_of_node(other_node)
			if other != ActorsScript.NONE:
				var landed: bool = _hit(by, other, reaction.damage, Vector2.ZERO, 0.0, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))
				# The body the Current ran to and hurt is struck as the hit of the spell that set it
				# off (the owner, 2026-11-25: its Siphon pays for it, whatever the carrier).
				if landed and spell_tag != 0 and events != null and is_instance_valid(other_node):
					events.reaction_struck.emit(by, reaction.reaction_id, other_node, spell_tag)
		_give_scratch()
	if _same(row, node):
		_hit(by, row, reaction.damage, Vector2.ZERO, 0.0, KIND_REACTION, null, false, TEAM_UNREAD, _reaction_wards(reaction))


## SPREAD: the status, as it is now, goes on every other actor in the circle.
func _spread(by: int, row: int, centre: Vector2, reaction: ReactionRow) -> void:
	var node: Node2D = _nodes[row]
	var left: float = status_left(row, reaction.status_id)
	var strength: float = _strength_of(row, reaction.status_id)
	if reaction.consume_status:
		_remove_status(row, reaction.status_id)
	if left <= 0.0 or projectiles == null:
		return
	var near: Array[Node2D] = _take_scratch()
	var count: int = projectiles.targets_in(centre, reaction.radius, projectiles.hits_of(by), near)
	for i in count:
		if near[i] != node and is_instance_valid(near[i]):
			var other: int = _row_of_node(near[i])
			if other != ActorsScript.NONE:
				apply_status(by, other, reaction.status_id, left, strength)
	_give_scratch()


## The number `apply_status` takes as strength for the status on the row `row`.
func _strength_of(row: int, status_id: StringName) -> float:
	var st: int = STATUS_AT.get(status_id, -1)
	if st < 0:
		return 0.0
	return _status_power[row * STATUS_COUNT + st] * STATUS_STRENGTH_PER_POWER[st]


## Switch `status_id` off on the row `row` (a frozen actor loses its freeze with its chill).
func _remove_status(row: int, status_id: StringName) -> void:
	var st: int = STATUS_AT.get(status_id, -1)
	if st < 0 or st == ST_FREEZE:
		return
	var at: int = row * STATUS_COUNT
	_status_left[at + st] = 0.0
	_status_power[at + st] = 0.0
	if st == ST_BURN:
		_burn_carry[row] = 0.0
	elif st == ST_CHILL:
		_chill_stacks[row] = 0
		_status_left[at + ST_FREEZE] = 0.0


# --- Requests ---

## A barrier for the caster's own actor (`wizard_shield_requested`), whoever it is.
func _on_wizard_shield_requested(caster: int, charges: int, seconds: float, tag: int) -> void:
	give_shield(caster, charges, seconds, tag)


## A carrier that hits nothing gave `target` a status (a portal's infusion): applied with no hit.
func _on_status_requested(caster: int, target: Node, status_id: StringName, duration: float, strength: float) -> void:
	if status_id != &"" and is_instance_valid(target):
		apply_status(caster, target, status_id, duration, strength)


## A wave carries `target` along `way` (`body_washed`): its push that way is raised to `speed` (less for
## a heavier body), never past it, whatever pushes it already. No hit: nobody's, and it slams nobody.
func _on_body_washed(target: Node, way: Vector2, speed: float) -> void:
	var row: int = _row_of_node(target) if is_instance_valid(target) else ActorsScript.NONE
	if row == ActorsScript.NONE or _air[row] != 0 or _is_down(row):
		return
	_knock[row] += way * maxf(speed / _mass(row) - _knock[row].dot(way), 0.0)


## The floor strikes `target` (`floor_strike_requested`, the floor's first slice: live water): a
## spell's hit of `element` for `damage` and no status of its own, as the hit of `caster` with the
## spell of `tag` (its power, its kills: `kill_landed` with that tag), so a soaked body sets off
## Current as under a bolt; and the kills of that Current are the lighter's too (the owner,
## 2026-11-25), unlike a bolt's reaction's.
func _on_floor_strike_requested(caster: int, target: Node, element: StringName, damage: float, tag: int) -> void:
	if element == &"" or damage <= 0.0 or target == null or not is_instance_valid(target):
		return
	_strike_floor(caster, _row_of_node(target), element, damage, tag)


## The floor strikes the body of `row` with `element` for `damage` as `caster`'s spell `tag`'s hit
## (`floor_strike_requested`).
func _strike_floor(caster: int, row: int, element: StringName, damage: float, tag: int) -> void:
	if row == ActorsScript.NONE or row < 0 or row >= _nodes.size() or not is_instance_valid(_nodes[row]) or _passes(caster, row):
		return
	var profile: HitProfile = _floor_hits.get(element)
	if profile == null:
		profile = HitProfile.new()
		profile.element_id = element
		profile.element_ids = [element] as Array[StringName]
		profile.kind = KIND_FLOOR
		_floor_hits[element] = profile
	profile.damage = damage
	var saved_tag: int = _tag
	var saved_slot: int = _slot
	var saved_spell: int = _hit_spell
	var saved_count: int = _hit_count
	_tag = tag
	_slot = -1
	_hit_spell = tag
	_hit_count = 1
	_floor_striking = true
	_apply_spell(caster, row, _position_of(_nodes[row]), profile, KIND_FLOOR)
	_floor_striking = false
	_tag = saved_tag
	_slot = saved_slot
	_hit_spell = saved_spell
	_hit_count = saved_count


func _on_pull_requested(caster: int, position: Vector2, radius: float, strength: float, _tag_of_card: int, to: Vector2) -> void:
	pull(caster, position, radius, strength, true, to)


func _on_well_pulled(caster: int, position: Vector2, reach: float, core_strength: float, edge_strength: float, _tag_of_card: int) -> void:
	pull_well(caster, position, reach, core_strength, edge_strength)


## A wizard of seat `player` went down: its statuses, push and barrier go, and shots fly past it
## (its target is removed) until it is revived. What hurt it last stays, for `downed_note_of`.
func _on_player_downed(player: int) -> void:
	# The game-wide stop of a downed wizard (online-ready N4).
	hit_stop.downed()
	var row: int = _seat_row_of(player)
	if row == ActorsScript.NONE:
		return
	_clear_state(row)
	if projectiles != null and is_instance_valid(_nodes[row]):
		projectiles.remove_target(_nodes[row])


func _on_player_revived(player: int, _reviver: int) -> void:
	var row: int = _seat_row_of(player)
	if row == ActorsScript.NONE:
		return
	_last_by[row] = EventsScript.NO_PLAYER
	_last_name[row] = ""
	_add_target(row)


# --- Time --------------------------------------------------------------------

## Move time on: statuses count down and burn, barriers fade, heavy hits slam into walls, and
## contact hurts. Called every physics frame; tests call it with fixed deltas. Knockback is not
## applied here (see the top).
func step(delta: float) -> void:
	_steps += 1
	_bind_hit_stop()
	hit_stop.step()
	var table: ActorsScript = _table()
	_follow_dormancy(table)
	if _barrier_due != 0:
		_give_start_barriers(table)
	# Drop bodies freed from outside (backwards: a freed row takes the last one in play's place).
	var n: int = _in_play - 1
	while n >= 0:
		if n < _in_play and not is_instance_valid(_nodes[_live[n]]):
			_free_row(_live[n])
		n -= 1
	_toucher_teams = 0
	# Every actor's team at once (`_team` for each row, written out: this runs for every body, every
	# step): the table's own array, so it is always current; read only.
	_teams = table.teams() if table != null else PackedInt32Array()
	var asleep: PackedByteArray = table.asleep if table != null else PackedByteArray()
	var stopped: StoppedTime = table.stopped if table != null and table.stopped.left > 0.0 else null
	for i in _in_play:
		var row: int = _live[i]
		if stopped != null and stopped.stands(_teams[row] if row < _teams.size() else ActorsScript.NONE):
			# Its time stands still (`StoppedTime`): nothing on it counts down, a push waits on it, and it
			# touches nobody.
			_pulled_at[row] += 1
			continue
		if row < asleep.size() and asleep[row] != 0:
			# Its place sleeps (connected biomes CB3): nothing of it counts down until it wakes.
			continue
		if _air[row] == AIR_GONE:
			# Faded out (`FadeAway`): what is on it stands still until it is back.
			continue
		_tick(row, delta)
		if _slam[row] > 0:
			_check_slam(row)
		if _contact_damage[row] > 0:
			_toucher_teams |= _team_bit(_teams[row] if row < _teams.size() else ActorsScript.NONE)
	_send_burns()
	_send_slams()
	if _toucher_teams != 0:
		_touch()
	_send_touches()


## Count one actor's statuses, barrier and contact wait down; burn collects whole points of
## damage for _send_burns().
func _tick(row: int, delta: float) -> void:
	# A count at 0 stays at 0: only the ones running are written (what is read is all of them).
	if _contact_left[row] != 0.0:
		_contact_left[row] = maxf(_contact_left[row] - delta, 0.0)
	if _shield_left[row] > 0.0:
		_shield_left[row] = maxf(_shield_left[row] - delta, 0.0)
		if _shield_left[row] == 0.0:
			_shield[row] = 0
			_send_barrier(row, Vector2.ZERO)
	var at: int = row * STATUS_COUNT
	# Burn deals its rate for the seconds it still had.
	var burning: float = _status_left[at + ST_BURN]
	if burning > 0.0:
		var burned: float = minf(delta, burning)
		_status_left[at + ST_BURN] = burning - burned
		_burn_carry[row] += _status_power[at + ST_BURN] * burned
		if burning - burned <= 0.0:
			_status_power[at + ST_BURN] = 0.0
		var whole: int = int(_burn_carry[row])
		if whole > 0:
			_burn_carry[row] -= float(whole)
			_due_node.append(_nodes[row])
			_due_by.append(_burn_by[row])
			_due_amount.append(whole)
	# Every other status counts down; one that runs out keeps no power (a chill no stacks either).
	for st in range(ST_BURN + 1, STATUS_COUNT):
		var left: float = _status_left[at + st]
		if left != 0.0:
			left = maxf(left - delta, 0.0)
			_status_left[at + st] = left
			if left == 0.0:
				_status_power[at + st] = 0.0
				if st == ST_CHILL:
					_chill_stacks[row] = 0
	# A slowed actor winds up slower: a chill stretches a wind-up, a freeze holds it
	# (docs/milestones/cast-timing.md). Here, where its statuses are, and not in its body's step:
	# every slowed caster's wind-ups are held back, stepped or not (a still prop's fuse; props W2).
	# Its pace after this step's count, as `_pace` reads it, written out; the row is its actor id,
	# which is its caster number in Spells.
	if spells != null and _body[row] == BODY_ACTOR:
		var pace: float = 1.0
		if _status_left[at + ST_FREEZE] > 0.0:
			pace = 0.0
		elif _status_left[at + ST_CHILL] > 0.0:
			pace = 1.0 - _status_power[at + ST_CHILL]
		if pace < 1.0:
			spells.hold_winds(row, delta * (1.0 - pace))
	if _react_wait[row] != 0.0:
		_react_wait[row] = maxf(_react_wait[row] - delta, 0.0)
	# The stagger meter drains, or its daze counts down (`CombatStagger.tick`).
	stagger.tick(row, delta)
	if reels.holds(row):
		_reel_in(row, delta)


## A carry ended (Plow, boss plan OB11, `carry_ended`): the body `target` carried by the card `tag`
## takes the pin its hit armed when `pinned`, else is shoved along `way` (zero: no shove) with the
## hit's push, ÷ its mass. The pin is dealt with the slams, after this step's loop (`_send_slams`):
## not the spell's own hit, so it sends no `kill_landed`. A carry whose hit Combat did not land arms
## nothing and does nothing here.
func _on_carry_ended(_caster: int, target: Node, _carrier: int, way: Vector2, pinned: bool, tag: int) -> void:
	var row: int = _row_of_node(target)
	if row == ActorsScript.NONE:
		return
	_carried_by[row] = ActorsScript.NONE
	if _pin_tag[row] != tag or tag == 0:
		return
	if pinned:
		_slam_due_node.append(_nodes[row])
		_slam_due_by.append(_pin_by[row])
		_slam_due_amount.append(_pin[row])
		_slam_due_tag.append(tag)
	elif way != Vector2.ZERO and _pin_push[row] > 0.0:
		_knock[row] = way.normalized() * _pin_push[row] / _mass(row)
		# A plow's shove staggers as a hit's does.
		stagger.rescale(row, _most_health(row))
		stagger.shove(row, _pin_push[row] / _mass(row))
	_pin[row] = 0
	_pin_tag[row] = 0
	_pin_push[row] = 0.0


## Deal the burn damage counted this step: quiet hits of kind `status`. After the loop, because
## hits can free rows.
func _send_burns() -> void:
	var sent: int = 0
	while sent < _due_node.size():
		var row: int = _row_of_node(_due_node[sent])
		if row != ActorsScript.NONE:
			_hit(_due_by[sent], row, _due_amount[sent], Vector2.ZERO, 0.0, KIND_STATUS, null, true, TEAM_UNREAD, BURN_WARDS)
		sent += 1
	_due_node.clear()
	_due_by.clear()
	_due_amount.clear()


## Count a heavy hit's slam: an actor knocked fast into a wall (a step ahead of it) takes the
## damage once. Rows are collected here and hit after the loop, as hits can free rows. A body that
## nothing moves (a kit actor with no Mover: a prop, props W4) is never knocked into a wall: its
## knock is never spent, so it would slam into whatever wall stood near, its own footprint too.
func _check_slam(row: int) -> void:
	if _slam[row] <= 0:
		return
	if _body[row] == BODY_ACTOR and (_nodes[row] as Actor).mover == null:
		_slam[row] = 0
		return
	var speed: float = _knock[row].length()
	if speed < SLAM_MIN_SPEED:
		_slam[row] = 0
		return
	if projectiles == null:
		return
	var from: Vector2 = _position_of(_nodes[row]) + _hurt_offset[row]
	var way: Vector2 = _knock[row] / speed
	var to: Vector2 = from + way * (HitShape.reach_toward(_hurt_half[row], _hurt_radius[row], way) + SLAM_REACH)
	if projectiles.grid().clip_to_walls(from, to) != to:
		_slam_due_node.append(_nodes[row])
		_slam_due_by.append(_slam_by[row])
		_slam_due_amount.append(_slam[row])
		_slam_due_tag.append(_slam_tag[row])
		_slam[row] = 0


## A slam is not the spell's own hit: no tag, so it sends no `kill_landed`. It is still the spell's
## for a barrier its Barrier card gave (`_hit_spell`), which lets it through.
func _send_slams() -> void:
	var saved_tag: int = _tag
	var saved_spell: int = _hit_spell
	_tag = 0
	var sent: int = 0
	while sent < _slam_due_node.size():
		var row: int = _row_of_node(_slam_due_node[sent])
		if row != ActorsScript.NONE:
			_hit_spell = _slam_due_tag[sent]
			_hit(_slam_due_by[sent], row, maxi(_slam_due_amount[sent], 1), Vector2.ZERO, 0.0, KIND_REACTION, null, false)
		sent += 1
	_tag = saved_tag
	_hit_spell = saved_spell
	_slam_due_node.clear()
	_slam_due_by.clear()
	_slam_due_amount.clear()
	_slam_due_tag.clear()


## Contact: every actor that touches (`_contact_damage`) hurts each actor of another team whose
## hurt shape its own overlaps (`_shapes_touch`) (never a prop of the world's: nobody's foe, `Actors.is_foe`), once per CONTACT_COOLDOWN per victim. Hits are queued and sent
## after the loops. The usual crowd (many touchers, a few wizards) is checked directly against
## live positions; past CONTACT_DIRECT victims each victim asks the grid what touches it.
func _touch() -> void:
	_victims.clear()
	_victim_team.clear()
	var team_rows: int = _teams.size()
	for i in _in_play:
		var row: int = _live[i]
		if _contact_left[row] > 0.0:
			continue
		var team: int = _teams[row] if row < team_rows else ActorsScript.NONE
		# Nobody's foe (the world's props: `Actors.is_foe`, written out, as a call a row costs more)
		# is touched by nobody.
		if team == ActorsScript.TEAM_WORLD or (_toucher_teams & ~_team_bit(team)) == 0 or _air[row] != 0 or not _can_hurt(row):
			continue
		_victims.append(row)
		_victim_team.append(team)
	if _victims.is_empty():
		return
	# A body carried by a toucher touches it wherever it rides in the pass (Plow, boss plan OB11).
	for v in _victims.size():
		var victim: int = _victims[v]
		var carrier: int = _carried_by[victim]
		if carrier != ActorsScript.NONE and _contact_damage[carrier] > 0 and _live_at[carrier] >= 0 and _contact_left[victim] <= 0.0 and carrier < team_rows and _teams[carrier] != _victim_team[v] and _toucher_teams & _team_bit(_teams[carrier]) != 0:
			_touched(victim, carrier)
	if _victims.size() <= CONTACT_DIRECT or projectiles == null:
		# The victims' hurt shapes once (nothing moves while contact is counted), and the box round
		# them all, a pixel wider: a toucher whose shape stays out of it touches none of them, so
		# most of a crowd is passed after one look at where it is.
		var victims: int = _victims.size()
		_victim_at.resize(victims)
		var low: Vector2 = Vector2.INF
		var high: Vector2 = -Vector2.INF
		for v in victims:
			var victim: int = _victims[v]
			var centre: Vector2 = _position_of(_nodes[victim]) + _hurt_offset[victim]
			_victim_at[v] = centre
			var spread: float = _hurt_radius[victim] + 1.0
			var box: Vector2 = _hurt_half[victim] + Vector2(spread, spread)
			low = low.min(centre - box)
			high = high.max(centre + box)
		for i in _in_play:
			var row: int = _live[i]
			if _contact_damage[row] <= 0 or _air[row] != 0:
				continue
			# `_position_of`, written out.
			var body: Node2D = _nodes[row]
			var at: Vector2 = (Actor.place_of(body) if TreeLater.in_play(body) else body.position) + _hurt_offset[row]
			var own: float = _hurt_radius[row]
			var own_half: Vector2 = _hurt_half[row]
			if at.x + own + own_half.x < low.x or at.y + own + own_half.y < low.y or at.x - own - own_half.x > high.x or at.y - own - own_half.y > high.y:
				continue
			var team: int = _teams[row] if row < team_rows else ActorsScript.NONE
			if _toucher_teams & _team_bit(team) == 0:
				continue
			for v in victims:
				var victim: int = _victims[v]
				if victim == row or _victim_team[v] == team or _contact_left[victim] > 0.0:
					continue
				var reach: float = own + _hurt_radius[victim]
				# Two shapes touch when one's centre is within both radii of the box of both halves
				# (`_shapes_touch`, written out; two circles' halves are none).
				var halves: Vector2 = own_half + _hurt_half[victim]
				var apart_sq: float = at.distance_squared_to(_victim_at[v]) if halves == Vector2.ZERO else HitShape.gap_sq(at - _victim_at[v], halves)
				if apart_sq <= reach * reach:
					_touched(victim, row)
		return
	var near: Array[Node2D] = _take_scratch()
	for v in _victims.size():
		var victim: int = _victims[v]
		var centre: Vector2 = _position_of(_nodes[victim]) + _hurt_offset[victim]
		# A circle asks the grid exactly; a box asks round its corners, and each one found is checked.
		var box: bool = _hurt_half[victim] != Vector2.ZERO
		var count: int = projectiles.targets_in(centre, HitShape.outer_radius(_hurt_half[victim], _hurt_radius[victim]), ProjectileManagerScript.ACTOR_LAYERS, near)
		for i in count:
			var row: int = _row_of_node(near[i])
			if row != ActorsScript.NONE and row != victim and _contact_damage[row] > 0 and _team(row) != _victim_team[v] and _toucher_teams & _team_bit(_team(row)) != 0 and (not box or _shapes_touch(victim, row)):
				_touched(victim, row)
				break
	_give_scratch()


## True when the hurt shapes of rows `a` and `b` overlap where they stand: two shapes (`HitShape`)
## overlap when one's centre is within both radii of the box of both halves.
func _shapes_touch(a: int, b: int) -> bool:
	var apart: Vector2 = _position_of(_nodes[a]) + _hurt_offset[a] - (_position_of(_nodes[b]) + _hurt_offset[b])
	var reach: float = _hurt_radius[a] + _hurt_radius[b]
	return HitShape.gap_sq(apart, _hurt_half[a] + _hurt_half[b]) <= reach * reach


## The toucher `row` touched `victim`: queue the hit and start the victim's wait.
func _touched(victim: int, row: int) -> void:
	_contact_left[victim] = CONTACT_COOLDOWN
	_touch_node.append(_nodes[victim])
	_touch_by.append(_cast_id(row))
	_touch_amount.append(_contact_damage[row])


## Send the contact hits counted this step (kind `shot`, credited to the toucher).
func _send_touches() -> void:
	var sent: int = 0
	while sent < _touch_node.size():
		var row: int = _row_of_node(_touch_node[sent])
		if row != ActorsScript.NONE:
			_hit(_touch_by[sent], row, _touch_amount[sent], Vector2.ZERO, 0.0, KIND_SHOT, null, false)
		sent += 1
	_touch_node.clear()
	_touch_by.clear()
	_touch_amount.clear()


# --- Rows --------------------------------------------------------------------

## Register `node` as a body of kind `body` (see `register_actor`). Its row is its own actor id;
## else `fallback` (an id the caller found for it); else one Combat opens with `team`, `ramp`
## and `seat`. Returns the row, or NONE.
func _register(node: Node2D, body: int, health: float, radius: float, half: Vector2, contact: int, offset: Vector2, fallback: int, team: int, ramp: int, seat: int) -> int:
	if node == null or not is_instance_valid(node):
		return ActorsScript.NONE
	var row: int = _row_of_node(node)
	if row == ActorsScript.NONE:
		var owned: bool = false
		row = _own_id_of(node)
		if row == ActorsScript.NONE:
			row = fallback
		if row == ActorsScript.NONE:
			var table: ActorsScript = _table()
			row = table.open(team, ramp, seat) if table != null else ActorsScript.NONE
			if row == ActorsScript.NONE:
				push_warning("Combat: the actor table is full, so %s cannot be hurt." % node.name)
				return ActorsScript.NONE
			table.set_node(row, node)
			owned = true
		if _body[row] != BODY_NONE:
			# The id's last body (a stale row of a node that left without unregistering).
			_free_row(row)
		_nodes[row] = node
		_node_id[row] = node.get_instance_id()
		_row_by_node[_node_id[row]] = row
		_owned[row] = 1 if owned else 0
		_live_at[row] = _live.size()
		_live.append(row)
		# In play: among the first `_in_play` (a body that rests is moved out at the next step).
		_swap_live(_in_play, _live.size() - 1)
		_in_play += 1
	_body[row] = body
	_health[row] = health
	_max_health[row] = health
	_contact_damage[row] = contact
	_hurt_radius[row] = radius
	_hurt_half[row] = half.max(Vector2.ZERO)
	_hurt_offset[row] = offset
	_clear_state(row)
	if body == BODY_ACTOR:
		# `home_actor_of(seat)` finds a wizard by its home seat, never by the seat's driven actor
		# (another one while it possesses).
		var home: ActorController = (node as Actor).home_controller
		if home != null and home.seat >= 0 and home.seat < PLAYER_SLOTS:
			_seat_row[home.seat] = row
	_forget_hits(row)
	# A body registered while it is in the air (its hurt shape back on mid-jump) is out of reach still.
	_air[row] = _reach_of(node as Actor) if body == BODY_ACTOR else 0
	_add_target(row)
	# Its stagger meter (`CombatStagger`), of its kind (`Actor.stagger_kind`); a plain body has none.
	stagger.open(row, (node as Actor).stagger_kind() if body == BODY_ACTOR else &"", body == BODY_ACTOR, _most_health(row))
	if body == BODY_ACTOR and events != null:
		# Its wards (RL7b), from its Inventory, which may have told them before the body was here.
		events.relics_asked.emit(row)
	return row


## A snapshot restored (online-ready N10, core/sim/snapshot.gd): the lookups from a body's node to
## its row (`_node_id`, `_row_by_node`) are set again from the rows' bodies, which may be other
## nodes now (a body made again).
func rebuild_derived() -> void:
	# The rows follow the restored table's dormancy at the next step, whatever its count.
	_dormancy_seen = -1
	_row_by_node.clear()
	_node_id.fill(0)
	for row: int in _live:
		var node: Node2D = _nodes[row]
		if node != null and is_instance_valid(node):
			_node_id[row] = node.get_instance_id()
			_row_by_node[_node_id[row]] = row
	# The wards (DERIVED, RL7b) asked again of every body's Inventory, from its bag as restored.
	_wards.fill(0)
	if events != null:
		events.relics_asked.emit(-1)
	hand_view()


## The row's body as a projectile target, unless it is down: on its layer (`_target_layer_of`), owned
## by the actor it casts as (or the actor it belongs to: `Actor.belongs_to`, a totem's caster), so
## those shots skip it.
func _add_target(row: int) -> void:
	if projectiles == null or _is_down(row) or _air[row] != 0 or _live_at[row] >= _in_play:
		# Down, in the air, or dormant (`_follow_dormancy`): no target.
		return
	var layer: int = _target_layer_of(row)
	var owner: int = _cast_id(row)
	if _body[row] == BODY_ACTOR and (_nodes[row] as Actor).belongs_to != ActorsScript.NONE:
		owner = (_nodes[row] as Actor).belongs_to
	# Its identity is the actor's key (N5): shots keep it, not the node's instance id.
	var table: ActorsScript = _table()
	var key: int = table.key_of(row) if table != null else 0
	projectiles.add_target(_nodes[row], _hurt_radius[row], layer, owner, _hurt_offset[row], key, _hurt_half[row])


## The target layer of the row's body: a seat's own wizard on its seat's layer (run loop RL7c, so the
## spells of a caster with a self or team ward pass it by, `ProjectileManager.passed_by`), another body
## of the wizards' team on LAYER_PLAYER, the rest on LAYER_ENEMY (the layers merge later).
func _target_layer_of(row: int) -> int:
	if _body[row] == BODY_ACTOR and (_nodes[row] as Actor).allies_pass:
		# A totem: its own side's spells pass through it (`ProjectileManager.own_post`).
		return ProjectileManagerScript.post_layer(_team(row))
	if _body[row] == BODY_ACTOR and (_nodes[row] as Actor).lies_flat():
		return ProjectileManagerScript.LAYER_LOW
	if _body[row] != BODY_ACTOR or _team(row) != ActorsScript.TEAM_WIZARDS:
		return ProjectileManagerScript.LAYER_ENEMY
	var home: ActorController = (_nodes[row] as Actor).home_controller
	if home != null and home.seat >= 0 and home.seat < PLAYER_SLOTS:
		return ProjectileManagerScript.seat_layer(home.seat)
	return ProjectileManagerScript.LAYER_PLAYER


## Whether what caster `by` casts passes through the row's body (run loop RL7c: a self or team ward of
## `by`'s, `ProjectileManager.passed_by`; or a body it spares, `spares_target`: a soul's summoner, a
## summoner's souls): no
## damage, status, push or hit of its lands there. The manager's targeting already passes it by;
## this is the rule for Combat's own effects (a status sent by hand, the floor's strike, a
## reaction's, a discharge's) and its last word on every hit.
func _passes(by: int, row: int) -> bool:
	if projectiles == null or by < 0:
		return false
	if not is_instance_valid(_nodes[row]):
		return false
	if projectiles.spares_target(by, _nodes[row]):
		return true
	var passed: int = projectiles.passed_by(by) | projectiles.own_post(by)
	return passed != 0 and (_target_layer_of(row) & passed) != 0


## `_live`'s entries `a` and `b` swapped, `_live_at` with them.
func _swap_live(a: int, b: int) -> void:
	if a == b:
		return
	var row_a: int = _live[a]
	var row_b: int = _live[b]
	_live[a] = row_b
	_live[b] = row_a
	_live_at[row_b] = a
	_live_at[row_a] = b


## The rows follow the actor table's dormancy (dormant pieces, gameplay/flow/README.md) when it changed
## since they last did (`Actors.dormancy_changes`: a laying, a restore): a dormant body's row moves
## after the rows in play, its projectile target dropped; one back in play moves among them, a target
## again (unless down or in the air, as any row). Walks every row, at a laying's next step alone; a
## row whose node was freed meanwhile is forgotten.
func _follow_dormancy(table: ActorsScript) -> void:
	if table == null or table.dormancy_changes == _dormancy_seen:
		return
	_dormancy_seen = table.dormancy_changes
	var at: int = 0
	while at < _live.size():
		var row: int = _live[at]
		if not is_instance_valid(_nodes[row]):
			_free_row(row)
			continue
		var dormant: bool = table.is_dormant(row)
		if at < _in_play and dormant:
			_in_play -= 1
			_swap_live(at, _in_play)
			_drop_reel(row)
			if projectiles != null:
				projectiles.remove_target(_nodes[row])
			# The row now at `at` is looked at next.
			continue
		if at >= _in_play and not dormant:
			_swap_live(at, _in_play)
			_in_play += 1
			_add_target(row)
		at += 1


## Forget the row: its target, its node and, if Combat opened it, its actor id. O(1), but
## while Reel draws somebody in (this body may be the caster).
func _free_row(row: int) -> void:
	var node: Variant = _nodes[row]
	if projectiles != null and is_instance_valid(node):
		projectiles.remove_target(node as Node2D)
	_row_by_node.erase(_node_id[row])
	var at: int = _live_at[row]
	if at < _in_play:
		# The last row in play takes its place, so the rows in play stay first.
		_in_play -= 1
		_swap_live(at, _in_play)
		at = _in_play
	_swap_live(at, _live.size() - 1)
	_live.resize(_live.size() - 1)
	_live_at[row] = -1
	if _owned[row] != 0:
		var table: ActorsScript = _table()
		if table != null and table.is_open(row):
			var holder: Node = table.node_of(row)
			if holder == null or holder == node:
				table.close(row)
	for seat in PLAYER_SLOTS:
		if _seat_row[seat] == row:
			_seat_row[seat] = ActorsScript.NONE
	_body[row] = BODY_NONE
	_owned[row] = 0
	_air[row] = 0
	_wards[row] = 0
	if projectiles != null:
		projectiles.set_pass_through(row, false, false)
	_nodes[row] = null
	_node_id[row] = 0
	_clear_state(row)
	stagger.clear(row)
	# Nobody is drawn on to a body that takes the id next.
	if reels.count > 0:
		for other: int in _live:
			if reels.caster_of(other) == row:
				_drop_reel(other)


## Statuses, push, barrier, reaction wait, slam and pin off.
func _clear_state(row: int) -> void:
	_clear_marks(row)
	var shielded: bool = _shield_left[row] > 0.0
	_shield[row] = 0
	_shield_left[row] = 0.0
	if shielded:
		_send_barrier(row, Vector2.ZERO)
	_shield_tag[row] = 0
	_shield_spares[row] = 0


## Who hit it last, and with what: nobody; and its own touch hurts again at once.
func _forget_hits(row: int) -> void:
	_contact_left[row] = 0.0
	_last_by[row] = EventsScript.NO_PLAYER
	_last_kind[row] = &""
	_last_name[row] = ""


## What others put on it off, all but its barrier (`_clear_state`).
func _clear_marks(row: int) -> void:
	_knock[row] = Vector2.ZERO
	for st in STATUS_COUNT:
		_status_left[row * STATUS_COUNT + st] = 0.0
		_status_power[row * STATUS_COUNT + st] = 0.0
	_burn_carry[row] = 0.0
	_burn_by[row] = EventsScript.NO_PLAYER
	_static_by[row] = EventsScript.NO_PLAYER
	_chill_stacks[row] = 0
	_react_wait[row] = 0.0
	_slam[row] = 0
	_slam_by[row] = EventsScript.NO_PLAYER
	_slam_tag[row] = 0
	_pin[row] = 0
	_pin_by[row] = EventsScript.NO_PLAYER
	_pin_tag[row] = 0
	_pin_push[row] = 0.0
	_carried_by[row] = ActorsScript.NONE
	reels.let_go(row)
	# The meter empties, its kind kept (`CombatStagger.empty`); `_free_row` forgets its kind.
	stagger.empty(row)


## Whether Combat holds nothing of the actor `id` but what registering it set (a prop as its layout
## placed it, `FarProps`): no hit, status, push, barrier, pin or slam. True with no row at all.
func is_untouched(id: int) -> bool:
	if id < 0 or id >= ACTORS or _body[id] == BODY_NONE:
		return true
	if _health[id] != _max_health[id] or _last_by[id] != EventsScript.NO_PLAYER or _last_kind[id] != &"" or _air[id] != 0:
		return false
	if _knock[id] != Vector2.ZERO or _contact_left[id] != 0.0 or _react_wait[id] != 0.0 or _burn_carry[id] != 0.0 or _chill_stacks[id] != 0:
		return false
	if _shield[id] != 0 or _shield_left[id] != 0.0 or _slam[id] != 0 or _pin[id] != 0 or _carried_by[id] != ActorsScript.NONE or reels.holds(id):
		return false
	for st in STATUS_COUNT:
		if _status_left[id * STATUS_COUNT + st] != 0.0:
			return false
	return stagger.is_empty(id)


## The row of `actor`: an actor id (the row itself, or the row of the body that casts under that
## id) or a node. NONE when not registered.
func _row_of(actor: Variant) -> int:
	if actor is int:
		var id: int = actor
		if id < 0 or id >= ACTORS:
			return ActorsScript.NONE
		if _body[id] != BODY_NONE:
			# A body freed since the last step is no actor any more.
			return id if is_instance_valid(_nodes[id]) else ActorsScript.NONE
		# A body registered before it opened its own actor (an enemy that casts, until G6).
		var table: ActorsScript = _table()
		var node: Node = table.node_of(id) if table != null else null
		return _row_of_node(node) if node != null else ActorsScript.NONE
	if actor is Object:
		return _row_of_node(actor)
	return ActorsScript.NONE


## The row of a node (a freed one, or one not registered: NONE). Takes a Variant, so a freed
## node can be asked about.
func _row_of_node(node: Variant) -> int:
	if not is_instance_valid(node):
		return ActorsScript.NONE
	return _row_by_node.get((node as Object).get_instance_id(), ActorsScript.NONE)


## True while the row still holds `node`.
func _same(row: int, node: Node2D) -> bool:
	return _body[row] != BODY_NONE and _nodes[row] == node


## The body's own actor id, or NONE (see OWN_ID_PROPERTIES).
func _own_id_of(node: Node2D) -> int:
	if node is Actor:
		var id: int = (node as Actor).id
		return id if id >= 0 and id < ACTORS else ActorsScript.NONE
	for property in OWN_ID_PROPERTIES:
		var value: Variant = node.get(property)
		if value is int and (value as int) >= 0 and (value as int) < ACTORS:
			return value as int
	return ActorsScript.NONE


## The actor the row's body casts as: the row, or for a row Combat opened, the actor its body
## opened since (an enemy's `caster`, until G6).
func _cast_id(row: int) -> int:
	if _owned[row] == 0:
		return row
	var value: Variant = _nodes[row].get(&"caster") if is_instance_valid(_nodes[row]) else null
	return value as int if value is int and (value as int) >= 0 else row


## True while a hit can hurt the row's body: it is there, not down, dying or protected (a kit
## Actor), or has health left (a plain body).
func _can_hurt(row: int) -> bool:
	if not is_instance_valid(_nodes[row]):
		return false
	var node: Node2D = _nodes[row]
	match _body[row]:
		BODY_ACTOR:
			var kit: Actor = node as Actor
			if kit.is_down() or kit.is_dying():
				return false
			var life: Health = kit.health_hit()
			return life == null or (not life.is_depleted() and not life.is_protected())
	return _health[row] > 0


func _can_heal(row: int) -> bool:
	if not is_instance_valid(_nodes[row]) or _is_down(row):
		return false
	var node: Node2D = _nodes[row]
	match _body[row]:
		BODY_ACTOR:
			var kit: Actor = node as Actor
			return not kit.is_dying() and (kit.health_hit() == null or not kit.health_hit().is_depleted())
		BODY_PLAIN:
			return _health[row] > 0
	return true


## True while the row's body is down (a kit Actor held down: a downed wizard).
func _is_down(row: int) -> bool:
	if not is_instance_valid(_nodes[row]):
		return false
	var node: Node2D = _nodes[row]
	match _body[row]:
		BODY_ACTOR:
			return (node as Actor).is_down()
	return false


## Whom the row aims at (its actor's team), NONE when unknown.
func _team(row: int) -> int:
	var table: ActorsScript = _table()
	return table.team_of(row) if table != null else ActorsScript.NONE


## The team aim sees the row `row` on (`Actors.aim_team_of`): the world's for a body lying in wait.
func _aim_team(row: int) -> int:
	var table: ActorsScript = _table()
	return table.aim_team_of(row) if table != null else ActorsScript.NONE


## A team as one bit (NONE is bit 0).
func _team_bit(team: int) -> int:
	return 1 << clampi(team + 1, 0, 30)


## The seat (0-3) that drives the actor `actor`, or Actors.NONE.
func _seat_of(actor: int) -> int:
	var table: ActorsScript = _table()
	return table.seat_of(actor) if table != null else ActorsScript.NONE


## The row of the actor whose home controller has seat `seat`, or NONE.
func _seat_row_of(seat: int) -> int:
	if seat < 0 or seat >= PLAYER_SLOTS:
		return ActorsScript.NONE
	return _seat_row[seat]


## Hand hit-stop the services it holds and stops through: Combat's actor table and projectile
## manager, its registry (else the Registry autoload: a test world built out of the tree has the
## game's content all the same), and the game's sim. At setup and at each step, since a test may
## set them after; the sim once Combat is in the game's tree (a test hands its own).
func _bind_hit_stop() -> void:
	var content: RegistryScript = registry
	if content == null and _found_registry != null and is_instance_valid(_found_registry):
		content = _found_registry
	hit_stop.bind(_table(), projectiles, content)
	stagger.bind(spells, events)
	if hit_stop.sim == null and is_inside_tree():
		hit_stop.sim = Sim.found(self)


## The actor table: `actors`, else the projectile manager's, else the `Actors` autoload, else
## a table of Combat's own.
func _table() -> ActorsScript:
	if actors != null:
		return actors if is_instance_valid(actors) else null
	if projectiles != null and is_instance_valid(projectiles):
		var shared: ActorsScript = projectiles.actor_table()
		if shared != null:
			return shared
	if not _services_found:
		# A Combat never set up (a test's, out of the tree): found once, here. The game's is set up
		# in its `_ready`, before it joins the Tick, so its steps never look.
		find_services()
	return _auto_table if _auto_table != null and is_instance_valid(_auto_table) else null


## The services Combat falls back on, found once as it is set up (`setup`), never in the tick's
## steps (perf plan change 4): the Registry autoload (a test world built out of the tree has the
## game's content all the same) and the Actors autoload, else a table of Combat's own.
func find_services() -> void:
	_services_found = true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root: Window = tree.root if tree != null else null
	_found_registry = root.get_node_or_null(^"Registry") as RegistryScript if root != null else null
	if _auto_table == null or not is_instance_valid(_auto_table):
		_auto_table = root.get_node_or_null(^"Actors") as ActorsScript if root != null else null
		if _auto_table == null:
			_auto_table = ActorsScript.new()
			add_child(_auto_table)


## A cleared scratch list for a grid query, one per nesting depth. Give it back with
## `_give_scratch` before returning.
func _take_scratch() -> Array[Node2D]:
	if _pool_depth >= _pool.size():
		var fresh: Array[Node2D] = []
		_pool.append(fresh)
	var list: Array[Node2D] = _pool[_pool_depth]
	_pool_depth += 1
	list.clear()
	return list


func _give_scratch() -> void:
	_pool_depth -= 1
	(_pool[_pool_depth] as Array).clear()


func _position_of(node: Node2D) -> Vector2:
	return Actor.place_of(node) if TreeLater.in_play(node) else node.position
