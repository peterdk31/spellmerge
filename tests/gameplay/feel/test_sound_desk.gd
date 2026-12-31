extends "res://tests/support/suite.gd"
## The developer menu's Sounds on the game's own Feel and Audio (gameplay/feel/sound_desk.gd): nothing is made before it is
## asked for, every sound with a file is listed, the new ones first, and what is tried has the music and the bed until it lets go.

const DeskScript := preload("res://gameplay/feel/sound_desk.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const EventsScript := preload("res://core/events/events.gd")

const FRAME: float = 1.0 / 60.0

var _feel: Node
var _audio: AudioScript
var _events: EventsScript
var _rows: Array[Dictionary] = []


func before_each() -> void:
	super.before_each()
	_feel = root.get_node("Feel")
	_audio = root.get_node("Audio") as AudioScript
	_events = EventBus.of(root)
	ViewLater.hear(_events.sounds_listed, _on_listed)


func after_each() -> void:
	_events.sound_try_requested.emit(0, &"")
	ViewLater.unhear(_events.sounds_listed, _on_listed)
	super.after_each()


func _on_listed(rows: Array[Dictionary]) -> void:
	_rows = rows


func _steps(count: int) -> void:
	for i in count:
		_feel.call(&"step", FRAME)


func _open() -> DeskScript:
	_events.sounds_requested.emit(0, UiSounds.all())
	return _feel.get("_sound_desk") as DeskScript


func test_it_is_made_as_it_is_asked_for_and_lists_every_sound() -> void:
	var desk: DeskScript = _open()
	check(desk != null, "made")
	var by_section: Dictionary[StringName, int] = {}
	var all: Dictionary[StringName, bool] = {}
	for row in _rows:
		by_section[row["section"]] = int(by_section.get(row["section"], 0)) + 1
		if row["section"] != DeskScript.NEW:
			all[row["id"]] = true
	check_equal(by_section.size(), 6, "every section has some: %s" % by_section)
	for id: StringName in root.get_node("Registry").call(&"sound_ids"):
		check(all.has(id), "%s is listed" % id)
	for id: StringName in DeskScript.NEW_SOUNDS + DeskScript.MENDED:
		check(all.has(id), "%s, said to be new, is there" % id)
	check_equal(_rows[0]["id"], DeskScript.NEW_SOUNDS[0], "the new ones first")
	_events.sounds_requested.emit(0, UiSounds.all())
	check(_feel.get("_sound_desk") == desk, "made once")


func test_music_plays_in_place_of_the_games_until_let_go() -> void:
	var desk: DeskScript = _open()
	_events.sound_light_requested.emit(0.5)
	_events.sound_try_requested.emit(0, &"castle_rooms")
	_steps(20)
	var track: MusicTrack = _audio.music.track()
	check(track != null and track.layers.has(&"castle_rooms"), "its track plays")
	check_equal(_audio.music.intensity(), 1, "as far as its layer")
	check_equal(_audio.music.light, 0.5, "with half the candles lit")
	check(_audio.ambience.ambience() == null, "with no bed")
	_events.sound_try_requested.emit(0, &"castle_rooms_fight")
	_steps(20)
	check_equal(_audio.music.intensity(), 2, "the fight's")
	_events.sound_try_requested.emit(0, &"castle_rooms_fight")
	_steps(20)
	check(_audio.music.track() == null and desk.trying == &"", "asked for again it stops")
	_events.sound_try_requested.emit(0, &"")
	_steps(20)
	check(not desk.has_music, "let go")
	check_equal(_audio.music.light, 1.0, "the room's own light again")


func test_beds_held_sounds_and_one_shots() -> void:
	var desk: DeskScript = _open()
	_events.sound_try_requested.emit(0, &"amb_castle_hush")
	_steps(20)
	check(_audio.ambience.ambience() != null and _audio.ambience.ambience().layers[0].sound == &"amb_castle_hush", "a bed plays whole")
	_events.sound_try_requested.emit(0, &"snuffer_out")
	check_equal(desk.trying, &"amb_castle_hush", "a one-shot is heard over it")
	_events.sound_try_requested.emit(0, &"broom_burning")
	_steps(2)
	check(desk.trying == &"broom_burning" and _audio.ambience.ambience() == null, "a held sound in its place")
	check(_audio.is_held(int(desk.get("_held"))), "held")
	var handle: int = int(desk.get("_held"))
	_events.sound_try_requested.emit(0, &"")
	check(not _audio.is_held(handle), "and let go")
	_events.sound_try_requested.emit(0, &"no_such_sound")
	check(not desk.has_music, "one there is not: nothing")


func test_two_seats_share_it_until_the_last_one_leaves() -> void:
	var desk: DeskScript = _open()
	_events.sounds_requested.emit(1, UiSounds.all())
	_events.sound_try_requested.emit(0, &"castle_rooms")
	_events.sound_try_requested.emit(1, &"")
	check(desk.has_music and desk.trying == &"castle_rooms", "one leaves: the other's plays on")
	_events.sound_try_requested.emit(0, &"")
	check(not desk.has_music, "the last one: the game's own again")


func test_a_held_sound_the_game_stops_goes_on_no_more() -> void:
	var desk: DeskScript = _open()
	_events.sound_try_requested.emit(0, &"broom_burning")
	desk._process(FRAME)
	check_equal(desk.trying, &"broom_burning", "it goes on")
	_audio.clear_world()
	desk._process(FRAME)
	check_equal(desk.trying, &"", "a new world let go of it, and the menu is told")
	_events.sound_try_requested.emit(0, &"broom_burning")
	check(_audio.is_held(int(desk.get("_held"))), "asked for again it plays at once")


func test_an_accent_and_a_menus_sound_are_heard() -> void:
	_open()
	_events.sound_try_requested.emit(0, &"amb_castle_purr")
	check(_audio.ambience.accent_voice() != null and _audio.ambience.accent_voice().stream == _audio.sound(&"amb_castle_purr"), "an accent, on the bed's accent voices")
	var before: int = _audio.ui.started
	_events.sound_try_requested.emit(0, UiSounds.CHOOSE)
	check_equal(_audio.ui.started, before + 1, "a menu's, on the UI's")


func test_leaving_the_tree_lets_go() -> void:
	var desk: DeskScript = _open()
	_events.sound_try_requested.emit(0, &"castle_rooms")
	_feel.remove_child(desk)
	check(not desk.has_music, "the game has its own again")
	_feel.add_child(desk)
