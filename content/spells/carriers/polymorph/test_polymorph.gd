extends "res://tests/support/suite.gd"
## The Polymorph card (content/spells/carriers/polymorph/): a straight shot that turns whoever it hits into a
## slow sheep. What being one is, is tested in `tests/gameplay/actor/test_polymorph.gd`, its looks in
## `tests/gameplay/feel/test_sheep_looks.gd`; here the card's data.
const ComboFiles := preload("res://tests/support/combo_files.gd")

const COMBOS: Array[String] = ["polymorph_flock", "polymorph_sheepdog", "polymorph_cold_wool"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/polymorph/polymorph.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "polymorph.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"polymorph", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check(card.speed > 0.0 and card.lifetime > 0.0, "it flies")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.description.contains("5 seconds"), "it says how long")


func test_its_sheep_is_never_longer_than_said_and_guarded_after() -> void:
	var sheep: PolymorphKind = _card().turns_into
	check(sheep != null, "it turns into something")
	if sheep == null:
		return
	check_equal(sheep.seconds, 5.0, "five seconds, the owner's word")
	check(sheep.elite_seconds > 0.0 and sheep.elite_seconds < sheep.seconds, "an elite for less long")
	check(sheep.guard_seconds >= 3.0, "and nobody is turned again at once")
	check(sheep.warns > 0.0 and sheep.warns < sheep.elite_seconds, "it warns before its end")


func test_the_combos_exist() -> void:
	var ids: Array = ComboFiles.read_all().map(func(combo: Dictionary) -> String: return combo["id"])
	for id: String in COMBOS:
		check(ids.has(id), "the combo %s exists" % id)
