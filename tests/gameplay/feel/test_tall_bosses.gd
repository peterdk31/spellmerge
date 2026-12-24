extends "res://tests/support/suite.gd"
## How high the bosses that show are drawn (gameplay/feel/tall_bosses.gd), for the party's camera to lean to.
const TallBossesScript := preload("res://gameplay/feel/tall_bosses.gd")
const EventsScript := preload("res://core/events/events.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const NEAR: float = 260.0


func test_it_says_how_high_a_shown_boss_near_the_party_is_drawn() -> void:
	var world := Fixture.new(root)
	var events := EventsScript.new()
	var tall := TallBossesScript.new()
	tall.bind(events)
	var body: Actor = world.players[0]
	var table: ActorsView = world.actors.view
	var feet: Vector2 = table.place_of(body)
	var here := Rect2(feet, Vector2.ONE)
	check_equal(tall.top(table, here, NEAR), TallBossesScript.NONE, "no boss shows")
	events.boss_shown.emit(body.id, "One", "", PackedFloat32Array(), false)
	var top: float = tall.top(table, here, NEAR)
	check(top < feet.y and top > feet.y - 400.0, "over its feet (%.0f over)" % (feet.y - top))
	check_equal(tall.top(table, Rect2(feet + Vector2(NEAR * 3.0, 0.0), Vector2.ONE), NEAR), TallBossesScript.NONE, "one far off is not leant to")
	events.boss_hidden.emit(body.id)
	check_equal(tall.top(table, here, NEAR), TallBossesScript.NONE, "gone, none is")
	world.free_all()
