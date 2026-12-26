class_name FallenBoss
extends RefCounted
## A trial's boss that falls by itself (`RunDefinition.bosses_fall`: a way to see what comes after it, the run's
## ending, without beating it): once it is awake and has stood a moment it is brought to its last phase, and once that
## has shown itself, to its end. Flow's state, counted in ticks.

## Seconds it stands before its last phase, and in it.
const STANDS: float = 1.5
const LAST_PHASE: float = 8.0

## State as who it points at (core/sim/README.md).
const REFS: Array[StringName] = [&"boss"]

## Whether a boss stands, which, and the ticks it has.
var stands: bool = false
var boss: Node = null
var ticks: int = 0
## Where it stood last (the world's pixels).
var at: Vector2 = Vector2.ZERO


## These bosses stand now (`BossEntrances.step`): the first of them is the one.
func take(stood: Array[Node]) -> void:
	if not stands and not stood.is_empty():
		stands = true
		boss = stood[0]
		ticks = 0


## A tick of it, `rate` a second. True on the tick it has fallen.
func step(rate: int) -> bool:
	if not stands:
		return false
	var body := boss as Actor if is_instance_valid(boss) else null
	if body == null or body.is_dying():
		stands = false
		boss = null
		return true
	at = body.place()
	ticks += 1
	if ticks == roundi(STANDS * float(rate)) and not body.data.phases.is_empty():
		var last: EnemyPhase = body.data.phases.back()
		body.health.lose(body.health.health - body.health.max_health * last.health_below * 0.9)
	elif ticks >= roundi((STANDS + LAST_PHASE) * float(rate)):
		body.health.empty()
	return false


func clear() -> void:
	at = Vector2.ZERO
	stands = false
	boss = null
	ticks = 0
