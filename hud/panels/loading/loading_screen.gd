extends ColorRect
## The loading screen (owner, 2026-10-29; 2026-12-04: "use the loading screen when loading
## stuff"): over everything, in the boot screen's colour, with "Loading", while something loads:
## - core/loading's work (`loading_started` to `loading_finished`: the shaders before the first
##   room), with a bar that fills from `loading_progressed`;
## - a departure's next world being built (a run's biome, a second or more; the hub at a run's end),
##   with no bar: the departure first darkens the screen to black (`departure_dark.gd`, in BACKING,
##   so nothing flashes), and once it is black under the cover (`run_departure_changed`) this comes
##   down over it, only its words moving, and goes up again as the next world stands, the black held
##   under it until it has gone (`follow`).
## Smooth (docs/STYLE.md): it comes down from above in COVER_FRAMES steps of STEP_SECONDS (0.1 s,
## by real time: drawing may use it) and goes back up the same way, by whole pixels, and turns
## round where it is if it is wanted again on the way. It takes no input and holds nobody up: the
## next world starts the moment its work is done.
## A new world's first looks (its near pieces' ground, art and mists, its first draws: Feel's
## `world_settle.gd`, `view_settling_changed`) are drawn behind it (the owner, 2026-12-14: "add the work
## it is doing to the loading screen"): a screen up when they begin stays down until they are done,
## SETTLE_MOST seconds at most (its frames' time or the clock's, whichever is longer), so nothing of that work lands after it has gone. It never
## comes down for them alone.

const EventsScript := preload("res://core/events/events.gd")
## The boot screen's colour (`application/boot_splash/bg_color`), so the screen does not flash.
const BACKING: Color = Color(0.105882, 0.0941176, 0.188235, 1.0)
const BAR_SIZE: Vector2 = Vector2(160.0, 4.0)
const BAR_BACK: Color = Color(1.0, 1.0, 1.0, 0.15)
const BAR_FILL: Color = Color(1.0, 0.953, 0.651, 1.0)
## Steps the screen takes to come down (and to go up), one each STEP_SECONDS of real time. A slow
## frame takes as many steps as its time holds (at least one), so the screen is down in 0.1 s at any
## frame rate: before a load's first unit (`Loading.WAIT_FRAMES`).
const COVER_FRAMES: int = 6
const STEP_SECONDS: float = 1.0 / 60.0
## Over the black only its words show moving, so it comes and goes OVER_BLACK steps a frame (3
## frames): black in 0.1 s and down 0.05 s after, inside a departure's `Departure.TICKS` (0.2 s).
const OVER_BLACK: int = 2
## How long it is held at most for a new world's first looks (seconds).
const SETTLE_MOST: float = 3.0

var events: EventsScript = null
var _label: Label = null
var _bar: ProgressBar = null
## Whether a load wants it, a departure's cover is wanted, and the departure's darkening is black.
var _loading: bool = false
var _departing: bool = false
var _black: bool = false
## Whether a new world's first looks are being drawn behind it, for how long it was held for them by
## its frames' deltas, and since when by the clock (ms): the engine shortens a slow frame's delta (its
## physics steps a frame are capped), so on a slow machine the deltas alone fall far behind.
var _settling: bool = false
var _settled_for: float = 0.0
var _settled_since: int = 0
## How far down it is, in frames (0: up and hidden, COVER_FRAMES: covering everything).
var _frame: int = 0


func _init() -> void:
	name = "Loading"
	color = BACKING
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# It comes and goes under a paused tree too, as the loads it covers.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_label = Label.new()
	_label.text = "Loading"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_label)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = BAR_BACK
	var fill := StyleBoxFlat.new()
	fill.bg_color = BAR_FILL
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	column.add_child(_bar)
	set_process(false)


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if events != null:
		ViewLater.hear(events.loading_started, _on_started)
		ViewLater.hear(events.loading_progressed, _on_progressed)
		ViewLater.hear(events.loading_finished, _on_finished)
		ViewLater.hear(events.run_departure_changed, _on_departure_changed)
		ViewLater.hear(events.view_settling_changed, _on_settling_changed)


func _process(delta: float) -> void:
	advance(delta)


func _on_started() -> void:
	_bar.value = 0.0
	_loading = true
	# A new load: the last world's looks no longer hold it.
	_settling = false
	_want_changed()


func _on_progressed(done: int, total: int) -> void:
	_bar.max_value = maxi(total, 1)
	_bar.value = done


func _on_finished() -> void:
	_loading = false
	_want_changed()


## The departure's darkening `dark` (`departure_dark.gd`) leads it in: it comes down for a departure
## once that is black, and holds it black while it shows. Panels wire them; tests too.
func follow(dark: Node) -> void:
	dark.connect(&"black_changed", _on_black)
	visibility_changed.connect(func() -> void: dark.call(&"hold", visible))


func _on_departure_changed(departing: bool) -> void:
	_departing = departing
	_want_changed()


## A new world's first looks are drawn (true) or done (false): held for them only while it is shown.
func _on_settling_changed(settling: bool) -> void:
	_settling = settling and visible
	_settled_for = 0.0
	_settled_since = Time.get_ticks_msec()
	_want_changed()


func _on_black(black: bool) -> void:
	_black = black
	_want_changed()


## True while a load wants the screen, or a departure's next world is built behind the black (it may
## still be on its way down or up).
func is_up() -> bool:
	return _loading or (_departing and _black) or _settling


## True while it moves over the black alone (a departure's, no load).
func _over_black() -> bool:
	return _black and not _loading


## One frame of `delta` seconds of the screen's way down or up: as many steps as it holds, at least
## one (the screen calls it every frame while moving; tests call it by hand).
func advance(delta: float = STEP_SECONDS) -> void:
	if _settling and not _loading and not (_departing and _black):
		# Held for a world's first looks alone: SETTLE_MOST at most.
		_settled_for += delta
		var clock: float = float(Time.get_ticks_msec() - _settled_since) / 1000.0
		if maxf(_settled_for, clock) >= SETTLE_MOST:
			_settling = false
	var steps: int = maxi(1, roundi(delta / STEP_SECONDS)) * (OVER_BLACK if _over_black() else 1)
	_frame = clampi(_frame + (steps if is_up() else -steps), 0, COVER_FRAMES)
	_place()
	if _frame == 0 and not is_up():
		visible = false
		_bar.visible = false
		set_process(false)


## True once it covers everything.
func is_down() -> bool:
	return _frame == COVER_FRAMES


## How far the bar is (0 to 1), for tests.
func progress() -> float:
	return _bar.value / _bar.max_value


func _want_changed() -> void:
	# The bar only for a load: a departure's world has nothing to count. A load's stays, full, until
	# the screen has gone (it may be held for the world the load started, `view_settling_changed`).
	_bar.visible = _loading or (_bar.visible and visible)
	if is_up():
		visible = true
	_place()
	set_process(visible)


## Where it stands for `_frame`: eased, by whole pixels, from just above the screen to over it.
func _place() -> void:
	# In layout pixels: the HUD is laid out at 640 x 360 and drawn at the picture's scale (PictureGrid).
	var height: float = PictureGrid.layout_of(get_viewport()).y if is_inside_tree() else size.y
	var down: float = smoothstep(0.0, 1.0, float(_frame) / float(COVER_FRAMES))
	position.y = roundf(-height * (1.0 - down))
