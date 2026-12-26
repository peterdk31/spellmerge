extends "res://tests/support/suite.gd"
## The wizard's shadow in the castle gardens' windows (gameplay/feel/window_watchers.gd, window_watcher.gd): he is
## stood once in each window that is his, moves without a jump, comes back to how he stood after every act, is out
## of the window while he is away, and goes with his room. A boss's fight in his room calls him to the glass, and
## its ambush away from it, from however he stands.

const WatchersScript := preload("res://gameplay/feel/window_watchers.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const EventsScript := preload("res://core/events/events.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

const FRAME: float = 1.0 / 60.0
## The most he may move in a frame: a share of a turn or a lean, and the great window's units aside.
const POSE_STEP: float = 0.03
const ASIDE_STEP: float = 1.0
## The great window's half width at its widest and his own, staff and all: past both he is not seen.
const OUT_OF_SIGHT: float = 58.0 + 42.0
## Called he walks quicker: the most aside in a frame then.
const CALLED_STEP: float = 2.2


func _window(his: bool) -> Sprite2D:
	var window := Sprite2D.new()
	window.texture = ImageTexture.create_from_image(Image.create(150, 250, false, Image.FORMAT_RGBA8))
	window.position = Vector2(200, 160)
	window.scale = Vector2(0.5, 0.5)
	if his:
		window.add_to_group(WatchersScript.WINDOW)
	return window


## A layout with one window of his and one of nobody's.
func _layout() -> Node2D:
	var layout := Node2D.new()
	var lying := Node2D.new()
	lying.name = "Lying"
	lying.add_child(_window(false))
	lying.add_child(_window(true))
	layout.add_child(lying)
	var ground := Sprite2D.new()
	ground.name = "Floor"
	ground.texture = ImageTexture.create_from_image(Image.create(640, 360, false, Image.FORMAT_RGBA8))
	layout.add_child(ground)
	root.add_child(own(layout))
	return layout


func _him(dice_seed: int = 1) -> WatcherScript:
	var him := own(WatcherScript.new()) as WatcherScript
	him.begin_again(dice_seed)
	return him


func test_he_stands_once_in_each_window_that_is_his() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var watchers := WatchersScript.new()
	watchers.bind(bus)
	var layout: Node2D = _layout()
	bus.room_built.emit(&"any", 1, layout)
	check_equal(watchers.standing().size(), 1, "in his own alone")
	check_equal(watchers.lay(layout), 0, "a layout heard of again has him already")
	var him: WatcherScript = watchers.standing()[0]
	check_equal(him.position, Vector2(200, 160), "over the window's own light")
	check_equal(him.z_index, RoomBase.FLOOR_Z, "on the floor, under the bodies")
	check_equal(watchers.lay(null), 0, "no layout, nobody")


func test_he_moves_only_near_the_picture_and_goes_with_his_room() -> void:
	var watchers := WatchersScript.new()
	var layout: Node2D = _layout()
	watchers.lay(layout)
	var him: WatcherScript = watchers.standing()[0]
	watchers.step(FRAME, Rect2(5000, 5000, 640, 360))
	check_equal(him.into, 0.0, "far off he waits")
	watchers.step(FRAME, Rect2(0, 0, 640, 360))
	check(him.into > 0.0, "near it he is on his way")
	layout.free()
	watchers.step(FRAME, Rect2(0, 0, 640, 360))
	check_equal(watchers.standing().size(), 0, "gone with his room")


## Ten minutes of him: every act is done, and nothing of him jumps, but where nobody sees it.
func test_he_never_jumps() -> void:
	var him: WatcherScript = _him()
	var seen: Dictionary[int, int] = {}
	var pose := Vector3.ZERO
	var worst := Vector3.ZERO
	var still: float = 0.0
	for frame in 60 * 600:
		var before: WatcherScript.Act = him.act
		him.step(FRAME)
		if him.act != before:
			seen[him.act] = seen.get(him.act, 0) + 1
		still += FRAME if him.act == WatcherScript.Act.STAND else 0.0
		var now := Vector3(him.turn, him.lean, him.aside)
		if absf(now.z) < OUT_OF_SIGHT or absf(pose.z) < OUT_OF_SIGHT:
			worst = worst.max((now - pose).abs())
		pose = now
	check_equal(seen.size(), WatcherScript.Act.size(), "he does all he can do: %s" % seen)
	check(worst.x <= POSE_STEP and worst.y <= POSE_STEP and worst.z <= ASIDE_STEP, "never a jump: %s" % worst)
	check(still > 200.0, "mostly he only stands there (%.0f of 600 s)" % still)


func test_he_walks_out_of_the_window_and_comes_back() -> void:
	for lasting: float in [15.2, 15.8]:
		var him: WatcherScript = _him()
		him.begin(WatcherScript.Act.LEAVE, 1.0, lasting)
		var hidden: float = 0.0
		var sides: Dictionary[float, bool] = {}
		for frame in 60 * 40:
			him.step(FRAME)
			if him.act != WatcherScript.Act.LEAVE:
				break
			hidden += FRAME if absf(him.aside) > OUT_OF_SIGHT else 0.0
			sides[signf(him.aside)] = true
		check(hidden >= lasting, "the window is empty for as long as he is away (%.1f s)" % hidden)
		check_equal(sides.has(-1.0), lasting > 15.5, "he comes back by one side or the other")
		check_equal(him.act, WatcherScript.Act.STAND, "and stands there again")
		check_equal(Vector3(him.turn, him.lean, him.aside), Vector3.ZERO, "as he stood")


func test_a_long_frame_is_no_jump() -> void:
	var him: WatcherScript = _him()
	him.begin(WatcherScript.Act.LEAN, 1.0, 4.0)
	him.step(5.0)
	check(him.lean < 0.1, "a hitch of 5 s moves him no further than a slow frame")


## `seconds` more of him: the most he moved in one frame while in sight.
func _on(him: WatcherScript, seconds: float) -> Vector3:
	var worst := Vector3.ZERO
	for frame in roundi(seconds * 60.0):
		var was := Vector3(him.turn, him.lean, him.aside)
		him.step(FRAME)
		var now := Vector3(him.turn, him.lean, him.aside)
		if absf(now.z) < OUT_OF_SIGHT or absf(was.z) < OUT_OF_SIGHT:
			worst = worst.max((now - was).abs())
	return worst


func _smooth(worst: Vector3, what: String) -> void:
	check(worst.x <= POSE_STEP and worst.y <= POSE_STEP and worst.z <= CALLED_STEP, "%s, never a jump: %s" % [what, worst])


func test_he_comes_as_a_fight_starts_and_leans_to_the_glass() -> void:
	var him: WatcherScript = _him()
	him.comes_to_fights()
	_on(him, 60.0)
	check(him.is_out(), "no fight, nobody in the window")
	him.heed(WatcherScript.Fight.ON)
	_smooth(_on(him, 2.2), "he comes")
	check(absf(him.aside) < 10.0, "at the glass within 2.2 s (%.0f off)" % him.aside)
	_smooth(_on(him, 2.0), "he comes closer")
	check_equal(him.act, WatcherScript.Act.LEAN, "and first leans closer")
	for second in 300:
		_on(him, 1.0)
		check(him.act != WatcherScript.Act.LEAVE and not him.is_out(), "he stays to watch it")
	him.heed(WatcherScript.Fight.NONE)
	_on(him, 1.0)
	check(not him.is_out(), "and is still there after it")


## The boss lies down at every moment of each thing he may be doing: he is out of the window before it is over, from
## wherever he stood, and back a while after it stands.
func test_he_is_gone_while_a_boss_lies_hidden() -> void:
	for act: WatcherScript.Act in WatcherScript.Act.values():
		for into: float in [0.5, 1.7, 3.1, 6.0, 9.7, 14.9]:
			var him: WatcherScript = _him()
			him.begin(act, 1.0, 5.2)
			_on(him, into)
			var what: String = "act %d, %.1f s into it" % [act, into]
			him.heed(WatcherScript.Fight.HIDDEN)
			_smooth(_on(him, 1.5), what)
			check(him.is_out(), "%s: gone in 1.5 s" % what)
			_on(him, 20.0)
			check(him.is_out(), "%s: for as long as it lies" % what)
			him.heed(WatcherScript.Fight.ON)
			_on(him, WatcherScript.LINGERS * 0.9)
			check(him.is_out(), "%s: and a little longer" % what)
			_smooth(_on(him, 5.0), what)
			check(absf(him.aside) < 10.0, "%s: back at the glass" % what)
			# Hidden again as he comes in.
			him.heed(WatcherScript.Fight.HIDDEN)
			_on(him, 4.0)
			him.heed(WatcherScript.Fight.NONE)
			_on(him, 2.4)
			him.heed(WatcherScript.Fight.HIDDEN)
			_smooth(_on(him, 3.0), "%s, called off half way" % what)
			check(him.is_out(), "%s: gone again" % what)


## Which side he leaves by says nothing: it is his own dice, not where the boss lies.
## Halfway through a stroll out and back by one side he looks the other way from one frame to the next, out of sight:
## called just then, that is no speed he takes along.
func test_called_as_he_turns_about_out_of_sight_he_does_not_spin() -> void:
	for next: WatcherScript.Fight in [WatcherScript.Fight.ON, WatcherScript.Fight.HIDDEN]:
		var him: WatcherScript = _him()
		# (Away for 6.2 s: he comes back by the side he left by.)
		him.begin(WatcherScript.Act.LEAVE, 1.0, 6.2)
		for i in 60 * 30:
			him.step(FRAME)
			if him.is_out() and him.turn < 0.0:
				break
		check(him.is_out() and him.turn < 0.0, "he has turned about, out of sight")
		him.heed(next)
		var most: float = 0.0
		for i in 60 * 4:
			him.step(FRAME)
			most = maxf(most, absf(him.turn))
		check(most < 1.4, "he turns no further than to look aside (%.2f)" % most)


func test_he_leaves_by_either_side() -> void:
	var sides: Dictionary[float, bool] = {}
	for dice_seed in 20:
		var him: WatcherScript = _him(dice_seed)
		him.heed(WatcherScript.Fight.HIDDEN)
		_on(him, 3.0)
		sides[signf(him.aside)] = true
	check_equal(sides.size(), 2, "west and east")


func test_only_a_boss_in_his_own_room_calls_him() -> void:
	_check_who_calls_him(false)


## The same from the bodies' own copies, as while the tick has a thread of its own.
func test_a_boss_calls_him_from_a_detached_row() -> void:
	_check_who_calls_him(true)


func _check_who_calls_him(detached: bool) -> void:
	var fx := Fixture.new(root)
	var bus := own(EventsScript.new()) as EventsScript
	var watchers := WatchersScript.new()
	watchers.bind(bus)
	watchers.lay(_layout())
	var him: WatcherScript = watchers.standing()[0]
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	var boss: Actor = data.scene.instantiate() as Actor
	boss.data = data
	boss.position = Vector2(900.0, 100.0)
	fx.wire(boss)
	root.add_child(boss)
	boss.ticking = false
	fx.enemies.append(boss)
	boss.ambush = own(Ambush.new()) as Ambush
	boss.ambush.actor = boss
	boss.ambush.lie = LieInWait.new()
	if detached:
		fx.actors.detach_view()
	var heeds: Callable = func(what: String, fight: WatcherScript.Fight) -> void:
		if detached:
			boss.write_view()
			fx.actors.hand_view()
		watchers.step(FRAME, Rect2(0, 0, 640, 360), fx.actors.view)
		check_equal(him.fight, fight, what)
	heeds.call("a body that is no boss is nobody's fight", WatcherScript.Fight.NONE)
	bus.boss_shown.emit(boss.id, "", "", PackedFloat32Array(), false)
	heeds.call("nor is a boss in the room beside", WatcherScript.Fight.NONE)
	boss.set_place(Vector2(300.0, 100.0))
	heeds.call("in his room it is", WatcherScript.Fight.ON)
	for stage: Ambush.Stage in Ambush.Stage.values():
		boss.ambush.stage = stage
		heeds.call("stage %d" % stage, WatcherScript.Fight.HIDDEN if stage in [Ambush.Stage.DOWN, Ambush.Stage.LIES, Ambush.Stage.SPRUNG] else WatcherScript.Fight.ON)
	bus.boss_hidden.emit(boss.id)
	heeds.call("till it falls", WatcherScript.Fight.NONE)
	fx.free_all()


## The Rake lies down as soon as it stands: he is on his way before that, as it wakes, and not while it sleeps.
func test_he_sets_off_as_the_boss_wakes() -> void:
	var fx := Fixture.new(root)
	var watchers := WatchersScript.new()
	var layout: Node2D = _layout()
	for window: Node in layout.get_node("Lying").get_children():
		window.add_to_group(WatchersScript.COMES)
	watchers.lay(layout)
	var him: WatcherScript = watchers.standing()[0]
	check(him.is_out() and him.awaits_fight(), "he is not there yet")
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.entrance = BossEntrance.new()
	data.entrance.seconds = 2.0
	var boss: Actor = data.scene.instantiate() as Actor
	boss.data = data
	boss.position = Vector2(300.0, 100.0)
	fx.wire(boss)
	root.add_child(boss)
	boss.ticking = false
	fx.enemies.append(boss)
	boss.wait_to_enter(data.entrance)
	watchers.step(FRAME, Rect2(0, 0, 640, 360), fx.actors.view)
	check_equal(him.fight, WatcherScript.Fight.NONE, "it sleeps")
	boss.spawn_waits = false
	boss.spawn_left -= 0.5
	watchers.step(FRAME, Rect2(0, 0, 640, 360), fx.actors.view)
	check_equal(him.fight, WatcherScript.Fight.ON, "it wakes")
	for i in 5:
		watchers.step(FRAME, Rect2(0, 0, 640, 360), fx.actors.view)
	check_equal(him.fight, WatcherScript.Fight.ON, "and he keeps coming to a fight till it stands")
	fx.free_all()
