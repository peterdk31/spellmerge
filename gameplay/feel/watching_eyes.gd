extends RefCounted
## Eyes in a room's own art that follow whoever is nearest (docs/milestones/wizards-castle.md: what lives in his pot, the
## staffs painted over in his portraits, something in his cup). A room's `Decor` holds them: any node of the group EYES,
## with a `Pupils` child that moves (at most `metadata/looks` px, LOOKS without) and, if it has one, a `Lids` child it
## blinks with. They are the room's art: seen only where there is light, never lifted over the dark as a foe's are
## (`dark_halls.gd`), so nobody takes them for a foe.
##
## View only: it reads where the players' bodies are drawn; its dice are its own.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## The group of a pair of eyes, its metadata, and its children.
const EYES: StringName = &"watching_eyes"
const LOOKS_META: StringName = &"looks"
const PUPILS: NodePath = ^"Pupils"
const LIDS: NodePath = ^"Lids"
## How far the pupils go without `looks` (px), how near somebody is whom they follow (px), and how fast they turn to
## them (the rate their way there dies away at, a second).
const LOOKS: float = 1.5
const SEES: float = 420.0
const FOLLOWS: float = 5.0
## Seconds between two blinks (least, most), how long one takes, and how far from the picture eyes are still moved (px).
const BLINKS: Vector2 = Vector2(2.6, 8.0)
const BLINK: float = 0.3
const NEAR: float = 40.0


class Pair extends RefCounted:
	const VIEW_ONLY: bool = true
	var at: Node2D = null
	var pupils: Node2D = null
	var lids: Node2D = null
	var looks: float = LOOKS
	var rests: Vector2 = Vector2.ZERO
	var gaze: Vector2 = Vector2.ZERO
	var blinks_in: float = 0.0


var _pairs: Array[Pair] = []
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root)


## Takes in the eyes of `layout`; how many pairs.
func lay(layout: Node) -> int:
	var decor: Node = layout.get_node_or_null(^"Decor") if layout != null else null
	if decor == null:
		return 0
	var found: int = 0
	var open: Array[Node] = decor.get_children()
	while not open.is_empty():
		var node: Node = open.pop_back()
		open.append_array(node.get_children())
		if node is Node2D and node.is_in_group(EYES) and node.get_node_or_null(PUPILS) is Node2D and not _has(node):
			_take(node as Node2D)
			found += 1
	return found


## A frame `delta` long, `picture` the world shown; `bodies`: where the players' bodies are found (null: nobody is).
func step(delta: float, picture: Rect2, bodies: ActorsView = null) -> void:
	for i in range(_pairs.size() - 1, -1, -1):
		var pair: Pair = _pairs[i]
		if not is_instance_valid(pair.at):
			_pairs.remove_at(i)
			continue
		if not pair.at.is_inside_tree() or not picture.grow(NEAR).has_point(pair.at.global_position):
			continue
		var gaze: Vector2 = _toward(pair.at.global_position, bodies) * pair.looks
		pair.gaze = pair.gaze.lerp(gaze, 1.0 - exp(-FOLLOWS * delta))
		pair.pupils.position = pair.rests + pair.gaze
		if pair.lids != null:
			_blink(pair, delta)


## The way from `at` to the nearest player's body, up to 1 long (zero: nobody is near).
static func _toward(at: Vector2, bodies: ActorsView) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var nearest: float = SEES
	if bodies == null:
		return best
	for seat in ActorsScript.SEATS:
		var id: int = bodies.shown_of_seat(seat)
		var body := bodies.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_visible_in_tree():
			continue
		var way: Vector2 = BodyView.drawn_of(body) - at
		if way.length() < nearest:
			nearest = way.length()
			best = way / maxf(nearest, 1.0)
	return best


## The lids come down over the eyes and go up again.
func _blink(pair: Pair, delta: float) -> void:
	pair.blinks_in -= delta
	var shut: float = 0.0
	if pair.blinks_in <= 0.0:
		shut = sin(clampf(-pair.blinks_in / BLINK, 0.0, 1.0) * PI)
		if pair.blinks_in <= -BLINK:
			pair.blinks_in = _dice.randf_range(BLINKS.x, BLINKS.y)
	pair.lids.visible = shut > 0.0
	pair.lids.scale.y = pair.lids.scale.x * maxf(shut, 0.01)


func _take(node: Node2D) -> void:
	var pair := Pair.new()
	pair.at = node
	pair.pupils = node.get_node(PUPILS) as Node2D
	pair.lids = node.get_node_or_null(LIDS) as Node2D
	pair.looks = float(node.get_meta(LOOKS_META, LOOKS))
	pair.rests = pair.pupils.position
	pair.blinks_in = _dice.randf_range(BLINKS.x, BLINKS.y)
	if pair.lids != null:
		pair.lids.visible = false
	_pairs.append(pair)


func _has(node: Node) -> bool:
	for pair in _pairs:
		if is_instance_valid(pair.at) and pair.at == node:
			return true
	return false


## How many pairs are followed (for tests).
func count() -> int:
	return _pairs.size()
