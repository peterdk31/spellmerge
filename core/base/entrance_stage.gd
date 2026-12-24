class_name EntranceStage
extends Resource
## One stage of a boss's entrance (`BossEntrance.stages`): what comes from when to when, by a name the
## body's parts name back (`BodyPart.comes`, a body of light's `face_comes`...), and the cue as it
## begins. Stages may overlap.

@export var id: StringName = &""
## When it begins and is done, in seconds of the entrance.
@export var from: float = 0.0
@export var to: float = 1.0
## The cue played at the body's feet as it begins (content/cues); empty: none.
@export var cue: StringName = &""
## How hard the ground shakes through it (screen trauma, 0 to 1, swelling and dying away with the
## stage; the game's own shake, off with its setting).
@export_range(0.0, 1.0, 0.01) var shake: float = 0.0

## In how many pushes what comes in it comes, resting between them (1: in one go).
@export_range(1, 8) var heaves: int = 1

## The share of a heave it moves in; the rest of it, it rests.
const HEAVED: float = 0.55
## The share of the stage its shaking swells and dies away over.
const SWELLS: float = 0.25


## How far it is `into` seconds into the entrance: 0 before it, 1 once it is done.
func share(into: float) -> float:
	return clampf((into - from) / maxf(to - from, 0.001), 0.0, 1.0)


## How much of what comes in it is there `into` seconds in: its share, in its `heaves`.
func came(into: float) -> float:
	var through: float = share(into)
	if heaves <= 1:
		return through
	var pushes: float = through * float(heaves)
	return (floorf(pushes) + smoothstep(0.0, HEAVED, fposmod(pushes, 1.0))) / float(heaves)


## How full it is `into` seconds in: 0 before and after it, 1 in its middle, eased at both ends over
## `ends` of it.
func swell(into: float, ends: float = SWELLS) -> float:
	var through: float = share(into)
	return smoothstep(0.0, ends, through) * (1.0 - smoothstep(1.0 - ends, 1.0, through))
