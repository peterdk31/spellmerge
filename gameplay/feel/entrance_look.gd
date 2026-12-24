class_name EntranceLook
extends Node2D
## The ground a boss comes out of (`BossEntrance`), or goes down into for good (`BossBurial`; the same
## backwards: the light in it goes out to the props, the ground breaks under it, takes it and closes).
## Coming: broken earth with a faint light in it while the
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
## A crater in loose sand: how far in its rim goes (a share of it), how high the rim stands (px), and how much
## darker than the floor its slope and its wet middle are.
const RIM: float = 0.8
const RIM_HIGH: float = 2.0
const SLOPE_DARK: float = 0.22
const WET_DARK: float = 0.42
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
## How far under the floor's line what lies against a buried body reaches (px).
const MOUND_UNDER: float = 5.0
## Its shade: it is drawn with the air, over the room's dark.
const MOUND_SHADE: Color = Color(0.62, 0.62, 0.74)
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
	var passage: GroundPassage = null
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


## Every body on its way in as `actor_table` has it now, and every one of `burials` on its way down,
## `delta` seconds after the last frame.
func step(actor_table: ActorsScript, delta: float, burials: Burials = null) -> void:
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
				_stir(_follow(body), table, count)
		if burials != null:
			for one in burials.going:
				_stir(_follow_at(one.key, ActorsScript.NONE, one.burial, one.grave, one.into), table, count)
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


func _follow(body: Actor) -> Ground:
	var entrance: BossEntrance = body.data.entrance
	return _follow_at(body.get_instance_id(), body.id, entrance, BodyView.drawn_of(body), body.seen.spawn_share() * entrance.seconds)


## The ground of the body `key` (actor `actor`; NONE: a dead one) at `at`, `into` seconds into `passage`; its stages' cues.
func _follow_at(key: int, actor: int, passage: GroundPassage, at: Vector2, into: float) -> Ground:
	var ground: Ground = _grounds.get(key)
	if ground == null or ground.passage != passage:
		ground = Ground.new()
		ground.passage = passage
		_grounds[key] = ground
		for n in passage.stages.size():
			if passage.stages[n].from < into - MISSED:
				ground.played |= 1 << n
	ground.at = at
	ground.into = into
	ground.left = 1.0
	ground.seen = _frame
	if into <= 0.0 or not play_cue.is_valid():
		return ground
	for n in passage.stages.size():
		var stage: EntranceStage = passage.stages[n]
		if ground.played & (1 << n) == 0 and into >= stage.from:
			ground.played |= 1 << n
			if stage.cue != &"":
				play_cue.call(stage.cue, actor, at)
	return ground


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
	var passage: GroundPassage = ground.passage
	if not ground.asked:
		ground.asked = true
		if passage.lent_in != &"":
			_find_lenders(ground, table, count)
	for stage in passage.stages:
		if stage.shake > 0.0:
			ground.tremor = maxf(ground.tremor, stage.shake * stage.swell(ground.into))
	if ground.tremor > 0.0 and shake.is_valid():
		shake.call(ground.at, ground.tremor)
	var dimmed: EntranceStage = passage.stage(passage.dims_in)
	if dimmed != null and hush.is_valid():
		var flicker: float = 1.0 - HUSH_FLICKER * roll(int(_clock * HUSH_BEAT), 31)
		hush.call(ground.at, passage.dims_from, passage.dims * dimmed.swell(ground.into, HUSH_ENDS) * flicker)


func _find_lenders(ground: Ground, table: ActorsView, count: int) -> void:
	for n in count:
		var body := table.node_of(_ids[n]) as Actor
		if body == null or body.prop == null or not body.prop.lends_light:
			continue
		var at: Vector2 = BodyView.drawn_of(body)
		var far: float = at.distance_to(ground.at)
		if far > ground.passage.lent_from:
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
	var late: float = LENT_LATE * clampf(from.distance_to(ground.at) / ground.passage.lent_from, 0.0, 1.0)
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
	var passage: GroundPassage = ground.passage
	if passage.ground <= 0.0:
		return
	var down: bool = passage.goes_down()
	var broken: float = smoothstep(0.0, 1.0, passage.share(passage.breaks_in, ground.into)) if passage.breaks_in != &"" else smoothstep(0.0, BROKEN_BY, ground.into / passage.seconds)
	var closing: float = smoothstep(0.0, 1.0, ground.left)
	var wide: float = passage.ground * lerpf(0.0 if down else ASLEEP_BROKEN, 1.0, broken) * closing
	if wide < 1.0 and not down:
		return
	if passage.crater:
		_draw_crater(ground, wide, broken * closing)
		return
	var light: PackedColorArray = Palette.shades_of(passage.accent)
	var breath: float = 0.5 - 0.5 * cos(_clock * TAU / BREATH)
	var glow: float = lerpf(0.0 if down else 0.55 + 0.45 * breath, 1.0, broken) * closing
	# The light in the ground, soft on the floor round it.
	var fed: float = 0.0
	if not ground.lenders.is_empty():
		var lent_by: float = passage.share(passage.lent_in, ground.into)
		var wisps_by: float = passage.share(passage.wisps_in, ground.into) if passage.wisps_in != &"" else 0.0
		if down:
			# What came out of the body lies in the ground until the props have it.
			fed = smoothstep(0.0, 0.7, wisps_by) * (1.0 - smoothstep(0.2, 1.0, lent_by)) * closing
		else:
			fed = smoothstep(0.3, 1.0, lent_by) * closing * (1.0 - smoothstep(0.3, 1.0, wisps_by))
	_draw_pool(ground.at, maxf(wide * (1.7 + FED_REACH * fed), GLOW_LEAST * closing), Color(light[1], GLOW_STRENGTH * glow + FED_GLOW * fed * (1.0 if down else glow)))
	if not ground.lenders.is_empty() and ground.left >= 1.0:
		var lent: EntranceStage = passage.stage(passage.lent_in)
		for from in ground.lenders:
			var through: float = _lent(ground, lent, from)
			# Lit as it gives; or, given back to, from the first mote's coming.
			var lit: float = smoothstep(LENT_WAY, 0.8, through) * (1.0 - smoothstep(0.9, 1.3, through)) if down else smoothstep(0.0, 0.3, through) * (1.0 - smoothstep(0.6, 1.0, through))
			if lit > 0.0:
				_draw_pool(from, LENT_POOL * lerpf(0.6, 1.0, lit), Color(light[1], LENT_BRIGHT * lit))
	if wide < 1.0:
		return
	for crack in CRACKS:
		_draw_crack(ground.at, crack, wide, light, glow)
	var hole: float = maxf(wide * HOLE, 2.0)
	_oval(ground.at, hole, floor_shades[2].darkened(SpawnLook.MARK_DARKEN + 0.2))
	_oval(ground.at, hole * 0.6, Color(light[0].lerp(light[2], fed * 0.8), lerpf(0.55, 0.95, fed) * glow))
	_draw_clods(ground, hole, broken, closing)


## A crater in loose sand, `wide` px each way, `much` of it dug: its rim thrown up all round, the sand in it wet.
func _draw_crater(ground: Ground, wide: float, much: float) -> void:
	var up := Vector2(0.0, -RIM_HIGH * much)
	_oval(ground.at + Vector2(0.0, 1.0), wide, floor_shades[2])
	_oval(ground.at + up * 0.5, wide * 0.98, floor_shades[1])
	_oval(ground.at + up, wide * 0.95, floor_shades[0])
	_oval(ground.at + up * 0.5, wide * RIM, floor_shades[1].darkened(SLOPE_DARK))
	_oval(ground.at + Vector2(0.0, 1.0), wide * RIM * 0.72, floor_shades[1].darkened(WET_DARK))
	_draw_clods(ground, wide * 0.92, much, smoothstep(0.0, 1.0, ground.left))


## The earth pushed up on the edge of a hole `hole` px wide each way.
func _draw_clods(ground: Ground, hole: float, broken: float, closing: float) -> void:
	for clod in CLODS:
		var turn: float = (float(clod) + roll(clod, 1) * 0.8) / float(CLODS) * TAU
		var far: float = hole * (1.0 + 0.35 * roll(clod, 2)) + 0.5
		var size: float = roundf(lerpf(1.0, 3.5, roll(clod, 3)) * lerpf(0.7, 1.0, broken) * closing * 2.0) * 0.5
		if size <= 0.0:
			continue
		# Pushed up as the ground breaks, settling.
		var up: float = 2.0 * broken * roll(clod, 4) * closing + HOP * ground.tremor * absf(sin(_clock * lerpf(11.0, 17.0, roll(clod, 5)) + float(clod)))
		var at: Vector2 = ((ground.at + Vector2(cos(turn) * far, sin(turn) * far * FLAT - up)) * 2.0).round() * 0.5
		clod(self, at, size, floor_shades)


## One crack out from the middle: a jagged line thinning outward, dark, its light deep in it.
func _draw_crack(from: Vector2, crack: int, wide: float, light: PackedColorArray, glow: float) -> void:
	var turn: float = (float(crack) + 0.6 * roll(crack, 11)) / float(CRACKS) * TAU
	var long: float = wide * lerpf(0.75, 1.35, roll(crack, 12))
	var last: Vector2 = from
	for piece in range(1, CRACK_PIECES + 1):
		var share: float = float(piece) / float(CRACK_PIECES)
		var bent: float = turn + (roll(crack * CRACK_PIECES + piece, 13) - 0.5) * 0.75 * share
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
		_draw_mound(ground)
		var stage: EntranceStage = ground.passage.stage(ground.passage.wisps_in)
		if stage == null or ground.into <= 0.0:
			continue
		var light: PackedColorArray = Palette.shades_of(ground.passage.accent)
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


## What lies against the body in the ground, over it: it sinks into the floor, spreading, as the ground breaks.
func _draw_mound(ground: Ground) -> void:
	if ground.passage.mound == null:
		return
	var gone: float = smoothstep(0.0, 1.0, ground.passage.share(ground.passage.breaks_in, ground.into))
	if gone >= 1.0:
		return
	var size: Vector2 = ArtDetail.size_of(ground.passage.mound) * Vector2(1.0 + 0.4 * gone, 1.0 - 0.7 * gone)
	var at: Vector2 = ground.at + Vector2(-size.x * 0.5, MOUND_UNDER - size.y)
	_air.draw_texture_rect(ground.passage.mound, Rect2(at, size), false, Color(MOUND_SHADE, 1.0 - gone))


## The light on its way: from each prop that lends it, motes with a tail winding along the ground into
## the hole.
func _draw_lent(ground: Ground) -> void:
	var stage: EntranceStage = ground.passage.stage(ground.passage.lent_in)
	var light: PackedColorArray = Palette.shades_of(ground.passage.accent)
	for lender in ground.lenders.size():
		var from: Vector2 = ground.lenders[lender]
		var through: float = _lent(ground, stage, from)
		if through <= 0.0 or through >= 1.0 + LENT_WAY * LENT_GAP * float(LENT_TAIL):
			continue
		var down: bool = ground.passage.goes_down()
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
				var wander: float = LENT_WANDER * sin(gone * TAU * 1.5 + roll(n, 41) * TAU) * sin(there * PI)
				var at: Vector2 = ((from.lerp(ground.at, 1.0 - gone if down else gone) + side * wander) * 2.0).round() * 0.5
				var size: float = (2.5 if mote % 3 == 0 else 2.0) - 0.25 * float(part)
				var shown: float = smoothstep(0.0, 0.15, there) * (1.0 - smoothstep(0.93, 1.0, there)) * (1.0 - float(part) / float(LENT_TAIL))
				_air.draw_rect(Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), Color(light[2] if part < 2 else light[1], shown))


## A soft pool of light on the floor, `wide` px each way round `at`.
func _draw_pool(at: Vector2, wide: float, colour: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2(wide, wide * FLAT), Vector2(wide, wide * FLAT) * 2.0), false, colour)


## Where a wisp is, `way` on its way in to the body; or out of it, down into the ground, its hem's first.
static func _wisp_at(ground: Ground, wisp: int, order: float, way: float) -> Vector2:
	if ground.passage.goes_down():
		var out_of: Vector2 = ground.at + Vector2((roll(wisp, 23) - 0.5) * lerpf(48.0, 18.0, order), -lerpf(WISP_LOW, WISP_HIGH, order))
		var into_it: Vector2 = ground.at + Vector2((roll(wisp, 21) - 0.5) * 26.0, (roll(wisp, 22) - 0.5) * 12.0)
		var round_it: float = (1.0 if roll(wisp, 24) > 0.5 else -1.0) * WISP_SWING * sin(way * PI)
		return out_of.lerp(into_it, way * way) + Vector2(round_it, 0.0)
	var turn: float = roll(wisp, 21) * TAU
	var far: float = ground.passage.wisps_from * lerpf(0.45, 1.0, roll(wisp, 22))
	var out := Vector2(cos(turn), sin(turn))
	var from: Vector2 = ground.at + Vector2(out.x, out.y * 0.7) * far
	var to: Vector2 = ground.at + Vector2((roll(wisp, 23) - 0.5) * lerpf(14.0, 44.0, order), -lerpf(WISP_HIGH, WISP_LOW, order))
	# Slow out of the ground, quick at the end, swinging round on the way.
	var gone: float = way * way * (2.0 - way)
	var swing: float = (1.0 if roll(wisp, 24) > 0.5 else -1.0) * WISP_SWING * sin(way * PI)
	return from.lerp(to, gone) + Vector2(-out.y, out.x * 0.6) * swing + Vector2(0.0, -14.0 * sin(way * PI))


## A clod of earth `size` px across at `at` on `on`, in `shades` (light, base, shadow).
static func clod(on: CanvasItem, at: Vector2, size: float, shades: PackedColorArray) -> void:
	on.draw_rect(Rect2(at.x - size * 0.5, at.y, size, size * 0.75), shades[2])
	on.draw_rect(Rect2(at.x - size * 0.5, at.y - size * 0.5, size, size * 0.6), shades[1])
	on.draw_rect(Rect2(at.x - size * 0.5, at.y - size * 0.5, size, 0.5), shades[0])


## A flat oval `wide` px each way round `at`, row by row.
func _oval(at: Vector2, wide: float, colour: Color) -> void:
	var high: float = wide * FLAT
	var y: float = -high + 0.25
	while y < high:
		var half: float = roundf(wide * sqrt(maxf(1.0 - (y / high) * (y / high), 0.0)) * 2.0) * 0.5
		draw_rect(Rect2(at.x - half, at.y + y, half * 2.0, 0.5), colour)
		y += 0.5


## A number in 0 to 1 of its own for `n` and what it is for: the same every time.
static func roll(n: int, what: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + float(what) * 78.233) * 43758.5453, 1.0)
