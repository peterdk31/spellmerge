extends Node2D
## The lobs in the air (the Lob card, content/spells/carriers/lob/; the owner, 2026-12-16: "An arcing
## shot thrown over enemies and low walls, its landing shadow on the floor"), drawn by Feel from one
## typed read of them a frame (`SpellsView.lobs`, a `LobView`): nothing here is simulated, and the
## game plays the same without it.
##
## Each lob is three things:
## - **its ball**, up its arc over its shadow, as high as one gravity throws it (`AirRules.height_at`,
##   a leap's arc: a longer throw rises higher), drawn above the bodies and the walls it flies over
##   (`_balls`, at the shots' draw order): an outline, its core colour and a white-hot middle, crisp,
##   at whole art pixels, and a trail of its cards' tail motes behind it (`births`), laid by distance
##   as a shot lays its tail, and its fuse's thin smoke (the smoke plumes naming the `lob` carrier,
##   `PlumeKind.carriers`, `content/plumes/lob_fuse.tres`; `plumes`);
## - **its shadow** on the floor under it, smaller and fainter the higher it is (`AirRules.shadow_share`);
## - **its landing**, a ring on the floor as wide as it bursts, in its core colour, that fades in as
##   it is thrown and closes in on the spot as it comes down, so a foe (and its caster) sees where it
##   will burst before it does.
##
## Its shadow and landing are on the floor (under the bodies, `FLOOR_Z`), its ball in the air
## (`AIR_Z`). Its burst is its card's `end_cue`, played where it lands (`carrier_ended`). Nothing is
## allocated once its lists are as long as the most lobs seen.
##
## The loop of `step` runs in the native module where it is built (`MoteKernel.lob_rows`,
## native/src/lob_looks.cpp; the owner, 2026-12-17: "Anything that can be moved into native code and
## yield better performance should do so"): it hands back each lob that needs this script (its
## caster's ramp not yet asked this frame), drawn here by `_one`, about one a caster a frame; the
## smoke its balls trail is listed by either and handed to the plumes after the loop. The GDScript
## stays the reference and the fallback (`native`; tests/gameplay/feel/test_native_lob_looks.gd
## compares the two).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")

const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const FlownPointsScript := preload("res://gameplay/feel/flown_points.gd")
const FlownShapesScript := preload("res://gameplay/feel/flown_shapes.gd")

const VIEW_ONLY: bool = true

## Where its floor marks and its ball are drawn among the rest: on the floor, under every body (as a
## pool lies), and in the air with the shots.
const FLOOR_Z: int = ProjectilesScript.FLOOR_DRAW_Z
const AIR_Z: int = ProjectilesScript.DRAW_Z - 1
## The ball's radius and its white-hot middle's, world pixels (an art pixel is half of one), at size 1:
## drawn as many times as big as its spell grew (`LobView.grown`), as its burst is, and its shadow too.
const BALL: float = 3.5
const BALL_CORE: float = 1.5
## A clod's width over a ball's, and how far it turns from throw to landing (radians).
const CLOD_WIDE: float = 1.25
const CLOD_TURN: float = 2.4
## Its shadow at full size (on the floor): its width and height, and how dark.
const SHADOW_SIZE: Vector2 = Vector2(7.0, 3.0)
const SHADOW_ALPHA: float = 0.6
## Its landing ring: how strong it is as it lands (it fades in from nothing as it is thrown), how wide
## its line, and how much wider than its burst it starts (it closes in to the burst as it comes down).
const MARK_ALPHA: float = 0.7
const MARK_LINE: float = 1.0
const MARK_FROM: float = 1.35
## Pixels of flight for each tail mote of its trail.
const TRAIL_STEP: float = 3.0

## The carrier its balls are, to the smoke plumes (`PlumeKind.carriers`).
const CARRIER: StringName = &"lob"
## The ramps' slot for a caster past the actors' table (`_ramp_for`).
const SPARE: int = ProjectilesScript.ACTORS

## A clod's colours: its grass's shades, its earth and the pebble in it.
var _grass: PackedColorArray = Palette.shades_of(&"leaf")
var _earth: Color = Palette.shades_of(&"oil")[1].lightened(0.12)
var _pebble: Color = Palette.shades_of(&"stone")[2]

## The smoke plumes its balls trail (Feel's spectacle's; null: none).
var plumes: PlumesScript = null
## The dark halls of the world (Feel's; null: none): a landing in one is drawn over the dark, by `_dark_floor`.
var dark_halls: DarkHallsScript = null
var _dark_floor: Node2D = null
## The lobs drawn this frame (the view read in `step`; the empty one for none).
var _none: LobView = LobView.new()
var _view: LobView = _none
## The node that draws the balls in the air.
var _balls: Node2D = null
## Where each ball is and over what ground, so a tall prop it passes behind hides it.
var _flown: FlownPointsScript = FlownPointsScript.new()
## What the balls are drawn with: all of them one draw call.
var _shapes: FlownShapesScript = FlownShapesScript.new()
## The lobs drawn last frame: how many, their ids and where each ball was drawn; and this frame's.
## `_hint` is where the next lob's search of last frame's lists starts (`_last_of`): just past the
## last one found, as the lobs come in the same order frame after frame.
var _last_count: int = 0
var _hint: int = 0
var _last_id: PackedInt64Array = PackedInt64Array()
var _last_at: PackedVector2Array = PackedVector2Array()
var _next_id: PackedInt64Array = PackedInt64Array()
var _next_at: PackedVector2Array = PackedVector2Array()
## Each lob's colour this frame: its element's, or its caster's ramp's when it has none.
var _colour: PackedColorArray = PackedColorArray()
## Each caster's ramp this frame and its colour, asked once a frame (`_ramp_frame` the frame it was
## asked in, `_frame` this one); the last slot (SPARE) is for a caster past the table (none, -1,
## mostly), the one in `_spare_caster`.
var _frame: int = 0
var _ramp: PackedInt32Array = PackedInt32Array()
var _ramp_frame: PackedInt32Array = PackedInt32Array()
var _ramp_colour: PackedColorArray = PackedColorArray()
var _spare_caster: int = -1
## The smoke the balls that moved trail this frame (`_plumes` of them): where each ball is and the
## way back along its flight, handed to `plumes` after the loop.
var _plume_at: PackedVector2Array = PackedVector2Array()
var _plume_back: PackedVector2Array = PackedVector2Array()
var _plumes: int = 0
## Whether the loop runs in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The lobs the kernel handed back to `_one` this frame (tests).
var handed: int = 0


func _init() -> void:
	name = "LobLooks"
	z_index = FLOOR_Z
	_balls = Node2D.new()
	_balls.name = "Balls"
	_balls.z_index = AIR_Z
	_balls.z_as_relative = false
	_balls.draw.connect(_draw_balls)
	_balls.material = _flown.shapes
	add_child(_balls)
	_dark_floor = Node2D.new()
	_dark_floor.name = "DarkFloor"
	DarkHallsScript.raise(_dark_floor, true)
	_dark_floor.visible = false
	_dark_floor.draw.connect(_draw_floor.bind(true))
	add_child(_dark_floor)
	_ramp.resize(SPARE + 1)
	_ramp_frame.resize(SPARE + 1)
	_ramp_frame.fill(-1)
	_ramp_colour.resize(SPARE + 1)


func _ready() -> void:
	set_native(native)


## Runs the loop in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null:
		return
	var wrong: PackedStringArray = kernel.call(&"check_lob_fields", self, _none, BirthsScript.new())
	if not kernel.call(&"configure_lobs", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("LobLooks: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native loop is handed (`MoteKernel.configure_lobs`).
static func native_numbers() -> Dictionary:
	return {
		"TRAIL_STEP": TRAIL_STEP, "GRAVITY": AirRules.GRAVITY,
		"BIRTH_STRIDE": BirthsScript.STRIDE, "BIRTHS_MAX": BirthsScript.MOST,
		"SPARK_X": ProjectilesScript.SPARK_X, "SPARK_Y": ProjectilesScript.SPARK_Y,
		"SPARK_BACK_X": ProjectilesScript.SPARK_BACK_X, "SPARK_BACK_Y": ProjectilesScript.SPARK_BACK_Y,
		"SPARK_KIND": ProjectilesScript.SPARK_KIND, "SPARK_RAMP": ProjectilesScript.SPARK_RAMP,
		"SPARK_LOOK": ProjectilesScript.SPARK_LOOK, "SPARK_CORE": ProjectilesScript.SPARK_CORE,
		"SPARK_TAG": ProjectilesScript.SPARK_TAG, "SPARK_TAG_BITS": ProjectilesScript.SPARK_TAG_BITS,
		"SPARK_FLAG_STEP": ProjectilesScript.SPARK_FLAG_STEP, "SPARK_FLAG_SHIFT": ProjectilesScript.SPARK_FLAG_SHIFT,
		"SPARK_LAYER_MASK": ProjectilesScript.SPARK_LAYER_MASK, "SPARK_TAIL": ProjectilesScript.SPARK_TAIL,
		"TAIL_KINDS": ProjectilesScript.TAIL_KINDS,
	}


## Draws the lobs of `view` this frame, their trails into `births` (null: none), in the ramp
## `ramp_of` gives a lob's caster; each ball that moved trails its smoke (`plumes`) for `seconds`.
func step(view: LobView, ramp_of: Callable, births: BirthsScript, seconds: float = 0.0) -> void:
	_view = view if view != null else _none
	_frame += 1
	_hint = 0
	_plumes = 0
	handed = 0
	# With no lob now nor the frame before, what is drawn is already nothing.
	if _view.lobs == 0 and _last_count == 0:
		return
	_hold(_view.lobs)
	var r: int = 0
	while r < _view.lobs:
		if _kernel != null:
			r = int(_kernel.call(&"lob_rows", self, _view, births, r))
			if r >= _view.lobs:
				break
			handed += 1
		_one(r, ramp_of, births)
		r += 1
	if plumes != null:
		for p in _plumes:
			plumes.trail(CARRIER, _plume_at[p], _plume_back[p], seconds)
	var ids: PackedInt64Array = _last_id
	var ats: PackedVector2Array = _last_at
	_last_id = _next_id
	_last_at = _next_at
	_next_id = ids
	_next_at = ats
	_last_count = _view.lobs
	if _view.lobs > 0:
		_flown.clear()
		for lob in mini(_view.lobs, FlownPointsScript.MOST):
			_flown.add(ball_at(_view, lob), _view.ground(lob).y)
		_flown.hand()
	queue_redraw()
	_balls.queue_redraw()
	_dark_floor.visible = _view.lobs > 0 and dark_halls != null and dark_halls.any
	if _dark_floor.visible:
		_dark_floor.queue_redraw()


## Room for `lobs` lobs in this frame's lists.
func _hold(lobs: int) -> void:
	if _next_id.size() < lobs:
		_next_id.resize(lobs)
		_next_at.resize(lobs)
	if _colour.size() < lobs:
		_colour.resize(lobs)
		_plume_at.resize(lobs)
		_plume_back.resize(lobs)


## Lob `r` of the view: its colour, where its ball is, its trail into `births` (null: none) and its
## smoke listed for the plumes when its ball moved.
func _one(r: int, ramp_of: Callable, births: BirthsScript) -> void:
	var ramp: int = _ramp_for(_view.caster[r], ramp_of)
	_colour[r] = colour_of(_view.core[r], ramp)
	var at: Vector2 = ball_at(_view, r)
	var last: int = _last_of(_view.id[r])
	var was: Vector2 = _last_at[last] if last >= 0 else at
	_next_id[r] = _view.id[r]
	_next_at[r] = at
	if births != null:
		_trail(r, was, at, ramp, births)
	if was != at:
		_plume_at[_plumes] = at
		_plume_back[_plumes] = (was - at).normalized()
		_plumes += 1


## The ramp of `caster` this frame: asked of `ramp_of` once a frame for each caster (a caster past
## the table in the SPARE slot, again whenever another such caster comes between).
func _ramp_for(caster: int, ramp_of: Callable) -> int:
	var slot: int = caster
	if caster < 0 or caster >= SPARE:
		slot = SPARE
		if _spare_caster != caster:
			_spare_caster = caster
			_ramp_frame[SPARE] = -1
	if _ramp_frame[slot] != _frame:
		_ramp_frame[slot] = _frame
		_ramp[slot] = int(ramp_of.call(caster))
		_ramp_colour[slot] = ProjectilesScript.ramp_color(_ramp[slot])
	return _ramp[slot]


## The colour a lob tinted `tint` (white: no element) of a caster of `ramp` is drawn in: its
## element's, else its caster's ramp's (a seat's hat colour, the enemies' Blight).
static func colour_of(tint: Color, ramp: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		return Color(tint.r, tint.g, tint.b, 1.0)
	return ProjectilesScript.ramp_color(ramp)


## Where lob `r` of `view`'s ball is drawn now: up its arc over its shadow, at whole art pixels.
static func ball_at(view: LobView, r: int) -> Vector2:
	var at: Vector2 = view.ground(r) + Vector2(0.0, -view.height(r))
	return (at * 2.0).round() * 0.5


## Row of last frame's lists that drew the lob `id`, or -1 for one new this frame: searched from
## `_hint` round to it (the lobs keep their order, so mostly found at once; ids are never shared).
func _last_of(id: int) -> int:
	for n in _last_count:
		var i: int = _hint + n
		if i >= _last_count:
			i -= _last_count
		if _last_id[i] == id:
			_hint = i + 1
			return i
	return -1


## Lob `r`'s trail since last frame: its cards' tail motes along the way its ball came.
func _trail(r: int, was: Vector2, at: Vector2, ramp: int, births: BirthsScript) -> void:
	var length: float = was.distance_to(at)
	# Not from or to infinity (no count of motes to roll).
	if not (length > 0.0) or not is_finite(length):
		return
	var core: Color = _colour[r]
	var back: Vector2 = (was - at) / length
	var code: int = ProjectilesScript.tail_code(_view.id[r])
	for n in births.roll(length / TRAIL_STEP):
		if not births.add(at.lerp(was, births.dice()), back, code, ramp, _view.look[r], core, _view.tag[r]):
			return


## The floor's part: each lob's landing ring and its shadow.
func _draw() -> void:
	_draw_floor(false)


## The floor's part over the dark of a hall (`over_dark`, on `_dark_floor`), or on the floor: the rings of the lobs that land
## there, and each lob's shadow as far as it is dark where it is now.
func _draw_floor(over_dark: bool) -> void:
	var on: CanvasItem = _dark_floor if over_dark else self
	for r in _view.lobs:
		_draw_shadow(on, r, over_dark)
		if lands_in_dark(r) != over_dark:
			continue
		var tint: Color = _colour[r]
		if ProjectilesScript.is_clod(_view.look[r]):
			# A clod is earth, its warning its caster's (`_ramp_for` asked it this frame).
			var caster: int = _view.caster[r]
			tint = _ramp_colour[caster if caster >= 0 and caster < SPARE else SPARE]
		var share: float = _view.share[r]
		var wide: float = _view.radius[r] * lerpf(MARK_FROM, 1.0, share)
		var mark := Color(tint.r, tint.g, tint.b, MARK_ALPHA * smoothstep(0.0, 0.35, share))
		on.draw_arc(_view.to[r], wide, 0.0, TAU, 32, mark, MARK_LINE, false)
		on.draw_circle(_view.to[r], 1.0, mark, true, -1.0, false)


## Lob `r`'s shadow on `on`: a flight over a hall's edge takes it from the floor over the dark, or back.
func _draw_shadow(on: CanvasItem, r: int, over_dark: bool) -> void:
	var ground: Vector2 = (_view.ground(r) * 2.0).round() * 0.5
	var dark: float = dark_halls.dark_at(ground) if dark_halls != null and dark_halls.any else 0.0
	var part: float = dark if over_dark else 1.0 - dark
	if part < DarkHallsScript.BEGINS:
		return
	var size: float = AirRules.shadow_share(_view.height(r))
	on.draw_set_transform(ground, 0.0, Vector2(SHADOW_SIZE.x, SHADOW_SIZE.y) * size * _view.grown[r])
	on.draw_circle(Vector2.ZERO, 1.0, Color(Palette.OUTLINE, SHADOW_ALPHA * size * part), true, -1.0, false)
	on.draw_set_transform(Vector2.ZERO)


## Whether lob `r` of this frame lands in a dark hall.
func lands_in_dark(r: int) -> bool:
	return dark_halls != null and dark_halls.any and dark_halls.holds(_view.to[r])


## The air's part: each lob's ball.
func _draw_balls() -> void:
	_shapes.begin()
	for r in _view.lobs:
		var at: Vector2 = ball_at(_view, r)
		var grown: float = _view.grown[r]
		var ball: float = ball_radius(_view, r)
		if ProjectilesScript.is_clod(_view.look[r]):
			_draw_clod(at, ball, _colour[r], (_view.share[r] - 0.5) * CLOD_TURN)
			continue
		_shapes.round_at(at, ball + 0.5 * grown, Palette.OUTLINE)
		_shapes.round_at(at, ball, _colour[r])
		_shapes.round_at(at + Vector2(-0.5, -0.5) * grown, BALL_CORE * grown, Palette.WHITE_HOT)
	_shapes.draw(_balls)


## A clod of earth in the air (`StaffBase.throws_clods`) at `at`, as wide as the ball it stands for, turned by `turn`:
## a lump of two, dark round it, its lit edge in its own colour, and grass on one side.
func _draw_clod(at: Vector2, ball: float, tint: Color, turn: float) -> void:
	var wide: float = ball * CLOD_WIDE
	var knob: Vector2 = Vector2(wide * 0.55, wide * 0.25).rotated(turn)
	for blade in 4:
		var way: Vector2 = Vector2.UP.rotated(turn + (blade - 1.5) * 0.35)
		_shapes.line(at + way * wide * 0.6, at + way * wide * 1.6, _grass[1 + blade % 2], 1.0)
	_draw_lump(at, knob, wide, 0.5, Palette.OUTLINE)
	_draw_lump(at, knob, wide, 0.0, tint.lightened(0.25))
	_draw_lump(at + Vector2(0.5, 0.5), knob, wide, -0.5, _earth)
	_shapes.round_at(at + knob * 0.6, 0.8, _pebble)


## A clod's two rounds, `more` px wider than they are.
func _draw_lump(at: Vector2, knob: Vector2, wide: float, more: float, colour: Color) -> void:
	_shapes.round_at(at, wide + more, colour)
	_shapes.round_at(at + knob, wide * 0.6 + more, colour)


## The radius lob `r`'s ball is drawn at: BALL times its size (`LobView.grown`), as its burst is.
static func ball_radius(view: LobView, r: int) -> float:
	return BALL * view.grown[r]


## How many lobs it drew this frame (tests).
func drawn() -> int:
	return _view.lobs
