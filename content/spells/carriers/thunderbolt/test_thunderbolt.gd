extends "res://tests/support/suite.gd"
## The Thunderbolt card (content/spells/carriers/thunderbolt/; the owner, 2026-12-20: "A lightning
## strike. It strikes from above"; docs/milestones/thunderbolt.md): a bolt from the sky onto its
## caster's own spot, at once, hurting every body round it, its caster too; the cards around it decide
## where it lands. Real actors, a real Combat and the real spell runtime (the card rules' world).
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const COMBOS: Array[String] = ["thunderbolt_homing_strike", "thunderbolt_storm", "thunderbolt_chain"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/thunderbolt/thunderbolt.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step (held with `hold`),
## an enemy at each of `foes`: [world, wizard, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = [], hold: bool = false) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"storm_staff"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var wizard: Actor = world.add_wizard(cards)
	var enemies: Array[Node2D] = []
	for at in foes:
		enemies.append(world.add_enemy(&"E", at))
	world.press(hold)
	return [world, wizard, enemies]


## The thunderbolt carrier of `world`'s runtime.
func _bolts(world: World) -> CarrierThunderbolt:
	return CarrierThunderbolt.of(world.spells)


## Where every strike of `world` landed (`carrier_ended` of the card), kept as they come.
func _strikes(world: World) -> Array[Vector2]:
	var struck: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"thunderbolt":
			struck.append(at))
	return struck


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "thunderbolt.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"thunderbolt", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"thunderbolt", "it is a thunderbolt")
	check(card.radius > 0.0 and card.lifetime > 0.0, "it has a circle and a look's time")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check_equal(card.end_cue, &"thunderbolt_strike", "it strikes with thunderbolt_strike")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_say_how_the_cards_meet_it() -> void:
	var bolt: Carrier = Carriers.of(&"thunderbolt")
	check(bolt.has(CarrierTraits.SKY), "it comes down from the sky")
	check(bolt.has(CarrierTraits.HIT) and bolt.has(CarrierTraits.STEERABLE) and bolt.has(CarrierTraits.REPEATING), "it hits, homing places it, hold repeats it")
	for tag: int in [CarrierTraits.PROJECTILE, CarrierTraits.RAY, CarrierTraits.OBJECT, CarrierTraits.ARC, CarrierTraits.GUARD, CarrierTraits.STAYS, CarrierTraits.DURATION, CarrierTraits.ATTACHED, CarrierTraits.FLIES]:
		check(not bolt.has(tag), "not tag %d" % tag)
	for works: int in [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.CHAIN, ModifierBase.Behaviour.HOLD, ModifierBase.Behaviour.ORBIT, ModifierBase.Behaviour.PENTA, ModifierBase.Behaviour.NOVA, ModifierBase.Behaviour.SKYFALL, ModifierBase.Behaviour.ECHO, ModifierBase.Behaviour.BLAST, ModifierBase.Behaviour.HEAVY, ModifierBase.Behaviour.PULL]:
		check(bolt.works(works), "behaviour %d works on it" % works)
	for wasted: int in [ModifierBase.Behaviour.BOUNCE, ModifierBase.Behaviour.RETURN, ModifierBase.Behaviour.GHOST, ModifierBase.Behaviour.SPIRAL, ModifierBase.Behaviour.STICKY, ModifierBase.Behaviour.LINGER, ModifierBase.Behaviour.PLOW, ModifierBase.Behaviour.MAGNET, ModifierBase.Behaviour.GROWTH, ModifierBase.Behaviour.ZAP, ModifierBase.Behaviour.SHIELD, ModifierBase.Behaviour.DEFLECT, ModifierBase.Behaviour.TAUNT]:
		check(not bolt.works(wasted), "behaviour %d is wasted on it" % wasted)
	for fires: int in [TriggerBase.Event.HIT, TriggerBase.Event.KILL, TriggerBase.Event.EXPIRE]:
		check(bolt.fires(fires), "event %d fires on it" % fires)
	for silent: int in [TriggerBase.Event.NEAR, TriggerBase.Event.HURT, TriggerBase.Event.ANY_CAST, TriggerBase.Event.TIMER, TriggerBase.Event.RECAST, TriggerBase.Event.WALL, TriggerBase.Event.BLOCK]:
		check(not bolt.fires(silent), "event %d is wasted on it" % silent)


func test_it_strikes_its_caster_s_spot_at_once_hurting_its_caster_too() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"thunderbolt"], [Vector2(card.radius * 0.6, 0.0), Vector2(card.radius + 30.0, 0.0)])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemies: Array[Node2D] = made[2]
	var struck: Array[Vector2] = _strikes(world)
	world.run(1.0, 1.0)
	check_equal(struck.size(), 1, "it strikes once")
	check(not struck.is_empty() and struck[0].distance_to(Vector2.ZERO) < 1.0, "on its caster's spot (%s)" % [struck])
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH - card.base_damage, "the enemy in its circle is struck once")
	check_equal(world.combat.health_of(enemies[1]), World.HEALTH, "one past its circle is not")
	check(world.combat.health_of(wizard) < World.HEALTH, "its caster is struck too (the owner: \"Hurts its caster\")")
	world.free_all()


func test_its_row_lasts_its_look_s_time_then_ends() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"thunderbolt"])
	var world: World = made[0]
	var on: Array[int] = [0]
	for step in 60:
		world._later(step, func() -> void:
			if _bolts(world).bolt_count() > 0:
				on[0] += 1)
	world.run(1.0, 1.0)
	check(absf(float(on[0]) / 60.0 - card.lifetime) <= 2.0 / 60.0, "on for its lifetime (%d steps)" % on[0])
	check_equal(_bolts(world).bolt_count(), 0, "and over after it")
	world.free_all()


func test_added_shots_stack_on_one_spot_each_with_the_whole_damage() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"plus_three", &"thunderbolt"], [Vector2(card.radius * 0.5, 0.0)])
	var world: World = made[0]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	var struck: Array[Vector2] = _strikes(world)
	var stacks: Array[int] = []
	for step in 40:
		world._later(step, func() -> void:
			var bolts: CarrierThunderbolt = _bolts(world)
			if stacks.is_empty():
				for at in 16:
					if bolts.bolt_on(at):
						stacks.append(bolts.bolt_stack(at)))
	world.run(1.0, 1.0)
	check_equal(struck.size(), 1, "one strike shown")
	check_equal(stacks, [4] as Array[int], "one row, four bolts stacked")
	check(world.combat.health_of(enemy) < World.HEALTH - card.base_damage * 2.0, "each bolt struck (%s)" % world.combat.health_of(enemy))
	world.free_all()


func test_a_homing_strike_lands_on_the_nearest_foe_in_reach() -> void:
	var near := Vector2(70.0, -40.0)
	var far := Vector2(-120.0, 60.0)
	var made: Array = _world([&"homing", &"thunderbolt"], [far, near])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemies: Array[Node2D] = made[2]
	var struck: Array[Vector2] = _strikes(world)
	world.run(1.0, 1.0)
	check(not struck.is_empty() and struck[0].distance_to(near) < 1.0, "on the nearest foe (%s)" % [struck])
	check(world.combat.health_of(enemies[1]) < World.HEALTH, "which it struck")
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH, "not the far one")
	check_equal(world.combat.health_of(wizard), World.HEALTH, "nor its caster, far from the strike")
	world.free_all()


func test_reach_is_wasted_alone_and_stretches_homing_beside_it() -> void:
	# The owner, 2026-12-20: Reach stretches Homing's reach, Chain's reach and the Orbit ring.
	var bolt: Carrier = Carriers.of(&"thunderbolt")
	var reach: ModifierBase = load("res://content/spells/modifiers/reach/reach.tres") as ModifierBase
	var homing: ModifierBase = load("res://content/spells/modifiers/homing/homing.tres") as ModifierBase
	check(not StaffCompiler.card_works(reach, &"thunderbolt"), "alone it is wasted: nothing of its own to stretch")
	check_equal(bolt.numbers_with_cards().get(CarrierNumbers.REACH, []), [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.CHAIN, ModifierBase.Behaviour.ORBIT], "it counts with homing, chain or orbit")
	# A foe past Homing's reach, inside it stretched.
	var foe := Vector2(homing.behaviour_reach * (1.0 + (reach.reach_mult - 1.0) * 0.5), 0.0)
	for stretched: bool in [false, true]:
		var cards: Array[StringName] = [&"homing", &"thunderbolt"]
		if stretched:
			cards = [&"reach", &"homing", &"thunderbolt"]
		var made: Array = _world(cards, [foe])
		var world: World = made[0]
		var enemy: Node2D = (made[2] as Array[Node2D])[0]
		world.run(1.0, 1.0)
		check_equal(world.combat.health_of(enemy) < World.HEALTH, stretched, "the far foe is struck only with Reach (%s)" % stretched)
		world.free_all()


func test_chain_strikes_again_from_the_sky_on_the_next_foe_the_next_step() -> void:
	var card: CarrierCard = _card()
	var first := Vector2(card.radius * 0.5, 0.0)
	var second := Vector2(80.0, 30.0)
	var made: Array = _world([&"chain", &"thunderbolt"], [first, second])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	var struck: Array[Vector2] = _strikes(world)
	world.run(1.0, 1.0)
	check(struck.size() >= 2, "it struck twice (%s)" % [struck])
	if struck.size() >= 2:
		check(struck[1].distance_to(second) < 1.0, "the second on the next foe")
	check(world.combat.health_of(enemies[1]) < World.HEALTH, "which it struck")
	world.free_all()


func test_nova_lands_its_bolts_on_a_ring_round_its_caster() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"nova", &"thunderbolt"])
	var world: World = made[0]
	var struck: Array[Vector2] = _strikes(world)
	world.run(1.0, 1.0)
	check_equal(struck.size(), 8, "eight strikes")
	for at in struck:
		check(absf(at.length() - card.radius * CarrierThunderbolt.NOVA_OUT) < 1.0, "each one strike-width out (%s)" % at)
	world.free_all()


## Many rows struck in one step (a Nova's eight spots, each with +3's four bolts): each spot's bolts
## stack on its own row, found among the rows struck that step (`_stacked`, which looks among those
## alone: the owner, 2026-12-20, "Like 100, 200, 500?"), never on another spot's.
func test_a_nova_s_spots_each_stack_their_own_bolts() -> void:
	var made: Array = _world([&"plus_three", &"nova", &"thunderbolt"])
	var world: World = made[0]
	var struck: Array[Vector2] = _strikes(world)
	var stacks: Array[int] = []
	var spots: Array[Vector2] = []
	for step in 40:
		world._later(step, func() -> void:
			var bolts: CarrierThunderbolt = _bolts(world)
			if stacks.is_empty() and bolts.bolt_count() > 0:
				for at in 64:
					if bolts.bolt_on(at):
						stacks.append(bolts.bolt_stack(at))
						spots.append(bolts.bolt_spot(at)))
	world.run(1.0, 1.0)
	check_equal(struck.size(), 8, "one strike shown a spot")
	check_equal(stacks, [4, 4, 4, 4, 4, 4, 4, 4] as Array[int], "eight rows, four bolts stacked on each")
	for n in spots.size():
		for m in range(n + 1, spots.size()):
			check(spots[n].distance_to(spots[m]) > 1.0, "rows %d and %d are on two spots" % [n, m])
	world.free_all()


func test_held_it_strikes_again_each_time_the_last_bolt_is_over() -> void:
	var made: Array = _world([&"hold", &"thunderbolt"], [], true)
	var world: World = made[0]
	var struck: Array[Vector2] = _strikes(world)
	world.run(2.0, 2.0)
	check(struck.size() >= 3, "a storm: it struck again and again (%d)" % struck.size())
	world.free_all()


func test_an_enemy_s_wind_up_shows_a_ring_where_it_strikes() -> void:
	var card: CarrierCard = _card()
	var bolt: Carrier = Carriers.of(&"thunderbolt")
	var spell := CompiledSpell.new()
	spell.radius = card.radius
	check_equal(bolt.landing_radius(spell), card.radius, "a ring as wide as it strikes, round its feet")
	spell.homing_range = 100.0
	check_equal(bolt.landing_radius(spell), 0.0, "none for a homing one, whose spot its cast picks")
