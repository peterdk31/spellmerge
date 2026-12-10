extends "res://tests/support/suite.gd"
## The Leap card (content/spells/carriers/leap/; the owner, 2026-11-30): a carrier that jumps its
## caster a fixed distance the way its body walks (along the aim standing), out of reach while it is
## in the air, and strikes round where it lands. Real actors, a real Mover and a real Combat (the card
## rules' world); the Mover's side of the jump is in `tests/gameplay/actor/test_actor_mover.gd`.
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const COMBOS: Array[String] = ["leap_slam_down", "leap_shockwave", "leap_pounce"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/leap/leap.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step, and an enemy at
## each of `foes`: [world, wizard, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = []) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"leaper"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var wizard: Actor = world.add_wizard(cards)
	var enemies: Array[Node2D] = []
	for at in foes:
		enemies.append(world.add_enemy(&"E", at))
	world.press()
	return [world, wizard, enemies]


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "leap.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"leap", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"leap", "it is a leap")
	check(card.ray_length > 0.0 and card.speed > 0.0 and card.radius > 0.0, "it has a distance, a speed and a landing")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check_equal(card.shown_cue, &"leap_start", "it leaves the floor with leap_start")
	check_equal(card.end_cue, &"leap_land", "it lands with leap_land")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_a_cast_jumps_the_card_s_distance_and_is_in_the_air_meanwhile() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"leap"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var start: Vector2 = wizard.place()
	var asked: Array = []
	world.bus.caster_move_requested.connect(func(_actor: int, mode: StringName, move: Vector2, seconds: float, _tag: int) -> void:
		asked.append([mode, move, seconds]))
	var in_air: Array[int] = [0]
	var highest: Array[float] = [0.0]
	for step in 60:
		world.at_step[step] = [func() -> void:
			if wizard.is_airborne():
				in_air[0] += 1
				highest[0] = maxf(highest[0], wizard.air_height())]
	world.run(1.0, 1.0)
	check_equal(asked.size(), 1, "one move is asked")
	if not asked.is_empty():
		check_equal(asked[0][0], &"leap", "a leap")
		check(absf((asked[0][1] as Vector2).length() - card.ray_length) < 0.5, "the card's distance")
		check(absf(float(asked[0][2]) - card.ray_length / card.speed) < 0.001, "its time is its distance at its speed")
	check(absf(wizard.place().distance_to(start) - card.ray_length) < 1.0, "it lands the card's distance away (%s)" % wizard.place().distance_to(start))
	check(in_air[0] >= 25, "it is in the air for its jump (%d steps)" % in_air[0])
	check(not wizard.is_airborne(), "and back on the floor after it")
	check(absf(highest[0] - AirRules.peak(card.ray_length / card.speed)) < 2.0, "its arc peaks where one gravity puts it (%s)" % highest[0])
	world.free_all()


func test_a_longer_jump_is_a_higher_one() -> void:
	# The owner, 2026-11-30: "slower leaps, simply jump higher, they dont move slower".
	check(AirRules.peak(0.96) > AirRules.peak(0.48) * 3.9, "twice the time in the air is four times the height")
	check_equal(AirRules.height_at(0.48, 0.0), 0.0, "it leaves from the floor")
	check_equal(AirRules.height_at(0.48, 1.0), 0.0, "and lands on it")
	check(AirRules.height_at(0.48, 0.25) > AirRules.peak(0.48) * 0.7, "a quarter in, it is three quarters up: no floating start")


func test_nothing_hurts_it_in_the_air_and_a_hit_before_or_after_does() -> void:
	var made: Array = _world([&"leap"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var seen: Array[float] = []
	# Its wind-up is 0.12 s and its jump 0.48 s at 60 steps a second: step 3 is before, 20 in the air.
	world.hurt_wizard_at(3, 2)
	world._later(4, func() -> void: seen.append(world.combat.health_of(wizard)))
	world.hurt_wizard_at(20, 2)
	world._later(21, func() -> void:
		seen.append(world.combat.health_of(wizard))
		check(wizard.is_airborne(), "it is in the air at the second hit"))
	world.hurt_wizard_at(50, 2)
	world._later(51, func() -> void: seen.append(world.combat.health_of(wizard)))
	world.run(1.0, 1.0)
	check_equal(seen.size(), 3, "three hits were tried")
	if seen.size() == 3:
		check_equal(seen[0], World.HEALTH - 2.0, "a hit before it leaves the floor hurts")
		check_equal(seen[1], World.HEALTH - 2.0, "a hit while it is in the air does not")
		check_equal(seen[2], World.HEALTH - 4.0, "a hit after it has landed hurts again")
	world.free_all()


func test_shots_fly_past_it_in_the_air() -> void:
	# An enemy's bolt along the jump's way: it would meet the wizard mid-jump.
	var made: Array = _world([&"leap"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.add_enemy(&"shooter", Vector2(260.0, 0.0), World.HEALTH, [&"bolt"] as Array[StringName], Vector2.LEFT)
	var shots: Array[int] = [0]
	for step in 72:
		world._later(step, func() -> void: shots[0] = maxi(shots[0], world.projectiles.get_count()))
	world.run(1.2, 1.2)
	check(shots[0] >= 1, "the enemy's bolt flew")
	check_equal(world.combat.health_of(wizard), World.HEALTH, "and passed under it")
	world.free_all()


func test_it_strikes_round_where_it_lands_and_not_what_it_flies_over() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"leap"], [Vector2(card.ray_length + 14.0, 10.0), Vector2(card.ray_length * 0.5, 0.0), Vector2(card.ray_length + card.radius + 60.0, 0.0)])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	world.run(1.2, 1.2)
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH - card.base_damage, "the enemy where it lands is struck once, for the card's damage")
	check_equal(world.combat.health_of(enemies[1]), World.HEALTH, "the enemy it flew over is not")
	check_equal(world.combat.health_of(enemies[2]), World.HEALTH, "nor one past its landing's reach")
	world.free_all()


func test_its_blast_hits_its_caster_too_where_it_lands() -> void:
	# Every blast hits whoever is there (docs/CARRIERS.md): the body is back on the floor first.
	var made: Array = _world([&"blast", &"leap"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	# Not as it leaves the floor: only where it comes down.
	world._later(20, func() -> void: check_equal(world.combat.health_of(wizard), World.HEALTH, "unhurt while it is up"))
	world.run(1.2, 1.2)
	check(world.combat.health_of(wizard) < World.HEALTH, "its own blast hurt it (health %s)" % world.combat.health_of(wizard))
	world.free_all()


func test_a_homing_leap_lands_on_a_target_in_reach_and_strikes_it() -> void:
	var made: Array = _world([&"homing", &"leap"], [Vector2(60.0, -70.0)])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	world.run(1.2, 1.2)
	check(world.combat.health_of(enemy) < World.HEALTH, "its landing struck the target")
	check(wizard.place().distance_to(enemy.global_position) < 40.0, "it landed beside it (%s px)" % wizard.place().distance_to(enemy.global_position))
	world.free_all()


func test_what_it_fires_where_it_lands_is_cast_from_there() -> void:
	var card: CarrierCard = _card()
	# Past the landing's own reach, inside a pulse's from the landing.
	var made: Array = _world([&"on_expire", &"leap", &"pulse"], [Vector2(card.ray_length + card.radius + 12.0, 0.0)])
	var world: World = made[0]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	world.run(2.0, 2.0)
	check(world.combat.health_of(enemy) < World.HEALTH, "the pulse from the landing reached it")
	world.free_all()


## A leap's landing knock is a shove (open-world OW5b, `floor_shoved`: a heavy block slides a cell).
func test_its_landing_shoves() -> void:
	var made: Array = _world([&"leap"])
	var world: World = made[0]
	var shoves: Array[int] = [0]
	world.bus.floor_shoved.connect(func(_caster: int, _at: Vector2, _radius: float, _pull: bool, _tag: int) -> void:
		shoves[0] += 1)
	world.run(1.0, 1.0)
	check_equal(shoves[0], 1, "one shove where it landed")
	world.free_all()
