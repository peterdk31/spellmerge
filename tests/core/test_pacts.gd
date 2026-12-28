extends "res://tests/support/suite.gd"
## Pacts (meta progression MP13, docs/milestones/meta-progression.md, "Pacts"; core/base `PactBase`,
## `DustEffect`, `WizardEffect` below 0): a pact is a row of the pact stone that a seat buys (its cost,
## kept as built, and on at once: MP13b) or that a deed unlocks, then turns on and off; the pacts on and unlocked are the run's
## (`ContentPool.pacts_on`) and their effects join the ruling after the entries', stacking: their dust
## shares added, a wizard's stat lowered as the tome raises it; a pact on but locked plays as off; every
## pact of the content is valid, its deed exists and its id is no other content's.

const RegistryScript := preload("res://core/registry/registry.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


func _pact(id: StringName) -> PactBase:
	return _registry().get_resource(PactBase.FOLDER, id) as PactBase


## A pact of its own: `cost` Runedust or `deed`, paying `dust_bp`, with `more` effects.
func _made(id: StringName, cost: int, deed: StringName, dust_bp: int, more: Array[MetaEffect] = []) -> PactBase:
	var pact := PactBase.new()
	pact.id = id
	pact.description = "A test's pact."
	pact.cost = cost
	pact.deed = deed
	var dust := DustEffect.new()
	dust.share_bp = dust_bp
	pact.effects.append(dust)
	pact.effects.append_array(more)
	return pact


func _wizard(stat: StringName, bp: int) -> WizardEffect:
	var effect := WizardEffect.new()
	effect.stat = stat
	effect.share_bp = bp
	return effect


func test_a_pact_for_sale_is_bought_then_toggled() -> void:
	var pact: PactBase = _made(&"veil", 25, &"", 2500)
	var meta := RunMeta.new()
	meta.set_runedust(20)
	var view: RowView = pact.view(meta)
	check_equal([view.price, view.enabled, view.short, view.why_not], [25, false, true, "Not enough Runedust"], "too dear: its price, short")
	check_equal(pact.apply(meta, 0), "Not enough Runedust", "refused")
	check_equal([meta.runedust, meta.rank_of(&"veil")], [20, 0], "nothing changed")
	meta.set_runedust(30)
	check_equal(pact.apply(meta, 0), "", "bought")
	check_equal([meta.runedust, meta.rank_of(&"veil"), pact.is_unlocked(meta), pact.is_on(meta)], [5, 1, true, true], "paid, kept as built, and on: buying turns it on (MP13b)")
	view = pact.view(meta)
	check_equal([view.price, view.note, view.enabled, view.done_verb, view.act_word], [-1, PactBase.ON_TEXT, true, PactBase.OFF_TEXT, PactBase.TURN_OFF_TEXT], "unlocked and on: A turns it off")
	check_equal(pact.apply(meta, 0), "", "turned off: the second press")
	check(not pact.is_on(meta) and meta.ids(RunMeta.PACTS_ON).is_empty(), "off")
	check_equal([pact.view(meta).note, pact.view(meta).act_word, meta.runedust], [PactBase.OFF_TEXT, PactBase.TURN_ON_TEXT, 5], "off, free to toggle")
	check_equal(pact.apply(meta, 0), "", "turned on again")
	check(pact.is_on(meta), "on: the last change wins")


func test_a_deed_s_pact_is_unlocked_by_its_deed_alone() -> void:
	var pact: PactBase = _made(&"purse", 0, &"won_once", 2000)
	var meta := RunMeta.new()
	meta.set_runedust(999)
	check_equal([pact.view(meta).enabled, pact.view(meta).why_not, pact.view(meta).price], [false, PactBase.DEED_TEXT, -1], "locked: the deed's alone, no price")
	check_equal(pact.apply(meta, 0), PactBase.DEED_TEXT, "Runedust cannot buy it")
	meta.add(RunMeta.DEEDS, &"won_once")
	check(pact.is_unlocked(meta), "the deed done unlocks it")
	check_equal(pact.apply(meta, 0), "", "turned on")
	check_equal([pact.is_on(meta), meta.runedust], [true, 999], "on, nothing paid")


func test_pacts_stack_their_effects_after_the_entries_and_a_locked_one_plays_as_off() -> void:
	var registry := FakeRegistry.new()
	var a: PactBase = _made(&"pact_a", 10, &"", 2500, [_wizard(WizardSection.MOST_HEALTH, -2500)] as Array[MetaEffect])
	var b: PactBase = _made(&"pact_b", 10, &"", 2000, [_wizard(WizardSection.MOST_HEALTH, 500)] as Array[MetaEffect])
	var c: PactBase = _made(&"pact_c", 10, &"", 3000)
	registry.pacts = [a, b, c]
	var meta := RunMeta.new()
	meta.set_rank(&"pact_a", 1)
	meta.set_rank(&"pact_b", 1)
	meta.add(RunMeta.PACTS_ON, &"pact_a")
	meta.add(RunMeta.PACTS_ON, &"pact_b")
	# On but never bought: a header naming it plays as if it were off.
	meta.add(RunMeta.PACTS_ON, &"pact_c")
	var pool: ContentPool = ContentPool.of(registry, meta)
	var on: Array[StringName] = []
	for pact: PactBase in pool.pacts_on():
		on.append(pact.id)
	check_equal(on, [&"pact_a", &"pact_b"] as Array[StringName], "the run's pacts: on and unlocked, in id order")
	var ruling: MetaRuling = MetaEffects.of(meta, pool)
	check_equal(DustSection.shares_of(ruling), 4500, "their dust bonuses added (+25% and +20%)")
	check_equal(WizardSection.shares_of(ruling), {&"most_health": -2000} as Dictionary[StringName, int], "their wizard shares added")
	check_equal(MetaRules.dropped_pile(20, DustSection.shares_of(ruling)), 29, "a pile of 20 × 1.45, floored")
	meta.remove(RunMeta.PACTS_ON, &"pact_a")
	meta.remove(RunMeta.PACTS_ON, &"pact_b")
	check(MetaEffects.of(meta, ContentPool.of(registry, meta)).is_empty(), "no pact on: nothing ruled")


func test_a_wizard_effect_may_lower_a_stat() -> void:
	check(_wizard(WizardSection.MOST_HEALTH, -2500).problems("x").is_empty(), "-25% is a valid share")
	check_equal(_wizard(WizardSection.MOST_HEALTH, 0).problems("x").size(), 1, "0 changes nothing: a problem")
	check_equal(_wizard(WizardSection.MOST_HEALTH, -9500).problems("x").size(), 1, "past -90%: a problem")
	check(is_equal_approx(WizardSection.times(-2500), 0.75), "-2500 is × 0.75")
	check(is_equal_approx(WizardSection.times(1500 - 2500), 0.9), "the tome's +15% and a pact's -25%: × 0.9")
	check(is_equal_approx(WizardSection.times(-30000), 0.1), "never below a tenth")
	var body := Actor.new()
	var health := Health.new()
	health.max_health = 100.0
	health.health = 100.0
	body.add_child(health)
	body.health = health
	WizardBoosts.apply(body, {} as Dictionary[StringName, int], {&"most_health": -2500} as Dictionary[StringName, int])
	check(is_equal_approx(health.max_health, 75.0) and is_equal_approx(health.health, 75.0), "a whole wizard's 100 to 75, still whole: %s / %s" % [health.health, health.max_health])
	health.health = 30.0
	WizardBoosts.apply(body, {&"most_health": -2500} as Dictionary[StringName, int], {&"most_health": -1000} as Dictionary[StringName, int])
	check(is_equal_approx(health.max_health, 90.0) and is_equal_approx(health.health, 45.0), "raised again from × 0.75 to × 0.9: the most 90, the health grown by as much: %s / %s" % [health.health, health.max_health])
	body.free()


func test_a_dust_effect_adds_its_share_a_rank() -> void:
	var effect := DustEffect.new()
	effect.share_bp = 2000
	var ruling := MetaRuling.new()
	MetaEffects.apply_all([effect] as Array[MetaEffect], 2, ruling)
	check_equal(DustSection.shares_of(ruling), 4000, "two ranks: twice its share")
	effect.share_bp = 0
	check_equal(effect.problems("x").size(), 1, "a share of nothing: a problem")


func test_every_pact_of_the_content_is_valid_and_its_id_is_its_own() -> void:
	var registry: RegistryScript = _registry()
	var pacts: Array[PactBase] = PactBase.all_of(registry)
	var ids: Array[StringName] = []
	for pact: PactBase in pacts:
		ids.append(pact.id)
	for first: StringName in [&"brittle_staff", &"lean_purse", &"thin_veil"]:
		check(ids.has(first), "%s, one of the first three, found under pacts (%s)" % [first, ids])
	var elsewhere: Dictionary[StringName, StringName] = {}
	for folder: StringName in registry.get_folders():
		if folder == PactBase.FOLDER:
			continue
		for id: StringName in registry.get_ids(folder):
			elsewhere[id] = folder
	for pact: PactBase in pacts:
		check_equal(pact.problems(), PackedStringArray(), "%s has no problems" % pact.id)
		check(pact.icon != null, "%s has its icon" % pact.id)
		check(not elsewhere.has(pact.id), "%s is no other content's id (%s)" % [pact.id, elsewhere.get(pact.id, &"")])
		if pact.deed != &"":
			check(registry.get_resource(RegistryScript.META_FOLDER, pact.deed) is DeedRule, "%s's deed '%s' is in content/meta/deeds" % [pact.id, pact.deed])
	check_equal(PlaceRow.rows_at(registry, PactBase.PLACE).size(), pacts.size(), "the pact stone lists every pact")


func test_the_unlocked_save_has_every_pact() -> void:
	var registry: RegistryScript = _registry()
	var everything: SaveMeta = SaveMeta.everything(registry)
	var meta := RunMeta.new()
	for id: StringName in everything.ranks():
		meta.set_rank(id, everything.rank_of(id))
	for id: StringName in everything.ids(SaveMeta.DEEDS):
		meta.add(RunMeta.DEEDS, id)
	for pact: PactBase in PactBase.all_of(registry):
		check(pact.is_unlocked(meta), "%s is unlocked in the Unlocked save" % pact.id)


## A registry of pacts only (`get_all`, `get_resource`), for `ContentPool.of`.
class FakeRegistry:
	extends RefCounted
	var pacts: Array[PactBase] = []

	func get_all(folder: StringName) -> Array:
		return pacts if folder == PactBase.FOLDER else []

	func get_resource(folder: StringName, id: StringName) -> Resource:
		if folder != PactBase.FOLDER:
			return null
		for pact: PactBase in pacts:
			if pact.id == id:
				return pact
		return null
