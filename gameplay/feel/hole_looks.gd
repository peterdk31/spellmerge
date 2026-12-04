extends Node
## The holes' looks past their own art (docs/milestones/black-hole-carrier.md, "How it looks and
## sounds"; the owner, 2026-12-03: "So it starts as a rotating point sucking in motes in a spiral and
## then it grows and flies forward"): a still carrier card whose shots are holes in the world
## (`CarrierCard.look_hole`, a black hole) draws its core and rim itself (its `look_shader`);
## here, for each of its shots drawn this frame:
##  - **the lens:** the floor round it drawn in toward it, one warp circle of the light apply's
##    (`SpellLight.set_warps`, light_apply.gdshader: three bands outside its core, showing the floor
##    whole pixels further out, deepest at the core: `lens_depth`), at most `SpellLight.MAX_WARPS` a frame (past them a hole is
##    drawn by its art alone), and none with the Effects row low (`EffectsQuality.hole_warps`);
##  - **its arms:** real motes (placed each frame, `placed_motes.gd`, as a portal's loose motes are)
##    in ARMS spiral arms turning with it (the owner, 2026-12-03: "a black holes rotating arms should be
##    motes being dragged in a spiral"; its art draws no arms of its own), each a stream of motes dragged
##    in along it from far out to its rim and round, dense at the rim and thinning outward, at most
##    MOTES a hole, the Effects row's share of them (`EffectsQuality.hole_motes`), in its caster's
##    colours, white-hot as they reach it.
## Its stages are its art's, by its still clock and its card's numbers (`CardLook.open`, its birth;
## `fade`, its implosion: the carrier's last suck and freeze, H6), in whole frames (docs/STYLE.md,
## "Smooth"): born, its lens a pixel and the motes already spiralling into the point; opening, the lens
## a pixel deeper a frame; imploding, the lens a pixel shallower a frame and the motes drawn in tight,
## down to a point it holds through its freeze (no lens, the motes on it). Its burst is its end cue's
## (content/cues/black_hole_collapse.tres: the white ring, the shake, the motes thrown).
## Its shots are read as the projectile manager draws them (`watch_body`, `StillShotView`, through the
## spectacle's `still_shots_drawn`), kept as plain numbers until Feel's next step, which draws them: it
## asks nothing of a shot and knows no card by name. View only; allocates nothing a frame.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")

## The most holes it keeps a frame (the rest are drawn by their art alone), and the most that ended
## early it plays the collapse of at once.
const MOST_HOLES: int = 16
const MOST_AFTER: int = 8
## How far a hole may have moved between two frames and still be the same one (world pixels).
const SAME_HOLE: float = 8.0
## The frames a second its stages step at (black_hole.gdshader's FPS), and the frames it opens over
## and shrinks over (OPEN_FRAMES).
const FPS: float = 12.0
const OPEN_FRAMES: int = 3
## The lens's depth once open, a share of its hit size as drawn, whole world pixels at its innermost band
## (light_apply.gdshader's warps: two thirds and a third of it in the next bands), from LENS_LEAST to
## LENS_MOST: 5 for the card's core of 10, then 3 and 2. (The plan's 3, 2 and 1 read as nothing on the
## crypt's floor, whose seams run every way.)
const LENS_SHARE: float = 0.5
const LENS_LEAST: int = 1
const LENS_MOST: int = 8
## The motes of a hole's arms at most, how far out its arms reach (pixels past SPIRAL_REACH hit
## sizes), and how long a mote takes to be dragged in along one from its tip to the rim (s).
const MOTES: int = 60
const SPIRAL_FROM: float = 30.0
const SPIRAL_REACH: float = 2.5
const SPIRAL_TIME: float = 1.1
## Its arms: how many, the turns each twists through from its tip to the rim (its tip trailing; its
## motes go round it slowly far out and fastest at the rim), the turns a second they turn round it, and how wide a stream each is (world pixels across, its motes
## spread over it).
const ARMS: int = 3
const ARM_TWIST: float = 0.6
const ARM_SPIN: float = 0.3
const ARM_WIDTH: float = 2.0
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
## The share of its card's `look_fade` it holds as a point: its freeze (H6) of its suck and freeze
## together (black_hole.gdshader's HOLD).
const HOLD_SHARE: float = SpellLimits.HOLE_FREEZE / (SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE)

## Each watched card body's look: {body: CardLook}.
var _looks: Dictionary = {}
## The holes read since Feel's last step: where, their hit size as drawn, their stage (0 born, 1 to 3
## opening, 4 open, 5 to 7 imploding, 7 its point held), their ramp source, core and key.
var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _stage: PackedInt32Array = PackedInt32Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _key: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
## Each hole's row as the manager drew it (DRAW_STRIDE floats a hole) and its card's look, for one
## that ends early (`_end_early`).
var _rows: PackedFloat32Array = PackedFloat32Array()
var _look_of: Array[CardLook] = []
## The holes of the last step (as `_at`... above, `_last_count` of them), to tell which ended.
var _last_at: PackedVector2Array = PackedVector2Array()
var _last_reach: PackedFloat32Array = PackedFloat32Array()
var _last_stage: PackedInt32Array = PackedInt32Array()
var _last_source: PackedInt32Array = PackedInt32Array()
var _last_core: PackedColorArray = PackedColorArray()
var _last_key: PackedFloat32Array = PackedFloat32Array()
var _last_rows: PackedFloat32Array = PackedFloat32Array()
var _last_look: Array[CardLook] = []
var _last_count: int = 0
## Which of this step's holes a last step's hole was matched to (`_end_early`).
var _taken: PackedByteArray = PackedByteArray()
## The holes that ended before their implosion (a held one let go, a revoked build): each plays the
## rest of its shrink here (Smooth: never gone in one frame), its row as last drawn with its
## still clock run on (`_after_left`, the seconds of its end left, from its card's `look_fade`), in a
## batch of its card's shader (`_after_node`).
var _after_count: int = 0
var _after_left: PackedFloat32Array = PackedFloat32Array()
var _after_at: PackedVector2Array = PackedVector2Array()
var _after_reach: PackedFloat32Array = PackedFloat32Array()
var _after_source: PackedInt32Array = PackedInt32Array()
var _after_core: PackedColorArray = PackedColorArray()
var _after_key: PackedFloat32Array = PackedFloat32Array()
var _after_rows: PackedFloat32Array = PackedFloat32Array()
var _after_look: Array[CardLook] = []
var _after_drawn: PackedFloat32Array = PackedFloat32Array()
var _after_node: MultiMeshInstance2D = null
## Feel's clock at the last step, and the manager's as it last drew the holes run on since (the
## shader's `sim_time` for the collapses drawn here).
var _last_now: float = -1.0
var _shot_clock: float = 0.0
## Whether a drawing was read since the last step, and the manager's count of drawings then
## (`ShotView.draws`): a step with no drawing since keeps the holes it had (none ended).
var _seen_since: bool = false
var _last_draws: int = -1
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
	_rows.resize(MOST_HOLES * ProjectilesScript.DRAW_STRIDE)
	_look_of.resize(MOST_HOLES)
	_last_at.resize(MOST_HOLES)
	_last_reach.resize(MOST_HOLES)
	_last_stage.resize(MOST_HOLES)
	_last_source.resize(MOST_HOLES)
	_last_core.resize(MOST_HOLES)
	_last_key.resize(MOST_HOLES)
	_last_rows.resize(MOST_HOLES * ProjectilesScript.DRAW_STRIDE)
	_last_look.resize(MOST_HOLES)
	_taken.resize(MOST_HOLES)
	_after_left.resize(MOST_AFTER)
	_after_at.resize(MOST_AFTER)
	_after_reach.resize(MOST_AFTER)
	_after_source.resize(MOST_AFTER)
	_after_core.resize(MOST_AFTER)
	_after_key.resize(MOST_AFTER)
	_after_rows.resize(MOST_AFTER * ProjectilesScript.DRAW_STRIDE)
	_after_look.resize(MOST_AFTER)
	_after_drawn.resize(MOST_AFTER * ProjectilesScript.DRAW_STRIDE)
	for turn in 2:
		var circles := PackedVector4Array()
		circles.resize(SpellLightScript.MAX_WARPS)
		_warps.append(circles)
	_placed = PlacedMotesScript.new(MOTE_Z, "HoleMotes", MOTES * 4)
	add_child(_placed)
	_after_node = MultiMeshInstance2D.new()
	_after_node.name = "HoleEnds"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST_AFTER
	multimesh.visible_instance_count = 0
	_after_node.multimesh = multimesh
	_after_node.material = ShaderMaterial.new()
	_after_node.top_level = true
	_after_node.z_index = ProjectilesScript.DRAW_Z
	_after_node.visible = false
	add_child(_after_node)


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
		# The ends played here are drawn by the hole card's own shader (one batch: the first card's).
		var material := _after_node.material as ShaderMaterial
		if material.shader == null:
			material.shader = look.shader
			material.set_shader_parameter(&"look_clock", Vector2(look.open, look.fade))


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
		_shot_clock = view.time
		_seen_since = true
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
		view.copy_row(n, _rows, _count * ProjectilesScript.DRAW_STRIDE)
		_look_of[_count] = look
		_count += 1


## A hole's stage by its still clock `clock` (x the seconds since it was placed, y its life left;
## `StillShotView.clock`), its birth's seconds `birth` and its end's `fade` (its card's `look_open`,
## `look_fade`): 0 born, 1 to 3 opening, 4 open, 5 to 7 imploding over the first `1 - HOLD_SHARE` of its
## fade, 7 (its point) held through the rest, as its art (black_hole.gdshader's `phase.x`).
static func stage_of(clock: Vector2, birth: float, fade: float) -> int:
	var stage: int = 4
	if clock.x < birth:
		stage = 0
	else:
		stage = mini(floori((clock.x - birth) * FPS) + 1, 4)
	if fade > 0.0 and clock.y < fade:
		stage = 5 + mini(floori((fade - clock.y) / (fade * (1.0 - HOLD_SHARE)) * (OPEN_FRAMES - 1)), OPEN_FRAMES - 1)
	return stage


## How deep the lens of a hole of hit size `reach` (as drawn) is at stage `stage` (whole pixels): a
## pixel at its birth, deeper a frame as it opens (a third, two thirds, all of its depth), shallower a
## frame as it implodes, none at its point.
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
func step(now: float, light: SpellLightScript, warps: int, pool: MotesScript, share: float, draws: int = -1) -> void:
	var delta: float = clampf(now - _last_now, 0.0, 0.1) if _last_now >= 0.0 else 0.0
	_last_now = now
	if not _seen_since:
		_shot_clock += delta
	_seen_since = false
	if draws >= 0 and draws == _last_draws:
		# Nothing drawn since the last step: the holes it had are still there.
		_use_last()
	else:
		_end_early()
		_keep_last()
	_last_draws = draws
	_step_ends(delta)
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


## The holes of the last step not drawn now, and not yet at their point: they ended early (a held one
## let go, a revoked build, a cleared room), so each plays the rest of its shrink here, from where it
## was, MOST_AFTER at most (its point is not held: its burst played already). Each hole drawn now is the last step's nearest within SAME_HOLE, each
## taken once (two holes side by side are two).
func _end_early() -> void:
	var stride: int = ProjectilesScript.DRAW_STRIDE
	_taken.fill(0)
	for h in _last_count:
		var nearest: int = -1
		var best: float = SAME_HOLE * SAME_HOLE
		for n in _count:
			var d: float = _at[n].distance_squared_to(_last_at[h])
			if _taken[n] == 0 and d <= best:
				best = d
				nearest = n
		if nearest >= 0:
			_taken[nearest] = 1
			continue
		if _last_stage[h] >= 7 or _after_count >= MOST_AFTER:
			continue
		var look: CardLook = _last_look[h]
		var a: int = _after_count
		# From the shrink's first frame, or as far into it as it was.
		var into: float = float(maxi(_last_stage[h] - 5, 0)) / (OPEN_FRAMES - 1)
		_after_left[a] = look.fade * (1.0 - into * (1.0 - HOLD_SHARE))
		_after_at[a] = _last_at[h]
		_after_reach[a] = _last_reach[h]
		_after_source[a] = _last_source[h]
		_after_core[a] = _last_core[h]
		_after_key[a] = _last_key[h]
		_after_look[a] = look
		for f in stride:
			_after_rows[a * stride + f] = _last_rows[h * stride + f]
		_after_count += 1


## The last step's holes are this step's again (nothing was drawn since).
func _use_last() -> void:
	var stride: int = ProjectilesScript.DRAW_STRIDE
	_count = _last_count
	for h in _last_count:
		_at[h] = _last_at[h]
		_reach[h] = _last_reach[h]
		_stage[h] = _last_stage[h]
		_source[h] = _last_source[h]
		_core[h] = _last_core[h]
		_key[h] = _last_key[h]
		_look_of[h] = _last_look[h]
		for f in stride:
			_rows[h * stride + f] = _last_rows[h * stride + f]


## This step's holes kept as the last step's, for the next to tell which ended.
func _keep_last() -> void:
	var stride: int = ProjectilesScript.DRAW_STRIDE
	_last_count = _count
	for h in _count:
		_last_at[h] = _at[h]
		_last_reach[h] = _reach[h]
		_last_stage[h] = _stage[h]
		_last_source[h] = _source[h]
		_last_core[h] = _core[h]
		_last_key[h] = _key[h]
		_last_look[h] = _look_of[h]
		for f in stride:
			_last_rows[h * stride + f] = _rows[h * stride + f]


## The early ends run on by `delta`: each one's still clock in its row, drawn by its card's shader, and
## it joins this step's holes (its lens and motes collapse with it); one a frame past its point goes.
func _step_ends(delta: float) -> void:
	var stride: int = ProjectilesScript.DRAW_STRIDE
	var a: int = 0
	var drawn: int = 0
	while a < _after_count:
		# Its shrink runs at its stages' pace (a frame a stage), not the suck's: its burst played already.
		_after_left[a] -= delta * end_pace(_after_look[a].fade)
		if _after_left[a] <= _after_look[a].fade * HOLD_SHARE - 1.0 / FPS:
			_after_count -= 1
			_move_end(_after_count, a)
			continue
		var look: CardLook = _after_look[a]
		var left: float = _after_left[a]
		var stage: int = stage_of(Vector2(ProjectilesScript.STILL_START, left), look.open, look.fade)
		for f in stride:
			_after_drawn[drawn * stride + f] = _after_rows[a * stride + f]
		_after_drawn[drawn * stride + 15] = end_code(_after_rows[a * stride + 15], left)
		drawn += 1
		if _count < MOST_HOLES:
			_at[_count] = _after_at[a]
			_reach[_count] = _after_reach[a]
			_stage[_count] = stage
			_source[_count] = _after_source[a]
			_core[_count] = _after_core[a]
			_key[_count] = _after_key[a]
			_count += 1
		a += 1
	var material := _after_node.material as ShaderMaterial
	_after_node.visible = drawn > 0 and material.shader != null
	_after_node.multimesh.visible_instance_count = drawn
	if drawn > 0:
		_after_node.multimesh.buffer = _after_drawn
		material.set_shader_parameter(&"sim_time", _shot_clock)


## How much faster than real time an early end runs its clock, its look's implosion over `fade`
## seconds: its shrink's two steps a frame each at FPS (never slower than its own).
static func end_pace(fade: float) -> float:
	return maxf(fade * (1.0 - HOLD_SHARE) * FPS / (OPEN_FRAMES - 1), 1.0)


## Early end `from` moved to `to` (the last one into a gap).
func _move_end(from: int, to: int) -> void:
	if from == to:
		return
	var stride: int = ProjectilesScript.DRAW_STRIDE
	_after_left[to] = _after_left[from]
	_after_at[to] = _after_at[from]
	_after_reach[to] = _after_reach[from]
	_after_source[to] = _after_source[from]
	_after_core[to] = _after_core[from]
	_after_key[to] = _after_key[from]
	_after_look[to] = _after_look[from]
	for f in stride:
		_after_rows[to * stride + f] = _after_rows[from * stride + f]


## A still shot's last row float (its kind and still clock, `ProjectileDraw._write_quad`) as it was,
## `coded`, with its clock run on to `left` seconds of life (past every second of its placing).
static func end_code(coded: float, left: float) -> float:
	var kind: float = roundf((1.0 - coded) * ProjectilesScript.KIND_STEPS)
	return 1.0 - (kind + ProjectilesScript.still_code(ProjectilesScript.STILL_START, left)) / ProjectilesScript.KIND_STEPS


## How many early ends it is playing (for tests).
func ends_playing() -> int:
	return _after_count


## Hole `h`'s `many` motes of kind `kind` at Feel's clock `now`, in its ARMS arms (`arm_spot`): each
## arm turns with it, its motes spaced along it and dragged in from its tip to its rim in SPIRAL_TIME,
## the distance left falling as the square of the time left (so they bunch at the rim and thin out
## along the arm, faster and round as they near it); drawn in tight as it implodes, on its point while
## it holds it.
func _spiral(h: int, kind: int, many: int, now: float) -> void:
	var stage: int = _stage[h]
	var reach: float = _reach[h]
	var inner: float = core_of(reach, stage)
	var outer: float = SPIRAL_FROM + SPIRAL_REACH * reach
	if stage >= 5:
		outer = inner + (outer - inner) * (1.0 - float(stage - 4) / OPEN_FRAMES)
	var key: float = _key[h]
	var turn: float = _hash(0.0, key, 4.0) * TAU - now * ARM_SPIN * TAU
	for k in many:
		var arm: int = k % ARMS
		var on_arm: int = (many - arm + ARMS - 1) / ARMS
		var spot: Vector3 = arm_spot(arm, k / ARMS, on_arm, now, _hash(float(k), key, 1.0), turn)
		var distance: float = inner + (outer - inner) * spot.y
		var angle: float = spot.x + (spot.z - 0.5) * ARM_WIDTH / maxf(distance, 1.0)
		var at: Vector2 = _at[h] + Vector2(cos(angle), sin(angle)) * distance
		_placed.put(at, kind, _source[h], _core[h], FAR_AGE * spot.y, _hash(float(k), key, 3.0), LIFE)


## Where the `index`th of the `count` motes of arm `arm` is at Feel's clock `now` (`own` its own number,
## 0 to 1; `turn` the arms' turn now, radians): x the angle of the arm where it is (radians), y how far
## along the arm from the rim it is (0 the rim, 1 the arm's tip), z its place across the stream (0 to 1).
## The arm is fixed in its turn (its angle a matter of how far out it is: ARM_TWIST turns from its tip
## to the rim, its tip trailing), so its motes, moving along it, are dragged in and round: barely round
## at its tip, faster and faster as they near the rim (the twist goes as the square of the time in).
static func arm_spot(arm: int, index: int, count: int, now: float, own: float, turn: float) -> Vector3:
	var p: float = fposmod(now / SPIRAL_TIME + (float(index) + 0.35 * own) / float(maxi(count, 1)), 1.0)
	var left: float = (1.0 - p) * (1.0 - p)
	var angle: float = turn + float(arm) * TAU / float(ARMS) - p * p * ARM_TWIST * TAU
	return Vector3(angle, left, fposmod(own * 7.0, 1.0))


## A number in [0, 1) from three numbers: the same every frame for the same ones.
static func _hash(a: float, b: float, c: float) -> float:
	var s: float = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return s - floorf(s)
