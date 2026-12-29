extends "res://tests/support/suite.gd"
## What a body carries before it (`FrontGuard`; docs/milestones/third-place.md, BJ6) stops, on a plain body: rays
## from its front alone with `stops_beams` (`ShotFronts`), falling shots unless they land past it; what opens and
## shuts it (its casts by their cue, a phase, a daze), and what being shut costs. Shots: the Pallbearer's test.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SHUTS: StringName = &"test_shuts"
const FAR: Vector2 = Vector2(3000.0, 0.0)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(FAR)


func after_each() -> void:
	fx.free_all()


## A body that stands at the origin and aims right, its guard as `set_up` ((guard: FrontGuard) -> void) says.
func _body(set_up: Callable = Callable(), data: EnemyBase = null) -> Actor:
	if data == null:
		data = Fixture.staffed([])
	data.move_speed = 0.0
	data.max_health = 1000.0
	var guard := FrontGuard.new()
	guard.reach = 30.0
	guard.stops_beams = true
	if set_up.is_valid():
		set_up.call(guard)
	var body: Actor = data.scene.instantiate() as Actor
	body.add_child(guard)
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	body.aim = Vector2.RIGHT
	fx.run(body, 1)
	body.aim = Vector2.RIGHT
	fx.run(body, 1)
	return body


func _middle(body: Actor) -> Vector2:
	return body.place() + body.body_offset


## Whether a ray at the body from `degrees` off its aim hits it.
func _ray_hits(body: Actor, degrees: float, width: float = 0.0, away: float = 120.0, length: float = 300.0) -> bool:
	var hits: Array[int] = [0]
	var on_hit := func(_caster: int, target: Node, _at: Vector2, _way: Vector2) -> void: hits[0] += 1 if target == body else 0
	fx.bus.projectile_impact.connect(on_hit)
	var out: Vector2 = body.aim.rotated(deg_to_rad(degrees))
	fx.projectiles.ray(fx.players[0].id, _middle(body) + out * away, -out, length, 0, ManagerScript.LAYER_ENEMY, 0, width)
	fx.bus.projectile_impact.disconnect(on_hit)
	return hits[0] > 0


func test_a_ray_ends_at_its_front_and_hits_from_round_it() -> void:
	var body: Actor = _body()
	check(not fx.projectiles.walks_batch(), "beams drawn together are each asked of it, so none is drawn through it")
	for width: float in [0.0, 6.0]:
		for degrees: float in [0.0, 45.0, -45.0]:
			check(not _ray_hits(body, degrees, width), "%d degrees off its front, %d px wide: stopped" % [degrees, width])
			check(absf(fx.projectiles.ray_end.distance_to(_middle(body)) - 30.0 - width) < 0.5, "at its reach (%.1f px out)" % fx.projectiles.ray_end.distance_to(_middle(body)))
		for degrees: float in [100.0, -100.0, 180.0]:
			check(_ray_hits(body, degrees, width), "%d degrees off its front: it hits" % degrees)
	check(not _ray_hits(body, 0.0, 0.0, 26.0), "one cast from inside its reach is before it still")
	fx.projectiles.ray(fx.players[0].id, _middle(body) + Vector2(26.0, 0.0), Vector2.RIGHT, 200.0, 0, ManagerScript.LAYER_PLAYER)
	check(absf(fx.projectiles.ray_end.x - _middle(body).x - 226.0) < 0.5, "and cast away from it goes its way")


func test_a_slab_stops_no_ray_and_costs_the_rays_nothing() -> void:
	var body: Actor = _body(func(guard: FrontGuard) -> void: guard.stops_beams = false)
	check(_ray_hits(body, 0.0), "as the Pallbearer's: a beam passes")
	check(fx.projectiles.fronts.live == 0 and fx.projectiles.walks_batch(), "nothing is laid, so the rays walk together as ever")


func test_what_goes_past_it_and_what_is_its_own() -> void:
	var body: Actor = _body()
	fx.projectiles.ray(body.id, _middle(body) + Vector2(100.0, 0.0), Vector2.LEFT, 60.0, 0, ManagerScript.LAYER_PLAYER)
	check(absf(fx.projectiles.ray_end.x - _middle(body).x - 40.0) < 0.5, "a ray short of it goes its way")
	fx.projectiles.ray(body.id, _middle(body) + Vector2(28.0, 0.0), Vector2.RIGHT, 200.0, 0, ManagerScript.LAYER_PLAYER)
	check(absf(fx.projectiles.ray_end.x - _middle(body).x - 228.0) < 0.5, "its own team's passes")
	fx.projectiles.ray(fx.players[0].id, _middle(body), Vector2.RIGHT, 200.0, 0, ManagerScript.LAYER_PLAYER, 0, 0.0, body)
	check(absf(fx.projectiles.ray_end.x - _middle(body).x - 200.0) < 0.5, "and one that jumps on from it")


func test_a_falling_ray_lands_behind_it() -> void:
	var body: Actor = _body()
	fx.projectiles.ray_air = 100.0
	check(_ray_hits(body, 0.0), "its first part was in the air")


func test_a_falling_shot_lands_past_it_by_data() -> void:
	for past: bool in [false, true]:
		var body: Actor = _body(func(guard: FrontGuard) -> void: guard.lands_past = past)
		var stopped: Array[int] = [0]
		var on_block := func(_by: int, _at: Vector2, _tag: int, _shot: int) -> void: stopped[0] += 1
		fx.bus.shot_blocked.connect(on_block)
		var at: Vector2 = _middle(body) + Vector2(20.0, -40.0)
		var slot: int = fx.projectiles.spawn(fx.players[0].id, at, Vector2(0.0, 100.0), 3.0, 2.0, ManagerScript.LAYER_ENEMY)
		check(fx.projectiles.set_floor(slot, body.place().y + 10.0), "it falls")
		fx.run(body, 8)
		check_equal(stopped[0], 0 if past else 1, "lands past: %s" % past)
		fx.bus.shot_blocked.disconnect(on_block)
		fx.enemies.erase(body)
		body.free()


func test_a_held_beam_is_stopped_and_told_on_its_beats() -> void:
	var body: Actor = _body()
	var cues: Array[Vector2] = []
	var on_cue := func(by: int, cue: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if by == body.id and cue == body.front_guard.block_cue:
			cues.append(at)
	fx.bus.cue_shown.connect(on_cue)
	var beamer: Actor = fx.wizard(1, _middle(body) + Vector2(110.0, 0.0), null, Fixture.staff_entry(["beam"], 1000.0, 1000.0, 0.0, 0.0).staff, [["beam"], [], [], []])
	beamer.aim = Vector2.LEFT
	beamer.step(Fixture.STEP)
	beamer.aim = Vector2.LEFT
	check(beamer.caster.cast(0), "a beam is cast at it")
	fx.run(body, 12)
	check_equal(body.health.health, body.health.max_health, "it does it nothing")
	check(cues.size() >= 1 and cues.size() < 12, "shown where it stops, on its beats and not at every step (%d)" % cues.size())
	for at in cues:
		check(absf(at.distance_to(_middle(body)) - 30.0) < 12.0, "at its edge (%s)" % at)
	body.front_guard.take_phase(EnemyPhase.Front.SHUT)
	fx.run(body, 16)
	beamer.aim = Vector2.LEFT
	check(beamer.caster.cast(0), "another is cast")
	fx.run(body, 8)
	check(body.health.health < body.health.max_health, "shut, the same beam hurts it")
	fx.bus.cue_shown.disconnect(on_cue)
	beamer.free()


func _winding(cue: StringName) -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.staffs[0].staff.wind_cue = cue
	data.staffs[0].staff.wind_up = 1.0
	return data


func test_only_the_casts_it_names_put_it_down() -> void:
	for cue: StringName in [SHUTS, &"test_other"]:
		var body: Actor = _body(func(guard: FrontGuard) -> void: guard.shut_by = [SHUTS] as Array[StringName], _winding(cue))
		check(body.caster.cast(0), "it winds up")
		fx.run(body, 8)
		check_equal(body.front_guard.is_guarding(), cue != SHUTS, "%s" % cue)
		check_equal(_ray_hits(body, 0.0), cue == SHUTS, "and what it stops is what is up")
		fx.enemies.erase(body)
		body.free()


func test_a_phase_says_how_it_is() -> void:
	var body: Actor = _body()
	var guard: FrontGuard = body.front_guard
	guard.take_phase(EnemyPhase.Front.SHUT)
	fx.run(body, 10)
	check(guard.up == 0.0 and guard.shut() == 1.0 and not guard.is_guarding(), "shut")
	guard.take_phase(EnemyPhase.Front.KEEP)
	fx.run(body, 10)
	check_equal(guard.up, 0.0, "a phase that says nothing leaves it")
	guard.take_phase(EnemyPhase.Front.OPEN)
	fx.run(body, 10)
	check(guard.up == 1.0 and not _ray_hits(body, 0.0), "open again")
	check(absf(guard.turned(Vector2.RIGHT, Vector2.DOWN, Fixture.STEP).angle()) < 0.2, "turning slowly")
	guard.take_phase(EnemyPhase.Front.GONE)
	fx.run(body, 1)
	check(not guard.is_guarding(), "gone at once")
	check(_ray_hits(body, 0.0) and guard.shut() == 0.0, "gone: it stops nothing, and is not shut")
	check(guard.turned(Vector2.RIGHT, Vector2.DOWN, Fixture.STEP).is_equal_approx(Vector2.DOWN), "and turns as any body")


## The share of its stagger meter one same hit fills.
func _staggers(body: Actor) -> float:
	var before: float = fx.combat.stagger.fill_of(body.id)
	fx.combat.hit(-1, body, 5.0)
	return fx.combat.stagger.fill_of(body.id) - before


func test_shut_it_staggers_twice_as_fast() -> void:
	var body: Actor = _body(func(guard: FrontGuard) -> void: guard.shut_stagger = 2.0)
	var open: float = _staggers(body)
	check(open > 0.0, "a hit staggers it")
	body.front_guard.take_phase(EnemyPhase.Front.SHUT)
	fx.run(body, 10)
	check(absf(_staggers(body) - open * 2.0) < 0.01, "shut: twice")
	body.front_guard.take_phase(EnemyPhase.Front.GONE)
	fx.run(body, 1)
	check(absf(_staggers(body) - open) < 0.01, "gone: as any body")


func test_dazed_it_drops_by_data() -> void:
	for drops: bool in [false, true]:
		var body: Actor = _body(func(guard: FrontGuard) -> void: guard.drops_dazed = drops)
		fx.combat.daze(body, 2.0)
		fx.run(body, 12)
		check_equal(body.front_guard.is_guarding(), not drops, "dazed, drops: %s" % drops)
		fx.run(body, 40)
		check(body.front_guard.is_guarding(), "up again after")
		fx.enemies.erase(body)
		body.free()


## While what shut it still works from the hand (a beam), the wind-up of another staff opens it.
func test_it_opens_for_the_next_cast() -> void:
	for cue: StringName in [&"test_other", SHUTS]:
		var data: EnemyBase = Fixture.staffed([["beam"], ["bolt"]])
		data.staffs[0].staff.wind_cue = SHUTS
		data.staffs[0].staff.wind_up = 0.4
		data.staffs[1].staff.wind_cue = cue
		data.staffs[1].staff.wind_up = 2.0
		var body: Actor = _body(func(guard: FrontGuard) -> void:
			guard.shut_by = [SHUTS] as Array[StringName]
			guard.open_time = 0.0, data)
		check(body.caster.cast(0), "the cast that shuts it")
		fx.run(body, 8)
		check(not body.caster.is_winding(0) and body.caster.is_casting() and not body.front_guard.is_guarding(), "shut while its beam burns")
		check(body.caster.cast(1), "another begins")
		fx.run(body, 6)
		check(body.caster.is_winding(1), "it winds up")
		check_equal(body.front_guard.is_guarding(), cue != SHUTS, "%s" % cue)
		fx.enemies.erase(body)
		body.free()


func test_it_is_lifted_with_its_body() -> void:
	var body: Actor = _body()
	check_equal(fx.projectiles.fronts.live, 1, "laid")
	fx.enemies.erase(body)
	body.free()
	check_equal(fx.projectiles.fronts.live, 0, "gone with it")


## Fronts and what they stop, by themselves: the nearest of several, and none a ray leaves by.
func test_the_first_front_on_a_ray_s_way() -> void:
	var fronts := ShotFronts.new()
	check(fronts.idle(), "fresh")
	fronts.lay(3, 1, Vector2(100.0, 0.0), Vector2.LEFT, 1.0, 10.0)
	fronts.lay(4, 1, Vector2(50.0, 0.0), Vector2.LEFT, 1.0, 10.0)
	check(absf(fronts.cut(Vector2.ZERO, Vector2(200.0, 0.0), 0.0, 0, true) - 0.2) < 0.001, "the nearer, though laid later")
	check_equal(fronts.actor_at(fronts.found), 4, "it says whose")
	check(absf(fronts.cut(Vector2.ZERO, Vector2(200.0, 0.0), 0.0, 0, true, 4) - 0.45) < 0.001, "past a spared one")
	check_equal(fronts.cut(Vector2.ZERO, Vector2(200.0, 0.0), 0.0, 1, true), -1.0, "their own team's")
	check_equal(fronts.cut(Vector2(200.0, 0.0), Vector2.ZERO, 0.0, 0, true), -1.0, "from behind both")
	fronts.lift(4)
	fronts.lift(4)
	check_equal(fronts.live, 1, "lifted once")
	fronts.strike(0, Vector2.ONE)
	check_equal([fronts.take_struck(3), fronts.take_struck(3)], [Vector2.ONE, Vector2.INF], "a stop is told once")


## Its body's own shots that come back to it (Return), by data (BJ7): caught from any side while it is up.
func test_it_catches_its_own_that_come_home_by_data() -> void:
	for catches: bool in [false, true]:
		var body: Actor = _body(func(guard: FrontGuard) -> void: guard.catches_own = catches)
		var hits: Array[int] = [0]
		var on_hit := func(_caster: int, target: Node, _at: Vector2, _way: Vector2) -> void: hits[0] += int(target == body)
		fx.bus.projectile_impact.connect(on_hit)
		fx.projectiles.set_anchor(body.id, _middle(body))
		for way: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
			var slot: int = fx.projectiles.spawn(body.id, _middle(body) + way * 24.0, way * 200.0, 1.0, 4.0, ManagerScript.LAYER_PLAYER | ManagerScript.LAYER_ENEMY, 0, SpellTag.make(body.id, 0, 0, 0))
			check(fx.projectiles.set_return(slot), "it returns")
		fx.run(body, 5)
		check_equal(fx.projectiles.shots_coming_back(body.id, _middle(body), 1000.0, 0.01), 0, "none is caught on its way out")
		fx.run(body, 25)
		check_equal(fx.projectiles.shots_coming_back(body.id, _middle(body), 1000.0, 0.01), 0, "and none flies on")
		fx.bus.projectile_impact.disconnect(on_hit)
		check(hits[0] == 0 if catches else hits[0] > 0, "catches %s: %d hits on itself" % [catches, hits[0]])
		fx.free_all()
		fx = Fixture.new(root)


## A shot of its own that another of its shots sent back at it: stopped from its front alone.
func test_its_own_sent_back_at_it_is_stopped_from_its_front_by_data() -> void:
	for catches: bool in [false, true]:
		for front: bool in [true, false]:
			var body: Actor = _body(func(guard: FrontGuard) -> void: guard.catches_own = catches)
			var hits: Array[int] = [0]
			var on_hit := func(_caster: int, target: Node, _at: Vector2, _way: Vector2) -> void: hits[0] += int(target == body)
			fx.bus.projectile_impact.connect(on_hit)
			var side: Vector2 = Vector2.RIGHT if front else Vector2.LEFT
			fx.projectiles.spawn(body.id, _middle(body) + side * 120.0, -side * 150.0, 2.0, 4.0, ManagerScript.LAYER_PLAYER | ManagerScript.LAYER_ENEMY, 0, SpellTag.make(body.id, 0, 0, 0))
			fx.run(body, 16)
			fx.bus.projectile_impact.disconnect(on_hit)
			check_equal(hits[0], 0 if catches and front else 1, "catches %s, from its front %s" % [catches, front])
			fx.free_all()
			fx = Fixture.new(root)


## A guard with a health of its own, `share` of its body's 1000, dazed `daze` seconds as it breaks, a new one up in 0.5.
func _worn_body(share: float = 0.02, daze: float = 1.0) -> Actor:
	return _body(func(guard: FrontGuard) -> void:
		guard.drops_dazed = true
		guard.shut_by = [SHUTS] as Array[StringName]
		guard.wears = FrontWear.new()
		guard.wears.health_share = share
		guard.wears.daze_seconds = daze
		guard.wears.raise_seconds = 0.5
		guard.wears.wear_cue = &"test_wears"
		guard.wears.break_cue = &"test_breaks"
		guard.wears.raise_cue = &"test_raises"
		guard.wears.gone_cue = &"test_gone")


## The cues of the body's from now on, in order.
func _cues() -> Array[StringName]:
	var said: Array[StringName] = []
	fx.bus.cue_shown.connect(func(_by: int, cue: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _follow: int) -> void:
		if String(cue).begins_with("test_"):
			said.append(cue))
	return said


func test_it_wears_in_stages_breaks_and_a_new_one_comes() -> void:
	var body: Actor = _worn_body()
	var guard: FrontGuard = body.front_guard
	var said: Array[StringName] = _cues()
	guard._wear(5.0)
	check(is_equal_approx(guard.whole, 0.75) and said.is_empty(), "a quarter of its 20 is gone (%.2f), and no stage passed" % guard.whole)
	guard._wear(3.0)
	guard._wear(1.0)
	check_equal(said, [&"test_wears"] as Array[StringName], "one stage is told once")
	guard._wear(100.0)
	check(guard.broken and not guard.is_guarding() and not guard.is_whole() and guard.risen() == 0.0, "it breaks at once")
	check_equal(said, [&"test_wears", &"test_breaks"] as Array[StringName], "and says so")
	check(body.combat.own_dazed(body, body.id), "its body stands dazed")
	fx.run(body, 1)
	body.aim = Vector2.RIGHT
	check(_ray_hits(body, 0.0), "what comes from its front hits")
	fx.run(body, roundi(0.8 / Fixture.STEP))
	check(guard.broken and guard.raise_left == 0.5, "none comes while it is dazed")
	fx.run(body, roundi(0.4 / Fixture.STEP))
	check(guard.broken and guard.risen() > 0.0 and said.back() == &"test_raises", "then a new one comes, seen on its way")
	fx.run(body, 60)
	check(not guard.broken and guard.whole == 1.0 and guard.is_guarding() and guard.at_rest(), "and stands whole")
	body.aim = Vector2.RIGHT
	fx.run(body, 1)
	check(not _ray_hits(body, 0.0), "and stops what comes")


func test_a_phase_that_takes_it_for_good_says_so_and_no_new_one_comes() -> void:
	var body: Actor = _worn_body()
	var said: Array[StringName] = _cues()
	body.front_guard.take_phase(EnemyPhase.Front.GONE)
	check_equal(said, [&"test_gone"] as Array[StringName], "it is seen to go")
	body.front_guard.take_phase(EnemyPhase.Front.GONE)
	check_equal(said.size(), 1, "once")
	fx.run(body, 120)
	check(not body.front_guard.is_whole() and not body.front_guard.is_guarding(), "and stays away")
	check_equal(body.front_guard.whole, 0.0, "in rags")


## Regressions (the review): broken by a shot, it stopped the beams of one more step; and frozen as a new one was due, it
## told its cue at every step.
func test_broken_it_stops_no_beam_and_frozen_it_says_nothing() -> void:
	var body: Actor = _worn_body(0.02, 0.1)
	var guard: FrontGuard = body.front_guard
	check(fx.projectiles.fronts.live == 1, "up, the beams know it")
	guard._wear(100.0)
	guard._stop_beams(true)
	check_equal(fx.projectiles.fronts.live, 0, "broken in this very step, they know it no more")
	var said: Array[StringName] = _cues()
	for i in 10:
		guard._raise(0.0)
	check(said.is_empty(), "frozen: nothing")
	guard._raise(0.1)
	guard._raise(0.1)
	check_equal(said, [&"test_raises"] as Array[StringName], "then once")


func test_put_aside_it_stops_nothing_and_its_body_is_no_easier_to_daze() -> void:
	var body: Actor = _body(func(guard: FrontGuard) -> void: guard.shut_stagger = 3.0)
	var guard: FrontGuard = body.front_guard
	guard.aside = true
	guard.up = 0.0
	guard.open_left = 5.0
	fx.run(body, 1)
	check(not guard.is_guarding() and guard.shut() == 0.0, "down, and not shut")
	check_equal(body.combat.stagger._rate[body.combat._row_of(body)], 1.0, "as hard to daze as ever")
	guard.aside = false
	fx.run(body, 1)
	check(guard.shut() > 0.9, "shut")
	check_equal(body.combat.stagger._rate[body.combat._row_of(body)], 3.0, "three times as easy")


func test_one_that_does_not_wear_never_breaks() -> void:
	var body: Actor = _body()
	body.front_guard._wear(1.0e6)
	check(body.front_guard.whole == 1.0 and not body.front_guard.broken, "as the Pallbearer's slab")
