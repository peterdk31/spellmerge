extends Node2D
## The balls smashes have out on their chains (the Flail in a wizard's hands; the owner, 2026-12-31, of the moving mockup
## "Overhead smash": "The ball flies over your head, slams down almost four tiles away and is hauled back through enemies."),
## drawn by Feel from one typed read of them a frame (`SpellsView.smashes`, a `SmashView`): nothing here is simulated. Its
## crash is its cue's (`flail_slam`: the cracks, the dust, the shake).
##
## Each ball leaves its staff's drawn tip as big as the staff's own (`StaffFlail.HEAD_RADIUS`), swells to a great one
## (`BALL`) as it is flung, and is that small again as it comes home, so neither end is a jump. It has its shadow on the
## floor under it, a chain of links from the staff's tip, a hot streak behind it in the air and, hauled home, a furrow in the
## floor and sparks. Flung up or down the screen its arc has nothing beside it to be read against, so there it swells more
## the higher it is, its shadow is left far below it, and it and its chain bow out to the side (`TILT`).
##
## No shader of its own: every ball and chain in the air is rounds and lines in one draw call (`FlownShapes`), every streak
## strips in another.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")
const FlownPointsScript := preload("res://gameplay/feel/flown_points.gd")
const FlownShapesScript := preload("res://gameplay/feel/flown_shapes.gd")

const VIEW_ONLY: bool = true

## Drawn with the shots, its shadow and furrow on the floor under every body.
const DRAW_Z: int = ProjectilesScript.DRAW_Z - 1
const FLOOR_Z: int = ProjectilesScript.FLOOR_DRAW_Z
## The great ball's radius and its spikes' length past it (world units at size 1; an art pixel is 0.5), and its spikes and
## rivets.
const BALL: float = 9.5
const SPIKE: float = 5.0
const SPIKES: int = 8
const RIVETS: int = 5
## The shares of its way over it swells in and of the haul it shrinks again in, coming off the staff's tip and back on it.
const SWELLS: float = 0.3
const SHRINKS: float = 0.82
## How much bigger it is a pixel of height, and how much more flung straight up or down the screen, for a ball nearer the eye.
const NEARER: float = 0.003
const NEARER_UPRIGHT: float = 0.006
## How far to the side it bows half way, flung straight up or down the screen (pixels).
const TILT: float = 20.0
## The chain: pixels between two links, half a link's length and width, and how high its middle bows while the ball is over.
const LINK: float = 5.0
const LINK_HALF: float = 3.0
const LINK_WIDE: float = 4.4
const BOW: float = 30.0
## Where the chain leaves the hand with no staff's tip to leave from.
const HAND: float = 14.0
## Seconds its streak hangs behind it, and the places it is drawn through.
const STREAK: float = 0.2
const STREAK_MOST: int = 14
## How many times the ball's radius it and its paler core are across at the ball, and how much of them shows.
const STREAK_WIDE: float = 1.7
const STREAK_CORE: float = 0.8
const STREAK_ALPHA: float = 0.5
## Its shadow: its half height as a share of its half width, how dark, and how much smaller and fainter it is a pixel of height.
const SHADOW_FLAT: float = 0.42
const SHADOW_ALPHA: float = 0.6
const SHADOW_LOSES: float = 0.006
## The furrow: pixels between two of its marks, how many at once over every ball, how long each lasts, how wide and dark.
const FURROW_STEP: float = 4.0
const FURROW_MOST: int = 256
const FURROW_SECONDS: float = 1.4
const FURROW_WIDE: float = 8.0
const FURROW_ALPHA: float = 0.42
## Sparks a second off a ball hauled over the floor.
const SPARKS: float = 70.0
## How much of it an echo's shows, and the seconds one let go of (its caster fell) fades over.
const ECHO_ALPHA: float = 0.6
const FADE: float = 0.12

## Where a caster's staff is drawn to end (`feel_casts.gd`): given its id and the point to answer with no staff drawn.
var staff_tip: Callable = Callable()

var _none: SmashView = SmashView.new()
var _iron: PackedColorArray = Palette.shades_of(&"stone")
var _bone: PackedColorArray = Palette.shades_of(&"bone")
var _heat: Color = Palette.shades_of(&"fire")[1].lerp(Palette.shades_of(&"fire")[2], 0.6)
var _flown: FlownPointsScript = FlownPointsScript.new()
var _shapes: FlownShapesScript = FlownShapesScript.new()
## The balls and chains in the air, and the streaks behind them.
var _air: Node2D = null
var _streaks: Node2D = null
## The balls drawn, a row each (-1 for a free one): its ball's id, whether it is out this frame, how much of it shows, the
## colour it glows in, how hot it is, its radius, how far round it has rolled, where it is drawn and where on the floor its
## shadow lies, how high it is over that, whether that is over a pit, its chain's points (CHAIN each, how many of them count) and how high they bow.
const CHAIN: int = SmashView.BENDS + 2
var _id: PackedInt64Array = PackedInt64Array()
var _out: PackedByteArray = PackedByteArray()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _colour: PackedColorArray = PackedColorArray()
var _hot: PackedFloat32Array = PackedFloat32Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _rolled: PackedFloat32Array = PackedFloat32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _ground: PackedVector2Array = PackedVector2Array()
var _high: PackedFloat32Array = PackedFloat32Array()
var _pit: PackedByteArray = PackedByteArray()
var _echoed: PackedByteArray = PackedByteArray()
var _chain: PackedVector2Array = PackedVector2Array()
var _points: PackedInt32Array = PackedInt32Array()
var _bow: PackedVector2Array = PackedVector2Array()
## Each ball's streak: STREAK_MOST places it was drawn at, the newest first, and how old each is (STREAK: gone).
var _streak: PackedVector2Array = PackedVector2Array()
var _streak_age: PackedFloat32Array = PackedFloat32Array()
## What the streaks are drawn from.
var _strip_points: PackedVector2Array = PackedVector2Array()
var _strip_colours: PackedColorArray = PackedColorArray()
var _strip_corners: PackedInt32Array = PackedInt32Array()
## Where each ball last marked the floor.
var _marked: PackedVector2Array = PackedVector2Array()
## The furrows' marks, the oldest overwritten first: two ends each, its age and how deep; how wide they are drawn (as the
## last ball's); how many show; and the lines and colours they are drawn from.
var _furrow: PackedVector2Array = PackedVector2Array()
var _furrow_age: PackedFloat32Array = PackedFloat32Array()
var _furrow_deep: PackedFloat32Array = PackedFloat32Array()
var _furrow_wide: float = FURROW_WIDE
var _furrow_lines: PackedVector2Array = PackedVector2Array()
var _furrow_colours: PackedColorArray = PackedColorArray()
var _furrow_next: int = 0
var _furrows: int = 0


func _init() -> void:
	name = "SmashLooks"
	z_index = FLOOR_Z
	z_as_relative = false
	_streaks = Node2D.new()
	_streaks.name = "Streaks"
	_streaks.z_index = DRAW_Z
	_streaks.z_as_relative = false
	_streaks.material = _flown.plain
	_streaks.draw.connect(_draw_streaks)
	add_child(_streaks)
	_air = Node2D.new()
	_air.name = "Balls"
	_air.z_index = DRAW_Z
	_air.z_as_relative = false
	_air.material = _flown.shapes
	_air.draw.connect(_draw_air)
	add_child(_air)
	_furrow.resize(FURROW_MOST * 2)
	_furrow_age.resize(FURROW_MOST)
	_furrow_age.fill(FURROW_SECONDS)
	_furrow_deep.resize(FURROW_MOST)


## Draws the balls of `view` this frame, `real_delta` seconds after the last, in the ramp `ramp_of` gives a ball's caster,
## their sparks into `births` (null: none). One that is out no more is on its staff's tip again, or fades where it was.
func step(view: SmashView, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	if view == null:
		view = _none
	_out.fill(0)
	for v in view.balls:
		var r: int = _id.find(view.id[v])
		var is_new: bool = r < 0
		if is_new:
			r = _take(view.id[v])
		_out[r] = 1
		# (One back after a jump in time shows again as it went.)
		_shown[r] = move_toward(_shown[r], 1.0, real_delta / FADE)
		_lay(r, view, v, is_new, ramp_of, births, real_delta)
	var any: bool = _age_furrows(real_delta)
	_flown.clear()
	for r in _id.size():
		if _id[r] < 0:
			continue
		any = true
		if _out[r] == 0:
			_shown[r] = move_toward(_shown[r], 0.0, real_delta / FADE)
			if _shown[r] <= 0.0:
				_id[r] = -1
				continue
		_flown.add(_at[r], _ground[r].y)
	_flown.hand()
	if any or _drew:
		queue_redraw()
		_air.queue_redraw()
		_streaks.queue_redraw()
	_drew = any


## Whether anything was drawn last frame (one more frame clears it).
var _drew: bool = false


## A row for the ball `id`, new this frame.
func _take(id: int) -> int:
	var r: int = _id.find(-1)
	if r < 0:
		r = _id.size()
		var room: int = maxi(4, r * 2)
		_id.resize(room)
		for free in range(r, room):
			_id[free] = -1
		_out.resize(room)
		_shown.resize(room)
		_colour.resize(room)
		_hot.resize(room)
		_radius.resize(room)
		_rolled.resize(room)
		_at.resize(room)
		_ground.resize(room)
		_high.resize(room)
		_pit.resize(room)
		_echoed.resize(room)
		_chain.resize(room * CHAIN)
		_points.resize(room)
		_bow.resize(room)
		_streak.resize(room * STREAK_MOST)
		_streak_age.resize(room * STREAK_MOST)
		_marked.resize(room)
	_id[r] = id
	_shown[r] = 1.0
	_hot[r] = 0.0
	_rolled[r] = 0.0
	_marked[r] = Vector2.INF
	for n in STREAK_MOST:
		_streak_age[r * STREAK_MOST + n] = STREAK
	return r


## Ball `v` of `view` as row `r` draws it now.
func _lay(r: int, view: SmashView, v: int, is_new: bool, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	var ramp: int = int(ramp_of.call(view.caster[v]))
	var plain: bool = view.core[v].is_equal_approx(Color.WHITE)
	# A plain one glows with the heat of its own weight; one with an element in that.
	_colour[r] = _heat if plain else SawLooksScript.colour_of(view.core[v], ramp)
	_echoed[r] = view.echoed[v]
	var ground: Vector2 = view.at[v]
	var over: bool = view.leg[v] == CarrierSmash.OVER
	var share: float = view.over[v] if over else 1.0
	var upright: float = view.way[v].y * view.way[v].y
	var high: float = CarrierSmash.height_at(share) if over else 0.0
	# On the staff's tip as it leaves and as it is home, there as small as the staff's own.
	var off: float = smoothstep(0.0, SWELLS, share) * (1.0 - smoothstep(SHRINKS, 1.0, view.home[v]))
	var small: float = StaffFlail.HEAD_RADIUS * view.grown[v]
	var radius: float = lerpf(small, BALL * view.grown[v] * (1.0 + high * (NEARER + NEARER_UPRIGHT * upright)), off)
	var bow: float = sin(PI * share) if over else 0.0
	var aside := Vector2(TILT * upright * bow, 0.0)
	var corners: int = view.bends[v]
	var to_hand: Vector2 = view.bend[v * SmashView.BENDS + corners - 1] if corners > 0 else ground
	var tip: Vector2 = view.hand[v] + view.hand[v].direction_to(to_hand) * HAND
	if view.held[v] != 0 and staff_tip.is_valid():
		tip = staff_tip.call(view.caster[v], tip)
	var on_tip: Vector2 = tip + view.hand[v].direction_to(tip) * small
	var was: Vector2 = _at[r]
	var at: Vector2 = on_tip.lerp(ground + aside - Vector2(0.0, high), off)
	_at[r] = at
	_ground[r] = Vector2(at.x, lerpf(tip.y + HAND * 0.5, ground.y, off))
	_high[r] = high
	_pit[r] = view.pit[v]
	_radius[r] = radius
	var from: int = r * CHAIN
	_chain[from] = tip
	for n in corners:
		# (From the hand to the ball.)
		_chain[from + 1 + n] = view.bend[v * SmashView.BENDS + corners - 1 - n]
	_chain[from + 1 + corners] = at
	_points[r] = corners + 2
	_bow[r] = Vector2(TILT * upright * 0.8, -BOW * (1.0 - upright * 0.5)) * bow
	if is_new:
		return
	var moved: Vector2 = at - was
	_rolled[r] += (moved.x if absf(moved.x) > absf(moved.y) else moved.y) / maxf(radius, 1.0)
	var hauled: bool = view.leg[v] == CarrierSmash.HOME
	_hot[r] = move_toward(_hot[r], 1.0 if over or hauled else 0.25, real_delta * 7.0)
	_trail(r, at, over, real_delta)
	if hauled:
		_scrape(r, ground, moved, off, view, v, ramp, births, real_delta)


## Row `r`'s streak `real_delta` seconds on, the ball now `at`; its places only laid while it is over.
func _trail(r: int, at: Vector2, over: bool, real_delta: float) -> void:
	var from: int = r * STREAK_MOST
	for n in STREAK_MOST:
		_streak_age[from + n] = minf(_streak_age[from + n] + real_delta, STREAK)
	if not over:
		return
	for n in range(STREAK_MOST - 1, 0, -1):
		_streak[from + n] = _streak[from + n - 1]
		_streak_age[from + n] = _streak_age[from + n - 1]
	_streak[from] = at
	_streak_age[from] = 0.0


## Row `r`'s ball is hauled over the floor at `ground`: its furrow behind it (none over a pit), and sparks and its cards'
## motes thrown back.
func _scrape(r: int, ground: Vector2, moved: Vector2, off: float, view: SmashView, v: int, ramp: int, births: BirthsScript, real_delta: float) -> void:
	if _pit[r] != 0:
		_marked[r] = Vector2.INF
		return
	var at: Vector2 = ground + Vector2(0.0, _radius[r] * 0.6)
	if not _marked[r].is_finite():
		_marked[r] = at
	elif _marked[r].distance_to(at) >= FURROW_STEP:
		_furrow[_furrow_next * 2] = _marked[r]
		_furrow[_furrow_next * 2 + 1] = at
		_furrow_age[_furrow_next] = 0.0
		_furrow_deep[_furrow_next] = lerpf(0.3, 1.0, off)
		_furrow_wide = FURROW_WIDE * view.grown[v]
		_furrow_next = (_furrow_next + 1) % FURROW_MOST
		_marked[r] = at
	if births == null or moved.is_zero_approx():
		return
	var back: Vector2 = -moved.normalized()
	for n in births.roll(SPARKS * off * real_delta):
		if not births.add(at + back * _radius[r] * 0.6, back.rotated((births.dice() - 0.5) * 1.6), births.emitting_layer(view.look[v]), ramp, view.look[v], _colour[r], view.tag[v]):
			return


## The furrows `real_delta` seconds older. Whether any still shows.
func _age_furrows(real_delta: float) -> bool:
	_furrows = 0
	for n in FURROW_MOST:
		if _furrow_age[n] < FURROW_SECONDS:
			_furrow_age[n] += real_delta
			_furrows += 1
	return _furrows > 0


## On the floor: the furrows, then each ball's shadow.
func _draw() -> void:
	if _furrows > 0:
		_furrow_lines.resize(0)
		_furrow_colours.resize(0)
		for n in FURROW_MOST:
			var left: float = 1.0 - _furrow_age[n] / FURROW_SECONDS
			if left <= 0.0:
				continue
			_furrow_lines.append(_furrow[n * 2])
			_furrow_lines.append(_furrow[n * 2 + 1])
			_furrow_colours.append(Color(Palette.OUTLINE, FURROW_ALPHA * _furrow_deep[n] * minf(left * 1.6, 1.0)))
		if not _furrow_colours.is_empty():
			draw_multiline_colors(_furrow_lines, _furrow_colours, _furrow_wide)
			draw_multiline_colors(_furrow_lines, _furrow_colours, _furrow_wide * 0.45)
	for r in _id.size():
		if _id[r] < 0 or _pit[r] != 0:
			continue
		var less: float = clampf(1.0 - _high[r] * SHADOW_LOSES, 0.3, 1.0)
		draw_set_transform(_ground[r] + Vector2(0.0, _radius[r] * 0.75), 0.0, Vector2(1.0, SHADOW_FLAT))
		draw_circle(Vector2.ZERO, _radius[r] * 1.15 * less, Color(Palette.OUTLINE, SHADOW_ALPHA * less * _alpha(r)))
	draw_set_transform(Vector2.ZERO)


## How much of row `r`'s ball shows.
func _alpha(r: int) -> float:
	return _shown[r] * (ECHO_ALPHA if _echoed[r] != 0 else 1.0)


func _draw_air() -> void:
	_shapes.begin()
	for r in _id.size():
		if _id[r] < 0:
			continue
		var alpha: float = _alpha(r)
		_put_chain(r, alpha)
		_put_ball(r, alpha)
	_shapes.draw(_air)


## The hot streaks behind the balls: a strip each, and a paler, narrower one in it, narrowing and fading to nothing.
func _draw_streaks() -> void:
	_strip_points.resize(0)
	_strip_colours.resize(0)
	_strip_corners.resize(0)
	for r in _id.size():
		if _id[r] >= 0:
			_put_streak(r, _colour[r], STREAK_WIDE)
			_put_streak(r, _colour[r].lerp(Palette.WHITE_HOT, 0.6), STREAK_CORE)
	if not _strip_corners.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_streaks.get_canvas_item(), _strip_corners, _strip_points, _strip_colours)


## A strip through the places of row `r`'s ball, `wide` times the ball's radius across at the ball, in `colour`.
func _put_streak(r: int, colour: Color, wide: float) -> void:
	var from: int = r * STREAK_MOST
	var alpha: float = STREAK_ALPHA * _alpha(r)
	for n in STREAK_MOST:
		var left: float = 1.0 - _streak_age[from + n] / STREAK
		if left <= 0.0:
			return
		var way: Vector2 = Vector2.ZERO
		if n > 0:
			way = _streak[from + n].direction_to(_streak[from + n - 1])
		elif _streak_age[from + 1] < STREAK:
			way = _streak[from + 1].direction_to(_streak[from])
		var aside: Vector2 = way.orthogonal() * _radius[r] * wide * left * 0.5
		if n > 0:
			var next: int = _strip_points.size()
			_strip_corners.append(next - 2)
			_strip_corners.append(next - 1)
			_strip_corners.append(next)
			_strip_corners.append(next - 1)
			_strip_corners.append(next + 1)
			_strip_corners.append(next)
		_strip_points.append(_streak[from + n] + aside)
		_strip_points.append(_streak[from + n] - aside)
		_strip_colours.append(Color(colour, alpha * left))
		_strip_colours.append(Color(colour, alpha * left))


## Row `r`'s chain: links along its way, flat and on edge by turns, bowed while the ball is over.
func _put_chain(r: int, alpha: float) -> void:
	var from: int = r * CHAIN
	var outline := Color(Palette.OUTLINE, alpha)
	var length: float = 0.0
	for n in _points[r] - 1:
		length += _chain[from + n].distance_to(_chain[from + n + 1])
	# (No link under the ball.)
	var most: float = length - _radius[r]
	if most <= 0.0:
		return
	var run: float = LINK * 0.5
	var link: int = 0
	while run < most:
		var a: Vector2 = _along(from, _points[r], run - 1.0, length) + _bow[r] * sin(PI * clampf((run - 1.0) / length, 0.0, 1.0))
		var b: Vector2 = _along(from, _points[r], run + 1.0, length) + _bow[r] * sin(PI * clampf((run + 1.0) / length, 0.0, 1.0))
		var at: Vector2 = _snapped((a + b) * 0.5)
		var way: Vector2 = a.direction_to(b) * LINK_HALF
		var flat: bool = link % 2 == 0
		var wide: float = LINK_WIDE if flat else LINK_WIDE * 0.5
		_shapes.line(at - way * 1.2, at + way * 1.2, outline, wide + 1.6)
		_shapes.line(at - way * 0.85, at + way * 0.85, Color(_iron[2] if flat else _iron[1], alpha), wide)
		if flat:
			_shapes.line(at - way * 0.45, at + way * 0.45, outline, 1.4)
		# (A bowed chain is longer than its ends are apart: its links stand closer there.)
		run += LINK / maxf(a.distance_to(b) * 0.5, 1.0)
		link += 1


## The point `run` pixels along the chain whose `count` points start at `from`, `length` long in all.
func _along(from: int, count: int, run: float, length: float) -> Vector2:
	run = clampf(run, 0.0, length)
	for n in count - 1:
		var a: Vector2 = _chain[from + n]
		var piece: float = a.distance_to(_chain[from + n + 1])
		if run <= piece and piece > 0.0:
			return a.lerp(_chain[from + n + 1], run / piece)
		run -= piece
	return _chain[from + count - 1]


## Row `r`'s ball: its spikes, its iron, lit from the top left and glowing as it goes, and its rivets, turned as it has
## rolled.
func _put_ball(r: int, alpha: float) -> void:
	var c: Vector2 = _snapped(_at[r])
	var radius: float = _radius[r]
	var grown: float = radius / BALL
	var spike: float = SPIKE * grown
	var hot: float = _hot[r]
	var outline := Color(Palette.OUTLINE, alpha)
	var bone := Color(_bone[2].lerp(_colour[r].lerp(Palette.WHITE_HOT, 0.6), hot), alpha)
	for n in SPIKES:
		var way: Vector2 = Vector2.from_angle(_rolled[r] + TAU * n / SPIKES)
		_shapes.line(c + way * radius * 0.8, c + way * (radius + spike * 0.5), outline, 5.6 * grown + 1.0)
		_shapes.line(c + way * radius * 0.8, c + way * (radius + spike + 1.0), outline, 2.6 * grown + 1.0)
	for n in SPIKES:
		var way: Vector2 = Vector2.from_angle(_rolled[r] + TAU * n / SPIKES)
		_shapes.line(c + way * radius * 0.8, c + way * (radius + spike * 0.45), bone, 3.8 * grown)
		_shapes.line(c + way * radius * 0.8, c + way * (radius + spike), bone, 1.6 * grown)
	_shapes.round_at(c, radius + 1.0, outline)
	_shapes.round_at(c, radius, Color(_iron[0].lerp(_colour[r], hot * 0.55), alpha))
	_shapes.round_at(c - Vector2(0.09, 0.11) * radius, radius * 0.82, Color(_iron[1].lerp(_colour[r], hot * 0.4), alpha))
	_shapes.round_at(c - Vector2(0.28, 0.32) * radius, radius * 0.36, Color(_iron[2].lerp(_colour[r].lerp(Palette.WHITE_HOT, 0.7), hot * 0.7), alpha))
	for n in RIVETS:
		_shapes.round_at(c + Vector2.from_angle(_rolled[r] + TAU * n / RIVETS) * radius * 0.56, 1.3 * grown, outline)


## On the art's pixels (2 a world unit), crisp.
static func _snapped(at: Vector2) -> Vector2:
	return (at * 2.0).round() * 0.5


## How many balls it draws, those fading out too; where row `r`'s is drawn and how big; and how many marks its furrows have
## (tests).
func drawn() -> int:
	return _id.size() - _id.count(-1)


func drawn_at(r: int) -> Vector2:
	return _at[r]


func drawn_radius(r: int) -> float:
	return _radius[r]


func furrow_marks() -> int:
	return _furrows
