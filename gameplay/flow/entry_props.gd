class_name EntryProps
extends RefCounted
## What of a room answers the party coming in (`PropStates.on_entry`): of the props of one kind of states that
## name such a state, the one nearest to a wizard who stands in the room as it is entered goes into it, once. So
## a dark hall's candle by the door the party came in by is lit, whichever door that is, and no room starts at nothing
## (docs/milestones/wizards-castle.md, "Your light"). Flow asks it as a room is entered; it keeps nothing: the
## prop's state is the prop's own.


## The props among `bodies` that stand in `room` answer the wizards of `wizards` in it.
static func answer(room: int, bodies: Array[Node], wizards: Array[Node2D]) -> void:
	var nearest: Dictionary[PropStates, PropStateTriggers] = {}
	var how_near: Dictionary[PropStates, float] = {}
	for body: Node in bodies:
		var prop := body as Actor if is_instance_valid(body) else null
		var triggers: PropStateTriggers = prop.state_triggers if prop != null else null
		if triggers == null or triggers.states == null or triggers.states.on_entry == &"":
			continue
		if not prop.is_inside_tree() or prop.room != room or not triggers.in_first_state():
			continue
		var far: float = _far_from(prop, room, wizards)
		if far < how_near.get(triggers.states, INF):
			how_near[triggers.states] = far
			nearest[triggers.states] = triggers
	for states: PropStates in nearest:
		nearest[states].enter(states.on_entry)


## How far `prop` stands from the nearest of `wizards` in `room` (INF: none is).
static func _far_from(prop: Actor, room: int, wizards: Array[Node2D]) -> float:
	var far: float = INF
	for wizard: Node2D in wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null and actor.room == room:
			far = minf(far, Actor.place_of(actor).distance_to(Actor.place_of(prop)))
	return far
