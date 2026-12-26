extends "res://tests/support/suite.gd"
## What the wizard's castle sounds like (docs/milestones/wizards-castle.md, CS10): its halls' music, thin in the dark and
## opening up with the candles, its bosses', its quiet beds, and the small sounds its rooms' things name.

const RegistryScript := preload("res://core/registry/registry.gd")
const NoisesScript := preload("res://gameplay/feel/room_noises.gd")
const CastleMusic: MusicTrack = preload("res://content/rooms/castle/castle_music.tres")
const HALLS: Array[StringName] = [&"castle_corridor", &"castle_cupboard", &"castle_hall", &"castle_kitchen", &"castle_library", &"castle_post", &"castle_round", &"castle_stairs", &"castle_table", &"castle_trial", &"castle_wax"]

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _check_track(track: MusicTrack, whose: String) -> void:
	check(track.problems(whose).is_empty(), "%s: nothing wrong with it: %s" % [whose, track.problems(whose)])
	var first: AudioStream = _registry.get_sound(track.layers[0])
	for layer: StringName in track.layers:
		var sound: AudioStream = _registry.get_sound(layer)
		check(sound != null and absf(sound.get_length() - first.get_length()) < 0.001, "%s: %s is there, and as long as the first" % [whose, layer])


func test_every_hall_plays_the_castles_piece_over_a_bed() -> void:
	for id in HALLS:
		var room := _registry.get_resource(&"rooms", id) as RoomBase
		check(room.music == CastleMusic, "%s plays it" % id)
		check(room.ambience != null and room.ambience.problems(String(id)).is_empty(), "%s has a bed, and nothing is wrong with it" % id)
		for accent: AmbienceAccent in room.ambience.accents:
			for sound in accent.sounds:
				check(_registry.get_sound(sound) != null, "%s: %s has its file" % [id, sound])
	_check_track(CastleMusic, "the castle")


func test_the_dark_leaves_the_near_layer_alone() -> void:
	var heard := PackedByteArray()
	CastleMusic.audible(1, heard)
	check_equal(heard, PackedByteArray([1, 1, 0]), "a quiet room")
	CastleMusic.audible(2, heard)
	check_equal(heard, PackedByteArray([1, 1, 1]), "a fight")
	check_equal(CastleMusic.by_light, PackedInt32Array([1]), "the house over it comes with the candles")


func test_its_bosses_have_music_of_their_own() -> void:
	var tracks: Dictionary[StringName, MusicTrack] = {}
	for id: StringName in [&"snuffer", &"crutch", &"cane"]:
		var boss := _registry.get_resource(&"bosses", id) as EnemyBase
		check(boss != null and boss.music != null, "%s has" % id)
		if boss != null and boss.music != null:
			tracks[id] = boss.music
			_check_track(boss.music, String(id))
	check(tracks[&"crutch"] == tracks[&"cane"], "the two share one, so it goes on as one of them falls")
	check_equal(tracks[&"snuffer"].by_light, PackedInt32Array([1, 2]), "with every candle out the Snuffer's is breath and a string")


func test_a_candle_is_heard_as_it_lights_and_goes_out() -> void:
	for id: StringName in [&"hall_candle", &"castle_stick_low", &"castle_stick_mid", &"castle_stick_tall"]:
		var cues: Dictionary[StringName, StringName] = {}
		for look: PropStateLook in (_registry.get_resource(&"props", id) as PropBase).looks:
			cues[look.state_id] = look.cue
		check_equal(cues.get(&"lit"), &"candle_lights", "%s lights" % id)
		check_equal(cues.get(&"snuffed"), &"candle_out", "%s is put out" % id)
		check_equal(cues.get(&"smothered"), &"candle_out", "%s is smothered" % id)


func test_what_moves_in_a_room_names_sounds_there_are() -> void:
	var found: int = 0
	for id in HALLS:
		var layout: Node = own((_registry.get_resource(&"rooms", id) as RoomBase).scene.instantiate())
		for plays: Node in layout.find_children("*", "AnimationPlayer", true, false):
			if not plays.has_meta(NoisesScript.SOUNDS):
				continue
			found += 1
			var sounds: Dictionary = plays.get_meta(NoisesScript.SOUNDS)
			var played: Animation = (plays as AnimationPlayer).get_animation((plays as AnimationPlayer).autoplay)
			for sound: StringName in sounds:
				check(_registry.get_sound(sound) != null, "%s: %s has its file" % [id, sound])
				for at: float in PackedFloat64Array(sounds[sound]):
					check(at > 0.0 and at < played.length, "%s: %s at %.2f s of %.2f" % [id, sound, at, played.length])
	check_equal(found, 5, "the pot, the tap, the letter, the clock and the slippers")
