extends "res://tests/support/suite.gd"
## The Snuffer's sounds are its own (content/bosses/snuffer/sounds/): each moment it names has a cue, and what those play
## is of its own folder. What winds up is held, so it lasts until its blow and stops with one broken off.
##
## This test is the Snuffer's own: deleting its folder deletes it (decision 28).

const OWN: String = "res://content/bosses/snuffer/sounds/"
const WINDS: Array[StringName] = [&"snuffer_inhales", &"snuffer_smoulders", &"snuffer_rears", &"snuffer_rings", &"snuffer_hood_off", &"snuffer_wakes"]

var registry: Node
var snuffer: EnemyBase
var body: Node


func before_each() -> void:
	registry = root.get_node("Registry")
	snuffer = registry.call("get_resource", &"bosses", &"snuffer") as EnemyBase
	body = own(snuffer.scene.instantiate()) as Node


## Every cue it names: of its staffs, its snuffing, its entrance and its second half, its step and its hood coming home.
func _cues() -> Dictionary[StringName, bool]:
	var cues: Dictionary[StringName, bool] = {}
	var entries: Array[StaffCards] = snuffer.staffs.duplicate()
	for phase in snuffer.phases:
		entries.append_array(phase.staffs)
		cues[phase.look.cue] = true
	for entry in entries:
		cues[entry.staff.wind_cue] = true
		cues[entry.staff.cast_cue] = true
	for profile: AIProfile in snuffer.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.snuffs != null:
				for cue: StringName in [plan.snuffs.lower_cue, plan.snuffs.cover_cue, plan.snuffs.raise_cue]:
					cues[cue] = true
	for stage in snuffer.entrance.stages:
		cues[stage.cue] = true
	cues[(body.get_node("CreatureLook") as CreatureLook).manner.step_cue] = true
	cues[(body.get_node("Sprite").find_child("Hood", true, false) as CapPart).home_cue] = true
	cues.erase(&"")
	return cues


func _sounds_of(id: StringName) -> Array[StringName]:
	var sounds: Array[StringName] = []
	var cue := registry.call("get_resource", &"cues", id) as CueBase
	if cue == null:
		return sounds
	if cue.sound != &"":
		sounds.append(cue.sound)
	for part: Dictionary in cue.parts:
		if part.get("part", &"") == &"held":
			sounds.append(part["sound"])
	return sounds


func test_each_moment_has_a_cue_that_sounds_its_own() -> void:
	var used: Dictionary[StringName, bool] = {snuffer.death_sound: true}
	var cues: Dictionary[StringName, bool] = _cues()
	check(cues.size() >= 13, "%d moments" % cues.size())
	for id in cues:
		check(registry.call("get_resource", &"cues", id) != null, "there is a cue %s" % id)
		check(_sounds_of(id).size() <= 2, "%s says no more than two things" % id)
		for sound in _sounds_of(id):
			used[sound] = true
	for sound in used:
		var stream := registry.call("get_sound", sound) as AudioStream
		check(stream != null and stream.resource_path.begins_with(OWN), "%s is the Snuffer's own" % sound)
	check_equal(used.size(), 11, "every one of them is heard")


## Its death is heard once, as its death's own sound: the cue shown with it says nothing.
func test_its_death_is_heard_once() -> void:
	check(registry.call("get_resource", &"cues", snuffer.death_cue) != null, "it has a cue")
	check(_sounds_of(snuffer.death_cue).is_empty(), "a silent one")


func test_what_winds_up_is_held() -> void:
	for id: StringName in WINDS:
		var cue := registry.call("get_resource", &"cues", id) as CueBase
		check(cue.parts.any(func(part: Dictionary) -> bool: return part.get("part", &"") == &"held"), "%s is held" % id)
