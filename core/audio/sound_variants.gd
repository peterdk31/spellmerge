class_name SoundVariants
extends RefCounted
## Which of a sound's baked variants a play is (docs/milestones/sound.md, section 3): what Godot's
## `AudioStreamRandomizer` does on every play by itself, done here from the same file, so the voice
## plays the variant's own `.ogg`. A browser can play that as a sample, at once; it cannot a
## randomizer, which Godot mixes itself behind the web's 50 ms buffer (audio/README.md, "How soon a
## sound is heard"). A plain stream is its own only variant.
##
## The one mode the bake writes (tools/sound.py: `playback_mode` 0): a variant by weight, never the
## last one twice running. Heard only, so the dice are the engine's, not the simulation's.


## The variant of `sound` to play now, not `last` (the one before; null: any) while there is another.
static func pick(sound: AudioStream, last: AudioStream) -> AudioStream:
	var variants := sound as AudioStreamRandomizer
	if variants == null:
		return sound
	var total: float = 0.0
	var only: AudioStream = null
	for i in variants.streams_count:
		var variant: AudioStream = variants.get_stream(i)
		if variant == null:
			continue
		only = variant
		if variant != last:
			total += variants.get_stream_probability_weight(i)
	var left: float = randf() * total
	var picked: AudioStream = null
	for i in variants.streams_count:
		var variant: AudioStream = variants.get_stream(i)
		var weight: float = variants.get_stream_probability_weight(i)
		if variant == null or variant == last or weight <= 0.0:
			continue
		picked = variant
		left -= weight
		if left < 0.0:
			break
	return picked if picked != null else only


## This play's own share of the sound's jitter: decibels on top, and times its pitch (as even up as
## down, in octaves).
static func volume_jitter(sound: AudioStream) -> float:
	var variants := sound as AudioStreamRandomizer
	if variants == null:
		return 0.0
	return randf_range(-variants.random_volume_offset_db, variants.random_volume_offset_db)


static func pitch_jitter(sound: AudioStream) -> float:
	var variants := sound as AudioStreamRandomizer
	if variants == null:
		return 1.0
	return pow(variants.random_pitch, randf_range(-1.0, 1.0))


## Every stream a play of `sound` may be.
static func all(sound: AudioStream) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	var variants := sound as AudioStreamRandomizer
	if variants == null:
		if sound != null:
			out.append(sound)
		return out
	for i in variants.streams_count:
		if variants.get_stream(i) != null:
			out.append(variants.get_stream(i))
	return out
