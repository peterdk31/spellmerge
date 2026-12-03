extends "res://tests/support/suite.gd"
## A holder's relics' summary (`RelicEffects`, core/base; run loop RL7c, the owner's ask of 2026-12-03:
## one summary, one channel): worked out once from the relics, each copy counted, it holds what each
## consumer reads (the shaping relics and their key, the wards, the passes, the stat changes) and says
## the corner panel's slots and whether it covers a self-hitting cast.
const RegistryScript := preload("res://core/registry/registry.gd")

var _registry: RegistryScript


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _relic(id: StringName) -> RelicBase:
	return ItemKinds.content(ItemKinds.RELIC, id, _registry) as RelicBase


func test_it_counts_copies_and_keys_what_compiling_reads() -> void:
	var seed: RelicBase = _relic(&"splitting_seed")
	var bell: RelicBase = _relic(&"echoing_bell")
	var ember: RelicBase = _relic(&"ember_ward")
	var effects: RelicEffects = RelicEffects.of([seed, ember, seed, bell] as Array[RelicBase])
	check_equal(effects.shaping, [seed, seed, bell] as Array[RelicBase], "the relics that shape spells, each copy, in order")
	check_equal(effects.key, "splitting_seed,splitting_seed,echoing_bell", "their key: the ids the Caster's caches always keyed on")
	check_equal(effects.wards, RelicBase.bit_of(&"fire"), "the ward")
	check_equal(effects.passes, 0, "no pass")
	check(RelicEffects.of([] as Array[RelicBase]).same_as(null), "none says nothing")


func test_wards_and_passes_count_once_and_fill_the_panels_slots() -> void:
	var mantle: RelicBase = _relic(&"hollow_mantle")
	var braid: RelicBase = _relic(&"kindred_braid")
	var spark: RelicBase = _relic(&"spark_ward")
	var effects: RelicEffects = RelicEffects.of([mantle, mantle, braid, spark, spark] as Array[RelicBase])
	check_equal(effects.passes, RelicBase.PASS_SELF | RelicBase.PASS_TEAM, "both passes, once each")
	check(effects.passes_self() and effects.passes_team(), "read by name")
	check_equal(effects.wards, RelicBase.bit_of(&"lightning"), "the ward once")
	check_equal(effects.sign_bits(), 4 | 8 | 16, "the panel's slots: lightning, then self and team")
	check(effects.shaping.is_empty() and effects.key == "", "nothing to compile with")


func test_it_covers_a_self_hit_by_its_ward_or_a_self_pass() -> void:
	var fire: int = RelicBase.bit_of(&"fire")
	check(RelicEffects.of([_relic(&"ember_ward")] as Array[RelicBase]).covers_self_hits(fire), "Ember Ward covers a fire self-hit")
	check(not RelicEffects.of([_relic(&"rime_ward")] as Array[RelicBase]).covers_self_hits(fire), "Rime Ward does not")
	check(RelicEffects.of([_relic(&"hollow_mantle")] as Array[RelicBase]).covers_self_hits(fire), "the self ward covers any")
	check(not RelicEffects.of([_relic(&"kindred_braid")] as Array[RelicBase]).covers_self_hits(fire), "the team ward none")
	check(not RelicEffects.of([_relic(&"hollow_mantle")] as Array[RelicBase]).covers_self_hits(0), "no self-hit, nothing to cover")


func test_its_stat_changes_are_the_relics_in_order() -> void:
	var up := StatChange.new()
	up.stat = &"start_coins"
	up.how = StatChange.How.ADD
	up.amount = 5.0
	var relic := RelicBase.new()
	relic.id = &"purse"
	relic.stat_changes = [up, null] as Array[StatChange]
	var effects: RelicEffects = RelicEffects.of([relic, relic] as Array[RelicBase])
	check_equal(effects.stat_changes.size(), 2, "each copy's, the empty one left out")
	check_equal(RunStats.whole_of(&"start_coins", [] as Array[StatChange], [relic, relic] as Array[Resource]), roundi(RunStats.value_with(&"start_coins", [] as Array[StatChange], effects)), "read through the summary as through the relics")
	check_equal(RunStats.value_with(&"start_coins", [] as Array[StatChange], null), RunStats.value_of(&"start_coins"), "none: the run's alone")
