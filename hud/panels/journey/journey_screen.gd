class_name JourneyScreen
extends Control
## The way to a chamber run's next place, seen (docs/milestones/journey-map.md): the whole run as one picture, the party's
## own staffs hopping along its road. It shows as a run begins, between two places, and for a moment as a saved run goes
## on. View only: which style draws it is `JourneyStyles`' turn, how the party goes is `JourneyWalk`'s.
##
## A curtain in the loading screen's colour comes down before it and after it. **As a run begins** the picture stands in
## the loading screen's place: the world is made and drawn behind it, and only once the walk is done and the curtain is
## down does it let that world go (`let_go`, the loading screen's `may_show`). **Between two places** the game stands
## (Flow's `JourneyHold`) until a machine says it has shown the walk (`journey_walked_requested`, for its seats).
## Nobody waits for another: any player's A hurries it, a second one ends it.

## It takes the screen: whatever else is open over the game closes.
signal opened()

const EventsScript := preload("res://core/events/events.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## HIDDEN; the curtain on its way DOWN before the picture (its pictures still loading, maybe); the picture SHOWN; the
## curtain on its way down again (LEAVING); DARK until the next place can be seen; the curtain on its way UP from it.
enum Phase { HIDDEN, DOWN, SHOWN, LEAVING, DARK, UP }

## Seconds the curtain takes, and the longest wait for the pictures and in the dark before it gives up.
const CURTAIN_TIME: float = 0.35
const PATIENCE: float = 6.0
## A frame longer than this moves the picture no further, so that a hitch skips nothing of the walk.
const LONGEST_FRAME: float = 0.05
const SEATS: int = 4

## The seats that play, whether the loading screen shows, and whether the pause menu holds it still.
var party: Callable = func() -> Array[int]: return []
var loading_is_up: Callable = func() -> bool: return false
var is_held: Callable = func() -> bool: return false
## The seats this machine's screen speaks for, a bit each (the frames service's; a test's own).
var seats_here: Callable = Callable()
## This machine's settings, where the styles' turn is kept.
var settings: SettingsFile = null
## False where nobody looks (tests, bots): it never shows and holds nothing.
var enabled: bool = true

var events: EventsScript = null
var phase: Phase = Phase.HIDDEN
var view: JourneyView = null
var walk: JourneyWalk = null
var style: JourneyStyle = null
## The style of this run (&"": no run's yet).
var style_id: StringName = &""

## The chamber run that comes next (&"": none, or a run without a journey), and whether it is a new one.
var _coming_run: StringName = &""
var _is_new_run: bool = true

var _pictures: JourneyPictures = JourneyPictures.new()
var _frame: Control = Control.new()
var _curtain: ColorRect = ColorRect.new()
var _from: int = 0
var _to: int = 0
## The place as Flow numbers it, and what the screen was opened for.
var _place: int = 0
var _is_start: bool = false
var _is_preview: bool = false
## Whether a run held its pictures as the developer menu asked: they stay then.
var _was_in_run: bool = false
var _staffs: Array[JourneyView.Staff] = []
## By seat, the staff each was last told to hold (its content id).
var _held: Array[StringName] = [&"", &"", &"", &""]
var _presses: int = 0
var _waited: float = 0.0
## Whether the new world's looks are still being drawn, and whether the game went on by another machine's word.
var _settling: bool = false
## As a run begins: whether the loading screen has asked to let its world go.
var _world_is_ready: bool = false
## Whether a run's world waits for its screens.
var _world_waits: bool = false
var _closed: bool = false
## Whether this machine is on its way into another's run, and whether a journey it does not show is open there.
var _coming_in: bool = false
var _unseen: bool = false
## Whether it goes for another screen's sake (`put_away`), whatever the game does.
var _is_put_away: bool = false


func _init() -> void:
	name = "Journey"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.name = "Picture"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_contents = true
	_frame.size = JourneyRoad.SIZE
	add_child(_frame)
	_curtain.name = "Curtain"
	_curtain.color = LoadingScript.BACKING
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_curtain)
	var tries := JourneyTry.new()
	tries.name = "Try"
	tries.screen = self
	add_child(tries)


func bind(bus: EventsScript, registry: RegistryScript) -> void:
	events = bus
	_pictures.registry = registry
	JourneyStyles.warm()
	if not seats_here.is_valid():
		seats_here = _screen_seats
	if events == null:
		return
	ViewLater.hear(events.run_foreseen, func(run_id: StringName, _players: int) -> void: _on_foreseen(run_id, true))
	ViewLater.hear(events.saved_run_foreseen, _on_foreseen.bind(false))
	ViewLater.hear(events.journey_opened, _on_opened)
	ViewLater.hear(events.journey_closed, _on_closed)
	ViewLater.hear(events.world_waiting_changed, _on_world_waiting_changed)
	ViewLater.hear(events.online_coming_in_changed, _on_coming_in_changed)
	ViewLater.hear(events.view_settling_changed, _on_settling_changed)
	ViewLater.hear(events.run_ended, func(_won: bool) -> void: clear())


func is_showing() -> bool:
	return phase != Phase.HIDDEN


## The loading screen's question, asked each frame once the world behind it is drawn: may it go? Not while a run's first
## steps are still being walked over it.
func let_go() -> bool:
	_world_is_ready = true
	return not _is_start or phase in [Phase.HIDDEN, Phase.DARK, Phase.UP]


## Whether a run begins whose journey is to be the first thing seen: the loading screen says nothing before it.
func is_due() -> bool:
	return enabled and (_coming_run != &"" or (_is_start and phase == Phase.DOWN))


## The pictures of the run that comes next, asked for while the party is still about in the hub or on the start screen, so
## that they are there as it begins. None come: none are kept. In a run they are that run's.
func prepare() -> void:
	if style_id != &"":
		return
	if not is_due():
		_pictures.let_go()
		return
	var next: JourneyStyle = JourneyStyles.made(JourneyStyles.coming(settings, _is_new_run))
	_pictures.want(next.pictures())
	next.free()


## Somebody pressed A: on with it.
func press() -> void:
	if phase != Phase.SHOWN:
		return
	_presses += 1
	walk.hurry()


## Off the screen by its curtain, for what is to be seen now though the game stands (a link lost). Between two places it
## counts as walked, so the game is not left standing in it.
func put_away() -> void:
	if phase in [Phase.HIDDEN, Phase.UP]:
		return
	_is_put_away = true
	if phase in [Phase.DOWN, Phase.SHOWN]:
		_leave()


## Everything away, at once.
func clear() -> void:
	_hide()
	_coming_run = &""
	style_id = &""
	prepare()


## The developer menu's: the way from stretch `from` to stretch `to` with `count` staffs, whatever is played.
func preview(from: int, to: int, count: int) -> void:
	if is_showing():
		return
	_was_in_run = style_id != &""
	_take_style(false)
	_is_preview = true
	var seats: Array[int] = []
	for seat in count:
		seats.append(seat)
	_staffs = _figures(seats)
	_open(from, to)


## `delta` seconds on (the panels', every frame, the tree paused or not).
func step(delta: float) -> void:
	_pictures.step()
	_step_phase(delta)
	TreeLater.picture = _picture()


func _step_phase(delta: float) -> void:
	if phase == Phase.HIDDEN or bool(is_held.call()):
		return
	var gone: float = minf(delta, LONGEST_FRAME)
	match phase:
		Phase.DOWN:
			_waited += delta
			if _closed:
				# The game goes on before anything was seen.
				phase = Phase.UP
			elif _draw_curtain(gone) and _pictures.is_ready():
				_begin()
			elif _pictures.has_failed() or _waited > PATIENCE:
				push_warning("Journey: its pictures did not come.")
				_leave()
		Phase.SHOWN:
			_draw_curtain(-gone)
			walk.step(gone)
			_show(gone)
			if _closed or ((walk.is_done() or _presses > 1) and _next_is_ready()):
				_leave()
		Phase.LEAVING:
			if walk != null:
				walk.step(gone)
				_show(gone)
			if _draw_curtain(gone):
				_go_dark()
		Phase.DARK:
			_waited += delta
			# (Down already, but over the loading screen of a machine just come in: it draws down there first.)
			if _draw_curtain(gone) and _next_shows() or _waited > PATIENCE:
				phase = Phase.UP
		Phase.UP:
			if _draw_curtain(-gone):
				_hide()


## What moves on the screen as a run begins, so that the world made behind it gives way (`TreeLater.picture`).
func _picture() -> TreeLater.Picture:
	if not _is_start or bool(is_held.call()):
		return TreeLater.Picture.STANDS
	if phase == Phase.DOWN and _curtain.color.a < 1.0:
		return TreeLater.Picture.MOVES
	return walk.picture() if phase == Phase.SHOWN else TreeLater.Picture.STANDS


## The curtain `delta` seconds further down (below 0: up). True once it is there.
func _draw_curtain(delta: float) -> bool:
	var drawn: float = clampf(_curtain.color.a + delta / CURTAIN_TIME, 0.0, 1.0)
	_curtain.color.a = drawn
	return drawn == (1.0 if delta >= 0.0 else 0.0)


func _on_foreseen(run_id: StringName, fresh: bool) -> void:
	var registry: RegistryScript = _pictures.registry
	var run := registry.get_resource(&"runs", run_id) as RunDefinition if registry != null and run_id != &"" else null
	_coming_run = run_id if run != null and run.is_chambers() else &""
	_is_new_run = fresh
	prepare()


func _on_opened(places: Array[StringName], from: int, to: int, fresh: bool, staffs: Array[StringName]) -> void:
	_coming_run = &""
	if _coming_in:
		# The others' way, begun before this machine was there, or only caught up on: the loading screen stays over it.
		_unseen = from >= 0 and from != to
		return
	if is_showing() and not _is_preview:
		# Told again after a snapshot.
		return
	_hide()
	_is_start = from < 0 or from == to
	_place = to
	var road: JourneyRoad = JourneyRoad.shared()
	var stretch: int = road.find(places[to]) if to >= 0 and to < places.size() else JourneyRoad.NONE
	if not enabled or stretch == JourneyRoad.NONE:
		# A place the picture does not know, or nobody to look: the game goes on.
		if not _is_start:
			_tell_walked()
		_is_start = false
		return
	_take_style(from < 0)
	for seat in mini(SEATS, staffs.size()):
		if staffs[seat] != &"":
			_held[seat] = staffs[seat]
	_staffs = _figures(party.call())
	var left: int = JourneyRoad.HUB if from < 0 else road.find(places[from])
	# (Told late, it only shows where the party stands.)
	_open(left if fresh and left != JourneyRoad.NONE else stretch, stretch)


func _take_style(fresh: bool) -> void:
	style_id = JourneyStyles.turn(settings, fresh)
	style = JourneyStyles.made(style_id)
	_pictures.want(style.pictures())


func _open(from: int, to: int) -> void:
	_from = from
	_to = to
	_presses = 0
	_waited = 0.0
	_closed = false
	_world_is_ready = false
	_curtain.color = Color(LoadingScript.BACKING, 0.0)
	_frame.visible = false
	visible = true
	phase = Phase.DOWN
	opened.emit()


## The curtain is down and the pictures are here: the picture is set up behind it.
func _begin() -> void:
	view = JourneyView.new()
	view.road = JourneyRoad.shared()
	view.staffs = _staffs
	walk = JourneyWalk.new(view, _from, _to)
	walk.stepped.connect(func(_index: int) -> void: _sound(JourneyStyle.STEP))
	walk.bumped.connect(func() -> void: _sound(JourneyStyle.BUMP))
	walk.woke.connect(func() -> void: _sound(JourneyStyle.WAKES))
	style.held = _pictures.held
	style.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.add_child(style)
	style.begin(view)
	# The picture is drawn in its own pixels, whatever the HUD's are.
	_frame.scale = Vector2.ONE * PictureGrid.layout_of(get_viewport() if is_inside_tree() else null).x / JourneyRoad.SIZE.x
	_frame.visible = true
	_show(0.0)
	phase = Phase.SHOWN
	_sound(JourneyStyle.OPENS)


func _show(delta: float) -> void:
	style.show_view(view, delta)
	style.transform = view.framing()


func _leave() -> void:
	phase = Phase.LEAVING


## The curtain is down over the picture: it is put away, and the game may go on.
func _go_dark() -> void:
	_drop_picture()
	_waited = 0.0
	phase = Phase.DARK
	if not _is_start and not _is_preview and not _closed:
		_tell_walked()


## Whether what is behind is ready to be seen. As a run begins the loading screen knows (`let_go`), so the picture lives
## on for as long as the world takes to be made.
func _next_is_ready() -> bool:
	if _is_start:
		return _world_is_ready or not bool(loading_is_up.call())
	return _is_preview or not _settling


func _next_shows() -> bool:
	if _is_preview:
		return true
	return not bool(loading_is_up.call()) if _is_start else _closed or _is_put_away


func _hide() -> void:
	_drop_picture()
	phase = Phase.HIDDEN
	visible = false
	_is_start = false
	_is_put_away = false
	if _is_preview and not _was_in_run:
		style_id = &""
		prepare()
	_is_preview = false


func _exit_tree() -> void:
	_drop_picture()
	TreeLater.picture = TreeLater.Picture.STANDS


func _drop_picture() -> void:
	_frame.visible = false
	walk = null
	view = null
	if style != null:
		if style.is_inside_tree():
			style.queue_free()
		else:
			style.free()
		style = null


func _on_closed() -> void:
	_closed = true
	_unseen = false


## On the way into another's run the loading screen has the screen, and nothing of a journey shows. In while the others
## still walk: it is dark until they are done, and says nothing, so it comes in after them and holds nobody.
func _on_coming_in_changed(coming: bool, _share: float) -> void:
	if coming == _coming_in:
		return
	_coming_in = coming
	if coming:
		_hide()
	elif _unseen:
		_unseen = false
		_closed = false
		_waited = 0.0
		_curtain.color = Color(LoadingScript.BACKING, 0.0)
		_frame.visible = false
		visible = true
		phase = Phase.DARK
		opened.emit()


## Whether the loading screen is to stay where it is: the curtain is still drawing down over it, as a machine comes in
## while the others walk.
func is_covering() -> bool:
	return phase == Phase.DARK and _curtain.color.a < 1.0


## A run's world let go while its first steps are still shown: by another machine that was done sooner.
func _on_world_waiting_changed(waiting: bool) -> void:
	if _world_waits and not waiting and _is_start:
		_closed = true
	_world_waits = waiting


func _on_settling_changed(settling: bool) -> void:
	_settling = settling


## This machine has shown the way: said for each seat it plays.
func _tell_walked() -> void:
	if events == null:
		return
	var mask: int = int(seats_here.call()) if seats_here.is_valid() else 0
	for seat in SEATS:
		if mask & (1 << seat) != 0:
			events.journey_walked_requested.emit(seat, _place)


func _sound(moment: StringName) -> void:
	var id: StringName = style.sound_of(moment) if style != null else &""
	if events != null and id != &"":
		events.ui_sound_requested.emit(id)


## Those of `seats`, each with the staff it holds as far as the screen was told (a plain one else).
func _figures(seats: Array[int]) -> Array[JourneyView.Staff]:
	var out: Array[JourneyView.Staff] = []
	for seat: int in seats:
		var staff := JourneyView.Staff.new()
		staff.seat = seat
		if _held[seat] != &"" and _pictures.registry != null:
			staff.base = _pictures.registry.get_resource(&"wizard", _held[seat]) as StaffBase
		out.append(staff)
	return out


func _screen_seats() -> int:
	var frames: Node = get_node_or_null(^"/root/Frames") if is_inside_tree() else null
	return int(frames.call(&"screen_seats")) if frames != null and frames.has_method(&"screen_seats") else 0
