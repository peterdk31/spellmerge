extends "res://tests/support/suite.gd"
## The Saw Disc card (content/spells/carriers/saw/; the owner, 2026-12-16): a disc that rolls along
## the floor, follows the walls it meets round their corners instead of bouncing, and grinds what it
## touches with quick repeated hits, a body again only after `CarrierSaw.HIT_GAP`. Real actors, a real
## Combat and the real spell runtime (the card rules' world).
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")

const COMBOS: Array[String] = ["saw_round_the_corner", "saw_homing_hunt", "saw_burning_wall"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/saw/saw.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step, an enemy at each of
## `foes` and a wall for each of `walls`: [world, wizard, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = [], walls: Array[Rect2] = []) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"bowler"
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


## The saw carrier of `world`'s runtime.
func _saws(world: World) -> CarrierSaw:
	return CarrierSaw.of(world.spells)


## The first disc rolling in `world` (its row), or -1.
func _first(world: World) -> int:
	var saws: CarrierSaw = _saws(world)
	for at in 64:
		if saws.disc_on(at):
			return at
	return -1


## Where the first disc of `world` is after each step, for `steps` steps (none while there is none).
func _track(world: World, steps: int) -> Array[Vector2]:
	var path: Array[Vector2] = []
	for step in steps:
		world._later(step, func() -> void:
			var at: int = _first(world)
			if at >= 0:
				path.append(_saws(world).disc_at(at)))
	return path


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "saw.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"saw", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"saw", "it is a saw")
	check(card.speed > 0.0 and card.radius > 0.0 and card.lifetime > 0.0, "it has a speed, a size and a life")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder description is short (%d)" % card.description.length())
	check(card.staff_form == &"", "a ranged cast pose of its own keys, no staff form")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_say_how_the_cards_meet_it() -> void:
	var saw: Carrier = Carriers.of(&"saw")
	check(not saw.has(CarrierTraits.PROJECTILE), "no shot of the manager's: it follows walls itself")
	check(not saw.works(ModifierBase.Behaviour.BOUNCE), "bounce does nothing: it hugs a wall instead")
	for behaviour: int in [ModifierBase.Behaviour.RETURN, ModifierBase.Behaviour.SPIRAL, ModifierBase.Behaviour.STICKY, ModifierBase.Behaviour.ORBIT, ModifierBase.Behaviour.GHOST]:
		check(not saw.works(behaviour), "%s does nothing on it" % ModifierBase.name_of(behaviour))
	check(saw.works(ModifierBase.Behaviour.HOMING), "homing rolls it at a target")
	check(saw.works(ModifierBase.Behaviour.CHAIN), "chain jumps from its hits")
	check(saw.works(ModifierBase.Behaviour.HOLD), "a hold keeps it rolling")
	check(not saw.fires(TriggerBase.Event.WALL), "on wall never fires: it is on a wall all the time")
	check(saw.fires(TriggerBase.Event.TIMER), "a timer ticks on it while it rolls")


func test_it_rolls_straight_at_its_speed_and_stops_after_its_life() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"saw"])
	var world: World = made[0]
	var path: Array[Vector2] = _track(world, 200)
	var ended: Array[Vector2] = []
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"saw":
			ended.append(at))
	world.run(3.2, 3.2)
	check(absf(float(path.size()) / 60.0 - card.lifetime) < 0.05, "it rolls for its life (%s s)" % (float(path.size()) / 60.0))
	check_equal(ended.size(), 1, "and stops once")
	if path.size() > 30:
		check(absf(path[30].x - path[0].x - 30.0 * card.speed / 60.0) < 0.5, "at its speed along its aim (%s)" % (path[30].x - path[0].x))
		check(absf(path[30].y) < 0.01, "straight on")
	check_equal(_saws(world).disc_count(), 0, "it is over after it")
	world.free_all()


func test_it_follows_a_wall_round_its_corners_and_never_bounces() -> void:
	var card: CarrierCard = _card()
	# A block ahead: it meets the near face head-on, runs along it, round the far corner and along
	# the back face, never in the wall and never back the way it came.
	var block := Rect2(80.0, -40.0, 40.0, 80.0)
	var made: Array = _world([&"saw"], [], [block])
	var world: World = made[0]
	var path: Array[Vector2] = _track(world, 200)
	var sides: Array[int] = []
	var grinds: Array[int] = [0]
	for step in 200:
		world._later(step, func() -> void:
			var at: int = _first(world)
			if at >= 0:
				sides.append(_saws(world).disc_side(at))
				if _saws(world).disc_grinds(at):
					grinds[0] += 1)
	world.run(3.2, 3.2)
	check(path.size() > 100, "it rolled (%d steps)" % path.size())
	var into: int = 0
	var back: int = 0
	var behind: bool = false
	for n in path.size():
		var p: Vector2 = path[n]
		var nearest: Vector2 = p.clamp(block.position, block.end)
		# The walls are felt at nine points of its rim on the room grid's cells (`RoomGrid.circle_blocked`):
		# round a corner it may cut in between two of them by a pixel or two, never more.
		if p.distance_to(nearest) < card.radius - 2.5:
			into += 1
		if p.x > block.end.x and absf(p.y) < block.size.y * 0.5:
			behind = true
		if not behind and n > 0 and path[n].x < path[n - 1].x - 0.5:
			back += 1
	check_equal(into, 0, "never in the wall")
	check_equal(back, 0, "never bounced back off the near face")
	check(behind, "it came round both corners to the far side of the block")
	check(sides.has(1) or sides.has(-1), "it held to the wall (a side)")
	check(grinds[0] > 20, "and ground along it (%d steps)" % grinds[0])
	world.free_all()


func test_a_body_it_keeps_touching_is_struck_again_only_after_a_gap() -> void:
	var card: CarrierCard = _card()
	# A slow disc meets the wall and rolls down it past an enemy standing against it: it touches it
	# for a while.
	var made: Array = _world([&"slow", &"saw"], [Vector2(88.0, 24.0)], [Rect2(100.0, -200.0, 16.0, 400.0)])
	var world: World = made[0]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	var hits: Array[int] = []
	var last: Array[float] = [World.HEALTH]
	for step in 200:
		world._later(step, func() -> void:
			var health: float = world.combat.health_of(enemy)
			if health < last[0]:
				hits.append(step)
			last[0] = health)
	world.run(4.0, 4.0)
	check(hits.size() >= 2, "it was struck again and again while the disc ground past (%d)" % hits.size())
	for n in range(1, hits.size()):
		check(hits[n] - hits[n - 1] >= floori(CarrierSaw.HIT_GAP * 60.0), "never sooner than the gap (%d steps)" % (hits[n] - hits[n - 1]))
	check_equal(world.combat.health_of(enemy), World.HEALTH - float(card.base_damage * hits.size()), "each hit its small damage")
	world.free_all()


func test_it_spares_its_caster_until_it_has_left_it() -> void:
	var made: Array = _world([&"saw"])
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.run(0.6, 0.6)
	check_equal(world.combat.health_of(wizard), World.HEALTH, "the wizard it was cast from is untouched")
	world.free_all()


func test_a_homing_disc_rolls_at_a_target_off_its_aim() -> void:
	var foe := Vector2(60.0, -70.0)
	var made: Array = _world([&"homing", &"saw"], [foe])
	var world: World = made[0]
	var enemy: Node2D = (made[2] as Array[Node2D])[0]
	world.run(1.2, 1.2)
	check(world.combat.health_of(enemy) < World.HEALTH, "it ground the target")
	world.free_all()


func test_ended_early_it_ends_quietly() -> void:
	var made: Array = _world([&"on_expire", &"saw", &"bolt"])
	var world: World = made[0]
	var ended: Array[int] = [0]
	world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		ended[0] += 1)
	world._later(20, func() -> void:
		check(_first(world) >= 0, "it rolls")
		var saws: CarrierSaw = _saws(world)
		saws.end_actor(world.wizard.id)
		check_equal(saws.disc_count(), 0, "and then is gone"))
	world.run(3.2, 3.2)
	check_equal(ended[0], 0, "it never stopped with its end")
	check_equal(world.projectiles.get_count(), 0, "and its on expire cast nothing")
	world.free_all()


func test_its_look_spins_and_sparks_where_it_grinds() -> void:
	var looks: Node2D = own(SawLooksScript.new()) as Node2D
	var view := SawView.new()
	var ramp := func(_actor: int) -> int: return 0
	for count: int in [1, 3, 2, 3, 0, 4]:
		view.discs = count
		view.hold(count)
		for r in count:
			view.id[r] = r
			view.at[r] = Vector2(r * 30.0, 0.0)
			view.dir[r] = Vector2.RIGHT
			view.side[r] = 1 if r % 2 == 0 else 0
			view.grind[r] = 1 if r % 2 == 0 else 0
			view.share[r] = 0.5
			view.core[r] = Color.WHITE
			view.radius[r] = 8.0
			view.grown[r] = 1.0
		looks.call("step", view, ramp, null, 1.0 / 60.0)
		check_equal(int(looks.call("drawn")), count, "it draws the %d discs rolling" % count)
	view.side[0] = 1
	view.dir[0] = Vector2.RIGHT
	check(view.wall_way(0).is_equal_approx(Vector2.DOWN), "its wall is on the side it turns toward (%s)" % view.wall_way(0))
	check(SawLooksScript.grown(0.0) < SawLooksScript.grown(1.0), "a new disc grows in")
	check(SawLooksScript.strength(1.0) < SawLooksScript.strength(0.5), "and fades at its end, never in one jump")


func test_it_never_lets_a_wall_go_into_another_and_never_sticks() -> void:
	var card: CarrierCard = _card()
	# A thin stub with a wall just past its end: rounding the stub's end it turns far toward it, and
	# straight on from there is the other wall (it once let the stub go into it and stuck there).
	var walls: Array[Rect2] = [Rect2(60.0, -4.0, 40.0, 8.0), Rect2(118.0, -120.0, 16.0, 240.0)]
	var made: Array = _world([&"saw"], [], walls)
	var world: World = made[0]
	var path: Array[Vector2] = _track(world, 200)
	world.run(3.2, 3.2)
	var into: int = 0
	var rolled: float = 0.0
	for n in path.size():
		for rect in walls:
			if path[n].distance_to(path[n].clamp(rect.position, rect.end)) < card.radius - 2.5:
				into += 1
		if n > 0:
			rolled += path[n].distance_to(path[n - 1])
	check_equal(into, 0, "never in a wall")
	check(rolled > card.speed * card.lifetime * 0.8, "it kept rolling all its life (%d px)" % roundi(rolled))
	world.free_all()


## A reach card rolls it farther (its card: "goes farther, whatever it is"): its life is longer.
func test_a_reach_card_rolls_it_longer() -> void:
	check(StaffCompiler.card_works(load("res://content/spells/modifiers/reach/reach.tres") as SpellComponent, &"saw"), "Reach is not wasted on it")
	var lives: Array[float] = []
	for reach: bool in [false, true]:
		var cards: Array[StringName] = [&"saw"]
		if reach:
			cards.push_front(&"reach")
		var world: World = _world(cards)[0]
		var path: Array[Vector2] = _track(world, 600)
		world.run(10.0, 10.0)
		lives.append(float(path.size()) / 60.0)
		world.free_all()
	check(lives[1] > lives[0] * 1.4, "it rolls longer with Reach: %s s, not %s s" % [lives[1], lives[0]])


## Its `on hit` payloads leave along its way, not outward from its middle: off to the side for a body
## beside its path, and back toward its caster once it has passed one.
func test_its_on_hit_payloads_go_its_way() -> void:
	var made: Array = _world([&"on_hit", &"slow", &"saw", &"bolt"], [Vector2(48.0, 12.0)])
	var world: World = made[0]
	var seen: Dictionary = {}
	for step in 150:
		world._later(step, func() -> void:
			for slot in world.projectiles.get_count() + 64:
				if world.projectiles.is_alive(slot) and not seen.has(Vector2i(slot, world.projectiles.get_seq_of(slot))):
					seen[Vector2i(slot, world.projectiles.get_seq_of(slot))] = world.projectiles.get_velocity_of(slot).normalized())
	world.run(2.5, 2.5)
	check(not seen.is_empty(), "its hit sends its payload")
	for way: Vector2 in seen.values():
		check(way.x > 0.9, "each payload goes its way, along +x: %s" % way)
	world.free_all()


## A whole roll at once with nothing in reach (`_roll_by`'s free roll, `RoomGrid.square_clear`) ends
## exactly where rolling it step by step (`_roll`) ends: at every step of discs rolling free past and
## into walls, the disc's state after `_roll_by` is the same, to the bit, as after `_roll` STEP at a
## time from the same state.
func test_a_free_roll_at_once_is_the_roll_step_by_step() -> void:
	var made: Array = _world([&"saw"], [], [Rect2(90.0, -60.0, 30.0, 50.0), Rect2(150.0, 4.0, 40.0, 30.0), Rect2(240.0, -200.0, 20.0, 400.0)])
	var world: World = made[0]
	var saws: CarrierSaw = _saws(world)
	var compared: Array[int] = [0, 0]
	for step in 200:
		world._later(step, func() -> void:
			var at: int = _first(world)
			if at < 0:
				return
			for length: float in [1.5, 4.0, 9.0, 23.0]:
				var was: Array = [saws._sd_at[at], saws._sd_dir[at], saws._sd_side[at], saws._sd_free_turn[at], saws._sd_rolled[at], saws._sd_grind[at]]
				var free: bool = length > CarrierSaw.STEP and saws._sd_side[at] == 0 and world.projectiles.square_clear(saws._sd_at[at], saws._sd_spell[at].radius + length + 1.0, true)
				saws._roll_by(at, length)
				var fast: String = var_to_str([saws._sd_at[at], saws._sd_dir[at], saws._sd_side[at], saws._sd_free_turn[at], saws._sd_rolled[at], saws._sd_grind[at]])
				saws._sd_at[at] = was[0]
				saws._sd_dir[at] = was[1]
				saws._sd_side[at] = was[2]
				saws._sd_free_turn[at] = was[3]
				saws._sd_rolled[at] = was[4]
				saws._sd_grind[at] = 0
				var left: float = length
				while left > 0.0:
					saws._roll(at, minf(left, CarrierSaw.STEP))
					left -= minf(left, CarrierSaw.STEP)
				var slow: String = var_to_str([saws._sd_at[at], saws._sd_dir[at], saws._sd_side[at], saws._sd_free_turn[at], saws._sd_rolled[at], saws._sd_grind[at]])
				check(fast == slow, "step %d, %s px: at once %s, step by step %s" % [step, length, fast, slow])
				compared[0 if free else 1] += 1
				saws._sd_at[at] = was[0]
				saws._sd_dir[at] = was[1]
				saws._sd_side[at] = was[2]
				saws._sd_free_turn[at] = was[3]
				saws._sd_rolled[at] = was[4]
				saws._sd_grind[at] = was[5])
	world.run(3.2, 3.2)
	check(compared[0] > 30 and compared[1] > 50, "rolls compared free (%d) and near walls (%d)" % [compared[0], compared[1]])
	world.free_all()


## A disc grinding through a crowd keeps the age of every body it struck (more than a row holds at
## first: the rows widen, `_widen_ages`), and strikes each again only after HIT_GAP.
func test_a_crowd_widens_its_struck_ages_and_keeps_the_gap() -> void:
	var foes: Array[Vector2] = []
	for i in 16:
		foes.append(Vector2(40.0 + float(i % 4) * 6.0, -9.0 + float(i / 4) * 6.0))
	var made: Array = _world([&"saw"], foes)
	var world: World = made[0]
	var hits: Dictionary = {}
	var gaps: Array[float] = [INF]
	var time: Array[float] = [0.0]
	world.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void:
		var id: int = target.get_instance_id()
		if hits.has(id):
			gaps[0] = minf(gaps[0], time[0] - float(hits[id]))
		hits[id] = time[0])
	for step in 120:
		world._later(step, func() -> void:
			time[0] = float(step + 1) / 60.0)
	world.run(2.0, 2.0)
	var saws: CarrierSaw = _saws(world)
	check(hits.size() > CarrierSaw.AGES_START, "it struck more bodies (%d) than a row holds at first" % hits.size())
	check(saws._sd_age_room > CarrierSaw.AGES_START, "and its rows widened (%d)" % saws._sd_age_room)
	check(gaps[0] >= CarrierSaw.HIT_GAP - 0.02, "a body is struck again only after the gap (%s s)" % gaps[0])
	world.free_all()
