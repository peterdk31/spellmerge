extends "res://tests/support/suite.gd"
## The Rake's sounds and music are its own (content/bosses/rake/sounds/, audio/music/boss_rake/): one for each
## moment it names, none another's. A wind-up's sound is no longer than its shortest wind-up, so the blow is not heard
## through the warning.
##
## This test is the Rake's own: deleting its folder deletes it (decision 28).

const OWN: String = "res://content/bosses/rake/sounds/"

var registry: Node
var rake: EnemyBase


func before_each() -> void:
	registry = root.get_node("Registry")
	rake = registry.call("get_resource", &"bosses", &"rake") as EnemyBase


## The staffs of both its halves.
func _staffs() -> Array[StaffBase]:
	var staffs: Array[StaffBase] = []
	for entry in rake.staffs:
		staffs.append(entry.staff)
	for phase in rake.phases:
		for entry in phase.staffs:
			staffs.append(entry.staff)
	return staffs


## Every cue it names: of its staffs, of lying in wait, of its entrance and its second half.
func _cues() -> Array[StringName]:
	var cues: Array[StringName] = []
	for staff in _staffs():
		cues.append_array([staff.wind_cue, staff.cast_cue])
	for profile: AIProfile in rake.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.lies != null:
				cues.append_array([plan.lies.flat_cue, plan.lies.tread_cue, plan.lies.miss_cue, plan.lies.laugh_cue, plan.lies.up_cue])
	for stage in rake.entrance.stages:
		cues.append(stage.cue)
	for phase in rake.phases:
		cues.append(phase.look.cue)
	return cues


func _own_sound(id: StringName) -> AudioStream:
	var stream := registry.call("get_sound", id) as AudioStream
	check(stream != null and stream.resource_path.begins_with(OWN), "%s is the Rake's own" % id)
	return stream


func test_each_moment_has_a_sound_of_its_own() -> void:
	var by_sound: Dictionary[StringName, StringName] = {}
	for cue_id in _cues():
		var cue := registry.call("get_resource", &"cues", cue_id) as CueBase
		check(cue != null and cue.sound != &"", "%s is heard" % cue_id)
		if cue == null:
			continue
		_own_sound(cue.sound)
		check_equal(by_sound.get_or_add(cue.sound, cue_id), cue_id, "%s is one moment's" % cue.sound)
	_own_sound(rake.death_sound)
	check_equal(by_sound.size(), 13, "thirteen moments: %s" % [by_sound.keys()])


func test_a_warning_is_over_as_its_blow_comes() -> void:
	for staff in _staffs():
		var cue := registry.call("get_resource", &"cues", staff.wind_cue) as CueBase
		var variants := registry.call("get_sound", cue.sound) as AudioStreamRandomizer
		check(variants != null and variants.streams_count > 0, "%s has its variants" % cue.sound)
		for n in 0 if variants == null else variants.streams_count:
			var seconds: float = variants.get_stream(n).get_length()
			check(seconds <= staff.wind_up + 0.05, "%s, %s %d: %.2f s of %.2f" % [staff.display_name, cue.sound, n, seconds, staff.wind_up])


func test_its_music_is_its_own() -> void:
	check_equal(rake.music.layers, [&"boss_rake", &"boss_rake_torn"] as Array[StringName], "two layers, the second from half its health")
	for layer in rake.music.layers:
		check(registry.call("get_sound", layer) != null, "%s has its file" % layer)
