extends "res://tests/support/suite.gd"
## Relics an enemy wears by its data (`EnemyBase.relics`; the owner, 2026-12-22: "Can we build the boss
## using the relics instead?"): they sit in its own Inventory's relic slots and do what they do for a
## wizard. Every relic there is either works so on an enemy or is refused in its data, by what it does
## (`RelicBase.foe_problems`), so a new relic is covered by itself.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const HEM: StringName = &"trailing_hem"

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)


func after_each() -> void:
	fx.free_all()


func _registry() -> Node:
	return root.get_node("Registry")


func _data(relics: Array[StringName], cards: Array = ["bolt", "timer", "blast"]) -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([cards] if not cards.is_empty() else [])
	data.relics = relics
	# A rolled purse is no data of its own to rest at.
	data.coins_most = 0
	return data


func test_every_relic_works_on_an_enemy_or_is_refused() -> void:
	var worked: int = 0
	var refused: int = 0
	for found: Resource in _registry().call(&"get_all", &"relics"):
		var relic := found as RelicBase
		var why: PackedStringArray = relic.foe_problems(true)
		if not why.is_empty():
			refused += 1
			check(relic.passes != &"" or relic.walks_void or not relic.stat_changes.is_empty() or relic.active_use != null, "%s is refused for what it does: %s" % [relic.id, why])
			continue
		worked += 1
		var foe: Actor = fx.imp(Vector2(100.0, 0.0), _data([relic.id] as Array[StringName]))
		check_equal(foe.inventory.worn_count(relic.id), 1, "%s: worn from the start" % relic.id)
		check(foe.inventory.at_rest(), "%s: as its data made it" % relic.id)
		var effects: RelicEffects = foe.inventory.relic_effects()
		check(effects.same_as(RelicEffects.of([relic])), "%s: it does what it does" % relic.id)
		check_equal(fx.spells.relics_of(foe.caster_number()), effects.shaping, "%s: its spells are cast with it" % relic.id)
		check_equal(fx.combat.wards_of(foe), effects.wards, "%s: it is warded" % relic.id)
		check_equal(foe.hovers(), relic.hovers, "%s: whether it hovers" % relic.id)
		check(effects.stat_changes.is_empty() and effects.passes == 0 and not effects.walks_void, "%s: nothing of it is lost on an enemy" % relic.id)
		if relic.active_use != null:
			# Whoever drives it may use it: the use is on its body, not a seat's.
			check(relic.active_use.effect == null or relic.active_use.effect.refusal(foe) == "", "%s: it can use it" % relic.id)
	check(worked >= 5 and refused >= 3, "some of each: %d worked, %d refused" % [worked, refused])


func test_a_ward_it_wears_keeps_its_element_off_it() -> void:
	var hurt: Array[float] = []
	for relics: Array in [[], [&"ember_ward"]]:
		var data: EnemyBase = _data([] as Array[StringName])
		data.relics = Array(relics, TYPE_STRING_NAME, &"", null)
		data.max_health = 100.0
		var foe: Actor = fx.imp(Vector2(100.0, 0.0), data)
		fx.bus.floor_strike_requested.emit(-1, foe, &"fire", 10.0, 0)
		hurt.append(100.0 - foe.health.health)
	check(hurt[0] > 0.0 and hurt[1] == 0.0, "fire hurts one and not the other: %s" % [hurt])


func test_an_enemy_without_any_is_as_before() -> void:
	var foe: Actor = fx.imp(Vector2(100.0, 0.0), _data([] as Array[StringName]))
	check(foe.inventory.at_rest() and foe.inventory.relics().is_empty() and not foe.hovers(), "nothing worn")


## Whoever drives a foe (a seat possessing it) cannot drop the relics its data wears; one it took later goes.
func test_its_own_relics_are_not_dropped_by_its_driver() -> void:
	var body: Actor = fx.imp(Vector2(100.0, 100.0), _data([&"trailing_hem"] as Array[StringName]))
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	check_equal(body.inventory.drop(bag, &"trailing_hem"), Inventory.Refusal.NO_DROP, "its own stays")
	check(body.hovers(), "and it hovers still")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, &"trailing_hem", 1))
	check_equal(body.inventory.drop(bag, &"trailing_hem"), Inventory.Refusal.NONE, "one it took goes")
	check_equal(body.inventory.drop(bag, &"trailing_hem"), Inventory.Refusal.NO_DROP, "and no more")


func test_what_it_may_lay_is_checked() -> void:
	var known: Dictionary[StringName, RelicBase] = {&"trailing_hem": _registry().call(&"get_resource", &"relics", &"trailing_hem") as RelicBase}
	var data: EnemyBase = _data([&"trailing_hem"] as Array[StringName])
	data.relic_drops = {&"trailing_hem": 0.25} as Dictionary[StringName, float]
	check(data.relic_problems(known).is_empty(), "sound: %s" % data.relic_problems(known))
	data.relic_drops = {&"trailing_hem": 0.0, &"ember_ward": 0.5} as Dictionary[StringName, float]
	check_equal(data.relic_problems(known).size(), 2, "a chance of 0, and one it does not wear: %s" % data.relic_problems(known))


func test_wrong_relics_are_told() -> void:
	var known: Dictionary[StringName, RelicBase] = {}
	for found: Resource in _registry().call(&"get_all", &"relics"):
		known[(found as RelicBase).id] = found as RelicBase
	check_equal(_data([HEM] as Array[StringName]).relic_problems(known), PackedStringArray(), "the hem is fine")
	check_equal(_data([HEM] as Array[StringName], []).relic_problems(known), PackedStringArray(), "with no staff too")
	for bad: Array in [[&"no_such_relic", true], [&"void_step", true], [&"kindred_braid", true], [&"hollow_mantle", true], [&"echoing_bell", false]]:
		var data: EnemyBase = _data([bad[0]] as Array[StringName], ["bolt"] if bad[1] else [])
		check(data.relic_problems(known).size() == (1 if bad[0] != &"" else 0), "%s: %s" % [bad, data.relic_problems(known)])
	check_equal(_registry().call(&"validate_enemy_relics"), PackedStringArray(), "and every enemy's are sound")
