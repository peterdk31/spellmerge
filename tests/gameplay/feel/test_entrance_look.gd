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


## The owner, 2026-12-22: "Slower, more drama": more shaking, and light from the graves.
func test_the_ground_shakes_the_lights_burn_low_and_the_graves_lend_their_light() -> void:
	for at: Vector2 in [Vector2(200.0, 100.0), Vector2(900.0, 100.0)]:
		_world.add(PropBody.make(_prop(true)), at)
	_world.add(PropBody.make(_prop(false)), Vector2(60.0, 100.0))
	var body: Actor = _entering(0.0)
	body.data.entrance.stages[0].shake = 0.5
	body.data.entrance.lent_in = &"second"
	body.data.entrance.dims_in = &"first"
	var shakes: Array[float] = []
	var hushes: Array[float] = []
	_look.shake = func(_at: Vector2, amount: float) -> void: shakes.append(amount)
	_look.hush = func(_at: Vector2, _reach: float, amount: float) -> void: hushes.append(amount)
	_look.step(_world.table, STEP)
	check(shakes.is_empty() and hushes.is_empty(), "nothing while it sleeps")
	for frame in 118:
		body.spawn_left = SECONDS - float(frame + 1) * STEP
		_look.step(_world.table, STEP)
	check(is_equal_approx(shakes.max() as float, 0.5) and shakes[0] < 0.05 and shakes[-1] < 0.05, "it swells and dies away with its stage")
	check(shakes.size() <= 60, "and is over with it")
	check((hushes.max() as float) > 0.3 and (hushes.max() as float) <= body.data.entrance.dims, "the lights burn low, by no more than asked")
	check(is_zero_approx(hushes[-1]), "and come back")
	check_equal(_look.lenders_of(body), PackedVector2Array([Vector2(200.0, 100.0)]), "the near grave lends; not the far one, nor a prop that has none")


func test_the_nearest_props_lend() -> void:
	for n in EntranceLook.LENDERS + 4:
		_world.add(PropBody.make(_prop(true)), Vector2(100.0 + 9.0 * float(EntranceLook.LENDERS + 4 - n), 100.0))
	var body: Actor = _entering(0.1)
	body.data.entrance.lent_in = &"second"
	_look.step(_world.table, STEP)
	var lenders: PackedVector2Array = _look.lenders_of(body)
	check_equal(lenders.size(), EntranceLook.LENDERS, "no more than it draws")
	for at in lenders:
		check(at.x <= 100.0 + 9.0 * float(EntranceLook.LENDERS) + 0.01, "the nearest of them")


static func _prop(lends: bool) -> PropBase:
	var prop := (load("res://content/props/tombstone_round/tombstone_round.tres") as PropBase).duplicate() as PropBase
	prop.lends_light = lends
	return prop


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
