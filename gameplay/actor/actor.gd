class_name Actor
extends Node2D
## An actor (actors G4, docs/milestones/M2-actors.md, "The actor"): anything that acts, a wizard
## or an enemy, as one kind of body built from components. This is the root script of an actor
## scene. A wizard and an enemy differ only in which components they have and which controller
## drives them.
##
## Identity: when the actor is ready (and each time it re-enters the tree) it opens an id in the
## actor table (`core/actors`) with its `ramp` and its driver's team and seat, and closes it when
## it leaves the tree. `id`, `ramp`, `team()` and `seat()` (-1 when no seat drives it). No code may
## assume an id is a seat.
##
## Components: found once in `_ready` among the children, at most one of each kind, none required:
## `health` (Health), `hurtbox` (Hurtbox), `contact` (Contact), `mover` (Mover), `caster`
## (Caster), `inventory` (Inventory: what it holds, never stepped; items I3; the actor adds one when
## its scene has none, so every actor has one, items I8), `footprint` (Footprint: the ground it stands on; the actor adds one with the default
## circle when its scene has none, so every actor has one), `stats` (Stats: its power, mass, spell
## scale and resists, boss plan OB7; added as the footprint is when its scene has none, never
## stepped), `state_triggers` (PropStateTriggers: a prop's states,
## props W6; never stepped, it hears its body), plus any number of looks (ActorLook)
## and the first ActorController, its `home_controller`. Its `damage_numbers` (DamageNumbers,
## props W5) are a look too, added the same way when its scene has none, so every actor shows its
## hits; they hear its hits and are never stepped. Components reach each other only through the actor, never by node path.
##
## Controllers: `controller` is the one driving it now: its home controller, a guest handed over
## by `drive` (possess, G9), or none. `release` gives the guest back. A controller drives one actor
## at a time: `drive` takes it off the actor it drove before (that one stands with none), so its
## signals are never bound twice and a seat's events only come from the actor it drives. Every
## change of driver tells the actor table the new team and seat at once. With no controller the
## body stands, aims where it last aimed and casts nothing; its team is its home controller's, and
## with none at all `idle_team`.
##
## Possess (G9, `possession.gd`): the actor hears `possess_requested` for its own id and starts a
## `Possession` by the caster's body's controller; it steps the one holding it (`possessed_by`)
## before its controller thinks, and ends it when it dies or leaves the tree. Its home controller's
## possessions end when the body leaves the tree with it; when the body dies, a home controller
## that is away possessing goes on (it moves to the body's parent) until its last one ends.
##
## The body's points: `body_offset` (the hurt circle's centre and the orbit anchor), `aim_pivot()`
## (the hand, `hand_offset` above the feet: the aim, the staff and the shot line up from it),
## `muzzle_position()` (the staff tip, `reach()` from the hand along the aim: the tip of the staff
## on show, else `staff_reach`; an imp's reach is 0, so its spells start at its body) and `aim` (unit length).
##
## The step, in this order: the intent's presses are spent, Health counts its protection down,
## the controller thinks (writes `intent`), the aim follows the intent, the Caster steps (mana,
## anchor and aim to the systems, the casts asked for), the Mover steps (sets `velocity`), the
## Hurtbox follows down and up, the looks step (read only), and a home controller that is away
## (it drives another actor, or another controller drives this one) watches its body
## (`ActorController.watch_home`, read only). The tick then moves the body by its `velocity`
## (`move`). Tests call `step(delta)` with fixed deltas and move the body themselves.
##
## Still (props W2, docs/milestones/props.md): a body that no controller drives and that has no
## Mover is still (and keeps no time: a prop with a `timer` row is stepped, props' fountain). Nothing
## it does changes from tick to tick, so the Tick never steps it
## (`Actors.still`, set when its id opens and at every change of driver, `_tell_driver`): a prop.
## Hits still land on it (Combat writes its health and statuses), its casts still go (a trigger's,
## or a possessor's: a possession gives it a driver, and it is stepped while that lasts), and a
## slowed actor's wind-ups are held back by Combat, not by its step. What only a step does is not
## done for it: its pools do not refill, and it takes no hit-stop hold or protection.
##
## Resting (props W2): the state hash sums up a still body that is as it was made as a few values
## (`rest_leaf`): its health full, not down, dying or leaving, and every component as made
## (`ActorComponent.at_rest`, false unless a component says). Only the hash does; a snapshot saves
## every body whole.
##
## The move (online-ready N6): `move(delta)` slides the body, its footprint's circle (`wall_radius`),
## along the walls (the room's, the solid shots' and the footprints', the projectile manager's
## wall grid, `RoomGrid.slide_body`), the same to the bit on every machine; `velocity` is then what it
## moved by over the step, so a body against a wall keeps only its slide. Actors walk through each
## other (Combat's push parts them); spells find them by their hurt circles. No physics engine.
## A bridge's mouth (connected biomes CB2) stops a body as a wall unless a wizard drives it
## (`passes_mouths`). Where the move left it, its circle tells every actor whose touch area it overlaps (`touched`,
## `Actors.touching`: a dust heap walked into, boss plan OB5). In a room with holes the move is slid
## in two parts (hub rework HR-H1, `RoomGrid.walk_body`): what crosses holes, then its own walk, which
## stops at a hole's lip. A Void Step's wearer (`Mover.walks_void`) walks the void between a biome's
## pieces as floor (`RoomGrid.walk_mask`), its built walls as anyone's and a room's holes as the void; on the dark outside
## every piece it is in no place (`room` NO_PLACE; off a slab inside a piece's rectangle, that piece's),
## and if the relic comes off over the void it falls (`_off_void`), once landed if it was in the air;
## downed there, it drifts back to the last floor it stood on (VOID_DRIFT_SPEED).
##
## Falls (hub rework HR-H2, docs/milestones/hub-rework.md, "Holes" 4 and 5): right after its move, a
## body that walks whose centre is over a hole and that crosses nothing (no move of its Mover left,
## nothing done to it this tick, not held by a local stop) falls (`body_fell`): its moves end
## answered where it is, and for `HoleRules.FALL_SECONDS` (`fall_left`) it is down to everything that
## asks (`is_down`: its hurt shape, casting, its orbits and beams, touches, the AI's targets, reviving
## others), though not downed (`is_downed`, the Downed component's state). Then a wizard (a seat's
## own body) comes back on its last ground (`ground`: where it last stood with no hole near, kept each
## move; forgotten when it is `placed`; with none, the nearest ground), pays its fall in Combat
## (`Combat.take_fall`), is protected for `HoleRules.RETURN_PROTECTION` and tells `body_returned`;
## anything else dies of it through Combat (`Combat.die_of_fall`, its killer whoever last hit or
## pulled it as it fell, `fell_by`). A boss never falls: a move that leaves it over a hole puts it on
## the nearest ground instead. A body downed over a hole falls too, and comes back still down. All of
## it is state, so Feel draws the fall from it (`fall_share`) on a machine that joins mid-fall.
##
## Spawning (enemy spawning EA1, docs/milestones/enemy-spawning.md, "The simulation"): a body Flow
## stands with `spawn(seconds, style)` (set before it is added to the tree) is not there yet for
## `spawn_left` seconds: it is down to everything that asks (`is_down`: its hurt shape is never
## registered, so it can't be hurt, targeted or possessed, and its contact damage starts only once it
## has landed), it neither touches nor is touched (`_touch`, both ways), and its step holds it: the
## timer counts down and the hurt shape follows, then it returns before its phases, possession,
## controller, caster and mover (its intent cleared, `velocity` zero), and the tick does not `move` it
## (no slide, no ground check, so a spawn never turns into a fall). The tick its timer runs out it
## steps as a standing body. All of it is state (`spawn_left`, `spawn_seconds`, `spawn_style`), so Feel
## draws the spawn from it (`spawn_share`, `SpawnLook.style_for`) on a machine that joins mid-spawn.
## A body already in play that spawns in anew (a wizard arriving: `MapTeleport.arrive`) keeps its row in
## Combat, out of reach until it lands (`Combat.arrives`), so its barrier comes with it.
## A boss with an entrance (`wait_to_enter`, `BossEntrance`) spawns the same way, but its timer stands
## until Flow wakes it (`spawn_waits`).
##
## Data: `data` (an `EnemyBase`) is applied to the components in `_ready`, before they are set up:
## health (times `stat_scale`, the room's scale, and by the players in play, `players`), walking speed, contact damage, staff, cards and
## mana. Data with no staff or no cards leaves the actor without a caster (an enemy that only chases).
##
## Local stop: while `Actors.hold(id, seconds)` holds it (Feel's hit-stop, which holds only the
## bodies in a hit), `step` does nothing and the body stands still; its looks step once at the
## start (no time passing), so the stop shows the moment of the hit.
##
## Down and out: `is_down()` is true while a Downed component (gameplay/player, G7) holds the actor
## down (`set_down`, `is_downed`), while it falls (`is_falling`) or while it spawns in (`is_spawning`); `die(killer)` sends the local `died` and frees the actor. When its Health is
## used up the actor dies, unless something downs it instead (`downable`).
##
## Services are the autoloads (`Events`, `Combat`, `Projectiles`, `Spells`, `Actors`), found by
## node path when the actor enters the tree; tests set them before adding the actor. Nothing here
## allocates in `step`.

const EventsScript := preload("res://core/events/events.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")

## Its own signals. They are an object's that is no Node, so a step may send and connect them on the
## tick's thread, which the engine refuses of a Node in the tree (gameplay/actor/README.md, "A body's
## own signals"). Each is read through the property of its name below (`died.emit(...)`,
## `died.connect(...)`), never by name on the node; the script's own sends go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter).
class Signals extends RefCounted:
	## The actor died (`die`); `killer` is who landed the last hit (an event's player, or -1).
	signal died(killer: int)
	## Combat hurt this actor: sent with every `damage_dealt` that names it, right after it, for the
	## actor's own components and controller (`by` is the attacker's actor id or -1; `element` the
	## hit's first element, `&""` for a plain one). Listening here instead of on the bus keeps a hit to
	## this actor's listeners: a bus listener per enemy was called for every hit on anyone
	## (performance pass, 2026-10-28). An invincible actor's hits are sent too (they take nothing).
	signal damaged(by: int, amount: float, element: StringName)
	## Combat healed this actor by `amount` (what it gained) from the actor `by`: for its own listeners,
	## as `damaged`.
	signal healed(by: int, amount: float)
	## Combat put the status `status` on this actor from the actor `by` (with every `status_applied` that
	## names it): for its own listeners, as `damaged` (a prop's triggers, props W6).
	signal status_gained(by: int, status: StringName)
	## One of Combat's reactions between statuses, `reaction` (&"shatter"), happened on this actor, set
	## off by the actor `by` (with its `reaction_triggered`): for its own listeners, as `damaged`.
	signal reacted(by: int, reaction: StringName)
	## The body `by`, which walks, overlaps this actor's touch area (`Actors.set_touch_area`) after its
	## move this tick (boss plan OB5: a prop's `touched` trigger), told by that body (`move`): for its own
	## listeners, as `damaged`.
	signal touched(by: int)
	## It stands: its spawn is over (`spawn`, `wait_to_enter`), told as it lands.
	signal landed()
	## The body's own, heard by itself as a view hears (`ViewLater`: after the tick's steps): `look`
	## joins its looks (`add`) or leaves them (`add_look`, `remove_look`). A step changes no list the
	## frame's looks pass walks and sets up no look (perf plan T4-11e).
	signal look_asked(look: ActorLook, add: bool)
	## The body's own, heard by itself as a view hears (`ViewLater`): its looks are set up
	## (`_set_up_looks`). Sent by `_set_up` in the Tick's steps (a body entering play there), so the
	## looks are set up at the close, on the main thread, never in a step (perf plan T4-11i).
	signal looks_asked()


## Not state: the object of its signals (`Signals`), made with it and kept for as long as it lives; a
## listener's connection is to that object.
var _signals: Signals = Signals.new()
var died: Signal:
	get:
		return _signals.died
var damaged: Signal:
	get:
		return _signals.damaged
var healed: Signal:
	get:
		return _signals.healed
var status_gained: Signal:
	get:
		return _signals.status_gained
var reacted: Signal:
	get:
		return _signals.reacted
var touched: Signal:
	get:
		return _signals.touched
var landed: Signal:
	get:
		return _signals.landed
var look_asked: Signal:
	get:
		return _signals.look_asked
var looks_asked: Signal:
	get:
		return _signals.looks_asked

## Not state: services, caches and scratch, set up again (core/sim/README.md); its components' list,
## found again from its children (`_find_components`; each component is walked as its member).
## The touch areas it overlapped after its last move (`_touch`), scratch.
const DERIVED: Array[StringName] = [&"_signals", &"events", &"combat", &"projectiles", &"spells", &"actors", &"registry", &"sim", &"_components", &"_touching", &"_velocity", &"views_later", &"views_later_for", &"downed", &"_entered_early", &"_left_early", &"_play_parent", &"_play_parent_xforms", &"play_parent_asks", &"_set_up_early", &"_closing_place", &"_closing_due", &"_rest_parent", &"_resting", &"_aside", &"_join_order", &"_joins"]
## Not state: what only the drawing reads and writes (core/sim/README.md).
const VIEW: Array[StringName] = [&"_looks", &"damage_numbers", &"seen", &"seen_back", &"write_back_views", &"swap_views", &"_take_into", &"retake_view_shape", &"take_drawn", &"_mark_node_moved", &"_quiet_takes", &"_taken_place", &"_taken_health", &"_under_body", &"view_due", &"write_view", &"_hand_look_time", &"write_views", &"_look_time", &"_look_ticked", &"_looks_later", &"_stop_ticked", &"_stop_due", &"_on_look_asked", &"_set_up_looks", &"_stops_ticked", &"_stop_ids", &"_hand_stops", &"_unmark_stop", &"_play_stops", &"step_looks_due", &"_on_screen", &"step_all_looks", &"looks_due", &"gd_looks_due", &"_due_ids", &"_due_seconds", &"looks_native", &"_NO_CELL_POINTS", &"_NO_CELL_COUNTS"]
## State as who it points at: the controller driving it now, which may be another body's (a
## possessor's, `possession.gd`). Its own controller's state is walked through `home_controller`,
## and who drives what is the controller's `driving`.
const REFS: Array[StringName] = [&"controller", &"partners", &"half_of"]
## The most seconds of ticks its looks catch up at once (`step_looks_due`): a body back on screen
## after a long while off it plays a moment, not all of it.
const LOOK_TIME_MOST: float = 0.25
## The frame's looks pass's lists (`step_all_looks`: grown, never shrunk), no views (not split), and
## whether `looks_due` runs the native module's kernel when it is loaded (tests compare the two).
static var _due_ids: PackedInt32Array = PackedInt32Array()
static var _due_seconds: PackedFloat64Array = PackedFloat64Array()
static var looks_native: bool = true
const NO_VIEWS: Array[Transform2D] = []
static var _NO_CELL_POINTS: PackedVector2Array = PackedVector2Array()
static var _NO_CELL_COUNTS: PackedInt32Array = PackedInt32Array()
## The run's chance's purpose for how many coins an enemy carries when its data gives a range
## (`EnemyBase.coins_most`), keyed by its actor key: one roll a body.
const COINS_PURPOSE: StringName = &"coins_carried"
## How far off screen (pixels) a body's looks are still stepped: a body walking in is drawn as it is.
const ON_SCREEN_MARGIN: float = 96.0

## The colour ramp of its spells: 0-3 the hat colours, 4 the enemy ramp.
@export var ramp: int = ActorsScript.RAMP_ENEMY
## The team it keeps while no controller drives it and it has no home controller: a prop's is
## `Actors.TEAM_WORLD` (props W4).
@export var idle_team: int = ActorsScript.NONE
## The body: the hurt circle's centre and the orbit anchor, from the feet.
@export var body_offset: Vector2 = Vector2(0.0, -12.0)
## The hand (`aim_pivot`), from the feet: a wizard's is at hand height, a creature's its body.
@export var hand_offset: Vector2 = Vector2(0.0, -12.0)
## The staff tip's distance from the hand along the aim (0: spells start at the hand).
@export var staff_reach: float = 0.0
## True while its staff stands planted on the floor (`plant_staff`), and where its hand is otherwise.
var staff_planted: bool = false
var _hand_lifted: Vector2 = Vector2.ZERO

## The enemy's numbers, applied to the components in `_ready`. Set before adding the actor.
var data: EnemyBase = null
## How much harder the room made it (run generation RG5: the room's scale, set by difficulty before
## the actor is added; 1 out of a run of rooms): its data's health is multiplied by it. Its other
## numbers are its `stats` (boss plan OB7), which a room's scale may change later as a relic does.
var stat_scale: float = 1.0
## The depth level of the room it stood in (its scale with one player, by depth only, set by
## difficulty with `stat_scale`; 1 out of a run of rooms): how sharp an enemy's AI aims
## (`AimTuning`, enemy aim 2026-11-19).
var room_level: float = 1.0
## How much harder its spells hit for the place of the run it stood in (`PlaceHarm`; set by difficulty with
## `stat_scale`, an add's, a piece's or a partner's its boss's by Flow; 1 out of a run): × its `Stats.power`,
## and apart from it, which each phase of a boss sets anew (Combat's `_power_in`).
var harm: float = 1.0
## An elite's card (connected biomes CB11, decision 24; empty: no elite): set by Flow before the
## actor is added. Its first staff holds it in a slot more, in front of its own cards
## (`Caster.hold_staffs`), it is drawn with an outline (`EliteLook`), and Difficulty gives it more
## health (`Difficulty.ELITE_HEALTH`, through `stat_scale`).
var elite_card: StringName = &""
## An elite's rolled staffs (docs/milestones/run-loop.md, RL5b, `EliteStaffs`; the owner, 2026-12-03:
## "The staffs they use are the staffs that can drop"): set by Flow before the actor is added, from what
## Run rolled as the room was filled; what its Caster and Inventory are made with (a body made again
## from a snapshot is made with them again, its Inventory restored as saved). Each is held as it was
## rolled, nothing moved onto it, on the hands after its own staffs while they last (`rolled_hand`),
## the rest in its bag (all of them for a body with no Caster); stacks of its inventory like any staff
## it holds, so its AI plays them as any, and one is now and then dropped as it was as the elite dies (the
## Rewards area, `EliteDrops`).
var elite_staffs: Array[ItemStack] = []
## The wizards in play its health is counted for (boss plan OB13, `EnemyBase.health_per_player`): set
## by Flow before the actor is added, and changed while it stands by `count_players`.
var players: int = 1
## The wizards in play as it was laid (`lay_for`): who joins its fight later never makes it stronger.
var laid_for: int = 1
## The prop this body was made from (`PropBody.make`, props W7; null for any other body): its look
## reads its art from it, and a body made again from a snapshot has it back (content, kept as
## itself), as an enemy has its `data`.
var prop: PropBase = null

## The event bus, Combat, the projectile manager, the spell runtime, the actor table and the game's
## time and chance (`Sim`). Only tests set these, before adding the actor; otherwise the autoloads
## are used (the Tick's sim).
var events: EventsScript = null
var combat: CombatScript = null
var projectiles: ProjectilesScript = null
var spells: SpellsScript = null
var actors: ActorsScript = null
## The content registry its maker handed it (`ActorServices`; a body made in the tick's steps), else
## null: its Inventory's then (else the autoload, found in the tree).
var registry: Node = null
var sim: Sim = null

## Its id in the actor table, or -1 while it has none (out of the tree, or the table full).
var id: int = ActorsScript.NONE
## Its Downed component (gameplay/player; the component sets it as it is set up), or null: a lookup,
## so nothing finds it among the children in the tick (perf plan change 4, T4-1).
var downed: ActorComponent = null
## Where it aims (unit length).
var aim: Vector2 = Vector2.DOWN
## The body's velocity in pixels per second: set by the Mover in `step`, moved by in `move` (which
## leaves what it moved by: along a wall, its slide). Its row of the body table, the state (perf plan
## C6e): read from the row while its id is open, and written to the row and to `_velocity`, which keeps
## it while it has no id (and gives it to the row as its id opens). Walked and saved as a member.
var velocity: Vector2:
	get:
		if id != ActorsScript.NONE and actors != null:
			return actors.velocities[id]
		return _velocity
	set(value):
		_velocity = value
		if id != ActorsScript.NONE and actors != null:
			actors.velocities[id] = value
## `velocity` while the body has no id (see it); what its row is, while it has one.
var _velocity: Vector2 = Vector2.ZERO
## What its controller wants this step; made once, never replaced.
var intent: ActorIntent = ActorIntent.new()
## The controller in its scene (or null), and the one driving it now (or null).
var home_controller: ActorController = null
var controller: ActorController = null
## Its components (null for a kind it does not have).
var health: Health = null
var hurtbox: Hurtbox = null
var contact: Contact = null
var mover: Mover = null
var caster: Caster = null
## What it holds, in bags, and its staffs on hands (items I3), null for a body that holds nothing.
var inventory: Inventory = null
var footprint: Footprint = null
## What it carries before it that stops shots, and how slowly it turns (null: neither).
var front_guard: FrontGuard = null
## Its call of the storm and the charge it gets from it (null: none).
var sky_call: SkyCall = null
## The fences it makes between the props of its room (null: none).
var rod_fences: RodFences = null
## The hooks it has out (`Hooks`; null: none of its attacks hooks).
var hooks: Hooks = null
## Its stats (boss plan OB7): its own copy of its data's, read where they count (Combat, its Caster).
var stats: Stats = null
## What makes it a ghost, a foe that got up again on its killer's side (null: it is none). Set by `Risen`
## before it enters play.
var ghost: Ghostly = null
## A prop's states and their triggers (props W6), null for a body that has none.
var state_triggers: PropStateTriggers = null
## Its damage numbers (a look its scene holds, else one it added; see the class doc).
var damage_numbers: DamageNumbers = null
## True when something else takes the actor's 0 health instead of letting it die: a Downed
## component downs it (G7), Entities ends a totem, a prop's `PropStateTriggers` runs its death triggers
## (props W6). Combat then neither frees it nor tells its death.
var downable: bool = false
## The possession holding this actor now (another controller possesses it), or null.
var possessed_by: Possession = null
## The actor whose body this one belongs to (a totem belongs to its caster), or NONE: that actor's
## shots pass it as they pass its own body (its hurt circle is a projectile target owned by that
## actor: `Caster.own_hurtbox`, Combat). Set before adding the actor.
var belongs_to: int = ActorsScript.NONE
## How the other teams' AIs rank it as a target (`AIBrain.nearest_foe`; gameplay/ai/README.md,
## "Targets"): RANK_TAUNTS draws them first within `SpellLimits.TAUNT_REACH` (Taunt's), RANK_SHUNNED is
## picked only when no other foe is found (a totem: the owner, 2026-12-17, "Enemies target it, but
## prioritizes the players first"), 0 as any. Set by Entities as it places the body. State.
var target_rank: int = 0
const RANK_TAUNTS: int = 1
const RANK_SHUNNED: int = -1
## True for a body every spell of its own team passes through (a totem: `ProjectileManager.LAYER_POST`,
## Combat's `_target_layer_of`). Set before it enters play. State.
var allies_pass: bool = false
## True for an add another body called (boss plan OB13: its phase's burst or waves), set by Flow
## before it stands it (`Flow._stand_enemy`). An add carries no coins (decided as it comes) and drops
## none (decided as it dies, so one marked later carries its coins but never drops them; connected
## biomes CB10: waves without end would fill every player's coins). State.
var is_add: bool = false
## The adds entry that called it (`EnemyAdds`; null for any other body), set by Flow before it stands
## it: its own health and staffs (`_full_health`, `own_staffs`), and what it does for its caller. State.
var called_as: EnemyAdds = null
## The prop it woke from (`EnemyAdds.At.PROPS`; null for any other body): left again where it falls
## when its entry says so (`EnemyAdds.leaves_prop`). State.
var woke_from: PropBase = null
## The body (its actor id) an add lends an element to or holds, and the element card it lends (`&""`:
## none), while it does (`RoomAdds`; `Actors.NONE`: tied to nobody). Nothing in the game follows from it:
## the views draw it (a thread between the two, gameplay/feel/threads.gd). State.
var tied_to: int = ActorsScript.NONE
var tied_element: StringName = &""
## Where the body that called it stood as it did (global; INF: nobody called it), set by Flow as it stands
## it. Nothing in the game follows from it: the views draw a piece springing out of it (the spawn motion
## `spring`). State.
var called_from: Vector2 = Vector2.INF
## The body it circles (its actor id; `Actors.NONE`: nobody) and its place on that circle, for an add that
## does; how many adds circle this body, and how many of them have not reached their places yet. Set by
## Flow's `AddsCircles`; the AI plays by them (`AttackPlan.by_circle`). State.
var circles_id: int = ActorsScript.NONE
var circle_place: int = 0
var circled_by: int = 0
var circled_coming: int = 0
## True once Flow bursts it into its pieces (`EnemyPhase.bursts`, `burst_requested`), set before it
## crumbles: its death is the burst's (no payoff: no coins paid, no boss stop, its phase's
## `burst_sound` in place of its death sound), and the payoff waits for the last of its pieces
## (`burst_paid`). State.
var bursting: bool = false
## The bodies it fights beside that still stand (`EnemyBase.partners`; Flow puts them together), how many
## of them fell, and where the last one did. Typed by the engine's class: a body comes and goes here in a step, and
## one typed by a script asks it its script, which the engine refuses on the tick's thread. State.
var partners: Array[Node2D] = []
var partners_fallen: int = 0
var partner_fell_at: Vector2 = Vector2.ZERO
## The body it is a half of (`EnemyAdds.halves`; null: it is whole): what hurts it hurts that one. State.
var half_of: Actor = null
## Seconds nothing hurts it as a partner falls, so its phase for it starts before anything else can end it.
const PARTNER_FALL_PROTECTION: float = 0.1

## It is tied to the body `to` (`Actors.NONE`: to nobody any more), lending it the element card `element`.
func tie(to: int, element: StringName) -> void:
	tied_to = to
	tied_element = element
	view_due = true


## So many adds more circle it, or fewer, and so many more or fewer of them are on their way to their places.
func count_circling(more: int, more_coming: int) -> void:
	circled_by += more
	circled_coming += more_coming
	view_due = true


## Whether adds circle it and all of them have reached their places (`EnemyAdds.circle_radius`).
func is_circled() -> bool:
	return circled_by > 0 and circled_coming == 0


## It is the other half of `whole` from now on: they have one health, and are partners.
func become_half(whole: Actor) -> void:
	half_of = whole
	partners.append(whole)
	whole.partners.append(self)
	view_due = true
	whole.view_due = true


## Whether it is of a boss's fight: a boss or a mini boss, a partner of one (the last that stands too), a half, or
## what one of them called or burst into (`is_add`).
func is_of_boss_fight() -> bool:
	return data != null and (data.boss or data.is_mini_boss() or is_add or half_of != null or partners_fallen > 0 or not partners.is_empty())


## Whether the two fight side by side and never go for each other, whatever hits them (the owner, 2026-12-29: "Duo
## bosses should not aggro eachother"): partners, and any two of a boss's fight. What belongs to a body counts as that
## body. Only while they are of one team: a body somebody of the other team possesses is that one's.
func fights_beside(other: Actor) -> bool:
	if other == self or team() != other.team():
		return false
	var mine: Actor = _owner_or_self()
	var theirs: Actor = other._owner_or_self()
	return mine.partners.has(theirs) or (mine.is_of_boss_fight() and theirs.is_of_boss_fight())


## The body it belongs to while that one stands, else itself.
func _owner_or_self() -> Actor:
	var owned_by: Actor = actors.node_of(belongs_to) as Actor if actors != null and belongs_to != ActorsScript.NONE else null
	return owned_by if owned_by != null else self


## The health a hit on it takes: its own, or that of the body it is a half of.
func health_hit() -> Health:
	return half_of.health if half_of != null and is_instance_valid(half_of) else health


## Its partner `body` fell.
func partner_fell(body: Actor) -> void:
	if not partners.has(body):
		return
	partners.erase(body)
	partners_fallen += 1
	partner_fell_at = body.place()
	view_due = true
	if health != null:
		health.protect(PARTNER_FALL_PROTECTION)


## A moment of its own is shown and heard where it stands (`cue_shown`; none for `&""`).
func show_cue(cue: StringName) -> void:
	if cue != &"" and events != null:
		events.cue_shown.emit(id, cue, place() + body_offset, Vector2.UP, 0.0, Color.WHITE, 0)


## Sets `bursting` as its burst begins and hands the view row the same, since its death is told
## within the step (Flow's burst).
func begin_burst(on: bool) -> void:
	bursting = on
	seen.take_burst(on, burst_sound() if on else &"")
	seen_back.take_burst(on, burst_sound() if on else &"")


## The sound its burst's crumble sounds (its phase's `EnemyPhase.burst_sound`; `&""`: the death cue's
## own), or its own `death_sound` as it falls before its partners: read as its death is told (Feel's death
## moment).
func burst_sound() -> StringName:
	if not partners.is_empty():
		return data.death_sound if data != null else &""
	if phases == null or phases.current < 0 or phases.current >= phases.list.size() or phases.list[phases.current] == null:
		return &""
	return phases.list[phases.current].burst_sound


## The number it casts under in Spells and the projectile manager: its `id` while its caster is
## open (see `open_caster_number`), else -1.
var _caster_number: int = -1

var _components: Array[ActorComponent] = []
## A boss's phases (`Phases`), added by the actor when its data has any; null otherwise.
var phases: Phases = null
## Its vanishing (`FadeAway`): a wizard's from its scene, an enemy's added by the actor when it wears
## relics; null otherwise.
var fade: FadeAway = null
## What it was turned into (`Polymorph`; null: never turned yet).
var polymorph: Polymorph = null
## The props it dug (`Digs`; null: none of its attacks digs).
var digs: Digs = null
## How it lies in wait (`Ambush`; null: none of its attacks does).
var ambush: Ambush = null
## How it puts lights out with its cap (`Snuffing`; null: none of its attacks does).
var snuffing: Snuffing = null
## The body's scale now (`set_size`; 1 as drawn).
var size: float = 1.0
var _looks: Array[ActorLook] = []
## True once the looks have shown the start of the local stop the body is in (see `step`, `show_stop_anew`).
var _hold_shown: bool = false
## While the Tick steps it, its looks are stepped once a drawn frame (`step_looks_due`), not every
## tick (performance, 2026-11-17): the seconds of the ticks since, and whether this step leaves them.
## `_look_time` is the frame's: the looks pass reads it and takes it (`looks_due`). While the views
## read copies (the table's view detached, perf plan T4-10d) a step adds its seconds to
## `_look_ticked`, the tick's own, and the hand-over at the tick's end moves them over
## (`write_view`); attached, a step adds them to `_look_time` itself, as it did.
var _look_time: float = 0.0
var _look_ticked: float = 0.0
var _looks_later: bool = false
## A local stop began whose pose its looks have not shown (`step`, while the Tick steps it: a step
## steps no look, perf plan T4-11e). `_stop_ticked` is the step's mark; the tick's end hands it to
## the frame (`_hand_stops`, with `show_places`: `_stop_due`, and its id in `_stop_ids`), whose looks
## pass plays it (`_play_stops`): the ticks before the stop, then the stop's pose.
var _stop_ticked: bool = false
var _stop_due: bool = false
## How many bodies' `_stop_ticked` wait for the tick's end (the tick's: counted by a step, taken by
## `_hand_stops` one body at a time, and by a body whose id closes marked), so a tick with none asks
## no body. Exactly the marked bodies: a mark in another table's bodies waits for that table's end.
static var _stops_ticked: int = 0
## The bodies whose stop's pose is due (the frame's: filled at a tick's end by the main thread,
## `_hand_stops`; emptied by the looks pass, `_play_stops`), by the body's instance id: whichever
## table it is of (a test's second world), and never another body once it is gone.
static var _stop_ids: PackedInt64Array = PackedInt64Array()
## Its view row (perf plan T4-10d, gameplay/actor/body_view.gd): what its looks, Feel's passes and
## the HUD read of it in the drawn frame, in its place. Made once; in the Tick's threaded mode it
## trades places with `seen_back` at each close (`swap_views`), so read it from the body (its looks'
## `seen` is set again there), never kept past a frame.
var seen: BodyView = BodyView.new(self)
## Its second row (perf plan T4-11l): in the Tick's threaded mode the tick's thread writes it at the
## steps' end (`write_back_views`) while the frame reads `seen`, and the close swaps the two, so the
## main thread copies nothing of the bodies. Unused otherwise.
var seen_back: BodyView = BodyView.new(self)
## How many takes in a row its view rows had while it was quiet (`_is_quiet`) and unmarked (`_take_into`): from two
## on, both rows hold it as it is and the hand-overs pass it over (`_rows_settled`). The view's.
var _quiet_takes: int = 0
## The place and health its rows last took (`_take_into`): a quiet body's rows are taken
## again when either is not that (`_rows_settled`). The view's.
var _taken_place: Vector2 = Vector2.INF
var _taken_health: float = NAN
## True when its parent is a body (a carried or attached one): `show_places` walks it every tick, its
## parent's transform being put in the same close (the transform notification would come a frame late).
var _under_body: bool = false
## Its view row's cold part is to be taken at the next hand-over (`BodyView.take_changed`, perf plan
## T4-11i2): set by whatever writes what that part holds, as it writes it (`write_row`, which every
## change of its size, hand, spawn, fall, down or death calls; `Footprint.set_solid`; a possession's
## start; `Phases.begin`; `PropStateTriggers._enter`; `Downed`'s revive) and taken by the
## hand-over (`write_views`). Set whatever the switch, so it is never missed by a view detached later.
## The view's (VIEW): written by the steps, read only by the main thread's hand-over.
var view_due: bool = true
## Scratch of `_touch`: the actors whose touch area it overlaps.
var _touching: PackedInt32Array = PackedInt32Array()
## Whether the Tick steps this body (core/sim/tick.gd, by actor id): off for a body another
## steps (a totem: Entities) or a test steps by hand.
var ticking: bool = true
var _is_ready: bool = false
var _down: bool = false
var _dying: bool = false
## True from the moment it starts leaving the tree until it is back.
var _leaving: bool = false
## A body that entered play in the Tick's steps, its node not yet in the tree (`enter_play`), and one
## that left play in them, its node not yet out of it (`leave_play`): the tree's own enter and exit
## then do nothing again. The parent it enters play under, what its place is carried under until its
## node is there. Not state: the steps' bookkeeping, done when they are.
var _entered_early: bool = false
var _left_early: bool = false
## Set up as it entered play in the steps, its `_ready` still to come (which then does nothing). Not
## `_is_ready`, which is state: a body a snapshot makes again is given it before its `_ready`.
var _set_up_early: bool = false
## Where its node goes as it leaves the tree after leaving play in the steps (`_show_closing_place`).
var _closing_place: Vector2 = Vector2.ZERO
var _closing_due: bool = false
var _play_parent: Node = null
## While it rests out of the tree (`rest`: its actor dormant, its piece unlaid): the parent it left,
## which takes it back (`unrest`). Follows the table's `Actors.is_dormant` (`follow_rest`).
var _rest_parent: Node = null
## True while it leaves or joins the tree to rest (`rest`, `unrest`): it keeps its id, its components
## and its hearing, so its own and its controllers' enter and exit do nothing of play.
var _resting: bool = false
## True while it stands aside (`stand_aside`, `give_up_id`): a far prop with no actor id, set up but
## in no system, resting out of the tree. Its row in Flow's `FarProps` is the state.
var _aside: bool = false
## When it last joined a parent's children (`_joins` then; resting and coming back keep it): every
## body joins its parent last, so its parent's bodies stand in this order, and one that comes back
## from resting is put back among them by it (`_take_join_place`): the world draws its bodies by
## their feet, ties in child order, so no two that stand level swap after a piece is laid again
## (docs/STYLE.md, "Smooth"). Worked out from the tree, as the order it keeps.
var _join_order: int = 0
## Every body's joins so far (`_join_order`'s count, this process's).
static var _joins: int = 0
## Its fall (hub rework HR-H2, see the class doc): seconds of it left (0: not falling), and whom it is
## put down to (Combat's `fall_blame` as it fell).
var fall_left: float = 0.0
## How fast a Void Step wearer downed over the void drifts back to the last floor it stood on, in pixels
## a second (`move`; the owner, 2026-12-09: "Drift to the last stepped ground").
const VOID_DRIFT_SPEED: float = 60.0
## The seconds of its hover left under which an AI plans its ways as on its feet (`hovers_on`).
const HOVER_AHEAD: float = 1.0
var fell_by: int = ActorsScript.NONE
## Its last ground: where it last stood with no hole within `HoleRules.GROUND_MARGIN` of its circle,
## and whether it has stood on any since it was placed.
var ground: Vector2 = Vector2.ZERO
var has_ground: bool = false
## Its spawn (enemy spawning EA1, see the class doc): seconds of it left (0: standing), how long
## the whole spawn was (what `spawn_share` is counted against), and the id of the style it spawns in
## in (spawn styles AS2: `SpawnStyle.pick`'s, which Feel draws it by; empty for a body never set to
## spawn, kept once it lands as `spawn_seconds` is). State, so
## every machine, a snapshot and a player who joins mid-spawn draw the same style; nothing in the
## simulation reads the id.
var spawn_left: float = 0.0
var spawn_seconds: float = 0.0
var spawn_style: StringName = &""
## Its spawn has not begun: its timer stands until this is false (`wait_to_enter`).
var spawn_waits: bool = false
## The place of the biome it is in (connected biomes CB3, "Room life": a room's number, or a bridge's
## after them, `RoomGrid.place_at`; NO_PLACE in a world with none): kept after every move and by
## Flow's room life each tick (for a body that never moves, and one stood or put somewhere), so it changes only as it crosses a mouth (a body crosses nowhere else) or is put
## somewhere (a teleport, a swap, a portal). State: what Flow's room life reads (waking, fights).
var room: int = RoomGrid.NO_PLACE
## The fight room it was filled into (docs/milestones/run-loop.md, RL3a: its drops draw on that room's
## card budget wherever it dies), set by Flow as it stands; NO_PLACE for a body no room's fight stood
## (a wizard, an add, a placed dummy). State.
var home_room: int = RoomGrid.NO_PLACE


func _enter_tree() -> void:
	_leaving = false
	_find_services()
	if not _aside:
		_listen()
	if not _resting:
		_joins += 1
		_join_order = _joins
	if _resting:
		# Back from resting (`unrest`): its id, components and controller never left.
		return
	if _entered_early:
		# It entered play in the steps (`enter_play`): its node only joins the tree now.
		_entered_early = false
		_play_parent = null
		return
	if not _is_ready:
		# The first time, `_ready` opens the id once the controller is known.
		return
	_open_id()
	for component in _components:
		component.attach()


func _ready() -> void:
	if _set_up_early:
		# Set up as it entered play in the steps (`enter_play`).
		_set_up_early = false
		return
	_set_up()


## Its components found and set up, its id opened, its controller started and its components
## attached: as it is first in the tree (`_ready`), or as it enters play in the steps (`enter_play`).
## Its looks are set up here too outside the steps; in them they are the close's (`_set_up_looks`).
func _set_up() -> void:
	_find_services()
	_find_components()
	_apply_data()
	seen.made()
	seen_back.made()
	for component in _components:
		component.setup(self)
	if health != null and not health.depleted.is_connected(_on_depleted):
		health.depleted.connect(_on_depleted)
	if TreeLater.held():
		# Entering play in the Tick's steps: its looks are the frame's, set up after the steps
		# (heard through `ViewLater`, in order with what the steps told the views after it), on the
		# main thread with the tick parked (perf plan T4-11i: a look's set-up reads its art's pixels,
		# `TexturePage`, which never returns on the tick's thread, and hooks its body's signals).
		if not ViewLater.hears(_signals.looks_asked, _set_up_looks):
			ViewLater.hear(_signals.looks_asked, _set_up_looks)
		_signals.looks_asked.emit()
	else:
		_set_up_looks()
	controller = home_controller
	if home_controller != null:
		home_controller.home_actor = self
	_is_ready = true
	if _aside:
		# Set up and no more: it opens its id and attaches as it is first laid (`take_id`).
		return
	_open_id()
	_carry_coins()
	if controller != null:
		controller.driving = self
		controller.started(self)
	for component in _components:
		component.attach()


## Puts it in play under `parent` (perf plan change 4, T4-7: the tick's steps change no node). Outside
## the Tick's steps it is added to `parent` at once (`add_child`, as before). In them it enters play
## now, as a body added there does: its id opens where it stands under `parent`, its components are
## set up and attach, its controller starts (`_set_up`, as `_ready` would), and its node joins
## `parent` after the steps (`TreeLater.add`), its own enter and ready then doing nothing again.
## Until then the simulation finds it as any body (its row, `TreeLater.in_play`). Its maker hands it
## its services first (`events`, `combat`, `projectiles`, `spells`, `actors`): a body out of the tree
## finds none itself; its sim is the one the Tick steps (`Sim.stepping`).
func enter_play(parent: Node, services: ActorServices = null) -> void:
	if not TreeLater.held():
		TreeLater.add(parent, self)
		return
	if not parent.is_inside_tree():
		_join_out_of_tree(parent)
		return
	if _is_ready:
		# Only a body never in play enters it in the steps (a body made there: a totem, a spawn).
		push_error("Actor %s: a body set up before enters play again only outside the Tick's steps." % name)
		TreeLater.add(parent, self)
		return
	if services != null:
		services.give(self)
	if events == null or actors == null:
		push_error("Actor %s: enters play in the steps with no events or actor table handed it (a body out of the tree finds none)." % name)
	_tell_controllers_entering()
	_play_parent = parent
	_entered_early = true
	_set_up_early = true
	_leaving = false
	if sim == null:
		sim = Sim.stepping
	_listen()
	_set_up()
	TreeLater.add(parent, self)


## Whether it is in the game: as `TreeLater.in_play`, and already while its components attach as it enters
## play in the steps (`enter_play`).
func is_in_play() -> bool:
	return _entered_early or TreeLater.in_play(self)


## Added under `parent`, out of the tree (a world being built in the steps): no tree changes, so it is
## added as before, and set up as its parent enters the tree.
func _join_out_of_tree(parent: Node) -> void:
	parent.add_child(self)


## Each controller among its children hears it enters play in the steps, before it is set up
## (`ActorController.entering_play`): what a controller does as its node enters the tree, done now.
## Its children are the body's own, out of the tree.
func _tell_controllers_entering() -> void:
	for child in get_children():
		var controller_child := child as ActorController
		if controller_child != null:
			controller_child.entering_play()


## Its own controller hears it leaves play (`ActorController.leaving_play`). Read from the member, never the
## tree: this runs on the tick's thread. One that moved on as its body died (`die`, `moving_on`) let go of
## its body's entities then, so hearing this too does nothing.
func _tell_controller_leaving() -> void:
	if home_controller != null and is_instance_valid(home_controller):
		home_controller.leaving_play()


## Its node could not join the tree after the steps (`TreeLater.run`: its parent gone, or it was put
## somewhere since): it leaves the play it entered in them, so no id or registration is left behind.
func tree_refused() -> void:
	if _entered_early:
		_leave()
		_entered_early = false
		_set_up_early = false
		_play_parent = null


## Takes it out of play (perf plan change 4, T4-7): outside the Tick's steps its node leaves its
## parent at once (as before); in them it leaves play now, as a body removed there does (`_leave`: its
## possessions end, its components detach, its id closes), and its node leaves the tree after them
## (`TreeLater.remove`).
func leave_play() -> void:
	_end_rest()
	if not TreeLater.held() or not TreeLater.in_play(self):
		if is_inside_tree():
			# Before its node leaves, for the reason below.
			_tell_controller_leaving()
		TreeLater.remove(self)
		return
	if _entered_early:
		# Entered and left within the same steps: it never joins the tree.
		_leave()
		_entered_early = false
		_set_up_early = false
		_play_parent = null
		TreeLater.remove(self)
		return
	_left_early = true
	# Now, not as its node leaves the tree: an entity's body leaving has its parent (Entities) busy
	# then, so what it had out itself (a soul's totem) could not leave.
	_tell_controller_leaving()
	_leave()
	TreeLater.remove(self)


## True once its components are found and set up (`_ready`): from then on its components, controller
## and inventory are its members, so nothing need look among its children.
func is_set_up() -> bool:
	return _is_ready


func _exit_tree() -> void:
	if _resting:
		# Going to rest (`rest`): its id stays open, dormant.
		return
	if _left_early:
		# It left play in the steps (`leave_play`): its node only leaves the tree now, where its row
		# had it as it left.
		_left_early = false
		if _closing_due:
			_closing_due = false
			if global_position != _closing_place:
				global_position = _closing_place
		return
	_leave()


## Its possessions end, it stops hearing, its components detach and its id closes: as it leaves the
## tree (`_exit_tree`), or as it leaves play in the steps (`leave_play`).
func _leave() -> void:
	if _entered_early:
		# Its node never entered the tree, so its controller's own exit will not run.
		_tell_controller_leaving()
	_leaving = true
	_end_possessions()
	_let_go()


## It hears the bus no more, its components detach and its id closes (`kept`: `Actors.close`).
func _let_go(kept: bool = false) -> void:
	if events != null and is_instance_valid(events) and events.possess_requested.is_connected(_on_possess_requested):
		events.possess_requested.disconnect(_on_possess_requested)
	for at in range(_components.size() - 1, -1, -1):
		_components[at].detach()
	_close_id(kept)


## One tick of the body (core/sim/tick.gd steps every actor's body by id): its step, then its move
## (none while it spawns in: it stands where it rises). With `looks_later` (the Tick's), its looks are
## left for `step_looks_due`, once a drawn frame.
func tick_step(delta: float, looks_later: bool = false) -> void:
	_looks_later = looks_later
	step(delta)
	_looks_later = false
	if spawn_left <= 0.0:
		move(delta)


## Where it stands (its global position, room pixels): its row of the body table, the state (perf
## plan C6, core/actors/README.md, "The body table"), or, while it has no id, its node's.
func place() -> Vector2:
	if id != ActorsScript.NONE and actors != null:
		return actors.places[id]
	return global_position


## Where `body` stands (global, room pixels): an Actor's row (`place`, the state), else its node's
## (a plain Combat body, or a node no simulation script keeps). The simulation's reads of a body's
## place (perf plan C6b on).
static func place_of(body: Node2D) -> Vector2:
	var actor := body as Actor
	return actor.place() if actor != null else body.global_position


## Where it stands under its parent (its node's `position`, as `place()` is its global place): its
## row, the state (perf plan C6f), carried under its parent's transform.
func local_place() -> Vector2:
	if id == ActorsScript.NONE or actors == null:
		return position
	var xf: Transform2D = _parent_xform()
	return actors.places[id] if xf == Transform2D.IDENTITY else xf.affine_inverse() * actors.places[id]


## Put `body`'s node where its row says now, not after the steps (`show_places`): for a view that
## reads more of the body than its place mid-tick (its sprites and parts' transforms: an enemy's
## break as it dies). With `at`, there instead (where it stood at a moment the view kept: the row
## may have moved on since; the steps' end puts the node back where the row says, `show_places`).
## A view's write, never the simulation's; nothing for a node that is no Actor.
static func show_place(body: Node, at: Vector2 = Vector2.INF) -> void:
	var actor := body as Actor
	if actor == null or actor.id == ActorsScript.NONE or actor.actors == null or not actor.is_inside_tree():
		return
	var row: Vector2 = at if at.is_finite() else actor.actors.places[actor.id]
	if actor.global_position != row:
		actor.global_position = row
	actor.actors.shown[actor.id] = actor.global_position


## `local_place` of `body`: an Actor's row under its parent, else the node's `position`.
static func local_place_of(body: Node2D) -> Vector2:
	var actor := body as Actor
	return actor.local_place() if actor != null else body.position


## Put `body` at `at` (global, room pixels): an Actor through its row (`set_place`), any other node
## by its own place. `place_of`'s pair, for code that moves a node that may or may not be an actor.
static func set_place_of(body: Node2D, at: Vector2) -> void:
	var actor := body as Actor
	if actor != null:
		actor.set_place(at)
	else:
		body.global_position = at


## `set_place_of` by a place under its parent (the node's `position`).
static func set_local_place_of(body: Node2D, at: Vector2) -> void:
	var actor := body as Actor
	if actor != null:
		actor.set_local_place(at)
	else:
		body.position = at


## Put it at `at` (global, room pixels): the one way the simulation moves a body once its id is open
## (a body made puts its node where it stands before it enters the tree, and its row opens there).
## The row is the state; the node is its view. During the Tick's steps (`views_later`) only the row
## is written, and the node is set from it after them (`show_places`): the tick touches no body's node
## (perf plan C6f, the groundwork for the tick on its own thread). Outside them (a test stepping a
## body by hand, a tool) the node is set at once too. Either way the row takes the place as the node
## reads it back (`_read_back`), so the two are the same bits under any parent.
func set_place(at: Vector2) -> void:
	if id == ActorsScript.NONE or actors == null:
		global_position = at
	elif views_later and (views_later_for == ANYONE or OS.get_thread_caller_id() == views_later_for):
		actors.places[id] = _read_back(at)
	else:
		global_position = at
		actors.places[id] = global_position
		actors.shown[id] = actors.places[id]
		keep_parent_xform()


## `set_place` by a place under its parent (the node's `position`): Flow's placements in its world.
func set_local_place(at: Vector2) -> void:
	if id == ActorsScript.NONE or actors == null:
		position = at
	elif views_later and (views_later_for == ANYONE or OS.get_thread_caller_id() == views_later_for):
		actors.places[id] = actors.parent_xforms[id] * at
	else:
		position = at
		actors.places[id] = global_position
		actors.shown[id] = actors.places[id]
		keep_parent_xform()


## The global place its node would read back once set to `at` (`global_position = at`): the engine's
## own sums, under its parent's transform as its row keeps it (a node under no canvas item reads
## back what it was set to). `set_place`'s, for a move that writes the row alone: the row's
## transform is what `_parent_xform` answers there, read here without asking again whose move it is.
func _read_back(at: Vector2) -> Vector2:
	var xf: Transform2D = actors.parent_xforms[id]
	return xf * (xf.affine_inverse() * at)


## Its parent's global transform, what its place is carried under: during the Tick's steps
## (`views_later`) its row's (`Actors.parent_xforms`, kept outside them: the steps read no node's
## transform, perf plan change 4), else its parent's own. The identity under no canvas item.
func _parent_xform() -> Transform2D:
	if views_later and id != ActorsScript.NONE and actors != null and (views_later_for == ANYONE or OS.get_thread_caller_id() == views_later_for):
		return actors.parent_xforms[id]
	return parent_xform_now()


## Its parent's global transform as the node has it now (the identity under no canvas item): read
## outside the Tick's steps only, but for a body entering play in them (`enter_play`), whose row
## opens under the parent it will join. That parent is a node in the tree, the main thread's: the
## tick's own thread asks the main thread for it through the one wait (`TickThread.ask_main`, at
## once on one thread; perf plan T4-11e), so the row takes the same bits either way.
func parent_xform_now() -> Transform2D:
	if _entered_early:
		var joining := (_play_parent if is_instance_valid(_play_parent) else null) as CanvasItem
		if joining == null:
			return Transform2D.IDENTITY
		if TickThread.in_steps():
			# On the tick's own thread: the parent's transform as the last close kept it, else asked of
			# the main thread once and kept from then on (`_play_parent_xforms`).
			if _play_parent_xforms.has(joining):
				return _play_parent_xforms[joining]
			play_parent_asks += 1
			var asked: Transform2D = TickThread.ask_main(_xform_of.bind(joining))
			_play_parent_xforms[joining] = asked
			return asked
		return _xform_of(joining)
	return _xform_of(get_parent() as CanvasItem)


## The play parents' global transforms the tick's own thread has asked for (`parent_xform_now`), by
## the parent node (DERIVED: a cache, never state), each taken again at every close (`keep_play_parents`). A parent (a room,
## the world) is moved only on the main thread between ticks, so the transform kept at the last close
## is what an ask of the main thread would answer in the steps, without the wait: each ask waits for
## the main thread to reach its wait, a drawn frame (found 2026-12-14: a fight room's first wave stood
## six bodies, six frames of the tick's thread parked; 1.2 s at the benchmark's frame on this machine).
static var _play_parent_xforms: Dictionary = {}
## How many play parents the tick's thread had to ask the main thread for, since the process began (a
## test's count: none, when every parent was kept before its first body).
static var play_parent_asks: int = 0


## `parent` is kept as a play parent from now on (`_play_parent_xforms`): its transform as its node has
## it now. Only in the tree (out of it nothing is kept, and a body entering under it asks): on the main
## thread, between ticks or inside the one wait; Flow's world as it is shown.
static func keep_play_parent(parent: CanvasItem) -> void:
	if parent != null and parent.is_inside_tree():
		_play_parent_xforms[parent] = _xform_of(parent)


## Every kept play parent's transform taken again (the Tick's close, on the main thread with the
## tick's thread parked: after the tree's changes and the layings); one freed is forgotten, one out of
## the tree kept as it was (it is taken again once it is in). Nothing while none was asked for.
static func keep_play_parents() -> void:
	if _play_parent_xforms.is_empty():
		return
	for key: Variant in _play_parent_xforms.keys():
		var item := key as CanvasItem if is_instance_valid(key) else null
		if item == null:
			_play_parent_xforms.erase(key)
		elif item.is_inside_tree():
			_play_parent_xforms[item] = _xform_of(item)


## `item`'s global transform as its node has it (the identity for none): the main thread's to read,
## the one place the play parents' transforms are read (`parent_xform_now`, `keep_play_parent(s)`).
static func _xform_of(item: CanvasItem) -> Transform2D:
	return item.get_global_transform() if item != null else Transform2D.IDENTITY


## Where its node stands (global): as the tree has it, or, entering play in the steps before its node
## is in the tree (`enter_play`), its place under the parent it enters (what it will read once there).
func _node_place() -> Vector2:
	if _entered_early:
		var xf: Transform2D = parent_xform_now()
		return xf * position
	return global_position


## Keeps its parent's transform in its row (`Actors.parent_xforms`), for its moves in the steps:
## as its id opens, after a restore, after each tick's steps (`show_places`), whenever its node is set
## outside them.
func keep_parent_xform() -> void:
	if id != ActorsScript.NONE and actors != null:
		actors.parent_xforms[id] = parent_xform_now()


## True while the Tick's steps run (the Tick sets it around them): a move writes the body's row
## alone, and every node is shown from its row after the steps (`show_places`). Not the game's state.
## The Tick's word: it holds for the tick's thread in its steps and for anyone on one thread
## (`views_later_for`).
static var views_later: bool = false
## The thread `views_later` holds for (`OS.get_thread_caller_id`), or ANYONE: set by the Tick for
## the length of steps run on the tick's own thread (`Tick.run`), and the main thread's for the
## length of an `on_main`'s work it does in that thread's place (`TreeLater.flags_to`). A move made
## by another thread meanwhile (the main thread's beside the steps: a test's `TickThread.park`)
## sets the node at once too, as outside the steps (perf plan T4-11d). Asked after `views_later`
## in each move, written out: a call there cost 0.14 us a move.
static var views_later_for: int = ANYONE
## `views_later_for` on one thread: the Tick's word holds for whoever asks.
const ANYONE: int = -1


## Its place as the state walk and a snapshot keep it (`StateWalk`, `Snapshot`: a node's
## `.position`, under its parent): its row's, so the row is what is hashed and saved (perf plan C6).
func state_position() -> Vector2:
	if id == ActorsScript.NONE or actors == null:
		return position
	if global_position == actors.places[id]:
		# The node shows its row (after every tick, `show_places`): its own bits under its parent.
		return position
	var parent := get_parent() as CanvasItem
	if parent == null or parent.get_global_transform() == Transform2D.IDENTITY:
		return actors.places[id]
	return parent.get_global_transform().affine_inverse() * actors.places[id]


## A snapshot gives it its place back (`state_position`'s, under its parent), after its members (its
## id among them): the node, and the row from it. A body the restore made again takes its state
## before it enters the tree, with no table yet: its row is written from the node in
## `rebuild_derived`.
func set_state_position(at: Vector2) -> void:
	set_local_place(at)


## The view of every open body's place (perf plan C6, C6f): its node put where its row says, the
## first `count` of `ids` (the Tick's, after the tick's steps: the steps wrote the rows alone). A node
## found other than where it was last put (`Actors.shown`) was moved past the table (its node set, not
## its row): it goes back where the row says, so the row stays the state. Returns how many such
## nodes it found; none while every move goes through `set_place`. A node of an id that is no Actor
## (a plain Combat body) is its maker's.
static func show_places(table: ActorsScript, ids: PackedInt32Array, count: int) -> int:
	var nodes: PackedInt64Array = table.nodes()
	var places: PackedVector2Array = table.places
	var shown: PackedVector2Array = table.shown
	var xforms: Array[Transform2D] = table.parent_xforms
	var asleep: PackedByteArray = table.asleep
	var moved: PackedByteArray = table.node_moved
	var past: int = 0
	if _stops_ticked > 0:
		_hand_stops(nodes, ids, count)
	for i in count:
		var at: int = ids[i]
		# An asleep body (its place sleeps: nothing steps or moves it) whose row is where its node was
		# put, and whose node was not moved since (`node_moved`, its transform's notification): as it
		# was, nothing to put or read (the still bodies pass, 2026-12-14). Every other body as before.
		if asleep[at] != 0 and moved[at] == 0 and places[at] == shown[at]:
			continue
		var body: Actor = instance_from_id(nodes[at]) as Actor if nodes[at] != 0 else null
		if body == null:
			continue
		var now: Vector2 = body.global_position
		if now != shown[at]:
			past += 1
		if now != places[at]:
			body.global_position = places[at]
			now = body.global_position
		shown[at] = now
		# A body under a body is walked again next tick: its parent may be put in this very loop.
		moved[at] = 1 if body._under_body else 0
		xforms[at] = body.parent_xform_now()
	return past


## The stops the steps marked are the frame's from here (perf plan T4-11e; `show_places` calls it, at
## a tick's end on the main thread, only after a tick that marked one): each body among the first
## `count` of `ids` whose step met a local stop not yet shown (`_stop_ticked`) is due its stop's pose
## (`_stop_due`, its id in `_stop_ids`), which the frame's looks pass plays (`_play_stops`).
static func _hand_stops(nodes: PackedInt64Array, ids: PackedInt32Array, count: int) -> void:
	for i in count:
		var at: int = ids[i]
		var body: Actor = instance_from_id(nodes[at]) as Actor if nodes[at] != 0 else null
		if body == null or not body._stop_ticked:
			continue
		body._unmark_stop()
		if not body._stop_due:
			body._stop_due = true
			_stop_ids.append(nodes[at])


## Its stop's mark taken off (`_stop_ticked`), and out of the count of the marked.
func _unmark_stop() -> void:
	if _stop_ticked:
		_stop_ticked = false
		_stops_ticked -= 1


## The stops' poses due (`_stop_ids`), played by the frame's looks pass before the looks due
## (`step_all_looks`): each body's looks step the ticks before its stop (`_look_time`, taken), then
## once more for no time, so the stop shows the moment it began, not the step before; as a body
## stepped by hand does in its step (`step`). On screen or off: once a stop.
static func _play_stops() -> void:
	for node in _stop_ids:
		var body: Actor = instance_from_id(node) as Actor
		if body == null or not body._stop_due:
			# Gone since: nothing to show.
			continue
		body._stop_due = false
		if not body.is_inside_tree():
			continue
		if body._look_time > 0.0:
			var seconds: float = minf(body._look_time, LOOK_TIME_MOST)
			body._look_time = 0.0
			for look in body._looks:
				look.step(seconds)
		for look in body._looks:
			look.step(0.0)
	_stop_ids.clear()


## Its row of the actor table's body table (perf plan C1, `Actors.write_row`): its velocity, its
## radius against the walls and its flags, as the node has them now, and its place as the row keeps
## it (the state, C6: `set_place`). The body is the row's one writer (core/actors/README.md, "The body
## table"): the whole row when its id opens (its place then the node's, where it was made or put
## while it had no id), after a restore (`rebuild_derived`) and wherever its flags or radius change (a
## spawn and its landing, a down, a fall and its end, a death, a new size, a new room). Its place and
## its velocity are the state (C6, C6e): every move and every velocity set writes them.
func write_row() -> void:
	view_due = true
	if id == ActorsScript.NONE or actors == null:
		return
	var flags: int = 0
	if spawn_left > 0.0:
		flags = ActorsScript.FLAG_DOWN | ActorsScript.FLAG_SPAWNING
	if fall_left > 0.0:
		flags |= ActorsScript.FLAG_DOWN | ActorsScript.FLAG_FALLING
	if _down:
		flags |= ActorsScript.FLAG_DOWN
	if _dying:
		flags |= ActorsScript.FLAG_DYING
	if is_out_of_reach():
		flags |= ActorsScript.FLAG_AIR
	if data != null and (data.boss or data.is_mini_boss()):
		flags |= ActorsScript.FLAG_BOSS
	actors.write_row(id, actors.places[id], velocity, footprint.radius if footprint != null else 0.0, flags)


## Its view row takes it as it is now, whole (perf plan T4-10d, `BodyView.take`), and the seconds
## its steps left for its looks (`_look_ticked`) are the frame's from here (`_look_time`): only while
## the views read copies (the table's view detached). Called as its id opens and after a snapshot
## gave it its state back; the hand-over takes what changed (`write_views`).
func write_view() -> void:
	if not seen.is_detached():
		return
	seen.take()
	# Both rows whole: the back one is the next tick's in the threaded mode.
	seen_back.take()
	seen.pending_due = false
	seen_back.pending_due = false
	view_due = false
	_hand_look_time()


## The seconds its steps left for its looks are the frame's (see `write_view`).
func _hand_look_time() -> void:
	if _look_ticked > 0.0:
		_look_time += _look_ticked
		_look_ticked = 0.0


## The hand-over of the bodies' view rows (perf plan T4-10d): every body among the first `count`
## of `ids` (the open ids of `table`) gives its row what changed since the last hand-over
## (`BodyView.take_changed`, T4-11i2: its place and velocity from the table's columns, its cold part
## when `view_due`), and its looks' seconds to the frame. The Tick calls it at each tick's end, after
## the steps and just before the table's own hand-over (`Actors.hand_view`), so a frame sees the rows
## and the table of one tick. Nothing while the table's view is attached: the rows read the bodies
## then.
static func write_views(table: ActorsScript, ids: PackedInt32Array, count: int) -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"Actor.write_views"))
	if table.view == null or not table.view.detached:
		return
	var nodes: PackedInt64Array = table.nodes()
	var places: PackedVector2Array = table.places
	var velocities: PackedVector2Array = table.velocities
	var asleep: PackedByteArray = table.asleep
	var still: PackedByteArray = table.still
	for i in count:
		var at: int = ids[i]
		var body: Actor = instance_from_id(nodes[at]) as Actor if nodes[at] != 0 else null
		if body == null or _rows_settled(body, at, asleep, still, places[at]):
			continue
		_take_into(body, body.seen, body.seen_back, places[at], velocities[at])
		body._hand_look_time()


## Whether nothing of it changes from tick to tick but by a hit or a mark, as its row `row` just took it:
## asleep, or still (`Actors.still`: a prop) with none of the parts that run by themselves and no clock of
## the row's running.
func _is_quiet(row: BodyView) -> bool:
	if actors == null or id == ActorsScript.NONE:
		return false
	if actors.asleep[id] != 0:
		return true
	return actors.still[id] != 0 and not row.runs_a_clock() and fade == null and ghost == null and polymorph == null and hooks == null and ambush == null and snuffing == null and front_guard == null and sky_call == null


## True when `body`'s rows need no take now: both took it quiet already (`_quiet_takes`), nothing marked it
## since, and its place (`place`, its row's) and its health are what they last took. Quiet is
## - asleep with its place: nothing steps or moves it, Combat counts none of its statuses down, a shot
##   there wakes it (the still bodies pass, 2026-12-14); or
## - still, in a room that is awake (a prop: no controller, no Mover, never stepped, so what a step writes of
##   it stands: its aim, its walk). What else changes it is compared (its health) or marks it (`Health.grow`,
##   `hold`, the mana of a prop's cast). 24 of the 30 bodies at the Splinter King were copied
##   number by number every tick until 2026-12-29.
## Taken again as soon as any of that is not so (a sleeping body set somewhere, a hit, a controller that takes
## a prop). Neither has seconds for its looks to hand over (`_hand_look_time`): only a step leaves any.
static func _rows_settled(body: Actor, at: int, asleep: PackedByteArray, still: PackedByteArray, place: Vector2) -> bool:
	if (asleep[at] == 0 and still[at] == 0) or body._quiet_takes < 2 or body.view_due or body.seen.pending_due or body.seen_back.pending_due:
		return false
	return place == body._taken_place and (body.health == null or body.health.health == body._taken_health)


## Row `row` of `body` takes what changed (`BodyView.take_changed`), its cold part when the body
## marked it (`view_due`) or when the mark was taken into the other row `other` since `row` last took
## (`BodyView.pending_due`): so with two rows (the threaded mode's) neither misses a mark.
static func _take_into(body: Actor, row: BodyView, other: BodyView, place: Vector2, velocity: Vector2) -> void:
	row.take_changed(place, velocity, body.view_due or row.pending_due)
	if body.view_due or not body._is_quiet(row):
		body._quiet_takes = 0
	else:
		var health: float = body.health.health if body.health != null else 0.0
		# Counted from the first take of what it is now: the other row still holds what it was.
		body._quiet_takes = body._quiet_takes + 1 if place == body._taken_place and health == body._taken_health else 1
		body._taken_place = place
		body._taken_health = health
	row.pending_due = false
	if body.view_due:
		other.pending_due = true
		body.view_due = false


## The bodies' back rows written (perf plan T4-11l; the Tick's threaded mode, on the tick's thread at
## its steps' end): each body among the first `count` of `ids` (the open ids of `table`) gives
## `seen_back` what changed (as `write_views` gives `seen`), its place and velocity the table's
## columns. No frame reads a back row: the close swaps them in (`swap_views`), on the main thread.
## The bodies written are put in `written` (grown, never shrunk), which the swap walks; returns how
## many. An untyped array: putting a node in a typed one asks the node its script, a call the engine
## refuses on the tick's thread.
static func write_back_views(table: ActorsScript, ids: PackedInt32Array, count: int, written: Array) -> int:
	if table.view == null or not table.view.detached:
		return 0
	var nodes: PackedInt64Array = table.nodes()
	var places: PackedVector2Array = table.places
	var velocities: PackedVector2Array = table.velocities
	var asleep: PackedByteArray = table.asleep
	var still: PackedByteArray = table.still
	if written.size() < count:
		written.resize(count)
	var n: int = 0
	for i in count:
		var at: int = ids[i]
		var body: Actor = instance_from_id(nodes[at]) as Actor if nodes[at] != 0 else null
		if body == null or _rows_settled(body, at, asleep, still, places[at]):
			continue
		_take_into(body, body.seen_back, body.seen, places[at], velocities[at])
		written[n] = body
		n += 1
	return n


## Its view rows take its shape anew at their next take (`BodyView.retake_shape`, both rows): what a
## writer of its hurt shape or footprint calls, as its id opens and after a restore.
func retake_view_shape() -> void:
	seen.retake_shape()
	seen_back.retake_shape()


## Its look tells how tall it draws the body (px over the feet at its size 1, `BodyView.drawn_tall`) and, for
## a tall staff, that it says where its wind-up is drawn (`winds_up_at`, `ActorLook.cast_rise`; null: at its
## hand), once, as it is set up: both rows, as they trade places.
func take_drawn(tall: float, winds_up_at: ActorLook) -> void:
	for row: BodyView in [seen, seen_back]:
		row.drawn_tall = tall
		row.cast_look = winds_up_at


## The close's side of `write_back_views` (the main thread, the tick's thread parked): each of the
## first `count` bodies it wrote (`written`) trades its two rows, its looks are told the row they read
## now, and its looks' seconds are the frame's (`_hand_look_time`). Nothing is copied. Called before
## the close changes the tree, so every body written is still there.
static func swap_views(written: Array, count: int) -> void:
	for i in count:
		var held: Variant = written[i]
		written[i] = null
		# A body the engine freed since the steps' end (none should be: the close's frees come after).
		if not is_instance_valid(held):
			continue
		var body: Actor = held as Actor
		var front: BodyView = body.seen_back
		body.seen_back = body.seen
		body.seen = front
		for look in body._looks:
			if look != null:
				look.seen = front
		body._hand_look_time()


## The looks' share of the drawn frame (the Tick's `_process`, after the frame's ticks): its looks
## stepped once for every tick since they last were, unless the body is off screen, where they
## wait (at most LOOK_TIME_MOST seconds of them) until it is back. View: nothing the game plays by.
## The Tick hands it the screen it worked out once for the frame (`view`'s visible rect grown by
## ON_SCREEN_MARGIN, on its canvas: not while the screen is split); a body in another view, or
## stepped with none, asks `_on_screen`.
func step_looks_due(view: Viewport = null, screen: Rect2 = Rect2()) -> void:
	if _look_time <= 0.0:
		return
	_look_time = minf(_look_time, LOOK_TIME_MOST)
	var on: bool = screen.has_point(get_global_transform_with_canvas().origin) if view != null and get_viewport() == view else _on_screen()
	if not on:
		return
	var seconds: float = _look_time
	_look_time = 0.0
	for look in _looks:
		look.step(seconds)


## The frame's looks in one pass (perf plan F4; the Tick's `_process`, after the frame's ticks): of
## the first `count` of `ids` (the open ids of `table`, the actor table's view: the frame reads no
## table, perf plan T4-10c), the bodies in the tree whose looks are due
## are found in one call (`looks_due`), their staff animations read in one more (their Spells'
## `StaffPoses.begin_looks`), and each due body's looks stepped once for its ticks since: as
## `step_looks_due` steps them, with `view` the Tick's viewport (null: each body asks the screen).
static func step_all_looks(table: ActorsView, ids: PackedInt32Array, count: int, view: Viewport) -> void:
	if _due_ids.size() < count:
		_due_ids.resize(count)
		_due_seconds.resize(count)
	var views: ScreenViews = ScreenViews.on(view)
	var split: bool = views != null and views.is_split()
	var screen: Rect2 = view.get_visible_rect().grow(ON_SCREEN_MARGIN) if view != null else Rect2()
	var nodes: PackedInt64Array = table.nodes()
	if not _stop_ids.is_empty():
		_play_stops()
	var listed: int = looks_due(nodes, ids, count, view, views, split, screen, _due_ids, _due_seconds)
	if listed <= 0:
		return
	# Their staff animations, read for all of them at once: the Spells of the first that has one (the
	# game's; a body of another, a test's, reads its own when its look asks).
	var poses: StaffPoses = null
	for i in listed:
		var first: Actor = instance_from_id(nodes[_due_ids[i]]) as Actor
		if first != null and first.spells != null:
			poses = first.spells.view.poses
			break
	if poses != null:
		poses.begin_looks(_due_ids, listed)
	# A body asking the screen itself is handed what the Tick handed it before (none while split).
	var asked_view: Viewport = null if split else view
	for i in listed:
		var body: Actor = instance_from_id(nodes[_due_ids[i]]) as Actor
		if body == null:
			continue
		var seconds: float = _due_seconds[i]
		if seconds < 0.0:
			body.step_looks_due(asked_view, screen)
			continue
		for look in body._looks:
			look.step(seconds)
	if poses != null:
		poses.end_looks()


## Which of the first `count` of `ids` have looks due this frame (`step_all_looks`), into `due` (their
## ids, in order) and `seconds` (how long each steps them: its ticks' seconds since, LOOK_TIME_MOST at
## most; -1 for a body drawn on another canvas, which asks the screen itself, `step_looks_due`);
## returns how many. A body with no ticks since is left out; one on screen (its feet within
## ON_SCREEN_MARGIN of `screen`, `view`'s visible rect grown by it, or while `split` of a view's cell
## of `views`) has its looks' time taken (`_look_time` 0); one off it keeps them waiting (LOOK_TIME_MOST
## of them at most). The native module's `BodyKernel.looks_due` when loaded, else `gd_looks_due`, the
## reference it mirrors to the bit (tests/gameplay/actor/test_looks_kernel.gd).
static func looks_due(nodes: PackedInt64Array, ids: PackedInt32Array, count: int, view: Viewport, views: ScreenViews, split: bool, screen: Rect2, due: PackedInt32Array, seconds: PackedFloat64Array) -> int:
	var kernel: Object = WallSlide.kernel() if looks_native else null
	var world: World2D = view.find_world_2d() if view != null else null
	var canvas: RID = world.canvas if world != null else RID()
	if kernel != null and kernel.has_method(&"looks_due"):
		# Nil from a library whose `looks_due` takes other arguments: the twin runs.
		var listed: Variant = kernel.call(&"looks_due", nodes, ids, count, canvas, split, screen, views.to_screen if split else NO_VIEWS, views.count if split else 0, views.cell_points if split else _NO_CELL_POINTS, views.cell_counts if split else _NO_CELL_COUNTS, ScreenViews.CORNERS_MOST, ON_SCREEN_MARGIN, LOOK_TIME_MOST, due, seconds)
		if listed is int and int(listed) >= 0:
			return listed
	return gd_looks_due(nodes, ids, count, canvas, views if split else null, screen, due, seconds)


## `looks_due` in GDScript (`views` null: not split): the reference `BodyKernel.looks_due` mirrors,
## and the fallback.
static func gd_looks_due(nodes: PackedInt64Array, ids: PackedInt32Array, count: int, canvas: RID, views: ScreenViews, screen: Rect2, due: PackedInt32Array, seconds: PackedFloat64Array) -> int:
	var listed: int = 0
	for i in count:
		var at: int = ids[i]
		var body: Actor = instance_from_id(nodes[at]) as Actor if at >= 0 and at < nodes.size() and nodes[at] != 0 else null
		if body == null or not body.is_inside_tree() or body._look_time <= 0.0:
			continue
		due[listed] = at
		if body.get_canvas() != canvas:
			seconds[listed] = -1.0
			listed += 1
			continue
		var held: float = minf(body._look_time, LOOK_TIME_MOST)
		var on: bool = false
		if views != null:
			on = views.view_showing(body.global_position, ON_SCREEN_MARGIN) >= 0
		else:
			on = screen.has_point(body.get_global_transform_with_canvas().origin)
		if on:
			body._look_time = 0.0
			seconds[listed] = held
			listed += 1
		else:
			body._look_time = held
	return listed


## True when the body's feet are on screen or within ON_SCREEN_MARGIN pixels of it (in a view's cell
## while the screen is split).
func _on_screen() -> bool:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return true
	# While the screen is split (connected biomes CB6): in any view's cell.
	var views: ScreenViews = ScreenViews.on(viewport)
	if views != null and views.is_split():
		return views.view_showing(global_position, ON_SCREEN_MARGIN) >= 0
	return viewport.get_visible_rect().grow(ON_SCREEN_MARGIN).has_point(get_global_transform_with_canvas().origin)


## True while no controller drives it, it has no Mover and it keeps no time (props W2; see the
## class doc): the Tick does not step it. A prop with a `timer` row keeps time
## (`PropStateTriggers.keeps_time`): it is stepped, so its clock runs and its pools refill; so does a
## body that spawns in (its timer runs, or it would never land).
func is_still() -> bool:
	return controller == null and mover == null and spawn_left <= 0.0 and (state_triggers == null or not state_triggers.keeps_time())


## The body as a few values for the state hash while it rests (props W2; see the class doc): still,
## its health full, not down, dying or leaving, and every component as it was made
## (`ActorComponent.at_rest`); null otherwise, and the hash walks it member by member. The values
## are what may differ between two bodies made alike, and all of its state that may change while it
## rests (a snapshot's record of it, made before, is used while they are the same: `SnapshotAhead`):
## where it stands and aims, its size, the staff on show, its health and whether hits take any, and
## its room (Flow's room life finds it a tick after a prop was stood).
func rest_leaf() -> Variant:
	if not _rests():
		return null
	for component in _components:
		if not component.at_rest():
			return null
	return [state_position(), aim, size, ticking, health.health if health != null else -1.0, health.invincible if health != null else false, caster.current if caster != null else -1, room]


## Whether the body itself is as made, its components left out (`rest_leaf`).
func _rests() -> bool:
	if _down or _dying or _leaving or fall_left > 0.0 or spawn_left > 0.0 or not is_still() or possessed_by != null or phases != null:
		return false
	# What a step it took while driven may have left (a possession that ended).
	if _hold_shown or velocity != Vector2.ZERO or intent.pressed_bits != 0 or intent.held_bits != 0:
		return false
	return health == null or health.health == health.max_health


## The stop it is in, or is put in now, shows its looks as they are now once more: a harder hit met it already held.
func show_stop_anew() -> void:
	_hold_shown = false


## Whether it is exactly as `PropBody` made it, started in the state `in_state` (a prop placed in its
## layout: `FarProps`): at rest as `rest_leaf` has it, with the values that one tells apart as made too.
## Where it stands and what the systems hold of it (Combat's row) are the caller's to ask.
func is_as_made(in_state: StringName) -> bool:
	if prop == null or not _rests() or aim != Vector2.DOWN or size != 1.0 or not ticking:
		return false
	if health != null and health.invincible != prop.invincible:
		return false
	if caster != null and caster.current != 0:
		return false
	for component in _components:
		if component != state_triggers and not component.at_rest():
			return false
	return state_triggers == null or state_triggers.is_as_started(in_state)


## Move the body by `velocity` for `delta` seconds, sliding along the walls (see the class doc); when
## a wall changed the move, `velocity` is left as what it moved by. A body standing still is moved
## too: a wall laid over it (a Wall card's) pushes it out. A body with no Mover never moves (props
## W4: a prop stands in its own footprint, which would push it out; a possession drives it, and it
## still stands).
func move(delta: float) -> void:
	if delta <= 0.0 or mover == null:
		return
	var from: Vector2 = place()
	var motion: Vector2 = velocity * delta
	var unhindered: Vector2 = from + motion
	var to: Vector2 = unhindered
	# The grid asked for once (the bodies' step, performance pass 2026-11-28): the manager keeps one.
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	var holes: bool = grid != null and grid.has_holes()
	var crossed: bool = mover.crossing != Vector2.ZERO
	var found: int = 0
	var walked_room: int = RoomGrid.NO_PLACE
	# In the air (a jump) it slides on the walls alone: it crosses what lies on the floor, a prop's
	# ground and the holes, and its ground is looked at again once it has landed.
	# So does one gliding (`Mover.glide_to`): it comes to its place past props and over holes.
	# And one coming down off a prop its hover ended over (`Mover.settling`): whatever lies past its edge.
	# Under the ground it is on the floor whatever holds it up (`FadeAway.goes_under`).
	var under: bool = goes_under()
	var flying: bool = not under and ((mover.is_moving() and mover.is_airborne()) or mover.gliding or mover.settling)
	# One that hovers crosses what lies on the floor however it is moved, and falls into nothing.
	var held_up: bool = hovers()
	# A Void Step's wearer walks the void (`Mover.walks_void`, `RoomGrid.walk_mask`).
	var void_walk: bool = mover.walks_void and not under
	if flying and grid != null:
		to = grid.fly_body(from, motion, wall_radius(), grid.has_mouths() and passes_mouths(), void_walk)
		walked_room = grid.place_at(to) if grid.places() > 0 else RoomGrid.NO_PLACE
	elif grid != null:
		# The slides, the holes at its end and the place it ends in, in one call (`RoomGrid.walk_place`:
		# sim-native SN1, perf plan C2). Whether it passes mouths is only asked where the room has some:
		# the walk minds it only there.
		var radius: float = wall_radius()
		var walked: Vector4 = grid.walk_place(from, motion, mover.crossing * delta, radius, grid.has_mouths() and passes_mouths(), radius + HoleRules.GROUND_MARGIN, void_walk, held_up)
		to = Vector2(walked.x, walked.y)
		found = int(walked.z)
		walked_room = int(walked.w)
	mover.crossing = Vector2.ZERO
	set_place(to)
	if to != unhindered:
		# A dash held up head on by what it slides on ends there (`Mover.held_up`, boss plan OB10).
		mover.held_up(motion, to - from)
		velocity = (to - from) / delta
	# Over the void, or a room's hole, which the wearer walks as the void (the owner, 2026-12-09).
	# A hover holds it over a hole without the void's walk, never over the void.
	var over_void: bool = (void_walk or mover.on_void) and grid != null and (grid.is_void(to) or (grid.is_outside(to) if held_up and not void_walk else grid.is_hole(to)))
	if void_walk and not over_void and not flying and grid != null:
		mover.last_ground = to
		mover.has_last_ground = true
	if holes and not flying and not over_void:
		if not held_up:
			_check_ground(crossed, found)
		elif not grid.touches_hole(to, wall_radius() + HoleRules.GROUND_MARGIN) and not grid.over_ground(to, wall_radius()):
			# Over ground it could stand on: its last, should it fall.
			ground = to
			has_ground = true
	if over_void and not flying and not void_walk:
		_off_void()
	elif over_void and void_walk and is_downed() and mover.has_last_ground and fall_left <= 0.0:
		# Downed out on the void, out of its teammates' reach: it drifts back to the last floor it stood
		# on (the owner, 2026-12-09: "Drift to the last stepped ground"), smoothly, step by step.
		to = to.move_toward(mover.last_ground, VOID_DRIFT_SPEED * delta)
		set_place(to)
		over_void = grid.is_void(to) or grid.is_hole(to)
		walked_room = grid.place_at(to) if grid.places() > 0 else RoomGrid.NO_PLACE
	# In the air it is still over the void until it lands, walker or not (`_off_void` there).
	mover.on_void = over_void and (void_walk or flying)
	if held_up and grid != null:
		mover.over_props = grid.over_ground(place(), wall_radius())
	if grid != null and place() == to:
		# Its room (`find_room`): the walk's answer, where it ended.
		room = walked_room
	else:
		# Something since put it elsewhere (a boss on the nearest ground), or its node's place reads back
		# other than it was set (a parent's transform): asked where it is now.
		_find_room_in(grid)
	if actors != null and not actors.touch_ids.is_empty():
		_touch()


## Which place it stands in now (`room`, see its doc): read from the grid's places.
func find_room() -> void:
	_find_room_in(projectiles.grid() if projectiles != null else null)


## `find_room` with the grid already asked for (null: no projectile manager).
func _find_room_in(grid: RoomGrid) -> void:
	if grid != null and grid.places() > 0:
		room = grid.place_at(place())
	else:
		room = RoomGrid.NO_PLACE


## After a move in a room with holes (hub rework HR-H2, see the class doc): a body whose centre ends
## over a hole with nothing crossing (`crossed`: this move had a share that crosses; a move of its
## Mover with time left; a local stop holding it) falls, or, a boss, is put on the nearest ground;
## one standing clear of every hole keeps the place as its last ground. `found`: the walk's look at
## where it ended (`RoomGrid.walk_body`: over a hole, or within `HoleRules.GROUND_MARGIN` of one).
func _check_ground(crossed: bool, found: int) -> void:
	if fall_left > 0.0 or _dying or _leaving:
		return
	var at: Vector2 = place()
	if found == RoomGrid.WALKED_OVER_HOLE:
		if crossed or _hold_shown or mover.is_moving():
			return
		if never_falls():
			set_place(projectiles.grid().nearest_ground(at, wall_radius(), hovers()))
			return
		_fall()
	elif found != RoomGrid.WALKED_NEAR_HOLE:
		ground = at
		has_ground = true


## Its body stood over the void and the void no longer holds it (Void Step: its wearer took the relic
## off there; `Mover.on_void`): it falls as into a hole and comes back on the last floor it stood on
## (`Mover.last_ground`; else its last ground, never the void), or, a body that never falls, is put on
## the nearest ground. (A wearer downed there drifts back instead: `move`, VOID_DRIFT_SPEED.)
func _off_void() -> void:
	if fall_left > 0.0 or _dying or _leaving:
		return
	if mover.has_last_ground:
		ground = mover.last_ground
		has_ground = true
	if never_falls() or not returns_from_falls():
		set_place(projectiles.grid().nearest_ground(place(), wall_radius(), hovers()))
		return
	_fall()


## True for a body that never falls (a boss, question 10, and its partners, `EnemyBase.partners`): its walk stops at a lip, and whatever else
## leaves it over a hole puts it on the nearest ground.
func never_falls() -> bool:
	return data != null and (data.boss or partners_fallen > 0 or not partners.is_empty())


## True while a wizard drives it (connected biomes CB2, docs/milestones/connected-biomes.md, "Who
## passes a mouth"): its controller now is a seat's, its own body's or a body it possesses. Its move
## then walks through a bridge's mouth (`RoomGrid.MOUTH_CELL`); any other body's stops there as at a
## wall. By who drives it, never by its team. Never out of a sealed fight (connected biomes CB3,
## decision 10): a body in a sealed room is stopped at its mouths as at walls, downed or standing; a
## wizard outside walks in (the seal is one way).
func passes_mouths() -> bool:
	return controller != null and controller.seat >= 0 and (projectiles == null or not projectiles.grid().sealed_at(place()))


## True for a body a seat plays as its own (a wizard: its home controller has a seat), whoever drives it
## now: a possessed foe is not one, a wizard another possesses is. Anything else (enemies, elites,
## bosses, souls, props) is no seat's.
func is_seat_body() -> bool:
	return home_controller != null and home_controller.seat >= 0


## True for a body that comes back from a fall (a wizard: a seat's own body); anything else dies of it.
func returns_from_falls() -> bool:
	return is_seat_body()


## It falls now (see the class doc): whom to put it down to, its moves ended where it is, still.
func _fall() -> void:
	if fade != null:
		# Gone (its hover ended under its glow), it is back, and falls.
		fade.end_here()
	fell_by = combat.fall_blame(self) if combat != null else ActorsScript.NONE
	fall_left = HoleRules.FALL_SECONDS
	velocity = Vector2.ZERO
	mover.stop()
	write_row()
	if events != null:
		events.body_fell.emit(id)


## Its fall is over (see the class doc): its hurt shape back first (Combat needs its row), then a
## wizard is back on its last ground, pays the fall and is protected; anything else dies of it.
func _land() -> void:
	fall_left = 0.0
	write_row()
	if hurtbox != null and hurtbox.registered == (_down or not hurtbox.enabled):
		hurtbox.step()
	if not returns_from_falls():
		if combat == null or not combat.die_of_fall(self, fell_by):
			die(fell_by)
		return
	set_place(_ground_left())
	stand_clear()
	fell_by = ActorsScript.NONE
	if combat != null:
		combat.take_fall(self)
	if health != null and not _down and not _dying:
		health.protect(HoleRules.RETURN_PROTECTION)
	if events != null and not _dying:
		events.body_returned.emit(id, place())


## Its last ground, or the nearest there is: it has none yet, or that has given way since (`FloorBreak`).
func _ground_left() -> Vector2:
	if has_ground and (projectiles == null or not projectiles.grid().is_hole(ground)):
		return ground
	return projectiles.grid().nearest_ground(place(), wall_radius(), hovers()) if projectiles != null else place()


## A body in a fall, or over a hole however it is held there (a dash, a hover, downed), is stood on its last ground
## at once, and pays nothing: for a game about to stand (`EndingHold`), in which it would hang there. Any other is left.
func stand_off_holes() -> void:
	if _dying or _leaving or projectiles == null:
		return
	var falls: bool = is_falling()
	if not falls and not projectiles.grid().is_hole(place()):
		return
	fall_left = 0.0
	fell_by = ActorsScript.NONE
	velocity = Vector2.ZERO
	if mover != null:
		mover.stop()
	set_place(_ground_left())
	stand_clear()
	write_row()
	if falls and events != null:
		events.body_returned.emit(id, place())


## The rest of a step while it spawns in (see the class doc): it stands, thinks nothing and casts
## nothing; its hurt shape stays as it is, off as it first comes in, kept out of reach as it arrives (`Hurtbox`), and its looks step.
func _hold_spawning(delta: float) -> void:
	intent.clear()
	velocity = Vector2.ZERO
	if hurtbox != null and hurtbox.registered == (is_down() or not hurtbox.enabled):
		hurtbox.step()
	_step_looks(delta)


## Its looks' share of a step of `delta` seconds: stepped at once for a body stepped by hand; while
## the Tick steps it (`tick_step` with `looks_later`) the seconds are left for the frame's looks
## pass (`step_looks_due`), since a step steps no look (perf plan T4-11e: a look is a node, the main
## thread's).
func _step_looks(delta: float) -> void:
	if _looks_later:
		if seen.is_detached():
			_look_ticked += delta
		else:
			_look_time += delta
	else:
		for look in _looks:
			look.step(delta)


## It spawns in for `seconds` from now in the style of id `style` (enemy spawning EA1, see the class
## doc; spawn styles AS2): Flow calls it before the body is added to the tree, with the style it picked
## (`SpawnStyle.pick`), so its hurt shape is never registered while it spawns in. 0 or less (or not
## finite) stands it at once.
func spawn(seconds: float, style: StringName) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		spawn_left = 0.0
		spawn_seconds = 0.0
		spawn_style = &""
		write_row()
		return
	spawn_left = seconds
	spawn_seconds = seconds
	spawn_style = style
	velocity = Vector2.ZERO
	intent.clear()
	write_row()
	if combat != null:
		combat.arrives(self)
	if actors != null and id != ActorsScript.NONE:
		# Already in play: the Tick steps it until it lands, still or not.
		actors.set_still(id, is_still())


## It lies asleep where it stands and comes in as `entrance` says once `spawn_waits` is false: called as
## `spawn` is, before it is added to the tree.
func wait_to_enter(entrance: BossEntrance) -> void:
	spawn(entrance.seconds, BossEntrance.STYLE)
	spawn_waits = is_spawning()


## True while it spawns in (see the class doc).
func is_spawning() -> bool:
	return spawn_left > 0.0


## How far through its spawn it is, 0 as it starts to 1 as it lands (1 while not spawning: it
## stands): what Feel draws the spawn by.
func spawn_share() -> float:
	if spawn_left <= 0.0 or spawn_seconds <= 0.0:
		return 1.0
	return clampf(1.0 - spawn_left / spawn_seconds, 0.0, 1.0)


## True while a jump has it in the air (a Leap, content/spells/carriers/leap/; the owner, 2026-11-30):
## its Mover's (`Mover.is_airborne`, state). It is then out of reach: nothing hits, touches, heals or
## marks it, and it touches nothing (Combat, `air_changed`); it is not down (it still thinks and
## aims), and what was on it before it left the floor (a burn, a barrier) stays on it. It casts
## nothing until it lands (the owner, 2026-12-01): what it asks up there waits (`Caster.cast`,
## `SpellRuntime.body_in_air`).
func is_airborne() -> bool:
	return mover != null and mover.is_airborne()


## True while it is nowhere, faded out and not yet back (`FadeAway`, graveyard GY13).
func is_gone() -> bool:
	return fade != null and fade.is_gone()


## True while it is gone and nobody knows where (`FadeAway.is_hidden`): a Burrow's earth shows its way.
func is_hidden() -> bool:
	return fade != null and fade.is_hidden()


## True while it walks under the ground (`FadeAway.goes_under`).
func goes_under() -> bool:
	return fade != null and fade.goes_under()


## Its `FadeAway`, made now for a body whose scene and data gave it none (a card may take any body under the ground).
func vanisher() -> FadeAway:
	if fade == null:
		fade = FadeAway.new()
		_add_component(fade, "FadeAway")
		fade.setup(self)
	return fade


## Its `Polymorph`, made as it is first turned.
func polymorpher() -> Polymorph:
	if polymorph == null:
		polymorph = Polymorph.new()
		_add_component(polymorph, "Polymorph")
		polymorph.setup(self)
	return polymorph


## True while it is something else (a sheep; `Polymorph`).
func is_polymorphed() -> bool:
	return polymorph != null and polymorph.kind != null


## True while a daze or a freeze holds it still.
func is_held() -> bool:
	return combat != null and combat.own_pace(self, id) <= 0.0


## True while nothing reaches it and it reaches nothing: in the air, or gone.
func is_out_of_reach() -> bool:
	return is_airborne() or is_gone()


## Whether it lies flat on the floor, where shots pass over it (`Ambush`, `ProjectileManager.LAYER_LOW`).
func lies_flat() -> bool:
	return ambush != null and ambush.is_flat()


## It comes back to the floor, out of the ground, the air, a fall or its spawn: never in the wall of a bell that fell there
## meanwhile, and a boss lifts one it comes up in (`ProjectileWalls.stand_clear`).
func stand_clear() -> void:
	if projectiles == null:
		return
	var at: Vector2 = projectiles.stand_clear(place(), wall_radius(), data != null and (data.boss or data.is_mini_boss()))
	if at != place():
		set_place(at)


## True while it stands in play where it is: not down, falling or spawning in, and not gone. What
## whoever lets a body take, open, enter, revive or press something by where it stands asks.
func is_present() -> bool:
	return not is_down() and not is_gone()


## True while it may cast nothing, whoever drives it: all through a vanish, as a sheep, and for a moment once
## it has turned a player into one (`Caster.rest`).
func holds_casts() -> bool:
	return (fade != null and fade.is_fading()) or is_polymorphed() or (caster != null and caster.rests())


## How high it is drawn now (pixels; 0 on the floor): its jump's arc (`AirRules`). For looks only.
func air_height() -> float:
	return AirRules.height_at(mover.air_seconds(), mover.air_share()) if mover != null and mover.is_airborne() else 0.0


## It left the floor or came back to it (its Mover, the one that knows), or went or came back (its
## `FadeAway`), or stands where it arrived (its spawn over): Combat takes it out of
## reach or puts it back (`Combat.reach_changed`), and its row says so (`Actors.FLAG_AIR`: what
## core/spells reads, so a body in the air casts nothing until it lands; the owner, 2026-12-01).
func air_changed() -> void:
	write_row()
	if combat != null:
		combat.reach_changed(self)


## True while it falls (see the class doc).
func is_falling() -> bool:
	return fall_left > 0.0


## How far through its fall it is, 0 as it starts to 1 as it ends (0 while not falling): what Feel
## draws the fall by.
func fall_share() -> float:
	return clampf(1.0 - fall_left / HoleRules.FALL_SECONDS, 0.0, 1.0) if fall_left > 0.0 else 0.0


## The body was placed anew (a room starts, `Flow._bring_in`): its moves end quietly, a fall it was
## in is over with no landing, and it has no last ground until it stands somewhere.
func placed() -> void:
	velocity = Vector2.ZERO
	if fade != null:
		fade.drop()
	if polymorph != null:
		polymorph.drop()
	if mover != null:
		mover.drop()
	if caster != null:
		# A cast that waited for a landing in the room it left is not made in the next.
		caster.forget_waits()
	fall_left = 0.0
	fell_by = ActorsScript.NONE
	has_ground = false
	ground = Vector2.ZERO
	write_row()



## Tell every actor whose touch area this body overlaps where its move left it (its circle against
## the walls at its feet; `Actors.touching`), lowest id first: their `touched`. A body down (spawning
## too), dying or leaving touches nothing, and a body spawning is touched by nothing. Each tick it overlaps, so a prop that should hear it once leaves its
## `touched` state (content/props/README.md).
func _touch() -> void:
	if id == ActorsScript.NONE or is_down() or _dying or _leaving or is_out_of_reach():
		return
	var found: int = actors.touching(place(), wall_radius(), _touching)
	for i in found:
		if _dying or _leaving:
			# What a touched prop did ended this body (its blast): it touches no more.
			return
		var other := actors.node_of(_touching[i]) as Actor
		if other != null and other != self and not other.is_dying() and not other.is_leaving() and not other.is_spawning() and not other.is_out_of_reach():
			other.touched.emit(id)


## Whether it hovers, over props and pits (`Mover.is_held_up`): never while it is downed or under the ground.
func hovers() -> bool:
	return mover != null and mover.is_held_up() and not is_downed() and not goes_under()


## Whether it will still hover HOVER_AHEAD seconds on: what an AI goes by as it plans a way over a pit
## (one whose hover is about to end plans as on its feet).
func hovers_on(seconds: float = 0.0) -> bool:
	return hovers() and (mover.hover_worn or mover.hover_left > seconds + HOVER_AHEAD)


## Whether it would fall if it came down with its feet at `point` (a hop, a dash's end: an AI asks): over
## a hole, or for one that hovers on only over the void round the room.
func would_fall_at(point: Vector2, seconds: float = 0.0) -> bool:
	if projectiles == null:
		return false
	return projectiles.grid().is_outside(point) if hovers_on(seconds) else projectiles.grid().is_hole(point)


## The radius of the body against the walls: its footprint's circle (`Footprint.radius`).
func wall_radius() -> float:
	return footprint.radius if footprint != null else 0.0


## Advance the actor by `delta` seconds and set `velocity` (see the class doc for the order). The
## caller moves the body (`tick_step` does).
func step(delta: float) -> void:
	var full: float = delta
	# What it holds recharges in the simulation's time whatever holds the body (a hit-stop, a spawn,
	# a fall), as an item lying on the ground does (the recharge is the item's: ItemStack).
	if inventory != null and inventory.is_recharging():
		inventory.step(full)
	if polymorph != null:
		# So does the time it is a sheep: nobody is one for longer than its kind says.
		polymorph.count(full)
	# Each component is called only when it has something to do (performance pass, 2026-10-28):
	# a step runs for every actor every frame, and a call costs more than the checks here.
	if actors != null and (actors.held_count > 0 or actors.resting_count > 0) and id != ActorsScript.NONE:
		# A local stop (hit-stop in co-op): the body holds still while it lasts; the rest of the
		# game runs on. A step that outlasts it runs for what is left.
		delta = actors.spend_hold(id, delta)
		if delta <= 0.0:
			velocity = Vector2.ZERO
			if not _hold_shown:
				# What stopped it (a hit, a slam's impact) came after its own step, so its looks
				# catch up once: the stop shows that moment, not the step before.
				_hold_shown = true
				if _looks_later:
					# The Tick steps it: a step steps no look (perf plan T4-11e). Marked, and played
					# by the frame's looks pass (`_play_stops`).
					if not _stop_ticked:
						_stop_ticked = true
						_stops_ticked += 1
				else:
					# Looks left for the frame play the ticks before the stop first.
					if _look_time > 0.0:
						for look in _looks:
							look.step(_look_time)
						_look_time = 0.0
					for look in _looks:
						look.step(0.0)
			return
	_hold_shown = false
	intent.pressed_bits = 0
	if health != null and health.protecting:
		health.step(delta)
	if spawn_left > 0.0:
		if not spawn_waits:
			spawn_left -= delta
		if spawn_left > 0.0:
			_hold_spawning(delta)
			return
		# Landed: it steps as a standing body from this tick on (its hurt shape registers below), and
		# the actor table hears whether it is still now (it was not while it spawned in).
		spawn_left = 0.0
		stand_clear()
		air_changed()
		if actors != null and id != ActorsScript.NONE:
			actors.set_still(id, is_still())
		_signals.landed.emit()
	if fall_left > 0.0:
		fall_left -= delta
		if fall_left <= 0.0:
			_land()
			if _dying:
				return
	if phases != null and not is_gone():
		phases.step(delta)
	if possessed_by != null:
		possessed_by.step(delta)
	if controller != null:
		controller.think(self, delta)
		if combat != null and combat.own_dazed(self, id):
			# Dazed by a full stagger meter (gameplay/combat/README.md, "Stagger"): it acts no more
			# while it lasts, whoever drives it; its aim stays where it was.
			intent.clear()
	else:
		intent.clear()
	if fade != null:
		# After its driver thought: while it fades it stands and casts nothing.
		fade.step(delta)
	if intent.aim != Vector2.ZERO:
		aim = intent.aim.normalized() if front_guard == null else front_guard.turned(aim, intent.aim, delta)
	if state_triggers != null:
		# A prop's state clock (its `timer` rows), before its caster steps, as a controller's press;
		# slowed as a wind-up is (a chill stretches it, a freeze holds it).
		state_triggers.step(delta * (combat.own_pace(self, id) if combat != null else 1.0))
	if caster != null:
		caster.step(delta)
	if front_guard != null:
		front_guard.step(delta)
	if sky_call != null:
		sky_call.step(delta)
	if rod_fences != null:
		rod_fences.step(delta)
	if hooks != null:
		hooks.step(delta)
	if ambush != null:
		ambush.step(delta)
	if snuffing != null:
		snuffing.step(delta)
	if mover != null:
		mover.step(delta)
		if delta < full:
			# A step a hold covered part of moves the body for what is left of it (online-ready
			# N4): whoever moves it by its velocity moves it that far.
			velocity *= delta / full
			mover.crossing *= delta / full
	else:
		velocity = Vector2.ZERO
	if hurtbox != null and hurtbox.registered == (is_down() or not hurtbox.enabled):
		hurtbox.step()
	if _looks_later:
		if seen.is_detached():
			_look_ticked += delta
		else:
			_look_time += delta
	else:
		for look in _looks:
			look.step(delta)
	if home_controller != null and home_controller != controller:
		# Its own controller is away (it drives another actor, or another drives this one): it
		# still watches its body (a seat set aside shows its own wizard on its panel).
		home_controller.watch_home(self, delta)


## Whom it aims at: its driver's team (its home controller's while none drives it).
func team() -> int:
	return controller.team if controller != null else own_team()


## The team it is on by itself, whoever drives it now: its home controller's, else `idle_team` (a
## prop's is the world's). A possessed enemy's death is still an enemy's (Combat).
func own_team() -> int:
	return home_controller.team if home_controller != null else idle_team


## The human seat (0-3) driving it now, or -1.
func seat() -> int:
	return controller.seat if controller != null else ActorsScript.NONE


## Hand the actor to `guest` (a controller from elsewhere: possess), or to nobody with null. The
## controller driving it until now stops; the intent starts empty. A guest still driving another
## actor is taken off it first (that actor stands with no controller), so no controller ever
## drives two bodies.
func drive(guest: ActorController) -> void:
	if guest == controller:
		return
	if guest != null and is_instance_valid(guest.driving) and guest.driving != self:
		guest.driving.drive(null)
	if controller != null:
		var before: ActorController = controller
		controller = null
		if is_instance_valid(before):
			before.stopped(self)
			if before.driving == self:
				before.driving = null
	controller = guest
	intent.clear()
	if caster != null:
		# A cast the old driver wound up was its decision: it leaves no more (cast timing).
		caster.cancel_winds()
	if ambush != null:
		ambush.cancel()
	if snuffing != null:
		snuffing.cancel()
	if controller != null:
		controller.driving = self
		controller.started(self)
	# Whether anyone is in it is its view row's (`BodyView.is_empty`).
	view_due = true
	_tell_driver()


## Its identity across machines (`Actors.key_of`: its id and its birth; online-ready N5), 0 while it
## has no id. The menus name the body they show by it (items I8).
func key() -> int:
	return actors.key_of(id) if actors != null and id != ActorsScript.NONE else 0


## Give a guest controller back: the home controller drives again.
func release() -> void:
	drive(home_controller)


## The hand: the point the aim, the staff and the shot line up from.
func aim_pivot() -> Vector2:
	return place() + hand_offset


## Where spells start: the staff tip, `reach()` from the hand along the aim.
func muzzle_position() -> Vector2:
	return aim_pivot() + aim * reach()


## The staff tip's distance from the hand: the tip of the staff on show (`Caster.tip`, living
## staffs H3), or `staff_reach` when that staff names none.
func reach() -> float:
	var tip: float = caster.tip() if caster != null else 0.0
	return tip if tip > 0.0 else staff_reach


## Where the drawn staff ends behind the hand: `Caster.butt` against the aim from the hand (the
## hand itself without a caster). The whole staff runs from here to `muzzle_position`.
func butt_position() -> Vector2:
	return aim_pivot() - aim * (caster.butt() if caster != null else 0.0)


## Plants its staff on the floor, its foot at `foot` from the body's own (`AttackPlan.plants`): every cast along `way`
## leaves from there until `lift_staff`.
func plant_staff(foot: Vector2, way: Vector2) -> void:
	if not staff_planted:
		_hand_lifted = hand_offset
	staff_planted = true
	hand_offset = foot * size - way * reach()
	view_due = true


## Takes its planted staff up again (nothing for one it holds).
func lift_staff() -> void:
	if not staff_planted:
		return
	staff_planted = false
	hand_offset = _hand_lifted
	view_due = true


## The number it casts under in Spells and the projectile manager, -1 for none.
func caster_number() -> int:
	return _caster_number


## Open its caster in Spells (the Caster does, when the actor enters the tree) and return the
## number it casts under: its `id`, since Spells and the projectile manager cast by actor id
## (actors G3b); -1 when it has no id (a full table) or no Spells.
func open_caster_number() -> int:
	if _caster_number >= 0 or spells == null or id == ActorsScript.NONE:
		return _caster_number
	if spells.open_caster(id):
		_caster_number = id
	return _caster_number


## Close its caster in Spells (the actor leaves the tree): its staffs, holds and beams end.
func close_caster_number() -> void:
	if _caster_number >= 0 and spells != null and is_instance_valid(spells):
		spells.close_caster(_caster_number)
	_caster_number = -1


## True while the actor is down (a Downed component holds it; G7), falls (hub rework HR-H2) or
## spawns in (enemy spawning EA1): out of play to everything that asks.
func is_down() -> bool:
	return _down or fall_left > 0.0 or spawn_left > 0.0


## Down (`on`) or standing again. Called by the Downed component.
func set_down(on: bool) -> void:
	_down = on
	write_row()


## True while a Downed component holds it down (G7), falling or not: what a revive asks (a fall alone
## is no down to revive).
func is_downed() -> bool:
	return _down


## The actor is dead: the possession holding it ends, a home controller that is away possessing
## goes on without it, and it sends `died` and frees itself (once). In the tick's steps it stays in
## play to their end (its id open, in every table, `is_dying`) and is gone at the tick's close
## (`TreeLater.free_node`: its node leaves the tree there, its id closing in its `_exit_tree`), never
## at the engine's deletion, which a physics step of several ticks puts after the next one.
func die(killer: int) -> void:
	if _dying:
		return
	_end_rest()
	_dying = true
	# Its other half goes with it: none is left to fight on. The half crumbles the tick after, when this
	# body is freed, so it lets go of it now.
	for body: Actor in partners:
		if body.half_of == self:
			body.partners.erase(self)
	partners = partners.filter(func(body: Actor) -> bool: return body.half_of != self)
	if not partners.is_empty():
		# Its fight goes on with those that stand: its payoff waits for the last of them.
		begin_burst(true)
	write_row()
	if possessed_by != null:
		possessed_by.end()
	var away: ActorController = home_controller
	if away != null and away.get_parent() == self and not away.possessions.is_empty() and get_parent() != null:
		# Its possessions go on (owner, 2026-10-29): the controller leaves the body before it is
		# freed, and is freed itself when its last possession ends (`Possession.move_on`). It moves
		# on now for the simulation (`moving_on`), its node after the tick's steps (`TreeLater`).
		var onward: Node = get_parent()
		away.moving_on(onward)
		TreeLater.remove(away)
		TreeLater.add(onward, away)
	_signals.died.emit(killer)
	# Out of play and freed at the tick's close in the steps (outside them, at the frame's end):
	# asked of TreeLater, so the tick's steps change no node.
	TreeLater.free_node(self)


## True once `die` was called.
func is_dying() -> bool:
	return _dying


## True while it leaves the tree (its `_exit_tree` runs).
func is_leaving() -> bool:
	return _leaving


## Rests out of the tree (dormant pieces, gameplay/flow/README.md): its node leaves its parent, its id
## stays open (made dormant by the laying: `Actors.set_dormant`), and nothing of its state changes;
## `unrest` puts it back as it was. Only a laying calls it (main thread, the tick parked).
func rest() -> void:
	if _rest_parent != null or not is_inside_tree() or _leaving or _dying:
		return
	var parent: Node = get_parent()
	if parent == null:
		return
	_rest_parent = parent
	_resting = true
	parent.remove_child(self)
	_resting = false


## Back in the tree from resting (`rest`), under the parent it left, where it stood among its children
## (`_take_join_place`).
func unrest() -> void:
	if _rest_parent == null:
		return
	var parent: Node = _rest_parent
	_rest_parent = null
	if not is_instance_valid(parent):
		push_error("Actor %s: the parent it rested from is gone; it is freed." % name)
		_close_id()
		TreeLater.free_node(self)
		return
	_resting = true
	# Outside the steps (a laying, a restore) at once; in them (`_end_rest`) at their close, put in
	# its place by the close's layings (after its tree changes: a parent busy adding moves no child).
	TreeLater.add(parent, self)
	if is_inside_tree():
		_resting = false
	if TreeLater.held():
		TreeLater.lay(_take_join_place)
	else:
		_take_join_place()


## Back among its parent's children where it stood before it rested: before the first body that
## joined after it (`_join_order`), found by halves (a laying wakes a piece's bodies among the
## world's thousands). What is no body (a piece's layout) is passed over: the bodies keep their order.
func _take_join_place() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var last: int = get_index()
	var low: int = 0
	var high: int = last
	while low < high:
		var mid: int = (low + high) >> 1
		var probe: int = mid
		var other: Actor = null
		while probe < high and other == null:
			other = parent.get_child(probe) as Actor
			if other == null:
				probe += 1
		if other == null or other._join_order > _join_order:
			high = mid if other == null else probe
		else:
			low = probe + 1
	if low != last:
		parent.move_child(self, low)


## Its own and its children's entering done (`unrest` in the steps joins the tree at their close).
func _notification(what: int) -> void:
	if what == NOTIFICATION_POST_ENTER_TREE:
		_resting = false
		# Its transform's changes are told (`node_moved`): `show_places` passes over an asleep body only
		# while its node stands where it was put.
		set_notify_transform(true)
		_under_body = get_parent() is Actor
		_mark_node_moved()
	elif what == NOTIFICATION_TRANSFORM_CHANGED:
		# The engine tells it at its flush, in the frame: `show_places`' own writes mark too (one more
		# walk, which writes nothing).
		_mark_node_moved()


## Its node moved (or entered the tree) other than by `show_places`: the next one walks it.
func _mark_node_moved() -> void:
	if id != ActorsScript.NONE and actors != null and id < actors.node_moved.size():
		actors.node_moved[id] = 1


## Back in play from resting before something ends its play (`die`, `leave_play`: a pocket's foes
## crumbling, an add's caster gone): its id in play at once, its node back under its parent (at the
## steps' close in them), so it leaves as any body does and closes its id.
func _end_rest() -> void:
	if _rest_parent == null:
		return
	if actors != null and id != ActorsScript.NONE:
		actors.set_dormant(id, false)
	unrest()


## Before it first enters the tree: it is set up there with no actor id and nothing attached, until
## `take_id` (a far prop at a run's start, `FarProps`).
func stand_aside() -> void:
	_aside = true


## Gives its actor id back while it rests (`rest`; a far prop exactly as made, `FarProps`): its
## components let go of every system and it hears nothing. Returns its birth, for `take_id`. Only a
## laying calls it (main thread, the tick parked).
func give_up_id() -> int:
	var birth: int = actors.birth_of(id)
	_aside = true
	_let_go(true)
	return birth


## Back in the tree under the lowest free actor id, with the birth it had (`give_up_id`, or the one
## counted for it at the run's start), attached as any body that enters play. The caller sees that the
## table has room. Only a laying calls it.
func take_id(birth: int) -> void:
	_aside = false
	unrest()
	if not is_inside_tree():
		return
	_open_id(birth)
	for component in _components:
		component.attach()
	find_room()


## True while it rests out of the tree (`rest`).
func is_resting() -> bool:
	return _rest_parent != null or _resting


## Its id closed while it rests, for whoever frees it there: the game closing in a run (Flow's
## `_exit_tree`), when no parent it left takes it along. False (nothing done) for one in the tree.
func close_at_rest() -> bool:
	if _rest_parent == null:
		return false
	_close_id()
	return true


## The parent it is under, or rests from (`rest`): where a snapshot makes it again.
func rest_parent() -> Node:
	return _rest_parent if _rest_parent != null else get_parent()


## Rests or comes back as its id's dormancy says (`Actors.is_dormant`): after a snapshot restored the
## table (core/sim/snapshot.gd) and at a laying (Flow's `_rest_bodies`).
func follow_rest() -> void:
	if id == ActorsScript.NONE or actors == null:
		return
	if actors.is_dormant(id):
		rest()
	else:
		unrest()


## After a snapshot gave the body its state back (core/sim/README.md, "Snapshots"): each of its
## looks shows the body as it is now (`ActorLook.sync`), with no moment played; a still body's look
## is never stepped, so this is how it catches up.
func rebuild_derived() -> void:
	# A restore: its view rows and its node are walked again whatever they held.
	_quiet_takes = 0
	_mark_node_moved()
	_keep_restored_components()
	if id != ActorsScript.NONE and actors != null:
		# The place the snapshot gave it (`set_state_position`), which its node holds, and the
		# velocity it gave it (`velocity`'s setter keeps `_velocity` too: a body the restore made again
		# took it with no table yet).
		actors.places[id] = global_position
		actors.shown[id] = actors.places[id]
		actors.velocities[id] = _velocity
		keep_parent_xform()
	write_row()
	# A body the restore made again opened no id of its own (`_open_id`): its view row follows the
	# table's view from here (perf plan T4-11h: a detached one too).
	if actors != null:
		seen.follow(actors.view)
		seen_back.follow(actors.view)
	retake_view_shape()
	write_view()
	for look in _looks:
		if is_instance_valid(look):
			look.sync()


## The part a body gets in play (`polymorpher`) as a restore left it: one taken back to before it had it holds
## it no more, and one the restore made again is among its components.
func _keep_restored_components() -> void:
	for at in range(_components.size() - 1, -1, -1):
		if not is_instance_valid(_components[at]) or _components[at].is_queued_for_deletion():
			_components.remove_at(at)
	if polymorph != null and not _components.has(polymorph):
		_components.append(polymorph)


## Step and draw `look` from now on (a look made while the game runs: the possession ring). It
## is added as a child: after the tick's steps when made in them (`TreeLater.add`; a look is the
## view, never state).
## Asked in the Tick's steps, the look is set up and joins its looks after them too (`look_asked`,
## heard through `ViewLater`): its looks are the frame's, and a look in the tree is the main
## thread's (perf plan T4-11e).
func add_look(look: ActorLook) -> void:
	# Already its look: set up by it, or in play or joining it (`_looks.has`, a typed array's, would be
	# refused in a step for a look in the tree).
	if look == null or look.actor == self or TreeLater.in_play(look):
		return
	if not ViewLater.hears(_signals.look_asked, _on_look_asked):
		ViewLater.hear(_signals.look_asked, _on_look_asked)
	_signals.look_asked.emit(look, true)
	TreeLater.add(self, look)


## Stop stepping `look` and free it (out of its looks after the Tick's steps when asked in them,
## as `add_look`).
func remove_look(look: ActorLook) -> void:
	if look == null:
		return
	if not ViewLater.hears(_signals.look_asked, _on_look_asked):
		ViewLater.hear(_signals.look_asked, _on_look_asked)
	_signals.look_asked.emit(look, false)
	if is_instance_valid(look):
		TreeLater.free_node(look)


## Its looks set up (`ActorLook.setup`, and its damage numbers'): in `_set_up` outside the Tick's
## steps, at the close for a body that entered play in them (`looks_asked`). Not for a body that left
## play meanwhile (entered and left in the same steps).
func _set_up_looks() -> void:
	if _leaving:
		return
	for look in _looks:
		look.setup(self)
	damage_numbers.setup(self)


## `add_look` and `remove_look`, made: at once outside the Tick's steps, after them when asked there.
func _on_look_asked(look: ActorLook, add: bool) -> void:
	if not add:
		_looks.erase(look)
	elif is_instance_valid(look) and not _looks.has(look):
		look.setup(self)
		_looks.append(look)


## Its face among its looks (the first), or null: for whoever tells it something (the AI's glance),
## from the list it was set up with, never from its children.
func face() -> Face:
	for look in _looks:
		if look is Face:
			return look as Face
	return null


## The controller of the actor `caster` takes this actor (`possess_requested` for this id).
func _on_possess_requested(caster: int, target: int, seconds: float, _tag: int) -> void:
	if target != id or id == ActorsScript.NONE:
		return
	take_possession(caster, seconds)


## The controller of the actor `caster` possesses this actor for `seconds` (`Possession.begin`):
## what `possess_requested` for this id does. Returns the possession, or null when none started.
func take_possession(caster: int, seconds: float) -> Possession:
	if actors == null or id == ActorsScript.NONE:
		return null
	var by: Actor = actors.node_of(caster) as Actor
	return Possession.begin(by, self, seconds) if by != null else null


## The body leaves the tree: the possession holding it ends, and so do its home controller's when
## that controller leaves with it.
func _end_possessions() -> void:
	if possessed_by != null:
		possessed_by.end()
	if home_controller != null and is_instance_valid(home_controller) and home_controller.get_parent() == self:
		home_controller.end_possessions()


func _listen() -> void:
	if events != null and not events.possess_requested.is_connected(_on_possess_requested):
		events.possess_requested.connect(_on_possess_requested)


func _on_depleted(killer: int) -> void:
	if not downable:
		die(killer)


## The autoloads, for every service a test did not set (absolute paths only work in the tree).
func _find_services() -> void:
	if not is_inside_tree():
		return
	if events == null:
		events = EventBus.of(self)
	if combat == null:
		combat = get_node_or_null("/root/Combat") as CombatScript
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectilesScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	if actors == null:
		actors = get_node_or_null("/root/Actors") as ActorsScript
	if sim == null:
		sim = Sim.found(self)


## Each kind of component once (the first child of its kind), the looks, the home controller.
func _find_components() -> void:
	_components.clear()
	_looks.clear()
	for child in get_children():
		if child is ActorController:
			if home_controller == null:
				home_controller = child as ActorController
		elif child is DamageNumbers:
			# Its own numbers (a boss's bigger ones); a second set is left alone.
			if damage_numbers == null:
				damage_numbers = child as DamageNumbers
		elif child is ActorLook:
			_looks.append(child as ActorLook)
		elif child is Health:
			health = _first(health, child) as Health
		elif child is Hurtbox:
			hurtbox = _first(hurtbox, child) as Hurtbox
		elif child is Contact:
			contact = _first(contact, child) as Contact
		elif child is Mover:
			mover = _first(mover, child) as Mover
		elif child is Caster:
			caster = _first(caster, child) as Caster
		elif child is Inventory:
			inventory = _first(inventory, child) as Inventory
		elif child is Footprint:
			footprint = _first(footprint, child) as Footprint
		elif child is FrontGuard:
			front_guard = _first(front_guard, child) as FrontGuard
		elif child is SkyCall:
			sky_call = _first(sky_call, child) as SkyCall
		elif child is RodFences:
			rod_fences = _first(rod_fences, child) as RodFences
		elif child is Hooks:
			hooks = _first(hooks, child) as Hooks
		elif child is Stats:
			stats = _first(stats, child) as Stats
		elif child is PropStateTriggers:
			state_triggers = _first(state_triggers, child) as PropStateTriggers
		elif child is FadeAway:
			# A wizard's (its scene's); an enemy's is added by its data (`_apply_data`).
			fade = _first(fade, child) as FadeAway
		elif child is Polymorph:
			polymorph = _first(polymorph, child) as Polymorph
		elif child is Digs:
			digs = _first(digs, child) as Digs
		elif child is Ambush:
			ambush = _first(ambush, child) as Ambush
		elif child is Snuffing:
			snuffing = _first(snuffing, child) as Snuffing
		elif child is Ghostly:
			ghost = _first(ghost, child) as Ghostly
		elif child is ActorComponent:
			# A kind the kit does not name (the wizard's Downed): stepped by nobody, attached too.
			_components.append(child as ActorComponent)
	if footprint == null:
		# Every actor stands on some ground (props W4): one with the default circle when its scene
		# has none, added as a boss's Phases is (a snapshot makes it again before `_ready`).
		footprint = Footprint.new()
		footprint.name = "Footprint"
		# A body hit as a box stands on that box's base (a bench on the ground under it).
		if hurtbox != null and hurtbox.is_box():
			footprint.fit_base(hurtbox.size, hurtbox.offset)
		add_child(footprint)
	if stats == null:
		# Every actor has stats (boss plan OB7, decision 22): the defaults, or its data's, taken as
		# it is set up. Added as the footprint is (a snapshot makes it again before `_ready`).
		stats = Stats.new()
		stats.name = "Stats"
		add_child(stats)
	if inventory == null:
		# Every actor holds things (items I8; owner, 2026-11-14: "every actor to have one"): a seat
		# possessing it builds, swaps and drops its staffs, and what it takes stays with the body.
		# Added as the footprint is (a snapshot makes it again before `_ready`); an untouched one
		# rests with its body (`Inventory.at_rest`).
		inventory = Inventory.new()
		inventory.name = "Inventory"
		add_child(inventory)
	if damage_numbers == null:
		# Every actor shows its hits (props W5; the owner, 2026-11-10: "Add the damage numbers to
		# every actor"): the plain numbers when its scene holds none.
		damage_numbers = DamageNumbers.new()
		damage_numbers.name = "DamageNumbers"
		add_child(damage_numbers)
	# Set up and attached in this order: the stats first (the caster builds its staffs at their
	# spell scale), health, the caster after the hurtbox (it names it), a prop's state triggers last
	# (they shape the hurt shape and footprint, and cast).
	# The inventory after the caster: it takes the staffs the caster was made with (items I3).
	var ordered: Array[ActorComponent] = [stats, health, hurtbox, contact, mover, footprint, caster, front_guard, hooks, sky_call, rod_fences, inventory, state_triggers, fade, polymorph, digs, ambush, snuffing, ghost]
	var at: int = 0
	for component in ordered:
		if component != null:
			_components.insert(at, component)
			at += 1


## `found` if there is one already (a second of a kind is left alone, with a warning), else `child`.
## `found` may be `child` itself: a body made again from a snapshot is given its members before its
## `_ready` (core/sim/snapshot.gd).
func _first(found: ActorComponent, child: Node) -> ActorComponent:
	if found != null and found != child:
		push_warning("Actor %s: a second %s is ignored." % [name, child.name])
		return found
	return child as ActorComponent


## The enemy's numbers to its components: health (by `stat_scale`), speed, touch, size and its 1-4
## staffs (enemy AI AI4, docs/milestones/M2-enemy-ai.md). Without a staff the caster is left out.
func _apply_data() -> void:
	if data == null:
		return
	if health != null:
		health.max_health = _full_health()
	if mover != null:
		mover.speed = data.move_speed
	if contact != null:
		contact.damage = data.contact_damage
	if data.size > 0.0 and not is_equal_approx(data.size, 1.0):
		set_size(data.size)
	if not data.phases.is_empty() and phases == null:
		phases = Phases.new()
		_add_component(phases, "Phases")
	var plays: Array[AIProfile] = data.profiles()
	if hooks == null and plays.any(func(one: AIProfile) -> bool: return one.hooks_any()):
		hooks = Hooks.new()
		_add_component(hooks, "Hooks")
	if digs == null and plays.any(func(one: AIProfile) -> bool: return one.digs_any()):
		digs = Digs.new()
		_add_component(digs, "Digs")
	if fade == null and (not data.relics.is_empty() or plays.any(func(one: AIProfile) -> bool: return one.burrows_any())):
		fade = FadeAway.new()
		_add_component(fade, "FadeAway")
	if ambush == null and plays.any(func(one: AIProfile) -> bool: return one.lies_any()):
		ambush = Ambush.new()
		_add_component(ambush, "Ambush")
	if snuffing == null and plays.any(func(one: AIProfile) -> bool: return one.snuffs_any()):
		snuffing = Snuffing.new()
		_add_component(snuffing, "Snuffing")
	if is_elite() and _elite_look() == null:
		# An elite's outline (connected biomes CB11): a look, added as a boss's presence is.
		var outline := EliteLook.new()
		outline.name = "EliteLook"
		add_child(outline)
		_looks.append(outline)
	if data.has_bar() and _boss_presence() == null:
		# A boss, or a body that shows a bar (`EnemyBase.shows_bar`), tells the HUD it is in play (boss
		# plan OB16): a look, added as its Phases are.
		var presence := BossPresence.new()
		presence.name = "BossPresence"
		add_child(presence)
		_looks.append(presence)
	if caster == null:
		return
	var held: Array[StaffCards] = own_staffs().duplicate()
	for stack: ItemStack in elite_staffs:
		# Its rolled staffs (RL5b) on the hands after its own, as rolled: their cards are theirs alone.
		if held.size() < Caster.MAX_STAFFS:
			held.append(StaffCards.make(stack.as_staff(), stack.cards))
	if held.is_empty():
		_components.erase(caster)
		caster = null
		return
	# The elite card goes on its own first staff only, never on a rolled one.
	caster.hold_staffs(held, elite_card if data.has_staffs() else &"")


## × the damage of its spell hits: its `Stats.power` and its place's `harm` (not that one for a spell of
## `own_harm`, `StaffBase.own_harm`).
func hits_with(own_harm: bool = false) -> float:
	var power: float = stats.power if stats != null else 1.0
	return power if own_harm else power * harm


## Its data's most health for the players in play, or that of the adds entry that called it; a ghost's share of it.
func _full_health() -> float:
	var alive: float = called_as.health_for(data, players, stat_scale) if called_as != null else data.health_for(players, stat_scale)
	return alive * Ghostly.HEALTH_SHARE if ghost != null else alive


## The staffs it came with: its data's, or those of the adds entry that called it (`EnemyAdds.staffs`).
func own_staffs() -> Array[StaffCards]:
	if called_as != null and not called_as.staffs.is_empty():
		return called_as.staffs
	return data.staffs if data != null else ([] as Array[StaffCards])


## The list of staffs it plays with now (`EnemyBase.entries_in`): its phase's, else the ones it came with.
func staff_entries() -> Array[StaffCards]:
	return data.entries_in(phases.current if phases != null else -1, own_staffs()) if data != null else ([] as Array[StaffCards])


## An enemy's coins into its own currency bag as it first comes (the owner, 2026-11-19: its data's
## `coins`, or a roll up to `coins_most`, keyed by its actor key, so after its id is open). None for
## an add, and nothing again for a body made from a snapshot (its inventory holds what was saved).
func _carry_coins() -> void:
	if data == null or inventory == null or inventory.carried or is_add:
		return
	var span: Vector2i = data.coin_range()
	var amount: int = span.x
	var rolled: bool = span.y > span.x
	var game: Sim = sim if sim != null else Sim.found(self)
	if rolled and game != null:
		var key: int = actors.key_of(id) if actors != null and id != ActorsScript.NONE else 0
		amount += game.chance_int(COINS_PURPOSE, key, 0, span.y - span.x + 1)
	if amount > 0:
		inventory.carry(ItemStack.of(ItemKinds.COIN, CoinBase.ID, amount), rolled)
	else:
		inventory.carried = true


## True for an elite (connected biomes CB11: it has an `elite_card`).
func is_elite() -> bool:
	return elite_card != &""


## Which row of the stagger rules the body's meter takes (the owner's decision of 2026-12-07,
## gameplay/combat/README.md, "Stagger"), read by Combat as it registers the body: its enemy data's
## (`EnemyBase.stagger`; an elite's `enemy` is `elite`), `wizard` for a body a seat calls home, `soul`
## for any other body (a soul, a totem), and none (`&""`: no meter) for a prop or any body of the
## world's team.
func stagger_kind() -> StringName:
	if data != null:
		return &"elite" if data.stagger == &"enemy" and is_elite() else data.stagger
	if prop != null or own_team() == ActorsScript.TEAM_WORLD:
		return &""
	if home_controller != null and home_controller.seat >= 0:
		return &"wizard"
	return &"soul"


## The hand its rolled staff `at` (of `elite_staffs`) is on (RL5b: after its data's own staffs), or -1
## for one past its hands, or with no Caster (in its bag then).
func rolled_hand(at: int) -> int:
	if at < 0 or at >= elite_staffs.size() or data == null or caster == null:
		return -1
	var hand: int = own_staffs().size() + at
	return hand if hand < Caster.MAX_STAFFS else -1


## The elite's outline (`EliteLook`), or null.
func _elite_look() -> EliteLook:
	for look in _looks:
		if look is EliteLook:
			return look as EliteLook
	return null


## The look that tells the HUD a boss is in play (`BossPresence`, boss plan OB16), or null.
func _boss_presence() -> BossPresence:
	for look in _looks:
		if look is BossPresence:
			return look as BossPresence
	return null


## `count` wizards are in play as it is laid, before it is added.
func lay_for(count: int) -> void:
	players = count
	laid_for = count


## `count` wizards are in play now (boss plan OB13): its most health follows its data's
## `health_per_player`, and its health keeps its share of it (`Health.rescale`).
func count_players(count: int) -> void:
	count = maxi(count, 1)
	if count == players:
		return
	players = count
	if data != null and health != null:
		health.rescale(_full_health())


## Make the body `factor` times its drawn size (a boss, a boss's phase): the node scales, and the
## points and shapes kept in pixels (hurt shape, body, hand and its footprint) with
## it. A hurt shape already registered is registered again at its new size.
func set_size(factor: float) -> void:
	if factor <= 0.0 or is_equal_approx(factor, size):
		return
	var by: float = factor / size
	size = factor
	scale = Vector2(factor, factor)
	body_offset *= by
	hand_offset *= by
	_hand_lifted *= by
	if footprint != null:
		footprint.scale_by(by)
	if front_guard != null:
		front_guard.scale_by(by)
	if sky_call != null:
		sky_call.scale_by(by)
	if hurtbox != null:
		hurtbox.radius *= by
		hurtbox.size *= by
		hurtbox.offset *= by
		if hurtbox.registered and TreeLater.in_play(self):
			hurtbox.detach()
			hurtbox.attach()
	write_row()


## Add `part`, a component its data asks for, as the child `called`.
## A part made in a tick's steps (a body turned, or taken under the ground, for the first time) is its body's at once
## and enters the tree with the tick's other changes: the tick's thread adds no node to it.
func _add_component(part: ActorComponent, called: String) -> void:
	part.name = called
	if is_inside_tree():
		TreeLater.add(self, part)
	else:
		add_child(part)
	_components.append(part)


func _open_id(birth: int = 0) -> void:
	if actors == null or id != ActorsScript.NONE:
		return
	id = actors.open(team(), ramp, seat(), birth)
	if id == ActorsScript.NONE:
		push_warning("Actor %s: the actor table is full, so this actor has no id." % name)
		return
	actors.set_node(id, self)
	actors.set_still(id, is_still())
	# Its row opens where its node stands (where it was made, or put while it had no id), at the
	# velocity it kept with none.
	if _entered_early:
		# Entering play in the steps: its parent's transform asked once (`parent_xform_now`), for
		# its place under it (`_node_place`'s sum) and for its row.
		var xf: Transform2D = parent_xform_now()
		actors.places[id] = xf * position
		actors.parent_xforms[id] = xf
	else:
		actors.places[id] = _node_place()
		keep_parent_xform()
	actors.shown[id] = actors.places[id]
	actors.velocities[id] = _velocity
	write_row()
	# Its view row follows this table's view (attached or a copy), and holds it as it opens.
	seen.follow(actors.view)
	seen_back.follow(actors.view)
	retake_view_shape()
	write_view()
	# The seat whose own body it is (a wizard): the HUD finds it there while it is away.
	if home_controller != null:
		actors.set_home(id, home_controller.seat)


func _close_id(kept: bool = false) -> void:
	# A stop not shown yet is no stop of its next life (a pooled totem opens again).
	_unmark_stop()
	# `_stop_due` is the frame's (its looks pass reads and clears it): not written by the tick's own
	# thread, which may run beside that pass (perf plan T4-11j). There the pass clears it anyway, a
	# frame after the close that set it, whatever the body has become.
	if not TickThread.in_steps():
		_stop_due = false
	if id != ActorsScript.NONE and actors != null and is_instance_valid(actors):
		# It keeps its velocity with no id (`velocity`), and its node shows where its row has it (its
		# row empties, and opens again from the node: a move this tick wrote the row alone).
		_velocity = actors.velocities[id]
		_show_closing_place(actors.places[id])
		actors.close(id, kept)
	id = ActorsScript.NONE


## Its node put where its row had it as its id closes (`at`, global): at once; for a body that left
## play in the steps (`leave_play`), as its node leaves the tree after them (the steps write no node);
## for one that entered play in them with no node in the tree yet, under the parent it entered (its
## node is out of the tree, no part of it).
func _show_closing_place(at: Vector2) -> void:
	if _entered_early:
		position = parent_xform_now().affine_inverse() * at
	elif _left_early:
		_closing_place = at
		_closing_due = true
	elif is_resting():
		# Out of its parent, which it stood still under: its node is where its row had it.
		pass
	elif global_position != at:
		global_position = at


## The actor table hears of a change of driver: the new team and seat.
func _tell_driver() -> void:
	if actors != null and id != ActorsScript.NONE:
		actors.set_driver(id, team(), seat())
		actors.set_still(id, is_still())


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state on the wire").
static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
	return StateForm.far_problem(state, [&"velocity", &"aim", &"body_offset", &"size"])
