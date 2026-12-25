class_name CoilPart
extends BodyPart
## A great spring of metal on a body: a staff's curl, wound round its head. It is no picture but is drawn as it bends:
## a round tube along a chain of joints, each on a spring of its own, in its metal's three shades by the light from the
## upper left, with what sits on it (leaves, studs, a gem) riding along.
##
## - `wound`, `undone`: the line it lies in, from where it is held to its free end (px from its pivot): as it is made,
##   and once it has come undone. Between them it bends as a spring does, joint by joint, and past them too.
## - `thick`: half its width along it (px).
## - Its body's gestures wind it tighter and let it spring open (`CoilGesture`); a daze has it sag (`sags`); a body that
##   swings leaves its free end behind (`trails`).
## - From the phase whose look says so (`PhaseLook.undoes` names this part) it comes undone for good, `opens_after`
##   seconds into it: the loosening runs from its held end to its free one, which whips over and settles, and its
##   leaves and studs fly off. After a snapshot it hangs undone at once.
## - Before that some leaves may go one by one as it strains (`leaves_go`). As it opens it may whip out straight and
##   once round its body (`whips_for`, `whips_round`, `whips_out`), and send a gust through the room (`gust`, `Gusts`).
## - `takes_element`: while its body holds a copied spell (`BodyPose.copied`) it takes on the colour of its element.
##
## Drawn only, as every part. One draw call for the whole tube. Nothing here allocates but as it is made.

@export var wound: PackedVector2Array = PackedVector2Array()
@export var undone: PackedVector2Array = PackedVector2Array()
@export var thick: PackedFloat32Array = PackedFloat32Array([8.0, 4.0])
@export var dark: Color = Color.DIM_GRAY
@export var base: Color = Color.GRAY
@export var light: Color = Color.WHITE
@export var outline: Color = Color(0.1, 0.08, 0.12)
## How far it hangs open while its body is dazed (as `CoilGesture.springs`).
@export var sags: float = 0.4
## How far its free end stays behind as its body swings and leans (a share of the turn).
@export var trails: float = 0.5
@export var opens_after: float = 1.0
## The cue from its middle as it springs open for good (empty: none).
@export var opens_cue: StringName = &""
## Seconds into the phase that its leaves go at, the first of `leaves_at` first (those past the list: as it opens).
@export var leaves_go: PackedFloat32Array = PackedFloat32Array()
## As it opens it is out straight for so long (s; 0: it is not), goes so many times round its body meanwhile, and is
## drawn out by so much of its length.
## The cue as each of those goes, from where it sat (empty: none).
@export var leaf_cue: StringName = &""
@export_range(0.0, 3.0) var whips_for: float = 0.0
@export var whips_round: float = 1.0
@export var whips_out: float = 0.0
## How far the gust of it is felt (px; 0: none).
@export var gust: float = 0.0
@export var takes_element: bool = false
@export_group("On it")
@export var leaf: Texture2D = null
@export var stud: Texture2D = null
@export var gem: Texture2D = null
## Where each leaf, each stud and the gem sit along it (shares of its length), and where the gem has slid to once it is
## undone.
@export var leaves_at: PackedFloat32Array = PackedFloat32Array()
@export var studs_at: PackedFloat32Array = PackedFloat32Array()
@export_range(0.0, 1.0) var gem_at: float = 0.4
@export_range(0.0, 1.0) var gem_undone_at: float = 1.0

const RegistryScript := preload("res://core/registry/registry.gd")
const JOINTS: int = 28
## The rows of its round free end, past its last joint.
const CAP: int = 4
const ROWS: int = JOINTS + 1 + CAP
## The bands across it, from one edge to the other (outline, shadow, base, light, base, shadow): two points a row each.
const BANDS: int = 6
## A joint's spring (how hard it pulls, how much it is damped) at the held end and at the free one.
const HELD: Vector2 = Vector2(420.0, 26.0)
const FREE: Vector2 = Vector2(120.0, 7.5)
const SPRING_STEP: float = 1.0 / 90.0
const LONGEST: float = 1.0 / 20.0
## How long the loosening takes from end to end (s).
const RUNS: float = 0.4
## How fast it lets go there (shares of the way undone a second, all of it at its free end): it whips over.
const WHIPS: float = 19.0
## Where the light comes from, and how lit each band is from (tools/sprite_rules.py's own numbers).
const LIGHT_FROM: Vector3 = Vector3(-0.55, -0.62, 0.56)
const LIT_FROM: float = 0.8
const DARK_UNDER: float = 0.36
const EDGE: float = 0.55
## Undone, how far (radians, all along it) and how often a second it sways by itself.
const SWAYS: Vector2 = Vector2(0.16, 0.31)
const BREATHES: float = 0.012
## What flies off it: how fast (px/s), how it falls (px/s²), for how long (s), how fast it turns.
const FLIES: float = 150.0
const FALLS: float = 420.0
const FLIES_FOR: float = 0.9
const TURNS: float = 9.0
## The shares of a whip it straightens by and begins to fall back from, and how far its end trails (radians).
const STRAIGHT: Vector2 = Vector2(0.28, 0.62)
const LAGS: float = 1.1
## How far it takes on an element's colour, held and as its body winds up, and how fast (shares a second).
const TAKEN: Vector2 = Vector2(0.5, 0.95)
const TAKES: float = 3.0

## Each joint's heading as made and undone, its length at each, and how it bends now: its share of the way undone and
## how fast that changes.
var _heads: PackedFloat32Array = PackedFloat32Array()
var _loose_heads: PackedFloat32Array = PackedFloat32Array()
var _long: PackedFloat32Array = PackedFloat32Array()
var _loose_long: PackedFloat32Array = PackedFloat32Array()
var _bend: PackedFloat32Array = PackedFloat32Array()
var _bend_speed: PackedFloat32Array = PackedFloat32Array()
## Where each joint is and which way it goes (its own frame, px).
var _at: PackedVector2Array = PackedVector2Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _points: PackedVector2Array = PackedVector2Array()
var _colours: PackedColorArray = PackedColorArray()
var _corners: PackedInt32Array = PackedInt32Array()
var _clock: float = -1.0
## The look's clock as it began to come undone (NAN: it has not; -1: at the next step), and whether that is long over.
var _since: float = NAN
var _open: bool = false
var _swung: float = 0.0
var _swing_speed: float = 0.0
var _turn_was: float = NAN
## The copied cards its colour is of, that colour (its three shades, dark first) and how far it has it.
var _of_cards: Array[StringName] = []
var _shades: PackedColorArray = PackedColorArray()
var _tinted: float = 0.0


func take_rest() -> void:
	super.take_rest()
	if _heads.is_empty() and wound.size() > 1:
		_make()


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	if look.undoes.has(StringName(name)):
		_since = NAN if at_once else -1.0
		_open = true
		if at_once:
			_bend.fill(1.0)


func forget_phases() -> void:
	super.forget_phases()
	_since = NAN
	_open = false
	_bend.fill(0.0)
	_bend_speed.fill(0.0)


func has_picture() -> bool:
	return not _points.is_empty()


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if _heads.is_empty():
		return
	var delta: float = clampf(body.time - _clock, 0.0, LONGEST) if _clock >= 0.0 else 0.0
	_clock = body.time
	if _since < 0.0:
		_since = body.time
	_swing(body, delta)
	if _since >= 0.0 and delta > 0.0 and body.time - _since >= opens_after and body.time - delta - _since < opens_after:
		var on: Actor = _actor()
		LookCues.ask(opens_cue, on.id if on != null else -1, to_global(_middle()), Vector2.UP)
		if gust > 0.0:
			Gusts.blow(to_global(_middle()), gust)
	if leaf_cue != &"" and _since >= 0.0 and delta > 0.0:
		var into: float = body.time - _since
		for i in mini(leaves_go.size(), leaves_at.size()):
			if into >= leaves_go[i] and into - delta < leaves_go[i]:
				var by: Actor = _actor()
				LookCues.ask(leaf_cue, by.id if by != null else -1, to_global(_place_on(leaves_at[i])), Vector2.UP)
	if takes_element:
		_take_element(body, delta)
	var left: float = delta
	while left > 0.0:
		_spring(body, minf(left, SPRING_STEP))
		left -= SPRING_STEP
	_lie(body)
	_dress()
	queue_redraw()


## The middle of its bow (px from its pivot), from its ends and its halfway joint.
func _middle() -> Vector2:
	return (_at[0] + _at[JOINTS / 2]) * 0.5 if not _at.is_empty() else Vector2.ZERO


func _actor() -> Actor:
	var up: Node = get_parent()
	while up != null and not up is Actor:
		up = up.get_parent()
	return up as Actor


## How far undone it is at its free end (0 as it is made, 1 undone, past both as it springs), for tests.
func undone_by() -> float:
	return _bend[JOINTS - 1] if not _bend.is_empty() else 0.0


## Where its free end is, in its body's frame (px from its pivot), for tests.
func free_end() -> Vector2:
	return _at[JOINTS] if not _at.is_empty() else Vector2.ZERO


## It goes down with its body as it lay: a coil of its own that nothing bends any more.
func last_picture() -> Sprite2D:
	var copy := CoilPart.new()
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	copy.thick = thick
	copy.leaf = leaf
	copy.stud = stud
	copy.gem = gem
	copy.leaves_at = leaves_at
	copy.studs_at = studs_at
	copy.gem_at = gem_at
	copy.gem_undone_at = gem_undone_at
	copy.opens_after = opens_after
	copy.leaves_go = leaves_go
	copy._at = _at.duplicate()
	copy._turn = _turn.duplicate()
	copy._points = _points.duplicate()
	copy._colours = _colours
	copy._corners = _corners
	copy._clock = _clock
	copy._since = _since
	copy._open = _open
	return copy


func _draw() -> void:
	if _points.is_empty():
		return
	# Seconds since its loosening passed each thing on it (below 0: it still sits there).
	var flown: float = -1.0
	if _open:
		flown = INF if is_nan(_since) else _clock - _since - opens_after
	for i in leaves_at.size():
		var gone: float = flown - leaves_at[i] * RUNS
		if i < leaves_go.size() and _open and not is_nan(_since):
			gone = _clock - _since - leaves_go[i]
		_draw_loose(leaf, leaves_at[i], gone, 0.55, LEAF_HOLDS, i)
	draw_set_transform(Vector2.ZERO)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _corners, _points, _colours)
	for i in studs_at.size():
		_draw_loose(stud, studs_at[i], flown - studs_at[i] * RUNS, 0.0, STUD_HOLDS, i + leaves_at.size())
	if gem != null:
		var slid: float = lerpf(gem_at, gem_undone_at, smoothstep(0.0, 1.0, clampf(flown / 0.7, 0.0, 1.0)))
		draw_set_transform(_place_on(slid), 0.0, Vector2.ONE / float(ArtDetail.of(gem)))
		draw_texture(gem, -gem.get_size() * 0.5)


## Its joints from its two lines, each bent evenly along itself.
func _make() -> void:
	var made: PackedVector2Array = _evenly(wound)
	var loose: PackedVector2Array = _evenly(undone if undone.size() > 1 else wound)
	for list: PackedFloat32Array in [_heads, _loose_heads, _long, _loose_long, _bend, _bend_speed]:
		list.resize(JOINTS)
	_headings(made, _heads, _long)
	_headings(loose, _loose_heads, _loose_long)
	if _open and is_nan(_since):
		# A snapshot showed it undone before it was made.
		_bend.fill(1.0)
	_at.resize(JOINTS + 1)
	_turn.resize(JOINTS + 1)
	_points.resize(ROWS * BANDS * 2)
	_colours.resize(ROWS * BANDS * 2)
	var shades: Array[Color] = [outline, dark, base, light, base, dark]
	for row in ROWS:
		for band in BANDS:
			_colours[(row * BANDS + band) * 2] = shades[band]
			_colours[(row * BANDS + band) * 2 + 1] = shades[band]
	# A stretch at a time, so that where it lies over itself its edge is seen.
	for row in ROWS - 1:
		for band in BANDS:
			var one: int = (row * BANDS + band) * 2
			var next: int = one + BANDS * 2
			_corners.append_array(PackedInt32Array([one, one + 1, next, one + 1, next + 1, next]))


## `JOINTS` steps of one length along a smooth line through `knots`.
static func _evenly(knots: PackedVector2Array) -> PackedVector2Array:
	var fine := PackedVector2Array()
	for i in knots.size() - 1:
		var before: Vector2 = knots[maxi(i - 1, 0)]
		var after: Vector2 = knots[mini(i + 2, knots.size() - 1)]
		for step in 12:
			fine.append(knots[i].cubic_interpolate(knots[i + 1], before, after, float(step) / 12.0))
	fine.append(knots[knots.size() - 1])
	var whole: float = 0.0
	for i in fine.size() - 1:
		whole += fine[i].distance_to(fine[i + 1])
	var out := PackedVector2Array([fine[0]])
	var gone: float = 0.0
	for i in fine.size() - 1:
		var piece: float = fine[i].distance_to(fine[i + 1])
		while out.size() < JOINTS and gone + piece >= whole * float(out.size()) / float(JOINTS):
			out.append(fine[i].lerp(fine[i + 1], (whole * float(out.size()) / float(JOINTS) - gone) / maxf(piece, 0.0001)))
		gone += piece
	out.append(fine[fine.size() - 1])
	return out


static func _headings(line: PackedVector2Array, heads: PackedFloat32Array, lengths: PackedFloat32Array) -> void:
	var last: float = 0.0
	for i in JOINTS:
		var way: Vector2 = line[i + 1] - line[i]
		last = way.angle() if i == 0 else last + angle_difference(last, way.angle())
		heads[i] = last
		lengths[i] = way.length()


## Its free end stays behind as its held one turns.
func _swing(body: BodyPose, delta: float) -> void:
	var now: float = global_rotation
	if is_nan(_turn_was) or delta <= 0.0:
		_turn_was = now
		return
	_swung -= angle_difference(_turn_was, now) * trails
	_turn_was = now
	_swing_speed += (-_swung * FREE.x + body.drive.x * trails * 14.0 - _swing_speed * FREE.y) * delta
	_swung = clampf(_swung + _swing_speed * delta, -1.0, 1.0)


func _spring(body: BodyPose, dt: float) -> void:
	var own := body.acting as CoilGesture
	var act: float = sags * body.daze
	if own != null:
		act += own.springs if body.struck > 0.0 else -own.winds * smoothstep(0.0, 0.7, body.acted)
	# How far down it the loosening has run.
	var run: float = 0.0
	if _open:
		run = INF if is_nan(_since) else (body.time - _since - opens_after) / RUNS
	for i in JOINTS:
		var along: float = float(i) / float(JOINTS - 1)
		var to: float = act * (0.35 + 0.65 * along) + (1.0 if run > along else 0.0)
		if run > along and run - dt / RUNS <= along:
			_bend_speed[i] += WHIPS * along
		var spring: Vector2 = HELD.lerp(FREE, along)
		_bend_speed[i] += ((to - _bend[i]) * spring.x - _bend_speed[i] * spring.y) * dt
		_bend[i] += _bend_speed[i] * dt


## Its joints one after another from where it is held.
func _lie(body: BodyPose) -> void:
	var place: Vector2 = wound[0].lerp(undone[0], clampf(_bend[0], 0.0, 1.0)) if undone.size() > 1 else wound[0]
	# How far into its whip it is, how straight it is then, and how far round it has gone.
	var whip: float = (body.time - _since - opens_after) / whips_for if _open and whips_for > 0.0 and not is_nan(_since) else -1.0
	var straight: float = smoothstep(0.0, STRAIGHT.x, whip) * (1.0 - smoothstep(STRAIGHT.y, 1.0, whip)) if whip > 0.0 and whip < 1.0 else 0.0
	for i in JOINTS:
		var along: float = float(i) / float(JOINTS - 1)
		var bend: float = _bend[i]
		var far: float = clampf(bend, 0.0, 1.0)
		var head: float = lerpf(_heads[i], _loose_heads[i], bend)
		head += _swung * along * (0.35 + 0.65 * far)
		head += (SWAYS.x * far * along + BREATHES) * sin((body.time * SWAYS.y - along * 0.22 - phase) * TAU)
		var long: float = lerpf(_long[i], _loose_long[i], far)
		if straight > 0.0:
			# (A whole turn ends where it began, so the way home is no jump.)
			var round_by: float = TAU * whips_round * smoothstep(0.0, 1.0, whip) - LAGS * along * straight * signf(whips_round)
			head = lerpf(head, _heads[0], straight) + round_by
			long *= 1.0 + whips_out * straight
		_at[i] = place
		_turn[i] = head
		place += Vector2.from_angle(head) * long
	_at[JOINTS] = place
	_turn[JOINTS] = _turn[JOINTS - 1]


## Its colour eased toward the element of what its body has copied, the more as it winds a cast of it up.
func _take_element(body: BodyPose, delta: float) -> void:
	var to: float = 0.0
	if not body.copied.is_empty():
		if body.copied != _of_cards and _tinted <= 0.0:
			_of_cards = body.copied
			_shades = _shades_of(_of_cards)
		if body.copied == _of_cards and not _shades.is_empty():
			to = lerpf(TAKEN.x, TAKEN.y, body.progress)
	var was: float = _tinted
	_tinted = move_toward(_tinted, to, TAKES * delta)
	if _tinted == was:
		return
	for row in ROWS:
		for band in range(1, BANDS):
			var shade: int = 0 if band == 1 or band == 5 else 2 if band == 3 else 1
			var own: Color = dark if shade == 0 else light if shade == 2 else base
			var at: int = (row * BANDS + band) * 2
			_colours[at] = own.lerp(_shades[shade], _tinted)
			_colours[at + 1] = _colours[at]


## How far it has the colour of an element (0 to 1).
func element_share() -> float:
	return _tinted


## The three shades of the element on `cards`, dark first (none: empty).
func _shades_of(cards: Array[StringName]) -> PackedColorArray:
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript if is_inside_tree() else null
	if registry != null:
		for id: StringName in cards:
			var element := ItemKinds.content(ItemKinds.CARD, id, registry) as ElementBase
			if element != null:
				return Palette.shades_of(element.light())
	return PackedColorArray()


## Its bands across each row: where its round side meets each shade.
func _dress() -> void:
	var from: float = global_rotation
	for row in ROWS:
		var joint: int = mini(row, JOINTS)
		var half: float = _thick_at(float(joint) / float(JOINTS))
		var place: Vector2 = _at[joint]
		var head: float = _turn[joint] if joint == 0 or joint == JOINTS else (_turn[joint - 1] + _turn[joint]) * 0.5
		var way := Vector2.from_angle(head)
		if row > JOINTS:
			var round_by: float = float(row - JOINTS) / float(CAP) * PI * 0.5
			place += way * half * sin(round_by)
			half *= cos(round_by)
		var across := Vector2(-way.y, way.x)
		var side: Vector2 = across.rotated(from)
		var toward: float = side.x * LIGHT_FROM.x + side.y * LIGHT_FROM.y
		var most: float = sqrt(toward * toward + LIGHT_FROM.z * LIGHT_FROM.z)
		var middle: float = atan2(toward, LIGHT_FROM.z)
		var wide: float = acos(clampf(DARK_UNDER / most, -1.0, 1.0))
		var bright: float = acos(clampf(LIT_FROM / most, -1.0, 1.0))
		var at: int = row * BANDS * 2
		_points[at] = place - across * (half + EDGE)
		_points[at + 1] = place + across * (half + EDGE)
		var last: Vector2 = place - across * half
		for band in 5:
			var edge: float = 1.0
			match band:
				0: edge = sin(clampf(middle - wide, -PI * 0.5, PI * 0.5))
				1: edge = sin(clampf(middle - bright, -PI * 0.5, PI * 0.5))
				2: edge = sin(clampf(middle + bright, -PI * 0.5, PI * 0.5))
				3: edge = sin(clampf(middle + wide, -PI * 0.5, PI * 0.5))
			_points[at + 2 + band * 2] = last
			last = place + across * half * edge
			_points[at + 3 + band * 2] = last


func _thick_at(along: float) -> float:
	var at: float = along * float(thick.size() - 1)
	var knot: int = mini(int(at), thick.size() - 2)
	return lerpf(thick[knot], thick[knot + 1], at - float(knot))


## Where on a leaf's and a stud's picture it is held (shares of it), and how far out from the tube's middle (shares of
## its half width).
const LEAF_HOLDS: Vector3 = Vector3(0.133, 0.708, 0.85)
const STUD_HOLDS: Vector3 = Vector3(0.5, 0.5, 0.0)


## One thing on it, at its share `along` of its length, or flying off since `flown` seconds.
func _draw_loose(art: Texture2D, along: float, flown: float, turned: float, holds: Vector3, index: int) -> void:
	if art == null or flown >= FLIES_FOR:
		return
	var joint: int = clampi(int(along * float(JOINTS)), 0, JOINTS - 1)
	var out: float = _turn[joint] - PI * 0.5
	var place: Vector2 = _place_on(along) + Vector2.from_angle(out) * _thick_at(along) * holds.z
	var turn: float = out + turned
	if flown > 0.0:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		place += Vector2.from_angle(out + 0.3 * side) * FLIES * flown + Vector2(0.0, FALLS * flown * flown * 0.5).rotated(-global_rotation)
		turn += side * TURNS * flown
	draw_set_transform(place, turn, Vector2.ONE / float(ArtDetail.of(art)))
	draw_texture(art, -art.get_size() * Vector2(holds.x, holds.y), Color(1.0, 1.0, 1.0, 1.0 - smoothstep(FLIES_FOR * 0.6, FLIES_FOR, flown)))


func _place_on(along: float) -> Vector2:
	var at: float = clampf(along, 0.0, 1.0) * float(JOINTS)
	var joint: int = mini(int(at), JOINTS - 1)
	return _at[joint].lerp(_at[joint + 1], at - float(joint))
