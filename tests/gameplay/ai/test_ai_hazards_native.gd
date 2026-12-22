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


# --- The keep-out probe (`AIBrain._steer_off_keep_outs`) ------------------------------------------

func _steer_met() -> Dictionary:
	return {"compared": 0, "differ": 0, "refused": 0, "first": "", "walk_out": 0, "clear": 0, "stay": 0, "turn": 0, "side": 0, "walled": 0}


## `brain`'s keep-out answer for a move of `move` with its side `side`, asked of the GDScript with the
## kernel off (`_gd_keep_out_answer`: it builds the hazard grid when stale) and then of the kernel
## (`ShotKernel.keep_out_steer`), compared byte for byte into `met`; its side is put back.
func _compare_steer(mgr: Manager, brain: AIBrain, move: Vector2, side: float, met: Dictionary, label: String) -> void:
	var kept: float = brain._keep_side
	brain._keep_side = side
	var kernel: Object = mgr.hazard_kernel()
	mgr._kernel_hazards = false
	var gd: Vector3 = brain._gd_keep_out_answer(move)
	mgr._kernel_hazards = true
	var cpp: Vector3 = brain._cpp_keep_out_answer(kernel, move)
	brain._keep_side = kept
	met["compared"] += 1
	if int(cpp.z) == AIBrain.KEEP_REFUSED:
		met["refused"] += 1
	elif var_to_bytes(cpp) != var_to_bytes(gd):
		met["differ"] += 1
		if met["first"] == "":
			met["first"] = "%s: at %s moving %s side %s: %s against %s" % [label, brain.actor.place(), move, side, gd, cpp]
	match int(gd.z):
		AIBrain.KEEP_WALK_OUT:
			met["walk_out"] += 1
			var out: Vector2 = Vector2(gd.x, gd.y)
			if not AISight.walk_clear(mgr, brain.actor.place(), brain.actor.place() + out * AIBrain.HARM_PROBE):
				met["walled"] += 1
		AIBrain.KEEP_CLEAR:
			met["clear"] += 1
		AIBrain.KEEP_STAY:
			met["stay"] += 1
		AIBrain.KEEP_TURN:
			met["turn"] += 1
			if side != 0.0:
				met["side"] += 1


## A move for the probe: none, along one of the eight ways, exactly between two, or any way, at
## speeds from a crawl to a run.
func _steer_move(n: int) -> Vector2:
	match n % 6:
		0:
			return Vector2.ZERO
		1:
			return AISight.DIRECTIONS[rng.randi_range(0, 7)] * rng.randf_range(10.0, 120.0)
		2:
			return Vector2.from_angle(TAU * (float(rng.randi_range(0, 15)) + 0.5) / 16.0 * 2.0) * 60.0
		_:
			return Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.5, 140.0)


## Every brain's probe at each probed step `steps` long, in a fight: enemies casting `rows` (fire with
## a rune, a pool, a wall, a black hole) among one another round the wizard, so they stand in, walk
## into and turn off their own and each other's hazards and wells.
func _compare_steer_fight(rows: Array, steps: int, label: String) -> Dictionary:
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	fx.projectiles.grid().add_wall(Rect2(40.0, -160.0, 24.0, 120.0))
	Actor.set_place_of(fx.players[0], Vector2.ZERO)
	var bodies: Array[Actor] = []
	for at: Vector2 in [Vector2(90.0, -40.0), Vector2(120.0, 50.0), Vector2(-80.0, -70.0), Vector2(30.0, 110.0), Vector2(-100.0, 60.0), Vector2(-20.0, -120.0)]:
		bodies.append(fx.staffed_enemy(rows, at))
	var met: Dictionary = _steer_met()
	for step in steps:
		fx.run_all(1)
		if step % 3 != 0:
			continue
		for body in bodies:
			if not is_instance_valid(body):
				continue
			var brain: AIBrain = Fixture.ai(body).brain
			for n in 6:
				_compare_steer(fx.projectiles, brain, _steer_move(n), [0.0, 1.0, -1.0][n % 3], met, "%s step %d" % [label, step])
	fx.free_all()
	return met


func _check_steer(met: Dictionary, what: String, least: int) -> void:
	check(met["compared"] >= least, "%s: many probes compared (%d)" % [what, met["compared"]])
	check_equal(met["differ"], 0, "%s: every probe answered the same (first: %s)" % [what, met["first"]])
	check_equal(met["refused"], 0, "%s: the kernel refused none with the grid built" % what)


func test_the_keep_out_probe_in_fights_answers_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 20261218
	var all: Dictionary = _steer_met()
	for carrier: String in ["rune", "pool", "wall", "black_hole"]:
		var met: Dictionary = _compare_steer_fight([["fire", carrier]], 240, carrier)
		_check_steer(met, carrier, 2000)
		for key: String in all:
			if key != "first":
				all[key] += met[key]
	check(all["walk_out"] > 0 and all["clear"] > 0 and all["turn"] > 0 and all["side"] > 0, "the fights reach the probe's branches (%s)" % all)


## The probe of a body put by hand among hazards, wells, walls, holes and pillars' ground: at random
## spots (in pools and walls' rows, in wells, between them, by walls), every move and side, ties
## (moves exactly between two ways, sides that tie two ways' scores) among them; then a stale grid:
## refused, then answered once the GDScript has built it.
## A hovering body's way out of a well goes over a prop's ground (graveyard GY13): its brain asks the
## GDScript, which knows it hovers, with the kernel loaded too.
func test_a_hovering_body_keeps_out_over_a_prop() -> void:
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(20.0, 0.0))
	_run(fx, imp, 1)
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.projectiles.grid().set_footprint(200, Vector2(52.0, 0.0), Vector2(32.0, 20.0), 0.0)
	fx.projectiles.open_well(Vector2(0.0, 0.0) + imp.body_offset, 10.0, 90.0, 1.0, 1.0)
	brain._look_hazards()
	var on_foot: Vector3 = brain._keep_out_answer(Vector2.ZERO)
	check(int(on_foot.z) == AIBrain.KEEP_WALK_OUT and on_foot.x < 0.9, "on foot the stone is in the way: %s" % on_foot)
	imp.mover.hover_worn = true
	var over: Vector3 = brain._keep_out_answer(Vector2.ZERO)
	check(int(over.z) == AIBrain.KEEP_WALK_OUT and over.x > 0.99, "hovering it goes straight over: %s" % over)
	fx.free_all()


func test_the_keep_out_probe_put_by_hand_answers_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 1218
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	var brain: AIBrain = Fixture.ai(imp).brain
	var grid: RoomGrid = mgr.grid()
	for i in 14:
		grid.add_wall(Rect2(rng.randf_range(-600.0, 560.0), rng.randf_range(-340.0, 300.0), rng.randf_range(8.0, 90.0), rng.randf_range(8.0, 90.0)))
	var holes: Array[Rect2] = []
	for i in 6:
		holes.append(Rect2(rng.randf_range(-600.0, 560.0), rng.randf_range(-340.0, 300.0), rng.randf_range(16.0, 70.0), rng.randf_range(16.0, 70.0)))
	grid.set_holes(holes)
	grid.set_footprint(9999, Vector2(rng.randf_range(-200.0, 200.0), 0.0), Vector2(40.0, 40.0), 20.0)
	_hazards(fx, imp.id, 90)
	for i in 5:
		mgr.open_well(Vector2(rng.randf_range(-560.0, 560.0), rng.randf_range(-300.0, 300.0)), rng.randf_range(4.0, 20.0), rng.randf_range(30.0, 140.0), 1.0, 1.0)
	var met: Dictionary = _steer_met()
	for round_trip in 2:
		# Once as a brain sees them, once as a body none of them hurts (`_hazard_any` false: wells only).
		for n in 1800:
			Actor.set_place_of(imp, Vector2(rng.randf_range(BOUNDS.position.x, BOUNDS.end.x), rng.randf_range(BOUNDS.position.y, BOUNDS.end.y)))
			brain._look_hazards()
			if round_trip == 1:
				brain._hazard_any = false
			elif n % 7 == 0:
				brain._hazard_round = rng.randf_range(0.0, 40.0)
			_compare_steer(mgr, brain, _steer_move(n), [0.0, 1.0, -1.0][n % 3], met, "by hand %d" % round_trip)
	# Spots in each well's and hazard's keep-out, so the way out is asked from many sides.
	var full: PackedInt32Array = PackedInt32Array()
	var count: int = mgr.hazards_hurting(imp, full)
	for i in count:
		var slot: int = full[i]
		for n in 6:
			Actor.set_place_of(imp, mgr.hazard_position(slot) + mgr.hazard_half(slot) * rng.randf_range(-1.0, 1.0) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, mgr.hazard_radius(slot)) - imp.body_offset)
			brain._look_hazards()
			_compare_steer(mgr, brain, _steer_move(n), [0.0, 1.0, -1.0][n % 3], met, "in hazard %d" % slot)
	for well in mgr.well_rows():
		if not mgr.well_open(well):
			continue
		for n in 12:
			Actor.set_place_of(imp, mgr.well_position(well) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, AISight.well_keep(mgr, well)) - imp.body_offset)
			brain._look_hazards()
			_compare_steer(mgr, brain, _steer_move(n), [0.0, 1.0, -1.0][n % 3], met, "in well %d" % well)
	# Right at a well's middle: the way out is RIGHT.
	Actor.set_place_of(imp, mgr.well_position(0) - imp.body_offset)
	brain._look_hazards()
	_compare_steer(mgr, brain, Vector2.ZERO, 0.0, met, "at a well's middle")
	_check_steer(met, "by hand", 4000)
	check(met["walk_out"] > 0 and met["walled"] > 0 and met["clear"] > 0 and met["stay"] > 0 and met["turn"] > 0 and met["side"] > 0, "every branch reached (%s)" % met)
	# A stale grid (a hazard moved outside a step): the kernel refuses; through the brain the GDScript
	# answers and builds it, and the kernel answers again.
	mgr.move_shot(full[0], Vector2(rng.randf_range(-300.0, 300.0), 0.0), 0.0)
	Actor.set_place_of(imp, mgr.hazard_position(full[0]) - imp.body_offset)
	brain._look_hazards()
	var kernel: Object = mgr.hazard_kernel()
	if brain._hazard_any:
		check_equal(int(brain._cpp_keep_out_answer(kernel, Vector2.RIGHT).z), AIBrain.KEEP_REFUSED, "a stale grid: the kernel refuses")
		check_equal(brain._keep_out_answer(Vector2.RIGHT), brain._gd_keep_out_answer(Vector2.RIGHT), "refused: answered in GDScript")
		check(int(brain._cpp_keep_out_answer(kernel, Vector2.RIGHT).z) != AIBrain.KEEP_REFUSED, "built again: the kernel answers")
	else:
		check(false, "the moved hazard hurts the imp")
	fx.free_all()


## Exact ties and the very edges: a small pool just ahead of a body walking each of the eight ways (its
## way on blocked, the two ways beside it tie, the first in `AISight.DIRECTIONS` taken; with a side,
## that side's), with and without a wall on one of them; then a body's middle a few float steps in and
## out of each well's keep-out, standing and walking at it, where one rounding of the kernel's not the
## GDScript's would turn an answer.
func test_the_keep_out_probe_at_ties_and_edges_answers_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 3
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	var brain: AIBrain = Fixture.ai(imp).brain
	var met: Dictionary = _steer_met()
	var firsts: int = 0
	var middle: Vector2 = Vector2(-200.0, -200.0)
	for walled in 2:
		for d in 8:
			var way: Vector2 = AISight.DIRECTIONS[d]
			var feet: Vector2 = middle - imp.body_offset
			var first: int = mini((d + 1) % 8, (d + 7) % 8)
			# A pool of radius 2 just past the probe's end straight ahead: that way is kept out, the
			# ways beside it are not.
			var slot: int = mgr.spawn(imp.id, middle + way * 36.0, Vector2.ZERO, 60.0, 2.0, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
			mgr.mark_hazard(slot)
			if walled == 1:
				# A wall on the first of the two ways beside it: the second is taken.
				mgr.grid().add_wall(Rect2(feet + AISight.DIRECTIONS[first] * 20.0 - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
			_run(fx, imp, 1)
			Actor.set_place_of(imp, feet)
			brain._look_hazards()
			for side: float in [0.0, 1.0, -1.0]:
				for speed: float in [1.0, 45.0, 130.0]:
					_compare_steer(mgr, brain, way * speed, side, met, "tie %d walled %d" % [d, walled])
			brain._keep_side = 0.0
			var gd: Vector3 = brain._gd_keep_out_answer(way * 45.0)
			if int(gd.z) == AIBrain.KEEP_TURN and Vector2(gd.x, gd.y) == AISight.DIRECTIONS[first]:
				firsts += 1
			mgr.end_life(slot)
			_run(fx, imp, 1)
			middle += Vector2(110.0, 0.0) if middle.x < 300.0 else Vector2(-500.0, 110.0)
	check_equal(firsts, 8, "unwalled, every tie went to the first of the two ways")
	# The wells' edges.
	for i in 6:
		mgr.open_well(Vector2(rng.randf_range(-500.0, 500.0), rng.randf_range(-250.0, 250.0)), rng.randf_range(4.0, 20.0), rng.randf_range(30.0, 140.0), 1.0, 1.0)
	_run(fx, imp, 1)
	brain._look_hazards()
	var radius: float = imp.wall_radius()
	for well in mgr.well_rows():
		if not mgr.well_open(well):
			continue
		for n in 16:
			var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
			var edge: Vector2 = mgr.well_position(well) + way * (AISight.well_keep(mgr, well) + radius)
			for k in range(-4, 5):
				var at := Vector2(_ulps(edge.x, k * signi(int(signf(way.x)))), _ulps(edge.y, k * signi(int(signf(way.y)))))
				Actor.set_place_of(imp, at - imp.body_offset)
				_compare_steer(mgr, brain, -way * 40.0, 0.0, met, "edge of well %d" % well)
				# Just outside, walking at it from the probe's length off.
				Actor.set_place_of(imp, at + way * AIBrain.HARM_PROBE - imp.body_offset)
				_compare_steer(mgr, brain, -way * 40.0, 0.0, met, "to the edge of well %d" % well)
	fx.free_all()
	_check_steer(met, "ties and edges", 1500)
	check(met["walk_out"] > 0 and met["clear"] > 0 and met["turn"] > 0 and met["side"] > 0, "both sides of the edges and the ties (%s)" % met)


## What the hazard questions keep of the manager between calls (native/README.md, "Kept members")
## follows it, answer for answer with the GDScript. Kept from a first ask on: hazards marked since
## (the hazards' list resized as it grows) and a target registered since (the targets' arrays
## appended to) are read as they are now, with no stamp turned; arrays assigned anew as a restore
## assigns them (`rebuild_derived`, whose `_link_jobs` turns the stamp) are read again; and an array
## assigned anew behind the manager's back (no stamp turned) is what the check the runner keeps on
## catches (tests/support/run.gd): counted once, and read again then, so the answer is still right.
func test_what_the_kernel_keeps_follows_the_manager() -> void:
	if not _native_loaded():
		return
	rng.seed = 1219
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var kernel: Object = mgr.hazard_kernel()
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	var met: Dictionary = _met()
	# Checked here whatever the runner does (and nothing the file's other tests read was stale).
	check_equal(kernel.call(&"bind_misses"), 0, "no miss before this test")
	kernel.call(&"set_bind_checked", true)
	var misses: int = 0
	_hazards(fx, imp.id, 6)
	_asks(fx, imp, 300, met, "kept")
	var stamp: int = mgr._bind_stamp
	var list_size: int = mgr._hazard_slot.size()
	_hazards(fx, imp.id, 40)
	check(mgr._hazard_slot.size() > list_size, "the hazards' list grew (%d to %d)" % [list_size, mgr._hazard_slot.size()])
	check_equal(mgr._bind_stamp, stamp, "marking turns no stamp: the arrays kept are the manager's own")
	_asks(fx, imp, 600, met, "marked since")
	var late: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(200.0, 100.0))
	check_equal(mgr._bind_stamp, stamp, "nor does a target registered")
	_asks(fx, late, 600, met, "a target since")
	# Assigned anew as a restore assigns them (a copy of its own, written, so not the same buffer), and
	# the jobs linked to them again (`rebuild_derived`'s `_link_jobs`).
	for name: StringName in [&"_pos", &"_layers", &"_alive", &"_hazard_slot", &"_hazard_seq", &"_target_id", &"_target_layer", &"_target_key"]:
		mgr.set(name, _own_copy(mgr.get(name)))
	mgr._solids = mgr._solids.duplicate()
	mgr._link_jobs()
	check(mgr._bind_stamp != stamp, "assigned anew, the stamp turns")
	_asks(fx, imp, 600, met, "restored")
	_asks(fx, late, 600, met, "restored, the late one")
	check_equal(kernel.call(&"bind_misses"), misses, "nothing kept was stale")
	# Behind the manager's back: the targets' ids (read at every ask) assigned anew with no stamp turned.
	mgr._target_id = _own_copy(mgr._target_id)
	_asks(fx, imp, 50, met, "behind its back")
	check_equal(kernel.call(&"bind_misses"), misses + 1, "the stale member caught once, and read again then")
	# The count starts again: the runner checks the rest of the file.
	kernel.call(&"set_bind_checked", true)
	mgr._link_jobs()
	fx.free_all()
	_check_met(met, "kept", 2500)
	check(met["in_pool"] > 0 and met["along"] > 0 and met["clear"] > 0, "the asks met hazards (%s)" % met)


## A copy of packed array `array` in a buffer of its own (a copy shares its buffer until written).
static func _own_copy(array: Variant) -> Variant:
	var copy: Variant = array.duplicate()
	if not copy.is_empty():
		copy[0] = copy[0]
	return copy
