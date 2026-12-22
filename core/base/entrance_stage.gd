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


## How far it is `into` seconds into the entrance: 0 before it, 1 once it is done.
func share(into: float) -> float:
	return clampf((into - from) / maxf(to - from, 0.001), 0.0, 1.0)
