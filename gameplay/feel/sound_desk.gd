extends Node
## The developer menu's Sounds (docs/milestones/sound.md, section 7): every sound the game names, listed for the menu and
## played as the game plays it, through its own Audio, in the build the player has (the sound room, `tests/sound_room/`,
## is in no release). Feel makes it the first time the menu asks (`Events.sounds_requested`), and nothing of it is loaded before.
##
## **The list** (`rows`, sent as `sounds_listed`): the ids of `SoundNames` that have a file, each under a section: first
## NEW, what came with the last piece of work (`NEW_SOUNDS`, and `MENDED`, made anew), then all of them by how they are played.
##
## **Playing** (`sound_try_requested`): music, a room's bed and a held sound go on until asked for again, one at a time; a
## one-shot, an accent or a menu's sound is heard over it. From the first one on, the game's own music and bed are silent,
## until the last seat with the menu's Sounds open has left them (an empty id). There is one desk for every seat. View only: nothing in the game hears it.

const VIEW_ONLY: bool = true

const AudioScript := preload("res://core/audio/audio.gd")
const EventsScript := preload("res://core/events/events.gd")
const BodySoundsScript := preload("res://gameplay/feel/body_sounds.gd")
const RoomAmbienceScript := preload("res://gameplay/feel/room_ambience.gd")
const HallCandlesScript := preload("res://gameplay/feel/hall_candles.gd")
const SoundNames := preload("res://gameplay/feel/sound_names.gd")

## The sections, in the list's order.
const NEW: StringName = &"new_sounds"
const SECTION_OF: Dictionary[SoundNames.Kind, StringName] = {
	SoundNames.Kind.MUSIC: &"music", SoundNames.Kind.BED: &"rooms", SoundNames.Kind.ACCENT: &"rooms",
	SoundNames.Kind.ONE_SHOT: &"effects", SoundNames.Kind.HELD: &"held", SoundNames.Kind.UI: &"menus",
}
const NEW_TAG: String = "NEW"
const MENDED_TAG: String = "MENDED"

## What is new, in the order to listen to it, and what was there and was made anew: replaced with each round of sounds
## (now: the wizard's castle, CS10).
const NEW_SOUNDS: Array[StringName] = [
	&"castle_rooms_dark", &"castle_rooms", &"castle_rooms_fight",
	&"boss_snuffer", &"boss_snuffer_round", &"boss_snuffer_late", &"boss_duo", &"boss_duo_last",
	&"amb_castle_hush", &"amb_castle_step", &"amb_castle_overhead", &"amb_castle_settles", &"amb_castle_chimes", &"amb_castle_fingers",
	&"amb_castle_spoon", &"amb_castle_purr", &"amb_castle_mrr", &"amb_castle_tick", &"amb_castle_wax", &"amb_castle_drop",
	&"amb_castle_letter", &"amb_castle_pot", &"amb_castle_slipper", &"amb_castle_gale", &"amb_castle_flap",
	&"candle_lights", &"candle_out", &"flap_opens",
]
const MENDED: Array[StringName] = [
	&"candelabra_draws", &"duster_whirls", &"duster_puffs", &"latchkey_runs", &"latchkey_tugs", &"knocker_hums",
	&"snuffer_ding", &"snuffer_hood_home", &"snuffer_hood_off", &"snuffer_scrape", &"snuffer_slams", &"snuffer_bends",
	&"crutch_heave", &"crutch_stamp", &"crutch_takes", &"crutch_shifts",
	&"ending_lands", &"ending_shadow", &"ending_lifts", &"ending_takes", &"ending_clatters", &"ending_leaps", &"ending_oops", &"ending_huh",
]

## Feel's, set before it is added.
var audio: AudioScript = null
var registry: Node = null
var events: EventsScript = null
var body_sounds: BodySoundsScript = null
var ambience: RoomAmbienceScript = null
var candles: HallCandlesScript = null
## The ids Feel names itself (`SoundNames.feel_names`), and where this machine looks (`func() -> Vector2`; INF: nowhere).
var feel_names: Array = []
var focus: Callable = Callable()

## The sound that goes on (empty: none), and whether the game's own music and bed wait.
var trying: StringName = &""
var has_music: bool = false

var _names: SoundNames = null
var _rows: Array[Dictionary] = []
var _held: int = 0
## Where a held sound is heard from: the middle of what this machine shows, as it moves.
var _ear: Node2D = Node2D.new()
## The seats that have the menu's Sounds open.
var _seats: Dictionary[int, bool] = {}
var _share: float = 1.0


func _ready() -> void:
	_ear.name = "Ear"
	add_child(_ear)
	set_process(false)
	ViewLater.hear(events.sound_try_requested, try_sound)
	ViewLater.hear(events.sound_light_requested, light)


## Leaving with Feel: the game has its own again.
func _exit_tree() -> void:
	let_go()


## Only while a sound is held: it is heard from the middle of the picture, and one stopped by the game (a new world lets go
## of every held sound) goes on no more.
func _process(_delta: float) -> void:
	if not audio.is_held(_held):
		_go_on(&"")
		return
	_ear.global_position = _middle()


func _middle() -> Vector2:
	var at: Vector2 = Vector2(focus.call()) if focus.is_valid() else Vector2.INF
	return at if at.is_finite() else Vector2.ZERO


## `player` opened them: sends the list, made the first time with the menus' own sounds `ui`.
func list(player: int, ui: Array[StringName]) -> void:
	_seats[player] = true
	events.sounds_listed.emit(rows(ui))


## Every sound to listen to: `id`, `section`, `tag`.
func rows(ui: Array[StringName]) -> Array[Dictionary]:
	if _names != null:
		return _rows
	_names = SoundNames.new()
	_names.read(registry, feel_names, ui)
	for id in NEW_SOUNDS:
		_rows.append({"id": id, "section": NEW, "tag": NEW_TAG})
	for id in MENDED:
		_rows.append({"id": id, "section": NEW, "tag": MENDED_TAG})
	for id in _names.ids():
		if registry.call(&"sound_path", id) != "":
			_rows.append({"id": id, "section": SECTION_OF[_names.kinds[id]], "tag": tag_of(id)})
	return _rows


static func tag_of(id: StringName) -> String:
	return NEW_TAG if NEW_SOUNDS.has(id) else (MENDED_TAG if MENDED.has(id) else "")


## Plays `id` (`sound_try_requested`), or stops it when it goes on; an empty id: `player` left, and the last one lets go.
func try_sound(player: int, id: StringName) -> void:
	if id == &"":
		_seats.erase(player)
		if _seats.is_empty():
			let_go()
		return
	if _names == null or not _names.kinds.has(id):
		return
	if not has_music:
		has_music = true
		candles.tried = _share
		body_sounds.try_music(true)
		ambience.try_bed(true)
	match _names.kinds[id]:
		SoundNames.Kind.ONE_SHOT:
			audio.play(id)
		SoundNames.Kind.UI:
			audio.play_ui(id)
		SoundNames.Kind.ACCENT:
			audio.play_accent(id, _middle(), SoundNames.accent_volume(_names.bed_of(id), id), 1.0)
		_:
			_go_on(&"" if id == trying else id)


## With `share` of a hall's candles lit (`sound_light_requested`).
func light(share: float) -> void:
	_share = clampf(share, 0.0, 1.0)
	if has_music:
		candles.tried = _share


## Everything tried stops, and the game has its own music and bed again.
func let_go() -> void:
	if not has_music:
		return
	_go_on(&"")
	has_music = false
	candles.tried = -1.0
	body_sounds.try_music(false)
	ambience.try_bed(false)


## `id` is what goes on (empty: nothing), in place of what did.
func _go_on(id: StringName) -> void:
	if _held != 0:
		audio.release(_held)
		_held = 0
	var track: MusicTrack = null
	var intensity: int = 1
	var bed: Ambience = null
	if id != &"":
		match _names.kinds[id]:
			SoundNames.Kind.MUSIC:
				track = _track_of(id)
				intensity = track.first_heard(track.layers.find(id)) if track != null else 1
			SoundNames.Kind.BED:
				bed = _names.bed_of(id)
			SoundNames.Kind.HELD:
				_ear.global_position = _middle()
				_held = audio.hold(id, _ear, _middle(), INF)
	body_sounds.try_music(true, track, intensity)
	ambience.try_bed(true, bed)
	trying = id
	set_process(_held != 0)
	events.sound_tried.emit(id)


## The track a layer is of (one named by Feel alone, as the credits', plays by itself).
func _track_of(layer: StringName) -> MusicTrack:
	for track in _names.tracks:
		if track.layers.has(layer):
			return track
	var alone := MusicTrack.new()
	alone.layers = [layer]
	return alone
