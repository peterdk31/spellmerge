extends "res://tests/support/suite.gd"
## The Lob card (content/spells/carriers/lob/; the owner, 2026-12-16): a shot thrown in an arc over
## bodies and walls, touching nothing on its way, that bursts round where it lands. Real actors, a real
## Combat and the real spell runtime (the card rules' world).
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")

const COMBOS: Array[String] = ["lob_over_cover", "lob_homing_drop", "lob_skipping_stone"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/lob/lob.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step, an enemy at each of
## `foes` and a wall for each of `walls`: [world, wizard, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = [], walls: Array[Rect2] = []) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"lobber"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var wizard: Actor = world.add_wizard(cards)
	for rect in walls:
		world.add_wall(rect)
	var enemies: Array[Node2D] = []
	for at in foes:
		enemies.append(world.add_enemy(&"E", at))
	world.press()
	return [world, wizard, enemies]


## The lob carrier of `world`'s runtime.
func _lobs(world: World) -> CarrierLob:
	return CarrierLob.of(world.spells)


## The first lob in the air of `world` (its row), or -1.
func _first(world: World) -> int:
	var lobs: CarrierLob = _lobs(world)
	for at in 64:
		if lobs.lob_on(at):
			return at
	return -1


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "lob.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"lob", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"lob", "it is a lob")
	check(card.ray_length > 0.0 and card.speed > 0.0 and card.radius > 0.0, "it has a throw, a speed and a burst")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check_equal(card.end_cue, &"lob_burst", "it bursts with lob_burst")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_say_how_the_cards_meet_it() -> void:
	var lob: Carrier = Carriers.of(&"lob")
	check(lob.has(CarrierTraits.ARC), "it is thrown in an arc")
	check(not lob.has(CarrierTraits.PROJECTILE), "not a shot on the ground: it meets no wall")
	check(not lob.has(CarrierTraits.GUARD), "nothing in the air meets a shot")
	check(lob.works(ModifierBase.Behaviour.BOUNCE), "bounce hops it on")
	check(lob.works(ModifierBase.Behaviour.HOMING), "homing throws it onto a target")
	check(not lob.works(ModifierBase.Behaviour.GHOST), "ghost does nothing: it flies over walls already")
	check(lob.works(ModifierBase.Behaviour.RETURN), "return throws it back to its caster")
	check(not lob.fires(TriggerBase.Event.WALL), "it never meets a wall")


func test_it_lands_its_throw_away_after_its_time_in_the_air() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"lob"])
	var world: World = made[0]
	var seen: Array = []
	var landed: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"lob":
			landed.append(at))
	for step in 80:
		world._later(step, func() -> void:
			var at: int = _first(world)
			if at >= 0:
				seen.append([_lobs(world).lob_ground(at), _lobs(world).lob_landing(at)]))
	world.run(1.4, 1.4)
	check(seen.size() >= 30, "it is in the air for its throw (%d steps)" % seen.size())
	check_equal(landed.size(), 1, "it lands once")
	if seen.is_empty() or landed.is_empty():
		world.free_all()
		return
	var from: Vector2 = seen[0][0]
	check(absf(from.distance_to(landed[0]) - card.ray_length) < 4.0, "its throw's length away (%s)" % from.distance_to(landed[0]))
	check(absf(float(seen.size()) / 60.0 - card.ray_length / card.speed) < 0.05, "for its distance at its speed (%s s)" % (float(seen.size()) / 60.0))
	check_equal(_lobs(world).lob_count(), 0, "and is over after it")
	world.free_all()


func test_it_bursts_where_it_lands_and_hits_nothing_on_its_way() -> void:
	var card: CarrierCard = _card()
	var land: float = card.ray_length + 8.0
	var made: Array = _world([&"lob"], [Vector2(land, 10.0), Vector2(land * 0.4, 0.0), Vector2(land + card.radius + 40.0, 0.0)], [Rect2(land * 0.6, -80.0, 12.0, 160.0)])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	world.run(1.4, 1.4)
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH - card.base_damage, "the enemy behind the wall where it lands is struck once")
	check_equal(world.combat.health_of(enemies[1]), World.HEALTH, "the enemy it flew over is not")
	check_equal(world.combat.health_of(enemies[2]), World.HEALTH, "nor one past its burst")
	world.free_all()


func test_shots_and_shields_never_meet_it_in_the_air() -> void:
	var card: CarrierCard = _card()
	# An enemy's stream of bolts along its throw: a shot on the ground would meet them.
	var made: Array = _world([&"lob"], [Vector2(card.ray_length + 6.0, 0.0)])
	var world: World = made[0]
	world.add_enemy(&"shooter", Vector2(card.ray_length * 0.5, 0.0), World.HEALTH, [&"shield", &"bolt"] as Array[StringName], Vector2.LEFT, true)
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	world.run(1.4, 1.4)
	check(world.combat.health_of(enemy) < World.HEALTH, "it came down past the shielded bolts and burst")
	world.free_all()


func test_a_homing_lob_comes_down_on_a_target_in_reach() -> void:
	var foe := Vector2(60.0, -70.0)
	var made: Array = _world([&"homing", &"lob"], [foe])
	var world: World = made[0]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	var landed: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		landed.append(at))
	world.run(1.4, 1.4)
	check(world.combat.health_of(enemy) < World.HEALTH, "its burst struck the target")
	check(not landed.is_empty() and landed[0].distance_to(foe) < 8.0, "on it (%s)" % [landed])
	world.free_all()


func test_bounce_hops_it_on_and_each_landing_bursts() -> void:
	var card: CarrierCard = _card()
	var bounce: SpellComponent = load("res://content/spells/modifiers/bounce/bounce.tres") as SpellComponent
	var made: Array = _world([&"bounce", &"lob"])
	var world: World = made[0]
	var landed: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		landed.append(at))
	world.run(2.5, 2.5)
	check_equal(landed.size(), 1 + roundi(bounce.behaviour_strength), "it lands once, then once a bounce")
	var hop: float = card.ray_length
	for n in range(1, landed.size()):
		hop *= CarrierLob.HOP_SHARE
		check(absf(landed[n - 1].distance_to(landed[n]) - hop) < 1.0, "each hop is a share of the one before (%s)" % landed[n - 1].distance_to(landed[n]))
		check(landed[n].x > landed[n - 1].x, "on the way it flew")
	world.free_all()


## Runs `world` for `seconds`, keeping where each lob came down (`carrier_ended`) and its shadow
## each step while one is in the air: [landings, shadows].
func _watch(world: World, seconds: float) -> Array:
	var landed: Array[Vector2] = []
	var shadows: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"lob":
			landed.append(at))
	for step in roundi(seconds * 60.0):
		world._later(step, func() -> void:
			var at: int = _first(world)
			if at >= 0:
				shadows.append(_lobs(world).lob_ground(at)))
	world.run(seconds, seconds)
	return [landed, shadows]


## True when no step of `shadows` moves farther than a lob of `card` flies in a step (and a little):
## its arc never jumps, a landing and the throw on from it included.
func _never_jumps(shadows: Array[Vector2], card: CarrierCard) -> bool:
	for n in range(1, shadows.size()):
		if shadows[n - 1].distance_to(shadows[n]) > card.speed / 60.0 + 1.0:
			return false
	return true


func test_return_throws_it_back_to_its_caster_and_it_bursts_there() -> void:
	# The owner, 2026-12-17: "return, lob" does nothing. It lands, bursts, is thrown home and bursts
	# again by its caster, hurting them too (the owner, 2026-12-17: "I thought that all returned shots
	# hurt me?").
	var card: CarrierCard = _card()
	var made: Array = _world([&"return", &"lob"], [Vector2(card.ray_length, 6.0), Vector2(card.radius * 0.5, -card.radius * 0.5)])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemies: Array[Node2D] = made[2]
	var seen: Array = _watch(world, 3.0)
	var landed: Array[Vector2] = seen[0]
	check_equal(landed.size(), 2, "it lands twice: out, then home (%s)" % [landed])
	if landed.size() == 2:
		check(absf(landed[0].x - card.ray_length) < 4.0, "first at its throw's length (%s)" % landed[0])
		check(landed[1].length() < 4.0, "then by its caster (%s)" % landed[1])
	check(_never_jumps(seen[1], card), "its shadow never jumps, its way home included")
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH - card.base_damage, "the foe where it first lands is struck once")
	check_equal(world.combat.health_of(enemies[1]), World.HEALTH - card.base_damage, "the foe by its caster is struck by the burst home")
	check_equal(world.combat.health_of(wizard), World.HEALTH - card.base_damage, "its caster is struck by it too, as by a returning bolt")
	check_equal(_lobs(world).lob_count(), 0, "and it is over")
	world.free_all()


func test_return_follows_its_caster_where_it_is_then() -> void:
	var made: Array = _world([&"return", &"lob"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var moved := Vector2(-40.0, 30.0)
	# Before it lands the first time (wind up and 112 px at 180 px/s: about 43 steps).
	world._later(20, func() -> void: wizard.set_local_place(wizard.position + moved))
	var landed: Array[Vector2] = _watch(world, 3.0)[0]
	check_equal(landed.size(), 2, "it lands out and home")
	if landed.size() == 2:
		check(landed[1].distance_to(moved) < 4.0, "home where its caster stands then (%s)" % landed[1])
	world.free_all()


func test_return_after_bounce_hops_first_then_comes_home() -> void:
	# The owner, 2026-12-17: "return, bounce, lob" should work too.
	var card: CarrierCard = _card()
	var bounce: SpellComponent = load("res://content/spells/modifiers/bounce/bounce.tres") as SpellComponent
	var hops: int = roundi(bounce.behaviour_strength)
	var past: float = card.ray_length * (1.0 + CarrierLob.HOP_SHARE)
	var made: Array = _world([&"return", &"bounce", &"lob"], [Vector2(past, 0.0)])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	var seen: Array = _watch(world, 4.0)
	var landed: Array[Vector2] = seen[0]
	check_equal(landed.size(), 1 + hops + 1, "it lands, hops once a bounce, then lands home (%s)" % [landed])
	if landed.size() == 2 + hops:
		for n in range(1, hops + 1):
			check(landed[n].x > landed[n - 1].x, "each hop on the way it flew (%s)" % [landed])
		check(landed[landed.size() - 1].length() < 4.0, "the last by its caster (%s)" % landed[landed.size() - 1])
	check(_never_jumps(seen[1], card), "its shadow never jumps")
	check_equal(world.combat.health_of(enemy), World.HEALTH - card.base_damage, "a hop's landing bursts on the foe there")
	check(world.combat.health_of(wizard) < World.HEALTH, "its burst home hurts its caster")
	world.free_all()


func test_a_hop_that_would_come_down_in_a_wall_turns_back() -> void:
	var card: CarrierCard = _card()
	var hop: float = card.ray_length * CarrierLob.HOP_SHARE
	# A thick wall where the first hop would come down.
	var made: Array = _world([&"bounce", &"lob"], [], [Rect2(card.ray_length + hop * 0.5, -80.0, hop, 160.0)])
	var world: World = made[0]
	var landed: Array[Vector2] = _watch(world, 3.0)[0]
	check(landed.size() >= 2, "it lands and hops (%s)" % [landed])
	if landed.size() >= 2:
		check(landed[1].x < landed[0].x, "back the way it came (%s)" % [landed])
		check(absf(landed[0].distance_to(landed[1]) - hop) < 1.0, "its hop's length (%s)" % landed[0].distance_to(landed[1]))
	world.free_all()


func test_it_lands_short_of_a_wall_it_would_come_down_in() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"lob"], [], [Rect2(card.ray_length - 20.0, -80.0, 60.0, 160.0)])
	var world: World = made[0]
	var landed: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		landed.append(at))
	world.run(1.4, 1.4)
	check_equal(landed.size(), 1, "it lands")
	if not landed.is_empty():
		check(landed[0].x < card.ray_length - 20.0 and landed[0].x > card.ray_length - 40.0, "just short of the wall (%s)" % landed[0])
	world.free_all()


func test_its_look_rises_on_one_gravity_s_arc_over_its_shadow() -> void:
	var made: Array = _world([&"lob"])
	var world: World = made[0]
	var view := LobView.new()
	var highest: Array[float] = [0.0]
	var shadow: Array[Vector2] = [Vector2.INF]
	for step in 80:
		world._later(step, func() -> void:
			_lobs(world).read_view(view)
			if view.lobs == 1:
				highest[0] = maxf(highest[0], view.height(0))
				var ball: Vector2 = LobLooksScript.ball_at(view, 0)
				check(ball.y <= view.ground(0).y + 0.5, "its ball is drawn over its shadow")
				shadow[0] = view.ground(0))
	world.run(1.4, 1.4)
	var card: CarrierCard = _card()
	check(absf(highest[0] - AirRules.peak(card.ray_length / card.speed)) < 2.0, "it peaks where one gravity puts it (%s)" % highest[0])
	check(shadow[0].is_finite(), "its shadow was on the floor")
	world.free_all()


func test_thrown_into_a_wall_at_the_staff_it_lands_at_once() -> void:
	var made: Array = _world([&"lob"], [], [Rect2(-60.0, -200.0, 400.0, 400.0)])
	var world: World = made[0]
	var landed: Array[int] = []
	var steps: Array[int] = [0]
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		landed.append(steps[0]))
	for step in 80:
		world._later(step, func() -> void: steps[0] = step + 1)
	world.run(1.4, 1.4)
	var card: CarrierCard = _card()
	check_equal(landed.size(), 1, "it lands")
	if not landed.is_empty():
		check(landed[0] <= ceili(card.wind_up * 60.0) + 3, "at once, not after its life (step %d)" % landed[0])
	world.free_all()


func test_ended_early_it_ends_quietly() -> void:
	var made: Array = _world([&"on_expire", &"lob", &"bolt"])
	var world: World = made[0]
	var ended: Array[int] = [0]
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		ended[0] += 1)
	world._later(20, func() -> void:
		var at: int = _first(world)
		check(at >= 0, "it is in the air")
		var lobs: CarrierLob = _lobs(world)
		lobs.end_actor(world.wizard.id)
		check_equal(lobs.lob_count(), 0, "and then gone"))
	world.run(1.4, 1.4)
	check_equal(ended[0], 0, "it never landed or burst")
	check_equal(world.projectiles.get_count(), 0, "and its on expire cast nothing")
	world.free_all()


func test_its_look_keeps_up_with_more_and_fewer_lobs() -> void:
	var looks: Node2D = own(LobLooksScript.new()) as Node2D
	var view := LobView.new()
	var ramp := func(_actor: int) -> int: return 0
	for count: int in [1, 3, 2, 3, 0, 4]:
		view.lobs = count
		view.hold(count)
		for r in count:
			view.id[r] = r
			view.from[r] = Vector2(r * 10.0, 0.0)
			view.to[r] = Vector2(r * 10.0 + 100.0, 0.0)
			view.share[r] = 0.5
			view.seconds[r] = 0.6
			view.core[r] = Color.WHITE
			view.radius[r] = 20.0
			view.grown[r] = 1.0
		looks.call("step", view, ramp, null)
		check_equal(int(looks.call("drawn")), count, "it draws the %d lobs in the air" % count)


## Skyfall casts it from a hole up the screen: it comes down on the spot under the hole, its caster's
## (where it bursts on whatever stands there), not its whole throw on down the screen from the hole.
func test_a_falling_lob_lands_on_its_spot() -> void:
	var made: Array = _world([&"skyfall", &"lob"], [Vector2(16.0, 0.0)])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var enemies: Array[Node2D] = made[2]
	var spot: Vector2 = wizard.global_position
	var landed: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"lob":
			landed.append(at))
	world.run(2.0, 2.0)
	check_equal(landed.size(), 1, "it lands once")
	if not landed.is_empty():
		check(landed[0].distance_to(spot) < 16.0, "on its caster's spot under its hole %s, not %s" % [spot, landed[0]])
	check(world.combat.health_of(enemies[0]) < World.HEALTH, "its burst strikes the foe beside the spot")
	world.free_all()


## Lumber says "reaches 3x farther": a reach card keeps it in the air as much longer, so its throw
## is never cut short by its life.
func test_a_reach_card_throws_it_its_whole_reach() -> void:
	var arena := ArenaScript.new(root)
	for card: String in ["lumber", "reach"]:
		var mult: float = (load("res://content/spells/modifiers/%s/%s.tres" % [card, card]) as ModifierBase).reach_mult
		var spell: CompiledSpell = arena.install_cards(0, 0, [card, "lob"]).nodes[0]
		var reach: float = Carriers.of(&"lob").reach_of(spell)
		check(absf(reach - _card().ray_length * mult) < 0.5, "%s throws it %s times its reach: %s" % [card, mult, reach])
	arena.free_all()
