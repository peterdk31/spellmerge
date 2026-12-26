extends "res://tests/support/suite.gd"
## Every lodger of the castle's cup (content/lodgers), found by its folder: whole, said in lines a player can read, with a
## trial of its own. What its gift is worth: tests/gameplay/flow/test_cup_lodger.gd.

const RegistryScript := preload("res://core/registry/registry.gd")

var registry: RegistryScript


func before_each() -> void:
	registry = root.get_node("Registry") as RegistryScript


func _all() -> Array[LodgerBase]:
	var found: Array[LodgerBase] = []
	for id: StringName in LodgerBase.ids_of(registry):
		found.append(registry.get_resource(LodgerBase.FOLDER, id) as LodgerBase)
	return found


func test_every_lodger_is_whole() -> void:
	check(_all().size() >= 3, "three of them at least")
	for lodger: LodgerBase in _all():
		check_equal(lodger.problems(), PackedStringArray(), "%s" % lodger.id)
		check_equal(LodgerBase.gift_of(registry, lodger.gift_id()), lodger.gift, "%s's gift is found by its id" % lodger.id)
		for sound: StringName in [lodger.voice, lodger.clink]:
			check(registry.get_resource(&"sounds", sound) != null or ResourceLoader.exists("res://content/lodgers/%s/sounds/%s/%s.tres" % [lodger.id, sound, sound]), "%s: its sound %s" % [lodger.id, sound])


func test_every_lodger_has_a_trial_of_its_own() -> void:
	for lodger: LodgerBase in _all():
		var run := registry.get_resource(&"runs", StringName("%s_trial" % lodger.id)) as RunDefinition
		check(run != null and run.trial and run.lodger == lodger.id, "%s_trial" % lodger.id)


func test_no_two_say_the_same() -> void:
	var said: Dictionary[String, StringName] = {}
	for lodger: LodgerBase in _all():
		for lines: Array[String] in [lodger.greeting, lodger.talk, lodger.giving, lodger.parting, lodger.hint]:
			for line: String in lines:
				check(not said.has(line), "'%s' is said once" % line)
				said[line] = lodger.id
