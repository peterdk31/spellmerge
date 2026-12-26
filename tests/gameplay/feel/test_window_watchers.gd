extends "res://tests/support/suite.gd"
## The wizard's shadow in the castle gardens' windows (gameplay/feel/window_watchers.gd, window_watcher.gd): he is
## stood once in each window that is his, moves without a jump, comes back to how he stood after every act, is out
## of the window while he is away, and goes with his room.

const WatchersScript := preload("res://gameplay/feel/window_watchers.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const EventsScript := preload("res://core/events/events.gd")

const FRAME: float = 1.0 / 60.0
## The most he may move in a frame: a share of a turn or a lean, and the great window's units aside.
const POSE_STEP: float = 0.03
const ASIDE_STEP: float = 1.0
## The great window's half width at its widest and his own, staff and all: past both he is not seen.
const OUT_OF_SIGHT: float = 58.0 + 42.0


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
