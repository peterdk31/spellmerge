extends RefCounted
## What hurt each wizard of a playtest in its last second (tests/bots/playtest.gd): told as one goes down,
## so a wizard healed all the while who falls says what took all its health at once.
##
##     blows.hear(events, tick_now, actors)
##     blows.down(seat)               # it went down: its last blow is told of just after
##     for line in blows.told(): ...  # once the tick is over

const ActorsScript := preload("res://core/actors/actors.gd")
## How far back it tells, in ticks.
const SPAN: int = 60

var _tick_now: Callable = Callable()
## By actor id: its last hits, each [tick, amount, who, kind and card].
var _hits: Dictionary[int, Array] = {}
var _actors: ActorsScript = null
var _down: Array[int] = []


## `tick_now` gives the ticks now.
func hear(events: EventBus, tick_now: Callable, actors: ActorsScript) -> void:
	_tick_now = tick_now
	_actors = actors
	events.hit_landed.connect(_on_hit_landed)


func down(seat: int) -> void:
	_down.append(seat)


## A line for each wizard that went down since the last call.
func told() -> PackedStringArray:
	var lines := PackedStringArray()
	for seat in _down:
		lines.append("P%d fell to: %s" % [seat + 1, _of(_actors.actor_of_seat(seat))])
	_down.clear()
	return lines


func _of(id: int) -> String:
	var now: int = int(_tick_now.call())
	var parts := PackedStringArray()
	for hit: Array in _hits.get(id, []):
		if now - int(hit[0]) <= SPAN:
			parts.append("%d ticks before: %.1f by %s (%s)" % [now - int(hit[0]), hit[1], hit[2], hit[3]])
	return "; ".join(parts) if not parts.is_empty() else "no hit in its last second"


func _on_hit_landed(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	var body := target as Actor
	if body == null or not body.is_seat_body() or kind == &"heal":
		return
	var now: int = int(_tick_now.call())
	var kept: Array = (_hits.get(body.id, []) as Array).filter(func(hit: Array) -> bool: return now - int(hit[0]) <= SPAN)
	kept.append([now, amount, _name_of(caster), "%s %s" % [kind, card]])
	_hits[body.id] = kept


func _name_of(id: int) -> String:
	var by := _actors.node_of(id) as Actor
	if by == null:
		return "nobody (actor %d)" % id
	return name_of(by)


## What a playtest calls an actor: a foe's id, a prop's (a barrel that burst), or the wizard's seat, "P1".
static func name_of(actor: Actor) -> String:
	if actor.data != null:
		return String(actor.data.id)
	if actor.prop != null:
		return String(actor.prop.id)
	return "P%d" % (actor.seat() + 1)
