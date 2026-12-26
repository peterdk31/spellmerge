extends Node2D
## The ending as it is seen in his room (docs/milestones/wizards-castle.md, "The ending"): the shadow, then the hand that
## feels over the carpet, pats the Favourite, takes one of the party between finger and thumb and lifts them out of the
## picture; and the hand again, that holds the Favourite over the hole and lets go. All of it is a function of the
## ending's seconds (`EndingClock`), its places read off the room as it stands. Everything here is drawn only: the body he
## takes stands where it stood, unseen, while its double (`staff_double.gd`) goes up.

const ActorsScript := preload("res://core/actors/actors.gd")
const HandScript := preload("res://gameplay/feel/ending/wizard_hand.gd")
const DoubleScript := preload("res://gameplay/feel/ending/staff_double.gd")
const FallenScript := preload("res://gameplay/feel/ending/fallen_favourite.gd")
## Himself at his desk: a layer of the desk's look (content/props/wizards_desk/).
const AT_DESK: Texture2D = preload("res://content/props/wizards_desk/wizard@2x.png")

const VIEW_ONLY: bool = true

const SEATS: int = 4
## What he goes off into as the shadow comes.
const DUSK := Color(0.12, 0.09, 0.18)
## Where his fingers feel first and next, from the one he is after (world units).
const FEELS_AT: Vector2 = Vector2(-78.0, 26.0)
const FEELS_NEXT: Vector2 = Vector2(78.0, 44.0)
## Frames a second of his feeling fingers.
const FEELS_FPS: float = 9.0
## A staff's grip from where finger and thumb have it (world units), and its Z: under his hand, over the room.
const GRIP_BELOW: Vector2 = Vector2(-9.0, 12.0)
const HELD_Z: int = HandScript.Z - 1
## Seconds into their beats: he has shut finger and thumb; he lets the Favourite go; how fast it falls (px a second²).
const TAKEN: float = 2.0
const LETS_GO: float = 2.7
const FALLS: float = 900.0
## The hole's mouth from the middle of its front lip (world units), and how high over it finger and thumb come to rest.
const MOUTH: Vector2 = Vector2(53.0, 27.0)
const OVER_HOLE: float = 196.0

## The hole he drops things down (the world's pixels).
var hole: Vector2 = Vector2.ZERO
## Where the camera is asked to look, and how much of the world it shows (0 wide: it is not asked).
var looks_at: Vector2 = Vector2.ZERO
var sees: Vector2 = Vector2.ZERO

var hand: HandScript = HandScript.new()
var fallen: FallenScript = null
var double: DoubleScript = DoubleScript.new()

var _mouth: Polygon2D = Polygon2D.new()
var _keys: PackedVector4Array = PackedVector4Array()
var _drop_keys: PackedVector4Array = PackedVector4Array()
var _seat: int = -1
## The body he takes and where its grip was, and whether its own picture is put away for the double's.
var _body: Actor = null
var _grip: Vector2 = Vector2.ZERO
var _away: bool = false
## Each seat's body last looked at (its instance) and its looks.
var _looked: PackedInt64Array = PackedInt64Array([0, 0, 0, 0])
var _looks: Array[Array] = [[], [], [], []]
var _column: float = 0.0
## Himself at his desk (null: none, or not looked for yet).
var _at_desk: Sprite2D = null
var _sought_desk: bool = false
## What is left of a jump in his way (he turned to another one: the first left), eased out.
var _aside: Vector3 = Vector3.ZERO


func _init() -> void:
	top_level = true
	_mouth.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mouth.z_as_relative = false
	_mouth.z_index = HELD_Z
	_mouth.visible = false
	add_child(_mouth)
	double.z_as_relative = false
	double.z_index = HELD_Z
	double.visible = false
	add_child(double)
	hand.visible = false
	add_child(hand)


## The Favourite as Feel's remnants left it (null: none), its foot at `foot` where it has none.
func lay_fallen(left: PartToppling, foot: Vector2) -> void:
	fallen = FallenScript.new()
	fallen.z_index = PartToppling.LIES_Z
	add_child(fallen)
	fallen.take(left, foot)
	# His way goes by its face.
	if _seat >= 0:
		_plan()


## A drawn frame of `clock`, `delta` seconds on, the bodies in `table`.
func step(clock: EndingClock, table: ActorsScript, delta: float) -> void:
	if clock.seat != _seat:
		_turn_to(clock, table)
	_step_party(clock, table, delta)
	_step_desk(clock, table)
	var dropping: bool = clock.beat() >= EndingBeats.DROPS
	if dropping:
		_step_drop(clock, delta)
	else:
		_step_take(clock, delta)
	_look(clock, dropping)
	if fallen != null:
		fallen.step(delta)


## Everything as it stood: the body he took is seen again.
func clear(table: ActorsScript) -> void:
	_show_body(true)
	_body = null
	if is_instance_valid(_at_desk):
		_at_desk.modulate = Color.WHITE
	for seat in SEATS:
		var body: Actor = body_of(table, seat)
		if body == null:
			continue
		for child in body.get_children():
			if child is Face:
				(child as Face).held_look = Vector2.ZERO


## He turns to `clock.seat`: its body, and his way from now on.
func _turn_to(clock: EndingClock, table: ActorsScript) -> void:
	var was: Vector3 = _way(_keys, clock.seconds) if not _keys.is_empty() else Vector3.INF
	_show_body(true)
	_seat = clock.seat
	_body = body_of(table, _seat)
	_grip = clock.fell_at
	if _body != null:
		var sprite := _body.get_node_or_null(^"Sprite") as Sprite2D
		_grip = sprite.global_position if sprite != null else BodyView.drawn_of(_body)
		double.copy(_body)
		var column: int = sprite.frame_coords.x if sprite != null else DoubleScript.UP
		# The short way round to upright.
		_column = float(column + StaffLook.DIRECTIONS if column < DoubleScript.UP - StaffLook.DIRECTIONS / 2 else column)
	_plan()
	if was.is_finite():
		_aside = was - _way(_keys, clock.seconds)


## His way over the carpet: seconds, the place under his wrist, and how high it is.
func _plan() -> void:
	var face: Vector2 = fallen.face_at() if fallen != null else hole
	var shadow: float = EndingBeats.start_of(EndingBeats.SHADOW)
	var feels: float = EndingBeats.start_of(EndingBeats.FEELS)
	var pats: float = EndingBeats.start_of(EndingBeats.PATS)
	var takes: float = EndingBeats.start_of(EndingBeats.TAKES)
	var lifts: float = EndingBeats.start_of(EndingBeats.LIFTS)
	var first: Vector2 = _grip + FEELS_AT - HandScript.TIP
	var next: Vector2 = _grip + FEELS_NEXT - HandScript.TIP
	var pat: Vector2 = face - HandScript.PALM
	var beside: Vector2 = pat + Vector2(64.0, -96.0)
	var over: Vector2 = _grip - GRIP_BELOW - HandScript.PINCH
	_keys.clear()
	# The shadow alone: over the one he is after, before there is a hand to see.
	_key(shadow, first + Vector2(110.0, -330.0), 470.0)
	_key(shadow + 2.0, first + Vector2(130.0, 40.0), 430.0)
	_key(shadow + 3.0, first + Vector2(110.0, 30.0), 390.0)
	_key(feels + 1.1, first, 0.0)
	_key(feels + 2.1, first + Vector2(6.0, 4.0), 0.0)
	_key(feels + 2.5, first.lerp(next, 0.5), 24.0)
	_key(feels + 2.9, next, 0.0)
	_key(feels + 3.7, next + Vector2(5.0, 2.0), 0.0)
	_key(pats + 0.2, pat, 54.0)
	_key(pats + 0.55, pat, 0.0)
	_key(pats + 0.9, pat, 20.0)
	_key(pats + 1.2, pat, 0.0)
	_key(pats + 1.5, pat, 20.0)
	_key(pats + 1.8, pat, 0.0)
	_key(pats + 2.6, beside, 60.0)
	_key(pats + 3.6, beside + Vector2(2.0, -2.0), 64.0)
	_key(takes + 0.8, over, 72.0)
	_key(takes + 1.45, over, 0.0)
	_key(takes + 2.3, over, 0.0)
	_key(takes + 2.6, over, 7.0)
	_key(takes + 2.9, over, 3.0)
	_key(lifts + 0.9, over, 40.0)
	_key(lifts + 2.7, over, 520.0)
	_drop_keys.clear()
	var drops: float = EndingBeats.start_of(EndingBeats.DROPS)
	var hold: Vector2 = hole - HandScript.PINCH
	_drop_keys.append(Vector4(drops, hold.x + 60.0, hold.y, OVER_HOLE + 420.0))
	_drop_keys.append(Vector4(drops + 1.9, hold.x, hold.y, OVER_HOLE))
	_drop_keys.append(Vector4(drops + LETS_GO + 0.3, hold.x, hold.y, OVER_HOLE))
	_drop_keys.append(Vector4(drops + LETS_GO + 1.7, hold.x + 30.0, hold.y, OVER_HOLE + 380.0))


func _key(at: float, ground: Vector2, high: float) -> void:
	_keys.append(Vector4(at, ground.x, ground.y, high))


## Where `keys` have him at `seconds`: from each to the next, eased both ways.
static func _way(keys: PackedVector4Array, seconds: float) -> Vector3:
	var last: int = keys.size() - 1
	if seconds <= keys[0].x:
		return Vector3(keys[0].y, keys[0].z, keys[0].w)
	for i in last:
		if seconds < keys[i + 1].x:
			var part: Vector4 = keys[i].lerp(keys[i + 1], smoothstep(keys[i].x, keys[i + 1].x, seconds))
			return Vector3(part.y, part.z, part.w)
	return Vector3(keys[last].y, keys[last].z, keys[last].w)


func _step_take(clock: EndingClock, delta: float) -> void:
	hand.visible = clock.beat() >= EndingBeats.SHADOW and clock.seconds < EndingBeats.start_of(EndingBeats.FACE)
	_aside *= exp(-3.0 * delta)
	var way: Vector3 = _way(_keys, clock.seconds) + _aside
	hand.ground = Vector2(way.x, way.y)
	hand.high = way.z
	hand.shown = clock.eased(EndingBeats.SHADOW, 0.0, 0.9)
	hand.frame = frame_at(clock)
	hand.lay()
	if fallen != null:
		# The face it looks up with comes under his palm.
		fallen.hopes = clock.eased(EndingBeats.PATS, 0.6, 1.2)
		var gone: bool = clock.since(EndingBeats.TAKES) > 0.3
		fallen.look = Vector2i(-1, 0) if gone else Vector2i(1, 0 if clock.since(EndingBeats.PATS) < 3.5 else -1)
	var held: float = clock.since(EndingBeats.TAKES) - TAKEN
	if _body == null or held < 0.0 or not hand.visible:
		if _away and not hand.visible:
			double.visible = false
		return
	_show_body(false)
	double.visible = true
	# It turns to hang from its crook, a direction at a time, as a staff turns.
	double.column = roundi(move_toward(_column, float(DoubleScript.UP), held * 30.0))
	double.look = Vector2i(0, -1) if held < 1.2 else Vector2i(1, -1)
	double.mood = Face.Mood.WORRIED if held < 0.5 else Face.Mood.RAISED
	double.shut = held > 0.10 and held < 0.24
	var swing: float = 0.10 * sin(held * 5.2) * smoothstep(0.3, 1.0, held) * exp(-held * 0.35)
	double.lay(hand.pinch() + GRIP_BELOW.rotated(swing), swing, delta)


## His hand's frame at `clock`.
static func frame_at(clock: EndingClock) -> int:
	var pats: float = clock.since(EndingBeats.PATS)
	var takes: float = clock.since(EndingBeats.TAKES)
	if takes > 0.0:
		var opens: float = lerpf(float(HandScript.FLAT) + 0.5, float(HandScript.OPEN), smoothstep(0.0, 0.8, takes))
		return roundi(lerpf(opens, float(HandScript.SHUT), smoothstep(1.35, TAKEN, takes)))
	if pats > 1.9:
		return _flat(1.0 - smoothstep(1.9, 2.4, pats))
	# It is at the loop's first frame as the hand begins to lie down.
	var lies: float = pats + EndingBeats.SECONDS[EndingBeats.FEELS] - 3.7
	if lies > 0.0:
		return _flat(smoothstep(0.0, 0.9, lies))
	return posmod(floori(lies * FEELS_FPS), HandScript.FEELING)


## Between the first frame and the hand laid flat.
static func _flat(share: float) -> int:
	var step: int = roundi(share * float(HandScript.FLAT - HandScript.FEELING + 1))
	return 0 if step == 0 else HandScript.FEELING - 1 + step


func _step_drop(clock: EndingClock, delta: float) -> void:
	var since: float = clock.since(EndingBeats.DROPS)
	var seen: bool = clock.beat() == EndingBeats.DROPS
	hand.visible = seen
	double.visible = false
	# The one he took is set down again: his face hid it.
	_show_body(true)
	if fallen == null or not seen:
		_mouth.visible = false
		return
	if fallen.get_parent() != _mouth:
		_open_mouth()
	_mouth.visible = true
	var way: Vector3 = _way(_drop_keys, clock.seconds)
	hand.ground = Vector2(way.x, way.y)
	hand.high = way.z
	hand.shown = 1.0
	hand.frame = roundi(lerpf(float(HandScript.SHUT), float(HandScript.OPEN), smoothstep(LETS_GO - 0.12, LETS_GO + 0.18, since)))
	hand.lay()
	var gone: float = maxf(since - LETS_GO, 0.0)
	var swing: float = 0.13 * sin(minf(since, LETS_GO) * 2.6 + 0.6) * exp(-minf(since, LETS_GO) * 0.4)
	fallen.hopes = 1.0
	fallen.look = Vector2i(0, -1)
	var at: Vector2 = _mouth.to_local(hand.pinch() if gone <= 0.0 else hole + Vector2(0.0, -OVER_HOLE))
	fallen.hang(at + Vector2(0.0, 0.5 * FALLS * gone * gone), swing * (1.0 - gone))
	# The deeper, the darker.
	var deep: float = smoothstep(0.45, 0.95, gone)
	fallen.modulate = Color.WHITE.lerp(Color(0.10, 0.08, 0.16), deep)


## The hole's mouth: what is past its front lip is not seen.
func _open_mouth() -> void:
	var line := PackedVector2Array([Vector2(-900.0, -1200.0), Vector2(900.0, -1200.0), Vector2(900.0, 0.0)])
	for i in 13:
		var turn: float = PI * float(i) / 12.0
		line.append(Vector2(cos(turn), sin(turn)) * MOUTH)
	line.append(Vector2(-900.0, 0.0))
	_mouth.polygon = line
	_mouth.global_position = hole + Vector2(0.0, 8.0)
	fallen.reparent(_mouth, true)
	fallen.z_index = 0


## The Favourite, for the shaft's picture (its caller's from now on; null: none).
func let_fallen_go() -> FallenScript:
	var gone: FallenScript = fallen
	fallen = null
	if gone != null and gone.get_parent() != null:
		gone.get_parent().remove_child(gone)
	return gone


## The party watches: their looks go on while the game stands, their eyes on the hand.
func _step_party(clock: EndingClock, table: ActorsScript, delta: float) -> void:
	if table == null or clock.beat() < EndingBeats.SHADOW or clock.beat() > EndingBeats.DROPS:
		return
	for seat in SEATS:
		var body: Actor = body_of(table, seat)
		if body == null:
			continue
		var sprite := body.get_node_or_null(^"Sprite") as Node2D
		var from: Vector2 = sprite.global_position if sprite != null else BodyView.drawn_of(body)
		var to: Vector2 = hand.wrist() + HandScript.PALM
		if clock.beat() == EndingBeats.SHADOW:
			to = from + Vector2(0.0, -100.0)
		elif clock.since(EndingBeats.DROPS) > 0.0 and fallen != null:
			to = fallen.face_at()
		for look: ActorLook in _looks_of(seat, body):
			if look is Face:
				(look as Face).held_look = (to - from).normalized()
				if clock.beat() < EndingBeats.TAKES:
					(look as Face).show_mood(Face.Mood.WORRIED if clock.beat() == EndingBeats.FEELS else Face.Mood.RAISED, 0.2)
			look.step(delta)


## There is one of him: while his hand is in the room nobody sits at the desk. The shadow takes him off his stool.
func _step_desk(clock: EndingClock, table: ActorsScript) -> void:
	if not _sought_desk and table != null:
		_sought_desk = true
		_at_desk = _find_at_desk(table)
	if not is_instance_valid(_at_desk):
		return
	_at_desk.modulate = Color.WHITE.lerp(DUSK, clock.eased(EndingBeats.SHADOW, 0.0, 0.7))
	_at_desk.modulate.a = 1.0 - clock.eased(EndingBeats.SHADOW, 0.4, 1.3)


static func _find_at_desk(table: ActorsScript) -> Sprite2D:
	var ids := PackedInt32Array()
	for at in table.view.open_ids(ids):
		var body: Node = table.view.node_of(ids[at])
		if body == null:
			continue
		for child in body.get_children():
			var look := child as PropLook
			var found: Sprite2D = look.sprite_of(AT_DESK) if look != null else null
			if found != null:
				return found
	return null


## The looks of seat `seat`'s `body`, listed once a body.
func _looks_of(seat: int, body: Actor) -> Array:
	if _looked[seat] != body.get_instance_id():
		_looked[seat] = body.get_instance_id()
		_looks[seat].clear()
		for child in body.get_children():
			if child is ActorLook:
				_looks[seat].append(child as ActorLook)
	return _looks[seat]


## The wizard of seat `seat` (null: none).
static func body_of(table: ActorsScript, seat: int) -> Actor:
	if table == null or seat < 0:
		return null
	var id: int = table.view.home_of_seat(seat)
	return table.view.node_of(id) as Actor if id != ActorsScript.NONE else null


## The body he took is drawn, or not: its canvas item alone, never the node, which the game reads.
func _show_body(on: bool) -> void:
	var away: bool = not on
	if _away == away:
		return
	_away = away
	if _body != null and is_instance_valid(_body):
		RenderingServer.canvas_item_set_visible(_body.get_canvas_item(), on and _body.visible)


## Where the camera is asked to be.
func _look(clock: EndingClock, dropping: bool) -> void:
	var beat: int = clock.beat()
	sees = Vector2(640.0, 360.0)
	if dropping:
		sees = Vector2(853.0, 480.0)
		looks_at = hole + Vector2(0.0, -90.0)
	elif beat == EndingBeats.FALLS:
		sees = Vector2.ZERO
	elif beat == EndingBeats.PATS and fallen != null:
		looks_at = fallen.face_at() + Vector2(20.0, -20.0)
	elif beat == EndingBeats.SHADOW or beat == EndingBeats.FEELS:
		looks_at = _grip + Vector2(0.0, -20.0)
	else:
		looks_at = _grip + Vector2(0.0, -70.0)
