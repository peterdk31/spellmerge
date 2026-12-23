class_name PropRegrowth
extends Resource
## Props of a room that rise out of the ground again some time after they broke (`RoomBase.regrowth`;
## graveyard GY10, the owner, 2026-12-22), while the room's fight lasts: a new one in the broken one's
## place. An enemy's attack may call some up at once (`AttackPlan.raises`). Flow's `Regrowth` keeps the time.

## The props (their ids) that do.
@export var props: Array[StringName] = []
## The state one is in once it is broken (`PropState.state_id`).
@export var broken: StringName = &"rubble"
## Other states it rises from as well (dust lying flat, beside dust burnt away).
@export var also_broken: Array[StringName] = []
## Seconds from its breaking to its rising.
@export_range(1.0, 600.0) var after: float = 24.0
## How many of the room rise at a time by the clock; the others wait their turn.
@export_range(1, 16) var at_once: int = 1
## The style they rise in (content/spawn_styles).
@export var style: StringName = &"rise"


## Whether a prop `id` that comes into the state `state` is broken and will rise again.
func takes(id: StringName, state: StringName) -> bool:
	return (state == broken or also_broken.has(state)) and props.has(id)


## What is wrong with it, one line each. `known` ((folder: StringName, id: StringName) -> Resource): the registry's.
func problems(owner: String, known: Callable = Callable()) -> PackedStringArray:
	var found := PackedStringArray()
	if props.is_empty():
		found.append("%s: its regrowth names no prop." % owner)
	if not (after > 0.0) or not is_finite(after) or at_once < 1:
		found.append("%s: its regrowth is after %s s (above 0), %d at once (1 or more)." % [owner, after, at_once])
	if not known.is_valid():
		return found
	for id: StringName in props:
		var data := known.call(&"props", id) as PropBase
		if data == null:
			found.append("%s: its regrowth names the prop '%s', which is none." % [owner, id])
			continue
		for state: StringName in [broken] + also_broken:
			if data.states == null or data.states.state_at(state) <= 0:
				found.append("%s: '%s' has no state '%s' to rise from." % [owner, id, state])
	if known.call(SpawnStyle.FOLDER, style) == null:
		found.append("%s: its regrowth rises in the style '%s', which is none." % [owner, style])
	return found
