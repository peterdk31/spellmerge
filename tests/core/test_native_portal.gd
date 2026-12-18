extends "res://tests/support/suite.gd"
## The portals' gate walk in C++ (`ShotKernel.portal_bodies`, native/src/portal_gates.cpp) against its
## GDScript (`CarrierPortal._gd_pass_bodies`; native/README.md: a kernel mirrors its GDScript to the
## bit). In a real fight (the card rules' world: real actors, Combat and the spell runtime) portals
## are opened over and over among foes, pulled into their gates by magnet and passed through them
## again and again; the fight is played with the walk in C++ and in GDScript, and every portal row,
## every rest and the world's trace of moves, statuses and looks compared after each step. And the
## walk's answer for every gate, with bodies put by hand round the gates (in, on the rim, out, big and
## small, resting and not), against the GDScript's tests of the bodies its search finds
## (`_may_pass`): it hands back every gate a body may go through and no other. Skipped (with a note)
## where the module is not built; SPELLMERGE_NATIVE=required fails it then, as in ci/build/build.sh.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")

## The portal rows the walk and the passes read or write, compared after each step.
const ROWS: Array[StringName] = [&"_pt_on", &"_pt_born", &"_pt_next_born", &"_pt_tag", &"_pt_actor", &"_pt_life", &"_pt_span", &"_pt_gates", &"_pt_gates_used",
	&"_pt_turn", &"_pt_radius", &"_pt_stride", &"_rest_until"]
## The foes round the wizard, the portal's exit (160 px ahead) among them.
const FOES: Array[Vector2] = [Vector2(160.0, 0.0), Vector2(150.0, 20.0), Vector2(175.0, -12.0), Vector2(30.0, 30.0), Vector2(120.0, -60.0), Vector2(200.0, 50.0)]


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## A fight: the wizard's staff `cards`, cast every 40 steps, foes round about. [world, the portals].
func _fight(cards: Array[StringName]) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"opener"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	for at: Vector2 in FOES:
		world.add_enemy(&"E", at, 400.0)
	for step in range(0, 400, 40):
		world.press_at(step)
	return [world, CarrierPortal.of(world.spells)]


## A node name the engine made up (`@Node2D@245`) has a number that counts every node made in the
## process: the second of two fights alike has others. Left out.
var _made_up: RegEx = RegEx.create_from_string("@(\\w+)@\\d+")


func _named(text: String) -> String:
	return _made_up.sub(text, "@$1", true)


## The portals' state now, as bytes: every row ROWS names, and the resting bodies by name.
func _state(portals: CarrierPortal) -> PackedByteArray:
	var rows: Array = []
	for name: StringName in ROWS:
		rows.append(portals.get(name))
	var resting: Array[String] = []
	for body: Variant in portals._rest_body:
		resting.append(_named(String((body as Node).name)) if is_instance_valid(body) else "freed")
	rows.append(resting)
	return var_to_bytes(rows)


## The fight of `cards` played for `steps` steps, the gates walked in C++ (`native`) or in GDScript.
## [each step's state, the world's trace, the walk's counts (`handed`)].
func _play(cards: Array[StringName], steps: int, native: bool) -> Array:
	var made: Array = _fight(cards)
	var world: World = made[0]
	var portals: CarrierPortal = made[1]
	portals.native = native
	var states: Array[PackedByteArray] = []
	for step in steps:
		world._later(step, func() -> void: states.append(_state(portals)))
	world.run(float(steps) / 60.0, float(steps) / 60.0)
	var trace := PackedStringArray()
	for line: String in world.trace:
		trace.append(_named(line))
	var handed: PackedInt32Array = portals.handed.duplicate()
	world.free_all()
	return [states, trace, handed]


## The fight of `cards` played both ways, compared step by step; the walk's counts.
func _compare(cards: Array[StringName], steps: int) -> PackedInt32Array:
	var by_kernel: Array = _play(cards, steps, true)
	var by_script: Array = _play(cards, steps, false)
	var states: Array[PackedByteArray] = by_kernel[0]
	var script_states: Array[PackedByteArray] = by_script[0]
	check_equal(states.size(), script_states.size(), "%s: as many steps both ways" % [cards])
	var first: int = -1
	for n in mini(states.size(), script_states.size()):
		if states[n] != script_states[n]:
			first = n
			break
	check_equal(first, -1, "%s: every portal row and rest the same after each step, byte for byte (the first step that differs)" % [cards])
	var trace: PackedStringArray = by_kernel[1]
	var script_trace: PackedStringArray = by_script[1]
	var line: int = -1
	for n in maxi(trace.size(), script_trace.size()):
		if n >= trace.size() or n >= script_trace.size() or trace[n] != script_trace[n]:
			line = n
			break
	check_equal(line, -1, "%s: the same moves, statuses and looks in the same order (%d and %d lines; the first that differs)" % [cards, trace.size(), script_trace.size()])
	var swaps: int = 0
	for text: String in trace:
		if text.contains(" swap "):
			swaps += 1
	check(swaps > 5, "%s: bodies went through the gates (%d moves)" % [cards, swaps])
	var handed: PackedInt32Array = by_kernel[2]
	check(handed.size() == CarrierPortal.HANDED_REFUSED + 1, "%s: the native walk ran" % [cards])
	if handed.size() == CarrierPortal.HANDED_REFUSED + 1:
		check_equal(handed[CarrierPortal.HANDED_REFUSED], 0, "%s: the native walk refused no step" % [cards])
		check(handed[CarrierPortal.HANDED_GATES] > 0, "%s: gates handed back to pass bodies (%s)" % [cards, handed])
	return handed


## Magnet pulls the foes back into the gates while they rest: many passes, bodies resting in gates.
func test_bodies_pass_the_same_with_the_walk_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	_compare([&"frost", &"magnet", &"portal"], 360)


## Three exits each, and gates that grow: many gates, many bodies in one.
func test_pulled_split_and_growing_portals_pass_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	_compare([&"magnet", &"plus_two", &"frost", &"portal"], 400)
	_compare([&"growth", &"magnet", &"portal"], 300)


## The gates `portals`' walk hands back from the start (each asked again from the next), in order.
func _walked(portals: CarrierPortal, now: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var kernel: Object = portals._bodies_kernel()
	var at: int = 0
	var k: int = 0
	var k_end: int = -1
	for guard in 10000:
		var got: int = kernel.call(&"portal_bodies", portals.kit.projectiles, portals, at, k, k_end, portals._pt_on.size(), now, SpellRuntime.ProjectilesScript.ACTOR_LAYERS, portals._hand)
		if got != CarrierPortal.BODIES_HANDED:
			if got != CarrierPortal.BODIES_DONE:
				out.append(Vector2i(-1, got))
			break
		at = portals._hand[0]
		k = portals._hand[1]
		k_end = portals._hand[2]
		out.append(Vector2i(at, k))
		k += 1
	return out


## The gates a body may go through now by the GDScript's tests (`_may_pass` on what each gate's search
## finds; every gate while the targets' grid is to be filled), in the walk's order.
func _wanted(portals: CarrierPortal, now: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var pm: SpellRuntime.ProjectilesScript = portals.kit.projectiles
	var stale: bool = pm._grid_stale and not pm._stepping
	for at in portals._pt_on.size():
		if portals._pt_on[at] == 0:
			continue
		for k in portals._pt_gates_used[at]:
			var gate: int = portals._pt_gates[at * portals._pt_stride + k]
			if not pm.gate_open(gate):
				continue
			var centre: Vector2 = pm.gate_position(gate)
			var radius: float = pm.gate_radius(gate)
			if stale:
				out.append(Vector2i(at, k))
				continue
			var found: int = pm.targets_near(centre, radius, SpellRuntime.ProjectilesScript.ACTOR_LAYERS, SpellRuntime.ActorsScript.NONE, portals._near, portals._near_centres, portals._near_radii)
			for n in found:
				if portals._may_pass(portals._near[n], portals._near_centres[n], portals._near_radii[n], centre, radius, now):
					out.append(Vector2i(at, k))
					break
	return out


## The foes put by hand round every gate of the open portals: at its middle, inside, on its rim, just
## out and far, at eight ways, resting and not, with the gates at their size and grown, and the walk's
## gates compared with the GDScript's at each.
func test_the_walk_hands_back_every_gate_a_body_may_pass_and_no_other() -> void:
	if not _native_loaded():
		return
	var made: Array = _fight([&"plus_two", &"portal"])
	var world: World = made[0]
	var portals: CarrierPortal = made[1]
	var pm: SpellRuntime.ProjectilesScript = portals.kit.projectiles
	var met: Dictionary = {"compared": 0, "differ": 0, "first": "", "handed": 0, "none": 0, "stale": 0, "resting": 0}
	var foes: Array[Actor] = []
	for body: Variant in world._bodies:
		if body != world.wizard:
			foes.append(body as Actor)
	var done: Array[bool] = [false]
	world._later(20, func() -> void:
		if done[0] or portals.portal_count() == 0:
			return
		done[0] = true
		var gates: Array[int] = []
		for at in portals._pt_on.size():
			for k in portals.portal_gate_count(at):
				gates.append(portals.portal_gate(at, k))
		var now: float = portals.kit.clock()
		var base: float = pm.gate_radius(gates[0])
		# And gates just the foes' size (a body as big as the gate goes through it).
		var size: float = 0.0
		var found: int = pm.targets_near(pm.target_centre(foes[0]), 0.0, SpellRuntime.ProjectilesScript.ACTOR_LAYERS, SpellRuntime.ActorsScript.NONE, portals._near, portals._near_centres, portals._near_radii)
		for n in found:
			if portals._near[n] == foes[0]:
				size = portals._near_radii[n]
		check(size > 0.0, "the foes' size found")
		for grown: float in [base, base * 2.5, base * 0.4, size]:
			for gate in gates:
				pm.set_gate_radius(gate, grown)
			for g in gates.size():
				for ring: float in [0.0, 0.3, 0.7, 0.99, 1.0, 1.01, 1.4, 3.0]:
					for way in 8:
						# Each foe round another gate, the first round gate `g`.
						for f in foes.size():
							var gate: int = gates[(g + f) % gates.size()]
							var offset: Vector2 = DMath.from_angle(float(way + f) * TAU / 8.0 + 0.13) * pm.gate_radius(gate) * ring * (1.0 + 0.11 * float(f))
							_put(pm, foes[f], pm.gate_position(gate) + offset)
						# A rest for some: over, under way, just over.
						portals._rest_body.clear()
						portals._rest_until.clear()
						for f in foes.size():
							if (way + f) % 3 != 0:
								portals._rest_body.append(foes[f])
								portals._rest_until.append(now + (0.2 if (way + f) % 3 == 1 else -0.01))
						if portals._rest_body.size() > 0:
							met["resting"] += 1
						pm._grid_stale = true
						if way == 5:
							# The grid to fill: every open gate's search is GDScript's.
							var stale: Array[Vector2i] = _walked(portals, now)
							var stale_wanted: Array[Vector2i] = _wanted(portals, now)
							met["stale"] += 1
							_tally(met, stale, stale_wanted, "radius %s gate %d ring %s way %d, the grid to fill" % [grown, g, ring, way])
						# Filled, as a step leaves it.
						pm.targets_near(Vector2.ZERO, 0.0, 0, SpellRuntime.ActorsScript.NONE, portals._near, portals._near_centres, portals._near_radii)
						var walked: Array[Vector2i] = _walked(portals, now)
						var wanted: Array[Vector2i] = _wanted(portals, now)
						_tally(met, walked, wanted, "radius %s gate %d ring %s way %d" % [grown, g, ring, way])
						if wanted.is_empty():
							met["none"] += 1
						else:
							met["handed"] += 1)
	world.run(30.0 / 60.0, 30.0 / 60.0)
	world.free_all()
	check(done[0], "portals were open to probe")
	check(met["compared"] > 500, "many walks compared (%d)" % met["compared"])
	check_equal(met["differ"], 0, "the walk hands back the gates the GDScript passes bodies through, and no other (first: %s)" % met["first"])
	check(met["handed"] > 50 and met["none"] > 50 and met["stale"] > 0 and met["resting"] > 0, "gates with bodies and without, resting and not, the grid filled and to fill (%s)" % met)


## Puts `body`'s hit shape's middle at `centre`.
func _put(pm: SpellRuntime.ProjectilesScript, body: Actor, centre: Vector2) -> void:
	body.set_place(centre - (pm.target_centre(body) - pm.place_of(body)))
	body.write_row()


func _tally(met: Dictionary, walked: Array[Vector2i], wanted: Array[Vector2i], label: String) -> void:
	met["compared"] += 1
	if walked != wanted:
		met["differ"] += 1
		if met["first"] == "":
			met["first"] = "%s: walked %s, wanted %s" % [label, walked, wanted]


## Asked from a gate partway (as after a hand-back), with fewer gates than its portal has now (as when
## a portal closed and another opened in its row while the walk was on it), the walk takes the gates
## it is told; refused for a cursor or a hand-back it cannot use, writing nothing.
func test_the_walk_goes_on_from_where_it_is_asked_and_refuses_what_it_cannot_use() -> void:
	if not _native_loaded():
		return
	var made: Array = _fight([&"plus_two", &"portal"])
	var world: World = made[0]
	var portals: CarrierPortal = made[1]
	var pm: SpellRuntime.ProjectilesScript = portals.kit.projectiles
	var done: Array[bool] = [false]
	world._later(20, func() -> void:
		if done[0] or portals.portal_count() == 0:
			return
		done[0] = true
		var kernel: Object = portals._bodies_kernel()
		var now: float = portals.kit.clock()
		var foe: Actor = world._bodies[1]
		var at: int = 0
		while at < portals._pt_on.size() and portals._pt_on[at] == 0:
			at += 1
		check(portals._pt_gates_used[at] >= 3, "a portal with a mouth and its exits")
		# A foe in its last gate.
		var last: int = portals._pt_gates_used[at] - 1
		_put(pm, foe, pm.gate_position(portals.portal_gate(at, last)))
		portals._rest_body.clear()
		portals._rest_until.clear()
		pm._grid_stale = true
		pm.targets_near(Vector2.ZERO, 0.0, 0, SpellRuntime.ActorsScript.NONE, portals._near, portals._near_centres, portals._near_radii)
		var layers: int = SpellRuntime.ProjectilesScript.ACTOR_LAYERS
		var end: int = portals._pt_on.size()
		var got: int = kernel.call(&"portal_bodies", pm, portals, at, 1, portals._pt_gates_used[at], end, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_HANDED, "from its second gate: its last handed back")
		check_equal(Vector2i(portals._hand[0], portals._hand[1]), Vector2i(at, last), "the last gate")
		check_equal(portals._hand[2], portals._pt_gates_used[at], "with its portal's gates")
		got = kernel.call(&"portal_bodies", pm, portals, at, 0, last, end, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_DONE, "told it has a gate fewer: the walk never comes to the last")
		got = kernel.call(&"portal_bodies", pm, portals, at, last + 1, portals._pt_gates_used[at], end, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_DONE, "from past its last gate: on to the next portals, none wanted")
		got = kernel.call(&"portal_bodies", pm, portals, at, 0, -1, at, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_DONE, "the portals before it only: none wanted")
		portals._hand[0] = 77
		got = kernel.call(&"portal_bodies", pm, portals, 0, 0, -1, end + 1, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_REFUSED, "past the rows: refused")
		got = kernel.call(&"portal_bodies", pm, portals, -1, 0, -1, end, now, layers, portals._hand)
		check_equal(got, CarrierPortal.BODIES_REFUSED, "before the rows: refused")
		check_equal(portals._hand[0], 77, "a refusal writes nothing")
		got = kernel.call(&"portal_bodies", pm, portals, 0, 0, -1, end, now, layers, PackedInt32Array([0, 0]))
		check_equal(got, CarrierPortal.BODIES_REFUSED, "a hand-back of the wrong size: refused")
		var wrong: PackedStringArray = kernel.call(&"portal_check", {}, portals, pm)
		check(wrong.size() > 0, "a script without the constants is refused (%s)" % ", ".join(wrong)))
	world.run(30.0 / 60.0, 30.0 / 60.0)
	world.free_all()
	check(done[0], "portals were open to probe")
