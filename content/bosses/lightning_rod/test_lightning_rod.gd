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
	var steepest: float = 0.0
	var head: Node2D = _part(body, "Head")
	var stretched: float = 0.0
	for tick in 150:
		fx.run(body, 1)
		stretched = maxf(stretched, absf((body.get_node(^"Sprite") as Node2D).scale.x - 1.0))
		# Its beak lies along its head's own -x.
		var beak: Vector2 = head.global_transform.basis_xform(Vector2.LEFT)
		steepest = maxf(steepest, rad_to_deg(atan2(-beak.y, absf(beak.x))))
		widest = maxf(widest, absf(jaw.rotation_degrees))
		brightest = maxf(brightest, throat.modulate.a * throat.self_modulate.a if throat.visible else 0.0)
	check(widest > 25.0, "its beak is wide (%.0f degrees)" % widest)
	check(steepest > 40.0, "it crows at the sky (%.0f degrees)" % steepest)
	check(stretched < 0.01, "it keeps its shape: copper does not stretch (%.2f)" % stretched)
	check(brightest > 0.7, "and its throat is lit (%.2f)" % brightest)
	fx.free_all()


func test_a_charge_lifts_its_own_feather() -> void:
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
	fx.run(body, 90)
	for i in 3:
		var moved: float = absf(feathers[i].rotation_degrees - before[i])
		check(moved > 25.0 if feathers[i].charge == 1 else moved < 20.0, "feather %d moved %.0f degrees" % [feathers[i].charge, moved])
	fx.free_all()


## However many charges it has, a raised feather rests in the one place.
func test_a_raised_feather_stays_where_it_is() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"rod_fork"))
	var vane := _part(body, "Shaft") as VaneBody
	for charges in [1, 2, 3]:
		_pose(body).charges = charges
		fx.run(body, 150)
		for at in range(1, charges + 1):
			check(absf(vane.charged(at) - 1.0) < 0.03, "with %d charges, feather %d is at %.2f" % [charges, at, vane.charged(at)])
	fx.free_all()


## Mirrored, it does the same: its parts turn as much one way as the other.
func test_it_moves_the_same_to_both_sides() -> void:
	var seen: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for i in 2:
		var fx := Fixture.new(root)
		fx.players[0].set_local_place(Vector2(-150.0 if i == 0 else 150.0, 0.0))
		var body: Actor = fx.enemy(MOMENTS.body, _data(&"rod_call"))
		fx.run(body, 30)
		for tick in 90:
			fx.run(body, 1)
			for named: String in ["Neck", "Jaw", "Tail"]:
				seen[i].append(_part(body, named).rotation_degrees)
		fx.free_all()
	var most: float = 0.0
	for i in seen[0].size():
		most = maxf(most, absf(seen[0][i] - seen[1][i]))
	check(most < 2.0, "facing right a part turns %.1f degrees otherwise than facing left" % most)


## At 60 frames a second, through every moment: no part turns far in one frame, and its turn from one side to the
## other goes through edge on.
func test_nothing_of_it_jumps() -> void:
	var player := own(MomentsPlayer.of(MOMENTS)) as MomentsPlayer
	root.add_child(player)
	for moment: BodyMoment in MOMENTS.moments:
		player.play(moment.id)
		var vane := player.parts[0] as VaneBody
		var turns: Array[float] = []
		for part in player.parts:
			turns.append(part.rotation_degrees)
		var wide: float = vane.facing()
		var most: float = 0.0
		var most_wide: float = 0.0
		var which: String = ""
		while player.step(1.0 / 60.0):
			for i in player.parts.size():
				var by: float = absf(player.parts[i].rotation_degrees - turns[i])
				if by > most:
					most = by
					which = player.parts[i].name
				turns[i] = player.parts[i].rotation_degrees
			most_wide = maxf(most_wide, absf(vane.facing() - wide))
			wide = vane.facing()
		check(most < 15.0, "%s: %s turns %.1f degrees in a frame" % [moment.id, which, most])
		check(most_wide < 0.25, "%s: its width changes %.2f in a frame" % [moment.id, most_wide])
