extends "res://tests/support/suite.gd"
## How much of a dark hall is lit, for its music (gameplay/feel/hall_candles.gd, the wizard's castle CS10): the share of its own
## candles that burn, looked at a few times a second; every other room is all lit.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CandlesScript := preload("res://gameplay/feel/hall_candles.gd")
const CANDLE: PropBase = preload("res://content/props/hall_candle/hall_candle.tres")
const HALL: Rect2 = Rect2(0, 0, 600, 300)

var _world: Fixture
var _grid: RoomGrid
var _place: int = 0
var _hall: RoomBase


func before_each() -> void:
	super.before_each()
	_world = Fixture.new(root)
	_grid = RoomGrid.new()
	_place = _grid.add_place(HALL)
	_grid.add_place(Rect2(600, 0, 600, 300))
	_hall = RoomBase.new()
	_hall.dark_hall = true


func after_each() -> void:
	_world.free_all()
	super.after_each()


func _candle(at: Vector2) -> Actor:
	var body := RoomContents.make_body(CANDLE) as Actor
	body.actors = _world.actors
	root.add_child(own(body))
	body.set_place(at)
	return body


func test_it_is_the_share_of_the_halls_own_candles_that_burn() -> void:
	var candles: Array[Actor] = [_candle(Vector2(100, 100)), _candle(Vector2(200, 100)), _candle(Vector2(300, 100)), _candle(Vector2(400, 100))]
	_candle(Vector2(900, 100)).state_triggers.enter(&"lit")
	var looks := CandlesScript.new()
	check_equal(looks.step(0.1, _hall, _place, _grid, _world.actors.view), 0.0, "none of its own is lit")
	candles[0].state_triggers.enter(&"lit")
	check_equal(looks.step(0.1, _hall, _place, _grid, _world.actors.view), 0.0, "not looked at every frame")
	check_equal(looks.step(CandlesScript.POLL, _hall, _place, _grid, _world.actors.view), 0.25, "one of four")
	for candle in candles:
		candle.state_triggers.enter(&"lit")
	candles[3].state_triggers.enter(&"snuffed")
	check_equal(looks.step(CandlesScript.POLL, _hall, _place, _grid, _world.actors.view), 0.75, "one put out")


func test_any_other_room_is_all_lit() -> void:
	_candle(Vector2(100, 100))
	var looks := CandlesScript.new()
	check_equal(looks.step(0.1, _hall, _place, _grid, _world.actors.view), 0.0, "a dark hall")
	check_equal(looks.step(0.1, RoomBase.new(), _place + 1, _grid, _world.actors.view), 1.0, "a lit room, at once as it is entered")
	check_equal(looks.step(0.1, null, -1, null, null), 1.0, "and no room at all")
	check_equal(looks.step(0.1, _hall, _place + 1, _grid, _world.actors.view), 1.0, "a dark hall with no candle in it")
