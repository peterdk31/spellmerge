class_name Stats
extends ActorComponent
## The body's stats (boss plan OB7, docs/milestones/boss-old-broom.md, "Actor stats"): its own copy
## of its `ActorStats` (core/base), taken as it enters play from its enemy's data
## (`EnemyBase.stats`), its prop's (`PropBase.stats`), else this component's `base` (a wizard's
## scene sets its own), and again from a boss's phase that names some (`Phases`, `apply`). What
## changes the numbers later (relics, difficulty) changes this copy, never the shared resource.
## Every actor has one: its scene's, or one the actor adds itself, as it adds a `Footprint`. Never
## stepped: what uses the numbers reads them at the moment.
##
## - `power`: × the damage of its spell hits, read by Combat at the hit from the caster's body
##   (its slam and the burn its hit puts on too; not its contact damage nor its heals).
## - `cast_at_most`, `returned_at_most`: the most one cast of it, and the shots it turned back, take from one body
##   (Combat's `HarmCaps`).
## - `spares_itself`: its own spells do it no harm (Combat's `_spares`), and its shots fly on through it: nobody hides
##   from its patterns behind it (`ProjectileManager.set_pass_actor`).
## - `mass`: a shove on it (Combat's knockback, a pull) is divided by it.
## - `spell_scale`: × the radius of its spells, built into its staffs (`Caster`), so a change
##   asks its caster to build them again (`apply` says so).
## - `resist`: per status, the share it resists (0 to 1), a fixed array in Combat's status order
##   (`Combat.STATUSES`; a freeze is read as the chill's, `resist_of`, its own entry unused), then
##   the possession's (POSSESS): the status lasts
##   (1 - share) as long (`resist_of`). **The three elements' are its burn's, chill's and static's**
##   (docs/milestones/resistances.md; -1 to 1, below 0 a weakness): one number each for the status
##   and for the element's damage (`times_of`, `ActorStats.damage_times`). A wizard's are 0. What will
##   change them in a run (a relic, a card) writes this array and nothing else: it is state, and
##   Combat reads it at each hit and status.
##
## State (hashed, in snapshots) like any member (core/sim/README.md).

const CombatScript := preload("res://gameplay/combat/combat.gd")

## The resist array's entry for a possession, after Combat's statuses.
const POSSESS: int = CombatScript.STATUS_COUNT
## How many shares `resist` holds.
const RESIST_COUNT: int = CombatScript.STATUS_COUNT + 1
## Where `resist` keeps each element's share (`ActorStats.ELEMENTS`): its status's place.
const ELEMENT_AT: Dictionary[StringName, int] = {&"fire": CombatScript.ST_BURN, &"frost": CombatScript.ST_CHILL, &"lightning": CombatScript.ST_STATIC}
## The least mass and spell scale a body has (data of 0 or less is a mistake the content checks
## name; the body still never divides by 0).
const LEAST: float = 0.05

## How many times its damage the hit being told by `Actor.damaged` did for the body's resistances and
## weaknesses (1: neither), and which elements of it the body resists or is weak to (ward bits), for
## the number (`DamageNumbers`) and the boss's bar (`BossPresence`). The view's only: Combat sets them
## round the signal and puts them back.
const VIEW: Array[StringName] = [&"told_times", &"told_elements"]
var told_times: float = 1.0
var told_elements: int = 0

## The stats a body whose data names none takes (a wizard's scene; null: every default).
@export var base: ActorStats = null

var power: float = 1.0
var cast_at_most: float = 0.0
var returned_at_most: float = 0.0
var spares_itself: bool = false
var mass: float = 1.0
var spell_scale: float = 1.0
var resist: PackedFloat64Array = PackedFloat64Array()
## True once the numbers were taken from the data: a body made again from a snapshot has its own
## back before its `_ready`, which then takes nothing.
var taken: bool = false


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if resist.size() != RESIST_COUNT:
		resist.resize(RESIST_COUNT)
	if not taken:
		apply(source())
		taken = true


func attach() -> void:
	_pass_itself(spares_itself)


func detach() -> void:
	if spares_itself:
		_pass_itself(false)


## Its spells pass through its own body from now on, or (its id is another's soon) through nobody.
func _pass_itself(on: bool) -> void:
	if actor.projectiles == null or not is_instance_valid(actor.projectiles) or actor.id < 0:
		return
	if on:
		actor.projectiles.set_pass_actor(actor.id, actor.id)
	elif actor.projectiles.spared_by(actor.id) == actor.id:
		actor.projectiles.set_pass_actor(actor.id, -1)


## The stats the body enters play with: its enemy's, else its prop's, else `base` (null: defaults).
func source() -> ActorStats:
	if actor != null and actor.data != null and actor.data.stats != null:
		return actor.data.stats
	if actor != null and actor.prop != null and actor.prop.stats != null:
		return actor.prop.stats
	return base


## Copy `from` (null: every default) as the body's own. Returns true when its spell scale changed,
## so the staffs it holds must be built again (`Caster.rebuild`).
func apply(from: ActorStats) -> bool:
	var scale_was: float = spell_scale
	if resist.size() != RESIST_COUNT:
		resist.resize(RESIST_COUNT)
	if from == null:
		power = 1.0
		cast_at_most = 0.0
		returned_at_most = 0.0
		spares_itself = false
		mass = 1.0
		spell_scale = 1.0
		resist.fill(0.0)
	else:
		power = maxf(from.power, 0.0)
		cast_at_most = maxf(from.cast_at_most, 0.0)
		returned_at_most = maxf(from.returned_at_most, 0.0)
		spares_itself = from.spares_itself
		mass = maxf(from.mass, LEAST)
		spell_scale = maxf(from.spell_scale, LEAST)
		for st in CombatScript.STATUS_COUNT:
			resist[st] = from.resist_of(CombatScript.STATUSES[st]) if st != CombatScript.ST_FREEZE else 0.0
		resist[POSSESS] = from.resist_of(&"possess")
	if actor != null:
		_pass_itself(spares_itself)
	return spell_scale != scale_was


## The share resisted of Combat's status `st` (its index in `Combat.STATUSES`), or of a possession
## (POSSESS); 0 for anything else.
func resist_of(st: int) -> float:
	if st == CombatScript.ST_FREEZE:
		# A freeze is a chill's: one share for both, so a change to the chill's counts for it.
		st = CombatScript.ST_CHILL
	return resist[st] if st >= 0 and st < resist.size() else 0.0


## Whether it resists or is weak to any element: false for most bodies, so their hits ask no more.
func has_elements() -> bool:
	return resist[CombatScript.ST_BURN] != 0.0 or resist[CombatScript.ST_CHILL] != 0.0 or resist[CombatScript.ST_STATIC] != 0.0


## How many times its damage a hit of `element` does to the body (`ActorStats.damage_times`); 1 for a
## plain hit and for an element nobody resists.
func times_of(element: StringName) -> float:
	var at: int = ELEMENT_AT.get(element, -1)
	return ActorStats.damage_times(resist[at]) if at >= 0 else 1.0


## Those of the elements `bits` (ward bits) it resists or is weak to.
func marked(bits: int) -> int:
	var found: int = 0
	for at in ActorStats.ELEMENTS.size():
		if bits & (1 << at) != 0 and resist[ELEMENT_AT[ActorStats.ELEMENTS[at]]] != 0.0:
			found |= 1 << at
	return found


## The element that made the hit being told do more (its weakest spot of it) or less (what it resists
## most of it); `&""` for a hit that did neither.
func told_element() -> StringName:
	var most: float = 0.0
	var found: StringName = &""
	for at in ActorStats.ELEMENTS.size():
		if told_elements & (1 << at) == 0:
			continue
		var share: float = resist[ELEMENT_AT[ActorStats.ELEMENTS[at]]] * (-1.0 if told_times > 1.0 else 1.0)
		if told_times != 1.0 and share > most:
			most = share
			found = ActorStats.ELEMENTS[at]
	return found


## What it resists of each element, by `ActorStats.ELEMENTS`' place (below 0: a weak spot).
func elements() -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	for id: StringName in ActorStats.ELEMENTS:
		shares.append(resist[ELEMENT_AT[id]])
	return shares


## The least times its damage any hit does to the body (1 with no resistance), for what must never
## think it dead too soon (Combat's room for merged hits).
func least_times() -> float:
	return ActorStats.damage_times(maxf(maxf(resist[CombatScript.ST_BURN], maxf(resist[CombatScript.ST_CHILL], resist[CombatScript.ST_STATIC])), 0.0))


## Its numbers are its data's until something changes them (a phase: a boss is never at rest).
func at_rest() -> bool:
	var from: ActorStats = source()
	if from == null:
		return power == 1.0 and cast_at_most == 0.0 and returned_at_most == 0.0 and not spares_itself and mass == 1.0 and spell_scale == 1.0 and resist.count(0.0) == resist.size()
	if power != maxf(from.power, 0.0) or mass != maxf(from.mass, LEAST) or spell_scale != maxf(from.spell_scale, LEAST):
		return false
	if cast_at_most != maxf(from.cast_at_most, 0.0) or returned_at_most != maxf(from.returned_at_most, 0.0) or spares_itself != from.spares_itself:
		return false
	for st in CombatScript.STATUS_COUNT:
		if st != CombatScript.ST_FREEZE and resist[st] != from.resist_of(CombatScript.STATUSES[st]):
			return false
	return resist[POSSESS] == from.resist_of(&"possess")
