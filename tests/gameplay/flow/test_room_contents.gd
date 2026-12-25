extends "res://tests/support/suite.gd"
## A room's placed bodies (props W8c, `RoomContents`, gameplay/flow/room_contents.gd): a biome's later
## room stands its placed props with the world and keeps its placed enemies (a dummy, a stand-in) for
## when the room is entered (`stand_more` with no enemies, then `stand_enemies`; connected biomes
## CB8: they once stood at the run's start, awake, in a room nobody had come to).

const PROP: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")


func test_a_later_room_s_placed_enemies_stand_as_it_is_entered() -> void:
	var places := RoomPlaces.new()
	places.placed = [PROP, IMP] as Array[Resource]
	places.placed_at = PackedVector2Array([Vector2(100.0, 100.0), Vector2(200.0, 100.0)])
	var world: Node2D = own(Node2D.new()) as Node2D
	var contents := RoomContents.new()
	contents.stand_more(world, places, null, false)
	check_equal(contents.of_kind(PropBase).size(), 1, "its prop stands with the world")
	check(contents.of_kind(EnemyBase).is_empty(), "its placed enemy waits")
	var stood: Array[Node] = contents.stand_enemies(world, places)
	check_equal(stood.size(), 1, "entered: the enemy stands")
	check_equal((stood[0] as Node2D).position, Vector2(200.0, 100.0), "at its placement")
	check_equal(contents.of_kind(EnemyBase).size(), 1, "kept among the room's bodies")
	contents.stand_more(world, places, null)
	check_equal(contents.of_kind(EnemyBase).size(), 2, "with enemies (the start room), it stands at once")


## Regression (the Lightning Rod's first bot fights): an enemy a room places itself never counted the wizards in play,
## so four of them met a boss made for one.
func test_a_placed_enemy_counts_the_wizards_in_play() -> void:
	var boss: EnemyBase = IMP.duplicate() as EnemyBase
	boss.health_per_player = 0.5
	var places := RoomPlaces.new()
	places.placed = [boss] as Array[Resource]
	places.placed_at = PackedVector2Array([Vector2(200.0, 100.0)])
	var world: Node2D = own(Node2D.new()) as Node2D
	root.add_child(world)
	var contents := RoomContents.new()
	contents.players = 2
	contents.stand(world, places, null)
	var stood := contents.bodies[0] as Actor
	check_equal(stood.health.max_health, boss.health_for(2, 1.0), "two as it stands")
	contents.count_players(4)
	check_equal(stood.health.max_health, boss.health_for(4, 1.0), "and four as two more join")


## A body that went is forgotten at the next step after it went, though a tick with nothing gone asks no
## body (`Actors.goings`): one dying, and two that die with no id to be
## counted by (one never in the tree, one that left it).
func test_a_body_gone_is_forgotten_at_the_next_step() -> void:
	var actors := own(preload("res://core/actors/actors.gd").new()) as Node
	var world: Node2D = own(Node2D.new()) as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var contents := RoomContents.new()
	for n in 4:
		var body := RoomContents.make_body(PROP) as Actor
		body.actors = actors
		if n < 3:
			world.add_child(body)
		contents.bodies.append(body)
	contents.forget_gone(actors)
	check_equal(contents.bodies.count(null), 0, "all stand")
	check_equal(contents.get(&"_gone_for"), RoomContents.LOOK_AGAIN, "one not in the tree has no id")
	(contents.bodies[3] as Actor).die(-1)
	contents.forget_gone(actors)
	check(is_same(contents.bodies[3], null), "it is forgotten as it dies")
	contents.forget_gone(actors)
	check_equal(contents.get(&"_gone_for"), actors.get(&"goings"), "the rest are counted by the table")
	(contents.bodies[0] as Actor).die(-1)
	contents.forget_gone(actors)
	check(is_same(contents.bodies[0], null), "one dying is forgotten")
	world.remove_child(contents.bodies[1])
	contents.forget_gone(actors)
	check(contents.bodies[1] != null, "one that left the tree still stands in its slot")
	(contents.bodies[1] as Actor).die(-1)
	contents.forget_gone(actors)
	check(is_same(contents.bodies[1], null), "and is forgotten as it dies there")
	check(contents.bodies[2] != null, "the last stands")


## A prop placed in a state of its own stands in it from the start (BJ7), mirrored too.
func test_a_prop_starts_in_the_state_it_is_placed_in() -> void:
	var layout: Node2D = own(Node2D.new()) as Node2D
	for starts: StringName in [&"", &"flat", &"no_such_state"]:
		var stand_in := PropStandIn.new()
		stand_in.prop = load("res://content/props/thicket/thicket.tres")
		stand_in.starts = starts
		layout.add_child(stand_in)
	var places: RoomPlaces = RoomPlaces.read(layout)
	check(places.problems().size() > 0 and "no_such_state" in "\n".join(places.problems()), "a state it has not is a problem")
	places = places.placed_in(Vector2.ZERO, 0, Vector2(100.0, 100.0))
	for i in 3:
		var body := RoomContents.make_body(places.placed[i]) as Actor
		PropBody.start_in(body, places.starts_in(i))
		for child in body.get_children():
			if child is PropStateTriggers:
				check_equal((child as PropStateTriggers).state_id(), [&"thick", &"flat", &"thick"][i], "prop %d" % i)
		body.free()


## A boss its room places does not stand with the world: it lands on the next tick, or lies asleep till its
## entrance, whether it stood with the start room or as a later one was entered; any other enemy stands.
func test_a_placed_boss_does_not_stand_yet() -> void:
	var world: Node2D = own(Node2D.new()) as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var places := RoomPlaces.new()
	for entrance: BossEntrance in [null, BossEntrance.new()] as Array[BossEntrance]:
		var boss := IMP.duplicate() as EnemyBase
		boss.boss = true
		boss.entrance = entrance
		if entrance != null:
			entrance.seconds = 1.0
		places.placed.append(boss)
		places.placed_at.append(Vector2(50.0, 50.0))
	places.placed.append(IMP)
	places.placed_at.append(Vector2(90.0, 50.0))
	for later: bool in [false, true]:
		var contents := RoomContents.new()
		if later:
			contents.stand_enemies(world, places)
		else:
			contents.stand(world, places, null)
		var bodies: Array[Node] = contents.bodies
		check((bodies[0] as Actor).is_spawning() and not (bodies[0] as Actor).spawn_waits, "one with no entrance is about to land")
		check((bodies[1] as Actor).is_spawning() and (bodies[1] as Actor).spawn_waits, "one with an entrance lies asleep")
		check(not (bodies[2] as Actor).is_spawning(), "any other stands")
		var entrances := BossEntrances.new()
		entrances.lay_placed(bodies)
		check_equal(entrances.bodies, [bodies[0], bodies[1]] as Array[Node], "both are followed")
