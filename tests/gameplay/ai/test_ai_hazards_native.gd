extends "res://tests/support/suite.gd"
## An AI's questions of the hazards near a spot or a walk in C++ (`ShotKernel.hazard_in_near`,
## `hazard_along_near`, native/src/hazards_near.cpp) against their GDScript (`AISight._gd_in_hazard_near`,
## `_gd_hazard_along_near`, with `ProjectileManager.hazards_hurting_in`, its `HazardGrid.rows_in` and
## `_hazard_hurts`), answer for answer (native/README.md: a kernel mirrors its GDScript to the bit). In
## real fights (the card rules' world: a wizard casting runes, pools or walls among foes), every body's
## questions round it at each probed step; then hazards put by hand (pools of many sizes, walls turned
## every way, some sparing the wizards' side, some past the room's edge, marked before and after the
## grid is built, some ended, grown or moved) asked at random spots and walks, reaching every branch:
## nothing near, near but sparing the asker, standing in a pool or a wall's row, walking into one, a
## walk out of one it stands in, one passed far off; and refused while the grid is stale (GDScript
## asks, which builds it). The grid those questions read is built in C++ too (`ShotKernel.hazard_grid_build`
## against `ProjectileManager._gd_build_hazard_grid`): at each probed step of the fights and after
## each change by hand (rows of dead shots among them), two grids built from nothing, one each way,
## are compared array for array, sizes too (the kernel's list grown by GDScript and asked again).
## Skipped (with a note) where the module is not built; SPELLMERGE_NATIVE= required fails it then, as
## in ci/build/build.sh.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

const BOUNDS := Rect2(-640.0, -360.0, 1280.0, 720.0)

var scratch: PackedInt32Array = PackedInt32Array()
var rng := RandomNumberGenerator.new()


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


func _met() -> Dictionary:
	return {"compared": 0, "differ": 0, "refused": 0, "first": "", "none": 0, "in_pool": 0, "in_wall": 0, "along": 0, "out_of": 0, "clear": 0, "builds": 0, "dead_rows": 0}


## The manager's hazard grid built from nothing by the GDScript and by the kernel, compared array for
## array (each grid's own, so their sizes are compared too); the manager's own grid is left as it was.
func _compare_builds(mgr: Manager, met: Dictionary, label: String) -> void:
	if mgr._hazard_live == 0:
		return
	var kept: HazardGrid = mgr._hazard_grid
	var gd := HazardGrid.new()
	mgr._hazard_grid = gd
	gd.begin(mgr.bounds(), mgr._step_index)
	mgr._gd_build_hazard_grid()
	var cpp := HazardGrid.new()
	mgr._hazard_grid = cpp
	cpp.begin(mgr.bounds(), mgr._step_index)
	var built: bool = cpp.build_native(mgr.hazard_kernel(), mgr, mgr._hazard_live)
	mgr._hazard_grid = kept
	met["builds"] += 1
	for i in mgr._hazard_live:
		if not mgr.is_alive(mgr._hazard_slot[i]):
			met["dead_rows"] += 1
	if not built:
		met["refused"] += 1
	elif _grid_arrays(gd) != _grid_arrays(cpp):
		met["differ"] += 1
		if met["first"] == "":
			met["first"] = "%s: the grid built of %d rows" % [label, mgr._hazard_live]


static func _grid_arrays(grid: HazardGrid) -> Array:
	return [grid._built_step, grid._count, grid._indexed, grid._origin, grid._cell, grid._columns, grid._rows, grid._low, grid._high, grid._span, grid._start, grid._fill, grid._list, grid._seen, grid._met]


## `body`'s questions at `at` and along to `to` for `radius`, asked of the GDScript first (it builds the
## grid when stale) and then of the kernel, compared into `met`.
func _compare(mgr: Manager, body: Object, at: Vector2, to: Vector2, radius: float, met: Dictionary, label: String) -> void:
	var kernel: Object = mgr.hazard_kernel()
	var gd_in: int = AISight._gd_in_hazard_near(mgr, body, scratch, at, radius)
	var gd_along: bool = AISight._gd_hazard_along_near(mgr, body, scratch, at, to, radius)
	var k_in: int = kernel.call(&"hazard_in_near", mgr, body, at, radius, AISight.HAZARD_MARGIN)
	var k_along: int = kernel.call(&"hazard_along_near", mgr, body, at, to, radius, AISight.HAZARD_MARGIN)
	met["compared"] += 1
	if k_in == Manager.HAZARDS_REFUSED or k_along == Manager.HAZARDS_REFUSED:
		met["refused"] += 1
	elif k_in != gd_in or (k_along != 0) != gd_along:
		met["differ"] += 1
		if met["first"] == "":
			met["first"] = "%s: at %s to %s round %s: %d/%s against %d/%d" % [label, at, to, radius, gd_in, gd_along, k_in, k_along]
	# Which branch the question took, by the full list's answers.
	if mgr.hazards_hurting_in(body, scratch, Rect2(at, Vector2.ZERO).expand(to).grow(radius + AISight.HAZARD_MARGIN)) == 0:
		met["none"] += 1
	if gd_in >= 0:
		met["in_wall" if mgr.hazard_half(gd_in) != Vector2.ZERO else "in_pool"] += 1
		if not gd_along:
			met["out_of"] += 1
	elif gd_along:
		met["along"] += 1
	else:
		met["clear"] += 1


func _check_met(met: Dictionary, what: String, least: int) -> void:
	check(met["compared"] >= least, "%s: many questions compared (%d)" % [what, met["compared"]])
	check_equal(met["differ"], 0, "%s: every answer the same (first: %s)" % [what, met["first"]])
	check_equal(met["refused"], 0, "%s: the kernel refused none with the grid built" % what)


## A fight in an open room: the wizard's staff `cards`, cast every 20 steps turning round, foes round
## about who take no harm to speak of. Every body's questions round it at every fifth step.
func _compare_fight(cards: Array[StringName], steps: int) -> Dictionary:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"bowler"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	var bodies: Array[Node2D] = [world.wizard]
	for at: Vector2 in [Vector2(90.0, -40.0), Vector2(120.0, 50.0), Vector2(-80.0, -70.0), Vector2(30.0, 110.0), Vector2(-100.0, 60.0)]:
		bodies.append(world.add_enemy(&"E", at, 100000.0))
	var met: Dictionary = _met()
	for step in range(0, steps, 20):
		world.press_at(step)
		var turn: float = float(step) * 0.37
		world._later(step, func() -> void: world.brain.aim = Vector2.from_angle(turn))
	for step in range(1, steps, 5):
		world._later(step, func() -> void:
			var mgr: Manager = world.projectiles
			_compare_builds(mgr, met, "step %d" % step)
			for body in bodies:
				if not is_instance_valid(body):
					continue
				for n in 12:
					var at: Vector2 = body.global_position + Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-90.0, 90.0))
					var to: Vector2 = at + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, 160.0)
					_compare(mgr, body, at, to, rng.randf_range(4.0, 24.0), met, "step %d" % step))
	world.run(float(steps) / 60.0, float(steps) / 60.0)
	check(world.projectiles.hazard_count() > 0, "%s: hazards were cast (%d)" % [cards, world.projectiles.hazard_count()])
	world.free_all()
	return met


func test_runes_in_a_fight_answer_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 1
	var met: Dictionary = _compare_fight([&"rune"], 240)
	_check_met(met, "runes", 2000)
	check(met["builds"] > 20, "runes: grids built both ways (%d)" % met["builds"])
	check(met["in_pool"] > 0 and met["along"] > 0 and met["clear"] > 0, "runes: stood in, walked into and clear (%s)" % met)


func test_pools_in_a_fight_answer_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 2
	var met: Dictionary = _compare_fight([&"pool"], 240)
	_check_met(met, "pools", 2000)
	check(met["builds"] > 20, "pools: grids built both ways (%d)" % met["builds"])
	check(met["in_pool"] > 0 and met["along"] > 0, "pools: stood in and walked into (%s)" % met)


func test_walls_in_a_fight_answer_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 3
	var met: Dictionary = _compare_fight([&"wall"], 240)
	_check_met(met, "walls", 2000)
	check(met["builds"] > 20, "walls: grids built both ways (%d)" % met["builds"])
	check(met["in_wall"] > 0 and met["along"] > 0, "walls: stood in a row and walked into one (%s)" % met)


## `count` random hazards of `caster` in the fixture's room: pools of many sizes (a few tiny, a few
## huge), every fifth a wall turned any way, every third sparing the wizards' side (a soul's).
func _hazards(fx: Fixture, caster: int, count: int) -> void:
	var mgr: Manager = fx.projectiles
	for i in count:
		mgr.set_pass_allies(caster, i % 3 == 0)
		var size: float = rng.randf_range(0.5, 3.0) if i % 11 == 0 else rng.randf_range(4.0, 160.0 if i % 7 == 0 else 60.0)
		var at := Vector2(rng.randf_range(BOUNDS.position.x - 80.0, BOUNDS.end.x + 80.0), rng.randf_range(BOUNDS.position.y - 80.0, BOUNDS.end.y + 80.0))
		var slot: int = mgr.spawn(caster, at, Vector2.ZERO, 60.0, size, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		if slot < 0:
			continue
		if i % 5 == 0:
			mgr.set_solid(slot, Vector2.from_angle(rng.randf_range(0.0, TAU)), rng.randi_range(2, 6), rng.randf_range(0.8, 2.5))
		mgr.mark_hazard(slot)
	mgr.set_pass_allies(caster, false)


## `asks` random questions of `body` over the fixture's room: spots in and past it, walks of every
## length (none, short, across the room), bodies of every size.
func _asks(fx: Fixture, body: Actor, asks: int, met: Dictionary, label: String) -> void:
	for n in asks:
		var at := Vector2(rng.randf_range(BOUNDS.position.x - 100.0, BOUNDS.end.x + 100.0), rng.randf_range(BOUNDS.position.y - 100.0, BOUNDS.end.y + 100.0))
		var reach: float = 0.0 if n % 9 == 0 else rng.randf_range(0.0, 24.0 if n % 2 == 0 else 700.0)
		var to: Vector2 = at + Vector2.from_angle(rng.randf_range(0.0, TAU)) * reach
		_compare(fx.projectiles, body, at, to, rng.randf_range(0.0, 40.0), met, label)


func _run(fx: Fixture, body: Actor, count: int) -> void:
	for i in count:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)


func test_hazards_put_by_hand_answer_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 20261217
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	var met: Dictionary = _met()
	# None marked: nothing to ask.
	_asks(fx, imp, 50, met, "none marked")
	_hazards(fx, imp.id, 140)
	_compare_builds(mgr, met, "marked")
	_asks(fx, imp, 1500, met, "the enemy")
	_asks(fx, fx.players[0], 1500, met, "a wizard")
	# Marked after the grid was built (its tail), then a step after (built again).
	_hazards(fx, imp.id, 40)
	_compare_builds(mgr, met, "marked since")
	_asks(fx, imp, 800, met, "marked since")
	_run(fx, imp, 1)
	_compare_builds(mgr, met, "a step after")
	_asks(fx, fx.players[0], 800, met, "a step after")
	# Some ended (dropped at the step's end), grown, moved or walled outside a step: the grid is stale,
	# so the kernel refuses until the GDScript has asked (and built it).
	var full: PackedInt32Array = PackedInt32Array()
	for i in 40:
		var slot: int = full[rng.randi_range(0, mgr.hazards_hurting(imp, full) - 1)]
		match i % 4:
			0:
				mgr.end_life(slot)
			1:
				mgr.set_radius(slot, rng.randf_range(20.0, 160.0))
			2:
				mgr.move_shot(slot, Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-200.0, 200.0)), 0.0)
			3:
				mgr.set_solid(slot, Vector2.from_angle(rng.randf_range(0.0, TAU)), 4, 1.5)
	# A few freed outright, as a shot is in a step (`_kill`): their rows are dead until its end.
	for i in 3:
		mgr._kill(full[rng.randi_range(0, mgr.hazards_hurting(imp, full) - 1)], false)
	_compare_builds(mgr, met, "changed in the step")
	var kernel: Object = mgr.hazard_kernel()
	check_equal(kernel.call(&"hazard_in_near", mgr, imp, Vector2.ZERO, 10.0, AISight.HAZARD_MARGIN), Manager.HAZARDS_REFUSED, "a stale grid: the kernel refuses a spot")
	check_equal(kernel.call(&"hazard_along_near", mgr, imp, Vector2.ZERO, Vector2(50.0, 0.0), 10.0, AISight.HAZARD_MARGIN), Manager.HAZARDS_REFUSED, "and a walk")
	# Through AISight the refused question is the GDScript's, which builds the grid for the next.
	check_equal(AISight.in_hazard_near(mgr, imp, scratch, Vector2.ZERO, 10.0), AISight._gd_in_hazard_near(mgr, imp, scratch, Vector2.ZERO, 10.0), "refused: asked in GDScript")
	check(kernel.call(&"hazard_in_near", mgr, imp, Vector2.ZERO, 10.0, AISight.HAZARD_MARGIN) != Manager.HAZARDS_REFUSED, "built again: the kernel answers")
	_asks(fx, imp, 1500, met, "changed in the step")
	_run(fx, imp, 1)
	_asks(fx, fx.players[0], 1500, met, "changed, a step after")
	# A body that is no target (not registered): no hazard hurts it.
	var stranger := Node2D.new()
	own(stranger)
	_compare(mgr, stranger, Vector2.ZERO, Vector2(100.0, 0.0), 10.0, met, "no target")
	fx.free_all()
	_check_met(met, "by hand", 7000)
	check(met["builds"] >= 4 and met["dead_rows"] > 0, "grids built both ways, rows of dead shots among them (%s)" % met)
	check(met["in_pool"] > 0 and met["in_wall"] > 0 and met["along"] > 0 and met["out_of"] > 0 and met["clear"] > 0, "every branch reached (%s)" % met)


## The rows met that do not hurt the asker (`_hazard_hurts`): hazards that pass the wizards' layers
## (`set_pass_allies`) and spare their caster (`set_pass_actor`), asked by the wizard and the caster;
## the kernel answers none, as the GDScript does.
func test_hazards_that_spare_the_asker_answer_none_in_cpp_too() -> void:
	if not _native_loaded():
		return
	rng.seed = 7
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	mgr.set_pass_allies(imp.id, true)
	mgr.set_pass_actor(imp.id, imp.id)
	for i in 30:
		var slot: int = mgr.spawn(imp.id, Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-200.0, 200.0)), Vector2.ZERO, 60.0, 50.0, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		mgr.mark_hazard(slot)
	mgr.set_pass_allies(imp.id, false)
	mgr.set_pass_actor(imp.id, -1)
	var met: Dictionary = _met()
	_asks(fx, fx.players[0], 400, met, "passed")
	_asks(fx, imp, 400, met, "spared")
	var hurt: bool = mgr.hazard_hurts_any(fx.players[0]) or mgr.hazard_hurts_any(imp)
	# A summoner's hazards (SPARE_OWNED) spare what belongs to it but its own body: the wizard, made
	# the imp's, is spared; the imp itself is hurt, as the GDScript says.
	mgr.set_pass_owned(imp.id, true)
	for i in 30:
		var slot: int = mgr.spawn(imp.id, Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-200.0, 200.0)), Vector2.ZERO, 60.0, 50.0, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		mgr.mark_hazard(slot)
	mgr.set_pass_owned(imp.id, false)
	mgr.set_target_owner(fx.players[0], imp.id)
	_asks(fx, fx.players[0], 400, met, "owned")
	var owned: Dictionary = _met()
	_asks(fx, imp, 400, owned, "owner")
	_check_met(owned, "the owner", 400)
	check(owned["in_pool"] > 0, "the owner's own body is hurt by them (%s)" % owned)
	fx.free_all()
	_check_met(met, "spared", 1200)
	check(not hurt, "no hazard hurts the wizard or the caster")
	check_equal(met["in_pool"] + met["in_wall"] + met["along"], 0, "none answered")


## Spots and walks at the very edge of each hazard's keep-out (a few float steps in and out, round a
## pool and along a wall's row), where one rounding of the kernel's not the GDScript's would turn an
## answer.
func test_the_edges_of_the_keep_outs_answer_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 11
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	_hazards(fx, imp.id, 60)
	var full: PackedInt32Array = PackedInt32Array()
	var count: int = mgr.hazards_hurting(fx.players[0], full)
	var met: Dictionary = _met()
	for i in count:
		var slot: int = full[i]
		for n in 24:
			var radius: float = rng.randf_range(0.0, 40.0)
			var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
			var middle: Vector2 = mgr.hazard_position(slot) + mgr.hazard_half(slot) * rng.randf_range(-1.0, 1.0)
			var keep: float = AISight.hazard_keep(mgr, slot) + radius
			var edge: Vector2 = middle + way * keep
			for k in range(-4, 5):
				# k float steps (ulps of the coordinates) in or out of the edge.
				var at := Vector2(_ulps(edge.x, k * signi(int(signf(way.x)))), _ulps(edge.y, k * signi(int(signf(way.y)))))
				_compare(mgr, fx.players[0], at, at + way * rng.randf_range(0.0, 3.0), radius, met, "edge of %d" % slot)
				_compare(mgr, fx.players[0], at + way * 40.0, at, radius, met, "to the edge of %d" % slot)
	fx.free_all()
	_check_met(met, "edges", 10000)
	check(met["in_pool"] > 0 and met["in_wall"] > 0 and met["clear"] > 0, "on both sides of the edges (%s)" % met)


## `value` moved `steps` single-precision steps up (or down, below 0).
static func _ulps(value: float, steps: int) -> float:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_float(0, value)
	var bits: int = bytes.decode_s32(0)
	bits += steps if value >= 0.0 else -steps
	bytes.encode_s32(0, bits)
	return bytes.decode_float(0)
