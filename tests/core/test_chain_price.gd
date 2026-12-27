extends "res://tests/support/suite.gd"
## What a long chain costs (`ChainPrice`): the first 64 spells a cast's triggers let go are in its cards' price, each
## more costs 0.1 mana, on every staff alike, and the builder is told how many and how much.
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const FAVOURITE := preload("res://content/wizard/staffs/favourite_staff/favourite_staff.tres")
const CURL := preload("res://content/wizard/staffs/curl/curl.tres")

var _registry: RegistryScript
var _spells: SpellsScript


func before_each() -> void:
	_registry = RegistryScript.new()
	_registry.scan()
	_spells = SpellsScript.new()
	_spells.registry = _registry


func after_each() -> void:
	_spells.free()
	_registry.free()


func _cast(text: String, staff: StaffBase = FAVOURITE) -> CompiledCast:
	var cards: Array[StringName] = []
	for id: String in text.split(" "):
		cards.append(StringName(id))
	return _spells.compile_staff(cards, staff, 1.0, 20).casts[0]


## The mana of `cast`'s cards alone.
static func _cards_mana(cast: CompiledCast) -> float:
	return cast.mana - cast.chain_mana


func test_the_price() -> void:
	check_equal(ChainPrice.mana_for(0), 0.0, "no chain")
	check_equal(ChainPrice.mana_for(64), 0.0, "sixty-four are in the price")
	check(is_equal_approx(ChainPrice.mana_for(65), 0.1) and is_equal_approx(ChainPrice.mana_for(1064), 100.0), "each past them 0.1")


func test_a_chain_counts_each_step_by_how_many_let_it_go() -> void:
	check_equal(_cast("bolt").chain, 0, "no trigger, no chain")
	check_equal(_cast("on_hit bolt bolt").chain, 1, "one shot's one bolt")
	check_equal(_cast("on_hit plus_two bolt bolt").chain, 3, "three shots' one each")
	check_equal(_cast("on_hit plus_two bolt on_hit plus_two bolt plus_two bolt").chain, 3 * 3 + 9 * 3, "nine, and each of them three")
	check_equal(_cast("on_expire wisps bolt").chain, 8, "each wisp of a swarm fires for itself")
	check_equal(_cast("on_cast plus_two nova bolt bolt").chain, 1, "on cast fires once a cast, however many shots")
	var cheap: CompiledCast = _cast("on_hit plus_two bolt bolt")
	check_equal(cheap.chain_mana, 0.0, "a short one costs its cards alone")


func test_a_long_chain_pays_the_same_on_every_staff() -> void:
	var text: String = "on_hit nova bolt on_hit nova bolt nova bolt"
	var one: CompiledCast = _cast(text)
	var other: CompiledCast = _cast(text, CURL)
	check(one.chain > 64, "%d spells" % one.chain)
	check(is_equal_approx(one.chain_mana, (one.chain - 64) * 0.1), "each past sixty-four paid")
	check_equal(_cards_mana(one), _cards_mana(other), "on top of its cards")
	check_equal([one.chain, one.chain_mana], [other.chain, other.chain_mana], "whatever the staff")


func test_the_shots_a_free_chain_sets_off_fit_in_one_step() -> void:
	var cast: CompiledCast = _cast("on_hit nova bolt nova bolt")
	check(cast.chain == 64 and cast.chain_mana == 0.0, "the longest free one: %d" % cast.chain)
	var fired: CompiledSpell = cast.group.spells[0]
	var shots: int = fired.at_once() * _spells._job_launches._shots_of(fired.triggers[0].payload)
	check(shots <= SpellLimits.FIRE_SHOTS_PER_STEP, "its %d shots need no second step" % shots)


func test_no_starter_pays_for_a_chain() -> void:
	for build: StarterBuild in StarterBuild.all_of(_registry):
		for item: StaffItem in build.staffs:
			for cast: CompiledCast in _spells.compile_staff(item.cards, item.staff).casts:
				check_equal(cast.chain_mana, 0.0, "%s: its casts cost their cards" % build.id)


func test_the_builder_is_told_in_plain_words() -> void:
	check_equal(ChainPrice.words(1248, 118.4), "+118 mana: 1,248 spells", "what and why")
	check_equal(ChainPrice.words(12, 0.0), "", "nothing for one that costs nothing")
	check_equal(ChainPrice.too_dear(482.5, 400.0), "Needs 483 mana, holds 400!", "too dear")
	check_equal(ChainPrice.too_dear(400.0, 400.0), "", "a full pool pays for it")
	var cards: Array[StringName] = [&"on_hit", &"nova", &"bolt", &"on_hit", &"nova", &"bolt", &"nova", &"bolt"]
	var cast: Dictionary = _spells.staff_view(cards, FAVOURITE)["casts"][0]
	check(int(cast["chain"]) > 64 and float(cast["chain_mana"]) > 0.0, "its view has both")
