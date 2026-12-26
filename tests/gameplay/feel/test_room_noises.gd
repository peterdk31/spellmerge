extends "res://tests/support/suite.gd"
## The small sounds of a room's life (gameplay/feel/room_noises.gd, the wizard's castle CS10): few at a time, none over a sound of the
## world's, on the ambience's voices; an animation that sounds is heard as it passes its seconds, in the picture only; and who asks for one.

const NoisesScript := preload("res://gameplay/feel/room_noises.gd")
const CreaturesScript := preload("res://gameplay/feel/room_creatures.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const SoundBook := preload("res://tests/core/audio/sound_book.gd")
const CLOCK: PackedScene = preload("res://content/rooms/castle/decals/sleepy_clock.tscn")
const CAT: PackedScene = preload("res://content/rooms/castle/decals/sleeping_cat.tscn")
const HAND: PackedScene = preload("res://content/rooms/castle/decals/reaching_hand.tscn")

const FRAME: float = 1.0 / 60.0
const PICTURE: Rect2 = Rect2(0, 0, 640, 360)
const AWAY: Rect2 = Rect2(9000, 9000, 640, 360)

var audio: AudioScript
var noises: NoisesScript
var _asked: Array[StringName] = []


func before_each() -> void:
	super.before_each()
	var book := own(SoundBook.new()) as SoundBook
	book.know([&"a", &"b", &"amb_castle_tick"])
	audio = own(AudioScript.new()) as AudioScript
	audio.registry = book
	root.add_child(audio)
	noises = NoisesScript.new()
	noises.audio = audio
	_asked.clear()


func _layout(scene: PackedScene) -> Node2D:
	var layout := Node2D.new()
	var decor := Node2D.new()
	decor.name = "Decor"
	var thing := scene.instantiate() as Node2D
	thing.position = Vector2(200, 100)
	decor.add_child(thing)
	layout.add_child(decor)
	root.add_child(own(layout))
	return layout


func _wait(seconds: float) -> void:
	audio.voices.step(seconds)
	noises.step(seconds, PICTURE)


func test_few_at_a_time_and_none_over_the_worlds_own() -> void:
	check(noises.say(&"a", Vector2.ZERO), "all is quiet: heard")
	check(not noises.say(&"b", Vector2.ZERO), "another at once: not")
	_wait(NoisesScript.GAP + 0.01)
	check(noises.say(&"b", Vector2.ZERO), "a while after: heard")
	_wait(1.0)
	audio.play(&"a", Vector2.ZERO)
	check(not noises.say(&"b", Vector2.ZERO), "a cast, a warning just began: none over it")
	_wait(NoisesScript.QUIET + 0.01)
	check(noises.say(&"b", Vector2.ZERO), "and heard again after it")
	check_equal(audio.voices.started, 1, "none of them took a voice of the world's")
	_wait(1.0)
	noises.hushed = true
	check(not noises.say(&"a", Vector2.ZERO), "hushed: none")


func test_a_fight_makes_them_lower() -> void:
	noises.say(&"a", Vector2.ZERO)
	var calm: float = PlacedVoice.level_of(audio.ambience.accent_voice())
	_wait(1.0)
	noises.fighting = true
	noises.say(&"a", Vector2.ZERO)
	check(absf(PlacedVoice.level_of(audio.ambience.accent_voice()) - calm - NoisesScript.FIGHT_LOWER) < 0.01, "lower in a fight")


func test_an_animation_sounds_at_its_seconds() -> void:
	var layout: Node2D = _layout(CLOCK)
	check_equal(noises.lay(layout), 1, "the clock's pendulum")
	check_equal(noises.lay(layout), 0, "known already")
	check_equal(noises.lay(null), 0, "no layout, none")
	var plays := layout.get_node(^"Decor/SleepyClock/Swings") as AnimationPlayer
	plays.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	plays.play(&"swings")
	for i in int(plays.current_animation_length / FRAME) + 2:
		plays.advance(FRAME)
		_wait(FRAME)
	check_equal(noises.said, 2, "a tick each way in one swing")
	for i in 200:
		plays.advance(FRAME)
		audio.voices.step(FRAME)
		noises.step(FRAME, AWAY)
	check_equal(noises.said, 2, "out of the picture: none")
	layout.free()
	noises.step(FRAME, PICTURE)
	check_equal(noises.lay(null), 0, "gone with its room, and nothing breaks")


func test_the_seconds_passed_over_the_loops_end() -> void:
	check(NoisesScript._passed(1.0, 1.2, 1.1) and not NoisesScript._passed(1.0, 1.2, 1.3), "between the two")
	check(NoisesScript._passed(2.9, 0.1, 0.05) and NoisesScript._passed(2.9, 0.1, 2.95), "over the end, on both sides of it")
	check(not NoisesScript._passed(2.9, 0.1, 1.0), "and not what lies between")


func _ask(id: StringName, _at: Vector2) -> bool:
	_asked.append(id)
	return true


func test_the_cat_purrs_and_grumbles() -> void:
	var creatures := CreaturesScript.new()
	creatures.say = _ask
	creatures.lay(_layout(CAT))
	var cat: CatScript = creatures.movers()[0] as CatScript
	for i in int(CatScript.BREATH * CatScript.PURRS_EVERY * 2.0 / FRAME) + 10:
		cat.step(FRAME, 0.0)
	check_equal(_asked, [CatScript.PURR, CatScript.PURR] as Array[StringName], "with every third breath")
	_asked.clear()
	for i in 120:
		cat.step(FRAME, 1.0)
	check_equal(_asked, [CatScript.GRUMBLE] as Array[StringName], "a noise: it says so once")


## Regression: it asked in the very frame of the blast, whose own sound had just begun, so it was never heard.
func test_the_cat_grumbles_after_the_blast_it_heard() -> void:
	audio.registry.know([CatScript.GRUMBLE])
	var creatures := CreaturesScript.new()
	creatures.say = noises.say
	creatures.lay(_layout(CAT))
	audio.play(&"a", Vector2.ZERO)
	for i in 20:
		creatures.movers()[0].step(FRAME, 1.0)
		_wait(FRAME)
	check_equal(noises.said, 0, "not over the blast")
	for i in 30:
		if i == 0:
			audio.play(&"b", Vector2.ZERO)
		creatures.movers()[0].step(FRAME, 0.0)
		_wait(FRAME)
	check_equal(noises.last, CatScript.GRUMBLE, "as soon as it is quiet enough")
	check_equal(noises.said, 1, "once")


## Regression: the accents' voices were taken in turn, so a clock's ticks cut the storm's thunder short.
func test_none_cuts_an_accent_short() -> void:
	audio.ambience.audible = true
	var thunder: AudioStreamPlayer2D = audio.ambience.players()[audio.play_accent(&"a", Vector2.ZERO, 0.0, 1.0) + 2 * Ambience.LAYERS_MOST] as AudioStreamPlayer2D
	check(thunder == audio.ambience.accent_voice() and thunder.playing, "it rolls")
	for i in 3:
		check(audio.ambience.has_free_voice(), "a voice is silent")
		_wait(1.0)
		check(noises.say(&"b", Vector2.ZERO), "heard beside it")
		check(audio.ambience.accent_voice() != thunder, "on another voice")
	_wait(1.0)
	check(not noises.say(&"b", Vector2.ZERO), "none is silent: not heard")
	audio.play_accent(&"b", Vector2.ZERO, 0.0, 1.0)
	check(audio.ambience.accent_voice() == thunder, "only the bed's own takes one then, the first that began")


func test_the_hand_pats_and_finds_the_spoon() -> void:
	var creatures := CreaturesScript.new()
	creatures.say = _ask
	creatures.lay(_layout(HAND))
	var hand: HandScript = creatures.movers()[0] as HandScript
	hand.set_off()
	while hand.stop >= 0:
		hand.step(FRAME, 0.0)
	check_equal(_asked.count(HandScript.PATS_SOUND), HandScript.STOPS.size() - 1, "a pat wherever it stays")
	check_equal(_asked.count(HandScript.SPOON_SOUND), 1, "and the spoon, once")
	check_equal(_asked.find(HandScript.SPOON_SOUND), HandScript.FINDS, "as it is pushed")
