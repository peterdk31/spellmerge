extends "res://tests/support/suite.gd"
## The floor's look (docs/milestones/floor-look.md; gameplay/feel/cover_flat.gd, cover_lights.gd):
## the floor's states name their surfaces, glows and marks; a flat look keeps each cell's state, the one
## before and when it changed (the shader's blue and green); live water's and steam's glow are written
## as the floor's lights, a patch of cells a row, eased in and out, none from still water; a renewal
## restarts nothing; the effects' Low row gives off none of the floor's motes and holds its shimmer;
## and a frame of the lights allocates nothing.

const CoverFlatScript := preload("res://gameplay/feel/cover_flat.gd")
const CoverLightsScript := preload("res://gameplay/feel/cover_lights.gd")
const CoverMotesScript := preload("res://gameplay/feel/cover_motes.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")


func _state(id: StringName) -> int:
	for at in FLOOR.states.size():
		if FLOOR.states[at].state_id == id:
			return at
	return -1


func _layout(columns: int = 8, rows: int = 6) -> CoverLayout:
	var laid := CoverLayout.new()
	laid.origin = Vector2(64.0, 32.0)
	laid.columns = columns
	laid.rows = rows
	laid.size = Vector2(columns * CoverLayout.CELL, rows * CoverLayout.CELL)
	laid.kinds = [FLOOR] as Array[CoverKind]
	laid.cells = PackedByteArray()
	laid.cells.resize(columns * rows)
	laid.cells.fill(1)
	return laid


func _flat(laid: CoverLayout) -> CoverFlatScript:
	var flat: CoverFlatScript = own(CoverFlatScript.new()) as CoverFlatScript
	flat.lay(laid, 0, 0.0)
	return flat


func test_the_states_name_their_looks() -> void:
	check(FLOOR.problems().is_empty(), "the floor is sound: %s" % [FLOOR.problems()])
	for id: StringName in [&"wetting", &"wet", &"drying", &"live", &"spent"]:
		check_equal(FLOOR.states[_state(id)].flat_surface, CoverState.FlatSurface.WATER, "%s is water" % id)
	for id: StringName in [&"freezing", &"ice", &"thawing"]:
		check_equal(FLOOR.states[_state(id)].flat_surface, CoverState.FlatSurface.ICE, "%s is ice" % id)
	check_equal(FLOOR.states[_state(&"steam")].flat_surface, CoverState.FlatSurface.STEAM, "steam is steam")
	check_equal(FLOOR.states[_state(&"live")].flat_glow, &"arc", "live water glows Arc")
	check(FLOOR.states[_state(&"steam")].flat_glow != &"", "steam glows")
	check_equal(FLOOR.states[_state(&"wet")].flat_glow, &"", "still water gives no light")
	check(FLOOR.states[_state(&"steam")].flat_trace != &"", "steam leaves a scorch")
	check(FLOOR.states[_state(&"drying")].flat_trace != &"", "a puddle leaves its damp")


## Oil's states (docs/milestones/oil-spill.md): the slick, its fire and the scorch it leaves.
func test_the_oil_states_name_their_looks() -> void:
	check(FLOOR.states.size() <= CoverFlatScript.STATES, "every state of the floor fits the shader's (%d of %d)" % [FLOOR.states.size(), CoverFlatScript.STATES])
	for id: StringName in [&"oiling", &"oiled", &"soaking"]:
		check_equal(FLOOR.states[_state(id)].flat_surface, CoverState.FlatSurface.OIL, "%s is oil" % id)
		check_equal(FLOOR.states[_state(id)].flat_material, &"oil", "in Oil (%s)" % id)
	for id: StringName in [&"catching", &"burning", &"burning_down", &"doused"]:
		check_equal(FLOOR.states[_state(id)].flat_surface, CoverState.FlatSurface.FIRE, "%s is fire" % id)
	check_equal(FLOOR.states[_state(&"scorched")].flat_surface, CoverState.FlatSurface.SCORCH, "scorched is soot")
	check_equal(FLOOR.states[_state(&"burning")].flat_glow, &"fire", "burning glows Fire")
	check_equal(FLOOR.states[_state(&"oiled")].flat_glow, &"", "oil gives no light")
	check_equal(FLOOR.states[_state(&"catching")].flat_under, &"oil", "a fire catching creeps over the oil")
	check_equal(FLOOR.states[_state(&"catching")].flat_under_surface, CoverState.FlatSurface.OIL, "drawn as oil")
	check_equal(FLOOR.states[_state(&"burning_down")].flat_under_surface, CoverState.FlatSurface.SCORCH, "burning down onto soot")
	check_equal(FLOOR.states[_state(&"scorch_fading")].flat_motion, CoverState.FlatMotion.SHRINK, "the soot shrinks away")
	check(FLOOR.states[_state(&"scorch_fading")].flat_trace != &"", "and fades as a mark")
	check(FLOOR.states[_state(&"soaking")].flat_trace != &"", "oil leaves its stain")
	check(not FLOOR.states[_state(&"burning")].motes.is_empty(), "burning gives off embers and smoke")


func test_burning_oil_lights_a_patch_in_fire() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var lights: CoverLightsScript = CoverLightsScript.new()
	for cell: int in [0, 1, 8, 9]:
		flat.show_cell(cell, laid.columns, _state(&"oiled"), 0.5)
	lights.begin()
	flat.write_lights(lights, 1.0)
	check_equal(lights.count, 0, "oil lights nothing")
	for cell: int in [0, 1, 8, 9]:
		flat.show_cell(cell, laid.columns, _state(&"burning"), 1.0)
	lights.begin()
	flat.write_lights(lights, 1.0 + CoverLightsScript.EASE_SECONDS * 1.01)
	check_equal(lights.count, 1, "the burning patch lights")
	check(absf(lights.rows[SpellLightScript.SPOT_ROW_STRENGTH] - FLOOR.states[_state(&"burning")].flat_glow_strength) < 0.001, "at its glow")


func test_a_glow_named_badly_is_a_problem() -> void:
	var kind := FLOOR.duplicate(true) as CoverKind
	kind.states[_state(&"live")].flat_glow = &"no_such"
	kind.states[_state(&"steam")].flat_trace = &"no_such"
	var found: String = "\n".join(kind.problems())
	check(found.contains("glows in 'no_such'"), "a glow of no material is named: %s" % found)
	check(found.contains("mark of 'no_such'"), "a mark of no material is named")


func test_a_cell_keeps_the_state_before() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	flat.show_cell(9, laid.columns, _state(&"wet"), 1.0)
	flat.show_cell(9, laid.columns, _state(&"steam"), 2.0)
	flat.show_cell(9, laid.columns, _state(&"dry"), 2.5)
	check_equal(flat.shown_cell(9, laid.columns), _state(&"dry"), "dry now")
	check_equal(flat.shown_before(9), _state(&"steam"), "steam before (its scorch is drawn)")


func test_live_water_lights_and_eases() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var lights: CoverLightsScript = CoverLightsScript.new()
	for cell: int in [0, 1, 8, 9, 20]:
		flat.show_cell(cell, laid.columns, _state(&"wet"), 0.5)
	lights.begin()
	flat.write_lights(lights, 1.0)
	check_equal(lights.count, 0, "still water lights nothing")
	for cell: int in [0, 1, 8, 9, 20]:
		flat.show_cell(cell, laid.columns, _state(&"live"), 1.0)
	lights.begin()
	flat.write_lights(lights, 1.0)
	check_equal(lights.count, 0, "a cell just gone live has no light yet (it eases in)")
	lights.begin()
	flat.write_lights(lights, 1.0 + CoverLightsScript.EASE_SECONDS * 1.01)
	check_equal(lights.count, 2, "a patch a row: the 2x2 block and the lone cell")
	var strength_at: int = SpellLightScript.SPOT_ROW_STRENGTH
	var whole: float = lights.rows[strength_at]
	var lone: float = lights.rows[SpellLightScript.STRIDE + strength_at]
	check(absf(whole - FLOOR.states[_state(&"live")].flat_glow_strength) < 0.001, "a full patch at its glow")
	check(absf(lone - whole * 0.5) < 0.001, "a lone cell at half")
	var middle := Vector2(lights.rows[SpellLightScript.ROW_X], lights.rows[SpellLightScript.ROW_Y])
	check(absf(middle.distance_to(laid.origin + Vector2(16.0, 16.0)) - 0.0) < 0.01, "at its cells' middle")
	# Spent: the glow eases out, then the cells leave the list.
	for cell: int in [0, 1, 8, 9, 20]:
		flat.show_cell(cell, laid.columns, _state(&"spent"), 2.0)
	lights.begin()
	flat.write_lights(lights, 2.0 + CoverLightsScript.EASE_SECONDS * 0.5)
	check_equal(lights.count, 2, "easing out")
	check(lights.rows[strength_at] < whole, "dimmer as it eases out")
	lights.begin()
	flat.write_lights(lights, 2.0 + CoverLightsScript.EASE_SECONDS * 1.01)
	check_equal(lights.count, 0, "out")
	check_equal(flat.glowing_count(), 0, "and no cell kept")


func test_a_renewal_restarts_nothing() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var lights: CoverLightsScript = CoverLightsScript.new()
	flat.show_cell(3, laid.columns, _state(&"live"), 1.0)
	flat.show_cell(3, laid.columns, _state(&"live"), 1.1)
	lights.begin()
	flat.write_lights(lights, 1.0 + CoverLightsScript.EASE_SECONDS * 1.01)
	check_equal(lights.count, 1, "lit from its first change, not the renewal")


func test_the_lights_have_a_limit() -> void:
	var laid := _layout(40, 30)
	var flat := _flat(laid)
	var lights: CoverLightsScript = CoverLightsScript.new()
	for cell in laid.columns * laid.rows:
		flat.show_cell(cell, laid.columns, _state(&"live"), 0.0)
	lights.begin()
	flat.write_lights(lights, 1.0)
	check_equal(lights.count, CoverLightsScript.MOST, "a lake past the limit lights MOST patches")


func test_low_effects_hold_the_floor_still() -> void:
	var low: EffectsQualityScript = EffectsQualityScript.new(EffectsQualityScript.Level.LOW)
	var high: EffectsQualityScript = EffectsQualityScript.new(EffectsQualityScript.Level.HIGH)
	check_equal(low.floor_motes, 0.0, "Low: none of the floor's motes")
	check(not low.floor_shimmer, "Low: no shimmer")
	check_equal(high.floor_motes, 1.0, "High: every mote")
	check(high.floor_shimmer, "High: shimmer")
	var laid := _layout()
	var flat := _flat(laid)
	flat.set_shimmer(false)
	check_equal((flat.material as ShaderMaterial).get_shader_parameter(&"shimmer"), false, "the shader told")
	# What is dangerous moves at every row: the flames and the crackle run on a clock that never stops.
	var code: String = (flat.material as ShaderMaterial).shader.code
	check(code.contains("liquid_flame(p, foot, tall, danger_time())") and code.contains("floor(danger_time() * CRACKLE_FPS)"), "Low: flames and crackle keep moving")
	check_equal((flat.material as ShaderMaterial).get_shader_parameter(&"art_detail"), ArtDetail.DETAIL, "drawn at the 64-px detail")


func test_the_floor_motes_follow_the_share() -> void:
	var laid := _layout()
	var motes: CoverMotesScript = CoverMotesScript.new()
	motes.lay(laid)
	motes.flat_share = 0.0
	motes.show(4, _state(&"live"))
	check_equal(motes.cells_giving_off(&"floor", _state(&"live")), 1, "the cell is kept")
	# With no pool nothing is thrown, and with a zero share nothing is owed: a frame rolls none.
	motes.give_off(0.0, null)
	motes.give_off(0.1, null)
	check_equal(motes.given, 0, "none given off")


func test_a_frame_of_lights_allocates_nothing() -> void:
	var laid := _layout(20, 12)
	var flat := _flat(laid)
	var lights: CoverLightsScript = CoverLightsScript.new()
	for cell in 60:
		flat.show_cell(cell, laid.columns, _state(&"live"), 0.0)
	lights.begin()
	flat.write_lights(lights, 0.5)
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for frame in 100:
		lights.begin()
		flat.write_lights(lights, 0.5 + frame * 0.001)
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "no object made")


func test_a_cell_knows_its_drawn_neighbours() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	check_equal(flat.neighbours_drawn(9), 0, "dry round it")
	flat.show_cell(0, laid.columns, _state(&"wet"), 1.0)
	flat.show_cell(10, laid.columns, _state(&"ice"), 1.0)
	# Cell 9 is (1, 1): 0 is its up-left (bit 4), 10 its right (bit 1).
	check_equal(flat.neighbours_drawn(9), 16 | 2, "its up-left and right neighbours drawn")
	flat.show_cell(10, laid.columns, _state(&"dry"), 2.0)
	check_equal(flat.neighbours_drawn(9), 16, "a neighbour dried is no longer drawn")
	flat.show_cell(9, laid.columns, _state(&"wet"), 2.0)
	check_equal(flat.neighbours_drawn(0), 128, "and it is the down-right of cell 0")


func test_a_motion_knows_how_deep_each_cell_lies_and_holds_it() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var drying: int = _state(&"drying")
	# A 3 x 3 puddle at cells (1..3, 1..3) drying at once, and a lone cell at (6, 4).
	for y in range(1, 4):
		for x in range(1, 4):
			flat.show_cell(y * laid.columns + x, laid.columns, drying, 1.0)
	flat.show_cell(4 * laid.columns + 6, laid.columns, drying, 1.0)
	flat.hand(1.0)
	var middle: Vector2 = flat.depth_of(2 * laid.columns + 2)
	var rim: Vector2 = flat.depth_of(1 * laid.columns + 2)
	var lone: Vector2 = flat.depth_of(4 * laid.columns + 6)
	check(absf(middle.x - 1.5) < 0.001, "the middle lies 1.5 cells in (%s)" % middle.x)
	check(absf(rim.x - 0.5) < 0.001, "a rim cell half a cell in (%s)" % rim.x)
	check(absf(rim.y - 1.5) < 0.001 and absf(middle.y - 1.5) < 0.001, "the motion's most is its middle's, for every cell of it")
	check(absf(lone.x - 0.5) < 0.001 and absf(lone.y - 0.5) < 0.001, "a lone cell is its own motion")
	# A ring begun later beside it is a motion of its own, and the first one's values are held.
	for x in range(0, 5):
		flat.show_cell(4 * laid.columns + x, laid.columns, drying, 1.2)
	flat.show_cell(1 * laid.columns + 1, laid.columns, _state(&"dry"), 1.2)
	flat.hand(1.2)
	check(absf(flat.depth_of(2 * laid.columns + 2).x - 1.5) < 0.001, "a motion playing keeps its depth when its neighbours change")
	check(absf(flat.depth_of(4 * laid.columns + 2).x - 0.5) < 0.001 and absf(flat.depth_of(4 * laid.columns + 2).y - 0.5) < 0.001, "the later row is one cell deep: its own motion")


## A floor that changes a few cells at a time, as burning oil does: every cell's depth is its motion's as it began,
## worked out here straight from what it means (the nearest cell not of its motion, the grid's outside too).
func test_every_cells_depth_is_its_motions_as_it_began() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var cells: int = laid.columns * laid.rows
	var states: PackedInt32Array = [_state(&"drying"), _state(&"freezing"), _state(&"wet"), _state(&"steam"), _state(&"dry")]
	var shown := PackedInt32Array()
	shown.resize(cells)
	var since := PackedFloat64Array()
	since.resize(cells)
	var wanted: Dictionary[int, Vector2] = {}
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for turn in 60:
		var now: float = 1.0 + 0.25 * turn
		var changed := PackedInt32Array()
		# Every fourth turn a whole pool at once, bar a few cells; else a few cells.
		var pool: bool = turn % 4 == 0
		var one_state: int = states[dice.randi() % 2]
		for n in cells if pool else dice.randi_range(1, 5):
			var cell: int = n if pool else dice.randi() % cells
			var to: int = one_state if pool and dice.randf() < 0.96 else states[dice.randi() % states.size()]
			flat.show_cell(cell, laid.columns, to, now)
			if shown[cell] != to:
				shown[cell] = to
				since[cell] = now
				changed.append(cell)
		flat.hand(now)
		for cell in changed:
			wanted.erase(cell)
		for cell in changed:
			if FLOOR.states[shown[cell]].flat_motion in [CoverState.FlatMotion.GROW, CoverState.FlatMotion.SHRINK, CoverState.FlatMotion.GROW_IN]:
				var motion: PackedInt32Array = _motion_of(cell, laid, shown, since)
				var most: float = 0.0
				for one in motion:
					most = maxf(most, _way_out(one, motion, laid))
				for one in motion:
					wanted[one] = Vector2(_way_out(one, motion, laid), most)
		for cell: int in wanted:
			var got: Vector2 = flat.depth_of(cell)
			if got.distance_to(wanted[cell]) > 0.001:
				check(false, "turn %d, cell %d: %s, not %s" % [turn, cell, got, wanted[cell]])
				return
	check(wanted.size() > 0, "motions were worked out")


## The cells joined to `cell` by their sides that show its state since its moment.
func _motion_of(cell: int, laid: CoverLayout, shown: PackedInt32Array, since: PackedFloat64Array) -> PackedInt32Array:
	var found: PackedInt32Array = [cell]
	var at: int = 0
	while at < found.size():
		var place := Vector2i(found[at] % laid.columns, found[at] / laid.columns)
		at += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = place + way
			var other: int = next.y * laid.columns + next.x
			if Rect2i(0, 0, laid.columns, laid.rows).has_point(next) and not found.has(other) and shown[other] == shown[cell] and since[other] == since[cell]:
				found.append(other)
	return found


## How far cell `cell` lies from the nearest cell out of `motion`, less half a cell: a step a side, SQRT2 a corner.
func _way_out(cell: int, motion: PackedInt32Array, laid: CoverLayout) -> float:
	var found: float = INF
	for y in range(-1, laid.rows + 1):
		for x in range(-1, laid.columns + 1):
			if Rect2i(0, 0, laid.columns, laid.rows).has_point(Vector2i(x, y)) and motion.has(y * laid.columns + x):
				continue
			var off := Vector2i(absi(x - cell % laid.columns), absi(y - cell / laid.columns))
			found = minf(found, maxi(off.x, off.y) - mini(off.x, off.y) + mini(off.x, off.y) * sqrt(2.0))
	return found - 0.5


## Only the water the sea draws back from breaks up in pools (its most below 0), whether told before the
## change or a step ahead of it; puddles that dry at other moments beside it keep shrinking from their edge.
func test_only_the_seas_water_goes_in_pools() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var drying: int = _state(&"drying")
	flat.drain(1 * laid.columns + 1, 1.0)
	flat.show_cell(1 * laid.columns + 1, laid.columns, drying, 1.02)
	flat.show_cell(1 * laid.columns + 2, laid.columns, drying, 1.4)
	flat.drain(4 * laid.columns + 4, 1.0)
	flat.show_cell(4 * laid.columns + 4, laid.columns, drying, 3.0)
	flat.drain(4 * laid.columns + 6, 3.0)
	flat.show_cell(4 * laid.columns + 6, laid.columns, _state(&"freezing"), 3.0)
	flat.hand(3.0)
	check(flat.depth_of(1 * laid.columns + 1).y < 0.0, "drained and drying at once: the sea's water")
	check(flat.depth_of(1 * laid.columns + 2).y > 0.0, "a puddle beside it that dries later by itself: a puddle's edge")
	check(flat.depth_of(4 * laid.columns + 4).y > 0.0, "drained long before it dried: its own drying")
	check(flat.depth_of(4 * laid.columns + 6).y > 0.0, "freezing is no going")


func test_a_puddle_going_in_the_same_moment_as_the_sea_keeps_an_edge_of_its_own() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var middle: int = 2 * laid.columns + 3
	for y in range(1, 4):
		for x in range(2, 5):
			var cell: int = y * laid.columns + x
			if cell != middle:
				flat.drain(cell, 1.0)
			flat.show_cell(cell, laid.columns, _state(&"drying"), 1.0)
	flat.hand(1.0)
	check(flat.depth_of(middle - 1).y < 0.0, "the sea's water all round it")
	check_equal(flat.depth_of(middle), Vector2(0.5, 0.5), "a puddle of one cell, not the middle of the sea's")


func test_the_freezing_ice_creeps_in_from_the_edge() -> void:
	check_equal(FLOOR.states[_state(&"freezing")].flat_motion, CoverState.FlatMotion.GROW_IN, "freezing: ice from the shore in")
	check_equal(FLOOR.states[_state(&"drying")].flat_motion, CoverState.FlatMotion.SHRINK, "drying: shrinks from its edge")
	check_equal(FLOOR.states[_state(&"steam")].flat_motion, CoverState.FlatMotion.SHRINK, "steam: shrinks from its edge")


## The GPU's fill (the owner's report of 2026-12-13): a flat look's sprite is cut to the cells written
## since its lay (`drawn_region`: a cell changed and its neighbours, whose bends it changes), so a room's pixels with nothing on them are never
## shaded; a cell written widens it, a mark fading keeps it; a kind whose rest state draws covers the
## whole grid. The pixels drawn are the same: the shader discards every pixel of a cell never written.
func test_the_sprite_is_cut_to_the_cells_it_draws() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	check_equal(flat.drawn_region(), Rect2i(), "nothing written: nothing drawn")
	flat.show_cell(2 * laid.columns + 3, laid.columns, _state(&"wet"), 1.0)
	flat.hand(1.0)
	check_equal(flat.drawn_region(), Rect2i(2, 1, 3, 3), "a puddle's cell and its neighbours")
	check_equal(flat.offset, Vector2(2.0, 1.0), "drawn where the cells stand")
	flat.show_cell(4 * laid.columns + 6, laid.columns, _state(&"wet"), 1.5)
	flat.hand(1.5)
	check_equal(flat.drawn_region(), Rect2i(2, 1, 6, 5), "widened to the next")
	flat.show_cell(2 * laid.columns + 3, laid.columns, _state(&"dry"), 2.0)
	flat.hand(2.0)
	check_equal(flat.drawn_region(), Rect2i(2, 1, 6, 5), "dried: its mark fades where it was")
	var kind: CoverKind = FLOOR.duplicate(true) as CoverKind
	kind.states[0].flat_material = kind.states[_state(&"wet")].flat_material
	laid.kinds = [kind] as Array[CoverKind]
	var everywhere := _flat(laid)
	check_equal(everywhere.drawn_region(), Rect2i(0, 0, laid.columns, laid.rows), "a rest state drawn: the whole grid")


## The states share few looks (the shader's table of them), water under ice or oil under a fire the same as their own.
func test_the_states_share_their_looks() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	check_equal(flat.look_count(), 7, "water, live water, ice, steam, oil, fire, soot")
	check(flat.look_count() <= CoverFlatScript.LOOKS, "within the shader's")
	var rows: PackedVector4Array = (flat.material as ShaderMaterial).get_shader_parameter(&"states")
	check_equal(rows[_state(&"dry")].x, -1.0, "dry floor has none")
	check_equal(rows[_state(&"freezing")].y, rows[_state(&"wet")].x, "ice grows over the water itself")
	check_equal(rows[_state(&"catching")].y, rows[_state(&"oiled")].x, "fire over the oil itself")
	check_equal(rows[_state(&"burning_down")].y, rows[_state(&"scorched")].x, "and dies down to the soot itself")


## A cell tells the shader where it must look round it: where looks meet or move, and where a flame may stand over it.
func test_a_cell_says_what_is_round_it() -> void:
	var laid := _layout()
	var flat := _flat(laid)
	var wet: int = _state(&"wet")
	for cell: int in [9, 10]:
		flat.show_cell(cell, laid.columns, wet, 1.0)
	check_equal(flat.packed_at(9), 2, "one look, still: nothing to look up")
	check_equal(flat.packed_at(1) / CoverFlatScript.LEND, wet, "a bare cell is lent its neighbour's look")
	flat.show_cell(10, laid.columns, _state(&"freezing"), 2.0)
	check(flat.packed_at(9) & CoverFlatScript.MIXED != 0, "ice comes beside it")
	flat.show_cell(10, laid.columns, wet, 3.0)
	check_equal(flat.packed_at(9), 2, "and is gone")
	flat.show_cell(10, laid.columns, _state(&"burning"), 4.0)
	check(flat.packed_at(1) & CoverFlatScript.FLAMES != 0, "a flame may stand over the cell above a burning one")
