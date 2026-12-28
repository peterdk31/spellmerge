extends "res://tests/support/suite.gd"
## The numbers of cast timing (docs/milestones/cast-timing.md, part T4): no card locks its staff
## for long (a big card costs mana instead), the starter staffs share one cooldown, and a held
## beam on a starter staff stays on with no gap.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STARTERS: Array[StaffBase] = [preload("res://content/wizard/staffs/crystal/crystal.tres"), preload("res://content/wizard/staffs/curl/curl.tres"), preload("res://content/wizard/staffs/moon/moon.tres"), preload("res://content/wizard/staffs/star/star.tres")]
## The longest wind-down a card may have: a lockout past it is a mana cost (the retune's rule).
const LONGEST_WIND_DOWN: float = 1.0
const STARTER_COOLDOWN: float = 0.15

var arena: ArenaScript


func before_each() -> void:
	arena = ArenaScript.new(root)


func after_each() -> void:
	arena.free_all()


func _carrier_cards() -> Array[CarrierCard]:
	var out: Array[CarrierCard] = []
	for id: StringName in arena.registry.call("get_ids", &"spells"):
		var card: Resource = arena.registry.call("get_resource", &"spells", id)
		if card is CarrierCard:
			out.append(card as CarrierCard)
	return out


func _carrier_card(id: StringName) -> CarrierCard:
	return arena.registry.call("get_resource", &"spells", id) as CarrierCard


## The cards that rest longer, by the owner's word, and how long at most: a burrow ("a long wait between uses, so it isn't
## too safe", 2026-12-24), and a polymorph (no cooldown on whom it turns, 2026-12-27: its own cost and wait keep it fair).
const LONG_RESTS: Dictionary[StringName, float] = {&"burrow": 5.0, &"polymorph": 5.0}


func test_no_card_locks_its_staff_for_long() -> void:
	for carrier_card in _carrier_cards():
		var longest: float = LONG_RESTS.get(carrier_card.id, LONGEST_WIND_DOWN)
		check(carrier_card.wind_down <= longest, "%s winds down %s s, at most %s: a longer lockout is a mana cost" % [carrier_card.id, carrier_card.wind_down, longest])


func test_the_big_cards_cost_mana_instead() -> void:
	# Each was a lockout of 2 s or more before the retune.
	for id: StringName in [&"dash", &"teleport", &"swap"]:
		check(_carrier_card(id).mana_cost >= 20.0, "%s costs %s mana" % [id, _carrier_card(id).mana_cost])


func test_the_starter_staffs_share_one_cooldown() -> void:
	for staff in STARTERS:
		check(is_equal_approx(staff.cooldown, STARTER_COOLDOWN), "%s cools down %s s" % [staff.id, staff.cooldown])
		check_equal(staff.wind_up, 0.0, "%s adds no wind-up: only enemies telegraph" % staff.id)


func test_a_held_beam_outlives_its_wind_down_and_the_starter_cooldown() -> void:
	var beam: CarrierCard = _carrier_card(&"beam")
	check(beam.lifetime > beam.wind_down + STARTER_COOLDOWN, "a beam lives %s s, past its %s s wind-down and the %s s cooldown, so held fire has no gap" % [beam.lifetime, beam.wind_down, STARTER_COOLDOWN])
