extends Node
## The holes' looks past their own art (docs/milestones/black-hole-carrier.md, "How it looks and
## sounds"; the owner, 2026-12-03: "So it starts as a rotating point sucking in motes in a spiral and
## then it grows and flies forward"): a still carrier card whose shots are holes in the world
## (`CarrierCard.look_hole`, a black hole) draws its core, rim and arcs itself (its `look_shader`);
## here, for each of its shots drawn this frame:
##  - **the lens:** the floor round it drawn in toward it, one warp circle of the light apply's
##    (`SpellLight.set_warps`, light_apply.gdshader: three bands outside its core, showing the floor
##    whole pixels further out, deepest at the core: `lens_depth`), at most `SpellLight.MAX_WARPS` a frame (past them a hole is
##    drawn by its art alone), and none with the Effects row low (`EffectsQuality.hole_warps`);
##  - **the motes:** real motes (placed each frame, `placed_motes.gd`, as a portal's loose motes are)
##    spiralling in from far out to its rim, at most MOTES a hole, the Effects row's share of them
##    (`EffectsQuality.hole_motes`), in its caster's colours, white-hot as they reach it.
## Its stages are its art's, by its still clock and its card's numbers (`CardLook.open`, its birth;
## `fade`, its collapse and crush ring), in whole frames (docs/STYLE.md, "Smooth"): born, its lens a
## pixel and the motes already spiralling into the point; opening, the lens a pixel deeper a frame;
## collapsing, the lens a pixel shallower a frame and the motes drawn in tight; its crush ring, neither.
## Its shots are read as the projectile manager draws them (`watch_body`, `StillShotView`, through the
## spectacle's `still_shots_drawn`), kept as plain numbers until Feel's next step, which draws them: it
## asks nothing of a shot and knows no card by name. View only; allocates nothing a frame.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")

## The most holes it keeps a frame (the rest are drawn by their art alone).
const MOST_HOLES: int = 16
## The frames a second its stages step at (black_hole.gdshader's FPS), the frames it opens over and
## those of its collapse and crush ring together (OPEN_FRAMES, END_FRAMES).
const FPS: float = 12.0
const OPEN_FRAMES: int = 3
const END_FRAMES: int = 6
## The lens's depth once open, a share of its hit size as drawn, whole world pixels at its innermost band
## (light_apply.gdshader's warps: two thirds and a third of it in the next bands), from LENS_LEAST to
## LENS_MOST: 5 for the card's core of 10, then 3 and 2. (The plan's 3, 2 and 1 read as nothing on the
## crypt's floor, whose seams run every way.)
const LENS_SHARE: float = 0.5
const LENS_LEAST: int = 1
const LENS_MOST: int = 8
## The motes spiralling into a hole at most, how far out they start (pixels past SPIRAL_REACH hit
## sizes), the turns each makes on its way in, and how long one takes (s).
const MOTES: int = 24
const SPIRAL_FROM: float = 30.0
const SPIRAL_REACH: float = 3.5
const SPIRAL_TURNS: float = 1.25
const SPIRAL_TIME: float = 1.1
## The mote kind they are (content/motes/hole_drift.tres: a pixel, a dash of two as it nears the rim),
## and the life their shade is read in (s): the far ones dim, the near ones white-hot.
const KIND: StringName = &"hole_drift"
const LIFE: float = 1.0
const FAR_AGE: float = 0.7
## Holes draw where the motes do (Spectacle.MOTE_Z).
const MOTE_Z: int = 16
## Its art's sizes (black_hole.gdshader): born at BORN_SHARE of its size, and its point (world pixels:
## 3 art pixels).
const BORN_SHARE: float = 0.6
const POINT: float = 1.5

## Each watched card body's look: {body: CardLook}.
var _looks: Dictionary = {}
## The holes read since Feel's last step: where, their hit size as drawn, their stage (0 born, 1 to 3
## opening, 4 open, 5 to 7 collapsing, 8 to 10 the crush ring), their ramp source, core and key.
var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _stage: PackedInt32Array = PackedInt32Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _key: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
## The manager's clock of the drawing the holes were read from (`StillShotView.time`).
var _seen_time: float = -1.0
## The warp circles handed to the light, two in turn (a circle list the light's material still holds
## is never written again: no copy a frame).
var _warps: Array[PackedVector4Array] = []
var _warp_turn: int = 0
var _placed: PlacedMotesScript = null
## How many warp circles and motes the last step drew (for tests and the owner's counts).
var warps_drawn: int = 0
var motes_placed: int = 0


func _init() -> void:
	name = "HoleLooks"
	_at.resize(MOST_HOLES)
	_reach.resize(MOST_HOLES)
	_stage.resize(MOST_HOLES)
	_source.resize(MOST_HOLES)
	_core.resize(MOST_HOLES)
	_key.resize(MOST_HOLES)
	for turn in 2:
		var circles := PackedVector4Array()
		circles.resize(SpellLightScript.MAX_WARPS)
		_warps.append(circles)
	_placed = PlacedMotesScript.new(MOTE_Z, "HoleMotes", MOTES * 4)
	add_child(_placed)


## Watch the body of every still card whose shots are holes (`spells.hole_cards()`; `shots` the view of
## the manager that numbered and draws them). Again when the view's batches grow (a card body numbered
## since): a card's body keeps its number. A card whose body is not numbered yet is skipped until then.
func attach(shots: ShotView, spells: SpellRuntime) -> void:
	_looks.clear()
	if shots == null or spells == null:
		return
	for carrier_card: StringName in spells.hole_cards():
		var look: CardLook = spells.look_of(carrier_card, Carrier.LOOK_STILL)
		if look.shader == null or not look.hole:
			continue
		var body: int = shots.body_of(look.shader, ProjectilesScript.MESH_QUAD)
		if body == 0:
			continue
		_looks[body] = look
		shots.watch_body(body, true)


## True while it watches card body `body`.
func watches(body: int) -> bool:
	return _looks.has(body)


## A watched body's still shots were drawn (`view`, `still_shots_drawn`; read now, never kept): each
## is kept as numbers for the next step, MOST_HOLES at most.
func see(view: StillShotView) -> void:
	var look: CardLook = _looks.get(view.body) as CardLook
	if look == null:
		return
	# Drawn again before Feel stepped (a frame with no step): the newer drawing's holes only.
	if view.time != _seen_time:
		_count = 0
		_seen_time = view.time
	for n in view.count:
		if _count >= MOST_HOLES:
			return
		_at[_count] = view.at(n)
		_reach[_count] = view.reach(n)
		_stage[_count] = stage_of(view.clock(n), look.open, look.fade)
		_source[_count] = MotesScript.spell_source(view.ramp(n), view.look(n))
		_core[_count] = view.core(n)
		# A key of its batch's, not of the shot's place in it: a hole ending never moves another's motes.
		_key[_count] = 17.0 if view.enemy else 0.0
		_count += 1


## A hole's stage by its still clock `clock` (x the seconds since it was placed, y its life left;
## `StillShotView.clock`), its birth's seconds `birth` and its end's `fade` (its card's `look_open`,
## `look_fade`): 0 born, 1 to 3 opening, 4 open, 5 to 7 collapsing, 8 to 10 its crush ring, as its art
## (black_hole.gdshader's `phase.x`).
static func stage_of(clock: Vector2, birth: float, fade: float) -> int:
	var stage: int = 4
	if clock.x < birth:
		stage = 0
	else:
		stage = mini(floori((clock.x - birth) * FPS) + 1, 4)
	if fade > 0.0 and clock.y < fade:
		stage = 5 + mini(floori((fade - clock.y) / fade * END_FRAMES), END_FRAMES - 1)
	return stage


## How deep the lens of a hole of hit size `reach` (as drawn) is at stage `stage` (whole pixels): a
## pixel at its birth, deeper a frame as it opens (a third, two thirds, all of its depth), shallower a
## frame as it collapses, none in its crush ring.
static func lens_depth(reach: float, stage: int) -> int:
	var full: int = clampi(roundi(reach * LENS_SHARE), LENS_LEAST, LENS_MOST)
	if stage <= 0:
		return LENS_LEAST
	if stage < 4:
		return maxi(roundi(float(full * stage) / OPEN_FRAMES), LENS_LEAST)
	if stage == 4:
		return full
	return maxi(roundi(float(full * (OPEN_FRAMES - mini(stage - 4, OPEN_FRAMES))) / OPEN_FRAMES), 0)


## Its core as drawn at stage `stage`, as its art draws it, for a hit size as drawn `reach`: smaller a frame as it
## collapses (the art's).
static func core_of(reach: float, stage: int) -> float:
	if stage <= 0:
		return minf(reach, maxf(POINT, roundf(reach * BORN_SHARE * 2.0) / 2.0))
	if stage < 5:
		return reach
	return maxf(lerpf(reach, POINT, float(mini(stage - 4, OPEN_FRAMES)) / OPEN_FRAMES), POINT)


## Feel's step, at Feel's clock `now`: the holes read since the last step lensed through `light` (null:
## no spell light, no lens) up to `warps` of them (the Effects row's), their motes placed into `pool`
## (null: particles off) at `share` of MOTES; then the next frame's are read afresh.
func step(now: float, light: SpellLightScript, warps: int, pool: MotesScript, share: float) -> void:
	warps_drawn = 0
	var circles: PackedVector4Array = _warps[_warp_turn]
	var most: int = mini(warps, SpellLightScript.MAX_WARPS)
	for h in _count:
		if warps_drawn >= most:
			break
		var depth: int = lens_depth(_reach[h], _stage[h])
		if depth <= 0:
			continue
		circles[warps_drawn] = Vector4(_at[h].x, _at[h].y, core_of(_reach[h], _stage[h]), float(depth))
		warps_drawn += 1
	if light != null:
		light.set_warps(circles, warps_drawn)
		if warps_drawn > 0:
			_warp_turn = 1 - _warp_turn
	motes_placed = 0
	if _placed.begin(pool, now):
		var kind: int = pool.kind_index(KIND)
		var many: int = clampi(roundi(MOTES * share), 0, MOTES)
		if kind >= 0 and many > 0:
			_placed.hold(_count * many)
			for h in _count:
				_spiral(h, kind, many, now)
	_placed.finish()
	motes_placed = _placed.rows
	_count = 0


## Hole `h`'s `many` motes of kind `kind` at Feel's clock `now`: each spirals in from far out to its rim
## in SPIRAL_TIME, SPIRAL_TURNS turns, its own start and pace; drawn in tight as it collapses, none in
## its crush ring.
func _spiral(h: int, kind: int, many: int, now: float) -> void:
	var stage: int = _stage[h]
	if stage >= 8:
		return
	var reach: float = _reach[h]
	var inner: float = core_of(reach, stage)
	var outer: float = SPIRAL_FROM + SPIRAL_REACH * reach
	if stage >= 5:
		outer = inner + (outer - inner) * (1.0 - float(stage - 4) / OPEN_FRAMES)
	var key: float = _key[h]
	for k in many:
		var own: float = _hash(float(k), key, 1.0)
		var p: float = fposmod(now / (SPIRAL_TIME * (0.8 + 0.4 * own)) + _hash(float(k), key, 2.0), 1.0)
		# Faster as it nears the rim: the distance left falls as the square of the time left.
		var left: float = (1.0 - p) * (1.0 - p)
		var distance: float = inner + (outer - inner) * left
		var angle: float = own * TAU + float(k) * TAU / float(many) - p * SPIRAL_TURNS * TAU
		var at: Vector2 = _at[h] + Vector2(cos(angle), sin(angle)) * distance
		_placed.put(at, kind, _source[h], _core[h], FAR_AGE * left, _hash(float(k), key, 3.0), LIFE)


## A number in [0, 1) from three numbers: the same every frame for the same ones.
static func _hash(a: float, b: float, c: float) -> float:
	var s: float = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return s - floorf(s)
