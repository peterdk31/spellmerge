extends Node2D
## Entities (staffs B5): the totems and lures that cards make and the souls that sigils summon. One
## autoload ("Entities") keeps them in a fixed pool of rows; each is an actor made new for its row each
## time (below).
##
##     Events.entity_spawn_requested.emit(caster, &"totem", at, 4.0, tag)     # core/spells sends it
##
## Every entity belongs to the actor that cast it, its `owner` (the event's `caster`, an actor
## id; actors G3b). Whether that actor is seated (`Actors.seat_of`: a human drives it) or not
## sorts it into the pool's two parts; its ramp colours it; its body (`Actors.node_of`) is what a
## totem's staff copies.
##
## A row makes a new actor each time it holds one, so nothing of an earlier one carries over (a
## snapshot holds only the live ones; online-ready N10b): an ended one leaves the tree and is freed
## when its row next holds one, or with Entities. Entities steps its bodies itself, in `step`. Each is
## `downable` (Entities ends it instead of letting it die) and belongs to its owner (`Actor.belongs_to`):
## its owner's shots pass it as they pass the owner's body. Where it ended is its end point.
##
## An **enemy's** totem (an enemy that casts a staff with that card) is the same in the enemy ramp: it
## copies the enemy's `Sprite`. The AI names its node for its actor (`set_enemy`) and, when it dies or
## leaves, ends its entities where they are (`enemy_gone`), so not even a `hold` one outlives it.
##
## Each seated owner has up to PER_PLAYER of each kind, and each other owner PER_ENEMY; one more
## ends their oldest of that kind. The unseated owners share ENEMY_ROWS rows of their own, so a
## crowd never takes a seat's; with those full, a new one ends the oldest of their part. An
## entity whose `seconds` is INF, or 0 or less, lasts until `entity_end_requested` with its tag
## (a `hold` switched off). Every end (time, hits, the cap, a request) sends `entity_ended` once,
## for core/spells (a totem's end point). A new room or the end of the run clears them all
## quietly: their end points are gone with the room.
##
## A **soul** (gameplay/ai/README.md, "Souls"; the owner, 2026-12-04) is asked for by a Caster whose
## staff holds a summoning sigil (`SigilBase.summons`, kind `SigilBase.SOUL`, its tag the hand that staff
## is on, lasting until sent away): an actor as a totem is (SOUL_HEALTH, a Hurtbox, a Mover of
## SOUL_SPEED whose walk stops at a hole's lip, a Caster) holding a copy of its holder's staff on its one hand, the cards it
## held then, driven by an `AIController` of SOUL_PROFILE whose brain keeps by its holder (`AIBrain.ward`,
## its spot one of SOUL_SPOTS: it plays the staff as any AI does, within its leash) and drawn by a
## `SoulLook` (the staff's head, a pale blue-white ghost with a soft glow, with its face). A wizards'
## side soul's spells pass every body of that side (`ProjectileManager.set_pass_allies`), every soul's
## pass its holder (`set_pass_actor`: an elite's souls spare it, the owner, 2026-12-04), and it belongs
## to its holder (`belongs_to`). Each staff of a holder that summons has at most `SigilBase.MOST_SOULS`
## (an unseated holder's, PER_ENEMY): an ask past that is let go. A soul whose
## health runs out falls (a wisp fades where it stood: `_wisps`) and comes back by its holder SOUL_RETURN
## seconds later, its row kept (still counted); one left more than SOUL_LEASH px behind is put back at
## its holder's feet. It ends only when sent away (`entity_end_requested` with its hand: its staff left
## the hand, lost the sigil or was built again), its holder gone, or the room, the run or a new world.
##
## A **totem** (`Totem`, core/spells/totem.gd; the owner, 2026-12-17: it took the Decoy carrier's
## place) is a body of its own: a carved post holding a copy of its caster's staff (`TotemLook`), aiming itself at the
## nearest foe (`AimController`, creeping when its card homes), so what its spell casts from it
## goes at its foes. It has TOTEM_HITS of health that each of the other teams' hits takes one of,
## whatever its damage (`Health.per_hit`; a status's tick takes none), and every spell of its own side
## passes through it (`Actor.allies_pass`). The other teams target it only when no other foe is found
## (`Actor.RANK_SHUNNED`, `AIBrain.nearest_foe`), and it does not draw them by itself.
##
## A **lure** (Taunt's, `ModifierBase.Behaviour.TAUNT`) is what a carrier that leaves a thing with no
## body behind it (a rune, a pool, a wall, a field, a portal, a black hole) leaves there, asked for by
## core/spells: an actor with no look, no health, no hurt circle and no ground (no spell hits it and
## nothing walks into it), standing on that thing (the shot it follows, `Spells.entity_slot`, while it
## lives; else where it was asked for) for as long as the thing lasts. A body that taunts (a lure, and
## a totem whose card has Taunt) is the target the other teams' AIs pick first within
## `SpellLimits.TAUNT_REACH` (`Actor.RANK_TAUNTS`, `ranked_for`).
##
## A **ghost** (gameplay/ai/README.md, "Ghosts"; the owner, 2026-12-26) is asked for by core/spells as a kill of a
## spell with Second Chance lands (`ghost_requested`): the foe that died, made anew by `Risen` on the side of
## the wizard whose kill it was, standing for the seconds asked (`Ghostly`: it rises, stands and leaves by its own
## clock, so its row's `_left` is INF). At most `Risen.MOST` of a wizard stand: one more sends the oldest away.
## It is no card's entity: its end is told to nobody.
##
## Swap (`target_move_requested`) is heard by each enemy itself (`ai.gd`), not here.
##
## Nothing here allocates per frame; drawing is the actors' own and the souls' wisps. All timing runs
## in step(delta), so tests drive it with fixed deltas.

const EventsScript := preload("res://core/events/events.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

const TOTEM: StringName = Totem.KIND
const LURE: StringName = &"lure"
## The kinds of body a card asks for (each a seated owner has up to PER_PLAYER of).
const CARD_KINDS: int = 2
const SOUL: StringName = SigilBase.SOUL
const GHOST: StringName = &"ghost"
## A ghost's tag: no card's and no hand's, so no `entity_end_requested` is for it.
const NO_TAG: int = -1
## The cue a ghost gets up with (content/cues).
const GHOST_CUE: StringName = &"second_chance"
const PLAYER_SLOTS: int = 4
## Live entities of one kind a seated owner, or another owner, may have (souls: per staff, below).
const PER_PLAYER: int = 4
const PER_ENEMY: int = 2
## The most staffs of one holder that summon (every hand it has, `Caster.MAX_STAFFS`), each with up to
## `SigilBase.MOST_SOULS` souls (an unseated holder's, PER_ENEMY).
const SOUL_STAFFS: int = Caster.MAX_STAFFS
## Rows in the pool: every kind for every seat first (PER_PLAYER totems and lures, and the souls
## of SOUL_STAFFS staffs, and its ghosts: 4 seats × (4 × 2 + 4 × 4 + 4) = 112), then the rows all unseated
## owners share.
const PLAYER_ROWS: int = PLAYER_SLOTS * (PER_PLAYER * CARD_KINDS + SOUL_STAFFS * SigilBase.MOST_SOULS + Risen.ROWS)
const ENEMY_ROWS: int = 32
const POOL_SIZE: int = PLAYER_ROWS + ENEMY_ROWS
## Every owner there is: the actor ids.
const ACTORS: int = ActorsScript.ACTORS

## A totem's hit circle and where it sits from the feet: a post a little narrower than a wizard.
const TOTEM_RADIUS: float = 7.0
const TOTEM_OFFSET: Vector2 = Vector2(0.0, -12.0)

## A soul (gameplay/ai/README.md, "Souls"; open questions for the owner): its health (1: any hit pops it,
## the owner, 2026-12-04, "Let's try with 1hp"), its hit circle and where it sits from the feet, how fast it floats, the seconds a fallen one
## takes to come back, how far it may be left behind before it is put back at its holder's feet (its
## brain keeps it within its profile's `leash`, SOUL_PROFILE; this is the last word), and the spots it
## rests at round its holder's feet, by the order they are taken (a ring of four, then two of six:
## SOUL_STAFFS × MOST_SOULS of them, every soul of a holder its own).
const SOUL_HEALTH: float = 1.0
const SOUL_RADIUS: float = 6.0
const SOUL_OFFSET: Vector2 = Vector2(0.0, -16.0)
const SOUL_SPEED: float = 130.0
const SOUL_RETURN: float = 6.0
const SOUL_LEASH: float = 320.0
## Where a soul's face sits on its body (as a wizard's: the look tells it where the head is).
const SOUL_FACE: Vector2 = Vector2(-5.0, -20.0)
const SOUL_SPOTS: Array[Vector2] = [
	Vector2(-30.0, -8.0), Vector2(30.0, -8.0), Vector2(-22.0, 22.0), Vector2(22.0, 22.0),
	Vector2(25.0, -35.0), Vector2(50.0, 0.0), Vector2(25.0, 35.0), Vector2(-25.0, 35.0), Vector2(-50.0, 0.0), Vector2(-25.0, -35.0),
	Vector2(0.0, -54.0), Vector2(61.0, -27.0), Vector2(61.0, 27.0), Vector2(0.0, 54.0), Vector2(-61.0, 27.0), Vector2(-61.0, -27.0),
]
## How a soul plays (an `AIBrain` on its holder's side, kept by it: content/enemies/profiles/soul.tres).
const SOUL_PROFILE: AIProfile = preload("res://content/enemies/profiles/soul.tres")

## Above the room and the wizards, below the shots (`ProjectileManagerScript.DRAW_Z`): the
## autoload is drawn before the current scene, as the shots are.
const DRAW_Z: int = 40

## Not state: services, caches and scratch, set up again (core/sim/README.md).
## The totem actors are a pool of nodes: each live one is a body of its own, which a snapshot keeps
## and Entities makes again (`remake_body`, `rebuild_derived`).
const DERIVED: Array[StringName] = [&"events", &"projectiles", &"actors", &"combat", &"spells", &"_bodies", &"_minds", &"_healths", &"_looks", &"_casters", &"_found_actors", &"found", &"_near", &"_near_centres", &"_near_radii", &"floors", &"_floor_rooms"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_enemies"]
## Not state: what only the drawing reads and writes (core/sim/README.md).
const VIEW: Array[StringName] = [&"_heads", &"_wisps"]

## The event bus and the projectile manager. Only tests set these, before adding the node;
## otherwise the "Events" and "Projectiles" autoloads.
var events: EventsScript = null
var projectiles: ProjectileManagerScript = null
## Spells, for a totem's homing and its actor id. Only tests set it; otherwise
## the "Spells" autoload.
var spells: SpellsScript = null
## The actor table. Only tests set it; otherwise the projectile manager's, else the "Actors"
## autoload.
var actors: ActorsScript = null
## Combat, for the totem actors (they register their hurt circle there). Only tests set it;
## otherwise the totems find the "Combat" autoload.
var combat: Node = null

## Per row. `_kind` is &"" for a free row. `_owner` is the actor that cast it (the events'
## `caster`), `_ramp` its ramp at spawn (its colours).
var _kind: Array[StringName] = []
var _owner: PackedInt32Array = PackedInt32Array()
var _ramp: PackedInt32Array = PackedInt32Array()
var _tag: PackedInt32Array = PackedInt32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _position: PackedVector2Array = PackedVector2Array()
## Spawn order, to find an owner's oldest.
var _born: PackedInt64Array = PackedInt64Array()
## An entity's key from Spells (`Spells.entity_key`, 0 for none): every entity names it again as it
## ends.
var _key: PackedInt64Array = PackedInt64Array()
## A lure's shot it stands on (`Spells.entity_slot`, -1 for none) and that shot's birth.
var _follow: PackedInt32Array = PackedInt32Array()
var _follow_seq: PackedInt64Array = PackedInt64Array()
## Scratch of `nearest_unshunned`'s scan (`Projectiles.targets_near`), reused.
var _near: Array[Node2D] = []
var _near_centres: PackedVector2Array = PackedVector2Array()
var _near_radii: PackedFloat32Array = PackedFloat32Array()
## The enemy of each actor id (`set_enemy`), or null.
var _enemies: Array[Node2D] = []
## The totem or soul actor of each row (null before its first), in the tree while the row is a totem
## or a standing soul; out of it once it ended or fell, until the row's next body replaces it. DERIVED:
## a live one is a body (the actor table's), which a snapshot keeps and Entities makes again
## (`remake_body`).
var _bodies: Array[Actor] = []
## A soul's row: the seconds until it comes back (above 0 while it has fallen) and which of SOUL_SPOTS
## it floats to.
var _back_in: PackedFloat32Array = PackedFloat32Array()
var _spot: PackedInt32Array = PackedInt32Array()
## A standing soul's or ghost's actor id while its spells pass its holder (`set_pass_actor`) and, of the
## wizards' side, its friends (`set_pass_allies`), else -1.
var _soul_id: PackedInt32Array = PackedInt32Array()
## The Entities autoload (`/root/Entities`) while it is in the tree: what a controller of a body entering
## play in the tick's steps takes (`AIController.entering_play`), with no tree to ask.
static var found: Node = null
## Each row's totem's or soul's mind, health, look and caster, kept as it is made (`_make_body`):
## found with no lookup.
var _minds: Array[ActorController] = []
var _healths: Array[Health] = []
var _looks: Array[ActorLook] = []
var _casters: Array[Caster] = []
## The `Actors` autoload, found as it is ready (`_actor_table`'s last fallback).
var _found_actors: ActorsScript = null
var _spawned: int = 0
var _live: int = 0


## The seconds the wisps fade by.
var _clock: float = 0.0
## The drawing of the souls (VIEW): each row's staff head (what its wisp shows), and the wisps fading
## where a soul fell or went (`SoulWisps`: a step asks, the tick's end draws, `_write_views`).
var _heads: Array[Texture2D] = []
var _wisps: SoulWisps = null
## What each team's AIs share (staggered fire; enemy AI AI6, docs/milestones/M2-enemy-ai.md),
## moved on by `step`.
var board: TeamBoard = TeamBoard.new()
## What the floors of the world lend to spells (the gardens' flower beds, `Events.floor_lends_told`), a map
## a room, for every AI to read; the cover area keeps them up to date and tells them again after a restore.
var floors: Array[FloorLends] = []
var _floor_rooms: Dictionary[int, FloorLends] = {}


func _init() -> void:
	z_index = DRAW_Z
	_wisps = SoulWisps.new()
	add_child(_wisps)
	_heads.resize(POOL_SIZE)
	for row in POOL_SIZE:
		_kind.append(&"")
		_bodies.append(null)
	_enemies.resize(ACTORS)
	_owner.resize(POOL_SIZE)
	_ramp.resize(POOL_SIZE)
	_tag.resize(POOL_SIZE)
	_left.resize(POOL_SIZE)
	_key.resize(POOL_SIZE)
	_position.resize(POOL_SIZE)
	_minds.resize(POOL_SIZE)
	_healths.resize(POOL_SIZE)
	_looks.resize(POOL_SIZE)
	_casters.resize(POOL_SIZE)
	_born.resize(POOL_SIZE)
	_back_in.resize(POOL_SIZE)
	_spot.resize(POOL_SIZE)
	_soul_id.resize(POOL_SIZE)
	_soul_id.fill(-1)
	_follow.resize(POOL_SIZE)
	_follow.fill(-1)
	_follow_seq.resize(POOL_SIZE)


func _enter_tree() -> void:
	if name == &"Entities" and get_parent() == get_tree().root:
		found = self


func _exit_tree() -> void:
	if found == self:
		found = null


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	# The wisps are drawn at each tick's end, on the main thread (`hands_views`): a step
	# writes nothing of a node or the renderer (perf plan T4-11e).
	SimArea.join(self, &"Entities").steps(&"Entities", step).renewed_by(begin_run).hands_views(_write_views)
	if events == null:
		events = EventBus.of(self)
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectileManagerScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	_found_actors = get_node_or_null(^"/root/Actors") as ActorsScript
	if events == null:
		push_warning("Entities: the Events autoload is missing, so no totem, lure or soul is ever made.")
		return
	events.entity_spawn_requested.connect(_on_spawn_requested)
	events.entity_end_requested.connect(_on_end_requested)
	events.ghost_requested.connect(_on_ghost_requested)
	events.floor_lends_told.connect(_on_floor_lends_told)
	events.room_entered.connect(_on_room_entered)
	events.run_ended.connect(_on_run_ended)


## Move time on: lifetimes, the totems and the souls.
func step(delta: float) -> void:
	_clock += delta
	var table: ActorsScript = _actor_table()
	var stopped: StoppedTime = table.stopped if table != null and table.stopped.left > 0.0 else null
	if stopped == null:
		# The teams' attacks take turns by its clock: it waits while either team's time stands.
		board.step(delta)
	if _live == 0:
		if not TreeLater.held():
			_write_views()
		return
	for row in POOL_SIZE:
		if _kind[row] == &"" or (stopped != null and stopped.stands(table.team_of(_owner[row]))):
			# None, or its owner's time stands still (`StoppedTime`), and its own with it.
			continue
		_left[row] -= delta
		if _left[row] <= 0.0:
			_end(row, true)
			continue
		if _kind[row] == SOUL and _back_in[row] > 0.0:
			_back_in[row] -= delta
			if _back_in[row] <= 0.0 and not _place_soul(row):
				_end(row, true)
			continue
		var body: Actor = _bodies[row]
		if _kind[row] == LURE and not _follow_shot(row):
			# The thing it stood on is gone: it goes too.
			_end(row, true)
			continue
		if _kind[row] == GHOST:
			_step_ghost(row, delta)
			continue
		if _kind[row] == SOUL:
			_pass_friends(row)
		# In the Tick's steps its looks are left for the frame's looks pass, as a body's the Tick
		# steps (perf plan T4-11e: a step steps no look); stepped by hand, at once.
		body.tick_step(delta, TreeLater.held())
		_position[row] = body.place()
		if body.health != null and body.health.is_depleted():
			if _kind[row] == SOUL:
				_fall_soul(row)
			else:
				_end(row, true)
		elif _kind[row] == SOUL and not _leash_soul(row):
			# Its holder is gone (left play, its id closed): it goes too.
			_end(row, true)
	# Stepped by hand (a test, a sheet) the wisps are written at once; a Tick's step leaves them for
	# the tick's end (`_ready`, `hands_views`).
	if not TreeLater.held():
		_write_views()


## How many entities are live, of `kind` (all kinds when empty) and the owner actor `caster`
## (all when -1).
func count(kind: StringName = &"", caster: int = -1) -> int:
	var found: int = 0
	for row in POOL_SIZE:
		if _kind[row] != &"" and (kind == &"" or _kind[row] == kind) and (caster < 0 or _owner[row] == caster):
			found += 1
	return found


## Where the live entities of the owner actor `caster` with `tag` are, the oldest first (tests and
## the sheets).
func positions_of(caster: int, tag: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for row in _rows_by_age():
		if _owner[row] == caster and _tag[row] == tag:
			out.append(_position[row])
	return out


## The nearest target of another team than `from_actor`'s within `ring` of `from` that is not
## shunned (`AIBrain.is_shunned`) and can be targeted, or null (`AIBrain.nearest_foe`, when two such or more
## stand nearer than every other foe).
func nearest_unshunned(from_actor: Actor, from: Vector2, ring: float) -> Node2D:
	if projectiles == null:
		return null
	var count: int = projectiles.targets_near(from, ring, ProjectileManagerScript.ACTOR_LAYERS, from_actor.team(), _near, _near_centres, _near_radii)
	var best: Node2D = null
	var best_d: float = INF
	for i in count:
		var node: Node2D = _near[i]
		if node == from_actor or AIBrain.is_shunned(node) or not AIBrain.can_target(node):
			continue
		var d: float = _near_centres[i].distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = node
	return best


## How many live bodies taunt (`Actor.RANK_TAUNTS`: a lure, a totem with Taunt).
func taunting() -> int:
	var found: int = 0
	for row in POOL_SIZE:
		if _kind[row] != &"" and _bodies[row] != null and _bodies[row].target_rank == Actor.RANK_TAUNTS:
			found += 1
	return found


## The oldest live body of `kind` (a totem, a lure) of the owner actor `caster`, or null (tests).
func body_of_kind(kind: StringName, caster: int) -> Actor:
	var best: int = -1
	for row in POOL_SIZE:
		if _kind[row] == kind and _owner[row] == caster and (best < 0 or _born[row] < _born[best]):
			best = row
	return _bodies[best] if best >= 0 else null


## The standing souls of the owner actor `caster`, the oldest first (tests and the sheets): a fallen
## one, waiting to come back, is not among them.
func souls_of(caster: int) -> Array[Actor]:
	var out: Array[Actor] = []
	for row in _rows_by_age():
		if _kind[row] == SOUL and _owner[row] == caster and _back_in[row] <= 0.0:
			out.append(_bodies[row])
	return out


## How many souls the staff on hand `hand` of the owner actor `owner` has, a fallen one counted.
func souls_of_staff(owner: int, hand: int) -> int:
	var found: int = 0
	for row in POOL_SIZE:
		if _kind[row] == SOUL and _owner[row] == owner and _tag[row] == hand:
			found += 1
	return found


## How many entities of `kind` the owner actor `owner` has.
func count_owned(kind: StringName, owner: int) -> int:
	var found: int = 0
	for row in POOL_SIZE:
		if _kind[row] == kind and _owner[row] == owner:
			found += 1
	return found


## The enemy of the actor `caster` (`ai.gd`, when it opens its actor): its totems copy it.
func set_enemy(caster: int, enemy: Node2D) -> void:
	if caster >= 0 and caster < ACTORS:
		_enemies[caster] = enemy


## The enemy of the actor `caster` is gone (`ai.gd`, as it closes its actor): its entities end
## where they are, each with `entity_ended`, so their `on expire` and blast still happen.
func enemy_gone(caster: int) -> void:
	set_enemy(caster, null)
	for row in POOL_SIZE:
		if _kind[row] != &"" and _owner[row] == caster:
			_end(row, true)


## A run starts (`Tick.begin_run`, online-ready N3b): every entity ends quietly (`clear`), and
## Entities is a fresh one's state (core/sim/sim_fresh.gd): its clock, rows and the AI board (the
## same board every brain holds). Its totem bodies go too: a fresh game makes a row's the first
## time it holds a totem.
func begin_run() -> void:
	clear()
	_floor_rooms.clear()
	floors.clear()
	for row in _bodies.size():
		var body: Actor = _bodies[row]
		if body != null and is_instance_valid(body):
			_free_body(body)
		_bodies[row] = null
	SimFresh.renew(self)


## End every entity quietly (no `entity_ended`).
func clear() -> void:
	for row in POOL_SIZE:
		if _kind[row] != &"":
			_end(row, false)


func _on_spawn_requested(caster: int, kind: StringName, at: Vector2, seconds: float, tag: int) -> void:
	var owner: int = _owner_of(caster, tag)
	if owner < 0 or not at.is_finite() or is_nan(seconds):
		return
	if kind != SOUL and kind != TOTEM and kind != LURE:
		push_warning("Entities: no entity of kind %s." % kind)
		return
	# The unseated owners' part of the pool (no seat drives the owner).
	var enemy: bool = not _seated(owner)
	if kind == SOUL:
		if souls_of_staff(owner, tag) >= (mini(SigilBase.MOST_SOULS, PER_ENEMY) if enemy else SigilBase.MOST_SOULS):
			# The staff's souls are its most (each staff that summons calls its own, a fallen one
			# counted): the ask is let go, none sent away.
			return
	elif count_owned(kind, owner) >= (PER_ENEMY if enemy else PER_PLAYER):
		_end(_oldest(kind, owner), true)
	var row: int = _free_row(enemy)
	if row < 0:
		# Only the enemies' rows fill up (the players' fit every kind of every player).
		_end(_oldest(&"", owner), true)
		row = _free_row(enemy)
		if row < 0:
			return
	_kind[row] = kind
	_owner[row] = owner
	_ramp[row] = _ramp_of(owner)
	_tag[row] = tag
	_left[row] = seconds if seconds > 0.0 else INF
	_position[row] = at
	# A soul is no card's: Spells keeps no key for it.
	_key[row] = spells.entity_key if spells != null and kind != SOUL else 0
	_born[row] = _spawned
	_spawned += 1
	_live += 1
	_back_in[row] = 0.0
	if kind == SOUL:
		_spot[row] = _free_spot(owner, row)
		if not _place_soul(row):
			_end(row, false)
		return
	_follow[row] = spells.entity_slot if spells != null and kind == LURE else -1
	_follow_seq[row] = spells.entity_seq if spells != null and kind == LURE else 0
	_place_body(row, kind, owner, tag, at, _body_of(owner))


## Row `row`'s soul placed at its holder's feet, standing anew (a fresh body, full of health, coming
## into view) with a copy of the staff on its holder's hand `_tag[row]` holding the cards it holds now,
## cast from that staff's own pool and cooldown (`Caster.share_pool`).
## False, and nothing placed, when its holder is no body in play or holds no staff on that hand.
func _place_soul(row: int) -> bool:
	var owner: int = _owner[row]
	var holder: Actor = _body_of(owner) as Actor
	var hand: int = _tag[row]
	if holder == null or not TreeLater.in_play(holder) or holder.caster == null or not holder.caster.has_staff(hand):
		return false
	var base: StaffBase = holder.caster.staff_of(hand)
	var soul: Actor = _new_body(row, SOUL)
	# Its components are found as it enters play: its Caster as it was made until then.
	var caster: Caster = _casters[row]
	var held: Array[StaffCards] = [StaffCards.make(base, holder.caster.cards_of(hand))]
	caster.hold_staffs(held)
	caster.start_levels = [holder.caster.levels_of(hand)]
	# It casts from its holder's staff's one pool and cooldown, in turn with that staff's other souls.
	caster.share_pool(holder, hand)
	var mind := _minds[row] as AIController
	mind.team = _team_of(owner)
	mind.entities = self
	mind.brain.ward = holder
	mind.brain.ward_spot = SOUL_SPOTS[_spot[row]]
	soul.belongs_to = owner
	soul.ramp = _ramp[row]
	soul.harm = holder.harm
	soul.set_local_place(holder.place())
	soul.velocity = Vector2.ZERO
	soul.aim = holder.aim
	_healths[row].reset(SOUL_HEALTH)
	_back_in[row] = 0.0
	_position[row] = holder.place()
	_heads[row] = base.worn_head()
	(_looks[row] as SoulLook).show_staff(base)
	soul.enter_play(self)
	soul.ticking = false
	# A soul passes its holder, and one of the wizards' side its friends; one of any other side hurts
	# every other body as every body does (enemies hurt each other: "Everything hurts everything").
	if projectiles != null and soul.id >= 0:
		_soul_id[row] = soul.id
		_pass_friends(row)
	return true


## Row `row`'s standing soul: its spells pass its holder (`set_pass_actor`) and, of the wizards' side,
## its friends (`set_pass_allies`), and its holder's pass what belongs to it (`set_pass_owned`: a
## summoner and its souls never hit each other, the owner, 2026-12-04), but for a cast that only heals
## (a mend: its friends are what it is for, and it hurts nobody), told before each of its steps from
## what each one's staffs cast next (a shot keeps what it hits as it was cast).
func _pass_friends(row: int) -> void:
	if _soul_id[row] < 0 or projectiles == null:
		return
	var caster: Caster = _bodies[row].caster
	var sense: CastSense = caster.next_cast_sense(0) if caster != null else null
	var passes: bool = sense == null or not sense.heals or sense.harms()
	if _team_of(_owner[row]) == ActorsScript.TEAM_WIZARDS:
		projectiles.set_pass_allies(_soul_id[row], passes)
	projectiles.set_pass_actor(_soul_id[row], _owner[row] if passes else -1)
	var holder: Actor = _body_of(_owner[row]) as Actor
	if holder == null or holder.caster == null:
		return
	projectiles.set_pass_owned(_owner[row], not _only_heals(holder.caster))


## A spell with Second Chance of the actor `caster` killed `target` at `at`: it gets up again as a ghost, if
## it may and the kill is a wizard's (`Risen`). With `Risen.MOST` of that wizard's up the oldest leaves for
## it; the ask is let go while that one still rises, and while no row or actor id is free.
func _on_ghost_requested(caster: int, target: Node, at: Vector2, seconds: float) -> void:
	var fallen := target as Actor
	var table: ActorsScript = _actor_table()
	if table == null or seconds <= 0.0 or not Risen.may_rise(fallen):
		return
	var raiser: Actor = Risen.raiser_of(caster, table)
	var row: int = _free_row(false)
	if raiser == null or row < 0 or count_owned(GHOST, raiser.id) >= Risen.ROWS or table.open_count() >= ACTORS:
		return
	var up: Array[Actor] = ghosts_of(raiser.id)
	if up.size() >= Risen.MOST and up[0].is_spawning():
		return
	var body: Actor = Risen.make(fallen, raiser, seconds)
	if body == null:
		return
	if up.size() >= Risen.MOST:
		up[0].ghost.send_away()
	_kind[row] = GHOST
	_owner[row] = raiser.id
	_ramp[row] = _ramp_of(raiser.id)
	_tag[row] = NO_TAG
	_left[row] = INF
	_position[row] = fallen.place()
	if projectiles != null and not fallen.hovers() and projectiles.is_hole(_position[row]):
		# Killed in the air over a hole, it gets up at the edge.
		_position[row] = projectiles.nearest_ground(_position[row], fallen.wall_radius())
	_key[row] = 0
	_born[row] = _spawned
	_spawned += 1
	_live += 1
	_back_in[row] = 0.0
	_follow[row] = -1
	_place_ghost(row, body, at)


## Row `row`'s ghost `body` in play where the foe it was fell, killed at `at`.
func _place_ghost(row: int, body: Actor, at: Vector2) -> void:
	var old: Actor = _bodies[row]
	if old != null and is_instance_valid(old):
		_free_body(old)
	body.name = _body_name(GHOST, row)
	_hand_services(body)
	_take_ghost(row, body)
	body.ramp = _ramp[row]
	body.set_local_place(_position[row])
	var mind := _minds[row] as AIController
	mind.entities = self
	body.enter_play(self)
	body.ticking = false
	# One that lay in wait alive does not again.
	mind.wake()
	body.find_room()
	if projectiles != null and body.id >= 0:
		_soul_id[row] = body.id
		_pass_side(row)
	if events != null:
		events.cue_shown.emit(_owner[row], GHOST_CUE, at, Vector2.UP, 0.0, ProjectileManagerScript.ramp_color(_ramp[row]), 0)


## Row `row`'s ghost and its parts, kept as `_make_body` keeps a soul's.
func _take_ghost(row: int, body: Actor) -> void:
	_bodies[row] = body
	_minds[row] = Risen.mind_of(body)
	_healths[row] = null
	_looks[row] = null
	_casters[row] = null


## One step of row `row`'s ghost: its own clock, then its body. With its health gone it leaves as when its time is up;
## one that fell down a hole is gone with its fall, one left to rest with a room goes too, and one whose raiser
## is out of play leaves.
func _step_ghost(row: int, delta: float) -> void:
	var body: Actor = _bodies[row]
	if body == null or not is_instance_valid(body) or body.is_resting() or not TreeLater.in_play(body):
		_end(row, false)
		return
	body.ghost.step(delta)
	if body.ghost.is_over():
		_end(row, false)
		return
	if _holder_of(row) == null:
		body.ghost.send_away()
	_pass_side(row)
	var fell: bool = body.is_falling()
	body.tick_step(delta, TreeLater.held())
	_position[row] = body.place()
	if body.health == null or not body.health.is_depleted() or body.ghost.leaving:
		return
	if fell:
		_end(row, false)
	else:
		body.ghost.send_away()


## Row `row`'s ghost: its spells pass its raiser and its raiser's side, but for one that can only heal: its mends
## are for them. One staff of several that harms is enough to spare them all.
func _pass_side(row: int) -> void:
	if _soul_id[row] < 0 or projectiles == null:
		return
	var passes: bool = _harms(_bodies[row].caster) or not _only_heals(_bodies[row].caster)
	projectiles.set_pass_allies(_soul_id[row], passes)
	projectiles.set_pass_actor(_soul_id[row], _owner[row] if passes else -1)


## True when a staff `caster` holds only heals with its next cast.
static func _only_heals(caster: Caster) -> bool:
	if caster == null:
		return false
	for hand in SpellLimits.STAFFS:
		var sense: CastSense = caster.next_cast_sense(hand)
		if sense != null and sense.heals and not sense.harms():
			return true
	return false


## True when a staff `caster` holds harms with its next cast.
static func _harms(caster: Caster) -> bool:
	if caster == null:
		return false
	for hand in SpellLimits.STAFFS:
		var sense: CastSense = caster.next_cast_sense(hand)
		if sense != null and sense.harms():
			return true
	return false


## The ghosts of the owner actor `caster` that stand or rise, the oldest first: one that leaves is not among them.
func ghosts_of(caster: int) -> Array[Actor]:
	var out: Array[Actor] = []
	for row in _rows_by_age():
		if _kind[row] == GHOST and _owner[row] == caster and _bodies[row] != null and not _bodies[row].ghost.leaving:
			out.append(_bodies[row])
	return out


## Row `row`'s soul fell (its health ran out): its body leaves play where it stood, a wisp fading there,
## and it comes back SOUL_RETURN seconds later (`step`), its row still its holder's.
func _fall_soul(row: int) -> void:
	_leave(row, SOUL, true)
	_back_in[row] = SOUL_RETURN


## Row `row`'s soul, left more than SOUL_LEASH px behind its holder (over a hole, round a wall), is
## put back at its holder's feet, coming into view again. False when its holder is no body in play.
func _leash_soul(row: int) -> bool:
	var soul: Actor = _bodies[row]
	var holder: Node2D = _holder_of(row)
	if holder == null:
		return false
	var feet: Vector2 = Actor.place_of(holder)
	if soul.place().distance_squared_to(feet) <= SOUL_LEASH * SOUL_LEASH:
		return true
	# A wisp where it was; its look comes into view again where it is put (`SoulLook`: a jump).
	_ask_wisp(row)
	soul.set_local_place(feet)
	soul.velocity = Vector2.ZERO
	_position[row] = feet
	return true


## Row `row`'s soul's holder, while it is a body in play; else null.
func _holder_of(row: int) -> Node2D:
	var holder: Node2D = _body_of(_owner[row])
	return holder if holder != null and TreeLater.in_play(holder) else null


## The first of SOUL_SPOTS no other soul of `owner` rests at (row `row` aside), else the first.
func _free_spot(owner: int, row: int) -> int:
	var taken: int = 0
	for other in POOL_SIZE:
		if other != row and _kind[other] == SOUL and _owner[other] == owner:
			taken |= 1 << _spot[other]
	for spot in SOUL_SPOTS.size():
		if taken & (1 << spot) == 0:
			return spot
	return 0


## Place row `row`'s totem or lure actor (`kind`, made new) at `at` for `owner`: a copy of
## `body` on `owner`'s team (a totem: a post with a copy of its staff; a lure: no look), belonging to
## it, full of health, aiming the way it was cast (from `body`), and creeping toward its target when
## the card with `tag` homes; it taunts when the card has Taunt (`Spells.entity_taunts`, a lure always).
## Spells hears its actor id (`Spells.entity_body`), so its triggers cast from it along its aim.
func _place_body(row: int, kind: StringName, owner: int, tag: int, at: Vector2, body: Node2D) -> void:
	var made: Actor = _new_body(row, kind)
	var mind := _minds[row] as AimController
	mind.team = _team_of(owner)
	mind.reach = 0.0
	if spells != null and kind == TOTEM:
		mind.reach = Totem.of(spells).homing_reach(tag)
	mind.started(made)
	made.target_rank = Actor.RANK_SHUNNED if kind == TOTEM else 0
	if kind == LURE or (spells != null and spells.entity_taunts(tag)):
		made.target_rank = Actor.RANK_TAUNTS
	made.allies_pass = kind == TOTEM
	made.belongs_to = owner
	made.ramp = _ramp[row]
	made.set_local_place(at)
	made.velocity = Vector2.ZERO
	if body != null:
		var from: Vector2 = at - (Actor.place_of(body) if TreeLater.in_play(body) else body.position)
		if not from.is_zero_approx():
			made.aim = from.normalized()
	if _healths[row] != null:
		_healths[row].reset(SpellLimits.TOTEM_HITS)
	var look := _looks[row] as CopyLook
	if look != null:
		look.copy_look(body)
		look.tint(ProjectileManagerScript.ramp_color(_ramp[row]).lerp(Color.WHITE, 0.4))
	if look is TotemLook:
		(look as TotemLook).stand(_left[row])
	# In play at once; its node joins Entities after the tick's steps (perf plan change 4, T4-7b).
	made.enter_play(self)
	# Entities steps it (`step`), not the Tick.
	made.ticking = false
	if spells != null and made.id >= 0:
		spells.entity_body = made.id


## Row `row`'s totem or soul actor (by `kind`) made new, out of the tree (its ended one, if any, freed):
## every one starts as a fresh one, in every world alike.
func _new_body(row: int, kind: StringName) -> Actor:
	var old: Actor = _bodies[row]
	if old != null and is_instance_valid(old):
		_free_body(old)
	_bodies[row] = null
	return _make_body(row, kind)


## A body row `row` kept out of the tree from before a snapshot was restored, freed as `there` takes its place.
func _let_go_of(row: int, there: Actor) -> void:
	var kept: Actor = _bodies[row] if is_instance_valid(_bodies[row]) else null
	if kept != null and kept != there and not kept.is_inside_tree():
		_free_body(kept)


## Frees an ended totem, at once: one whose node is still in the tree, having left play in the tick's
## steps (`Actor.leave_play`), is gone for the simulation at once and freed after them
## (`TreeLater.free_at_once`).
func _free_body(body: Actor) -> void:
	TreeLater.free_at_once(body)


## The totem or soul actor (by `kind`; a lure's: `_make_lure`) of row `row`, built out of the tree: its
## components (a Mover that creeps at the homing drift or takes a totem's move or, a soul's, floats at
## SOUL_SPEED; a Caster, for a totem's casts or the copy of a soul's holder's staff), its look (and a
## soul's face) and its controller.
func _make_body(row: int, kind: StringName) -> Actor:
	if kind == LURE:
		return _make_lure(row)
	var soul: bool = kind == SOUL
	var body := Actor.new()
	body.name = _body_name(kind, row)
	body.downable = true
	_hand_services(body)
	var health := Health.new()
	health.name = "Health"
	health.max_health = SOUL_HEALTH if soul else SpellLimits.TOTEM_HITS
	# A totem breaks after so many hits, whatever their damage.
	health.per_hit = 0.0 if soul else 1.0
	body.add_child(health)
	var hurtbox := Hurtbox.new()
	# Named, as a snapshot finds a body's nodes by name (a body built in code: all of them).
	hurtbox.name = "Hurtbox"
	hurtbox.radius = SOUL_RADIUS if soul else TOTEM_RADIUS
	hurtbox.offset = SOUL_OFFSET if soul else TOTEM_OFFSET
	body.add_child(hurtbox)
	var mover := Mover.new()
	mover.name = "Mover"
	mover.speed = SOUL_SPEED if soul else SpellLimits.HOMING_DRIFT
	body.add_child(mover)
	var footprint := Footprint.new()
	footprint.name = "Footprint"
	footprint.radius = SOUL_RADIUS if soul else TOTEM_RADIUS
	body.add_child(footprint)
	var caster := Caster.new()
	caster.name = "Caster"
	body.add_child(caster)
	var look: ActorLook = SoulLook.new() if soul else TotemLook.new()
	look.name = "Look"
	body.add_child(look)
	if soul:
		# After the look: it tells the face where the head is before the face steps.
		var face := Face.new()
		face.name = "Face"
		face.anchor = SOUL_FACE
		body.add_child(face)
	var mind: ActorController = null
	if soul:
		var brain := AIController.new()
		brain.profile = SOUL_PROFILE
		mind = brain
	else:
		mind = AimController.new()
	mind.name = "Mind"
	body.add_child(mind)
	_bodies[row] = body
	_minds[row] = mind
	_healths[row] = health
	_looks[row] = look
	_casters[row] = caster
	return body


## `body` handed the services Entities has (a body made in the steps finds none itself).
func _hand_services(body: Actor) -> void:
	body.events = events
	body.projectiles = projectiles
	body.spells = spells
	body.actors = _actor_table()
	if combat != null:
		body.combat = combat


## Row `row`'s lure (`LURE`): an actor with no look, health, hurt circle or ground, aiming itself (a
## `AimController` that never walks), so the other teams' AIs may target it and nothing else meets it.
func _make_lure(row: int) -> Actor:
	var body := Actor.new()
	body.name = _body_name(LURE, row)
	body.downable = true
	_hand_services(body)
	var mind := AimController.new()
	mind.name = "Mind"
	body.add_child(mind)
	_bodies[row] = body
	_minds[row] = mind
	_healths[row] = null
	_looks[row] = null
	_casters[row] = null
	return body


## The name of row `row`'s body of `kind` (a snapshot finds a pool's body by it, `remake_body`).
static func _body_name(kind: StringName, row: int) -> String:
	match kind:
		SOUL:
			return "Soul%d" % row
		LURE:
			return "Lure%d" % row
		GHOST:
			return "Ghost%d" % row
	return "Totem%d" % row


## Row `row`'s lure stands on the shot it follows while that shot lives (`_follow`); false once it is
## gone. A lure asked for at a point (none to follow) stands there.
func _follow_shot(row: int) -> bool:
	var slot: int = _follow[row]
	if slot < 0 or projectiles == null:
		return true
	if not projectiles.is_alive(slot) or projectiles.get_seq_of(slot) != _follow_seq[row]:
		return false
	var at: Vector2 = projectiles.get_position_of(slot)
	if at.is_finite():
		_bodies[row].set_local_place(at)
	return true


## The nearest body of rank `rank` (`Actor.target_rank`: RANK_TAUNTS, a lure or a totem with
## Taunt; RANK_SHUNNED, a totem) of another team than `from_actor`'s, standing within `reach` of it,
## or null (`AIBrain.nearest_foe`).
func ranked_for(from_actor: Actor, rank: int, reach: float) -> Node2D:
	if _live == 0 or from_actor == null:
		return null
	var from: Vector2 = from_actor.place()
	var best: Node2D = null
	var best_d: float = reach * reach
	for row in POOL_SIZE:
		if _kind[row] == &"" or _kind[row] == SOUL or _kind[row] == GHOST:
			continue
		var body: Actor = _bodies[row]
		if body == null or body.target_rank != rank or not TreeLater.in_play(body):
			continue
		if not ActorsScript.is_foe(from_actor.team(), body.team()):
			continue
		var d: float = body.place().distance_squared_to(from)
		if d <= best_d:
			best_d = d
			best = body
	return best


## A snapshot makes the totem named `body_name` again (core/sim/snapshot.gd, "Bodies"; online-ready
## N10b): its row's actor made new, with its components and its mind, out of the tree, for the
## snapshot to write its state into and add here. Null for a name that is no row's.
func remake_body(body_name: StringName) -> Node:
	for row in POOL_SIZE:
		for kind: StringName in [SOUL, TOTEM, LURE]:
			if body_name == StringName(_body_name(kind, row)):
				return _new_body(row, kind)
	return null


## A snapshot restored (online-ready N10b): each row's totem found again among the children (a live
## one is a body the snapshot kept or made), and each live totem's look copied again from its owner's
## body (the look is drawing, outside the state).
func rebuild_derived() -> void:
	for row in POOL_SIZE:
		var there: Actor = null
		for kind: StringName in [SOUL, TOTEM, LURE]:
			if there == null:
				there = get_node_or_null(NodePath(_body_name(kind, row))) as Actor
		if there == null and _kind[row] == GHOST:
			# Made again from its scene, as any enemy (core/sim/snapshot.gd).
			there = get_node_or_null(NodePath(_body_name(GHOST, row))) as Actor
			if there != null:
				_let_go_of(row, there)
				_take_ghost(row, there)
				continue
		if there != null:
			_let_go_of(row, there)
			_bodies[row] = there
			_minds[row] = there.get_node_or_null(^"Mind") as ActorController
			_healths[row] = there.get_node_or_null(^"Health") as Health
			_looks[row] = there.get_node_or_null(^"Look") as ActorLook
			_casters[row] = there.get_node_or_null(^"Caster") as Caster
		elif _bodies[row] != null and (not is_instance_valid(_bodies[row]) or _bodies[row].is_inside_tree()):
			_bodies[row] = null
		if _kind[row] == SOUL and _back_in[row] <= 0.0 and _bodies[row] != null and _bodies[row].caster != null:
			# Its look shows its staff again (drawing, outside the state).
			var staff: StaffBase = _bodies[row].caster.staff_of(0)
			_heads[row] = staff.worn_head() if staff != null else null
			var soul_look := _looks[row] as SoulLook
			if soul_look != null:
				soul_look.show_staff(staff)
			continue
		if _kind[row] != TOTEM or _bodies[row] == null:
			continue
		var look: CopyLook = _bodies[row].get_node_or_null(^"Look") as CopyLook
		if look != null:
			look.copy_look(_body_of(_owner[row]))
			look.tint(ProjectileManagerScript.ramp_color(_ramp[row]).lerp(Color.WHITE, 0.4))
		if look is TotemLook:
			(look as TotemLook).stand(_left[row], true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The bodies out of the tree are no children: they go with Entities.
		for body in _bodies:
			if body != null and is_instance_valid(body) and body.get_parent() == null:
				body.free()


func _on_end_requested(caster: int, tag: int) -> void:
	for row in POOL_SIZE:
		if _kind[row] != &"" and _owner[row] == caster and _tag[row] == tag:
			_end(row, true)


## What a room's floor lends (`floors`).
func _on_floor_lends_told(room: int, lends: FloorLends) -> void:
	FloorLends.tell(_floor_rooms, floors, room, lends)


## A new world's room (`room_entered` of FIRST_ROOM): its totems and souls and the board go with
## the last world; a biome's later rooms keep them (connected biomes CB3).
func _on_room_entered(_room_id: StringName, room: int) -> void:
	if room != EventsScript.FIRST_ROOM:
		return
	board.clear()
	clear()


func _on_run_ended(_victory: bool) -> void:
	clear()


func _end(row: int, announce: bool) -> void:
	if row < 0 or _kind[row] == &"":
		return
	var kind: StringName = _kind[row]
	# The row is free before its body leaves: what its leaving sets off (a move it asked answered, a
	# payload that asks for an entity) never finds it live and ends it twice.
	_kind[row] = &""
	_back_in[row] = 0.0
	_live -= 1
	_leave(row, kind, announce)
	if announce and events != null and kind != GHOST:
		# Spells hears which of its tag's entities this is (its key), so this one's timer leaves. An
		# end inside a spawn (the cap) puts back the key the spawn is asking under.
		var asking: int = spells.entity_key if spells != null else 0
		if spells != null:
			spells.entity_key = _key[row]
		events.entity_ended.emit(_owner[row], kind, _position[row], _tag[row])
		if spells != null:
			spells.entity_key = asking


## Whether a soul of `owner`'s stands (its spells passing, `_soul_id`).
func _has_standing_soul(owner: int) -> bool:
	for row in _kind.size():
		if _kind[row] != GHOST and _soul_id[row] >= 0 and _owner[row] == owner:
			return true
	return false


## Row `row`'s body (a totem's, a standing soul's: `kind`) leaves play where it stands, if it is in play:
## a move asked of it ends (answered when `announce`), and a soul's wisp fades where it stood (when
## `announce`: a quiet clear has no room left to draw in). A soul's spells stop passing its holder and
## friends whatever way it went (`_soul_id`), so an id handed out again passes nobody, and its holder's
## stop passing what belongs to it once no soul of its stands.
func _leave(row: int, kind: StringName, announce: bool) -> void:
	if (kind == SOUL or kind == GHOST) and _soul_id[row] >= 0:
		if projectiles != null:
			projectiles.set_pass_allies(_soul_id[row], false)
			projectiles.set_pass_actor(_soul_id[row], -1)
		_soul_id[row] = -1
		if projectiles != null and not _has_standing_soul(_owner[row]):
			projectiles.set_pass_owned(_owner[row], false)
	var body: Actor = _bodies[row]
	# A live body is in the tree, under Entities (it is placed nowhere else, and Entities is an area,
	# stepped only in the tree).
	if body != null and TreeLater.in_play(body):
		if kind == SOUL and announce:
			_ask_wisp(row)
		# A move its payload asked of it (a dash) ends where it is: answered as it ends, so the
		# move's end point fires there, else dropped quietly; a body placed again starts with none.
		if body.mover != null:
			if announce:
				body.mover.stop()
			else:
				body.mover.drop()
		_position[row] = body.place()
		# Out of play: its id, hurt circle and caster close, and nothing aims at it any more; its node
		# leaves the tree after the tick's steps (perf plan change 4, T4-7b).
		body.leave_play()
	elif body != null and kind == GHOST and body.is_resting():
		# Put to rest with its room: its id closes too.
		body.leave_play()


## The oldest entity of `kind` that `owner` has; with `kind` empty, the oldest in `owner`'s part
## of the pool (the seated owners' or the others'), whoever has it.
func _oldest(kind: StringName, owner: int) -> int:
	var best: int = -1
	var enemy: bool = not _seated(owner)
	for row in range(PLAYER_ROWS if enemy else 0, POOL_SIZE if enemy else PLAYER_ROWS):
		if _kind[row] == &"" or (kind != &"" and (_kind[row] != kind or _owner[row] != owner)):
			continue
		if best < 0 or _born[row] < _born[best]:
			best = row
	return best


## A free row in the players' part of the pool or the enemies', or -1.
func _free_row(enemy: bool) -> int:
	for row in range(PLAYER_ROWS if enemy else 0, POOL_SIZE if enemy else PLAYER_ROWS):
		if _kind[row] == &"":
			return row
	return -1


## The owner an `entity_spawn_requested` is for: its caster, an actor id; -1 for no actor, or a
## spell tag that names another caster.
func _owner_of(caster: int, tag: int) -> int:
	if caster < 0 or caster >= ACTORS:
		return -1
	if SpellTag.is_spell_tag(tag) and SpellTag.caster_of(tag) != caster:
		return -1
	return caster


## The body of the actor `owner` (an enemy named by `set_enemy`, else the node the actor table
## knows), or null. Only at spawn.
func _body_of(owner: int) -> Node2D:
	var enemy: Node2D = _enemies[owner]
	if is_instance_valid(enemy):
		return enemy
	var table: ActorsScript = _actor_table()
	return table.node_of(owner) as Node2D if table != null else null


func _rows_by_age() -> Array[int]:
	var rows: Array[int] = []
	for row in POOL_SIZE:
		if _kind[row] != &"":
			rows.append(row)
	rows.sort_custom(func(a: int, b: int) -> bool: return _born[a] < _born[b])
	return rows


## The actor table: `actors`, else the projectile manager's, else the "Actors" autoload.
func _actor_table() -> ActorsScript:
	if actors != null:
		return actors if is_instance_valid(actors) else null
	if projectiles != null and is_instance_valid(projectiles):
		return projectiles.actor_table()
	return _found_actors if _found_actors != null and is_instance_valid(_found_actors) else null


## True while a seat drives the actor `owner` (its entities use the seats' part of the pool).
func _seated(owner: int) -> bool:
	var table: ActorsScript = _actor_table()
	return table != null and table.seat_of(owner) != ActorsScript.NONE


func _team_of(actor: int) -> int:
	var table: ActorsScript = _actor_table()
	return table.team_of(actor) if table != null else ActorsScript.NONE


func _ramp_of(actor: int) -> int:
	var table: ActorsScript = _actor_table()
	return table.ramp_of(actor) if table != null else ActorsScript.NONE


## A wisp asked for where row `row`'s soul stands: its head's frame as it aimed, drawn fading at the
## tick's end (`_write_views`).
func _ask_wisp(row: int) -> void:
	var soul: Actor = _bodies[row]
	if _heads[row] == null or soul == null:
		return
	_wisps.ask(soul.place() + soul.hand_offset + Vector2(0.0, -SoulLook.LIFT), _heads[row], Vector2i(StaffLook.direction_of(soul.aim), clampi(_ramp[row], 0, StaffLook.RAMPS - 1)))


## The drawing, at each tick's end on the main thread (`hands_views`), and at once after a step by hand:
## the souls' wisps (`SoulWisps.draw`), by the `_clock`.
func _write_views() -> void:
	_wisps.draw(_clock)
