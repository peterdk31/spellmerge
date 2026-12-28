extends "res://tests/support/suite.gd"
## The players' giants (`ShotGiants`; docs/CARRIERS.md, "Size"): their rows say their hit radius and how young they are, the
## drawing finds them in GDScript and natively alike, and the enemies' shots are told of them, so one over a sun is seen.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BOLT: Shader = preload("res://content/spells/carriers/bolt/bolt.gdshader")
const FOE: int = 5
const GIANT: float = 32.0


func _manager(native: bool) -> ManagerScript:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.native = native
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 2000.0, 2000.0))
	mgr.set_cap(200)
	root.add_child(mgr)
	return mgr


func _shot(mgr: ManagerScript, caster: int, at: Vector2, radius: float, still: bool = false, life: float = 5.0) -> int:
	return mgr.spawn(caster, at, Vector2.ZERO if still else Vector2(60.0, 0.0), life, radius, ManagerScript.LAYER_ENEMY, 0, 1, ManagerScript.MOTION_STILL if still else ManagerScript.MOTION_STRAIGHT)


func _enemies_told(mgr: ManagerScript) -> int:
	var told: Variant = (mgr._nodes[ManagerScript.BATCH_ENEMY].material as ShaderMaterial).get_shader_parameter(&"giants_on")
	return 0 if told == null else int(told)


func test_only_a_players_big_flying_shots_are_giants() -> void:
	var mgr: ManagerScript = _manager(false)
	_shot(mgr, 0, Vector2(100.0, 100.0), GIANT)
	_shot(mgr, 0, Vector2(100.0, 300.0), ManagerScript.GIANT_FROM - 1.0)
	_shot(mgr, FOE, Vector2(100.0, 500.0), GIANT)
	_shot(mgr, 0, Vector2(100.0, 700.0), GIANT, true)
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check_equal(mgr.giants.seen, 1, "one: not a small one, a foe's, or a rune")
	check(mgr.giants.shown[0].is_equal_approx(Vector4(101.0, 100.0, GIANT, 1.0)), "where it is drawn, as big as it hits: %s" % mgr.giants.shown[0])
	check_equal(_enemies_told(mgr), 1, "the enemies' shots are told")


func test_a_giant_that_bursts_still_shines_and_then_no_more() -> void:
	var mgr: ManagerScript = _manager(false)
	_shot(mgr, 0, Vector2(100.0, 100.0), GIANT, false, 0.1)
	_shot(mgr, FOE, Vector2(100.0, 500.0), 5.0)
	for i in 12:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check_equal(mgr.giants.rows, 1, "Feel is told it ended")
	check_equal(mgr.giants.seen, 1, "and an enemy's shot is still seen over its burst")
	check(mgr.giants.shown[0].w <= 1.0 and mgr.giants.shown[0].w > 0.0, "fading")
	for i in ceili(ShotGiants.BURST * 60.0) + 1:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
	check_equal(mgr.giants.seen, 0, "then it is gone")
	check_equal(_enemies_told(mgr), 0, "and the enemies' shots are told so")


## A new run's clock starts at 0 again, a restored snapshot's a little back: the old bursts never shine again.
func test_a_clock_set_back_leaves_no_ghosts() -> void:
	var mgr: ManagerScript = _manager(false)
	_shot(mgr, 0, Vector2(100.0, 100.0), GIANT, false, 0.1)
	_shot(mgr, FOE, Vector2(100.0, 500.0), 5.0, false, 60.0)
	for i in 120:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
	var ghosts: int = 0
	mgr.sim_time = 0.0
	for i in 120:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		ghosts += mgr.giants.seen
	check_equal(ghosts, 0, "none in a run as long as the last")


func test_shots_cleared_leave_no_giants() -> void:
	var mgr: ManagerScript = _manager(false)
	_shot(mgr, 0, Vector2(100.0, 100.0), GIANT, false, 0.1)
	for i in 8:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check_equal(mgr.giants.rows, 1, "one ended")
	mgr.clear()
	check_equal(mgr.giants.rows, 0, "and is forgotten with the shots")
	_shot(mgr, FOE, Vector2(100.0, 500.0), 5.0)
	mgr.update_draw(1.0)
	check_equal(mgr.giants.seen, 0, "its burst too")


func test_a_giant_kindles() -> void:
	var live: int = ManagerScript.HEAD_LIVE
	check(is_equal_approx(ProjectileDraw.young_flags(live, 0.0), live + ManagerScript.GIANT_YOUNG), "all of it is left as it is born")
	check_equal(ProjectileDraw.young_flags(live, ManagerScript.GIANT_KINDLE), float(live), "none once it has kindled")
	check(ManagerScript.GIANT_YOUNG < 0.5, "the flags read as they were (`flag_set`)")


## Natively as in GDScript, to the bit: the rows, the giants found, and no more than GIANTS_MOST of them.
func test_the_kernel_finds_and_draws_them_alike() -> void:
	var ways: Array[ManagerScript] = [_manager(false), _manager(true)]
	if not ways[1].is_native():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	for mgr: ManagerScript in ways:
		for n in ManagerScript.GIANTS_MOST * 3:
			_shot(mgr, FOE if n % 5 == 4 else n % 4, Vector2(80.0 + 90.0 * (n % 12), 100.0 + 200.0 * (n / 12)), 12.0 + float(n % 9) * 5.5, n % 7 == 3)
			mgr.step(1.0 / 60.0)
		mgr.update_draw(0.3)
	check_equal(ways[0]._draw_out[ManagerScript.DRAW_GIANTS], ManagerScript.GIANTS_MOST, "as many as are told")
	check(ways[0]._draw_out == ways[1]._draw_out, "the same totals")
	check(ways[0]._giant_slots == ways[1]._giant_slots, "the same giants")
	for batch in ways[0].batch_count():
		var count: int = ways[0]._draw_out[ManagerScript.DRAW_OUT_FIRST + batch] * ManagerScript.DRAW_STRIDE
		var native: PackedFloat32Array = ways[1]._kernel.call(&"buffer", batch)
		check(var_to_bytes(ways[0]._buffers[batch].slice(0, count)) == var_to_bytes(native.slice(0, count)), "batch %d: the same rows" % batch)


func test_the_shaders_numbers_are_the_managers() -> void:
	var big: String = FileAccess.get_file_as_string("res://core/projectiles/shot_big.gdshaderinc")
	check(big.contains("BIG_FROM = %.1f;" % ManagerScript.GIANT_FROM), "from the same hit radius on")
	check(FileAccess.get_file_as_string("res://core/projectiles/shot_giants.gdshaderinc").contains("GIANTS_MOST = %d;" % ManagerScript.GIANTS_MOST), "as many")
	check(BOLT.code.contains("#define BIG_LOOK"), "a bolt has the look")


## Every element has a sun of its own: its look kind is one the shader tells apart (`big_element`).
func test_every_element_has_a_sun_of_its_own() -> void:
	var big: String = FileAccess.get_file_as_string("res://core/projectiles/shot_big.gdshaderinc")
	var telling: String = big.get_slice("float big_element(vec3 b) {", 1).get_slice("}", 0)
	for id: String in DirAccess.get_directories_at("res://content/spells/elements"):
		var element: ElementBase = load("res://content/spells/elements/%s/%s.tres" % [id, id]) as ElementBase
		check(element != null and telling.contains("L_%s)" % String(element.look_id).to_upper()), "%s's (%s)" % [id, element.look_id if element != null else &""])


## Every flying shot's shader that an enemy may be drawn with asks for the giants, not the ground alone.
func test_every_flying_shots_shader_is_seen_over_a_giant() -> void:
	for path: String in ["res://core/projectiles/shot_head.gdshaderinc", "res://content/spells/carriers/rocket/rocket.gdshader",
			"res://content/spells/carriers/swap/swap.gdshader", "res://content/spells/carriers/polymorph/polymorph.gdshader"]:
		var code: String = FileAccess.get_file_as_string(path)
		check(code.contains("shot_glare(head)") and not code.contains("glare_at(head)"), path)
