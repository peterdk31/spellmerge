extends "res://tests/support/suite.gd"
## The gardens' foes each have sounds of their own: every cue their staffs and their bodies name sounds.

const RegistryScript := preload("res://core/registry/registry.gd")
const FOES: Array[StringName] = [&"hoe", &"dibber", &"watering_can", &"topiary"]
## The cues their bodies' looks show (`LookCues`), named in their scenes.
const LOOK_CUES: Array[StringName] = [&"hoe_turf", &"topiary_wakes", &"dibber_petals", &"dibber_petals_fire", &"dibber_petals_frost", &"dibber_petals_lightning"]

var reg: RegistryScript


func before_each() -> void:
	reg = RegistryScript.new()
	reg.scan()
	own(reg)


func _sound_of(cue: StringName) -> AudioStream:
	var shown: CueBase = reg.get_resource(&"cues", cue) as CueBase
	check(shown != null and shown.sound != &"", "%s names a sound" % cue)
	return null if shown == null else reg.get_sound(shown.sound)


func test_every_cue_of_theirs_sounds() -> void:
	for id in FOES:
		var foe: EnemyBase = reg.get_resource(&"enemies", id) as EnemyBase
		for entry in foe.staffs:
			check(_sound_of(entry.staff.wind_cue) != null, "%s's wind-up is heard" % id)
			if entry.staff.cast_cue != &"":
				check(_sound_of(entry.staff.cast_cue) != null, "%s's cast is heard" % id)
	for cue in LOOK_CUES:
		check(_sound_of(cue) != null, "%s is heard" % cue)


## The Dibber's and the Can's wind-ups are the plain warning with a sound: they draw what it draws.
func test_the_heard_wind_ups_still_warn() -> void:
	var plain: CueBase = reg.get_resource(&"cues", &"wind") as CueBase
	for cue: StringName in [&"dibber_opens", &"can_tips"]:
		check_equal((reg.get_resource(&"cues", cue) as CueBase).parts, plain.parts, "%s draws the plain warning" % cue)
