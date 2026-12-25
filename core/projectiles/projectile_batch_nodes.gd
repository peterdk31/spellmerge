class_name ProjectileBatchNodes
extends Object
## The projectile manager's batch nodes (core/projectiles/projectile_manager.gd, "Drawing"): the
## MultiMeshInstance2D each batch draws by, made, ordered and styled here, in the view alone (perf
## plan change 4, T4-5: the tick's steps touch no node). The simulation's side numbers the card bodies
## and keeps their looks (`ProjectileBatches`: `register_body`, `set_body_ground`) and says the nodes
## are due (`ProjectileManager._batch_nodes_changed`); the nodes are brought up to date by `catch_up`
## (`ProjectileManager._catch_up_batches`, after the drawing's arrays are fitted), at once outside
## the tick's steps, else at the tick's close (`hand_views`; perf plan T4-11g).

const VIEW_ONLY: bool = true
const Manager := preload("res://core/projectiles/projectile_manager.gd")

var pm: Manager = null


func link(manager: Manager) -> void:
	pm = manager


## The first batches (BATCH_ORDER), as the manager is ready, then every card body's numbered before.
func make_first() -> void:
	pm._nodes.resize(Manager.BATCH_BODY_FIRST)
	for batch: int in Manager.BATCH_ORDER:
		pm._nodes[batch] = make_batch(pm._batch_z(batch), Manager.STILL_SHADER if Manager.first_batch_mesh(batch) == Manager.MESH_QUAD else Manager.HEAD_SHADER, null if Manager.first_batch_mesh(batch) == Manager.MESH_QUAD else ProjectileBatches.head_mesh())
	pm._draw_node = pm._nodes[Manager.BATCH_BOLT]
	pm._still_node = pm._nodes[Manager.BATCH_STILL]
	pm._enemy_node = pm._nodes[Manager.BATCH_ENEMY]
	pm._enemy_still_node = pm._nodes[Manager.BATCH_ENEMY_STILL]
	pm._batch_nodes_due = true
	catch_up()


## Every node as the simulation's side has it now: a pair of batches for each card body numbered
## since (made, placed in the draw order), each body's z and merging (`set_body_ground`), the art.
## Nothing before the first batches are made (the manager not ready yet: `make_first` catches up).
func catch_up() -> void:
	if not pm._batch_nodes_due or pm._draw_node == null:
		return
	pm._batch_nodes_due = false
	for body in range(1, pm._body_shaders.size() + 1):
		make_body_batches(body)
	for body: int in pm._restyle_bodies:
		restyle_body(body)
	pm._restyle_bodies.clear()
	apply_textures()


## Makes card body `body`'s pair of batches with its shader and mesh if not yet made, fitted to the
## room as the others are, each placed in the draw order (`place_body_node`).
func make_body_batches(body: int) -> void:
	var mesh: int = pm._body_meshes[body - 1]
	for enemy: bool in [false, true]:
		var batch: int = Manager.body_batch(body, enemy)
		if pm._nodes.size() <= batch:
			pm._nodes.resize(batch + 1)
		if pm._nodes[batch] == null:
			pm._nodes[batch] = make_batch(pm._body_z(body, enemy), pm._body_shaders[body - 1], ProjectileBatches.head_mesh() if mesh == Manager.MESH_HEAD else null)
			pm._nodes[batch].multimesh.custom_aabb = pm._nodes[Manager.BATCH_BOLT].multimesh.custom_aabb
			pm._job_batches._apply_body_shape(pm._nodes[batch], body)
			place_body_node(body, enemy)
			var mirror: MultiMesh = pm._mirrors[batch] if batch < pm._mirrors.size() else null
			if mirror != null:
				# A mirror asked for before its batch was made (`mirror_batch`).
				mirror.instance_count = pm._nodes[batch].multimesh.instance_count
				mirror.visible_instance_count = 0


## Card body `body`'s batches drawn at its z (on the floor or over everyone), and a body that no
## longer merges tells its shader of none (`StillMerge.hand_none`), and its look shape and clock
## handed to its shader: each body whose look was set since (`set_body_ground`, `set_body_shape`,
## `ProjectileManager._restyle_bodies`).
func restyle_body(body: int) -> void:
	var merges: bool = pm._merges.has(body)
	for enemy: bool in [false, true]:
		var batch: int = Manager.body_batch(body, enemy)
		if batch < pm._nodes.size() and pm._nodes[batch] != null:
			pm._job_batches._apply_body_shape(pm._nodes[batch], body)
			pm._nodes[batch].z_index = pm._body_z(body, enemy)
			if not merges:
				StillMerge.hand_none(pm._nodes[batch].material as ShaderMaterial)


## Moves card body `body`'s node (the hat ramps' or, with `enemy`, the enemy ramp's) into the first
## batches' draw order at its z (BATCH_ORDER: bolts, runes, orbits; a node later among its siblings
## draws above the ones before it): right after the batch of plain shots its mesh draws
## (BATCH_BOLT or BATCH_ENEMY for a head body, BATCH_STILL or BATCH_ENEMY_STILL for a quad one) and
## the bodies of its mesh and layer numbered before it. So a bolt with a look of its own still draws
## under the runes and the orbit shots, as a plain bolt does.
func place_body_node(body: int, enemy: bool) -> void:
	var mesh: int = pm._body_meshes[body - 1]
	var plain: int
	if mesh == Manager.MESH_HEAD:
		plain = Manager.BATCH_ENEMY if enemy else Manager.BATCH_BOLT
	else:
		plain = Manager.BATCH_ENEMY_STILL if enemy else Manager.BATCH_STILL
	var after: Node = pm._nodes[plain]
	for earlier in range(1, body):
		if pm._body_meshes[earlier - 1] == mesh:
			var node: Node = pm._nodes[Manager.body_batch(earlier, enemy)]
			if node != null and node.get_index() > after.get_index():
				after = node
	var mine: Node = pm._nodes[Manager.body_batch(body, enemy)]
	pm.move_child(mine, after.get_index() + 1 if mine.get_index() > after.get_index() else after.get_index())


## One batched draw of up to `_cap` instances (TRANSFORM_2D plus a colour and custom data each)
## by `shader`, added as a child: each a quad, or each a `mesh` (the shots' `head_mesh`).
func make_batch(z: int, shader: Shader, mesh: Mesh) -> MultiMeshInstance2D:
	var node := MultiMeshInstance2D.new()
	if mesh == null:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		mesh = quad
	# Never culled until `_fit_draw_bounds` fits its box to the room.
	var multimesh: MultiMesh = Manager.BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var material := ShaderMaterial.new()
	material.shader = shader
	node.material = material
	multimesh.mesh = mesh
	multimesh.instance_count = 0
	multimesh.visible_instance_count = 0
	node.multimesh = multimesh
	node.z_index = z
	pm.add_child(node)
	return node


## The hat-ramp batches' art (`ShotView.texture`, the frame's).
func apply_textures() -> void:
	for batch in pm._nodes.size():
		if Manager.batch_textured(batch) and pm._nodes[batch] != null:
			pm._nodes[batch].texture = pm.shot_view.texture
