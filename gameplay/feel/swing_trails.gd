extends Node2D
## The trails of swings (melee I4; docs/milestones/M2-staffs.md, "Phase I: melee", "The look"),
## drawn by Feel: a brief line at the arc's reach that follows the staff's tip, cooling through the
## ramp (`core/projectiles/shot_swing.gdshader`; the owner's pick A3 from the melee mockup), and the
## sparks it sheds outward and its card particles as motes (spell spectacle 2, S6 item 10): as the
## tip passes a stretch of the arc, that stretch's share of SPARKS sparks (look kind 0, a quarter of
## them in the infusion's ramp, the rest in the player's, as the line) is given off outward from the
## tip, and its share of its cards' particles (4 and 2 a card kind, at most PARTICLES_MOST, as the
## shader had them) back along the way the tip came, as births (`gameplay/feel/births.gd`) of the
## swing's spell (`swing_tag`), so they take its cards' motes. Feel
## calls `step` every frame with its clock; it reads `Spells`' live swings from their plain
## queries (`swing_slots`, `swing_on`, `swing_born`, `swing_age`, `swing_wind`, `swing_sweep`,
## `swing_turned`, ...) and keeps each trail on screen TRAIL_SECONDS past its sweep, after the
## swing itself is over.
##
## The claws' rakes are trails too (their claw marks, the owner, 2026-12-17: "Add claw-mark trails"):
## a second view of swing rows (`SpellsView.rakes`, a row a rake), drawn in the same batches by their
## card's shader (`content/spells/carriers/claws/claws.gdshader`), giving off no motes (each rake's
## `shown_cue` has its own), each on screen only RAKE_SECONDS past its rake (its marks fade fast).
## A flurry's cuts (`SpellsView.cuts`, a row a cut) are drawn the same way, each CUT_SECONDS past its beat.
## A trail is known by its key: its row's `born` and which view it came from (`_key`).
##
## Every trail of one shader is drawn in one batch (the owner, 2026-12-17: "melee trails in one
## batch"): a `MultiMeshInstance2D` a shader (made by `Batches.multimesh()` the first time a trail
## of it shows, so the plain trail's, the Swing card's and the Scythe's are three at most) of the
## swing mesh Feel makes (`Feel.swing_mesh()`, from SWING_QUADS), one instance a trail. A trail's
## swing is its row's (`_write_row`; core/projectiles/swing_row.gdshaderinc), never its material's,
## so the batch's one material holds only what every trail shares (its glow). A trail keeps its slot
## while it shows, and its slot is its row in its shader's batch (the others' rows there are folded
## away), so its seed (its row's) never changes under it. TRAILS_START slots at once, more when more
## swing at once (no limit). A trail follows its swing's hand while the swing lives, then stays
## where it ended. Nothing is allocated while playing, past a new batch or more slots when every one
## is busy.

const SHADER: Shader = preload("res://core/projectiles/shot_swing.gdshader")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
## Trail slots made at once.
const TRAILS_START: int = 16
## Seconds a trail stays after its sweep ends (its slowest spark's life, and a little).
const TRAIL_SECONDS: float = 0.6
## The quad kinds of a trail's mesh (Q_* in `shot_swing.gdshader`): the light round the line, then
## the line.
const SWING_Q_LIGHT: int = 0
const SWING_Q_LINE: int = 1
const SWING_QUADS: Array[Vector3i] = [
	Vector3i(SWING_Q_LIGHT, 1, 0),
	Vector3i(SWING_Q_LINE, 1, 0),
]
## The sparks a whole sweep sheds (the shader drew 28 one-pixel sparks until S6; a spark mote glows
## and starts white-hot, so 16 read as many without thickening the line into a band) and the share
## of them in the infusion's ramp (every fourth, as the line's pixels); its card particles: 4, and 2
## more a card kind, at most PARTICLES_MOST (the shot shaders' MAX_PARTICLES).
const SPARKS: float = 16.0
const INFUSED_SHARE: float = 0.25
const PARTICLES_MOST: int = 12
## The line runs this far inside the reach (LINE_IN in the shader): the sparks leave from it, a
## pixel either side.
const LINE_IN: float = 2.0
## Swings draw where beams do: above the room, under the shots and the flashes.
const SWING_Z: int = 18
## Floats a row: its transform (2D: x, y and origin in two rows of four), its colour and its
## custom data (swing_row.gdshaderinc).
const STRIDE: int = 16

## The views a trail's swing comes from: the swings', the claws' rakes', the flurries' cuts'.
const FROM_SWINGS: int = 0
const FROM_RAKES: int = 1
const FROM_CUTS: int = 2
const VIEWS: int = 3
## Seconds a claws' rake's trail stays after its rake ends (its marks' life, and a little:
## LINE_LIFE in content/spells/carriers/claws/claws.gdshader).
const RAKE_SECONDS: float = 0.22
## Seconds a flurry's cut's trail stays after its beat (its line's life, which its shader counts from where
## the cut fell: LINE_LIFE in content/spells/carriers/katana/storm.gdshader).
const CUT_SECONDS: float = 0.24

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The trail slots, and for each: the swing it shows (its key, `_key`: its `born` and its view; -1 for none), the
## batch it is drawn in (-1 for none: off), the clock time its sweep began and the time it goes (its
## sweep's end plus TRAIL_SECONDS; it is off once the clock is past it), and how far its swing had
## turned at the last step (`swing_turned`: the stretch since is what its tip passed this frame).
var _born: PackedInt64Array = PackedInt64Array()
var _batch: PackedInt32Array = PackedInt32Array()
var _start: PackedFloat64Array = PackedFloat64Array()
var _until: PackedFloat64Array = PackedFloat64Array()
var _turned: PackedFloat32Array = PackedFloat32Array()

## The batches, one a shader, in the order first shown.
var _batches: Array[TrailBatch] = []
## The glow every batch's material was last given (NaN: not yet).
var _glow: float = NAN

## The mesh every trail is drawn as.
var _mesh: ArrayMesh = null


func _init(mesh: ArrayMesh) -> void:
	_mesh = mesh
	top_level = true
	_grow(TRAILS_START)


## Draws the live swings of `swings` (the spell runtime's view's, `SpellsView.swings`; none when null) at Feel's
## clock `now`: a new one takes a free trail, a live one moves its trail to its hand and gives off
## the motes of the stretch its tip passed into `births` (none when null: motes off), and a trail
## past its time goes off. `ramp_of` gives the shader's player for an actor (0-3 a hat ramp, -1
## the enemy ramp); `glow` is how strongly they glow; `shader_of` the shader a swing of a card id
## trails with (its card's `look_shader`, or SHADER; none: SHADER for every swing). `rakes` (the
## claws' rakes, `SpellsView.rakes`; none when null) and `cuts` (the flurries', `SpellsView.cuts`) are drawn
## as swings are, giving off no motes.
func step(swings: SwingView, now: float, ramp_of: Callable, glow: float, births: BirthsScript = null, shader_of: Callable = Callable(), rakes: SwingView = null, cuts: SwingView = null) -> void:
	if glow != _glow:
		_glow = glow
		for batch in _batches:
			(batch.node.material as ShaderMaterial).set_shader_parameter(&"swing_glow", glow)
	_show(swings, FROM_SWINGS, TRAIL_SECONDS, now, ramp_of, births, shader_of)
	_show(rakes, FROM_RAKES, RAKE_SECONDS, now, ramp_of, null, shader_of)
	_show(cuts, FROM_CUTS, CUT_SECONDS, now, ramp_of, null, shader_of)
	for slot in _born.size():
		var batch: int = _batch[slot]
		if batch < 0:
			continue
		if now > _until[slot]:
			_put_in(slot, -1)
			_born[slot] = -1
			continue
		# The seconds since its sweep began (its row's custom alpha), on Feel's clock.
		var drawn: TrailBatch = _batches[batch]
		drawn.rows[slot * STRIDE + 15] = now - _start[slot]
		drawn.dirty = true
	_hand_over()


## The live rows of `swings` (none when null), from the view `from` (FROM_*), at Feel's clock `now`:
## a new one takes a free trail, a live one moves its trail to its hand and gives off the motes of
## the stretch its tip passed into `births` (none when null); each stays `linger` seconds past its
## sweep.
func _show(swings: SwingView, from: int, linger: float, now: float, ramp_of: Callable, births: BirthsScript, shader_of: Callable) -> void:
	if swings == null:
		return
	for at in swings.rows:
		if swings.on[at] == 0:
			continue
		var key: int = _key(swings.born[at], from)
		var slot: int = _born.find(key)
		var fresh: bool = slot < 0
		if fresh:
			slot = _free_trail(now)
			_born[slot] = key
			# Drawn by its card's own shader (docs/milestones/card-looks.md, phase 2): in that
			# shader's batch.
			var shader: Shader = swings.own_shader(at)
			if shader == null:
				shader = SHADER
			if shader == SHADER and shader_of.is_valid():
				shader = shader_of.call(swings.carrier_card(at)) as Shader
			_put_in(slot, _batch_of(shader))
		var sweep: float = swings.sweep(at)
		_start[slot] = now - (swings.age[at] - swings.wind[at])
		_until[slot] = _start[slot] + sweep + linger
		_write_row(slot, swings, at, int(ramp_of.call(swings.actor[at])))
		var turned: float = swings.turned[at]
		if births != null and not fresh:
			_give_off(swings, at, _turned[slot], turned, int(ramp_of.call(swings.actor[at])), births)
		_turned[slot] = turned


## The key of the trail of the swing `born` (0 up) of the view `from` (FROM_*): no two the same.
static func _key(born: int, from: int) -> int:
	return born * VIEWS + from


## Trails on screen (for tests).
func live() -> int:
	var count: int = 0
	for batch in _batch:
		if batch >= 0:
			count += 1
	return count


## The batches drawn so far (one a shader; for tests and the benchmarks).
func batches() -> Array[MultiMeshInstance2D]:
	var nodes: Array[MultiMeshInstance2D] = []
	for batch in _batches:
		nodes.append(batch.node)
	return nodes


## What the trail showing swing `born` (`CarrierSwing.swing_born`) is drawn with, read back from its
## row (for tests): its shader, where its hand is (`origin`), its locked aim (`dir`), its way
## (`side`), half its arc (`half`, radians), its `reach`, its `sweep` (seconds), the seconds since
## its sweep began (`since`), its `ramp` and `look` (its row's colour, `ProjectileManager.look_color`)
## and its `core` colour; empty when none shows it. `from` is the view it is of (FROM_*: a rake's,
## FROM_RAKES).
func trail_of(born: int, from: int = FROM_SWINGS) -> Dictionary:
	var slot: int = _born.find(_key(born, from))
	if slot < 0 or _batch[slot] < 0:
		return {}
	var drawn: TrailBatch = _batches[_batch[slot]]
	var rows: PackedFloat32Array = drawn.rows
	var i: int = slot * STRIDE
	var x := Vector2(rows[i], rows[i + 4])
	var reach: float = x.length()
	var colour := Color(rows[i + 8], rows[i + 9], rows[i + 10], rows[i + 11])
	var red: int = ManagerScript.red_of(colour.r)
	var look: int = ManagerScript.look_of_channels(colour.g, colour.b, colour.a)
	return {
		&"shader": drawn.shader,
		&"origin": Vector2(rows[i + 3], rows[i + 7]),
		&"dir": x / reach if reach > 0.0 else Vector2.RIGHT,
		&"side": -1.0 if rows[i + 1] < 0.0 else 1.0,
		&"half": absf(rows[i + 1]),
		&"reach": reach,
		&"sweep": rows[i + 5],
		&"since": rows[i + 15],
		&"ramp": -1 if look & ManagerScript.LOOK_ENEMY_RAMP != 0 else red % 4,
		&"look": look & ~ManagerScript.LOOK_ENEMY_RAMP,
		&"core": Color(rows[i + 12], rows[i + 13], rows[i + 14], 1.0),
	}


## Writes swing `at` of `swings` into trail `slot`'s row, in its batch: where its hand is, its aim,
## arc, reach and sweep, its look in the ramp `ramp` (0-3 a hat ramp, else the enemy ramp) and its
## core colour (swing_row.gdshaderinc). Kept in step with the swing every frame, so a local stop that
## holds it holds its trail.
func _write_row(slot: int, swings: SwingView, at: int, ramp: int) -> void:
	var drawn: TrailBatch = _batches[_batch[slot]]
	var i: int = slot * STRIDE
	var origin: Vector2 = swings.origin[at]
	var x: Vector2 = swings.dir[at].normalized() * swings.reach(at)
	var half: float = deg_to_rad(swings.arc(at)) * 0.5
	var colour: Color = ManagerScript.look_color(ramp, 0, swings.look(at))
	var tint: Color = swings.tint(at)
	drawn.rows[i] = x.x
	drawn.rows[i + 1] = half if swings.side[at] >= 0 else -half
	drawn.rows[i + 2] = 0.0
	drawn.rows[i + 3] = origin.x
	drawn.rows[i + 4] = x.y
	drawn.rows[i + 5] = swings.sweep(at)
	drawn.rows[i + 6] = 0.0
	drawn.rows[i + 7] = origin.y
	drawn.rows[i + 8] = colour.r
	drawn.rows[i + 9] = colour.g
	drawn.rows[i + 10] = colour.b
	drawn.rows[i + 11] = colour.a
	drawn.rows[i + 12] = tint.r
	drawn.rows[i + 13] = tint.g
	drawn.rows[i + 14] = tint.b
	drawn.dirty = true


## Moves trail `slot` into the batch `batch` (-1: none, off): its row in the batch it leaves is
## folded away (all zero: no reach, nothing drawn).
func _put_in(slot: int, batch: int) -> void:
	var was: int = _batch[slot]
	if was == batch:
		return
	if was >= 0:
		var left: TrailBatch = _batches[was]
		var i: int = slot * STRIDE
		for n in STRIDE:
			left.rows[i + n] = 0.0
		left.dirty = true
	_batch[slot] = batch


## Hands each batch whose rows changed its rows, drawing as far as its last trail.
func _hand_over() -> void:
	for batch in _batches.size():
		var drawn: TrailBatch = _batches[batch]
		if not drawn.dirty:
			continue
		drawn.dirty = false
		var high: int = 0
		for slot in _batch.size():
			if _batch[slot] == batch:
				high = slot + 1
		var multimesh: MultiMesh = drawn.node.multimesh
		multimesh.visible_instance_count = high
		if high > 0:
			multimesh.buffer = drawn.rows


## The batch of `shader`'s trails, made the first time one shows.
func _batch_of(shader: Shader) -> int:
	for batch in _batches.size():
		if _batches[batch].shader == shader:
			return batch
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _mesh
	multimesh.instance_count = _born.size()
	multimesh.visible_instance_count = 0
	var node := MultiMeshInstance2D.new()
	node.multimesh = multimesh
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"swing_lean_past", deg_to_rad(SpellLimits.SWING_LEAN))
	material.set_shader_parameter(&"swing_glow", _glow if not is_nan(_glow) else 1.0)
	node.material = material
	node.top_level = true
	node.z_index = SWING_Z
	add_child(node)
	var made := TrailBatch.new()
	made.node = node
	made.shader = shader
	made.rows.resize(_born.size() * STRIDE)
	_batches.append(made)
	return _batches.size() - 1


## The motes swing `at` of `swings` gives off as its tip turns from `from` to `to` radians (its own
## turning, `swing_turned`), of the ramp `ramp`: the stretch of its arc that hits (its `swing_arc`)
## it passed, that stretch's share of the sparks and of its card particles, into `births`.
func _give_off(swings: SwingView, at: int, from: float, to: float, ramp: int, births: BirthsScript) -> void:
	var half: float = deg_to_rad(swings.arc(at)) * 0.5
	var lo: float = maxf(minf(from, to), -half)
	var hi: float = minf(maxf(from, to), half)
	if half <= 0.0 or hi <= lo:
		return
	var share: float = (hi - lo) / (2.0 * half)
	var origin: Vector2 = swings.origin[at]
	var dir: Vector2 = swings.dir[at].normalized()
	var side: float = 1.0 if swings.side[at] >= 0 else -1.0
	var reach: float = swings.reach(at)
	var tint: Color = swings.tint(at)
	var look: int = swings.look(at)
	var tag: int = swings.tag[at]
	var core: Color = Color(tint.r, tint.g, tint.b, 1.0)
	# Sparks, flung outward from the line where the tip passed.
	for n in births.roll(SPARKS * share):
		var out: Vector2 = dir.rotated(lerpf(lo, hi, births.dice()) * side)
		var from_line: float = reach - LINE_IN - 1.0 + 2.0 * births.dice()
		var infused: bool = births.dice() < INFUSED_SHARE
		if not births.add(origin + out * from_line, out, 0, ramp, look, core if infused else Color.WHITE, tag):
			return
	# Its cards' particles, back along the way the tip came.
	var kinds: int = BirthsScript.emitting_count(look)
	if kinds == 0:
		return
	for n in births.roll(float(mini(4 + 2 * kinds, PARTICLES_MOST)) * share):
		var out: Vector2 = dir.rotated(lerpf(lo, hi, births.dice()) * side)
		var back: Vector2 = Vector2(out.y, -out.x) * side
		if not births.add(origin + out * (reach - LINE_IN), back, births.emitting_layer(look), ramp, look, core, tag):
			return


## A trail that is off or past its time, else a new one: a swing never takes another's trail.
func _free_trail(now: float) -> int:
	for slot in _born.size():
		if _batch[slot] < 0 or now > _until[slot]:
			return slot
	_grow(_born.size() * 2)
	return _free_trail(now)


## Room for `slots` trails: the new slots off, and a row each in every batch.
func _grow(slots: int) -> void:
	var was: int = _born.size()
	_born.resize(slots)
	_batch.resize(slots)
	_start.resize(slots)
	_until.resize(slots)
	_turned.resize(slots)
	for slot in range(was, slots):
		_born[slot] = -1
		_batch[slot] = -1
	for batch in _batches:
		batch.rows.resize(slots * STRIDE)
		batch.node.multimesh.instance_count = slots
		batch.dirty = true


## One shader's batch: its node (its MultiMesh and its material), its shader, its rows (a row a
## slot; grown with the slots, never shrunk) and whether a row changed since they were last handed
## to its MultiMesh.
class TrailBatch:
	var node: MultiMeshInstance2D = null
	var shader: Shader = null
	var rows: PackedFloat32Array = PackedFloat32Array()
	var dirty: bool = false
