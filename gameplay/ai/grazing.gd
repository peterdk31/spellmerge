class_name AIGrazing
extends RefCounted
## What an AI's body does while it is a sheep (`Polymorph`; the owner, 2026-12-27; gameplay/ai/README.md, "As a
## sheep"): it stands and grazes, wanders a little, and runs from its nearest foe for a while when it is
## hurt. It attacks nobody and holds nothing for its team. The brain keeps one while it is a sheep
## (`AIBrain.grazing`) and starts afresh once it is itself.

## Seconds it stands, at least and more by chance, and seconds it walks.
const STANDS: float = 0.7
const STANDS_MORE: float = 1.1
const WALKS: float = 0.6
const WALKS_MORE: float = 0.9
## How long a fright lasts, and how often it looks for a way out meanwhile.
const FRIGHT: float = 1.2
const FRIGHT_LOOKS: float = 0.3
## How far ahead a way must be clear.
const PROBE: float = 26.0

## The way it goes (zero: it stands) and the seconds that goes on.
var way: Vector2 = Vector2.ZERO
var left: float = 0.0
## It ran from a hurt when it last thought.
var scared: bool = false


## One step of a sheep's own mind, into `intent`.
func step(brain: AIBrain, delta: float, intent: ActorIntent) -> void:
	var body: Actor = brain.actor
	var frightened: bool = brain.hurt_left > AIBrain.HURT_MEMORY - FRIGHT
	left -= delta
	if frightened:
		if not scared or left <= 0.0:
			way = _away(brain)
			left = FRIGHT_LOOKS
	elif scared or left <= 0.0:
		_wander(brain)
	scared = frightened
	body.polymorph.runs = frightened
	intent.move = way
	if way != Vector2.ZERO:
		intent.aim = way


## It stands after it walked, and walks some clear way after it stood.
func _wander(brain: AIBrain) -> void:
	var stood: bool = way == Vector2.ZERO
	way = Vector2.ZERO
	left = STANDS + STANDS_MORE * brain.next_roll()
	if not stood:
		return
	var from: int = int(brain.next_roll() * AISight.DIRECTIONS.size())
	for i in AISight.DIRECTIONS.size():
		var one: Vector2 = AISight.DIRECTIONS[(from + i) % AISight.DIRECTIONS.size()]
		if _clear(brain.actor, one):
			way = one
			left = WALKS + WALKS_MORE * brain.next_roll()
			return


## The clear way that takes it farthest from its nearest foe (its own way on with none about).
func _away(brain: AIBrain) -> Vector2:
	var body: Actor = brain.actor
	var from: Vector2 = way if way != Vector2.ZERO else body.aim
	var foe: Node2D = AIBrain.nearest_foe(body)
	if foe != null:
		from = body.place() - Actor.place_of(foe)
	from = from.normalized()
	var best: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	for one: Vector2 in AISight.DIRECTIONS:
		var score: float = one.dot(from)
		if score > best_score and _clear(body, one):
			best = one
			best_score = score
	return best


static func _clear(body: Actor, one: Vector2) -> bool:
	var to: Vector2 = body.place() + one * PROBE
	return AISight.walk_clear(body.projectiles, body.place(), to, body.hovers_on()) and AISight.stand_clear(body.projectiles, to, body.wall_radius(), body.hovers_on())
