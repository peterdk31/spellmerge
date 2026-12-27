class_name FallenBoss
extends RefCounted
## A trial's boss that falls by itself (`RunDefinition.bosses_fall`: a way to see what comes after it, the run's
## ending, without beating it): once it is awake and has stood a moment it is brought to its last phase, and once that
## has shown itself, to its end (`crumble_requested`: a death told as any other, by nobody's hand). Flow's state, counted
## in ticks.

const EventsScript := preload("res://core/events/events.gd")

## Seconds it stands before its last phase, and in it.
const STANDS: float = 1.5
const LAST_PHASE: float = 8.0

## State as who it points at (core/sim/README.md).
const REFS: Array[StringName] = [&"boss"]
## Not state: the bus (set by Flow).
const DERIVED: Array[StringName] = [&"events"]

var events: EventsScript = null

## Whether a boss stands, which, and the ticks it has; whether it has fallen: one a run, and whoever comes after it fights.
var stands: bool = false
var fell: bool = false
var boss: Node = null
var ticks: int = 0
## Where it stood last (the world's pixels).
var at: Vector2 = Vector2.ZERO


## These bosses stand now (Flow, `_open_boss_intro`): the run's first is the one, and none after it has fallen.
func take(stood: Array[Node]) -> void:
	if not stands and not fell and not stood.is_empty():
		stands = true
		boss = stood[0]
		ticks = 0
		if boss is Actor:
			at = (boss as Actor).place()


## A tick of it, `rate` a second. True on the tick it has fallen.
func step(rate: int) -> bool:
	if not stands:
		return false
	var body := boss as Actor if is_instance_valid(boss) else null
	if body == null or body.is_dying():
		stands = false
		fell = true
		boss = null
		return true
	at = body.place()
	ticks += 1
	if ticks == roundi(STANDS * float(rate)) and not body.data.phases.is_empty():
		var last: EnemyPhase = body.data.phases.back()
		body.health.lose(body.health.health - body.health.max_health * last.health_below * 0.9)
	elif ticks >= roundi((STANDS + LAST_PHASE) * float(rate)):
		if events != null:
			events.crumble_requested.emit(body.id)
	return false


func clear() -> void:
	at = Vector2.ZERO
	stands = false
	fell = false
	boss = null
	ticks = 0
