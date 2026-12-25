extends "res://tests/support/suite.gd"
## The Totem card (content/spells/modifiers/totem/; the owner, 2026-12-17; core/spells/totem.gd):
## `totem, X` plants a totem a step ahead, and the totem casts X with the rest of the spell's cards at
## the nearest foe, at its staff's pace, for 4 s. It breaks after 3 of the other teams' hits whatever
## their damage, and its own side's spells pass through it. Played in the card rules' small world
## (the real Spells, projectile manager, Combat, Entities and actors).
const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")


func _card() -> ModifierBase:
	return load("res://content/spells/modifiers/totem/totem.tres") as ModifierBase


## A world with the wizard pressing `cards` once (aiming along +x) and a still enemy at `enemy_at`:
## [world, wizard, enemy].
func _world(cards: Array[StringName], enemy_at: Vector2) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"totem_test"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var wizard: Actor = world.add_wizard(cards)
	var enemy: Node2D = world.add_enemy(&"E", enemy_at)
	world.press()
	return [world, wizard, enemy]


## The damage `target` took over the world's run so far (counted from now by the caller).
func _count_damage(world: World, target: Node) -> Array[float]:
	var got: Array[float] = [0.0]
	world.bus.damage_dealt.connect(func(_by: int, hit: Node, amount: float, _at: Vector2) -> void:
		if hit == target:
			got[0] += amount)
	return got


func test_the_card_is_a_totem_modifier() -> void:
	var card: ModifierBase = _card()
	check(card != null, "totem.tres loads as a modifier")
	if card == null:
		return
	check_equal(card.id, &"totem", "its id is its folder")
	check_equal(card.behaviour, ModifierBase.Behaviour.TOTEM, "it plants a totem")
	check(card.mana_add > 0.0, "it has a cost of its own")
	check(card.description != "", "the builder says what it does")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_it_costs_its_own_mana_and_the_added_shots_are_totems() -> void:
	var arena := ArenaScript.new(root)
	var plain: CompiledStaff = arena.install_cards(0, 0, [&"bolt"])
	var with: CompiledStaff = arena.install_cards(0, 1, [&"totem", &"bolt"])
	var more: CompiledStaff = arena.install_cards(0, 2, [&"totem", &"plus_two", &"bolt"])
	check(is_equal_approx(with.casts[0].mana, plain.casts[0].mana + _card().mana_add), "the bolt's mana and the totem's own (%s)" % with.casts[0].mana)
	var spell: CompiledSpell = more.casts[0].group.spells[0]
	check_equal(spell.totems, 3, "+2 makes two more totems")
	check_equal(spell.shots, 1, "and each totem's bolt is one shot")
	arena.free_all()


func test_a_hold_keeps_the_totem_until_its_staff_is_pressed_again() -> void:
	# The owner, 2026-12-17: "Yes, stays until pressed".
	var arena := ArenaScript.new(root)
	var compiled: CompiledStaff = arena.install_cards(0, 0, [&"totem", &"hold", &"bolt"])
	check(not compiled.wasted.has(1), "hold works with a totem (%s)" % [compiled.wasted])
	arena.free_all()
	var made: Array = _world([&"totem", &"hold", &"bolt"], Vector2(200.0, 0.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.run(SpellLimits.TOTEM_SECONDS + 2.0, SpellLimits.TOTEM_SECONDS + 2.0)
	check_equal(world.entities.count(&"totem", wizard.id), 1, "it still stands past its 4 s")
	world.press()
	world.run(0.5, 0.5)
	check_equal(world.entities.count(&"totem", wizard.id), 0, "pressed again, it is gone")
	world.free_all()


func test_a_totem_is_planted_ahead_and_casts_at_its_foe_again_and_again() -> void:
	# The enemy stands off the wizard's aim: only a bolt aimed at it, from the totem, finds it.
	var made: Array = _world([&"totem", &"bolt"], Vector2(60.0, 140.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemy: Node2D = made[2]
	var hurt: Array[float] = _count_damage(world, enemy)
	world.run(0.1, 0.1)
	var totem: Actor = world.entities.body_of_kind(&"totem", wizard.id)
	check(totem != null, "a totem stands")
	if totem != null:
		check(totem.place().x > 0.0 and absf(totem.place().y) < 2.0, "a step ahead along the aim (%s)" % totem.place())
		check_equal(totem.target_rank, Actor.RANK_SHUNNED, "the other teams pick it last")
		check(totem.allies_pass, "its own side's spells pass through it")
	world.run(3.0, 3.0)
	var bolt: float = (load("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard).base_damage
	check(hurt[0] >= bolt * 3.0, "its bolts went at the foe off the line, again and again (%s)" % hurt[0])
	world.run(1.5, 1.5)
	check_equal(world.entities.count(&"totem", wizard.id), 0, "it crumbled after its 4 s")
	world.free_all()


func test_more_shots_plant_more_totems() -> void:
	var made: Array = _world([&"totem", &"plus_two", &"bolt"], Vector2(200.0, 0.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.run(0.1, 0.1)
	check_equal(world.entities.count(&"totem", wizard.id), 3, "three totems")
	world.free_all()


func test_a_totem_swings_a_melee_carrier_itself() -> void:
	# A scythe's reach is short: the enemy stands by the totem, out of the wizard's reach.
	var made: Array = _world([&"totem", &"scythe"], Vector2(46.0, 0.0))
	var world: World = made[0]
	var enemy: Node2D = made[2]
	var hurt: Array[float] = _count_damage(world, enemy)
	world.run(2.0, 2.0)
	check(hurt[0] > 0.0, "the totem's scythe struck the enemy beside it (%s)" % hurt[0])
	world.free_all()


func test_a_totem_with_a_dash_moves_itself() -> void:
	var made: Array = _world([&"totem", &"dash"], Vector2(240.0, 0.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.run(0.1, 0.1)
	var totem: Actor = world.entities.body_of_kind(&"totem", wizard.id)
	check(totem != null, "a totem stands")
	if totem == null:
		world.free_all()
		return
	var planted: Vector2 = totem.place()
	var stood: Vector2 = wizard.place()
	world.run(1.0, 1.0)
	check(totem.place().x > planted.x + 40.0, "the totem dashed toward its foe (%s to %s)" % [planted, totem.place()])
	check(wizard.place().is_equal_approx(stood), "the wizard stayed (%s)" % wizard.place())
	world.free_all()


func test_own_spells_pass_and_three_foe_hits_break_it() -> void:
	var made: Array = _world([&"totem", &"rune"], Vector2(300.0, 0.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.run(0.1, 0.1)
	var totem: Actor = world.entities.body_of_kind(&"totem", wizard.id)
	check(totem != null, "a totem stands")
	if totem == null:
		world.free_all()
		return
	check(world.projectiles.passes_target(wizard.id, totem) or world.projectiles.hits_of(wizard.id) & world.projectiles.own_post(wizard.id) == 0, "the wizard's spells leave its side's posts out")
	var foe: int = world.table.open(World.ActorsScript.TEAM_ENEMIES, World.ActorsScript.RAMP_ENEMY)
	# A wizard's hit does nothing to it; each of a foe's takes one of its three, whatever its damage.
	check(not world.combat.hit(wizard.id, totem, 50.0), "the wizard's own hit passes")
	world.combat.hit(foe, totem, 0.5)
	world.combat.hit(foe, totem, 200.0)
	check(totem.health != null and is_equal_approx(totem.health.health, 1.0), "two hits took two of three (%s)" % (totem.health.health if totem.health != null else -1.0))
	world.combat.hit(foe, totem, 1.0)
	world.run(0.1, 0.1)
	check_equal(world.entities.count(&"totem", wizard.id), 0, "the third broke it")
	world.free_all()


func test_an_echo_of_a_totems_cast_casts_and_plants_no_other() -> void:
	# Regression: the echo of a totem's bolt came back through the cast and planted a totem of its own.
	var made: Array = _world([&"totem", &"echo", &"bolt"], Vector2(200.0, 0.0))
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemy: Node2D = made[2]
	var hurt: Array[float] = _count_damage(world, enemy)
	var planted: Array[int] = [0]
	world.bus.entity_spawn_requested.connect(func(_actor: int, kind: StringName, _at: Vector2, _seconds: float, _tag: int) -> void:
		if kind == &"totem":
			planted[0] += 1)
	world.run(2.0, 2.0)
	check_equal(planted[0], 1, "the press planted one totem, and its echoed bolts none")
	check_equal(world.entities.count(&"totem", wizard.id), 1, "one totem stands")
	check(hurt[0] > 0.0, "its bolts and their echoes hit (%s)" % hurt[0])
	world.free_all()
