extends Node2D
## What the ending plays in his room, whichever it is: his hand (`ending_room.gd`) or the party's farewell
## (`ending_leaps.gd`). It says where the camera is asked to be, and is a function of the ending's seconds (`EndingClock`),
## drawn only: a body stands where it stood, unseen, while its double (`staff_double.gd`) moves.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

const SEATS: int = 4
## The hole's mouth from the middle of its front lip (world units).
const MOUTH: Vector2 = Vector2(53.0, 27.0)

## The hole they go down (the world's pixels).
var hole: Vector2 = Vector2.ZERO
## Where the camera is asked to look, and how much of the world it shows (0 wide: it is not asked).
var looks_at: Vector2 = Vector2.ZERO
var sees: Vector2 = Vector2.ZERO
## The bodies (their instances) put away for their doubles: no shadow of theirs lies there (`BodyShadows.away`).
var away: Dictionary[int, bool] = {}

## Each seat's body last looked at (its instance) and its looks.
var _looked: PackedInt64Array = PackedInt64Array([0, 0, 0, 0])
var _looks: Array[Array] = [[], [], [], []]


## A drawn frame of `clock`, `delta` seconds on, the bodies in `table`.
@warning_ignore("unused_parameter")
func step(clock: EndingClock, table: ActorsScript, delta: float) -> void:
	pass


## Everything as it stood.
@warning_ignore("unused_parameter")
func clear(table: ActorsScript) -> void:
	pass


## The wizard of seat `seat` (null: none).
static func body_of(table: ActorsScript, seat: int) -> Actor:
	if table == null or seat < 0:
		return null
	var id: int = table.view.home_of_seat(seat)
	return table.view.node_of(id) as Actor if id != ActorsScript.NONE else null


## Where `body`'s own picture is.
static func eyes_of(body: Actor) -> Vector2:
	var sprite := body.get_node_or_null(^"Sprite") as Node2D
	return sprite.global_position if sprite != null else BodyView.drawn_of(body)


## Seat `seat`'s `body` watches `to`: its looks go on while the game stands. `mood`: its brows (below 0: as they are).
func watch(seat: int, body: Actor, to: Vector2, mood: int, delta: float) -> void:
	var way: Vector2 = (to - eyes_of(body)).normalized()
	for look: ActorLook in _looks_of(seat, body):
		if look is Face:
			(look as Face).held_look = way
			if mood >= 0:
				(look as Face).show_mood(mood as Face.Mood, 0.2)
		look.step(delta)


## Their eyes are their own again.
func rest_eyes(table: ActorsScript) -> void:
	for seat in SEATS:
		var body: Actor = body_of(table, seat)
		if body == null:
			continue
		for child in body.get_children():
			if child is Face:
				(child as Face).held_look = Vector2.ZERO


## The looks of seat `seat`'s `body`, listed once a body.
func _looks_of(seat: int, body: Actor) -> Array:
	if _looked[seat] != body.get_instance_id():
		_looked[seat] = body.get_instance_id()
		_looks[seat].clear()
		for child in body.get_children():
			if child is ActorLook:
				_looks[seat].append(child as ActorLook)
	return _looks[seat]


## Whether `body`'s own picture is drawn: its canvas item alone, never the node, which the game reads.
func show_body(body: Actor, on: bool) -> void:
	if on:
		away.erase(body.get_instance_id())
	else:
		away[body.get_instance_id()] = true
	RenderingServer.canvas_item_set_visible(body.get_canvas_item(), on and body.visible)


## The hole's mouth as a node cuts what is in it: past its front lip nothing is seen.
func lay_mouth(mouth: Polygon2D) -> void:
	var line := PackedVector2Array([Vector2(-900.0, -1200.0), Vector2(900.0, -1200.0), Vector2(900.0, 0.0)])
	for i in 13:
		var turn: float = PI * float(i) / 12.0
		line.append(Vector2(cos(turn), sin(turn)) * MOUTH)
	line.append(Vector2(-900.0, 0.0))
	mouth.polygon = line
	mouth.global_position = hole + Vector2(0.0, 8.0)
