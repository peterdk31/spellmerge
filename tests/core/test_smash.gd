extends "res://tests/support/suite.gd"
## The overhead smash (`CarrierSmash`, core/spells/carriers/smash.gd; the owner, 2026-12-31: "The ball flies over your head,
## slams down almost four tiles away and is hauled back through enemies."). Played with the Flail in a wizard's hands
## (content/spells/carriers/flail/), its card.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0
## A staff's cooldown so long that a smash goes at its card's own pace (`StaffPoses.leave_rates`).
const SLOW: float = 2.0

var _arena: ArenaScript = null
var _smash: CarrierSmash = null


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_smash = CarrierSmash.of(_arena.spells)


func after_each() -> void:
	_arena.free_all()
	_arena = null


func _move() -> CarrierCard:
	return (load("res://content/spells/carriers/flail/flail.tres") as CarrierCard).in_hands(false)


## Runs until the first smash is on `leg` (or 3 s have gone). Whether it is.
func _run_to(leg: int) -> bool:
	for _n in 180:
		if _smash.smash_on(0) and _smash.leg_of(0) == leg:
			return true
		_arena.run(STEP)
	return false


## Player 1's wizard at `at`, holding its staff there.
func _walk_to(at: Vector2) -> void:
	_arena.move_caster(0, at)
	_arena.spells.set_aim(0, at, Vector2.RIGHT, at)


func _again() -> void:
	after_each()
	before_each()


func test_it_flies_over_slams_ahead_and_is_hauled_through_whom_it_meets() -> void:
	var under: Node2D = _arena.add_imp(Vector2(60.0, 0.0))
	var ahead: Node2D = _arena.add_imp(Vector2(118.0, 0.0))
	var beside: Node2D = _arena.add_imp(Vector2(118.0, -32.0))
	var aside: Node2D = _arena.add_imp(Vector2(60.0, 50.0))
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["flail"], SLOW).nodes[0]
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.OVER), "it leaves")
	check(_smash.ball_of(0).x < 0.0, "from behind its caster (%s)" % _smash.ball_of(0))
	check(_run_to(CarrierSmash.DOWN), "and comes down")
	check(_smash.ball_of(0).distance_to(Vector2(118.0, 0.0)) < 0.5, "almost four tiles ahead (%s)" % _smash.ball_of(0))
	check(is_equal_approx(_health_lost(ahead), spell.hit.damage) and is_equal_approx(_health_lost(beside), spell.hit.damage), "all round it are struck")
	check_equal(_health_lost(under), 0.0, "it touched nobody on its way over")
	check(_run_to(CarrierSmash.HOME), "it is hauled in")
	_arena.run(1.2)
	check(is_equal_approx(_health_lost(under), spell.later_hit.damage), "through whoever is in its way, with its lesser hit")
	check(is_equal_approx(_health_lost(ahead), spell.hit.damage + spell.later_hit.damage), "who was slammed is struck once more")
	check(spell.later_hit.damage < spell.hit.damage, "a smaller hit than the slam's")
	check_equal(_health_lost(aside), 0.0, "nobody off its way is touched")
	check_equal(_smash.smash_count(), 0, "and it is over")


func _health_lost(imp: Node2D) -> float:
	return ArenaScript.IMP_HEALTH - _arena.combat.health_of(imp)


## The haul shoves a body off to the side of its way it stands on; the slam throws all outward.
func test_the_slam_throws_outward_and_the_haul_shoves_aside() -> void:
	_arena.pushable = true
	var left: Node2D = _arena.add_imp(Vector2(60.0, -5.0))
	var right: Node2D = _arena.add_imp(Vector2(75.0, 5.0))
	var past: Node2D = _arena.add_imp(Vector2(138.0, 0.0))
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	_arena.run(1.8)
	check(left.global_position.y < -9.0 and right.global_position.y > 9.0, "each to its own side (%s, %s)" % [left.global_position, right.global_position])
	check(past.global_position.x > 142.0, "outward from the slam (%s)" % past.global_position)


## Its chain is taut from ball to hand, so its way home bends as its caster steps aside, and it is home as its time ends.
func test_its_way_home_bends_with_its_casters_steps() -> void:
	var on_line: Node2D = _arena.add_imp(Vector2(45.0, 14.0))
	var off_line: Node2D = _arena.add_imp(Vector2(60.0, -30.0))
	_arena.install_cards(0, 0, ["flail"], SLOW)
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it is down")
	for n in 80:
		_walk_to(Vector2(0.0, maxf(-90.0 * STEP * n, -60.0)))
		_arena.run(STEP)
	check_equal(_arena.lost(on_line), 0, "not along the line it was thrown on")
	check(_arena.lost(off_line) > 0, "but where its caster drew it")
	_arena.run(0.4)
	check_equal(_smash.smash_count(), 0, "home in time")


## The button held, it smashes again about every 1.8 seconds, never two at once.
func test_held_it_smashes_again_and_again() -> void:
	_arena.install_cards(0, 0, ["flail"], 0.35)
	var slams: Array[float] = []
	_arena.bus.cue_shown.connect(func(_actor: int, cue: StringName, _at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == CarrierSmash.SLAM_CUE:
			slams.append(_arena.time))
	var most: int = 0
	for _n in roundi(6.0 / STEP):
		_arena.cast(0, 0)
		_arena.run(STEP)
		most = maxi(most, _smash.smash_count())
	check(slams.size() >= 3, "it goes on (%s)" % [slams])
	for n in range(1, slams.size()):
		check(absf(slams[n] - slams[n - 1] - 1.8) < 0.06, "every 1.8 s (%.2f)" % (slams[n] - slams[n - 1]))
	check_equal(most, 1, "one at a time")


func test_it_comes_down_short_of_a_wall() -> void:
	_arena.add_wall(Rect2(80.0, -60.0, 32.0, 120.0))
	var behind: Node2D = _arena.add_imp(Vector2(125.0, 0.0))
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it comes down")
	check(_smash.ball_of(0).x < 80.0 and _smash.ball_of(0).x > 50.0, "this side of the wall (%s)" % _smash.ball_of(0))
	_arena.run(1.2)
	check_equal(_arena.lost(behind), 0, "nobody behind the wall is struck")


## A hand is held higher than its body's feet, so against a wall above it is in the wall: the ball is thrown, held and hauled
## home all the same (before the review of 2026-12-31 it was let go of there with no slam).
func test_against_a_wall_above_it_smashes_all_the_same() -> void:
	var hand := Vector2(0.0, -12.0)
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		_arena.add_wall(Rect2(-200.0, -40.0, 400.0, 32.0))
		var table: SpellRuntime.ActorsScript = _arena.projectiles.actor_table()
		var body: Node2D = _arena.add_guard(0, Vector2.ZERO)
		check(table != null and table.node_of(0) == body, "its body is on the floor below")
		_arena.install_cards(0, 0, ["flail"])
		_arena.spells.set_aim(0, Vector2.ZERO, way, hand)
		_arena.spells.cast_staff(0, 0, Vector2.ZERO, way, 0.0)
		check(_run_to(CarrierSmash.DOWN), "%s: it slams" % way)
		var at: Vector2 = _smash.ball_of(0)
		check(at.y > -8.0, "%s: on the floor (%s)" % [way, at])
		check(way == Vector2.UP or at.length() > 100.0, "%s: as far ahead as ever (%s)" % [way, at])
		check(_run_to(CarrierSmash.HOME), "%s: and is hauled home" % way)
		_arena.run(0.6)
		check(_smash.smash_on(0), "%s: all the way" % way)
		_again()


## Standing hard against a wall on each side, in each corner and beside a pit, aimed every way (with its hand above its feet, so
## in the wall above it): the slam and the haul both strike the foe there, the ball is never in a wall, and it comes home.
func test_hard_against_walls_corners_and_pits_it_strikes_every_way() -> void:
	var sides: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	var places: Array[Array] = [[Vector2.RIGHT], [Vector2.LEFT], [Vector2.DOWN], [Vector2.UP], [Vector2.RIGHT, Vector2.UP], [Vector2.RIGHT, Vector2.DOWN], [Vector2.LEFT, Vector2.UP], [Vector2.LEFT, Vector2.DOWN]]
	for pits: bool in [false, true]:
		for place: Array in places:
			for way: Vector2 in sides:
				_hard_against(place, way, pits)
				_again()


func _hard_against(place: Array, way: Vector2, pits: bool) -> void:
	var said: String = "%s %s, aimed %s" % ["pit" if pits else "wall", place, way]
	var rects: Array[Rect2] = []
	for side: Vector2 in place:
		# (Its near face on the cells' lines, 8 px off: a wizard's body is 6 wide.)
		rects.append(Rect2(side * 72.0 - Vector2.ONE * 64.0, Vector2.ONE * 128.0).grow_individual(200.0 * absf(side.y), 200.0 * absf(side.x), 200.0 * absf(side.y), 200.0 * absf(side.x)))
	if pits:
		_arena.projectiles.set_holes(rects)
	else:
		for rect: Rect2 in rects:
			_arena.add_wall(rect)
	var grid: RoomGrid = _arena.projectiles.grid()
	var hand := Vector2(0.0, -12.0)
	_arena.add_guard(0, Vector2.ZERO)
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["flail"], SLOW).nodes[0]
	var blocked: bool = place.has(way)
	# On the open floor: by the wizard when it slams the wall before it, else where the ball comes down.
	var open := Vector2.ZERO
	for side: Vector2 in place:
		open -= side
	var foe: Node2D = _arena.add_imp(open.normalized() * 14.0 if blocked else way * 112.0)
	var near: Node2D = _arena.add_imp(way * 50.0) if not blocked else null
	_arena.spells.set_aim(0, Vector2.ZERO, way, hand)
	_arena.spells.cast_staff(0, 0, Vector2.ZERO, way, 0.0)
	check(_run_to(CarrierSmash.DOWN), "%s: it slams" % said)
	check(_health_lost(foe) >= spell.hit.damage - 0.01, "%s: who is there is struck (%.1f)" % [said, _health_lost(foe)])
	check(_run_to(CarrierSmash.HOME), "%s: and is hauled" % said)
	var home: bool = false
	for _n in 90:
		if not _smash.smash_on(0):
			break
		var ball: Vector2 = _smash.ball_of(0)
		check(pits or grid.line_clear(ball, ball), "%s: never in a wall (%s)" % [said, ball])
		home = ball.distance_to(hand) < 28.0
		_arena.run(STEP)
	check(home and not _smash.smash_on(0), "%s: all the way home" % said)
	if near != null:
		check(_health_lost(near) >= spell.later_hit.damage - 0.01, "%s: the haul strikes who is in its way" % said)


func test_it_comes_down_at_the_edge_of_a_pit_not_in_it() -> void:
	_arena.projectiles.set_holes([Rect2(90.0, -60.0, 80.0, 120.0)] as Array[Rect2])
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it comes down")
	var at: Vector2 = _smash.ball_of(0)
	check(at.x < 90.0 and at.x > 75.0 and not _arena.projectiles.grid().is_hole(at), "at its edge (%s)" % at)


## Its caster walks behind a pillar while the ball is out: the chain lies round the corner, the ball comes home round it,
## never through it, and never sticks.
func test_it_is_hauled_round_a_corner() -> void:
	var pillar := Rect2(20.0, 20.0, 60.0, 60.0)
	_arena.add_wall(pillar)
	_arena.install_cards(0, 0, ["flail"], SLOW)
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it is down")
	var bent: bool = false
	var last: Vector2 = Vector2.INF
	for n in 90:
		_walk_to(Vector2(0.0, minf(240.0 * STEP * n, 100.0)) if n < 25 else Vector2(minf(240.0 * STEP * (n - 25), 60.0), 100.0))
		if _smash.smash_on(0):
			bent = bent or not _smash.bends_of(0).is_empty()
			last = _smash.ball_of(0)
			check(not pillar.grow(-0.5).has_point(last), "never inside the pillar (%s)" % last)
		_arena.run(STEP)
	check(bent, "the chain lay round its corner")
	check(last.distance_to(Vector2(60.0, 100.0)) < 40.0, "home round the pillar (%s)" % last)
	check_equal(_smash.smash_count(), 0, "and over in time")


## Walking along a wall's underside past its end, a hand comes out of the wall (or goes into it) a step up from its feet: the
## chain lies round the corner there, and is never let go (found by the second review, 2026-12-31).
func test_a_hand_passing_a_walls_end_keeps_its_chain() -> void:
	for out: bool in [true, false]:
		for n in 15:
			_arena.add_wall(Rect2(-200.0, -200.0, 200.0, 192.0))
			var guard: Node2D = _arena.add_guard(0, Vector2.ZERO)
			var from: float = 9.0 + 0.1 * n
			var x: float = from if not out else -from
			_walk_under(guard, x, Vector2.UP if not out else Vector2.LEFT)
			_arena.install_cards(0, 0, ["flail"], SLOW)
			_arena.spells.cast_staff(0, 0, Vector2(x, -2.0), Vector2.UP if not out else Vector2.LEFT, 0.0)
			check(_run_to(CarrierSmash.DOWN), "it slams")
			var last: Vector2 = Vector2.INF
			for _step in 90:
				x = move_toward(x, 40.0 if out else -40.0, 1.5)
				_walk_under(guard, x, Vector2.UP if not out else Vector2.LEFT)
				_arena.run(STEP)
				if _smash.smash_on(0):
					last = _smash.ball_of(0)
			check(last.distance_to(Vector2(x, -8.0)) < 30.0, "from %.1f: hauled home (%s to %.0f)" % [from, last, x])
			_again()


## Player 1's wizard with its feet at `x`, 6 px under the wall's face at y -8.
func _walk_under(guard: Node2D, x: float, way: Vector2) -> void:
	var feet := Vector2(x, -2.0)
	Actor.set_place_of(guard, feet)
	_arena.move_caster(0, feet)
	_arena.spells.set_aim(0, feet, way, feet + Vector2(0.0, -12.0))


## A wizard's feet stand as near as 6 px to a lip.
func test_at_a_lip_it_slams_on_the_floor() -> void:
	_arena.projectiles.set_holes([Rect2(-200.0, -200.0, 400.0, 192.0)] as Array[Rect2])
	_walk_under(_arena.add_guard(0, Vector2.ZERO), 0.0, Vector2.UP)
	_arena.install_cards(0, 0, ["flail"], SLOW)
	_arena.spells.cast_staff(0, 0, Vector2(0.0, -2.0), Vector2.UP, 0.0)
	check(_run_to(CarrierSmash.DOWN), "it slams")
	check(not _arena.projectiles.grid().is_hole(_smash.ball_of(0)), "on the floor (%s)" % _smash.ball_of(0))


## A wall raised between: the ball stops at it, and its chain lets go.
func test_a_wall_raised_in_its_way_stops_it() -> void:
	var near: Node2D = _arena.add_imp(Vector2(20.0, 0.0))
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it is down")
	_arena.add_wall(Rect2(50.0, -40.0, 10.0, 80.0))
	var least: float = INF
	for _n in 90:
		if _smash.smash_on(0):
			least = minf(least, _smash.ball_of(0).x)
		_arena.run(STEP)
	check(least > 59.0, "it never goes through (%.1f)" % least)
	check_equal(_smash.smash_count(), 0, "its chain lets go")
	check_equal(_arena.lost(near), 0, "nobody behind the wall is struck")


## Its caster gone past a wall in one step (a teleport): no chain follows there.
func test_a_teleport_past_a_wall_lets_go_of_it() -> void:
	_arena.add_wall(Rect2(-60.0, 20.0, 200.0, 20.0))
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.DOWN), "it is down")
	_walk_to(Vector2(0.0, 90.0))
	_arena.run(STEP * 2.0)
	check_equal(_smash.smash_count(), 0, "let go")


func test_its_caster_is_spared() -> void:
	var own: Node2D = _arena.add_guard(0, Vector2(4.0, 0.0))
	var mate: Node2D = _arena.add_mate(Vector2(70.0, 0.0), 1)
	var hits: Array = []
	_arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	_arena.install_cards(0, 0, ["flail"])
	_arena.cast(0, 0)
	_arena.run(1.8)
	check(not hits.has(own), "its caster's own body is not struck")
	check(hits.has(mate), "a teammate in its way is")


# --- What the cards do ------------------------------------------------------------------------------


func _landings(cards: Array) -> Array[Vector2]:
	var found: Array[Vector2] = []
	_arena.install_cards(0, 0, cards)
	_arena.bus.cue_shown.connect(func(_actor: int, cue: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == CarrierSmash.SLAM_CUE:
			found.append(at))
	_arena.cast(0, 0)
	_arena.run(2.6)
	return found


func test_more_shots_are_a_fan_of_slams_and_nova_a_ring_of_them() -> void:
	var three: Array[Vector2] = _landings(["plus_two", "flail"])
	check_equal(three.size(), 3, "three slams")
	for at in three:
		check(absf(at.length() - 118.0) < 0.5 and at.x > 90.0, "in a fan ahead (%s)" % at)
	_again()
	var ring: Array[Vector2] = _landings(["nova", "flail"])
	check_equal(ring.size(), 8, "eight")
	var middle := Vector2.ZERO
	for at in ring:
		middle += at
	check(middle.length() < 1.0, "all round (%s)" % middle)


func test_an_echo_smashes_the_same_spot_again_at_its_share() -> void:
	var imp: Node2D = _arena.add_imp(Vector2(118.0, 20.0))
	var compiled: CompiledStaff = _arena.install_cards(0, 0, ["echo", "flail"], SLOW)
	var slams: Array[Vector2] = []
	var after: Array[float] = []
	_arena.bus.cue_shown.connect(func(_actor: int, cue: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == CarrierSmash.SLAM_CUE:
			slams.append(at))
	_arena.cast(0, 0)
	var walked: float = 0.0
	for _n in 150:
		# Its caster walks on meanwhile: the second comes down where the first did all the same.
		walked = minf(walked + 60.0 * STEP, 30.0)
		_walk_to(Vector2(0.0, -walked))
		_arena.run(STEP)
		if slams.size() > after.size():
			after.append(_health_lost(imp))
	check_equal(slams.size(), 2, "it smashes twice")
	if slams.size() == 2:
		check(slams[0].distance_to(slams[1]) < 0.01, "on the same spot (%s)" % [slams])
		var spell: CompiledSpell = compiled.nodes[0]
		check(spell.echo_hit.damage < spell.hit.damage and spell.echo_later_hit.damage < spell.later_hit.damage, "both of its hits an echo's")


func test_on_hit_and_on_expire_cast_from_where_it_struck() -> void:
	_arena.add_imp(Vector2(118.0, 20.0))
	_arena.install_cards(0, 0, ["on_hit", "flail", "bolt"])
	_arena.cast(0, 0)
	var shots: Array = _arena.run_watching_shots(0.9)
	check(not shots.is_empty(), "On Hit casts")
	for pair: Array in shots:
		check((pair[0] as Vector2).x > 90.0, "from whom it struck (%s)" % pair[0])
	_again()
	_arena.install_cards(0, 0, ["on_expire", "flail", "bolt"])
	_arena.cast(0, 0)
	shots = _arena.run_watching_shots(1.8)
	check(not shots.is_empty(), "On Expire casts")
	for pair: Array in shots:
		check((pair[0] as Vector2).distance_to(Vector2(118.0, 0.0)) < 24.0, "from where it came down (%s)" % pair[0])


func test_shield_and_deflect_guard_the_slam_and_the_way_home() -> void:
	for card: String in ["shield", "deflect"]:
		for x: float in [118.0, 50.0]:
			var stopped: Array = []
			_arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: stopped.append(1))
			_arena.bus.shot_deflected.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: stopped.append(1))
			_arena.install_cards(0, 0, [card, "flail"], SLOW)
			var enemy: int = preload("res://tests/support/actor_seats.gd").enemy(_arena.projectiles.actors)
			_arena.cast(0, 0)
			check(_run_to(CarrierSmash.OVER), "it leaves")
			# (One hanging nearly still where the ball will pass or come down.)
			_arena.projectiles.spawn(enemy, Vector2(x, 0.0), Vector2(0.0, 1.0), 3.0, 4.0, _arena.projectiles.LAYER_PLAYER)
			_arena.run(1.3)
			check_equal(stopped.size(), 1, "%s, a shot %.0f px out" % [card, x])
			_again()


## A payload's smash is held by no staff: it is heaved and hauled home by its stand-in where it was cast.
func test_a_payloads_smash_is_whole() -> void:
	_arena.add_imp(Vector2(60.0, 0.0))
	var far: Node2D = _arena.add_imp(Vector2(178.0, 0.0))
	_arena.install_cards(0, 0, ["on_hit", "bolt", "flail"])
	_arena.cast(0, 0)
	_arena.run(3.0)
	check(_arena.lost(far) > 0, "it slams as far ahead of where it was cast")
	check_equal(_smash.smash_count(), 0, "and comes home")


## The same cards in a foe's hands are the whirl, a payload's too (`CompiledSpell.foe`).
func test_a_foe_never_smashes() -> void:
	_arena.add_imp(Vector2(34.0, 0.0))
	for cards: Array in [["flail"], ["on_hit", "bolt", "flail"], ["plus_two", "flail"]]:
		_arena.install_cards(0, 0, cards, 0.0, true)
		_arena.cast(0, 0)
		var whirled: bool = false
		for _n in 90:
			_arena.run(STEP)
			whirled = whirled or CarrierFlail.of(_arena.spells).whirl_count() > 0
			check_equal(_smash.smash_count(), 0, "%s: no smash" % [cards])
		check(whirled, "%s: a foe's whirls" % [cards])


## An AI that casts it (a bot, a wizard's copy) stands off as far as the slam strikes, but casts at who has come nearer too,
## since the haul strikes all the way home (before: it stood with a foe on it and never pressed).
func test_an_ai_stands_off_for_the_slam_and_casts_up_close_too() -> void:
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["flail"]).nodes[0]
	var sense: CastSense = CastSense.of(_arena.spells.compile_staff([&"flail"] as Array[StringName], ArenaScript.plain_staff(1)).casts[0])
	var slam: float = CarrierSmash.slam_reach(spell)
	check(is_equal_approx(sense.stands_from, spell.ray_length - slam) and is_equal_approx(sense.blow_at, spell.ray_length), "it stands for the slam (%.0f, %.0f)" % [sense.stands_from, sense.blow_at])
	check(sense.strikes_at(20.0, 8.0) and sense.strikes_at(118.0, 8.0) and not sense.strikes_at(190.0, 8.0), "and strikes from its feet to the slam's far edge")


## The brain's band: it backs off to where the slam comes down (`AIBrain._read_staffs` by `CastSense.stands_from`).
func test_a_brain_with_it_keeps_its_distance() -> void:
	var fx := preload("res://tests/gameplay/ai/ai_fixture.gd").new(root, 1)
	fx.players[0].set_local_place(Vector2(30.0, 0.0))
	var body: Actor = fx.staffed_enemy([[&"flail"]], Vector2.ZERO, preload("res://content/enemies/profiles/bearer.tres"))
	fx.run_all(5)
	var whirl: float = (fx.ai(body).brain as AIBrain).band_min
	var hands: CompiledStaff = fx.spells.compile_staff([&"flail"] as Array[StringName], ArenaScript.plain_staff(1))
	fx.spells.install_staff(body.id, 0, hands)
	(fx.ai(body).brain as AIBrain).staffs_changed()
	fx.run_all(30)
	var smash: float = (fx.ai(body).brain as AIBrain).band_min
	check(whirl < 40.0 and smash > 60.0, "near for a whirl, off for a smash (%.0f, %.0f)" % [whirl, smash])
	fx.free_all()


# --- What Feel reads --------------------------------------------------------------------------------

## A view read again and again tells the same of its balls as one made now: nothing of a frame before is left in them (the
## detached views' comparison, tests/support/views_now.gd).
func test_a_view_used_again_holds_nothing_of_before() -> void:
	_arena.add_wall(Rect2(20.0, 20.0, 60.0, 60.0))
	_arena.install_cards(0, 0, ["plus_two", "flail"], SLOW)
	_arena.cast(0, 0)
	var used := SmashView.new()
	var most: int = 0
	var bent: int = 0
	for n in 130:
		if n > 45:
			_walk_to(Vector2(0.0, minf(4.0 * (n - 45), 100.0)))
		_arena.run(STEP)
		_smash.read_view(used)
		var made := SmashView.new()
		_smash.read_view(made)
		most = maxi(most, made.balls)
		check_equal(made.id.size(), made.balls, "a new one is as long as its balls")
		for r in made.balls:
			bent = maxi(bent, made.bends[r])
		check_equal(used.bend.slice(0, made.bend.size()), made.bend, "frame %d: the same corners" % n)
		check_equal(used.at.slice(0, made.at.size()), made.at, "frame %d: the same places" % n)
	check(most == 3 and bent > 0, "three balls, one round a corner (%d, %d)" % [most, bent])



func test_its_view_is_the_balls_out() -> void:
	_arena.install_cards(0, 0, ["plus_two", "flail"])
	_arena.cast(0, 0)
	check(_run_to(CarrierSmash.OVER), "they leave")
	_arena.run(STEP * 4.0)
	var view: SmashView = _arena.spells.view.smashes()
	check_equal(view.balls, 3, "three")
	for ball in view.balls:
		check(view.over[ball] > 0.0 and view.over[ball] < 1.0 and view.home[ball] == 0.0, "on their way over")
		check_equal(view.held[ball], 1, "a staff's")
	check(CarrierSmash.height_at(0.0) > 30.0 and CarrierSmash.height_at(0.4) > CarrierSmash.height_at(0.0) and is_zero_approx(CarrierSmash.height_at(1.0)), "up, higher, and down on the floor")


## A thing in its place at every step: from the staff's tip to the staff's tip, no jump (docs/STYLE.md, "Smooth").
func test_its_look_never_jumps() -> void:
	var looks := preload("res://gameplay/feel/smash_looks.gd").new()
	root.add_child(looks)
	var tip := Vector2(16.0, 0.0)
	looks.staff_tip = func(_caster: int, _at: Vector2) -> Vector2: return tip
	_arena.install_cards(0, 0, ["flail"], SLOW)
	_arena.cast(0, 0)
	var last_at := Vector2.INF
	var last_radius: float = 0.0
	var most: float = 0.0
	var grew: float = 0.0
	var first_radius: float = 0.0
	for _n in 120:
		_arena.run(STEP)
		looks.step(_arena.spells.view.smashes(), func(_actor: int) -> int: return 0, null, STEP)
		if _smash.smash_count() == 0:
			continue
		if last_at.is_finite():
			most = maxf(most, looks.drawn_at(0).distance_to(last_at))
			grew = maxf(grew, absf(looks.drawn_radius(0) - last_radius))
		else:
			first_radius = looks.drawn_radius(0)
			check(looks.drawn_at(0).distance_to(tip) < 10.0, "it leaves the staff's tip (%s)" % looks.drawn_at(0))
		last_at = looks.drawn_at(0)
		last_radius = looks.drawn_radius(0)
	check(absf(first_radius - StaffFlail.HEAD_RADIUS) < 1.0, "as big as the staff's own ball (%.1f)" % first_radius)
	check(last_at.distance_to(tip) < 12.0 and absf(last_radius - StaffFlail.HEAD_RADIUS) < 1.2, "and is back on it as small (%s, %.1f)" % [last_at, last_radius])
	# (A ball flung four tiles in a third of a second goes this fast; a jump would be from its tip to its way.)
	check(most < 18.0, "no jump between two frames (%.1f px)" % most)
	check(grew < 2.2, "nor of its size (%.2f)" % grew)
	check(looks.furrow_marks() > 5, "it leaves a furrow (%d)" % looks.furrow_marks())
	for _n in 100:
		looks.step(_arena.spells.view.smashes(), func(_actor: int) -> int: return 0, null, STEP)
	check(looks.drawn() == 0 and looks.furrow_marks() == 0, "and all of it fades")
	looks.free()
