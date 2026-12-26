extends "res://tests/support/suite.gd"
## The look of time standing still (gameplay/feel/stopped_time_look.gd; the Pocket Watch): it opens, ticks
## its last half second and leaves without a jump, only the enemies' bodies are drained, and nothing of it
## is left after.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const LookScript := preload("res://gameplay/feel/stopped_time_look.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const FRAME: float = 1.0 / 60.0
## The most the drain may change in one frame.
const MOST: float = 0.15
## Every shader of a body of its own, and the shots' look: theirs is drained by the shader.
const READERS: Array[String] = ["res://core/projectiles/shot_look.gdshaderinc", "res://gameplay/feel/body_drained.gdshader",
	"res://content/bosses/old_broom/bristles.gdshader", "res://content/bosses/last_mourner/shroud.gdshader",
	"res://gameplay/actor/canopy.gdshader", "res://gameplay/actor/ground_cut.gdshader"]

var fx: Fixture
var _look: LookScript
var _near: NearBodiesScript
var _cues: Array[StringName] = []


func before_each() -> void:
	fx = Fixture.new(root)
	_look = LookScript.new()
	_look.play_cue = _heard
	root.add_child(_look)
	_near = NearBodiesScript.new()
	_cues.clear()


func after_each() -> void:
	_look.free()
	fx.free_all()


func _heard(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void:
	_cues.append(cue)


func _frame() -> void:
	fx.actors.stopped.step(FRAME)
	_near.gather(fx.actors.view, null)
	_look.step(fx.actors, _near, FRAME)


func _wearing(body: Node) -> int:
	var count: int = 0
	for sprite: Node in body.find_children("*", "Sprite2D", true, false):
		var paint := (sprite as Sprite2D).material as ShaderMaterial
		count += int(paint != null and paint.shader == LookScript.DRAINED_SHADER)
	return count


func test_it_opens_ticks_and_leaves_smoothly() -> void:
	var foe: Actor = fx.imp(Vector2(100.0, 40.0))
	fx.actors.stopped.stop_all_but(fx.actors.TEAM_WIZARDS, 2.0, Vector2(50.0, 60.0))
	var last: float = 0.0
	var most: float = 0.0
	for i in 180:
		_frame()
		check(absf(_look.drain() - last) <= MOST, "frame %d: %s after %s" % [i, _look.drain(), last])
		last = _look.drain()
		most = maxf(most, last)
		if i == 60:
			check(_wearing(foe) > 0, "the foe is drained")
			check_equal(_wearing(fx.players[0]), 0, "a player is not")
			check_equal((_look.get_node("Face") as Node2D).position, Vector2(50.0, 60.0), "the face lies where it was stopped")
		if i == 119:
			check(last < 0.12, "a foe is itself again as it moves: %s" % last)
	check(most > 0.99, "drained whole: %s" % most)
	check_equal(_cues, [LookScript.TICK_CUE, LookScript.TICK_CUE, LookScript.TICK_CUE, LookScript.GOES_CUE] as Array[StringName], "its end is heard")
	check(not _look.is_showing() and _wearing(foe) == 0, "nothing is left of it")


func test_a_stop_cut_short_leaves_smoothly_too() -> void:
	fx.actors.stopped.stop_all_but(fx.actors.TEAM_WIZARDS, 2.0)
	for i in 40:
		_frame()
	fx.actors.stopped.clear()
	var last: float = _look.drain()
	for i in 60:
		_frame()
		check(absf(_look.drain() - last) <= MOST, "frame %d: %s after %s" % [i, _look.drain(), last])
		last = _look.drain()
	check(not _look.is_showing(), "gone")


## A second watch, used as the first one's face is leaving, here or elsewhere: nothing jumps.
func test_a_second_stop_while_the_first_leaves_is_smooth() -> void:
	for second: Vector2 in [Vector2(50.0, 60.0), Vector2(150.0, 90.0)]:
		var foe: Actor = fx.imp(Vector2(100.0, 40.0))
		fx.actors.stopped.stop_all_but(fx.actors.TEAM_WIZARDS, 1.0, Vector2(50.0, 60.0))
		var face := _look.get_node("Face") as Sprite2D
		var paint := face.material as ShaderMaterial
		var shown: float = 0.0
		var hand: float = NAN
		for i in 170:
			if i == 72:
				check_equal(_wearing(foe), 0, "no longer drained, it wears its own again")
				fx.actors.stopped.stop_all_but(fx.actors.TEAM_WIZARDS, 1.0, second)
			var at: Vector2 = face.position
			_frame()
			var now: float = paint.get_shader_parameter(&"shown") if face.visible else 0.0
			check(absf(now - shown) <= 0.16, "frame %d: the face %s after %s" % [i, now, shown])
			check(face.position == at or shown < 0.05, "frame %d: it moves unseen" % i)
			var turned: float = paint.get_shader_parameter(&"hand")
			check(is_nan(hand) or shown < 0.05 or absf(turned - hand) < 0.4, "frame %d: the hand %s after %s" % [i, turned, hand])
			hand = turned
			shown = now
		check(not _look.is_showing(), "gone")
		foe.free()


func test_a_flash_taken_off_shows_the_drained_body_again() -> void:
	var foe: Actor = fx.imp(Vector2(100.0, 40.0))
	fx.actors.stopped.stop_all_but(fx.actors.TEAM_WIZARDS, 2.0)
	for i in 30:
		_frame()
	var worn: int = _wearing(foe)
	var sprite: Sprite2D = null
	for found: Node in foe.find_children("*", "Sprite2D", true, false):
		if sprite == null and (found as Sprite2D).material != null and not (found as Sprite2D).use_parent_material:
			sprite = found as Sprite2D
	sprite.material = null
	_frame()
	check_equal(_wearing(foe), worn, "it wears it again")


func test_every_look_of_theirs_reads_the_drain() -> void:
	check(ProjectSettings.has_setting("shader_globals/" + String(LookScript.UNIFORM)), "project.godot declares it")
	for path in READERS:
		check(FileAccess.get_file_as_string(path).contains("time_drain.gdshaderinc"), "%s is drained" % path)
