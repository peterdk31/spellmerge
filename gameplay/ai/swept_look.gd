class_name SweptLook
extends ActorLook
## The tracks a sweeping body draws over the floor for a row of shots (docs/milestones/boss-old-broom-2.md, "The Swept
## Rows"): put under an actor, it finds the casts whose `wind_cue` is `sweeps` by itself.
##
## - **As one winds up** a track runs out along every way its shots will fly (`SpellRuntime.carrier_ways`, read as the
##   wind-up begins), as wide as they strike: the warning, in the row's own colour. Its aim must stand still meanwhile (a
##   planted staff's does, `AttackPlan.plants`).
## - **As it leaves** dust jumps up where each shot sets off, and the dust settles over each track behind its shot, so what
##   is still to come stays marked.
## - **Broken off**, or its shots gone with a phase that clears the air, the whole row fades.
##
## A row is one node: its tracks are drawn once, as it begins, and its shader does the rest. It runs on its own clock
## (`_process`, only while there is a row), so a body far off the screen warns too. Drawn only.

const BLANK: int = 2
## The rows that may lie at once; one more takes the oldest's place.
const MOST: int = 8
## How soon a broken row is gone (shares a second), and how long the settling dust reaches behind a shot (px; the shader's).
const GOES: float = 3.0
const SETTLES: float = 90.0
## A track's edges lie so far past what its shots strike (px).
const EDGE: float = 1.0
## The longest way the shader can be told (px).
const LONGEST: float = 4096.0
## The share of the wind-up the tracks are whole at.
const WHOLE_AT: float = 0.85

@export var sweeps: StringName = &""
## Its shader takes `grown` and `passed` (px along the tracks), `shown` (0 to 1), `tint` and `wide` (px); each track's
## colour holds its number (red) and its length (green, a share of `LONGEST`).
@export var shader: Shader = null
## The colour of a row no card infuses (its warning is told white): its shots' own.
@export var own_tint: Color = Color(1.0, 0.86, 0.35)
## The dust at a track's front as it runs out, each `front_every` px of it, and where a shot sets off (cues).
@export var front_cue: StringName = &""
@export var front_every: float = 96.0
@export var leaves_cue: StringName = &""


## One row: its ways, the cast it warns of, and how far it is.
class Row extends Node2D:
	const VIEW_ONLY: bool = true
	var look := ShaderMaterial.new()
	var blank: Texture2D = null
	var ways := PackedVector2Array()
	var longest: float = 0.0
	## What a shot of it strikes either side (px).
	var radius: float = 0.0
	var staff: int = -1
	## The phase its body was in as it swept.
	var phase: int = -1
	var seconds: float = 1.0
	var since: float = 0.0
	var pace: Vector4 = Vector4.ZERO
	var ease_power: float = 1.0
	var grown: float = 0.0
	## How far its shots have flown (px; below 0: they have not left), and for how long (s).
	var passed: float = -1.0
	var flown: float = 0.0
	var shown: float = 0.0

	func _draw() -> void:
		@warning_ignore("integer_division")
		for n in ways.size() / 2:
			var way: Vector2 = ways[n * 2 + 1] - ways[n * 2]
			draw_set_transform(ways[n * 2], way.angle())
			draw_texture_rect(blank, Rect2(0.0, -radius - EDGE, way.length(), 2.0 * (radius + EDGE)), false, Color((n + 0.5) / 32.0, way.length() / LONGEST, 0.0, 1.0))


var _rows: Array[Row] = []
var _next: int = 0


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if _rows.is_empty():
		_make_rows()
	if actor.events != null and not ViewLater.hears(actor.events.cast_winding, _on_cast_winding):
		ViewLater.hear_at(actor.events.cast_winding, _on_cast_winding, _swept_moment.bind(sweeps))
		ViewLater.hear(actor.events.cast_left, _on_cast_left)


func _make_rows() -> void:
	# (Two pixels a side: Godot rounds the offset of half a pixel.)
	var image: Image = Image.create_empty(BLANK, BLANK, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	for n in MOST:
		var row := Row.new()
		row.blank = texture
		row.look.shader = shader
		row.material = row.look
		row.top_level = true
		row.z_as_relative = false
		row.z_index = RoomBase.FLOOR_Z + 1
		row.visible = false
		add_child(row)
		_rows.append(row)
	set_process(false)


## How many rows lie on the floor, and the ways of the one swept last (from, to, from...).
func lying() -> int:
	var found: int = 0
	for row in _rows:
		found += int(row.visible)
	return found


func last_ways() -> PackedVector2Array:
	return _rows[(_next + MOST - 1) % MOST].ways


## The ways of the cast that winds up, if its cue is `swept` (`sweeps`, bound as it is set up: a moment reads no member
## of its view): null leaves the event, before any way is worked out.
func _swept_moment(sent: Array, swept: StringName) -> Variant:
	if actor == null or sent[0] != actor.id or swept == &"" or sent[9] != swept:
		return null
	return [actor.spells.carrier_ways(sent[8], sent[3], sent[4]), actor.spells.carrier_pace(sent[8]), actor.spells.carrier_ease(sent[8])]


func _on_cast_winding(_caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, seconds: float, tint: Color, _look: int, tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array, ways: PackedVector2Array, pace: Vector4, ease_power: float) -> void:
	var view: SpellsView = SpellsView.of(actor.spells)
	# (What a shot strikes either side: a row is always shots.)
	var radius: float = view.carrier_radius(tag) if view != null else 0.0
	var row: Row = _rows[_next]
	_next = (_next + 1) % MOST
	row.ways = ways
	row.longest = 0.0
	@warning_ignore("integer_division")
	for n in ways.size() / 2:
		row.longest = maxf(row.longest, ways[n * 2].distance_to(ways[n * 2 + 1]))
	row.radius = radius
	row.staff = staff
	row.phase = seen.phase
	row.seconds = maxf(seconds, 0.05)
	row.since = 0.0
	row.pace = pace
	row.ease_power = ease_power
	row.grown = 0.0
	row.passed = -1.0
	row.flown = 0.0
	row.shown = 1.0
	row.visible = true
	row.look.set_shader_parameter(&"tint", own_tint if tint == Color.WHITE else tint)
	row.look.set_shader_parameter(&"wide", 2.0 * (radius + EDGE))
	_tell(row)
	row.queue_redraw()
	set_process(true)


func _on_cast_left(caster: int, staff: int) -> void:
	if actor == null or caster != actor.id:
		return
	for row in _rows:
		if row.visible and row.staff == staff and row.passed < 0.0 and row.shown >= 1.0:
			row.passed = 0.0
			row.grown = row.longest
			@warning_ignore("integer_division")
			for n in row.ways.size() / 2:
				LookCues.ask(leaves_cue, actor.id, row.ways[n * 2], (row.ways[n * 2 + 1] - row.ways[n * 2]).normalized())


## Whether the shots of `row` are gone with the phase its body went into since (`EnemyPhase.clears_air`).
func _is_cleared(row: Row) -> bool:
	return seen.phase > row.phase and actor.data != null and actor.data.phases[seen.phase].clears_air


func _process(delta: float) -> void:
	var view: SpellsView = SpellsView.of(actor.spells) if actor != null and actor.spells != null else null
	var any: bool = false
	for row in _rows:
		if not row.visible:
			continue
		row.since += delta
		if row.passed >= 0.0 and row.shown >= 1.0 and not _is_cleared(row):
			# (At their own pace while they live; then the last of the dust settles at the speed they set off with.)
			var left: float = 1.0 - (row.flown + delta * 0.5) / maxf(row.pace.w, 0.001)
			row.passed += row.pace.x * (ProjectileMoves.speed_factor(row.pace.y, row.pace.z, row.ease_power, left) if left > 0.0 else maxf(row.pace.y, 1.0)) * delta
			row.flown += delta
			row.visible = row.passed < row.longest + SETTLES
		elif row.passed < 0.0 and row.shown >= 1.0 and view != null and view.is_winding(actor.id, row.staff) and not seen.is_dying():
			_run_out(row)
		else:
			# (Broken off, its shots gone, or its body.)
			row.shown -= minf(GOES * delta, row.shown)
			row.visible = row.shown > 0.0
		if row.visible:
			_tell(row)
			any = true
	set_process(any)


## The tracks of `row` run out with its wind-up, dust at their fronts.
func _run_out(row: Row) -> void:
	var before: float = row.grown
	row.grown = maxf(before, row.longest * smoothstep(0.0, WHOLE_AT, row.since / row.seconds))
	@warning_ignore("integer_division")
	for n in row.ways.size() / 2:
		# (By turns, so they do not all puff at once.)
		var late: float = front_every * fposmod(n * 0.38, 1.0)
		if floorf((row.grown + late) / front_every) > floorf((before + late) / front_every) and row.grown < row.ways[n * 2].distance_to(row.ways[n * 2 + 1]):
			LookCues.ask(front_cue, actor.id, row.ways[n * 2].move_toward(row.ways[n * 2 + 1], row.grown), (row.ways[n * 2 + 1] - row.ways[n * 2]).normalized())


func _tell(row: Row) -> void:
	row.look.set_shader_parameter(&"grown", row.grown)
	row.look.set_shader_parameter(&"passed", row.passed)
	row.look.set_shader_parameter(&"shown", row.shown)
