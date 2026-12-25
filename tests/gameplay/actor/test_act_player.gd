extends "res://tests/support/suite.gd"
## What a body does of its own accord (`BodyActs`, `ActPlayer`): it opens with its partner, idles while it stands
## with nothing to do, starts as its partner is hit, does its move as they pass, and leaves off for a cast.

const STEP: float = 1.0 / 60.0
const FAR := Vector2(200.0, 0.0)
const NEAR := Vector2(-30.0, 0.0)


func _act(seconds: float, times: int = 1) -> BodyGesture:
	var one := BodyGesture.new()
	one.seconds = seconds
	one.times = times
	one.follows = 0.1
	return one


func _player() -> ActPlayer:
	var acts := BodyActs.new()
	acts.opening = _act(0.3)
	acts.idle = [_act(0.2), _act(0.2, 2)] as Array[BodyGesture]
	acts.idle_every = 1.0
	acts.beside_hit = _act(0.1)
	acts.passing = _act(0.1)
	return ActPlayer.new(acts)


## The acts begun in `seconds`.
func _steps(player: ActPlayer, seconds: float, partner: Vector2, free: bool = true, standing: bool = true) -> Array[BodyGesture]:
	var begun: Array[BodyGesture] = []
	for i in roundi(seconds / STEP):
		player.step(STEP, free, standing, Vector2.RIGHT, partner)
		if player.is_new():
			begun.append(player.act)
	return begun


func test_it_opens_toward_its_partner_once() -> void:
	var player := _player()
	check_equal(_steps(player, STEP * 2.0, Vector2.INF).size(), 0, "it waits a moment for its partner")
	check_equal(_steps(player, 0.8, FAR), [player.acts.opening] as Array[BodyGesture], "then opens, once")
	check_equal(player.way, Vector2.RIGHT, "toward it")
	var alone := _player()
	check_equal(_steps(alone, 0.5, Vector2.INF), [alone.acts.opening] as Array[BodyGesture], "one that has none opens alone")


func test_it_idles_in_turn_while_it_stands() -> void:
	var player := _player()
	_steps(player, 0.6, FAR)
	check_equal(_steps(player, 3.2, FAR), player.acts.idle, "one after the other")
	check_equal(_steps(player, 3.0, FAR, true, false).size(), 0, "none while it walks")
	check_equal(_steps(player, 3.0, FAR, false).size(), 0, "none while it is busy")


func test_it_minds_its_partner() -> void:
	var player := _player()
	_steps(player, 0.6, FAR)
	player.partner_hit(Vector2.LEFT)
	check(player.act == player.acts.beside_hit and player.way == Vector2.LEFT, "it starts, toward it")
	_steps(player, 0.4, FAR, true, false)
	player.partner_hit(Vector2.LEFT)
	check(player.act == null, "not at every hit")
	check_equal(_steps(player, 1.0, NEAR, true, false), [player.acts.passing] as Array[BodyGesture], "a move as they pass, once")


func test_a_cast_ends_it_at_once() -> void:
	var player := _player()
	_steps(player, 0.2, FAR)
	check(player.act != null, "it opens")
	_steps(player, STEP, FAR, false)
	check(player.act == null, "no wind-up is hidden by it")
	var seen := _player()
	seen.forget()
	check_equal(_steps(seen, 0.5, FAR, true, false).size(), 0, "a snapshot's body opens no more")
