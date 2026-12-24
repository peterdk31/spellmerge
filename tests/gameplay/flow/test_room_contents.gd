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
