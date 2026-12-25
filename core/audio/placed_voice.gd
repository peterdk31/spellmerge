class_name PlacedVoice
extends RefCounted
## What every voice heard from a place (an `AudioStreamPlayer2D`: Audio's one-shots, held sounds and
## a bed's accents) is given, for what Godot's own does otherwise.
##
## **Its level** (`set_level`): a sound in the middle of the picture is heard at its own level (the
## owner, 2026-12-22). Godot's pan gives each ear a half there, 6 dB under the same sound on a plain
## player, so MIDDLE puts it back. The one home of it: a voice's `volume_db` is written and read only
## through here.
##
## **At once** (`play`): Godot's own `play()` only asks: the sound starts, and is
## panned, at the player's next physics step, up to a drawn frame later (a hit's, which Feel plays as
## a frame is drawn), and a browser's sample plays silent until then, its attack lost. The step is
## what the player does on its internal physics notification, so it is given one here; its own next
## one finds nothing left to start.

## Decibels Godot's pan takes off a sound in the middle of the picture (half of it to each ear).
const MIDDLE: float = 6.0
## Where in the sound it starts: not 0, so Godot pans it afresh (a voice used again in the same mix
## would start where it last was); far less than a sample.
const FROM: float = 0.000001


## Readies `voice`, once: no area of the world sends its sound to another bus, so starting it never
## asks the physics server (which answers in its own step only).
static func prepare(voice: AudioStreamPlayer2D) -> void:
	voice.area_mask = 0


## `voice` plays at `decibels` on top of its sound's own level, as heard in the middle of the picture.
static func set_level(voice: AudioStreamPlayer2D, decibels: float) -> void:
	voice.volume_db = decibels + MIDDLE


## The decibels `voice` plays at (`set_level`).
static func level_of(voice: AudioStreamPlayer2D) -> float:
	return voice.volume_db - MIDDLE


## Plays `voice` (its stream, place and level set) from now; one that stands still with the paused
## tree, once it goes on.
static func play(voice: AudioStreamPlayer2D) -> void:
	voice.play(FROM)
	if voice.can_process():
		voice.notification(Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS)
