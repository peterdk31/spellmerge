extends "res://tests/support/suite.gd"
## A sound is heard as soon as the machine can (the owner, 2026-12-22: "The sounds seem to be a bit
## delayed when casting and hitting"; audio/README.md, "How soon a sound is heard"): a voice starts in
## the call that plays it, a sound of baked variants plays the variant's own file, the effects are
## readied before the first room, and the long sounds are streamed.
const AudioScript := preload("res://core/audio/audio.gd")
const SoundWarmupScript := preload("res://core/audio/sound_warmup.gd")
const SoundBook := preload("res://tests/core/audio/sound_book.gd")

var book: SoundBook
var audio: AudioScript


func before_each() -> void:
	book = own(SoundBook.new()) as SoundBook
	audio = AudioScript.new()
	audio.registry = book
	root.add_child(audio)
	# The driver with no device mixes too: the players may start here (`hears_audio` is a run's).
	audio.audible = true


func after_each() -> void:
	audio.silence()
	audio.free()
	SoundWarmupScript.warmed = false
	SampleStreams.forget()


## Whether the audio server has been given `player`'s sound (asked for alone, it has not).
func _started(player: Node) -> bool:
	var playback := player.call(&"get_stream_playback") as AudioStreamPlayback if player.call(&"has_stream_playback") else null
	return playback != null and playback.is_playing()


func _variants(count: int) -> AudioStreamRandomizer:
	var made := AudioStreamRandomizer.new()
	made.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	made.random_pitch = 1.04
	made.random_volume_offset_db = 1.5
	for i in count:
		made.add_stream(-1, SoundBook.wav(4000 + i, false))
	return made


func test_godot_starts_a_placed_player_late() -> void:
	# Why PlacedVoice is there: when this fails, Godot starts it in `play()` and PlacedVoice can go.
	var voice := own(AudioStreamPlayer2D.new()) as AudioStreamPlayer2D
	root.add_child(voice)
	voice.stream = book.long
	voice.play()
	check(not _started(voice), "Godot's own play() waits for the next physics step")
	voice.stop()


func test_a_placed_sound_starts_in_the_call_that_plays_it() -> void:
	book.know_as(&"knock", book.long)
	var voice: int = audio.play(&"knock", Vector2(30, 0))
	check(_started(audio.voices.player(voice)), "a one-shot, with no physics step between")
	var handle: int = audio.hold(&"knock", null, Vector2(30, 0), INF)
	check(_started(audio.held.voice_of(handle)), "a held sound too")


func test_a_world_sound_asked_for_in_a_pause_waits_for_its_end() -> void:
	book.know_as(&"knock", book.long)
	paused = true
	var voice: int = audio.play(&"knock", Vector2(30, 0))
	var waited: bool = not _started(audio.voices.player(voice))
	paused = false
	check(waited, "the world's lane stands still with the tree")


func test_the_warm_up_decodes_every_variant_where_samples_are_played() -> void:
	var warmup := SoundWarmupScript.new(root.get_node("Registry"))
	warmup.decodes = true
	while not warmup.is_done():
		warmup.step()
	check(warmup.decoded > warmup.ids().size() * 2, "every variant of every effect: %d" % warmup.decoded)


func test_a_browsers_sound_is_played_by_a_stand_in_with_nothing_to_set_up() -> void:
	var registry: Node = root.get_node("Registry")
	var sound := registry.call(&"get_sound", &"bolt_cast") as AudioStream
	var loop := registry.call(&"get_sound", &"broom_burning") as AudioStreamOggVorbis
	var one := SoundVariants.all(sound)[0] as AudioStreamOggVorbis
	var length: float = one.get_length()
	check(SampleStreams.of(one) == one, "itself, where no sound is readied for a browser")
	check(SampleStreams.ready(one) and not SampleStreams.ready(one), "decoded once")
	var stand := SampleStreams.of(one) as AudioStreamOggVorbis
	check(stand != one and stand.can_be_sampled(), "then a stand-in of its own")
	check_equal(stand.packet_sequence, SampleStreams.nothing(), "with no sound in it")
	check(stand.get_length() * SampleStreams.RATE >= 128.0, "but silence enough for the frames Godot decodes as a playback starts: %s s" % stand.get_length())
	var playback: AudioStreamPlayback = stand.instantiate_playback()
	playback.start(PlacedVoice.FROM)
	check(playback.is_playing(), "Godot takes it for an Ogg: a voice can start it")
	for frame: Vector2 in playback.mix_audio(1.0, 256):
		check(frame == Vector2.ZERO, "and it is silent")
	check_equal(one.get_length(), length, "the sound itself is as it was")
	check(one.packet_sequence != SampleStreams.nothing(), "its packets too")
	SampleStreams.ready(loop)
	check((SampleStreams.of(loop) as AudioStreamOggVorbis).loop, "one that loops is told to")
	var wav: AudioStreamWAV = SoundBook.wav(4000, false)
	check(SampleStreams.ready(wav) and SampleStreams.of(wav) == wav, "any other kind plays as it is")
	check(SampleStreams.of(null) == null and not SampleStreams.ready(null), "none is none")


func test_the_voices_play_the_stand_in_as_long_as_the_sound() -> void:
	var registry: Node = root.get_node("Registry")
	audio.registry = registry
	audio.audible = false
	audio.voices.audible = false
	audio.held.audible = false
	var sound := registry.call(&"get_sound", &"bolt_cast") as AudioStream
	for variant: AudioStream in SoundVariants.all(sound):
		SampleStreams.ready(variant)
	var loop := registry.call(&"get_sound", &"broom_burning") as AudioStream
	SampleStreams.ready(loop)
	audio.voices.once_a_frame[&"bolt_cast"] = true
	var voice: int = audio.play(&"bolt_cast", Vector2.ZERO, -12.0)
	check((audio.voices.player(voice) as AudioStreamPlayer2D).stream != null and not SoundVariants.all(sound).has((audio.voices.player(voice) as AudioStreamPlayer2D).stream), "a stand-in")
	audio.play(&"bolt_cast", Vector2.ZERO, -2.0)
	audio.voices.step(audio.voices.MIN_SECONDS + 0.05)
	check_equal(audio.voices.voices_of(&"bolt_cast"), 1, "it holds its voice for the sound's length, a louder start's too")
	var handle: int = audio.hold(&"broom_burning", null, Vector2.ZERO, INF)
	check(audio.held.voice_of(handle).stream == SampleStreams.of(loop) and SampleStreams.of(loop) != loop, "a held sound's as well")


func test_a_sound_of_variants_plays_a_variant_never_the_randomizer() -> void:
	var sound: AudioStreamRandomizer = _variants(4)
	book.know_as(&"cast", sound)
	var all: Array[AudioStream] = SoundVariants.all(sound)
	check_equal(all.size(), 4, "its variants")
	var heard: Dictionary[AudioStream, bool] = {}
	var last: AudioStream = null
	for i in 60:
		var player := audio.voices.player(audio.play(&"cast", Vector2.ZERO, -3.0)) as AudioStreamPlayer2D
		check(all.has(player.stream), "a browser plays a variant as a sample, never a randomizer")
		check(player.stream != last, "never the same twice running")
		check(absf(PlacedVoice.level_of(player) + 3.0) <= 1.5 + 0.001, "its loudness jitters by the sound's own amount: %s" % PlacedVoice.level_of(player))
		check(player.pitch_scale >= 1.0 / 1.04 - 0.001 and player.pitch_scale <= 1.04 + 0.001, "and its pitch: %s" % player.pitch_scale)
		last = player.stream
		heard[last] = true
	check_equal(heard.size(), 4, "every variant is heard")
	var flat := audio.over.player(audio.play_over(&"cast")) as AudioStreamPlayer
	check(all.has(flat.stream), "the over lane's as well")


func test_a_variant_is_picked_by_its_weight_and_one_alone_repeats() -> void:
	var one: AudioStreamRandomizer = _variants(1)
	check(SoundVariants.pick(one, one.get_stream(0)) == one.get_stream(0), "the only variant plays again")
	var two: AudioStreamRandomizer = _variants(3)
	two.set_stream_probability_weight(1, 0.0)
	for i in 30:
		check(SoundVariants.pick(two, null) != two.get_stream(1), "one of no weight never plays")
	check(SoundVariants.pick(book.long, book.long) == book.long, "a plain sound is its own")
	check(SoundVariants.pick(null, null) == null, "none is none")


func test_a_louder_start_in_the_frame_keeps_the_voices_own_jitter() -> void:
	book.know_as(&"crack", _variants(3))
	audio.voices.once_a_frame[&"crack"] = true
	var player := audio.voices.player(audio.play(&"crack", Vector2.INF, -12.0)) as AudioStreamPlayer2D
	var jitter: float = PlacedVoice.level_of(player) + 12.0
	audio.play(&"crack", Vector2.INF, -2.0)
	check(is_equal_approx(PlacedVoice.level_of(player), -2.0 + jitter), "louder by what was asked: %s" % PlacedVoice.level_of(player))


func test_every_placed_sound_gets_back_what_the_pan_takes_off() -> void:
	book.know([&"hit", &"hum"])
	var players: Array[AudioStreamPlayer2D] = [
		audio.voices.player(audio.play(&"hit", Vector2.INF, -3.0)) as AudioStreamPlayer2D,
		audio.held.voice_of(audio.hold(&"hum", null, Vector2.ZERO, INF, -3.0)),
	]
	audio.ambience.play_accent(book.short, Vector2.ZERO, -3.0, 1.0)
	players.append(audio.ambience.accent_voice())
	for player in players:
		check_equal(player.volume_db, -3.0 + PlacedVoice.MIDDLE, "6 dB up, for the 6 the pan takes in the middle of the picture")
		check_equal(PlacedVoice.level_of(player), -3.0, "and it plays at the level asked for")
	var flat := audio.over.player(audio.play_over(&"hit", -3.0)) as AudioStreamPlayer
	check_equal(flat.volume_db, -3.0, "a sound with no place is panned by nothing: as asked")


func test_long_sounds_are_streamed() -> void:
	for player: Node in audio.music.get_children():
		check_equal((player as AudioStreamPlayer).playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "a music layer is never decoded whole")
	for player: Node in audio.ambience.get_children():
		if player is AudioStreamPlayer:
			check_equal((player as AudioStreamPlayer).playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "nor a room's bed")


func test_the_warm_up_readies_every_effect_and_leaves_the_long_ones() -> void:
	var registry: Node = root.get_node("Registry")
	var warmup := SoundWarmupScript.new(registry)
	check(warmup.ids().has(&"hit") and warmup.ids().has(&"bolt_cast"), "the casts and hits are in it")
	check(not warmup.ids().has(&"hub_island") and not warmup.ids().has(&"amb_crypt_air"), "the music and the rooms' beds are not")
	check(not warmup.decodes, "nothing is decoded on the desktop")
	warmup.begin(audio)
	check(not warmup.is_done() and not SoundWarmupScript.warmed, "not before it has run")
	var steps: int = 0
	while not warmup.is_done() and steps <= warmup.units():
		warmup.step()
		steps += 1
	warmup.end()
	check(warmup.is_done() and SoundWarmupScript.warmed, "at most a frame a sound: %d" % steps)
	check_equal(warmup.units_done(), warmup.units(), "the bar is full")
	var kept: Dictionary = registry.get(&"_sounds")
	for id: StringName in warmup.ids():
		check(kept.get(id) != null, "%s is loaded before it is first played" % id)
		for variant: AudioStream in SoundVariants.all(kept.get(id) as AudioStream):
			check(variant.can_be_sampled(), "%s can be a browser's sample" % id)
			check(variant.get_length() < 10.0, "%s is short enough to be decoded whole: %.0f s" % [id, variant.get_length()])


func test_a_warm_up_with_no_registry_is_done_at_once() -> void:
	check(SoundWarmupScript.new(null).is_done(), "nothing to ready")


## The Godot whose web audio the script in the presets' heads was written against (its library_godot_audio.js).
const HEAD_FOR: String = "4.7.2"


## In a browser the engine has each sounding sample tell the page's main thread where it is, some 350 times a second,
## for a position nobody reads: both web presets put a silent node in that one's place.
func test_no_sound_reports_its_position_in_a_browser() -> void:
	var presets := ConfigFile.new()
	check_equal(presets.load("res://export_presets.cfg"), OK, "the presets load")
	var heads: Array[String] = []
	for section: String in presets.get_sections():
		if String(presets.get_value(section, "platform", "")) == "Web":
			heads.append(String(presets.get_value(section + ".options", "html/head_include", "")))
	check_equal(heads.size(), 2, "the web's presets")
	for head: String in heads:
		check(head.contains("!== 'godot-position-reporting-processor'"), "the engine's reporting node, and no other, is replaced")
		check_equal(head, heads[0], "in both presets alike")
	var godot: Dictionary = Engine.get_version_info()
	check_equal("%d.%d.%d" % [int(godot["major"]), int(godot["minor"]), int(godot["patch"])], HEAD_FOR, "a new Godot: see that a web build's index.js still makes the node 'godot-position-reporting-processor', and uses of it only connect, disconnect, port and parameters.get('reset') (SampleNode.getPositionWorklet), and that it still sizes its canvas by window.devicePixelRatio, read every frame (GodotDisplayScreen.updateSize), else change or drop html/head_include; then raise HEAD_FOR")
