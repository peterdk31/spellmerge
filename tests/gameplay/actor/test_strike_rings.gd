extends "res://tests/support/suite.gd"
## The ring where a shot will call a strike from the sky (`StrikeRings`): there in time, where the bolt then strikes, as
## wide as it strikes, and gone after; none for a shot that calls none, or that bends on its way. And where a blade or a
## hammer strikes that a shot, its timer or its body's run sets off, for long enough to step out of it.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var fx: Fixture
var _ended: Vector2 = Vector2.INF


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 2000.0, 320.0))
	fx.players[0].set_local_place(Vector2(1900.0, 20.0))
	_ended = Vector2.INF


func after_each() -> void:
	fx.free_all()


## Casts `cards` once: how long before its shot ended a ring lay whole (s), where, how wide, and whether it went.
## (`bent`: the shot is turned by so much (rad) as its ring comes.)
func _ring_of(cards: Array[StringName], bent: float = 0.0) -> Array:
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry(cards, 1000.0, 1000.0, 5.0))
	data.contact_damage = 0
	var body: Actor = fx.imp(Vector2(200.0, 160.0), data)
	# (It walks to nobody: a shot that waits on its way would meet it.)
	body.mover.speed = 0.0
	var rings := StrikeRings.new()
	# (Its frames are this test's own.)
	body.add_child(rings)
	rings.set_process(false)
	fx.bus.projectile_expired.connect(func(_actor: int, at: Vector2, _tag: int, _shot: int) -> void: _ended = at if not _ended.is_finite() else _ended)
	fx.spells.call(&"cast_staff", body.id, 0, body.place(), Vector2.RIGHT, 1000.0)
	var whole: float = 0.0
	var at := Vector2.INF
	for i in 900:
		fx.run_all(1)
		for frame in 4:
			rings._process(Fixture.STEP / 4.0)
		if bent != 0.0 and rings._shown[0] > 0.0:
			fx.projectiles._vel[rings._slot[0]] = fx.projectiles._vel[rings._slot[0]].rotated(bent)
			bent = 0.0
		if _ended.is_finite():
			break
		if rings._shown[0] >= 1.0:
			whole += Fixture.STEP
			at = rings._rings[0].position
	check(_ended.is_finite(), "its shot ended")
	var wide: float = float(rings._looks[0].get_shader_parameter(&"ring_radius")) if whole > 0.0 else 0.0
	for i in 60:
		fx.run_all(1)
		for frame in 4:
			rings._process(Fixture.STEP / 4.0)
	return [whole, at, wide, rings._rings[0].visible]


func test_a_ring_lies_where_the_bolt_will_strike() -> void:
	var told: Array = _ring_of([&"on_expire", &"bolt", &"thunderbolt"] as Array[StringName])
	check(told[0] >= 0.7, "whole for long enough to walk out of it: %.2f s" % told[0])
	check((told[1] as Vector2).distance_to(_ended) < 4.0, "where its shot ends: %s, %s" % [told[1], _ended])
	check(told[2] >= 30.0, "as wide as it strikes")
	check(not told[3], "and gone after")


func test_a_stop_on_the_way_does_not_move_it() -> void:
	var told: Array = _ring_of([&"on_expire", &"linger", &"bolt", &"thunderbolt"] as Array[StringName])
	check(told[0] >= 0.7 and (told[1] as Vector2).distance_to(_ended) < 4.0, "%s, %s" % [told, _ended])


## (A ring once stayed on the floor for good: they were looked for only so long after the cast.)
func test_a_long_flight_is_watched_to_its_end() -> void:
	var told: Array = _ring_of([&"on_expire", &"linger", &"linger", &"linger", &"linger", &"linger", &"bolt", &"thunderbolt"] as Array[StringName])
	check(told[0] >= 0.7 and (told[1] as Vector2).distance_to(_ended) < 4.0, "%s, %s" % [told, _ended])
	check(not told[3], "and gone after")


func test_it_follows_a_shot_that_is_bent() -> void:
	var told: Array = _ring_of([&"on_expire", &"bolt", &"thunderbolt"] as Array[StringName], 0.4)
	check(absf(_ended.y - 160.0) > 8.0, "it was turned: %s" % _ended)
	check((told[1] as Vector2).distance_to(_ended) < 4.0, "%s, %s" % [told, _ended])


func test_a_wall_ends_it_sooner() -> void:
	var ends: Array[StringName] = [&"on_expire", &"reach", &"reach", &"bolt", &"thunderbolt"]
	var walls: Array[StringName] = [&"on_wall", &"reach", &"linger", &"reach", &"bolt", &"thunderbolt"]
	for cards: Array[StringName] in [ends, walls]:
		after_each()
		before_each()
		fx.projectiles.set_walls([Rect2(620.0, 0.0, 32.0, 320.0)] as Array[Rect2])
		var told: Array = _ring_of(cards)
		check(told[0] >= 0.7 and (told[1] as Vector2).distance_to(_ended) < 4.0 and _ended.x > 600.0, "%s: %s, %s" % [cards, told, _ended])


func test_none_for_a_shot_that_calls_none_or_that_bends() -> void:
	check_equal(_ring_of([&"bolt"] as Array[StringName])[0], 0.0, "a bolt alone")
	after_each()
	before_each()
	check_equal(_ring_of([&"on_expire", &"spiral", &"bolt", &"thunderbolt"] as Array[StringName])[0], 0.0, "a spiralling one")


## Casts `cards` once, and says of each blow a swing or a hammer strikes for it: how long a ring had lain whole (s), how far
## its middle was from the blow's (px), how much wider it was than the blow, and how far it had closed.
func _blows_of(cards: Array[StringName]) -> Array[Vector4]:
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry(cards, 1000.0, 1000.0, 9.0))
	data.staffs[0].staff.wind_up = 0.6
	data.contact_damage = 0
	var body: Actor = fx.imp(Vector2(200.0, 160.0), data)
	body.mover.speed = 0.0
	var rings := StrikeRings.new()
	# (Its frames are this test's own.)
	body.add_child(rings)
	rings.set_process(false)
	var swings: CarrierSwing = CarrierSwing.of(fx.spells)
	var hammers: CarrierHammer = CarrierHammer.of(fx.spells)
	var found: Array[Vector4] = []
	var struck: Dictionary[int, bool] = {}
	var whole := PackedFloat32Array()
	whole.resize(StrikeRings.MOST)
	fx.spells.call(&"cast_staff", body.id, 0, body.place(), Vector2.RIGHT, 1000.0)
	for i in 420:
		# (What struck in this step is compared with the rings as they were seen before it.)
		fx.run_all(1)
		for row in swings._sw_on.size():
			if swings._sw_on[row] != 0 and swings._sw_age[row] >= swings._sw_wind[row] and not struck.has(swings._sw_born[row]):
				struck[swings._sw_born[row]] = true
				found.append(_told(rings, whole, swings._sw_origin[row], swings.swing_reach(row), swings._sw_dir[row].angle() if swings.swing_arc(row) < TAU - 0.01 else INF))
		for row in hammers._sl_on.size():
			if hammers._sl_on[row] != 0 and hammers._sl_impact[row].is_finite() and not struck.has(-1 - hammers._sl_born[row]):
				struck[-1 - hammers._sl_born[row]] = true
				found.append(_told(rings, whole, hammers._sl_impact[row], CarrierHammer.face_reach(hammers._sl_spell[row])))
		for frame in 4:
			rings._process(Fixture.STEP / 4.0)
		for row in StrikeRings.MOST:
			whole[row] = whole[row] + Fixture.STEP if rings._of[row] != StrikeRings.Of.NONE and rings._shown[row] >= 0.8 else 0.0
	check(rings._rings.all(func(ring: Sprite2D) -> bool: return not ring.visible), "%s: all gone after" % [cards])
	return found


## (`way`: the middle of the arc it sweeps; `INF`: all round.)
func _told(rings: StrikeRings, whole: PackedFloat32Array, at: Vector2, wide: float, way: float = INF) -> Vector4:
	var near: int = -1
	for row in StrikeRings.MOST:
		if whole[row] > 0.0 and (near < 0 or rings._rings[row].position.distance_to(at) < rings._rings[near].position.distance_to(at)):
			near = row
	if near >= 0 and is_finite(way):
		var turned: float = absf(angle_difference(float(rings._looks[near].get_shader_parameter(&"ring_way")), way))
		check(turned < 0.2, "its wedge lies the way it sweeps, %.2f rad off" % turned)
	return Vector4(whole[near], rings._rings[near].position.distance_to(at), float(rings._looks[near].get_shader_parameter(&"ring_radius")) - wide, rings._closed[near]) if near >= 0 else Vector4.ZERO


## Regression: a blade at a shot's end, on its timer or at a run's end struck all round it 0.2 s after it was first seen.
func test_a_blow_set_off_apart_from_its_body_is_told() -> void:
	for row: Array in [
			[&"on_expire", &"bolt", &"scythe"],
			[&"on_expire", &"bolt", &"bigger", &"katana"],
			[&"on_expire", &"bolt", &"hammer"],
			[&"on_expire", &"curl", &"bolt", &"hammer"],
			[&"on_expire", &"curl", &"heavy", &"bolt", &"bigger", &"scythe"],
			[&"nova", &"on_expire", &"bolt", &"scythe"],
			[&"timer", &"bolt", &"scythe"],
			[&"timer", &"heavy", &"reach", &"bolt", &"bigger", &"scythe"],
			[&"timer", &"curl", &"bolt", &"scythe"],
			[&"on_expire", &"curl", &"bolt", &"katana"],
			[&"timer", &"curl", &"slow", &"bolt", &"katana"],
			[&"timer", &"bolt", &"hammer"],
			[&"on_expire", &"on_wall", &"bolt", &"scythe", &"bigger", &"bigger", &"scythe"],
			[&"on_expire", &"dash", &"scythe"],
			[&"on_expire", &"dash", &"hammer"],
			[&"on_expire", &"plow", &"reach", &"dash", &"bigger", &"katana"],
			]:
		var cards: Array[StringName] = []
		cards.assign(row)
		after_each()
		before_each()
		var blows: Array[Vector4] = _blows_of(cards)
		check(not blows.is_empty(), "%s: it strikes" % [cards])
		for blow in blows:
			check(blow.x >= 0.4, "%s: seen %.2f s" % [cards, blow.x])
			# (A timer's shot has flown a step of this fixture's long ones on.)
			check(blow.y <= (10.0 if cards.has(&"timer") else 6.0), "%s: %.1f px off" % [cards, blow.y])
			check(absf(blow.z) < 0.5, "%s: as wide, %.1f" % [cards, blow.z])
			check(blow.w >= 0.8, "%s: closed %.2f" % [cards, blow.w])


## A run broken off as it winds up takes its ring along at once.
func test_a_broken_run_takes_its_ring_along() -> void:
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry([&"on_expire", &"dash", &"scythe"], 1000.0, 1000.0, 9.0))
	data.staffs[0].staff.wind_up = 1.2
	var body: Actor = fx.imp(Vector2(200.0, 160.0), data)
	body.mover.speed = 0.0
	var rings := StrikeRings.new()
	# (Its frames are this test's own.)
	body.add_child(rings)
	rings.set_process(false)
	fx.spells.call(&"cast_staff", body.id, 0, body.place(), Vector2.RIGHT, 1000.0)
	for i in 12:
		if i == 6:
			check(rings._rings[0].visible, "it was there")
			fx.spells.cancel_winds(body.id)
			# (Its mind would only cast again.)
			fx.enemies.clear()
		fx.run_all(1)
		for frame in 4:
			rings._process(Fixture.STEP / 4.0)
	check(not rings._rings[0].visible, "gone within %.2f s" % (6 * Fixture.STEP))


## (A Timer's strikes: where the shot is at each tick, not at its end.)
func test_a_timer_shows_each_place_it_will_strike() -> void:
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry([&"timer", &"slow", &"faster", &"faster", &"bolt", &"thunderbolt"] as Array[StringName], 1000.0, 1000.0, 5.0))
	data.contact_damage = 0
	var body: Actor = fx.imp(Vector2(200.0, 160.0), data)
	body.mover.speed = 0.0
	fx.projectiles.set_walls([Rect2(720.0, 0.0, 32.0, 320.0)] as Array[Rect2])
	var rings := StrikeRings.new()
	body.add_child(rings)
	# (What it flies in one of the fixture's long steps: its timer ticks up to one late.)
	const STEP_FAR: float = 16.0
	var struck: Array[Vector2] = []
	fx.bus.carrier_ended.connect(func(_actor: int, card: StringName, at: Vector2, _way: Vector2, _wide: float, _tint: Color, _look: int) -> void:
		if card == &"thunderbolt":
			struck.append(at))
	# By the place a ring lay whole: how long (s).
	var lay: Dictionary[Vector2, float] = {}
	fx.spells.call(&"cast_staff", body.id, 0, body.place(), Vector2.RIGHT, 1000.0)
	for i in 360:
		fx.run_all(1)
		for frame in 4:
			rings._process(Fixture.STEP / 4.0)
		for row in StrikeRings.MOST:
			if rings._of[row] != StrikeRings.Of.NONE and rings._shown[row] >= 1.0:
				lay[rings._goal[row]] = lay.get(rings._goal[row], 0.0) + Fixture.STEP
	check(struck.size() >= 3, "it strikes on its way: %s" % [struck])
	for at in struck:
		var told: float = 0.0
		for place: Vector2 in lay:
			if place.distance_to(at) < STEP_FAR:
				told += lay[place]
		check(told >= 0.4, "%s: a ring lay whole there for %.2f s" % [at, told])
	for place: Vector2 in lay:
		check(struck.any(func(at: Vector2) -> bool: return at.distance_to(place) < STEP_FAR), "%s: struck as shown, none of %s" % [place, struck])
	check(rings._rings.all(func(ring: Sprite2D) -> bool: return not ring.visible), "and all gone after")
