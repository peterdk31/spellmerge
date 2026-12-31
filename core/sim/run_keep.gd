class_name RunKeep
extends RefCounted
## What a saved run keeps of an object of the simulation, as named plain values, and the object put so
## again (run saves RS1, docs/milestones/run-saves.md). An object's script says which of its state
## members a saved run keeps, in a list beside its others (core/sim/README.md, "Run saves"):
##
##     const SAVED: Array[StringName] = [&"lain", &"_rolls"]
##     const ANEW: Array[StringName] = [&"fights_on"]
##
## `ANEW` are those a continued run starts without. `tests/core/test_run_keep_declared.gd` fails for a
## state member of such a script in neither list, and for one in SAVED of a type not kept here.
##
## **What a member may hold:** a bool, int, float, id (`StringName`), text, `Vector2` or `Rect2`, a
## packed array of numbers, vectors or texts, a typed array of ids, ints, floats, bools or `Rect2`, an
## object whose script has a SAVED list too (written inside it, and read back in place), or a typed array
## of such objects. An object may be null, alone or in an array. What the reader needs a new object for (a
## member that is null, an array's items) the holder makes: `func saved_blank(member: StringName) -> Object`.
## No node, no body, no actor id: they are others' in a continued run.
##
## **The values are JSON's**, by the members' names, so a member added later reads as its fresh value from
## an older save and one removed is passed over. JSON's numbers lose bits here (Godot 4.7 gives a quarter
## of all fractions back a little off), so only whole numbers up to WHOLE_MOST are numbers; any other
## float is the text of its 8 bytes ("x" and 16 hex digits), and any other int its digits as text.
##
## **Reading is strict and whole:** every value's type, range and length is checked before one is set,
## and an object may check them together (`func saved_problem() -> String`: lists that go by the same
## places are as long; it fills one an older save lacks first). With any problem nothing is changed, and the first one is the answer.

const SAVED: String = "SAVED"
## The kept members that still hold in a new map (`moving`).
const MOVES: String = "MOVES"
const ANEW: String = "ANEW"
## The method an object may check itself by, once read.
const CHECKS: StringName = &"saved_problem"
## The method an object makes a blank object for one of its members by.
const BLANKS: StringName = &"saved_blank"
## The largest whole number JSON gives back as it was (2^53 - 1).
const WHOLE_MOST: int = 9007199254740991
## The most items a list holds, the longest id and text, and how deep objects lie in one another.
const MAX_ITEMS: int = 65536
const MAX_ID: int = 64
const MAX_TEXT: int = 1024
const MAX_DEPTH: int = 8
const INT32_LEAST: int = -2147483648
const INT32_MOST: int = 2147483647
const INT64_LEAST: String = "-9223372036854775808"
const INT64_MOST: String = "9223372036854775807"
## The member types kept besides typed arrays and objects.
const KEPT_TYPES: PackedInt32Array = [
	TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING_NAME, TYPE_STRING, TYPE_VECTOR2, TYPE_RECT2,
	TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY,
	TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_STRING_ARRAY,
]
## What a typed array may hold.
const ITEM_TYPES: PackedInt32Array = [TYPE_STRING_NAME, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_RECT2]


## An object read and not yet set: its new values by member, and those it had.
class Pending:
	extends RefCounted
	var object: Object = null
	var values: Dictionary[StringName, Variant] = {}
	var before: Dictionary[StringName, Variant] = {}


## The members `script` says a saved run keeps.
static func kept_by(script: Script) -> PackedStringArray:
	return StateWalk.listed(script, SAVED)


## `object`'s kept members by name, as JSON's values. What `read` would refuse is not written: the
## member is left out and named in `problems` (such a run is not to be saved).
static func write(object: Object, problems: Array[String] = []) -> Dictionary:
	return as_json(take(object, problems), problems)


## A copy of `object`'s kept members by name, as they are now, for `as_json` later: a fraction of its work,
## for a step to do. An object inside is such a copy too, a list of objects a list of them.
static func take(object: Object, problems: Array[String] = []) -> Dictionary:
	return _taken(object, 0, problems)


## What `take` copied, as JSON's values (`write`). It touches nothing but the copy.
static func as_json(taken: Dictionary, problems: Array[String] = []) -> Dictionary:
	var out: Dictionary = {}
	for member: String in taken:
		var value: Variant = taken[member]
		if value == null:
			out[member] = null
		elif typeof(value) == TYPE_DICTIONARY:
			out[member] = as_json(value as Dictionary, problems)
		elif typeof(value) == TYPE_ARRAY and not (value as Array).is_typed():
			var records: Array = []
			for item: Variant in value as Array:
				records.append(null if item == null else as_json(item as Dictionary, problems))
			out[member] = records
		else:
			var made: Variant = _value_out(value)
			if made == null or not _reads_back(made, value):
				problems.append("%s holds a %s a saved run cannot keep" % [member, type_string(typeof(value))])
				continue
			out[member] = made
	return out


## Set `object`'s kept members as `record` says (`write`'s, read back from JSON): "" when done, else the
## first problem, named by its path under `name`, and nothing is changed. Only `trying`: nothing is
## changed either way.
static func read(record: Variant, object: Object, name: String, trying: bool = false) -> String:
	var pending: Array[Pending] = []
	var problem: String = _check(record, object, name, 0, pending)
	if problem != "":
		return problem
	for one: Pending in pending:
		for member: StringName in one.values:
			one.before[member] = one.object.get(member)
			one.object.set(member, one.values[member])
	for one: Pending in pending:
		if one.object.has_method(CHECKS):
			problem = String(one.object.call(CHECKS))
			if problem != "":
				_put_back(pending)
				return "%s: %s" % [name, problem]
	if trying:
		_put_back(pending)
	return ""


## Whether a text is an id: 1 to MAX_ID letters, digits and `_`.
static func is_id(text: String) -> bool:
	if text.is_empty() or text.length() > MAX_ID:
		return false
	for at in text.length():
		var code: int = text.unicode_at(at)
		if not ((code >= 97 and code <= 122) or (code >= 65 and code <= 90) or (code >= 48 and code <= 57) or code == 95):
			return false
	return true


## Whether a text is one a saved run keeps: at most MAX_TEXT letters, and of the control characters only
## a line's end and a tab (JSON's writer here gives others a form its reader refuses).
static func is_text(text: String) -> bool:
	if text.length() > MAX_TEXT:
		return false
	for at in text.length():
		var code: int = text.unicode_at(at)
		if code < 32 and code != 9 and code != 10:
			return false
	return true


## The first of `groups` of `object`'s members (each a list) that are not as long as one another, as a
## problem, or "": for a `saved_problem`.
static func uneven(object: Object, groups: Array[Array]) -> String:
	for group: Array in groups:
		for member: StringName in group:
			if len(object.get(member)) != len(object.get(group[0])):
				return "%s is not as long as %s" % [member, group[0]]
	return ""


## `record`, `object`'s, with only what still holds in a new map (`RunCheckpoint.moved`): the members its script
## names in MOVES, and so for each object inside; a script with no such list keeps all.
static func moving(record: Variant, object: Object) -> Variant:
	if typeof(record) != TYPE_DICTIONARY or object == null:
		return record
	var table: Dictionary = record
	var named: Variant = (object.get_script() as Script).get_script_constant_map().get(MOVES)
	var out: Dictionary = {}
	for member: Variant in table:
		if named != null and not (named as Array).has(StringName(member)):
			continue
		var inside: Variant = object.get(StringName(member))
		out[member] = moving(table[member], inside as Object) if typeof(inside) == TYPE_OBJECT else table[member]
	return out


## Every kept member of `from` copied into `to`, an object of the same script: true when done. False, nothing
## changed, when a list of the one is not as long as the other's: what `to` holds is not what was kept.
static func put(from: Object, to: Object) -> bool:
	var members: PackedStringArray = kept_by(from.get_script() as Script)
	for member: String in members:
		var value: Variant = from.get(member)
		if typeof(value) >= TYPE_ARRAY and len(value) != len(to.get(member)):
			return false
	for member: String in members:
		var value: Variant = from.get(member)
		to.set(member, value.duplicate() if typeof(value) >= TYPE_ARRAY else value)
	return true


static func _put_back(pending: Array[Pending]) -> void:
	for one: Pending in pending:
		for member: StringName in one.before:
			one.object.set(member, one.before[member])


# --- Writing -------------------------------------------------------------------------------------

static func _taken(object: Object, depth: int, problems: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	if object == null or depth > MAX_DEPTH:
		problems.append("no object to keep, or one more than %d deep" % MAX_DEPTH)
		return out
	for member: String in _kept_of(object):
		var value: Variant = object.get(member)
		if _holds_objects(value):
			if not object.has_method(BLANKS):
				problems.append("%s holds none, or a list, and its holder makes no object to read into" % member)
				continue
			if value == null:
				out[member] = null
				continue
			var records: Array = []
			for item: Object in value as Array:
				records.append(null if item == null else _object_taken(member, item, depth, problems))
			out[member] = records
		elif typeof(value) == TYPE_OBJECT:
			out[member] = _object_taken(member, value as Object, depth, problems)
		elif typeof(value) == TYPE_ARRAY:
			out[member] = (value as Array).duplicate()
			if not (value as Array).is_typed():
				problems.append("%s holds a list of no type" % member)
				out.erase(member)
		elif typeof(value) == TYPE_DICTIONARY:
			problems.append("%s holds a table" % member)
		elif typeof(value) >= TYPE_PACKED_BYTE_ARRAY:
			out[member] = value.duplicate()
		else:
			out[member] = value
	return out


## `kept_by` of `object`'s script. A node in the tree gives its script to the main thread alone, and a run is
## taken in the tick's steps: its SAVED list is read off it instead (a node has just the one, on its own script:
## tests/core/test_run_keep_declared.gd).
static func _kept_of(object: Object) -> PackedStringArray:
	if not object is Node:
		return kept_by(object.get_script() as Script)
	var own: Variant = object.get(SAVED)
	return PackedStringArray(own as Array) if own is Array else PackedStringArray()


static func _object_taken(member: String, held: Object, depth: int, problems: Array[String]) -> Dictionary:
	if held is Node or held.get_script() == null or kept_by(held.get_script() as Script).is_empty():
		problems.append("%s holds an object a saved run cannot keep" % member)
		return {}
	return _taken(held, depth + 1, problems)


## Whether a member holds an object or none, or a typed array of objects: written and read as records.
static func _holds_objects(value: Variant) -> bool:
	return value == null or (typeof(value) == TYPE_ARRAY and (value as Array).get_typed_builtin() == TYPE_OBJECT)


## Whether `made`, written from `value`, is read again. Whole numbers of a packed list always are: only
## how many is asked.
static func _reads_back(made: Variant, value: Variant) -> bool:
	if typeof(value) == TYPE_PACKED_BYTE_ARRAY or typeof(value) == TYPE_PACKED_INT32_ARRAY:
		return (made as Array).size() <= MAX_ITEMS
	return _value_in(made, value) != null


## `value` as JSON's, or null for one that cannot be kept.
static func _value_out(value: Variant) -> Variant:
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT:
			return _int_out(value as int)
		TYPE_FLOAT:
			return _float_out(value as float)
		TYPE_STRING, TYPE_STRING_NAME:
			return String(value)
		TYPE_VECTOR2:
			var at: Vector2 = value
			return [_float_out(at.x), _float_out(at.y)]
		TYPE_RECT2:
			var area: Rect2 = value
			return [_float_out(area.position.x), _float_out(area.position.y), _float_out(area.size.x), _float_out(area.size.y)]
		TYPE_PACKED_VECTOR2_ARRAY:
			var flat: Array = []
			for at: Vector2 in value as PackedVector2Array:
				flat.append(_float_out(at.x))
				flat.append(_float_out(at.y))
			return flat
		TYPE_PACKED_BYTE_ARRAY:
			return Array(value as PackedByteArray)
		TYPE_PACKED_INT32_ARRAY:
			return Array(value as PackedInt32Array)
		TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return _items_out(value)
		TYPE_ARRAY:
			return _items_out(value) if ITEM_TYPES.has((value as Array).get_typed_builtin()) else null
	return null


static func _items_out(items: Variant) -> Array:
	var out: Array = []
	for item: Variant in items:
		out.append(_value_out(item))
	return out


static func _int_out(value: int) -> Variant:
	return value if value >= -WHOLE_MOST and value <= WHOLE_MOST else str(value)


static func _float_out(value: float) -> Variant:
	# (Minus nought is whole and would come back as nought: by its bits, as any fraction.)
	if absf(value) <= float(WHOLE_MOST) and value == floorf(value) and not (value == 0.0 and 1.0 / value < 0.0):
		return int(value)
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	return "x" + bytes.hex_encode()


# --- Reading -------------------------------------------------------------------------------------

## `record` checked as `object`'s: what it sets is added to `pending`, the objects inside first.
static func _check(record: Variant, object: Object, path: String, depth: int, pending: Array[Pending]) -> String:
	if typeof(record) != TYPE_DICTIONARY:
		return "%s is no record" % path
	if object == null or depth > MAX_DEPTH:
		return "%s has no object to read into" % path
	var table: Dictionary = record
	var one := Pending.new()
	one.object = object
	for member: String in kept_by(object.get_script() as Script):
		if not table.has(member):
			continue
		var at: String = "%s.%s" % [path, member]
		var now: Variant = object.get(member)
		if typeof(now) == TYPE_OBJECT and table[member] != null:
			var inside: String = _check(table[member], now as Object, at, depth + 1, pending)
			if inside != "":
				return inside
			continue
		if typeof(now) == TYPE_OBJECT or _holds_objects(now):
			var why: String = _check_objects(table[member], now, at, member, one, depth, pending)
			if why != "":
				return why
			continue
		var read_value: Variant = _value_in(table[member], now)
		if read_value == null:
			return "%s is no %s" % [at, type_string(typeof(now))]
		one.values[StringName(member)] = read_value
	pending.append(one)
	return ""


## `value` checked as the member `member` of `one` that holds an object or none, or a list of them: what
## it is set to is added to `one`, its new objects (the holder's own making, `saved_blank`) to `pending`.
static func _check_objects(value: Variant, now: Variant, path: String, member: String, one: Pending, depth: int, pending: Array[Pending]) -> String:
	if not one.object.has_method(BLANKS):
		return "%s: its holder makes no object to read into" % path
	if typeof(now) != TYPE_ARRAY:
		var made: Object = null
		if value != null:
			made = one.object.call(BLANKS, StringName(member)) as Object
			var inside: String = _check(value, made, path, depth + 1, pending)
			if inside != "":
				return inside
		one.values[StringName(member)] = made
		return ""
	if typeof(value) != TYPE_ARRAY or (value as Array).size() > MAX_ITEMS:
		return "%s is no list" % path
	var typed: Array = now
	var items := Array([], TYPE_OBJECT, typed.get_typed_class_name(), typed.get_typed_script())
	for item: Variant in value as Array:
		var made: Object = null
		if item != null:
			made = one.object.call(BLANKS, StringName(member)) as Object
			var inside: String = _check(item, made, "%s[%d]" % [path, items.size()], depth + 1, pending)
			if inside != "":
				return inside
		items.append(made)
	one.values[StringName(member)] = items
	return ""


## JSON's `value` as one of the type `now` has, or null when it is none.
static func _value_in(value: Variant, now: Variant) -> Variant:
	match typeof(now):
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING_NAME, TYPE_STRING:
			return _plain_in(value, typeof(now))
		TYPE_VECTOR2:
			var pair: Variant = _list_in(value, TYPE_FLOAT)
			return Vector2(pair[0], pair[1]) if pair != null and (pair as Array).size() == 2 else null
		TYPE_RECT2:
			var four: Variant = _list_in(value, TYPE_FLOAT)
			return Rect2(four[0], four[1], four[2], four[3]) if four != null and (four as Array).size() == 4 else null
		TYPE_PACKED_BYTE_ARRAY:
			var bytes: Variant = _list_in(value, TYPE_INT, 0, 255)
			return PackedByteArray(bytes as Array) if bytes != null else null
		TYPE_PACKED_INT32_ARRAY:
			var ints: Variant = _list_in(value, TYPE_INT, INT32_LEAST, INT32_MOST)
			return PackedInt32Array(ints as Array) if ints != null else null
		TYPE_PACKED_INT64_ARRAY:
			var longs: Variant = _list_in(value, TYPE_INT)
			return PackedInt64Array(longs as Array) if longs != null else null
		TYPE_PACKED_FLOAT32_ARRAY:
			var floats: Variant = _list_in(value, TYPE_FLOAT)
			return PackedFloat32Array(floats as Array) if floats != null else null
		TYPE_PACKED_FLOAT64_ARRAY:
			var doubles: Variant = _list_in(value, TYPE_FLOAT)
			return PackedFloat64Array(doubles as Array) if doubles != null else null
		TYPE_PACKED_STRING_ARRAY:
			var texts: Variant = _list_in(value, TYPE_STRING)
			return PackedStringArray(texts as Array) if texts != null else null
		TYPE_PACKED_VECTOR2_ARRAY:
			var flat: Variant = _list_in(value, TYPE_FLOAT)
			if flat == null or (flat as Array).size() % 2 != 0:
				return null
			var places := PackedVector2Array()
			for at in range(0, (flat as Array).size(), 2):
				places.append(Vector2(flat[at], flat[at + 1]))
			return places
		TYPE_ARRAY:
			var typed: Array = now
			var items: Variant = _list_in(value, typed.get_typed_builtin()) if ITEM_TYPES.has(typed.get_typed_builtin()) else null
			return Array(items as Array, typed.get_typed_builtin(), &"", null) if items != null else null
	return null


## JSON's `value` as a list of `type`s (an int's from `least` to `most`), or null.
static func _list_in(value: Variant, type: int, least: int = -9223372036854775808, most: int = 9223372036854775807) -> Variant:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() > MAX_ITEMS:
		return null
	var out: Array = []
	for item: Variant in value as Array:
		var made: Variant = _plain_in(item, type)
		if made == null or (type == TYPE_INT and ((made as int) < least or (made as int) > most)):
			return null
		out.append(made)
	return out


## JSON's `value` as a bool, an int, a float, an id (empty: none) or a text, or null.
static func _plain_in(value: Variant, type: int) -> Variant:
	match type:
		TYPE_BOOL:
			return value if typeof(value) == TYPE_BOOL else null
		TYPE_INT:
			return int_in(value)
		TYPE_FLOAT:
			return _float_in(value)
		TYPE_STRING_NAME:
			return StringName(value as String) if typeof(value) == TYPE_STRING and (value == "" or is_id(value as String)) else null
		TYPE_STRING:
			return value if typeof(value) == TYPE_STRING and is_text(value as String) else null
		TYPE_RECT2:
			return _value_in(value, Rect2())
	return null


## JSON's `value` as an int, or null when it is none.
static func int_in(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT:
		var number: float = value
		return int(number) if absf(number) <= float(WHOLE_MOST) and number == floorf(number) else null
	if typeof(value) == TYPE_INT:
		return value
	# One past JSON's whole numbers: its digits, exactly as they are written.
	if typeof(value) != TYPE_STRING:
		return null
	var text: String = value
	if text == INT64_LEAST:
		return text.to_int()
	var digits: String = text.trim_prefix("-")
	if not digits.is_valid_int() or digits.length() > INT64_MOST.length() or (digits.length() == INT64_MOST.length() and digits > INT64_MOST):
		return null
	return text.to_int() if str(text.to_int()) == text else null


static func _float_in(value: Variant) -> Variant:
	if typeof(value) == TYPE_STRING:
		var text: String = value
		var digits: String = text.substr(1)
		# (A sign is a valid hex number's, but no byte's.)
		if text.length() != 17 or not text.begins_with("x") or digits[0] in "+-" or not digits.is_valid_hex_number():
			return null
		var number: float = digits.hex_decode().decode_double(0)
		return null if is_nan(number) else number
	var whole: Variant = int_in(value)
	return float(whole as int) if whole != null else null
