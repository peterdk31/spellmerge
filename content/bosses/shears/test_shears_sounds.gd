extends "res://tests/support/suite.gd"
## The Shears's sounds and music are its own (content/bosses/shears/sounds/, audio/music/boss_shears/). What it winds up
## with is a held part of its cue, which ends as the wind-up does (`HeldSounds.Until.WIND`), and longer than any of its
## wind-ups; every other moment has one sound, and none shares it. Its music follows the fight: one staff, two, one again.
##
## This test is the Shears's own: deleting its folder deletes it (decision 28).

const OWN: String = "res://content/bosses/shears/sounds/"
## Seconds: well over its longest wind-up (1.15), for one a chill draws out.
const LONGEST_WIND: float = 4.0

var registry: Node


func before_each() -> void:
	registry = root.get_node("Registry")


## The sounds of `cue`'s held parts.
func _held_of(cue: CueBase) -> Array[StringName]:
	var held: Array[StringName] = []
	for part: Dictionary in cue.parts:
		if part.get("part", &"") == &"held":
			held.append(part["sound"])
	return held


func _own_sound(id: StringName, of: StringName) -> void:
	var stream := registry.call("get_sound", id) as AudioStream
	check(stream != null and stream.resource_path.begins_with(OWN), "%s: %s is the Shears's own" % [of, id])


func test_every_moment_of_it_sounds_and_its_warnings_last_until_the_blow() -> void:
	var by_sound: Dictionary[StringName, StringName] = {}
	var winds: int = 0
	for resource: Resource in registry.call("get_all", &"cues"):
		var cue := resource as CueBase
		if not str(cue.id).begins_with("shears_"):
			continue
		var held: Array[StringName] = _held_of(cue)
		if str(cue.id).ends_with("_wind"):
			winds += 1
			check(cue.sound == &"" and held.size() == 1, "%s is held, and nothing of it sounds on past the blow" % cue.id)
			for id in held:
				_own_sound(id, cue.id)
			for part: Dictionary in cue.parts:
				check(part.get("part", &"") != &"held" or float(part["seconds"]) >= LONGEST_WIND, "%s does not run out before the blow" % cue.id)
			continue
		check(cue.sound != &"" and held.is_empty(), "%s has one sound" % cue.id)
		_own_sound(cue.sound, cue.id)
		check_equal(by_sound.get_or_add(cue.sound, cue.id), cue.id, "%s is one moment's" % cue.sound)
	check_equal(winds, 9, "nine attacks")
	check_equal(by_sound.size(), 26, "and the other moments: %s" % [by_sound.keys()])


func test_its_music_comes_apart_with_it() -> void:
	var shears := registry.call("get_resource", &"bosses", &"shears") as EnemyBase
	var music: MusicTrack = shears.music
	check_equal(music.intensities(), shears.phases.size() + 1, "an intensity for each of its phases")
	var heard := PackedByteArray()
	for row: Array in [[1, [1, 1, 0, 0]], [2, [1, 0, 1, 0]], [3, [1, 1, 0, 1]]]:
		music.audible(row[0], heard)
		check_equal(heard, PackedByteArray(row[1] as Array), "in phase %d" % row[0])
	var seconds: float = 0.0
	for layer in music.layers:
		var stream := registry.call("get_sound", layer) as AudioStream
		check(stream != null, "%s has its file" % layer)
		if stream != null:
			check(seconds == 0.0 or absf(stream.get_length() - seconds) < 0.001, "%s goes round with the others" % layer)
			seconds = stream.get_length()
