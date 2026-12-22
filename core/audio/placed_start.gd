class_name PlacedStart
extends RefCounted
## Starts an `AudioStreamPlayer2D` at once. Godot's own `play()` only asks: the sound starts, and is
## panned, at the player's next physics step, up to a drawn frame later (a hit's, which Feel plays as
## a frame is drawn), and a browser's sample plays silent until then, its attack lost. The step is
## what the player does on its internal physics notification, so it is given one here; its own next
## one finds nothing left to start.

## Where in the sound it starts: not 0, so Godot pans it afresh (a voice used again in the same mix
## would start where it last was); far less than a sample.
const FROM: float = 0.000001


## Readies `voice`, once: no area of the world sends its sound to another bus, so starting it never
## asks the physics server (which answers in its own step only).
static func prepare(voice: AudioStreamPlayer2D) -> void:
	voice.area_mask = 0


## Plays `voice` (its stream, place and volume set) from now; one that stands still with the paused
## tree, once it goes on.
static func play(voice: AudioStreamPlayer2D) -> void:
	voice.play(FROM)
	if voice.can_process():
		voice.notification(Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS)
