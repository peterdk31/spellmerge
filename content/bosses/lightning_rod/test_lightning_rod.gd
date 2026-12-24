extends "res://tests/support/suite.gd"
## The Lightning Rod's body (docs/milestones/boss-lightning-rod.md, LR0), before it has a fight: its parts, its
## face, its moments, and that a real actor's look plays them.
##
## This test is the Lightning Rod's own: deleting its folder deletes it (decision 28).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const MOMENTS: BodyMoments = preload("res://content/bosses/lightning_rod/moments.tres")


static func _data(cue: StringName) -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.scene = MOMENTS.body
	data.max_health = 1000.0
	data.staffs[0].staff.wind_cue = cue
	data.staffs[0].staff.wind_up = 0.8
	return data


func _pose(body: Actor) -> BodyPose:
	return (body.get_node(^"CreatureLook") as CreatureLook).body()


func _part(body: Node, named: String) -> Node2D:
	return body.find_child(named, true, false) as Node2D


func test_its_parts_and_moments() -> void:
	var scene: Node = own(MOMENTS.body.instantiate())
	check((_part(scene, "Head") as BodyPart).carries_face, "its face is on its head")
	check_equal((scene.get_node(^"Face") as Face).art.dazed_row, 3, "its daze has its own eyes")
	for id: StringName in [&"idle", &"turning", &"charges", &"fork", &"clap", &"call", &"staggered", &"hurt"]:
		check(MOMENTS.moment(id) != null, "it has '%s'" % id)


func test_its_call_opens_its_beak_and_lights_its_throat() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(150.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"rod_call"))
	var jaw: Node2D = _part(body, "Jaw")
	var throat: Node2D = _part(body, "Throat")
	var widest: float = 0.0
	var brightest: float = 0.0
	for tick in 150:
		fx.run(body, 1)
		widest = maxf(widest, absf(jaw.rotation_degrees))
		brightest = maxf(brightest, throat.modulate.a * throat.self_modulate.a if throat.visible else 0.0)
	check(widest > 25.0, "its beak is wide (%.0f degrees)" % widest)
	check(brightest > 0.7, "and its throat is lit (%.2f)" % brightest)
	fx.free_all()


func test_a_charge_lifts_a_feather_smoothly() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"rod_fork"))
	fx.run(body, 60)
	var feathers: Array[VanePart] = []
	for node: Node in body.find_children("*", "", true, false):
		if node is VanePart and (node as VanePart).charge > 0:
			feathers.append(node as VanePart)
	check_equal(feathers.size(), 3, "a feather a charge")
	var before: Array[float] = []
	for one in feathers:
		before.append(one.rotation_degrees)
	_pose(body).charges = 1
	var last: Array[float] = before.duplicate()
	var jump: float = 0.0
	for tick in 90:
		fx.run(body, 1)
		for i in 3:
			jump = maxf(jump, absf(feathers[i].rotation_degrees - last[i]))
			last[i] = feathers[i].rotation_degrees
	for i in 3:
		var moved: float = absf(last[i] - before[i])
		check(moved > 25.0 if feathers[i].charge == 1 else moved < 20.0, "feather %d moved %.0f degrees" % [feathers[i].charge, moved])
	check(jump < 25.0, "never in one jump (%.0f degrees)" % jump)
	fx.free_all()
