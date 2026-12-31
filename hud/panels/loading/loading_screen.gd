extends ColorRect
## The loading screen (owner, 2026-10-29; 2026-12-04: "use the loading screen when loading
## stuff"): over everything, in the boot screen's colour, with "Loading", while something loads:
## - core/loading's work (`loading_started` to `loading_finished`: the shaders before the first
##   room), with a bar that fills from `loading_progressed`;
## - a departure's next world being built (a run's biome, a second or more; the hub at a run's end),
##   with no bar until its first piece is laid (then the bar comes in, fading): the departure first darkens the screen to black (`departure_dark.gd`, in BACKING,
##   so nothing flashes), and once it is black under the cover (`run_departure_changed`) this comes
##   down over it, only its words moving, and goes up again as the next world stands, the black held
##   under it until it has gone (`follow`).
## Smooth (docs/STYLE.md): it comes down from above in COVER_FRAMES steps of STEP_SECONDS (0.1 s,
## by real time: drawing may use it) and goes back up the same way, by whole pixels, and turns
## round where it is if it is wanted again on the way. It takes no input (but for the way into another's run, below) and holds nobody up: the
## next world starts the moment its work is done.
## A new world's first looks (its near pieces' ground, art and mists, its first draws: Feel's
## `world_settle.gd`, `view_settling_changed`) are drawn behind it (the owner, 2026-12-14: "add the work
## it is doing to the loading screen"; 2026-12-15: "the screen holds until everything near the view is
## ready, however long it takes"): a screen up when they begin stays down until they are done, so
## nothing of that work lands after it has gone (Feel's guard lets go if they stop coming).
## A run's world waiting for its screens (Flow's `ScreenWait`, `world_waiting_changed`; the owner,
## 2026-12-15: "the run starts when the screen goes") holds it down too, bringing it down if it was not:
## once it is down and this machine's view has settled, it sends `world_shown_requested` for each seat
## its screen speaks for (`Frames.screen_seats`: the seats played here, its bots' when no device plays
## one), and it goes up when the world goes (`world_waiting_changed` false).
## This machine on its way into another machine's run (`online_coming_in_changed`) holds it down too, the bar filling with
## the way. That can take long, and nobody here plays yet: Back leaves for the main menu (`main_menu_requested`), and a
## line under the bar says so.
## Before a journey (`is_quiet`: a chamber run's start, hud/panels/journey/) it is the bare colour, so that the picture is the
## first thing seen; its words and bar come only once that has kept them waiting for QUIET_TIME.
## **The bar** fills as one: its first LOAD_SHARE from the load's units (`loading_progressed`: a
## load's, or how much of a departure's world is made, which Flow tells), its last part as the waiting looks drain
## (`view_settle_progressed`), the bar drawn easing toward that (FILL_SPEED), never jumping.

const PadSourceScript := preload("res://hud/menus/pad_menu/pad_source.gd")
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
## The bar's share for the load, or for a departure's world being made; the rest is the world's looks.
const LOAD_SHARE: float = 0.75
## How fast the bar drawn moves toward how far the work is (the bar's length a second), and how fast
## it fades in or out (alpha a second).
const FILL_SPEED: float = 1.5
const BAR_FADE: float = 6.0
## Seconds it says nothing where something else is about to show.
const QUIET_TIME: float = 1.0
const LEAVE_TEXT: String = "Joining your friend's game. They are playing already.\nPress Esc or B to leave"

var events: EventsScript = null
var _label: Label = null
var _bar: ProgressBar = null
## How to give up on the way into another's run; its place is kept, so nothing moves as it comes.
var _leave: Label = null
## Whether a load wants it, a departure's cover is wanted, and the departure's darkening is black.
var _loading: bool = false
var _departing: bool = false
var _black: bool = false
## Whether this machine is on its way into another's run.
var _coming_in: bool = false
## Whether a new world's first looks are being drawn behind it, whether the run's world waits for its
## screens, and whether this machine said it has drawn it.
var _settling: bool = false
## Whether Feel's view is settling at all (shown or not): a waiting world is told drawn only after.
var _view_settling: bool = false
var _world_waiting: bool = false
var _told_shown: bool = false
## Whether the world, drawn and waiting, may show itself now: asked every frame until it may (none: at once). The
## journey over it says so (hud/panels/journey/).
var may_show: Callable = Callable()
## Whether it is to stay though nothing loads any more, asked every frame it shows (none: no): what draws itself over it is
## not there yet (hud/panels/journey/).
var stays: Callable = Callable()
## Whether something shows over it in a moment, asked as it begins to come down (none: no).
var is_quiet: Callable = Callable()
var _words: VBoxContainer = null
## Seconds it still says nothing.
var _quiet_left: float = 0.0
## How far the load is and how far the world's looks are (0 to 1 each), and how far the bar is drawn.
var _load_part: float = 0.0
var _settle_part: float = 0.0
var _filled: float = 0.0
## The seats this machine's screen speaks for, a bit each (the frames service's `screen_seats`; a
## test's own).
var seats_here: Callable = Callable()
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
	_words = column
	_label = Label.new()
	_label.text = "Loading"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_label)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.visible = false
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
	_leave = Label.new()
	_leave.text = LEAVE_TEXT
	_leave.theme_type_variation = &"MenuPrompt"
	_leave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_leave.modulate.a = 0.0
	column.add_child(_leave)
	set_process(false)


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if events != null:
		ViewLater.hear(events.loading_started, _on_started)
		ViewLater.hear(events.loading_progressed, _on_progressed)
		ViewLater.hear(events.loading_finished, _on_finished)
		ViewLater.hear(events.run_departure_changed, _on_departure_changed)
		ViewLater.hear(events.online_coming_in_changed, _on_coming_in_changed)
		ViewLater.hear(events.online_changed, _on_online_changed)
		ViewLater.hear(events.view_settling_changed, _on_settling_changed)
		ViewLater.hear(events.view_settle_progressed, _on_settle_progressed)
		ViewLater.hear(events.world_waiting_changed, _on_world_waiting_changed)
	if not seats_here.is_valid():
		seats_here = _frames_screen_seats


func _process(delta: float) -> void:
	advance(delta)


## Back, on the way into another's run: whoever waits here gives it up.
func _input(event: InputEvent) -> void:
	if not _coming_in or events == null or not is_down() or not PadSourceScript.is_back(event):
		return
	get_viewport().set_input_as_handled()
	events.main_menu_requested.emit(0)


func _on_started() -> void:
	_loading = true
	_load_part = 0.0
	_settle_part = 0.0
	if not visible:
		_filled = 0.0
	# A new load: the last world's looks no longer hold it.
	_settling = false
	_want_changed()


func _on_progressed(done: int, total: int) -> void:
	_load_part = maxf(_load_part, clampf(float(done) / float(maxi(total, 1)), 0.0, 1.0))


func _on_finished() -> void:
	_loading = false
	_load_part = 1.0
	_want_changed()


func _on_coming_in_changed(coming: bool, share: float) -> void:
	if coming and not _coming_in:
		_load_part = 0.0
		_settle_part = 0.0
		if not visible:
			_filled = 0.0
	_coming_in = coming
	_load_part = maxf(_load_part, share) if coming else 1.0
	_want_changed()


## The link to the host is lost: what was told of a waiting world may never have come there, and this machine's own copy
## of the run waits too. Told again, for the copy: else this screen stood over the one that says so, for good.
func _on_online_changed(phase: StringName, _code: String, _reason: StringName, _facts: Dictionary) -> void:
	if phase == EventsScript.ONLINE_RETURNING or phase == EventsScript.ONLINE_WAY_LOST:
		_told_shown = false


## The departure's darkening `dark` (`departure_dark.gd`) leads it in: it comes down for a departure
## once that is black, and holds it black while it shows. Panels wire them; tests too.
func follow(dark: Node) -> void:
	dark.connect(&"black_changed", _on_black)
	visibility_changed.connect(func() -> void: dark.call(&"hold", visible))


func _on_departure_changed(departing: bool) -> void:
	if _departing and not departing:
		# Its world stands.
		_load_part = 1.0
	_departing = departing
	if departing and not visible:
		# A departure's world is still to be made: the bar starts empty when it comes in.
		_load_part = 0.0
		_settle_part = 0.0
		_filled = 0.0
	_want_changed()


## A new world's first looks are drawn (true) or done (false): held for them only while it is shown.
func _on_settling_changed(settling: bool) -> void:
	_view_settling = settling
	_settling = settling and (visible or _world_waiting)
	if settling:
		# A world begun: the load's part is done, but for a departure's world, whose pieces are only now laid.
		if not _departing:
			_load_part = 1.0
		_settle_part = 0.0
	else:
		_settle_part = 1.0
	_want_changed()


## `done` of the `total` looks that held the new world are drawn: the bar's last part.
func _on_settle_progressed(done: int, total: int) -> void:
	if total > 0:
		_settle_part = maxf(_settle_part, clampf(float(done) / float(total), 0.0, 1.0))


## The run's world waits for this machine's screen (true) or goes (false).
func _on_world_waiting_changed(waiting: bool) -> void:
	if waiting and not _world_waiting:
		# A new wait (told again after a snapshot, it is the same one: told drawn once).
		_told_shown = false
		_load_part = 1.0
		if not visible:
			_filled = LOAD_SHARE
	_world_waiting = waiting
	_want_changed()


func _on_black(black: bool) -> void:
	_black = black
	_want_changed()


## True while a load wants the screen, or a departure's next world is built behind the black (it may
## still be on its way down or up).
func is_up() -> bool:
	return _loading or _coming_in or (_departing and _black) or _settling or _world_waiting or (visible and stays.is_valid() and bool(stays.call()))


## True while it moves over the black alone (a departure's, no load).
func _over_black() -> bool:
	return _black and not _loading and not _coming_in


## One frame of `delta` seconds of the screen's way down or up: as many steps as it holds, at least
## one (the screen calls it every frame while moving; tests call it by hand).
func advance(delta: float = STEP_SECONDS) -> void:
	_draw_bar(delta)
	_quiet_left = 0.0 if _coming_in else maxf(_quiet_left - delta, 0.0)
	if _quiet_left <= 0.0:
		_words.modulate.a = move_toward(_words.modulate.a, 1.0, BAR_FADE * delta)
	var steps: int = maxi(1, roundi(delta / STEP_SECONDS)) * (OVER_BLACK if _over_black() else 1)
	_frame = clampi(_frame + (steps if is_up() else -steps), 0, COVER_FRAMES)
	_place()
	if _world_waiting and not _told_shown and not _view_settling and not _loading and is_down() and (not may_show.is_valid() or bool(may_show.call())):
		_tell_shown()
	if _frame == 0 and not is_up():
		visible = false
		_bar.visible = false
		_bar.modulate.a = 0.0
		_leave.modulate.a = 0.0
		set_process(false)


## True once it covers everything.
func is_down() -> bool:
	return _frame == COVER_FRAMES


## How far the work is (0 to 1): what the bar fills toward, for tests.
func progress() -> float:
	return LOAD_SHARE * _load_part + (1.0 - LOAD_SHARE) * _settle_part


## How far the bar is drawn (0 to 1), for tests.
func filled() -> float:
	return _filled


## True while the bar is wanted: a load, or a new world being made or its looks drawn behind it (a
## departure whose world is not begun has nothing to count yet).
func bar_wanted() -> bool:
	return _loading or _coming_in or _settling or _world_waiting or (_bar.visible and visible and _load_part > 0.0)


func _want_changed() -> void:
	var wanted: bool = bar_wanted()
	if wanted and not _bar.visible:
		_bar.visible = true
		# With the screen coming, the bar comes with it; over a screen already shown it fades in.
		_bar.modulate.a = 0.0 if visible else 1.0
	if is_up():
		if not visible:
			_quiet_left = QUIET_TIME if is_quiet.is_valid() and bool(is_quiet.call()) else 0.0
			_words.modulate.a = 0.0 if _quiet_left > 0.0 else 1.0
		visible = true
	_place()
	set_process(visible)


## The bar drawn `delta` seconds on: easing toward how far the work is, and fading in.
func _draw_bar(delta: float) -> void:
	_filled = move_toward(_filled, maxf(_filled, progress()), FILL_SPEED * delta)
	_bar.value = _filled
	_leave.modulate.a = move_toward(_leave.modulate.a, 1.0 if _coming_in else 0.0, BAR_FADE * delta)
	if _bar.visible:
		_bar.modulate.a = move_toward(_bar.modulate.a, 1.0, BAR_FADE * delta)


## This machine has drawn the waiting world: `world_shown_requested` for each seat it plays.
func _tell_shown() -> void:
	_told_shown = true
	if events == null:
		return
	var mask: int = int(seats_here.call()) if seats_here.is_valid() else 0
	for seat in 4:
		if mask & (1 << seat) != 0:
			events.world_shown_requested.emit(seat)


func _frames_screen_seats() -> int:
	var frames: Node = get_node_or_null(^"/root/Frames") if is_inside_tree() else null
	return int(frames.call(&"screen_seats")) if frames != null and frames.has_method(&"screen_seats") else 0


## Where it stands for `_frame`: eased, by whole pixels, from just above the screen to over it.
func _place() -> void:
	# In layout pixels: the HUD is laid out at 640 x 360 and drawn at the picture's scale (PictureGrid).
	var height: float = PictureGrid.layout_of(get_viewport()).y if is_inside_tree() else size.y
	var down: float = smoothstep(0.0, 1.0, float(_frame) / float(COVER_FRAMES))
	position.y = roundf(-height * (1.0 - down))
