extends Node
## The holes' looks past their own art (docs/milestones/black-hole-carrier.md, "How it looks and
## sounds"; the owner, 2026-12-03: "So it starts as a rotating point sucking in motes in a spiral and
## then it grows and flies forward"): a still carrier card whose shots are holes in the world
## (`CarrierCard.look_hole`, a black hole) draws its core and rim itself (its `look_shader`);
## here, for each of its shots drawn this frame:
##  - **the lens:** the floor round it drawn in toward it, one warp circle of the light's
##    (`SpellLight.set_warps`, warp_lens.gd: outside its core, the floor shown further out the
##    nearer the core, deepest there: `lens_depth`), at most `SpellLight.MAX_WARPS` a frame (past them a hole is
##    drawn by its art alone), and none with the Effects row low (`EffectsQuality.hole_warps`);
##  - **its arms:** real motes (drawn each frame, `placed_motes.gd`, as a portal's loose motes are),
##    thrown from `HoleArms.ARMS` spots that circle it a short way out, turning with it (the owner, 2026-12-04:
##    "they should just be emitted from a rotating black hole, at 3-4 spots around it, which will then
##    automatically make them look like arms, when the black hole is moving and rotating"; 3 spots,
##    flowing inward). No arm shape is drawn: each mote is born at a spot (a little jitter), with the
##    spot's turn as its speed, and from then on goes its own way, steered in toward the hole's middle
##    where the hole is now (`fall`), faster as it nears, and is gone at its core; so a turning hole
##    trails curved arms, and a moving one leaves them behind it, by themselves. `HoleArms.MOTES` a hole at most
##    (each hole a ring of them, `hole_arms.gd`), the Effects row's share of them (`EffectsQuality.hole_motes`),
##    shared out past `HoleArms.SHARED_HOLES` holes drawn at once (`HoleArms.share_of`; the owner,
##    2026-12-17: "Shared budget"), in its caster's colours, white-hot as they near its rim.
## Its look is its art's, by its still clock and its card's numbers (`CardLook.open`, its birth;
## `fade`, its implosion: the carrier's last suck and freeze, H6), smooth and eased, never in steps (the
## owner, 2026-12-04: "The collapse of the black hole should happen more smoothly"; `state_of`): born, a
## point, its lens a pixel deep and motes already falling into it (a new hole's motes are run on for
## `HoleArms.WARM_TIME` as it is first seen); opening over OPEN_TIME, its core and its lens growing
## eased out (`ease_open`); imploding over the suck, its core and lens shrinking eased in (`ease_implode`:
## slow, then all at once), its spots throwing no more and its motes drawn in hard, down to a point it
## holds through its freeze (no lens; the last motes falling into it). A hole gone keeps its motes
## falling to where it was until the last is in. Its burst is its end cue's
## (content/cues/black_hole_collapse.tres: the white ring, the shake, the motes thrown).
## Its shots are read as the projectile manager draws them (`watch_body`, `StillShotView`, through the
## spectacle's `still_shots_drawn`), kept as plain numbers until Feel's next step, which draws them: it
## asks nothing of a shot and knows no card by name. View only; allocates nothing a frame.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const HoleArmsScript := preload("res://gameplay/feel/hole_arms.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")

## The most holes it keeps a frame (the rest are drawn by their art alone), and the most that ended
## early it plays the collapse of at once.
const MOST_HOLES: int = 16
const MOST_AFTER: int = 8
## How far a hole may have moved between two frames and still be the same one (world pixels).
const SAME_HOLE: float = 8.0
## The seconds it opens over after its birth (black_hole.gdshader's OPEN_TIME), and the seconds an
## early end runs the rest of its implosion over at most (END_TIME: it burst already).
const OPEN_TIME: float = 0.25
const END_TIME: float = 0.18
## The seconds an early end holds its point before it goes.
const END_HOLD: float = 0.05
## The lens's depth once open, a share of its hit size as drawn, world pixels at its core's edge
## (warp_lens.gdshader's `warp`: less and less out to its edge), from LENS_LEAST to LENS_MOST: 5 for
## the card's core of 10.
const LENS_SHARE: float = 0.5
const LENS_LEAST: float = 1.0
const LENS_MOST: float = 8.0
## The holes it keeps the arms of at once (the drawn, the ended early, and gone ones still emptying),
## and the mote kind they are (content/motes/hole_drift.tres: a pixel, a dash of two as it nears the
## rim).
const TRACKS: int = MOST_HOLES + MOST_AFTER + 8
const KIND: StringName = &"hole_drift"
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
## The holes read since Feel's last step: where, their hit size as drawn, their look's state (`state_of`:
## x opened, -1 born; y imploded), their ramp source, core and key.
var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _state: PackedVector2Array = PackedVector2Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _key: PackedFloat32Array = PackedFloat32Array()
## Each hole's track of arms (`HoleArms.open`; -1 none yet, or none to be had).
var _track: PackedInt32Array = PackedInt32Array()
## Which early end a hole of this step is (`_step_ends`; -1 one drawn), so a track it opens is kept.
var _from_after: PackedInt32Array = PackedInt32Array()
var _count: int = 0
## Each hole's row as the manager drew it (DRAW_STRIDE floats a hole) and its card's look, for one
## that ends early (`_end_early`).
var _rows: PackedFloat32Array = PackedFloat32Array()
var _look_of: Array[CardLook] = []
## The holes of the last step (as `_at`... above, `_last_count` of them), to tell which ended.
var _last_at: PackedVector2Array = PackedVector2Array()
var _last_reach: PackedFloat32Array = PackedFloat32Array()
var _last_state: PackedVector2Array = PackedVector2Array()
var _last_source: PackedInt32Array = PackedInt32Array()
var _last_core: PackedColorArray = PackedColorArray()
var _last_key: PackedFloat32Array = PackedFloat32Array()
var _last_track: PackedInt32Array = PackedInt32Array()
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
## Each early end's still clock's seconds since it was placed, as far as it had opened (one let go as it
## opened shrinks from that size, never first growing to its full one).
var _after_since: PackedFloat32Array = PackedFloat32Array()
var _after_at: PackedVector2Array = PackedVector2Array()
var _after_reach: PackedFloat32Array = PackedFloat32Array()
var _after_source: PackedInt32Array = PackedInt32Array()
var _after_core: PackedColorArray = PackedColorArray()
var _after_key: PackedFloat32Array = PackedFloat32Array()
var _after_track: PackedInt32Array = PackedInt32Array()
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
## The holes' arms: each one's ring of thrown motes, by its track.
var _arms: HoleArmsScript = null
## How many warp circles and motes the last step drew (for tests and the owner's counts).
var warps_drawn: int = 0
var motes_placed: int = 0


func _init() -> void:
	name = "HoleLooks"
	_at.resize(MOST_HOLES)
	_reach.resize(MOST_HOLES)
	_state.resize(MOST_HOLES)
	_source.resize(MOST_HOLES)
	_core.resize(MOST_HOLES)
	_key.resize(MOST_HOLES)
	_track.resize(MOST_HOLES)
	_from_after.resize(MOST_HOLES)
	_rows.resize(MOST_HOLES * ProjectilesScript.DRAW_STRIDE)
	_look_of.resize(MOST_HOLES)
	_last_at.resize(MOST_HOLES)
	_last_reach.resize(MOST_HOLES)
	_last_state.resize(MOST_HOLES)
	_last_source.resize(MOST_HOLES)
	_last_core.resize(MOST_HOLES)
	_last_key.resize(MOST_HOLES)
	_last_track.resize(MOST_HOLES)
	_last_rows.resize(MOST_HOLES * ProjectilesScript.DRAW_STRIDE)
	_last_look.resize(MOST_HOLES)
	_taken.resize(MOST_HOLES)
	_after_left.resize(MOST_AFTER)
	_after_since.resize(MOST_AFTER)
	_after_at.resize(MOST_AFTER)
	_after_reach.resize(MOST_AFTER)
	_after_source.resize(MOST_AFTER)
	_after_core.resize(MOST_AFTER)
	_after_key.resize(MOST_AFTER)
	_after_track.resize(MOST_AFTER)
	_after_rows.resize(MOST_AFTER * ProjectilesScript.DRAW_STRIDE)
	_after_look.resize(MOST_AFTER)
	_after_drawn.resize(MOST_AFTER * ProjectilesScript.DRAW_STRIDE)
	for turn in 2:
		var circles := PackedVector4Array()
		circles.resize(SpellLightScript.MAX_WARPS)
		_warps.append(circles)
	_arms = HoleArmsScript.new(TRACKS)
	_placed = PlacedMotesScript.new(MOTE_Z, "HoleMotes", HoleArmsScript.MOTES * 4)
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
		_state[_count] = state_of(view.clock(n), look.open, look.fade)
		_source[_count] = MotesScript.spell_source(view.ramp(n), view.look(n))
		_core[_count] = view.core(n)
		# A key of its batch's, not of the shot's place in it: a hole ending never moves another's motes.
		_key[_count] = 17.0 if view.enemy else 0.0
		_track[_count] = -1
		view.copy_row(n, _rows, _count * ProjectilesScript.DRAW_STRIDE)
		_look_of[_count] = look
		_count += 1


## A hole's look's state by its still clock `clock` (x the seconds since it was placed, y its life
## left; `StillShotView.clock`), its birth's seconds `birth` and its end's `fade` (its card's
## `look_open`, `look_fade`), as its art's (black_hole.gdshader's `vertex`): x how far it has opened, 0
## to 1 over OPEN_TIME after its birth (-1 while it is born); y how far it has imploded, 0 to 1 over the
## first `1 - HOLD_SHARE` of its fade, 1 (its point) held through the rest. Linear: eased where used.
static func state_of(clock: Vector2, birth: float, fade: float) -> Vector2:
	var opened: float = -1.0 if clock.x < birth else clampf((clock.x - birth) / OPEN_TIME, 0.0, 1.0)
	var imploded: float = 0.0
	if fade > 0.0 and clock.y < fade:
		imploded = clampf((fade - clock.y) / (fade * (1.0 - HOLD_SHARE)), 0.0, 1.0)
	return Vector2(opened, imploded)


## Its opening eased (`state_of`'s x, 0 to 1): quick, then settling (as its art's `ease_open`).
static func ease_open(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)
	return 1.0 - left * left * left


## Its implosion eased (`state_of`'s y, 0 to 1): slow, then all at once (as its art's `ease_implode`).
static func ease_implode(share: float) -> float:
	var t: float = clampf(share, 0.0, 1.0)
	return t * t


## How deep the lens of a hole of hit size `reach` (as drawn) is in look state `state` (world pixels,
## any part of one): LENS_LEAST at its birth, deepening as it opens, shallowing to none as it implodes.
static func lens_depth(reach: float, state: Vector2) -> float:
	var full: float = clampf(reach * LENS_SHARE, LENS_LEAST, LENS_MOST)
	if state.x < 0.0:
		return LENS_LEAST * (1.0 - ease_implode(state.y))
	return lerpf(LENS_LEAST, full, ease_open(state.x)) * (1.0 - ease_implode(state.y))


## Its core as drawn in look state `state`, as its art draws it, for a hit size as drawn `reach`: born
## at BORN_SHARE of it (a POINT at least), growing to it as it opens, shrinking to its POINT as it implodes.
static func core_of(reach: float, state: Vector2) -> float:
	var born: float = minf(reach, maxf(POINT, reach * BORN_SHARE))
	var core: float = born if state.x < 0.0 else lerpf(born, reach, ease_open(state.x))
	return lerpf(core, minf(core, POINT), ease_implode(state.y))


## Feel's step, at Feel's clock `now`: the holes read since the last step lensed through `light` (null:
## no spell light, no lens) up to `warps` of them (the Effects row's), their motes placed into `pool`
## (null: particles off) at `share` of `HoleArms.MOTES`; then the next frame's are read afresh.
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
		var depth: float = lens_depth(_reach[h], _state[h])
		if depth <= 0.0:
			continue
		circles[warps_drawn] = Vector4(_at[h].x, _at[h].y, core_of(_reach[h], _state[h]), depth)
		warps_drawn += 1
	if light != null:
		light.set_warps(circles, warps_drawn)
		if warps_drawn > 0:
			_warp_turn = 1 - _warp_turn
	motes_placed = 0
	# One hole's motes, shared out when many are drawn at once (`HoleArms.share_of`).
	var many: int = HoleArmsScript.share_of(clampi(roundi(HoleArmsScript.MOTES * share), 0, HoleArmsScript.MOTES), _count)
	_follow_arms(now, delta, many, pool != null)
	if _placed.begin(pool, now):
		_arms.step(now, delta, many)
		var kind: int = pool.kind_index(KIND)
		if kind >= 0:
			_arms.draw(_placed, kind)
	else:
		_arms.clear_motes()
		_arms.step(now, delta, 0)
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
	for n in _count:
		_track[n] = -1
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
			_track[nearest] = _last_track[h]
			continue
		if _last_state[h].y >= 1.0 or _after_count >= MOST_AFTER:
			continue
		var look: CardLook = _last_look[h]
		var a: int = _after_count
		# From its shrink's start, or as far into it as it was.
		_after_left[a] = look.fade * (1.0 - _last_state[h].y * (1.0 - HOLD_SHARE))
		_after_since[a] = since_of(_last_state[h].x, look.open)
		_after_at[a] = _last_at[h]
		_after_reach[a] = _last_reach[h]
		_after_source[a] = _last_source[h]
		_after_core[a] = _last_core[h]
		_after_key[a] = _last_key[h]
		_after_track[a] = _last_track[h]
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
		_state[h] = _last_state[h]
		_source[h] = _last_source[h]
		_core[h] = _last_core[h]
		_key[h] = _last_key[h]
		_track[h] = _last_track[h]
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
		_last_state[h] = _state[h]
		_last_source[h] = _source[h]
		_last_core[h] = _core[h]
		_last_key[h] = _key[h]
		_last_track[h] = _track[h]
		_last_look[h] = _look_of[h]
		for f in stride:
			_last_rows[h * stride + f] = _rows[h * stride + f]


## The early ends run on by `delta`: each one's still clock in its row, drawn by its card's shader, and
## it joins this step's holes (its lens and motes collapse with it); one gone past its point goes.
func _step_ends(delta: float) -> void:
	var stride: int = ProjectilesScript.DRAW_STRIDE
	var a: int = 0
	var drawn: int = 0
	for h in _count:
		_from_after[h] = -1
	while a < _after_count:
		# Its shrink runs over END_TIME, not the suck: its burst played already.
		_after_left[a] -= delta * end_pace(_after_look[a].fade)
		if _after_left[a] <= _after_look[a].fade * HOLD_SHARE - END_HOLD * end_pace(_after_look[a].fade):
			_after_count -= 1
			_move_end(_after_count, a)
			continue
		var look: CardLook = _after_look[a]
		var left: float = _after_left[a]
		var state: Vector2 = state_of(Vector2(_after_since[a], left), look.open, look.fade)
		for f in stride:
			_after_drawn[drawn * stride + f] = _after_rows[a * stride + f]
		_after_drawn[drawn * stride + 15] = end_code(_after_rows[a * stride + 15], left, _after_since[a])
		drawn += 1
		if _count < MOST_HOLES:
			_at[_count] = _after_at[a]
			_reach[_count] = _after_reach[a]
			_state[_count] = state
			_source[_count] = _after_source[a]
			_core[_count] = _after_core[a]
			_key[_count] = _after_key[a]
			_track[_count] = _after_track[a]
			_from_after[_count] = a
			_count += 1
		a += 1
	var material := _after_node.material as ShaderMaterial
	_after_node.visible = drawn > 0 and material.shader != null
	_after_node.multimesh.visible_instance_count = drawn
	if drawn > 0:
		_after_node.multimesh.buffer = _after_drawn
		material.set_shader_parameter(&"sim_time", _shot_clock)


## How much faster than real time an early end runs its clock, its look's implosion over `fade`
## seconds: its whole shrink over END_TIME (never slower than its own).
static func end_pace(fade: float) -> float:
	return maxf(fade * (1.0 - HOLD_SHARE) / END_TIME, 1.0)


## Early end `from` moved to `to` (the last one into a gap).
func _move_end(from: int, to: int) -> void:
	if from == to:
		return
	var stride: int = ProjectilesScript.DRAW_STRIDE
	_after_left[to] = _after_left[from]
	_after_since[to] = _after_since[from]
	_after_at[to] = _after_at[from]
	_after_reach[to] = _after_reach[from]
	_after_source[to] = _after_source[from]
	_after_core[to] = _after_core[from]
	_after_key[to] = _after_key[from]
	_after_track[to] = _after_track[from]
	_after_look[to] = _after_look[from]
	for f in stride:
		_after_rows[to * stride + f] = _after_rows[from * stride + f]


## A still shot's last row float (its kind and still clock, `ProjectileDraw._write_quad`) as it was,
## `coded`, with its clock run on to `left` seconds of life and `since` seconds since it was placed
## (past every second of its placing, unless it is told how far it had opened: `since_of`).
static func end_code(coded: float, left: float, since: float = ProjectilesScript.STILL_START) -> float:
	var kind: float = roundf((1.0 - coded) * ProjectilesScript.KIND_STEPS)
	return 1.0 - (kind + ProjectilesScript.still_code(since, left)) / ProjectilesScript.KIND_STEPS


## The seconds since a hole was placed that draw it as far open as `opened` (`state_of`'s x; -1 born),
## its birth `birth` seconds: once open, past every second of its placing.
static func since_of(opened: float, birth: float) -> float:
	if opened < 0.0:
		return birth * 0.5
	if opened >= 1.0:
		return ProjectilesScript.STILL_START
	return birth + opened * OPEN_TIME


## How many early ends it is playing (for tests).
func ends_playing() -> int:
	return _after_count


## This step's holes handed to their arms, `delta` seconds after the last step at Feel's clock `now`:
## each its track (a new one for a hole first seen, its motes run on so it is born with them, `many` at
## most; none with no motes drawn, `drawn` false), where it is, its core as drawn and its spots' distance, throwing while it is not imploding and
## drawn in hard once it is (on to its point).
func _follow_arms(now: float, delta: float, many: int, drawn: bool) -> void:
	for h in _count:
		# A track another hole took this step (one let go while this hole was past MOST_HOLES): its own.
		var fresh: bool = not _arms.is_open(_track[h]) or _arms.is_seen(_track[h])
		if fresh:
			_track[h] = _arms.open(now, _key[h])
			# Kept where the next step looks for it: the last step's holes are this step's first.
			if h < _last_count:
				_last_track[h] = _track[h]
			elif _from_after[h] >= 0:
				_after_track[_from_after[h]] = _track[h]
			if _track[h] < 0:
				continue
		var state: Vector2 = _state[h]
		var inner: float = core_of(_reach[h], state)
		var emit: float = maxf(HoleArmsScript.emit_of(_reach[h]), inner + 1.0)
		var imploding: bool = state.y > 0.0
		_arms.see(_track[h], _at[h], inner, emit, not imploding, imploding, _source[h], _core[h], delta)
		if fresh and drawn and not imploding and many > 0:
			_arms.warm(_track[h], now, many)
