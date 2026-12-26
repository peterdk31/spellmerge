extends RefCounted
## The wizard's shadow in each lit window of the castle gardens he stands in (`window_watcher.gd`;
## docs/milestones/castle-gardens.md, "He is watching"): as a layout is laid, one is stood in every window's picture
## of the group WINDOW (`Lying`'s, where the art was moved to in a mirrored room), over the floor and under the
## shades, the cover, the marks and every body. It is the layout's own child, so it goes with its room. View only.

const EventsScript := preload("res://core/events/events.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

## The group of the window pictures he stands in (content/rooms/README.md, "The castle gardens").
const WINDOW: StringName = &"wizards_window"
## The floor's own depth, after it: over the bake, under all that is drawn on the floor.
const Z: int = RoomBase.FLOOR_Z

## How far from its middle a window may reach (px).
const REACH: float = 130.0

var _watchers: Array[WatcherScript] = []


func _init() -> void:
	ShaderWarmupScript.want(WatcherScript.SHADER, ShaderWarmupScript.RECT)


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root as Node2D)


## Stands him in the windows of `layout` that are his; how many. None on a layout that has him already.
func lay(layout: Node2D) -> int:
	var lying: Node = layout.get_node_or_null(^"Lying") if layout != null else null
	if lying == null or layout.has_node(^"Watcher"):
		return 0
	var stood: int = 0
	for child: Node in lying.get_children():
		var window := child as Sprite2D
		if window == null or window.texture == null or not window.is_in_group(WINDOW):
			continue
		var watcher: WatcherScript = WatcherScript.new()
		watcher.name = "Watcher" if stood == 0 else "Watcher%d" % (stood + 1)
		watcher.z_index = Z
		watcher.stand_in(window)
		layout.add_child(watcher)
		_watchers.append(watcher)
		stood += 1
	return stood


## A frame `delta` long: he moves in each window near `picture` (the world shown), and is as he was elsewhere.
func step(delta: float, picture: Rect2) -> void:
	for i in range(_watchers.size() - 1, -1, -1):
		if not is_instance_valid(_watchers[i]):
			_watchers.remove_at(i)
			continue
		var watcher: WatcherScript = _watchers[i]
		if watcher.is_visible_in_tree() and picture.intersects(Rect2(watcher.global_position, Vector2.ZERO).grow(REACH)):
			watcher.step(delta)
			watcher.show_pose()


## Every one stood and not yet gone (a test's, a film's).
func standing() -> Array[WatcherScript]:
	var found: Array[WatcherScript] = []
	for i in _watchers.size():
		if is_instance_valid(_watchers[i]):
			found.append(_watchers[i])
	return found
