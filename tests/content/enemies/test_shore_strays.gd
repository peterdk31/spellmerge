extends "res://tests/support/suite.gd"
## The beach's three in loose parts (docs/milestones/third-place.md, BJ3; enemy-looks.md): each tells its
## wind-up by its outline. A wave crests over the Paddle's blade as it is hauled back; the Blowpipe swells
## with breath, leans its mouth at its aim and slides its dart out; a drop gathers on the Rain Stick's
## tipping cap. Nothing of it is there at rest, nor once the cast has left.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const PADDLE: EnemyBase = preload("res://content/enemies/paddle/paddle.tres")
const BLOWPIPE: EnemyBase = preload("res://content/enemies/blowpipe/blowpipe.tres")
const RAIN_STICK: EnemyBase = preload("res://content/enemies/rain_stick/rain_stick.tres")
## No more parts than this each, for the frame's sake.
const PARTS_MOST: int = 5

var _world: Fixture = null


func before_each() -> void:
	_world = Fixture.new(root, 1)


func after_each() -> void:
	_world.free_all()


func _look(data: EnemyBase) -> CreatureLook:
	return _world.enemy(data.scene, data, Vector2(-300.0, 0.0)).get_node(^"CreatureLook") as CreatureLook


func _part(look: CreatureLook, named: String) -> StaffPart:
	return look.sprite.find_child(named, true, false) as StaffPart


## `look` stepped `frames` frames aiming `way`, `progress` through a wind-up (below 0: none).
func _pose(look: CreatureLook, frames: int, progress: float, way: Vector2 = Vector2.RIGHT) -> void:
	var body: BodyPose = look.body()
	body.aim = way
	for i in frames:
		look.motion().step(1.0 / 60.0, Vector2.ZERO, way, progress, false, true, false, false)
		for part in look.parts():
			part.show_pose(body)


func test_each_grows_what_tells_its_wind_up() -> void:
	var grown: Dictionary[EnemyBase, Array] = {PADDLE: ["Wave"], BLOWPIPE: ["Breath", "Dart"], RAIN_STICK: ["Rain"]}
	for data in grown:
		var look: CreatureLook = _look(data)
		check(look.parts().size() <= PARTS_MOST, "%s: %d parts" % [data.id, look.parts().size()])
		_pose(look, 30, -1.0)
		for named: String in grown[data]:
			check(not _part(look, named).visible, "%s: no %s at rest" % [data.id, named])
		_pose(look, 60, 1.0)
		for named: String in grown[data]:
			check(_part(look, named).visible and _part(look, named).scale.x > 0.9 * _part(look, named).rest_scale.x, "%s: its %s is there" % [data.id, named])
		_pose(look, 90, -1.0)
		for named: String in grown[data]:
			check(not _part(look, named).visible, "%s: its %s gone with the cast" % [data.id, named])


func test_each_leans_by_its_aim() -> void:
	for side: float in [-1.0, 1.0]:
		var way := Vector2(side, 0.0)
		var paddle: CreatureLook = _look(PADDLE)
		_pose(paddle, 90, 1.0, way)
		check(_part(paddle, "Blade").rotation * side < -0.2, "the blade is hauled back from it")
		var pipe: CreatureLook = _look(BLOWPIPE)
		_pose(pipe, 90, 1.0, way)
		check(_part(pipe, "Mouth").rotation * side > 0.3, "the mouth leans at it")
		var stick: CreatureLook = _look(RAIN_STICK)
		_pose(stick, 90, 1.0, way)
		check(_part(stick, "Cap").rotation * side < -0.15, "the cap tips back from it")


## As the cast leaves, what leaned with the wind-up is thrown the other way.
func test_each_whips_back_as_its_cast_leaves() -> void:
	var leaning: Dictionary[EnemyBase, String] = {PADDLE: "Blade", BLOWPIPE: "Mouth", RAIN_STICK: "Cap"}
	for data in leaning:
		for side: float in [-1.0, 1.0]:
			var way := Vector2(side, 0.0)
			var look: CreatureLook = _look(data)
			_pose(look, 90, 1.0, way)
			var part: StaffPart = _part(look, leaning[data])
			var wound: float = part.rotation
			look.motion().release(way)
			var past: float = 0.0
			var further: float = 0.0
			for i in 24:
				_pose(look, 1, -1.0, way)
				past = maxf(past, -part.rotation * signf(wound))
				further = maxf(further, part.rotation * signf(wound) - absf(wound))
			check(further < 0.02, "%s: its %s leans no further as it leaves (%.2f)" % [data.id, leaning[data], further])
			check(past > 0.05, "%s: its %s goes from %.2f past upright by %.2f" % [data.id, leaning[data], wound, past])
