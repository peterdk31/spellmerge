extends "res://tests/support/suite.gd"
## The Grave Lantern (docs/milestones/graveyard.md, "Enemies"): it drifts behind the others over props
## and pits, mends the most hurt of them and hurts nobody; its flame burns low while its staff recharges.
## It never makes a fight endless: its heals come slower than any attack, and with nobody left to
## stand behind it comes to the wizards.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const LANTERN: EnemyBase = preload("res://content/enemies/grave_lantern/grave_lantern.tres")
const CUDGEL: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const DT: float = 1.0 / 60.0
## The most health a second one gives, and the most seconds a bot alone may take for a fight of two.
const MOST_MENDED: float = 2.5
const FIGHT_SECONDS: float = 60.0

var fx: AiFixture = null
var healed: Dictionary = {}


func before_each() -> void:
	healed = {}
	fx = AiFixture.new(root)
	fx.players[0].set_local_place(Vector2(220.0, 0.0))
	fx.bus.heal_dealt.connect(func(_by: int, target: Node, amount: float, _at: Vector2) -> void: healed[target] = float(healed.get(target, 0.0)) + amount)


func after_each() -> void:
	if fx != null:
		fx.free_all()
	fx = null


func _lantern(at: Vector2) -> Actor:
	return fx.enemy(LANTERN.scene, LANTERN, at)


## A teammate that stands where it is and can fight, with `share` of 100 health.
func _mate(at: Vector2, share: float) -> Actor:
	var body: Actor = fx.staffed_enemy([["bolt"]], at)
	body.mover.speed = 0.0
	body.health.max_health = 100.0
	body.health.reset(100.0 * share)
	return body


func test_its_data_is_what_was_planned() -> void:
	check_equal(LANTERN.problems(), PackedStringArray(), "sound")
	check_equal(LANTERN.biomes, [&"graveyard", &"castle"] as Array[StringName], "met in the graveyard, and astray in the wizard's castle")
	check_equal(LANTERN.staffs.size(), 1, "one staff")
	check_equal(LANTERN.staffs[0].uses, [StaffUses.HEAL_ALLY] as Array[StringName], "for mending")
	check(LANTERN.relic_drops.is_empty(), "it never lays the relic it hovers by")
	var body: Actor = _lantern(Vector2.ZERO)
	fx.run(body, 1)
	check(body.hovers(), "it hovers")
	var sense: CastSense = body.caster.next_cast_sense(0)
	check(sense.heals and not sense.harms(), "its cast heals and hurts nobody")
	check(sense.mana <= LANTERN.staffs[0].staff.max_mana, "a full pool pays for a cast: %.1f" % sense.mana)
	check(sense.mana * 2.0 > LANTERN.staffs[0].staff.max_mana, "and for one only")


func test_it_mends_the_hurt_one_and_no_faster_than_it_should() -> void:
	var mate: Actor = _mate(Vector2(80.0, 0.0), 0.2)
	_lantern(Vector2(-10.0, 0.0))
	var seconds: float = 20.0
	fx.run_all(int(seconds / AiFixture.STEP))
	var rate: float = float(healed.get(mate, 0.0)) / seconds
	check(rate > 0.8 and rate <= MOST_MENDED, "%.2f health a second" % rate)
	check_equal(healed.keys(), [mate], "nobody else is mended")


## Regression (the review): an elite's rolled card goes in front of its own, and with Homing its mends
## went to the wizards. It holds them while a wizard is near, and casts them with none in reach.
func test_an_elite_with_homing_never_mends_a_wizard() -> void:
	for far: float in [100.0, 900.0]:
		healed.clear()
		var mate: Actor = _mate(Vector2(200.0, 0.0), 0.2)
		fx.players[0].set_local_place(Vector2(far, 40.0))
		fx.players[0].health.reset(60.0)
		var elite := LANTERN.scene.instantiate() as Actor
		elite.data = LANTERN
		elite.elite_card = &"homing"
		fx.wire(elite)
		root.add_child(elite)
		elite.ticking = false
		elite.mover.speed = 0.0
		fx.enemies.append(elite)
		fx.run_all(80)
		check(elite.caster.next_cast_sense(0).homing, "its mend homes")
		check(not healed.has(fx.players[0]), "wizard at %.0f px: not mended" % far)
		check_equal(healed.has(mate), far > 500.0, "wizard at %.0f px: its teammate is mended only with no foe in reach" % far)
		elite.free()
		mate.free()
		fx.enemies.clear()


## Why it has no Homing card, as it was planned with: a homing shot bends to its caster's foes, so a
## homing heal aimed at the hurt one goes to the wizard beside its way. (Cast by hand: the AI holds it.)
func test_a_homing_heal_would_go_to_the_wizard() -> void:
	var got: Array[bool] = []
	for cards: Array in [["homing", "mend", "bolt"], ["bigger", "mend", "bolt"]]:
		healed.clear()
		var mate: Actor = _mate(Vector2(200.0, 0.0), 0.2)
		fx.players[0].set_local_place(Vector2(120.0, 26.0))
		fx.players[0].health.reset(60.0)
		var healer: Actor = fx.staffed_enemy([cards], Vector2.ZERO)
		healer.controller = null
		healer.aim = Vector2.RIGHT
		healer.mover.speed = 0.0
		check(healer.caster.cast(0), "%s: cast" % [cards])
		fx.run_all(40)
		got.append(healed.has(fx.players[0]))
		healer.free()
		mate.free()
		fx.enemies.clear()
	check_equal(got, [true, false], "Homing heals the wizard, its own cards do not")


func test_its_flame_burns_low_while_its_staff_recharges() -> void:
	_mate(Vector2(80.0, 0.0), 0.2)
	var body: Actor = _lantern(Vector2.ZERO)
	var flame := body.get_node(^"StaffFlame") as StaffFlame
	fx.run(body, 12)
	var most: float = flame.level
	var least: float = 1.0
	var again: float = 0.0
	var jump: float = 0.0
	for i in 160:
		var before: float = flame.level
		fx.run_all(1)
		jump = maxf(jump, absf(flame.level - before))
		least = minf(least, flame.level)
		if least < 0.6:
			again = maxf(again, flame.level)
	check(most > 0.95, "whole while it is ready: %.2f" % most)
	check(least < 0.6, "low once it has cast: %.2f" % least)
	check(again > 0.95, "and whole again: %.2f" % again)
	check(jump <= AiFixture.STEP / StaffFlame.EASE_SECONDS + 0.001, "never in one jump: %.2f" % jump)
	check(is_equal_approx(flame.lamp.level, flame.level) and is_equal_approx(flame.flame.self_modulate.a, flame.level), "its light goes with it")


## Its lantern swings on its hook, behind its crook, and its flame and the light it throws go with it.
func test_its_light_swings_with_its_lantern() -> void:
	var body: Actor = _lantern(Vector2.ZERO)
	var lantern := body.get_node(^"Sprite/Crook/Lantern") as StaffPart
	var flame := body.get_node(^"StaffFlame") as StaffFlame
	fx.run(body, 60)
	check(flame.lamp.get_parent() == lantern and flame.flame.get_parent() == lantern, "both hang in it")
	var rest: Vector2 = flame.lamp.global_position - body.global_position
	fx.combat.hit(fx.players[0].id, body, 0.5, Vector2.LEFT, 40.0)
	var swung: float = 0.0
	var moved: float = 0.0
	var apart: float = 0.0
	for i in 60:
		fx.run(body, 1)
		swung = maxf(swung, absf(rad_to_deg(lantern.rotation)))
		moved = maxf(moved, (flame.lamp.global_position - body.global_position).distance_to(rest))
		# The middle of the glass, where its glare is laid.
		apart = maxf(apart, (flame.flame.global_transform * flame.flame.offset).distance_to((lantern.get_node(^"Glare") as StaffPart).global_position))
	check(swung > 15.0, "it swings: %f degrees" % swung)
	check(moved > 3.0, "its light sways: %f px" % moved)
	check(apart < 1.0, "its flame is in the glass all the while: %f px off its middle" % apart)


func test_a_bot_ends_a_fight_whose_last_two_foes_are_lanterns() -> void:
	_fight([LANTERN.id, LANTERN.id])


func test_a_bot_ends_a_fight_where_one_mends_a_tomb_cudgel() -> void:
	_fight([LANTERN.id, CUDGEL.id])


## One bot with the starting staffs against `foes` in the real game, until they are down.
func _fight(foes: Array[StringName]) -> void:
	fx.free_all()
	fx = null
	var flow: Node = root.get_node(^"Flow")
	var tick: Node = root.get_node(^"Tick")
	flow.set(&"loading_enabled", false)
	flow.set(&"intro_enabled", false)
	flow.set(&"world_parent", root)
	var bot := BotScript.new()
	check(bot.join(0, BotScript.Mode.FIGHTER, root.get_node(^"PlayerInput"), flow), "the bot joins")
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(foes), RoomFight.new()]
	var map: BiomeMap = BiomeMaps.split(root.get_node(^"Registry"))
	map.room_kinds[2] = &"start"
	check(bool(flow.call(&"start_biome", 0, map, fights)), "the fight starts")
	(tick.get(&"sim") as Sim).run_seed = 7
	var mended: Array[float] = [0.0]
	var on_heal := func(_by: int, _target: Node, amount: float, _at: Vector2) -> void: mended[0] += amount
	EventBus.of(root).connect(&"heal_dealt", on_heal)
	var life := flow.get(&"life") as RoomLife
	var began: int = -1
	var took: float = INF
	for i in int((FIGHT_SECONDS + 30.0) / DT):
		tick.call(&"run", DT)
		if began < 0 and life.has(1, RoomLife.SEALED):
			began = i
		if began >= 0 and life.has(1, RoomLife.CLEARED):
			took = float(i - began) * DT
			break
	print("LANTERN FIGHT: %s in %.1f s, %.0f health mended" % [foes, took, mended[0]])
	check(began >= 0, "the bot walks into it")
	check(took <= FIGHT_SECONDS, "%s: over in %.1f s" % [foes, took])
	EventBus.of(root).disconnect(&"heal_dealt", on_heal)
	bot.leave()
	flow.call(&"stop_run")
	root.get_node(^"PlayerInput").call(&"leave", 0)
