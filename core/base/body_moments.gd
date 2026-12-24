class_name BodyMoments
extends Resource
## Everything a layered body can be seen doing, as one plain list (`moments.tres` in a body's folder): its scene,
## how it looks from each phase on, how it comes in, and its moments by name. A review plays the list
## (tests/body_moments/), before there is a fight; the fight then names the same cues on its staffs
## (`StaffBase.wind_cue`), the same looks on its phases and the same entrance.

@export var body: PackedScene = null
## How it looks from each phase after its first on (`EnemyPhase.look`), and how long each change lasts (s).
@export var looks: Array[PhaseLook] = []
@export var change_seconds: float = 1.6
@export var entrance: BossEntrance = null
## What lies on the floor beside it, and is still there once it has gone (null: nothing), and where (world px).
@export var leaves: Texture2D = null
@export var leaves_at: Vector2 = Vector2.ZERO
@export var moments: Array[BodyMoment] = []


## The moment `id` (null: none).
func moment(id: StringName) -> BodyMoment:
	for one: BodyMoment in moments:
		if one != null and one.id == id:
			return one
	return null


## What is wrong with it, one line each (empty when it is fine); `cues` are the ones its body has a gesture for.
func problems(cues: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	if body == null:
		found.append("it has no body")
	var seen: Array[StringName] = []
	for one: BodyMoment in moments:
		if one == null or one.id == &"":
			found.append("a moment has no id")
			continue
		if seen.has(one.id):
			found.append("%s: twice" % one.id)
		seen.append(one.id)
		if one.cue != &"" and not cues.has(one.cue):
			found.append("%s: its body has no gesture for the cue '%s'" % [one.id, one.cue])
		if one.phase > looks.size():
			found.append("%s: it is in phase %d of %d" % [one.id, one.phase, looks.size()])
		if one.enters and entrance == null:
			found.append("%s: its body has no entrance" % one.id)
		if one.wind_up + one.move_seconds > one.seconds:
			found.append("%s: it is over before its cast is" % one.id)
	for look: PhaseLook in looks:
		if look != null and look.change != &"" and not cues.has(look.change):
			found.append("its body has no gesture for the change '%s'" % look.change)
	return found
