extends "res://tests/support/suite.gd"
## The fire on a room's ground (gameplay/feel/ground_fire.gd, ground_fire.gdshader): cells that catch and die down
## ease from where they stand, whenever they change; only the box of what burns is drawn, and nothing while none
## does; every kind that burns feeds the one sheet, and its art draws no flames of its own; at the effects' Low row it
## still moves.

const GroundFireScript := preload("res://gameplay/feel/ground_fire.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const COBWEB: CoverKind = preload("res://content/cover/cobweb/cobweb.tres")
const FROST_BED: CoverKind = preload("res://content/cover/frost_bed/frost_bed.tres")
const FROST_BED_RIM: CoverKind = preload("res://content/cover/frost_bed_rim/frost_bed_rim.tres")
const LIGHTNING_BED: CoverKind = preload("res://content/cover/lightning_bed/lightning_bed.tres")
const LIGHTNING_BED_RIM: CoverKind = preload("res://content/cover/lightning_bed_rim/lightning_bed_rim.tres")
const FIRE_BED: CoverKind = preload("res://content/cover/fire_bed/fire_bed.tres")


func _layout(kinds: Array[CoverKind], columns: int = 8, rows: int = 6) -> CoverLayout:
	var laid := CoverLayout.new()
	laid.origin = Vector2(64.0, 32.0)
	laid.columns = columns
	laid.rows = rows
	laid.size = Vector2(columns * CoverLayout.CELL, rows * CoverLayout.CELL)
	laid.kinds = kinds
	laid.cells.resize(columns * rows)
	laid.cells.fill(1)
	return laid


func _fire() -> GroundFireScript:
	var fire: GroundFireScript = own(GroundFireScript.new()) as GroundFireScript
	fire.lay(_layout([FLOOR] as Array[CoverKind]))
	return fire


func _state(kind: CoverKind, id: StringName) -> int:
	for at in kind.states.size():
		if kind.states[at].state_id == id:
			return at
	return -1


func test_a_cell_never_jumps_whenever_it_changes() -> void:
	var fire := _fire()
	# Lit, put out before it burns in full, lit again as it dies, and raised.
	var told: Dictionary[int, float] = {10: 0.6, 16: 0.0, 30: 0.9, 36: 0.0, 41: 0.6, 90: 0.0}
	var was: float = 0.0
	var most: float = 0.0
	for frame in 150:
		var now: float = 5.0 + float(frame) / 60.0
		if told.has(frame):
			fire.show_cell(9, told[frame], now)
		var high: float = fire.height_of(9, now)
		most = maxf(most, absf(high - was))
		was = high
	check(most <= 1.0 / 60.0 / GroundFireScript.RISE + 0.001, "no step larger than its rise's: %.3f" % most)
	check_equal(was, 0.0, "burnt out")


func test_it_rises_and_falls_in_its_seconds() -> void:
	var fire := _fire()
	fire.show_cell(9, 1.0, 2.0)
	check_equal(fire.height_of(9, 2.0), 0.0, "from nothing")
	check(absf(fire.height_of(9, 2.0 + GroundFireScript.RISE * 0.5) - 0.5) < 0.001, "half way")
	check(absf(fire.height_of(9, 2.0 + GroundFireScript.RISE) - 1.0) < 0.001, "in full")
	fire.show_cell(9, 0.0, 4.0)
	check(absf(fire.height_of(9, 4.0 + GroundFireScript.FALL * 0.5) - 0.5) < 0.001, "dying down")
	check_equal(fire.height_of(9, 1.0), 1.0, "a clock turned back breaks nothing")


func test_only_the_box_of_what_burns_is_drawn() -> void:
	var fire := _fire()
	check(not fire.visible and fire.is_settled(), "nothing burns: nothing drawn, nothing to hand over")
	fire.show_cell(9, 0.6, 1.0)
	fire.show_cell(19, 0.6, 1.0)
	check(not fire.is_settled(), "catching")
	fire.hand(1.05)
	check(fire.visible and not fire.is_settled(), "drawn while it catches")
	fire.hand(2.0)
	check(fire.is_settled(), "and at rest once it burns in full")
	fire.show_cell(9, 0.6, 2.5)
	check(fire.is_settled(), "told what it does already (oil that caught burns on): no change")
	# Cells (1, 1) and (3, 2), in world px.
	var drawn := Rect2(fire.position + fire.offset * fire.scale, fire.region_rect.size * fire.scale)
	var cell: float = float(CoverLayout.CELL)
	var burns := Rect2(Vector2(64.0, 32.0) + Vector2(1.0, 1.0) * cell, Vector2(3.0, 2.0) * cell)
	check_equal(drawn, burns.grow_individual(cell, 2.0 * cell, cell, cell), "the box, with room for the flames over it")
	check_equal(fire.region_rect.position, fire.offset, "each texel on its own cell")
	# One of them out, the other at rest: the box is the other's.
	fire.show_cell(9, 0.0, 3.0)
	fire.hand(4.0)
	check_equal(fire.region_rect, Rect2(3 + 2 - 1, 2 + 2 - 2, 3, 4), "cut to the cell left")
	fire.show_cell(9, 0.6, 5.0)
	fire.hand(6.0)
	check_equal(Rect2(fire.position + fire.offset * fire.scale, fire.region_rect.size * fire.scale), drawn, "lit again: as before")
	fire.show_cell(9, 0.0, 7.0)
	fire.show_cell(19, 0.0, 7.0)
	fire.hand(7.2)
	check(fire.visible, "dying down")
	fire.hand(8.0)
	check(not fire.visible and fire.is_settled(), "burnt out: gone")


func test_cells_outside_the_grid_are_no_cells() -> void:
	var fire := _fire()
	fire.show_cell(-1, 1.0, 1.0)
	fire.show_cell(48, 1.0, 1.0)
	check(fire.is_settled(), "nothing burns")


func test_a_flame_stands_inside_what_is_drawn() -> void:
	var code: String = GroundFireScript.SHADER.code
	var flames: String = FileAccess.get_file_as_string("res://gameplay/feel/ground_flame.gdshaderinc")
	var tall: RegExMatch = RegEx.create_from_string("const float FLAME_TALL = ([0-9.]+);").search(flames)
	var cell: RegExMatch = RegEx.create_from_string("const float CELL = ([0-9.]+);").search(code)
	check(tall != null and cell != null, "the shader says how high it stands")
	check_equal(cell.get_string(1).to_float(), float(CoverLayout.CELL), "on the game's cells")
	# A hearth's reach over the smooth shape's own, half a cell out.
	check(tall.get_string(1).to_float() * 1.45 + 0.5 * CoverLayout.CELL <= GroundFireScript.OVER * CoverLayout.CELL, "no flame is cut off over the top cell")


## Numbers, not colours: an import that touches them (an alpha's border mended, compression) draws another fire.
func test_the_fire_reads_what_its_tool_wrote() -> void:
	for read_as: String in ["ground_fire_hearths", "ground_fire_grain"]:
		# As project.godot names it, which is what every fire's shader reads.
		var told: Dictionary = ProjectSettings.get_setting("shader_globals/" + read_as, {})
		var made := ResourceLoader.load(told.get("value", "") as String) as Texture2D
		check(made != null, "%s is a global texture" % read_as)
		if made == null:
			continue
		var file := FileAccess.get_file_as_bytes(made.resource_path)
		var wrote := Image.new()
		check_equal(wrote.load_png_from_buffer(file), OK, "%s is there" % made.resource_path)
		var read: Image = made.get_image()
		read.convert(wrote.get_format())
		check(read.get_data() == wrote.get_data(), "%s is imported as it is" % made.resource_path)
		check_equal(wrote.detect_alpha(), Image.ALPHA_NONE, "and has no alpha to be mended")


func test_low_effects_slow_it_and_never_stop_it() -> void:
	var fire := _fire()
	fire.set_shimmer(false)
	check_equal((fire.material as ShaderMaterial).get_shader_parameter(&"shimmer"), false, "the shader told")
	check(GroundFireScript.SHADER.code.contains("shimmer ? cover_view_time : floor(cover_view_time * LOW_FPS) / LOW_FPS"), "slower frames of a clock that runs on")


func test_what_burns_says_so() -> void:
	for kind: CoverKind in [FLOOR, COBWEB, FROST_BED, FROST_BED_RIM, LIGHTNING_BED, LIGHTNING_BED_RIM]:
		check(kind.burns(), "%s burns" % kind.id)
		check(kind.states[_state(kind, &"burning")].flames > 0.5, "%s: in flames" % kind.id)
	check(not FIRE_BED.burns(), "fire's own flowers do not")
	check(FLOOR.states[_state(FLOOR, &"catching")].flames == FLOOR.states[_state(FLOOR, &"burning")].flames, "oil that caught burns on as high")
	for id: StringName in [&"burning_down", &"doused", &"oiled", &"scorched"]:
		check_equal(FLOOR.states[_state(FLOOR, id)].flames, 0.0, "%s: no flames, or dying ones" % id)


func test_every_kind_feeds_the_one_sheet() -> void:
	var cover: CoverScript = own(CoverScript.new(0)) as CoverScript
	root.add_child(cover)
	var laid := _layout([FLOOR, COBWEB] as Array[CoverKind])
	laid.cells[20] = 2
	cover.step(1.0)
	cover.lay(laid)
	var fire := cover.get_node(^"Fire") as GroundFireScript
	check(fire != null and not fire.visible, "a room that can burn has its fire, unlit")
	cover.show_state(10, _state(FLOOR, &"burning"))
	cover.show_state(20, _state(COBWEB, &"burning"))
	check(not cover.may_sleep(Rect2()), "a room whose ground is catching does not sleep")
	cover.step(2.0)
	check(fire.visible, "lit")
	check(absf(fire.height_of(10, 2.0) - 0.6) < 0.001, "oil, low")
	check_equal(fire.height_of(20, 2.0), 1.0, "the web, flaring up")
	check_equal(fire.height_of(11, 2.0), 0.0, "and no other")


func test_a_room_where_nothing_burns_has_no_fire() -> void:
	var cover: CoverScript = own(CoverScript.new(0)) as CoverScript
	root.add_child(cover)
	cover.lay(_layout([FIRE_BED] as Array[CoverKind]))
	check(cover.get_node_or_null(^"Fire") == null, "none made")
