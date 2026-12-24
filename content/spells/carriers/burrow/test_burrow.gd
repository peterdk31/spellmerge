extends "res://tests/support/suite.gd"
## The Burrow card (content/spells/carriers/burrow/; the owner, 2026-12-24): a carrier that takes its caster under the
## ground, steered while its button is held, out of reach there, and strikes round where it comes up. Real actors, a
## real Combat (the card rules' world); the body's side is in `tests/gameplay/actor/test_tunnel.gd`.
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const COMBOS: Array[String] = ["burrow_up", "burrow_embers", "burrow_aftershock"]
const CARD: CarrierCard = preload("res://content/spells/carriers/burrow/burrow.tres")


## A world with the wizard's first staff `cards`, pressed once at the first step, and an enemy at each of `foes`.
func _world(cards: Array[StringName], foes: Array[Vector2] = []) -> World:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"digger"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	for at in foes:
		world.add_enemy(&"E", at)
	world.press()
	return world


## How often its caster came up, and the last step it was under.
func _watch(world: World, steps: int) -> Dictionary:
	var seen: Dictionary = {"ups": 0, "last": -1, "first": -1}
	world.bus.caster_move_finished.connect(func(_c: int, mode: StringName, _at: Vector2, _tag: int, _walled: bool) -> void:
		if mode == &"burrow":
			seen["ups"] += 1)
	for step in steps:
		world._later(step, func() -> void:
			if world.wizard.is_gone():
				seen["last"] = step
				if int(seen["first"]) < 0:
					seen["first"] = step)
	return seen


func test_the_card_is_a_valid_carrier() -> void:
	check_equal(CARD.carrier, &"burrow", "it is a burrow")
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])
	check(CARD.description.length() <= 90, "its words fit (%d)" % CARD.description.length())


func test_the_combos_exist() -> void:
	var found: Array = ComboFiles.read_all().map(func(combo: Dictionary) -> String: return combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_it_comes_up_by_itself_and_strikes_what_is_round_it() -> void:
	var world: World = _world([&"burrow"], [Vector2(24.0, 0.0), Vector2(110.0, 0.0)])
	var seen: Dictionary = _watch(world, 150)
	world.run(2.5, 2.5)
	check_equal(seen["ups"], 1, "it came up once")
	check(absf(float(seen["last"]) / 60.0 - CARD.lifetime) < 0.06, "after its card's time (step %s)" % seen["last"])
	check_equal(world.combat.health_of(world._bodies[1]), World.HEALTH - CARD.base_damage, "the enemy where it came up is struck once")
	check_equal(world.combat.health_of(world._bodies[2]), World.HEALTH, "the one farther off is not")
	world.free_all()


func test_it_can_be_hurt_digging_in_and_coming_up_but_not_below() -> void:
	var world: World = _world([&"burrow"])
	var seen: Array[float] = []
	for step: int in [4, 40, 100]:
		world.hurt_wizard_at(step, 2)
		world._later(step + 1, func() -> void: seen.append(World.HEALTH - world.combat.health_of(world.wizard)))
	world.run(2.5, 2.5)
	check_equal(seen, [2.0, 2.0, 4.0] as Array[float], "hurt going in, not below, and again as it comes up")
	world.free_all()


func test_nothing_keeps_it_below_past_its_cap() -> void:
	for cards: Array in [[&"slow", &"burrow"], [&"slow", &"slow", &"burrow"], [&"slow", &"reach", &"burrow"]]:
		var row: Array[StringName] = []
		row.assign(cards)
		var world: World = _world(row)
		var seen: Dictionary = _watch(world, 300)
		world.run(5.0, 5.0)
		check(float(seen["last"]) / 60.0 <= SpellLimits.BURROW_MOST + 0.04, "%s: up by %s s (step %s)" % [cards, SpellLimits.BURROW_MOST, seen["last"]])
		world.free_all()


func test_a_mirrored_one_is_one_way_under_and_strikes_twice() -> void:
	var world: World = _world([&"mirror", &"burrow"], [Vector2(20.0, 0.0)])
	var seen: Dictionary = _watch(world, 150)
	world.run(2.5, 2.5)
	check_equal(seen["ups"], 2, "both are told where it came up")
	check(float(seen["last"]) / 60.0 < CARD.lifetime + 0.06, "in one time under")
	check(world.combat.health_of(world._bodies[1]) < World.HEALTH - CARD.base_damage, "both strike")
	world.free_all()


func test_its_staff_rests_once_it_is_up_whatever_its_cards_take_off() -> void:
	var world: World = _world([&"faster_casting", &"faster_casting", &"faster_casting", &"burrow"])
	var left: Array[float] = []
	world.bus.caster_move_finished.connect(func(_c: int, _m: StringName, _at: Vector2, _tag: int, _w: bool) -> void:
		left.append(world.spells.cooldown_left(world.wizard.id, 0)))
	world._later(120, func() -> void: left.append(world.spells.cooldown_left(world.wizard.id, 0)))
	world.run(2.5, 2.5)
	check(left.size() == 2 and left[1] > 0.8, "it still waits a while after it is up: %s" % [left])
	world.free_all()


func test_its_timer_fires_from_where_it_comes_up() -> void:
	var world: World = _world([&"timer", &"burrow", &"bolt"], [Vector2(400.0, 0.0)])
	world.walk_at(1, 90, Vector2.RIGHT)
	var first: Array[Vector2] = []
	var ups: Array[Vector2] = []
	world.bus.caster_move_finished.connect(func(_c: int, _m: StringName, at: Vector2, _tag: int, _w: bool) -> void: ups.append(at))
	for step in range(90, 125):
		world._later(step, func() -> void:
			for slot in 8:
				if first.is_empty() and world.projectiles.is_alive(slot):
					first.append(world.projectiles.get_position_of(slot)))
	world.run(2.5, 2.5)
	check(not ups.is_empty() and ups[0].x > 120.0, "it went a way: %s" % [ups])
	check(not first.is_empty() and not ups.is_empty() and first[0].distance_to(ups[0]) < 60.0, "its bolt starts there: %s, up at %s" % [first, ups])
	world.free_all()


func test_its_timer_fires_as_it_comes_up() -> void:
	var world: World = _world([&"timer", &"burrow", &"bolt"], [Vector2(120.0, 0.0)])
	var shots: Array[int] = [0, 0]
	world._later(60, func() -> void: shots[0] = world.projectiles.get_count())
	for step in range(96, 112):
		world._later(step, func() -> void: shots[1] = maxi(shots[1], world.projectiles.get_count()))
	world.run(2.5, 2.5)
	check_equal(shots[0], 0, "nothing leaves it below")
	check(shots[1] > 0, "what waited leaves as it is up")
	world.free_all()
