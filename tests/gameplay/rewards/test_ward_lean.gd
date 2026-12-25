extends "res://tests/support/suite.gd"
## The ward lean (run loop RL7b, docs/milestones/run-loop.md, "Relics": "the lean favours the matching
## ward"): a seat whose own casts can hit it with an element (`Spells.caster_wards`, from
## `CastSense.caster_wards`) finds that element's ward weighing `LootLean.WARD_LEAN` times its line in a
## chest's or an altar's relic lines (`LootLean.ward_lean`, `ChestOdds.weight_of`); a measured share
## over many seeds.
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

const FIRE: int = 1
## The seeds the share is measured over.
const SEEDS: int = 600

var _world: WizardFixture = null


func before_each() -> void:
	_world = WizardFixture.new(root)


func after_each() -> void:
	_world.free_all()


func _relics() -> Array[RelicBase]:
	var out: Array[RelicBase] = []
	for found: Resource in _world.registry.get_all(&"relics"):
		if found is RelicBase:
			out.append(found as RelicBase)
	return out


func test_the_lean_names_the_matching_ward_only() -> void:
	var lean: Dictionary[StringName, float] = LootLean.ward_lean(_relics(), FIRE)
	check_equal(lean, {&"ember_ward": LootLean.WARD_LEAN, &"hollow_mantle": LootLean.WARD_LEAN} as Dictionary[StringName, float], "a fire self-hit leans to Ember Ward and the self ward (RL7c) alone")
	check(LootLean.ward_lean(_relics(), 0).is_empty(), "no self-hit, no lean")
	check_equal(LootLean.ward_lean(_relics(), 7).size(), 4, "every element: every ward, and the self ward")
	check(not LootLean.ward_lean(_relics(), 7).has(&"kindred_braid"), "never the team ward: its holder is still hit")


func test_a_self_hitting_fire_staff_leans_its_seat_to_ember_ward() -> void:
	var back: Actor = _world.wizard(0, Vector2.ZERO, [[&"fire", &"return", &"bolt"], [], [], []])
	check_equal(_world.spells.caster_wards(back.id), FIRE, "its returning fire bolt can hit it: fire")
	var plain: Actor = _world.wizard(1, Vector2(100.0, 0.0), [[&"fire", &"bolt"], [], [], []])
	check_equal(_world.spells.caster_wards(plain.id), 0, "a fire bolt flown away cannot")


func test_the_matching_ward_is_found_more_often() -> void:
	var table := RewardTable.new()
	table.id = &"relics"
	for relic: RelicBase in _relics():
		table.entries.append(RewardEntry.make(ItemKinds.RELIC, relic.id, 1, 1.0))
	var leaning := ChestOdds.new()
	leaning.relic_lean = LootLean.ward_lean(_relics(), FIRE)
	var plain_share: float = _share(table, ChestOdds.new())
	var lean_share: float = _share(table, leaning)
	var count: float = float(table.entries.size())
	check(absf(plain_share - 1.0 / count) < 0.06, "evenly without a lean: %.3f" % plain_share)
	# Two lines lean (Ember Ward and the self ward): each WARD_LEAN, the rest 1.
	var leaning_lines: float = float(leaning.relic_lean.size())
	var expected: float = LootLean.WARD_LEAN / (LootLean.WARD_LEAN * leaning_lines + count - leaning_lines)
	check(absf(lean_share - expected) < 0.06, "Ember Ward %.3f of the rolls with the lean, about %.3f" % [lean_share, expected])


## The share of SEEDS one-choice rolls of `table` with `odds` that give Ember Ward.
func _share(table: RewardTable, odds: ChestOdds) -> float:
	var found: int = 0
	for seed_value in SEEDS:
		var offer := RewardOffer.new()
		RewardRoll.fill(offer, table, 1, Sim.seeded(seed_value), 0, 0, null, RewardRoll.PURPOSE, RewardRoll.CARD_PURPOSE, [], odds)
		if offer.size() > 0 and offer.ids[0] == &"ember_ward":
			found += 1
	return float(found) / float(SEEDS)
