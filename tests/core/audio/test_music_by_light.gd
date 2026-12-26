extends "res://tests/support/suite.gd"
## A music track's layers that follow the light (`MusicTrack.by_light`, the wizard's castle CS10): heard as far as Audio
## is told the candles are lit, eased as any change is, the other layers left as they are; and what the data may say.
const AudioScript := preload("res://core/audio/audio.gd")
const SoundBook := preload("res://tests/core/audio/sound_book.gd")

var audio: AudioScript


func before_each() -> void:
	var book := own(SoundBook.new()) as SoundBook
	book.know([&"near", &"house", &"fight"])
	audio = AudioScript.new()
	audio.registry = book
	root.add_child(audio)


func after_each() -> void:
	audio.music.stop()
	audio.free()


func _track() -> MusicTrack:
	var track := MusicTrack.new()
	track.layers = [&"near", &"house", &"fight"] as Array[StringName]
	track.mixes = [PackedInt32Array([0, 1]), PackedInt32Array([0, 1, 2])] as Array[PackedInt32Array]
	track.by_light = PackedInt32Array([1])
	track.fade = 1.0
	return track


func _levels() -> Array[float]:
	return [snappedf(audio.music.level_of(0), 0.01), snappedf(audio.music.level_of(1), 0.01), snappedf(audio.music.level_of(2), 0.01)]


func test_a_layer_opens_up_with_the_light() -> void:
	audio.light_music(0.0)
	audio.play_track(_track(), 1)
	audio.music.step(2.0)
	check_equal(_levels(), [1.0, 0.0, 0.0] as Array[float], "in the dark: the near layer alone")
	audio.light_music(0.5)
	audio.music.step(0.25)
	check_equal(_levels(), [1.0, 0.25, 0.0] as Array[float], "it comes in over the track's fade, never at once")
	audio.music.step(2.0)
	check_equal(_levels(), [1.0, 0.5, 0.0] as Array[float], "half the candles: half of it")
	audio.light_music(3.0)
	audio.play_track(audio.music.track(), 2)
	audio.music.step(2.0)
	check_equal(_levels(), [1.0, 1.0, 1.0] as Array[float], "all lit, in a fight: everything, and never more than whole")
	audio.light_music(0.0)
	audio.music.step(2.0)
	check_equal(_levels(), [1.0, 0.0, 1.0] as Array[float], "a fight in the dark is still heard")


func test_by_light_names_layers_there_are() -> void:
	var track: MusicTrack = _track()
	check(track.problems("x").is_empty(), "fine as it is: %s" % track.problems("x"))
	track.by_light = PackedInt32Array([1, 3, -1])
	check_equal(track.problems("x").size(), 2, "a layer there is not is said")


func test_seconds_since_a_voice_started() -> void:
	check_equal(audio.voices.since_start(), INF, "none did yet")
	audio.play(&"near", Vector2.ZERO)
	audio.voices.step(0.4)
	check(is_equal_approx(audio.voices.since_start(), 0.4), "since the last one")
