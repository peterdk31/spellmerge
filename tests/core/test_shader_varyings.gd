extends "res://tests/support/suite.gd"
## No shader hands its fragments more varyings than a GPU has slots (the desktop's Vulkan renderer gives
## each one of its own; docs/DECISIONS.md, D1): one too many does not compile there, so its look is not drawn,
## while OpenGL, the web and a headless run show nothing wrong (2026-12-24: the swap orb and the flashes, by
## the one varying of prop_tops.gdshaderinc). `tests/smoke/renderer_shaders.gd` with `--expect=mobile` compiles them
## for real; this counts them as Godot does, in any run.

const ShaderSource := preload("res://tests/support/shader_source.gd")
## A GPU's slots, and those Godot's own canvas shader takes (its error counted 33 for a shader of 24).
const SLOTS: int = 32
const GODOTS_OWN: int = 9

var _varying: RegEx = RegEx.create_from_string("^\\s*varying\\s+(?:flat\\s+|smooth\\s+)?(?:lowp\\s+|mediump\\s+|highp\\s+)?(\\w+)\\s*(?:\\[\\s*(\\d+)\\s*\\])?\\s*([^;]*);")


func test_every_shader_fits_a_gpus_slots() -> void:
	var paths: Array[String] = []
	for folder: String in ["res://core", "res://gameplay", "res://content", "res://hud", "res://art"]:
		_shaders_in(folder, paths)
	check(paths.size() > 50, "the game's shaders (%d)" % paths.size())
	var most: int = 0
	for path in paths:
		var used: int = _slots_of(ShaderSource.of(load(path) as Shader)) + GODOTS_OWN
		most = maxi(most, used)
		check(used <= SLOTS, "%s: %d varyings with Godot's own, a GPU has %d: pack two in one, or drop one" % [path, used, SLOTS])
	check(most > SLOTS - 4, "the largest are near the limit, so they are counted (%d)" % most)


func test_the_count_is_godots() -> void:
	check_equal(_slots_of("varying vec2 a;\nvarying flat vec4 b;\n// varying float c;\nvarying float d, e;\nuniform float f;"), 4, "one each, whatever its size; two in a line are two")
	check_equal(_slots_of("varying flat vec4 a[3];\nvarying float b[2];"), 5, "a slot for each of an array")
	check_equal(_slots_of("varying mat3 a;"), 3, "a matrix's columns")
	check_equal(_slots_of("#define ON\n#ifdef ON\nvarying float a;\n#else\nvarying float b;\nvarying float c;\n#endif\n#ifndef ON\nvarying float d;\n#endif"), 1, "only what is compiled in")
	check_equal(_slots_of("#ifndef INC\n#define INC\nvarying float a;\n#endif\n#ifndef INC\n#define INC\nvarying float a;\n#endif"), 1, "an include met twice")


## How many slots the varyings of `code` (its includes expanded) take.
func _slots_of(code: String) -> int:
	var defined: Dictionary[String, bool] = {}
	# Whether each open #if's part is compiled in.
	var open: Array[bool] = []
	var slots: int = 0
	for line in code.split("\n"):
		var bare: String = line.get_slice("//", 0).strip_edges()
		var name: String = bare.get_slice(" ", 1).get_slice("(", 0).strip_edges()
		if bare.begins_with("#ifdef") or bare.begins_with("#ifndef"):
			open.append(defined.has(name) == bare.begins_with("#ifdef"))
		elif bare.begins_with("#if") or bare.begins_with("#elif"):
			check(false, "a test on a value, which this does not read: %s" % bare)
			open.append(true)
		elif bare.begins_with("#else"):
			open[-1] = not open[-1]
		elif bare.begins_with("#endif"):
			open.pop_back()
		elif false in open:
			continue
		elif bare.begins_with("#define"):
			defined[name] = true
		elif bare.begins_with("#undef"):
			defined.erase(name)
		else:
			var found: RegExMatch = _varying.search(bare)
			if found != null:
				slots += _slots_in(found)
	return slots


## The slots of one line of varyings: `varying type[n] a, b[m];`.
func _slots_in(found: RegExMatch) -> int:
	var type: String = found.get_string(1)
	var each: int = type.right(1).to_int() if type.begins_with("mat") else 1
	if found.get_string(2) != "":
		each *= found.get_string(2).to_int()
	var slots: int = 0
	for one in found.get_string(3).split(","):
		slots += each * (one.get_slice("[", 1).to_int() if one.contains("[") else 1)
	return slots


func _shaders_in(folder: String, found: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gdshader"):
			found.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		_shaders_in(folder.path_join(inner), found)
