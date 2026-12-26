extends RefCounted
## Places in a room's art shaped like the players' staffs (docs/milestones/wizards-castle.md: the box of straw in the Post Room,
## which the four of them came in). When a player's body steps onto the one shaped like the staff it holds, the straw round
## it rustles and glows for a moment in that player's colour. A place is a node of the group PLACES in a room's `Decor`, with the
## staff's id (`metadata/staff`) and the picture that glows as its child `Glow`, drawn in white; it is lit as the art is,
## never over the dark. View only: it reads where the bodies are drawn and what they hold.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const VIEW_ONLY: bool = true

const PLACES: StringName = &"own_places"
const STAFF_META: StringName = &"staff"
const GLOW: NodePath = ^"Glow"
## How far from a place's middle a body still stands on it (px each way).
const HALF: Vector2 = Vector2(18, 48)
## How long the straw stirs (seconds), how far it turns to and fro (radians) and how often.
const SECONDS: float = 1.3
const TURNS: float = 0.05
const RUSTLES: float = 7.0


class Place extends RefCounted:
	const VIEW_ONLY: bool = true
	var at: Node2D = null
	var glow: Node2D = null
	var staff: StringName = &""
	## The seats whose bodies stood on it last frame (bits), and how long it has stirred (SECONDS: it is still).
	var on: int = 0
	var stirred: float = SECONDS


var _places: Array[Place] = []


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root)


## Takes in the places of `layout`; how many.
func lay(layout: Node) -> int:
	var decor: Node = layout.get_node_or_null(^"Decor") if layout != null else null
	if decor == null:
		return 0
	var found: int = 0
	for node: Node in decor.get_children():
		if node is Node2D and node.is_in_group(PLACES) and node.get_node_or_null(GLOW) is Node2D and not _has(node):
			var place := Place.new()
			place.at = node as Node2D
			place.glow = node.get_node(GLOW) as Node2D
			place.staff = StringName(node.get_meta(STAFF_META, &""))
			place.glow.visible = false
			_places.append(place)
			found += 1
	return found


## A frame `delta` long; `bodies`: where the players' bodies are found (null: nobody is).
func step(delta: float, bodies: ActorsView) -> void:
	for i in range(_places.size() - 1, -1, -1):
		var place: Place = _places[i]
		if not is_instance_valid(place.at):
			_places.remove_at(i)
		elif place.at.is_inside_tree():
			_step_onto(place, bodies)
			_stir(place, delta)


## Who stands on `place` now; one who just came sets it off, unless it still stirs.
static func _step_onto(place: Place, bodies: ActorsView) -> void:
	var on: int = 0
	for seat in ActorsScript.SEATS if bodies != null else 0:
		var id: int = bodies.shown_of_seat(seat)
		var body := bodies.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_visible_in_tree() or body.seen.staff == null or body.seen.staff.id != place.staff:
			continue
		var off: Vector2 = (BodyView.drawn_of(body) - place.at.global_position).abs()
		if off.x > HALF.x or off.y > HALF.y:
			continue
		on |= 1 << seat
		if place.on & (1 << seat) == 0 and place.stirred >= SECONDS:
			place.stirred = 0.0
			place.glow.modulate = Color(ProjectileManagerScript.ramp_light(bodies.ramp_of(bodies.home_of_seat(seat))), 0.0)
	place.on = on


## Its glow comes and goes, and the straw turns to and fro, less and less.
static func _stir(place: Place, delta: float) -> void:
	if place.stirred >= SECONDS:
		return
	place.stirred = minf(place.stirred + delta, SECONDS)
	var share: float = place.stirred / SECONDS
	place.glow.modulate.a = sin(sqrt(share) * PI)
	place.glow.rotation = sin(share * RUSTLES * TAU) * TURNS * (1.0 - share)
	place.glow.visible = share < 1.0


func _has(node: Node) -> bool:
	return _places.any(func(place: Place) -> bool: return is_instance_valid(place.at) and place.at == node)
