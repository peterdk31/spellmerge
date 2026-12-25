extends "res://tests/support/suite.gd"
## What the frame and the steps no longer share in the projectile manager (perf plan T4-11g,
## docs/milestones/perf-t4-11.md): with the tick on a thread of its own a frame is drawn while the
## steps run, so a step may write nothing the drawing draws by, and the frame nothing a step reads.
##
## - A card body numbered in a tick's steps (a launch of a card the start did not know) is only
##   numbered there. The drawing's arrays' room for its batches, its looks, its shader's warm-up
##   and its nodes are made at the tick's close (`ProjectileManager.hand_views`), and are then what
##   numbering it outside the steps makes at once.
## - The rows the steps told the drawing (`ShotDrawLog`) are taken past the log's most at the
##   close, never in a tick's step, and the tails laid are the ones the old way laid (the step's
##   own take, which a step by hand still does).
## - A frame drawn from a detached view reads nothing of the manager's card bodies.
## - A card's look (`Spells.look_of`) is read before play, and a frame that asks writes nothing a
##   step reads.
## - The native module's pool of threads is made as the first manager takes its kernel.
##
## The steps' flag is set by hand (`TreeLater.holding`, as the Tick's `steps` sets it), so each test
## says exactly where the steps begin and the close comes.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")
const NativePoolScript := preload("res://core/projectiles/native_pool.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DT: float = 1.0 / 60.0
const SPEED: float = 1100.0
const ORIGIN: Vector2 = Vector2(20.0, 100.0)
## The drawing's arrays a new body's batches need room in.
const FITTED: Array[StringName] = [&"_rooms", &"_batch_counts", &"_draw_out", &"_buffers", &"_mirrors"]
## The drawing's state the steps' rows are laid into, and what a frame makes of it.
const TAILS: Array[StringName] = [&"_tail_from", &"_tail_carry", &"_tail_n", &"_drawn_seq", &"_end_births", &"spark_births"]


func after_each() -> void:
	TreeLater.holding = false


func _manager(native: bool = false) -> ManagerScript:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.native = native
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(-100.0, -100.0, 1200.0, 600.0))
	mgr.set_cap(600)
	root.add_child(mgr)
	mgr.shot_view.spark_motes = true
	return mgr


func _shader(note: String) -> Shader:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\n// %s\n" % note
	return shader


func _sizes(mgr: ManagerScript) -> Array[int]:
	var sizes: Array[int] = []
	for name: StringName in FITTED:
		sizes.append(mgr.get(name).size())
	return sizes


## The batch nodes as the tree has them: each child's z and shader, in the order drawn.
func _nodes_of(mgr: ManagerScript) -> Array:
	var found: Array = []
	for child: Node in mgr.get_children():
		var node := child as MultiMeshInstance2D
		if node != null:
			found.append([node.z_index, (node.material as ShaderMaterial).shader])
	return found


func test_a_body_numbered_in_the_steps_is_only_numbered_there() -> void:
	var mgr: ManagerScript = _manager()
	var shader: Shader = _shader("a still body numbered in a step")
	var sizes: Array[int] = _sizes(mgr)
	var nodes: int = mgr.get_child_count()
	var grown: Array[int] = []
	mgr.batches_grown.connect(func(count: int) -> void: grown.append(count))
	TreeLater.holding = true
	var body: int = mgr.register_body(shader, ManagerScript.MESH_QUAD)
	mgr.set_body_shape(body, Vector2(3.0, 2.0), Vector2(0.25, 0.5))
	mgr.set_body_ground(body, true, true)
	check_equal(body, 1, "numbered at once: a shot's body means it from its first step")
	check_equal(mgr.body_of(shader, ManagerScript.MESH_QUAD), 1, "and found again")
	check_equal(mgr.batch_count(), ManagerScript.BATCH_BODY_FIRST + 2, "its pair of batches counted")
	check_equal(_sizes(mgr), sizes, "the drawing's arrays as they were: a step resizes none")
	check_equal(mgr.get_child_count(), nodes, "no node made in the steps")
	check(mgr._body_shapes.is_empty() and mgr._body_ground.is_empty() and mgr._merges.is_empty(), "its looks kept, not yet the drawing's")
	check(mgr._restyle_bodies.is_empty(), "no body to restyle yet")
	check(not ShaderWarmupScript._wanted.has(shader), "its shader not yet handed to the warm-up")
	check(grown.is_empty(), "no signal of the manager's sent in the steps")
	check_equal(mgr._body_asks.size(), 2, "the two looks asked, kept in order")
	# The close: the main thread's, with the tick parked.
	mgr.hand_views()
	TreeLater.holding = false
	for size: int in _sizes(mgr).slice(0, 2) + _sizes(mgr).slice(3):
		check_equal(size, ManagerScript.BATCH_BODY_FIRST + 2, "room for its batches at the close")
	check_equal(mgr._draw_out.size(), ManagerScript.DRAW_OUT_FIRST + ManagerScript.BATCH_BODY_FIRST + 2, "and in the drawing's counts")
	check_equal(mgr.get_child_count(), nodes + 2, "its pair of nodes made")
	check(mgr.body_on_floor(body) and mgr.body_merges(body), "its ground put in place")
	check_equal(mgr._body_shapes[body], [Vector2(3.0, 2.0), Vector2(0.25, 0.5)], "and its shape")
	check(mgr._body_asks.is_empty(), "the asks forgotten")
	check(ShaderWarmupScript._wanted.has(shader), "its shader handed to the warm-up")
	check_equal(grown, [ManagerScript.BATCH_BODY_FIRST + 2] as Array[int], "the batches' growth told once")
	check(not mgr._batch_nodes_due, "nothing left due")
	var floor_node := mgr._nodes[ManagerScript.body_batch(body, false)] as MultiMeshInstance2D
	check_equal(floor_node.z_index, ManagerScript.FLOOR_DRAW_Z, "the node drawn on the floor, as asked")
	check_equal((floor_node.material as ShaderMaterial).get_shader_parameter(&"look_shape"), Vector2(3.0, 2.0), "and shaped")


func test_the_close_makes_what_numbering_outside_the_steps_makes() -> void:
	# Two managers numbered alike: one outside the steps (at once, as Spells' start does), one in
	# them with a close after. Bodies of both meshes, shaped and laid, one asked twice.
	var mgrs: Array[ManagerScript] = [_manager(), _manager()]
	var shaders: Array[Shader] = [_shader("one"), _shader("two"), _shader("three")]
	for at in mgrs.size():
		var mgr: ManagerScript = mgrs[at]
		TreeLater.holding = at == 1
		var still: int = mgr.register_body(shaders[0], ManagerScript.MESH_QUAD)
		mgr.set_body_shape(still, Vector2(2.0, 2.0), Vector2(0.1, 0.2))
		mgr.set_body_ground(still, true, true)
		var head: int = mgr.register_body(shaders[1], ManagerScript.MESH_HEAD)
		var merged: int = mgr.register_body(shaders[2], ManagerScript.MESH_QUAD)
		mgr.set_body_ground(merged, false, true)
		mgr.set_body_ground(merged, false, false)
		check_equal([still, head, merged], [1, 2, 3], "numbered in the order asked")
		check_equal(mgr.register_body(shaders[1], ManagerScript.MESH_HEAD), head, "the same pair is the same body")
		if at == 1:
			mgr.hand_views()
		TreeLater.holding = false
	check_equal(_sizes(mgrs[1]), _sizes(mgrs[0]), "the drawing's arrays alike")
	check_equal(mgrs[1]._body_shapes, mgrs[0]._body_shapes, "the shapes alike")
	check_equal(mgrs[1]._body_ground, mgrs[0]._body_ground, "the ground alike")
	check_equal(mgrs[1]._merges.keys(), mgrs[0]._merges.keys(), "the merging bodies alike")
	check_equal(_nodes_of(mgrs[1]), _nodes_of(mgrs[0]), "the batch nodes alike: z, shader and the order drawn")
	check_equal(mgrs[1]._nodes.size(), mgrs[0]._nodes.size(), "as many nodes by batch")


func test_a_frame_from_a_detached_view_reads_no_body_of_the_managers() -> void:
	var mgr: ManagerScript = _manager()
	mgr.spawn(0, ORIGIN, Vector2(SPEED, 0.0), 1.0, 1.5)
	mgr.step(DT)
	mgr.detach_shot_view()
	var nodes: int = mgr.get_child_count()
	var sizes: Array[int] = _sizes(mgr)
	TreeLater.holding = true
	mgr.register_body(_shader("numbered beside a frame"), ManagerScript.MESH_QUAD)
	# A frame drawn while the steps are open: the view's own count of the batches, no catch-up.
	mgr.update_draw(0.5)
	check_equal(mgr.get_child_count(), nodes, "the frame made no node for a body the steps numbered")
	check_equal(_sizes(mgr), sizes, "and resized nothing")
	check_equal(mgr.shot_view.batch_count(), ManagerScript.BATCH_BODY_FIRST, "it drew the batches its copy knew")
	mgr.hand_views()
	mgr.shot_view.copy_from(mgr)
	TreeLater.holding = false
	check_equal(mgr.get_child_count(), nodes + 2, "the close made them")
	check_equal(mgr.shot_view.batch_count(), ManagerScript.BATCH_BODY_FIRST + 2, "and the next copy counts them")
	mgr.update_draw(0.5)
	check_equal(mgr.drawn, 1, "the shot is drawn on")


func test_an_attached_frame_catches_up_where_no_close_came() -> void:
	# A step by hand under the steps' flag, with no close: the drawing shares the manager's arrays,
	# so it must have room for the batches the manager counts.
	var mgr: ManagerScript = _manager()
	var nodes: int = mgr.get_child_count()
	TreeLater.holding = true
	var body: int = mgr.register_body(_shader("no close"), ManagerScript.MESH_HEAD)
	var slot: int = mgr.spawn(0, ORIGIN, Vector2(SPEED, 0.0), 1.0, 1.5)
	mgr._set_body(slot, body)
	mgr.step(DT)
	mgr.update_draw(0.5)
	TreeLater.holding = false
	check_equal(mgr.get_child_count(), nodes + 2, "its nodes made at the drawing's start")
	check_equal(mgr.drawn, 1, "and its shot drawn")
	check_equal(mgr._draw_out[ManagerScript.DRAW_OUT_FIRST + ManagerScript.body_batch(body, false)], 1, "in its body's batch")


## A frame with a shot in it, first: the tails are laid as motes from then on (`tail_births_on`,
## which the frame's drawing sets), so an ended shot's row lays its last stretch.
func _tails_on(mgr: ManagerScript) -> void:
	mgr.spawn(0, ORIGIN + Vector2(0.0, 300.0), Vector2(1.0, 0.0), 60.0, 1.5)
	mgr.step(DT)
	mgr.update_draw(0.5)
	check(mgr.tail_births_on, "tails as motes")


## A storm with no frame: `ticks` ticks of a hundred short shots each, which end in flight (their
## tails' last stretches are laid as the rows are taken). `in_tick`: under the steps' flag with a
## close after each (the game's way); else stepped by hand (the step's own take past the most).
func _storm(mgr: ManagerScript, ticks: int, in_tick: bool) -> void:
	for n in ticks:
		for i in 100:
			mgr.spawn(0, ORIGIN + Vector2(0.0, float(i)), Vector2(SPEED, 0.0), DT * 1.5, 1.5, ManagerScript.LAYER_ENEMY, 0, n + 1)
		TreeLater.holding = in_tick
		mgr.step(DT)
		if in_tick:
			mgr.hand_views()
		TreeLater.holding = false


func test_the_rows_are_taken_at_the_close_never_in_a_ticks_step() -> void:
	var mgr: ManagerScript = _manager()
	_tails_on(mgr)
	for i in 100:
		mgr.spawn(0, ORIGIN + Vector2(0.0, float(i)), Vector2(SPEED, 0.0), DT * 1.5, 1.5)
	# Past the most, in a tick's steps: the step leaves the rows and the drawing's state alone.
	var most: int = ShotDrawLog.MOST_HELD
	TreeLater.holding = true
	var steps: int = 0
	while mgr.draw_log.rows < most + 300 and steps < 400:
		for i in 100:
			mgr.spawn(0, ORIGIN + Vector2(0.0, float(i)), Vector2(SPEED, 0.0), DT * 1.5, 1.5)
		mgr.step(DT)
		steps += 1
	check(mgr.draw_log.rows >= most + 300, "the rows wait past the most while the steps run (%d)" % mgr.draw_log.rows)
	check_equal(mgr._end_count, 0, "no tail's end laid by a step: the steps read none of the frame's tail numbers")
	var waited: int = mgr.draw_log.rows
	mgr.step(DT)
	check(mgr.draw_log.rows >= waited, "another step takes none")
	mgr.hand_views()
	TreeLater.holding = false
	check_equal(mgr.draw_log.rows, 0, "the close takes them")
	check(mgr._end_count > 0, "and lays the ended shots' last stretches")


func test_the_rows_never_pile_up_with_no_frame_in_ticks_or_by_hand() -> void:
	var ticked: ManagerScript = _manager()
	var by_hand: ManagerScript = _manager()
	var ticks: int = ShotDrawLog.MOST_HELD / 100 + 40
	_storm(ticked, ticks, true)
	_storm(by_hand, ticks, false)
	check(ticked.draw_log.rows < ShotDrawLog.MOST_HELD, "bounded by the close (%d rows)" % ticked.draw_log.rows)
	check(by_hand.draw_log.rows < ShotDrawLog.MOST_HELD + 400, "bounded by the step by hand (%d rows)" % by_hand.draw_log.rows)


func test_the_close_lays_the_tails_the_steps_own_take_laid() -> void:
	# Taken in order, the rows meet the drawing's state as before, whenever they are taken: after a
	# storm with no frame, a game closed tick by tick and one stepped by hand (the old take, at a
	# step's start) hold the same tails, and their next frame lays the same births.
	for native: bool in [false, true]:
		if native and not NativeScript.loaded():
			print("NOTE: the native module is not built; the native draw is not compared")
			continue
		var ticked: ManagerScript = _manager(native)
		var by_hand: ManagerScript = _manager(native)
		var ticks: int = ShotDrawLog.MOST_HELD / 200 + 25
		for mgr: ManagerScript in [ticked, by_hand]:
			_tails_on(mgr)
			_storm(mgr, ticks, mgr == ticked)
			check(mgr._end_count > 0, "ended shots' last stretches wait for the frame (%d)" % mgr._end_count)
			# The rows still waiting are the frame's to take.
			mgr.update_draw(0.5)
		check(ticked.spark_birth_count > 0, "tails were laid (%d births)" % ticked.spark_birth_count)
		check_equal(ticked.spark_birth_count, by_hand.spark_birth_count, "as many births (native %s)" % native)
		check_equal(ticked.tail_demand, by_hand.tail_demand, "the same tail asked for")
		for name: StringName in TAILS:
			check(ticked.get(name) == by_hand.get(name), "%s alike (native %s)" % [name, native])


func test_a_detached_views_rows_are_bounded_by_the_close() -> void:
	var mgr: ManagerScript = _manager()
	_tails_on(mgr)
	mgr.detach_shot_view()
	for n in ShotDrawLog.MOST_HELD / 100 + 40:
		for i in 100:
			mgr.spawn(0, ORIGIN + Vector2(0.0, float(i)), Vector2(SPEED, 0.0), DT * 1.5, 1.5)
		TreeLater.holding = true
		mgr.step(DT)
		# The close: the view's copy takes the steps' rows, then the bound.
		mgr.shot_view.copy_from(mgr)
		mgr.hand_views()
		TreeLater.holding = false
		check_equal(mgr.draw_log.rows, 0, "the manager's rows went with the copy")
	check(mgr.shot_view.draw_log.rows < ShotDrawLog.MOST_HELD, "the view's rows bounded with no frame (%d)" % mgr.shot_view.draw_log.rows)


func test_every_cards_look_is_read_before_play_and_asking_writes_nothing() -> void:
	var spells: SpellRuntime = root.get_node_or_null(^"/root/Spells") as SpellRuntime
	var registry: Node = root.get_node_or_null(^"/root/Registry")
	check(spells != null and registry != null, "the game's autoloads are ready")
	if spells == null or registry == null:
		return
	var cards: int = 0
	for card: Resource in registry.call(&"get_all", &"spells"):
		var carrier_card := card as CarrierCard
		if carrier_card == null:
			continue
		cards += 1
		check(spells._looks.has(carrier_card.id), "%s's look was read as the runtime started" % carrier_card.id)
		check(spells.look_of(carrier_card.id, int(spells._look_drawers.get(carrier_card.id, -1))) != null, "%s's look is handed out" % carrier_card.id)
	check(cards > 10, "the carrier cards were found (%d)" % cards)
	var held: int = spells._looks.size()
	check_equal(spells.look_of(&"no_such_card", Carrier.LOOK_BEAM), CardLook.PLAIN, "plain for an id that is no card")
	check_equal(spells.look_of(&"", Carrier.LOOK_BEAM), CardLook.PLAIN, "and for none")
	check_equal(spells._looks.size(), held, "asking wrote nothing")
	check(spells._late_looks.is_empty(), "and no card was left for the first asker to read: the start read them all")


func test_a_card_the_start_did_not_read_is_the_askers_own() -> void:
	# A runtime never made ready, its registry handed in after (a test's stand-in): its looks are
	# read as they are asked for, into the asker's own cache, never the one a launch reads.
	var registry := own(preload("res://core/registry/registry.gd").new()) as Node
	registry.call(&"scan")
	var spells := own(preload("res://core/spells/spells.gd").new()) as SpellRuntime
	spells.registry = registry
	check(spells._looks.is_empty(), "nothing read at the start")
	var look: CardLook = spells.look_of(&"beam", Carrier.LOOK_BEAM)
	check(look != CardLook.PLAIN and look.shader != null, "the beam card's look, read as asked")
	check(spells.look_of(&"beam", Carrier.LOOK_BEAM) == look, "read once")
	check_equal(spells.look_of(&"beam", Carrier.LOOK_SWING), CardLook.PLAIN, "plain to another area")
	check(spells._looks.is_empty(), "the simulation's looks not written by the asking")
	check_equal(spells._late_looks.size(), 1, "kept as the asker's own")
	spells.register_bodies()
	check(spells._looks.has(&"beam"), "read before play, it is the simulation's")
	check(spells.look_of(&"beam", Carrier.LOOK_BEAM).shader == look.shader, "and the same look")


func test_the_native_pool_is_made_as_the_first_manager_takes_its_kernel() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
		check(not NativePoolScript.pool_made, "no pool without the module")
		print("NOTE: the native module is not built; the pool is not checked")
		return
	# The Projectiles autoload was made before any test ran.
	check(NativePoolScript.pool_made, "made by the game's own manager, before play")
	check(NativePoolScript.run_wide_loop(), "the loop that makes it runs over its whole grid and changes nothing else")
	check(NativePoolScript.make(), "asking again is the same as once")
