extends "res://tests/support/suite.gd"
## A trial's boss that falls by itself (gameplay/flow/fallen_boss.gd): the run's first, and nobody after it.


func test_only_the_first_falls_by_itself() -> void:
	var fallen := FallenBoss.new()
	var first := own(Node2D.new()) as Node2D
	var next := own(Node2D.new()) as Node2D
	fallen.take([] as Array[Node])
	check(not fallen.stands, "nobody stands yet")
	fallen.take([first] as Array[Node])
	check(fallen.stands and fallen.boss == first, "the first is the one")
	fallen.take([next] as Array[Node])
	check(fallen.boss == first, "one at a time")
	check(fallen.step(60), "it has fallen (no body stands)")
	fallen.take([next] as Array[Node])
	check(not fallen.stands and fallen.boss == null, "whoever comes after it is beaten or not at all")
	fallen.clear()
	fallen.take([next] as Array[Node])
	check(fallen.boss == next, "a new run has its own")


## Whoever comes after it comes where it stood, though it falls before a tick of it has passed.
func test_where_it_stood_is_known_at_once() -> void:
	var fallen := FallenBoss.new()
	var boss := own(Actor.new()) as Actor
	boss.position = Vector2(556.0, 304.0)
	fallen.take([boss] as Array[Node])
	check_equal(fallen.at, Vector2(556.0, 304.0), "where it stands")
