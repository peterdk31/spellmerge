class_name EntranceLook
extends Node2D
## The ground a boss comes out of (`BossEntrance`): broken earth with a faint light in it while the
## boss lies asleep; as it comes the ground cracks round it and its earth is pushed up, and wisps of
## light are drawn in to it from all round; light seeps out of the props that lend it
## (`PropBase.lends_light`) and streams along the ground into it, while the room's own lights burn low
## and the screen shakes (`shake`, `hush`), each in the stage its data names. Once it stands the ground closes again. The body itself is
## its own parts' to draw (`BodyPart.comes`, gameplay/actor/README.md). It plays each stage's cue as
## the stage begins.
##
## All of it is drawn from the body's state (`BodyView.spawn_share`), never from an event, so a machine
## that joins or a snapshot restored in the middle of one draws it as it is; only the cues need the
## moment itself seen. Feel steps it once a frame. View only.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## The cracks round it, each of this many pieces; the clods on its rim; the wisps.
const CRACKS: int = 9
const CRACK_PIECES: int = 5
const CLODS: int = 22
const WISPS: int = 34
## The share of the ground that is broken while it is asleep, the seconds of a breath of its light,
## and the hole's share of the broken ground.
const ASLEEP_BROKEN: float = 0.36
const BREATH: float = 3.4
const HOLE: float = 0.42
## The light on the floor round it: how bright its middle is, and how far it reaches at least (px).
const GLOW_STRENGTH: float = 0.4
const GLOW_LEAST: float = 27.0
## The floor is seen from above and in front: what lies on it is this much lower than wide.
const FLAT: float = 0.5
## The share of the entrance by which the ground is all broken, and the seconds it closes in after.
const BROKEN_BY: float = 0.4
const CLOSES: float = 1.6
## A wisp's way in as a share of its stage, how far it swings on the way (px), and where on the body it
## ends (px above the floor).
const WISP_WAY: float = 0.42
const WISP_SWING: float = 26.0
const WISP_TAIL: int = 5
const WISP_GAP: float = 0.022
const WISP_LOW: float = 8.0
const WISP_HIGH: float = 74.0
## The light lent it: the most props it is taken from, how much later the farthest of them wakes and
## how long a mote is on its way (shares of the stage), the motes from each and each one's tail, how
## far they wander (px), the pool of light at a prop (px) and how bright it is.
const LENDERS: int = 24
const LENT_LATE: float = 0.3
const LENT_WAY: float = 0.5
const LENT_MOTES: int = 8
const LENT_TAIL: int = 7
const LENT_GAP: float = 0.02
const LENT_WANDER: float = 9.0
const LENT_POOL: float = 36.0
const LENT_BRIGHT: float = 1.0
## How much the light it was lent adds to the ground's glow and its reach, until it is spent on the
## stage its wisps come in.
const FED_GLOW: float = 0.45
const FED_REACH: float = 0.7
## The share of its stage the room's lights take to burn low and to come back, how often they flicker
## then (a second) and by how much.
const HUSH_ENDS: float = 0.12
const HUSH_BEAT: float = 11.0
const HUSH_FLICKER: float = 0.4
## How high the clods hop as the ground shakes at its hardest (px).
const HOP: float = 3.0
## A stage begun longer ago than this (s) as the body is first seen plays no cue.
const MISSED: float = 0.1

## Plays a cue: (cue: StringName, actor: int, at: Vector2). Set by Feel.
var play_cue: Callable = Callable()
## Shakes the screen: (at: Vector2, trauma: float). Burns the room's lights low for a frame: (at: Vector2, reach:
## float, amount: float). Set by Feel.
var shake: Callable = Callable()
var hush: Callable = Callable()
## The room's floor's shades (light, base, shadow), set as a room is entered.
var floor_shades: PackedColorArray = SpawnLook.NO_FLOOR

## One body's ground.
class Ground:
	extends RefCounted
	var entrance: BossEntrance = null
	var at: Vector2 = Vector2.ZERO
	## Seconds into the entrance; how much of the ground is left (1: all, closing once it stands).
	var into: float = 0.0
	var left: float = 1.0
	## The stages whose cue played, a bit each.
	var played: int = 0
	var seen: int = 0
	## How hard the ground shakes now (0 to 1), and where its light is lent from (found as it wakes).
	var tremor: float = 0.0
	var lenders: PackedVector2Array = PackedVector2Array()
	var asked: bool = false

## The light on the floor, one picture for every ground.
var _glow: GradientTexture2D = _pool()
## The grounds, by their bodies' instance ids; the frame's number and the look's clock.
var _grounds: Dictionary[int, Ground] = {}
var _ids: PackedInt32Array = PackedInt32Array()
var _frame: int = 0
var _clock: float = 0.0
## What is drawn over the bodies: the wisps.
var _air: Node2D = Node2D.new()


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)
	_air.name = "Wisps"
	_air.draw.connect(_draw_air)
	add_child(_air)


## Where the wisps are drawn (over the room's light).
func set_air_z(z: int) -> void:
	_air.z_as_relative = false
	_air.z_index = z


## Every body on its way in as `actor_table` has it now, `delta` seconds after the last frame.
func step(actor_table: ActorsScript, delta: float) -> void:
	_clock += delta
	_frame += 1
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table != null:
		var flags: PackedByteArray = table.body_flags
		var count: int = table.open_ids(_ids)
		for n in count:
			if flags[_ids[n]] & ActorsScript.FLAG_SPAWNING == 0:
				continue
			var body := table.node_of(_ids[n]) as Actor
			if body != null and is_entering(body) and body.is_inside_tree():
				_follow(body)
				_stir(_grounds[body.get_instance_id()], table, count)
	if _grounds.is_empty():
		return
	var closed: int = 0
	for key: int in _grounds:
		var ground: Ground = _grounds[key]
		if ground.seen != _frame:
			ground.left -= delta / CLOSES
			if ground.left <= 0.0:
				closed = key
	# One a frame at most (a second waits a frame, closed and drawn as nothing).
	if closed != 0:
		_grounds.erase(closed)
	queue_redraw()
	_air.queue_redraw()


## Whether `body` comes in by its entrance: then its own parts draw it, not a spawn style's motion.
static func is_entering(body: Actor) -> bool:
	return body.seen.is_spawning() and body.seen.spawn_style == BossEntrance.STYLE and body.data != null and body.data.entrance != null


func _follow(body: Actor) -> void:
	var key: int = body.get_instance_id()
	var into: float = body.seen.spawn_share() * body.data.entrance.seconds
	var ground: Ground = _grounds.get(key)
	if ground == null:
		ground = Ground.new()
		ground.entrance = body.data.entrance
		_grounds[key] = ground
		for at in ground.entrance.stages.size():
			if ground.entrance.stages[at].from < into - MISSED:
				ground.played |= 1 << at
	ground.at = BodyView.drawn_of(body)
	ground.into = into
	ground.left = 1.0
	ground.seen = _frame
	if into <= 0.0 or not play_cue.is_valid():
		return
	for at in ground.entrance.stages.size():
		var stage: EntranceStage = ground.entrance.stages[at]
		if ground.played & (1 << at) == 0 and into >= stage.from:
			ground.played |= 1 << at
			if stage.cue != &"":
				play_cue.call(stage.cue, body.id, ground.at)


## Another world stands: none of the last one's grounds is drawn on over it.
func clear() -> void:
	_grounds.clear()
	queue_redraw()
	_air.queue_redraw()


## A light's soft pool: whole in its middle, nothing at its edge.
static func _pool() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var pool := GradientTexture2D.new()
	pool.gradient = fade
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1.0, 0.5)
	return pool


## What its stages do to the world round it this frame: the shake, the room's lights, the lenders found.
func _stir(ground: Ground, table: ActorsView, count: int) -> void:
	ground.tremor = 0.0
	if ground.into <= 0.0:
		return
	var entrance: BossEntrance = ground.entrance
	if not ground.asked:
		ground.asked = true
		if entrance.lent_in != &"":
			_find_lenders(ground, table, count)
	for stage in entrance.stages:
		if stage.shake > 0.0:
			ground.tremor = maxf(ground.tremor, stage.shake * stage.swell(ground.into))
	if ground.tremor > 0.0 and shake.is_valid():
		shake.call(ground.at, ground.tremor)
	var dimmed: EntranceStage = entrance.stage(entrance.dims_in)
	if dimmed != null and hush.is_valid():
		var flicker: float = 1.0 - HUSH_FLICKER * _roll(int(_clock * HUSH_BEAT), 31)
		hush.call(ground.at, entrance.dims_from, entrance.dims * dimmed.swell(ground.into, HUSH_ENDS) * flicker)


func _find_lenders(ground: Ground, table: ActorsView, count: int) -> void:
	for n in count:
		var body := table.node_of(_ids[n]) as Actor
		if body == null or body.prop == null or not body.prop.lends_light:
			continue
		var at: Vector2 = BodyView.drawn_of(body)
		var far: float = at.distance_to(ground.at)
		if far > ground.entrance.lent_from:
			continue
		if ground.lenders.size() < LENDERS:
			ground.lenders.append(at)
			continue
		# The nearest are kept.
		var farthest: int = 0
		for lender in LENDERS:
			if ground.lenders[lender].distance_to(ground.at) > ground.lenders[farthest].distance_to(ground.at):
				farthest = lender
		if far < ground.lenders[farthest].distance_to(ground.at):
			ground.lenders[farthest] = at


## How far through its own lending the prop at `from` is (below 0: not yet; the near ones first).
static func _lent(ground: Ground, stage: EntranceStage, from: Vector2) -> float:
	var late: float = LENT_LATE * clampf(from.distance_to(ground.at) / ground.entrance.lent_from, 0.0, 1.0)
	return ((ground.into - stage.from) / maxf(stage.to - stage.from, 0.001) - late) / (1.0 - LENT_LATE)


## Where the props that lend `body` their light are (tests).
func lenders_of(body: Actor) -> PackedVector2Array:
	var ground: Ground = _grounds.get(body.get_instance_id())
	return ground.lenders if ground != null else PackedVector2Array()


## How many bodies' grounds it draws (tests).
func drawn() -> int:
	return _grounds.size()


## The cues of `body`'s stages played so far, a bit a stage (tests).
func played(body: Actor) -> int:
	var ground: Ground = _grounds.get(body.get_instance_id())
	return ground.played if ground != null else 0


func _draw() -> void:
	for key: int in _grounds:
		_draw_ground(_grounds[key])


## The cracks with the light in them, the hole and the earth pushed up round it.
func _draw_ground(ground: Ground) -> void:
	var entrance: BossEntrance = ground.entrance
	var broken: float = smoothstep(0.0, 1.0, entrance.came(entrance.breaks_in, ground.into)) if entrance.breaks_in != &"" else smoothstep(0.0, BROKEN_BY, ground.into / entrance.seconds)
	var closing: float = smoothstep(0.0, 1.0, ground.left)
	var wide: float = entrance.ground * lerpf(ASLEEP_BROKEN, 1.0, broken) * closing
	if wide < 1.0:
		return
	var light: PackedColorArray = Palette.shades_of(entrance.accent)
	var breath: float = 0.5 - 0.5 * cos(_clock * TAU / BREATH)
	var glow: float = lerpf(0.55 + 0.45 * breath, 1.0, broken) * closing
	# The light in the ground, soft on the floor round it.
	var fed: float = 0.0
	if not ground.lenders.is_empty():
		fed = smoothstep(0.3, 1.0, entrance.came(entrance.lent_in, ground.into)) * closing
		if entrance.wisps_in != &"":
			fed *= 1.0 - smoothstep(0.3, 1.0, entrance.came(entrance.wisps_in, ground.into))
	_draw_pool(ground.at, maxf(wide * (1.7 + FED_REACH * fed), GLOW_LEAST * closing), Color(light[1], (GLOW_STRENGTH + FED_GLOW * fed) * glow))
	if not ground.lenders.is_empty() and ground.left >= 1.0:
		var lent: EntranceStage = entrance.stage(entrance.lent_in)
		for from in ground.lenders:
			var through: float = _lent(ground, lent, from)
			var lit: float = smoothstep(0.0, 0.3, through) * (1.0 - smoothstep(0.6, 1.0, through))
			if lit > 0.0:
				_draw_pool(from, LENT_POOL * lerpf(0.6, 1.0, lit), Color(light[1], LENT_BRIGHT * lit))
	for crack in CRACKS:
		_draw_crack(ground.at, crack, wide, light, glow)
	var hole: float = maxf(wide * HOLE, 2.0)
	_oval(ground.at, hole, floor_shades[2].darkened(SpawnLook.MARK_DARKEN + 0.2))
	_oval(ground.at, hole * 0.6, Color(light[0].lerp(light[2], fed * 0.8), lerpf(0.55, 0.95, fed) * glow))
	for clod in CLODS:
		var turn: float = (float(clod) + _roll(clod, 1) * 0.8) / float(CLODS) * TAU
		var far: float = hole * (1.0 + 0.35 * _roll(clod, 2)) + 0.5
		var size: float = roundf(lerpf(1.0, 3.5, _roll(clod, 3)) * lerpf(0.7, 1.0, broken) * closing * 2.0) * 0.5
		if size <= 0.0:
			continue
		# Pushed up as the ground breaks, settling.
		var up: float = 2.0 * broken * _roll(clod, 4) * closing + HOP * ground.tremor * absf(sin(_clock * lerpf(11.0, 17.0, _roll(clod, 5)) + float(clod)))
		var at: Vector2 = ((ground.at + Vector2(cos(turn) * far, sin(turn) * far * FLAT - up)) * 2.0).round() * 0.5
		draw_rect(Rect2(at.x - size * 0.5, at.y, size, size * 0.75), floor_shades[2])
		draw_rect(Rect2(at.x - size * 0.5, at.y - size * 0.5, size, size * 0.6), floor_shades[1])
		draw_rect(Rect2(at.x - size * 0.5, at.y - size * 0.5, size, 0.5), floor_shades[0])


## One crack out from the middle: a jagged line thinning outward, dark, its light deep in it.
func _draw_crack(from: Vector2, crack: int, wide: float, light: PackedColorArray, glow: float) -> void:
	var turn: float = (float(crack) + 0.6 * _roll(crack, 11)) / float(CRACKS) * TAU
	var long: float = wide * lerpf(0.75, 1.35, _roll(crack, 12))
	var last: Vector2 = from
	for piece in range(1, CRACK_PIECES + 1):
		var share: float = float(piece) / float(CRACK_PIECES)
		var bent: float = turn + (_roll(crack * CRACK_PIECES + piece, 13) - 0.5) * 0.75 * share
		var at: Vector2 = from + Vector2(cos(bent), sin(bent) * FLAT) * long * share
		var thick: float = lerpf(2.5, 0.6, share)
		draw_line(last, at, floor_shades[2].darkened(SpawnLook.MARK_DARKEN), thick)
		draw_line(last, at, Color(light[1], glow * (1.0 - share) * 0.9), thick * 0.45)
		last = at


## Every ground's wisps: each rises out of the floor somewhere round it and swings in to the body, the
## first to what forms first (high), the last to its hem.
func _draw_air() -> void:
	for key: int in _grounds:
		var ground: Ground = _grounds[key]
		if not ground.lenders.is_empty() and ground.left >= 1.0:
			_draw_lent(ground)
		var stage: EntranceStage = ground.entrance.stage(ground.entrance.wisps_in)
		if stage == null or ground.into <= 0.0:
			continue
		var light: PackedColorArray = Palette.shades_of(ground.entrance.accent)
		var share: float = (ground.into - stage.from) / maxf(stage.to - stage.from, 0.001)
		for wisp in WISPS:
			var order: float = float(wisp) / float(WISPS)
			# The first set out before the stage, so the last have come as it ends.
			var way: float = (share - order * (1.0 - WISP_WAY)) / WISP_WAY
			if way <= 0.0:
				continue
			for part in WISP_TAIL:
				var there: float = way - WISP_GAP * float(part)
				if there <= 0.0:
					break
				# Its tail comes in after it.
				if there >= 1.0:
					continue
				var shown: float = smoothstep(0.0, 0.12, there) * (1.0 - 0.18 * float(part))
				var size: float = (2.0 if wisp % 3 == 0 else 1.5) - 0.25 * float(part)
				var at: Vector2 = (_wisp_at(ground, wisp, order, there) * 2.0).round() * 0.5
				_air.draw_rect(Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), Color(light[2] if part < 2 else light[1], shown))


## The light on its way: from each prop that lends it, motes with a tail winding along the ground into
## the hole.
func _draw_lent(ground: Ground) -> void:
	var stage: EntranceStage = ground.entrance.stage(ground.entrance.lent_in)
	var light: PackedColorArray = Palette.shades_of(ground.entrance.accent)
	for lender in ground.lenders.size():
		var from: Vector2 = ground.lenders[lender]
		var through: float = _lent(ground, stage, from)
		if through <= 0.0 or through >= 1.0 + LENT_WAY * LENT_GAP * float(LENT_TAIL):
			continue
		var side: Vector2 = (ground.at - from).orthogonal().normalized()
		for mote in LENT_MOTES:
			var n: int = lender * LENT_MOTES + mote
			var way: float = (through - float(mote) / float(LENT_MOTES) * (1.0 - LENT_WAY)) / LENT_WAY
			if way <= 0.0:
				continue
			for part in LENT_TAIL:
				var there: float = way - LENT_GAP * float(part)
				if there <= 0.0:
					break
				if there >= 1.0:
					continue
				var gone: float = there * there * (2.0 - there)
				var wander: float = LENT_WANDER * sin(gone * TAU * 1.5 + _roll(n, 41) * TAU) * sin(there * PI)
				var at: Vector2 = ((from.lerp(ground.at, gone) + side * wander) * 2.0).round() * 0.5
				var size: float = (2.5 if mote % 3 == 0 else 2.0) - 0.25 * float(part)
				var shown: float = smoothstep(0.0, 0.15, there) * (1.0 - smoothstep(0.93, 1.0, there)) * (1.0 - float(part) / float(LENT_TAIL))
				_air.draw_rect(Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), Color(light[2] if part < 2 else light[1], shown))


## A soft pool of light on the floor, `wide` px each way round `at`.
func _draw_pool(at: Vector2, wide: float, colour: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2(wide, wide * FLAT), Vector2(wide, wide * FLAT) * 2.0), false, colour)


static func _wisp_at(ground: Ground, wisp: int, order: float, way: float) -> Vector2:
	var turn: float = _roll(wisp, 21) * TAU
	var far: float = ground.entrance.wisps_from * lerpf(0.45, 1.0, _roll(wisp, 22))
	var out := Vector2(cos(turn), sin(turn))
	var from: Vector2 = ground.at + Vector2(out.x, out.y * 0.7) * far
	var to: Vector2 = ground.at + Vector2((_roll(wisp, 23) - 0.5) * lerpf(14.0, 44.0, order), -lerpf(WISP_HIGH, WISP_LOW, order))
	# Slow out of the ground, quick at the end, swinging round on the way.
	var gone: float = way * way * (2.0 - way)
	var swing: float = (1.0 if _roll(wisp, 24) > 0.5 else -1.0) * WISP_SWING * sin(way * PI)
	return from.lerp(to, gone) + Vector2(-out.y, out.x * 0.6) * swing + Vector2(0.0, -14.0 * sin(way * PI))


## A flat oval `wide` px each way round `at`, row by row.
func _oval(at: Vector2, wide: float, colour: Color) -> void:
	var high: float = wide * FLAT
	var y: float = -high + 0.25
	while y < high:
		var half: float = roundf(wide * sqrt(maxf(1.0 - (y / high) * (y / high), 0.0)) * 2.0) * 0.5
		draw_rect(Rect2(at.x - half, at.y + y, half * 2.0, 0.5), colour)
		y += 0.5


## A number in 0 to 1 of its own for `n` and what it is for: the same every time.
static func _roll(n: int, what: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + float(what) * 78.233) * 43758.5453, 1.0)
