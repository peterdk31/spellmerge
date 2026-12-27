class_name LastFoe
extends RefCounted
## The boss that meets the party where the run's last one fell (`BiomeMap.last_foe`, docs/milestones/wizard-boss.md): the
## fall of the one before wins nothing, this one's does. A moment after that fall everybody is on their feet and it
## stands; once it has fallen the run is won, whoever is down. Flow's state, counted in ticks; Flow stands the body and
## the party, and ends the run.

enum Stage { NONE, COMES, FIGHTS, FELL }

## Seconds from the fall before it until it stands, and from its own until the party goes home: once its end is over
## (`EnemyBase.burial`), and never sooner than that.
const COMES: float = 2.5
const FALLS: float = 4.0
const AFTER: float = 3.0

## State as who it points at (core/sim/README.md).
const REFS: Array[StringName] = [&"body"]

var stage: Stage = Stage.NONE
var ticks: int = 0
## Who it is (`EnemyBase.id`), and where the one before it fell: the room, whose strength is its own too, and the place (the world's pixels).
var id: StringName = &""
var room: int = 0
var at: Vector2 = Vector2.ZERO
var body: Node = null
## Seconds from its fall until the party goes home.
var falls: float = FALLS


## The one before it fell at `where` in room `of_room`: `who` comes. False when it has come already, or nobody does.
func call_in(who: StringName, where: Vector2, of_room: int) -> bool:
	if who == &"" or stage != Stage.NONE:
		return false
	stage = Stage.COMES
	ticks = 0
	id = who
	room = of_room
	at = where
	return true


## It stands (`foe`; null: it could not, and the run ends as if it had fallen).
func stands(foe: Node) -> void:
	body = foe
	ticks = 0
	var data: EnemyBase = (foe as Actor).data if foe is Actor else null
	falls = maxf(FALLS, data.burial.seconds + AFTER) if data != null and data.burial != null else FALLS
	stage = Stage.FIGHTS if foe != null else Stage.FELL


## `foe` died: whether it was this one.
func fell(foe: Node) -> bool:
	if stage != Stage.FIGHTS or foe != body:
		return false
	stage = Stage.FELL
	ticks = 0
	body = null
	return true


## A tick of it, `rate` a second: the stage whose time is over now (COMES: stand it; FELL: the run ends), else NONE.
func step(rate: int) -> Stage:
	if stage == Stage.NONE or stage == Stage.FIGHTS:
		return Stage.NONE
	ticks += 1
	return stage if ticks == roundi((COMES if stage == Stage.COMES else falls) * float(rate)) else Stage.NONE


## Whether the run is won: it has fallen.
func is_beaten() -> bool:
	return stage == Stage.FELL


## Whether nobody can lose the run now: it is on its way, and everybody gets up for it, or it has fallen.
func is_safe() -> bool:
	return stage == Stage.COMES or stage == Stage.FELL or (stage == Stage.FIGHTS and _is_coming_in())


## It is there, but not in its fight yet (`EnemyBase.entrance`).
func _is_coming_in() -> bool:
	return is_instance_valid(body) and body is Actor and (body as Actor).is_spawning()


func clear() -> void:
	stage = Stage.NONE
	ticks = 0
	id = &""
	room = 0
	at = Vector2.ZERO
	body = null
	falls = FALLS
