extends "res://tests/support/suite.gd"
## The Castaway's body (docs/milestones/third-place.md, BJ5), apart from its fight (`test_castaway_fight.gd`): its parts, its face, its
## moments, and that a real actor's look plays them when its staffs, its phases and its entrance name them.
##
## This test is the Castaway's own: deleting its folder deletes it (decision 28).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const MOMENTS: BodyMoments = preload("res://content/bosses/castaway/moments.tres")
const MOST_PARTS: int = 6


## A stand-in of its data, for its body to run on: one staff that winds up the cue `cue`, and its looks.
static func _data(cue: StringName) -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.scene = MOMENTS.body
	data.max_health = 1000.0
	data.entrance = MOMENTS.entrance
	data.staffs[0].staff.wind_cue = cue
	data.staffs[0].staff.wind_up = 0.8
	data.phases = [] as Array[EnemyPhase]
	for at in MOMENTS.looks.size():
		var phase := EnemyPhase.new()
		phase.health_below = 0.6 - 0.35 * at
		phase.look = MOMENTS.looks[at]
		phase.transition = MOMENTS.change_seconds
		data.phases.append(phase)
	return data


func _canopy(body: Actor) -> CanopyBody:
	return body.get_node(^"Sprite/Body/Pole/Canopy") as CanopyBody


func test_its_parts() -> void:
	var scene: Node = own(MOMENTS.body.instantiate())
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(scene.get_node(^"Sprite") as Sprite2D, parts)
	check(parts.size() <= MOST_PARTS, "no more parts than the Old Broom (%d)" % parts.size())
	check((scene.get_node(^"Sprite/Body/Pole") as BodyPart).carries_face, "its face is on its burl")
	var face := scene.get_node(^"Face") as Face
	check_equal(face.art.eyes.get_height(), face.art.frame.y * 5, "eyes wary, angry, wild, dazed and pleased")
	check_equal(face.art.dazed_row, 3, "its daze has its own")


func test_its_moments_are_the_plan_s() -> void:
	for id: StringName in [&"idle", &"turning", &"lunge", &"sunshade", &"twirl", &"rain", &"coconuts", &"sailing", &"spray", &"staggered", &"hurt", &"low_tide", &"the_jungle_comes", &"high_tide", &"intro", &"end"]:
		check(MOMENTS.moment(id) != null, "it has '%s'" % id)


func test_a_real_wind_up_shuts_it_and_turns_it_to_its_aim() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(150.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"castaway_lunge"))
	var pose: BodyPose = (body.get_node(^"CreatureLook") as CreatureLook).body()
	var narrowest: float = 9.0
	var turned: float = 0.0
	for tick in 150:
		fx.run(body, 1)
		narrowest = minf(narrowest, _canopy(body).ribs().x)
		turned = maxf(turned, pose.tipped)
	check(narrowest < 0.6, "it shuts (%.2f)" % narrowest)
	check(turned > 70.0, "and points at the wizard beside it (%.0f degrees)" % turned)
	fx.free_all()


func test_its_phases_grow_it_over_then_tear_it() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"castaway_twirl"))
	fx.run(body, 3)
	var worn: Array[Vector4] = [_canopy(body).worn_now()]
	for phase in MOMENTS.looks.size():
		fx.combat.hit(-1, body, body.health.health - body.health.max_health * (body.data as EnemyBase).phases[phase].health_below + 1.0)
		fx.run(body, roundi((MOMENTS.change_seconds + 0.4) / Fixture.STEP))
		check_equal(body.phases.current, phase, "phase %d" % (phase + 2))
		worn.append(_canopy(body).worn_now())
	check(worn[1].x > worn[0].x + 0.4, "the jungle grows over it (%s)" % worn[1])
	check(worn[2].y > worn[1].y + 0.3 and worn[2].z > 0.9, "the tide tears and soaks it (%s)" % worn[2])
	fx.free_all()


func test_it_sleeps_shut_in_the_sand_and_opens_last() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"castaway_twirl"))
	body.wait_to_enter(MOMENTS.entrance)
	fx.run(body, 30)
	check(_canopy(body).ribs().x < 0.6, "asleep it is shut (%.2f)" % _canopy(body).ribs().x)
	check((body.get_node(^"Face") as Face).is_shut(), "and so are its eyes")
	body.spawn_waits = false
	fx.run(body, roundi(MOMENTS.entrance.seconds / Fixture.STEP) + 40)
	check(_canopy(body).ribs().x > 1.2, "in, it is open (%.2f)" % _canopy(body).ribs().x)
	fx.free_all()


func test_planting_it_is_cut_at_its_own_floor_from_the_first() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(150.0, 400.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"castaway_plant"), Vector2(0.0, 400.0))
	var pose: BodyPose = (body.get_node(^"CreatureLook") as CreatureLook).body()
	var dug: int = 0
	var off: float = 0.0
	for tick in 90:
		fx.run(body, 1)
		if pose.dug > 0.0:
			dug += 1
			off = maxf(off, absf(pose.floor_y - body.global_position.y))
	check(dug > 20, "it digs in (%d frames)" % dug)
	check(off < 4.0, "cut where it stands in each of them (%.0f px off)" % off)
	fx.free_all()


func test_its_change_of_phase_is_a_gesture_of_its_own() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	var body: Actor = fx.enemy(MOMENTS.body, _data(&"castaway_twirl"))
	var pose: BodyPose = (body.get_node(^"CreatureLook") as CreatureLook).body()
	fx.run(body, 3)
	fx.combat.hit(-1, body, body.health.max_health * 0.45)
	var seen: Array[StringName] = []
	for tick in roundi(MOMENTS.change_seconds / Fixture.STEP):
		fx.run(body, 1)
		if pose.acting != null and not seen.has(pose.acting.cue):
			seen.append(pose.acting.cue)
	check(seen.has(&"castaway_grows"), "the jungle's (%s)" % [seen])
	fx.free_all()


## Standing it looks round once in a while (`CanopyBody.IDLE_TURN`) and hangs still between.
func test_standing_its_parasol_is_told_nothing_but_its_breath() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(3000.0, 0.0))
	var data: EnemyBase = _data(&"castaway_twirl")
	data.staffs = [] as Array[StaffCards]
	data.move_speed = 0.0
	var body: Actor = fx.enemy(MOMENTS.body, data)
	fx.run(body, 240)
	var shading := _canopy(body).material as ShaderMaterial
	var last: Vector4 = shading.get_shader_parameter(&"sway")
	var changes: int = 0
	var ticks: int = roundi(CanopyBody.IDLE_TURN.x * 60.0)
	for tick in ticks:
		fx.run(body, 1)
		var now: Vector4 = shading.get_shader_parameter(&"sway")
		if now != last:
			changes += 1
			last = now
	check(changes > 0, "it looks round")
	check(changes <= ticks / 4, "its creepers hang still between (%d changes in %d ticks)" % [changes, ticks])
	fx.free_all()


## Its parasol (`FrontGuard`, BJ6): which of its casts it stays open for, what it stops, and what it looks like.
func test_its_parasol_shuts_to_lunge_alone_and_is_seen_shut() -> void:
	for cue: StringName in [&"castaway_lunge", &"castaway_twirl"]:
		var fx := Fixture.new(root)
		fx.players[0].set_local_place(Vector2(150.0, 0.0))
		var body: Actor = fx.enemy(MOMENTS.body, _data(cue))
		var shut: bool = false
		for tick in 60:
			fx.run(body, 1)
			if not body.front_guard.is_guarding():
				shut = true
		check_equal(shut, cue == &"castaway_lunge", "%s" % cue)
		fx.free_all()


func test_a_phase_that_shuts_its_parasol_is_seen() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(150.0, 0.0))
	var data: EnemyBase = _data(&"castaway_twirl")
	data.staffs = [] as Array[StaffCards]
	var body: Actor = fx.enemy(MOMENTS.body, data)
	fx.run(body, 60)
	var open: float = _canopy(body).ribs().x
	body.front_guard.take_phase(EnemyPhase.Front.SHUT)
	fx.run(body, 90)
	check(_canopy(body).ribs().x < open * 0.6, "no gesture moves it, and it is seen shut (%.2f of %.2f)" % [_canopy(body).ribs().x, open])
	fx.free_all()


func test_its_parasol_covers_all_of_it() -> void:
	var scene: Actor = own(MOMENTS.body.instantiate()) as Actor
	var guard := scene.get_node(^"FrontGuard") as FrontGuard
	var hurt := scene.get_node(^"Hurtbox") as Hurtbox
	check(guard.stops_beams and guard.lands_past and guard.drops_dazed and guard.shut_stagger == 2.0, "as the plan has it")
	check(guard.reach > hurt.offset.distance_to(scene.body_offset) + hurt.radius, "a ray that ends at it is off its body")
	check(guard.turn_speed <= 45.0, "it turns slowly")


## A spread fired into the parasol is stopped in one tick, 25 shots of it: drummed once, not once a shot (each a
## whole cue with its sound: 40 ms and more in one frame of the web build), and a stream still patters.
func test_a_burst_stopped_at_once_drums_once() -> void:
	var drums: CueBase = load("res://content/cues/castaway_drums.tres") as CueBase
	check(drums.every > 1.0 / 60.0 and drums.every <= 0.1, "%s s from one drum to the next" % drums.every)
