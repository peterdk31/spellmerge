extends "res://tests/support/suite.gd"
## A phase's adds and health by player count (boss plan OB13, docs/milestones/boss-old-broom.md,
## "Phase adds and player-count scaling"), on the real autoloads: a test boss made here (the imp's
## body, a boss of a biome of its own, pinned as the boss of a run of one room, tests/support/
## pinned_run.gd) whose phase calls imps. Flow stands its burst by the wizards in play, round the
## boss or at the room's spawns, clear of the walls; its waves under the cap of those alive; the adds
## crumble when the boss dies (nobody's kill) and the room is cleared after the last; its health
## follows the wizards joining and leaving, keeping its share. 1, 2 and 4 players. A phase that
## bursts (`EnemyPhase.bursts`) stands its pieces as its transition ends and crumbles; pieces that
## stay (`EnemyAdds.stays`) fight on as the room's own, and the room is cleared after the last.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const BOSS_ID: StringName = &"test_adds_boss"
const LAIR: StringName = &"test_adds_lair"

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var projectiles: Node
var registry: Node
var was_run: StringName
var cleared: int = 0
var deaths: Array[int] = []
var boss_data: EnemyBase
var adds: EnemyAdds
## Spawn styles a test added to the game's registry, taken out in `after_each`.
var added_styles: Array[StringName] = []
## The boss's phases as the registry holds them, put back in `after_each` (a test may play others).
var kept_phases: Array[EnemyPhase] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	projectiles = root.get_node("Projectiles")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	cleared = 0
	deaths.clear()
	events.connect("room_cleared", _on_room_cleared)
	events.connect("enemy_died", _on_enemy_died)
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		registry.call("add", &"bosses", _make_boss())
	boss_data = registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	kept_phases = boss_data.phases
	adds = boss_data.phases[0].adds[0]
	adds.at = EnemyAdds.At.RING
	was_run = flow.run_id_to_play
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)


func after_each() -> void:
	events.disconnect("room_cleared", _on_room_cleared)
	events.disconnect("enemy_died", _on_enemy_died)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	boss_data.phases = kept_phases
	for id: StringName in added_styles:
		registry.call("remove", SpawnStyle.FOLDER, id)
	added_styles.clear()
	for index in 4:
		input.leave(index)
	# The seats' leaves are commands: applied here, so the next test starts clean.
	await commands_applied()


func _on_room_cleared(_room_id: StringName, _number: int) -> void:
	cleared += 1


func _on_enemy_died(killer: int, _enemy: Node, _position: Vector2, _shot: int) -> void:
	deaths.append(killer)


## The imp as a boss, 100 health and half more for each player after the first; under half health
## (no transition) it calls 2 imps and 1 more a player, then waves of 1 every second, at most 3 and 1
## more a player alive.
func _make_boss() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = BOSS_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.max_health = 100.0
	data.health_per_player = 0.5
	var called := EnemyAdds.new()
	called.enemy = &"ember_imp"
	called.count = 2
	called.per_player = 1
	called.every = 1.0
	called.wave_count = 1
	called.cap = 3
	called.cap_per_player = 1
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.transition = 0.0
	phase.adds = [called] as Array[EnemyAdds]
	data.phases = [phase] as Array[EnemyPhase]
	return data


func _start(count: int) -> void:
	for index in count:
		input.add_virtual_device(index)
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)


func _boss() -> Actor:
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data == boss_data:
			return enemy as Actor
	return null


func _imps() -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data != boss_data:
			found.append(enemy as Actor)
	return found


func test_the_burst_stands_by_the_players_in_play_round_the_boss() -> void:
	for count: int in [1, 2, 4]:
		_start(count)
		var boss: Actor = _boss()
		check(boss != null, "%d players: the boss stands" % count)
		if boss == null:
			return
		check_equal(flow.enemies_left(), 1, "%d players: nothing else before its phase" % count)
		boss.phases.begin(0)
		var imps: Array[Actor] = _imps()
		check_equal(imps.size(), adds.burst_for(count), "%d players: 2 imps and 1 more a player" % count)
		var reach: float = boss.hurtbox.outer_radius() + RoomAdds.RING_GAP
		for imp: Actor in imps:
			check(not projectiles.call("circle_blocked", imp.position, imp.wall_radius()), "%d players: an imp clear of the walls at %s" % [count, imp.position])
			check(imp.position.distance_to(boss.position) <= reach + imp.wall_radius() * 2.0 + 0.5, "%d players: an imp round the boss" % count)
		check(imps.size() < 2 or not imps[0].position.is_equal_approx(imps[1].position), "%d players: each in a place of its own" % count)
		flow.stop_run()
		for index in 4:
			input.leave(index)
		await commands_applied()


func test_waves_stand_under_the_cap_of_those_alive() -> void:
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	check_equal(_imps().size(), 2, "the burst")
	boss.phases.step(1.0)
	check_equal(_imps().size(), 3, "a wave of one")
	boss.phases.step(1.0)
	check_equal(_imps().size(), 3, "never past the cap of 3 alive")
	Spawning.land(flow)
	combat.call("hit", -1, _imps()[0], 1000.0)
	check_equal(_imps().size(), 2, "one is killed")
	boss.phases.step(1.0)
	check_equal(_imps().size(), 3, "the next wave fills the cap again")


## A call whose adds come one after another waits with its caller while the enemies' time stands still.
func test_nobody_comes_while_the_enemies_time_stands_still() -> void:
	var gap: float = adds.gap
	adds.gap = 0.2
	_start(1)
	_boss().phases.begin(0)
	var actors: Node = root.get_node("Actors")
	var before: int = _imps().size()
	check(not flow.adds_calls.callers.is_empty(), "some are still to come")
	actors.stopped.stop_all_but(actors.TEAM_WIZARDS, 2.0)
	actors.stopped.step(0.0)
	for i in 60:
		flow.step(1.0 / 60.0)
	check_equal(_imps().size(), before, "nobody came")
	actors.stopped.clear()
	for i in 60:
		flow.step(1.0 / 60.0)
	check(_imps().size() > before, "they come as time goes on")
	adds.gap = gap


## A boss brought under its next phase's health while time stands: the phase waits, and begins as time goes on.
func test_a_phase_reached_while_time_stands_begins_after() -> void:
	_start(1)
	var boss: Actor = _boss()
	var stopped: StoppedTime = root.get_node("Actors").stopped
	stopped.stop_all_but(root.get_node("Actors").TEAM_WIZARDS, 0.5)
	await _ticks(3)
	check(stopped.is_on(), "time stands")
	combat.call("hit", -1, boss, boss.health.max_health * 0.6)
	await _ticks(15)
	check(stopped.is_on(), "it still stands")
	check_equal([boss.phases.current, _imps().size()], [-1, 0], "nothing begins")
	await _ticks(30)
	check(not stopped.is_on(), "time goes on")
	check_equal(boss.phases.current, 0, "its phase begins")
	check(_imps().size() > 0, "and calls")


## A boss killed while time stands dies there, and its room is cleared once.
func test_a_boss_killed_while_time_stands_clears_its_room_once() -> void:
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	Spawning.land(flow)
	var stopped: StoppedTime = root.get_node("Actors").stopped
	stopped.stop_all_but(root.get_node("Actors").TEAM_WIZARDS, 0.5)
	await _ticks(3)
	combat.call("hit", -1, boss, 10000.0)
	await _ticks(60)
	check(not stopped.is_on(), "time went on")
	check_equal([flow.enemies_left(), cleared], [0, 1], "nobody is left, and the room is cleared once")


func _ticks(count: int) -> void:
	for i in count:
		await root.get_tree().physics_frame


func test_the_adds_crumble_when_the_boss_dies_and_the_room_is_cleared_after() -> void:
	_start(2)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	var imps: int = _imps().size()
	check(imps > 0, "its adds stand")
	Spawning.land(flow)
	var spells: Node = root.get_node("Spells")
	projectiles.breaks.clear()
	for each: Actor in _imps() + ([boss] as Array[Actor]):
		projectiles.spawn(each.id, each.place(), Vector2(8.0, 0.0), 5.0, 3.0, projectiles.LAYER_POST, 0, spells.current_tag(each.id, 0))
	combat.call("hit", -1, boss, 10000.0)
	check_equal(_imps().size(), imps, "they stand the moment the boss dies")
	check_equal(projectiles.breaks.rows, 1, "its own shot breaks, theirs do not yet")
	check_equal(cleared, 0, "the room is not cleared while they stand")
	deaths.clear()
	flow.step(0.01)
	check_equal(flow.enemies_left(), 0, "they crumbled")
	check_equal(deaths.size(), imps, "each death told")
	check(deaths.all(func(killer: int) -> bool: return killer == -1), "nobody's kill")
	check_equal(cleared, 1, "the room is cleared once, after the last")
	check_equal(projectiles.breaks.rows, imps + 1, "their shots break with the room")
	check(projectiles.breaks.how.all(func(how: ShotShatter) -> bool: return how == ClearedAir.BOSS), "as the boss's did: one breaking, one sound")


func test_the_adds_stand_at_the_rooms_spawns_when_asked() -> void:
	adds.at = EnemyAdds.At.SPAWNS
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	var spawns: PackedVector2Array = flow._places.enemy_spawns
	var imps: Array[Actor] = _imps()
	check_equal(imps.size(), 2, "the burst")
	for n in imps.size():
		check(imps[n].position.is_equal_approx(FlowScript.stacked_position(spawns[n % spawns.size()], n / spawns.size())), "at the spawns in turn")


func test_only_a_body_flow_stood_calls_adds() -> void:
	_start(1)
	events.emit_signal("adds_requested", 999, adds, 0, false)
	events.emit_signal("adds_requested", -1, adds, 0, false)
	check_equal(flow.enemies_left(), 1, "an id no enemy of the room has calls nobody")


func test_health_follows_the_players_in_play_keeping_its_share() -> void:
	_start(2)
	var boss: Actor = _boss()
	check(is_equal_approx(boss.health.max_health, 150.0), "two players: half as much again, got %s" % boss.health.max_health)
	boss.health.take(75.0)
	input.add_virtual_device(2)
	await commands_applied()
	check(flow.get_wizard(2) != null, "a third wizard joins")
	check(is_equal_approx(boss.health.max_health, 150.0), "it stays as it was laid, for two (the owner, 2026-12-30), got %s" % boss.health.max_health)
	check(is_equal_approx(boss.health.health, 75.0), "as hurt as it was, got %s" % boss.health.health)
	input.leave(2)
	input.leave(1)
	await commands_applied()
	check(is_equal_approx(boss.health.max_health, 100.0), "one player: its data's, got %s" % boss.health.max_health)
	check(is_equal_approx(boss.health.health, 50.0), "still half, got %s" % boss.health.health)


func test_each_call_turns_the_ring_so_a_wave_stands_apart() -> void:
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	var burst: Array[Actor] = _imps()
	boss.phases.step(1.0)
	var wave: Array[Actor] = _imps()
	wave = wave.filter(func(imp: Actor) -> bool: return not burst.has(imp))
	check_equal(wave.size(), 1, "a wave of one")
	for imp: Actor in burst:
		check(imp.position.distance_to(wave[0].position) > 1.0, "the wave's add stands apart from the burst's")


## Hub rework HR-H2: a spot on the ring over a hole takes the nearest ground, so no add stands over one.
func test_an_add_whose_ring_spot_is_over_a_hole_stands_at_the_nearest_ground() -> void:
	_start(1)
	var boss: Actor = _boss()
	var below := Rect2(boss.global_position + Vector2(-120.0, 8.0), Vector2(240.0, 64.0))
	projectiles.call("set_holes", [below] as Array[Rect2])
	boss.phases.begin(0)
	var stood: Array[Actor] = _imps()
	check(stood.size() >= 2, "its burst stands")
	for imp: Actor in stood:
		check(not projectiles.call("touches_hole", imp.global_position, imp.wall_radius()), "an add stands on the ground: %s" % imp.global_position)


## A body freed may stay listed (Flow tidies the list only with orphaned adds): what goes through the
## list goes on past it, to the boss behind it (the adds it lets go, the players it is counted for).
func test_a_freed_body_still_listed_stops_nobody_behind_it() -> void:
	_start(2)
	var boss: Actor = _boss()
	var gone := Node2D.new()
	flow._enemies.push_front(gone)
	gone.free()
	check(flow._enemy_of(boss.id) == boss, "the boss is found behind it")
	input.leave(1)
	await commands_applied()
	check(is_equal_approx(boss.health.max_health, 100.0), "and counts the players again, got %s" % boss.health.max_health)


## An add freed with no death told (it left the room some other way) is forgotten: it counts no more
## against the cap, and the room is cleared all the same once the boss is down.
func test_an_add_gone_without_a_death_is_forgotten() -> void:
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	Spawning.land(flow)
	var gone: Actor = _imps()[0]
	gone.get_parent().remove_child(gone)
	gone.free()
	check_equal(flow.adds.alive(boss, Phases.adds_key(0, 0)), 1, "a freed add is not alive")
	combat.call("hit", -1, boss, 10000.0)
	flow.step(0.01)
	check_equal(flow.enemies_left(), 0, "every add gone")
	check_equal(cleared, 1, "the room is cleared")


func test_the_adds_are_forgotten_with_the_room() -> void:
	_start(1)
	_boss().phases.begin(0)
	check(not flow.adds.adds.is_empty(), "adds stand")
	flow.stop_run()
	check(flow.adds.adds.is_empty() and flow.adds.stood == 0, "a run's end forgets them")


## Restored from a snapshot taken between the boss's death and the crumble, its adds are made again
## with no caller, and crumble at the next step as they did: the room is cleared.
func test_adds_without_a_caller_restored_still_crumble() -> void:
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	Spawning.land(flow)
	var imps: int = _imps().size()
	combat.call("hit", -1, boss, 10000.0)
	var tick: Node = root.get_node("Tick")
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "the snapshot is whole")
	flow.step(0.01)
	check_equal(cleared, 1, "cleared after the crumble")
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(flow.enemies_left(), imps, "the adds stand again")
	check_equal(flow.adds.adds.size(), imps, "kept as adds")
	check(flow.adds.callers.all(func(caller: Node) -> bool: return caller == null), "with no caller")
	flow.step(0.01)
	check_equal(flow.enemies_left(), 0, "they crumble again")
	check_equal(cleared, 2, "and the room is cleared again")


## Adds still spawning as their caller dies (enemy spawning EA3) crumble once they have landed, each
## death told: none leaves mid-rise in one jump, and the room is cleared after the last.
func test_adds_still_spawning_when_the_boss_dies_crumble_once_they_land() -> void:
	_start(1)
	var boss: Actor = _boss()
	check(not boss.is_spawning(), "a boss stands at once")
	boss.phases.begin(0)
	var imps: Array[Actor] = _imps()
	check(imps.size() > 0 and imps.all(func(imp: Actor) -> bool: return imp.is_spawning()), "its adds spawn")
	combat.call("hit", -1, boss, 10000.0)
	deaths.clear()
	flow.step(0.01)
	check_equal(_imps().size(), imps.size(), "they wait while they spawn")
	check(imps.all(func(imp: Actor) -> bool: return is_instance_valid(imp) and imp.is_inside_tree()), "still in the room, rising")
	check_equal(cleared, 0, "the room is not cleared yet")
	Spawning.land_bodies(imps)
	flow.step(0.01)
	check_equal(flow.enemies_left(), 0, "landed, they crumbled")
	check_equal(deaths.size(), imps.size(), "each death told")
	check_equal(cleared, 1, "the room is cleared once, after the last")


## A phase's adds spawn in the style Flow picks for them, as a room's enemies do (spawn styles AS2):
## here a style naming the room's biome, added to the game's registry for the test.
func test_the_adds_spawn_in_their_picked_style() -> void:
	_start(1)
	var style := SpawnStyle.from_default()
	style.id = &"fixture_adds_style"
	style.seconds = 1.4
	style.biomes = [flow._room.biome] as Array[StringName]
	check(registry.call("add", SpawnStyle.FOLDER, style), "added")
	added_styles.append(style.id)
	_boss().phases.begin(0)
	var imps: Array[Actor] = _imps()
	check(not imps.is_empty(), "its adds stood")
	for imp: Actor in imps:
		check(imp.is_spawning(), "an add spawns")
		check_equal(imp.spawn_style, style.id, "in the biome's style")
		check(is_equal_approx(imp.spawn_seconds, style.seconds), "for its seconds")


## The boss bursts (a mini boss shattering): its pieces that stay stand round it as it crumbles, never
## crumble with it, and the room is cleared only once every one of them is down; a snapshot taken
## between restores them as the room's own.
func test_a_burst_leaves_pieces_that_stay_until_they_fall() -> void:
	# Copies of its phase and adds (the registry's stay as they are; `after_each` puts its phases back).
	var phase: EnemyPhase = kept_phases[0].duplicate() as EnemyPhase
	var called := EnemyAdds.new()
	called.enemy = &"ember_imp"
	called.count = 3
	called.stays = true
	phase.adds = [called] as Array[EnemyAdds]
	phase.bursts = true
	phase.transition = 0.5
	boss_data.phases = [phase] as Array[EnemyPhase]
	_start(2)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	check_equal(_imps().size(), 0, "nothing yet: it stands its transition out")
	deaths.clear()
	boss.phases.step(0.6)
	var pieces: Array[Actor] = _imps()
	check_equal(pieces.size(), 3, "three pieces as it bursts")
	check(not is_instance_valid(boss) or boss.is_dying(), "the boss crumbled")
	check_equal(deaths, [-1] as Array[int], "its death told, nobody's kill")
	check(flow.adds.adds.is_empty(), "the pieces are no adds now: the room's own")
	Spawning.land(flow)
	flow.step(0.01)
	check_equal(flow.enemies_left(), 3, "they did not crumble")
	check_equal(cleared, 0, "the room is not cleared while they stand")
	var tick: Node = root.get_node("Tick")
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "the snapshot is whole")
	for at in pieces.size():
		combat.call("hit", -1, pieces[at], 10000.0)
		flow.step(0.01)
		check_equal(cleared, 1 if at == pieces.size() - 1 else 0, "cleared only after the last (%d down)" % (at + 1))
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	flow.step(0.01)
	check_equal(flow.enemies_left(), 3, "restored, they stand and do not crumble")
	check_equal(flow.bursts.pieces.size(), 3, "and their line is restored with them")
	check(flow.adds.adds.is_empty() and flow.adds.stays.is_empty(), "and still no adds")


## A burst plays the boss with phase `phase` (copies, put back by `after_each`): three pieces that
## stay, of `enemy`, after a half-second shudder.
func _bursting(enemy: StringName) -> void:
	var phase: EnemyPhase = kept_phases[0].duplicate() as EnemyPhase
	var called := EnemyAdds.new()
	called.enemy = enemy
	called.count = 3
	called.stays = true
	phase.adds = [called] as Array[EnemyAdds]
	phase.bursts = true
	phase.transition = 0.5
	boss_data.phases = [phase] as Array[EnemyPhase]


## The owner, 2026-12-09: if Flow cannot stand the pieces, the burst is skipped and the boss fights on
## to the end, so the fight is never won for free.
func test_a_burst_that_stands_no_piece_leaves_the_boss_fighting() -> void:
	_bursting(&"test_no_such_enemy")
	_start(1)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	boss.phases.step(0.6)
	check(is_instance_valid(boss) and not boss.is_dying() and not boss.bursting, "it lives on")
	flow.step(0.01)
	check_equal(flow.enemies_left(), 1, "the boss alone")
	check_equal(cleared, 0, "the room is not cleared")
	check(flow.bursts.pieces.is_empty(), "no line")
	boss.phases.step(5.0)
	check(not boss.is_dying(), "and it never bursts again")
	Spawning.land(flow)
	# Its transition's protection runs out in its own steps, which this test does not take.
	boss.health.step(1.0)
	combat.call("hit", -1, boss, 100000.0)
	flow.step(0.01)
	check_equal(cleared, 1, "killed, the room is cleared")


## The owner, 2026-12-09: the burst is a plain crumble; the payoff (the coins, the stop, the death
## sound) comes as the last piece falls, once, with the burst body's data (`burst_paid`).
func test_the_payoff_waits_for_the_last_piece() -> void:
	_bursting(&"ember_imp")
	_start(1)
	var rewards: Node = root.get_node("Rewards")
	var paid: Array = []
	var on_paid: Callable = func(actor: int, data: EnemyBase, killer: int, _position: Vector2) -> void: paid.append([actor, data, killer])
	events.burst_paid.connect(on_paid)
	var boss: Actor = _boss()
	var boss_id: int = boss.id
	var carried: int = boss.inventory.carried_kept()
	check(carried > 0, "the boss carries coins (%d)" % carried)
	var coins: int = rewards.call("coins_of", 0)
	boss.phases.begin(0)
	boss.phases.step(0.6)
	check(not is_instance_valid(boss) or (boss.is_dying() and boss.bursting), "it burst")
	check_equal(rewards.call("coins_of", 0), coins, "no coins at the burst")
	check(paid.is_empty(), "no payoff at the burst")
	var pieces: Array[Actor] = _imps()
	check_equal(pieces.size(), 3, "three pieces")
	Spawning.land(flow)
	for at in pieces.size():
		combat.call("hit", 0, pieces[at], 10000.0)
		flow.step(0.01)
		if at < pieces.size() - 1:
			check(paid.is_empty(), "no payoff with %d down" % (at + 1))
	check_equal(paid.size(), 1, "the payoff once, as the last falls")
	if paid.size() == 1:
		check(paid[0][0] == boss_id and paid[0][1] == boss_data, "the burst body's, by its data")
		check_equal(paid[0][2], 0, "by the last one's killer")
	check_equal(rewards.call("coins_of", 0), coins + carried, "its coins paid then, a boss's to every player")
	check_equal(cleared, 1, "the room cleared once")
	events.burst_paid.disconnect(on_paid)


## A piece freed with no death told (it left the room some other way) is forgotten from its line: no
## payoff is told for it, and the line ends with the others.
func test_a_piece_gone_without_a_death_is_forgotten_from_its_line() -> void:
	_bursting(&"ember_imp")
	_start(1)
	var paid: Array[int] = [0]
	var on_paid: Callable = func(_actor: int, _data: EnemyBase, _killer: int, _position: Vector2) -> void: paid[0] += 1
	events.burst_paid.connect(on_paid)
	var boss: Actor = _boss()
	boss.phases.begin(0)
	boss.phases.step(0.6)
	var pieces: Array[Actor] = _imps()
	Spawning.land(flow)
	var gone: Actor = pieces[0]
	gone.get_parent().remove_child(gone)
	gone.free()
	flow.step(0.01)
	check_equal(flow.bursts.pieces.size(), 2, "forgotten from its line")
	check_equal(paid[0], 0, "no payoff for it")
	for at in range(1, 3):
		combat.call("hit", 0, pieces[at], 10000.0)
		flow.step(0.01)
	check_equal(paid[0], 1, "the line ends with the others, once")
	events.burst_paid.disconnect(on_paid)


## A burst whose adds all crumble with it (none stays) leaves no line: the body is not marked bursting,
## and its payoff is its death's, at once.
func test_a_burst_with_nothing_that_stays_pays_at_once() -> void:
	_bursting(&"ember_imp")
	boss_data.phases[0].adds[0].stays = false
	_start(1)
	var rewards: Node = root.get_node("Rewards")
	var boss: Actor = _boss()
	var carried: int = boss.inventory.carried_kept()
	var coins: int = rewards.call("coins_of", 0)
	boss.phases.begin(0)
	boss.phases.step(0.6)
	check(flow.bursts.pieces.is_empty(), "no line")
	check(not is_instance_valid(boss) or not boss.bursting, "not bursting")
	check_equal(rewards.call("coins_of", 0), coins + carried, "its coins paid as it died")


## `RoomAdds` keeps its lists in step through adds that stay and adds that crumble, mixed: as their
## caller dies those that stay are forgotten, the others wait with no caller; a freed one is forgotten.
func test_room_adds_keep_their_lists_in_step() -> void:
	var room := RoomAdds.new()
	var caller := Node.new()
	var other := Node.new()
	var bodies: Array[Node] = []
	for i in 5:
		bodies.append(Node.new())
	room.track(bodies[0], caller, 0, true)
	room.track(bodies[1], caller, 0, false)
	room.track(bodies[2], other, 1, true)
	room.track(bodies[3], caller, 0, true)
	room.track(bodies[4], caller, 2, false)
	room.orphan(caller)
	check_equal(room.adds, [bodies[1], bodies[2], bodies[4]] as Array[Node], "those that stay are forgotten as their caller dies")
	check_equal(room.callers, [null, other, null] as Array[Node], "the others wait with no caller")
	check_equal(room.keys, PackedInt32Array([0, 1, 2]), "their keys kept")
	check_equal(room.stays, PackedByteArray([0, 1, 0]), "and whether they stay")
	bodies[2].free()
	check_equal(room.forget_gone(), 1, "a freed one is forgotten")
	check(room.adds.size() == room.callers.size() and room.callers.size() == room.keys.size() and room.keys.size() == room.stays.size(), "the four lists in step")
	room.clear()
	check(room.stays.is_empty() and room.adds.is_empty(), "cleared")
	for body: Node in [bodies[0], bodies[1], bodies[3], bodies[4], caller, other]:
		body.free()


func test_an_add_hits_as_hard_as_its_boss_s_place_says() -> void:
	_start(1)
	_boss().harm = 1.7
	combat.call("hit", 0, _boss(), 60.0)
	_boss().phases.step(0.0)
	check(not _imps().is_empty(), "it called its adds")
	check(_imps().all(func(imp: Actor) -> bool: return imp.harm == 1.7), "each with its boss's harm: %s" % [_imps().map(func(imp: Actor) -> float: return imp.harm)])
