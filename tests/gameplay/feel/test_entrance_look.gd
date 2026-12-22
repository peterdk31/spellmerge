extends "res://tests/support/suite.gd"
## The ground a boss with an entrance comes out of (gameplay/feel/entrance_look.gd): drawn for a body
## on its way in, from its state alone; each stage's cue plays once as the stage begins, none for a
## stage long begun when the body is first seen; the ground closes over a while once it stands; and a
## spawn style's look leaves such a body alone.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const STEP: float = 1.0 / 60.0
const SECONDS: float = 2.0

var _world: Fixture
var _look: EntranceLook
var _cues: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_look = EntranceLook.new()
	root.add_child(_look)
	_cues.clear()
	_look.play_cue = func(cue: StringName, _actor: int, _at: Vector2) -> void: _cues.append(cue)


func after_each() -> void:
	_look.free()
	_world.free_all()


func _entering(into: float) -> Actor:
	var data := EnemyBase.new()
	data.boss = true
	data.entrance = BossEntrance.new()
	data.entrance.seconds = SECONDS
	for row: Array in [[&"first", 0.0, 1.0], [&"second", 1.0, 2.0]]:
		var stage := EntranceStage.new()
		stage.id = row[0]
		stage.from = row[1]
		stage.to = row[2]
		stage.cue = row[0]
		data.entrance.stages.append(stage)
	data.entrance.wisps_in = &"second"
	var body := Actor.new()
	body.data = data
	body.add_child(Hurtbox.new())
	body.wait_to_enter(data.entrance)
	_world.add(body, Vector2(100.0, 100.0))
	body.spawn_left = SECONDS - into
	return body


func test_a_cue_a_stage_once() -> void:
	var body: Actor = _entering(0.0)
	for frame in 20:
		_look.step(_world.table, STEP)
	check(_look.drawn() == 1 and _cues.is_empty(), "asleep: its ground drawn, no cue")
	for frame in 90:
		body.spawn_left = SECONDS - 0.01 - float(frame) * STEP
		_look.step(_world.table, STEP)
	check_equal(_cues, [&"first", &"second"] as Array[StringName], "each once, in order")


func test_one_first_seen_on_its_way_plays_only_what_is_to_come() -> void:
	var body: Actor = _entering(0.8)
	_look.step(_world.table, STEP)
	check(_cues.is_empty(), "the first stage is long begun")
	body.spawn_left = SECONDS - 1.05
	_look.step(_world.table, STEP)
	check_equal(_cues, [&"second"] as Array[StringName], "the second is not")


func test_its_ground_closes_once_it_stands() -> void:
	var body: Actor = _entering(1.9)
	_look.step(_world.table, STEP)
	body.spawn_left = 0.0
	body.write_row()
	_look.step(_world.table, STEP)
	check_equal(_look.drawn(), 1, "closing")
	for frame in ceili(EntranceLook.CLOSES / STEP) + 2:
		_look.step(_world.table, STEP)
	check_equal(_look.drawn(), 0, "closed")


func test_another_world_has_none_of_it() -> void:
	_entering(0.5)
	_look.step(_world.table, STEP)
	_look.clear()
	check_equal(_look.drawn(), 0, "gone with its world")


func test_a_spawn_styles_look_leaves_it_alone() -> void:
	_entering(0.5)
	var spawns := own(SpawnLook.new()) as SpawnLook
	root.add_child(spawns)
	spawns.step(_world.table, STEP)
	spawns.cut()
	check(spawns.drawn() == 0 and spawns.marks() == 0, "no mark, no motion")
