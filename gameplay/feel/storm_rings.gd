class_name StormRings
extends RefCounted
## The rings a boss of the storm crows out over its roof (a cue's `storm_ring` part): `StormWeather` lifts the slates
## they pass and presses the rain aside, and each prop its fences stand between (`RodFences.rod`) hums as the first
## ring reaches it, so they light one after the other. One set at a time: a newer takes the older's place.
##
## View only.

const VIEW_ONLY: bool = true
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
## How much later (px of the ring's way) the last of the props it reaches at once hums than the first: once round.
const IN_TURN: float = 230.0
## How fast they go (px a second) and how far the first gets; what a prop they reach plays.
const SPEED: float = 380.0
const REACH: float = 620.0
const HUMS_CUE: StringName = &"rod_hums"
## The top of a prop of its fences, over its place.
const TOP := Vector2(0.0, -24.0)

## Plays a cue by its id, for an actor, where, which way and how large (Feel's; unset: none is played).
var play_cue: Callable = Callable()
## Where they came from (the world), and how far the first is (below 0: there are none).
var at: Vector2 = Vector2.ZERO
var far: float = -1.0
var _asked: int = -1
var _caller: Actor = null
var _ids: PackedInt32Array = PackedInt32Array()


## The player of a cue's `storm_ring` part (`CueBase.PART_TYPES`): its caster crows.
func play_part(_part: Dictionary, cue: CueContextScript) -> void:
	_asked = cue.caster


## `delta` real seconds on, over the bodies of `table`.
func step(table: ActorsView, delta: float) -> void:
	if table == null:
		far = -1.0
		_asked = -1
		return
	if _asked >= 0:
		_caller = table.node_of(_asked) as Actor
		_asked = -1
		if _caller != null:
			at = table.place_of(_caller)
			far = 0.0
	if far < 0.0:
		return
	var was: float = far
	far += delta * SPEED
	if is_instance_valid(_caller) and _caller.seen.fence_rod() != &"" and play_cue.is_valid():
		_hum(table, was)
	if far > REACH:
		far = -1.0


## How strong they still are (0 to 1): they die away towards the end.
func strength() -> float:
	return 1.0 - smoothstep(0.55, 1.0, far / REACH) if far >= 0.0 else 0.0


func _hum(table: ActorsView, was: float) -> void:
	var rod: StringName = _caller.seen.fence_rod()
	for n in table.open_ids(_ids):
		var body := table.node_of(_ids[n]) as Actor
		if body == null or body.prop == null or body.prop.id != rod or not _caller.seen.fences_stand_on(body.seen.state_id()):
			continue
		var place: Vector2 = table.place_of(body)
		var away: float = place.distance_to(at) + IN_TURN * fposmod(at.angle_to_point(place) + PI * 0.75, TAU) / TAU
		if away >= was and away < far:
			play_cue.call(HUMS_CUE, body.id, place + TOP, Vector2.ZERO, 0.0)
