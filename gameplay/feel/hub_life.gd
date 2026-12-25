extends Node2D
## The hub's small life (the hub's look, docs/milestones/hub-look.md, "Small life"): what makes one stay a
## while. Made and stepped by `hub_dark.gd`, which tells it the room's nodes as the hub's guide is
## placed (`take`) and lets them go as the hub is left (`clear`), as it does the deep void's.
##
## - **The mouse** lives in the heap of lost things (the group `hub_heap`): it comes out, sniffs, runs to
##   a crumb near by and home again, and runs home at once when a wizard comes within SHY.
## - **Something falls down the shaft** onto the heap every FALL_EVERY seconds or so (`LOST`: a hat, a
##   boot, a chair, a rubber duck): its shadow first, then the thing, a bounce, a small "oops" from far
##   above; it lies there a while and sinks into the heap.
## - **The washing** (the group `hub_washing`, each piece hung from its top) leans in a slow draught, and
##   harder for a moment as a wizard runs past under it.
## - **The wardrobe** (the group `hub_wardrobe`) stands a crack open; it opens by its frames as a wizard comes
##   within LOOK_IN, whoever lives in it blinks, and it closes behind them.
## - **Moths** go round the lanterns (the group `hub_lantern`).
##
## Smooth (docs/STYLE.md): all of it eases, nothing comes or goes in one frame. Its cost: one canvas item
## on the floor and one over the bodies, a handful of small pictures and rects; the moths are drawn at
## MOTH_FPS. View only: nothing in the game reads it; its clock is Feel's and its dice its own.

const ActorsScript := preload("res://core/actors/actors.gd")
const MOUSE: Texture2D = preload("res://art/tilesets/hub/mouse@2x.png")
const LOST: Texture2D = preload("res://art/tilesets/hub/lost@2x.png")

const HEAP_GROUP: StringName = &"hub_heap"
const WASHING_GROUP: StringName = &"hub_washing"
const LANTERN_GROUP: StringName = &"hub_lantern"
const WARDROBE_GROUP: StringName = &"hub_wardrobe"

## The mouse, on the floor under the bodies; what falls and flies, over them.
const FLOOR_Z: int = RoomBase.FLOOR_Z + 2
const OVER_Z: int = 1
## The mouse's frames (sitting, sniffing, four running), its size and its run (world pixels a second).
const MOUSE_FRAMES: int = 6
const MOUSE_RUN: float = 62.0
const MOUSE_STEPS: float = 14.0
## How near a wizard may come before it runs home, how long it stays in and out (seconds, the least and
## the most), how far its crumbs lie, and how long it takes to slip in or out of the heap.
const SHY: float = 46.0
const MOUSE_IN: Vector2 = Vector2(3.0, 9.0)
const MOUSE_OUT: Vector2 = Vector2(1.6, 4.0)
const CRUMBS: PackedVector2Array = [Vector2(-52.0, 12.0), Vector2(-40.0, -22.0), Vector2(46.0, 16.0), Vector2(-16.0, 30.0), Vector2(30.0, 34.0)]
const SLIP: float = 0.2
## What falls: how many kinds, how often (seconds, the least and the most), from how high, how long the
## fall and the bounce take, how long it lies and how long it sinks.
const LOST_KINDS: int = 4
const FALL_EVERY: Vector2 = Vector2(24.0, 50.0)
const FIRST_FALL: float = 9.0
const FALL_HEIGHT: float = 300.0
const FALL_SECONDS: float = 0.8
const BOUNCE_SECONDS: float = 0.5
const BOUNCE: float = 14.0
const LIE_SECONDS: float = 7.0
const SINK_SECONDS: float = 0.8
const SINK: float = 12.0
## Where on the heap it lands, from the heap's foot.
const LANDING: Vector2 = Vector2(-4.0, -20.0)
const OOPS: String = "oops"
const OOPS_FROM: float = 0.5
const OOPS_SECONDS: float = 1.8
const OOPS_AT: Vector2 = Vector2(0.0, -92.0)
const FONT_SIZE: int = 8
const OUTLINE: Color = Color("14121f")
const WORDS: Color = Color("d4d0e0")
const SHADOW: Color = Color(0.078, 0.071, 0.122, 0.45)
## The washing: how far a piece leans (radians) and over how long, how near a wizard blows it, how
## much, and how fast that settles.
const LEAN: float = 0.05
const LEAN_SECONDS: float = 4.2
const BLOW_NEAR: float = 40.0
const BLOW: float = 0.3
const SETTLE: float = 1.4
## The moths: how many a lantern, how wide and how fast they go round, and their frames a second. The
## light they go round is this far from the lantern's foot (its flip mirrors it).
const MOTHS: int = 2
const MOTH_FPS: float = 20.0
const MOTH_REACH: float = 11.0
const LIGHT_AT: Vector2 = Vector2(8.6, -28.0)
const MOTH: PackedColorArray = [Color("f4f1ea"), Color("d4d0e0")]
## The wardrobe: how near opens it, its frames a second, its frame wide open and the one after it (a blink),
## how often it blinks and how long.
const LOOK_IN: float = 58.0
const DOOR_FPS: float = 8.0
const DOOR_OPEN: int = 3
const BLINK_EVERY: float = 3.1
const BLINK_SECONDS: float = 0.15
const DICE_SEED: int = 0x40BE

enum Mouse { IN, GOING, OUT, HOMING }

## The mouse's stage, its place (world) and which way it faces (read only).
var mouse: int = Mouse.IN
var mouse_at: Vector2 = Vector2.ZERO
## What falls or lies now (-1: nothing) and for how long (read only).
var lost: int = -1
var lost_for: float = 0.0

var _heap: Vector2 = Vector2.INF
var _mouse_left: bool = false
var _mouse_goal: Vector2 = Vector2.ZERO
var _mouse_wait: float = 0.0
var _mouse_shown: float = 0.0
var _fall_in: float = FIRST_FALL
var _washing: PackedInt64Array = PackedInt64Array()
var _blown: PackedFloat32Array = PackedFloat32Array()
var _lights: PackedVector2Array = PackedVector2Array()
## The wardrobe (its instance id; 0: none) and how far it is open (frames).
var _wardrobe: int = 0
var _door: float = 0.0
var _clock: float = 0.0
var _moth_step: int = -1
## Each seat's wizard's place this frame and last (INF: none).
var _seats: PackedVector2Array = PackedVector2Array()
var _was: PackedVector2Array = PackedVector2Array()
var _over: Node2D = null
var _rng: RandomNumberGenerator = FeelDice.made(DICE_SEED)


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = FLOOR_Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_seats.resize(ActorsScript.SEATS)
	_was.resize(ActorsScript.SEATS)
	_was.fill(Vector2.INF)
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = OVER_Z
	_over.draw.connect(_draw_over)
	add_child(_over)


## Take the scenery's nodes of `tree` (the hub's, as its guide is placed).
func take(tree: SceneTree) -> void:
	clear()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(HEAP_GROUP):
		if node is Node2D and not node.is_queued_for_deletion():
			_heap = (node as Node2D).global_position
	for node: Node in tree.get_nodes_in_group(WASHING_GROUP):
		if node is Node2D and not node.is_queued_for_deletion():
			_washing.append(node.get_instance_id())
			_blown.append(0.0)
	for node: Node in tree.get_nodes_in_group(LANTERN_GROUP):
		var lantern := node as Sprite2D
		if lantern != null and not lantern.is_queued_for_deletion():
			_lights.append(lantern.global_position + (Vector2(-LIGHT_AT.x, LIGHT_AT.y) if lantern.flip_h else LIGHT_AT))
	for node: Node in tree.get_nodes_in_group(WARDROBE_GROUP):
		if node is Sprite2D and not node.is_queued_for_deletion():
			_wardrobe = node.get_instance_id()
	mouse_at = _heap
	_mouse_wait = _rng.randf_range(MOUSE_IN.x, MOUSE_IN.y)


## Let the room's nodes go (the hub left).
func clear() -> void:
	_heap = Vector2.INF
	_washing.clear()
	_blown.clear()
	_lights.clear()
	_wardrobe = 0
	_door = 0.0
	mouse = Mouse.IN
	_mouse_shown = 0.0
	lost = -1
	_fall_in = FIRST_FALL
	_was.fill(Vector2.INF)
	queue_redraw()
	if _over != null:
		_over.queue_redraw()


## A frame: `delta` seconds of Feel's clock, the wizards' places from `view`.
func step(delta: float, view: ActorsView) -> void:
	if not _heap.is_finite() and _washing.is_empty() and _lights.is_empty():
		return
	_clock += delta
	_read_seats(view)
	_step_washing(delta)
	_step_wardrobe(delta)
	if _heap.is_finite():
		_step_mouse(delta)
		_step_lost(delta)
	var step_now: int = int(_clock * MOTH_FPS)
	if lost >= 0 or (step_now != _moth_step and not _lights.is_empty()):
		_moth_step = step_now
		_over.queue_redraw()


## Something falls now (for tests and the screenshots): `which` of LOST_KINDS.
func drop(which: int) -> void:
	lost = clampi(which, 0, LOST_KINDS - 1)
	lost_for = 0.0


func _read_seats(view: ActorsView) -> void:
	for seat in ActorsScript.SEATS:
		var id: int = view.shown_of_seat(seat) if view != null else ActorsScript.NONE
		var body := view.node_of(id) as Node2D if id != ActorsScript.NONE else null
		_was[seat] = _seats[seat]
		_seats[seat] = view.place_of(body) if body != null and body.is_inside_tree() else Vector2.INF


## Whether a wizard is within `reach` of `at`.
func _near(at: Vector2, reach: float) -> bool:
	for place: Vector2 in _seats:
		if place.is_finite() and place.distance_squared_to(at) < reach * reach:
			return true
	return false


func _step_washing(delta: float) -> void:
	for i in _washing.size():
		var piece := instance_from_id(_washing[i]) as Node2D
		if piece == null:
			continue
		var at: Vector2 = piece.global_position + Vector2(0.0, 40.0)
		for seat in _seats.size():
			if _seats[seat].is_finite() and _was[seat].is_finite() and absf(_seats[seat].x - at.x) < BLOW_NEAR * 0.5 and absf(_seats[seat].y - at.y) < BLOW_NEAR:
				var ran: float = _seats[seat].x - _was[seat].x
				if absf(ran) > 0.2:
					_blown[i] = move_toward(_blown[i], -signf(ran) * BLOW, delta * 3.0)
		_blown[i] = lerpf(_blown[i], 0.0, minf(delta * SETTLE, 1.0))
		piece.skew = sin(_clock * TAU / LEAN_SECONDS + float(i) * 0.9) * LEAN + _blown[i] * (1.0 + 0.3 * sin(_clock * 11.0 + float(i)))


func _step_wardrobe(delta: float) -> void:
	var piece := instance_from_id(_wardrobe) as Sprite2D if _wardrobe != 0 else null
	if piece == null:
		return
	_door = move_toward(_door, float(DOOR_OPEN) if _near(piece.global_position, LOOK_IN) else 0.0, delta * DOOR_FPS)
	var shown: int = roundi(_door)
	if shown == DOOR_OPEN and fmod(_clock, BLINK_EVERY) < BLINK_SECONDS:
		shown = DOOR_OPEN + 1
	if piece.frame != shown:
		piece.frame = shown


func _step_mouse(delta: float) -> void:
	var shown: float = _mouse_shown
	match mouse:
		Mouse.IN:
			_mouse_shown = maxf(_mouse_shown - delta / SLIP, 0.0)
			_mouse_wait -= delta
			if _mouse_wait <= 0.0 and not _near(_heap, SHY * 1.6) and lost < 0:
				mouse = Mouse.GOING
				_mouse_goal = _heap + CRUMBS[_rng.randi() % CRUMBS.size()]
		Mouse.GOING, Mouse.HOMING:
			_mouse_shown = minf(_mouse_shown + delta / SLIP, 1.0)
			if mouse == Mouse.GOING and _scared():
				_go_home()
			var way: Vector2 = _mouse_goal - mouse_at
			if absf(way.x) > 0.5:
				_mouse_left = way.x < 0.0
			mouse_at = mouse_at.move_toward(_mouse_goal, MOUSE_RUN * (1.5 if mouse == Mouse.HOMING else 1.0) * delta)
			if mouse_at == _mouse_goal:
				var home: bool = mouse == Mouse.HOMING
				mouse = Mouse.IN if home else Mouse.OUT
				var wait: Vector2 = MOUSE_IN if home else MOUSE_OUT
				_mouse_wait = _rng.randf_range(wait.x, wait.y)
		Mouse.OUT:
			_mouse_wait -= delta
			if _mouse_wait <= 0.0 or _scared():
				_go_home()
	if mouse != Mouse.IN or _mouse_shown > 0.0 or shown > 0.0:
		queue_redraw()


func _scared() -> bool:
	return _near(mouse_at, SHY) or lost >= 0 and lost_for < FALL_SECONDS + BOUNCE_SECONDS


func _go_home() -> void:
	mouse = Mouse.HOMING
	_mouse_goal = _heap


func _step_lost(delta: float) -> void:
	if lost < 0:
		_fall_in -= delta
		if _fall_in <= 0.0:
			drop(_rng.randi() % LOST_KINDS)
		return
	lost_for += delta
	if lost_for > FALL_SECONDS + BOUNCE_SECONDS + LIE_SECONDS + SINK_SECONDS:
		lost = -1
		_fall_in = _rng.randf_range(FALL_EVERY.x, FALL_EVERY.y)


func _draw() -> void:
	if not _heap.is_finite() or _mouse_shown <= 0.0:
		return
	var frame: int = 0
	if mouse == Mouse.GOING or mouse == Mouse.HOMING:
		frame = 2 + int(_clock * MOUSE_STEPS) % 4
	elif mouse == Mouse.OUT:
		frame = int(_clock * 5.0) % 2
	draw_set_transform(mouse_at, 0.0, Vector2(-1.0 if _mouse_left else 1.0, 1.0))
	_frame_of(self, MOUSE, MOUSE_FRAMES, frame, Vector2.ZERO, _mouse_shown)


## Frame `frame` of the strip `art` on `item`, its foot's middle at `foot`.
func _frame_of(item: CanvasItem, art: Texture2D, frames: int, frame: int, foot: Vector2, alpha: float) -> void:
	var size: Vector2 = art.get_size() / Vector2(float(frames), 1.0)
	var world: Vector2 = size * ArtDetail.draw_scale(art)
	item.draw_texture_rect_region(art, Rect2(foot - Vector2(world.x * 0.5, world.y), world), Rect2(Vector2(size.x * float(frame), 0.0), size), Color(1.0, 1.0, 1.0, alpha))


func _draw_over() -> void:
	for i in _lights.size():
		for m in MOTHS:
			var turn: float = _clock * (1.7 + 0.5 * float(m)) + float(i * 2 + m) * 2.4
			var reach: float = MOTH_REACH * (0.7 + 0.3 * sin(_clock * 2.3 + float(i + m * 3)))
			var at: Vector2 = _lights[i] + Vector2(cos(turn), sin(turn * 1.3) * 0.7) * reach
			var open: bool = int(_clock * 10.0 + float(m)) % 2 == 0
			_over.draw_rect(Rect2(at, Vector2(1.5 if open else 0.5, 0.5 if open else 1.0)), MOTH[m % MOTH.size()])
	if lost >= 0:
		_draw_lost()


func _draw_lost() -> void:
	var foot: Vector2 = _heap + LANDING
	var height: float = 0.0
	var turn: float = 0.0
	var alpha: float = 1.0
	var bounced: float = lost_for - FALL_SECONDS
	if bounced < 0.0:
		var fell: float = lost_for / FALL_SECONDS
		height = FALL_HEIGHT * (1.0 - fell * fell)
		turn = (1.0 - fell) * 5.0
		alpha = minf(fell * 5.0, 1.0)
	elif bounced < BOUNCE_SECONDS:
		height = sin(bounced / BOUNCE_SECONDS * PI) * BOUNCE
		turn = sin(bounced / BOUNCE_SECONDS * PI) * 0.4
	else:
		var sunk: float = clampf((bounced - BOUNCE_SECONDS - LIE_SECONDS) / SINK_SECONDS, 0.0, 1.0)
		height = -SINK * sunk
		alpha = 1.0 - sunk
	# Its shadow gathers as it nears, stays under it as it lies and goes with it.
	var close: float = 1.0 - clampf(height / FALL_HEIGHT, 0.0, 1.0)
	_over.draw_circle(foot, 3.0 + 5.0 * close, Color(SHADOW, SHADOW.a * close * alpha))
	_over.draw_set_transform(foot + Vector2(0.0, -height - 9.0), turn)
	_frame_of(_over, LOST, LOST_KINDS, lost, Vector2(0.0, 12.0), alpha)
	_over.draw_set_transform(Vector2.ZERO)
	var said: float = bounced - OOPS_FROM
	var font: Font = ThemeDB.fallback_font
	if said > 0.0 and said < OOPS_SECONDS and font != null:
		var seen: float = minf(minf(said / 0.3, (OOPS_SECONDS - said) / 0.5), 1.0)
		var width: float = font.get_string_size(OOPS, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var at: Vector2 = (foot + OOPS_AT + Vector2(-width * 0.5, said * 5.0))
		_over.draw_string_outline(font, at, OOPS, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 2, Color(OUTLINE, seen))
		_over.draw_string(font, at, OOPS, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(WORDS, seen))
