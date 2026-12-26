class_name PhaseProps
extends Resource
## The props of its room a boss's phase sets into a state (`EnemyPhase.props`; docs/milestones/third-place.md,
## BJ6): "all thickets up", from the nearest out, one every tenth of a second. Asked of Flow by the body's
## `Phases` (`props_set_requested`); a prop never closes on a body: one that would waits, while the phase lasts,
## for its ground to clear, and the others go on.

## The order they are set in.
enum Order {
	## As they lie in the room's layout.
	LAID,
	## The nearest to the body first, or the farthest.
	NEAR,
	FAR,
	## From the room's left to its right, or from its top down; those in line one after another.
	ACROSS,
	DOWN,
	## Round their middle as a clock's hands go, what stands straight above it last; or the other way, that one first.
	ROUND,
	ROUND_BACK,
}

## The kind of prop (its id), and the state each is set into (`PropState.state_id`).
@export var prop: StringName = &""
@export var state: StringName = &""
## The states it takes them from (none: any): one in another when its turn comes is left as it is.
@export var from: Array[StringName] = []
@export var order: Order = Order.LAID
## Seconds from the phase's start to the first, and from one to the next (0: all at once).
@export var wait: float = 0.0
@export var gap: float = 0.0
## Seconds from one round of them all to the next, while the phase lasts (0: once).
@export var every: float = 0.0


## Whether it sets a prop that is in the state `now`.
func takes(now: StringName) -> bool:
	return now != state and (from.is_empty() or from.has(now))


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if prop == &"" or state == &"":
		found.append("it names no prop or no state.")
	if from.has(state):
		found.append("it takes them from the state '%s' it sets them into." % state)
	for seconds: float in [wait, gap, every]:
		if not is_finite(seconds) or seconds < 0.0:
			found.append("a time of %s; 0 or more seconds." % seconds)
	return found


## What is wrong with it for the prop it names, `data` (null: there is none).
func prop_problems(data: PropBase) -> PackedStringArray:
	var found := PackedStringArray()
	if data == null or data.states == null:
		found.append("'%s' is no prop with states." % prop)
		return found
	for one: StringName in [state] + from:
		if data.states.state_at(one) < 0:
			found.append("'%s' has no state '%s'." % [prop, one])
	return found
