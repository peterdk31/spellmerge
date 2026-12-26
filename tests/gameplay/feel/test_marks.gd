extends "res://tests/support/suite.gd"
## Floor marks (gameplay/feel/marks.gd; docs/milestones/spell-spectacle.md, P2a): the room's mark
## layer, a viewport that is never cleared until the room ends and renders only on a frame a
## stamp lands. A cue's mark part queues one stamp at its point, as big as its reach, in the
## mark of its cards with `cards`; a frame draws the queue in one batch and empties it, a flood
## waits for later frames. A new room wipes the layer and fits it to the room's bounds, walls and
## floor colours. Kinds are data (`MarkKind`, content/marks); every mark a cue names exists. The
## layer lies over the room's floor and under every body; with the "Floor marks" setting off
## there is no layer and no nodes.
##
## P2b: a mote of a kind that settles (`MoteKind.settles`) leaves its mark where `Motes.mote_land`
## says it comes to rest, never before then and at most a slot after, SETTLED_PER_FRAME a frame at
## most; the other marks (a nova's burn ring, a rune's scar, a death's ichor in the body's own
## colours, lightning's char) are stamped by their cues.

const MarksScript := preload("res://gameplay/feel/marks.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ARENA: StringName = &"arena_01"
## The arena's bounds as Flow sets them (its 640 x 384 floor and a 32 px margin).
const BOUNDS := Rect2(-32.0, -32.0, 704.0, 448.0)
## A wall along the top of the room.
const TOP_WALL := Rect2(0.0, 0.0, 640.0, 32.0)
## Look bits of the elements' layers (layer n is bit n - 1).
const FIRE_LOOK: int = 1 << 0
const FROST_LOOK: int = 1 << 1
const LIGHTNING_LOOK: int = 1 << 4
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const CrackTreeScript := preload("res://core/projectiles/crack_tree.gd")

var registry: RegistryScript


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()


func _kind(id: StringName, layer: int = -1) -> MarkKind:
	var kind := MarkKind.new()
	kind.id = id
	if layer >= 0:
		kind.look_layers = PackedInt32Array([layer])
	return kind


func _layer(kinds: Array[MarkKind] = []) -> MarksScript:
	if kinds.is_empty():
		kinds = [_kind(&"scorch"), _kind(&"frost", 2)]
	var marks: MarksScript = own(MarksScript.new(-1, kinds)) as MarksScript
	root.add_child(marks)
	marks.enter(BOUNDS, null, 8.0)
	return marks


## Feel with a bus, the registry and a projectile manager in the arena's bounds with a wall along
## the top, told it entered the arena.
func _feel() -> Array:
	var bus: EventsScript = own(EventsScript.new()) as EventsScript
	var feel: FeelScript = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.registry = registry
	feel.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	var projectiles: ProjectilesScript = own(ProjectilesScript.new()) as ProjectilesScript
	projectiles.set_bounds(BOUNDS)
	projectiles.set_walls([TOP_WALL] as Array[Rect2])
	feel.projectiles = projectiles
	feel.drive_engine = false
	feel.preset = preset
	root.add_child(feel)
	bus.room_entered.emit(ARENA, 0)
	return [bus, feel]


func test_every_mark_kind_is_valid_and_every_cue_names_one() -> void:
	var ids: Array[StringName] = registry.get_ids(&"marks")
	for id: StringName in [&"scorch", &"crack", &"frost", &"speck", &"burn_ring", &"rune_scar", &"ichor", &"char"]:
		check(ids.has(id), "the %s mark is there" % id)
	for id in ids:
		var kind: MarkKind = registry.get_resource(&"marks", id) as MarkKind
		check(kind != null, "%s is a MarkKind" % id)
		if kind != null:
			check_equal(kind.problems(), PackedStringArray(), "%s has no problems" % id)
			check_equal(kind.resource_path.get_file(), "%s.tres" % id, "%s is in its own file" % id)
	check(ids.size() <= MarksScript.MAX_KINDS, "the shader holds every kind")
	var named: int = 0
	for cue_id: StringName in registry.get_ids(&"cues"):
		var cue: CueBase = registry.get_resource(&"cues", cue_id) as CueBase
		for part: Dictionary in cue.parts:
			if StringName(part.get("part", "")) == &"mark":
				named += 1
				if not part.has("mark"):
					check(bool(part.get("cards", false)), "%s: a mark part with no mark takes its cards' marks" % cue_id)
					continue
				check(ids.has(StringName(part["mark"])), "%s names the mark '%s', which exists" % [cue_id, part["mark"]])
	check(named >= 3, "the blast, fireball, slam and quake cues leave marks (%d parts)" % named)
	for cue_id: StringName in [&"blast", &"hammer", &"nova", &"rune_burst", &"enemy_death", &"boss_death"]:
		var parts: Array[Dictionary] = (registry.get_resource(&"cues", cue_id) as CueBase).parts
		check(parts.any(func(p: Dictionary) -> bool: return StringName(p.get("part", "")) == &"mark"), "%s leaves a mark" % cue_id)
	var settling: int = 0
	for mote_id: StringName in registry.get_ids(&"motes"):
		var mote: MoteKind = registry.get_resource(&"motes", mote_id) as MoteKind
		if mote.settles != &"":
			settling += 1
			check(ids.has(mote.settles), "%s settles as the mark '%s', which exists" % [mote_id, mote.settles])
	check(settling >= 2, "the falling kinds settle (the chips, frost's flecks): %d" % settling)


func test_problems_name_what_is_wrong() -> void:
	var kind := _kind(&"broken")
	kind.form = "smear"
	kind.body_shade = "light"
	kind.edge_from = "sky"
	kind.look_ids = [&"no_such_look"] as Array[StringName]
	check_equal(kind.problems().size(), 4, "a form, a shade (light is not a mark's), a source and a look: %s" % [kind.problems()])
	var lip := _kind(&"lip")
	lip.form = "crack"
	lip.edge_shade = "light"
	check_equal(lip.problems(), PackedStringArray(), "a crack's edge (its lit lip) may be in its light (docs/STYLE.md: a floor's crack in its shadow or light)")
	lip.form = "blot"
	check_equal(lip.problems().size(), 1, "no other mark's edge: %s" % [lip.problems()])
	var ember := MoteKind.new()
	ember.id = &"ember"
	ember.look_layers = PackedInt32Array([1])
	ember.gravity = -10.0
	ember.settles = &"speck"
	check_equal(ember.problems().size(), 1, "a mote that rises never comes to rest, so it leaves no mark: %s" % [ember.problems()])
	var cue := CueBase.new()
	cue.id = &"broken"
	cue.parts = [{"part": &"mark"}, {"part": &"mark", "mark": &"scorch", "zoom": 2, "rot": &"spin", "radius": 0.0}]
	check_equal(cue.problems().size(), 4, "no mark; an unknown key, an unknown rot and a radius of 0: %s" % [cue.problems()])
	cue.parts = [{"part": &"mark", "mark": &"scorch", "reach": 0.9, "cards": true, "rot": &"aim"}, {"part": &"mark", "cards": true, "radius": 6.0}]
	check_equal(cue.problems(), PackedStringArray(), "fine mark parts (they take no flash; with cards the mark may be left out)")


func test_a_furrow_is_in_the_soils_colours() -> void:
	var furrow := _kind(&"dug")
	furrow.form = "gouge"
	furrow.body_from = "earth"
	check_equal(furrow.problems(), PackedStringArray(), "the soil is a source")
	var earth: PackedVector3Array = _layer([furrow] as Array[MarkKind]).shader_parameter(&"earth_ramp")
	var shadow: Color = Palette.shades_of(&"oil")[0]
	check(earth.size() == 3 and earth[2].is_equal_approx(Vector3(shadow.r, shadow.g, shadow.b)), "light, base and shadow, as the floor's: %s" % [earth])


func test_the_shader_is_handed_each_kinds_numbers() -> void:
	var crack := _kind(&"crack")
	crack.form = "crack"
	crack.rough = 0.7
	crack.lines = 6
	crack.edge_from = "floor"
	var broken := _kind(&"")
	var marks: MarksScript = _layer([_kind(&"first"), broken, crack])
	check_equal(marks.kinds().size(), 2, "a kind with problems is left out")
	var forms: PackedVector4Array = marks.shader_parameter(&"kind_form")
	var colours: PackedVector4Array = marks.shader_parameter(&"kind_colour")
	check_equal(forms.size(), MarksScript.MAX_KINDS, "room for every kind")
	check(forms[1].is_equal_approx(Vector4(1.0, 0.7, 0.5, 6.0)), "the crack's form, rough, fill and lines: %s" % [forms[1]])
	check_equal(colours[1], Vector4(0.0, 1.0, 0.0, 1.0), "its body and edge from the floor, both in shadow")
	check_equal(colours[0], Vector4(0.0, 1.0, 1.0, 1.0), "a default kind: the floor's shadow, the spell's shadow at its edge")
	var code: String = FileAccess.get_file_as_string("res://gameplay/feel/mark.gdshader")
	check(code.contains("uniform vec4 kind_form[%d];" % MarksScript.MAX_KINDS) and code.contains("uniform vec4 kind_colour[%d];" % MarksScript.MAX_KINDS), "the shader holds as many")
	for name: String in ["KIND_CODE", "SOURCE_CODE"]:
		check(code.contains("const float %s = %.1f;" % [name, float((MarksScript as GDScript).get_script_constant_map()[name])]), "the shader's %s is marks.gd's" % name)
	check(code.contains("const float EXACT_SOURCE = %.1f;" % float(MotesScript.EXACT_SOURCE)), "and its EXACT_SOURCE the motes'")
	check(code.contains("const float TABLE_SOURCE = %.1f;" % float(MotesScript.TABLE_SOURCE)), "and its TABLE_SOURCE")
	check(code.contains("const int MAX_KINDS = %d;" % MarksScript.MAX_KINDS), "and MAX_KINDS")
	for i in MarkKind.FORMS.size():
		check(code.contains("%d %s" % [i, MarkKind.FORMS[i]]), "the shader says form %d is %s" % [i, MarkKind.FORMS[i]])


func test_a_stamp_waits_for_the_frame_and_draws_once() -> void:
	var marks: MarksScript = _layer()
	check_equal(marks.layer_count(), 1, "a layer once it has a room")
	check(marks.viewport() == null and marks.sprite() == null and marks.batch() == null, "made at its first mark, not before")
	check_equal(marks.texture_bytes(), 0, "a room nobody marks holds no texels")
	check_equal(marks.layer_size(), Vector2i(704, 448), "as big as the room's bounds, in world pixels")
	check_equal(marks.origin(), BOUNDS.position, "from its corner")
	marks.step()
	marks.step()
	check(marks.viewport() == null, "frames with no mark make nothing")
	var renders: int = marks.renders
	marks.stamp(0, Vector2(100.4, 60.6), 20.0, 0.5, 2, Color("e0592f"))
	check_equal(marks.pending(), 1, "a stamp waits for the frame")
	check_equal(marks.renders, renders, "and renders nothing yet")
	var row: PackedFloat32Array = marks.pending_row(0)
	check_equal(Vector2(row[3], row[7]), Vector2(132.0, 93.0), "at its point in the layer, on a whole pixel")
	check_equal(row[0], 20.0, "its radius")
	check(is_equal_approx(row[4], 0.5), "its turn")
	check_equal(roundi(row[8] * MarksScript.KIND_CODE), 0, "its kind")
	check_equal(roundi(row[9] * MarksScript.SOURCE_CODE), 2, "its spell's source")
	check(Color(row[12], row[13], row[14]).is_equal_approx(Color("e0592f")), "and its core colour")
	marks.step()
	check(marks.viewport() != null and marks.sprite() != null and marks.batch() != null, "its first mark makes the tile it lands in")
	check_equal(marks.tile_count(0), 6, "the arena is 3 x 2 tiles")
	check_equal(marks.tiles_made(), 1, "and only that one is made")
	check_equal(marks.sprite().position, BOUNDS.position, "shown at its corner")
	check_equal(marks.sprite().z_index, marks.layer_z(), "at the layers' z")
	check_equal(marks.texture_bytes(), MarksScript.TILE * MarksScript.TILE * 4 * 4, "RGBA8 at 2x detail: one tile's 1 MB, not the arena's 5")
	check_equal(marks.viewport().render_target_clear_mode, SubViewport.CLEAR_MODE_ONCE, "a new layer is wiped at its first render")
	check_equal(marks.batch().multimesh.custom_aabb, BatchesScript.WORLD, "its batch is made by Batches (never culled)")
	check(marks.batch().get_parent() == marks.viewport(), "and draws into the layer")
	check_equal(marks.pending(), 0, "the frame takes it")
	check_equal(marks.drawn(), 1, "one stamp drawn")
	check_equal([marks.layer_drawn(0), marks.batch().multimesh.visible_instance_count], [1, 1], "the tile's batch draws it alone")
	check_equal(marks.renders, renders + 1, "in one render")
	check_equal(marks.viewport().render_target_update_mode, SubViewport.UPDATE_ONCE, "this frame only")
	marks.step()
	check_equal(marks.renders, renders + 1, "a frame with no stamps renders nothing")
	check_equal(marks.viewport().render_target_update_mode, SubViewport.UPDATE_DISABLED, "its viewport reads UPDATE_DISABLED")


## No mark is capped in size (the owner, 2026-11-09: no cue is): a stamp is as big as asked
## (it was 160 px round at most).
func test_a_huge_stamp_is_whole() -> void:
	var marks: MarksScript = _layer()
	marks.stamp(0, Vector2(300.0, 200.0), 420.0, 0.0, 0, Color.WHITE)
	check_equal(marks.pending_row(0)[0], 420.0, "its radius as asked")


func test_a_flood_waits_for_later_frames() -> void:
	var marks: MarksScript = _layer()
	for i in MarksScript.STAMPS_PER_FRAME + 10:
		marks.stamp(0, Vector2(i % 600, 100.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal(marks.drawn(), MarksScript.STAMPS_PER_FRAME, "a frame draws STAMPS_PER_FRAME")
	check(marks.layer_drawn(0) >= MarksScript.STAMPS_PER_FRAME, "into the tiles' batches (one across an edge in each)")
	check_equal(marks.pending(), 10, "the rest wait")
	marks.step()
	check_equal(marks.drawn(), 10, "and are drawn the next frame")
	for i in MarksScript.PENDING_MAX + 3:
		marks.stamp(0, Vector2(10.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	check_equal(marks.pending(), MarksScript.PENDING_MAX, "at most PENDING_MAX wait")
	check_equal(marks.left_out, 3, "the ones past it are counted")
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for frame in 20:
		for i in 300:
			marks.stamp(0, Vector2(i, frame), 4.0, 0.0, 0, Color.WHITE)
		marks.step()
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "nothing is made while stamping")


func test_a_new_room_wipes_the_layer() -> void:
	var marks: MarksScript = _layer()
	marks.stamp(0, Vector2(10.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	marks.stamp(0, Vector2(20.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	var viewport: SubViewport = marks.viewport()
	marks.enter(BOUNDS, null, 8.0)
	check(marks.viewport() == viewport, "the same size: the same viewport")
	check_equal(marks.pending(), 0, "the waiting stamps go")
	check_equal(marks.drawn(), 0, "the wipe draws no stamp again")
	check_equal(viewport.render_target_clear_mode, SubViewport.CLEAR_MODE_ONCE, "it is cleared once")
	check_equal(viewport.render_target_update_mode, SubViewport.UPDATE_ONCE, "in one render")
	marks.enter(Rect2(0.0, 0.0, 1344.0, 784.0), null, 8.0)
	check_equal(marks.layer_size(), Vector2i(1344, 784), "a bigger room: a bigger layer (about 4.2 MB)")
	marks.enter(Rect2(0.0, 0.0, 9000.0, 300.0), null, 8.0)
	check_equal(marks.layer_size(), Vector2i(MarksScript.MAX_SIDE, 300), "at most MAX_SIDE across")


func test_a_wave_washes_the_marks_it_covers_away() -> void:
	var marks: MarksScript = _layer()
	marks.stamp(0, Vector2(10.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	marks.wash(Rect2(BOUNDS.position, BOUNDS.size * Vector2(0.3, 1.0)))
	marks.step_washed(MarksScript.WASHES)
	check(marks.sprite().visible, "a wave over a corner leaves them")
	marks.wash(BOUNDS)
	marks.step_washed(MarksScript.WASHES * 0.5)
	check(marks.sprite().visible and absf(marks.sprite().modulate.a - 0.5) < 0.01, "they fade, never in a jump (%.2f)" % marks.sprite().modulate.a)
	marks.step_washed(MarksScript.WASHES)
	check(not marks.sprite().visible, "and are gone")
	check_equal(marks.sprite().modulate.a, 1.0, "the next mark is whole")
	marks.stamp(0, Vector2(10.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	marks.wash(BOUNDS)
	marks.step_washed(MarksScript.WASHES * 0.5)
	marks.enter(BOUNDS, null, 8.0)
	check_equal(marks.sprite().modulate.a, 1.0, "nor is a room entered as they fade left faded")


func test_water_takes_no_mark() -> void:
	var marks: MarksScript = _layer()
	marks.water_at = func(at: Vector2) -> bool: return at.x < 100.0
	marks.stamp(0, Vector2(50.0, 50.0), 4.0, 0.0, 0, Color.WHITE)
	check_equal(marks.pending(), 0, "none on the water")
	marks.stamp(0, Vector2(150.0, 50.0), 4.0, 0.0, 0, Color.WHITE)
	check_equal(marks.pending(), 1, "one on the sand")


func test_the_walls_clip_the_marks() -> void:
	var projectiles: ProjectilesScript = own(ProjectilesScript.new()) as ProjectilesScript
	projectiles.set_bounds(BOUNDS)
	projectiles.set_walls([TOP_WALL] as Array[Rect2])
	check_equal(projectiles.bounds(), BOUNDS, "the manager's bounds")
	var walls: Image = projectiles.wall_image()
	check_equal(walls.get_size(), Vector2i(88, 56), "a pixel a wall cell over the bounds")
	check(walls.get_pixel(4, 4).r > 0.5, "the top wall is white")
	check(walls.get_pixel(4, 3).r < 0.5 and walls.get_pixel(4, 8).r < 0.5, "above it (the margin) and under it is open")
	var marks: MarksScript = _layer()
	marks.enter(projectiles.bounds(), walls, ProjectilesScript.WALL_CELL)
	check(marks.shader_parameter(&"floor_mask") is Texture2D, "the shader reads the walls")
	check_equal(marks.shader_parameter(&"mask_size"), Vector2(88.0, 56.0), "its size in cells")
	check_equal(marks.shader_parameter(&"mask_cell"), ProjectilesScript.WALL_CELL, "and a cell's pixels")


func test_a_new_floor_flash_draws_over_the_marks_left_before() -> void:
	# The owner, 2026-11-08: the debris a slam leaves drew over the next slam's strike. The floor
	# flashes and the mark layer share a z, so the later in the tree draws on top: the flashes.
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	# The layers' sprites are the mark node's children, made at a room's first mark.
	check_equal(feel._floor_node.z_index, feel.marks().layer_z(), "one z")
	check(feel._floor_node.is_greater_than(feel.marks()), "the floor flashes after the marks in the tree")
	feel.set_floor_marks(false)
	feel.set_floor_marks(true)
	check(feel._floor_node.is_greater_than(feel.marks()), "and after a mark layer made again (the setting turned back on)")


func test_a_cue_stamps_its_mark_as_big_as_its_reach() -> void:
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	var marks: MarksScript = feel.marks()
	check(marks != null, "Feel has a mark layer")
	if marks == null:
		return
	check_equal(marks.layer_size(), Vector2i(704, 448), "fitted to the room it entered")
	check(marks.shader_parameter(&"mask_size") == Vector2(88.0, 56.0), "with its walls")
	var floor_ramp: PackedVector3Array = marks.shader_parameter(&"floor_ramp")
	check_equal(marks.shader_parameter(&"floor_known"), 1.0, "and its floor's colours")
	# The antechamber's ground is large art drawn from a shape, so it names its floor's colours
	# (crypt rework, rule 9; `RoomBase.floor_mark_colors`) instead of having them sampled.
	var shadow: Color = (registry.get_resource(&"rooms", ARENA) as RoomBase).floor_colors()[2]
	check(shadow.is_equal_approx(Color("322b2a")), "the crypt floor's shadow is its own stone's dark, the joints' colour: %s" % [shadow])
	check(Color(floor_ramp[2].x, floor_ramp[2].y, floor_ramp[2].z).is_equal_approx(Color(shadow.r, shadow.g, shadow.b)), "the crypt floor's shadow, as the room names it: %s" % [floor_ramp[2]])
	var blast: CueBase = feel.cue_of(&"blast")
	var part: Dictionary = {}
	for p: Dictionary in blast.parts:
		if StringName(p.get("part", "")) == &"mark":
			part = p
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0)
	check_equal(marks.pending(), 1, "a blast queues one stamp")
	var row: PackedFloat32Array = marks.pending_row(0)
	check_equal(Vector2(row[3], row[7]), Vector2(232.0, 182.0), "where it went off")
	check_equal(row[0], roundf(40.0 * float(part["reach"])), "its size times the part's reach")
	check_equal(roundi(row[8] * MarksScript.KIND_CODE), marks.kind_index(&"scorch"), "a scorch")
	feel.step(0.016)
	check_equal(marks.pending(), 0, "Feel's frame draws it")
	check_equal(marks.drawn(), 1, "in the batch")
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0, Color("4fd6dc"), FROST_LOOK)
	check_equal(roundi(marks.pending_row(0)[8] * MarksScript.KIND_CODE), marks.kind_index(&"frost"), "a frost blast leaves frost (its cards' mark)")
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0, Color("e0592f"), FIRE_LOOK)
	check_equal(roundi(marks.pending_row(1)[8] * MarksScript.KIND_CODE), marks.kind_index(&"scorch"), "a fire blast: fire has no mark, so the scorch")
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0, Color("4fd6dc"), FROST_LOOK)
	check_equal(roundi(marks.pending_row(2)[8] * MarksScript.KIND_CODE), marks.kind_index(&"crack"), "a slam cracks the floor whatever its cards")
	check_equal(marks.pending(), 3, "one stamp a cue")
	feel.play_cue(&"heal", 0, Vector2(300.0, 150.0))
	check_equal(marks.pending(), 3, "a cue with no mark part stamps nothing")
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0, Color("f4e04d"), LIGHTNING_LOOK)
	check_equal(roundi(marks.pending_row(3)[8] * MarksScript.KIND_CODE), marks.kind_index(&"char"), "a lightning blast leaves char")
	# A dash's landing (S5) names no mark: only its cards' marks.
	feel.play_cue(&"dash_land", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 1.0, Color("e0592f"), FIRE_LOOK)
	check_equal(marks.pending(), 4, "a fire dash lands leaving nothing (fire has no mark)")
	feel.play_cue(&"dash_land", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 1.0, Color("4fd6dc"), FROST_LOOK)
	check_equal(marks.pending(), 5, "a frost dash lands on frost")
	check_equal(roundi(marks.pending_row(4)[8] * MarksScript.KIND_CODE), marks.kind_index(&"frost"), "its cards' mark")
	check_equal(marks.pending_row(4)[0], 6.0, "as big as the part's radius")
	feel.get("_spectacle").set("water_at", func(at: Vector2) -> bool: return at.x < 250.0)
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0)
	check_equal(marks.pending(), 5, "over water it leaves none")
	feel.play_cue(&"blast", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 40.0)
	check_equal(marks.pending(), 6, "and on the dry floor by it, one")


func test_the_other_marks_come_from_their_cues() -> void:
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	var marks: MarksScript = feel.marks()
	feel.play_cue(&"nova", 0, Vector2(300.0, 150.0))
	check_equal(roundi(marks.pending_row(0)[8] * MarksScript.KIND_CODE), marks.kind_index(&"burn_ring"), "a nova burns a ring round its caster")
	var rune: CarrierCard = registry.get_resource(&"spells", &"rune") as CarrierCard
	check_equal(rune.impact_cue, &"rune_burst", "a rune's impact plays rune_burst")
	feel.play_cue(&"rune_burst", 0, Vector2(300.0, 150.0), Vector2.RIGHT, rune.radius)
	check_equal(roundi(marks.pending_row(1)[8] * MarksScript.KIND_CODE), marks.kind_index(&"rune_scar"), "which leaves a rune's scar")
	check_equal(marks.pending_row(1)[0], roundf(rune.radius), "as big as the rune")
	feel.play_cue(&"enemy_death", 0, Vector2(300.0, 150.0))
	var row: PackedFloat32Array = marks.pending_row(2)
	check_equal(roundi(row[8] * MarksScript.KIND_CODE), marks.kind_index(&"ichor"), "a death leaves ichor")
	var surface: int = roundi(row[10] * MarksScript.SOURCE_CODE)
	check(surface >= MotesScript.TABLE_SOURCE, "in the colours of a surface, a row of the ramp table: %d" % surface)
	check(marks.shader_parameter(&"ramp_table") is Texture2D and marks.shader_parameter(&"table_rows") == float(RampTableScript.ROWS), "which the marks read")
	var ichor: MarkKind = marks.kinds()[marks.kind_index(&"ichor")]
	check(ichor.body_from == "surface" and ichor.edge_from == "surface", "ichor is all the surface's colours (the body's own art, not blood)")


func _settling_pair(kinds: Array[MoteKind]) -> Array:
	var speck := _kind(&"speck")
	speck.form = "speck"
	speck.body_from = "spell"
	var marks: MarksScript = _layer([_kind(&"scorch"), speck])
	var motes: MotesScript = own(MotesScript.new(4096, 0, kinds)) as MotesScript
	root.add_child(motes)
	motes.settle_into(marks)
	motes.step(0.0)
	marks.step(0.0)
	return [motes, marks]


func test_a_settled_mote_leaves_its_mark_where_it_rests() -> void:
	var chip: MoteKind = registry.get_resource(&"motes", &"chip") as MoteKind
	var ember: MoteKind = registry.get_resource(&"motes", &"ember") as MoteKind
	check_equal(chip.settles, &"speck", "a chip settles as a speck")
	var pair: Array = _settling_pair([chip, ember] as Array[MoteKind])
	var motes: MotesScript = pair[0]
	var marks: MarksScript = pair[1]
	check_equal(motes.settle_mark(0), marks.kind_index(&"speck"), "the chips' mark is the layer's speck")
	check_equal(motes.settle_mark(1), -1, "an ember leaves none")
	var source: int = motes.table_source(PackedColorArray([Color("c8c3b4"), Color("8a8577"), Color("4e4a42")]))
	motes.throw(1, Vector2(200.0, 150.0), Vector2.RIGHT, 2, Color.WHITE, 3.0)
	check_equal(marks.settling(), 0, "embers rise: nothing settles")
	var first: int = motes.next_row()
	motes.throw(0, Vector2(200.0, 150.0), Vector2.RIGHT, source, Color.WHITE, 2.0)
	var thrown: int = motes.next_row() - first
	var lands: Array[Vector3] = []
	for row in range(first, first + thrown):
		var land: Vector3 = motes.mote_land(row)
		if land.z != INF:
			lands.append(land)
	check(thrown > 0 and lands.size() > 0, "chips are thrown (%d) and come to rest (%d)" % [thrown, lands.size()])
	check_equal(marks.settling(), lands.size(), "each one that rests in its life waits for its time")
	var found: Dictionary = {}
	var t: float = 0.0
	while t < MotesScript.LIFE_MAX + 0.5:
		t += 1.0 / 60.0
		marks.settle_due(t)
		for n in marks.pending():
			var row: PackedFloat32Array = marks.pending_row(n)
			var at := Vector2(row[3], row[7]) + marks.origin()
			found[at] = found.get(at, 0) + 1
			var match_land: bool = false
			for land in lands:
				if Vector2(land.x, land.y).floor() == at and t >= land.z and t <= land.z + MarksScript.SETTLE_SLOT + 1.0 / 60.0 + 0.0001:
					match_land = true
			check(match_land, "a speck at %s at %.3f s: where a chip rests, once it does, at most a slot later" % [at, t])
			check_equal(row[0], 1.0, "one pixel")
			check_equal(roundi(row[8] * MarksScript.KIND_CODE), marks.kind_index(&"speck"), "a speck")
			check_equal(roundi(row[9] * MarksScript.SOURCE_CODE), source, "in the chip's own colours")
		marks.step()
	var stamped: int = 0
	for at: Vector2 in found:
		stamped += found[at]
	check_equal(stamped, lands.size(), "every chip that rests leaves one speck")
	check_equal(marks.settling(), 0, "and none waits")
	check_equal(marks.settles_faded, 0, "none faded")


func test_settled_motes_are_capped_a_frame() -> void:
	var pair: Array = _settling_pair([registry.get_resource(&"motes", &"chip") as MoteKind] as Array[MoteKind])
	var marks: MarksScript = pair[1]
	for i in MarksScript.SETTLE_SLOT_ROWS + 5:
		marks.settle(1, Vector2(i % 600, 100.0), 0.5, 2, Color.WHITE)
	check_equal(marks.settling(), MarksScript.SETTLE_SLOT_ROWS, "a slot holds SETTLE_SLOT_ROWS")
	check_equal(marks.settles_faded, 5, "the rest fade")
	for slot in 3:
		for i in 200:
			marks.settle(1, Vector2(i, 200.0 + slot), (30.5 + slot) * MarksScript.SETTLE_SLOT, 2, Color.WHITE)
	marks.settle_due(0.6)
	check_equal(marks.pending(), MarksScript.SETTLE_SLOT_ROWS, "a frame stamps what is due")
	marks.step()
	marks.settle_due(2.0)
	check_equal(marks.pending(), MarksScript.SETTLED_PER_FRAME, "at most SETTLED_PER_FRAME a frame")
	check_equal(marks.settles_faded, 5 + 600 - MarksScript.SETTLED_PER_FRAME, "the rest fade with their motes")
	check_equal(marks.settling(), 0, "and none waits")
	marks.settle(1, Vector2(10.0, 10.0), 0.1, 2, Color.WHITE)
	marks.settle_due(2.1)
	check_equal(marks.pending(), MarksScript.SETTLED_PER_FRAME + 1, "one already due is stamped at the next frame")
	marks.settle(1, Vector2(10.0, 10.0), 3.0, 2, Color.WHITE)
	marks.enter(BOUNDS, null, 8.0)
	check_equal(marks.settling(), 0, "a new room: the waiting motes go")
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for frame in 30:
		for i in 100:
			marks.settle(1, Vector2(i, frame), 2.2 + frame * 0.02, 2, Color.WHITE)
		marks.step(2.2 + frame * 0.02)
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "nothing is made while settling")


func test_feel_links_settled_motes_to_the_settings() -> void:
	var pair: Array = _feel()
	var bus: EventsScript = pair[0]
	var feel: FeelScript = pair[1]
	feel.set_mote_cap(8192)
	var chip: int = feel.motes().kind_index(&"chip")
	check_equal(feel.motes().settle_mark(chip), feel.marks().kind_index(&"speck"), "Feel's chips settle into its layer")
	feel.step(0.016)
	feel.step(0.016)
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0)
	check(feel.marks().settling() > 0, "a slam's chips wait to settle: %d" % feel.marks().settling())
	for i in 300:
		feel.step(0.016)
	check_equal(feel.marks().settling(), 0, "and are stamped as Feel's clock passes")
	bus.floor_marks_changed.emit(false)
	check_equal(feel.motes().settle_mark(chip), -1, "floor marks off: nothing settles")
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0)
	bus.floor_marks_changed.emit(true)
	check_equal(feel.motes().settle_mark(chip), feel.marks().kind_index(&"speck"), "on again: linked again")
	feel.set_mote_cap(MoteCap.STOPS[0])
	check_equal(feel.motes().settle_mark(chip), feel.marks().kind_index(&"speck"), "a new ring (the Minimal one): linked to the layer")


func test_a_new_room_and_the_setting() -> void:
	var pair: Array = _feel()
	var bus: EventsScript = pair[0]
	var feel: FeelScript = pair[1]
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0)
	feel.step(0.016)
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0)
	bus.room_entered.emit(ARENA, 0)
	check_equal(feel.marks().pending(), 0, "a new room: the marks so far go")
	var tiles: Array[SubViewport] = feel.marks().tile_viewports()
	check(not tiles.is_empty() and tiles.all(func(v: SubViewport) -> bool: return v.render_target_clear_mode == SubViewport.CLEAR_MODE_ONCE), "the layer's tiles are wiped")
	bus.floor_marks_changed.emit(false)
	check(feel.marks() == null and not feel.floor_marks, "off: no layer")
	# Only the mark layer's nodes: spell light has a viewport of its own under Feel, and the damage
	# numbers their glyph sheets.
	check(feel.find_child("Marks", true, false) == null and feel.find_children("*", "SubViewport", true, false).all(func(n: Node) -> bool: return (feel.light() != null and feel.light().is_ancestor_of(n)) or feel.damage_numbers().is_ancestor_of(n)), "and no nodes")
	feel.play_cue(&"hammer", 0, Vector2(300.0, 150.0), Vector2.RIGHT, 30.0)
	feel.step(0.016)
	bus.floor_marks_changed.emit(true)
	check(feel.marks() != null and feel.marks().layer_size() == Vector2i(704, 448), "on again: a layer fitted to the room")
	check_equal(feel.marks().pending(), 0, "with nothing from while it was off")


func test_the_layer_lies_on_the_floor_under_every_body() -> void:
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	var z: int = feel.marks().layer_z()
	check_equal(z, FeelScript.MARK_Z, "at MARK_Z")
	check(z > RoomBase.FLOOR_Z, "over the room's floor")
	check(z < 0, "under the bodies (wizards and enemies at 0)")
	check(z < FeelScript.MOTE_Z, "under the motes")
	check_equal(FeelScript.FLOOR_Z, z, "with Feel's floor flashes (a slam's strike, a quake's cracks), on the floor under the bodies")
	for room_id: StringName in registry.get_ids(&"rooms"):
		var room: RoomBase = registry.get_resource(&"rooms", room_id) as RoomBase
		var layout: Node = room.scene.instantiate()
		var floor_sprite: Sprite2D = layout.get_node_or_null("Floor") as Sprite2D
		check(floor_sprite != null and floor_sprite.z_index == RoomBase.FLOOR_Z, "%s's floor is at RoomBase.FLOOR_Z, under the marks" % room_id)
		layout.free()
		check_equal(room.floor_colors().size(), 3, "%s's floor colours are sampled from its art" % room_id)


## Ground cover GC3: the cover lies at the marks' z, before their layer in the tree (at one z the later
## node draws on top), so the marks lie over the cover and every body over both.
func test_the_marks_lie_over_the_ground_cover() -> void:
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	var cover: Node2D = feel.cover()
	check(cover != null, "Feel has its cover")
	check_equal(cover.z_index, feel.marks().layer_z(), "the cover is at the marks' z")
	check(cover.z_index > RoomBase.FLOOR_Z and cover.z_index < 0, "over the room's floor and under the bodies")
	check(feel.marks().is_greater_than(cover), "the marks' layers come after the cover in the tree: drawn over it")
	feel.set_floor_marks(false)
	feel.set_floor_marks(true)
	check(feel.marks().is_greater_than(cover), "and so do layers made again by the setting")


func test_a_rooms_floor_colours_can_be_set() -> void:
	var room := RoomBase.new()
	check_equal(room.floor_colors(), PackedColorArray(), "no art, no colours")
	room.floor_mark_colors = PackedColorArray([Color("2b2840"), Color("7a7694")])
	check_equal(room.floor_colors(), PackedColorArray([Color("7a7694"), Color("7a7694"), Color("2b2840")]), "set: lightest first, three shades")


func test_off_from_the_start_makes_nothing() -> void:
	var probe: FeelScript = own(FeelScript.new()) as FeelScript
	check_equal(probe.floor_marks, FloorMarks.default_on(), "the platform's default")
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	feel.set_floor_marks(false)
	feel.play_cue(&"blast", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 40.0)
	feel.step(0.016)
	check(feel.marks() == null, "no layer, and a cue's mark part does nothing")


func test_a_rooms_first_frame_can_settle_motes() -> void:
	var marks: MarksScript = own(MarksScript.new(-1, [_kind(&"speck")] as Array[MarkKind])) as MarksScript
	root.add_child(marks)
	marks.step(1.0)
	marks.enter(BOUNDS, null, 8.0)
	marks.settle(0, Vector2(100.0, 100.0), 1.5, 2, Color.WHITE)
	check_equal(marks.settling(), 1, "the clock was learnt before the room: a mote thrown as it is entered settles")
	marks.step(1.6)
	check_equal(marks.drawn(), 1, "and is stamped once it rests")


## The specks a pool's settling motes leave, over the clock from 0 to past their lives: each
## stamped one's point and the time it was stamped.
func _stamped_over_time(marks: MarksScript) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var t: float = 0.0
	while t < MotesScript.LIFE_MAX + 0.5:
		t += 1.0 / 60.0
		marks.settle_due(t)
		for n in marks.pending():
			var row: PackedFloat32Array = marks.pending_row(n)
			var at := Vector2(row[3], row[7]) + marks.origin()
			found.append(Vector3(at.x, at.y, t))
		marks.step()
	return found


## A kind that sways (wobble) or glides with no drag rests where `mote_land` says, as a chip does:
## the settled marks use the very sum the flight does.
func test_swaying_and_dragless_kinds_settle_where_they_rest() -> void:
	var sway := MoteKind.new()
	sway.id = &"sway"
	sway.surface = true
	sway.settles = &"speck"
	sway.gravity = 300.0
	sway.drag = 1.5
	sway.bounce = 0.4
	sway.wobble = 4.0
	sway.wobble_rate = 9.0
	var glide := MoteKind.new()
	glide.id = &"glide"
	glide.surface = true
	glide.settles = &"speck"
	glide.gravity = 300.0
	glide.drag = 0.0
	glide.bounce = 0.2
	var pair: Array = _settling_pair([sway, glide] as Array[MoteKind])
	var motes: MotesScript = pair[0]
	var marks: MarksScript = pair[1]
	var lands: Array[Vector3] = []
	for k in 2:
		var first: int = motes.next_row()
		motes.burst(k, Vector2(200.0 + 100.0 * k, 150.0), Vector2.RIGHT, 6, Vector2(20.0, 60.0), 120.0, Vector2(10.0, 50.0), Vector2(2.0, 3.0), 2, Color.WHITE, 4.0)
		for row in range(first, motes.next_row()):
			var land: Vector3 = motes.mote_land(row)
			check(land.z != INF, "row %d rests in its life" % row)
			lands.append(land)
	var stamped: Array[Vector3] = _stamped_over_time(marks)
	check_equal(stamped.size(), lands.size(), "one speck a mote")
	for land in lands:
		var match_land: bool = false
		for at in stamped:
			if Vector2(at.x, at.y) == Vector2(land.x, land.y).floor() and at.z >= land.z and at.z <= land.z + MarksScript.SETTLE_SLOT + 1.0 / 60.0 + 0.0001:
				match_land = true
		check(match_land, "a speck where the mote rests (%s), once it does" % land)


## A trail's motes settle as any other's (one rule: a kind that settles leaves its mark however it
## was thrown), so a frost bolt's trail leaves specks where its flecks come to rest.
func test_a_trails_settling_motes_leave_their_marks() -> void:
	var fleck: MoteKind = registry.get_resource(&"motes", &"fleck") as MoteKind
	check_equal(fleck.settles, &"speck", "frost's flecks settle")
	var pair: Array = _settling_pair([fleck] as Array[MoteKind])
	var motes: MotesScript = pair[0]
	var marks: MarksScript = pair[1]
	var given := PackedFloat32Array()
	given.resize(4 * MotesScript.BIRTH_STRIDE)
	for n in 4:
		var b: int = n * MotesScript.BIRTH_STRIDE
		given[b + ProjectilesScript.SPARK_X] = 100.0 + 40.0 * n
		given[b + ProjectilesScript.SPARK_Y] = 120.0
		given[b + ProjectilesScript.SPARK_BACK_X] = -1.0
		given[b + ProjectilesScript.SPARK_KIND] = float(fleck.look_layers[0])
		given[b + ProjectilesScript.SPARK_LOOK] = float(FROST_LOOK)
		given[b + ProjectilesScript.SPARK_CORE] = 0.6
		given[b + ProjectilesScript.SPARK_CORE + 1] = 0.8
		given[b + ProjectilesScript.SPARK_CORE + 2] = 1.0
	motes.give_off(given, 4)
	var resting: int = 0
	for row in 4:
		if motes.mote_land(row).z != INF:
			resting += 1
	check(resting > 0, "the flecks come to rest in their lives: %d" % resting)
	check_equal(marks.settling(), resting, "and each waits to leave its speck")
	check_equal(_stamped_over_time(marks).size(), resting, "then leaves it")


## A mote the ring writes over before it rests leaves no mark (on the web's small ring a storm
## wraps it in under half a second): its settle carries its serial, and the motes tell the layer
## which are gone.
func test_a_mote_written_over_before_it_rests_leaves_no_mark() -> void:
	var marks: MarksScript = _layer([_kind(&"speck")])
	marks.step(0.0)
	marks.settle(0, Vector2(10.0, 10.0), 0.2, 2, Color.WHITE, 5)
	marks.settle(0, Vector2(12.0, 10.0), 0.2, 2, Color.WHITE, 12)
	marks.settle(0, Vector2(14.0, 10.0), 0.2, 2, Color.WHITE)
	marks.forget_settles_before(10)
	marks.settle_due(0.5)
	check_equal(marks.pending(), 2, "the overwritten one fades; a later one and one with no serial are stamped")
	check_equal(marks.settles_faded, 1, "counted as faded")

	var chip: MoteKind = registry.get_resource(&"motes", &"chip") as MoteKind
	var ember: MoteKind = registry.get_resource(&"motes", &"ember") as MoteKind
	var speck := _kind(&"speck")
	speck.form = "speck"
	var layer: MarksScript = _layer([speck])
	var small: MotesScript = own(MotesScript.new(MotesScript.CHUNK, 0, [chip, ember] as Array[MoteKind])) as MotesScript
	root.add_child(small)
	small.settle_into(layer)
	small.step(0.0)
	layer.step(0.0)
	small.burst(0, Vector2(200.0, 150.0), Vector2.RIGHT, 8, chip.speed, chip.spread, chip.up, chip.life, 2, Color.WHITE, chip.height)
	check_equal(layer.settling(), 8, "eight chips wait to settle")
	# The ring (one chunk) is written over by embers before the chips rest.
	var t: float = 0.0
	for frame in 5:
		t += 1.0 / 60.0
		small.step(t)
		small.burst(1, Vector2(400.0, 150.0), Vector2.RIGHT, 250, ember.speed, ember.spread, ember.up, ember.life, 2, Color.WHITE, ember.height)
	small.step(t)
	check_equal(_stamped_over_time(layer).size(), 0, "none of the written-over chips leaves a speck")


## A biome (the performance pass, 2026-11-20): a layer a place of the grid, each its place's size
## however wide the world (no 4,096 px cap), a view drawing only the rooms it shows; a stamp across a
## mouth is drawn into both rooms' layers, each masked to the floor its own place holds.
func test_a_biome_has_a_layer_a_room() -> void:
	var marks: MarksScript = own(MarksScript.new(-1, [_kind(&"scorch")] as Array[MarkKind])) as MarksScript
	root.add_child(marks)
	var world := Rect2(-64.0, -64.0, 9000.0, 1200.0)
	var grid := RoomGrid.new()
	grid.size_to(world)
	grid.add_place(Rect2(0.0, 0.0, 640.0, 384.0))
	grid.add_place(Rect2(704.0, 0.0, 640.0, 384.0))
	grid.add_place(Rect2(624.0, 160.0, 96.0, 64.0), true)
	grid.add_place(Rect2(8000.0, 640.0, 640.0, 384.0))
	marks.enter_places(world, grid.wall_image(true), 8.0, grid)
	check_equal(marks.layer_count(), 4, "a layer a place")
	for k in 4:
		check(marks.layer_rect(k).encloses(grid.place_rect(k)), "layer %d covers its place (%s)" % [k, marks.layer_rect(k)])
		check(marks.layer_rect(k).size.x <= grid.place_rect(k).size.x + 8.0, "and no more than a square past it")
	check(marks.layer_rect(3).end.x > float(MarksScript.MAX_SIDE), "a room past MAX_SIDE px has its marks")
	check_equal(marks.layers_made(), 0, "no layer is made before its first mark")
	check_equal(marks.texture_bytes(), 0, "so a biome nobody has marked holds no texels")
	# A scorch on the mouth reaches both rooms and the bridge; one far off only its own room.
	marks.stamp(0, Vector2(672.0, 192.0), 40.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal(marks.layers_made(), 3, "the mouth's scorch makes the layers it reaches")
	check_equal(marks.tiles_made(3), 0, "the far room's waits for a mark of its own")
	check(marks.layer_material(3).get_shader_parameter(&"floor_mask") == null, "and so does its mask (open-world OW10c: made with its layer)")
	check(marks.layer_material(0).get_shader_parameter(&"floor_mask") is Texture2D, "a layer made has its mask")
	# The left room's last column of tiles (128 px across, its 640 cut at 512), the right room's first
	# tile and the bridge's one.
	check_equal(marks.texture_bytes(), (128 * 256 + 256 * 256 + 96 * 64) * 4 * 4, "the marked tiles' texels only")
	marks.step()
	marks.stamp(0, Vector2(672.0, 192.0), 40.0, 0.0, 0, Color.WHITE)
	marks.stamp(0, Vector2(8300.0, 800.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	for k in 4:
		for t in marks.tile_count(k):
			if marks.tile_sprite(k, t) != null:
				check_equal(marks.tile_sprite(k, t).position, marks.tile_rect(k, t).position, "layer %d's tile %d shown at its corner" % [k, t])
	check_equal(marks.texture_bytes(), (128 * 256 + 256 * 256 * 2 + 96 * 64) * 4 * 4, "the marked tiles' texels only, not the rooms' or the world's")
	check_equal([marks.layer_drawn(0), marks.layer_drawn(1), marks.layer_drawn(2), marks.layer_drawn(3)], [1, 1, 1, 1], "the mouth's scorch in three layers, the far one in its own")
	check_equal(marks.tile_viewport(3, marks.tile_at(3, Vector2(8300.0, 800.0))).render_target_update_mode, SubViewport.UPDATE_ONCE, "each tile with a stamp renders")
	marks.step()
	marks.stamp(0, Vector2(100.0, 100.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal([marks.layer_drawn(0), marks.tile_viewport(1, 0).render_target_update_mode], [1, SubViewport.UPDATE_DISABLED], "a stamp in one room renders that room's tile alone")
	# Each layer masks the floor its place does not hold: the bridge's square over the room's lip.
	var mask: Image = (marks.layer_material(0).get_shader_parameter(&"floor_mask") as Texture2D).get_image()
	var cell: float = 8.0
	var corner: Vector2 = marks.layer_rect(0).position
	var at_room: Vector2i = Vector2i(((Vector2(100.0, 100.0) - corner) / cell).floor())
	var at_bridge: Vector2i = Vector2i(((Vector2(636.0, 192.0) - corner) / cell).floor())
	check(mask.get_pixelv(at_room).r < 0.5, "the room's own floor takes marks")
	check_equal(grid.place_at(Vector2(636.0, 192.0)), 2, "the bridge holds its lip over the room")
	check(mask.get_pixelv(at_bridge).r > 0.5, "so the room's layer leaves it to the bridge's")
	marks.enter(BOUNDS, null, 8.0)
	check_equal(marks.layer_count(), 1, "a room of its own again: one layer")
	check_equal(marks.layer_size(), Vector2i(704, 448), "its bounds'")


## ART3: the layer is drawn at the art's detail: DETAIL texels a world pixel each way, its canvas
## scaled so the stamps are placed in world pixels, shown at 1 / DETAIL over exactly the room, and
## the shader works its shapes out at the middle of each art pixel.
func test_the_layer_is_at_the_arts_detail() -> void:
	var marks: MarksScript = _layer()
	marks.stamp(0, Vector2(10.0, 10.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal(MarksScript.DETAIL, ArtDetail.DETAIL, "the art's detail")
	check_equal(marks.viewport().size, Vector2i(MarksScript.TILE, MarksScript.TILE) * ArtDetail.DETAIL, "a tile: DETAIL texels a world pixel")
	check_equal(marks.viewport().canvas_transform, Transform2D.IDENTITY.scaled(Vector2(2.0, 2.0)), "its canvas in world pixels")
	check_equal(marks.sprite().scale, Vector2(0.5, 0.5), "shown at half size")
	check(MarksScript.TILE * MarksScript.DETAIL <= 4096, "no tile past 4,096 texels (every renderer's textures)")
	var code: String = FileAccess.get_file_as_string("res://gameplay/feel/mark.gdshader")
	check(code.contains("vec2 art = floor(k_px * ART_DETAIL);"), "its pixels are art pixels")
	check(not code.contains("floor(k_px);"), "never a world pixel")


## The orchestrator's decision of 2026-11-27 (ART3 part 4): a layer is made at its place's first mark,
## a layer hidden before it is made is made hidden, and a new biome frees the last one's layers.
func test_layers_are_made_at_their_first_mark_and_freed_with_their_biome() -> void:
	var marks: MarksScript = own(MarksScript.new(-1, [_kind(&"scorch")] as Array[MarkKind])) as MarksScript
	root.add_child(marks)
	var world := Rect2(-64.0, -64.0, 2000.0, 600.0)
	var grid := RoomGrid.new()
	grid.size_to(world)
	grid.add_place(Rect2(0.0, 0.0, 640.0, 384.0))
	grid.add_place(Rect2(800.0, 0.0, 640.0, 384.0))
	marks.enter_places(world, grid.wall_image(true), 8.0, grid)
	marks.set_layer_shown(1, false)
	check(not marks.layer_shown(1) and marks.layer_shown(0), "a layer not made yet keeps its shown setting")
	marks.stamp(0, Vector2(1100.0, 100.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	var t: int = marks.tile_at(1, Vector2(1100.0, 100.0))
	check_equal([marks.tiles_made(0), marks.tiles_made(1), t], [0, 1, 1], "only the marked room's marked tile is made")
	check(not marks.tile_sprite(1, t).visible, "made hidden, as it was set")
	check_equal(marks.tile_viewport(1, t).canvas_transform, Transform2D.IDENTITY.scaled(Vector2(2.0, 2.0)).translated(Vector2(-MarksScript.TILE * 2.0, 0.0)), "its canvas in the layer's world pixels, moved by its corner")
	marks.set_layer_shown(1, true)
	check(marks.tile_sprite(1, t).visible, "shown again with its layer")
	marks.enter_places(world, grid.wall_image(true), 8.0, grid)
	check_equal(marks.layers_made(), 0, "a new biome frees the last one's layers")
	check(marks.layer_shown(1), "and shows every room again")


## A world's many layers (the performance pass of 2026-12-13): a frame walks only the tiles it has
## work on (a stamp, a render asked, one to switch off), never every place's; a stamp asks only the
## layers by its square of the world and is drawn into each it reaches, as before.
func test_a_frame_walks_the_busy_layers_alone() -> void:
	var marks: MarksScript = own(MarksScript.new(-1, [_kind(&"scorch")] as Array[MarkKind])) as MarksScript
	root.add_child(marks)
	var world := Rect2(-64.0, -64.0, 40 * 1100.0, 600.0)
	var grid := RoomGrid.new()
	grid.size_to(world)
	for k in 40:
		grid.add_place(Rect2(k * 1100.0, 0.0, 1024.0, 384.0))
	marks.enter_places(world, grid.wall_image(true), 8.0, grid)
	check_equal(marks.busy_tiles(), 0, "nothing marked: no tile to walk")
	# On the edge between two places' squares: both layers it reaches take it.
	marks.stamp(0, Vector2(30 * 1100.0 + 1062.0, 100.0), 40.0, 0.0, 0, Color.WHITE)
	check_equal(marks.busy_tiles(), 0, "a stamp waits for the frame")
	marks.step()
	check_equal(marks.layers_made(), 2, "the two layers it reaches are made")
	check_equal([marks.layer_drawn(30), marks.layer_drawn(31)], [1, 1], "and drawn into")
	check_equal(marks.busy_tiles(), 2, "they stay listed while they render")
	check_equal(marks.tile_viewport(30, 3).render_target_update_mode, SubViewport.UPDATE_ONCE, "rendered once")
	marks.step()
	check_equal(marks.tile_viewport(30, 3).render_target_update_mode, SubViewport.UPDATE_DISABLED, "switched off the frame after")
	check_equal(marks.busy_tiles(), 0, "and walked no more")
	marks.stamp(0, Vector2(5 * 1100.0 + 400.0, 100.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal([marks.layers_made(), marks.layer_drawn(5), marks.busy_tiles()], [3, 1, 1], "a stamp far off: its own layer alone")
	marks.clear()
	check_equal(marks.busy_tiles(), 3, "a wipe asks every made tile to render")
	marks.step()
	marks.step()
	check_equal(marks.busy_tiles(), 0, "then none")
	marks.stamp(0, Vector2(5 * 1100.0 + 400.0, 100.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal(marks.busy_tiles(), 1, "a stamp: its tile listed")
	marks.enter_places(world, grid.wall_image(true), 8.0, grid)
	check_equal([marks.busy_tiles(), marks.layers_made()], [0, 0], "a new biome frees the tiles and lists none of them")
	marks.stamp(0, Vector2(-500.0, -500.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal(marks.drawn(), 0, "a stamp no layer holds is not drawn")


## The owner's report of 2026-12-14 (the hub, "with a lot of ground marks"): an idle frame costs the
## same however many marks lie on the floor: no render, no tile walked, nothing made, a sprite a
## marked tile showing its marked box, the same boxes once the marks cover them.
func test_an_idle_frame_costs_the_same_however_many_marks() -> void:
	var marks: MarksScript = _layer()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Every tile's corners first, so each tile is made and its marked box whole from the first count on.
	var stamped: int = 0
	for x: float in [0.0, 256.0, 512.0, 704.0]:
		for y: float in [0.0, 256.0, 448.0]:
			marks.stamp(0, BOUNDS.position + Vector2(x, y), 30.0, 0.0, 0, Color.WHITE)
			stamped += 1
	var idle: Array = []
	for count: int in [200, 1000, 5000]:
		while stamped < count:
			marks.stamp(rng.randi_range(0, 1), Vector2(rng.randf_range(0.0, 640.0), rng.randf_range(0.0, 384.0)), rng.randf_range(2.0, 24.0), rng.randf() * TAU, 0, Color.WHITE)
			stamped += 1
			if marks.pending() >= MarksScript.STAMPS_PER_FRAME:
				marks.step()
		while marks.pending() > 0:
			marks.step()
		# The frame after the last render switches the viewport off.
		marks.step()
		var renders: int = marks.renders
		var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
		for frame in 10:
			marks.step()
		idle.append([marks.renders - renders, marks.busy_tiles(), marks.tile_viewports().map(func(v: SubViewport) -> int: return v.render_target_update_mode),
			Performance.get_monitor(Performance.OBJECT_COUNT) - objects, marks.get_child_count(),
			marks.tile_sprites().map(func(sprite: Sprite2D) -> Array: return [sprite.visible, sprite.get_rect()])])
	check_equal(marks.stamped, 5000, "every stamp taken")
	check_equal(idle[0][0], 0, "an idle frame renders nothing")
	check_equal(idle[0][1], 0, "and walks no tile")
	check_equal(idle[0][2], [0, 0, 0, 0, 0, 0].map(func(_n: int) -> int: return SubViewport.UPDATE_DISABLED), "the arena's 6 tiles, each viewport off")
	check_equal(idle[0][3], 0.0, "and nothing is made")
	check_equal(idle[1], idle[0], "1,000 marks: an idle frame as 200's")
	check_equal(idle[2], idle[0], "5,000 marks: the same")


## The sprite shows the marked box alone (the same texels where they lie), so a few marks shade a
## little of the floor, never the room; a wipe hides it.
func test_the_sprite_shows_the_marked_box_alone() -> void:
	var marks: MarksScript = _layer()
	marks.stamp(0, Vector2(100.0, 60.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	var box: Rect2 = marks.layer_marked(0)
	var reach: float = 10.0 + MarksScript.STAMP_PAD
	check_equal(box, Rect2(Vector2(100.0, 60.0) - Vector2(reach, reach), Vector2(reach, reach) * 2.0), "the stamp's reach, in world pixels")
	var sprite: Sprite2D = marks.sprite()
	check(sprite.visible and sprite.region_enabled, "shown by its region")
	check_equal(sprite.region_rect, Rect2((box.position - BOUNDS.position) * MarksScript.DETAIL, box.size * MarksScript.DETAIL), "the box's texels")
	check_equal(sprite.get_global_transform() * sprite.get_rect(), box, "drawn where they lie")
	marks.stamp(0, Vector2(400.0, 300.0), 4.0, 0.0, 0, Color.WHITE)
	marks.step()
	check(marks.layer_marked(0).encloses(box) and marks.layer_marked(0).has_point(Vector2(400.0, 300.0)), "a later stamp grows it")
	marks.stamp(0, Vector2(-100.0, -100.0), 100.0, 0.0, 0, Color.WHITE)
	marks.step()
	check(Rect2(BOUNDS).encloses(marks.layer_marked(0)), "never past the layer")
	var far: Sprite2D = marks.tile_sprite(0, marks.tile_at(0, Vector2(400.0, 300.0)))
	check(far != sprite and far.visible, "the later stamp is in a tile of its own")
	check_equal(far.get_global_transform() * far.get_rect(), Rect2(Vector2(396.0, 296.0) - Vector2(4.0, 4.0), Vector2(16.0, 16.0)), "which shows its box alone")
	marks.set_layer_shown(0, false)
	check(not sprite.visible, "a layer set hidden stays hidden")
	marks.set_layer_shown(0, true)
	marks.clear()
	check(not sprite.visible and marks.layer_marked(0) == Rect2(), "a wipe shows nothing")
	marks.step()
	marks.stamp(0, Vector2(100.0, 60.0), 10.0, 0.0, 0, Color.WHITE)
	marks.step()
	check(sprite.visible and marks.layer_marked(0) == box, "and its next mark shows its own box again")


## The tiles (the owner's report of 2026-12-14; the orchestrator's decision of 2026-12-14): a stamp
## across a tile's edge is drawn into each tile it reaches, with the same row (its middle from the
## layer's corner), each tile's canvas moved by its corner, so the shader works each texel out from
## the same world pixel and the halves meet with no seam; their sprites abut on whole pixels, and
## their marked boxes meet at the edge (tests/screenshots/shot_hub_marks.gd compares the pixels).
func test_a_stamp_across_a_tile_edge_is_seamless() -> void:
	var marks: MarksScript = _layer()
	var edge: Vector2 = BOUNDS.position + Vector2(MarksScript.TILE, MarksScript.TILE)
	# On the corner of four tiles: each of them takes it.
	marks.stamp(0, edge + Vector2(3.0, -2.0), 20.0, 0.7, 1, Color("e0592f"))
	marks.step()
	check_equal(marks.tiles_made(), 4, "the four tiles round the corner are made")
	check_equal(marks.drawn(), 1, "one stamp")
	check_equal(marks.layer_drawn(0), 4, "drawn into each of them")
	var rows: Array = []
	for t: int in [0, 1, 3, 4]:
		var batch: MultiMeshInstance2D = marks.tile_batch(0, t)
		check_equal(batch.multimesh.visible_instance_count, 1, "tile %d draws it" % t)
		rows.append(batch.multimesh.buffer.slice(0, MarksScript.DRAW_STRIDE))
		var from: Vector2 = marks.tile_rect(0, t).position - BOUNDS.position
		check_equal(marks.tile_viewport(0, t).canvas_transform, Transform2D.IDENTITY.scaled(Vector2(2.0, 2.0)).translated(-from * 2.0), "tile %d's canvas moved by its corner" % t)
		check_equal(marks.tile_sprite(0, t).position, marks.tile_rect(0, t).position, "and shown there")
	check(rows.all(func(row: PackedFloat32Array) -> bool: return row == rows[0]), "the same row in every tile")
	check_equal(Vector2(rows[0][3], rows[0][7]), edge + Vector2(3.0, -2.0) - BOUNDS.position, "its middle from the layer's corner")
	# The boxes shown meet at the edge, whole pixels each side, and together are the stamp's.
	var shown: Rect2 = Rect2()
	for t: int in [0, 1, 3, 4]:
		var sprite: Sprite2D = marks.tile_sprite(0, t)
		var box: Rect2 = sprite.get_global_transform() * sprite.get_rect()
		check(marks.tile_rect(0, t).encloses(box), "tile %d shows only its own part" % t)
		shown = box if t == 0 else shown.merge(box)
	check_equal(shown, marks.layer_marked(0), "and together the stamp's whole box")
	check_equal(marks.tile_rect(0, 0).end.x, marks.tile_rect(0, 1).position.x, "the tiles abut")


## The hub's floor (1,664 x 1,152 px, the owner's report of 2026-12-14): one 3,328 x 2,304 target
## from its first mark (58.5 MB) was the first cost; tiled, a mark holds only the tiles it reaches,
## and the last row and column are cut to the layer.
func test_a_tile_holds_only_where_something_is_marked() -> void:
	var marks: MarksScript = own(MarksScript.new(-1, [_kind(&"scorch")] as Array[MarkKind])) as MarksScript
	root.add_child(marks)
	var hub := Rect2(-32.0, -32.0, 1664.0, 1152.0)
	marks.enter(hub, null, 8.0)
	check_equal(marks.tile_count(0), 7 * 5, "7 x 5 tiles")
	check_equal(marks.tile_rect(0, 34), Rect2(hub.position + Vector2(6.0, 4.0) * MarksScript.TILE, Vector2(1664 - 6 * MarksScript.TILE, 1152 - 4 * MarksScript.TILE)), "the last cut to the floor")
	marks.stamp(0, Vector2(400.0, 400.0), 20.0, 0.0, 0, Color.WHITE)
	marks.step()
	check_equal([marks.tiles_made(), marks.texture_bytes()], [1, MarksScript.TILE * MarksScript.TILE * 16], "one mark: one tile, 1 MB, not 58")
	marks.stamp(0, Vector2(1600.0, 1100.0), 20.0, 0.0, 0, Color.WHITE)
	marks.step()
	var last: SubViewport = marks.tile_viewport(0, 34)
	check(last != null, "a mark in the last corner makes the cut tile")
	check_equal(last.size, Vector2i(1664 - 6 * MarksScript.TILE, 1152 - 4 * MarksScript.TILE) * MarksScript.DETAIL, "its texels cut too")
	check_equal(marks.tiles_made(), 2, "and nothing between")
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for frame in 5:
		marks.stamp(0, Vector2(400.0 + frame, 400.0), 20.0, 0.0, 0, Color.WHITE)
		marks.step()
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "marks in a made tile make nothing")
	marks.enter(hub, null, 8.0)
	check_equal(marks.tiles_made(), 2, "a room of the same size keeps its tiles (wiped)")
	check(not marks.tile_sprite(0, 34).visible, "and shows none of them until marked again")
	marks.enter(Rect2(0.0, 0.0, 704.0, 448.0), null, 8.0)
	check_equal([marks.tiles_made(), marks.tile_count(0)], [0, 6], "another size frees them and cuts the layer again")


## The owner's orchestrator, 2026-12-18 (docs/STYLE.md "Smooth": nothing changes its look in one jump):
## a quake's glowing cracks cool into the crack mark they leave, so for one impact the two draw the same
## crack (core/projectiles/crack_tree.gdshaderinc): the same reach, place, turn and seed (its place's,
## `CrackTree.seed_at`, which the flash shader works out from its place), and the crack kind's main
## cracks and roughness the quake's. Every cue with both, at every size.
func test_a_quake_and_the_crack_it_leaves_draw_one_crack() -> void:
	var pair: Array = _feel()
	var feel: FeelScript = pair[1]
	var marks: MarksScript = feel.marks()
	if marks == null:
		check(false, "Feel has a mark layer")
		return
	var crack: MarkKind = registry.get_resource(&"marks", &"crack") as MarkKind
	var code: String = FileAccess.get_file_as_string("res://core/projectiles/shot_flash.gdshader")
	check(code.contains("const float QUAKE_CRACKS = %.1f;" % float(crack.lines)), "the quake's main cracks are the crack mark's lines (%d)" % crack.lines)
	check(code.contains("const float QUAKE_ROUGH = %.1f;" % crack.rough), "and its roughness the mark's (%.1f)" % crack.rough)
	var reach_per_zoom: float = feel.flash_kind(&"quake").step
	check(code.contains("const float QUAKE_REACH = %.1f;" % reach_per_zoom), "its reach a zoom step is its kind's step")
	var tree: String = FileAccess.get_file_as_string("res://core/projectiles/crack_tree.gdshaderinc")
	for name: String in ["SEED_STEPS", "SEED_X", "SEED_Y"]:
		check(tree.contains("const int CRACK_%s = %d;" % [name, int((CrackTreeScript as GDScript).get_script_constant_map()[name])]), "the shader's CRACK_%s is crack_tree.gd's" % name)
	var cues: Array[StringName] = []
	for cue_id: StringName in registry.get_ids(&"cues"):
		var has_quake: bool = false
		var has_crack: bool = false
		for part: Dictionary in feel.cue_of(cue_id).parts:
			has_quake = has_quake or StringName(part.get("flash", "")) == &"quake"
			has_crack = has_crack or (StringName(part.get("part", "")) == &"mark" and StringName(part.get("mark", "")) == &"crack")
		if has_crack:
			check(has_quake, "%s leaves a crack only under its quake" % cue_id)
			cues.append(cue_id)
	check(cues.has(&"hammer") and cues.has(&"leap_land") and cues.has(&"quake"), "the hammer's, a leap's landing and the quake: %s" % [cues])
	var at := Vector2(260.3, 170.6)
	var aim := Vector2(1.0, 0.5).normalized()
	for cue_id: StringName in cues:
		for size: float in [6.0, 14.0, 36.0]:
			var stamped: int = marks.pending()
			feel.play_cue(cue_id, 0, at, aim, size)
			var info: Dictionary = feel.flash_info(&"quake")
			if marks.pending() != stamped + 1 or info.is_empty():
				check(false, "%s at size %.0f shows a quake and stamps a crack" % [cue_id, size])
				continue
			var row: PackedFloat32Array = marks.pending_row(stamped)
			var place: Vector2 = info["at"]
			check_equal(row[0], reach_per_zoom * float(info["zoom"]), "%s at size %.0f: the mark as big as its quake" % [cue_id, size])
			check_equal(Vector2(row[3], row[7]), place - BOUNDS.position, "%s at size %.0f: where its quake is" % [cue_id, size])
			check(is_equal_approx(row[4], (info["dir"] as Vector2).angle()), "%s at size %.0f: turned as its quake: %.3f, %.3f" % [cue_id, size, row[4], (info["dir"] as Vector2).angle()])
			# Kept as a 32-bit float in the row; the shader takes it back to its whole step.
			var steps: float = float(CrackTreeScript.SEED_STEPS)
			check_equal(roundi(row[1] * steps), roundi(CrackTreeScript.seed_at(place) * steps), "%s at size %.0f: its place's seed, as its quake's" % [cue_id, size])
		feel.step(2.0)
