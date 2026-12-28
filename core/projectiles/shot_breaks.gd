class_name ShotBreaks
extends RefCounted
## The shots that a cleared air broke (`Spells.clear_air`, `clear_left`, `break_shots` with a `ShotShatter`), as they were last drawn, for the
## drawing alone (Feel's `shatter_looks.gd`): one row a shot, written as it is removed. The game has no shot any more:
## a row only says what to draw where it was.
##
## Two of them, as the draw log's (`ShotDrawLog`): the steps write the manager's (`ProjectileManager.breaks`), the
## drawing reads and empties the view's (`ShotView.breaks`), which is the manager's own while the view is attached and
## takes the rows with each copy once it is detached. With nobody to read them, at most MOST rows wait: past that the
## old ones are forgotten. Not state (core/sim/README.md): the manager's DERIVED `breaks`.

const VIEW_ONLY: bool = true
const Manager := preload("res://core/projectiles/projectile_manager.gd")
## The most rows that wait for a reader: more than any cap.
const MOST: int = 4096
const ARRAYS: Array[StringName] = [&"batch", &"at", &"origin", &"radius", &"ramp", &"core", &"drawn", &"how", &"fades"]

var rows: int = 0
## Each row's batch (`ProjectileDraw.batch_for`), place, the place it breaks outwards from, hit radius, ramp and core.
var batch: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var origin: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var ramp: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
## Its row in its batch (`Manager.DRAW_STRIDE` floats).
var drawn: PackedFloat32Array = PackedFloat32Array()
var how: Array[ShotShatter] = []
## 1: it does not break, it only fades out where it is (a wall's stone, what lies on the floor: a pool, a field).
var fades: PackedByteArray = PackedByteArray()


## The shot in `slot` of `pm`, alive still, breaks as `shatter` says, outwards from `from`; a wall's row of stones and
## what lies on the floor only fade. A round solid one (a bell) is drawn by its own view, which fades it itself.
func tell(pm: Manager, slot: int, from: Vector2, shatter: ShotShatter) -> void:
	var solid: Manager.Solid = pm._solids.get(slot) if pm._any_solid else null
	if solid != null and solid.rim > 0.0:
		return
	if rows + (solid.stones if solid != null else 1) > MOST:
		clear()
	var place: Vector2 = pm._job_moves._drawn_at(slot, pm._pos[slot])
	if solid == null:
		_tell_one(pm, slot, place, ProjectileDraw.way_of(pm._facing[slot], pm._vel[slot]), from, shatter, pm.body_on_floor(pm._body[slot]))
		return
	# (Where its stones stand: `ProjectileDraw._write_stones`.)
	var first: Vector2 = place - ProjectileWalls.solid_half(solid, pm._radius[slot])
	for n in solid.stones:
		_tell_one(pm, slot, first + solid.across * solid.gap * pm._radius[slot] * n, solid.across, from, shatter, true)


## One row: the shot in `slot`, or a stone of it, as drawn at `place` turned along `way`.
func _tell_one(pm: Manager, slot: int, place: Vector2, way: Vector2, from: Vector2, shatter: ShotShatter, only_fades: bool) -> void:
	var quad: bool = (pm._flags[slot] & Manager.F_QUAD) != 0
	var look: Color = Manager.look_color(pm._ramp[slot], Manager.look_core_zoom(pm._radius[slot]), pm._look[slot])
	var body: int = pm._body[slot]
	var into: int = ProjectileDraw.batch_for(body, quad, pm._ramp[slot], pm._body_meshes)
	batch.append(into)
	at.append(place)
	origin.append(from)
	radius.append(pm._radius[slot])
	ramp.append(pm._ramp[slot])
	core.append(pm._core[slot])
	how.append(shatter)
	fades.append(1 if only_fades else 0)
	drawn.resize((rows + 1) * Manager.DRAW_STRIDE)
	var row: int = rows * Manager.DRAW_STRIDE
	if quad:
		var size: float = ProjectileDraw.size_for(into, body, pm._radius[slot], pm._body_exact)
		ProjectileDraw._write_quad(drawn, row, way, size, place, look, pm._core[slot], Manager.KIND_RUNE, 0.0, ProjectileDraw.still_code(pm.sim_time - pm._born[slot], pm._life[slot]))
	else:
		ProjectileDraw._write_head(drawn, row, place, Manager.HEAD_LIVE, look, pm._core[slot], pm._pos[slot] - pm._prev[slot], pm._radius[slot])
		if pm._radius[slot] >= Manager.GIANT_FROM:
			drawn[row + 5] = ProjectileDraw.young_flags(Manager.HEAD_LIVE, pm.sim_time - pm._born[slot])
	rows += 1


## Every row of `other`, after this one's own; `other` forgets them.
func take_from(other: ShotBreaks) -> void:
	if other.rows == 0:
		return
	if rows + other.rows > MOST:
		clear()
	for name: StringName in ARRAYS:
		get(name).append_array(other.get(name))
	rows += other.rows
	other.clear()


func clear() -> void:
	rows = 0
	for name: StringName in ARRAYS:
		get(name).clear()
