extends "res://tests/support/suite.gd"
## The Pallbearer (content/enemies/pallbearer/; docs/milestones/graveyard.md, "Enemies"): a slow heavy
## stray with a slab before it (`FrontGuard`) that stops every shot from its front. It turns slowly, so
## one player alone gets round it with a plain bolt; and it puts the slab in the ground to lift its
## hammer, from the wind-up's start until a second after, so waiting for the hammer works too, and a
## stagger breaks that hammer. The fights step at the game's own tick (`TickScript.DT`).
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const BEARER: EnemyBase = preload("res://content/enemies/pallbearer/pallbearer.tres")

## A plain wizard's walk (px/s), well under what one walks, and how often it casts its bolt.
const WALK: float = 80.0
const BOLT_EVERY: float = 0.5
const BOLT_SPEED: float = 260.0
const BOLT_DAMAGE: float = 3.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


## A Pallbearer at the origin, aiming at the player (to its right).
func _bearer(player_at: Vector2) -> Actor:
	_world.players[0].set_local_place(player_at)
	var body: Actor = BEARER.scene.instantiate() as Actor
	AiFixture.ai(body).profile = BEARER.profile
	body.data = BEARER
	_world.wire(body)
	root.add_child(body)
	body.ticking = false
	body.aim = player_at.normalized()
	_world.enemies.append(body)
	return body


func _tick(body: Actor) -> void:
	body.step(TickScript.DT)
	body.set_local_place(body.position + body.velocity * TickScript.DT)
	_world.combat.step(TickScript.DT)
	_world.projectiles.step(TickScript.DT)
	_world.spells.call("step", TickScript.DT)
	_world.board.step(TickScript.DT)


func _middle(body: Actor) -> Vector2:
	return body.place() + body.body_offset


## The player's bolt from `from` at the body's middle.
func _shoot(body: Actor, from: Vector2, speed: float = BOLT_SPEED) -> void:
	_world.projectiles.spawn(_world.players[0].id, from, (_middle(body) - from).normalized() * speed, 3.0, 2.0, ManagerScript.LAYER_ENEMY)


## True when a shot from `degrees` off the body's aim, `speed` px/s, reaches it (it hits, or is stopped).
func _reaches(degrees: float, speed: float, away: float = 60.0, size: float = 1.0) -> bool:
	var body: Actor = _bearer(Vector2(400.0, 0.0))
	body.set_size(size)
	# It stands, so a slow shot meets it from the way it was sent.
	body.mover.speed = 0.0
	var blocked: Array[int] = []
	var hits: Array[int] = []
	var on_block := func(by: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(by)
	var on_hit := func(_caster: int, target: Node, _at: Vector2, _way: Vector2) -> void: hits.append(1 if target == body else 0)
	_world.bus.shot_blocked.connect(on_block)
	_world.bus.projectile_impact.connect(on_hit)
	_shoot(body, _middle(body) + body.aim.rotated(deg_to_rad(degrees)) * away * size, speed)
	for n in ceili((away * size / speed + 0.2) / TickScript.DT):
		_tick(body)
	_world.bus.shot_blocked.disconnect(on_block)
	_world.bus.projectile_impact.disconnect(on_hit)
	check_equal(blocked.size() + hits.count(1), 1, "%d degrees at %d px/s: it is stopped or it hits" % [degrees, speed])
	_world.enemies.erase(body)
	body.free()
	return hits.count(1) == 1


func test_the_slab_stops_shots_from_the_front_alone() -> void:
	for speed: float in [60.0, BOLT_SPEED, 1200.0]:
		for degrees: float in [0.0, 40.0, -40.0]:
			check(not _reaches(degrees, speed), "%d degrees off its front at %d px/s: stopped" % [degrees, speed])
		for degrees: float in [100.0, -100.0, 140.0, 180.0]:
			check(_reaches(degrees, speed), "%d degrees off its front at %d px/s: it hits" % [degrees, speed])


## Regression (the review): a shot of 420 to 800 px/s that stood just outside the reach at one step and
## in the body at the next slipped through, as it was looked for too few steps ahead.
func test_no_speed_or_distance_slips_past_the_slab() -> void:
	for speed: float in [360.0, 420.0, 480.0, 540.0, 600.0, 700.0, 800.0, 1000.0]:
		for step in 12:
			var away: float = 50.0 + step * 1.3
			check(not _reaches(0.0, speed, away), "%d px/s from %.1f px: stopped" % [speed, away])
	for speed: float in [600.0, 1200.0]:
		check(not _reaches(0.0, speed, 50.0, 2.0) and _reaches(180.0, speed, 50.0, 2.0), "a body twice the size at %d px/s: its front alone" % speed)


## One player alone, a plain bolt every half a second, for `seconds`: the share of its health the
## Pallbearer lost. `round`: the player walks round it at `radius`; else it backs off straight away.
func _fight(seconds: float, round: bool, radius: float) -> float:
	var body: Actor = _bearer(Vector2(radius, 0.0))
	var player: Actor = _world.players[0]
	var lost: Array[float] = [0.0]
	var on_hit := func(_caster: int, target: Node, _at: Vector2, _way: Vector2) -> void: lost[0] += BOLT_DAMAGE if target == body else 0.0
	_world.bus.projectile_impact.connect(on_hit)
	var wait: float = 0.0
	for n in ceili(seconds / TickScript.DT):
		var out: Vector2 = player.place() - body.place()
		if round:
			player.set_local_place(body.place() + out.normalized().rotated(WALK * TickScript.DT / radius) * radius)
		else:
			player.set_local_place(body.place() + out.normalized() * radius)
		wait -= TickScript.DT
		if wait <= 0.0:
			wait = BOLT_EVERY
			_shoot(body, player.place())
		_tick(body)
	_world.bus.projectile_impact.disconnect(on_hit)
	_world.enemies.erase(body)
	body.free()
	return lost[0] / BEARER.max_health


func test_walking_round_it_beats_it_and_standing_off_does_not() -> void:
	check_equal(_fight(8.0, false, 60.0), 0.0, "from its front, out of the hammer's reach: nothing gets past the slab")
	check(_fight(30.0, true, 60.0) >= 1.0, "walking round it, one plain bolt every half a second beats it inside 30 s")


## Steps until it winds up its hammer (true) or `seconds` pass.
func _until_it_winds(body: Actor, seconds: float = 4.0) -> bool:
	for n in ceili(seconds / TickScript.DT):
		_tick(body)
		if body.caster.is_winding(0):
			return true
	return false


func test_its_hammer_leaves_it_open_and_the_slab_comes_back() -> void:
	var body: Actor = _bearer(Vector2(24.0, 0.0))
	check(_until_it_winds(body), "it winds up its hammer at a player in reach")
	var wind: float = body.caster.wind_left(0)
	check(wind >= 0.9, "a second's warning: %.2f s" % wind)
	var open: float = 0.0
	var before: float = 0.0
	while body.front_guard.is_guarding() and before < 1.0:
		_tick(body)
		before += TickScript.DT
	check(before < 0.25, "the slab is down soon after the wind-up starts: %.2f s" % before)
	# Out of its reach, so it does not swing again.
	while body.caster.is_winding(0):
		_tick(body)
		open += TickScript.DT
	_world.players[0].set_local_place(Vector2(300.0, 0.0))
	check(open > 0.6, "open to a shot from the front through the wind-up: %.2f s" % open)
	var after: float = 0.0
	while not body.front_guard.is_guarding() and after < 5.0:
		_tick(body)
		after += TickScript.DT
	check(after > 0.8 and after < 1.8, "and about a second after it: %.2f s" % after)


func test_a_stagger_breaks_its_hammer_and_it_stays_open() -> void:
	var body: Actor = _bearer(Vector2(24.0, 0.0))
	check(_until_it_winds(body), "it winds up")
	for n in ceili(0.3 / TickScript.DT):
		_tick(body)
	var before: float = _world.players[0].health.health
	# Hits past its interrupt mark, from its front.
	_world.combat.hit(_world.players[0].id, body, BEARER.max_health * 0.3, Vector2.LEFT, 0.0)
	_tick(body)
	check(not body.caster.is_winding(0), "a stagger breaks the wind-up")
	check(not body.front_guard.is_guarding(), "and the slab is still down")
	check_equal(_world.players[0].health.health, before, "no hammer came down")


func test_it_turns_slowly_whoever_drives_it() -> void:
	var body: Actor = _bearer(Vector2(-200.0, 0.0))
	body.aim = Vector2.RIGHT
	for n in ceili(1.0 / TickScript.DT):
		_tick(body)
	var turned: float = absf(rad_to_deg(Vector2.RIGHT.angle_to(body.aim)))
	check(turned > 30.0 and turned <= body.front_guard.turn_speed * 1.05, "it is not round yet after a second: %.0f degrees" % turned)


func test_the_slab_is_drawn_before_it_from_every_side() -> void:
	var body: Actor = _bearer(Vector2(200.0, 0.0))
	var slab := body.get_node(^"Sprite/Slab") as TurnedPart
	check_equal(slab.hframes * slab.vframes, slab.turns * slab.stages, "a frame for each turn of each stage")
	var pose := BodyPose.new()
	for turn in slab.turns:
		pose.aim = Vector2.RIGHT.rotated(TAU * turn / slab.turns)
		pose.guard = 1.0
		slab.show_pose(pose)
		check_equal(slab.frame, turn, "turn %d" % turn)
		check(slab.visible and (slab.position - slab.rest_position).dot(pose.aim) > 0.0, "turn %d: on the side it faces" % turn)
		check_equal(slab.show_behind_parent, pose.aim.y < 0.0, "turn %d: behind the body when it faces away" % turn)
	pose.guard = 0.5
	slab.show_pose(pose)
	check(slab.visible and slab.frame >= slab.turns, "half down: a later stage")
	pose.guard = 0.0
	slab.show_pose(pose)
	check(not slab.visible, "down: in the ground")


## Its body strains, winds up, is struck and reels; the slab is drawn where it blocks all the while: at its
## distance along the aim from the body's own place, never turned, bent or stretched.
func test_the_slab_is_drawn_where_it_blocks_whatever_the_body_does() -> void:
	var body: Actor = _bearer(Vector2(24.0, 0.0))
	var slab := body.get_node(^"Sprite/Slab") as TurnedPart
	var trunk := body.get_node(^"Sprite/Trunk") as StaffPart
	var turned: float = 0.0
	var raised: float = 0.0
	var off: float = 0.0
	var bent: bool = false
	for n in 300:
		if n == 200:
			_world.combat.hit(_world.players[0].id, body, 4.0, Vector2(-1.0, 0.0), 40.0)
		if n == 230:
			_world.combat.daze(body.id, 1.0)
		_tick(body)
		turned = maxf(turned, absf(rad_to_deg(trunk.rotation)))
		raised = maxf(raised, rad_to_deg((body.get_node(^"Sprite/Trunk/ArmLeft") as StaffPart).rotation))
		var place: Transform2D = body.global_transform.affine_inverse() * slab.global_transform
		var aim: Vector2 = body.seen.aim
		var wanted: Vector2 = Vector2(aim.x, aim.y * TurnedPart.FLOOR_SHORT) * slab.distance
		off = maxf(off, place.origin.distance_to(wanted))
		bent = bent or not place.x.is_equal_approx(Vector2(0.5, 0.0)) or not place.y.is_equal_approx(Vector2(0.0, 0.5))
	check(turned > 8.0, "its body leans and strains: %f degrees" % turned)
	check(raised > 45.0, "its limbs go up for the hammer: %f degrees" % raised)
	check(off <= 0.51, "the slab stays before it: %f px off at most (half a pixel's rounding)" % off)
	check(not bent, "never turned, bent or stretched")
	# Feel squashes a struck body's `Sprite` about its own place: at the feet, or the slab would leave the floor.
	check_equal((body.get_node(^"Sprite") as Sprite2D).position, Vector2.ZERO, "squashed about its feet")
