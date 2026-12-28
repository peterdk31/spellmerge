class_name DamageNumbers
extends ActorLook
## An actor's damage numbers (props W5, docs/milestones/props.md; the owner, 2026-11-10: "make this a
## new node you can attach to an actor", then "Add the damage numbers to every actor"). Every actor
## has one: its scene's own when it holds one (a boss's bigger numbers), else the plain one the actor
## adds when it is set up (`Actor._find_components`), so no scene is edited for it.
##
## It holds no labels and draws nothing itself. It hears its own actor's hits (`Actor.damaged`, and
## `Actor.healed` when `heals`) and tells each to the one drawer of every actor's numbers in Feel
## (`damage_number_shown` on the bus), with where the number starts and how it moves: its numbers
## are data here. An actor never hit costs only the node; the actor never steps it. It hears as a
## view (`ViewLater.hear_at`, perf plan T4-9b): a hit in a tick is told after the tick's steps, from
## where the actor stood and as it was (its id, spared or not) as the hit landed.
##
## A hit a ward took whole (run loop RL7b: Combat tells a hit of 0 in the ward's element) is told as
## warded, its sign in place of a number. A hit that did more or less for what the body is weak to or
## resists (`Stats.told_times`, docs/milestones/resistances.md) is told as weak or resisted, in the
## element that made it so.
##
## A hit that took nothing (the actor is invincible: one of the hub's props) is told as spared, so
## a test there still reads what it would have done. View only, as every look.

const EventsScript := preload("res://core/events/events.gd")

## How far above the top of the actor a number starts, in pixels: the higher of its hurt shape's and
## its drawn one (above its body when it has no hurt shape), so it fits any size of body.
@export var lift: float = 4.0
## How far a number rises while it shows, in pixels, and for how many seconds.
@export var rise: float = 16.0
@export var seconds: float = 0.8
## The text's size, as a share of the plain one (a boss's: 2).
@export var text_size: float = 1.0
## Whether heals show too (in the heal colour).
@export var heals: bool = true


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	# As a view (`ViewLater`): told after the tick's steps, with what is true as the hit lands.
	ViewLater.hear_at(actor.damaged, _on_damaged, _damaged_moment)
	ViewLater.hear_at(actor.healed, _on_healed, _healed_moment)


## Where this actor's numbers start now, in world pixels: `lift` above the higher of its hurt
## shape's top and its drawn one (`BodyView.drawn_tall`, which no step writes), over its hurt shape's
## centre (its body point when it has no hurt shape).
func start_position() -> Vector2:
	var hurtbox: Hurtbox = actor.hurtbox
	if hurtbox == null:
		return Actor.place_of(actor) + actor.body_offset + Vector2(0.0, -lift)
	var top: float = hurtbox.offset.y - hurtbox.half().y - hurtbox.round_radius()
	return Actor.place_of(actor) + Vector2(hurtbox.offset.x, minf(top, -actor.seen.drawn_tall * actor.size) - lift)


## The moment of the actor's `damaged` (`ViewLater.hear_at`, read as the hit lands: the actor
## moves on, and may leave play, before a kept call is made): its id, where its number starts, which
## kind of number it is and the element to show it in. Null (no number) for a hit of nothing.
func _damaged_moment(args: Array) -> Variant:
	if actor.events == null:
		return null
	if (args[1] as float) <= 0.0:
		# A hit of 0 in an element is one its ward took whole (run loop RL7b, Combat): the ward's sign.
		if (args[2] as StringName) != &"":
			return [actor.id, start_position(), EventsScript.NUMBER_WARDED, args[2]]
		return null
	var spared: bool = actor.health != null and actor.health.invincible
	var stats: Stats = actor.stats
	var told: StringName = stats.told_element() if stats != null and not spared else &""
	if told != &"":
		return [actor.id, start_position(), EventsScript.NUMBER_WEAK if stats.told_times > 1.0 else EventsScript.NUMBER_RESISTED, told]
	return [actor.id, start_position(), EventsScript.NUMBER_SPARED if spared else EventsScript.NUMBER_HIT, args[2]]


## The moment of the actor's `healed`: its id and where its number starts. Null for a look that
## shows no heals, and a heal of nothing.
func _healed_moment(args: Array) -> Variant:
	if not heals or (args[1] as float) <= 0.0 or actor.events == null:
		return null
	return [actor.id, start_position()]


func _on_damaged(_by: int, amount: float, _element: StringName, id: int, at: Vector2, kind: StringName, shown: StringName) -> void:
	_tell(id, at, amount, shown, kind)


func _on_healed(_by: int, amount: float, id: int, at: Vector2) -> void:
	_tell(id, at, amount, &"", EventsScript.NUMBER_HEAL)


func _tell(id: int, at: Vector2, amount: float, element: StringName, kind: StringName) -> void:
	if actor.events != null and is_instance_valid(actor.events):
		actor.events.damage_number_shown.emit(id, at, amount, element, kind, rise, seconds, text_size)
