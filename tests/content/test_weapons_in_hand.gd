extends "res://tests/support/suite.gd"
## The melee weapons in a wizard's hands and in a foe's (the owner, 2026-12-30: "Melee is too weak": too many hits
## taken, foes hard to reach, and found cards do more for a bolt than for a swing). A wizard's reach farther and break
## what a foe is winding up (`CarrierCard.wizard_reach`, `wizard_stagger`), and foes' own are as their cards say.
## The balance test's dummy cannot tell: it neither strikes nor walks off.

const SpellsScript := preload("res://core/spells/spells.gd")
const RULES: StaggerRules = preload("res://gameplay/combat/stagger_rules.tres")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
## The theme of a weapon (`CardBase.themes`, the carriers only).
const MELEE: StringName = &"melee"
## A strong foe's health at a run's start (an elite's, about), whose strike a weapon with these two found cards must
## break with one blow landed whole. The Katana did not, before.
const STRONG: float = 120.0
const FOUND: Array[StringName] = [&"overcharge", &"plus_two"]
## How far a weapon reaches from the hand at the least: past the Katana of a Bone Husk or a Crypt Mite.
const FOES_REACH: float = 48.0
## The Hammer strikes only where its head comes down, so more reach takes it past who stands near (the owner,
## 2026-12-18: only what is under its head), and it is held to no reach.
const LANDS: Array[StringName] = [&"hammer"]


func _weapons() -> Array[CarrierCard]:
	var out: Array[CarrierCard] = []
	for resource: Resource in root.get_node("Registry").call(&"get_all", &"spells"):
		var card := resource as CarrierCard
		if card != null and card.themes.has(MELEE):
			out.append(card)
	return out


func _spell(cards: Array[StringName], foe: bool) -> CompiledSpell:
	var staff := StaffBase.new()
	staff.slots = cards.size()
	var spells := root.get_node("Spells") as SpellsScript
	return spells.compile_staff(cards, staff, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe).casts[0].group.spells[0]


func test_a_foes_weapon_is_as_its_card_says() -> void:
	var weapons: Array[CarrierCard] = _weapons()
	check(weapons.size() >= 8, "the weapons are found by their theme")
	for card: CarrierCard in weapons:
		var foes: CompiledSpell = _spell([card.id], true)
		var ours: CompiledSpell = _spell([card.id], false)
		check(is_equal_approx(foes.ray_length, card.ray_length) and foes.hit.stagger == 1.0, "a foe's %s has its card's reach and fills a meter by its damage" % card.id)
		check_equal(foes.carrier, card.carrier, "a foe's %s is its card's own carrier" % card.id)
		var move: CarrierCard = card.in_hands(false)
		check(is_equal_approx(ours.ray_length, move.ray_length * move.wizard_reach) and is_equal_approx(ours.hit.stagger, move.wizard_stagger), "a wizard's %s has its own" % card.id)
		check_equal(ours.carrier, move.carrier, "a wizard's %s is its move's carrier" % card.id)
		if ours.later_hit != null:
			# (A smash's one slam and its haul stand for a whirl's five hits: as much in a fight, `build_fights.gd`.)
			check(ours.later_hit.damage < ours.hit.damage and ours.later_hit.damage > foes.hit.damage, "a %s's second hit is the lesser" % card.id)
			continue
		# (A burst of small cuts, `Carrier.burst_hits`, lands about four of its five on a body in the thick of it.)
		var whole: float = ours.hit.damage * Carriers.of(ours.carrier).burst_hits()
		check(whole >= foes.hit.damage and whole <= foes.hit.damage * 1.2, "%s: about the same damage for both (%.2f, %.2f)" % [card.id, whole, foes.hit.damage])


func test_a_wizards_weapon_reaches_a_foe_from_where_the_foe_reaches_it() -> void:
	for card: CarrierCard in _weapons():
		if not LANDS.has(card.id):
			var reach: float = Carriers.of(card.in_hands(false).carrier).reach_of(_spell([card.id], false))
			check(reach >= FOES_REACH, "a %s reaches %.0f px, a foe's Katana %.0f" % [card.id, reach, FOES_REACH])


func test_one_blow_with_two_found_cards_breaks_a_strong_foes_strike() -> void:
	var mark: float = RULES.kind_of(&"enemy").mark_share * STRONG
	for card: CarrierCard in _weapons():
		var spell: CompiledSpell = _spell(FOUND + ([card.id] as Array[StringName]), false)
		var fills: float = spell.hit.damage * spell.hit.stagger * float(spell.shots) * (CarrierClaws.RAKES if card.carrier == &"claws" else Carriers.of(spell.carrier).burst_hits())
		check(fills >= mark, "a %s fills %.0f of the %.0f that break it" % [card.id, fills, mark])


## Which side a body is on is its own, so its caster asks for the right one.
func test_a_wizards_staffs_are_not_compiled_as_a_foes() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.call(&"add_virtual_device", 0)
	flow.mode = FlowScript.MODE_HUB
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the hub starts")
	var wizard := flow.get_wizard(0) as Actor
	check(wizard != null and not wizard.caster._is_foe(), "the wizard's are its own")
	var fixture := AiFixture.new(root)
	var mite: EnemyBase = load("res://content/enemies/crypt_mite/crypt_mite.tres")
	var foe: Caster = fixture.enemy(mite.scene, mite, Vector2.ZERO).caster
	var held: CompiledSpell = foe._build_of(0).casts[0].group.spells[0]
	check(held.ray_length == FOES_REACH and held.hit.stagger == 1.0, "a mite's Katana, built by its own caster, is a foe's (%.0f px)" % held.ray_length)
	var ours: CompiledSpell = wizard.caster._compiled([&"katana"], wizard.caster.staff_of(0), 1).casts[0].group.spells[0]
	check(ours.ray_length > FOES_REACH and ours.hit.stagger > 1.0, "a wizard's is its own (%.0f px)" % ours.ray_length)
	fixture.free_all()
	flow.stop_run()
	flow.world_parent = null
	input.call(&"leave", 0)
	await commands_applied()
