extends "res://tests/support/suite.gd"
## The wizard's sounds and music are his own (content/bosses/wizard/sounds/, audio/music/boss_wizard/): each way he winds
## up is heard, a held one until the blow, and so is each stage of his way in and of his end that has a sound.
##
## This test is the wizard's own: deleting its folder deletes it.

const OWN: String = "res://content/bosses/wizard/sounds/"
const WIZARD: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
## Seconds: well over his longest wind-up.
const LONGEST_WIND: float = 4.0


func _cue(id: StringName) -> CueBase:
	return root.get_node("Registry").call("get_resource", &"cues", id) as CueBase


func _check_own(sound: StringName, of: StringName) -> void:
	var stream := root.get_node("Registry").call("get_sound", sound) as AudioStream
	check(stream != null and stream.resource_path.begins_with(OWN), "%s: '%s' is his own" % [of, sound])


func test_every_wind_up_is_heard() -> void:
	var staffs: Array[StaffCards] = WIZARD.staffs.duplicate()
	for phase in WIZARD.phases:
		staffs.append_array(phase.staffs)
	var winds: Array[StringName] = []
	for entry in staffs:
		if winds.has(entry.staff.wind_cue):
			continue
		winds.append(entry.staff.wind_cue)
		var cue: CueBase = _cue(entry.staff.wind_cue)
		check(cue != null, "%s is there" % entry.staff.wind_cue)
		if cue == null:
			continue
		var held: StringName = &""
		for part: Dictionary in cue.parts:
			if part.get("part", &"") == &"held":
				held = part["sound"]
				check(float(part["seconds"]) >= LONGEST_WIND, "%s does not run out before the blow" % cue.id)
		check((held == &"") != (cue.sound == &""), "%s has one sound" % cue.id)
		_check_own(held if held != &"" else cue.sound, cue.id)
	check_equal(winds.size(), 6, "six ways to wind up: %s" % [winds])


func test_every_blow_is_heard_to_land() -> void:
	var body: Node = own(WIZARD.scene.instantiate())
	var heard: int = 0
	for gesture: BodyGesture in (body.get_node("CreatureLook") as CreatureLook).gestures:
		if gesture.strike_cue == &"":
			continue
		heard += 1
		var cue: CueBase = _cue(gesture.strike_cue)
		check(cue != null and cue.sound != &"", "%s is there" % gesture.strike_cue)
		if cue != null:
			_check_own(cue.sound, gesture.strike_cue)
	check_equal(heard, 4, "blade, hammer, scythe and needle")


## The hour strikes as each of his four great patterns begins, and midnight as the last does.
func test_the_hour_strikes_at_each_great_pattern() -> void:
	var struck: Array[StringName] = []
	for phase in WIZARD.phases:
		if phase.look != null and phase.look.cue != &"":
			check(phase.clears_air, "his shots fall silent under it")
			check(phase.look.shatter != null, "and are seen to break")
			if phase.look.shatter != null:
				_check_own(phase.look.shatter.sound, phase.look.cue)
			struck.append(phase.look.cue)
			var cue: CueBase = _cue(phase.look.cue)
			check(cue != null, "%s is there" % phase.look.cue)
			if cue != null:
				_check_own(cue.sound, cue.id)
	check_equal(struck, [&"wizard_tolls", &"wizard_tolls", &"wizard_tolls", &"wizard_midnight"] as Array[StringName], "three hours and midnight")


func test_his_way_in_and_his_end_are_heard() -> void:
	var heard: int = 0
	for passage: GroundPassage in [WIZARD.entrance, WIZARD.burial]:
		for stage in passage.stages:
			if stage.cue == &"":
				continue
			heard += 1
			var cue: CueBase = _cue(stage.cue)
			check(cue != null and cue.sound != &"", "%s is there" % stage.cue)
			if cue != null:
				_check_own(cue.sound, stage.cue)
	check_equal(heard, 8, "three as he comes, five as he goes")


func test_his_music_is_one_piece_in_four_states() -> void:
	var music: MusicTrack = WIZARD.music
	var most: int = 1
	for phase in WIZARD.phases:
		most = maxi(most, phase.intensity)
	check_equal(music.intensities(), most, "a state for each of his intensities")
	var seconds: float = 0.0
	for layer in music.layers:
		var stream := root.get_node("Registry").call("get_sound", layer) as AudioStream
		check(stream != null and layer.begins_with("boss_wizard"), "%s is his own" % layer)
		if stream == null:
			continue
		check(seconds == 0.0 or is_equal_approx(seconds, stream.get_length()), "%s is as long as the others" % layer)
		seconds = stream.get_length()
