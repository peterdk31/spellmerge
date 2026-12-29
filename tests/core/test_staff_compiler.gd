extends "res://tests/support/suite.gd"
## Tests for the staff compiler (staffs A4): every example of docs/milestones/M2-staffs.md,
## "Reading a staff", as slots in and casts out, plus the numbers of a cast, Pulses, wasted
## cards and the builder view. Cards are built in code behind a stand-in registry.
const SpellsScript := preload("res://core/spells/spells.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")


## A registry stand-in with the same question as the real one.
class FakeRegistry:
	extends Node
	var items: Dictionary = {}

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return items.get(id)


var _spells: Node
var _fake: FakeRegistry
var _staff: StaffBase


func before_each() -> void:
	_fake = own(FakeRegistry.new()) as FakeRegistry
	_spells = own(SpellsScript.new())
	_spells.set("registry", _fake)
	_staff = StaffBase.new()
	_staff.id = &"test"
	_staff.slots = 20
	_staff.cooldown = 0.5
	var bolt: CarrierCard = _carrier_card(&"bolt", 5, 1)
	bolt.wind_down = 0.2
	var halo: CarrierCard = _carrier_card(&"halo", 4, 8)
	halo.spread = 360.0
	halo.wind_down = 0.4
	# The real Pulse card, not a stand-in that could drift from it (owner, 2026-11-12: "Is it not
	# better to test the real cards?").
	_fake.items[&"pulse"] = load("res://content/spells/carriers/pulse/pulse.tres")
	_element(&"fire", &"burn", 1.5)
	_element(&"frost", &"chill", 1.0)
	_modifier(&"split").shot_mult = 3
	var homing: ModifierBase = _modifier(&"homing")
	homing.behaviour = ModifierBase.Behaviour.HOMING
	homing.behaviour_strength = 4.0
	homing.behaviour_reach = 160.0
	var bigger: ModifierBase = _modifier(&"bigger")
	bigger.radius_mult = 2.0
	bigger.damage_mult = 2.0
	_modifier(&"faster").speed_mult = 2.0
	var blast: ModifierBase = _modifier(&"blast")
	blast.behaviour = ModifierBase.Behaviour.BLAST
	blast.behaviour_strength = 24.0
	var shield: ModifierBase = _modifier(&"shield")
	shield.behaviour = ModifierBase.Behaviour.SHIELD
	shield.behaviour_strength = 1.0
	_trigger(&"on_hit", TriggerBase.Event.HIT)
	_trigger(&"on_expire", TriggerBase.Event.EXPIRE)
	_multicast(&"double", 1, MulticastBase.Mode.TOGETHER)
	var burst: MulticastBase = _multicast(&"burst", 0, MulticastBase.Mode.BURST)
	burst.repeats = 3
	burst.repeat_interval = 0.08


func _put(card: SpellComponent, id: StringName) -> void:
	card.id = id
	card.display_name = String(id).capitalize()
	_fake.items[id] = card


func _carrier_card(id: StringName, damage: int, shots: int) -> CarrierCard:
	var carrier_card := CarrierCard.new()
	carrier_card.base_damage = damage
	carrier_card.shots = shots
	carrier_card.speed = 300.0
	carrier_card.mana_cost = 2.0
	_put(carrier_card, id)
	return carrier_card


func _element(id: StringName, status: StringName, scale: float) -> ElementBase:
	var element := ElementBase.new()
	element.status_id = status
	element.status_duration = 2.0
	element.damage_scale = scale
	_put(element, id)
	return element


func _modifier(id: StringName) -> ModifierBase:
	var modifier := ModifierBase.new()
	_put(modifier, id)
	return modifier


func _trigger(id: StringName, event: TriggerBase.Event) -> TriggerBase:
	var trigger := TriggerBase.new()
	trigger.event = event
	_put(trigger, id)
	return trigger


func _multicast(id: StringName, extra: int, mode: MulticastBase.Mode) -> MulticastBase:
	var multicast := MulticastBase.new()
	multicast.extra_draws = extra
	multicast.mode = mode
	_put(multicast, id)
	return multicast


## Compiles a staff from card ids written as one string, slots separated by spaces ("-" is an
## empty slot), as the design writes them with dots.
func _compile(cards: String) -> CompiledStaff:
	var ids: Array[StringName] = []
	for word in cards.split(" ", false):
		ids.append(&"" if word == "-" else StringName(word))
	return _spells.call("compile_staff", ids, _staff) as CompiledStaff


func _carrier_cards(group: CompiledGroup) -> Array[StringName]:
	var out: Array[StringName] = []
	for spell in group.spells:
		out.append(spell.carrier_card_id)
	return out


# --- The examples of "Reading a staff" ----------------------------------------

func test_two_casts_then_recharge() -> void:
	var staff: CompiledStaff = _compile("fire bolt frost halo")
	check_equal(staff.casts.size(), 2, "two casts")
	var first: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal([first.carrier_card_id, first.element_id], [&"bolt", &"fire"], "cast 1 is a fire bolt")
	var second: CompiledSpell = staff.casts[1].group.spells[0]
	check_equal([second.carrier_card_id, second.element_id], [&"halo", &"frost"], "cast 2 is a frost halo")
	check(not staff.casts[0].ends_cycle, "cast 1 does not end the cycle")
	check(staff.casts[1].ends_cycle, "cast 2 ends it")


func test_a_trailing_modifier_wraps_onto_the_first_carrier() -> void:
	var staff: CompiledStaff = _compile("blast bolt blast")
	check_equal(staff.casts.size(), 2, "two casts")
	check_equal(staff.casts[0].group.spells[0].modifier_ids, [&"blast"] as Array[StringName], "cast 1: a bolt with one blast")
	var second: CompiledSpell = staff.casts[1].group.spells[0]
	check_equal(second.carrier_card_id, &"bolt", "cast 2 wraps to the bolt")
	check_equal(second.modifier_ids, [&"blast", &"blast"] as Array[StringName], "cast 2: a bolt with two blasts")
	check(staff.casts[1].wrapped, "cast 2 wrapped")
	check(staff.casts[1].ends_cycle, "a wrapped cast ends the cycle")


func test_a_blast_pulse_explodes_round_the_caster() -> void:
	var staff: CompiledStaff = _compile("blast pulse")
	check_equal(staff.casts.size(), 1, "one cast")
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(spell.carrier, &"pulse", "its Pulse is round the caster")
	check(spell.behaviour(ModifierBase.Behaviour.BLAST) > 0.0, "it blasts")
	check_equal(staff.casts[0].targets[0], 1, "the plan links the blast to the Pulse")
	check(staff.casts[0].ends_cycle, "and the cycle ends")


func test_a_lone_blast_is_wasted() -> void:
	# Props W9a (owner, 2026-11-12): cards with no carrier after them no longer fall back on the caster.
	var staff: CompiledStaff = _compile("blast")
	check(staff.wasted.has(0), "a blast with no carrier is wasted")
	check(staff.casts.is_empty() or staff.casts[0].group.is_empty(), "and casts nothing")


func test_double_with_a_payload_on_the_second_bolt() -> void:
	var staff: CompiledStaff = _compile("double fire bolt on_hit bolt frost halo")
	check_equal(staff.casts.size(), 1, "one cast")
	var group: CompiledGroup = staff.casts[0].group
	check_equal(_carrier_cards(group), [&"bolt", &"bolt"] as Array[StringName], "two bolts together")
	check_equal(group.spells[0].element_id, &"fire", "the first is a fire bolt")
	check(group.spells[0].payload == null, "the first holds nothing")
	check_equal(group.spells[1].element_id, &"", "the second is plain")
	var payload: CompiledGroup = group.spells[1].payload
	check(payload != null, "the second has a payload")
	if payload != null:
		check_equal([payload.spells[0].carrier_card_id, payload.spells[0].element_id], [&"halo", &"frost"], "a frost halo on hit")


func test_a_group_resumes_after_its_payload() -> void:
	var staff: CompiledStaff = _compile("double on_hit bolt halo bolt")
	check_equal(staff.casts.size(), 1, "one cast")
	var group: CompiledGroup = staff.casts[0].group
	check_equal(_carrier_cards(group), [&"bolt", &"bolt"] as Array[StringName], "the last bolt joins the cast")
	check_equal(_carrier_cards(group.spells[0].payload), [&"halo"] as Array[StringName], "the first fires a halo on hit")
	check(group.spells[1].payload == null, "the last bolt holds nothing")
	check(staff.casts[0].ends_cycle, "then recharge")


func test_a_payloads_pulse_is_round_its_origin() -> void:
	var staff: CompiledStaff = _compile("on_hit bolt blast pulse")
	var bolt: CompiledSpell = staff.casts[0].group.spells[0]
	check(bolt.payload != null, "the bolt has a payload")
	if bolt.payload != null:
		check_equal(bolt.payload.spells[0].carrier, &"pulse", "the blast goes off round what the bolt hit (the runtime knows where), not round the caster")
	check_equal(staff.casts[0].targets[2], 3, "the plan links it to the payload's Pulse")
	check(_compile("on_hit bolt blast").wasted.has(2), "with no Pulse the payload's blast is wasted")


func test_a_trigger_with_nothing_after_it_is_wasted() -> void:
	var staff: CompiledStaff = _compile("on_hit bolt")
	check_equal(staff.casts.size(), 1, "one cast")
	check(staff.casts[0].group.spells[0].payload == null, "no payload")
	check(staff.wasted.has(0), "the trigger is wasted: %s" % staff.wasted)
	check(staff.casts[0].ends_cycle, "it wrapped, so the cycle ends")


func test_magnet_on_a_payload_fired_from_a_point_is_wasted() -> void:
	var magnet: ModifierBase = _modifier(&"magnet")
	magnet.behaviour = ModifierBase.Behaviour.MAGNET
	magnet.behaviour_strength = 70.0
	var staff: CompiledStaff = _compile("magnet bolt")
	check(not staff.wasted.has(0), "on a bolt it counts")
	staff = _compile("on_hit bolt magnet")
	check(staff.wasted.has(2), "in a payload from a point it is wasted: %s" % staff.wasted)


func test_a_trigger_in_the_last_slot_wraps_and_is_wasted() -> void:
	var staff: CompiledStaff = _compile("bolt on_hit")
	check_equal(staff.casts.size(), 2, "two casts")
	check_equal(_carrier_cards(staff.casts[1].group), [&"bolt"] as Array[StringName], "cast 2 wraps to the bolt")
	check(staff.casts[1].wrapped, "cast 2 wrapped")
	check(staff.wasted.has(1), "the trigger is wasted")


func test_a_counter_dash_reads_in_slot_order() -> void:
	_carrier_card(&"dash", 1, 1).carrier = &"dash"
	_trigger(&"on_block", TriggerBase.Event.BLOCK)
	var staff: CompiledStaff = _compile("shield on_block dash halo")
	var dash: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(dash.carrier_card_id, &"dash", "a dash")
	check_equal(dash.behaviour(ModifierBase.Behaviour.SHIELD), 1.0, "with one shield")
	check(dash.fires_on(TriggerBase.Event.BLOCK), "that fires on a block")
	check_equal(_carrier_cards(dash.payload), [&"halo"] as Array[StringName], "a halo")


# --- More rules ---------------------------------------------------------------

func test_a_steering_modifier_on_a_pulse_is_wasted() -> void:
	var staff: CompiledStaff = _compile("homing fire pulse")
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(spell.carrier, &"pulse", "fire strikes round the caster")
	check(not spell.modifier_ids.has(&"homing"), "homing does not")
	check(staff.wasted.has(0), "homing is wasted with a reason")


func test_how_far_homing_looks_comes_from_the_card_and_a_beam_s_length() -> void:
	var far: ModifierBase = _modifier(&"far_homing")
	far.behaviour = ModifierBase.Behaviour.HOMING
	far.behaviour_strength = 2.0
	far.behaviour_reach = 240.0
	var beam: CarrierCard = _carrier_card(&"beam", 3, 1)
	beam.carrier = &"beam"
	beam.ray_length = 300.0
	var rune: CarrierCard = _carrier_card(&"rune", 3, 1)
	rune.carrier = &"rune"
	_orbit_cards()
	check_equal((_compile("homing bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 160.0, "a bolt looks as far as its card reaches")
	check_equal((_compile("far_homing bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 240.0, "a card that reaches further looks further, with no change to core")
	check_equal((_compile("homing far_homing bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 240.0, "two cards look as far as the further one")
	check_equal((_compile("homing beam").casts[0].group.spells[0] as CompiledSpell).homing_range, 300.0, "a beam looks at least as far as it is long")
	beam.ray_length = 200.0
	check_equal((_compile("far_homing beam").casts[0].group.spells[0] as CompiledSpell).homing_range, 240.0, "and as far as its card reaches, past its end")
	check_equal((_compile("bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 0.0, "no homing card, no homing")
	check_equal((_compile("homing rune").casts[0].group.spells[0] as CompiledSpell).homing_range, 160.0, "a rune homes as far as its card reaches (it creeps, rules R4i)")
	# Orbit (docs/milestones/carrier-modifiers.md Part 5): a circling bolt has no heading to steer.
	check_equal((_compile("homing orbit bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 0.0, "a circling bolt has nothing to aim")
	check_equal((_compile("orbit homing bolt").casts[0].group.spells[0] as CompiledSpell).homing_range, 0.0, "whichever card comes first")


## The Orbit card as content/spells/modifiers/orbit/ has it, one with a wider circle, and cards that
## stretch life: a factor (slow) and a longer base.
func _orbit_cards() -> void:
	if _fake.items.has(&"orbit"):
		return
	var orbit: ModifierBase = _modifier(&"orbit")
	orbit.behaviour = ModifierBase.Behaviour.ORBIT
	orbit.behaviour_strength = 1.0 / 3.0
	orbit.behaviour_reach = 36.0
	orbit.lifetime_base = 3.0
	var wide: ModifierBase = _modifier(&"wide_orbit")
	wide.behaviour = ModifierBase.Behaviour.ORBIT
	wide.behaviour_strength = 1.0 / 3.0
	wide.behaviour_reach = 60.0
	wide.lifetime_base = 3.0
	_modifier(&"slow").lifetime_mult = 3.0
	_modifier(&"long").lifetime_base = 5.0
	var reach: ModifierBase = _modifier(&"reach")
	reach.reach_mult = 1.6
	var rune: CarrierCard = _carrier_card(&"rune", 3, 1)
	rune.carrier = &"rune"
	rune.lifetime = 8.0
	var portal: CarrierCard = _carrier_card(&"portal", 0, 1)
	portal.carrier = &"portal"
	portal.lifetime = 8.0


func _life(cards: String) -> float:
	return (_compile(cards).casts[0].group.spells[0] as CompiledSpell).lifetime


func test_a_cards_lifetime_base_comes_before_every_factor() -> void:
	# `ModifierBase.lifetime_base` sets the carrier's life before any factor, so the slot order does
	# not matter, and the longest base counts (Orbit: 3 s, whatever it carries).
	_orbit_cards()
	_fake.items[&"bolt"].lifetime = 1.2
	check(is_equal_approx(_life("bolt"), 1.2), "a bolt lives its own 1.2 s")
	check(is_equal_approx(_life("orbit bolt"), 3.0), "with Orbit, 3 s: %s" % _life("orbit bolt"))
	check(is_equal_approx(_life("slow orbit bolt"), 9.0) and is_equal_approx(_life("orbit slow bolt"), 9.0), "a factor acts on the base in either order: %s, %s" % [_life("slow orbit bolt"), _life("orbit slow bolt")])
	check(is_equal_approx(_life("reach orbit bolt"), 4.8) and is_equal_approx(_life("orbit reach bolt"), 4.8), "reach on a flying shot means more life, on the base: %s, %s" % [_life("reach orbit bolt"), _life("orbit reach bolt")])
	check(is_equal_approx(_life("orbit long bolt"), 5.0) and is_equal_approx(_life("long orbit bolt"), 5.0), "the longest base counts, in either order")
	check(is_equal_approx(_life("long slow orbit bolt"), 15.0) and is_equal_approx(_life("slow orbit long bolt"), 15.0), "and the factors act on it")
	check(is_equal_approx(_life("long bolt"), 5.0), "a base works with no Orbit too: it is a general field")
	# A rune circles too (Part 5B): its 8 s become the card's 3 s.
	check(is_equal_approx(_life("orbit rune"), 3.0), "a circling rune lives the card's 3 s: %s" % _life("orbit rune"))
	# A wasted card changes nothing: Orbit does nothing on a portal (a gate, not a row), so it keeps its life.
	var portal: CompiledStaff = _compile("orbit portal")
	check(portal.wasted.has(0), "orbit on a portal is wasted")
	check(is_equal_approx((portal.casts[0].group.spells[0] as CompiledSpell).lifetime, 8.0), "and the portal lives its own 8 s")


func test_the_circle_comes_from_the_orbit_card() -> void:
	_orbit_cards()
	check_equal((_compile("bolt").casts[0].group.spells[0] as CompiledSpell).orbit_radius, 0.0, "no Orbit card, no circle")
	check_equal((_compile("orbit bolt").casts[0].group.spells[0] as CompiledSpell).orbit_radius, 36.0, "the card's reach is the circle's radius")
	check_equal((_compile("orbit wide_orbit bolt").casts[0].group.spells[0] as CompiledSpell).orbit_radius, 60.0, "with two, the larger counts")
	check_equal((_compile("wide_orbit orbit bolt").casts[0].group.spells[0] as CompiledSpell).orbit_radius, 60.0, "in either order")
	check_equal((_compile("reach orbit bolt").casts[0].group.spells[0] as CompiledSpell).orbit_radius, 36.0, "reach does not widen it")
	check(is_equal_approx((_compile("orbit bolt").casts[0].group.spells[0] as CompiledSpell).behaviour(ModifierBase.Behaviour.ORBIT), 1.0 / 3.0), "its drift is the card's strength")


func test_a_shield_means_nothing_at_a_payload_origin() -> void:
	var staff: CompiledStaff = _compile("on_hit bolt shield")
	check(staff.casts[0].group.spells[0].payload == null, "nothing lands there")
	check(staff.wasted.has(2), "the shield is wasted")


func test_several_infusions_ride_one_shot_first_one_first() -> void:
	var spell: CompiledSpell = _compile("fire frost bolt").casts[0].group.spells[0]
	check_equal(spell.element_ids, [&"fire", &"frost"] as Array[StringName], "both elements, in order")
	check_equal(spell.element_id, &"fire", "the first sets the status and the look")
	check_equal(spell.hit.element_ids, [&"fire", &"frost"] as Array[StringName], "the hit carries both")


func test_each_trigger_takes_its_own_payload_in_order() -> void:
	var staff: CompiledStaff = _compile("on_hit on_expire bolt halo fire bolt")
	check_equal(staff.casts.size(), 1, "one cast reads both payloads")
	check(staff.wasted.is_empty(), "nothing is wasted: %s" % staff.wasted)
	var bolt: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 2, "two triggers")
	if bolt.triggers.size() == 2:
		check_equal(bolt.triggers[0].event, TriggerBase.Event.HIT, "the first is on hit")
		check_equal(_carrier_cards(bolt.triggers[0].payload), [&"halo"] as Array[StringName], "and fires the halo")
		check_equal(bolt.triggers[1].event, TriggerBase.Event.EXPIRE, "the second is on expire")
		check_equal(_carrier_cards(bolt.triggers[1].payload), [&"bolt"] as Array[StringName], "and fires the next group, the fire bolt")
		check_equal(bolt.triggers[1].payload.spells[0].element_id, &"fire", "with its fire")
	check_equal(staff.casts[0].targets.get(0, -1), 2, "on hit goes on the bolt")
	check_equal(staff.casts[0].targets.get(1, -1), 2, "on expire goes on the bolt")
	check(staff.casts[0].ends_cycle, "no card is left: recharge")


func test_the_same_trigger_twice_fires_two_payloads() -> void:
	var bolt: CompiledSpell = _compile("on_hit on_hit bolt halo bolt").casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 2, "both count")
	if bolt.triggers.size() == 2:
		check_equal(_carrier_cards(bolt.triggers[0].payload), [&"halo"] as Array[StringName], "a halo on hit")
		check_equal(_carrier_cards(bolt.triggers[1].payload), [&"bolt"] as Array[StringName], "and a bolt on hit")


func test_a_trigger_with_no_cards_left_is_wasted_and_the_others_keep_theirs() -> void:
	var staff: CompiledStaff = _compile("on_hit on_expire bolt halo")
	var bolt: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 1, "only on hit has a payload")
	check(not staff.wasted.has(0), "on hit counts")
	check(staff.wasted.has(1), "on expire finds nothing to fire (the read wraps to used cards) and is wasted: %s" % staff.wasted)


func test_payloads_nest_before_the_next_trigger_reads() -> void:
	# On hit: a bolt that, on expire, fires a halo. On expire: a fire bolt.
	var staff: CompiledStaff = _compile("on_hit on_expire bolt on_expire bolt halo fire bolt")
	var bolt: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 2, "two triggers")
	if bolt.triggers.size() == 2:
		var inner: CompiledSpell = bolt.triggers[0].payload.spells[0]
		check_equal(inner.carrier_card_id, &"bolt", "on hit fires a bolt")
		check_equal(_carrier_cards(inner.payload), [&"halo"] as Array[StringName], "whose own payload is read first")
		check_equal(bolt.triggers[1].payload.spells[0].element_id, &"fire", "then on expire takes the fire bolt")


func test_a_multicast_that_adds_no_carrier_is_wasted() -> void:
	# Owner, 2026-11-06: a multicast whose extra draws find no carrier adds none, so it is wasted and
	# costs nothing; one that finds fewer than it asks for still works.
	(_fake.items[&"double"] as MulticastBase).mana_cost = 3.0
	var staff: CompiledStaff = _compile("double fire pulse")
	check(staff.wasted.has(0), "a double with nothing more to draw is wasted: %s" % staff.wasted)
	check(not staff.wasted.has(1), "the fire still strikes round the caster")
	check(staff.casts[0].group.multicast_ids.is_empty(), "the group has no multicast")
	check_equal(staff.casts[0].mana, (_fake.items[&"pulse"] as CarrierCard).mana_cost, "and pays nothing for it, only the Pulse")
	staff = _compile("double bolt")
	check(staff.wasted.has(0), "a double with one bolt is wasted too: %s" % staff.wasted)
	_multicast(&"triple", 2, MulticastBase.Mode.TOGETHER)
	staff = _compile("triple bolt bolt")
	check(not staff.wasted.has(0), "a triple that finds one more bolt of its two works")
	staff = _compile("double triple bolt bolt")
	check(not staff.wasted.has(0), "the first multicast takes the extra bolt")
	check(staff.wasted.has(1), "the second finds none: %s" % staff.wasted)
	staff = _compile("triple bolt fire")
	check(staff.wasted.has(0) and staff.wasted.has(2), "a triple that reads on to cards with no carrier after them adds none, and the fire is wasted: %s" % staff.wasted)
	staff = _compile("triple bolt fire pulse")
	check(not staff.wasted.has(0), "with a Pulse after them the triple draws it: %s" % staff.wasted)
	check_equal(staff.casts.size(), 1, "the fire Pulse goes in the same cast")


func test_a_burst_works_without_adding_a_carrier() -> void:
	var staff: CompiledStaff = _compile("burst fire pulse")
	check(not staff.wasted.has(0), "a burst repeats the strike round the caster")
	check_equal(staff.casts[0].group.repeats, (_fake.items[&"burst"] as MulticastBase).repeats, "the group repeats")
	staff = _compile("burst on_hit")
	check(staff.wasted.has(0), "a burst of a group with nothing in it is wasted: %s" % staff.wasted)


func test_a_multicast_in_one_payload_counts_for_that_payload_only() -> void:
	var bolt: CompiledSpell = _compile("on_hit on_expire bolt double halo halo bolt").casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 2, "two triggers")
	if bolt.triggers.size() == 2:
		check_equal(_carrier_cards(bolt.triggers[0].payload), [&"halo", &"halo"] as Array[StringName], "the double takes two halos")
		check_equal(_carrier_cards(bolt.triggers[1].payload), [&"bolt"] as Array[StringName], "the next payload starts after them")


func test_a_trigger_that_never_fires_keeps_its_place_and_the_next_still_reads() -> void:
	_carrier_card(&"hammer", 1, 1).carrier = &"hammer"
	_trigger(&"timer", TriggerBase.Event.TIMER).wind_up = 0.5
	# A slam is over at once: its timer never fires, but it still reads the halo, so on hit gets the bolt.
	var staff: CompiledStaff = _compile("timer on_hit hammer halo bolt")
	var slam: CompiledSpell = staff.casts[0].group.spells[0]
	check(staff.wasted.has(0) and staff.wasted.has(3), "the timer and its halo are wasted: %s" % staff.wasted)
	check_equal(slam.triggers.size(), 1, "only on hit is left")
	if slam.triggers.size() == 1:
		check_equal(_carrier_cards(slam.triggers[0].payload), [&"bolt"] as Array[StringName], "and it fires the bolt")


func test_triggers_with_no_carrier_are_all_wasted() -> void:
	var staff: CompiledStaff = _compile("on_hit on_expire")
	check(staff.wasted.has(0) and staff.wasted.has(1), "both are wasted: %s" % staff.wasted)


func test_burst_marks_the_group() -> void:
	var burst: CompiledGroup = _compile("burst bolt").casts[0].group
	check_equal(burst.repeats, 3, "burst fires the group three times")
	check_equal(burst.spells.size(), 1, "the same one carrier")


func test_the_numbers_of_a_cast() -> void:
	var cast: CompiledCast = _compile("fire bolt").casts[0]
	check_equal(cast.mana, 2.0, "the bolt's mana")
	check(is_equal_approx(cast.wind_down, 0.2), "the bolt's wind-down, got %s" % cast.wind_down)
	check(is_equal_approx(cast.delay, 0.2 + 0.5), "the wind-down, then the staff's cooldown: the cycle ends, got %s" % cast.delay)
	var split: CompiledSpell = _compile("split bolt").casts[0].group.spells[0]
	check_equal(split.shots, 3, "split triples the shots")
	var many: CompiledSpell = _compile("split split split halo").casts[0].group.spells[0]
	check_equal(many.shots, 216, "no shot limit any more")


func test_the_staff_cooldown_follows_only_the_cycle_s_last_cast() -> void:
	var staff: CompiledStaff = _compile("bolt halo")
	check(is_equal_approx(staff.casts[0].delay, 0.2), "a cast inside the cycle waits its wind-down only, got %s" % staff.casts[0].delay)
	check(is_equal_approx(staff.casts[1].delay, 0.4 + 0.5), "the last waits its wind-down and the cooldown, got %s" % staff.casts[1].delay)


func test_a_payload_adds_no_wind_down() -> void:
	# docs/milestones/cast-timing.md: no staff waits on a payload, so a slow halo fired on hit
	# keeps the bolt's pace (it used to add its 0.4 s to every bolt, hit or miss).
	var cast: CompiledCast = _compile("on_hit bolt halo").casts[0]
	check(is_equal_approx(cast.wind_down, 0.2), "the bolt's wind-down alone, got %s" % cast.wind_down)
	check(not cast.wasted.has(2), "the halo still fires on hit")


func test_a_payload_multicast_adds_no_wind_down() -> void:
	(_fake.items[&"double"] as MulticastBase).wind_down = 1.0
	var cast: CompiledCast = _compile("on_hit bolt double halo halo").casts[0]
	check(is_equal_approx(cast.wind_down, 0.2), "a double in a payload adds no time, got %s" % cast.wind_down)
	var own: CompiledCast = _compile("double bolt bolt").casts[0]
	check(is_equal_approx(own.wind_down, 0.2 + 0.2 + 1.0), "the cast's own double does, got %s" % own.wind_down)


func test_a_shorter_wind_down_on_a_payload_is_wasted() -> void:
	var quick: ModifierBase = _modifier(&"quick")
	quick.wind_down_mult = 0.5
	check(not _compile("quick bolt").casts[0].wasted.has(0), "a shorter wind-down counts on the cast's own carrier")
	var payload: CompiledCast = _compile("on_hit bolt quick halo").casts[0]
	check(payload.wasted.has(2), "but not on a payload's: it adds no wind-down to shorten")


func test_a_cast_winds_up_for_its_staff_its_carriers_and_their_charges() -> void:
	# docs/milestones/cast-timing.md, T2: the staff's wind-up, every carrier's of the cast's own
	# group and its modifiers' `wind_up_add`; a payload's winds up on its own.
	(_fake.items[&"halo"] as CarrierCard).wind_up = 0.3
	var charge: ModifierBase = _modifier(&"charge")
	charge.wind_up_add = 2.0
	charge.damage_mult = 4.0
	_staff.wind_up = 0.1
	var cast: CompiledCast = _compile("charge bolt").casts[0]
	check(is_equal_approx(cast.wind_up, 0.1 + 2.0), "the staff's and the charge's, got %s" % cast.wind_up)
	check(not cast.wasted.has(0), "the charge counts: its damage")
	var two: CompiledCast = _compile("double bolt halo").casts[0]
	check(is_equal_approx(two.wind_up, 0.1 + 0.3), "two carriers add up, got %s" % two.wind_up)
	var payload: CompiledCast = _compile("on_hit bolt halo").casts[0]
	check(is_equal_approx(payload.wind_up, 0.1), "a payload's halo adds nothing to the cast, got %s" % payload.wind_up)
	check(is_equal_approx(payload.group.spells[0].triggers[0].payload.wind_up, 0.3), "it winds up on its own, got %s" % payload.group.spells[0].triggers[0].payload.wind_up)


func test_a_timer_ticks_its_payload_s_whole_wind_up() -> void:
	# docs/milestones/cast-timing.md, T8: the timer card's wind-up and its payload's cards' are its
	# tick, so a charge in the payload slows it.
	_trigger(&"timer", TriggerBase.Event.TIMER).wind_up = 0.5
	var charge: ModifierBase = _modifier(&"charge")
	charge.wind_up_add = 2.0
	charge.damage_mult = 4.0
	var plain: CompiledSpell = _compile("timer bolt halo").casts[0].group.spells[0]
	check(is_equal_approx(plain.triggers[0].interval, 0.5), "a plain payload: the timer's own, got %s" % plain.triggers[0].interval)
	var slow: CompiledSpell = _compile("timer bolt charge halo").casts[0].group.spells[0]
	check(is_equal_approx(slow.triggers[0].interval, 2.5), "a charged payload ticks slower, got %s" % slow.triggers[0].interval)
	var hit: CompiledSpell = _compile("on_hit bolt halo").casts[0].group.spells[0]
	check_equal(hit.triggers[0].interval, 0.0, "a trigger that is no timer has no tick")


func test_an_empty_staff_has_no_cast_and_unknown_cards_are_wasted() -> void:
	check(_compile("- - -").is_empty(), "no cards, no cast")
	var staff: CompiledStaff = _compile("nope bolt")
	check(staff.wasted.has(0), "an unknown id is wasted")
	check_equal(_carrier_cards(staff.casts[0].group), [&"bolt"] as Array[StringName], "the rest still casts")


func test_cards_past_the_staff_slots_are_ignored() -> void:
	_staff.slots = 1
	var staff: CompiledStaff = _compile("bolt halo")
	check_equal(staff.casts.size(), 1, "one slot, one cast")
	check_equal(_carrier_cards(staff.casts[0].group), [&"bolt"] as Array[StringName], "only the bolt")


func test_every_compiled_spell_has_its_own_node() -> void:
	# Cast 1 is two bolts (one with a halo on hit); cast 2 reads the blast, wraps and reads the
	# same cards again, so the cycle holds six spells.
	var staff: CompiledStaff = _compile("double on_hit bolt halo bolt blast")
	check_equal(staff.casts.size(), 2, "two casts")
	check_equal(staff.nodes.size(), 6, "three spells per cast")
	for i in staff.nodes.size():
		check_equal(staff.nodes[i].node, i, "node %d knows its index" % i)


func test_the_builder_view_is_plain_values() -> void:
	var ids: Array[StringName] = [&"homing", &"fire", &"pulse"]
	var view: Dictionary = _spells.call("staff_view", ids, _staff)
	check(not bool(view["empty"]), "not empty")
	var casts: Array = view["casts"]
	check_equal(casts.size(), 1, "one cast")
	var cast: Dictionary = casts[0]
	check(String(cast["text"]).contains("Fire Pulse"), "it reads as a fire Pulse: %s" % cast["text"])
	check_equal((cast["targets"] as Dictionary)[1], 2, "fire links to the Pulse")
	check((view["wasted"] as Dictionary).has(0), "homing on the caster is wasted")
	check_equal(view["staff"], _staff, "the staff comes back, to preview other cards with")


func test_each_kind_of_card_has_short_lines_of_its_numbers() -> void:
	var bolt: CarrierCard = _fake.items[&"bolt"]
	bolt.mana_cost = 5.0
	check_equal(_spells.call("component_stats", &"bolt"), PackedStringArray(["Dmg 5", "Mana 5", "Delay 0.2s"]), "a carrier: damage, mana, delay")
	check_equal((_spells.call("component_stats", &"halo") as PackedStringArray)[0], "Dmg 4x8", "shots multiply the damage")
	(_fake.items[&"split"] as ModifierBase).damage_mult = 0.5
	check_equal(_spells.call("component_stats", &"split"), PackedStringArray(["Dmg x0.5", "Shots x3"]), "a modifier: what it changes")
	check_equal(_spells.call("component_stats", &"homing"), PackedStringArray(["Homes in"]), "a behaviour in words")
	check_equal((_spells.call("component_stats", &"fire") as PackedStringArray)[0], "Burn %ss" % SpellsScript._short((_fake.items[&"fire"] as ElementBase).status_duration), "an element: its status and time")
	check_equal(_spells.call("component_stats", &"on_hit"), PackedStringArray(["On hit"]), "a trigger: when it fires")
	check_equal(_spells.call("component_stats", &"double"), PackedStringArray(["+1 spells"]), "a multicast: its draws")
	check_equal(_spells.call("component_stats", &"no_such_card"), PackedStringArray(), "nothing for an unknown id")
	check_equal(SpellsScript._short(0.35), "0.35", "the leading zero stays, so the dot cannot be missed")
	check_equal(SpellsScript._short(1.5), "1.5", "no trailing zero")
	check_equal(SpellsScript._short(10.0), "10", "a whole number")


# --- The hit profile combat reads (staffs B3) ----------------------------------

func test_every_element_of_a_hit_keeps_its_status_in_order() -> void:
	var staff: CompiledStaff = _compile("fire frost bolt")
	var hit: HitProfile = staff.casts[0].group.spells[0].hit
	check_equal(hit.element_ids, [&"fire", &"frost"] as Array[StringName], "both elements")
	check_equal(hit.status_id, &"burn", "the first element's status")
	check_equal(hit.later_status_ids, [&"chill"] as Array[StringName], "the second one's follows")
	check_equal(hit.later_status_durations.size(), 1, "with its time")


func test_a_heavy_hit_pushes_harder_and_slams() -> void:
	var heavy: ModifierBase = _modifier(&"heavy")
	heavy.behaviour = ModifierBase.Behaviour.HEAVY
	heavy.behaviour_strength = 3.0
	var plain: HitProfile = _compile("bolt").casts[0].group.spells[0].hit
	var hit: HitProfile = _compile("heavy bolt").casts[0].group.spells[0].hit
	check_equal(plain.slam, 0, "an ordinary hit has no slam")
	check_equal(hit.knockback, plain.knockback * 3.0, "three times the push")
	check(hit.slam >= 1, "a knock into a wall hurts")


func test_a_mend_hit_heals_and_does_no_damage() -> void:
	(_fake.items[&"frost"] as ElementBase).heals = true
	var hit: HitProfile = _compile("frost bolt").casts[0].group.spells[0].hit
	check(hit.heal > 0, "it heals")
	check_equal(hit.damage, 0.0, "and hurts nobody, friend or foe (owner 2026-11-12)")


func test_a_beam_is_a_ray_hit_and_a_bolt_a_shot() -> void:
	var beam: CarrierCard = _carrier_card(&"beam", 3, 1)
	beam.carrier = &"beam"
	beam.ray_length = 200.0
	check_equal((_compile("beam").casts[0].group.spells[0] as CompiledSpell).hit.kind, &"ray", "a beam")
	check_equal((_compile("bolt").casts[0].group.spells[0] as CompiledSpell).hit.kind, &"shot", "a bolt")


func test_a_swing_is_a_swing_hit_though_it_has_a_reach() -> void:
	var swing: CarrierCard = _carrier_card(&"swing", 2, 1)
	swing.carrier = &"swing"
	swing.ray_length = 24.0
	swing.arc = 90.0
	check_equal((_compile("swing").casts[0].group.spells[0] as CompiledSpell).hit.kind, &"swing", "its own kind, for its own stop and shake")


func test_a_slam_is_an_area_hit() -> void:
	var slam: CarrierCard = _carrier_card(&"hammer", 3, 1)
	slam.carrier = &"hammer"
	slam.ray_length = 20.0
	slam.radius = 16.0
	check_equal((_compile("hammer").casts[0].group.spells[0] as CompiledSpell).hit.kind, &"burst", "a shockwave hits as an area hit")


func test_the_builder_view_counts_a_casts_damage() -> void:
	# A bolt hits for 5 once, a halo for 4 with 8 shots: 5 + 32, the on-hit payload left out.
	var ids: Array[StringName] = [&"double", &"bolt", &"halo"]
	var view: Dictionary = _spells.call("staff_view", ids, _staff)
	check_equal(int((view["casts"] as Array)[0]["damage"]), 37, "a bolt and a halo together")
	var payload: Dictionary = _spells.call("staff_view", [&"on_hit", &"bolt", &"halo"] as Array[StringName], _staff)
	check_equal(int((payload["casts"] as Array)[0]["damage"]), 5, "a payload is not counted: it depends on what is hit")


func test_the_builder_view_keeps_a_specks_damage() -> void:
	# An atom hits for 0.3: the builder shows that, not 0.
	var atom: CarrierCard = _carrier_card(&"speck", 1, 1)
	atom.base_damage = 0.3
	var view: Dictionary = _spells.call("staff_view", [&"speck"] as Array[StringName], _staff)
	check(is_equal_approx(float((view["casts"] as Array)[0]["damage"]), 0.3), "a cast of one speck is 0.3")
	check_equal(_spells.call("component_stats", &"speck")[0], "Dmg 0.3", "and its card says so")


func test_reach_stretches_a_carriers_range_and_two_multiply() -> void:
	var reach: ModifierBase = _modifier(&"reach")
	reach.reach_mult = 1.6
	var bolt: CarrierCard = _carrier_card(&"far_bolt", 3, 1)
	bolt.lifetime = 1.0
	var dash: CarrierCard = _carrier_card(&"far_dash", 1, 1)
	dash.carrier = &"dash"
	dash.ray_length = 80.0
	var rune: CarrierCard = _carrier_card(&"far_rune", 3, 1)
	rune.carrier = &"rune"
	var shot: CompiledSpell = _compile("reach far_bolt").casts[0].group.spells[0]
	check(is_equal_approx(shot.lifetime, 1.6) and is_equal_approx(shot.speed, 300.0), "a flying shot lives longer at its speed: %s s" % shot.lifetime)
	var move: CompiledSpell = _compile("reach far_dash").casts[0].group.spells[0]
	check(is_equal_approx(move.ray_length, 128.0), "a dash goes 128 px: %s" % move.ray_length)
	var twice: CompiledSpell = _compile("reach reach far_dash").casts[0].group.spells[0]
	check(is_equal_approx(twice.ray_length, 80.0 * 1.6 * 1.6), "two reach cards multiply: %s" % twice.ray_length)
	var staff: CompiledStaff = _compile("reach far_rune")
	check(staff.wasted.has(0), "a rune has no range: reach is wasted")


## A spell whose hit siphons, possesses, pulls or blasts nothing is a plain hit, which Spells
## skips those checks for on every hit (performance, 2026-11-02); any of them makes it not one.
func test_a_plain_hit_is_a_hit_with_no_effect_of_its_own() -> void:
	check(_compile("bolt").casts[0].group.spells[0].plain_hit(), "a bolt")
	check(_compile("shield bolt").casts[0].group.spells[0].plain_hit(), "a shield is no effect of the hit")
	check(not _compile("blast bolt").casts[0].group.spells[0].plain_hit(), "a blast")
	for kind: int in [ModifierBase.Behaviour.SIPHON, ModifierBase.Behaviour.POSSESS, ModifierBase.Behaviour.PULL, ModifierBase.Behaviour.REEL]:
		var card: ModifierBase = _modifier(StringName("effect_%d" % kind))
		card.behaviour = kind
		card.behaviour_strength = 1.0
		var spell: CompiledSpell = _compile("effect_%d bolt" % kind).casts[0].group.spells[0]
		check(spell.behaviour(kind) > 0.0 and not spell.plain_hit(), "behaviour %d" % kind)


func test_a_hit_names_its_carrier_card_and_a_blast_or_zap_names_none() -> void:
	# Feel sounds a carrier's own hit from its card (`CarrierCard.hit_sound`, docs/milestones/sound.md,
	# "Hits by carrier"); a blast's strike and a zap's arc are theirs, so they keep their kind's sound.
	_fake.items[&"zap"] = load("res://content/spells/modifiers/zap/zap.tres")
	_fake.items[&"beam"] = load("res://content/spells/carriers/beam/beam.tres")
	var spell: CompiledSpell = _compile("blast zap bolt").casts[0].group.spells[0]
	check_equal(spell.hit.card, &"bolt", "a bolt's hit names the bolt")
	check(spell.blast_hit != null and spell.blast_hit.card == &"", "its blast's strike names no card")
	check(spell.zap_hit != null and spell.zap_hit.card == &"", "nor its zap's arc")
	check_equal(spell.hit.copy().card, &"bolt", "a copy of the hit (an infusion's) keeps its card")
	check_equal((_compile("beam").casts[0].group.spells[0] as CompiledSpell).hit.card, &"beam", "a beam's names the beam")


## A multicast's wind-up shows each carrier's look in turn (the owner, 2026-12-04: "each card's in
## turn"): for each carrier in staff order its card where it names a `wind_look` (else none) and its own
## share of the wind-up, its `wind_up` (its modifiers' changes in).
func test_a_multicast_winds_up_each_carriers_look_in_turn() -> void:
	var slow: CarrierCard = _carrier_card(&"slow_look", 1, 1)
	slow.wind_up = 0.6
	slow.wind_look = &"spin"
	var quick: CarrierCard = _carrier_card(&"quick_look", 1, 1)
	quick.wind_up = 0.2
	quick.wind_look = &"spin"
	var heavy: CarrierCard = _carrier_card(&"heavy", 1, 1)
	heavy.wind_up = 1.0
	_multicast(&"triple", 2, MulticastBase.Mode.TOGETHER)
	var group: CompiledGroup = _compile("triple quick_look heavy slow_look").casts[0].group
	check_equal(group.wind_look_cards, [&"quick_look", &"", &"slow_look"] as Array[StringName], "each carrier in staff order, none for one that names no look")
	check(group.wind_look_seconds.size() == 3 and is_equal_approx(group.wind_look_seconds[0], 0.2) and is_equal_approx(group.wind_look_seconds[1], 1.0) and is_equal_approx(group.wind_look_seconds[2], 0.6), "each its own share: %s" % [group.wind_look_seconds])
	check(is_equal_approx(_compile("triple quick_look heavy slow_look").casts[0].wind_up, 1.8), "the shares add up to its wind-up, as ever")
	var single: CompiledGroup = _compile("bolt").casts[0].group
	check_equal(single.wind_look_cards, [&""] as Array[StringName], "a bolt alone: no look")


## A staff's damage factor (`StaffBase.damage_mult`, the owner, 2026-12-07) scales every spell it
## casts, beside the cards' own factors (a fire bolt: 5 × 1.5), its blast's strike too; 1 changes
## nothing.
func test_the_staff_s_damage_factor_scales_its_spells() -> void:
	var plain: CompiledSpell = (_compile("fire blast bolt").casts[0] as CompiledCast).group.spells[0]
	check_equal(plain.damage, 7.5, "at 1, as the cards say")
	var stronger := _staff.duplicate() as StaffBase
	stronger.damage_mult = 1.6
	var ids: Array[StringName] = [&"fire", &"blast", &"bolt"]
	var spell: CompiledSpell = ((_spells.call("compile_staff", ids, stronger) as CompiledStaff).casts[0] as CompiledCast).group.spells[0]
	check(is_equal_approx(spell.damage, 7.5 * 1.6), "times the staff's factor: %s" % spell.damage)
	check(is_equal_approx(spell.hit.damage, spell.damage), "its hit too")
	check(spell.blast_hit != null and is_equal_approx(spell.blast_hit.damage, plain.blast_hit.damage * 1.6), "and its blast's")
	stronger.damage_mult = 1.0
	var again: CompiledSpell = ((_spells.call("compile_staff", ids, stronger) as CompiledStaff).casts[0] as CompiledCast).group.spells[0]
	check_equal(again.damage, plain.damage, "a factor of 1 changes nothing")


## A spade's clods: a look and a colour, and its hits keep what the staff says.
func test_a_staff_that_throws_clods_marks_its_shots() -> void:
	var plain: CompiledSpell = _compile("bolt").casts[0].group.spells[0]
	check_equal(plain.look & ProjectilesScript.LOOK_CLOD, 0, "a staff's shots are no clods")
	check(not plain.hit.breaks_own, "and spare what its holder dug")
	_staff.throws_clods = true
	_staff.breaks_own = true
	var clod: CompiledSpell = _compile("bolt").casts[0].group.spells[0]
	check(clod.look & ProjectilesScript.LOOK_CLOD != 0 and clod.tint == ProjectilesScript.CLOD_TINT, "a clod, in earth's colour")
	check(clod.hit.breaks_own and clod.hit.copy().breaks_own, "its hit breaks its own, a copy of it too")
	check_equal(clod.damage, plain.damage, "and hurts as much")


## The Shears' leaves: orbs with a flag of their own; an infused one is an orb.
func test_a_staff_that_throws_leaves_marks_its_orbs() -> void:
	_staff.throws_leaves = true
	check(_compile("bolt").casts[0].group.spells[0].look & ProjectilesScript.LOOK_LEAF == 0, "no leaves without orbs")
	_staff.throws_orbs = true
	var leaf: CompiledSpell = _compile("bolt").casts[0].group.spells[0]
	check(leaf.look == ProjectilesScript.LOOK_LEAF and leaf.tint == ProjectilesScript.LEAF_TINT, "a leaf, in the leaves' colour")
	check(_compile("fire bolt").casts[0].group.spells[0].look & ProjectilesScript.LOOK_LEAF & ~ProjectilesScript.LOOK_ORB == 0, "fire's is an orb of fire")


## The Fishing Rod's fish: a leaf's flag with a drip, and with a ripple too a coral one; an infused one is an orb.
func test_a_staff_that_throws_fish_marks_its_orbs() -> void:
	_staff.throws_fish = 1
	check(_compile("bolt").casts[0].group.spells[0].look & ProjectilesScript.LOOK_LEAF == 0, "no fish without orbs")
	_staff.throws_orbs = true
	var fish: CompiledSpell = _compile("bolt").casts[0].group.spells[0]
	check(fish.look == ProjectilesScript.LOOK_FISH and fish.tint == ProjectilesScript.FISH_TINT, "a silver one")
	_staff.throws_fish = 2
	fish = _compile("bolt").casts[0].group.spells[0]
	check(fish.look == ProjectilesScript.LOOK_FISH_CORAL and fish.tint == ProjectilesScript.FISH_CORAL_TINT, "a coral one")
	check(_compile("fire bolt").casts[0].group.spells[0].look & ProjectilesScript.LOOK_LEAF_FLAG == 0, "fire's is an orb of fire")


## What a pattern that goes on for long throws may spare its holder and the props (`Combat._apply_hit`).
func test_a_staff_that_spares_its_own_marks_its_hits() -> void:
	check(not _compile("bolt").casts[0].group.spells[0].hit.spares_own, "a staff's hits spare nobody")
	_staff.spares_own = true
	var hit: HitProfile = _compile("bolt").casts[0].group.spells[0].hit
	check(hit.spares_own and hit.copy().spares_own, "one that does says so, a copy of it too")


## Two blades that shut strike the wedge between them, warn of all of it, and are drawn as such; other carriers are as ever.
func test_a_staff_that_snips_narrows_its_swings_and_warns_of_them() -> void:
	var swing: CarrierCard = _carrier_card(&"swing", 2, 1)
	swing.carrier = &"swing"
	swing.ray_length = 24.0
	swing.arc = 90.0
	var plain: CompiledSpell = _compile("swing").casts[0].group.spells[0]
	_staff.snips = true
	var snip: CompiledSpell = _compile("swing").casts[0].group.spells[0]
	check(plain.arc > SpellLimits.SNIP_ARC and is_equal_approx(snip.arc, SpellLimits.SNIP_ARC), "%.0f to %.0f degrees" % [plain.arc, snip.arc])
	check(snip.look_shader != plain.look_shader and snip.look_shader != null, "drawn its own way")
	var lane: float = Carriers.of(&"swing").lane_radius(snip)
	check(absf(rad_to_deg(atan(lane / snip.ray_length)) * 2.0 - snip.arc) < 0.5, "its lane is as wide at its reach (%.0f px)" % lane)
	check(not _compile("bolt").casts[0].group.spells[0].snips, "a bolt is a bolt")


## A staff whose hits are its own wherever its holder stands (`StaffBase.own_harm`): each says so.
func test_a_staff_of_its_own_harm_says_so_on_its_hits() -> void:
	check(not _compile("bolt").casts[0].group.spells[0].hit.own_harm, "a staff's hits go by their caster's place")
	_staff.own_harm = true
	var hit: HitProfile = _compile("bolt").casts[0].group.spells[0].hit
	check(hit.own_harm and hit.copy().own_harm, "one that does not says so, a copy of it too")


## A blade that cuts (the garden shears): its hits say so, and only its own.
func test_a_staff_that_cuts_marks_its_hits() -> void:
	check(not _compile("bolt").casts[0].group.spells[0].hit.cuts, "a staff's hits cut nothing")
	_staff.cuts = true
	var spell: CompiledSpell = _compile("bolt").casts[0].group.spells[0]
	check(spell.hit.cuts and spell.hit.copy().cuts, "a blade's do, a copy of one too")


## A body that strikes with itself shows its landing by its cast cue: its hammers say so (`StaffBase.lands_itself`).
func test_a_staff_that_lands_itself_tells_its_spells() -> void:
	check(not _compile("bolt").casts[0].group.spells[0].lands_itself, "no staff does by itself")
	_staff.lands_itself = true
	check(_compile("bolt").casts[0].group.spells[0].lands_itself, "one that does tells its spells")
