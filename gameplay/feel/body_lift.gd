extends RefCounted
## Bodies kept bright in a dark room (`RoomBase.body_lift`; docs/milestones/graveyard.md, GY8). The spell
## light darkens the whole picture under it, floor and bodies alike, so a night dark enough to be one
## takes the foes and the wizards along. This draws every body that much brighter before the dark falls
## on it, so it stands out of the floor as it would in a lighter room; its outline stays dark, and its
## brightest colours stop at the room's own light.
##
## - **Bodies only:** a prop is the room's (the world's team), and stays as dark as its floor. A body with
##   a light of its own (`BodyLamp`: a ghost) needs none.
## - **By place,** as the light is (`RoomLights.lift_at`), and **smooth:** a body crossing into another
##   room's light takes EASE_SECONDS over a whole change; a new body has its place's from the first.
## - **A falling body's colour is its fall's** (`fall_look.gd`), which puts back what it found: left alone
##   until it is out.
##
## View only: it writes the bodies' `modulate` and reads the actor table's view.

const ActorsScript := preload("res://core/actors/actors.gd")

## How long a change of 1 takes (s).
const EASE_SECONDS: float = 0.5
## How much brighter still a player's own body is in a boss's whole night (`boss_night.gd`): the room goes dark, they do not.
const NIGHT_LIFT: float = 1.9

## How many bodies are drawn lifted now. Read only.
var lifted: int = 0
## How far a boss's night has fallen (0 to 1).
var night: float = 0.0
## Each actor id's body (its instance; 0: none yet) and its lift as drawn.
var _body: PackedInt64Array = PackedInt64Array()
var _lift: PackedFloat32Array = PackedFloat32Array()
var _ids: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_body.resize(ActorsScript.ACTORS)
	_lift.resize(ActorsScript.ACTORS)


## Draw every body of `actor_table` as bright as `lights` (a `RoomLights`; null: no dark to lift out of)
## says for its place, `delta` real seconds on. A world that lifts none asks no body.
func step(actor_table: ActorsScript, lights: RefCounted, delta: float) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null or (lifted == 0 and night <= 0.0 and (lights == null or not lights.lifts())):
		return
	lifted = 0
	var most: float = maxf(delta, 0.0) / EASE_SECONDS
	var count: int = table.open_ids(_ids)
	# The columns read once: most of a world's bodies are props, passed with one read each.
	var teams: PackedInt32Array = table.teams()
	var flags: PackedByteArray = table.body_flags
	for n in count:
		var id: int = _ids[n]
		if teams[id] == ActorsScript.TEAM_WORLD or flags[id] & ActorsScript.FLAG_FALLING != 0:
			continue
		var body := table.node_of(id) as Actor
		if body == null:
			continue
		var want: float = lights.lift_at(body.seen.place_seen()) if lights != null and not _has_lamp(body) else 1.0
		if night > 0.0 and table.seat_of(id) != ActorsScript.NONE:
			want *= lerpf(1.0, NIGHT_LIFT, night)
		var key: int = body.get_instance_id()
		_lift[id] = move_toward(_lift[id], want, most) if _body[id] == key else want
		_body[id] = key
		if body.modulate.r != _lift[id]:
			body.modulate = Color(_lift[id], _lift[id], _lift[id], body.modulate.a)
		if _lift[id] > 1.0:
			lifted += 1


static func _has_lamp(body: Actor) -> bool:
	for lamp: BodyLamp in BodyLamp.lit:
		if lamp.body() == body:
			return true
	return false
