extends "res://tests/support/suite.gd"
## The view the shots' drawing reads (`ShotView`, core/projectiles/shot_view.gd; perf plan change 4,
## T4-10a): attached it is the manager's own arrays; detached it is a copy, and the drawing
## (`ProjectileDraw.update_draw`, in GDScript and through the native `ShotKernel.count_draw` and
## `draw_shots`) reads only the copy. While the view shares the manager's arrays a read of the
## manager is the same read, so the detached runs are what holds the seam: two games played alike,
## one attached and one detached and copied after each step; then the detached one's manager is
## overwritten (shots killed, slots reused, looks and bodies changed, stepped on) with no copy, and
## both draw again: every drawn byte must still be the attached game's.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DT: float = 1.0 / 60.0
const ROOM: Rect2 = Rect2(-200.0, -200.0, 1600.0, 1000.0)
const CAP: int = 256
## The steps both games play alike: the last orbit shots are younger than ORBIT_GROW at the end,
## so they are drawn between their centre and their place (a read of the clock, their birth and
## their centre).
const STEPS: int = 14
const FIRE: Color = Color(1.0, 0.45, 0.1)

var _mgrs: Array[ManagerScript] = []
var _body: Array[int] = [0, 0]
var _differences: int = 0


func before_each() -> void:
	_mgrs = []
	_body = [0, 0]
	_differences = 0


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; the native draw is not checked")
	return false


## A manager in the tree, with the native kernel or without, its own bus and actor table (wizards
## at 0-3) and a card body drawn as a head.
func _manager(native: bool) -> ManagerScript:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.native = native
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	root.add_child(mgr)
	mgr.set_cap(CAP)
	mgr.set_bounds(ROOM)
	mgr.shot_view.spark_motes = true
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\n// a card's head\n"
	own_body(mgr, shader)
	_mgrs.append(mgr)
	return mgr


func own_body(mgr: ManagerScript, shader: Shader) -> void:
	_body[_mgrs.size() % 2] = mgr.register_body(shader, ManagerScript.MESH_HEAD)


## Step `step` of the game both sides play: a stream of bolts (plain, infused, a card body's, an
## enemy's; some short-lived, so tails end in flight), orbit shots round a wizard, a rune, and with
## `solid` a wall of stones.
func _drive(side: int, step: int, solid: bool) -> void:
	var mgr: ManagerScript = _mgrs[side]
	var sparks: int = 1 << (ManagerScript.LOOK_SPARKS - 1)
	var embers: int = 1 << (ManagerScript.LOOK_EMBERS - 1)
	mgr.set_anchor(1, Vector2(600.0, 300.0))
	for n in 3:
		var life: float = 0.05 if (step + n) % 4 == 0 else 1.5
		var slot: int = mgr.spawn(n % 2, Vector2(40.0, 80.0 + 60.0 * n), Vector2(700.0 + 90.0 * n, 35.0 * (step % 5)), life, 1.5 + n, ManagerScript.LAYER_ENEMY, 0, step * 10 + n + 1)
		if n == 1:
			mgr.set_look(slot, sparks | embers)
			mgr.set_core(slot, FIRE)
		if n == 2 and step % 2 == 0:
			mgr.set_body(slot, _body[side])
	var foe: int = mgr.spawn(ActorsScript.NONE, Vector2(1100.0, 500.0), Vector2(-500.0, -20.0 * step), 1.0, 3.0, ManagerScript.LAYER_PLAYER, 0, 500 + step)
	mgr.set_look(foe, embers)
	if step % 3 == 0:
		var orbit: int = mgr.spawn(1, Vector2(600.0, 300.0), Vector2(260.0, 0.0), 2.0, 3.0, ManagerScript.LAYER_ENEMY, 0, 700 + step)
		mgr.set_orbit(orbit, 90.0, 0.7 * step, 1.5, Vector2(600.0, 300.0) if step % 2 == 0 else Vector2.INF)
		mgr.set_look(orbit, sparks)
		mgr.set_core(orbit, FIRE)
	if step % 5 == 0:
		var rune: int = mgr.spawn(0, Vector2(300.0 + 30.0 * step, 600.0), Vector2.ZERO, 0.6, 12.0, ManagerScript.LAYER_ENEMY, 0, 800 + step, ManagerScript.MOTION_STILL)
		mgr.set_look(rune, sparks)
		if solid and step == 5:
			mgr.set_solid(rune, Vector2(0.6, 0.8), 4, 1.5)


## Records a difference between the two sides.
func _differ(message: String) -> void:
	_differences += 1
	check(false, message)


## What `side`'s last frame drew, as bytes by name: its counts and the clock its shaders were
## handed, its births, every batch's rows and the drawing's own per-slot state after it. Not read
## here: the still views' clock, the merging bodies' lists and the light rows.
func _drawn(side: int) -> Dictionary:
	var mgr: ManagerScript = _mgrs[side]
	var found: Dictionary = {}
	found["counts"] = var_to_bytes([mgr.drawn, mgr.drawn_enemy, mgr.particle_demand, mgr.particle_share, mgr.spark_birth_count, mgr.tail_births,
			mgr.tail_demand, mgr.tail_spacing, mgr.tail_thin_most, mgr._spark_moment, mgr._spark_rng.state, mgr.shot_view._batch_total,
			(mgr._nodes[0].material as ShaderMaterial).get_shader_parameter(&"sim_time")])
	found["births"] = var_to_bytes(mgr.spark_births.slice(0, mgr.spark_birth_count * ManagerScript.SPARK_BIRTH_STRIDE))
	var kernel_drew: bool = mgr._kernel != null and not mgr.shot_view._any_solid
	for batch in mgr.shot_view._batch_total:
		var out: int = mgr._nodes[batch].multimesh.visible_instance_count
		var rows: PackedFloat32Array = mgr._kernel.call(&"buffer", batch) if kernel_drew else mgr._buffers[batch]
		found["batch %d" % batch] = var_to_bytes([out, rows.slice(0, out * ManagerScript.DRAW_STRIDE)])
	var high: int = mgr.shot_view._high
	for name: StringName in [&"_tail_from", &"_tail_carry", &"_tail_n", &"_drawn_seq", &"_drawn_batch", &"_drawn_color", &"_drawn_size", &"_drawn_particles"]:
		found[String(name)] = var_to_bytes(mgr.get(name).slice(0, high))
	for name: StringName in [&"_group_tail", &"_group_ask", &"_group_spacing", &"_group_share"]:
		found[String(name)] = var_to_bytes(mgr.get(name))
	return found


## Names every part of the two sides' last frames that differs; true when none does.
func _compare(what: String) -> bool:
	var a: Dictionary = _drawn(0)
	var b: Dictionary = _drawn(1)
	var same: bool = true
	for part: String in a:
		if a[part] != b.get(part):
			same = false
			_differ("%s: %s differs" % [what, part])
	return same


## The whole run (see the file's doc), with the native kernel or in GDScript, with a solid shot
## (drawn in GDScript either way) or none; the manager overwritten to hold more shots than the
## copy, or `fewer` (a lower highest slot).
func _draws_from_its_copy(native: bool, solid: bool, fewer: bool) -> void:
	_mgrs = []
	var attached: ManagerScript = _manager(native)
	var detached: ManagerScript = _manager(native)
	detached.detach_shot_view()
	check(detached.shot_view.detached and not attached.shot_view.detached, "one game draws from a copy, the other from its manager")
	if native:
		check(detached._kernel != null and detached._job_draw._spark_kernel() != null, "the native kernel draws and rolls the sparks")
	else:
		check(detached._kernel == null, "the GDScript draws")
	var shots_seen: int = 0
	var births_seen: int = 0
	for step in STEPS:
		for side in 2:
			_drive(side, step, solid)
			_mgrs[side].step(DT)
		# The tick's end: the copy. The other game's view is its manager's arrays.
		detached.shot_view.copy_from(detached)
		# The last step's frame is drawn after the manager is overwritten.
		if step == STEPS - 1:
			break
		for side in 2:
			_mgrs[side].update_draw(0.4)
		shots_seen = maxi(shots_seen, attached.drawn)
		births_seen += attached.spark_birth_count
		if not _compare("step %d" % step) and _differences > 8:
			return
	check(shots_seen > 30 and births_seen > 100, "the game drew shots and laid births (%d shots, %d births)" % [shots_seen, births_seen])
	check_equal(_differences, 0, "each frame the same from the copy as from the manager")
	check_equal(detached.shot_view._any_solid, solid, "a solid shot stands, or none")
	check_equal(detached._kernel != null and not detached.shot_view._any_solid, native and not solid, "the kernel drew the shots only with no solid shot")
	var orbits_growing: int = 0
	for slot in attached.get_high():
		if attached._alive[slot] != 0 and attached._motion[slot] == ManagerScript.MOTION_ORBIT and attached.sim_time - attached._born[slot] < ManagerScript.ORBIT_GROW:
			orbits_growing += 1
	check(orbits_growing > 0, "an orbit shot is still drawn on its way out")
	# The detached game's manager is overwritten and plays on; nothing is copied.
	var high_before: int = detached.get_high()
	for slot in high_before:
		if detached._alive[slot] != 0:
			detached.set_look(slot, 1 << (ManagerScript.LOOK_GLINTS - 1))
			detached.set_core(slot, Color(0.2, 0.9, 1.0))
			detached.set_body(slot, 0 if detached._body[slot] != 0 else _body[1])
	# A solid shot's row is turned and shortened where it lies, and another card body numbered.
	for slot: int in detached._solids:
		var wall: ManagerScript.Solid = detached._solids[slot]
		wall.across = Vector2(-0.8, 0.6)
		wall.stones = 2
		wall.gap = 3.0
	var late := Shader.new()
	late.code = "shader_type canvas_item;\n// a card numbered late\n"
	var late_body: int = detached.register_body(late, ManagerScript.MESH_HEAD)
	check(detached.batch_count() > detached.shot_view._batch_total, "the manager has batches the copy does not know")
	for tag in range(1, 900, 1 if fewer else 2):
		detached.remove_by_tag(tag)
	for n in 2 if fewer else 40:
		var slot: int = detached.spawn(ActorsScript.NONE if n % 2 == 0 else 2, Vector2(900.0 - 9.0 * n, 100.0 + 11.0 * n), Vector2(-300.0, 240.0), 2.0, 6.0, ManagerScript.LAYER_PLAYER, 0, 2000 + n)
		detached.set_look(slot, 1 << (ManagerScript.LOOK_MOTES - 1))
		detached.set_body(slot, late_body)
	detached.set_anchor(1, Vector2(100.0, 700.0))
	for n in 5:
		detached.step(DT * 1.7)
	check(detached.sim_time > attached.sim_time and detached._last_delta != attached._last_delta, "the detached game's manager played on")
	check(detached.draw_log.rows > 40, "and told its drawing of it, in rows the copy has not taken (%d)" % detached.draw_log.rows)
	if fewer:
		check(detached.get_high() < high_before and detached.get_high() > 0, "it holds fewer shots, below a lower slot (%d, was %d)" % [detached.get_high(), high_before])
	else:
		check(detached.get_count() > 0, "it holds other shots")
	for side in 2:
		_mgrs[side].update_draw(0.7)
	check(_compare("the manager overwritten, the copy not"), "the frame is drawn from the copy alone")
	var tails: int = 0
	var sparks: int = 0
	for n in attached.spark_birth_count:
		if ManagerScript.is_tail_code(int(attached.spark_births[n * ManagerScript.SPARK_BIRTH_STRIDE + ManagerScript.SPARK_KIND])):
			tails += 1
		else:
			sparks += 1
	check(tails > 0 and sparks > 0, "that frame laid tails and rolled sparks (%d, %d)" % [tails, sparks])
	check(attached.drawn > 30, "and drew the shots (%d)" % attached.drawn)
	# And the copy does follow: the next one draws the game as it is now.
	detached.shot_view.copy_from(detached)
	check_equal(detached.draw_log.rows, 0, "the next copy takes the rows")
	for side in 2:
		_mgrs[side].update_draw(0.7)
	check(detached.shot_view._high == detached.get_high() and detached.shot_view.sim_time == detached.sim_time, "the next copy holds what the manager holds now")
	check(detached.drawn != attached.drawn, "and its frame draws that (%d shots, the other game %d)" % [detached.drawn, attached.drawn])


func test_the_gdscript_draws_from_a_detached_copy() -> void:
	_draws_from_its_copy(false, false, false)
	_draws_from_its_copy(false, false, true)


func test_the_gdscript_draws_a_solid_shot_from_a_detached_copy() -> void:
	_draws_from_its_copy(false, true, false)
	_draws_from_its_copy(false, true, true)


func test_the_native_kernel_draws_from_a_detached_copy() -> void:
	if _native_loaded():
		_draws_from_its_copy(true, false, false)
		_draws_from_its_copy(true, false, true)


func test_native_steps_and_a_solid_shot_draw_from_a_detached_copy() -> void:
	if _native_loaded():
		_draws_from_its_copy(true, true, false)
		_draws_from_its_copy(true, true, true)


## Every array the view names is the manager's own while attached and its own once detached: a
## resize of the manager's shows in the view, or does not.
func test_the_view_shares_the_managers_arrays_until_it_is_detached() -> void:
	var mgr: ManagerScript = _manager(false)
	var view: ShotView = mgr.shot_view
	for name: StringName in ShotView.SIM + ShotView.DRAWN:
		check(typeof(view.get(name)) == typeof(mgr.get(name)) and typeof(mgr.get(name)) >= TYPE_PACKED_BYTE_ARRAY, "%s is the manager's, a packed array" % name)
		var size: int = mgr.get(name).size()
		mgr.get(name).resize(size + 3)
		check_equal(view.get(name).size(), size + 3, "%s attached: the manager's own array" % name)
		mgr.get(name).resize(size)
	mgr.detach_shot_view()
	for name: StringName in ShotView.SIM + ShotView.DRAWN:
		var size: int = mgr.get(name).size()
		# A shot's slots as far as one was written (none yet), the rest whole (perf plan T4-11i2).
		var held: int = view._slots if name in ShotView.SLOTS else size
		check_equal(view.get(name).size(), held, "%s detached: all of the manager's" % name)
		mgr.get(name).resize(size + 3)
		check_equal(view.get(name).size(), held + (3 if name in ShotView.DRAWN else 0), "%s detached: %s" % [name, "the drawing's own, still shared" if name in ShotView.DRAWN else "a copy"])
		mgr.get(name).resize(size)
	mgr.attach_shot_view()
	for name: StringName in ShotView.SIM:
		mgr.get(name).resize(mgr.get(name).size() + 3)
		check_equal(view.get(name).size(), mgr.get(name).size(), "%s attached again: the manager's own array" % name)
		mgr.get(name).resize(mgr.get(name).size() - 3)


## The numbers: told at the draw's start while attached (a shot spawned outside a tick is drawn
## that frame), a copy's until the next copy.
func test_the_views_numbers_are_told_at_the_draw_or_copied() -> void:
	var mgr: ManagerScript = _manager(false)
	mgr.spawn(0, Vector2(100.0, 100.0), Vector2(300.0, 0.0), 1.0)
	mgr.update_draw(0.0)
	check_equal(mgr.drawn, 1, "attached: a shot spawned outside a step is drawn that frame")
	mgr.detach_shot_view()
	mgr.spawn(0, Vector2(100.0, 200.0), Vector2(300.0, 0.0), 1.0)
	mgr.step(DT)
	mgr.update_draw(0.0)
	check_equal(mgr.drawn, 1, "detached: the drawing knows the copy's shots only")
	check_equal(mgr.shot_view.sim_time, 0.0, "and the copy's clock")
	mgr.shot_view.copy_from(mgr)
	mgr.update_draw(0.0)
	check_equal(mgr.drawn, 2, "the next copy brings the new shot")
	check_equal(mgr.shot_view.sim_time, mgr.sim_time, "and the clock")


## Outside a fight: `clear` and `set_cap` copy a detached view again at once, with the rows it held
## forgotten, so the drawing reads no shot that is gone and no slot past a smaller cap.
func test_a_clear_and_a_new_cap_copy_a_detached_view_at_once() -> void:
	var mgr: ManagerScript = _manager(false)
	mgr.detach_shot_view()
	for n in 20:
		mgr.spawn(0, Vector2(100.0, 100.0 + n), Vector2(300.0, 0.0), 1.0)
	mgr.step(DT)
	mgr.shot_view.copy_from(mgr)
	mgr.update_draw(0.5)
	check_equal(mgr.drawn, 20, "the shots are drawn")
	mgr.spawn(0, Vector2(100.0, 300.0), Vector2(300.0, 0.0), 1.0)
	mgr.shot_view.copy_from(mgr)
	check_equal(mgr.shot_view.draw_log.rows, 1, "a copy holds the rows the steps told")
	mgr.clear()
	check_equal(mgr.shot_view._high, 0, "cleared: the copy holds no shot")
	check_equal(mgr.shot_view.draw_log.rows, 0, "and no row of one")
	mgr.update_draw(0.5)
	check_equal(mgr.drawn, 0, "none is drawn")
	for n in 20:
		mgr.spawn(0, Vector2(100.0, 100.0 + n), Vector2(300.0, 0.0), 1.0)
	mgr.shot_view.copy_from(mgr)
	mgr.set_cap(8)
	check_equal(mgr.shot_view._alive.size(), 8, "a new cap: the copy is the new size")
	check_equal(mgr.shot_view._high, 0, "with no shot")
	mgr.update_draw(0.5)
	check_equal(mgr.drawn, 0, "none is drawn")
	mgr.begin_run()
	check(mgr.shot_view.detached, "a run's start keeps the view detached")
	mgr.spawn(0, Vector2(100.0, 100.0), Vector2(300.0, 0.0), 1.0)
	mgr.shot_view.copy_from(mgr)
	mgr.update_draw(0.5)
	check_equal(mgr.drawn, 1, "and its copy follows the renewed arrays")


## A detached view's copy takes the manager's rows after the ones it holds, in order; attached
## again, the rows not yet drawn go back before the manager's newer ones.
func test_the_rows_go_with_the_copy_in_order() -> void:
	var mgr: ManagerScript = _manager(false)
	mgr.detach_shot_view()
	var first: int = mgr.spawn(0, Vector2(10.0, 10.0), Vector2(300.0, 0.0), 1.0)
	mgr.shot_view.copy_from(mgr)
	var second: int = mgr.spawn(0, Vector2(20.0, 20.0), Vector2(300.0, 0.0), 1.0)
	mgr.shot_view.copy_from(mgr)
	var held: ShotDrawLog = mgr.shot_view.draw_log
	check_equal(mgr.draw_log.rows, 0, "the manager's rows went with the copies")
	check(held.rows == 2 and held.slot[0] == first and held.slot[1] == second, "in the order they were told")
	check(held.at[1] == Vector2(20.0, 20.0) and held.seq[1] == mgr._seq[second], "whole")
	var third: int = mgr.spawn(0, Vector2(30.0, 30.0), Vector2(300.0, 0.0), 1.0)
	mgr.attach_shot_view()
	check(mgr.shot_view.draw_log == mgr.draw_log, "attached again: the manager's own log")
	check(mgr.draw_log.rows == 3 and mgr.draw_log.slot[0] == first and mgr.draw_log.slot[2] == third, "with the rows not yet drawn first")


## What the view answers of single shots (ASKED in its class doc), slot by slot and past both ends,
## beside the manager's own answers: true when every one is the same.
func _asks_as(view: ShotView, mgr: ManagerScript, what: String) -> bool:
	var wrong: PackedStringArray = PackedStringArray()
	if view.guarded_count() != mgr.guarded_count() or view.bounds() != mgr.bounds():
		wrong.append("the guarded shots' count or the bounds")
	if view.slot_count() != mgr._cap or view.slot_high() != mgr._high:
		wrong.append("the slots' count or the highest in use")
	for n in range(-1, mgr.guarded_count() + 2):
		if view.guarded_slot(n) != mgr.guarded_slot(n):
			wrong.append("guarded slot %d" % n)
	for slot in range(-2, CAP + 2):
		if view.is_alive(slot) != mgr.is_alive(slot) or view.get_shield_of(slot) != mgr.get_shield_of(slot) or view.get_seq_of(slot) != mgr.get_seq_of(slot) \
				or view.get_tag_of(slot) != mgr.get_tag_of(slot) or view.get_actor_of(slot) != mgr.get_actor_of(slot) or view.get_position_of(slot) != mgr.get_position_of(slot) \
				or view.get_radius_of(slot) != mgr.get_radius_of(slot) or view.get_solid_half_of(slot) != mgr.get_solid_half_of(slot) \
				or view.get_look_of(slot) != mgr.get_look_of(slot) or view.get_core_of(slot) != mgr.get_core_of(slot):
			wrong.append("slot %d" % slot)
	for actor in range(-1, ManagerScript.ACTORS + 1):
		if view.get_anchor(actor) != mgr.get_anchor(actor):
			wrong.append("anchor %d" % actor)
	if not wrong.is_empty():
		print("%s: the view and the manager differ: %s" % [what, ", ".join(wrong.slice(0, 12))])
	return wrong.is_empty()


## Shielded shots (one a wall, one of an enemy), ended shots whose slots keep their numbers, an
## anchor: the game `_asks_as` reads. Returns the wall's slot.
func _guarded_game(mgr: ManagerScript, step: int) -> int:
	_drive(_mgrs.find(mgr), step, false)
	var wall: int = mgr.spawn(0, Vector2(300.0, 200.0 + step), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 900 + step, ManagerScript.MOTION_STILL)
	mgr.set_solid(wall, Vector2(0.6, 0.8), 4, 1.5)
	mgr.set_shield(wall, 2 + step)
	var bolt: int = mgr.spawn(ActorsScript.NONE if step % 2 == 0 else 2, Vector2(500.0, 400.0), Vector2(90.0, 10.0 * step), 3.0, 2.0 + step, ManagerScript.LAYER_PLAYER, 0, 950 + step)
	mgr.set_shield(bolt, 1)
	mgr.set_anchor(2 + step, Vector2(40.0 * step, 77.0))
	return wall


## Feel's questions about single shots (perf plan T4-10f): attached, each is the manager's answer
## at once, with no `publish` (these readers step without the drawing); detached, each is the last
## copy's while the manager plays on, its shots ended, its slots reused, its room laid anew.
func test_the_view_answers_for_single_shots_as_the_manager_does() -> void:
	var mgr: ManagerScript = _manager(false)
	var view: ShotView = mgr.shot_view
	check(_asks_as(view, mgr, "empty"), "an empty manager: the same")
	for step in 4:
		_guarded_game(mgr, step)
		mgr.step(DT)
		check(_asks_as(view, mgr, "attached, step %d" % step), "attached, every answer is the manager's at once (step %d)" % step)
	check(view.guarded_count() >= 4, "shots guard (%d)" % view.guarded_count())
	mgr.set_cap(CAP * 2)
	mgr.set_bounds(ROOM.grow(64.0))
	check(_asks_as(view, mgr, "a new cap") and view.get_seq_of(CAP + 1) == mgr.get_seq_of(CAP + 1) and view.bounds() == ROOM.grow(64.0), "a cap and bounds set anew are read through, with no publish")
	mgr.set_cap(CAP)
	# Detached: a twin plays the same game and stops; the detached one plays on with no copy.
	_mgrs = []
	var twin: ManagerScript = _manager(false)
	mgr = _manager(false)
	view = mgr.shot_view
	var wall: int = -1
	for step in 4:
		_guarded_game(twin, step)
		twin.step(DT)
		wall = _guarded_game(mgr, step)
		mgr.step(DT)
	mgr.detach_shot_view()
	check(_asks_as(view, twin, "detached") and _asks_as(view, mgr, "detached"), "detached, the copy holds the game as it is")
	check(view.get_shield_of(wall) > 0 and view.get_solid_half_of(wall).length() > 1.0 and view.get_actor_of(wall) == 0, "a shielded wall among them")
	var guarded: int = view.guarded_count()
	for slot in mgr.get_high():
		if mgr.is_alive(slot) and slot % 2 == 0:
			mgr._kill(slot)
		elif mgr.is_alive(slot):
			mgr.set_shield(slot, 9)
			mgr.set_look(slot, 1 << (ManagerScript.LOOK_GLINTS - 1))
			mgr.set_core(slot, Color(0.2, 0.9, 1.0))
	for wall_slot: int in mgr._solids:
		(mgr._solids[wall_slot] as ManagerScript.Solid).stones = 9
	for step in range(4, 9):
		_guarded_game(mgr, step)
		mgr.step(DT * 1.3)
	mgr.set_anchor(2, Vector2(-5.0, -5.0))
	mgr.clear_anchor(3)
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	check(mgr.guarded_count() != guarded and mgr.bounds() != twin.bounds(), "the manager played on (%d guard, %d in the copy)" % [mgr.guarded_count(), guarded])
	check(not _asks_as(view, mgr, "(as it must) the copy against its manager"), "its manager answers otherwise now")
	check(_asks_as(view, twin, "the copy against the game as it was"), "with no copy, every answer is still the copied game's")
	view.copy_from(mgr)
	check(_asks_as(view, mgr, "copied again"), "copied again, the manager's as it is now")
	mgr.attach_shot_view()
	_guarded_game(mgr, 9)
	check(_asks_as(view, mgr, "attached again"), "attached again, the manager's own at once")


## This machine's side of the drawing (LOOKS in the view's class doc; perf plan T4-10f): the two
## switches are the view's own, set by the frame and kept through a detach, a copy and an attach,
## and what the last drawing made is read off the view: the births, the tails' rows, and each
## batch's light rows, counted as the drawing counted the batches (the copy's, detached, while the
## manager numbers another body).
func test_the_frames_switches_and_the_drawings_makings_are_the_views() -> void:
	var mgr: ManagerScript = _manager(false)
	var view: ShotView = mgr.shot_view
	var quad := Shader.new()
	quad.code = "shader_type canvas_item;\n// a still card's body\n"
	var quad_body: int = mgr.register_body(quad, ManagerScript.MESH_QUAD)
	check(_body[0] > 0 and quad_body > 0 and quad_body != _body[0], "a head body and a quad body are numbered")
	check(not ("spark_motes" in mgr) and not ("light_rows_wanted" in mgr), "the manager holds neither switch")
	view.spark_motes = false
	for step in 3:
		_drive(0, step, false)
		mgr.step(DT)
	mgr.update_draw(0.5)
	check(mgr.drawn > 5 and view.spark_birth_count() == 0 and view.tail_rows() == 0, "nothing takes the births: none made, no tail rows")
	var lit: int = 0
	for batch in view.batch_count():
		lit += view.light_count(batch)
	check_equal(lit, 0, "nobody wants the light rows: none kept")
	view.spark_motes = true
	view.light_rows_wanted = true
	for step in range(3, 6):
		_drive(0, step, false)
		mgr.step(DT)
	mgr.update_draw(0.5)
	check(view.spark_birth_count() > 0 and view.spark_birth_count() == mgr.spark_birth_count and view.tail_rows() == mgr.tail_births_cap, "births made (%d), and the tails' rows" % view.spark_birth_count())
	check(view.spark_births.size() >= view.spark_birth_count() * ManagerScript.SPARK_BIRTH_STRIDE, "in the view's births")
	check_equal(view.batch_count(), mgr.batch_count(), "attached, the manager's batches")
	var same: bool = true
	for batch in view.batch_count():
		lit += view.light_count(batch)
		same = same and view.batch_mesh(batch) == mgr.batch_mesh(batch) and view.light_count(batch) == mgr.light_count(batch) and view.light_rows(batch) == mgr.light_rows(batch)
	check(same and lit == mgr.drawn, "each batch's mesh and light rows as the manager has them (%d rows, %d shots drawn)" % [lit, mgr.drawn])
	check_equal(view.batch_mesh(ManagerScript.body_batch(_body[0], false)), ManagerScript.MESH_HEAD, "a head body's batch draws heads")
	check_equal(view.batch_mesh(ManagerScript.body_batch(quad_body, true)), ManagerScript.MESH_QUAD, "a quad body's batch draws quads")
	mgr.detach_shot_view()
	check(view.spark_motes and view.light_rows_wanted, "detached, the switches stand")
	var batches: int = view.batch_count()
	var late := Shader.new()
	late.code = "shader_type canvas_item;\n// a still card numbered late\n"
	var late_body: int = mgr.register_body(late, ManagerScript.MESH_QUAD)
	check(mgr.batch_count() == batches + 2 and view.batch_count() == batches, "the manager numbers a body: the view counts the copy's batches")
	check_equal(view.batch_mesh(ManagerScript.body_batch(late_body, false)), ManagerScript.MESH_QUAD, "a batch past the copy's is a quad's, as one unknown is")
	mgr.update_draw(0.5)
	lit = 0
	for batch in view.batch_count():
		lit += view.light_count(batch)
	check(lit == mgr.drawn and lit > 0, "a frame drawn from the copy: its light rows by the copy's batches (%d)" % lit)
	view.copy_from(mgr)
	check(view.batch_count() == batches + 2 and view.spark_motes and view.light_rows_wanted, "copied: the batches as they are now, the switches as the frame set them")
	check(view.batch_mesh(ManagerScript.body_batch(_body[0], false)) == ManagerScript.MESH_HEAD and view.batch_mesh(ManagerScript.body_batch(quad_body, false)) == ManagerScript.MESH_QUAD and view.batch_mesh(ManagerScript.body_batch(late_body, false)) == ManagerScript.MESH_QUAD, "and each body's mesh from the copy")
	mgr.attach_shot_view()
	check(view.spark_motes and view.light_rows_wanted, "attached again, the switches stand")


## A detached copy takes a shot's slots only as far as a shot was ever written (the manager's
## `_slots_used`, perf plan T4-11i2), every slot past it the manager's zeros: a slot whose shot
## ended keeps its numbers in the copy as in the manager, a run's start writes none, a restore's
## rows may lie anywhere (the whole cap).
func test_a_copy_holds_the_slots_a_shot_was_written_into() -> void:
	var mgr: ManagerScript = _manager(false)
	var view: ShotView = mgr.shot_view
	mgr.detach_shot_view()
	check_equal(view._slots, 0, "no shot yet: no slot copied")
	var slots: PackedInt32Array = PackedInt32Array()
	for n in 6:
		slots.append(mgr.spawn(n % 4, Vector2(100.0 + n, 100.0), Vector2(300.0, 0.0), 1.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 700 + n))
	mgr.step(DT)
	view.copy_from(mgr)
	check_equal(view._slots, mgr._slots_used, "the copy holds the slots written")
	check(view._slots >= 6 and view._slots < CAP, "six of the cap (%d)" % view._slots)
	for name: StringName in ShotView.SLOTS:
		check_equal(view.get(name), mgr.get(name).slice(0, view._slots), "%s: the manager's as far as a shot was written" % name)
		var past: Variant = mgr.get(name).slice(view._slots)
		var zeros: Variant = mgr.get(name).slice(0, 0)
		zeros.resize(past.size())
		check_equal(past, zeros, "%s: the manager's zeros past it" % name)
	# The last shots end: the manager's high drops, their slots keep their numbers.
	for n in range(3, 6):
		mgr._kill(slots[n])
	mgr.step(DT)
	view.copy_from(mgr)
	check(mgr.get_high() <= slots[3], "the high dropped (%d)" % mgr.get_high())
	check_equal(view._slots, mgr._slots_used, "the slots written are still copied")
	check(_asks_as(view, mgr, "ended shots past the high"), "every answer is the manager's, ended slots too")
	check_equal(view.get_seq_of(slots[5]), mgr.get_seq_of(slots[5]), "an ended shot's number is kept")
	check_equal(view.get_actor_of(CAP - 1), mgr.get_actor_of(CAP - 1), "a slot never written answers the manager's zero")
	check_equal(view.get_seq_of(CAP - 1), 0, "sequence 0, as the manager's")
	# A restore's rows may lie anywhere: the whole cap is copied after one.
	mgr.rebuild_derived()
	check_equal(view._slots, CAP, "after a restore the whole cap")
	check(_asks_as(view, mgr, "restored"), "every answer the manager's")
	# A run's start: fresh arrays, no slot written.
	mgr.begin_run()
	check_equal(mgr._slots_used, 0, "a run's start writes no slot")
	check_equal(view._slots, 0, "and the copy holds none")
	# The room's bounds are set again after the renewed arrays are linked: the next hand-over's.
	view.copy_from(mgr)
	check(_asks_as(view, mgr, "a run's start"), "every answer the manager's")


## A log takes another's rows whole and in order (perf plan T4-11i2, `ShotDrawLog.take_from`): by
## swapping arrays while it holds none, after its own rows while it holds some, growing past its
## size; the other is left with none.
func test_a_draw_log_takes_the_rows_in_order() -> void:
	var held := ShotDrawLog.new()
	var told := ShotDrawLog.new()
	var expected: Array = []
	var fill: Callable = func(count: int, first: int) -> void:
		for n in count:
			var k: int = first + n
			if k % 2 == 0:
				told.born(k, Vector2(k, -k), 1000 + k)
				expected.append([ShotDrawLog.BORN, k, Vector2(k, -k), 1000 + k])
			else:
				told.ended(k, Vector2(-k, k), 2000 + k, Color(0.1, 0.2, float(k % 7) / 7.0), k % 5, k % 4, k, 3000 + k)
				expected.append([ShotDrawLog.ENDED, k, Vector2(-k, k), 2000 + k, Color(0.1, 0.2, float(k % 7) / 7.0), k % 5, k % 4, k, 3000 + k])
	var same: Callable = func() -> bool:
		if held.rows != expected.size():
			return false
		for row in held.rows:
			var want: Array = expected[row]
			var got: Array = [held.kind[row], held.slot[row], held.at[row], held.seq[row]]
			if want[0] == ShotDrawLog.ENDED:
				got.append_array([held.core[row], held.group[row], held.ramp[row], held.look[row], held.tag[row]])
			if got != want:
				return false
		return true
	fill.call(5, 0)
	held.take_from(told)
	check(same.call() and told.rows == 0, "an empty log takes the rows whole (swapped)")
	fill.call(300, 5)
	held.take_from(told)
	check(same.call() and told.rows == 0, "a log holding rows takes the next after them, past its first size (%d rows)" % held.rows)
	fill.call(2, 305)
	held.take_from(told)
	check(same.call(), "and again")
	for name: StringName in ShotDrawLog.ARRAYS:
		check(held.get(name).size() >= held.rows and held.get(name).size() == held.kind.size(), "%s as long as the others and the rows" % name)
	held.take_from(told)
	check(same.call(), "nothing to take changes nothing")
	held.clear()
	expected.clear()
	fill.call(3, 0)
	held.take_from(told)
	check(same.call(), "a log the frame emptied takes the next rows")
