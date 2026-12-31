extends "res://tests/support/suite.gd"
## The hub's sound through its dark and its awakening in the real hub (hub awakening HA7,
## gameplay/feel/hub_sound.gd, rune_chimes.gd; docs/milestones/hub-awakening.md, "Sound"): the music
## held through the dark and the reveal, starting the frame ring 3's front reaches the coast; the dark's
## bed in place of the hub's until the reveal; the blinks ticking in the dark only; the rings' chimes,
## one a place a pulse, never more than four ringing at once and started apart; and the chime's four
## voices in Audio. A frame is a tick (`Tick.run`) and Feel's step, at 60 a second.

const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const HubSoundScript := preload("res://gameplay/feel/hub_sound.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const RuneChimesScript := preload("res://gameplay/feel/rune_chimes.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const HUB_MUSIC: MusicTrack = preload("res://content/rooms/hub/hub_music.tres")
const HUB_AMBIENCE: Ambience = preload("res://content/rooms/hub/hub_ambience.tres")

const DT: float = 1.0 / 60.0
## Frames after a hit before the next counts (the cooldowns and the hit's stop; test_hub_dark.gd's).
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
## The most frames ring 3's front takes to the coast and the reveal to its end.
const REVEAL_FRAMES: int = 240

var flow: Node
var input: Node
var events: EventBus
var combat: Node
var tick: TickScript
var feel: Node
var dark: HubDarkScript
var sound: HubSoundScript
var audio: AudioScript


func before_each() -> void:
	flow = root.get_node("Flow")
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	feel = root.get_node("Feel")
	audio = feel.get(&"audio") as AudioScript
	dark = feel.call(&"hub_dark") as HubDarkScript
	sound = dark.sound()
	dark.enabled = true
	flow.set(&"world_parent", own(Node.new()) as Node)
	root.add_child(flow.get(&"world_parent") as Node)


func after_each() -> void:
	dark.enabled = false
	flow.call(&"stop_run")
	_frames(1)
	flow.set(&"world_parent", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _start() -> Actor:
	input.add_virtual_device(0)
	events.emit_signal("hub_requested", 0)
	_frames(2)
	for node: Node in flow.call(&"room_props"):
		var prop := node as Actor
		if prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null


func _frames(count: int) -> void:
	for i in count:
		tick.run(DT)
		feel.call(&"step", DT)


func _bolt(keeper: Actor) -> void:
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)


func _bed() -> Ambience:
	return (feel.call(&"ambience") as Object).call(&"ambience") as Ambience


func test_the_hub_music_waits_in_the_dark() -> void:
	check(HUB_MUSIC.held_in_dark, "the hub's music is held in the dark")
	check(HUB_AMBIENCE.dark != null and HUB_AMBIENCE.dark.layers[0].sound == &"amb_hub_dark", "the hub's ambience has the dark's bed")
	check(HUB_AMBIENCE.problems("hub").is_empty(), "and it is fine: %s" % [HUB_AMBIENCE.problems("hub")])


func test_the_music_starts_as_ring_3_reaches_the_coast() -> void:
	var keeper: Actor = _start()
	_frames(30)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "dark as the staffs land")
	check(audio.music.track() == null, "no music in the dark")
	check(_bed() == HUB_AMBIENCE.dark, "the dark's low hum in place of the hub's bed")
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	check(audio.music.track() == null, "none through pulses 1 and 2")
	_bolt(keeper)
	var came_at: float = -1.0
	var early: bool = false
	var bed_back: bool = false
	for i in REVEAL_FRAMES:
		_frames(1)
		if dark.mode == HubDarkScript.Mode.REVEAL and _bed() == HUB_AMBIENCE:
			bed_back = true
		var playing: bool = audio.music.track() == HUB_MUSIC
		if dark.mode == HubDarkScript.Mode.REVEAL and dark.front < HubDarkScript.COAST and playing:
			early = true
		if playing and came_at < 0.0:
			came_at = dark.front if dark.mode == HubDarkScript.Mode.REVEAL else INF
	check(not early, "the music waits while ring 3's front is short of the coast")
	check(came_at >= HubDarkScript.COAST and came_at < HubDarkScript.COAST + 20.0, "it starts the frame the front reaches the coast: %s" % came_at)
	check(bed_back, "the hub's own bed comes back in with the reveal")
	check(audio.music.track() == HUB_MUSIC and not sound.music_held, "and plays on in the light")


func test_a_dark_bed_with_a_dark_of_its_own_is_a_problem() -> void:
	var bed := Ambience.new()
	var layer := AmbienceLayer.new()
	layer.sound = &"amb_hub_dark"
	bed.layers = [layer] as Array[AmbienceLayer]
	bed.dark = bed
	check(not bed.problems("test").is_empty(), "a bed that is its own dark is named, not walked forever")
	bed.dark = null


func test_leaving_the_hub_in_the_dark_lets_the_music_and_the_bed_go() -> void:
	var keeper: Actor = _start()
	_frames(3)
	_bolt(keeper)
	_frames(4)
	check(sound.music_held and sound.bed_dark, "held in the dark")
	events.emit_signal("guide_placed", ActorsScript.NONE, Vector2.ZERO, null)
	_frames(1)
	check(not sound.music_held and not sound.bed_dark, "let go as the hub is left")
	check_equal(sound.chimes.waiting(), 0, "no chime waits on")
	check_equal(sound.chimes.ringing(), 0, "none rings on")
	check(not (feel.call(&"ambience") as Object).call(&"is_dark"), "the room's bed is told lit")


func test_the_first_runes_are_found_in_a_few_milliseconds() -> void:
	var keeper: Actor = _start()
	_frames(3)
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	var origin: Vector2 = keeper.global_position + Vector2(0.0, -20.0)
	# From elsewhere first, so they are looked for again, the mask's picture read afresh.
	sound.find_first_runes(origin + Vector2(64.0, 0.0))
	var from: int = Time.get_ticks_usec()
	sound.find_first_runes(origin)
	var spent: float = float(Time.get_ticks_usec() - from) / 1000.0
	print("HubSound.find_first_runes: %.2f ms" % spent)
	check(spent < 50.0, "a moment, once a hub: %.2f ms" % spent)
	for p in sound.place_count():
		check(sound.first_rune(p).z >= 0.0, "place %d found again" % p)


## The mask is fetched back from the graphics card once, before anything is hit, and never again for the same hub
## (the owner, 2026-12-31: the hub lagged as it was struck awake).
func test_the_runes_are_found_before_the_first_hit_and_kept() -> void:
	var keeper: Actor = _start()
	_frames(2)
	for p in sound.place_count():
		check(sound.first_rune(p).z >= 0.0, "place %d's rune is found as the guide stands" % p)
	var origin: Vector2 = sound._found_from
	check((dark.field().get(&"_mask_bytes") as PackedByteArray).is_empty(), "the mask's picture is let go")
	# A rune found again would overwrite this.
	sound._reach[0] = -5.0
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	check_equal(sound._found_from, origin, "the ring goes out from where they were looked for")
	check_equal(sound._reach[0], -5.0, "nothing is looked for as the ring goes out")
	events.emit_signal("guide_placed", ActorsScript.NONE, Vector2.ZERO, null)
	_frames(1)
	events.emit_signal("guide_placed", keeper.id, Vector2.ZERO, null)
	_frames(2)
	check_equal(sound._reach[0], -5.0, "nor at the next landing in the same hub")
	# A landing's first frame may have no room yet, only the box a new projectile manager starts with: the floor
	# would lie elsewhere (seen in the web build).
	var field: Object = dark.field()
	var fresh := ProjectilesScript.new()
	field.call(&"fit_room", fresh._bounds)
	fresh.free()
	sound.find_first_runes(origin)
	check_equal(sound._reach[0], -5.0, "nor on a floor not yet laid")
	check(not bool(field.call(&"is_fitted")), "which the field knows")
	field.call(&"fit_room", dark._bounds)
	sound.find_first_runes(origin)
	check_equal(sound._reach[0], -5.0, "nor once it is laid as it was")


func test_the_music_plays_at_once_with_the_dark_off() -> void:
	dark.enabled = false
	_start()
	_frames(3)
	check(audio.music.track() == HUB_MUSIC, "under automation the hub's music plays as ever")
	check(_bed() == HUB_AMBIENCE, "and its own bed")


func test_a_restore_after_the_reveal_plays_the_music_at_once() -> void:
	_start()
	_frames(3)
	events.emit_signal("awakening_level", 3)
	events.emit_signal("hub_dark_shown", false)
	_frames(2)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "told lit")
	check(audio.music.track() == HUB_MUSIC, "the music at once, no reveal waited for")


## The frames with the wizard's face stepped too (a look steps with the drawn frame, which a
## headless test has none of).
func _frames_with_face(count: int, face: Face) -> void:
	for i in count:
		face.step(DT)
		_frames(1)


func test_blinks_tick_in_the_dark_only() -> void:
	_start()
	var face: Face = (flow.call(&"get_wizard", 0) as Actor).face()
	var played: Array[float] = []
	var keep: Callable = sound.play
	sound.play = func(id: StringName, _at: Vector2, _volume: float, pitch: float) -> int:
		if id == HubSoundScript.BLINK_SOUND:
			played.append(pitch)
		return -1
	_frames_with_face(360, face)
	# The wizard blinks every few seconds and the Runekeeper every 1.7 s.
	check(played.count(HubSoundScript.GUIDE_PITCH) >= 3, "the Runekeeper's blinks tick, low: %s" % [played])
	check(played.count(HubSoundScript.SEAT_PITCH[0]) >= 1, "the first seat's blinks tick at its pitch: %s" % [played])
	dark.enabled = false
	_frames_with_face(2, face)
	played.clear()
	_frames_with_face(360, face)
	sound.play = keep
	check(played.is_empty(), "none with the hub lit: %s" % [played])


func test_the_rings_chime_each_place_once_a_pulse_four_at_most_at_once() -> void:
	var keeper: Actor = _start()
	_frames(3)
	var started: int = sound.chimes.started
	var most: int = 0
	_bolt(keeper)
	for i in AFTER_PULSE_1:
		_frames(1)
		most = maxi(most, sound.chimes.ringing())
	var after_1: int = sound.chimes.started - started
	check(after_1 >= 1 and after_1 < sound.place_count(), "ring 1 chimes the places near the landing: %d" % after_1)
	_bolt(keeper)
	# Ring 2's chimes all heard or let go before ring 3 (a want waits at most WAIT_MOST).
	_frames(AFTER_PULSE_2 + ceili(RuneChimesScript.WAIT_MOST / DT))
	check_equal(sound.chimes.waiting(), 0, "nothing of ring 2 waits on")
	_bolt(keeper)
	started = sound.chimes.started
	var dropped: int = sound.chimes.dropped
	var last_start: int = -100
	var apart: bool = true
	var was: int = started
	for i in REVEAL_FRAMES:
		_frames(1)
		most = maxi(most, sound.chimes.ringing())
		if sound.chimes.started != was:
			apart = apart and i - last_start >= 2
			last_start = i
			was = sound.chimes.started
	var places: int = 0
	for p in sound.place_count():
		if sound.first_rune(p).z >= 0.0:
			places += 1
			check(sound.first_rune(p).z <= 4.0, "place %d's first rune has a family" % p)
	check_equal(places, sound.place_count(), "every place's runes are found")
	check_equal(sound.chimes.started - started + sound.chimes.dropped - dropped, places, "ring 3 chimes each place once")
	check(most <= RuneChimesScript.VOICES, "never more than four ringing: %d" % most)
	check(apart, "each chime starts apart from the last (a cascade)")
	check_equal(sound.chimes.dropped - dropped, 0, "none of ring 3's let go: each place heard")


func test_the_chimes_cap_four_voices_and_wait_their_turn() -> void:
	var chimes := RuneChimesScript.new()
	var heard: Array[float] = []
	chimes.play = func(id: StringName, _at: Vector2, _volume: float, pitch: float) -> int:
		check_equal(id, RuneChimesScript.SOUND, "the chime's sound")
		heard.append(pitch)
		return 0
	for i in 10:
		# High notes, so a voice is free again (its sound over) before the last wants wait too long.
		chimes.want(Vector2(i, 0.0), 2.0 + 0.1 * float(i))
	check_equal(chimes.waiting(), RuneChimesScript.WAITING_MOST, "at most eight wait")
	check_equal(chimes.dropped, 2, "one more is let go")
	var most: int = 0
	for frame in 30:
		chimes.step(DT)
		most = maxi(most, chimes.ringing())
		check(heard.size() <= frame / 2 + 1, "one start every two frames at most (frame %d: %d)" % [frame, heard.size()])
	check_equal(most, RuneChimesScript.VOICES, "four ring at once, never more")
	check_equal(heard.size(), RuneChimesScript.VOICES, "the fifth waits for a voice")
	check_equal(heard[0], 2.0, "the oldest first, on its own note")
	for frame in 60:
		chimes.step(DT)
	check(chimes.started > RuneChimesScript.VOICES, "a voice freed takes the next waiting: %d" % chimes.started)
	for frame in 60:
		chimes.step(DT)
	check_equal(chimes.waiting(), 0, "the rest let go once they waited too long")
	check_equal(chimes.started + chimes.dropped, 10, "every want started or let go")
	var before: int = chimes.started
	chimes.want(Vector2.ZERO, 1.0)
	chimes.clear()
	chimes.step(DT)
	check_equal(chimes.started, before, "cleared: nothing waits")
	check_equal(chimes.ringing(), 0, "and nothing rings on")


func test_audio_plays_the_chime_on_four_voices() -> void:
	check_equal(AudioScript.MORE_VOICES.get(RuneChimesScript.SOUND, 0), RuneChimesScript.VOICES, "Audio's voices for the chime")
	audio.voices.clear()
	for i in 5:
		audio.play(RuneChimesScript.SOUND)
	check_equal(audio.voices.voices_of(RuneChimesScript.SOUND), RuneChimesScript.VOICES, "four play at once, the fifth on the oldest")
	audio.voices.clear()
	for i in 4:
		audio.play(&"eyes_blink")
	check_equal(audio.voices.voices_of(&"eyes_blink"), AudioScript.PER_SOUND, "any other sound keeps three")
	audio.voices.clear()
