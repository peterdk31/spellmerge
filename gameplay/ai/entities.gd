extends Node2D
## Entities (staffs B5): the decoys and familiars that cards make. One autoload ("Entities")
## keeps them in a fixed pool of rows, so a card spawning a familiar allocates nothing; a decoy is an
## actor made new for its row each time (below).
##
##     Events.entity_spawn_requested.emit(caster, &"decoy", at, 6.0, tag, -1)     # core/spells sends it
##
## Every entity belongs to the actor that cast it, its `owner` (the event's `caster`, an actor
## id; actors G3b). Whether that actor is seated (`Actors.seat_of`: a human drives it) or not
## sorts it into the pool's two parts; its team says whom a familiar casts at; its ramp colours
## both; its body (`Actors.node_of`) is what a decoy copies and a familiar circles.
##
## A **decoy** is an actor (gameplay/actor; owner, 2026-11-02): a copy of its caster's body
## (`DecoyLook`: the `Sprite` and its `Hat`, copied at spawn) with Health (DECOY_HEALTH), a
## Hurtbox, a Mover, a Caster with no cards (it tells the systems where it is and aims) and a
## `DecoyController`, which aims it at the nearest standing actor of another team, so what its
## card's triggers cast goes at its foes (core/spells fires a payload from an actor's body along
## that actor's aim). Its team is its owner's, and it belongs to its owner (`Actor.belongs_to`): its
## owner's shots pass it as they pass the owner's body; everything else hurts it (G3c). The other
## teams find it as they find any actor of another team (no lure: it is chased when it is the
## nearest). Homing on its card makes it creep toward its target within its homing reach, at
## SpellLimits.HOMING_DRIFT (as a homing rune creeps). It ends when its Health is used up (it is
## `downable`: Entities ends it instead of letting it die) or its time runs out; where it ended is
## its end point. A row makes a new decoy actor each time it holds one, so nothing of an earlier
## decoy carries over (a snapshot holds only the live ones; online-ready N10b): an ended decoy leaves
## the tree and is freed when its row next holds one, or with Entities. Entities steps its decoys
## itself, in `step`. A
## decoy is a regular actor (owner, 2026-11-06): a shield on its card is a barrier Combat keeps on
## it, and a deflect turns the shots round it as it appears, both given by core/spells
## (`CarrierDecoy`) once the decoy is in the world; nothing here guards it.
##
## A **familiar** is a small orb circling its caster (FAMILIAR_ORBIT px): the wizard, the body that
## fired the payload that made it (a decoy's; it stays where that was once the decoy ends), or for a
## familiar a trigger made the shot that fired it (a `core/projectiles` slot, followed while it
## flies) or the point it was made at, starting on the side where the card put it. It casts
## nothing itself: core/spells fires what its triggers give it (rules R4 F3), from the orb: every
## step Entities tells Spells where it is (`Spells.familiar_at`, by the key Spells gave it, rules
## R4 F8). With its wizard gone it stays where it was; with its shot gone it circles where the
## shot was last.
##
## An **enemy's** decoy and familiar (staffs F8d: an enemy that casts a staff with those cards)
## are the same in the enemy ramp: the decoy copies the enemy's `Sprite` and the familiar circles
## the enemy. The AI names its node for
## its actor (`set_enemy`) and, when it dies or leaves, ends its entities where they are
## (`enemy_gone`), so not even a `hold` one outlives it.
##
## Each seated owner has up to PER_PLAYER of each kind, and each other owner PER_ENEMY; one more
## ends their oldest of that kind. The unseated owners share ENEMY_ROWS rows of their own, so a
## crowd never takes a seat's; with those full, a new one ends the oldest of their part. An
## entity whose `seconds` is INF, or 0 or less, lasts until `entity_end_requested` with its tag
## (a `hold` switched off). Every end (time, hits, the cap, a request) sends `entity_ended` once,
## for core/spells (a decoy's end point). A new room or the end of the run clears them all
## quietly: their end points are gone with the room.
##
## Swap (`target_move_requested`) is heard by each enemy itself (`ai.gd`), not here.
##
## Nothing here allocates per frame; drawing is the decoy actors and one batch of the
## familiars, drawn by the shots' shader as orbit shots (the glow look, 2026-10-27): a small
## white-hot core in its owner's ramp and a tail that bends round its circle. All timing runs in step(delta), so tests drive it with fixed deltas.

const EventsScript := preload("res://core/events/events.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

const DECOY: StringName = &"decoy"
const FAMILIAR: StringName = &"familiar"
const PLAYER_SLOTS: int = 4
## `entity_spawn_requested`'s anchor when it is the caster's body, when it is the point it was made
## at, and the first of another actor's bodies (CASTER_BODIES - id: the body whose payload made it,
## a decoy's), as core/spells counts casters (`SpellRuntime.body_caster`).
const CASTER_BODY: int = -1
const CASTER_POINT: int = -2
const CASTER_BODIES: int = -3
## Live entities of one kind a seated owner, or another owner, may have.
const PER_PLAYER: int = 4
const PER_ENEMY: int = 2
## Rows in the pool: every kind for every seat first, then the rows all unseated owners share.
const PLAYER_ROWS: int = PLAYER_SLOTS * PER_PLAYER * 2
const ENEMY_ROWS: int = 32
const POOL_SIZE: int = PLAYER_ROWS + ENEMY_ROWS
## Every owner there is: the actor ids.
const ACTORS: int = ActorsScript.ACTORS

## A decoy's health (three of a bolt's hits).
const DECOY_HEALTH: float = 15.0
## The decoy's hit circle and where it sits from the feet: the wizard's own (Combat's numbers
## for a wizard, see flow.gd).
const DECOY_RADIUS: float = 8.0
const DECOY_OFFSET: Vector2 = Vector2(0.0, -12.0)

## The familiar circles this far from the wizard's body, this fast (radians a second).
const FAMILIAR_ORBIT: float = 20.0
const FAMILIAR_TURN: float = 2.5
const FAMILIAR_CENTRE: Vector2 = Vector2(0.0, -14.0)
## The orb: radius in pixels, outline and core.
## A familiar is drawn as an orbit shot of this hit radius (its zoom, see `look_zoom`).
const FAMILIAR_SIZE: float = 3.0
## The shot shaders (core/README.md, "The shot shaders"): a decoy's copy is a sprite in the shots'
## style (`DecoyLook`), a familiar an orbit shot drawn whole with its tail bent round its circle.
const ORBIT_SHADER: Shader = preload("res://core/projectiles/shot_orbit.gdshader")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const STRIDE: int = 16

## Above the room and the wizards, below the shots (`ProjectileManagerScript.DRAW_Z`): the
## autoload is drawn before the current scene, as the shots are.
const DRAW_Z: int = 40

## Not state: services, caches and scratch, set up again (core/sim/README.md).
## The decoy actors are a pool of nodes: each live one is a body of its own, which a snapshot keeps
## and Entities makes again (`remake_body`, `rebuild_derived`).
const DERIVED: Array[StringName] = [&"events", &"projectiles", &"actors", &"combat", &"spells", &"_decoys", &"_minds", &"_healths", &"_looks", &"_found_actors", &"found"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_caster", &"_enemies"]
## Not state: what only the drawing reads and writes (core/sim/README.md).
const VIEW: Array[StringName] = [&"_familiar_node", &"_familiars_shown"]

## The event bus and the projectile manager. Only tests set these, before adding the node;
## otherwise the "Events" and "Projectiles" autoloads.
var events: EventsScript = null
var projectiles: ProjectileManagerScript = null
## Spells, for a decoy's homing, its actor id and where a familiar is. Only tests set it; otherwise
## the "Spells" autoload.
var spells: SpellsScript = null
## The actor table. Only tests set it; otherwise the projectile manager's, else the "Actors"
## autoload.
var actors: ActorsScript = null
## Combat, for the decoy actors (they register their hurt circle there). Only tests set it;
## otherwise the decoys find the "Combat" autoload.
var combat: Node = null

## Per row. `_kind` is &"" for a free row. `_owner` is the actor that cast it (the events'
## `caster`), `_ramp` its ramp at spawn (the familiar's colours).
var _kind: Array[StringName] = []
var _owner: PackedInt32Array = PackedInt32Array()
var _ramp: PackedInt32Array = PackedInt32Array()
var _tag: PackedInt32Array = PackedInt32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _angle: PackedFloat32Array = PackedFloat32Array()
var _position: PackedVector2Array = PackedVector2Array()
## Spawn order, to find an owner's oldest.
var _born: PackedInt64Array = PackedInt64Array()
## An entity's key from Spells (`Spells.entity_key`, 0 for none): where a familiar is goes back by
## it, and every entity names it again as it ends.
var _key: PackedInt64Array = PackedInt64Array()
## The familiar's wizard or enemy, or null.
var _caster: Array[Node2D] = []
## The enemy of each actor id (`set_enemy`), or null.
var _enemies: Array[Node2D] = []
## Without a wizard: the point a familiar circles (INF for none), and the slot and sequence number
## of the shot it follows (-1 for none).
var _centre_at: PackedVector2Array = PackedVector2Array()
var _centre_slot: PackedInt32Array = PackedInt32Array()
var _centre_seq: PackedInt64Array = PackedInt64Array()
## The decoy actor of each row (null before its first), in the tree while the row is a decoy; out of
## it once the decoy ended, until the row's next decoy replaces it. DERIVED: a live decoy is a body
## (the actor table's), which a snapshot keeps and Entities makes again (`remake_body`).
var _decoys: Array[Actor] = []
## The Entities autoload (`/root/Entities`) while it is in the tree: what a controller of a body entering
## play in the tick's steps takes (`AIController.entering_play`), with no tree to ask.
static var found: Node = null
## Each row's decoy's mind, health and look, kept as it is made (`_make_decoy`): found with no lookup.
var _minds: Array[DecoyController] = []
var _healths: Array[Health] = []
var _looks: Array[DecoyLook] = []
## The `Actors` autoload, found as it is ready (`_actor_table`'s last fallback).
var _found_actors: ActorsScript = null
var _spawned: int = 0
var _live: int = 0


## The familiars' batch and its buffer, and the seconds its shader animates from.
var _familiar_node: MultiMeshInstance2D = null
## How many familiars the batch draws (its last write's), so a tick's end with none live and none
## drawn writes nothing.
var _familiars_shown: int = 0
var _familiar_buffer: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0
## What each team's AIs share (staggered fire; enemy AI AI6, docs/milestones/M2-enemy-ai.md),
## moved on by `step`.
var board: TeamBoard = TeamBoard.new()


func _init() -> void:
	z_index = DRAW_Z
	_familiar_node = MultiMeshInstance2D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = POOL_SIZE
	multimesh.visible_instance_count = 0
	_familiar_node.multimesh = multimesh
	var material := ShaderMaterial.new()
	material.shader = ORBIT_SHADER
	_familiar_node.material = material
	_familiar_node.name = "Familiars"
	add_child(_familiar_node)
	_familiar_buffer.resize(POOL_SIZE * STRIDE)
	for row in POOL_SIZE:
		_kind.append(&"")
		_caster.append(null)
		_centre_at.append(Vector2.INF)
		_centre_slot.append(-1)
		_centre_seq.append(0)
		_decoys.append(null)
	_enemies.resize(ACTORS)
	_owner.resize(POOL_SIZE)
	_ramp.resize(POOL_SIZE)
	_tag.resize(POOL_SIZE)
	_left.resize(POOL_SIZE)
	_key.resize(POOL_SIZE)
	_angle.resize(POOL_SIZE)
	_position.resize(POOL_SIZE)
	_minds.resize(POOL_SIZE)
	_healths.resize(POOL_SIZE)
	_looks.resize(POOL_SIZE)
	_born.resize(POOL_SIZE)


func _enter_tree() -> void:
	if name == &"Entities" and get_parent() == get_tree().root:
		found = self


func _exit_tree() -> void:
	if found == self:
		found = null


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	# The orbs are drawn from its rows at each tick's end, on the main thread (`hands_views`): a step
	# writes nothing of a node or the renderer (perf plan T4-11e).
	SimArea.join(self, &"Entities").steps(&"Entities", step).renewed_by(begin_run).hands_views(_write_familiars)
	if events == null:
		events = EventBus.of(self)
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectileManagerScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	_found_actors = get_node_or_null(^"/root/Actors") as ActorsScript
	use_familiar_look()
	if events == null:
		push_warning("Entities: the Events autoload is missing, so no decoy or familiar is ever made.")
		return
	events.entity_spawn_requested.connect(_on_spawn_requested)
	events.entity_end_requested.connect(_on_end_requested)
	events.room_entered.connect(_on_room_entered)
	events.run_ended.connect(_on_run_ended)


## Draws the familiars' orbs by the shader of the card whose carrier makes orbs, if it names one
## (`Spells.look_shaders(Carrier.LOOK_ORB)`; docs/milestones/card-looks.md, phase 3), or by
## ORBIT_SHADER, and warms it. Every orb is drawn in one batch, so by one shader: more than one card
## with an orb of its own would need a batch per shader, and is warned of (the first is used). Once
## when it is ready and at each run's start; nothing is asked per spawn, and no card id is named here.
func use_familiar_look() -> void:
	var shaders: Array[Shader] = spells.look_shaders(Carrier.LOOK_ORB) if spells != null else ([] as Array[Shader])
	if shaders.size() > 1:
		push_warning("Entities: %d cards draw their orbs by shaders of their own, but every orb is drawn in one batch: only %s is used" % [shaders.size(), shaders[0].resource_path])
	var material: ShaderMaterial = _familiar_node.material as ShaderMaterial
	var wanted: Shader = shaders[0] if not shaders.is_empty() else ORBIT_SHADER
	# Warmed before the first room as Entities draws it, one batch (Spells knows nothing of how).
	ShaderWarmupScript.want(wanted, ShaderWarmupScript.BATCH)
	if material.shader != wanted:
		material.shader = wanted


## Move time on: lifetimes and familiar orbits.
func step(delta: float) -> void:
	_clock += delta
	board.step(delta)
	if _live == 0:
		if not TreeLater.held():
			_write_familiars()
		return
	for row in POOL_SIZE:
		if _kind[row] == &"":
			continue
		_left[row] -= delta
		if _left[row] <= 0.0:
			_end(row, true)
			continue
		if _kind[row] == FAMILIAR:
			_step_familiar(row, delta)
			if _key[row] != 0 and spells != null:
				spells.familiar_at(_key[row], _position[row])
			continue
		var decoy: Actor = _decoys[row]
		# In the Tick's steps its looks are left for the frame's looks pass, as a body's the Tick
		# steps (perf plan T4-11e: a step steps no look); stepped by hand, at once.
		decoy.tick_step(delta, TreeLater.held())
		_position[row] = decoy.place()
		if decoy.health != null and decoy.health.is_depleted():
			_end(row, true)
	# Stepped by hand (a test, a sheet) the orbs are written at once; a Tick's step leaves them for
	# the tick's end (`_ready`, `hands_views`).
	if not TreeLater.held():
		_write_familiars()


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


## The oldest live decoy actor of the owner actor `caster`, or null (tests and the sheets).
func decoy_of(caster: int) -> Actor:
	for row in _rows_by_age():
		if _kind[row] == DECOY and _owner[row] == caster:
			return _decoys[row]
	return null


## How many entities of `kind` the owner actor `owner` has.
func count_owned(kind: StringName, owner: int) -> int:
	var found: int = 0
	for row in POOL_SIZE:
		if _kind[row] == kind and _owner[row] == owner:
			found += 1
	return found


## The enemy of the actor `caster` (`ai.gd`, when it opens its actor): its decoys copy it and its
## familiars circle it.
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
## same board every brain holds). Its decoy bodies go too: a fresh game makes a row's the first
## time it holds a decoy.
func begin_run() -> void:
	clear()
	use_familiar_look()
	for row in _decoys.size():
		var decoy: Actor = _decoys[row]
		if decoy != null and is_instance_valid(decoy):
			_free_decoy(decoy)
		_decoys[row] = null
	SimFresh.renew(self)


## End every entity quietly (no `entity_ended`).
func clear() -> void:
	for row in POOL_SIZE:
		if _kind[row] != &"":
			_end(row, false)


func _on_spawn_requested(caster: int, kind: StringName, at: Vector2, seconds: float, tag: int, anchor: int = CASTER_BODY) -> void:
	var owner: int = _owner_of(caster, tag)
	if owner < 0 or not at.is_finite() or is_nan(seconds):
		return
	if kind != DECOY and kind != FAMILIAR:
		push_warning("Entities: no entity of kind %s." % kind)
		return
	# The unseated owners' part of the pool (no seat drives the owner).
	var enemy: bool = not _seated(owner)
	if count_owned(kind, owner) >= (PER_ENEMY if enemy else PER_PLAYER):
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
	_angle[row] = 0.0
	_position[row] = at
	_key[row] = spells.entity_key if spells != null else 0
	_born[row] = _spawned
	_spawned += 1
	_live += 1
	var wizard: Node2D = _body_of(owner) if anchor == CASTER_BODY or kind == DECOY else null
	if kind == FAMILIAR and anchor <= CASTER_BODIES:
		# A payload of another body made it (a decoy's): it circles that body, as its wizard's.
		wizard = _body_of(CASTER_BODIES - anchor)
	_centre_at[row] = Vector2.INF
	_centre_slot[row] = -1
	if kind == FAMILIAR and (anchor >= 0 or anchor == CASTER_POINT):
		# A trigger made it: it circles the shot that fired the trigger, or the point.
		_centre_at[row] = at
		if anchor >= 0 and projectiles != null and projectiles.is_alive(anchor):
			_centre_slot[row] = anchor
			_centre_seq[row] = projectiles.get_seq_of(anchor)
			_centre_at[row] = projectiles.get_position_of(anchor)
	if kind == DECOY:
		_place_decoy(row, owner, tag, at, wizard)
	else:
		_caster[row] = wizard
		if wizard != null:
			# Start on the side of the wizard where the card put it.
			var from: Vector2 = at - _centre_of(wizard)
			_angle[row] = DMath.angle(from) if from != Vector2.ZERO else 0.0
			_position[row] = _orbit_point(row)
		elif _centre_at[row].is_finite():
			_position[row] = _orbit_point(row)


## Place row `row`'s decoy actor (made the first time) at `at` for `owner`: a copy of `body` on
## `owner`'s team, belonging to it, full of health, aiming the way it was cast (from `body`), and
## creeping toward its target when the card with `tag` homes. Spells hears its actor id
## (`Spells.entity_body`), so its triggers cast from it along its aim.
func _place_decoy(row: int, owner: int, tag: int, at: Vector2, body: Node2D) -> void:
	var decoy: Actor = _new_decoy(row)
	var mind: DecoyController = _minds[row]
	mind.team = _team_of(owner)
	mind.reach = CarrierDecoy.of(spells).homing_reach(tag) if spells != null else 0.0
	mind.started(decoy)
	decoy.belongs_to = owner
	decoy.ramp = _ramp[row]
	decoy.set_local_place(at)
	decoy.velocity = Vector2.ZERO
	if body != null:
		var from: Vector2 = at - (Actor.place_of(body) if TreeLater.in_play(body) else body.position)
		if not from.is_zero_approx():
			decoy.aim = from.normalized()
	_healths[row].reset(DECOY_HEALTH)
	var look: DecoyLook = _looks[row]
	look.copy_look(body)
	look.tint(ProjectileManagerScript.ramp_color(_ramp[row]).lerp(Color.WHITE, 0.4))
	# In play at once; its node joins Entities after the tick's steps (perf plan change 4, T4-7b).
	decoy.enter_play(self)
	# Entities steps it (`step`), not the Tick.
	decoy.ticking = false
	if spells != null and decoy.id >= 0:
		spells.entity_body = decoy.id


## Row `row`'s decoy actor made new, out of the tree (its ended one, if any, freed): every decoy
## starts as a fresh one, in every world alike.
func _new_decoy(row: int) -> Actor:
	var old: Actor = _decoys[row]
	if old != null and is_instance_valid(old):
		_free_decoy(old)
	_decoys[row] = null
	return _make_decoy(row)


## Frees an ended decoy, at once: one whose node is still in the tree, having left play in the tick's
## steps (`Actor.leave_play`), is gone for the simulation at once and freed after them
## (`TreeLater.free_at_once`).
func _free_decoy(decoy: Actor) -> void:
	TreeLater.free_at_once(decoy)


## The decoy actor of row `row`: its components and its controller.
func _make_decoy(row: int) -> Actor:
	var decoy := Actor.new()
	decoy.name = "Decoy%d" % row
	decoy.downable = true
	decoy.events = events
	decoy.projectiles = projectiles
	decoy.spells = spells
	decoy.actors = _actor_table()
	if combat != null:
		decoy.combat = combat
	var health := Health.new()
	health.name = "Health"
	health.max_health = DECOY_HEALTH
	decoy.add_child(health)
	var hurtbox := Hurtbox.new()
	# Named, as a snapshot finds a body's nodes by name (a body built in code: all of them).
	hurtbox.name = "Hurtbox"
	hurtbox.radius = DECOY_RADIUS
	hurtbox.offset = DECOY_OFFSET
	decoy.add_child(hurtbox)
	var mover := Mover.new()
	mover.name = "Mover"
	mover.speed = SpellLimits.HOMING_DRIFT
	decoy.add_child(mover)
	var footprint := Footprint.new()
	footprint.name = "Footprint"
	footprint.radius = DECOY_RADIUS
	decoy.add_child(footprint)
	var caster := Caster.new()
	caster.name = "Caster"
	decoy.add_child(caster)
	var look := DecoyLook.new()
	look.name = "Look"
	decoy.add_child(look)
	var mind := DecoyController.new()
	mind.name = "Mind"
	decoy.add_child(mind)
	_decoys[row] = decoy
	_minds[row] = mind
	_healths[row] = health
	_looks[row] = look
	return decoy


## A snapshot makes the decoy named `body_name` again (core/sim/snapshot.gd, "Bodies"; online-ready
## N10b): its row's actor made new, with its components and its mind, out of the tree, for the
## snapshot to write its state into and add here. Null for a name that is no row's.
func remake_body(body_name: StringName) -> Node:
	for row in POOL_SIZE:
		if body_name == StringName("Decoy%d" % row):
			return _new_decoy(row)
	return null


## A snapshot restored (online-ready N10b): each row's decoy found again among the children (a live
## one is a body the snapshot kept or made), and each live decoy's look copied again from its owner's
## body (the look is drawing, outside the state).
func rebuild_derived() -> void:
	for row in POOL_SIZE:
		var there: Actor = get_node_or_null(NodePath("Decoy%d" % row)) as Actor
		if there != null:
			_decoys[row] = there
		elif _decoys[row] != null and (not is_instance_valid(_decoys[row]) or _decoys[row].is_inside_tree()):
			_decoys[row] = null
		if _kind[row] != DECOY or _decoys[row] == null:
			continue
		var look: DecoyLook = _decoys[row].get_node_or_null(^"Look") as DecoyLook
		if look != null:
			look.copy_look(_body_of(_owner[row]))
			look.tint(ProjectileManagerScript.ramp_color(_ramp[row]).lerp(Color.WHITE, 0.4))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The decoys out of the tree are no children: they go with Entities.
		for decoy in _decoys:
			if decoy != null and is_instance_valid(decoy) and decoy.get_parent() == null:
				decoy.free()


func _on_end_requested(caster: int, tag: int) -> void:
	for row in POOL_SIZE:
		if _kind[row] != &"" and _owner[row] == caster and _tag[row] == tag:
			_end(row, true)


## A new world's room (`room_entered` of FIRST_ROOM): its decoys and familiars and the board go with
## the last world; a biome's later rooms keep them (connected biomes CB3).
func _on_room_entered(_room_id: StringName, room: int) -> void:
	if room != EventsScript.FIRST_ROOM:
		return
	board.clear()
	clear()


func _on_run_ended(_victory: bool) -> void:
	clear()


func _step_familiar(row: int, delta: float) -> void:
	_angle[row] = wrapf(_angle[row] + FAMILIAR_TURN * delta, -PI, PI)
	if not is_instance_valid(_caster[row]):
		_caster[row] = null
	_position[row] = _orbit_point(row)


## Where familiar `row` is now: on its circle round the wizard, the shot or the point it circles,
## or where it was without any.
func _orbit_point(row: int) -> Vector2:
	var wizard: Node2D = _caster[row]
	if wizard != null:
		return _centre_of(wizard) + DMath.from_angle(_angle[row]) * FAMILIAR_ORBIT
	var shot: int = _centre_slot[row]
	if shot >= 0:
		if projectiles != null and projectiles.is_alive(shot) and projectiles.get_seq_of(shot) == _centre_seq[row]:
			_centre_at[row] = projectiles.get_position_of(shot)
		else:
			_centre_slot[row] = -1
	if _centre_at[row].is_finite():
		return _centre_at[row] + DMath.from_angle(_angle[row]) * FAMILIAR_ORBIT
	return _position[row]


func _end(row: int, announce: bool) -> void:
	if row < 0 or _kind[row] == &"":
		return
	var kind: StringName = _kind[row]
	_kind[row] = &""
	_caster[row] = null
	_live -= 1
	var decoy: Actor = _decoys[row]
	# A live decoy is in the tree, under Entities (it is placed nowhere else, and Entities is an area,
	# stepped only in the tree).
	if decoy != null and TreeLater.in_play(decoy):
		# A move its payload asked of it (a dash) ends where it is: answered as it ends, so the
		# move's end point fires there, else dropped quietly; a decoy placed again starts with none.
		if decoy.mover != null:
			if announce:
				decoy.mover.stop()
			else:
				decoy.mover.drop()
		_position[row] = decoy.place()
		# Out of play: its id, hurt circle and caster close, and nothing aims at it any more; its node
		# leaves the tree after the tick's steps (perf plan change 4, T4-7b).
		decoy.leave_play()
		# A familiar circling it stays where it ended.
		for other in POOL_SIZE:
			if _kind[other] == FAMILIAR and _caster[other] == decoy:
				_centre_at[other] = _centre_of(decoy)
				_caster[other] = null
	if announce and events != null:
		# Spells hears which of its tag's entities this is (its key), so this one's timer leaves. An
		# end inside a spawn (the cap) puts back the key the spawn is asking under.
		var asking: int = spells.entity_key if spells != null else 0
		if spells != null:
			spells.entity_key = _key[row]
		events.entity_ended.emit(_owner[row], kind, _position[row], _tag[row])
		if spells != null:
			spells.entity_key = asking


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


func _centre_of(wizard: Node2D) -> Vector2:
	return (Actor.place_of(wizard) if TreeLater.in_play(wizard) else wizard.position) + FAMILIAR_CENTRE


## Write the live familiars into their batch: orbit shots flying along their circle (the bend of
## FAMILIAR_ORBIT), in their owner's ramp. The drawing, so the main thread's and never a Tick's
## step's (perf plan T4-11e): at each tick's end (`hands_views`), and at once after a step by hand.
func _write_familiars() -> void:
	# Nothing live and none drawn: nothing to write (the common tick's: a tick's end calls it always).
	if _live == 0 and _familiars_shown == 0:
		return
	(_familiar_node.material as ShaderMaterial).set_shader_parameter(&"sim_time", _clock)
	var out: int = 0
	var size: float = ProjectileManagerScript.look_size(FAMILIAR_SIZE)
	var length: float = ProjectileManagerScript.look_length(FAMILIAR_SIZE)
	var code: float = ProjectileManagerScript.bend_code(1.0 / FAMILIAR_ORBIT)
	var zoom: int = ProjectileManagerScript.look_zoom(FAMILIAR_SIZE)
	for row in POOL_SIZE:
		if _kind[row] != FAMILIAR:
			continue
		# The way it flies: along its circle as the angle grows.
		var dir: Vector2 = Vector2(-DMath.sin(_angle[row]), DMath.cos(_angle[row]))
		var centre: Vector2 = _position[row] - dir * (length - size) * 0.5
		var i: int = out * STRIDE
		_familiar_buffer[i] = dir.x * length
		_familiar_buffer[i + 1] = dir.y * size
		_familiar_buffer[i + 2] = 0.0
		_familiar_buffer[i + 3] = centre.x
		_familiar_buffer[i + 4] = dir.y * length
		_familiar_buffer[i + 5] = -dir.x * size
		_familiar_buffer[i + 6] = 0.0
		_familiar_buffer[i + 7] = centre.y
		var data: Color = ProjectileManagerScript.look_color(_ramp[row], zoom, 0)
		_familiar_buffer[i + 8] = data.r
		_familiar_buffer[i + 9] = data.g
		_familiar_buffer[i + 10] = data.b
		_familiar_buffer[i + 11] = data.a
		_familiar_buffer[i + 12] = 1.0
		_familiar_buffer[i + 13] = 1.0
		_familiar_buffer[i + 14] = 1.0
		_familiar_buffer[i + 15] = 1.0 - (float(ProjectileManagerScript.KIND_ORBIT) + code) / ProjectileManagerScript.KIND_STEPS
		out += 1
	if out > 0:
		_familiar_node.multimesh.buffer = _familiar_buffer
	_familiar_node.multimesh.visible_instance_count = out
	_familiars_shown = out


## Familiars drawn right now (for tests).
func drawn_familiars() -> int:
	return _familiar_node.multimesh.visible_instance_count

