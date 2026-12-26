extends RefCounted
## Eyes in a room's own art that follow whoever is nearest (docs/milestones/wizards-castle.md: what lives in his pot, the
## staffs painted over in his portraits). A room's `Decor` holds them: any node of the group EYES,
## with a `Pupils` child that moves (at most `metadata/looks` px, LOOKS without) and, if it has one, a `Lids` child it
## blinks with. They are the room's art: seen only where there is light, never lifted over the dark as a foe's are
## (`dark_halls.gd`), so nobody takes them for a foe.
##
## Some sleep until there is light (`metadata/wakes_by`, px): the old staff in the heap of wax opens its eyes as the
## candles round it are lit. The nearer their light within that reach adds up to `metadata/wakes_at`, the further the
## lids go up, to `metadata/opens` of the way at the most (a tired one's never go all the way).
##
## View only: it reads where the players' bodies are drawn; its dice are its own.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## The group of a pair of eyes, its metadata, and its children.
const EYES: StringName = &"watching_eyes"
const LOOKS_META: StringName = &"looks"
const WAKES_BY_META: StringName = &"wakes_by"
const WAKES_AT_META: StringName = &"wakes_at"
const OPENS_META: StringName = &"opens"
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
## How fast a sleeper's lids go up and down (the share of the way left that goes a second), and the frames between two looks
## at the flames round one.
const WAKES: float = 1.6
const LOOK_EVERY: int = 12


class Pair extends RefCounted:
	const VIEW_ONLY: bool = true
	var at: Node2D = null
	var pupils: Node2D = null
	var lids: Node2D = null
	var looks: float = LOOKS
	var rests: Vector2 = Vector2.ZERO
	var gaze: Vector2 = Vector2.ZERO
	var blinks_in: float = 0.0
	## How near a flame wakes it (0: it never sleeps), how much light it takes, how far its lids go up; how awake it is
	## to be and is (0 to 1).
	var wakes_by: float = 0.0
	var wakes_at: float = 1.0
	var opens: float = 1.0
	var wants: float = 1.0
	var awake: float = 1.0


var _pairs: Array[Pair] = []
var _frame: int = 0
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
	_frame += 1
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
		if pair.lids == null:
			continue
		if pair.wakes_by > 0.0:
			if _frame % LOOK_EVERY == 0:
				pair.wants = _light_round(pair)
			pair.awake = lerpf(pair.awake, pair.wants, 1.0 - exp(-WAKES * delta))
		_lower_lids(pair, _blink(pair, delta))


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


## How awake the flames round `pair` make it (0 to 1).
static func _light_round(pair: Pair) -> float:
	var light: float = 0.0
	for spot: Node in pair.at.get_tree().get_nodes_in_group(LightSpot.GROUP):
		if spot is Node2D and (spot as Node2D).global_position.distance_to(pair.at.global_position) <= pair.wakes_by:
			light += LightSpot.strength_of(spot)
	return clampf(light / pair.wakes_at, 0.0, 1.0)


## How far a blink has `pair`'s lids down now (0 to 1).
func _blink(pair: Pair, delta: float) -> float:
	pair.blinks_in -= delta
	var shut: float = 0.0
	if pair.blinks_in <= 0.0:
		shut = sin(clampf(-pair.blinks_in / BLINK, 0.0, 1.0) * PI)
		if pair.blinks_in <= -BLINK:
			pair.blinks_in = _dice.randf_range(BLINKS.x, BLINKS.y)
	return shut


## The lids as far down as a blink (`shut`) or its sleep has them, whichever is further.
static func _lower_lids(pair: Pair, shut: float) -> void:
	var down: float = maxf(1.0 - pair.opens * pair.awake, shut)
	pair.lids.visible = down > 0.0
	pair.lids.scale.y = pair.lids.scale.x * maxf(down, 0.01)


func _take(node: Node2D) -> void:
	var pair := Pair.new()
	pair.at = node
	pair.pupils = node.get_node(PUPILS) as Node2D
	pair.lids = node.get_node_or_null(LIDS) as Node2D
	pair.looks = float(node.get_meta(LOOKS_META, LOOKS))
	pair.rests = pair.pupils.position
	pair.blinks_in = _dice.randf_range(BLINKS.x, BLINKS.y)
	pair.wakes_by = float(node.get_meta(WAKES_BY_META, 0.0))
	pair.wakes_at = maxf(float(node.get_meta(WAKES_AT_META, 1.0)), 0.01)
	pair.opens = float(node.get_meta(OPENS_META, 1.0))
	if pair.wakes_by > 0.0:
		pair.wants = 0.0
		pair.awake = 0.0
	if pair.lids != null:
		_lower_lids(pair, 0.0)
	_pairs.append(pair)


func _has(node: Node) -> bool:
	for pair in _pairs:
		if is_instance_valid(pair.at) and pair.at == node:
			return true
	return false


## How many pairs are followed (for tests).
func count() -> int:
	return _pairs.size()
