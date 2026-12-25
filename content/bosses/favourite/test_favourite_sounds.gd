extends "res://tests/support/suite.gd"
## The Favourite's sounds and music are its own (content/bosses/favourite/sounds/, audio/music/boss_favourite/). What it
## winds up with is a held part of its cue, which ends as the wind-up does; every other moment has one sound. Its music
## is three states of one piece, and it is held down while it comes undone, so that the wizard's pen is heard.
##
## This test is the Favourite's own: deleting its folder deletes it (decision 28).

const OWN: String = "res://content/bosses/favourite/sounds/"
## Seconds: well over its longest wind-up (1.4), for one a chill draws out.
const LONGEST_WIND: float = 4.0

var registry: Node
var king: EnemyBase


func before_each() -> void:
	registry = root.get_node("Registry")
	king = registry.call("get_resource", &"bosses", &"favourite") as EnemyBase


func _own_sound(id: StringName, of: StringName) -> void:
	var stream := registry.call("get_sound", id) as AudioStream
	check(stream != null and stream.resource_path.begins_with(OWN), "%s: %s is the Favourite's own" % [of, id])


## The cues its staffs wind up with.
func _winds() -> Array[StringName]:
	var winds: Array[StringName] = []
	var staffs: Array[StaffCards] = king.staffs.duplicate()
	for phase in king.phases:
		staffs.append_array(phase.staffs)
	for entry in staffs:
		if not winds.has(entry.staff.wind_cue):
			winds.append(entry.staff.wind_cue)
	return winds


func test_every_moment_of_it_sounds_and_its_warnings_end_with_the_wind_up() -> void:
	var winds: Array[StringName] = _winds()
	check_equal(winds.size(), 8, "eight ways to wind up: %s" % [winds])
	var others: int = 0
	for resource: Resource in registry.call("get_all", &"cues"):
		var cue := resource as CueBase
		if not str(cue.id).begins_with("king_"):
			continue
		var held: int = 0
		for part: Dictionary in cue.parts:
			if part.get("part", &"") != &"held":
				continue
			held += 1
			_own_sound(part["sound"], cue.id)
			check(float(part["seconds"]) >= LONGEST_WIND, "%s does not run out before the blow" % cue.id)
		if winds.has(cue.id):
			check(cue.sound == &"" and held == 1, "%s is held, and nothing of it sounds on past the blow" % cue.id)
			continue
		others += 1
		check(cue.sound != &"" and held == 0, "%s has one sound" % cue.id)
		_own_sound(cue.sound, cue.id)
	check_equal(others, 11, "and eleven other moments")


func test_its_music_plays_its_tune_then_yours_then_its_own_undressed() -> void:
	var music: MusicTrack = king.music
	check_equal(music.intensities(), king.phases.size() + 1, "an intensity for each of its phases")
	var heard := PackedByteArray()
	for row: Array in [[1, [1, 1, 0, 0]], [2, [1, 0, 1, 0]], [3, [0, 0, 0, 1]]]:
		music.audible(row[0], heard)
		check_equal(heard, PackedByteArray(row[1] as Array), "in phase %d" % row[0])
	var seconds: float = 0.0
	for layer in music.layers:
		var stream := registry.call("get_sound", layer) as AudioStream
		check(stream != null, "%s has its file" % layer)
		if stream != null:
			check(seconds == 0.0 or absf(stream.get_length() - seconds) < 0.001, "%s goes round with the others" % layer)
			seconds = stream.get_length()


## The music is down from the moment it strains until the fight goes on: rain, and a pen.
func test_the_music_is_held_down_while_it_comes_undone() -> void:
	var change: float = king.phases.back().transition
	var body: Node = own(king.scene.instantiate())
	# Seconds from the start of its change to when it springs open, and to when its cloak tears.
	var springs_at: float = body.get_node("Sprite/Shaft/Head/Curl").get("opens_after")
	var tears_at: float = body.get_node("Sprite/Shaft/CloakRight").get("after")
	var rows: Array = [[&"king_strains", springs_at], [&"king_undone", tears_at - springs_at], [&"king_cloak_tears", change - tears_at]]
	for row: Array in rows:
		var cue := registry.call("get_resource", &"cues", row[0]) as CueBase
		check_equal(cue.duck, -24.0, "%s holds the music down" % row[0])
		var sound := registry.call("get_sound", cue.sound) as AudioStreamRandomizer
		for i in sound.streams_count:
			var lasts: float = sound.get_stream(i).get_length()
			check(lasts >= float(row[1]) - 0.05, "%s %d lasts until what comes next: %.2f s" % [row[0], i, lasts])
			if row == rows.back():
				check(lasts < float(row[1]) + 0.3, "and the music is back as the fight goes on: %.2f s" % lasts)


func test_the_wizard_writes_through_it_all() -> void:
	var study := registry.call("get_resource", &"rooms", &"wizards_room") as RoomBase
	check(study.ambience != null, "the room has its rain and its pen")
	if study.ambience == null:
		return
	var pen: AmbienceAccent = study.ambience.accents[0]
	check_equal(pen.sounds, [&"amb_study_pen"] as Array[StringName], "the pen")
	check(pen.gap_max <= 5.0, "never longer than a breath between two lines")
	check(registry.call("get_sound", &"amb_study_pen") != null and registry.call("get_sound", &"amb_study_rain") != null, "and both have their files")


## Its shimmer comes several times while its eyes are shut, its chime once; the next admiring is heard again.
func test_it_chimes_once_each_time_it_admires_itself() -> void:
	var once: float = root.get_node("Audio").get_script().ONCE_IN.get(&"king_adored", 0.0)
	check(once > 1.0, "the shimmers of one admiring are one chime: %.1f s" % once)
	check(once < 3.0, "and the next admiring chimes again: %.1f s" % once)
