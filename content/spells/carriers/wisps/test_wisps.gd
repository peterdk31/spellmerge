extends "res://tests/support/suite.gd"
## The Wisp Swarm card (content/spells/carriers/wisps/; the owner, 2026-12-16): one cast lets go a
## loose cloud of tiny, weak wisps that drift out, sway and curl, then each seek a foe in reach,
## spreading over a crowd, sting it once and fade out. Real actors, a real Combat and the real spell
## runtime (the card rules' world).
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const WispLooksScript := preload("res://gameplay/feel/wisp_looks.gd")

const COMBOS: Array[String] = ["wisps_over_a_crowd", "wisps_ember_swarm", "wisps_sparking_cloud"]
## Where a swarm mills with no card on it: half its card's `ray_length` ahead of the wizard.
const MILL_SPOT: Vector2 = Vector2(75.0, 0.0)


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/wisps/wisps.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step, an enemy at each of
## `foes` and a wall for each of `walls`: [world, wizard, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = [], walls: Array[Rect2] = [], press: bool = true) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"swarmer"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var wizard: Actor = world.add_wizard(cards)
	for rect in walls:
		world.add_wall(rect)
	var enemies: Array[Node2D] = []
	for at in foes:
		enemies.append(world.add_enemy(&"E", at))
	if press:
		world.press()
	return [world, wizard, enemies]


## The wisps carrier of `world`'s runtime.
func _wisps(world: World) -> CarrierWisps:
	return CarrierWisps.of(world.spells)


## Where every live wisp of `world` is now.
func _places(world: World) -> Array[Vector2]:
	var wisps: CarrierWisps = _wisps(world)
	var out: Array[Vector2] = []
	for at in wisps.wisp_rows():
		if wisps.wisp_on(at):
			out.append(wisps.wisp_at(at))
	return out


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "wisps.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"wisps", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"wisps", "it is a wisp swarm")
	check(card.shots >= 6, "a cloud of many wisps (%d)" % card.shots)
	check(card.base_damage <= 1.0, "each one weak (%s)" % card.base_damage)
	check(card.base_damage * float(card.shots) >= 5.0, "the cloud's total about a bolt's or more")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.blueprint != null, "it is unlocked by a blueprint, as the other new carriers")
	check(not card.staff_pose.is_empty(), "it plays a short cast pose of its own")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_say_how_the_cards_meet_it() -> void:
	var wisps: Carrier = Carriers.of(&"wisps")
	check(wisps.has(CarrierTraits.HIT) and wisps.has(CarrierTraits.DURATION), "it hits, and lasts a while")
	check(not wisps.has(CarrierTraits.PROJECTILE), "not a shot: it slides along walls")
	check(wisps.has(CarrierTraits.STEERABLE), "homing steers it: its wisps seek a foe")
	check(wisps.works(ModifierBase.Behaviour.HOMING), "so homing works on it")
	check(wisps.uses(CarrierNumbers.REACH), "reach widens its seek and how far ahead it mills")
	check(wisps.uses(CarrierNumbers.SWARMS), "+2 and +3 add whole swarms")
	check(not wisps.works(ModifierBase.Behaviour.BOUNCE), "bounce is wasted on it")
	check(wisps.works(ModifierBase.Behaviour.CHAIN), "chain goes with each sting")
	check(wisps.works(ModifierBase.Behaviour.HOLD), "hold keeps it on")
	check(not wisps.fires(TriggerBase.Event.WALL), "it never meets a wall head-on")


func test_one_cast_lets_go_a_loose_cloud_that_never_flies_straight() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"wisps"])
	var world: World = made[0]
	var tracks: Array = []
	for step in 60:
		world._later(step, func() -> void:
			tracks.append(_places(world)))
	world.run(1.2, 1.2)
	var most: int = 0
	for places: Array in tracks:
		most = maxi(most, places.size())
	check_equal(most, card.shots, "one wisp a shot")
	# Their spread: a cloud, not a line.
	var last: Array = tracks[tracks.size() - 1] if not tracks.is_empty() else []
	var low: float = INF
	var high: float = -INF
	for at: Vector2 in last:
		low = minf(low, at.y)
		high = maxf(high, at.y)
	check(high - low > 20.0, "the cloud is spread across the aim (%s px)" % (high - low))
	# One wisp's way turns all the time: it sways and curls.
	var turned: int = 0
	for n in range(2, tracks.size()):
		var a: Array = tracks[n - 2]
		var b: Array = tracks[n - 1]
		var c: Array = tracks[n]
		if a.is_empty() or b.is_empty() or c.is_empty():
			continue
		var one: Vector2 = (b[0] as Vector2) - (a[0] as Vector2)
		var two: Vector2 = (c[0] as Vector2) - (b[0] as Vector2)
		if one.length() > 0.0 and two.length() > 0.0 and absf(one.angle_to(two)) > 0.02:
			turned += 1
	check(turned > tracks.size() / 2, "a wisp's way turns step after step (%d of %d)" % [turned, tracks.size()])
	world.free_all()


func test_it_spreads_over_a_crowd_each_wisp_stinging_once() -> void:
	var card: CarrierCard = _card()
	var foes: Array[Vector2] = [Vector2(70.0, -40.0), Vector2(90.0, 0.0), Vector2(70.0, 40.0), Vector2(110.0, 25.0)]
	var made: Array = _world([&"wisps"], foes)
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	world.run(3.0, 3.0)
	var lost: float = 0.0
	var hurt: int = 0
	for enemy in enemies:
		var took: float = World.HEALTH - world.combat.health_of(enemy)
		lost += took
		if took > 0.0:
			hurt += 1
		check(took < card.base_damage * float(card.shots), "no foe takes the whole cloud (%s)" % took)
	check(hurt >= 3, "the cloud spreads over the crowd (%d of 4 stung)" % hurt)
	check(lost <= card.base_damage * float(card.shots) + 0.01, "each wisp stings once at most (%s)" % lost)
	check(lost >= card.base_damage * float(card.shots) * 0.6, "most of the cloud finds a foe (%s)" % lost)
	check_equal(_wisps(world).wisp_count(), 0, "every wisp is spent")
	world.free_all()


func test_a_spent_wisp_fades_out_and_hits_nothing_more() -> void:
	var made: Array = _world([&"wisps"], [Vector2(60.0, 0.0)])
	var world: World = made[0]
	var faded: Array[int] = [0]
	var view := WispView.new()
	var smooth: Array[bool] = [true]
	var seen: Dictionary = {}
	for step in 180:
		world._later(step, func() -> void:
			faded[0] = maxi(faded[0], _wisps(world).fading_count())
			_wisps(world).read_view(view)
			for r in view.wisps:
				var power: float = WispLooksScript.strength(view, r) * WispLooksScript.flicker(view, r)
				var was: float = float(seen.get(view.id[r], 0.0))
				# Nothing pops: each wisp's light changes a little a step.
				if absf(power - was) > 0.35:
					smooth[0] = false
				seen[view.id[r]] = power)
	world.run(3.0, 3.0)
	check(faded[0] > 0, "a spent wisp stays a while, fading")
	check(smooth[0], "its light rises and falls a little a step, never at once")
	check_equal(_wisps(world).fading_count() + _wisps(world).wisp_count(), 0, "and is gone after")
	world.free_all()


func test_it_slides_along_a_wall_never_through() -> void:
	var made: Array = _world([&"wisps"], [], [Rect2(40.0, -200.0, 20.0, 400.0)])
	var world: World = made[0]
	var through: Array[bool] = [false]
	for step in 120:
		world._later(step, func() -> void:
			for at: Vector2 in _places(world):
				if at.x > 60.0:
					through[0] = true)
	world.run(2.0, 2.0)
	check(not through[0], "no wisp passed the wall")
	world.free_all()


func test_with_no_foe_it_hovers_and_its_life_ends() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"wisps"])
	var world: World = made[0]
	var ended: Array[int] = [0]
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"wisps":
			ended[0] += 1)
	var far: Array[float] = [0.0]
	for step in 200:
		world._later(step, func() -> void:
			for at: Vector2 in _places(world):
				far[0] = maxf(far[0], at.length()))
	world.run(card.lifetime + 0.8, card.lifetime + 0.8)
	check_equal(ended[0], card.shots, "each wisp ends where its life runs out")
	check(far[0] < card.speed * card.lifetime * 0.6, "hovering, it drifts far less than its speed would take it (%s)" % far[0])
	check_equal(_wisps(world).wisp_count(), 0, "and none is left")
	world.free_all()


func test_in_a_tight_crowd_each_wisp_still_stings_one_body() -> void:
	var card: CarrierCard = _card()
	var foes: Array[Vector2] = [Vector2(70.0, -6.0), Vector2(70.0, 6.0), Vector2(80.0, 0.0), Vector2(62.0, 0.0)]
	var made: Array = _world([&"wisps"], foes)
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	world.run(3.0, 3.0)
	var lost: float = 0.0
	for enemy in enemies:
		lost += World.HEALTH - world.combat.health_of(enemy)
	check(lost <= card.base_damage * float(card.shots) + 0.01, "bodies pressed together take a sting a wisp, no more (%s)" % lost)
	world.free_all()


func test_pierce_lets_a_wisp_sting_more_than_one() -> void:
	var made: Array = _world([&"pierce", &"wisps"], [Vector2(60.0, 0.0), Vector2(75.0, 0.0)])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	world.run(3.0, 3.0)
	var lost: float = 0.0
	for enemy in enemies:
		lost += World.HEALTH - world.combat.health_of(enemy)
	var card: CarrierCard = _card()
	check(lost > card.base_damage * float(card.shots) + 0.01, "with pierce the cloud stings more than once a wisp (%s)" % lost)
	world.free_all()


## Its look draws every wisp in one batch (the owner, 2026-12-17: a sky of them was thousands of
## draws a frame): a row for each wisp seen, and a wisp's trail laid from where it was drawn last
## frame, found by its row.
func test_its_look_is_one_batch_a_row_a_wisp_seen() -> void:
	var made: Array = _world([&"wisps"], [Vector2(80.0, 0.0)])
	var world: World = made[0]
	var looks: WispLooksScript = own(WispLooksScript.new()) as WispLooksScript
	var view := WispView.new()
	var rows_right: Array[bool] = [true]
	var most: Array[int] = [0]
	var ramp_asks: Array[int] = [0]
	var ramp_of: Callable = func(_caster: int) -> int:
		ramp_asks[0] += 1
		return 0
	for step in 60:
		world._later(step, func() -> void:
			_wisps(world).read_view(view)
			var asked: int = ramp_asks[0]
			looks.step(view, ramp_of, null)
			var seen: int = 0
			for r in view.wisps:
				if WispLooksScript.strength(view, r) > 0.0:
					# Its row: a square round where it is, its colour and light, its swell.
					var i: int = seen * WispLooksScript.STRIDE
					var light: float = WispLooksScript.strength(view, r) * WispLooksScript.flicker(view, r)
					if looks._rows[i] != WispLooksScript.QUAD or looks._rows[i + 3] != view.at[r].x or looks._rows[i + 7] != view.at[r].y or not is_equal_approx(looks._rows[i + 11], clampf(light, 0.0, 1.0)) or looks._rows[i + 12] != view.fade[r]:
						rows_right[0] = false
					seen += 1
			if looks.multimesh.visible_instance_count != seen or (view.wisps > 0 and ramp_asks[0] - asked != 1):
				rows_right[0] = false
			most[0] = maxi(most[0], seen))
	world.run(1.0, 1.0)
	check(most[0] >= _card().shots, "every wisp of a cloud drawn (%d)" % most[0])
	check(rows_right[0], "a row a wisp seen, round where it is in its light, and its caster's ramp asked once a frame")
	check(looks.multimesh.custom_aabb == WispLooksScript.BatchesScript.WORLD, "its batch is made by Batches.multimesh()")
	world.free_all()


## The wisps of `world` live now: [their places, their targets].
func _live(world: World) -> Array:
	var wisps: CarrierWisps = _wisps(world)
	var places: Array[Vector2] = []
	var targets: Array[int] = []
	for at in wisps.wisp_rows():
		if wisps.wisp_on(at):
			places.append(wisps.wisp_at(at))
			targets.append(wisps.wisp_target(at))
	return [places, targets]


## The owner, 2026-12-17: "It should just be a swarm that moves around the spot it is created." With
## no Homing a swarm mills round a spot ahead of the wizard, never chasing the foe off to its side,
## and stings what comes into it.
func test_without_homing_the_cloud_mills_round_its_spot_and_chases_no_foe() -> void:
	var made: Array = _world([&"wisps"], [Vector2(70.0, 110.0)])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	var farthest: Array[float] = [0.0]
	var sought: Array[bool] = [false]
	var middle: Array[Vector2] = [Vector2.ZERO]
	for step in 130:
		world._later(step, func() -> void:
			var live: Array = _live(world)
			var places: Array[Vector2] = live[0]
			for target: int in live[1]:
				sought[0] = sought[0] or target != 0
			if step >= 40 and not places.is_empty():
				var sum: Vector2 = Vector2.ZERO
				for at: Vector2 in places:
					sum += at
					farthest[0] = maxf(farthest[0], at.distance_to(MILL_SPOT))
				middle[0] = sum / float(places.size()))
	world.run(2.2, 2.2)
	check(not sought[0], "no wisp picks a foe")
	check(farthest[0] < 70.0, "every wisp stays round its spot (%.1f px at most)" % farthest[0])
	check(middle[0].distance_to(MILL_SPOT) < 25.0, "the cloud's middle is its spot ahead (%s)" % middle[0])
	check_equal(world.combat.health_of(enemies[0]), World.HEALTH, "the foe off to the side is never stung")
	world.free_all()


## With Homing its wisps seek as they did before: the same foe off to the side is found and stung.
func test_with_homing_its_wisps_seek_a_foe_in_reach() -> void:
	var made: Array = _world([&"homing", &"wisps"], [Vector2(70.0, 110.0)])
	var world: World = made[0]
	var enemies: Array[Node2D] = made[2]
	var sought: Array[bool] = [false]
	for step in 100:
		world._later(step, func() -> void:
			for target: int in _live(world)[1]:
				sought[0] = sought[0] or target != 0)
	world.run(2.6, 2.6)
	check(sought[0], "its wisps pick the foe")
	check(world.combat.health_of(enemies[0]) < World.HEALTH, "and sting it")
	world.free_all()


## The owner, 2026-12-17: "+x ... should add additional whole swarms": +3 makes four swarms of the
## card's eight, each milling round its own spot of the fan.
func test_plus_three_makes_three_whole_swarms_more() -> void:
	var card: CarrierCard = _card()
	var made: Array = _world([&"plus_three", &"wisps"])
	var world: World = made[0]
	var most: Array[int] = [0]
	var spread: Array[float] = [0.0]
	for step in 60:
		world._later(step, func() -> void:
			var places: Array[Vector2] = _live(world)[0]
			most[0] = maxi(most[0], places.size())
			if step == 50:
				var low: float = INF
				var high: float = -INF
				for at: Vector2 in places:
					low = minf(low, at.y)
					high = maxf(high, at.y)
				spread[0] = high - low)
	world.run(1.0, 1.0)
	check_equal(most[0], card.shots * 4, "four whole swarms")
	check(spread[0] > 60.0, "fanned over the spread, each round its own spot (%.1f px across)" % spread[0])
	world.free_all()


## Reach widens how far a wisp looks for a foe, and so how far ahead its swarm mills.
func test_reach_mills_the_swarm_farther_ahead() -> void:
	var made: Array = _world([&"reach", &"wisps"])
	var world: World = made[0]
	var middle: Array[Vector2] = [Vector2.ZERO]
	for step in 80:
		world._later(step, func() -> void:
			var places: Array[Vector2] = _live(world)[0]
			if step == 75 and not places.is_empty():
				var sum: Vector2 = Vector2.ZERO
				for at: Vector2 in places:
					sum += at
				middle[0] = sum / float(places.size()))
	world.run(1.4, 1.4)
	check(middle[0].x > MILL_SPOT.x + 20.0, "the cloud mills farther ahead with reach (%s)" % middle[0])
	world.free_all()
