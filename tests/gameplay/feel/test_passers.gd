extends "res://tests/support/suite.gd"
## The wizard going by behind a hall's arches (gameplay/feel/passers.gd, passer.gd, passing.gd): he is stood once in a
## hall that has arches and goes with it, his steps are felt before his light is seen, he and his light move
## without a jump, his light comes only through the arches, and he comes again. View only.

const PassersScript := preload("res://gameplay/feel/passers.gd")
const PasserScript := preload("res://gameplay/feel/passer.gd")
const PassingScript := preload("res://gameplay/feel/passing.gd")
const EventsScript := preload("res://core/events/events.gd")

const FRAME: float = 1.0 / 60.0
const LONG: float = 1248.0
const ARCHES: PackedFloat32Array = [196.0, 482.0, 768.0, 1054.0]
## Half an arch's opening (px), how far behind the wall beside it his candle still shines through aslant, and the most of his place, his light and his shadow that changes in a frame.
const HALF: float = 76.0
const ASLANT: float = 45.0
const MOVES: float = 1.2
const CHANGES: float = 0.03


func _layout(arches: bool) -> Node2D:
	var layout := Node2D.new()
	var lying := Node2D.new()
	lying.name = "Lying"
	for x in ARCHES:
		var way := Sprite2D.new()
		way.texture = ImageTexture.create_from_image(Image.create(304, 384, false, Image.FORMAT_RGBA8))
		way.position = Vector2(x, 96.0)
		way.scale = Vector2(0.5, 0.5)
		if arches:
			way.add_to_group(PassersScript.WAY)
		lying.add_child(way)
	layout.add_child(lying)
	var ground := Sprite2D.new()
	ground.name = "Floor"
	ground.texture = ImageTexture.create_from_image(Image.create(int(LONG), 480, false, Image.FORMAT_RGBA8))
	ground.centered = false
	layout.add_child(ground)
	root.add_child(own(layout))
	return layout


func _him() -> PasserScript:
	var passers := PassersScript.new()
	passers.lay(_layout(true))
	return passers.standing()[0]


func test_he_is_stood_once_where_there_are_arches_and_goes_with_the_hall() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var passers := PassersScript.new()
	passers.bind(bus)
	bus.room_built.emit(&"any", 1, _layout(false))
	check_equal(passers.standing().size(), 0, "no arches, nobody")
	var layout: Node2D = _layout(true)
	bus.room_built.emit(&"any", 1, layout)
	check_equal(passers.standing().size(), 1, "stood behind the arches")
	check(not passers.lay(layout), "a hall heard of again has him already")
	check(not passers.lay(null), "no hall, nobody")
	check_equal(passers.standing()[0].z_index, RoomBase.FLOOR_Z, "on the floor, under the bodies")
	layout.free()
	passers.step(FRAME, Rect2(0, 0, 640, 360))
	check_equal(passers.standing().size(), 0, "gone with it")


func test_he_waits_for_somebody_to_be_there() -> void:
	var passers := PassersScript.new()
	passers.lay(_layout(true))
	var passing: PassingScript = passers.standing()[0].passing
	for i in roundi((PassingScript.FIRST.y + 1.0) / FRAME):
		passers.step(FRAME, Rect2(9000, 9000, 640, 360))
	check(not passing.walks, "the hall out of the picture: he does not set off")
	var waited: float = 0.0
	while not passing.walks and waited < PassingScript.FIRST.y + 1.0:
		passers.step(FRAME, Rect2(0, 0, 640, 360))
		waited += FRAME
	check(passing.walks and waited >= PassingScript.FIRST.x, "in it he does, not at once (%.1f s)" % waited)


func test_his_steps_are_felt_before_his_light_is_seen_and_nothing_jumps() -> void:
	for way: float in [-1.0, 1.0]:
		var him: PasserScript = _him()
		var felt: Array[float] = []
		him.dust = func(at: Vector2, _high: float) -> void: felt.append(at.x)
		var heard: Array[StringName] = []
		him.say = func(id: StringName, _at: Vector2) -> void: heard.append(id)
		him.passing.set_off(way)
		var was_at: float = him.passing.along
		var was_light: float = 0.0
		var was_dark: float = 0.0
		var felt_first: int = -1
		var most_light: float = 0.0
		var steps: int = 0
		while him.passing.walks and steps < 20000:
			him.step(FRAME)
			steps += 1
			if him.light() > 0.0 and felt_first < 0:
				felt_first = felt.size()
			if absf(him.passing.along - was_at) > MOVES or absf(him.light() - was_light) > CHANGES or absf(him.shadow_dark() - was_dark) > CHANGES:
				check(false, "a jump at %.1f: %.2f, light %.3f, shadow %.3f" % [was_at, him.passing.along - was_at, him.light() - was_light, him.shadow_dark() - was_dark])
				return
			was_at = him.passing.along
			was_light = him.light()
			was_dark = him.shadow_dark()
			most_light = maxf(most_light, was_light)
			if was_light > 0.0 and not _by_an_arch(him.passing.along + way * PasserScript.CANDLE_AHEAD):
				check(false, "light through the wall at %.1f" % was_at)
				return
		check(not him.passing.walks, "he goes all the way")
		check(heard.size() * PasserScript.DUST == felt.size() and heard.count(PasserScript.STEP_SOUND) == heard.size(), "a step heard with each one felt (%d)" % heard.size())
		check(felt_first >= PasserScript.DUST * 3, "three steps and more are felt first (%d motes)" % felt_first)
		check(is_equal_approx(most_light, 1.0), "his light comes whole through an arch")
		him.step(FRAME)
		check(not him.visible, "and is gone after")


func _by_an_arch(x: float) -> bool:
	for arch in ARCHES:
		if absf(arch - x) <= HALF + ASLANT:
			return true
	return false


func test_he_comes_again_after_a_long_while() -> void:
	var passing := PassingScript.new(LONG)
	passing.begin_again(5)
	passing.set_off(1.0)
	while passing.walks:
		passing.step(FRAME)
	var waited: float = 0.0
	while not passing.walks and waited < PassingScript.BETWEEN.y + 1.0:
		passing.step(FRAME)
		waited += FRAME
	check(passing.walks and waited >= PassingScript.BETWEEN.x - 0.1, "seldom (%.1f s)" % waited)


func test_a_foot_on_the_floor_stays_where_it_is() -> void:
	var passing := PassingScript.new(LONG)
	passing.set_off(1.0)
	var was: Vector2 = Vector2.INF
	var stood: int = 0
	for i in 600:
		passing.step(FRAME)
		var foot: Vector2 = passing.foot(0)
		var at := Vector2(passing.along + foot.x, foot.y)
		if was.is_finite() and was.y == 0.0 and foot.y == 0.0:
			stood += 1
			check(absf(at.x - was.x) < 0.01, "it does not slide (%.3f)" % (at.x - was.x))
		was = at
	check(stood > 200, "and it stands much of the time (%d frames)" % stood)
