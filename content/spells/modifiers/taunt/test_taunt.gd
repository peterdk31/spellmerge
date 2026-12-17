extends "res://tests/support/suite.gd"
## The Taunt card (content/spells/modifiers/taunt/; the owner, 2026-12-17): what the next carrier
## leaves behind draws the other teams' AIs to it. A body (a totem, a decoy) taunts itself; a thing
## with no body (a rune, a pool, a wall, a field, a portal, a black hole) leaves a lure on it for as
## long as it lasts (Entities). On what leaves nothing behind (a shot, a swing, a dash) it is wasted.
## `taunt, totem, bolt` is the decoy turret of old. Played in the card rules' small world.
const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")


func _card() -> ModifierBase:
	return load("res://content/spells/modifiers/taunt/taunt.tres") as ModifierBase


func _world(cards: Array[StringName]) -> World:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"taunt_test"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	return world


func test_the_card_is_a_taunt_modifier() -> void:
	var card: ModifierBase = _card()
	check(card != null, "taunt.tres loads as a modifier")
	if card == null:
		return
	check_equal(card.id, &"taunt", "its id is its folder")
	check_equal(card.behaviour, ModifierBase.Behaviour.TAUNT, "it taunts")
	check(card.description != "", "the builder says what it does")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_it_works_only_on_what_stays_behind() -> void:
	var arena := ArenaScript.new(root)
	for carrier: StringName in [&"rune", &"pool", &"wall", &"field", &"portal", &"black_hole", &"decoy"]:
		var kept: CompiledStaff = arena.install_cards(0, 0, [&"taunt", carrier])
		check(not kept.wasted.has(0), "taunt works on a %s" % carrier)
	for carrier: StringName in [&"bolt", &"beam", &"swing", &"dash", &"pulse", &"lob"]:
		var wasted: CompiledStaff = arena.install_cards(0, 0, [&"taunt", carrier])
		check(wasted.wasted.has(0), "taunt is wasted on a %s" % carrier)
		check(not StaffCompiler.card_works(_card(), carrier), "card_works says so too (%s)" % carrier)
	var turret: CompiledStaff = arena.install_cards(0, 0, [&"taunt", &"totem", &"bolt"])
	check(not turret.wasted.has(0), "with a totem it works on a bolt: the totem taunts")
	arena.free_all()


func test_a_taunting_totem_draws_and_a_plain_one_is_picked_last() -> void:
	for taunts: bool in [false, true]:
		var cards: Array[StringName] = [&"totem", &"bolt"]
		if taunts:
			cards.push_front(&"taunt")
		var world: World = _world(cards)
		# The foe stands nearer the wizard than the totem (planted ahead, +x), within the taunt's reach.
		var foe: Actor = world.add_enemy(&"F", Vector2(-60.0, 0.0)) as Actor
		world.press()
		world.run(0.1, 0.1)
		var totem: Actor = world.entities.body_of_kind(&"totem", world.wizard.id)
		check(totem != null, "a totem stands")
		var picked: Node2D = AIBrain.nearest_foe(foe, world.entities)
		if taunts:
			check_equal(picked, totem, "a taunting totem is the foe's first pick")
		else:
			check_equal(picked, world.wizard, "a plain totem is passed over for the wizard")
		world.free_all()


func test_a_totem_alone_is_still_a_target() -> void:
	var world: World = _world([&"totem", &"bolt"])
	var foe: Actor = world.add_enemy(&"F", Vector2(60.0, 0.0)) as Actor
	world.press()
	world.run(0.1, 0.1)
	var totem: Actor = world.entities.body_of_kind(&"totem", world.wizard.id)
	check(totem != null, "a totem stands")
	# The wizard leaves play (gone): the totem is the only foe left.
	world.wizard.leave_play()
	check_equal(AIBrain.nearest_foe(foe, world.entities), totem, "with no wizard, the totem is picked")
	world.free_all()


func test_a_taunting_rune_leaves_a_lure_on_it_while_it_lasts() -> void:
	var world: World = _world([&"taunt", &"rune"])
	var foe: Actor = world.add_enemy(&"F", Vector2(-80.0, 0.0)) as Actor
	world.press()
	world.run(0.1, 0.1)
	var lure: Actor = world.entities.body_of_kind(&"lure", world.wizard.id)
	check(lure != null, "a lure stands on the rune")
	if lure != null:
		check(lure.place().x > 0.0, "ahead, where the rune is (%s)" % lure.place())
		check(lure.hurtbox == null and lure.health == null, "no spell hits it and nothing hurts it")
		check_equal(AIBrain.nearest_foe(foe, world.entities), lure, "the foe picks it over the nearer wizard")
	var rune: CarrierCard = load("res://content/spells/carriers/rune/rune.tres") as CarrierCard
	world.run(rune.lifetime + 1.5, rune.lifetime + 1.5)
	check_equal(world.entities.count(&"lure", world.wizard.id), 0, "it went with the rune")
	world.free_all()


func test_a_plain_rune_leaves_no_lure() -> void:
	var world: World = _world([&"rune"])
	world.press()
	world.run(0.1, 0.1)
	check_equal(world.entities.count(&"lure"), 0, "no taunt, no lure")
	world.free_all()


func test_several_totems_are_all_passed_over_for_the_wizard() -> void:
	# Regression: the brain looked past one totem only, so a second hid the wizard behind it.
	var world: World = _world([&"totem", &"plus_two", &"bolt"])
	var foe: Actor = world.add_enemy(&"F", Vector2(90.0, 0.0)) as Actor
	world.press()
	world.run(0.1, 0.1)
	check_equal(world.entities.count(&"totem", world.wizard.id), 3, "three totems, all nearer the foe than the wizard")
	check_equal(AIBrain.nearest_foe(foe, world.entities), world.wizard, "the foe still picks the wizard")
	world.free_all()
