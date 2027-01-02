class_name AIController
extends ActorController
## The enemy AI as a controller (actors G6; enemy AI AI5, docs/milestones/M2-enemy-ai.md): it drives
## an actor (gameplay/actor) the way a seat's controller does, by writing the actor's intent and
## nothing else. The thinking is an `AIBrain` (`brain.gd`): it reads what each of the actor's
## staffs casts next and plays them by its behaviours, so a new enemy needs staffs and a profile,
## never code. It is a child of an enemy's actor scene, that actor's home controller; a possession
## (G9) may hand it another actor for a while, and then it plays that actor's staffs (a wizard's
## four, say) by its own profile.
##
## Its profile is its home actor's data's (`EnemyBase.profile`, else `AIProfile.fallback()`), or
## `profile` when set. Grudges (infighting) come from the driven actor's own `Actor.damaged` (sent
## with every `damage_dealt` naming it): nothing here listens on the bus (performance pass,
## 2026-10-28). It names its home actor to Entities (`set_enemy`), so its totems copy it, and ends them when it leaves the tree (`enemy_gone`, before the actor's
## caster closes). The team board (`Entities.board`) lets its team stagger their attacks and tells
## it where its teammates stand and how hurt they are.
##
## All timing runs in `think(actor, delta)`, called by the actor's step, so tests drive it with
## fixed deltas. Nothing here allocates per step.

const EntitiesScript := preload("res://gameplay/ai/entities.gd")

## The executor's steps (`AIBrain.State`).
const State := AIBrain.State

## The brain's timings, named here for the code that matches them (the tests).
const RETARGET_TIME: float = AIBrain.RETARGET_TIME
const GRUDGE_TIME: float = AIBrain.GRUDGE_TIME
const SIGHT: float = AIBrain.SIGHT
const CLOSE_ENOUGH: float = AIBrain.CLOSE_ENOUGH

## How often an enemy thinks: every THINK_EVERY ticks (20 times a second), the crowd staggered by
## actor id, each think given the seconds since its last (performance, 2026-11-17: the think was the
## largest part of a crowd's tick). Between thinks its intent stands: it walks and aims as it last
## decided, and a staff it holds stays held. A boss, a body it drives that is not its own (a
## possession), and one gone or under the ground (its `FadeAway` takes the intent of every step), think every tick. Tuned at 60 ticks a second: a run at another rate thinks as often
## a second (`Tick.at_rate`: every second tick at 30).
const THINK_EVERY: int = 3
const TickScript := preload("res://core/sim/tick.gd")
const ACROSS_BED := preload("res://gameplay/ai/behaviours/across_bed.gd")
## The ticks between thinks the game plays by (THINK_EVERY). A test switch: the AI's own tests set 1
## to script its reactions step by step (tests/gameplay/ai/ai_fixture.gd), and set it back.
static var think_every: int = THINK_EVERY

## Not state: the Entities service and its team board (hashed with Entities), the test switch
## `think_every`, and `target` and `grudge`,
## getters of the brain's REFS (core/sim/README.md).
const DERIVED: Array[StringName] = [&"entities", &"board", &"target", &"grudge", &"think_every", &"_parent_actor", &"_entered_early"]
## State as who it points at: the actor it drives, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_actor"]

## How it plays (null: its home actor's data's profile, else the shared default).
@export var profile: AIProfile = null

## Entities (its team board, its totems and souls). Only tests set it, before the actor is added; otherwise the
## "Entities" autoload is used.
var entities: EntitiesScript = null
## The team board. Only tests set it, before the actor is added; otherwise `Entities.board`.
var board: TeamBoard = null
## The thinking (made once).
var brain: AIBrain = AIBrain.new()

## The step it is in (`AIBrain.State`).
var state: int:
	get:
		return brain.state
## What it chases (a wizard, an actor, a totem), or null.
var target: Node2D:
	get:
		return brain.target
## The teammate that hurt it last, or null.
var grudge: Node2D:
	get:
		return brain.grudge
## How often it looked for a target (tests count it).
var lookup_count: int:
	get:
		return brain.lookup_count
## The windup of the attack under way, else the one the next attack of its telegraph staff would
## take (seconds).
var windup_time: float:
	get:
		return brain.windup_time if brain.state == AIBrain.State.WINDUP else brain.windup_for(brain.telegraph_staff())
## The rest after the attack under way, else after the next attack of its telegraph staff.
var recover_time: float:
	get:
		return brain.recover_time if brain.state == AIBrain.State.RECOVER else brain.rest_for(brain.telegraph_staff())

## The actor it drives now, or null.
var _actor: Actor = null
## The actor id it named to Entities (`set_enemy`), or -1.
var _named: int = -1
## Ticks since the last think, and the seconds they took (`think`).
var _unthought_ticks: int = 0
var _unthought: float = 0.0
## The actor it is a child of (its home, until it moves on from a dying body), or null: kept as it is
## parented and unparented, so its think asks the tree nothing (perf plan change 4).
var _parent_actor: Actor = null
## Its body entered play in the tick's steps (`entering_play`): its node's enter does nothing again.
var _entered_early: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		_parent_actor = get_parent() as Actor
	elif what == NOTIFICATION_UNPARENTED:
		_parent_actor = null


func _enter_tree() -> void:
	if _entered_early:
		# Done as its body entered play in the steps (`entering_play`).
		_entered_early = false
		return
	if entities == null:
		entities = get_node_or_null(^"/root/Entities") as EntitiesScript
	if _parent_actor != null and _parent_actor.is_resting():
		# Its body comes back from resting (`Actor.unrest`): it never forgot its entities.
		return
	# Back in the tree (the actor opened a new id first, as a parent enters before its children).
	if _actor != null and _actor == _parent_actor:
		_name_to_entities()


func _exit_tree() -> void:
	if _parent_actor != null and _parent_actor.is_resting():
		# Its body goes to rest (`Actor.rest`): its id stays open, its entities kept.
		return
	# Before the actor closes its caster and its id (children leave the tree first).
	_forget_entities()


## Its body enters play in the tick's steps, its node not yet in the tree: it finds the Entities
## autoload now, as it would as it enters the tree (`EntitiesScript.found`, with no tree to ask).
func entering_play() -> void:
	_entered_early = true
	if entities == null:
		entities = EntitiesScript.found as EntitiesScript


## Its body leaves play in the steps, before its node leaves the tree (or enters it): it forgets its
## body's entities now, as its node leaving the tree would.
func leaving_play() -> void:
	_entered_early = false
	_forget_entities()


## Its body dies while it is away possessing: it forgets its body's entities now, as its node leaving
## the body would, and is `parent`'s child for the simulation from now on.
func moving_on(parent: Node) -> void:
	_forget_entities()
	_parent_actor = parent as Actor


## It starts driving `actor` (its home actor's `_ready`, or a possession): a fresh chase.
func started(actor: Actor) -> void:
	_actor = actor
	# The crowd's thinks are spread over the ticks by actor id: the first comes within THINK_EVERY.
	_unthought_ticks = maxi(actor.id, 0) % TickScript.at_rate(think_every)
	_unthought = 0.0
	# Seeded by the actor id, so a run with the same actors repeats (and a crowd is staggered).
	brain.setup(actor, _profile_for(actor), maxi(actor.id, 0) * 7919 + 17)
	brain.entities = _entities()
	if board != null:
		brain.board = board
	else:
		brain.board = brain.entities.board if brain.entities != null else null
	bind(actor)
	_tell_lying(actor)
	if actor == _parent_actor:
		_name_to_entities()


## It stops driving `actor` (a guest took over): it forgets its target and its windup.
func stopped(actor: Actor) -> void:
	unbind(actor)
	brain.woken()
	brain.reset()
	_tell_lying(actor)
	_actor = null


## Its body is up and about from now on: one that would lie in wait does not (a ghost, `Entities`).
func wake() -> void:
	brain.woken()
	brain.reset()
	if _actor != null:
		_tell_lying(_actor)


## It hears when the body it drives is hurt and when its staffs are built.
func bind(actor: Actor) -> void:
	super(actor)
	if not actor.damaged.is_connected(_on_damaged):
		actor.damaged.connect(_on_damaged)
	if actor.caster != null and not actor.caster.staff_built.is_connected(_on_staff_built):
		actor.caster.staff_built.connect(_on_staff_built)


func unbind(actor: Actor) -> void:
	if actor.damaged.is_connected(_on_damaged):
		actor.damaged.disconnect(_on_damaged)
	if actor.caster != null and actor.caster.staff_built.is_connected(_on_staff_built):
		actor.caster.staff_built.disconnect(_on_staff_built)
	super(actor)


## Write the actor's intent for this step (`delta` seconds).
func think(actor: Actor, delta: float) -> void:
	if brain.actor != actor:
		started(actor)
	_unthought += delta
	_unthought_ticks += 1
	if _unthought_ticks < TickScript.at_rate(think_every) and not _thinks_every_tick(actor):
		# Its intent of the last think stands; one-step presses are not pressed again.
		return
	brain.think(_unthought, actor.intent)
	_tell_lying(actor)
	_unthought = 0.0
	_unthought_ticks = 0


## While it lies in wait nothing aims at its body (`Actors.set_passed_over`).
func _tell_lying(actor: Actor) -> void:
	if actor.actors != null:
		actor.actors.set_passed_over(actor.id, is_lying())


## A boss, a body not its own (a possession), and one that is steered out of sight (`FadeAway.takes_intent`) think every
## tick.
func _thinks_every_tick(actor: Actor) -> bool:
	return actor != _parent_actor or (actor.data != null and actor.data.boss) or (actor.fade != null and actor.fade.takes_intent())


## True from the start of the windup until the cast leaves: the attack is coming.
func is_telegraphing() -> bool:
	# Only a brain winding up telegraphs: the rest are answered by one read (asked every frame by
	# the body's look, `BodyView.is_telegraphing`).
	return (brain.state == AIBrain.State.WINDUP or brain.state == AIBrain.State.ATTACK or brain.state == AIBrain.State.CIRCLE) and brain.is_telegraphing()


## 0.0 at the start of the telegraph, 1.0 when the cast leaves; 0.0 when not telegraphing.
func telegraph_progress() -> float:
	return brain.telegraph_progress()


## True while it lies in wait (`AIProfile.wakes_within`): its look is a thing of the place's.
func is_lying() -> bool:
	return brain.state == AIBrain.State.LIE


## The element of the bed its wind-up aims across (`ActorController.lent`), for those that look for one.
func lent() -> StringName:
	return ACROSS_BED.lent(brain) if brain.profile != null and brain.profile.seeks_beds > 0.0 and is_telegraphing() else &""


## True while its brain stands through a phase change, or others hold its body unhurt
## (`ActorController.is_transitioning`).
func is_transitioning() -> bool:
	return brain.state == AIBrain.State.TRANSITION or (_actor != null and _actor.health != null and _actor.health.held)


## The gesture of what it winds up: of a dig that no staff does, else its staff's.
func winds_by() -> StringName:
	return brain.digs_by() if brain.is_digging() else super()


## The gesture it does while it is open after an attack, and how far through it it is.
func opens_by() -> StringName:
	return brain.opens_by()


func open_progress() -> float:
	return brain.open_progress()


## The staff its telegraph is for (the one wound up).
func telegraph_staff() -> int:
	return brain.telegraph_staff()


## A boss's phase began: stand through its transition, then play by its profile (if it has one).
func phase_started(_actor: Actor, phase: EnemyPhase) -> void:
	brain.transition(phase.transition, phase.profile)


func is_yet_to_attack() -> bool:
	return not brain.attack_began and not brain.profile.attack_plans.is_empty()


## Seconds the grudge still lasts (0 for none).
func grudge_left() -> float:
	return brain.grudge_left()


## `profile`, else the home actor's data's, else the shared default.
func _profile_for(actor: Actor) -> AIProfile:
	if profile != null:
		return profile
	# Written out, no array of the two: an array of bodies typed by their script takes no node in
	# the tree on the tick's thread (perf plan T4-11e), and `[home, actor]` is one.
	var home: Actor = _parent_actor
	if home != null and home.data != null:
		return home.data.profile_or_fallback()
	if actor != null and actor.data != null:
		return actor.data.profile_or_fallback()
	return AIProfile.fallback()


## A staff of the actor it drives was built anew.
func _on_staff_built(_at: int) -> void:
	brain.staffs_changed()


## Someone hurt the actor it drives.
func _on_damaged(caster: int, amount: float, _element: StringName) -> void:
	# A touch of no power (`Combat._powerless_touch`: the Runekeeper's rings) hurts nobody, so it is no grudge.
	if amount > 0.0:
		brain.hurt_by(caster)


## `entities` (else the "Entities" autoload, found as it enters the tree).
func _entities() -> EntitiesScript:
	return entities if entities != null and is_instance_valid(entities) else null


## Name its home actor to Entities by its id, so its totems copy it.
func _name_to_entities() -> void:
	if _actor == null or _actor.id < 0 or _entities() == null:
		return
	_named = _actor.id
	entities.set_enemy(_named, _actor)


## Its home actor leaves: its totems and souls end where they are.
func _forget_entities() -> void:
	if _named < 0:
		return
	if entities != null and is_instance_valid(entities):
		entities.enemy_gone(_named)
	_named = -1
