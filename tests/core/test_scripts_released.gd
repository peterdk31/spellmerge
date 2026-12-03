extends "res://tests/support/suite.gd"
## Every script can be freed at exit: no script holds itself through the typed containers of its
## members' defaults. A member `Array[X]` (or a `Dictionary` typed with X) keeps a strong reference
## to the script X in its default value, so a script whose typed array names its own class, or two
## scripts whose typed arrays name each other, hold each other for good: Godot never frees them,
## nor the scripts they name, and every process ends with "ERROR: N resources still in use at exit"
## (found 2026-12-03: `PropStateLook.passages: Array[PropStateLook]` of hub awakening HA3 kept
## prop_state_look.gd, prop_layer.gd and mote_source.gd alive, and tools/ptest.sh counted every
## suite failed). That message comes only after the suites have run, where the runner cannot see it,
## so this reads the cause instead: the scripts the game names (every global class) and every script
## the typed containers of their members' defaults reach, and fails for each cycle among them, naming
## it and the fix. (A typed container in a const, a static or a function's local is not read.)

## Each cycle, as the scripts on it in order (the first again at the end), in the graph `holds`:
## script path -> the paths it holds (a script that holds itself is a cycle of one).
static func cycles(holds: Dictionary[String, PackedStringArray]) -> Array[PackedStringArray]:
	var found: Array[PackedStringArray] = []
	var done: Dictionary[String, bool] = {}
	var keys: Array[String] = holds.keys()
	keys.sort()
	for start: String in keys:
		if done.has(start):
			continue
		# Depth first, the path on a stack: an edge back into the path closes a cycle.
		var path: PackedStringArray = PackedStringArray([start])
		var next: Array[int] = [0]
		var on_path: Dictionary[String, int] = {start: 0}
		while not path.is_empty():
			var at: String = path[path.size() - 1]
			var out: PackedStringArray = holds.get(at, PackedStringArray())
			var k: int = next[next.size() - 1]
			if k >= out.size():
				done[at] = true
				on_path.erase(at)
				path.remove_at(path.size() - 1)
				next.pop_back()
				continue
			next[next.size() - 1] = k + 1
			var to: String = out[k]
			if on_path.has(to):
				var cycle: PackedStringArray = path.slice(on_path[to])
				cycle.append(to)
				found.append(cycle)
			elif not done.has(to):
				on_path[to] = path.size()
				path.append(to)
				next.append(0)
	return found


## The scripts `script`'s members' defaults hold through their typed containers.
static func held_by(script: Script) -> Array[Script]:
	var held: Array[Script] = []
	for info: Dictionary in script.get_script_property_list():
		if int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = script.get_property_default_value(StringName(info["name"]))
		if value is Array:
			var typed: Script = (value as Array).get_typed_script() as Script
			if typed != null:
				held.append(typed)
		elif value is Dictionary:
			for typed: Script in [(value as Dictionary).get_typed_key_script() as Script, (value as Dictionary).get_typed_value_script() as Script]:
				if typed != null:
					held.append(typed)
	return held


func _name(script: Script) -> String:
	return script.resource_path if not script.resource_path.is_empty() else str(script)


func test_no_script_holds_itself() -> void:
	var holds: Dictionary[String, PackedStringArray] = {}
	var todo: Array[Script] = []
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var script: Script = load(String(entry["path"])) as Script
		check(script != null, "%s (%s) loads" % [entry["class"], entry["path"]])
		if script != null:
			todo.append(script)
	check(todo.size() > 100, "the game's global classes are read (%d)" % todo.size())
	while not todo.is_empty():
		var script: Script = todo.pop_back()
		var key: String = _name(script)
		if holds.has(key):
			continue
		var out: PackedStringArray = PackedStringArray()
		for held: Script in held_by(script):
			out.append(_name(held))
			todo.append(held)
		holds[key] = out
	for cycle: PackedStringArray in cycles(holds):
		check(false, "scripts that hold each other through the typed containers of their members (%s; one that holds itself is named twice): Godot never frees them, and every process ends with \"resources still in use at exit\". Type one of those members with a base class instead (Array[Resource]) and cast its rows where they are read (as PropStateLook.passages and passage_at do)" % " -> ".join(cycle))


## The finder of cycles: one of one script, one of two, one further on, and none in a tree.
func test_cycles_are_found() -> void:
	var tree: Dictionary[String, PackedStringArray] = {"a": PackedStringArray(["b", "c"]), "b": PackedStringArray(["c"]), "c": PackedStringArray()}
	check_equal(cycles(tree).size(), 0, "a tree (two ways to one script) has no cycle")
	var own: Dictionary[String, PackedStringArray] = {"look": PackedStringArray(["layer", "look"]), "layer": PackedStringArray(["source"])}
	check_equal(cycles(own), [PackedStringArray(["look", "look"])], "a script that holds itself")
	var pair: Dictionary[String, PackedStringArray] = {"a": PackedStringArray(["b"]), "b": PackedStringArray(["a"])}
	check_equal(cycles(pair), [PackedStringArray(["a", "b", "a"])], "two scripts that hold each other")
	var on: Dictionary[String, PackedStringArray] = {"a": PackedStringArray(["b"]), "b": PackedStringArray(["c"]), "c": PackedStringArray(["b"])}
	check_equal(cycles(on), [PackedStringArray(["b", "c", "b"])], "a cycle further on, without the script that leads to it")


## The reader of a script's holds sees a typed array's script: PropStateLook holds PropLayer.
func test_typed_arrays_are_read() -> void:
	var held: Array[Script] = held_by(PropStateLook)
	check(held.has(PropLayer), "PropStateLook.layers (Array[PropLayer]) holds PropLayer")
	check(not held.has(PropStateLook), "PropStateLook holds no PropStateLook (passages are Array[Resource])")
