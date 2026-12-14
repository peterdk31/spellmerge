extends "res://tests/support/suite.gd"
## Spell light (gameplay/feel/spell_light.gd; docs/milestones/spell-spectacle.md, P3a, P3b): a
## grid (grid lighting: gameplay/feel/light_grid.gd) the projectile batches' rows, Feel's flashes, the
## live beams and the room's light spots light, and a rect that applies it to the world. It reads the
## rows the manager's batches upload (nothing is written twice), every shot lights (the enemies'
## too), Feel hands its flash rows and beam paths over, a torch is a light spot coloured by its
## art, a room sets the ambient, the steps are a switch, the rect sits above every body and under
## every spell, flash and telegraph, the grid follows the view's part of the world, the
## shaders are warmed, and with the "Dynamic lighting" setting off no node of it exists. How it looks is
## checked by eye (tests/screenshots/shot_spell_light.gd): headless runs draw nothing.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const TORCH := preload("res://content/rooms/crypt/decals/torch.tscn")
const ARENA := preload("res://content/rooms/crypt/arena_01.tres")

## The scenes with bodies and room art: everything in them is drawn under the light.
const BODY_SCENES: Array[PackedScene] = [
	preload("res://content/wizard/base/wizard.tscn"),
	preload("res://content/enemies/training_dummy/training_dummy.tscn"),
	preload("res://content/enemies/bone_husk/bone_husk.tscn"),
	preload("res://content/rooms/crypt/arena_01.tscn"),
	preload("res://content/rooms/crypt/arena_02.tscn"),
	preload("res://content/rooms/crypt/decals/torch.tscn"),
]

var registry: RegistryScript


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()


## A Feel with its own bus and a projectile manager in the tree. Returns [bus, feel, manager].
func _feel() -> Array:
	var bus: EventsScript = own(EventsScript.new()) as EventsScript
	var table: Node = own(ActorSeats.table()) as Node
	var manager: ProjectilesScript = own(ProjectilesScript.new()) as ProjectilesScript
	manager.events = bus
	manager.actors = table
	root.add_child(manager)
	var feel: FeelScript = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.registry = registry
	feel.actors = table
	feel.projectiles = manager
	feel.drive_engine = false
	feel.preset = preset
	root.add_child(feel)
	return [bus, feel, manager]


## The z a canvas item is drawn at: its own, plus its parents' while it is relative to them.
func _drawn_z(item: CanvasItem) -> int:
	var z: int = item.z_index
	var node: Node = item
	while (node as CanvasItem) != null and (node as CanvasItem).z_as_relative:
		node = node.get_parent()
		if node is CanvasItem:
			z += (node as CanvasItem).z_index
		else:
			break
	return z


## Every canvas item that draws under `node` (itself too; a bare Node2D or Node holder draws
## nothing), not inside a SubViewport (drawn elsewhere).
func _items(node: Node, into: Array[CanvasItem]) -> void:
	if node is CanvasItem and node.get_class() != "Node2D":
		into.append(node as CanvasItem)
	for child: Node in node.get_children():
		# A canvas layer's items are drawn on the screen over the world (the held map, connected
		# biomes CB9), never with the light.
		if not child is SubViewport and not child is CanvasLayer:
			_items(child, into)


func test_the_setting_is_on_by_default_and_makes_the_light() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var manager: ProjectilesScript = made[2]
	check(SpellLightSetting.default_on(), "spell light is on by default on the desktop")
	var light: SpellLightScript = feel.light()
	check(light != null and feel.is_ancestor_of(light), "Feel makes the light (its spectacle)")
	check(light.grid != null and light.apply != null, "a light grid and the rect that applies it")
	check(manager.shot_view.light_rows_wanted, "the shots' rows are kept for it")


func test_off_leaves_no_nodes_and_on_makes_them_again() -> void:
	var made: Array = _feel()
	var bus: EventsScript = made[0]
	var feel: FeelScript = made[1]
	var manager: ProjectilesScript = made[2]
	bus.spell_light_changed.emit(false)
	check(feel.light() == null and not feel.spell_light, "off: no light")
	var found: Array[CanvasItem] = []
	_items(feel, found)
	var viewports: int = 0
	for child: Node in feel.find_children("*", "SubViewport", true, false):
		# The damage numbers' glyph sheets are theirs, whatever the light is.
		if not child.is_queued_for_deletion() and not feel.damage_numbers().is_ancestor_of(child):
			viewports += 1
	check_equal(viewports, 0, "off: no SubViewport of the light's under Feel")
	for item in found:
		check(item.material == null or (item.material as ShaderMaterial) == null or (item.material as ShaderMaterial).shader != SpellLightScript.APPLY_SHADER, "off: no apply rect")
	check(not manager.shot_view.light_rows_wanted, "off: the shots' rows kept for nobody")
	bus.spell_light_changed.emit(true)
	check(feel.light() != null and feel.spell_light, "on again: the light is back")
	check(manager.shot_view.light_rows_wanted, "and the shots' rows kept for it again")


func test_the_grid_reads_the_rows_the_batches_upload() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var manager: ProjectilesScript = made[2]
	var light: SpellLightScript = feel.light()
	for i in 5:
		manager.spawn(0, Vector2(100.0 + 10.0 * i, 100.0), Vector2(60.0, 0.0), 2.0)
	manager.step(1.0 / 60.0)
	manager.update_draw(1.0)
	var drawn: int = 0
	for batch in manager.batch_count():
		var source: MultiMesh = manager._nodes[batch].multimesh
		check(manager.batch_mirror(batch) == null, "batch %d: no mirror (no light buffer)" % batch)
		check_equal(manager.light_count(batch), manager._draw_out[ProjectilesScript.DRAW_OUT_FIRST + batch], "batch %d: as many rows kept as drawn" % batch)
		if manager.light_count(batch) > 0:
			check(manager.light_rows(batch).size() >= manager.light_count(batch) * SpellLightScript.STRIDE, "batch %d: its rows" % batch)
		drawn += manager.light_count(batch)
		check(source != null, "batch %d has its node" % batch)
	check(drawn >= 5, "the live shots' rows are kept for the light, got %d" % drawn)
	var before: int = light.grids_baked
	light.follow()
	check_equal(light.grids_baked, before + 1, "the grid is worked out before the draw")
	check(light.grid.light_at(0, Vector2(120.0, 100.0)).get_luminance() > 0.0, "and the shots light it round them")
	manager.update_draw(1.0)
	for batch in manager.batch_count():
		check(manager.light_count(batch) == 0 or manager.light_rows(batch).size() > 0, "batch %d: last frame's rows let go before this frame's are written" % batch)


func test_the_light_is_applied_above_the_bodies_and_under_every_spell() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var manager: ProjectilesScript = made[2]
	var light: SpellLightScript = feel.light()
	var at: int = _drawn_z(light.apply)
	check_equal(at, FeelScript.LIGHT_Z, "the rect is at LIGHT_Z")
	# Every body and the room's art under it.
	for scene in BODY_SCENES:
		var body: Node = scene.instantiate()
		var items: Array[CanvasItem] = []
		_items(body, items)
		for item in items:
			check(_drawn_z(item) < at, "%s/%s (z %d) is under the light" % [scene.resource_path, body.get_path_to(item), _drawn_z(item)])
		body.free()
	# Every other thing Feel draws, the shots and the entities over it.
	var feel_items: Array[CanvasItem] = []
	_items(feel, feel_items)
	for item in feel_items:
		# The floor flashes lie under the bodies, so under the light (checked below); so do a dead body's
		# remnant's parts (boss plan OB8), lit as the bodies are.
		if item == feel.remnants() or feel.remnants().is_ancestor_of(item):
			check(_drawn_z(item) < at, "a remnant's %s (z %d) is under the light, as a body is" % [feel.get_path_to(item), _drawn_z(item)])
			continue
		# The bodies' shadows lie on the floor under the bodies (atmosphere C), lit as the floor.
		var shadows: CanvasItem = feel.spectacle().shadows
		if shadows != null and item == shadows:
			check(_drawn_z(item) < at, "the bodies' shadows (z %d) lie under the light, with the floor" % _drawn_z(item))
			continue
		# The mist lies on the floor under the bodies (atmosphere F), darkened and lit as the floor.
		var mist: CanvasItem = feel.spectacle().mist
		if mist != null and item == mist:
			check(_drawn_z(item) < at, "the mist (z %d) lies under the light, with the floor" % _drawn_z(item))
			continue
		# A prop a black hole swallowed falls in as its body's art (swallowed_props.gd), lit as a body.
		if item == feel._swallowed or feel._swallowed.is_ancestor_of(item):
			check(_drawn_z(item) < at, "a swallowed prop's %s (z %d) is under the light, as a body is" % [feel.get_path_to(item), _drawn_z(item)])
			continue
		# The hub's magic field (HA-R) is over the light at the light's own z, drawn after its rect
		# (Godot draws an equal z in tree order), with the veil it sits in.
		var field: CanvasItem = feel.hub_dark().field()
		if field != null and (item == field or field.is_ancestor_of(item)) and _drawn_z(item) == at:
			check(item.is_greater_than(light.apply), "the hub's field %s (z %d, the light's) is drawn after the light's rect" % [feel.get_path_to(item), _drawn_z(item)])
			continue
		# A hole's lens (warp_lens.gd) at the light's z, drawn before its rect (tree order), so lit as the floor.
		if (item is BackBufferCopy and light.lens.copies.has(item as BackBufferCopy)) or (item is ColorRect and light.lens.rects.has(item as ColorRect)):
			check(_drawn_z(item) == at and light.apply.is_greater_than(item), "the lens's %s is drawn just before the light's rect" % feel.get_path_to(item))
			continue
		if item != feel and item != light.apply and item != feel._floor_node:
			check(_drawn_z(item) > at, "Feel's %s (z %d) is over the light" % [feel.get_path_to(item), _drawn_z(item)])
	var shot_items: Array[CanvasItem] = []
	_items(manager, shot_items)
	for item in shot_items:
		if item != manager:
			check(_drawn_z(item) > at, "the shots' %s (z %d) are over the light" % [manager.get_path_to(item), _drawn_z(item)])
	check(EntitiesScript.DRAW_Z > at, "the entities are over the light")
	check(RemnantsScript.FLY_Z < at and RemnantsScript.LIE_Z < at, "a remnant flying or lying is under the light")
	check(FeelScript.MOTE_Z > at and FeelScript.SHOWN_BEAM_Z > at and FeelScript.FLASH_Z > at, "motes, beams and flashes are over the light")
	# The floor flashes lie on the floor under the bodies (owner, 2026-11-08), so under the light
	# with the floor marks: lit by it, as the slam's cue lights its own strike (its `light` part).
	check(FeelScript.FLOOR_Z < at and FeelScript.FLOOR_Z == FeelScript.MARK_Z, "floor flashes lie with the floor marks, lit by the light")


func test_the_grid_follows_the_views_part_of_the_world() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	var view: Viewport = light.get_viewport()
	var before: Transform2D = view.canvas_transform
	view.canvas_transform = Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2(-100.0, -40.0))
	light.follow()
	var shown: Rect2 = (view.global_canvas_transform * view.canvas_transform).affine_inverse() * view.get_visible_rect()
	var corner := Vector2(light.grid.view_origin[0], light.grid.view_origin[1])
	check(corner.x <= shown.position.x and corner.y <= shown.position.y and shown.position.x - corner.x < light.grid.cell and shown.position.y - corner.y < light.grid.cell, "its first cell holds the view's corner, on the world's grid (%s, %s)" % [corner, shown.position])
	check(fmod(corner.x, light.grid.cell) == 0.0 and fmod(corner.y, light.grid.cell) == 0.0, "on a multiple of the cell")
	check(corner.x + light.grid.view_size[0] * light.grid.cell >= shown.end.x and corner.y + light.grid.view_size[1] * light.grid.cell >= shown.end.y, "its cells cover the view")
	view.canvas_transform = before


func test_the_shaders_are_warmed_and_the_rect_reads_the_grid() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	var warmed: Array[Shader] = ShaderWarmupScript.shaders()
	check(warmed.has(SpellLightScript.APPLY_SHADER), "the apply shader is warmed")
	check(warmed.has(SpellLightScript.WarpLensScript.SHADER), "and the lens's")
	var shade: ShaderMaterial = light.apply.material as ShaderMaterial
	light.follow()
	check(shade.get_shader_parameter(&"light_grid") == light.grid.texture, "the rect reads the grid")
	check(is_equal_approx(float(light.global_value(SpellLightScript.GRID_CELL_UNIFORM)), light.grid.cell), "by its cell (a global uniform, every reader's)")
	check(light.grid_smooth and bool(light.global_value(SpellLightScript.GRID_SMOOTH)), "smoothed by default (the owner's pick, 2026-11-21)")
	check_equal(light.grid.cell, SpellLightScript.GRID_CELL, "at 8 px cells")
	var ambient: Variant = shade.get_shader_parameter(&"ambient")
	check(ambient == null or is_equal_approx(float(ambient), 1.0), "the ambient is 1.0 with no room: the room as it is")


## The shader's ROWS_* and its row-reading constants are the script's and Feel's.
func test_the_grid_reads_rows_as_the_script_says() -> void:
	for pair: Array in [[SpellLightScript.ROWS_SHOT, LightGridScript.ROWS_SHOT], [SpellLightScript.ROWS_RUNE, LightGridScript.ROWS_RUNE], [SpellLightScript.ROWS_FLASH, LightGridScript.ROWS_FLASH], [SpellLightScript.ROWS_SPOT, LightGridScript.ROWS_SPOT], [SpellLightScript.ROWS_CUE, LightGridScript.ROWS_CUE]]:
		check_equal(pair[0], pair[1], "the grid reads rows as the light names them")
	check_equal(LightGridScript.FLASH_FROM, FeelScript.FLASH_FROM, "the grid's FLASH_FROM is Feel's")
	check_equal(LightGridScript.FLASH_SPAN, FeelScript.FLASH_SPAN, "the grid's FLASH_SPAN is Feel's")
	check_equal(SpellLightScript.BEAM_POINTS, FeelScript.LIVE_BEAM_POINTS, "a beam's light holds every point of a live beam")
	check_equal(SpellLightScript.STRIDE, FeelScript.FLASH_STRIDE, "a flash row is a light row")
	check_equal(LightGridScript.STRIDE, SpellLightScript.STRIDE, "and a grid row")


## Which flashes light is data (`FlashKind.room_light`): the flares, rings, casts, hits, puffs, the
## poof, lightning and the explosions light; the columns and the cracks do not. Feel writes each
## flash's light into its row (the transform's second unused float), which the light reads.
func test_each_flash_kinds_light_is_its_files() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	for id: StringName in [&"burst", &"ring_out", &"ring_in", &"rune_burst", &"cast", &"spray", &"puff", &"poof", &"arc", &"shell", &"fireball"]:
		check(feel.flash_kind(id) != null and feel.flash_kind(id).room_light > 0.0, "%s lights" % id)
	for id: StringName in [&"rise", &"fall", &"quake"]:
		check(feel.flash_kind(id) != null and feel.flash_kind(id).room_light == 0.0, "%s does not" % id)
	feel.show_flash(&"burst", Vector2(100.0, 100.0), Vector2.RIGHT, Color.WHITE, 0, 0, 2, 0.5)
	feel._process(1.0 / 60.0)
	check_equal(feel.flash_info(&"burst")["light"], 1.0, "a burst lights 1.0 (its file)")
	check(is_equal_approx(feel.light().flash_rows(SpellLightScript.FLASHES_FLARE)[6], 1.0), "and its row says so, where the grid reads it")


## Feel's flashes light: the light's flash batches draw the rows Feel just uploaded.
func test_feels_flashes_are_handed_to_the_light() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	feel.show_flash(&"burst", Vector2(100.0, 100.0), Vector2.RIGHT, Color.WHITE, 0, 0, 2, 0.5)
	feel.show_flash(&"shell", Vector2(200.0, 100.0), Vector2.RIGHT, Color.WHITE, 0, 0, 6, 0.5)
	feel.show_flash(&"arc", Vector2(300.0, 100.0), Vector2.RIGHT, Color.WHITE, 0, 0, 1, 0.5, 40.0)
	feel._process(1.0 / 60.0)
	for kind: int in [SpellLightScript.FLASHES_FLARE, SpellLightScript.FLASHES_BLAST, SpellLightScript.FLASHES_ARC]:
		check_equal(light.flash_count(kind), 1, "flash batch %d lights its one flash" % kind)
		check(light.flash_rows(kind).size() >= feel.effect_slots * SpellLightScript.STRIDE, "Feel's rows, as many as its slots")
	var row: PackedFloat32Array = light.flash_rows(SpellLightScript.FLASHES_FLARE)
	check(is_equal_approx(row[3], 100.0) and is_equal_approx(row[7], 100.0), "the burst's row is Feel's: where it is")
	light.follow()
	check(light.grid.light_at(0, Vector2(100.0, 100.0)).get_luminance() > 0.0, "it lights the grid at its place")
	check_equal(light.flash_count(SpellLightScript.FLASHES_FLARE), 0, "the rows let go once read")
	feel._process(1.0)
	check_equal(light.flash_count(SpellLightScript.FLASHES_FLARE), 0, "a flash that ended no longer lights")


## A cue's `light` part (S6, item 4) lights round its point in its colour for its seconds, fading;
## and a cue with one lights by it alone: its flashes' rows light 0, while another cue's flashes
## light by their kinds as before.
func test_a_cues_light_part_lights_and_its_flashes_do_not() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	var heal: CueBase = feel.cue_of(&"heal")
	check(heal != null and heal.lights(), "the heal lights by its own light part")
	feel.play_cue(&"heal", 0, Vector2(100.0, 50.0))
	feel._process(1.0 / 60.0)
	check_equal(light.cue_light_count(), 1, "one cue light")
	var rows: PackedFloat32Array = light.cue_rows()
	check(is_equal_approx(rows[3], 100.0) and is_equal_approx(rows[7], 50.0), "at the cue's point")
	check(is_equal_approx(rows[0], 44.0) and is_equal_approx(rows[5], 44.0), "out to its radius")
	check(rows[15] > 0.9 and rows[15] <= 1.0, "as bright as it says, fading: %f" % rows[15])
	check(is_equal_approx(rows[12], 0.4196078), "in its exact colour")
	check(not feel.flash_info(&"ring_out").is_empty(), "its ring is a flare row")
	check_equal(light.flash_rows(SpellLightScript.FLASHES_FLARE)[6], 0.0, "unlit: its row lights 0")
	feel._process(1.0)
	check_equal(light.cue_light_count(), 0, "gone after its seconds")
	feel.play_cue(&"possess_start", 0, Vector2(100.0, 50.0))
	feel._process(1.0 / 60.0)
	check_equal(light.cue_light_count(), 0, "a cue with no light part makes no cue light")
	check(not feel.flash_info(&"ring_in").is_empty(), "its ring")
	check(is_equal_approx(light.flash_rows(SpellLightScript.FLASHES_FLARE)[6], feel.flash_kind(&"ring_in").room_light), "lights by its kind, as before")


## The cue lights' rows are the spell light's own: a new one past CUE_LIGHTS takes the oldest's
## place, and with the setting off a light part does nothing.
func test_cue_lights_are_bounded_and_off_with_the_setting() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	for i in SpellLightScript.CUE_LIGHTS + 5:
		light.flash(Vector2(i, 0.0), 20.0, 1.0, 5.0, Color.WHITE, 0, 0, 0.0)
	light.step_cues(0.1)
	check_equal(light.cue_light_count(), SpellLightScript.CUE_LIGHTS, "at most CUE_LIGHTS")
	light.flash(Vector2.ZERO, 0.0, 1.0, 5.0, Color.WHITE, 0, 0, 0.0)
	light.flash(Vector2.ZERO, 20.0, 0.0, 5.0, Color.WHITE, 0, 0, 0.0)
	light.step_cues(0.1)
	check_equal(light.cue_light_count(), SpellLightScript.CUE_LIGHTS, "no reach or no strength lights nothing")
	feel.set_spell_light(false)
	feel.play_cue(&"heal", 0, Vector2(100.0, 50.0))
	feel._process(1.0 / 60.0)
	check(feel.light() == null, "no light with the setting off, and the light part plays nothing")


## A live beam lights along the path Feel gives its shader; a beam that is gone does not.
func test_a_beam_lights_along_its_path() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	var path := PackedVector3Array()
	path.resize(SpellLightScript.BEAM_POINTS)
	path[0] = Vector3(10.0, 20.0, 0.0)
	path[1] = Vector3(110.0, 20.0, 100.0)
	path[2] = Vector3(110.0, 70.0, 150.0)
	light.light_beams_begin()
	light.light_beam(1, path, 3, 2, 0, Color(0.9, 0.5, 0.1), 0.5)
	check_equal(light.beams_lit(), 1, "one beam lit")
	check(light.beam_path(0) == path, "along the beam's own path")
	var glow: Vector3 = light.grid.look_glow(0.9, 0.5, 0.1, 2, 0, 0, 0, true)
	var colour: Color = light.beam_colour(0)
	var strength: float = SpellLightScript.BEAM_STRENGTH * 0.5
	check(is_equal_approx(colour.r, glow.x * strength) and is_equal_approx(colour.b, glow.z * strength), "in its glow, fading as it fades")
	check(is_equal_approx(light.beam_reach(0), SpellLightScript.BEAM_REACH), "as wide as a beam's light")
	light.follow()
	check(light.grid.light_at(0, Vector2(60.0, 20.0)).get_luminance() > 0.0, "the grid is lit along it")
	check(light.grid.light_at(0, Vector2(60.0, 60.0)).get_luminance() == 0.0, "not far from it")
	check_equal(light.beams_lit(), 0, "let go once read: not lit until Feel lights it again")


## Every shot lights by one rule, an enemy's too: its row is in the light batch, a live head.
func test_an_enemy_shot_lights_like_any() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var manager: ProjectilesScript = made[2]
	var enemy: int = ActorSeats.enemy(feel.actors as ActorSeats.ActorsScript)
	var slot: int = manager.spawn(enemy, Vector2(240.0, 160.0), Vector2(60.0, 0.0), 2.0, 4.0, ProjectilesScript.LAYER_PLAYER)
	check(slot >= 0, "an enemy shot")
	manager.step(1.0 / 60.0)
	manager.update_draw(1.0)
	var at: Vector2 = manager.get_position_of(slot)
	var found: bool = false
	for batch in manager.batch_count():
		var buffer: PackedFloat32Array = manager.light_rows(batch)
		for n in manager.light_count(batch):
			var i: int = n * SpellLightScript.STRIDE
			if Vector2(buffer[i + 3], buffer[i + 7]).distance_to(at) < 2.0 and int(buffer[i + 5]) & ProjectilesScript.HEAD_LIVE != 0:
				found = true
	check(found, "the enemy shot's live head is in the rows kept for the light, so it lights")


## The regression (tails as motes, 2026-11-05): a shot drawn without a trail row (every shot, now
## its tail is motes) still lights; the light shader once lit only shots that held a row.
func test_a_shot_without_a_trail_row_lights() -> void:
	var made: Array = _feel()
	var manager: ProjectilesScript = made[2]
	var slot: int = manager.spawn(0, Vector2(200.0, 120.0), Vector2(60.0, 0.0), 2.0, 4.0)
	manager.step(1.0 / 60.0)
	manager.update_draw(1.0)
	check(slot >= 0, "a shot (with no trail row: its tail is motes)")
	var at: Vector2 = manager.get_position_of(slot)
	var found: bool = false
	for batch in manager.batch_count():
		var buffer: PackedFloat32Array = manager.light_rows(batch)
		for n in manager.light_count(batch):
			var i: int = n * SpellLightScript.STRIDE
			if Vector2(buffer[i + 3], buffer[i + 7]).distance_to(at) < 2.0 and int(buffer[i + 5]) & ProjectilesScript.HEAD_LIVE != 0:
				found = true
	check(found, "its head is in the rows kept for the light")


## A torch is a light spot (data on a plain node: rooms carry no scripts), lit in its flame's
## colour while it is in the tree, and gone with it.
func test_a_torch_lights_in_its_flames_colour() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	light.follow()
	check_equal(light.spot_count(), 0, "no spots with no room")
	var torch: Node2D = TORCH.instantiate() as Node2D
	torch.position = Vector2(64.0, 32.0)
	root.add_child(torch)
	light.follow()
	check_equal(light.spot_count(), 1, "the torch lights")
	var spot: Node = torch.get_tree().get_nodes_in_group(LightSpot.GROUP)[0]
	check_equal(LightSpot.problems(spot), PackedStringArray(), "the torch's spot is whole")
	var flame: AnimatedSprite2D = torch.get_node("Flame") as AnimatedSprite2D
	var colours: PackedColorArray = ArtPixels.colours_of(flame.sprite_frames.get_frame_texture(flame.animation, 0))
	check(not colours.is_empty() and LightSpot.colour_of(spot).is_equal_approx(colours[0]), "its colour is the flame art's lightest")
	var row: PackedFloat32Array = light.spot_rows()
	check(Vector2(row[3], row[7]).is_equal_approx((spot as Node2D).global_position), "where its spot is")
	check(is_equal_approx(row[0], LightSpot.reach_of(spot)), "as far as its reach")
	check(Color(row[8], row[9], row[10]).is_equal_approx(colours[0]), "in the flame's colour")
	check(is_equal_approx(row[11], LightSpot.DEFAULT_STRENGTH), "at its strength")
	light.follow()
	check(light.grid.light_at(0, (spot as Node2D).global_position).get_luminance() > 0.0, "read as a spot: it lights the grid round it")
	torch.free()
	light.follow()
	check_equal(light.spot_count(), 0, "a torch gone lights no more")


## S6 item 12: a torch's painted glow (its sprites in `LightSpot.PAINTED`) is hidden while Spell
## light draws its spot's light, whether the torch was there first or came after, and shown again
## when the setting is off; its flame stays.
func test_a_torchs_painted_glow_is_hidden_while_spell_light_is_on() -> void:
	# The game's own Feel (the autoload) lights the whole tree too: off for this test.
	var game_feel: Node = root.get_node_or_null(^"Feel")
	var game_light: bool = game_feel != null and bool(game_feel.get("spell_light"))
	if game_light:
		game_feel.call("set_spell_light", false)
	var made: Array = _feel()
	var bus: EventsScript = made[0]
	bus.spell_light_changed.emit(false)
	var first: Node2D = TORCH.instantiate() as Node2D
	root.add_child(first)
	var painted: Array[CanvasItem] = [first.get_node("Glow") as CanvasItem, first.get_node("Core") as CanvasItem]
	for item in painted:
		check(item.is_in_group(LightSpot.PAINTED) and item.visible, "%s: painted light, shown with Spell light off" % item.name)
	bus.spell_light_changed.emit(true)
	for item in painted:
		check(not item.visible, "%s: hidden with Spell light on" % item.name)
	check((first.get_node("Flame") as CanvasItem).visible and (first.get_node("Bracket") as CanvasItem).visible, "the flame and bracket stay")
	var later: Node2D = TORCH.instantiate() as Node2D
	root.add_child(later)
	check(not (later.get_node("Glow") as CanvasItem).visible and not (later.get_node("Core") as CanvasItem).visible, "a torch that comes while it is on: hidden too")
	bus.spell_light_changed.emit(false)
	for item: CanvasItem in painted + [later.get_node("Glow") as CanvasItem, later.get_node("Core") as CanvasItem]:
		check(item.visible, "%s: shown again with Spell light off" % item.get_path())
	first.free()
	later.free()
	if game_light:
		game_feel.call("set_spell_light", true)


## A spot's numbers are its metadata; a tint stands in for its art; broken data is named.
func test_a_light_spots_data_is_read_and_checked() -> void:
	var spot := Marker2D.new()
	spot.add_to_group(LightSpot.GROUP)
	check(not LightSpot.problems(spot).is_empty(), "no art and no tint is a problem")
	spot.set_meta(LightSpot.TINT, Color(0.2, 0.4, 1.0))
	spot.set_meta(LightSpot.REACH, 80.0)
	check_equal(LightSpot.problems(spot), PackedStringArray(), "a tint is enough")
	check(LightSpot.colour_of(spot).is_equal_approx(Color(0.2, 0.4, 1.0)), "the tint's colour")
	check(is_equal_approx(LightSpot.reach_of(spot), 80.0) and is_equal_approx(LightSpot.flicker_of(spot), LightSpot.DEFAULT_FLICKER), "its reach, and the default flicker")
	spot.set_meta(LightSpot.STRENGTH, 3.0)
	check(not LightSpot.problems(spot).is_empty(), "a strength past 1 is a problem")
	spot.free()


## Every light spot in the rooms' (every room the registry finds) and the decals' scenes is whole.
func test_every_light_spot_in_the_content_is_whole() -> void:
	var seen: int = 0
	var scenes: Array[PackedScene] = [TORCH]
	for room: Resource in registry.get_all(&"rooms"):
		if room is RoomBase and (room as RoomBase).scene != null:
			scenes.append((room as RoomBase).scene)
	for packed: PackedScene in scenes:
		var scene: Node = packed.instantiate()
		for node: Node in scene.find_children("*", "", true, false):
			if node.is_in_group(LightSpot.GROUP):
				seen += 1
				check_equal(LightSpot.problems(node), PackedStringArray(), "%s: %s" % [packed.resource_path, scene.get_path_to(node)])
		scene.free()
	check(seen >= 5, "the torches are light spots, got %d" % seen)


## A room sets the light's ambient (its `.tres`'s; 1.0, as drawn, by default), and the light keeps
## it when the setting is turned off and on. Two rooms of the test's own (copies of the arena), so
## the content's own ambients may change freely.
func test_a_room_sets_the_ambient() -> void:
	check(is_equal_approx(RoomBase.new().ambient, 1.0), "a room is as drawn by default")
	check(RoomBase.new().shade.is_equal_approx(Color.WHITE), "and its dark is even by default")
	var dark := ARENA.duplicate() as RoomBase
	dark.id = &"test_dark_room"
	dark.ambient = 0.85
	dark.shade = Color(0.8, 0.9, 1.0)
	registry.add(&"rooms", dark)
	var plain := ARENA.duplicate() as RoomBase
	plain.id = &"test_plain_room"
	plain.ambient = 1.0
	plain.shade = Color.WHITE
	registry.add(&"rooms", plain)
	var made: Array = _feel()
	var bus: EventsScript = made[0]
	var feel: FeelScript = made[1]
	bus.room_entered.emit(dark.id, 0)
	check(is_equal_approx(feel.light().ambient, 0.85), "the darker room's ambient")
	check(is_equal_approx(float((feel.light().apply.material as ShaderMaterial).get_shader_parameter(&"ambient")), 0.85), "to the rect")
	check(feel.light().shade.is_equal_approx(Color(0.8, 0.9, 1.0)), "the darker room's dark's colour (atmosphere A)")
	check((feel.light().apply.material as ShaderMaterial).get_shader_parameter(&"shade").is_equal_approx(Vector3(0.8, 0.9, 1.0)), "to the rect too")
	bus.spell_light_changed.emit(false)
	bus.spell_light_changed.emit(true)
	check(is_equal_approx(feel.light().ambient, 0.85), "kept through the setting")
	check(feel.light().shade.is_equal_approx(Color(0.8, 0.9, 1.0)), "its colour too")
	bus.room_entered.emit(plain.id, 0)
	check(is_equal_approx(feel.light().ambient, 1.0), "the plain room's")
	check(feel.light().shade.is_equal_approx(Color.WHITE), "an even dark again")


## Atmosphere A: Feel's frame hands the spell light the lights its seats' wizards carry (one at a
## seat's own body's staff tip; gameplay/feel/carried_lights.gd has the rest).
func test_feels_frame_lights_the_wizards_staffs() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	feel._process(1.0 / 60.0)
	check_equal(feel.light().carried_count(), 0, "no wizard in the tree, no carried light")
	var wizard := Actor.new()
	wizard.actors = feel.actors
	wizard.ticking = false
	root.add_child(wizard)
	var table: ActorsScript = feel.actors as ActorsScript
	table.set_node(table.home_of_seat(0), wizard)
	for frame in 15:
		feel._process(1.0 / 60.0)
	check_equal(feel.light().carried_count(), 1, "seat 0's wizard carries its light, eased in")
	var row: PackedFloat32Array = feel.light().carried_rows()
	check(Vector2(row[3], row[7]).is_equal_approx(wizard.muzzle_position()), "at its staff tip")
	table.set_node(table.home_of_seat(0), null)
	wizard.free()
	for frame in 15:
		feel._process(1.0 / 60.0)
	check_equal(feel.light().carried_count(), 0, "a wizard gone, its light faded out")


## The steps are a switch: 3 by default (dim, lit, bright), 0 smooth; the shader's default too.
func test_the_steps_are_a_switch() -> void:
	var made: Array = _feel()
	var light: SpellLightScript = (made[1] as FeelScript).light()
	var shade: ShaderMaterial = light.apply.material as ShaderMaterial
	check_equal(light.bands, 3, "three steps by default")
	check_equal(int(shade.get_shader_parameter(&"bands")), 3, "to the rect")
	var factor: String = (load("res://gameplay/feel/light_apply.gdshaderinc") as ShaderInclude).code
	check(factor.contains("uniform int bands = %d;" % SpellLightScript.DEFAULT_BANDS), "the shader's default is the script's")
	light.set_bands(0)
	check_equal(int(shade.get_shader_parameter(&"bands")), 0, "smooth")
	light.set_bands(1)
	check_equal(light.bands, 2, "at least one step past dim")


## A card's light (docs/milestones/card-looks.md, phase 1b): each shot's row carries its card's
## light reach and intensity (`set_looks`, `set_light`; 1 for a plain shot) in its free floats, a
## head's and a rune's alike, and the light shader multiplies its reach and brightness by them.
func test_a_shots_row_carries_its_cards_light() -> void:
	var made: Array = _feel()
	var manager: ProjectilesScript = made[2]
	var plain: int = manager.spawn(0, Vector2(120.0, 100.0), Vector2(60.0, 0.0), 2.0, 4.0)
	var dim: int = manager.spawn(0, Vector2(120.0, 160.0), Vector2(60.0, 0.0), 2.0, 4.0)
	var rune: int = manager.spawn(0, Vector2(300.0, 160.0), Vector2.ZERO, 2.0, 6.0, ProjectilesScript.LAYER_ENEMY, 0, 0, ProjectilesScript.MOTION_STILL)
	var launch := LaunchLook.new()
	launch.carrier_card = &"atom"
	launch.light_intensity = 0.5
	launch.light_reach = 0.75
	manager.set_looks(PackedInt32Array([dim]), 1, launch)
	check(manager.set_light(rune, 1.5, 2.0), "a rune's light set")
	check(not manager.set_light(-1, 1.0, 1.0), "not an empty slot")
	manager.step(1.0 / 60.0)
	manager.update_draw(1.0)
	var rows: Dictionary = {}
	for batch in manager.batch_count():
		var buffer: PackedFloat32Array = manager.light_rows(batch)
		for n in manager.light_count(batch):
			var i: int = n * SpellLightScript.STRIDE
			for slot: int in [plain, dim, rune]:
				var at: Vector2 = manager.get_position_of(slot)
				if Vector2(buffer[i + 3], buffer[i + 7]).distance_to(at) < 4.0:
					rows[slot] = Vector2(buffer[i + ProjectilesScript.LIGHT_REACH_FLOAT], buffer[i + ProjectilesScript.LIGHT_INTENSITY_FLOAT])
	check_equal(rows.get(plain), Vector2(1.0, 1.0), "a plain shot lights as before")
	check_equal(rows.get(dim), Vector2(0.75, 0.5), "a dimmer card's head: its reach and intensity")
	check_equal(rows.get(rune), Vector2(2.0, 1.5), "a rune's quad carries them too")
	var bounded: int = manager.spawn(0, Vector2(400.0, 100.0), Vector2(60.0, 0.0), 2.0, 4.0)
	manager.set_light(bounded, 9.0, 0.0)
	check(is_equal_approx(manager._look_light_intensity[bounded], ProjectilesScript.LIGHT_MAX) and is_equal_approx(manager._look_light_reach[bounded], ProjectilesScript.LIGHT_REACH_MIN), "kept in bounds")
	# The grid reads the row's floats 2 and 6 as its card's light reach and intensity (light_grid.gd's
	# `_row`: `rows[at + 2]`, `rows[at + 6]`).
	check_equal(ProjectilesScript.LIGHT_REACH_FLOAT, 2, "the reach is the row's float 2")
	check_equal(ProjectilesScript.LIGHT_INTENSITY_FLOAT, 6, "the intensity its float 6")
	var grid := LightGridScript.new()
	grid.use_native(false)
	grid.fit(PackedVector4Array([Vector4(0.0, 0.0, 640.0, 360.0)]), 1)
	var lit: Array[float] = []
	for reach: float in [1.0, 2.0]:
		var row := PackedFloat32Array()
		row.resize(SpellLightScript.STRIDE)
		row[3] = 200.0
		row[7] = 200.0
		row[5] = float(ProjectilesScript.HEAD_LIVE)
		row[8] = 4.0 / 255.0
		row[12] = 1.0
		row[13] = 1.0
		row[14] = 1.0
		row[ProjectilesScript.LIGHT_REACH_FLOAT] = reach
		row[ProjectilesScript.LIGHT_INTENSITY_FLOAT] = 1.0
		grid.clear()
		grid.add_rows(row, 1, SpellLightScript.ROWS_SHOT, 1.0, 0.0, 0.0, false)
		lit.append(grid.light_at(0, Vector2(244.0, 200.0)).get_luminance())
	check(lit[0] == 0.0 and lit[1] > 0.0, "a head's light reaches as far as its row's reach says (%s)" % [lit])


## A beam card's light (card-looks phase 1b, 2): a beam's light is BEAM_STRENGTH times its card's
## `look_light_intensity` bright and BEAM_REACH times its `look_light_reach` wide, 1 as any beam.
func test_a_beams_light_follows_its_cards_light() -> void:
	var made: Array = _feel()
	var feel: FeelScript = made[1]
	var light: SpellLightScript = feel.light()
	var path := PackedVector3Array()
	path.resize(SpellLightScript.BEAM_POINTS)
	path[0] = Vector3(10.0, 20.0, 0.0)
	path[1] = Vector3(110.0, 20.0, 100.0)
	light.light_beams_begin()
	light.light_beam(0, path, 2, 0, 0, Color.WHITE, 1.0)
	light.light_beam(1, path, 2, 0, 0, Color.WHITE, 1.0, 0.5, 2.0)
	check(is_equal_approx(light.beam_reach(0), SpellLightScript.BEAM_REACH), "a plain beam lights as before")
	var plain: Color = light.beam_colour(0)
	var card: Color = light.beam_colour(1)
	check(is_equal_approx(card.r, plain.r * 0.5) and is_equal_approx(card.g, plain.g * 0.5), "half as bright")
	check(is_equal_approx(light.beam_reach(1), SpellLightScript.BEAM_REACH * 2.0), "twice as wide")


## The split's cheaper light (SplitBudget's rung while frames run slow) is coarser cells (the owner,
## 2026-11-21): every view's grid in SPLIT_CHEAP_CELL cells while split and asked, the cell set again
## when it is not, and the one picture never.
func test_the_splits_cheaper_light_is_coarser_cells() -> void:
	var light := own(SpellLightScript.new(null, 0)) as SpellLightScript
	root.add_child(light)
	var first := own(SubViewport.new()) as SubViewport
	var second := own(SubViewport.new()) as SubViewport
	for view: SubViewport in [first, second]:
		view.size = Vector2i(320, 360)
		root.add_child(view)
	light.use_views([first, second] as Array[Viewport], SpellLightScript.DOWNSCALE * 2)
	check_equal(light.grid.cell, SpellLightScript.SPLIT_CHEAP_CELL, "split and asked: coarser cells")
	check(is_equal_approx(float(light.global_value(SpellLightScript.GRID_CELL_UNIFORM)), SpellLightScript.SPLIT_CHEAP_CELL), "handed to the readers")
	light.use_views([first, second] as Array[Viewport], SpellLightScript.DOWNSCALE)
	check_equal(light.grid.cell, SpellLightScript.GRID_CELL, "frames fast again: the cell set")
	light.use_views([] as Array[Viewport], SpellLightScript.DOWNSCALE * 2)
	check_equal(light.grid.cell, SpellLightScript.GRID_CELL, "one picture: never coarser")
	# A cell set while split comes back when the split's cheaper light ends.
	light.set_grid_cell(12.0)
	light.use_views([first, second] as Array[Viewport], SpellLightScript.DOWNSCALE * 2)
	check_equal(light.grid.cell, SpellLightScript.SPLIT_CHEAP_CELL, "split and asked, a 12 px cell set: 16 px")
	light.set_grid_cell(8.0)
	check_equal(light.grid.cell, SpellLightScript.SPLIT_CHEAP_CELL, "set while split: still 16 px")
	light.set_grid_cell(12.0)
	light.follow()
	var size := light.global_value(SpellLightScript.GRID_SIZES[0]) as Vector4
	check_equal(Vector2(size.x, size.y), Vector2(light.grid.view_size[0], light.grid.view_size[1]), "the readers' grid refitted to the coarser cells")
	check(size.x > 0.0 and size.x <= ceilf(320.0 / SpellLightScript.SPLIT_CHEAP_CELL) + 2.0, "a view's columns in 16 px cells")
	light.use_views([first, second] as Array[Viewport], SpellLightScript.DOWNSCALE)
	check_equal(light.grid.cell, 12.0, "the split's cheaper light over: the cell set while split")
	light.release()


## The grid's views, cell and smoothing are global uniforms (perf plan L2): project.godot declares
## each, of the type the shader reads, and a light hands them all again once another light set them.
func test_the_grids_global_uniforms_are_declared_and_handed_again_after_another_light() -> void:
	var wanted: Dictionary = {SpellLightScript.GRID_CELL_UNIFORM: "float", SpellLightScript.GRID_SMOOTH: "bool"}
	for k in SpellLightScript.VIEWS_MOST:
		wanted[SpellLightScript.GRID_VIEWS[k]] = "vec4"
		wanted[SpellLightScript.GRID_SIZES[k]] = "vec4"
	for named: StringName in wanted:
		var setting: String = "shader_globals/" + String(named)
		check(ProjectSettings.has_setting(setting), "project.godot declares %s" % named)
		if ProjectSettings.has_setting(setting):
			check_equal(String((ProjectSettings.get_setting(setting) as Dictionary).get("type", "")), String(wanted[named]), "%s's type" % named)
	var include: String = FileAccess.get_file_as_string("res://gameplay/feel/light_grid.gdshaderinc")
	for named: StringName in wanted:
		check(include.contains("global uniform %s %s;" % [wanted[named], named]), "the readers read %s as a global uniform" % named)
	var first := own(SpellLightScript.new(null, 0)) as SpellLightScript
	var second := own(SpellLightScript.new(null, 0)) as SpellLightScript
	first.set_grid_cell(12.0)
	check(SpellLightScript._globals_by == first.get_instance_id(), "the light that set them last")
	# The second light (made after, its cell the default) draws: it hands its own again.
	second.follow()
	check(SpellLightScript._globals_by == second.get_instance_id(), "another light's follow takes them back")
	check(is_equal_approx(float(second.global_value(SpellLightScript.GRID_CELL_UNIFORM)), second.grid.cell), "with its own cell")
