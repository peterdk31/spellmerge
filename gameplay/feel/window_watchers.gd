extends RefCounted
## The wizard's shadow in each lit window of the castle gardens he stands in (`window_watcher.gd`;
## docs/milestones/castle-gardens.md, "He is watching"): as a layout is laid, one is stood in every window's picture
## of the group WINDOW (`Lying`'s, where the art was moved to in a mirrored room), over the floor and under the
## shades, the cover, the marks and every body. It is the layout's own child, so it goes with its room. View only.
##
## **Bosses** (docs/milestones/castle-gardens.md): it hears which bodies have a bar (`boss_shown`, `bar_shown`, to
## `boss_hidden`; a boss's pieces have one each) and tells each of him whether one fights in his own room, or lies in
## wait there as it is drawn (`BodyView.ambush_stage`). To a window he only comes to for a fight he sets off as the boss
## wakes (`EntranceLook.is_entering`), for no event tells that and once it stands it may lie down at once.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

## The group of the window pictures he stands in (content/rooms/README.md, "The castle gardens").
const WINDOW: StringName = &"wizards_window"
## The group, besides, of a window he only comes to as a boss's fight starts.
const COMES: StringName = &"wizard_comes"
## The stages of an ambush in which the body lies flat, or falls to: while it does he is gone.
const HIDING: Array[Ambush.Stage] = [Ambush.Stage.DOWN, Ambush.Stage.LIES, Ambush.Stage.SPRUNG]
## The floor's own depth, after it: over the bake, under all that is drawn on the floor.
const Z: int = RoomBase.FLOOR_Z

## How far from its middle a window may reach (px).
const REACH: float = 130.0

var _watchers: Array[WatcherScript] = []
## How big each one's room is, from its layout's place (`PieceShape.extent_of`), beside `_watchers`.
var _rooms: PackedVector2Array = PackedVector2Array()
## The bodies with a bar now (actor ids).
var _bosses: PackedInt32Array = PackedInt32Array()
## Scratch: the bodies of a step.
var _ids: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	ShaderWarmupScript.want(WatcherScript.SHADER, ShaderWarmupScript.RECT)


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)
		ViewLater.hear(events.boss_shown, _on_boss_shown)
		ViewLater.hear(events.bar_shown, _on_bar_shown)
		ViewLater.hear(events.boss_hidden, _on_boss_hidden)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root as Node2D)


func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	_follow(actor)


func _on_bar_shown(actor: int, _bar_name: String, _marks: PackedFloat32Array) -> void:
	_follow(actor)


func _follow(actor: int) -> void:
	if not _bosses.has(actor):
		_bosses.append(actor)


func _on_boss_hidden(actor: int) -> void:
	var at: int = _bosses.find(actor)
	if at >= 0:
		_bosses.remove_at(at)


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
		if window.is_in_group(COMES):
			watcher.comes_to_fights()
		layout.add_child(watcher)
		_watchers.append(watcher)
		_rooms.append(PieceShape.extent_of(layout))
		stood += 1
	return stood


## A frame `delta` long: he moves in each window near `picture` (the world shown), and is as he was elsewhere.
## `bodies`: where the bosses' bodies are found (null: no fight is seen).
func step(delta: float, picture: Rect2, bodies: ActorsView = null) -> void:
	for i in range(_watchers.size() - 1, -1, -1):
		if not is_instance_valid(_watchers[i]):
			_watchers.remove_at(i)
			_rooms.remove_at(i)
			continue
		var watcher: WatcherScript = _watchers[i]
		if watcher.is_visible_in_tree() and picture.intersects(Rect2(watcher.global_position, Vector2.ZERO).grow(REACH)):
			var room := Rect2(_place_of(watcher), _rooms[i])
			var fight: WatcherScript.Fight = _fight_in(room, bodies)
			# (Asked on till the boss stands and is shown, so he keeps coming to a fight.)
			if fight == WatcherScript.Fight.NONE and (watcher.awaits_fight() or watcher.fight == WatcherScript.Fight.ON) and _wakes_in(room, bodies):
				fight = WatcherScript.Fight.ON
			watcher.heed(fight)
			watcher.step(delta)
			watcher.show_pose()


## Where the room of `watcher` lies: its layout's place.
static func _place_of(watcher: WatcherScript) -> Vector2:
	return (watcher.get_parent() as Node2D).global_position


## What the bosses drawn in `room` do: one that lies hidden goes before one that fights.
func _fight_in(room: Rect2, bodies: ActorsView) -> WatcherScript.Fight:
	var found: WatcherScript.Fight = WatcherScript.Fight.NONE
	if bodies == null:
		return found
	for id in _bosses:
		var body := bodies.node_of(id) as Actor
		if body == null or not room.has_point(BodyView.drawn_of(body)):
			continue
		if HIDING.has(body.seen.ambush_stage()):
			return WatcherScript.Fight.HIDDEN
		found = WatcherScript.Fight.ON
	return found


## Whether a boss is on its way in in `room`: awake, and not standing yet.
func _wakes_in(room: Rect2, bodies: ActorsView) -> bool:
	if bodies == null:
		return false
	for n in bodies.open_ids(_ids):
		if bodies.body_flags[_ids[n]] & ActorsScript.FLAG_SPAWNING == 0:
			continue
		var body := bodies.node_of(_ids[n]) as Actor
		if body != null and EntranceLook.is_entering(body) and body.seen.spawn_share() > 0.0 and room.has_point(BodyView.drawn_of(body)):
			return true
	return false


## Every one stood and not yet gone (a test's, a film's).
func standing() -> Array[WatcherScript]:
	var found: Array[WatcherScript] = []
	for i in _watchers.size():
		if is_instance_valid(_watchers[i]):
			found.append(_watchers[i])
	return found
