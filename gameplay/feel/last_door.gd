extends RefCounted
## The door of the world's last place, where a room's art has one (the wizard's castle CS8a: the cat flap in his front
## door): it is shut until Flow says every boss outside is down (`gates_shown`, `gate_passed`, `GateRule.GATE_BOSSES`),
## and then opens before whoever comes to see it. With its place walked alone (`_stands_open`) it is open from the start.
##
## The room draws and moves it: a node of the group GROUP among its layout's children, with an `AnimationPlayer` named
## `Plays` that has four animations: `opens` (once), `open` (over and over from then on), `shuts` (a restore to before)
## and `peeks` (now and then while it is shut). Its `Glow`, a light spot, shines as bright as its `Light` is drawn.
##
## View only: it reads where the players' bodies are drawn; its dice are its own.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

const GROUP: StringName = &"last_door"
const PLAYS: NodePath = ^"Plays"
const LIGHT: NodePath = ^"Light"
const GLOW: NodePath = ^"Glow"
const OPENS: StringName = &"opens"
const OPEN: StringName = &"open"
const SHUTS: StringName = &"shuts"
const PEEKS: StringName = &"peeks"
## Its sounds: two knocks and the way open, and somebody looking out.
const OPENS_SOUND: StringName = &"flap_opens"
const PEEKS_SOUND: StringName = &"amb_castle_flap"
## How near somebody is before it opens for them (aside, up or down, px: all of it in their picture, which stands round
## them), and the seconds between two looks out (least, most).
const SEEN_FROM: Vector2 = Vector2(220.0, 74.0)
const PEEKS_EVERY: Vector2 = Vector2(7.0, 16.0)
## How bright its light is, all of it drawn, and the steps it goes in (each writes the light spots again).
const SHINES: float = 1.0
const SHINES_STEP: float = 0.04

## How far behind it the way through it may come out, how far aside (px), and the ground at its foot that its lamps
## stand by.
const COMES_OUT: float = 400.0
const ASIDE: float = 8.0
const FOOT: Vector2 = Vector2(64.0, 0.0)

## Plays the sound of its opening, and says the small one of a look out (`RoomNoises.say`): an id, and where.
var sound: Callable = Callable()
var say: Callable = Callable()

## The door in the room laid (null: none), whether Flow says it is open, and whether that was shown.
var door: Node2D = null
var is_open: bool = false
var shown_open: bool = false
var _plays: AnimationPlayer = null
var _light: CanvasItem = null
var _glow: Node2D = null
var _peeks_in: float = PEEKS_EVERY.x
var _shone: float = -1.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Hear the doors and the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.gate_passed, _on_gate_passed):
		ViewLater.hear(events.gates_shown, _on_gates_shown)
		ViewLater.hear(events.gate_passed, _on_gate_passed)
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_gates_shown(gates: Array[StringName], _needs: Array[StringName], passed: PackedByteArray, _again: bool) -> void:
	var at: int = gates.find(GateRule.GATE_BOSSES)
	is_open = passed[at] != 0 if at >= 0 else _stands_open(gates)
	# As it stands, never played: a run begun, a restore, a late joiner.
	shown_open = is_open
	_settle()


## Whether it is open with no gate that waits for bosses: its place alone, walked from its first room on (the wizard's
## castle trial), has none outside. The door's room alone leads nowhere, and is shut. `gates`: one a room.
func _stands_open(gates: Array[StringName]) -> bool:
	return gates.size() > 1


func _on_gate_passed(_room: int, gate: StringName) -> void:
	if gate == GateRule.GATE_BOSSES:
		is_open = true


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root)


## Takes in the door of `layout`, if it has one; true when it does.
func lay(layout: Node) -> bool:
	if layout == null:
		return false
	for node: Node in layout.get_children():
		if node is Node2D and node.is_in_group(GROUP) and node.get_node_or_null(PLAYS) is AnimationPlayer:
			if node != door or not is_instance_valid(_plays):
				door = node as Node2D
				_plays = node.get_node(PLAYS) as AnimationPlayer
				_light = node.get_node_or_null(LIGHT) as CanvasItem
				_glow = node.get_node_or_null(GLOW) as Node2D
				_shone = -1.0
				_settle()
			return true
	return false


## Where the lamps that count who is at the gather door with its mouth at `mouth` stand (`gather_door_looks.gd`): at this
## door's foot, when that is where the way through it comes out, for nobody before it sees that mouth; else by the mouth.
func lamps_of(mouth: Rect2) -> Rect2:
	if not is_instance_valid(door) or not door.is_inside_tree():
		return mouth
	var foot: Vector2 = door.global_position
	var way: Vector2 = foot - mouth.get_center()
	if absf(way.x) > ASIDE or way.y <= mouth.size.y or way.y > COMES_OUT:
		return mouth
	return Rect2(foot - FOOT * 0.5, FOOT)


## A frame `delta` long; `bodies`: where the players' bodies are found (null: nobody is).
func step(delta: float, bodies: ActorsView = null) -> void:
	if not is_instance_valid(door) or not door.is_inside_tree():
		return
	if is_open and not shown_open and _is_seen(bodies):
		shown_open = true
		_plays.play(OPENS)
		_plays.queue(OPEN)
		if sound.is_valid():
			sound.call(OPENS_SOUND, door.global_position)
	elif not is_open:
		_peeks_in -= delta
		if _peeks_in <= 0.0:
			_peeks_in = _dice.randf_range(PEEKS_EVERY.x, PEEKS_EVERY.y)
			_plays.play(PEEKS)
			if say.is_valid():
				say.call(PEEKS_SOUND, door.global_position)
	_shine()


## It stands as it is, nothing played.
func _settle() -> void:
	if not is_instance_valid(door):
		return
	_plays.clear_queue()
	if shown_open:
		_plays.play(OPEN)
	elif _plays.has_animation(SHUTS):
		_plays.play(SHUTS)
		_plays.seek(_plays.get_animation(SHUTS).length, true)


func _shine() -> void:
	if _glow == null or _light == null:
		return
	var shines: float = snappedf(_light.modulate.a * SHINES, SHINES_STEP)
	if shines != _shone:
		_shone = shines
		LightSpot.set_strength(_glow, shines)


## Whether a picture with its middle at `at` shows the whole door.
func _sees(at: Vector2) -> bool:
	var off: Vector2 = (at - door.global_position).abs()
	return off.x < SEEN_FROM.x and off.y < SEEN_FROM.y


func _is_seen(bodies: ActorsView) -> bool:
	if bodies == null:
		return false
	for seat in ActorsScript.SEATS:
		var id: int = bodies.shown_of_seat(seat)
		var body := bodies.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body != null and body.is_visible_in_tree() and _sees(BodyView.drawn_of(body)):
			return true
	return false
