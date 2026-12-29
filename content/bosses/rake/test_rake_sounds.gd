extends "res://tests/support/suite.gd"
## The Rake's sounds and music are its own (content/bosses/rake/sounds/, audio/music/boss_rake/): one for each
## moment it names, none another's. The sounds of its Smack and its Comb winding up are held, so each lasts until its
## blow, however long its cards make that, and stops with a wind-up broken off.
##
## This test is the Rake's own: deleting its folder deletes it (decision 28).

## The moments its looks tell of: a shot passing over it, and its last joke, blow by blow.
const LOOKS: Array[StringName] = [&"rake_rustles", &"rake_bonks", &"rake_falls", &"rake_pings"]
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
	cues.append_array(LOOKS)
	return cues


func _own_sound(id: StringName) -> AudioStream:
	var stream := registry.call("get_sound", id) as AudioStream
	check(stream != null and stream.resource_path.begins_with(OWN), "%s is the Rake's own" % id)
	return stream


## The sounds the cue `id` plays: its own, and its held parts'.
func _sounds_of(id: StringName) -> Array[StringName]:
	var sounds: Array[StringName] = []
	var cue := registry.call("get_resource", &"cues", id) as CueBase
	if cue != null and cue.sound != &"":
		sounds.append(cue.sound)
	for part: Dictionary in ([] as Array[Dictionary]) if cue == null else cue.parts:
		if part.get("part", &"") == &"held":
			sounds.append(part["sound"])
	return sounds


func test_each_moment_has_a_sound_of_its_own() -> void:
	var by_sound: Dictionary[StringName, StringName] = {rake.death_sound: &"its death"}
	_own_sound(rake.death_sound)
	var cues: Array[StringName] = _cues()
	for cue_id in cues:
		if cue_id == &"":
			# (Its rows, which leave the lawn's sides again and again, sound as their cards do.)
			continue
		var sounds: Array[StringName] = _sounds_of(cue_id)
		check_equal(sounds.size(), 1, "%s has one sound" % cue_id)
		for sound in sounds:
			_own_sound(sound)
			check_equal(by_sound.get_or_add(sound, cue_id), cue_id, "%s is one moment's" % sound)


## Its last blow is heard once, as its death's own sound: the cue shown with it says nothing. Nor does what comes
## many at once.
func test_what_should_be_silent_is() -> void:
	for id: StringName in [rake.death_cue, &"rake_turf", &"rake_petals"]:
		check(registry.call("get_resource", &"cues", id) != null, "there is a cue %s" % id)
		check(_sounds_of(id).is_empty(), "%s is silent" % id)


func test_its_long_warnings_last_until_the_blow() -> void:
	for id: StringName in [&"rake_creaks", &"rake_draws"]:
		var cue := registry.call("get_resource", &"cues", id) as CueBase
		check_equal(cue.sound, &"", "%s has nothing that sounds on past its blow" % id)
		check(cue.parts.any(func(part: Dictionary) -> bool: return part.get("part", &"") == &"held"), "%s is held" % id)


func test_its_music_is_its_own() -> void:
	check_equal(rake.music.layers, [&"boss_rake", &"boss_rake_torn"] as Array[StringName], "two layers, the second from half its health")
	for layer in rake.music.layers:
		check(registry.call("get_sound", layer) != null, "%s has its file" % layer)
