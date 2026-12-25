extends "res://tests/support/suite.gd"
## The spell content validator (core/spells/validator.gd): the real content has no problem,
## and each kind of component and the reaction table has a broken fixture that fails with the
## rule, file, field and fix. Also the registry's `validate_spells()` and its duplicate ids.
const RegistryScript := preload("res://core/registry/registry.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const FIXTURES: String = "res://tests/content/spells/fixtures"
const DUPLICATES: String = "res://tests/content/spells/fixtures_duplicates"
const ICON: Texture2D = preload("res://content/spells/elements/fire/icon.svg")


func _manifest() -> Dictionary:
	return SpellValidator.load_manifest()


func _component(path: String) -> SpellComponent:
	return load(path) as SpellComponent


## The fields of the problems with this rule, in order.
func _fields(problems: Array[Dictionary], rule: String) -> Array[String]:
	var fields: Array[String] = []
	for problem in problems:
		if problem["rule"] == rule:
			fields.append(problem["field"])
	return fields


func _has_rule(problems: Array[Dictionary], rule: String) -> bool:
	return not _fields(problems, rule).is_empty()


func _registry() -> RegistryScript:
	return own(RegistryScript.new()) as RegistryScript


## A component that is fine, with a path whose folder is its id.
func _fine(component: SpellComponent) -> SpellComponent:
	component.id = &"fixture"
	component.display_name = "Fixture"
	component.icon = ICON
	component.take_over_path("res://x/fixture/fixture.tres")
	return component


func _listed() -> Dictionary:
	var listed: Dictionary = {}
	listed[ICON.resource_path.trim_prefix("res://")] = true
	return listed


func test_the_real_spell_content_has_no_problem() -> void:
	var registry := _registry()
	registry.scan()
	for problem in registry.validate_spells():
		check(false, SpellValidator.format(problem))


## Every card the registry finds is in its own folder, named like its id, with an icon of its own
## (the rules the first cards' tests checked kind by kind, now for every card).
func test_every_real_card_is_in_its_own_folder_with_its_own_icon() -> void:
	var registry := _registry()
	registry.scan()
	var icons: Dictionary = {}
	for card: Resource in registry.get_all(&"spells"):
		var component := card as SpellComponent
		if component == null:
			continue
		check_equal(component.resource_path.get_base_dir().get_file(), String(component.id), "%s is in a folder named like it" % component.id)
		if component.icon == null:
			continue
		var path: String = component.icon.resource_path
		check(not icons.has(path), "%s's icon %s is its own (also %s's)" % [component.id, path, icons.get(path, "")])
		icons[path] = component.id


func test_the_real_reaction_table_names_only_real_elements_and_known_statuses() -> void:
	var registry := _registry()
	registry.scan()
	var table := load("res://content/spells/reactions.tres") as ReactionTable
	var elements: Array[StringName] = []
	for id in registry.get_ids(&"spells"):
		if registry.get_resource(&"spells", id) is ElementBase:
			elements.append(id)
	check(elements.size() >= 8, "the elements are found (%d)" % elements.size())
	check_equal(SpellValidator.check_reactions(table, elements).size(), 0, "no reaction problem")


func test_the_known_statuses_are_the_ones_combat_reacts_to() -> void:
	var expected: Array[StringName] = []
	expected.assign(CombatScript.REACTING_STATUSES)
	check_equal(SpellValidator.KNOWN_STATUSES, expected, "the validator and combat list the same statuses")


func test_the_effect_range_covers_every_reaction_effect() -> void:
	var bounds: Vector2 = SpellValidator.REACTION_RANGES["effect"]
	check_equal(int(bounds.y), ReactionRow.Effect.size() - 1, "the last effect is the top of the range")


func test_a_problem_has_a_rule_a_file_a_field_and_a_fix() -> void:
	var carrier_card := _component(FIXTURES + "/carrier/broken_carrier.tres")
	var problems: Array[Dictionary] = SpellValidator.check_component(carrier_card, _manifest())
	check(not problems.is_empty(), "the broken carrier card has problems")
	for problem in problems:
		for part: String in ["rule", "file", "field", "fix"]:
			check(String(problem.get(part, "")) != "", "%s is filled in" % part)
		check_equal(problem["file"], carrier_card.resource_path, "the problem names the file")
	check(SpellValidator.format(problems[0]).contains(carrier_card.resource_path), "the formatted line has the file")


func test_the_broken_carrier_card_fails() -> void:
	var problems := SpellValidator.check_component(_component(FIXTURES + "/carrier/broken_carrier.tres"), _manifest())
	check_equal(_fields(problems, "id-folder"), ["id"] as Array[String], "id differs from the folder")
	check(_fields(problems, "required-field").has("display_name"), "no name")
	check(_fields(problems, "required-field").has("speed"), "a straight carrier card without speed")
	check_equal(_fields(problems, "icon"), ["icon"] as Array[String], "no icon")
	check_equal(_fields(problems, "range"), ["shots"] as Array[String], "too many shots")


func test_the_broken_element_fails() -> void:
	var problems := SpellValidator.check_component(_component(FIXTURES + "/element/broken_element.tres"), _manifest())
	check_equal(_fields(problems, "unknown-status"), ["status_id"] as Array[String], "an unknown status")
	check(_fields(problems, "required-field").has("status_duration"), "a status without duration")
	check(_fields(problems, "range").has("damage_scale"), "damage scale out of range")
	check(_fields(problems, "range").has("complexity"), "complexity out of range")


func test_the_broken_modifier_fails() -> void:
	var problems := SpellValidator.check_component(_component(FIXTURES + "/modifier/broken_modifier.tres"), _manifest())
	check(_fields(problems, "range").has("damage_mult"), "damage_mult out of range")
	check(_fields(problems, "range").has("behaviour_id"), "an unknown behaviour")
	check_equal(_fields(problems, "required-field").filter(func(f: String) -> bool: return f != "display_name"), ["behaviour_strength"] as Array[String], "a behaviour without strength")


func test_the_broken_trigger_fails() -> void:
	var problems := SpellValidator.check_component(_component(FIXTURES + "/trigger/broken_trigger.tres"), _manifest())
	check(_fields(problems, "range").has("event"), "an unknown event")
	check(not _has_rule(problems, "required-field"), "a trigger that is no timer needs no interval")


func test_a_timer_trigger_needs_an_interval() -> void:
	var trigger := _fine(TriggerBase.new()) as TriggerBase
	trigger.event = TriggerBase.Event.TIMER
	trigger.wind_up = 0.0
	check_equal(_fields(SpellValidator.check_component(trigger, _listed()), "required-field"), ["wind_up"] as Array[String], "a timer without a wind-up (its tick)")
	trigger.wind_up = 0.5
	check_equal(SpellValidator.check_component(trigger, _listed()).size(), 0, "a timer with an interval is fine")


func test_a_homing_or_chain_modifier_needs_strength() -> void:
	var modifier := _fine(ModifierBase.new()) as ModifierBase
	modifier.behaviour = ModifierBase.Behaviour.CHAIN
	check_equal(_fields(SpellValidator.check_component(modifier, _listed()), "required-field"), ["behaviour_strength"] as Array[String], "chain without jumps")
	modifier.behaviour_strength = 2.0
	check_equal(SpellValidator.check_component(modifier, _listed()).size(), 0, "chain with jumps is fine")


func test_a_homing_modifier_needs_a_reach() -> void:
	var modifier := _fine(ModifierBase.new()) as ModifierBase
	modifier.behaviour = ModifierBase.Behaviour.HOMING
	modifier.behaviour_strength = 3.0
	check_equal(_fields(SpellValidator.check_component(modifier, _listed()), "required-field"), ["behaviour_reach"] as Array[String], "homing that looks nowhere")
	modifier.behaviour_reach = 160.0
	check_equal(SpellValidator.check_component(modifier, _listed()).size(), 0, "homing with a reach is fine")


func test_the_broken_reaction_table_fails() -> void:
	var table := load(FIXTURES + "/reactions/broken_reactions.tres") as ReactionTable
	var elements: Array[StringName] = [&"fire", &"frost"]
	var problems := SpellValidator.check_reactions(table, elements)
	check_equal(_fields(problems, "reaction-element").size(), 1, "one row names an element that does not exist")
	check_equal(_fields(problems, "unknown-status").size(), 1, "one row names an unknown status")
	check_equal(_fields(problems, "unknown-effect").size(), 1, "one row has an unknown effect")
	check_equal(_fields(problems, "reaction-pair").size(), 1, "burn + frost is listed twice")
	check(_has_rule(problems, "range"), "damage 500 is out of range")
	check(_fields(problems, "required-field").size() >= 3, "a missing reaction id, a name and a radius")
	for problem in problems:
		check_equal(problem["file"], table.resource_path, "the problem names the table")


func test_a_carrier_card_needs_what_its_carrier_uses() -> void:
	var carrier_card := _fine(CarrierCard.new()) as CarrierCard
	carrier_card.carrier = &"atom"
	carrier_card.speed = 100.0
	check_equal(SpellValidator.check_component(carrier_card, _listed()).size(), 0, "a straight carrier card with speed is fine")
	carrier_card.speed = 0.0
	check_equal(_fields(SpellValidator.check_component(carrier_card, _listed()), "required-field"), ["speed"] as Array[String], "straight needs speed")
	carrier_card.carrier = &"beam"
	check_equal(_fields(SpellValidator.check_component(carrier_card, _listed()), "required-field"), ["ray_length"] as Array[String], "a ray needs a length")
	carrier_card.carrier = &"rune"
	check_equal(SpellValidator.check_component(carrier_card, _listed()).size(), 0, "a rune needs nothing more")


func test_a_carrier_card_that_names_no_carrier_is_refused() -> void:
	var carrier_card := _fine(CarrierCard.new()) as CarrierCard
	carrier_card.carrier = &"fissure"
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "unknown-carrier"), "a name no carrier has")
	# The carrier that runs nothing has the id &"", so an empty name once passed as its own.
	carrier_card.carrier = &""
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "unknown-carrier"), "an empty name")
	check(not carrier_card.range_problems().is_empty(), "and its ranges say so too")


func test_a_staff_pose_must_be_known_keys_in_order_and_in_range() -> void:
	var carrier_card := _fine(CarrierCard.new()) as CarrierCard
	carrier_card.carrier = &"rune"
	carrier_card.staff_pose = [{"phase": "wind", "at": 1.0, "lift": 10, "push": -5, "ease": "out", "mood": "angry"}, {"phase": "after", "at": 0.1}] as Array[Dictionary]
	check_equal(SpellValidator.check_component(carrier_card, _listed()).size(), 0, "two keys in order are fine")
	carrier_card.staff_pose = [{"phase": "later", "at": 0.1}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "an unknown phase is reported")
	carrier_card.staff_pose = [{"phase": "after", "at": 0.1}, {"phase": "wind", "at": 1.0}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "a key before the one before it is reported")
	carrier_card.staff_pose = [{"phase": "after", "at": 0.1, "glow": 2.0}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "a glow above 1 is reported")
	carrier_card.staff_pose = [{"phase": "after", "at": 0.1, "wobble": 1.0}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "an unknown channel is reported")
	carrier_card.staff_pose = [{"phase": "after", "at": 0.1, "mood": "sleepy"}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "an unknown mood is reported")
	carrier_card.staff_pose = [{"phase": "wind", "at": 1.0, "land": 1.0}] as Array[Dictionary]
	check(_has_rule(SpellValidator.check_component(carrier_card, _listed()), "pose"), "a rune strikes no point, so it has nowhere to land")
	carrier_card.carrier = &"hammer"
	carrier_card.ray_length = 20.0
	check_equal(SpellValidator.check_component(carrier_card, _listed()).size(), 0, "a slam strikes one: land is fine")


func test_an_icon_missing_from_the_manifest_is_reported() -> void:
	var element := _component("res://content/spells/elements/fire/fire.tres")
	check_equal(SpellValidator.check_component(element, _manifest()).size(), 0, "fire is fine with the real manifest")
	var problems := SpellValidator.check_component(element, {})
	check_equal(_fields(problems, "icon-manifest"), ["icon", "icon_small"] as Array[String], "an empty manifest lists neither icon (ART2: its small one too)")
	check(String(problems[0]["fix"]).contains("assets.json"), "the fix names the assets file")


func test_complexity_above_the_whole_spell_budget_is_reported_once_as_a_range() -> void:
	var element := _fine(ElementBase.new())
	element.complexity = SpellComponent.COMPLEXITY_MAX + 1
	var problems := SpellValidator.check_component(element, _listed())
	check_equal(_fields(problems, "range"), ["complexity"] as Array[String], "one range problem")
	check_equal(problems.size(), 1, "and no second one")


func test_an_assets_file_in_a_content_folder_is_read() -> void:
	var listed: Dictionary = SpellValidator.load_manifest("res://tests/content/spells/no_such_manifest.json", ["res://tests/content/spells/fixtures_assets"] as Array[String])
	check(listed.has("content/spells/carriers/fixture_only/icon.svg"), "an assets.json two folders down is read")
	check(SpellValidator.load_manifest().has("art/vfx/hit_spark.svg"), "the art manifest is still read")


func test_a_missing_manifest_is_empty() -> void:
	check(SpellValidator.load_manifest("res://tests/content/spells/no_such_manifest.json", [] as Array[String]).is_empty(), "empty")


func test_the_registry_warns_once_per_problem() -> void:
	var registry := _registry()
	registry.scan(DUPLICATES, "res://tests/content/spells/no_audio")
	var expected: int = registry.validate_spells().size()
	check(expected > 0, "the duplicate fixture has a problem")
	check_equal(registry.warn_spell_problems(), expected, "one warning per problem")


func test_an_id_used_twice_is_reported() -> void:
	var fire := _component("res://content/spells/elements/fire/fire.tres")
	var components: Array[SpellComponent] = [fire, fire]
	var problems := SpellValidator.check_components(components, _manifest())
	check_equal(_fields(problems, "unique-id"), ["id"] as Array[String], "the second fire is a duplicate")


func test_the_registry_reports_a_duplicate_id_across_kinds() -> void:
	var registry := _registry()
	registry.scan(DUPLICATES, "res://tests/content/spells/no_audio")
	var problems: Array[Dictionary] = registry.validate_spells()
	check_equal(_fields(problems, "unique-id").size(), 1, "one id is used by a carrier card and an element")
	var fix: String = ""
	for problem in problems:
		if problem["rule"] == "unique-id":
			fix = problem["fix"]
	check(fix.contains("twin"), "the fix names the id")


func test_a_scan_without_a_reaction_table_checks_only_the_components() -> void:
	var registry := _registry()
	registry.scan(DUPLICATES, "res://tests/content/spells/no_audio")
	for problem in registry.validate_spells():
		check(not String(problem["file"]).ends_with("reactions.tres"), "no problem from a table that is not there")


func test_non_component_resources_in_spells_are_skipped() -> void:
	var resources: Array[Resource] = [Resource.new(), _component("res://content/spells/elements/fire/fire.tres")]
	check_equal(SpellValidator.check_all(resources, null, _manifest()).size(), 0, "a plain resource is not a component")


func test_a_build_without_the_lists_says_nothing_of_unlisted_icons() -> void:
	var unlisted: Dictionary = {"rule": "icon-manifest", "field": "icon"}
	var other: Dictionary = {"rule": "description", "field": "description"}
	var problems: Array[Dictionary] = [unlisted, other]
	check_equal(SpellValidator.without_lists(problems, true), [unlisted, other] as Array[Dictionary], "with the lists every problem is told")
	check_equal(SpellValidator.without_lists(problems, false), [other] as Array[Dictionary], "a shipped export has no lists to hold an icon to")
