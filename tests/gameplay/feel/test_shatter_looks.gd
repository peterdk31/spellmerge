extends "res://tests/support/suite.gd"
## A boss's shots seen to break as a phase clears the air (`PhaseLook.shatter`): the manager tells the drawing of each
## as it was drawn (`ShotBreaks`) and has it no more, and Feel's `shatter_looks.gd` stops, cracks and bursts them, the
## nearest first, with one sound.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ShatterLooksScript := preload("res://gameplay/feel/shatter_looks.gd")
const BOSS: int = 5
const FROM := Vector2(100.0, 100.0)

var mgr: ManagerScript
var looks: ShatterLooksScript
var shatter: ShotShatter
var heard: Array[StringName] = []


func before_each() -> void:
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.native = false
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	mgr.set_cap(200)
	root.add_child(mgr)
	looks = own(ShatterLooksScript.new()) as ShatterLooksScript
	root.add_child(looks)
	heard = []
	looks.play = func(id: StringName, _at: Vector2) -> void: heard.append(id)
	shatter = ShotShatter.new()
	shatter.hold = 0.3
	shatter.spread = 0.5
	shatter.sound = &"breaks"


func _shot(caster: int, at: Vector2, radius: float = 5.0, still: bool = false) -> int:
	return mgr.spawn(caster, at, Vector2.ZERO if still else Vector2(60.0, 0.0), 9.0, radius, ManagerScript.LAYER_PLAYER, 0, 1, ManagerScript.MOTION_STILL if still else ManagerScript.MOTION_STRAIGHT)


## How much of the stopped shots of `n` is seen, as their shader is told.
func _share(n: int) -> float:
	return (looks._stopped[n].node.material as ShaderMaterial).get_shader_parameter(&"whole_share")


## What every flying thing's shader ends with (`COLOR *= tops_shown()`, tests/gameplay/feel/test_prop_tops.gd) fades it
## whole: a node's `modulate` would change the look a shot reads from COLOR (his eye became a star).
func test_the_shot_shaders_fade_by_their_share() -> void:
	var code: String = FileAccess.get_file_as_string("res://core/projectiles/prop_tops.gdshaderinc")
	check(code.contains("uniform float whole_share = 1.0;") and code.contains("tops_shown_at(tops_at.xy, tops_at.z) * whole_share"), "tops_shown takes it, whole by default")
	for id: String in ["pool", "rune"]:
		check(FileAccess.get_file_as_string("res://content/spells/carriers/%s/%s.gdshader" % [id, id]).contains(" * whole_share;"), "a %s lies on the floor, behind no prop's top, and takes it itself" % id)
	check(looks._shards.self_modulate == Color.WHITE and not FileAccess.get_file_as_string("res://gameplay/feel/shatter_looks.gd").contains("modulate ="), "and no node is dimmed")


func test_a_broken_shot_is_told_as_it_was_drawn() -> void:
	_shot(BOSS, Vector2(150.0, 100.0))
	_shot(BOSS, Vector2(300.0, 200.0), 12.0, true)
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var before: Dictionary[int, PackedFloat32Array] = {}
	for batch in mgr._batch_total:
		if mgr._draw_out[ManagerScript.DRAW_OUT_FIRST + batch] > 0:
			before[batch] = mgr._buffers[batch].slice(0, ManagerScript.DRAW_STRIDE)
	check_equal(before.size(), 2, "a flying one and a still one, each in its batch")
	check_equal(mgr.remove_by_actor(BOSS, shatter, FROM), 2, "both are gone from the game at once")
	check_equal(mgr.get_count(), 0, "and hurt nobody")
	check_equal(mgr.breaks.rows, 2, "the drawing is told of both")
	for n in mgr.breaks.rows:
		var row: PackedFloat32Array = mgr.breaks.drawn.slice(n * ManagerScript.DRAW_STRIDE, (n + 1) * ManagerScript.DRAW_STRIDE)
		var was: PackedFloat32Array = before[mgr.breaks.batch[n]]
		for f in ManagerScript.DRAW_STRIDE:
			check(is_equal_approx(row[f], was[f]), "row %d, number %d: %s, drawn %s" % [n, f, row[f], was[f]])


func test_only_his_and_only_with_a_shatter() -> void:
	_shot(BOSS, Vector2(150.0, 100.0))
	_shot(0, Vector2(200.0, 100.0))
	mgr.remove_by_actor(BOSS)
	check_equal(mgr.breaks.rows, 0, "with none they only end")
	_shot(BOSS, Vector2(150.0, 100.0))
	var wall: int = _shot(BOSS, Vector2(250.0, 100.0), 8.0, true)
	mgr.set_solid(wall, Vector2.RIGHT, 3, 2.0)
	mgr.remove_by_actor(BOSS, shatter, FROM)
	check_equal(mgr.breaks.fades, PackedByteArray([0, 1, 1, 1]), "a shot breaks, a wall's three stones only fade")
	check(mgr.breaks.at.slice(1) == PackedVector2Array([Vector2(248.0, 100.0), Vector2(250.0, 100.0), Vector2(252.0, 100.0)]), "each stone where it stood: %s" % [mgr.breaks.at.slice(1)])
	check_equal(mgr.get_count(), 1, "another's shot flies on")


func test_a_detached_view_is_handed_them_and_nobody_reading_is_bounded() -> void:
	mgr.detach_shot_view()
	_shot(BOSS, Vector2(150.0, 100.0))
	mgr.remove_by_actor(BOSS, shatter, FROM)
	check_equal(mgr.shot_view.breaks.rows, 0, "not before the copy")
	mgr.shot_view.copy_from(mgr)
	check(mgr.shot_view.breaks.rows == 1 and mgr.breaks.rows == 0, "the copy takes them")
	for name: StringName in ShotBreaks.ARRAYS:
		check_equal(mgr.shot_view.breaks.get(name).size(), ManagerScript.DRAW_STRIDE if name == &"drawn" else 1, "%s with them" % name)
	mgr.attach_shot_view()
	check(mgr.shot_view.breaks == mgr.breaks and mgr.breaks.rows == 1, "attached again: the manager's own, with the one not yet read")
	for n in ShotBreaks.MOST / 100 + 2:
		for k in 100:
			_shot(BOSS, Vector2(150.0, 100.0))
		mgr.remove_by_actor(BOSS, shatter, FROM)
	check(mgr.breaks.rows <= ShotBreaks.MOST, "at most so many wait (%d)" % mgr.breaks.rows)


## What lies on the floor (a pool's look) fades where it lies: no shard, no sound, no jump.
func test_what_lies_on_the_floor_only_fades() -> void:
	const POOL: CarrierCard = preload("res://content/spells/carriers/pool/pool.tres")
	var body: int = mgr.register_body(POOL.look_shader, ManagerScript.MESH_QUAD)
	mgr.set_body_ground(body, true, true)
	var pool: int = _shot(BOSS, Vector2(150.0, 100.0), 16.0, true)
	mgr.set_body(pool, body)
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	mgr.remove_by_actor(BOSS, shatter, FROM)
	looks.step(10.0, mgr)
	check(looks.breaking() == 0 and heard.is_empty() and not looks._shards.visible, "nothing breaks, nothing is heard")
	check_equal(looks._stopped.size(), 1, "it is seen still")
	var last: float = _share(0)
	check_equal(last, 1.0, "as it was drawn")
	for frame in ceili((shatter.hold + shatter.spread) * 60.0) - 2:
		looks.step(10.0 + (frame + 1) / 60.0, mgr)
		check(_share(0) <= last and last - _share(0) < 0.1, "it fades, and never in a jump (%.2f after %.2f)" % [_share(0), last])
		last = _share(0)
	check(last < 0.1, "to nothing (%.2f)" % last)
	looks.step(10.1 + shatter.hold + shatter.spread, mgr)
	check(looks._stopped.is_empty() and looks._ends == 0.0, "and it is over")


func test_they_stop_crack_and_burst_from_the_body_outwards() -> void:
	_shot(BOSS, Vector2(120.0, 100.0))
	_shot(BOSS, Vector2(500.0, 100.0))
	_shot(BOSS, Vector2(300.0, 100.0), 20.0)
	mgr.step(1.0 / 60.0)
	mgr.remove_by_actor(BOSS, shatter, FROM)
	looks.step(10.0, mgr)
	check_equal(looks.breaking(), 3, "all three break")
	check_equal(mgr.breaks.rows, 0, "read once")
	check_equal(heard, [&"breaks"] as Array[StringName], "one sound for all")
	check_equal(looks._shards.multimesh.instance_count, 3, "a row of shards each")
	check_equal(looks._stopped.size(), 1, "one batch for one kind of shot")
	check_equal(looks._stopped[0].node.multimesh.instance_count, 3, "all standing in it, whole")
	check_equal(_share(0), 1.0, "as they were drawn")
	var waits: Array[float] = []
	for n in 3:
		waits.append(looks._rows[n * ManagerScript.DRAW_STRIDE + 13])
	check(waits[0] < waits[2] and waits[2] < waits[1], "the nearest bursts first: %s" % [waits])
	check(waits[0] >= shatter.hold and is_equal_approx(waits[1], shatter.hold + shatter.spread), "after the hold, the farthest last")
	var last: float = 1.0
	var clock: float = 0.0
	while clock < shatter.hold - 0.02:
		clock += 1.0 / 60.0
		looks.step(10.0 + clock, mgr)
		check(_share(0) <= last and last - _share(0) < 0.25, "they fade, and never in a jump (%.2f after %.2f)" % [_share(0), last])
		last = _share(0)
	check(last < 0.1, "all but gone as the first burst (%.2f)" % last)
	looks.step(10.0 + shatter.hold + 0.01, mgr)
	check(looks._stopped.is_empty() and looks.breaking() == 3, "gone, their shards alone are left")
	looks.step(10.0 + shatter.hold + shatter.spread + ShatterLooksScript.FLIES + 0.1, mgr)
	check(looks.breaking() == 0 and not looks._shards.visible, "and nothing is left of them")
	check_equal(heard.size(), 1, "still one sound")


## A second clearing while the first still breaks: its shots stand and fade by themselves, beside the others.
func test_two_clearings_at_once() -> void:
	_shot(BOSS, Vector2(150.0, 100.0))
	mgr.remove_by_actor(BOSS, shatter, FROM)
	looks.step(10.0, mgr)
	looks.step(10.22, mgr)
	_shot(BOSS, Vector2(150.0, 100.0))
	mgr.remove_by_actor(BOSS, shatter, FROM)
	looks.step(10.25, mgr)
	check_equal(looks.breaking(), 2, "both break")
	check_equal(looks._stopped.size(), 2, "each with its own")
	check(_share(0) < 0.9 and _share(1) == 1.0, "the second is whole still")
	looks.step(10.4, mgr)
	check_equal(looks._stopped.size(), 1, "the first is gone")
	looks.clear()
	check(looks.breaking() == 0 and looks._stopped.is_empty(), "a room left takes them along")


func test_no_shot_no_sound() -> void:
	mgr.remove_by_actor(BOSS, shatter, FROM)
	looks.step(1.0, mgr)
	check(heard.is_empty() and looks.breaking() == 0, "nothing in the air: nothing breaks")


## The pieces are the whole shot and lie beside each other: their areas add up to the disc's.
func test_the_pieces_are_the_whole_shot() -> void:
	var rim := PackedVector2Array()
	for corner in range(9, ShatterLooksScript.CORNERS.size()):
		rim.append(Vector2.from_angle(deg_to_rad(ShatterLooksScript.CORNERS[corner].x)))
	var whole: float = 0.0
	for n in rim.size():
		whole += rim[n].cross(rim[(n + 1) % rim.size()]) * 0.5
	var arrays: Array = ShatterLooksScript.shard_mesh().surface_get_arrays(0)
	var points: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var middles: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for cut in 2:
		var area: float = 0.0
		for n in range(0, points.size(), 3):
			if int(middles[n].x > ShatterLooksScript.CUT_AT * 0.5) != cut:
				continue
			var part: float = (points[n + 1] - points[n]).cross(points[n + 2] - points[n]) * 0.5
			check(part > 0.0, "piece %d is turned the right way (%.3f)" % [n / 3, part])
			area += part
		check(absf(area - whole) < 0.001, "cut %d: %.3f of %.3f" % [cut, area, whole])
