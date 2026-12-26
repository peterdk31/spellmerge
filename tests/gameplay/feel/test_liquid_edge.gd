extends "res://tests/support/suite.gd"
## Where the floor's liquids are drawn (cover_flat.gdshader, "Shape") against the cells they lie on: round, yet never
## farther than a third of a cell from them, so nobody stands in drawn liquid that is not there, nor in liquid not
## drawn. The shader's spread worked out here for every neighbourhood a cell can have, with its own constants.

const FlatShader: Shader = preload("res://gameplay/feel/cover_flat.gdshader")
const CoverFlatScript := preload("res://gameplay/feel/cover_flat.gd")
const CoverRingsScript := preload("res://gameplay/feel/cover_rings.gd")
## Points a cell's side, and the most the drawn edge may leave the cells' own (cells).
const POINTS: int = 16
const MOST: float = 0.34


## The number the shader gives the constant `named`.
func _constant(named: String) -> float:
	var found: RegExMatch = RegEx.create_from_string("const (?:float|int) %s = ([0-9.]+);" % named).search(FlatShader.code)
	check(found != null, "the shader has %s" % named)
	return found.get_string(1).to_float() if found != null else 0.0


## The shader's `weights`: a cell and its two neighbours at `at` (-0.5 to 0.5).
func _weights(at: float) -> Vector3:
	return Vector3(0.5 * (0.5 - at) * (0.5 - at), 0.75 - at * at, 0.5 * (0.5 + at) * (0.5 + at))


## How far `at` is from the cell `off` cells away (cells; 0 inside it).
func _far(at: Vector2, off: Vector2) -> float:
	return Vector2(maxf(absf(at.x - off.x) - 0.5, 0.0), maxf(absf(at.y - off.y) - 0.5, 0.0)).length()


func test_the_edge_stays_by_its_cells() -> void:
	var level: float = _constant("LEVEL")
	var wander: float = _constant("WANDER")
	var bare: float = _constant("BARE")
	var out: float = 0.0
	var short: float = 0.0
	for y in POINTS:
		for x in POINTS:
			var at := Vector2((x + 0.5) / POINTS - 0.5, (y + 0.5) / POINTS - 0.5)
			var wx: Vector3 = _weights(at.x)
			var wy: Vector3 = _weights(at.y)
			var weights := PackedFloat32Array()
			var fars := PackedFloat32Array()
			for near in CoverFlatScript.NEIGHBOURS:
				weights.append(wx[near.x + 1] * wy[near.y + 1])
				fars.append(_far(at, Vector2(near)))
			for mask in 256:
				var lies: float = 0.0
				var to_drawn: float = 9.0
				var to_bare: float = 9.0
				for bit in 8:
					if mask & (1 << bit):
						lies += weights[bit]
						to_drawn = minf(to_drawn, fars[bit])
					else:
						to_bare = minf(to_bare, fars[bit])
				# A bare cell: drawn over at most this far from a drawn one, but for the middle kept bare.
				if lies + wander > level and at.length() >= bare:
					out = maxf(out, to_drawn)
				# A drawn one: bare at most this far from a bare one.
				if lies + wx.y * wy.y - wander <= level:
					short = maxf(short, to_bare)
	check(out <= MOST, "drawn at most a third of a cell past its cells (%.3f)" % out)
	check(short <= MOST, "and at most a third of a cell short of them (%.3f)" % short)
	check(out > 0.1 and short > 0.1, "and it is round, not the cells' own edge")


## Each of the 512 patterns of a cell and its eight neighbours: a drawn cell's middle is always drawn, a bare one's never,
## whatever lies round it and however the edge wanders.
func test_a_middle_is_drawn_as_its_cell_is() -> void:
	var level: float = _constant("LEVEL")
	var wander: float = _constant("WANDER")
	var middle: Vector3 = _weights(0.0)
	var bare: float = _constant("BARE")
	check(FlatShader.code.contains("own < 0.25 && dot(c, c) < BARE * BARE"), "the shader keeps a bare cell's middle bare")
	var wrong: int = 0
	var needed: int = 0
	for pattern in 512:
		var drawn: bool = pattern & 256 != 0
		var lies: float = middle.y * middle.y if drawn else 0.0
		for bit in 8:
			if pattern & (1 << bit):
				var near: Vector2i = CoverFlatScript.NEIGHBOURS[bit]
				lies += middle[near.x + 1] * middle[near.y + 1]
		var shows: bool = lies - wander > level if drawn else lies + wander > level
		if shows and not drawn and bare > 0.0:
			# Bare floor with liquid all round it: only `BARE` keeps its middle.
			needed += 1
			shows = false
		wrong += 1 if shows != drawn else 0
	check_equal(wrong, 0, "patterns whose middle is drawn wrong")
	check(needed < 32, "few bare cells would be drawn over without it (%d)" % needed)


func test_the_shader_and_its_script_agree() -> void:
	check_equal(int(_constant("STATES")), CoverFlatScript.STATES, "states")
	check_equal(int(_constant("LOOKS")), CoverFlatScript.LOOKS, "looks")
	check_equal(int(_constant("MIXED")), CoverFlatScript.MIXED, "mixed")
	check_equal(int(_constant("FLAMES")), CoverFlatScript.FLAMES, "flames")
	check_equal(int(_constant("LEND")), CoverFlatScript.LEND, "lend")
	check_equal(int(_constant("RINGS")), CoverRingsScript.MOST, "rings")
	check_equal(_constant("RING_SECONDS"), CoverRingsScript.SECONDS, "a ring's seconds")
	check_equal(int(_constant("GROW")), CoverState.FlatMotion.GROW, "grow")
	check_equal(int(_constant("SHRINK")), CoverState.FlatMotion.SHRINK, "shrink")
	check_equal(int(_constant("CRACKLE")), CoverState.FlatMotion.CRACKLE, "crackle")


## A liquid is a row of `liquid_set`: the floor's surfaces go by their own numbers in it.
func test_the_liquids_go_by_the_surfaces_numbers() -> void:
	var include: ShaderInclude = preload("res://gameplay/feel/liquid.gdshaderinc")
	for surface: String in ["WATER", "ICE", "STEAM", "OIL", "FIRE", "SCORCH"]:
		check(include.code.contains("const int LIQUID_%s = %d;" % [surface, CoverState.FlatSurface[surface]]), "%s is %d in the include" % [surface, CoverState.FlatSurface[surface]])
	var seen: Dictionary[String, bool] = {}
	for found in RegEx.create_from_string("const int (LIQUID_[A-Z]+) = ([0-9]+);").search_all(include.code):
		check(not seen.has(found.get_string(2)), "%s has a number of its own" % found.get_string(1))
		seen[found.get_string(2)] = true
