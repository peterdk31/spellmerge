extends "res://tests/support/suite.gd"
## A way search's hazards in C++ (`ShotKernel.close_hazards` and `hazards_along`,
## native/src/hazards_near.cpp) against their GDScript (`AIWays._gd_close_hazards`, the cells of a
## search's window shut round the hazards that would hurt the walker; `AISight._gd_hazard_along`, a
## walk asked of the same slots, the way's look-ahead), cell for cell and answer for answer (native/README.md: a kernel
## mirrors its GDScript to the bit). In real fights (the card rules' world: a wizard casting runes,
## pools or walls among foes), windows and walks round every body at each probed step; then hazards
## put by hand (pools of many sizes, walls turned every way, some past the window's edge, some ended
## and still in the slots handed) asked of random windows and walks, reaching every branch: a cell
## shut and one left open, the start cell spared, a dead slot passed over, a window that cuts a
## hazard's cells, a walk into a hazard, out of one it stands in and one passed far off; the edges of
## the keep-outs a few float steps in and out, and exact ties; and refused for slots fewer than the count. Skipped
## (with a note) where the module is not built; SPELLMERGE_NATIVE=required fails it then, as in
## ci/build/build.sh.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

const BOUNDS := Rect2(-640.0, -360.0, 1280.0, 720.0)

var rng := RandomNumberGenerator.new()


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## What the comparisons met: windows and walks compared, those that differ (the first named), cells
## shut and left open, start cells that would have been shut, dead slots, walks into a hazard and clear.
func _met() -> Dictionary:
	return {"windows": 0, "walks": 0, "differ": 0, "refused": 0, "first": "", "shut": 0, "open": 0, "start_spared": 0, "dead": 0, "along": 0, "clear": 0}


func _check_met(met: Dictionary, what: String, windows: int, walks: int) -> void:
	check(met["windows"] >= windows, "%s: many windows compared (%d)" % [what, met["windows"]])
	check(met["walks"] >= walks, "%s: many walks compared (%d)" % [what, met["walks"]])
	check_equal(met["differ"], 0, "%s: every cell and answer the same (first: %s)" % [what, met["first"]])
	check_equal(met["refused"], 0, "%s: the kernel refused none" % what)


func _differ(met: Dictionary, what: String) -> void:
	met["differ"] += 1
	if met["first"] == "":
		met["first"] = what


## The cells of a window from `from` to `goal` shut round the first `count` of `slots` for a body of
## `round_it` whose middle is `body` from its feet, by the GDScript and by the kernel on the same memo,
## compared byte for byte (the memo kept as bytes: the kernel writes the buffer a copy shares).
func _compare_window(mgr: Manager, slots: PackedInt32Array, count: int, from: Vector2, goal: Vector2, round_it: float, body: Vector2, met: Dictionary, label: String) -> void:
	var ways := AIWays.new()
	if not ways._window(mgr.grid(), mgr.bounds(), from, goal):
		return
	# Earlier asks' stamps left in the memo: only this ask's count.
	ways._stamp += 3
	var start: int = ways._cell_of(from)
	var seen_before: PackedByteArray = ways._open_seen.to_byte_array()
	var open_before: PackedByteArray = ways._open.duplicate()
	ways._gd_close_hazards(mgr, slots, count, round_it, body, start)
	var gd_seen: PackedByteArray = ways._open_seen.to_byte_array()
	var gd_open: PackedByteArray = ways._open.duplicate()
	ways._open_seen = seen_before.to_int32_array()
	ways._open = open_before.duplicate()
	var kernel: Object = mgr.hazard_kernel()
	var answer: int = kernel.call(&"close_hazards", mgr, slots, count, round_it, body, start, ways._origin, AIWays.CELL, ways._columns, ways._rows, ways._stamp, ways._open_seen, ways._open, AISight.HAZARD_MARGIN)
	met["windows"] += 1
	if answer == Manager.HAZARDS_REFUSED:
		met["refused"] += 1
		return
	if ways._open_seen.to_byte_array() != gd_seen or ways._open != gd_open:
		_differ(met, "%s: a window from %s to %s round %s, %d hazards" % [label, from, goal, round_it, count])
	# What it reached.
	var stamp: int = ways._stamp
	for cell in ways._columns * ways._rows:
		if ways._open_seen[cell] == stamp:
			met["shut"] += 1
		else:
			met["open"] += 1
	for n in count:
		var slot: int = slots[n]
		if not mgr.is_alive(slot):
			met["dead"] += 1
		elif start >= 0:
			var at: Vector2 = ways._middle(start) + body
			var keep: float = AISight.hazard_keep(mgr, slot) + round_it
			if AISight.hazard_core(mgr, slot, at).distance_squared_to(at) < keep * keep:
				met["start_spared"] += 1


## A walk from `from` to `to` of a body of `radius` asked of the first `count` of `slots`.
func _compare_walk(mgr: Manager, slots: PackedInt32Array, count: int, from: Vector2, to: Vector2, radius: float, met: Dictionary, label: String) -> void:
	var gd: bool = AISight._gd_hazard_along(mgr, slots, count, from, to, radius)
	var answer: int = mgr.hazard_kernel().call(&"hazards_along", mgr, slots, count, from, to, radius, AISight.HAZARD_MARGIN)
	met["walks"] += 1
	if answer == Manager.HAZARDS_REFUSED:
		met["refused"] += 1
		return
	if (answer != 0) != gd:
		_differ(met, "%s: a walk from %s to %s round %s: %s against %d" % [label, from, to, radius, gd, answer])
	met["along" if gd else "clear"] += 1
	# Through AISight: the kernel's answer.
	if AISight.hazard_along(mgr, slots, count, from, to, radius) != gd:
		_differ(met, "%s: AISight.hazard_along from %s to %s" % [label, from, to])


## A fight in an open room: the wizard's staff `cards`, cast every 20 steps turning round, foes round
## about who take no harm to speak of. At every fifth step, each body's windows to random goals near
## and far and its walks, of the hazards that would hurt it there as a brain asks them.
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
	var slots: PackedInt32Array = PackedInt32Array()
	for step in range(0, steps, 20):
		world.press_at(step)
		var turn: float = float(step) * 0.37
		world._later(step, func() -> void: world.brain.aim = Vector2.from_angle(turn))
	for step in range(1, steps, 5):
		world._later(step, func() -> void:
			var mgr: Manager = world.projectiles
			for body in bodies:
				if not is_instance_valid(body):
					continue
				var from: Vector2 = body.global_position
				var middle := Vector2(0.0, rng.randf_range(-12.0, 0.0))
				for n in 3:
					var goal: Vector2 = from + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(20.0, 400.0)
					var round_it: float = rng.randf_range(4.0, 24.0)
					var count: int = mgr.hazards_hurting_in(body, slots, AIWays.hazard_area(mgr, from, goal, round_it, round_it, middle))
					_compare_window(mgr, slots, count, from, goal, round_it, middle, met, "step %d" % step)
					for k in 4:
						var to: Vector2 = from.lerp(goal, rng.randf_range(0.0, 1.0)) + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-30.0, 30.0))
						_compare_walk(mgr, slots, count, from + middle, to + middle, round_it, met, "step %d" % step))
	world.run(float(steps) / 60.0, float(steps) / 60.0)
	check(world.projectiles.hazard_count() > 0, "%s: hazards were cast (%d)" % [cards, world.projectiles.hazard_count()])
	world.free_all()
	return met


func test_runes_in_a_fight_shut_the_same_cells_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 1
	var met: Dictionary = _compare_fight([&"rune"], 240)
	_check_met(met, "runes", 200, 800)
	check(met["shut"] > 0 and met["along"] > 0 and met["clear"] > 0, "runes: cells shut, walks into one and clear (%s)" % met)


func test_pools_in_a_fight_shut_the_same_cells_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 2
	var met: Dictionary = _compare_fight([&"pool"], 240)
	_check_met(met, "pools", 200, 800)
	check(met["shut"] > 0 and met["along"] > 0, "pools: cells shut and walks into one (%s)" % met)


func test_walls_in_a_fight_shut_the_same_cells_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 3
	var met: Dictionary = _compare_fight([&"wall"], 240)
	_check_met(met, "walls", 200, 800)
	check(met["shut"] > 0 and met["along"] > 0, "walls: cells shut and walks into one (%s)" % met)


## `count` random hazards of `caster` in the fixture's room: pools of many sizes (a few tiny, a few
## huge), every fifth a wall turned any way.
func _hazards(fx: Fixture, caster: int, count: int) -> void:
	var mgr: Manager = fx.projectiles
	for i in count:
		var size: float = rng.randf_range(0.5, 3.0) if i % 11 == 0 else rng.randf_range(4.0, 160.0 if i % 7 == 0 else 60.0)
		var at := Vector2(rng.randf_range(BOUNDS.position.x - 80.0, BOUNDS.end.x + 80.0), rng.randf_range(BOUNDS.position.y - 80.0, BOUNDS.end.y + 80.0))
		var slot: int = mgr.spawn(caster, at, Vector2.ZERO, 60.0, size, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		if slot < 0:
			continue
		if i % 5 == 0:
			mgr.set_solid(slot, Vector2.from_angle(rng.randf_range(0.0, TAU)), rng.randi_range(2, 6), rng.randf_range(0.8, 2.5))
		mgr.mark_hazard(slot)


func _run(fx: Fixture, body: Actor, count: int) -> void:
	for i in count:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)


## `slots` of every hazard that hurts `body` in random order, with a few slots of no hazard (a dead
## one, one past the cap, -1) among them: the kernel passes over what the GDScript passes over.
func _slots_with_dead(mgr: Manager, body: Node2D, dead: PackedInt32Array) -> PackedInt32Array:
	var slots: PackedInt32Array = PackedInt32Array()
	var count: int = mgr.hazards_hurting(body, slots)
	slots.resize(count)
	for slot in dead:
		slots.insert(rng.randi_range(0, slots.size()), slot)
	slots.insert(rng.randi_range(0, slots.size()), -1)
	slots.insert(rng.randi_range(0, slots.size()), mgr.get_cap() + 5)
	return slots


func test_hazards_put_by_hand_shut_the_same_cells_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	rng.seed = 20261217
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	_hazards(fx, imp.id, 140)
	# A few ended: dead slots still handed (a brain's list read before they ended).
	var all: PackedInt32Array = PackedInt32Array()
	all.resize(mgr.hazards_hurting(imp, all))
	var dead: PackedInt32Array = PackedInt32Array()
	for i in 6:
		var slot: int = all[rng.randi_range(0, all.size() - 1)]
		mgr.end_life(slot)
		dead.append(slot)
	_run(fx, imp, 1)
	var met: Dictionary = _met()
	for n in 300:
		var slots: PackedInt32Array = _slots_with_dead(mgr, fx.players[0], dead)
		var count: int = rng.randi_range(0, slots.size())
		var from := Vector2(rng.randf_range(BOUNDS.position.x, BOUNDS.end.x), rng.randf_range(BOUNDS.position.y, BOUNDS.end.y))
		# Near goals (a small window: hazards cut at its edge) and far ones (the room).
		var goal: Vector2 = from + Vector2.from_angle(rng.randf_range(0.0, TAU)) * (rng.randf_range(10.0, 80.0) if n % 2 == 0 else rng.randf_range(200.0, 1400.0))
		var round_it: float = rng.randf_range(0.0, 40.0)
		var body := Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-20.0, 0.0))
		_compare_window(mgr, slots, count, from, goal, round_it, body, met, "by hand %d" % n)
		for k in 8:
			var reach: float = 0.0 if k == 0 else rng.randf_range(0.0, 24.0 if k % 2 == 0 else 700.0)
			var at: Vector2 = from + Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
			_compare_walk(mgr, slots, count, at, at + Vector2.from_angle(rng.randf_range(0.0, TAU)) * reach, round_it, met, "by hand %d" % n)
	# A body standing in a hazard: its own cell is spared, the rest round it shut.
	for slot in all.slice(0, 20):
		if not mgr.is_alive(slot):
			continue
		var at: Vector2 = mgr.hazard_position(slot)
		var slots: PackedInt32Array = _slots_with_dead(mgr, fx.players[0], dead)
		_compare_window(mgr, slots, slots.size(), at, at + Vector2(300.0, 40.0), 8.0, Vector2.ZERO, met, "standing in %d" % slot)
		_compare_walk(mgr, slots, slots.size(), at, at + Vector2(300.0, 40.0), 8.0, met, "out of %d" % slot)
	_check_met(met, "by hand", 300, 2400)
	check(met["shut"] > 0 and met["open"] > 0 and met["start_spared"] > 0 and met["dead"] > 0 and met["along"] > 0 and met["clear"] > 0, "every branch reached (%s)" % met)
	# Slots fewer than the count: refused, nothing written, and the GDScript asked through AISight.
	var few: PackedInt32Array = PackedInt32Array([all[0]])
	var kernel: Object = mgr.hazard_kernel()
	var ways := AIWays.new()
	check(ways._window(mgr.grid(), mgr.bounds(), Vector2.ZERO, Vector2(200.0, 0.0)), "a window")
	ways._stamp += 1
	var memo: PackedByteArray = ways._open_seen.to_byte_array()
	check_equal(kernel.call(&"close_hazards", mgr, few, 3, 8.0, Vector2.ZERO, 0, ways._origin, AIWays.CELL, ways._columns, ways._rows, ways._stamp, ways._open_seen, ways._open, AISight.HAZARD_MARGIN), Manager.HAZARDS_REFUSED, "more hazards than slots: refused")
	check(ways._open_seen.to_byte_array() == memo, "refused: nothing written")
	check_equal(kernel.call(&"hazards_along", mgr, few, 3, Vector2.ZERO, Vector2(100.0, 0.0), 8.0, AISight.HAZARD_MARGIN), Manager.HAZARDS_REFUSED, "and a walk")
	check_equal(kernel.call(&"close_hazards", mgr, few, 1, 8.0, Vector2.ZERO, 0, ways._origin, AIWays.CELL, ways._columns + 1, ways._rows, ways._stamp, ways._open_seen, ways._open, AISight.HAZARD_MARGIN), Manager.HAZARDS_REFUSED, "a memo smaller than the window: refused")
	fx.free_all()


## Windows whose cells' middles lie at the very edge of a hazard's keep-out (a few float steps in and
## out, round a pool and along a wall's row), and walks that end there, where one rounding of the
## kernel's not the GDScript's would shut another cell or turn an answer.
func test_the_edges_of_the_keep_outs_shut_the_same_cells_in_cpp_and_gdscript() -> void:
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
	var one: PackedInt32Array = PackedInt32Array([0])
	for i in count:
		var slot: int = full[i]
		one[0] = slot
		for n in 6:
			var radius: float = rng.randf_range(0.0, 40.0)
			var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
			var middle: Vector2 = mgr.hazard_position(slot) + mgr.hazard_half(slot) * rng.randf_range(-1.0, 1.0)
			var keep: float = AISight.hazard_keep(mgr, slot) + radius
			var edge: Vector2 = middle + way * keep
			# The window laid so a cell's middle sits on the edge: the body's middle offset by what
			# lies between the edge and the nearest cell middle.
			var ways := AIWays.new()
			if not ways._window(mgr.grid(), mgr.bounds(), edge, edge + Vector2(64.0, 0.0)):
				continue
			var cell: int = ways._cell_of(edge)
			var body: Vector2 = edge - ways._middle(cell)
			for k in range(-3, 4):
				var nudged := Vector2(_ulps(body.x, k), _ulps(body.y, -k))
				_compare_window(mgr, one, 1, edge, edge + Vector2(64.0, 0.0), radius, nudged, met, "edge of %d" % slot)
			for k in range(-4, 5):
				var at := Vector2(_ulps(edge.x, k * signi(int(signf(way.x)))), _ulps(edge.y, k * signi(int(signf(way.y)))))
				_compare_walk(mgr, one, 1, at, at + way * rng.randf_range(0.0, 3.0), radius, met, "edge of %d" % slot)
				_compare_walk(mgr, one, 1, at + way * 40.0, at, radius, met, "to the edge of %d" % slot)
	fx.free_all()
	_check_met(met, "edges", 300, 1000)
	check(met["shut"] > 0 and met["along"] > 0 and met["clear"] > 0, "on both sides of the edges (%s)" % met)


## Ties to the bit: pools at whole coordinates of whole radii, a window laid so a cell's middle lies
## exactly the keep-out from one (along an axis, and 3-4-5 off it), and walks that pass exactly that
## far: a `<` the kernel wrote `<=` shuts a cell or turns an answer here.
func test_exact_ties_at_the_keep_outs_shut_the_same_cells_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	var fx := Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	var mgr: Manager = fx.projectiles
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(fx, imp, 1)
	var met: Dictionary = _met()
	var one: PackedInt32Array = PackedInt32Array([0])
	var offsets: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.6, 0.8), Vector2(-0.8, 0.6)]
	var ties: int = 0
	for i in 8:
		var at := Vector2(-200.0 + 50.0 * i, -100.0 + 25.0 * i)
		var radius: float = 10.0 + 2.0 * i
		var slot: int = mgr.spawn(imp.id, at, Vector2.ZERO, 60.0, radius, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		mgr.mark_hazard(slot)
		one[0] = slot
		# keep = radius + HAZARD_MARGIN + round_it, a whole multiple of 5.
		var round_it: float = 26.0 - 2.0 * i
		var keep: float = AISight.hazard_keep(mgr, slot) + round_it
		for offset: Vector2 in offsets:
			var edge: Vector2 = at + offset * keep
			var ways := AIWays.new()
			if not ways._window(mgr.grid(), mgr.bounds(), edge + Vector2(80.0, 80.0), edge - Vector2(80.0, 80.0)):
				continue
			var body: Vector2 = edge - ways._middle(ways._cell_of(edge))
			var middle: Vector2 = ways._middle(ways._cell_of(edge)) + body
			if middle.distance_squared_to(at) == keep * keep:
				ties += 1
			_compare_window(mgr, one, 1, edge + Vector2(80.0, 80.0), edge - Vector2(80.0, 80.0), round_it, body, met, "tie at %s" % edge)
			var side := Vector2(-offset.y, offset.x) * 50.0
			_compare_walk(mgr, one, 1, edge - side, edge + side, round_it, met, "a walk past %s" % edge)
			_compare_walk(mgr, one, 1, edge + offset * 60.0, edge, round_it, met, "a walk to %s" % edge)
	fx.free_all()
	check(ties >= 20, "cells' middles exactly the keep-out from a pool (%d)" % ties)
	_check_met(met, "ties", 40, 80)


## `value` moved `steps` single-precision steps up (or down, below 0).
static func _ulps(value: float, steps: int) -> float:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_float(0, value)
	var bits: int = bytes.decode_s32(0)
	bits += steps if value >= 0.0 else -steps
	bytes.encode_s32(0, bits)
	return bytes.decode_float(0)
