@tool
class_name PropStates
extends Resource
## The states a body can be in and their triggers (props W6, docs/milestones/props.md, "Triggers"),
## as a file of their own (`exploding_barrel_states.tres`): a `PropBase` names one, and two props may share one
## (a small and a big exploding barrel). The `PropStateTriggers` component (gameplay/actor) runs it and reads nothing
## else of the prop, so any actor's data could name one. It has no `id`, so the registry never takes
## it for content.

## The states; the first is the one a body starts in.
@export var list: Array[PropState] = []
## True: a body with timer or leaned rows is stepped only in the states that have one, and is still in the others,
## costing nothing (a thicket standing). False: it is stepped in every state, so its staffs' pools
## always refill.
@export var rests: bool = false
## The state one of its kind is put into as the party comes into its room: the one nearest to who came in first, if it
## stands in its first state (a dark hall's candle by the door is lit; empty: none is).
@export var on_entry: StringName = &""
## The state every one of its kind in a room is put into as the room's fight is won, in a wave outward from where the last
## foe fell (every candle of a dark hall lights; empty: none).
@export var on_cleared: StringName = &""
## A hit flashes and squashes its picture, as any body's. False: it stands as it is (a long hedge no hit changes, that
## would light up from end to end). Drawn only.
@export var hit_flashes: bool = true
## What shows where a hit lands on it in place of the flash (a cue: a few leaves shaken loose; empty: nothing).
@export var hit_cue: StringName = &""


## A set of `states` (tests and code-made props).
static func make(states: Array[PropState]) -> PropStates:
	var made := PropStates.new()
	made.list = states
	return made


## The index of the state named `state_id`, -1 for none.
func state_at(state_id: StringName) -> int:
	for at in list.size():
		if list[at] != null and list[at].state_id == state_id:
			return at
	return -1


## How much of the state before the one named `state_id` leaves standing, its top cut off (`PropState.stump`; 0: none was).
func stump_of(state_id: StringName) -> float:
	var at: int = state_at(state_id)
	return list[at].stump if at >= 0 else 0.0


## True when a trigger of any state fires on `kind`: whether a body of it listens for that moment.
func listens(kind: PropTrigger.When) -> bool:
	for state in list:
		if state != null and state.listens(kind):
			return true
	return false


## True when a row of any state counts time (`PropState.keeps_time`).
func keeps_time() -> bool:
	return listens(PropTrigger.When.TIMER) or listens(PropTrigger.When.LEANED)


## True when a row of any state hears a body walk into its area.
func hears_touch() -> bool:
	return listens(PropTrigger.When.TOUCHED) or listens(PropTrigger.When.LEANED)


## What is wrong with the states, one line each after `owner` (empty when they are fine), for a body
## of `staffs` staffs: no state, a state with no name or a name twice, a trigger's problems (a staff
## it does not hold, a state that is not there, a name the game does not know: `known`, as
## `PropTrigger.problems` takes it), and states whose `entered` triggers go round for ever.
func problems(owner: String, staffs: int, known: Dictionary = {}) -> PackedStringArray:
	var found := PackedStringArray()
	if list.is_empty():
		found.append("%s has no state." % owner)
	var ids := PackedStringArray()
	for at in list.size():
		var state: PropState = list[at]
		if state == null:
			found.append("%s: state %d is empty." % [owner, at])
			continue
		if state.state_id == &"":
			found.append("%s: state %d has no state_id." % [owner, at])
		elif ids.has(String(state.state_id)):
			found.append("%s: two states are named '%s'." % [owner, state.state_id])
		ids.append(String(state.state_id))
	for answer: StringName in [on_entry, on_cleared]:
		if answer != &"" and not ids.has(String(answer)):
			found.append("%s: on_entry or on_cleared names no state: '%s'." % [owner, answer])
	for state in list:
		if state == null:
			continue
		for k in state.triggers.size():
			var row: PropTrigger = state.triggers[k]
			if row == null:
				found.append("%s: %s: trigger %d is empty." % [owner, state.state_id, k])
				continue
			for line: String in row.problems(staffs, ids, known):
				found.append("%s: %s: %s" % [owner, state.state_id, line])
	var loop: StringName = _entered_loop()
	if loop != &"":
		found.append("%s: entering '%s' leads back to it through entered triggers alone, for ever." % [owner, loop])
	return found


## The first state from which `entered` triggers alone lead back round (each state goes on to the
## first `then` of its `entered` rows, as a moment sets it), or &"" when none does.
func _entered_loop() -> StringName:
	for start in list.size():
		var seen: Dictionary[int, bool] = {}
		var at: int = start
		while at >= 0 and not seen.has(at):
			seen[at] = true
			at = _entered_next(at)
		if at == start:
			return list[start].state_id
	return &""


## The state `entered` triggers of state `at` go to (the first `then` among them), -1 for none.
func _entered_next(at: int) -> int:
	var state: PropState = list[at]
	if state == null:
		return -1
	for row in state.triggers:
		if row != null and row.when == PropTrigger.When.ENTERED and row.then != &"":
			return state_at(row.then)
	return -1
