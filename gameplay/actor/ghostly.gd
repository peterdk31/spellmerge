class_name Ghostly
extends ActorComponent
## What makes a body a ghost: a foe that died and got up again for a while on the side of whoever killed it
## (the Second Chance card; gameplay/ai/README.md, "Ghosts"). `Risen` adds it to the body before that enters
## play; Entities steps it.
##
##     rises    its spawn, in the style `RISE` (`Actor.spawn`): it comes up where it fell, out of reach, doing nothing.
##     stands   it fights, for the seconds it was given.
##     leaves   its time is up, its health is gone or another takes its place (`send_away`): nobody drives it,
##              nothing hits it or aims at it, and it fades over `LEAVE_SECONDS`. Then it `is_over`.
##
## It has `HEALTH_SHARE` of the health it had alive (`Actor._full_health`). All of it is state; the views read
## it through the body's view row (`BodyView.is_ghost`, `fade_shown`).

## The spawn style's id of a ghost getting up: no style of the registry's, `GhostLook` draws it.
const RISE: StringName = &"ghost"
const RISE_SECONDS: float = 0.8
const LEAVE_SECONDS: float = 0.7
const HEALTH_SHARE: float = 0.75

## Seconds it still stands, once it is up.
var left: float = 0.0
## Seconds of its fading left, once it leaves.
var fading: float = 0.0
var leaving: bool = false


## One step of `delta` seconds of its own clock.
func step(delta: float) -> void:
	if leaving:
		fading = maxf(fading - delta, 0.0)
	elif not actor.is_spawning():
		left -= delta
		if left <= 0.0:
			send_away()


## It leaves from here on (see the class doc); nothing for one that does already.
func send_away() -> void:
	if leaving:
		return
	leaving = true
	fading = LEAVE_SECONDS
	if actor.possessed_by != null:
		actor.possessed_by.end()
	if actor.spells != null:
		actor.spells.let_go(actor.id)
	actor.drive(null)
	if actor.contact != null:
		actor.contact.damage = 0
	if actor.hurtbox != null:
		actor.hurtbox.set_enabled(false)
	actor.velocity = Vector2.ZERO


## True once it has faded out: Entities takes it out of play.
func is_over() -> bool:
	return leaving and fading <= 0.0


## How much of it shows, 1 (all there) to 0 (gone). For looks.
func shown() -> float:
	return fading / LEAVE_SECONDS if leaving else 1.0


func at_rest() -> bool:
	return false
