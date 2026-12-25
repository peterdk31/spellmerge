extends "res://tests/support/suite.gd"
## What the castle gardens sound like (docs/milestones/castle-gardens.md, "Look, light and sound"): the
## place's dance and what a fight adds to it, and its evening under them, on the room there is to hear them in.

const RegistryScript := preload("res://core/registry/registry.gd")
const ROOM: StringName = &"gardens_trial"

var _registry: RegistryScript = null
var _room: RoomBase = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_room = _registry.get_resource(&"rooms", ROOM) as RoomBase


## A calm room plays the dance alone; a fight plays both, which stay in step as they are equally long.
func test_a_fight_adds_to_the_dance() -> void:
	check_equal(_room.music.layers, [&"gardens_rooms", &"gardens_rooms_fight"] as Array[StringName], "the dance, and what a fight adds")
	var heard := PackedByteArray()
	_room.music.audible(1, heard)
	check_equal(heard, PackedByteArray([1, 0]), "a calm room: the dance")
	_room.music.audible(2, heard)
	check_equal(heard, PackedByteArray([1, 1]), "a fight: both")
	var dance: AudioStream = _registry.get_sound(&"gardens_rooms")
	var fight: AudioStream = _registry.get_sound(&"gardens_rooms_fight")
	check(dance != null and fight != null, "both have their files")
	if dance != null and fight != null:
		check(absf(dance.get_length() - fight.get_length()) < 0.001, "equally long: %s, %s s" % [dance.get_length(), fight.get_length()])


## The evening and the flowers' hum all the time; gravel, shears and water now and then.
func test_the_evening_is_the_gardens_own() -> void:
	check(_room.ambience.problems("the gardens").is_empty(), "nothing wrong with it: %s" % _room.ambience.problems("the gardens"))
	var ids: Array[StringName] = []
	for layer: AmbienceLayer in _room.ambience.layers:
		ids.append(layer.sound)
	for accent: AmbienceAccent in _room.ambience.accents:
		ids.append_array(accent.sounds)
	check_equal(ids, [&"amb_gardens_evening", &"amb_gardens_hum", &"amb_gardens_gravel", &"amb_gardens_clip", &"amb_gardens_water"] as Array[StringName], "its sounds")
	for id: StringName in ids:
		check(_registry.get_sound(id) != null, "%s has its file" % id)
