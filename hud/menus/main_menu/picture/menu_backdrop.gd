extends Control
## What the main menu stands on: its picture over the whole window, whatever the window's shape
## (hud/menus/main_menu/README.md). First a still of it, small and there with the menu's first frame;
## the living picture (`menu_picture.gd`) is loaded behind it and the still fades into it. While it is
## in the tree the window service fills the window (`Display.fill_window`), so no bars are left.
##
##     backdrop.look_at_control(button)    # the eyes go to it for a moment
##     backdrop.drop()                     # they fall and it goes dark, then `dropped`
##     backdrop.hurry()                    # a second press: the rest of the drop at once
##
## Where there is no living picture (nobody watches: a headless run; or it is still loading) `drop`
## sends `dropped` at once. Its parent is laid out in layout pixels (`PictureGrid.fit_control`); this
## undoes that scale and works in the picture's own. Drawing only.

signal dropped()

const STILL: Texture2D = preload("res://art/menu/still.png")
## The part of the picture the still shows, and what a 16:9 window shows (`menu_picture.gd`, which is not
## named here so that the menu opens without waiting for it; test_main_menu_picture.gd holds them together).
const STILL_AT: Rect2 = Rect2(-200.0, -120.0, 1680.0, 960.0)
const FRAME: Vector2 = Vector2(1280.0, 720.0)
## The dark past the still's edges, in a window wider or taller than it, until the living picture is there.
const DARK: Color = Color(0.0353, 0.0275, 0.0706, 1.0)
## Seconds the still takes to fade into the living picture.
const FADE: float = 0.35

## Whether the living picture is loaded (tests set it before adding the menu).
var live_wanted: bool = DisplayServer.get_name() != "headless"
## Whether the spell's light may flicker (the "Flashes" setting).
var flashes: bool = true
## The window service (`Display`), or null: the window is left as it is.
var display: Node = null

var _still: TextureRect = TextureRect.new()
var _live: Node2D = null
var _loading: bool = false
var _falling: bool = false
var _fallen: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.texture = STILL
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_still)
	place()
	if live_wanted:
		# Asked for once the still has been drawn: the first picture waits for nothing.
		get_tree().process_frame.connect(_load, CONNECT_ONE_SHOT)
	else:
		set_process(false)


func _enter_tree() -> void:
	fill_window(true)


func _exit_tree() -> void:
	fill_window(false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)


## Laid out over the window again (its size has changed), in the picture's own pixels.
func place() -> void:
	var picture: Vector2 = PictureGrid.picture_of(get_viewport())
	scale = Vector2.ONE / float(PictureGrid.scale_of(picture))
	position = Vector2.ZERO
	size = picture
	var corner: Vector2 = frame_corner(picture)
	_still.position = corner + STILL_AT.position
	_still.size = STILL_AT.size
	if _live != null:
		_live.position = corner
		_live.call(&"cover", Rect2(-corner, picture))
	queue_redraw()


## Where the top left of what a 16:9 window shows is, in a window that shows `picture` px: in its middle.
static func frame_corner(picture: Vector2) -> Vector2:
	return ((picture - FRAME) * 0.5).floor()


## Every eye goes to `control` for a moment.
func look_at_control(control: Control) -> void:
	if _live != null:
		_live.call(&"look_at_point", _live.get_global_transform().affine_inverse() * control.get_global_rect().get_center())


## The four fall past us and it goes dark; then `dropped`. At once where nothing moves yet.
func drop() -> void:
	if _falling or _fallen:
		return
	if _live == null:
		dropped.emit()
		return
	_falling = true
	_live.call(&"drop")


## True from `drop` until it is dark: presses after that are the game's again (a second pad joining while
## the hub loads).
func is_falling() -> bool:
	return _falling


## The rest of the drop at once: a second press never waits.
func hurry() -> void:
	if _falling:
		_live.call(&"hurry")


## The living picture, or null while it loads.
func live() -> Node2D:
	return _live


## Fills the window with the picture (`on`), or gives the game its own 16:9 picture back.
func fill_window(on: bool) -> void:
	if display != null:
		display.call(&"fill_window", on)


func _on_live_dropped() -> void:
	_falling = false
	_fallen = true
	dropped.emit()


## Loads the living picture on a thread. A menu closed before it is there leaves the load uncollected, which
## does no harm: waiting for it would hold up the hub, and the engine keeps what was loaded under its path,
## one copy however often that happens, which the next menu's request takes up at once.
func _load() -> void:
	_loading = ResourceLoader.load_threaded_request("res://hud/menus/main_menu/picture/menu_picture.gd") == OK
	if not _loading:
		push_warning("Main menu: its picture could not be loaded; the still stays.")
		set_process(false)


func _process(delta: float) -> void:
	if _live == null:
		if _loading:
			_take_loaded()
		return
	_still.modulate.a = move_toward(_still.modulate.a, 0.0, minf(delta, 0.05) / FADE)
	if _still.modulate.a <= 0.0:
		_still.visible = false
		set_process(false)


func _take_loaded() -> void:
	match ResourceLoader.load_threaded_get_status("res://hud/menus/main_menu/picture/menu_picture.gd"):
		ResourceLoader.THREAD_LOAD_LOADED:
			var script: GDScript = ResourceLoader.load_threaded_get("res://hud/menus/main_menu/picture/menu_picture.gd") as GDScript
			_live = script.new() as Node2D
			_live.connect(&"dropped", _on_live_dropped)
			add_child(_live)
			move_child(_live, 0)
			_live.call(&"set_calm", not flashes)
			place()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("Main menu: its picture could not be loaded; the still stays.")
			set_process(false)
