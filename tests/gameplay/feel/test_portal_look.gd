extends "res://tests/support/suite.gd"
## The portal look (gameplay/feel/portal_look.gd; docs/milestones/carrier-looks-fixes.md, phase 2):
## from one typed read of the open portals (`PortalView`), each gate's lens is a quad drawn by the
## portal card's shader (or the plain one), sized by how open it is, and its lips, loose motes and
## the line to each exit are real motes, placed on the GPU (`portal_motes.gd`, a row a stream), the
## first lip in the first infusion and the second in the second; a gate out of every view is not drawn.
const PortalLookScript := preload("res://gameplay/feel/portal_look.gd")
const PortalMotesScript := preload("res://gameplay/feel/portal_motes.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const MOTES_SHADER_PATH: String = "res://gameplay/feel/portal_motes.gdshader"
const MotesScript := preload("res://gameplay/feel/mote.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const CARD_SHADER: Shader = preload("res://content/spells/carriers/portal/portal.gdshader")
const FIRE := Color("e0592f")
const FROST := Color("7fd4f0")

var look: PortalLookScript
var motes: MotesScript
var view: PortalView


func before_each() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var kinds: Array[MoteKind] = []
	for kind: Resource in registry.get_all(&"motes"):
		kinds.append(kind as MoteKind)
	motes = own(MotesScript.new(4096, 0, kinds)) as MotesScript
	root.add_child(motes)
	look = own(PortalLookScript.new()) as PortalLookScript
	root.add_child(look)
	view = PortalView.new()


## One portal of `infusions`, open `since` s with `left` s to go: its mouth at (100, 100) and one
## exit at (200, 100), both facing right, radius 12.
func _one_portal(infusions: PackedColorArray, since: float, left: float) -> void:
	view.portals = 1
	view.hold_portals(1)
	view.key[0] = 3
	view.caster[0] = -1
	view.look[0] = 0
	view.core[0] = infusions[0] if not infusions.is_empty() else Color.WHITE
	view.infusions[0] = infusions
	view.since[0] = since
	view.left[0] = left
	view.first_gate[0] = 0
	view.gate_count[0] = 2
	view.gates = 2
	view.hold_gates(2)
	for g in 2:
		view.centre[g] = Vector2(100.0 + 100.0 * g, 100.0)
		view.face[g] = Vector2.RIGHT
		view.radius[g] = 12.0
		view.mouth[g] = 1 if g == 0 else 0


## The lens quad of gate `g` as written: [x axis, y axis, centre, custom alpha].
func _lens(g: int) -> Array:
	var rows: PackedFloat32Array = look._rows
	var i: int = g * ManagerScript.DRAW_STRIDE
	return [Vector2(rows[i], rows[i + 4]), Vector2(rows[i + 1], rows[i + 5]), Vector2(rows[i + 3], rows[i + 7]), rows[i + 15]]


func test_an_open_portal_draws_a_lens_a_gate_sized_by_how_open_it_is() -> void:
	_one_portal(PackedColorArray([FIRE]), 2.0, 2.0)
	look.step(view, null, motes, 2.0)
	check_equal(look.gates_drawn, 2, "a lens for its mouth and its exit")
	var mouth: Array = _lens(0)
	check(mouth[2].is_equal_approx(Vector2(100.0, 100.0)), "the mouth's lens on the mouth")
	check(is_equal_approx(mouth[0].length(), 2.0 * (PortalLookScript.HALF_WIDE + PortalLookScript.GATE_PAD)), "open: its width across the way through (%s)" % mouth[0])
	check(is_equal_approx(mouth[1].length(), 2.0 * (PortalLookScript.HALF_TALL + PortalLookScript.GATE_PAD)), "and its height up it (%s)" % mouth[1])
	check(mouth[0].normalized().is_equal_approx(Vector2.RIGHT), "its width along the way through")
	check(mouth[3] >= 0.5 and _lens(1)[3] < 0.5, "the mouth told from the exit")
	_one_portal(PackedColorArray([FIRE]), 0.1, 2.0)
	look.step(view, null, motes, 2.1)
	var opening: Array = _lens(0)
	check(opening[1].length() > 2.0 * PortalLookScript.GATE_PAD and opening[0].length() < 2.0 * (PortalLookScript.HALF_WIDE * 0.5 + PortalLookScript.GATE_PAD), "a tenth of a second in: tall, not yet wide (%s, %s)" % [opening[0], opening[1]])
	_one_portal(PackedColorArray([FIRE]), 0.0, 2.0)
	look.step(view, null, motes, 2.2)
	check_equal(look.gates_drawn, 0, "the moment it opens, nothing yet")


## Row `row` of the motes' batch as written: [what (LIP, LOOSE, LINE), its flags, its kind, its core
## colour, its transform's x axis, y axis and origin, its colour's alpha as a count].
func _motes_row(row: int) -> Array:
	var data: PackedFloat32Array = look._motes.row_data(row)
	var code: int = roundi(data[10] * 255.0)
	return [code % 4, code - code % 4, roundi(data[9] * MotesScript.KIND_CODE), Color(data[12], data[13], data[14]), Vector2(data[0], data[4]), Vector2(data[1], data[5]), Vector2(data[3], data[7]), roundi(data[11] * 255.0)]


func test_its_lips_are_motes_an_infusion_each() -> void:
	_one_portal(PackedColorArray([FIRE, FROST]), 2.0, 2.0)
	look.step(view, null, motes, 2.0)
	check(look.motes_placed >= 2 * 2 * PortalLookScript.LIP_ROWS * PortalLookScript.LIP_MOTES, "two lips of motes a gate (%d)" % look.motes_placed)
	var ward: int = motes.kind_index(PortalLookScript.KIND)
	var lips: Dictionary = {}
	for row in look._motes.rows:
		var data: Array = _motes_row(row)
		check_equal(data[2], ward, "a ward mote's stream")
		if data[0] != PortalMotesScript.LIP:
			continue
		var right: bool = (data[1] & PortalMotesScript.RIGHT) != 0
		lips[right] = (lips.get(right, 0) as int) + 1
		check((data[3] as Color).is_equal_approx(Color(FROST.r, FROST.g, FROST.b) if right else Color(FIRE.r, FIRE.g, FIRE.b)), "the left lip in the first infusion, the right in the second")
		check(is_equal_approx(data[5].x, PortalLookScript.HALF_TALL) and is_equal_approx(data[5].y, PortalLookScript.HALF_WIDE), "the lens's half height and width, open (%s)" % data[5])
		check(is_equal_approx(data[4].x, 0.0), "the way through runs right (angle %s)" % data[4].x)
	check(lips.get(false, 0) == 2 and lips.get(true, 0) == 2, "a lip a side a gate (%s)" % lips)
	check_equal(look._motes.rows, 2 * 2 + 2 * 2 + 1, "a row a lip, a row of loose motes an infusion a gate, and a row of the line")


func test_a_gate_facing_down_turns_its_up() -> void:
	_one_portal(PackedColorArray([FIRE]), 2.0, 2.0)
	view.face[0] = Vector2.DOWN
	look.step(view, null, motes, 2.0)
	var data: Array = _motes_row(0)
	check_equal(data[0], PortalMotesScript.LIP, "its first row a lip")
	check(is_equal_approx(data[4].x, PI / 2.0), "the way through runs down (angle %s)" % data[4].x)
	# Across (0, 1): a quarter turn is (-1, 0), whose y is not above 0, so the look keeps it: no FLIP.
	check_equal(data[1] & PortalMotesScript.FLIP, 0, "up as the shader turns it")
	view.face[0] = Vector2.UP
	look.step(view, null, motes, 2.1)
	check(is_equal_approx(_motes_row(0)[4].x, -PI / 2.0), "the way through runs up")
	# Across (0, -1): a quarter turn is (1, 0); kept too.
	check_equal(_motes_row(0)[1] & PortalMotesScript.FLIP, 0, "kept")
	view.face[0] = Vector2.LEFT
	look.step(view, null, motes, 2.2)
	# Across (-1, 0): a quarter turn is (0, -1), up already: no flip. Right (1, 0) turns to (0, 1): flipped.
	check_equal(_motes_row(0)[1] & PortalMotesScript.FLIP, 0, "facing left, up is the quarter turn")
	view.face[0] = Vector2.RIGHT
	look.step(view, null, motes, 2.3)
	check_equal(_motes_row(0)[1] & PortalMotesScript.FLIP, PortalMotesScript.FLIP, "facing right, the look turned its up the other way")


func test_its_loose_motes_take_each_infusion_in_turn() -> void:
	_one_portal(PackedColorArray([FIRE, FROST, Color.WHITE]), 2.0, 2.0)
	look.step(view, null, motes, 2.0)
	var slots: Array[float] = []
	for row in look._motes.rows:
		var data: Array = _motes_row(row)
		if data[0] == PortalMotesScript.LOOSE and (data[1] & PortalMotesScript.MOUTH) != 0:
			slots.append(data[5].y)
			check_equal(data[7], 3, "every third loose mote a row")
			check(is_equal_approx(data[5].x, 1.0), "the gate's size")
	check_equal(slots, [0.0, 1.0, 2.0] as Array[float], "the mouth's loose motes in each infusion, a row each")
	# Before it is wide, no loose motes.
	_one_portal(PackedColorArray([FIRE]), 0.22, 2.0)
	look.step(view, null, motes, 2.1)
	for row in look._motes.rows:
		check(_motes_row(row)[0] != PortalMotesScript.LOOSE, "no loose motes before it is half open")


func test_the_line_runs_from_the_mouth_to_each_exit() -> void:
	_one_portal(PackedColorArray([FIRE]), 2.0, 2.0)
	look.step(view, null, motes, 2.0)
	var lines: Array = []
	for row in look._motes.rows:
		if _motes_row(row)[0] == PortalMotesScript.LINE:
			lines.append(_motes_row(row))
	check_equal(lines.size(), 1, "one stretch: its dots fit in a row")
	if lines.size() == 1:
		var line: Array = lines[0]
		check(line[6].is_equal_approx(Vector2(100.0, 100.0)), "from the mouth")
		check(line[4].is_equal_approx(Vector2(PortalLookScript.LINE_STEP, 0.0)), "a dot every LINE_STEP towards the exit (%s)" % line[4])
		var dots: int = int(100.0 / PortalLookScript.LINE_STEP)
		check(line[5].is_equal_approx(Vector2(2.0, dots - 1)), "its ends clear of the gates (%s)" % line[5])
	# A long line takes rows of QUADS dots.
	view.centre[1] = Vector2(100.0 + PortalLookScript.LINE_STEP * (PortalMotesScript.QUADS * 2 + 10), 100.0)
	look.step(view, null, motes, 2.1)
	var count: int = 0
	for row in look._motes.rows:
		count += 1 if _motes_row(row)[0] == PortalMotesScript.LINE else 0
	check_equal(count, 3, "a long line in three rows")


func test_a_gate_out_of_every_view_is_not_drawn() -> void:
	_one_portal(PackedColorArray([FIRE]), 2.0, 2.0)
	var boxes := ViewBoxesScript.new()
	boxes.set_one(Rect2(1000.0, 1000.0, 300.0, 200.0))
	look.step(view, null, motes, 2.0, boxes)
	check(look.gates_drawn == 0 and look.motes_placed == 0 and look._motes.rows == 0, "nothing, out of the view")
	check_equal(look.gates_unseen, 2, "both gates left out")
	# A second view on the exit: its gate and the line to it, not the mouth's.
	boxes.add(Rect2(180.0, 60.0, 100.0, 80.0))
	look.step(view, null, motes, 2.1, boxes)
	check_equal(look.gates_drawn, 1, "the exit's lens, in the second view")
	check(_lens(0)[2].is_equal_approx(Vector2(200.0, 100.0)), "the exit's")
	var mouth_rows: int = 0
	var line_rows: int = 0
	for row in look._motes.rows:
		var data: Array = _motes_row(row)
		mouth_rows += 1 if data[0] != PortalMotesScript.LINE and (data[1] & PortalMotesScript.MOUTH) != 0 else 0
		line_rows += 1 if data[0] == PortalMotesScript.LINE else 0
	check(mouth_rows == 0 and line_rows == 1, "none of the mouth's motes, and the line to the exit (%d, %d)" % [mouth_rows, line_rows])
	# A view on the line between them alone: the line still drawn.
	boxes.set_one(Rect2(140.0, 90.0, 20.0, 20.0))
	look.step(view, null, motes, 2.2, boxes)
	check_equal(look.gates_drawn, 0, "no lens")
	check(look._motes.rows == 1 and _motes_row(0)[0] == PortalMotesScript.LINE, "the line alone")
	# No view (none known): every gate.
	look.step(view, null, motes, 2.3, ViewBoxesScript.new())
	check_equal(look.gates_drawn, 2, "every gate with no view known")


func test_the_motes_take_the_motes_tables() -> void:
	_one_portal(PackedColorArray([FIRE]), 2.0, 2.0)
	look.step(view, null, motes, 2.0)
	var mine: ShaderMaterial = look._motes.draw_material()
	check(mine.get_shader_parameter(&"kind_table") != null and mine.get_shader_parameter(&"shape_atlas") != null, "the kinds' table and shapes handed over")
	for uniform: StringName in PortalMotesScript.SHARED:
		check(mine.get_shader_parameter(uniform) == motes.draw_material().get_shader_parameter(uniform), "the motes' %s" % uniform)
	check(is_equal_approx(float(mine.get_shader_parameter(&"sim_time")), 2.0), "Feel's clock")


## The shader places the motes by the look's numbers and codes, and draws each as mote.gdshader does
## (its `mote_shade` and its fragment, line for line): a change to one fails here until the other
## changes with it.
func test_the_motes_shader_is_the_looks_and_the_motes() -> void:
	var code: String = FileAccess.get_file_as_string(MOTES_SHADER_PATH)
	var ints: Dictionary = {"LIP_MOTES": PortalLookScript.LIP_MOTES, "LIP_ROWS": PortalLookScript.LIP_ROWS, "LOOSE_MOTES": PortalLookScript.LOOSE, "LIP": PortalMotesScript.LIP, "LOOSE": PortalMotesScript.LOOSE, "LINE": PortalMotesScript.LINE, "MOUTH": PortalMotesScript.MOUTH, "RIGHT": PortalMotesScript.RIGHT, "FLIP": PortalMotesScript.FLIP, "MAX_KINDS": MotesScript.MAX_KINDS, "SHAPE_SIZE": MoteKind.SHAPE_SIZE, "SHAPE_CELL": MoteKind.SHAPE_CELL}
	for name: String in ints:
		check(code.contains("const int %s = %d;" % [name, ints[name]]), "the shader's %s is %d" % [name, ints[name]])
	var floats: Dictionary = {"LIP_RUN": PortalLookScript.LIP_RUN, "LOOSE_REACH": PortalLookScript.LOOSE_REACH, "ROW_LIFE": PortalLookScript.ROW_LIFE, "TWINKLE_FROM": PortalLookScript.TWINKLE_FROM, "TWINKLE_SPAN": PortalLookScript.TWINKLE_SPAN, "DIM_AGE": PortalLookScript.DIM_AGE, "LINE_AGE": PortalLookScript.LINE_AGE, "SOURCE_CODE": MotesScript.SOURCE_CODE, "KIND_CODE": MotesScript.KIND_CODE, "EXACT_SOURCE": MotesScript.EXACT_SOURCE, "TABLE_SOURCE": MotesScript.TABLE_SOURCE}
	for name: String in floats:
		var found := RegEx.create_from_string("const\\s+float\\s+%s\\s*=\\s*([-0-9.]+)\\s*;" % name).search(code)
		check(found != null and is_equal_approx(found.get_string(1).to_float(), float(floats[name])), "the shader's %s is %s" % [name, floats[name]])
	check_equal(PortalMotesScript.QUADS, PortalLookScript.LIP_ROWS * PortalLookScript.LIP_MOTES, "a row's quads hold a lip's two rows")
	check(PortalMotesScript.QUADS >= PortalLookScript.LOOSE and PortalMotesScript.LOOSE_MOTES == PortalLookScript.LOOSE, "and a gate's loose motes")
	var mote: String = FileAccess.get_file_as_string("res://gameplay/feel/mote.gdshader")
	for part: String in ["vec3 mote_shade(", "void fragment() {", "float glow_radius("]:
		check(_block(code, part) != "" and _block(code, part) == _block(mote, part), "%s is mote.gdshader's" % part)
	check(mote.contains("float lit = shade <= 1 && !lit_only ? motion.w * glow_strength : 0.0;") and code.contains("float lit = shade <= 1 ? motion.w * glow_strength : 0.0;"), "the mote's glow (one not lit-only)")
	for line: String in ["reach = lit > 0.0 ? reach + GLOW_REACH * detail : sway.w;", "int shade = int(min(shade_from + floor(t / life * (4.0 - shade_from)), 3.0));", "m_rgb = mix(m_rgb, mote_shade(source, INSTANCE_CUSTOM.rgb, s, min(shade + 1, 3)), ground_glares);", "float frame = shape.y < 0.5 ? floor(t / life * frames) : (shape.y < 1.5 ? floor(t * shape.z + s * frames) : floor(s * frames));", "m_cell_turn = vec4(vec2(frame, float(k)) * float(SHAPE_CELL), turn);", "ground.x += sway.x * (sin(tm * sway.y + phase) - sin(phase));"]:
		var mine: String = line.replace("ground.x += sway.x * (sin(tm", "seen.x += sway.x * (sin(t")
		check(mote.contains(line) and code.contains(mine), "the mote's look: %s" % mine)
	var look_code: String = FileAccess.get_file_as_string("res://gameplay/feel/portal_look.gd")
	check(look_code.contains("var key: int = int(view.key[p] % 4096)") and FileAccess.get_file_as_string("res://gameplay/feel/portal_motes.gd").contains("posmod(key * 97 + n * 13, KEY_SPAN)"), "a gate's key from its portal's")


## The text of the block of `code` that starts with `head`, to its closing brace at the line's start.
func _block(code: String, head: String) -> String:
	var at: int = code.find(head)
	if at < 0:
		return ""
	var end: int = code.find("\n}\n", at)
	return code.substr(at, end - at) if end >= 0 else ""


func test_with_no_pool_it_draws_its_lenses_and_no_motes() -> void:
	_one_portal(PackedColorArray(), 2.0, 2.0)
	look.step(view, null, null, 2.0)
	check_equal(look.gates_drawn, 2, "the lenses still")
	check_equal(look.motes_placed, 0, "no motes with particles off")
	look.step(null, null, motes, 2.1)
	check(look.gates_drawn == 0 and look.motes_placed == 0, "nothing with no portals")


func test_the_lens_is_the_cards_shader_or_the_plain_one() -> void:
	check(look.lens_shader() == PortalLookScript.PLAIN_SHADER, "plain before any card says")
	look.use_shaders([CARD_SHADER] as Array[Shader])
	check(look.lens_shader() == CARD_SHADER, "the portal card's own")
	look.use_shaders([] as Array[Shader])
	check(look.lens_shader() == PortalLookScript.PLAIN_SHADER, "plain when no card names one")


func test_it_opens_tall_then_wide_and_closes_the_other_way() -> void:
	var early: Vector2 = PortalLookScript.opening(0.15, 3.0)
	check(early.x > 0.5 and early.y < 0.05, "tall first (%s)" % early)
	check(PortalLookScript.opening(1.0, 3.0).is_equal_approx(Vector2.ONE), "then whole")
	var closing: Vector2 = PortalLookScript.opening(3.0, 0.4)
	check(closing.x > 0.9 and closing.y < 0.9, "narrowing first as it closes (%s)" % closing)
	check(PortalLookScript.opening(3.0, 0.0).is_zero_approx(), "gone at its end")


func test_the_gate_include_pads_the_lens_as_the_look_does() -> void:
	var code: String = (load("res://core/projectiles/shot_portal.gdshaderinc") as ShaderInclude).code
	var found := RegEx.create_from_string("const\\s+float\\s+GATE_PAD\\s*=\\s*([-0-9.]+)\\s*;").search(code)
	check(found != null and is_equal_approx(found.get_string(1).to_float(), PortalLookScript.GATE_PAD), "shot_portal.gdshaderinc's GATE_PAD is the look's, so a quad's size is read back as the lens it was sized for")
