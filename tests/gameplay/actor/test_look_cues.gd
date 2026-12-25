extends "res://tests/support/suite.gd"
## What a body's look throws up of its own motion (`LookCues`), and the parts that ask: a rider that hops
## (`RiderPart`), a canopy that snaps open and shut and is drummed on (`CanopyBody`).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0

var _heard: Array[StringName] = []


func before_each() -> void:
	LookCues.clear()
	_heard.clear()


func after_each() -> void:
	LookCues.clear()


func _play() -> void:
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: _heard.append(cue))


func test_each_is_played_once_in_order_and_no_more_than_most() -> void:
	LookCues.ask(&"one", 3, Vector2.ONE)
	LookCues.ask(&"", 3, Vector2.ONE)
	LookCues.ask(&"two", 3, Vector2.ONE)
	_play()
	check_equal(_heard, [&"one", &"two"] as Array[StringName], "in order, an empty one left out")
	_play()
	check_equal(_heard.size(), 2, "played, they are gone")
	for n in LookCues.MOST + 5:
		LookCues.ask(&"many", 0, Vector2.ZERO)
	check_equal(LookCues.waiting(), LookCues.MOST, "past the most the rest are left out")


func _rider(pose: BodyPose, rider: RiderPart, seconds: float) -> float:
	var most: float = 0.0
	for tick in roundi(seconds / STEP):
		pose.time += STEP
		rider.show_pose(pose)
		most = maxf(most, rider.hops())
	return most


func test_a_rider_hops_as_its_seat_is_hit_and_higher_as_its_body_strikes() -> void:
	var rider := own(RiderPart.new()) as RiderPart
	root.add_child(rider)
	var pose := BodyPose.new()
	check_equal(_rider(pose, rider, 1.0), 0.0, "nothing hit, it sits")
	pose.drummed += 1
	var drummed: float = _rider(pose, rider, 1.0)
	check(drummed > 1.0, "drummed on it hops (%.1f px)" % drummed)
	check(rider.hops() < 0.5, "and sits again")
	var held: float = 0.0
	for tick in 120:
		pose.drummed += 1
		pose.time += STEP
		rider.show_pose(pose)
		held = maxf(held, rider.hops())
	check(held < drummed * 1.6, "a beam held on its seat bounces it, never carries it off (%.1f px)" % held)
	_rider(pose, rider, 1.0)
	pose.struck = 0.5
	var struck: float = _rider(pose, rider, 1.0)
	check(struck > drummed, "its body's strike throws it higher (%.1f px)" % struck)


func test_a_rider_is_thrown_by_its_body_s_entrance_once() -> void:
	var entrance := load("res://content/bosses/castaway/entrance.tres") as BossEntrance
	var rider := own(RiderPart.new()) as RiderPart
	rider.thrown_by = &"opens"
	root.add_child(rider)
	var pose := BodyPose.new()
	check_equal(_rider(pose, rider, 0.5), 0.0, "a body that stood there throws none")
	pose.passage = entrance
	pose.into = 0.0
	_rider(pose, rider, 0.2)
	pose.into = entrance.stage(&"opens").to
	check(_rider(pose, rider, 0.5) > 10.0, "as it comes it is thrown up")
	_rider(pose, rider, 1.5)
	check(_rider(pose, rider, 1.0) < 0.5, "and sits after")


func test_a_stage_comes_in_heaves() -> void:
	var stage := EntranceStage.new()
	stage.to = 3.0
	check_equal(stage.came(1.5), 0.5, "in one go it comes evenly")
	stage.heaves = 3
	check(is_equal_approx(stage.came(0.9), 1.0 / 3.0) and is_equal_approx(stage.came(1.0), 1.0 / 3.0), "heaved, it rests after a push (%.3f, %.3f)" % [stage.came(0.9), stage.came(1.0)])
	check_equal(stage.came(0.0), 0.0, "from nothing")
	check_equal(stage.came(3.0), 1.0, "to all of it")
	var last: float = 0.0
	for tick in 180:
		var now: float = stage.came(tick / 60.0)
		check(now >= last and now - last < 0.06, "never back and never in a jump (%.3f to %.3f)" % [last, now])
		last = now


func test_a_canopy_asks_as_it_snaps_and_droops_and_dents_where_it_is_hit() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.players[0]
	var canopy := CanopyBody.new()
	canopy.texture = load("res://content/bosses/castaway/canopy@2x.png") as Texture2D
	var shading := ShaderMaterial.new()
	shading.shader = CanopyBody.SHADER
	canopy.material = shading
	canopy.open_cue = &"open"
	canopy.shut_cue = &"shut"
	canopy.daze_cue = &"droop"
	body.add_child(canopy)
	var pose := BodyPose.new()
	var show := func(ticks: int) -> void:
		for tick in ticks:
			pose.time += STEP
			canopy.show_pose(pose)
	show.call(60)
	_play()
	check_equal(_heard.size(), 0, "standing open it asks for nothing")
	var shut := CanopyGesture.new()
	shut.ribs = CanopyBody.SHUT
	pose.acting = shut
	pose.acted = 1.0
	show.call(60)
	pose.acting = null
	show.call(60)
	_play()
	check_equal(_heard, [&"shut", &"open"] as Array[StringName], "once as it shuts and once as it opens")
	pose.drummed += 1
	pose.drum_at = canopy.global_position + Vector2(20.0, 10.0)
	show.call(2)
	var dents: PackedVector4Array = (canopy.material as ShaderMaterial).get_shader_parameter(&"dents")
	check(dents[0].w > 0.0 or dents[1].w > 0.0 or dents[2].w > 0.0, "a shot stopped dents it (%s)" % [dents])
	show.call(90)
	dents = (canopy.material as ShaderMaterial).get_shader_parameter(&"dents")
	check(dents[0].w <= 0.0 and dents[1].w <= 0.0 and dents[2].w <= 0.0, "and it smooths out")
	_heard.clear()
	LookCues.clear()
	pose.daze = 1.0
	show.call(30)
	_play()
	check_equal(_heard, [&"droop"] as Array[StringName], "dazed it droops once, and snaps neither shut")
	pose.daze = 0.0
	show.call(60)
	_play()
	check_equal(_heard.size(), 1, "nor open as it comes to")
	world.free_all()


## Every boss's strike is shown the one way: once, where it lands, along the way it was done (not where the body
## aims by then), and what stuck comes free there, back the way it came.
func test_a_strike_is_shown_once_where_it_lands_the_way_it_was_done() -> void:
	var world := Fixture.new(root)
	var look := own(CreatureLook.new()) as CreatureLook
	look.actor = world.players[0]
	var body: BodyPose = look._body
	var one := BodyGesture.new()
	one.strike_cue = &"strikes"
	one.strikes_at = 40.0
	one.free_cue = &"frees"
	var at := PackedVector2Array()
	var ways := PackedVector2Array()
	var step := func(share: float) -> void:
		body.gesture(one if share > 0.0 else null, STEP, share, Vector2.DOWN)
		look._throw_up()
		LookCues.play(func(cue: StringName, _actor: int, place: Vector2, way: Vector2, _size: float) -> void:
			_heard.append(cue)
			at.append(place)
			ways.append(way))
	body.aim = Vector2.RIGHT
	for tick in 30:
		step.call(float(tick + 1) / 30.0)
	check_equal(_heard.size(), 0, "winding up it shows no strike")
	body.aim = Vector2.LEFT
	for tick in 60:
		step.call(0.0)
	check_equal(_heard, [&"strikes", &"frees"] as Array[StringName], "once each")
	var lands: Vector2 = BodyView.drawn_of(look.actor) + Vector2(0.0, 40.0)
	check(at.size() == 2 and at[0].is_equal_approx(lands) and at[1].is_equal_approx(lands), "both where it lands (%s)" % [at])
	check_equal(ways, PackedVector2Array([Vector2.DOWN, Vector2.UP]), "the way it was done, and back")
	_heard.clear()
	step.call(0.4)
	for tick in 30:
		step.call(0.0)
	check_equal(_heard.size(), 0, "cut short it strikes nothing")
	world.free_all()
