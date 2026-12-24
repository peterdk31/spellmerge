class_name Tunnel
extends RefCounted
## The Burrow cards a body goes under the ground for (content/spells/carriers/burrow; the owner, 2026-12-24), kept by
## its `FadeAway`, which runs the way itself: the cards that asked, in order, and the button that keeps it down.
##
## - However many cards ask while it is under way (a mirrored one's two, a Double's), it is one way under. Each is told
##   where it came up (`caster_move_finished`, mode `burrow`), so each strikes there.
## - The button is the first card's staff's. Let go, it comes up; one that is not held (a payload, a cast that wound up)
##   stays down its whole time, or until that button is tapped.
## - Called off before it is under (a phase, going down), its cards are told nothing, as a downed body's moves are.

## How it sinks and rises; its seconds under and its speed are the card's (`FadeAway.go_under`).
const MOVE: UnderMove = preload("res://gameplay/actor/tunnel.tres")
## The least seconds it is under, however soon its button is let go.
const LEAST_UNDER: float = 0.2

## The cards it is under way for, by their tags (none: it is not).
var tags: PackedInt64Array = PackedInt64Array()
## Whether its button has been held on this way.
var held: bool = false


func is_on() -> bool:
	return not tags.is_empty()


func ask(tag: int) -> void:
	if not is_on():
		held = false
	tags.append(tag)


## The staff whose button keeps it down (-1: none under way).
func staff() -> int:
	return SpellTag.staff_of(tags[0]) if is_on() else -1


## Whether its button, held once, is not held any more.
func let_go(intent: ActorIntent) -> bool:
	var down: bool = intent.is_held(staff()) or intent.is_pressed(staff())
	held = held or down
	return held and not down


func forget() -> void:
	tags.clear()


## `body` is up: every card is told so, in the order they asked.
func come_up(body: Actor) -> void:
	var asked: PackedInt64Array = tags.duplicate()
	forget()
	for tag in asked:
		answer(body, tag)


## The card `tag` is told its way under ended where `body` stands.
func answer(body: Actor, tag: int) -> void:
	if body.events != null:
		body.events.caster_move_finished.emit(body.caster_number(), &"burrow", body.place(), tag, false)
