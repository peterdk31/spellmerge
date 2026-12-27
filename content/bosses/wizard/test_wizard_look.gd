extends "res://tests/support/suite.gd"
## How the wizard is drawn (`StaffBearer`, `SoulStorm`; docs/milestones/wizard-boss.md): the staff strikes the floor where his
## blows land, he comes in with empty hands and takes the staff that lies there, its eyes shut in his grip, and in his end it
## slips out, falls and looks at you, while the storm he held comes out of him and is gone.
##
## This test is the wizard's own: deleting its folder deletes it.

const WIZARD: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
const STEP: float = 1.0 / 60.0

var _bearer: StaffBearer
var _storm: SoulStorm
var _pose: BodyPose


func before_each() -> void:
	var body := own(WIZARD.scene.instantiate()) as Actor
	for child in body.get_node("Sprite").get_children():
		if child is StaffBearer:
			_bearer = child as StaffBearer
		elif child is SoulStorm:
			_storm = child as SoulStorm
	for part: Node2D in [_bearer, _storm]:
		if part != null:
			part.owner = null
			part.get_parent().remove_child(part)
			root.add_child(own(part))
	_pose = BodyPose.new()


## Drawn on, `into` seconds into `passage` (null: none).
func _show(passage: GroundPassage, into: float) -> void:
	_pose.time += STEP
	_pose.passage = passage
	_pose.into = into
	for part: BodyPart in [_bearer, _storm]:
		part.take_rest()
		part.show_pose(_pose)


func _staff() -> Sprite2D:
	return _bearer.get_node("Staff") as Sprite2D


func test_what_is_seen_to_strike_is_what_hurts() -> void:
	# (Straight up the staff would be shorter than it can be drawn: its head stands higher there.)
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2(1.0, 1.0).normalized()]:
		for reach: float in [77.0, 82.0]:
			var held: Vector4 = StaffBearer.struck_at(way, reach)
			var hand := Vector2(held.x, held.y)
			var head: Vector2 = hand + Vector2.UP.rotated(held.z) * StaffBearer.HEAD_FAR * held.w
			check(head.distance_to(StaffBearer.FEET + way * reach) < 1.0, "%s at %d px: the curl lands at %s" % [way, reach, head])


func test_he_comes_in_empty_handed_and_takes_it_up() -> void:
	var entrance: BossEntrance = WIZARD.entrance
	_show(entrance, 0.0)
	check(_bearer.risen < 0.01 and _bearer.laid > 0.99, "not there yet, and it lies on the floor")
	var was: float = 0.0
	for tick in roundi(entrance.seconds / STEP):
		_show(entrance, float(tick) * STEP)
		check(_bearer.risen - was < 0.03, "he rises, and never jumps")
		was = _bearer.risen
	check(_bearer.risen > 0.99 and _bearer.laid < 0.01 and _bearer.grip_r > 0.99, "he stands with it in his hand")
	check_equal(_staff().frame, 0, "its eyes are shut")


func test_it_is_let_go_and_looks_at_you() -> void:
	var burial: BossBurial = WIZARD.burial
	for tick in 30:
		_show(null, 0.0)
	var frames: Array[int] = []
	var souls: float = 0.0
	for tick in roundi(burial.seconds / STEP):
		_show(burial, float(tick) * STEP)
		if frames.is_empty() or frames.back() != _staff().frame:
			frames.append(_staff().frame)
		souls = maxf(souls, _bearer.bursting)
	check_equal(frames, [0, 1, 2] as Array[int], "shut, then on the place where he stood, then at you")
	check(_bearer.laid > 0.99 and _bearer.lifted < 0.01, "it lies on the floor")
	check(souls >= 1.0 and _bearer.black > 0.99, "and nothing is left of him")


func test_the_storm_is_out_only_in_his_end() -> void:
	_show(null, 0.0)
	var drawn: Callable = func() -> int:
		return _storm.get_children().filter(func(child: Node) -> bool: return child is CanvasItem and (child as CanvasItem).visible).size()
	check_equal(drawn.call(), 0, "nothing of it as he fights")
	_show(WIZARD.burial, 3.2)
	check(int(drawn.call()) >= 3, "eyes, tails and light as he bursts")
