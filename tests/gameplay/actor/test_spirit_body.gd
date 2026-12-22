extends "res://tests/support/suite.gd"
## Bodies of light (docs/milestones/graveyard.md, GY9; gameplay/actor/spirit_body.gd) and what a
## `BodyPart` does floating and dazed: the look tells its shader what its body does, every change
## eased; it goes grey in ghost form, forms as its
## entrance says, comes apart as it fades away; its afterimages
## stand where it was, none while it stands still or after a jump; it leaves a spirit that rises and
## comes apart when it dies; its front lies over beams. Bodies made here, with a shader of their own (decision 28).
const FeelScript := preload("res://gameplay/feel/feel.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const STEP: float = 1.0 / 60.0
const Pose := BodyPose.Pose
const CODE: String = "shader_type canvas_item;\nuniform float clock;\nuniform float hurry;\nuniform vec2 trail;\nuniform vec2 gaze;\nuniform vec2 casting;\nuniform vec4 state;\nuniform vec3 forming;\nuniform float parting;\nuniform float echo;\nuniform float lets_through;\nuniform int layer;"

var pose: BodyPose
var spirit: SpiritBody
var piece: BodyPart
var lamp: BodyLamp


func before_each() -> void:
	pose = BodyPose.new()
	var sprite := own(Node2D.new()) as Node2D
	root.add_child(sprite)
	lamp = BodyLamp.new()
	sprite.add_child(lamp)
	var shading := ShaderMaterial.new()
	shading.shader = Shader.new()
	shading.shader.code = CODE
	spirit = SpiritBody.new()
	spirit.texture = PlaceholderTexture2D.new()
	spirit.material = shading
	spirit.lamp = lamp
	piece = BodyPart.new()
	spirit.add_child(piece)
	sprite.add_child(spirit)


## `count` frames, the body going `by` a frame.
func _frames(count: int, by: Vector2 = Vector2.ZERO) -> void:
	for i in count:
		pose.time += STEP
		(spirit.get_parent() as Node2D).position += by
		spirit.show_pose(pose)


func _told(what: StringName) -> Variant:
	return (spirit.material as ShaderMaterial).get_shader_parameter(what)


## The most `read` changes in one of `count` frames.
func _most_change(count: int, read: Callable) -> float:
	var most: float = 0.0
	var last: float = read.call()
	for i in count:
		_frames(1)
		var now: float = read.call()
		most = maxf(most, absf(now - last))
		last = now
	return most


func test_every_look_comes_and_goes_eased() -> void:
	_frames(2)
	check_equal(spirit.looks(), Vector4.ZERO, "at rest: nothing")
	pose.pose = Pose.TRANSITION
	var ghost: Callable = func() -> float: return spirit.looks().z
	check(_most_change(60, ghost) < 0.1 and is_equal_approx(spirit.looks().z, 1.0), "ghost form comes in steps no eye sees")
	check(is_equal_approx((_told(&"state") as Vector4).x, 1.0), "and the shader is told")
	pose.pose = Pose.IDLE
	check(_most_change(60, ghost) < 0.1 and is_zero_approx(spirit.looks().z), "and goes so")
	pose.beaming = true
	check(_most_change(60, func() -> float: return spirit.looks().y) < 0.1, "a beam's light too")
	check(is_equal_approx((_told(&"casting") as Vector2).y, 1.0), "whole while it is out")
	pose.pose = Pose.HURT
	check(_most_change(20, func() -> float: return spirit.looks().w) < 0.3, "a flinch is quick, never at once")


func test_a_wind_up_gathers_with_the_cast_and_lets_go() -> void:
	_frames(1)
	for i in 30:
		pose.progress = float(i) / 30.0
		_frames(1)
		check(is_equal_approx(spirit.looks().x, pose.progress), "as far as the cast is")
	pose.progress = 0.0
	check(_most_change(30, func() -> float: return spirit.looks().x) < 0.1, "let go eased")
	check(is_zero_approx(spirit.looks().x), "to nothing")
	check(spirit.shows_windup() and not piece.shows_windup(), "it shows it itself, a plain part does not")


func test_its_pieces_and_its_light_go_with_it() -> void:
	_frames(2)
	check_equal(piece.modulate, Color.WHITE, "its pieces as drawn")
	check(is_equal_approx(lamp.level, 1.0), "its light whole")
	pose.pose = Pose.TRANSITION
	_frames(60)
	check(piece.modulate.is_equal_approx(spirit.ghost_tint), "grey in ghost form")
	check(lamp.level < 0.2, "and nearly dark")
	pose.pose = Pose.IDLE
	_frames(60)
	pose.faded = 1.0
	_frames(1)
	check(is_equal_approx((_told(&"state") as Vector4).w, 1.0), "faded away: its shape comes apart, to the tick its fade says")
	check_equal(piece.modulate, Color.WHITE, "no clearer by itself: Feel fades the whole body")


func test_afterimages_stand_where_it_was() -> void:
	_frames(40)
	check_equal(spirit.echo_sprites().size(), spirit.echoes, "an image each")
	check(not spirit.echo_sprites().any(func(echo: Sprite2D) -> bool: return echo.visible), "none while it stands")
	_frames(60, Vector2(1.5, 0.0))
	var here: float = spirit.global_position.x
	var last: float = here
	for echo in spirit.echo_sprites():
		check(echo.visible and echo.global_position.x < last, "each behind the one before (%.1f of %.1f)" % [echo.global_position.x, here])
		last = echo.global_position.x
	check((_told(&"trail") as Vector2).x < -4.0, "its lower part hangs behind")
	_frames(1, Vector2(200.0, 0.0))
	check(not spirit.echo_sprites().any(func(echo: Sprite2D) -> bool: return echo.visible), "a jump leaves none")
	check((_told(&"trail") as Vector2).length() < 4.0, "and no hang")


func test_what_it_is_made_of_lies_over_beams_and_its_glow_under() -> void:
	spirit.over_beams = true
	spirit.lets_through = 0.6
	spirit.take_rest()
	piece.over_beams = true
	piece.take_rest()
	pose.pose = Pose.TRANSITION
	_frames(5)
	var front := spirit.get_node("Front") as Sprite2D
	for over: CanvasItem in [front, piece]:
		check(not over.z_as_relative and over.z_index > FeelScript.SHOWN_BEAM_Z and over.z_index < FeelScript.SHOWN_BEAM_Z + 2, "%s: over the beams, under the lanes" % over.name)
	check(spirit.z_index < FeelScript.SHOWN_BEAM_Z, "its glow under them")
	var shade := front.material as ShaderMaterial
	check_equal(shade.get_shader_parameter(&"lets_through"), 0.6, "as much of their light through it as its scene says")
	check(int(_told(&"layer")) == SpiritBody.LAYER_BEHIND and int(shade.get_shader_parameter(&"layer")) == SpiritBody.LAYER_FRONT, "each draws its half")
	for what: StringName in [&"clock", &"state", &"casting", &"trail", &"gaze"]:
		check_equal(shade.get_shader_parameter(what), _told(what), "told the same %s" % what)
	var going := own(spirit.depart()) as SpiritLeaving
	root.add_child(going)
	going.step(STEP)
	var left := going.get_node("Front") as Sprite2D
	check_equal(left.z_index, front.z_index, "dying, its front stays where it was")
	check_equal((left.material as ShaderMaterial).get_shader_parameter(&"parting"), (going.material as ShaderMaterial).get_shader_parameter(&"parting"), "and goes with the rest")


func test_a_body_not_over_beams_is_drawn_whole() -> void:
	_frames(2)
	check(spirit.get_node_or_null("Front") == null and _told(&"layer") == null, "one sprite, all of it")


func test_two_bodies_tell_their_own_shaders() -> void:
	var shared: Material = spirit.material
	_frames(1)
	check(spirit.material != shared, "each draws with a copy of its scene's")


func test_it_leaves_a_spirit_that_rises_and_ends() -> void:
	_frames(5)
	var going := own(spirit.depart()) as SpiritLeaving
	check(going != null and going.texture == spirit.texture, "drawn over the same rectangle")
	check(going.material != spirit.material, "by a shader of its own")
	root.add_child(going)
	var from: Vector2 = going.global_position
	var steps: int = 0
	var on: bool = true
	while on and steps < 600:
		on = going.step(STEP)
		steps += 1
		check(float((going.material as ShaderMaterial).get_shader_parameter(&"parting")) <= 1.0, "never past its end")
	check(absf(steps * STEP - SpiritLeaving.SECONDS) < 0.05, "over in its seconds (%.2f)" % (steps * STEP))
	check(is_equal_approx(from.y - going.global_position.y, SpiritLeaving.RISE), "having risen")


func test_a_body_never_drawn_still_leaves() -> void:
	var going := own(spirit.depart()) as SpiritLeaving
	root.add_child(going)
	check(going.step(STEP), "from its clock's start")


func test_it_is_drawn_on_the_spell_lights_height() -> void:
	_frames(1)
	check_equal(spirit.z_index, SpectacleScript.LIGHT_Z, "so the room's dark does not lie on it")


func test_a_floating_part_bobs_out_of_step() -> void:
	var one := own(BodyPart.new()) as BodyPart
	var other := own(BodyPart.new()) as BodyPart
	for part: BodyPart in [one, other]:
		part.bob = 3.0
		part.bob_rate = 0.5
	other.phase = 0.5
	pose.time = 0.5
	one.show_pose(pose)
	other.show_pose(pose)
	check(is_equal_approx(one.position.y, 3.0), "down by its bob a quarter through (%.2f)" % one.position.y)
	check(is_equal_approx(other.position.y, -3.0), "half a turn behind: up (%.2f)" % other.position.y)


func test_a_dazed_part_slumps() -> void:
	var part := own(BodyPart.new()) as BodyPart
	part.slump = 6.0
	part.slump_turn = 20.0
	part.show_pose(pose)
	check(part.position == Vector2.ZERO and is_zero_approx(part.rotation), "standing: at rest")
	pose.daze = 0.5
	part.show_pose(pose)
	check(is_equal_approx(part.position.y, 3.0) and is_equal_approx(part.rotation, deg_to_rad(10.0)), "half dazed: half way")


func test_a_beams_hurry_is_added_up_never_jumps() -> void:
	pose.time = 400.0
	_frames(5)
	pose.beaming = true
	var most: float = _most_change(60, func() -> float:
		var hurry: Variant = _told(&"hurry")
		return hurry if hurry is float else 0.0)
	check(most > 0.0 and most <= STEP + 0.001, "however long the fight, at most a frame's seconds a frame (%.4f)" % most)


func test_an_afterimage_has_its_bodys_shape() -> void:
	_frames(2)
	pose.progress = 0.6
	_frames(1)
	_frames(30, Vector2(1.5, 0.0))
	var echo := spirit.echo_sprites()[0]
	check(echo.visible, "an afterimage shows")
	check_equal((echo.material as ShaderMaterial).get_shader_parameter(&"casting"), _told(&"casting"), "winding up as its body does")


func test_dying_lets_go_of_the_look_it_died_with() -> void:
	pose.pose = Pose.HURT
	pose.daze = 1.0
	pose.progress = 1.0
	_frames(40, Vector2(1.5, 0.0))
	var stood: Vector2 = spirit.echo_sprites()[0].global_position
	var going := own(spirit.depart()) as SpiritLeaving
	root.add_child(going)
	var told: Callable = func(what: StringName) -> Variant: return (going.material as ShaderMaterial).get_shader_parameter(what)
	going.step(STEP)
	var state: Vector4 = told.call(&"state")
	check(state.y > 0.9 and state.z > 0.9, "first as it was (%s)" % state)
	var kept := going.get_child(0) as Sprite2D
	check(kept.visible and kept.global_position.is_equal_approx(stood), "its afterimages stay where they stood")
	for i in 40:
		going.step(STEP)
	state = told.call(&"state")
	check(is_zero_approx(state.y) and is_zero_approx(state.z) and (told.call(&"casting") as Vector2).is_zero_approx(), "then it lets go")
	check(not kept.visible, "and they are gone")


func _coming_in() -> BossEntrance:
	var entrance := BossEntrance.new()
	entrance.seconds = 2.0
	for row: Array in [[&"up", 0.0, 0.5], [&"cloth", 0.5, 1.0], [&"eyes", 1.0, 1.5], [&"tear", 1.5, 2.0]]:
		var stage := EntranceStage.new()
		stage.id = row[0]
		stage.from = row[1]
		stage.to = row[2]
		entrance.stages.append(stage)
	return entrance


## The same frame `into` seconds into its entrance (-1: it stands).
func _at(into: float) -> void:
	pose.into = into
	if into < 0.0:
		pose.entrance = null
	_frames(1)
	piece.show_pose(pose)


func test_it_comes_in_a_stage_at_a_time() -> void:
	spirit.comes = &"cloth"
	spirit.eyes_open = &"eyes"
	spirit.tear_falls = &"tear"
	pose.entrance = _coming_in()
	_at(0.0)
	check_equal(_told(&"forming"), Vector3(1.0, 1.0, 0.0), "nothing of it")
	check(lamp.level < 0.5, "a faint light")
	_at(0.75)
	check_equal(_told(&"forming"), Vector3(0.5, 1.0, 0.0), "half its cloth, its eyes shut")
	_at(1.25)
	check_equal(_told(&"forming"), Vector3(0.0, 0.5, 0.0), "its eyes opening")
	_at(1.75)
	check_equal(_told(&"forming"), Vector3(0.0, 0.0, 0.5), "its first tear")
	_at(2.0)
	var whole: Variant = _told(&"forming")
	_at(-1.0)
	check_equal(_told(&"forming"), whole, "as it stands nothing changes")
	check(is_equal_approx(lamp.level, 1.0), "its light whole")


func test_a_part_comes_up_out_of_the_ground_and_lights_up() -> void:
	piece.comes = &"up"
	piece.buried = 40.0
	piece.sway = 5.0
	piece.lights = &"cloth"
	var own_shading := ShaderMaterial.new()
	piece.material = own_shading
	pose.entrance = _coming_in()
	_at(0.0)
	check(piece.position.y >= 40.0, "under the ground")
	check((piece.material as ShaderMaterial).shader == BodyPart.GROUND_CUT, "cut at the floor")
	check_equal(piece.rotation, 0.0, "it does not sway there")
	check_equal(piece.self_modulate, piece.unlit, "dark")
	var most: float = 0.0
	var last: float = piece.position.y
	for frame in 30:
		_at(float(frame) / 60.0)
		most = maxf(most, last - piece.position.y)
		check(piece.position.y <= last + 1.0, "it never sinks back")
		last = piece.position.y
	check(most <= 4.0, "in steps no eye sees (%.1f px)" % most)
	_at(0.5)
	check(is_zero_approx(piece.position.y) and piece.material == own_shading, "up, in its own look again")
	_at(1.0)
	check(piece.self_modulate.is_equal_approx(Color.WHITE), "lit")
	_at(2.0)
	var turned: float = piece.rotation
	pose.time -= STEP
	_at(-1.0)
	check(absf(piece.rotation - turned) < 0.001, "it stands as it was at the end")
