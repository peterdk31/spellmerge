extends "res://tests/support/suite.gd"
## The state is declared (online-ready N1, core/sim/README.md, "State by default"): every member of
## a simulation script (StateWalk.FOLDERS) is state unless the script lists it in DERIVED or VIEW
## (REFS are state, walked as who they point at), and state must be something the walker can hash
## and save. These checks read the scripts, not a game; tests/core/test_state_walked.gd walks the
## state of running games.
##
## - For every simulation script and every inner class of one: every listed name is a member (a
##   rename leaves none behind), and no state member is typed as something that cannot be state: a
##   node of the engine or of a script outside the simulation (a service, a sprite), a view-only
##   node, a Callable, a Signal or an RID.
## - What the walker cannot see, from the source: a static member belongs to no object, so it is
##   listed in DERIVED or VIEW (a cache, a test switch) and never holds state; and no state member
##   keeps a generator: chance comes from `sim` (core/sim/sim.gd, N3c). What simulation code may
##   not call (a clock, the dice, the engine's maths, input, the camera) is
##   tests/core/test_sim_rules.gd's (N9).
## - A name in VIEW is a member, or a function that only draws (N9).
## - A script that lists BY_ACTOR hands its parts over and checks them (`actor_parts`, `actor_part`,
##   `actor_part_problems`; props W3).
## - The simulation folders in core/sim/README.md's table are StateWalk.FOLDERS.
##
## Each failure names the file, the member and the fix ("add it to DERIVED, it is set up again, not
## saved").

const SimSource := preload("res://tests/support/sim_source.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

func test_every_listed_name_is_a_member() -> void:
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		var members: PackedStringArray = StateWalk.declared(script) + SimSource.statics_of(script)
		var view_functions: PackedStringArray = SimSource.view_functions(script)
		for list: String in StateWalk.LISTS:
			for name in StateWalk.listed(script, list):
				var known: bool = members.has(name) or (list == "VIEW" and view_functions.has(name))
				check(known, "%s: %s lists %s, which is no member%s (renamed?); take it out" % [entry["name"], list, name, " or function" if list == "VIEW" else ""])


## A script that lists BY_ACTOR (state the hash walks id by id, props W3) hands each id's part over:
## `actor_parts() -> int` and `actor_part(id) -> Array` (core/sim/sim_hash.gd, `Part`).
func test_a_parted_script_hands_its_parts_over() -> void:
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		if StateWalk.listed(script, "BY_ACTOR").is_empty():
			continue
		var methods: Dictionary[String, String] = {}
		for method: Dictionary in script.get_script_method_list():
			var returned: Dictionary = method["return"]
			methods[String(method["name"])] = type_string(int(returned["type"]))
		check_equal(methods.get("actor_parts", ""), "int", "%s lists BY_ACTOR: it has actor_parts() -> int" % entry["name"])
		check_equal(methods.get("actor_part", ""), "Array", "%s lists BY_ACTOR: it has actor_part(id) -> Array" % entry["name"])
		# What its parts leave out it checks itself (empty when they leave nothing out), asked at every
		# walk of every card (test_state_walked.gd).
		check_equal(methods.get("actor_part_problems", ""), "PackedStringArray", "%s lists BY_ACTOR: it has actor_part_problems() -> PackedStringArray" % entry["name"])
		# A BY_ACTOR member is state walked by id: in no other list (a REFS one would be entered in its
		# part, a DERIVED one never hashed).
		for list: String in ["DERIVED", "VIEW", "REFS", "SPARES"]:
			for name in StateWalk.listed(script, "BY_ACTOR"):
				check(not StateWalk.listed(script, list).has(name), "%s: %s is BY_ACTOR and %s; take it out of one" % [entry["name"], name, list])


## A setting a new run keeps (RUN_KEEPS, core/sim/sim_fresh.gd) is a state member: one in DERIVED or
## VIEW is never reset anyway, so listing it there too says the wrong thing.
func test_every_run_keep_is_state() -> void:
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		var not_state: PackedStringArray = StateWalk.listed(script, "DERIVED") + StateWalk.listed(script, "VIEW")
		for name in StateWalk.listed(script, "RUN_KEEPS"):
			check(not not_state.has(name), "%s: RUN_KEEPS lists %s, which is DERIVED or VIEW (never reset at a run's start anyway); take it out of one" % [entry["name"], name])


func test_no_state_member_is_typed_as_something_it_cannot_save() -> void:
	var classes: Dictionary[String, String] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		classes[String(entry["class"])] = String(entry["path"])
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		if StateWalk.is_view_only(script):
			continue
		var skip: PackedStringArray = StateWalk.listed(script, "DERIVED") + StateWalk.listed(script, "VIEW") + StateWalk.listed(script, "REFS")
		var inherited: PackedStringArray = StateWalk.declared(script.get_base_script()) if script.get_base_script() != null else PackedStringArray()
		# The members: a property that hands one of the script's own signals is none
		# (`StateWalk.handed_signals`; its form is held below).
		var members: PackedStringArray = StateWalk.declared(script)
		for info: Dictionary in script.get_script_property_list():
			var name: String = info["name"]
			if not members.has(name) or skip.has(name) or inherited.has(name):
				continue
			var why: String = _cannot_hold(info, classes)
			check(why.is_empty(), "%s: %s holds %s; add it to DERIVED (a service, set up again), REFS (another body, state) or VIEW (only the drawing reads it) (core/sim/README.md, \"Steps\")" % [entry["name"], name, why])


## The signals a script keeps on its node beside its `Signals`, because the drawn frame sends them
## on the main thread, never a step (core/README.md, the projectile manager).
const DRAWN_FRAME_SIGNALS: Dictionary = {"res://core/projectiles/projectile_manager.gd": ["batches_grown", "still_shots_drawn"]}


## A script's own signals kept on an object that is no Node (its inner class `Signals`,
## gameplay/actor/README.md, "A body's own signals"): the object is the member `_signals`, made with
## the script's object and listed DERIVED; each signal has a property of its name that only hands it
## (a getter and nothing stored, which is why `StateWalk.declared` leaves it out); and the script
## declares no signal on its node beside them (one sent in a step would be refused on the tick's
## thread).
func test_a_scripts_own_signals_are_handed_by_getters() -> void:
	var held: int = 0
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		var holder := script.get_script_constant_map().get(StateWalk.SIGNALS) as Script
		if holder == null:
			continue
		var source: String = SimSource.source_of(script)
		var types: Dictionary[String, int] = {}
		for info: Dictionary in script.get_script_property_list():
			types[String(info["name"])] = int(info["type"])
		check(source.contains("\nvar %s: Signals = Signals.new()\n" % StateWalk.SIGNALS_MEMBER), "%s: its signals' object is made with it: `var %s: Signals = Signals.new()`" % [entry["name"], StateWalk.SIGNALS_MEMBER])
		check(StateWalk.listed(script, "DERIVED").has(String(StateWalk.SIGNALS_MEMBER)), "%s: DERIVED lists %s (the signals' object is never state)" % [entry["name"], StateWalk.SIGNALS_MEMBER])
		var beside: Array[String] = []
		for info: Dictionary in script.get_script_signal_list():
			if not DRAWN_FRAME_SIGNALS.get(String(entry["name"]), PackedStringArray()).has(String(info["name"])):
				beside.append(String(info["name"]))
		check(beside.is_empty(), "%s keeps its signals in Signals, and declares %s on its node beside them: move them there" % [entry["name"], beside])
		for info: Dictionary in holder.get_script_signal_list():
			var name: String = info["name"]
			var form: String = "var %s: Signal:\n\tget:\n\t\treturn %s.%s\n" % [name, StateWalk.SIGNALS_MEMBER, name]
			check_equal(int(types.get(name, TYPE_NIL)), TYPE_SIGNAL, "%s: Signals.%s has a property of its name that hands it" % [entry["name"], name])
			check(source.contains("\n" + form), "%s: the property %s only hands its signal, written `%s`" % [entry["name"], name, form.c_escape()])
			check(not StateWalk.declared(script).has(name), "%s: %s is no member" % [entry["name"], name])
			held += 1
	check(held >= 17, "the bodies' own signals are held (%d found)" % held)


func test_no_static_member_holds_state() -> void:
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		if StateWalk.is_view_only(script):
			continue
		var listed: PackedStringArray = StateWalk.listed(script, "DERIVED") + StateWalk.listed(script, "VIEW")
		for name in SimSource.statics_of(script):
			check(listed.has(name), "%s: the static member %s belongs to no object, so no walk sees it; a cache or a switch goes in DERIVED, state goes in an object's member (core/sim/README.md, \"Steps\")" % [entry["name"], name])


func test_no_state_member_keeps_a_generator() -> void:
	for entry in SimSource.scripts():
		var script: Script = entry["script"]
		if StateWalk.is_view_only(script):
			continue
		var skip: PackedStringArray = StateWalk.listed(script, "VIEW")
		for info: Dictionary in script.get_script_property_list():
			var name: String = info["name"]
			if int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or skip.has(name):
				continue
			check(String(info["class_name"]) != "RandomNumberGenerator", "%s: %s keeps a generator; the simulation takes chance from its `sim` (core/sim/sim.gd): `sim.chance(purpose, key, counter)`, with a counter of its rolls as state (core/sim/README.md, \"Chance\")" % [entry["name"], name])


func test_the_readme_lists_the_simulation_folders() -> void:
	var listed := PackedStringArray()
	var row := RegEx.create_from_string("^\\| `([a-z_/]+/)` \\|")
	for line in FileAccess.get_file_as_string("res://core/sim/README.md").split("\n"):
		var found: RegExMatch = row.search(line)
		if found != null:
			listed.append("res://" + found.get_string(1))
	check_equal(listed, PackedStringArray(StateWalk.FOLDERS), "core/sim/README.md's table of simulation folders is StateWalk.FOLDERS, in order")


## What a member typed by `info` holds that cannot be state, or "".
static func _cannot_hold(info: Dictionary, classes: Dictionary[String, String]) -> String:
	var type: int = info["type"]
	match type:
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return "a %s" % type_string(type)
		TYPE_OBJECT:
			return _cannot_be(String(info["class_name"]), classes)
		TYPE_ARRAY:
			if int(info["hint"]) == PROPERTY_HINT_ARRAY_TYPE:
				return _cannot_be(String(info["hint_string"]), classes)
		TYPE_DICTIONARY:
			if int(info["hint"]) == PROPERTY_HINT_DICTIONARY_TYPE:
				for part in String(info["hint_string"]).split(";"):
					var why: String = _cannot_be(part, classes)
					if not why.is_empty():
						return why
	return ""


## Why an object of class `name` (engine or global script class) cannot be state, or "".
static func _cannot_be(name: String, classes: Dictionary[String, String]) -> String:
	if name.is_empty():
		return ""
	if classes.has(name):
		var script: Script = load(classes[name]) as Script
		if not _is_node(script.get_instance_base_type()):
			return ""
		if not StateWalk.is_simulation(script):
			return "a node of %s, outside the simulation" % classes[name].get_file()
		if StateWalk.is_view_only(script):
			return "a view-only node (%s)" % classes[name].get_file()
		return ""
	if _is_node(StringName(name)):
		return "a %s" % name
	return ""


static func _is_node(native: StringName) -> bool:
	return ClassDB.class_exists(native) and (native == &"Node" or ClassDB.is_parent_class(native, &"Node"))


## The hash's cost of a biome (connected biomes CB2, docs/milestones/connected-biomes.md, "The wall
## grid"): with a twelve-room biome laid, the biome's state is its map, about a kilobyte, while the
## grid's room layers (DERIVED: laid again from the map) are hundreds of kilobytes the hash never
## reads. What still grows with the biome's area is the projectile manager's target grid (`_cell_*`,
## `_shot_head`: 32 bytes a 64 px cell, state, filled as the snapshot's), named here so its cost is
## seen: about 6 KB for this row of rooms, about 190 KB for a 6000 x 4000 px biome.
## The projectile manager's target grid's bytes a cell (`_cell_head`, `_cell_count`, `_cell_box`,
## `_cell_filled`, `_shot_head`).
const TARGET_GRID_BYTES: int = 32


func test_a_twelve_room_biome_costs_the_hash_its_map_not_its_grid() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var mgr := own(ProjectileManagerScript.new()) as ProjectileManagerScript
	var empty: int = BiomeMaps.state_bytes({"Projectiles": mgr})
	var into := own(Node2D.new()) as Node2D
	var biome: BiomeWorld = BiomeMaps.laid(registry, mgr, into)
	var grid_layers: int = BiomeMaps.grid_layer_bytes(mgr.grid())
	var shots: int = BiomeMaps.state_bytes({"Projectiles": mgr}) - empty
	var map: int = BiomeMaps.state_bytes({"Biome": biome})
	print("CB2 hash cost of a 12-room biome (%s px): the map %d bytes, the projectile manager %+d bytes (its target grid); the grid's layers, not hashed, %d bytes" % [mgr.bounds().size, map, shots, grid_layers])
	check(map < 4096, "the map is a few kilobytes: %d bytes" % map)
	var cells: int = ceili(mgr.bounds().size.x / ProjectileManagerScript.GRID_CELL) * ceili(mgr.bounds().size.y / ProjectileManagerScript.GRID_CELL)
	check(shots <= TARGET_GRID_BYTES * cells, "the projectile manager grows by its target grid alone, %d bytes a cell: %+d bytes for %d cells" % [TARGET_GRID_BYTES, shots, cells])
	check(grid_layers > 100 * map, "what is left out is the grid's layers: %d bytes" % grid_layers)
	for member: String in ["_wall_cells", "_hole_cells", "_walk_cells", "_ground_cells", "_cover_cells"]:
		check(StateWalk.listed(RoomGrid, "DERIVED").has(member), "the grid's %s is DERIVED" % member)
