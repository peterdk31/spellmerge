class_name Burials
extends RefCounted
## Dead bosses on their way into the ground (`EnemyBase.burial`, `BossBurial`). A dead body leaves the
## game at once, so what is buried is its drawing: its own `Sprite` with its parts, and its lamps, taken
## as they were in the moment it died (nothing jumps), settled onto the ground it is buried in and
## stepped by its burial's stages. It stays among the bodies of its world, so it is drawn in front of and
## behind them as it was. The ground round it, its light and its cues are `EntranceLook`'s,
## which reads `going`.
##
## View only: nothing in the game reads it; it runs on Feel's clock.

const VIEW_ONLY: bool = true

## Seconds it takes to settle where its grave is: down from a hover, off a hole or a prop.
const SETTLES: float = 0.9

## One on its way down.
class Going:
	extends RefCounted
	var burial: BossBurial = null
	## Its body's instance id and its actor id as it died; seconds into it.
	var key: int = 0
	var actor: int = -1
	var into: float = 0.0
	## Where it died as drawn, and its grave.
	var from: Vector2 = Vector2.ZERO
	var grave: Vector2 = Vector2.ZERO
	var held: Node2D = null
	var sprite: Sprite2D = null
	## How its sprite was turned, pushed and stretched as it died (a cast's), let go as it settles.
	var turn: float = 0.0
	var pushed: Vector2 = Vector2.ZERO
	var rest: Vector2 = Vector2.ZERO
	var scale: Vector2 = Vector2.ONE
	var pose: BodyPose = null
	var parts: Array[BodyPart] = []

var going: Array[Going] = []
## What stays lying where it fell (`BossBurial.stays`).
var lying: Array[Node2D] = []


## Take the drawing of `body`, just dead, `lift` px over the floor as it was drawn, its sprite's rest
## in the world at `rest`. False (and nothing is taken) when its data has no burial or it has no parts.
func bury(body: Actor, rest: Transform2D, lift: float) -> bool:
	if body == null or body.data == null or body.data.burial == null or body.get_parent() == null:
		return false
	var sprite := body.get_node_or_null("Sprite") as Sprite2D
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	if parts.is_empty():
		return false
	var one := Going.new()
	one.burial = body.data.burial
	one.key = body.get_instance_id()
	one.actor = body.id
	one.parts = parts
	one.sprite = sprite
	one.pose = BodyPose.new()
	for child in body.get_children():
		var look := child as ActorLook
		if look != null and look.body() != null:
			# What it did as it died: its poses go on from there.
			one.pose = look.body()
			one.pushed = look.pushed()
	var place: Vector2 = BodyView.drawn_of(body)
	# Its grave is told at the next step (`dig`), before it has begun to move.
	one.grave = place
	one.from = place - Vector2(0.0, lift)
	one.held = Node2D.new()
	# A bigger body is its node scaled (`Actor.set_size`).
	one.held.scale = body.scale
	body.get_parent().add_child(one.held)
	one.held.global_position = one.from
	for child in body.get_children():
		if child == sprite or child is BodyLamp:
			body.remove_child(child)
			child.owner = null
			one.held.add_child(child)
	sprite.global_transform = rest
	one.turn = sprite.rotation
	one.scale = sprite.scale
	one.rest = sprite.position - one.pushed
	going.append(one)
	return true


## The grave of the boss that was `actor` is at `at` (`Events.boss_buried`): it settles there.
func dig(actor: int, at: Vector2) -> void:
	for one in going:
		if one.actor == actor:
			one.grave = at


func step(delta: float) -> void:
	for at in range(going.size() - 1, -1, -1):
		var one: Going = going[at]
		one.into += delta
		if not is_instance_valid(one.held) or one.into >= one.burial.seconds:
			if one.burial.stays and is_instance_valid(one.held):
				lying.append(one.held)
			else:
				_let_go(one)
			going.remove_at(at)
			continue
		var settled: float = smoothstep(0.0, SETTLES, one.into)
		var at_now: Vector2 = one.from.lerp(one.grave, settled)
		one.held.global_position = at_now
		one.sprite.rotation = one.turn * (1.0 - settled)
		one.sprite.position = one.rest + one.pushed * (1.0 - settled)
		one.sprite.scale = one.scale.lerp(Vector2.ONE, settled)
		one.sprite.modulate = one.sprite.modulate.lerp(Color.WHITE, settled)
		one.pose.settle(one.burial, one.into, at_now.y, delta)
		for part in one.parts:
			part.show_pose(one.pose)


## Another world stands: none of the last one's goes on in it.
func clear() -> void:
	for one in going:
		_let_go(one)
	going.clear()
	for held: Variant in lying:
		if is_instance_valid(held):
			(held as Node2D).queue_free()
	lying.clear()


## Its world may have gone before it, and it with that.
static func _let_go(one: Going) -> void:
	if is_instance_valid(one.held):
		one.held.queue_free()
