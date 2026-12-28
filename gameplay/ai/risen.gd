class_name Risen
extends RefCounted
## Who gets up again as a ghost, for whom, and the body made for it (the Second Chance card;
## gameplay/ai/README.md, "Ghosts"). Entities keeps the rows and steps them.

const ActorsScript := preload("res://core/actors/actors.gd")

## The most ghosts of one caster that stand (one more sends the oldest away), and the rows a seat has for
## them: as many again may still be fading.
const MOST: int = 2
const ROWS: int = MOST * 2
## The most holders looked through from a killer to whoever it belongs to in the end.
const LINKS: int = 4


## True for a dead body a ghost may be made of: an enemy with a mind of its own, no boss or mini boss, and no
## ghost.
static func may_rise(body: Actor) -> bool:
	return body != null and body.data != null and body.data.scene != null and not body.data.boss and not body.data.is_mini_boss() and body.ghost == null and body.home_controller is AIController


## The wizard a kill of the actor `caster` raises a ghost for: the caster, whoever it belongs to (a totem's
## or a soul's kill counts for its holder), or whose seat drives it (a possessed foe's kill). Null when that is
## no seat's body, or when a ghost is in between: a ghost's kills raise nobody.
static func raiser_of(caster: int, table: ActorsScript) -> Actor:
	var body: Actor = _node_of(caster, table)
	for link in LINKS:
		if body == null or body.ghost != null:
			return null
		if body.belongs_to == ActorsScript.NONE:
			break
		body = _node_of(body.belongs_to, table)
	if body == null:
		return null
	if body.controller != null and body.controller.seat >= 0 and is_instance_valid(body.controller.home_actor):
		body = body.controller.home_actor
	return body if body.is_seat_body() else null


static func _node_of(id: int, table: ActorsScript) -> Actor:
	return table.node_of(id) as Actor if table != null and id >= 0 else null


## The ghost of `fallen`, out of the tree, to stand for `seconds` once it is up: the same enemy as it was made (its
## data, an elite's card and rolled staffs, as hard as its room made it), belonging to `raiser` and on its side.
## Its own side's spells pass through it, and nothing of it is dropped or told as a death (`Actor.downable`,
## `is_add`).
static func make(fallen: Actor, raiser: Actor, seconds: float) -> Actor:
	var data: EnemyBase = fallen.data
	var scene: PackedScene = data.elite_scene if fallen.is_elite() and data.elite_scene != null else data.scene
	var body := scene.instantiate() as Actor
	if body == null:
		return null
	body.data = data
	body.stat_scale = fallen.stat_scale
	body.room_level = fallen.room_level
	body.players = fallen.players
	body.called_as = fallen.called_as
	body.elite_card = fallen.elite_card
	body.has_elite_staff = fallen.has_elite_staff
	for stack: ItemStack in fallen.elite_staffs:
		body.elite_staffs.append(stack.copy())
	body.is_add = true
	body.downable = true
	body.allies_pass = true
	body.belongs_to = raiser.id
	body.aim = fallen.aim
	body.registry = fallen.registry
	var ghost := Ghostly.new()
	ghost.name = "Ghost"
	ghost.left = seconds
	body.ghost = ghost
	body.add_child(ghost)
	var mind: AIController = mind_of(body)
	if mind != null:
		mind.team = raiser.own_team()
	body.spawn(Ghostly.RISE_SECONDS, Ghostly.RISE)
	return body


static func mind_of(body: Actor) -> AIController:
	for child in body.get_children():
		if child is AIController:
			return child as AIController
	return null
