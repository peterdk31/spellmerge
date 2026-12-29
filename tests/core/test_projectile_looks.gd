extends "res://tests/support/suite.gd"
## The look of a shot (staffs B6a): a wizard's shot is drawn as a body kind (bolt or rune; a circling shot is a bolt)
## with its ramp (actors G3a: its caster's `Actors.ramp_of`), its look layers and its core colour in the instance data that
## shot shaders read (`shot_head.gdshader`, the still shots' shaders), at a size that follows its hit radius in whole pixels; cards
## give the layers (`look_layer`), the compiler combines every infusion's and modifier's look
## into one set, and the runtime hands it to the manager. Stepped and drawn by hand.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ELEMENTS: Array[String] = [
	"res://content/spells/elements/fire/fire.tres",
	"res://content/spells/elements/frost/frost.tres",
	"res://content/spells/elements/storm/storm.tres",
	"res://content/spells/elements/void/void.tres",
	"res://content/spells/elements/lightning/lightning.tres",
]
const FIRE := preload("res://content/spells/elements/fire/fire.tres")
const FROST := preload("res://content/spells/elements/frost/frost.tres")
const STORM := preload("res://content/spells/elements/storm/storm.tres")
const BIGGER := preload("res://content/spells/modifiers/bigger/bigger.tres")
const PIERCE := preload("res://content/spells/modifiers/pierce/pierce.tres")
const HOMING := preload("res://content/spells/modifiers/homing/homing.tres")
const ECHO := preload("res://content/spells/modifiers/echo/echo.tres")
const ShaderSource := preload("res://tests/support/shader_source.gd")

var mgr: ManagerScript


func before_each() -> void:
	mgr = own(ManagerScript.new()) as ManagerScript
	# Wizards at ids 0-3, seated (and drawn in hat ramps) 0-3.
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	mgr.set_cap(600)
	root.add_child(mgr)


## The kind written in the custom data of instance `i` of a node's buffer.
func kind_at(node: MultiMeshInstance2D, i: int) -> int:
	var buffer: PackedFloat32Array = node.multimesh.buffer
	return roundi((1.0 - buffer[i * ManagerScript.DRAW_STRIDE + 15]) * ManagerScript.KIND_STEPS)


## The instance colour of instance `i`, decoded as the shader does: [ramp, zoom, look].
func look_at(node: MultiMeshInstance2D, i: int) -> Array[int]:
	var buffer: PackedFloat32Array = node.multimesh.buffer
	var at: int = i * ManagerScript.DRAW_STRIDE + 8
	var red: int = ManagerScript.red_of(buffer[at])
	var look: int = ManagerScript.look_of_channels(buffer[at + 1], buffer[at + 2], buffer[at + 3])
	return [red % 4, red / 4, look] as Array[int]


## Every layer kind there is.
func all_kinds() -> PackedInt32Array:
	var kinds := PackedInt32Array()
	for kind in range(1, ManagerScript.LOOK_COUNT):
		kinds.append(kind)
	return kinds


func test_pack_look_combines_every_kind() -> void:
	var look: int = ManagerScript.pack_look(PackedInt32Array([1, 0, 2, 99, 7, 8, 11, 5, 12]))
	for kind: int in [1, 2, 5, 7, 8, 11, 12]:
		check(ManagerScript.look_has(look, kind), "kind %d is in the look" % kind)
	for kind: int in [3, 4, 6, 9, 10]:
		check(not ManagerScript.look_has(look, kind), "kind %d is not" % kind)
	check_equal(ManagerScript.pack_look(PackedInt32Array([1, 1, 1])), ManagerScript.pack_look(PackedInt32Array([1])), "a kind brought twice shows once")
	check_equal(ManagerScript.pack_look(PackedInt32Array()), 0, "no kinds pack to 0")
	var everything: int = ManagerScript.pack_look(all_kinds())
	for kind in all_kinds():
		check(ManagerScript.look_has(everything, kind), "all the kinds at once keep kind %d" % kind)
	check(ManagerScript.LOOK_COUNT - 1 <= ManagerScript.LOOK_MAX_KINDS, "the kinds fit the instance data")


func test_hops_and_wake_are_kinds_that_pack_and_emit() -> void:
	var look: int = ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_HOPS, ManagerScript.LOOK_WAKE]))
	check(ManagerScript.look_has(look, ManagerScript.LOOK_HOPS), "hops is in the look")
	check(ManagerScript.look_has(look, ManagerScript.LOOK_WAKE), "wake is in the look")
	check(not ManagerScript.look_has(look, ManagerScript.LOOK_HOPS - 1), "its neighbour is not")
	check(ManagerScript.LOOK_WAKE < ManagerScript.LOOK_COUNT, "both kinds are inside the look range")
	check(ManagerScript.LOOK_COUNT - 1 <= ManagerScript.LOOK_MAX_KINDS, "and inside what the instance data holds")
	var later: Array[int] = [ManagerScript.LOOK_HOPS, ManagerScript.LOOK_WAKE, ManagerScript.LOOK_WEIGHT, ManagerScript.LOOK_RIPPLE, ManagerScript.LOOK_CURL, ManagerScript.LOOK_ZIG, ManagerScript.LOOK_DOUBLE, ManagerScript.LOOK_CONVERGE, ManagerScript.LOOK_DRIFT, ManagerScript.LOOK_DROPS, ManagerScript.LOOK_SLICK]
	check(later.back() == ManagerScript.LOOK_COUNT - 1, "slick (oil) is the last kind, below the enemy ramp flag (kind 29)")
	for kind: int in later:
		check((ManagerScript.EMITTING_MASK >> (kind - 1)) & 1 == 1, "kind %d gives off particles" % kind)


func test_set_look_takes_a_live_shot_and_a_valid_look_only() -> void:
	var slot: int = mgr.spawn(0, Vector2(50.0, 50.0), Vector2(100.0, 0.0), 1.0)
	var look: int = ManagerScript.pack_look(all_kinds())
	check(mgr.set_look(slot, look), "a live shot takes a look, every kind at once")
	check_equal(mgr.get_look_of(slot), look, "and keeps it")
	check(mgr.set_look(slot, look | ManagerScript.LOOK_CLOD) and mgr.get_look_of(slot) == look | ManagerScript.LOOK_CLOD, "and a clod's flag over them")
	check(mgr.set_look(slot, ManagerScript.LOOK_LEAF) and mgr.get_look_of(slot) == ManagerScript.LOOK_LEAF, "and a leaf's")
	mgr.set_look(slot, look)
	check(not mgr.set_look(slot, -1), "a negative look is refused")
	check(not mgr.set_look(slot, ManagerScript.LOOK_END), "a bit for a kind that does not exist is refused")
	check(not mgr.set_look(-1, look) and not mgr.set_look(999999, look), "a slot out of range is refused")
	check_equal(mgr.get_look_of(slot), look, "a refused look changes nothing")


func test_a_reused_slot_starts_plain() -> void:
	var slot: int = mgr.spawn(0, Vector2(50.0, 50.0), Vector2(100.0, 0.0), 1.0)
	mgr.set_look(slot, ManagerScript.pack_look(PackedInt32Array([3])))
	mgr.clear()
	var again: int = mgr.spawn(0, Vector2(50.0, 50.0), Vector2(100.0, 0.0), 1.0)
	check_equal(mgr.get_look_of(again), 0, "a new shot has no layers, not the last one's")


func test_wizard_shots_carry_their_body_ramp_look_and_core() -> void:
	var looks: Array[int] = []
	for player in 4:
		var slot: int = mgr.spawn(player, Vector2(50.0, 40.0 + player * 40.0), Vector2(100.0, 0.0), 1.0)
		mgr.set_look(slot, ManagerScript.pack_look(PackedInt32Array([player + 1, 7, 8, 11, 9 + player])))
		mgr.set_core(slot, Color(0.25, 0.5, 0.75))
	mgr.update_draw(1.0)
	check_equal(mgr.drawn, 4, "four bolts drawn")
	var seen: Array[int] = []
	for i in 4:
		check_equal(kind_at(mgr._draw_node, i), ManagerScript.KIND_BOLT, "a straight shot is drawn as a bolt")
		var decoded: Array[int] = look_at(mgr._draw_node, i)
		var want: int = ManagerScript.pack_look(PackedInt32Array([decoded[0] + 1, 7, 8, 11, 9 + decoded[0]]))
		check_equal(decoded[2], want, "ramp %d's five layers decode as the shader reads them" % (decoded[0] + 1))
		check_equal(decoded[1], 1, "a bolt has zoom 1")
		seen.append(decoded[0])
		var buffer: PackedFloat32Array = mgr._draw_node.multimesh.buffer
		var core: Color = Color(buffer[i * ManagerScript.DRAW_STRIDE + 12], buffer[i * ManagerScript.DRAW_STRIDE + 13], buffer[i * ManagerScript.DRAW_STRIDE + 14])
		check(core.is_equal_approx(Color(0.25, 0.5, 0.75)), "the core colour is in the custom data")
	seen.sort()
	check_equal(seen, [0, 1, 2, 3] as Array[int], "each shot names its wizard's ramp")


func test_runes_are_drawn_as_their_carrier_card() -> void:
	var rune: int = mgr.spawn(1, Vector2(50.0, 50.0), Vector2.ZERO, 1.0, 14.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	mgr.set_look(rune, ManagerScript.pack_look(PackedInt32Array([2])))
	mgr.update_draw(1.0)
	check_equal(kind_at(mgr._still_node, 0), ManagerScript.KIND_RUNE, "a rune is drawn as a rune")
	check_equal(look_at(mgr._still_node, 0), [1, 4, ManagerScript.pack_look(PackedInt32Array([2]))] as Array[int], "with its ramp, its zoom (radius 14) and its layers")


func test_a_shot_of_no_actor_is_drawn_as_an_enemys_bolt() -> void:
	mgr.spawn(-1, Vector2(80.0, 50.0), Vector2(60.0, 0.0), 1.0, 4.0, ManagerScript.LAYER_PLAYER)
	mgr.update_draw(1.0)
	check_equal(kind_at(mgr._enemy_node, 0), ManagerScript.KIND_BOLT, "a shot of no actor is drawn by the shader as a bolt (staffs F9b: no sprite)")


func test_the_instance_colour_keeps_every_hat_ramps_bytes() -> void:
	for ramp in 4:
		for zoom in [1, 4, 15, 63, ManagerScript.LOOK_ZOOM_MAX]:
			var look: int = ManagerScript.pack_look(PackedInt32Array([1, 5, 12, ManagerScript.LOOK_SLICK])) | (1 << 29)
			var data: Color = ManagerScript.look_color(ramp, zoom, look)
			check_equal(ManagerScript.red_of(data.r), ramp + zoom * 4, "ramp %d at zoom %d: red is ramp + zoom x 4" % [ramp, zoom])
			check_equal(ManagerScript.look_of_channels(data.g, data.b, data.a), look, "and the look's bits, Feel's EXACT included, are as they were")


func test_an_enemy_is_drawn_in_the_enemy_ramp() -> void:
	var look: int = ManagerScript.pack_look(PackedInt32Array([1, 9]))
	var data: Color = ManagerScript.look_color(ActorsScript.RAMP_ENEMY, 2, look)
	check_equal(ManagerScript.red_of(data.r), 2 * 4, "the enemy ramp takes ramp 0's place in red")
	check_equal(ManagerScript.look_color(ActorsScript.NONE, 2, look), data, "no ramp draws as the enemy ramp")
	var bits: int = ManagerScript.look_of_channels(data.g, data.b, data.a)
	check_equal(bits, look | ManagerScript.LOOK_ENEMY_RAMP, "with the enemy ramp's flag beside its kinds")
	check_equal(ManagerScript.ramp_look(1, look | ManagerScript.LOOK_ENEMY_RAMP), look, "a hat ramp never carries the flag")
	check(1 << (ManagerScript.LOOK_COUNT - 2) < ManagerScript.LOOK_ENEMY_RAMP, "no particle kind reaches the flag")
	check_equal(ManagerScript.LOOK_ENEMY_RAMP, 1 << 28, "the flag is kind 29, below Feel's EXACT (kind 30), the top of the look's 30")
	var palette: ShaderInclude = load("res://core/projectiles/shot_palette.gdshaderinc")
	check(palette.code.contains("const float ENEMY_RAMP = 29.0;"), "the shaders read the same flag")
	check(palette.code.contains("const float LOOK_CHANNEL = 1023.0;") and palette.code.contains("const float LOOK_BITS = %d.0;" % ManagerScript.LOOK_CHANNEL_BITS), "and the same channels")
	check(palette.code.contains("const float ENEMY_PLAYER = 4.0;"), "as a fifth ramp after the hats'")
	check(palette.code.contains("vec3(0.651, 0.541, 0.165))"), "whose base is Blight ochre (#a68a2a), last in P_BASE")
	var look_code: ShaderInclude = load("res://core/projectiles/shot_look.gdshaderinc")
	check(look_code.code.contains("bit_set(b, ENEMY_RAMP) ? ENEMY_PLAYER"), "every shot shader's look takes it")
	var beam: Shader = load("res://core/projectiles/shot_beam.gdshader")
	check(ShaderSource.of(beam).contains("core_row.a < -0.5 ? ENEMY_PLAYER"), "and an enemy's beam uses it too (its player -1 in its row, `BeamUnion`)")
	check(ManagerScript.ramp_color(ActorsScript.RAMP_ENEMY).is_equal_approx(Color("#a68a2a")), "the enemy ramp's colour is Blight ochre")
	var enemy: int = ActorSeats.enemy(mgr.actors)
	check(mgr.tint_of(enemy).is_equal_approx(Color.WHITE.lerp(Color("#a68a2a"), ManagerScript.TINT_STRENGTH)), "and so is an enemy's tint")
	check(mgr.tint_of(EventsScript.NO_PLAYER).is_equal_approx(mgr.tint_of(enemy)), "and a shot's of no actor")


func test_shots_are_drawn_about_their_hit_size_in_whole_pixels() -> void:
	check_equal(ManagerScript.look_size(5.0), 24.0, "a bolt (radius 5) has zoom 1: a 3 px core in a 10 px circle, in a quad 24 px across")
	check_equal(ManagerScript.look_size(1.0), 24.0, "never below zoom 1")
	check_equal(ManagerScript.look_core_zoom(1.5), 0, "a speck (an atom) tells its shaders zoom 0: a one-pixel core")
	check_equal(ManagerScript.look_core_zoom(5.0), 1, "a bolt its own zoom")
	check_equal(ManagerScript.look_red(1, 0), 1, "a speck's look still holds its ramp")
	check_equal(ManagerScript.look_size(8.0), 48.0, "a bigger bolt (radius 8) has zoom 2")
	check_equal(ManagerScript.look_size(14.0), 96.0, "a rune (radius 14) has zoom 4")
	check_equal(ManagerScript.look_length(5.0), 72.0, "and 72 px long, for its tail")
	check_equal(ManagerScript.look_length(8.0), 144.0, "which grows with the zoom too")
	var cell: float = ManagerScript.look_size(5.0) / ManagerScript.LOOK_GRID
	check(3.0 * cell < 2.0 * 5.0, "the 3-cell core of a bolt is narrower than its hit circle: it hits wider than it looks")
	var slot: int = mgr.spawn(0, Vector2(100.0, 100.0), Vector2(100.0, 0.0), 1.0, 5.0)
	mgr.update_draw(1.0)
	var buffer: PackedFloat32Array = mgr._draw_node.multimesh.buffer
	check(slot >= 0 and is_equal_approx(buffer[3], 100.0) and is_equal_approx(buffer[7], 100.0), "a flying shot's instance holds its head where it is drawn")
	check_equal(buffer[0], 5.0, "and its hit radius in the transform's x axis")
	check_equal(roundi(buffer[5]), ManagerScript.HEAD_LIVE, "flagged alive: the core is drawn")


## A circling shot keeps its own look (orbit as a modifier, 5A): it is drawn in the bolts' batch
## as the bolt it is, with no orbit flag, only its place spiralling out from its caster.
func test_an_orbit_shot_is_drawn_spiralling_out_from_its_caster() -> void:
	mgr.set_anchor(0, Vector2(200.0, 200.0))
	# 144 px/s round a 36 px circle: 4 rad/s, by its speed.
	var slot: int = mgr.spawn(0, Vector2(236.0, 200.0), Vector2(144.0, 0.0), 5.0, 6.0)
	check(mgr.set_orbit(slot, 36.0, 0.0, 0.0), "it circles its caster")
	# The drawing takes what the steps told it of the shot at its frame's start (`ShotDrawLog`).
	mgr._job_draw.take_log()
	check(mgr._tail_from[slot].is_equal_approx(Vector2(200.0, 200.0)), "its tail starts on its caster")
	mgr.step(1.0 / 60.0)
	check(is_equal_approx(mgr.get_position_of(slot).distance_to(Vector2(200.0, 200.0)), 36.0), "it hits at its circle from the start")
	mgr.update_draw(1.0)
	check_equal(mgr._draw_node.multimesh.visible_instance_count, 1, "in the bolts' batch")
	var buffer: PackedFloat32Array = mgr._draw_node.multimesh.buffer
	var drawn_out: float = Vector2(buffer[3], buffer[7]).distance_to(Vector2(200.0, 200.0))
	check(drawn_out > 1.0 and drawn_out < 6.0, "but is drawn near its caster at first (%.1f px out)" % drawn_out)
	check_equal(kind_at(mgr._draw_node, 0), ManagerScript.KIND_BOLT, "as the bolt it is")
	check_equal(roundi(buffer[5]), ManagerScript.HEAD_LIVE, "a live head, with no orbit flag")
	for i in 20:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	buffer = mgr._draw_node.multimesh.buffer
	check(is_equal_approx(Vector2(buffer[3], buffer[7]).distance_to(Vector2(200.0, 200.0)), 36.0), "and on its circle after ORBIT_GROW")


## PARTICLES ARE GEOMETRY (the owner, 2026-10-29): a Windows browser's compiler hung on the
## shader whose every pixel walked its path. A shot is two small quads now (its light, then its
## core), each placed by the vertex shader, and the fragment stage is small: no loops, no look kinds,
## nothing read from a path (since 2026-11-05 there is none: a tail is motes).
func test_a_shot_head_is_geometry_and_the_fragment_stage_is_small() -> void:
	var mesh: ArrayMesh = ManagerScript.head_mesh()
	check(mesh == ManagerScript.head_mesh(), "one mesh, made once")
	var quads: int = ManagerScript.HEAD_QUAD_KINDS.size()
	var arrays: Array = mesh.surface_get_arrays(0)
	var per: int = ManagerScript.HEAD_QUAD_VERTICES
	check_equal((arrays[Mesh.ARRAY_VERTEX] as PackedVector2Array).size(), quads * per, "a quad for every kind")
	check_equal((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), quads * 3, "one triangle each")
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	check_equal(floori(uvs[0].y), ManagerScript.HEAD_Q_LIGHT, "the head's light first (void's dark heart)")
	check_equal(floori(uvs[(quads - 1) * per].y), ManagerScript.HEAD_Q_CORE, "the core last, on top")
	for batch in mgr.batch_count():
		if mgr.batch_mesh(batch) == ManagerScript.MESH_HEAD:
			check(mgr._nodes[batch].multimesh.mesh == mesh, "shot batch %d draws the shots' mesh" % batch)
	var shader: Shader = load("res://core/projectiles/shot_head.gdshader")
	var source: String = ShaderSource.of(shader)
	check(source.contains("box = vec4(q_lo, q_hi)") and source.contains("COLOR = inside ? colour : vec4(0.0)"), "each triangle is cut to its quad's box")
	for kind: Array in [["Q_LIGHT", ManagerScript.HEAD_Q_LIGHT], ["Q_CORE", ManagerScript.HEAD_Q_CORE]]:
		check(source.contains("const float %s = %d.0;" % kind), "the shader's %s is the manager's" % kind[0])
	# The textures read are the infusion table's, in the vertex stage (`look_of`, once a vertex), and what a
	# tall prop hides of it (prop_tops.gdshaderinc: none in a room with no tall prop).
	check(not source.contains("trail_data") and source.replace("texelFetch(infusion_tints", "").replace("texelFetch(prop_tops_", "").find("texelFetch") < 0, "nothing reads a path")
	var fragments: String = source.get_slice("// ---- Fragments ----", 1)
	check(not fragments.is_empty(), "the shader marks where its fragment code starts")
	check(not fragments.contains("for (") and not fragments.contains("while ("), "no pixel loops")
	var kinds := RegEx.create_from_string("\\bL_[A-Z]+\\b|has_layer|bit_set|emitter")
	check(kinds.search(fragments) == null, "no pixel asks for a look kind")
	check(fragments.split("\n").size() < 100, "the fragment stage is small (%d lines)" % fragments.split("\n").size())


## The code beside a rune's kind, as the shader reads it.
func code_at(node: MultiMeshInstance2D, i: int) -> float:
	var coded: float = (1.0 - node.multimesh.buffer[i * ManagerScript.DRAW_STRIDE + 15]) * ManagerScript.KIND_STEPS
	return coded - floorf(coded + 0.5)


func test_a_still_shot_tells_its_shader_its_start_and_its_end() -> void:
	mgr.spawn(0, Vector2(50.0, 50.0), Vector2.ZERO, 5.0, 14.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	mgr.update_draw(1.0)
	check(absf(code_at(mgr._still_node, 0) - ManagerScript.TRACE_FROM) < 0.001, "a rune just cast is at its start")
	for i in 6:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var tenth: float = ManagerScript.TRACE_FROM + ManagerScript.TRACE_SPAN * 0.1 / ManagerScript.STILL_START
	check(absf(code_at(mgr._still_node, 0) - tenth) < 0.001, "a tenth of a second later, a little through it")
	check_equal(kind_at(mgr._still_node, 0), ManagerScript.KIND_RUNE, "still a rune")
	for i in 72:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check_equal(code_at(mgr._still_node, 0), 0.0, "past STILL_START and far from its end it is 0")
	# 1.3 s lived of 5: 3.2 s more leaves 0.5 s, halfway through its end.
	for i in 192:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var end_half: float = -(ManagerScript.TRACE_FROM + ManagerScript.TRACE_SPAN * 0.5)
	check(absf(code_at(mgr._still_node, 0) - end_half) < 0.01, "half a second from its end, it is halfway through its end (%f)" % code_at(mgr._still_node, 0))
	check_equal(kind_at(mgr._still_node, 0), ManagerScript.KIND_RUNE, "its end leaves its kind alone")
	check_equal(ManagerScript.still_code(-1.0, 3.0), 0.0, "a time out of order is 0")
	check(ManagerScript.still_code(0.4, 0.3) < 0.0, "a short life tells its end once less is left than lived")
	check(ManagerScript.still_code(0.2, 0.3) > 0.0, "and its start before")


func test_a_still_shot_is_drawn_new_in_the_frame_it_is_cast_in() -> void:
	# The clock is 64 bits and a birth 32: a birth rounded up was after the clock, so about half the
	# still shots were drawn long placed (a pool whole on the floor) in the frame they were cast in
	# (the owner, 2026-12-23). Cast after each of many steps, by both paths, and by a clock that has
	# run for an hour.
	var kernel: Object = mgr._kernel
	for path: Object in ([kernel, null] if kernel != null else [null]):
		mgr.clear()
		mgr._kernel = path
		for start: float in [0.0, 3600.0]:
			mgr.sim_time = start
			var worst: float = 0.0
			var later: int = 0
			for i in 120:
				mgr.step(1.0 / 60.0)
				var slot: int = mgr.spawn(1, Vector2(50.0, 50.0), Vector2.ZERO, 5.0, 14.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
				later += int(mgr._born[slot] > mgr.sim_time)
				mgr.update_draw(1.0)
				worst = maxf(worst, ManagerScript.still_since(code_at(mgr._still_node, 0)))
				mgr.clear()
			var how: String = "%s, from %d s" % ["native" if path != null else "GDScript", int(start)]
			check_equal(later, 0, "no birth is after the clock (%s)" % how)
			check(worst < 0.03, "every one is drawn just placed (%s: one as %f s old)" % [how, worst])
	mgr._kernel = kernel


## The value of `const float <name> = <value>;` in shader text `code`, or NAN.
func _shader_const(code: String, name: String) -> float:
	var found := RegEx.create_from_string("const\\s+float\\s+%s\\s*=\\s*([-0-9.]+)\\s*;" % name).search(code)
	return found.get_string(1).to_float() if found != null else NAN


func test_the_shader_include_holds_the_managers_still_numbers() -> void:
	var code: String = (load("res://core/projectiles/shot_palette.gdshaderinc") as ShaderInclude).code
	var mine: Dictionary = {"STILL_START": ManagerScript.STILL_START, "STILL_END": ManagerScript.STILL_END, "TRACE_FROM": ManagerScript.TRACE_FROM, "TRACE_SPAN": ManagerScript.TRACE_SPAN, "STILL_HIT": ManagerScript.STILL_HIT}
	for name: String in mine:
		check(is_equal_approx(_shader_const(code, name), float(mine[name])), "shot_palette.gdshaderinc's %s is the manager's %s (%f)" % [name, mine[name], _shader_const(code, name)])


func test_a_still_shot_reads_back_as_it_was_written() -> void:
	var slot: int = mgr.spawn(1, Vector2(50.0, 60.0), Vector2.ZERO, 5.0, 14.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	mgr.set_core(slot, Color(0.25, 0.5, 0.75))
	mgr.set_look(slot, (1 << 0) | (1 << 9))
	for i in 18:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var view := StillShotView.new()
	view.open(mgr._still_node.multimesh.buffer, 1, mgr.sim_time)
	check_equal(view.count, 1, "one shot read")
	check(view.at(0).distance_to(Vector2(50.0, 60.0)) < 0.01, "where it was written (%s)" % view.at(0))
	check(view.across(0).is_equal_approx(Vector2.RIGHT), "a lone shot's quad runs along +x")
	check(is_equal_approx(view.reach(0), ManagerScript.look_size(14.0) * ManagerScript.STILL_HIT), "its hit size as drawn")
	check_equal(view.ramp(0), 1, "its caster's hat ramp")
	check_equal(view.look(0), (1 << 0) | (1 << 9), "its look bits")
	check(view.core(0).is_equal_approx(Color(0.25, 0.5, 0.75)), "its core")
	check(absf(view.clock(0).x - 0.3) < 0.01, "0.3 s since it was placed (%f)" % view.clock(0).x)
	check(is_equal_approx(view.clock(0).y, ManagerScript.STILL_END), "far from its end")
	view.close()
	check_equal(view.count, 0, "closed, it shows nothing and holds no rows")
	for clock: Vector2 in [Vector2(0.0, 3.0), Vector2(0.6, 3.0), Vector2(1.2, 3.0), Vector2(3.0, 0.75), Vector2(3.0, 0.1)]:
		var code: float = ManagerScript.still_code(clock.x, clock.y)
		check(absf(ManagerScript.still_since(code) - minf(clock.x, ManagerScript.STILL_START)) < 0.001 or code < 0.0, "since round trips at %s" % clock)
		check(absf(ManagerScript.still_left(code) - minf(clock.y, ManagerScript.STILL_END)) < 0.001 or code > 0.0, "left round trips at %s" % clock)
	var rows := PackedFloat32Array()
	rows.resize(ManagerScript.DRAW_STRIDE * 2)
	view.open(rows, 5, 0.0)
	check_equal(view.count, 2, "never more than the rows hold")


func test_a_walls_stones_turn_along_its_row() -> void:
	var slot: int = mgr.spawn(0, Vector2(80.0, 80.0), Vector2.ZERO, 5.0, 5.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	check(mgr.set_solid(slot, Vector2(0.0, 2.0), 3, 9.0), "it is made a row of three stones")
	mgr.update_draw(1.0)
	var buffer: PackedFloat32Array = mgr._still_node.multimesh.buffer
	for stone in 3:
		var i: int = stone * ManagerScript.DRAW_STRIDE
		var x_axis: Vector2 = Vector2(buffer[i], buffer[i + 4])
		check(x_axis.normalized().is_equal_approx(Vector2(0.0, 1.0)), "stone %d's quad runs along the row (%s), so its shader knows the wall's way" % [stone, x_axis])
		check_equal(Vector2(buffer[i + 3], buffer[i + 7]).distance_to(Vector2(80.0, 80.0 + 9.0 * (stone - 1))) < 0.01, true, "stone %d stands in its place" % stone)


var _seen_impacts: Array = []


func _on_impact(_caster: int, _target: Node, _position: Vector2, _direction: Vector2) -> void:
	_seen_impacts.append([mgr.impact_carrier_card, mgr.impact_core, mgr.impact_look])


func test_an_impact_names_the_shots_colour_and_look() -> void:
	_seen_impacts.clear()
	mgr.events.projectile_impact.connect(_on_impact)
	mgr.set_walls([Rect2(100.0, 0.0, 16.0, 200.0)] as Array[Rect2])
	var frost := Color(0.31, 0.84, 0.86)
	var look: int = ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_FLECKS]))
	var slot: int = mgr.spawn(1, Vector2(80.0, 50.0), Vector2(600.0, 0.0), 1.0)
	mgr.set_core(slot, frost)
	mgr.set_look(slot, look)
	for i in 6:
		mgr.step(1.0 / 60.0)
	check_equal(_seen_impacts.size(), 1, "the shot met the wall")
	if _seen_impacts.size() == 1:
		check_equal(_seen_impacts[0][0], &"bolt", "a bolt")
		check((_seen_impacts[0][1] as Color).is_equal_approx(frost), "in its frost colour")
		check_equal(_seen_impacts[0][2], look, "with its look")
	check_equal(mgr.impact_core, Color.WHITE, "outside an impact the colour is white")
	check_equal(mgr.impact_look, 0, "and the look none")


func test_looks_animate_from_the_simulation_clock() -> void:
	mgr.spawn(0, Vector2(50.0, 50.0), Vector2(10.0, 0.0), 1.0)
	for i in 30:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var drawn_time: float = float((mgr._draw_node.material as ShaderMaterial).get_shader_parameter(&"sim_time"))
	check_equal(drawn_time, mgr.sim_time, "the batch is drawn at the simulation time")
	check(absf(mgr.sim_time - 0.5) < 0.001, "which counts the stepped seconds, not the engine's clock")


func test_kinds_fit_the_alpha_encoding_and_round_trip() -> void:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(ManagerScript.DRAW_STRIDE)
	for kind in ManagerScript.KIND_MAX + 1:
		mgr._write_quad(buffer, 0, Vector2.RIGHT, 1.0, Vector2.ZERO, Color.WHITE, Color.WHITE, kind)
		var alpha: float = buffer[15]
		check(alpha > 0.0 and alpha <= 1.0, "kind %d keeps the alpha inside 0..1" % kind)
		check_equal(floori((1.0 - alpha) * ManagerScript.KIND_STEPS + 0.5), kind, "kind %d decodes back as the shader does" % kind)


func test_the_elements_have_looks_of_their_own() -> void:
	var seen: Array[int] = []
	for path in ELEMENTS:
		var element: ElementBase = load(path) as ElementBase
		check(element.look_layer > 0 and element.look_layer < ManagerScript.LOOK_COUNT, "%s has a look" % element.id)
		check(not seen.has(element.look_layer), "%s has a look of its own" % element.id)
		seen.append(element.look_layer)
		check(element.range_problems().is_empty(), "%s is in range" % element.id)
	# A card names its look (`LookNames`); every name is one of the manager's kinds
	# (tests/core/test_look_names.gd), and a name that is none is a validator problem.
	var bad: ElementBase = FIRE.duplicate() as ElementBase
	bad.look_id = &"no_such_look"
	check(not bad.range_problems().is_empty(), "a look the shader does not know is a validator problem")


func test_the_compiler_combines_every_card_with_a_look() -> void:
	var no_look: ModifierBase = ECHO.duplicate() as ModifierBase
	no_look.look_layer = ManagerScript.LOOK_NONE
	var elements: Array[ElementBase] = [FIRE, FROST, STORM, FIRE]
	var modifiers: Array[ModifierBase] = [no_look, BIGGER, PIERCE, HOMING]
	var look: int = StaffCompiler._look_of(elements, modifiers)
	var want: int = ManagerScript.pack_look(PackedInt32Array([FIRE.look_layer, FROST.look_layer, STORM.look_layer, BIGGER.look_layer, PIERCE.look_layer, HOMING.look_layer]))
	check_equal(look, want, "three infusions and three modifiers all show; a card with no look adds none, and fire twice shows once")
	var only_modifiers: int = StaffCompiler._look_of([] as Array[ElementBase], [HOMING] as Array[ModifierBase])
	check_equal(only_modifiers, ManagerScript.pack_look(PackedInt32Array([HOMING.look_layer])), "a plain shot shows its modifier's look")
	check_equal(StaffCompiler._look_of([] as Array[ElementBase], [no_look] as Array[ModifierBase]), 0, "no card with a look, no layers")


## Spawn `count` bolts for the actor `player`, each with the look of `kinds`.
func _volley(count: int, player: int, kinds: PackedInt32Array) -> void:
	var look: int = ManagerScript.pack_look(kinds)
	for i in count:
		var slot: int = mgr.spawn(player, Vector2(20.0 + i % 50 * 10.0, 40.0 + i / 50 * 6.0), Vector2(1.0, 0.0), 1.0)
		mgr.set_look(slot, look)


func _shader_share(node: MultiMeshInstance2D, name: StringName) -> float:
	return (node.material as ShaderMaterial).get_shader_parameter(name) as float


func test_a_shot_asks_the_pool_for_four_plus_two_per_emitting_kind() -> void:
	check_equal(ManagerScript.particles_of(0), 0, "a plain shot asks for none")
	check_equal(ManagerScript.particles_of(ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_WEAVE]))), 0, "a weave only changes the body")
	check_equal(ManagerScript.particles_of(ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_EMBERS]))), 6, "one kind: six")
	check_equal(ManagerScript.particles_of(ManagerScript.pack_look(PackedInt32Array([1, 2, 3]))), 10, "three kinds: ten")
	check_equal(ManagerScript.particles_of(ManagerScript.pack_look(all_kinds())), ManagerScript.PARTICLES_PER_SHOT_MAX, "never more than twelve")


func test_the_shader_holds_the_same_particle_rule_as_the_manager() -> void:
	for path: String in ["res://core/projectiles/shot_still.gdshader", "res://content/spells/carriers/rune/rune.gdshader", "res://content/spells/carriers/wall/stone.gdshader", "res://content/spells/carriers/pool/pool.gdshader"]:
		var shader: Shader = load(path)
		check(ShaderSource.of(shader).contains("min(4.0 + 2.0 * emit_count(), float(MAX_PARTICLES))"), "%s asks 4 + 2 per kind" % path.get_file())
	var palette: ShaderInclude = load("res://core/projectiles/shot_palette.gdshaderinc")
	check(palette.code.contains("const int MAX_PARTICLES = %d;" % ManagerScript.PARTICLES_PER_SHOT_MAX), "with the same cap")
	check_equal(ManagerScript.EMITTING_MASK & (1 << (ManagerScript.LOOK_WEAVE - 1)), 0, "the weave does not emit")


func test_under_the_cap_nothing_thins() -> void:
	mgr.tailless_particle_cap = 1000
	_volley(20, 0, PackedInt32Array([ManagerScript.LOOK_EMBERS]))
	mgr.update_draw(1.0)
	check_equal(mgr.particle_demand, 20 * 6, "twenty shots ask for 120")
	check_equal(mgr.particle_share, 1.0, "all particles")
	check_equal(_shader_share(mgr._draw_node, &"particle_share"), 1.0, "the shader is told")


func test_at_the_cap_every_shot_thins_alike() -> void:
	mgr.tailless_particle_cap = 100
	_volley(20, 0, PackedInt32Array([ManagerScript.LOOK_EMBERS]))
	mgr.update_draw(1.0)
	check(is_equal_approx(mgr.particle_share, 100.0 / 120.0), "the particles thin, every shot alike")
	check(is_equal_approx(_shader_share(mgr._still_node, &"particle_share"), mgr.particle_share), "for every batch")


## Lightning's shots are drawn with the others of their ramp and body (they had batches of their
## own while their trails drew a jagged line; since tails are motes every shot draws one mesh).
func test_lightning_shots_are_drawn_with_the_others() -> void:
	var plain: int = mgr.spawn(0, Vector2(100.0, 100.0), Vector2(200.0, 0.0), 2.0)
	var lightning: int = mgr.spawn(1, Vector2(100.0, 150.0), Vector2(200.0, 0.0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 77)
	mgr.set_look(lightning, ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_SPARKS, ManagerScript.LOOK_EMBERS])))
	var enemy: int = mgr.spawn(-1, Vector2(100.0, 200.0), Vector2(200.0, 0.0), 2.0)
	mgr.set_look(enemy, ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_SPARKS])))
	check(plain >= 0 and lightning >= 0 and enemy >= 0, "three shots")
	for i in 3:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	var counts: Array[int] = []
	for batch in mgr.batch_count():
		counts.append(mgr._nodes[batch].multimesh.visible_instance_count)
	check_equal(counts[ManagerScript.BATCH_BOLT], 2, "the plain and lightning's bolts in the bolts' batch")
	check_equal(counts[ManagerScript.BATCH_ENEMY], 1, "an enemy's lightning in the enemy batch")
	check_equal(mgr.drawn, 3, "three shots drawn")
	check_equal(mgr.drawn_enemy, 1, "one of them an enemy's")


func test_four_players_share_one_pool() -> void:
	mgr.tailless_particle_cap = 240
	for player in 4:
		_volley(10, player, PackedInt32Array([ManagerScript.LOOK_EMBERS, ManagerScript.LOOK_SPARKS]))
	mgr.update_draw(1.0)
	check_equal(mgr.particle_demand, 40 * 8, "all four players' shots ask the same pool")
	check(is_equal_approx(mgr.particle_share, 240.0 / 320.0), "so everyone thins by the same share")


func test_the_pool_asks_no_particles_for_plain_shots() -> void:
	mgr.tailless_particle_cap = 10
	mgr.spawn(-1, Vector2(50.0, 50.0), Vector2(1.0, 0.0), 1.0)
	mgr.spawn(0, Vector2(80.0, 50.0), Vector2(1.0, 0.0), 1.0)
	mgr.update_draw(1.0)
	check_equal(mgr.particle_demand, 0, "no particles asked")
	check_equal(mgr.particle_share, 1.0, "so nothing thins")


func test_a_crowd_of_looked_shots_stays_inside_the_cap() -> void:
	# 500 shots with five kinds each ask for 6,000 particles.
	_volley(500, 1, PackedInt32Array([1, 2, 3, 5, 7]))
	mgr.update_draw(1.0)
	check_equal(mgr.drawn, 500, "every shot is still drawn")
	check_equal(mgr.particle_demand, 500 * 12, "they ask for 6,000")
	var shown: float = float(mgr.particle_demand) * mgr.particle_share
	check(shown <= float(mgr.tailless_particle_cap) + 0.5, "what is given off is no more than the pool")


## Regression (performance pass, 2026-10-28): what a shot is drawn as is worked out once and kept
## with the slot; a new look, a radius that grew, or a new shot in the same slot redo it.
func test_a_kept_look_follows_set_look_growth_and_a_new_shot_in_the_slot() -> void:
	var slot: int = mgr.spawn(0, Vector2(50.0, 40.0), Vector2(100.0, 0.0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 7)
	mgr.set_look(slot, ManagerScript.pack_look(PackedInt32Array([1])))
	mgr.update_draw(1.0)
	check_equal(look_at(mgr._draw_node, 0)[2], ManagerScript.pack_look(PackedInt32Array([1])), "the first look")
	mgr.set_look(slot, ManagerScript.pack_look(PackedInt32Array([2, 3])))
	mgr.update_draw(1.0)
	check_equal(look_at(mgr._draw_node, 0)[2], ManagerScript.pack_look(PackedInt32Array([2, 3])), "a new look is drawn at once")
	mgr.set_growth(slot, 8.0)
	for i in 30:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check(look_at(mgr._draw_node, 0)[1] > 1, "a shot that grew is drawn bigger")
	check_equal(mgr.remove_by_tag(7), 1, "the shot ends")
	var again: int = mgr.spawn(ActorsScript.SEATS + 6, Vector2(50.0, 40.0), Vector2(100.0, 0.0), 2.0)
	check_equal(again, slot, "a new shot of another ramp takes the slot")
	mgr.update_draw(1.0)
	check_equal(mgr._draw_node.multimesh.visible_instance_count, 0, "no live hat-ramp shot is left")
	check((look_at(mgr._enemy_node, 0)[2] & ManagerScript.LOOK_ENEMY_RAMP) != 0, "it is drawn in the enemy ramp, not the old shot's")


## A shot's particles are motes (spell spectacle P1d; since S3 the only way they are drawn): no head
## mesh has particle slots, and while something takes them (`spark_motes`) the particles come out
## as births; while nothing does, none are rolled.
func test_shot_particles_are_births() -> void:
	_lasting(20, 0, PackedInt32Array([ManagerScript.LOOK_EMBERS]))
	mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	check_equal(mgr.spark_birth_count, 0, "nothing takes them: no births")
	mgr.shot_view.spark_motes = true
	var births: int = 0
	for n in 30:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		births += mgr.spark_birth_count
	# 20 shots x 30 moments at embers' rate (0.45): 270 expected.
	check(births > 180 and births < 360, "about one in rate x moments x shots: %d" % births)
	var b: PackedFloat32Array = mgr.spark_births
	var stride: int = ManagerScript.SPARK_BIRTH_STRIDE
	var found: bool = false
	for n in mgr.spark_birth_count:
		found = true
		check_equal(int(b[n * stride + ManagerScript.SPARK_KIND]), ManagerScript.LOOK_EMBERS, "of the shot's kind")
		check_equal(int(b[n * stride + ManagerScript.SPARK_RAMP]), mgr._ramp_of(0), "in its caster's ramp")
		check_equal(int(b[n * stride + ManagerScript.SPARK_LOOK]), ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_EMBERS])), "with its look")
		check(Vector2(b[n * stride + ManagerScript.SPARK_BACK_X], b[n * stride + ManagerScript.SPARK_BACK_Y]).is_equal_approx(Vector2.LEFT), "given off back along the shot")
		check(b[n * stride + ManagerScript.SPARK_X] >= 20.0 and b[n * stride + ManagerScript.SPARK_Y] >= 40.0, "where a shot is")
	check(found, "the last frame had births")


## A plain shot gives off the shader's twinkle (kind 0), as does a shot whose only kind is the weave
## (it gives off nothing of its own), and the pool's share thins the births as it thins the shader's
## particles.
func test_births_follow_the_kinds_rates_and_the_share() -> void:
	mgr.shot_view.spark_motes = true
	# The cards' births alone: no tails laid (they are counted in test_tail_births.gd).
	mgr.tail_births_cap = 0
	_lasting(20, 0, PackedInt32Array())
	_lasting(20, 1, PackedInt32Array([ManagerScript.LOOK_WEAVE]))
	var kinds: Dictionary = {}
	var births: int = 0
	for n in 60:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		births += mgr.spark_birth_count
		for i in mgr.spark_birth_count:
			kinds[int(mgr.spark_births[i * ManagerScript.SPARK_BIRTH_STRIDE + 4])] = true
	check_equal(kinds.keys(), [0], "only twinkles")
	# 40 x 60 x 0.18 = 432.
	check(births > 340 and births < 520, "at the twinkle's rate: %d" % births)
	mgr.tailless_particle_cap = 30
	_lasting(20, 2, PackedInt32Array([ManagerScript.LOOK_DRIFT]))
	births = 0
	for n in 60:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		births += mgr.spark_birth_count
	check(mgr.particle_share < 0.3, "the pool is over its cap: %.2f" % mgr.particle_share)
	# (432 + 20 x 60 x 0.4) x 0.25 = 228 at a share of 0.25 (912 unthinned).
	check(births < 340, "thinned by the share: %d" % births)


## The rates are the manager's alone since S3 (the old trail shader's TIP table is gone): one a look
## kind, the weave none.
func test_spark_rates_are_the_managers() -> void:
	var code: String = ShaderSource.of(load("res://core/projectiles/shot_head.gdshader") as Shader)
	check(not code.contains("TIP[ROWS]"), "the shader has no rates of its own")
	check_equal(ManagerScript.SPARK_RATES.size(), ManagerScript.LOOK_COUNT, "a rate a look kind")
	check_equal(ManagerScript.SPARK_RATES[ManagerScript.LOOK_WEAVE], 0.0, "the weave gives off nothing")


## `count` shots of `player` with the look kinds `kinds` that last (10 s).
func _lasting(count: int, player: int, kinds: PackedInt32Array) -> void:
	var look: int = ManagerScript.pack_look(kinds)
	for i in count:
		var slot: int = mgr.spawn(player, Vector2(20.0 + i % 50 * 10.0, 40.0 + i / 50 * 6.0), Vector2(1.0, 0.0), 10.0)
		mgr.set_look(slot, look)


## A shot is drawn as its core and the core's light, told the way it flies in its instance (no
## path: its tail is motes since 2026-11-05), and its births thin by the pool (the "Particles without tails"
## slider's).
func test_a_shot_is_drawn_as_its_core_told_its_way() -> void:
	mgr.shot_view.spark_motes = true
	mgr.spawn(0, Vector2(100.0, 100.0), Vector2(120.0, 0.0), 5.0)
	var embers: int = mgr.spawn(2, Vector2(100.0, 150.0), Vector2(0.0, -90.0), 5.0)
	mgr.set_look(embers, ManagerScript.pack_look(PackedInt32Array([ManagerScript.LOOK_EMBERS])))
	var births: int = 0
	for i in 30:
		mgr.step(1.0 / 60.0)
		mgr.update_draw(1.0)
		for n in mgr.spark_birth_count:
			births += 1 if mgr.spark_births[n * ManagerScript.SPARK_BIRTH_STRIDE + ManagerScript.SPARK_KIND] == ManagerScript.LOOK_EMBERS else 0
	check(births > 0, "its embers are given off as births: %d" % births)
	check(mgr._draw_node.multimesh.mesh == ManagerScript.head_mesh(), "the core and its light")
	var buffer: PackedFloat32Array = mgr._draw_node.multimesh.buffer
	var found: bool = false
	for i in mgr._draw_node.multimesh.visible_instance_count:
		var at: int = i * ManagerScript.DRAW_STRIDE
		check_equal(buffer[at], 4.0, "its hit radius")
		if is_equal_approx(buffer[at + 7], 100.0):
			found = true
			check(buffer[at + 1] > 1.0 and is_zero_approx(buffer[at + 4]), "it flies right: its way, %s" % [Vector2(buffer[at + 1], buffer[at + 4])])
	check(found, "the first shot is drawn")
	mgr.tailless_particle_cap = 10000
	mgr.update_draw(1.0)
	check_equal(mgr.particle_share, 1.0, "the births thin only past the pool")
	mgr.tailless_particle_cap = 3
	mgr.update_draw(1.0)
	check(is_equal_approx(mgr.particle_share, 0.5), "and then by it: %.2f" % mgr.particle_share)
	mgr.events.tailless_motes_changed.emit(6)
	check_equal(mgr.tailless_particle_cap, 6, "the Particles without tails slider's event sets the pool")
	mgr.update_draw(1.0)
	check_equal(mgr.particle_share, 1.0, "and the births thin by it")


## Regression (the review of the widened look): a beam's and a swing's look comes as an int, and
## four shaders split it in bytes of 8 after the channels became 10 bits, so every kind past 8 read
## wrong. Every shader splits it with `look_channels`, the include's one place.
func test_a_looks_int_is_split_by_its_channels_everywhere() -> void:
	var palette: ShaderInclude = load("res://core/projectiles/shot_palette.gdshaderinc")
	check(palette.code.contains("vec3 look_channels(int look)"), "the include splits a look int")
	# The swing trails are a batch (gameplay/feel/swing_trails.gd): their look is their row's colour,
	# split by the channels as every batch's is (`look_from_color`).
	for path: String in ["res://core/projectiles/shot_swing.gdshaderinc", "res://content/spells/carriers/katana/katana.gdshader", "res://content/spells/carriers/scythe/scythe.gdshader"]:
		var code: String = FileAccess.get_file_as_string(path)
		check(code.contains("look_from_color(COLOR"), "%s splits its look by the channels" % path)
		check(not code.contains("_look & 255)"), "%s keeps no byte split" % path)
	# The beams' looks come in their rows (a float texel holds a whole number to 2^24 only, a look 30
	# bits): BeamUnion splits each by the channels, and the union reads the three as `look_of`'s bits.
	var look: int = ManagerScript.pack_look(PackedInt32Array([1, 11, 21, ManagerScript.LOOK_SLICK])) | ManagerScript.LOOK_ENEMY_RAMP
	var channels: Vector3 = BeamUnion.look_channels(look)
	var m: float = float(ManagerScript.LOOK_CHANNEL_MAX)
	check_equal(ManagerScript.look_of_channels(channels.x / m, channels.y / m, channels.z / m), look, "a beam's look comes back whole from its channels")
	check(FileAccess.get_file_as_string("res://core/projectiles/shot_beam_union.gdshaderinc").contains("look_of(core_row.rgb, core_row.a < -0.5 ? ENEMY_PLAYER : min(core_row.a, 3.0), 1.0, look_row.xyz"), "and the beams' union takes them as its look's bits")


## Regression (the same review): a birth's look float lost the low bits of a look with a flag (a
## float is whole only to 2^24, the flags sit at 28 and 29); its flags ride in its ramp float.
func test_a_births_flags_and_layers_come_back_whole() -> void:
	for ramp: int in [-1, 0, 3, 4, 7]:
		for flags: int in [0, ManagerScript.LOOK_ENEMY_RAMP, ManagerScript.LOOK_ENEMY_RAMP << 1, ManagerScript.LOOK_ENEMY_RAMP | (ManagerScript.LOOK_ENEMY_RAMP << 1)]:
			var look: int = ManagerScript.pack_look(PackedInt32Array([1, 9, 17, ManagerScript.LOOK_SLICK])) | flags
			var births := PackedFloat32Array([ManagerScript.birth_ramp(ramp, look), ManagerScript.birth_look(look)])
			check_equal(ManagerScript.birth_ramp_of(births[0]), ramp, "the ramp %d with flags %d" % [ramp, flags])
			check_equal(ManagerScript.birth_look_of(births[0], births[1]), look, "and the whole look")


## ART2: a shot's core is drawn at the art's detail (docs/STYLE.md, "The picture and the art's
## detail"): in art pixels, ART_DETAIL a world unit (ArtDetail's), moving by them, its box holding
## its rays; pierce's line is drawn for a speck too and over the dark edge; the bolt reshapes it
## with its own measure and rays.
func test_a_shot_core_is_drawn_at_the_arts_detail() -> void:
	var include: String = FileAccess.get_file_as_string("res://core/projectiles/shot_head.gdshaderinc")
	check(not include.contains("const float HEAD_DETAIL"), "it reads the one ART_DETAIL (shot_palette), tied to ArtDetail.DETAIL there")
	check(include.contains("vec2 px = floor(at * ART_DETAIL);") and include.contains("vec2 A = floor(P * ART_DETAIL);"), "its middle and its pixels are art pixels")
	check(include.contains("float half_size = (max(reach, r + EDGE_WIDE) + 1.0) / ART_DETAIL;"), "its box holds its rays and its edge, in world units")
	var fragments: String = include.get_slice("// ---- Fragments ----", 1)
	var line: int = fragments.find("on_line(A + 0.5")
	var edge: int = fragments.find("c3.rgb * EDGE_DEEP")
	check(line > 0 and edge > line, "pierce's line is drawn before (over) the dark edge")
	check(fragments.find("} else if (v1.x < 1.0e6") > 0 and not fragments.contains("!speck && v1.x"), "and for a speck too")
	var bolt: String = FileAccess.get_file_as_string("res://content/spells/carriers/bolt/bolt.gdshader")
	check(bolt.contains("#define HEAD_BODY") and bolt.contains("#define HEAD_RAY") and bolt.find("#define HEAD_RAY_EDGE") > 0 and bolt.find("#define HEAD_RAY_EDGE") < bolt.find("#include"), "the bolt reshapes the core before it includes the head")


## The owner, 2026-12-29: "Thin dark edge everywhere". Every core has it, a speck's and the swap's sparks too, whatever
## it flies over; and a player's gem keeps it as it opens into a sun.
func test_every_core_has_a_thin_dark_edge() -> void:
	var include: String = FileAccess.get_file_as_string("res://core/projectiles/shot_head.gdshaderinc")
	var fragments: String = include.get_slice("// ---- Fragments ----", 1)
	check(fragments.contains("} else if (speck ? q.x >= -1.0 && q.y >= -1.0 && q.x <= 2.0 && q.y <= 2.0 : d <= v0.z + EDGE_WIDE || HEAD_RAY_EDGE(a, v0.w)) {"), "round a speck, a body and its rays")
	check(FileAccess.get_file_as_string("res://content/spells/carriers/swap/swap.gdshader").contains("vec4(c3.rgb * EDGE_DEEP, 1.0)"), "the swap's sparks have it")
	var gem: String = FileAccess.get_file_as_string("res://core/projectiles/shot_big.gdshaderinc").get_slice("vec4 big_gem(", 1)
	check(gem.contains("d <= r + EDGE_WIDE || HEAD_RAY_EDGE(") and gem.contains("dark.rgb * EDGE_DEEP"), "a sun opens from the same gem")


## ART2: the other shot shaders work their shapes out at the middle of each art pixel (`art_centre`,
## ART_DETAIL a world pixel, ArtDetail's), so a curve steps by the finer pixel at the same world size.
func test_the_shot_shaders_sample_art_pixels() -> void:
	var palette: String = FileAccess.get_file_as_string("res://core/projectiles/shot_palette.gdshaderinc")
	var detail: String = FileAccess.get_file_as_string("res://core/display/art_detail.gdshaderinc")
	check(palette.contains("#include \"res://core/display/art_detail.gdshaderinc\""), "the palette takes the shared art detail (ART3)")
	check(detail.contains("const float ART_DETAIL = %d.0;" % ArtDetail.DETAIL), "ART_DETAIL is ArtDetail.DETAIL")
	for path: String in ["shot_blast.gdshader", "shot_arc.gdshader", "shot_still.gdshader", "shot_beam.gdshaderinc", "shot_swing.gdshaderinc", "shot_portal.gdshaderinc"]:
		var code: String = FileAccess.get_file_as_string("res://core/projectiles/" + path)
		check(code.contains("art_centre("), "%s samples art pixels" % path)


## ART2: the carriers' own look shaders (beam, swing, swap) sample art pixels too.
func test_the_carriers_look_shaders_sample_art_pixels() -> void:
	for id: String in ["beam", "katana", "swap"]:
		var code: String = FileAccess.get_file_as_string("res://content/spells/carriers/%s/%s.gdshader" % [id, id])
		check(code.contains("art_centre("), "the %s card's look samples art pixels" % id)
	var beam: String = FileAccess.get_file_as_string("res://content/spells/carriers/beam/beam.gdshader")
	check(beam.contains("float band = floor(-u.e / size);"), "the beam's bands keep their world widths on the art grid (counted in from the merged shape's edge, scaled across by a grown beam's size)")


## A leaf (LOOK_LEAF) is an orb with one flag more, which the shader knows by the same place; a birth's float holds it whole.
func test_a_leafs_flag_is_the_shaders() -> void:
	var code: String = FileAccess.get_file_as_string("res://core/projectiles/shot_palette.gdshaderinc")
	check(code.contains("const float LEAF = CLOD + 1.0;"), "the kind past the clod's")
	check_equal(ManagerScript.LOOK_LEAF, ManagerScript.LOOK_ORB | ManagerScript.LOOK_CLOD << 1, "here too")
	var c: Color = ManagerScript.look_color(4, 1, ManagerScript.LOOK_LEAF)
	check_equal(ManagerScript.look_of_channels(c.g, c.b, c.a) & ~ManagerScript.LOOK_ENEMY_RAMP, ManagerScript.LOOK_LEAF, "the instance colour carries it")
	check_equal(int(PackedFloat32Array([float(ManagerScript.LOOK_LEAF)])[0]), ManagerScript.LOOK_LEAF, "a float holds it")
	check(not ManagerScript.is_clod(ManagerScript.LOOK_LEAF), "no clod")
	for fish: int in [ManagerScript.LOOK_FISH, ManagerScript.LOOK_FISH_CORAL]:
		c = ManagerScript.look_color(4, 1, fish)
		check_equal(ManagerScript.look_of_channels(c.g, c.b, c.a) & ~ManagerScript.LOOK_ENEMY_RAMP, fish, "the instance colour carries a fish")
		check(int(PackedFloat32Array([float(fish)])[0]) == fish and fish < ManagerScript.LOOK_END, "a float holds it, and a shot may have it")
	check_equal(ManagerScript.particles_of(ManagerScript.LOOK_LEAF), ManagerScript.particles_of(ManagerScript.LOOK_ORB), "it gives off what an orb does")


## A clod (LOOK_CLOD) is a look a shot keeps, and a float holds it whole with every layer: the native tails write a
## shot's look as it is (review finding: at bit 27 its low layers were rounded away there).
func test_a_clods_flag_rides_with_every_layer() -> void:
	var look: int = (1 << ManagerScript.LOOK_COUNT) - 1
	var c: Color = ManagerScript.look_color(0, 1, look)
	check_equal(ManagerScript.look_of_channels(c.g, c.b, c.a), look, "the instance colour carries it")
	check_equal(int(PackedFloat32Array([float(look)])[0]), look, "a float holds it")
	check_equal(int(ManagerScript.birth_look(look)), look, "and a birth's look is a shot's own")
	check_equal(ManagerScript.LOOK_CLOD, 1 << (ManagerScript.LOOK_COUNT - 1), "the kind past the last, as the shader's CLOD is")
