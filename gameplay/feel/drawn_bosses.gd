extends RefCounted
## Where the bodies with a bar (`boss_shown`, `bar_shown`, to `boss_hidden`) are drawn on this machine's
## screen, told to the HUD as they move (`boss_drawn`): a bar one stands behind goes see-through. Feel steps
## it once its views are placed. View only; it does nothing while none shows, and allocates nothing a frame.

const EventsScript := preload("res://core/events/events.gd")
## A box is told again once an edge of it moved this far (a share of the screen).
const MOVED: float = 0.002

var events: EventsScript = null

var _ids: PackedInt32Array = PackedInt32Array()
## The box last told of each.
var _told: Array[Rect2] = []


func bind(bus: EventsScript) -> void:
	events = bus
	ViewLater.hear(bus.boss_shown, _on_boss_shown)
	ViewLater.hear(bus.bar_shown, _on_bar_shown)
	ViewLater.hear(bus.boss_hidden, _on_boss_hidden)


## How many bodies it follows (for tests).
func count() -> int:
	return _ids.size()


func step(table: ActorsView, views: ScreenViews) -> void:
	for n in _ids.size():
		var body: Actor = table.node_of(_ids[n]) as Actor if table != null else null
		var box: Rect2 = _on_screen(body, views)
		var was: Rect2 = _told[n]
		if absf(box.position.x - was.position.x) + absf(box.position.y - was.position.y) < MOVED and absf(box.end.x - was.end.x) + absf(box.end.y - was.end.y) < MOVED:
			continue
		_told[n] = box
		events.boss_drawn.emit(_ids[n], box)


## The box `body` is drawn in as shares of the screen (empty: in no view). Split views may each show it: the
## one nearest the middle of the screen's top edge, where the bars hang, is told.
static func _on_screen(body: Actor, views: ScreenViews) -> Rect2:
	var found := Rect2()
	if body == null or views.count == 0 or not body.is_visible_in_tree():
		return found
	var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
	if sprite == null:
		return found
	var world: Rect2 = BodyPart.drawn_box(sprite, sprite.global_transform)
	for i in body.get_child_count():
		var look := body.get_child(i) as ActorLook
		var more: Rect2 = look.drawn_box() if look != null else Rect2()
		if more.has_area():
			world = world.merge(more) if world.has_area() else more
	if not world.has_area():
		return found
	var bars := Vector2(views.screen.x * 0.5, 0.0)
	var least: float = INF
	for view in views.count:
		var shown: Rect2 = (views.to_screen[view] * world).intersection(_cell_box(views, view))
		if not shown.has_area():
			continue
		var nearest: Vector2 = bars.clamp(shown.position, shown.end)
		# Past a slanted divider the other view is drawn, not this one's body.
		if nearest.distance_squared_to(bars) < least and views.cell_holds(view, nearest, 1.0):
			least = nearest.distance_squared_to(bars)
			found = shown
	return Rect2(found.position / views.screen, found.size / views.screen)


static func _cell_box(views: ScreenViews, view: int) -> Rect2:
	if views.corners(view) == 0:
		return Rect2()
	var box := Rect2(views.corner(view, 0), Vector2.ZERO)
	for at in range(1, views.corners(view)):
		box = box.expand(views.corner(view, at))
	return box


func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	_follow(actor)


func _on_bar_shown(actor: int, _bar_name: String, _marks: PackedFloat32Array) -> void:
	_follow(actor)


func _follow(actor: int) -> void:
	if not _ids.has(actor):
		_ids.append(actor)
		_told.append(Rect2())


func _on_boss_hidden(actor: int) -> void:
	var at: int = _ids.find(actor)
	if at >= 0:
		_ids.remove_at(at)
		_told.remove_at(at)
