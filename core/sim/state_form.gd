class_name StateForm
extends RefCounted
## The form a snapshot has on the wire: what `StateWriter` writes and `StateReader` reads (core/sim/README.md, "The state
## on the wire"). Its marks and limits, and the tables both machines make from their own game: scripts and content as
## numbers (`GameFiles`), engine classes as places in NATIVES, and what each member of a script may hold.
##
## **The bytes:** a head (FORMAT, 16 bits; the length unpacked, 32 bits), then the rest packed with zstd: `GameFiles.stamp()`
## (64 bits), the bodies, the areas. A value is a mark and what the mark says; numbers are little endian.

## Raised when the form changes.
const FORMAT: int = 1
const HEAD_BYTES: int = 6

# A value's mark.
const NOTHING: int = 0
const FALSE: int = 1
const TRUE: int = 2
const WHOLE: int = 3
const REAL: int = 4
## A String and a StringName: the number of a text, followed by the text the first time.
const TEXT: int = 5
const NAME: int = 6
## A value of a fixed size (`FIXED`): its type, then its parts.
const PARTS: int = 7
## A packed array: its type, its length, its bytes.
const PACKED: int = 8
## A typed array of plain values: its type, its length, its values.
const PLAINS: int = 9
## An array: its type, its length, its items; EMPTY has nothing but empty slots, SPARSE its filled slots, each after its place.
const LIST: int = 10
const EMPTY: int = 11
const SPARSE: int = 12
## A spare list: its type and how many.
const SPARES: int = 13
## A dictionary: its two types, its length, then each key and value.
const TABLE: int = 14
## An object of a script: the script, its flags, then its members in the plan's order. Its number is how many came before.
const OBJECT: int = 15
const IDLE: int = 16
const SEEN: int = 17
## A reference: a node by its body's actor id and its path under it; an object by its number.
const NODE: int = 18
const LINK: int = 19
## A file's resource: the file's number and which resource in it (0: the file's own).
const CONTENT: int = 20
## A frozen object: its script and members; KEPT one met before, SHARED one of the few copies its script keeps.
const FROZEN: int = 21
const KEPT: int = 22
const SHARED: int = 23

# An OBJECT's flags.
const IS_NODE: int = 1
const HAS_ADDED: int = 2

## What a reader takes at most. Each is some times what the largest world with four players needs
## (tests/benchmark/snapshot_cost.gd prints it).
const MAX_PACKED_BYTES: int = 8 * 1024 * 1024
const MAX_BYTES: int = 32 * 1024 * 1024
const MAX_OBJECTS: int = 40_000
## Slots of every list, table and spare list together (an EMPTY list's are not backed by bytes).
const MAX_SLOTS: int = 1_000_000
## Objects of every spare list together, and nodes added in play of every body: made at the restore, for no bytes or a few.
const MAX_SPARES: int = 10_000
const MAX_ADDED: int = 10_000
const MAX_TEXTS: int = 20_000
const MAX_TEXT_BYTES: int = 4096
const MAX_DEPTH: int = 64
## The same for frozen objects, one inside the other: a spell's trigger holds its payload, which holds the next spell, and
## a staff has up to 64 slots. What walks them (the state hash) goes no deeper than some 300 without filling the stack.
const MAX_FROZEN_DEPTH: int = 200
## And every value inside them: a list between two objects is one more.
const MAX_FROZEN_VALUES: int = 500
const MAX_BODIES: int = preload("res://core/actors/actors.gd").ACTORS
## The largest place, length or speed there is, in units: far past any world, and near enough that a grid's cell there is
## a whole number. And the most of a thing one other thing makes (a spell's shots), for a `state_problem`.
const FAR: float = 1.0e6
const MANY: int = 100_000
## The names of a node's path, and of a node.
const MAX_STEPS: int = 12

## A body's scene when it has none.
const NO_SCENE: int = 0xFFFFFFFF
## The static function a script looks through its own state with (`StateReader`), before `now` takes it (the area or body
## of this game; null for an object inside one): `state_problem(state: Dictionary[StringName, Variant], now: Object) -> String`.
const STATE_PROBLEM: StringName = &"state_problem"

## Types written as PARTS: how many 32-bit parts, and whether they are floats.
const FIXED: Dictionary[int, Array] = {
	TYPE_VECTOR2: [2, true],
	TYPE_VECTOR2I: [2, false],
	TYPE_RECT2: [4, true],
	TYPE_RECT2I: [4, false],
	TYPE_VECTOR3: [3, true],
	TYPE_VECTOR4: [4, true],
	TYPE_COLOR: [4, true],
}
## Bytes of one item of each packed array (a PackedStringArray's items are texts).
const ITEM_BYTES: Dictionary[int, int] = {
	TYPE_PACKED_BYTE_ARRAY: 1,
	TYPE_PACKED_INT32_ARRAY: 4,
	TYPE_PACKED_INT64_ARRAY: 8,
	TYPE_PACKED_FLOAT32_ARRAY: 4,
	TYPE_PACKED_FLOAT64_ARRAY: 8,
	TYPE_PACKED_VECTOR2_ARRAY: 8,
	TYPE_PACKED_VECTOR3_ARRAY: 12,
	TYPE_PACKED_COLOR_ARRAY: 16,
	TYPE_PACKED_VECTOR4_ARRAY: 16,
}
## The engine classes a typed array or dictionary of the state names, by number (0: none).
const NATIVES: Array[StringName] = [&"", &"RefCounted", &"Resource", &"Object", &"Node", &"Node2D", &"PackedScene", &"Shader", &"Texture2D"]
## Every inner class of a file has a place below this, after the file's own script (0).
const INNER: int = 64

## Script to its number (`script_number`), as found so far, and back.
static var _numbers: Dictionary[Script, int] = {}
static var _scripts: Dictionary[int, Script] = {}
## Which files' inner classes were looked through.
static var _looked: Dictionary[int, bool] = {}
## The file `make_ready` looks at next.
static var _ready_to: int = 0
## Script to whether an object of it may be made with no arguments.
static var _makes: Dictionary[Script, bool] = {}
## Script to whether an object of it may be state, and whether a node of it may be added in play; a scene's number to its
## root's script.
static var _may_be: Dictionary[Script, bool] = {}
static var _adds: Dictionary[Script, bool] = {}
static var _of_scene: Dictionary[int, Script] = {}
## Script to the few copies it keeps for the whole game (`copies_of`).
static var _copies: Dictionary[Script, Array] = {}
## Script to whether it looks through its own state.
static var _looks_through: Dictionary[Script, bool] = {}
## Script to what each member of its plan is declared to hold (`declared`).
static var _declared: Dictionary[Script, Array] = {}
## Script to every name it goes by in a declaration.
static var _names: Dictionary[Script, Dictionary] = {}
## A file with resources inside it to those, the file's own first.
static var _inside: Dictionary[String, Array] = {}


## Numbers the scripts in use ahead of the first state written, about `budget_usec` at a time, so that it need not
## wait for it. True once it is done; call it again until then.
static func make_ready(budget_usec: int) -> bool:
	if not GameFiles.list_beside():
		return false
	var until: int = Time.get_ticks_usec() + budget_usec
	while _ready_to < GameFiles.count(GameFiles.SCRIPTS):
		if not _looked.has(_ready_to) and ResourceLoader.has_cached(GameFiles.path_of(GameFiles.SCRIPTS, _ready_to)):
			_look_in(_ready_to)
		_ready_to += 1
		if Time.get_ticks_usec() >= until:
			break
	return _ready_to >= GameFiles.count(GameFiles.SCRIPTS)


## The number of `script`, or -1 for one that is no simulation script.
static func script_number(script: Script) -> int:
	if script == null:
		return -1
	if _numbers.has(script):
		return _numbers[script]
	var number: int = -1
	if script.resource_path != "":
		var file: int = GameFiles.number_of(GameFiles.SCRIPTS, script.resource_path)
		number = file * INNER if file >= 0 else -1
	else:
		# An inner class: its file is loaded, since it is.
		for file in GameFiles.count(GameFiles.SCRIPTS):
			if not _looked.has(file) and ResourceLoader.has_cached(GameFiles.path_of(GameFiles.SCRIPTS, file)):
				_look_in(file)
		return _numbers.get(script, -1)
	_numbers[script] = number
	return number


## Script `number`, or null for a number that names none.
static func script_at(number: int) -> Script:
	if _scripts.has(number):
		return _scripts[number]
	@warning_ignore("integer_division")
	var file: int = number / INNER
	if number < 0 or file >= GameFiles.count(GameFiles.SCRIPTS):
		return null
	if number % INNER == 0:
		_scripts[number] = GameFiles.load_at(GameFiles.SCRIPTS, file) as Script
	elif not _looked.has(file):
		_look_in(file)
	return _scripts.get(number)


## Every inner class of file `file`, numbered in the order of their names.
static func _look_in(file: int) -> void:
	_looked[file] = true
	var found: Array[Script] = []
	_inner_classes(GameFiles.load_at(GameFiles.SCRIPTS, file) as Script, found)
	for i in mini(found.size(), INNER - 1):
		if not _numbers.has(found[i]):
			_numbers[found[i]] = file * INNER + i + 1
			_scripts[file * INNER + i + 1] = found[i]


static func _inner_classes(of: Script, into: Array[Script]) -> void:
	if of == null:
		return
	var constants: Dictionary = of.get_script_constant_map()
	var names: PackedStringArray = PackedStringArray()
	for name: Variant in constants:
		names.append(String(name))
	names.sort()
	for name in names:
		var inner: Script = constants[StringName(name)] as Script if typeof(constants[StringName(name)]) == TYPE_OBJECT else null
		if inner != null and inner.resource_path == "" and not into.has(inner):
			into.append(inner)
			_inner_classes(inner, into)


## Whether an object of `script` may be state: no node (those are the world's, or a body's), nothing view as a whole.
static func may_be(script: Script) -> bool:
	if not _may_be.has(script):
		_may_be[script] = script.can_instantiate() and not StateWalk.is_view_only(script) and not ClassDB.is_parent_class(script.get_instance_base_type(), &"Node")
	return _may_be[script]


## Whether one may be made: it may be state, and takes no arguments (one that takes some is the world's own, written in place).
static func may_make(script: Script) -> bool:
	if not _makes.has(script):
		_makes[script] = may_be(script) and not _wants_arguments(script)
	return _makes[script]


## The few copies a FROZEN script keeps for the whole game, which are told apart by which they are (an AI's behaviours):
## its `static func shared_copies() -> Array`, or an empty array for one that has none.
static func copies_of(script: Script) -> Array:
	if not _copies.has(script):
		var has: bool = false
		for method: Dictionary in script.get_script_method_list():
			has = has or String(method["name"]) == "shared_copies"
		_copies[script] = script.call(&"shared_copies") if has else []
	return _copies[script]


static func _wants_arguments(script: Script) -> bool:
	for method: Dictionary in script.get_script_method_list():
		if String(method["name"]) == "_init":
			return (method["args"] as Array).size() > (method["default_args"] as Array).size()
	return false


## Whether a node of `script` may be added to a body in play.
static func may_add(script: Script) -> bool:
	if not _adds.has(script):
		_adds[script] = script.can_instantiate() and ClassDB.is_parent_class(script.get_instance_base_type(), &"Node") and not _wants_arguments(script)
	return _adds[script]


## Whether `script` looks through its own state (`STATE_PROBLEM`).
static func looks_through(script: Script) -> bool:
	if not _looks_through.has(script):
		var has: bool = false
		for method: Dictionary in script.get_script_method_list():
			has = has or String(method["name"]) == STATE_PROBLEM
		_looks_through[script] = has
	return _looks_through[script]


## The script of the root node of scene file `file`, a scene it stands on asked in turn; null for no scene.
static func scene_script(file: int) -> Script:
	if not _of_scene.has(file):
		_of_scene[file] = _root_script(file)
	return _of_scene[file]


static func _root_script(file: int) -> Script:
	var scene: PackedScene = GameFiles.load_at(GameFiles.CONTENT, file) as PackedScene
	while scene != null:
		var state: SceneState = scene.get_state()
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"script":
				return state.get_node_property_value(0, i) as Script
		scene = state.get_node_instance(0)
	return null


## The resource numbered [file, which] of `content`, or an empty array for one that is in no file of the game.
static func content_number(content: Resource) -> PackedInt32Array:
	var path: String = content.resource_path
	var inside: int = path.find("::")
	var file_path: String = path if inside < 0 else path.left(inside)
	var file: int = GameFiles.number_of(GameFiles.CONTENT, file_path)
	var which: int = 0
	if file >= 0 and inside >= 0:
		which = _resources_in(file_path, file).find(content)
	return PackedInt32Array() if file < 0 or which < 0 else PackedInt32Array([file, which])


## The resource `which` of file `file` (`content_number`), or null for numbers that name none.
static func content_at(file: int, which: int) -> Resource:
	var path: String = GameFiles.path_of(GameFiles.CONTENT, file)
	if path == "" or which < 0:
		return null
	if which == 0:
		return GameFiles.load_at(GameFiles.CONTENT, file)
	var inside: Array = _resources_in(path, file)
	return inside[which] if which < inside.size() else null


## The resources of the file at `path`, its own first, then those inside it as its members come.
static func _resources_in(path: String, file: int) -> Array:
	if not _inside.has(path):
		var found: Array = []
		_resources_of(GameFiles.load_at(GameFiles.CONTENT, file), path, found)
		_inside[path] = found
	return _inside[path]


static func _resources_of(value: Variant, path: String, into: Array) -> void:
	match typeof(value):
		TYPE_ARRAY:
			for item: Variant in value:
				_resources_of(item, path, into)
		TYPE_DICTIONARY:
			for key: Variant in value:
				_resources_of(key, path, into)
				_resources_of(value[key], path, into)
		TYPE_OBJECT:
			var resource: Resource = value as Resource
			if resource == null or into.has(resource) or not (resource.resource_path == path or resource.resource_path.begins_with(path + "::")):
				return
			into.append(resource)
			for info: Dictionary in resource.get_property_list():
				if int(info["usage"]) & PROPERTY_USAGE_STORAGE and int(info["type"]) in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_NIL]:
					_resources_of(resource.get(info["name"]), path, into)


## What each member of `script`'s plan is declared to hold, in its order: [type, class or item type, value type].
static func declared(script: Script) -> Array:
	if _declared.has(script):
		return _declared[script]
	var infos: Dictionary[String, Dictionary] = {}
	for info: Dictionary in script.get_script_property_list():
		infos[String(info["name"])] = info
	var out: Array = []
	for name: Variant in StateWalk.plan(script)[0]:
		var info: Dictionary = infos.get(String(name), {})
		var type: int = int(info.get("type", TYPE_NIL))
		var hint: String = String(info.get("hint_string", ""))
		match type:
			TYPE_OBJECT:
				out.append([type, String(info["class_name"]), ""])
			TYPE_ARRAY:
				out.append([type, _hinted(hint) if int(info["hint"]) in [PROPERTY_HINT_ARRAY_TYPE, PROPERTY_HINT_TYPE_STRING] else "", ""])
			TYPE_DICTIONARY:
				var both: PackedStringArray = hint.split(";") if int(info["hint"]) in [PROPERTY_HINT_DICTIONARY_TYPE, PROPERTY_HINT_TYPE_STRING] else PackedStringArray()
				out.append([type, _hinted(both[0]), _hinted(both[1])] if both.size() == 2 else [type, "", ""])
			_:
				out.append([type, "", ""])
	_declared[script] = out
	return out


## A hint's type by its name: "StaffBase", or an exported member's "24/17:StaffBase" and "2/0:".
static func _hinted(hint: String) -> String:
	var colon: int = hint.find(":")
	if colon < 0:
		return hint
	var type: int = hint.left(colon).get_slice("/", 0).to_int()
	return hint.substr(colon + 1) if type == TYPE_OBJECT else type_string(type)


## Whether an object of `script` is what a declaration calls `name` ("": any object).
static func is_a(script: Script, name: String) -> bool:
	if name == "" or name == "Object":
		return true
	if not _names.has(script):
		var names: Dictionary[String, bool] = {}
		var at: Script = script
		while at != null:
			if at.get_global_name() != &"":
				names[String(at.get_global_name())] = true
			at = at.get_base_script()
		var native: StringName = script.get_instance_base_type()
		while native != &"":
			names[String(native)] = true
			native = ClassDB.get_parent_class(native)
		_names[script] = names
	return _names[script].has(name)


## Whether content is what a declaration calls `name`.
static func content_is_a(content: Resource, name: String) -> bool:
	var script: Script = content.get_script() as Script
	return is_a(script, name) if script != null else name == "" or content.is_class(name)


## Whether an array's (or a table's keys' or values') type is what a declaration calls `name` ("": any).
static func type_is(builtin: int, native: StringName, of: Script, name: String) -> bool:
	if name == "":
		return true
	if builtin != TYPE_OBJECT:
		return type_string(builtin) == name
	return is_a(of, name) if of != null else String(native) == name


## Whether `path` leads only down from a node, by plain names: "." or "Arena/EmberImp".
static func is_way_down(path: String) -> bool:
	if path == ".":
		return true
	var steps: PackedStringArray = path.split("/")
	if steps.size() > MAX_STEPS:
		return false
	for step in steps:
		if not is_node_name(step):
			return false
	return true


## Whether `name` is a node's plain name (the engine's own for a nameless one has an @).
static func is_node_name(name: String) -> bool:
	if name.is_empty() or name.length() > 64:
		return false
	for at in name.length():
		var letter: int = name.unicode_at(at)
		var plain: bool = (letter >= 48 and letter <= 57) or (letter >= 64 and letter <= 90) or (letter >= 97 and letter <= 122) or letter == 95 or letter == 45 or letter == 32
		if not plain:
			return false
	return true


# --- What a `state_problem` asks -----------------------------------------------


## The first of `names` in `state` that is no count of things (0 to MANY), or "".
static func many_problem(state: Dictionary[StringName, Variant], names: Array[StringName]) -> String:
	for name in names:
		if state[name] < 0 or state[name] > MANY:
			return "%s is %d" % [name, state[name]]
	return ""


## The first of `names` in `state` (a number, a vector or a packed array of vectors) further off than FAR, or "".
static func far_problem(state: Dictionary[StringName, Variant], names: Array[StringName]) -> String:
	for name in names:
		var value: Variant = state[name]
		var sound: bool = true
		match typeof(value):
			TYPE_VECTOR2:
				sound = absf(value.x) <= FAR and absf(value.y) <= FAR
			TYPE_PACKED_VECTOR2_ARRAY:
				for at: Vector2 in value:
					sound = sound and absf(at.x) <= FAR and absf(at.y) <= FAR
			_:
				sound = absf(value) <= FAR
		if not sound:
			return "%s is %s" % [name, str(value).left(64)]
	return ""


## The first number of the table `name` that is not from `least` to `most`, or "".
static func within_problem(state: Dictionary[StringName, Variant], name: StringName, least: int, most: int) -> String:
	for number: int in state[name]:
		if number < least or number > most:
			return "%s is %d of %d" % [name, number, most]
	return ""


## The length of a table as a snapshot keeps it, or -1 for a value that is none.
static func size_of(value: Variant) -> int:
	if value is Snapshot.List:
		return (value as Snapshot.List).items.size()
	return value.size() if typeof(value) >= TYPE_ARRAY else -1


## Whether the table `name` has `room` (a member) places for each of `rows` rows, or what is wrong.
static func rows_problem(state: Dictionary[StringName, Variant], name: StringName, rows: int, room: StringName) -> String:
	if state[room] < 1 or state[room] > MANY or state[name].size() != rows * state[room]:
		return "%s has %d places, %d for each of %d rows" % [name, state[name].size(), state[room], rows]
	return ""
