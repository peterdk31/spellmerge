class_name StateReader
extends RefCounted
## Reads a snapshot another machine wrote (`StateWriter`; core/sim/README.md, "The state on the wire"). What comes in may
## have been made up by anybody, so nothing in it is believed:
## - every count is checked against the bytes left, or `StateForm`'s limits, before anything is made for it;
## - a script, a resource, a scene is a number in this game's own tables; an area is one this game has;
## - an object is made only of a simulation script, has the members this game's walker says, and each holds what its
##   script declares it to;
## - a script whose numbers are read as places in tables, by the native code above all, looks through its own:
##   `StateForm.STATE_PROBLEM` ("" for sound).
##
## The first thing wrong ends it: `problem` says what, `snapshot` stays null, and nothing of the game was touched, since
## reading only makes records (and frozen objects nothing holds yet).
##
##     var reader := StateReader.new(bytes, Tick.state_areas())
##     if reader.problem == "":
##         reader.snapshot.restore(Tick.state_areas(), get_tree().root)
##
## A big one takes seconds on a slow machine: `StateReader.new(bytes, areas, false)`, then `step(budget)` each frame
## until it says it is done.

const Actors := preload("res://core/actors/actors.gd")

## What was read, or null.
var snapshot: Snapshot = null
## What was wrong ("": nothing).
var problem: String = ""

var _in: PackedByteArray = PackedByteArray()
var _at: int = 0
var _into: Dictionary
var _made: Snapshot = Snapshot.new()
var _texts: PackedStringArray = PackedStringArray()
## The script of each object read, by its number.
var _of: Array[Script] = []
var _frozen: Array[Object] = []
## Whether each frozen object is whole: one still being read may not be met inside itself.
var _whole: PackedByteArray = PackedByteArray()
## Frozen objects being read, one inside the other.
var _nested: int = 0
## Spares and added nodes asked for so far.
var _spares: int = 0
var _added: int = 0
## How the walker takes the member being read (`StateWalk.plan`): references are in REF members only, and what is
## written in place in the others.
var _how: int = StateWalk.PLAIN
## The script the area being read is of.
var _root_of: Script = null
## Slots of lists and tables asked for so far.
var _slots: int = 0
var _deepest: int = 0
## The area of this game whose state is being read, or null for a body it has not.
var _now: Object = null
## Every ObjectRef, with the class or script it is declared to be: [link, name, script]. Its object may come after it.
var _links: Array[Array] = []
## What is being read, for a problem: the area or the body, and the member of a script within it (null: none). Put into
## words only for a problem: there are over a hundred thousand members.
var _member: String = "the head"
var _within: Script = null
var _name: StringName = &""
## Read a piece at a time (`step`): the bodies, the areas' names once the bodies are read, how many bodies and areas
## there are, and how many are read.
var _bodies: Dictionary[int, Snapshot.Body] = {}
var _services: PackedStringArray = PackedStringArray()
var _body_count: int = -1
var _area_count: int = -1
var _areas_read: int = 0
var _done: bool = false


## Reads `bytes` for the world whose areas are `into` (`Tick.state_areas()`): at once, or, with `at_once` false, as
## `step` is called.
func _init(bytes: PackedByteArray, into: Dictionary, at_once: bool = true) -> void:
	_into = into
	if _unpack(bytes):
		_head()
	if problem != "" or at_once:
		step(0)


## Reads on for about `budget_usec` (0: to the end), whole bodies and areas at a time. True when it is done: `snapshot`
## is there, or `problem` says why not.
func step(budget_usec: int) -> bool:
	var until: int = Time.get_ticks_usec() + budget_usec
	while not _done:
		if problem == "" and _next():
			if budget_usec > 0 and Time.get_ticks_usec() >= until:
				break
			continue
		if problem == "":
			_end()
		if problem == "":
			snapshot = _made
		_in = PackedByteArray()
		_done = true
	return _done


## How much of it is read (0 to 1).
func share() -> float:
	return 1.0 if _done or _in.is_empty() else float(_at) / float(_in.size())


## How much was read, to hold beside `StateForm`'s limits (tests/benchmark/snapshot_cost.gd).
func counts() -> String:
	return "%d objects, %d frozen, %d slots, %d texts, %d values deep" % [_of.size(), _frozen.size(), _slots, _texts.size(), _deepest]


func _unpack(bytes: PackedByteArray) -> bool:
	if bytes.size() <= StateForm.HEAD_BYTES or bytes.size() > StateForm.HEAD_BYTES + StateForm.MAX_PACKED_BYTES:
		return _wrong("%d bytes are no state" % bytes.size())
	if bytes.decode_u16(0) != StateForm.FORMAT:
		return _wrong("form %d, not %d" % [bytes.decode_u16(0), StateForm.FORMAT])
	var length: int = bytes.decode_u32(2)
	if length <= 0 or length > StateForm.MAX_BYTES:
		return _wrong("%d bytes unpacked" % length)
	if not _is_frame(bytes, length):
		return _wrong("not packed as said")
	_in = bytes.slice(StateForm.HEAD_BYTES).decompress(length, FileAccess.COMPRESSION_ZSTD)
	return true if _in.size() == length else _wrong("%d bytes unpacked, not %d" % [_in.size(), length])


## Whether what follows the head says it is one zstd frame of `length` bytes (RFC 8878, 3.1.1): the engine logs an error
## for one that is not.
static func _is_frame(bytes: PackedByteArray, length: int) -> bool:
	var at: int = StateForm.HEAD_BYTES
	if bytes.size() < at + 14 or bytes.decode_u32(at) != 0xFD2FB528:
		return false
	var how: int = bytes[at + 4]
	var single: bool = how & 0x20 != 0
	at += 5 + (0 if single else 1) + [0, 1, 2, 4][how & 3]
	match how >> 6:
		0:
			return single and bytes[at] == length
		1:
			return bytes.decode_u16(at) + 256 == length
		2:
			return bytes.decode_u32(at) == length
	return bytes.decode_u64(at) == length


## Says what is wrong (the first thing only) and stops the reading: every step after gives nothing.
func _wrong(what: String) -> bool:
	if problem == "":
		problem = "%s: %s" % [_member if _within == null else "%s.%s" % [_file_of(_within), _name], what]
		_at = _in.size()
	return false


# --- The stream --------------------------------------------------------------


## Whether `count` things of `size` bytes are left.
func _left(count: int, size: int = 1) -> bool:
	if problem != "":
		return false
	if count < 0 or count > (_in.size() - _at) / size:
		return _wrong("it ends too soon")
	return true


func _u8() -> int:
	if not _left(1):
		return 0
	_at += 1
	return _in[_at - 1]


func _u16() -> int:
	if not _left(2):
		return 0
	_at += 2
	return _in.decode_u16(_at - 2)


func _u32() -> int:
	if not _left(4):
		return 0
	_at += 4
	return _in.decode_u32(_at - 4)


func _bytes(count: int, size: int = 1) -> PackedByteArray:
	if not _left(count, size):
		return PackedByteArray()
	_at += count * size
	return _in.slice(_at - count * size, _at)


## A count of things that take a byte each at least, and a slot.
func _count() -> int:
	var count: int = _u32()
	return count if _left(count) and _take_slots(count) else 0


## Whether `count` more slots stay within the limit.
func _take_slots(count: int) -> bool:
	_slots += count
	return true if _slots <= StateForm.MAX_SLOTS else _wrong("more than %d slots" % StateForm.MAX_SLOTS)


func _text() -> String:
	var number: int = _u16()
	if number < _texts.size():
		return _texts[number]
	if number != _texts.size() or number >= StateForm.MAX_TEXTS:
		_wrong("text %d comes after %d" % [number, _texts.size()])
		return ""
	var size: int = _u16()
	if size > StateForm.MAX_TEXT_BYTES:
		_wrong("a text of %d bytes" % size)
	var letters: PackedByteArray = _bytes(size)
	if problem != "" or not _is_utf8(letters):
		_wrong("a text that is none")
		return ""
	_texts.append(letters.get_string_from_utf8())
	return _texts[number]


## Whether `letters` is text as UTF-8 has it: the engine logs an error for one that is not, and ends one at a zero.
static func _is_utf8(letters: PackedByteArray) -> bool:
	var at: int = 0
	while at < letters.size():
		var first: int = letters[at]
		var more: int = 0
		var code: int = first
		if first >= 0xF0 and first < 0xF5:
			more = 3
			code = first & 0x07
		elif first >= 0xE0 and first < 0xF0:
			more = 2
			code = first & 0x0F
		elif first >= 0xC2 and first < 0xE0:
			more = 1
			code = first & 0x1F
		elif first >= 0x80 or first == 0:
			return false
		if at + more >= letters.size():
			return false
		for i in more:
			if letters[at + 1 + i] & 0xC0 != 0x80:
				return false
			code = (code << 6) | (letters[at + 1 + i] & 0x3F)
		if (more == 2 and code < 0x800) or (more == 3 and code < 0x10000) or code > 0x10FFFF or (code >= 0xD800 and code < 0xE000):
			return false
		at += 1 + more
	return true


func _script() -> Script:
	var number: int = _u32()
	var script: Script = StateForm.script_at(number) if problem == "" else null
	if script == null:
		_wrong("script %d" % number)
	return script


func _way() -> NodePath:
	var path: String = _text()
	if problem == "" and not StateForm.is_way_down(path):
		_wrong("a way to a node that does not lead down")
	return NodePath(path) if problem == "" else NodePath()


func _node_name() -> StringName:
	var name: String = _text()
	if problem == "" and not StateForm.is_node_name(name):
		_wrong("a name no node has")
	return StringName(name)


# --- Bodies and areas --------------------------------------------------------


func _head() -> void:
	if not _left(8):
		return
	_at = 8
	if _in.decode_s64(0) != GameFiles.stamp():
		_wrong("written by a game with other files")
		return
	_body_count = _u16()
	if _body_count > StateForm.MAX_BODIES:
		_wrong("%d bodies" % _body_count)


## Reads the next body or area. False when there is none left.
func _next() -> bool:
	if _bodies.size() < _body_count:
		_member = "body %d" % _bodies.size()
		var body: Snapshot.Body = _body()
		if problem != "" or _bodies.has(body.id):
			_wrong("there twice")
			return true
		_bodies[body.id] = body
		_made.bodies.append(body)
		return true
	if _area_count < 0:
		_member = "the areas"
		_services = StateWriter.services_of(_into)
		_area_count = _u16()
		if _area_count != _services.size() + _bodies.size():
			_wrong("%d areas, not %d" % [_area_count, _services.size() + _bodies.size()])
		return true
	if _areas_read < _area_count:
		_areas_read += 1
		_area(_services, _bodies)
		return true
	return false


## Every area is read: nothing is left over, and every link points at an object of its type.
func _end() -> void:
	if _at != _in.size():
		_wrong("%d bytes too many" % (_in.size() - _at))
	for entry in _links:
		var number: int = (entry[0] as Snapshot.ObjectRef).number
		if number >= _of.size():
			_wrong("points at object %d of %d" % [number, _of.size()])
		elif not (_stands_on(_of[number], entry[2] as Script) if entry[2] != null else StateForm.is_a(_of[number], entry[1])):
			_wrong("points at object %d, which is not of its type" % number)


func _body() -> Snapshot.Body:
	var body := Snapshot.Body.new()
	body.id = _u16()
	body.area = StateWriter.BODY_AREA + str(body.id)
	var scene: int = _u32()
	body.of = _script()
	body.name = _node_name()
	body.parent = _way()
	if problem != "":
		return body
	if body.id >= Actors.ACTORS:
		_wrong("actor id %d" % body.id)
	if not StateWalk.enters(body.of) or not ClassDB.is_parent_class(body.of.get_instance_base_type(), &"Node2D"):
		_wrong("a body of a script that is no body's")
	if scene != StateForm.NO_SCENE:
		body.scene = GameFiles.path_of(GameFiles.CONTENT, scene)
		if StateForm.scene_script(scene) != body.of:
			_wrong("scene %d is not its script's" % scene)
	var added: int = _u16()
	_added += added
	if _added > StateForm.MAX_ADDED:
		_wrong("more than %d nodes added" % StateForm.MAX_ADDED)
	if _left(added):
		for i in added:
			var parent: NodePath = _way()
			var name: StringName = _node_name()
			var script: Script = _script()
			if problem != "" or not StateWalk.enters(script) or not StateForm.may_add(script):
				_wrong("a node added of a script that is none's")
				break
			body.added.append([parent, name, script])
	return body


func _area(services: PackedStringArray, bodies: Dictionary[int, Snapshot.Body]) -> void:
	var of_body: int = _u8()
	var number: int = _u16()
	var name: String = ""
	var script: Script = null
	if of_body == 1 and bodies.has(number):
		name = bodies[number].area
		script = bodies[number].of
	elif of_body == 0 and number < services.size():
		name = services[number]
		script = (_into[name] as Object).get_script() as Script if is_instance_valid(_into[name]) else null
	_member = name
	if script == null or _made.areas.has(name):
		_wrong("area %d is none, or there twice" % number)
		return
	_now = _into[name] as Object if is_instance_valid(_into.get(name)) else null
	_root_of = script
	_how = StateWalk.PLAIN
	var state: Variant = _value(0)
	if problem != "":
		return
	# A body met inside an area before it was written there (a totem, which Entities holds).
	var of: Script = null
	if state is Snapshot.Obj:
		of = (state as Snapshot.Obj).of
	elif state is Snapshot.Seen and of_body == 1:
		of = _of[(state as Snapshot.Seen).number]
	if of != script:
		_member = name
		_wrong("is not of its script")
		return
	if of_body == 1 and state is Snapshot.Obj and (state as Snapshot.Obj).values[StateWalk.plan(of)[0].find(&"id")] != number:
		_member = name
		_wrong("has another's id")
	_made.areas[name] = state


# --- Values ------------------------------------------------------------------


## A value as a snapshot keeps it, `depth` values deep.
func _value(depth: int) -> Variant:
	if depth > StateForm.MAX_DEPTH:
		_wrong("too deep")
		return null
	_deepest = maxi(_deepest, depth)
	var mark: int = _u8()
	if (mark == StateForm.LINK and _how != StateWalk.REF) or (_how == StateWalk.REF and mark in [StateForm.OBJECT, StateForm.IDLE, StateForm.SEEN]) \
			or (mark == StateForm.SPARES and _how != StateWalk.SPARE):
		_wrong("mark %d where the walker leaves none" % mark)
		return null
	match mark:
		StateForm.LIST, StateForm.EMPTY, StateForm.SPARSE, StateForm.SPARES:
			return _list(mark, depth)
		StateForm.TABLE:
			return _table(depth)
		StateForm.OBJECT:
			return _object(depth)
		StateForm.IDLE:
			var idle := Snapshot.Idle.new()
			idle.of = _script()
			idle.number = _next_object(idle.of)
			if problem == "" and not (StateForm.may_make(idle.of) and StateWalk.says_idle(idle.of)):
				_wrong("an idle object that is never idle")
			return idle
		StateForm.SEEN:
			var seen := Snapshot.Seen.new()
			seen.number = _u32()
			if problem == "" and seen.number >= _of.size():
				_wrong("object %d is not there yet" % seen.number)
			return seen
		StateForm.NODE:
			var ref := Snapshot.Ref.new()
			ref.id = _u16()
			ref.path = _way()
			if ref.id >= Actors.ACTORS:
				_wrong("actor id %d" % ref.id)
			return ref
		StateForm.LINK:
			var link := Snapshot.ObjectRef.new()
			link.number = _u32()
			_links.append([link, "", null])
			return link
		StateForm.CONTENT:
			return _content()
		StateForm.FROZEN, StateForm.KEPT, StateForm.SHARED:
			var keep := Snapshot.Keep.new()
			keep.object = _live_object(mark, depth)
			return keep
	return _plain(mark)


## The number of the object of `script` that comes now.
func _next_object(script: Script) -> int:
	if _of.size() + _frozen.size() >= StateForm.MAX_OBJECTS:
		_wrong("more than %d objects" % StateForm.MAX_OBJECTS)
	_of.append(script)
	return _of.size() - 1


func _object(depth: int) -> Snapshot.Obj:
	var record := Snapshot.Obj.new()
	record.of = _script()
	record.number = _next_object(record.of)
	var flags: int = _u8()
	record.is_node = flags & StateForm.IS_NODE != 0
	if problem != "":
		return record
	if depth == 0 and record.of != _root_of:
		_wrong("is not of its script")
		return record
	if flags > (StateForm.IS_NODE | StateForm.HAS_ADDED):
		_wrong("flags %d" % flags)
	if record.is_node:
		# An area is under nothing.
		var way: NodePath = _way()
		record.path = way if way != ^"." else NodePath()
		var place: PackedFloat32Array = _bytes(2, 4).to_float32_array()
		record.position = Vector2(place[0], place[1]) if place.size() == 2 else Vector2.ZERO
		if not (record.position.abs().x <= StateForm.FAR and record.position.abs().y <= StateForm.FAR):
			_wrong("a place that is none")
	if not (StateWalk.enters(record.of) and StateForm.may_add(record.of) if record.is_node else StateForm.may_be(record.of) and not StateWalk.is_frozen(record.of)):
		_wrong("an object of a script that is not state (%s)" % record.of.resource_path)
		return record
	var names: Array = StateWalk.plan(record.of)[0]
	var declared: Array = StateForm.declared(record.of)
	var hows: Array = StateWalk.plan(record.of)[1]
	var outer: Script = _within
	var outer_name: StringName = _name
	var outer_how: int = _how
	for i in names.size():
		_within = record.of
		_name = names[i]
		_how = hows[i]
		var value: Variant = _value(depth + 1)
		if problem != "":
			return record
		if not _fits(value, declared[i][0], declared[i][1], declared[i][2]):
			_wrong("holds something else than it is declared to")
			return record
		record.values.append(value)
	_within = outer
	_name = outer_name
	_how = outer_how
	if flags & StateForm.HAS_ADDED:
		var added: int = _u16()
		if depth > 0 or not _left(added):
			_wrong("nodes added to something that is no body")
			return record
		for i in added:
			var node: Variant = _value(depth + 1)
			if problem != "" or not node is Snapshot.Obj or not (node as Snapshot.Obj).is_node:
				_wrong("a node added that is none")
				return record
			record.added.append(node)
	if StateForm.looks_through(record.of):
		var state: Dictionary[StringName, Variant] = {}
		for i in names.size():
			state[names[i]] = record.values[i]
		var found: String = record.of.call(StateForm.STATE_PROBLEM, state, _now if depth == 0 else null)
		if found != "":
			_within = null
			_member = _file_of(record.of)
			_wrong(found)
	return record


static func _file_of(script: Script) -> String:
	return script.resource_path.get_file() if script.resource_path != "" else "an inner class"


## A list's or a table's type, as [builtin, engine class, script].
func _type() -> Array:
	var builtin: int = _u8()
	if builtin != TYPE_OBJECT:
		if builtin >= TYPE_MAX or builtin == TYPE_RID or builtin == TYPE_CALLABLE or builtin == TYPE_SIGNAL:
			_wrong("a list of type %d" % builtin)
		return [builtin, &"", null]
	var native: int = _u8()
	var scripted: int = _u8()
	var of: Script = _script() if scripted == 1 else null
	if native < 1 or native >= StateForm.NATIVES.size() or scripted > 1:
		_wrong("a list of engine class %d" % native)
		return [TYPE_NIL, &"", null]
	if of != null and not ClassDB.is_parent_class(of.get_instance_base_type(), StateForm.NATIVES[native]):
		_wrong("a list of a script that is no %s" % StateForm.NATIVES[native])
	return [builtin, StateForm.NATIVES[native], of]


func _list(mark: int, depth: int) -> Snapshot.List:
	var list := Snapshot.List.new()
	var type: Array = _type()
	list.builtin = type[0]
	list.class_named = type[1]
	list.of = type[2]
	var may_be_empty: bool = list.builtin == TYPE_NIL or list.builtin == TYPE_OBJECT
	match mark:
		StateForm.LIST:
			var count: int = _count()
			for i in count:
				list.items.append(_item(list, depth))
				if problem != "":
					return list
		StateForm.SPARES:
			var spares: int = _u32()
			if problem == "" and (list.of == null or not StateForm.may_make(list.of as Script)):
				_wrong("spares of a script nobody can make")
			_spares += spares
			if _spares > StateForm.MAX_SPARES:
				_wrong("%d spares" % spares)
			elif _take_slots(spares):
				list.spares = spares
		_:
			var size: int = _u32()
			if not _take_slots(size) or (size > 0 and not may_be_empty):
				_wrong("empty slots in a list that has none")
				return list
			var filled: int = _u32() if mark == StateForm.SPARSE else 0
			if not _left(filled, 5):
				return list
			list.items.resize(size)
			var before: int = -1
			for i in filled:
				var place: int = _u32()
				if place <= before or place >= size:
					_wrong("place %d of %d after %d" % [place, size, before])
					return list
				before = place
				list.items[place] = _item(list, depth)
				if problem != "":
					return list
	return list


## An item of `list`, as its type says.
func _item(list: Snapshot.List, depth: int) -> Variant:
	var item: Variant = _value(depth + 1)
	if problem == "" and not _fits_type(item, list.builtin, list.class_named, list.of as Script):
		_wrong("an item that is not of its list's type")
	return item


func _table(depth: int) -> Snapshot.Table:
	var table := Snapshot.Table.new()
	var key_type: Array = _type()
	var value_type: Array = _type()
	table.key_builtin = key_type[0]
	if key_type[0] > TYPE_NIL and key_type[0] < TYPE_OBJECT:
		table.keys = Array([], key_type[0], &"", null)
	table.value_builtin = value_type[0]
	table.value_class = value_type[1]
	table.value_of = value_type[2]
	if key_type[0] >= TYPE_OBJECT:
		_wrong("a table keyed by an object or a list")
	var count: int = _count()
	var keys: Dictionary = {}
	for i in count:
		var key: Variant = _key(table.key_builtin)
		if problem != "" or keys.has(key):
			_wrong("a key there twice")
			return table
		keys[key] = true
		table.keys.append(key)
		var value: Variant = _value(depth + 1)
		if problem == "" and not _fits_type(value, table.value_builtin, table.value_class, table.value_of as Script):
			_wrong("a value that is not of its table's type")
		if problem != "":
			return table
		table.values.append(value)
	return table


func _key(builtin: int) -> Variant:
	var key: Variant = _plain(_u8())
	if problem == "" and (typeof(key) >= TYPE_OBJECT or not (builtin == TYPE_NIL or typeof(key) == builtin)):
		_wrong("a key that is not of its table's type")
	return key


func _content() -> Resource:
	var file: int = _u32()
	var which: int = _u16()
	var content: Resource = StateForm.content_at(file, which) if problem == "" else null
	if content == null:
		_wrong("resource %d of file %d" % [which, file])
	return content


## A value that is no object, by its mark.
func _plain(mark: int) -> Variant:
	match mark:
		StateForm.NOTHING:
			return null
		StateForm.FALSE:
			return false
		StateForm.TRUE:
			return true
		StateForm.WHOLE:
			if _left(8):
				_at += 8
				return _in.decode_s64(_at - 8)
			return 0
		StateForm.REAL:
			var real: float = 0.0
			if _left(8):
				_at += 8
				real = _in.decode_double(_at - 8)
			if is_nan(real):
				_wrong("not a number")
			return real
		StateForm.TEXT:
			return _text()
		StateForm.NAME:
			return StringName(_text())
		StateForm.PARTS:
			return _parts()
		StateForm.PACKED:
			return _packed()
		StateForm.PLAINS:
			return _plains()
	_wrong("mark %d" % mark)
	return null


func _parts() -> Variant:
	var type: int = _u8()
	if not StateForm.FIXED.has(type):
		_wrong("a value of type %d" % type)
		return null
	var bytes: PackedByteArray = _bytes(StateForm.FIXED[type][0], 4)
	if problem != "":
		return null
	var f: PackedFloat32Array = bytes.to_float32_array()
	var i: PackedInt32Array = bytes.to_int32_array()
	if StateForm.FIXED[type][1]:
		for part in f:
			if is_nan(part):
				_wrong("not a number")
	match type:
		TYPE_VECTOR2:
			return Vector2(f[0], f[1])
		TYPE_VECTOR3:
			return Vector3(f[0], f[1], f[2])
		TYPE_VECTOR4:
			return Vector4(f[0], f[1], f[2], f[3])
		TYPE_RECT2:
			return Rect2(f[0], f[1], f[2], f[3])
		TYPE_COLOR:
			return Color(f[0], f[1], f[2], f[3])
		TYPE_VECTOR2I:
			return Vector2i(i[0], i[1])
	return Rect2i(i[0], i[1], i[2], i[3])


func _packed() -> Variant:
	var type: int = _u8()
	var count: int = _u32()
	if type == TYPE_PACKED_STRING_ARRAY:
		var texts := PackedStringArray()
		if _left(count, 2) and _take_slots(count):
			for i in count:
				texts.append(_text())
				if problem != "":
					break
		return texts
	if not StateForm.ITEM_BYTES.has(type):
		_wrong("a packed array of type %d" % type)
		return null
	var bytes: PackedByteArray = _bytes(count, StateForm.ITEM_BYTES[type])
	match type:
		TYPE_PACKED_INT32_ARRAY:
			return bytes.to_int32_array()
		TYPE_PACKED_INT64_ARRAY:
			return bytes.to_int64_array()
		TYPE_PACKED_FLOAT32_ARRAY:
			return bytes.to_float32_array()
		TYPE_PACKED_FLOAT64_ARRAY:
			return bytes.to_float64_array()
		TYPE_PACKED_VECTOR2_ARRAY:
			return bytes.to_vector2_array()
		TYPE_PACKED_VECTOR3_ARRAY:
			return bytes.to_vector3_array()
		TYPE_PACKED_COLOR_ARRAY:
			return bytes.to_color_array()
		TYPE_PACKED_VECTOR4_ARRAY:
			return bytes.to_vector4_array()
	return bytes


func _plains() -> Array:
	var builtin: int = _u8()
	if builtin == TYPE_NIL or builtin >= TYPE_MAX or (builtin >= TYPE_RID and builtin < TYPE_PACKED_BYTE_ARRAY):
		_wrong("a plain list of type %d" % builtin)
		return []
	var out: Array = Array([], builtin, &"", null)
	var count: int = _count()
	for i in count:
		var item: Variant = _plain(_u8())
		if problem != "" or typeof(item) != builtin:
			_wrong("an item that is not of its list's type")
			return out
		out.append(item)
	return out


# --- What a member may hold ----------------------------------------------------


## Whether `value` is what a member declared as `type` (with `name`, and `of_values` for a table's values) may hold.
func _fits(value: Variant, type: int, name: String, of_values: String) -> bool:
	match type:
		TYPE_NIL:
			return true
		TYPE_OBJECT:
			return _is_object(value, name)
		TYPE_ARRAY:
			if value is Snapshot.List:
				var list: Snapshot.List = value
				return StateForm.type_is(list.builtin, list.class_named, list.of as Script, name)
			return typeof(value) == TYPE_ARRAY and StateForm.type_is((value as Array).get_typed_builtin(), &"", null, name)
		TYPE_DICTIONARY:
			if not value is Snapshot.Table:
				return false
			var table: Snapshot.Table = value
			return StateForm.type_is(table.key_builtin, &"", null, name) and StateForm.type_is(table.value_builtin, table.value_class, table.value_of as Script, of_values)
	return typeof(value) == type


## Whether `value` is what a list or a table of a type may hold.
func _fits_type(value: Variant, builtin: int, native: StringName, of: Script) -> bool:
	match builtin:
		TYPE_NIL:
			return true
		TYPE_OBJECT:
			if value is Snapshot.ObjectRef:
				_links.append([value, String(native), of])
			if value == null or value is Snapshot.Ref or value is Snapshot.ObjectRef:
				return true
			return _is_object(value, String(native)) if of == null else _stands_on(_script_of(value), of)
		TYPE_ARRAY:
			return value is Snapshot.List or typeof(value) == TYPE_ARRAY
		TYPE_DICTIONARY:
			return value is Snapshot.Table
	return typeof(value) == builtin


## Whether `script` is `of`, or extends it.
static func _stands_on(script: Script, of: Script) -> bool:
	while script != null and script != of:
		script = script.get_base_script()
	return script == of


## Whether `value` is nothing, a reference, or an object a declaration calls `name`.
func _is_object(value: Variant, name: String) -> bool:
	if value is Snapshot.ObjectRef:
		_links.append([value, name, null])
	if value == null or value is Snapshot.Ref or value is Snapshot.ObjectRef:
		return true
	if typeof(value) != TYPE_OBJECT or value is Snapshot.List or value is Snapshot.Table:
		return false
	if value is Resource:
		return StateForm.content_is_a(value as Resource, name)
	return StateForm.is_a(_script_of(value), name)


## The script of the object `value` stands for, or null.
func _script_of(value: Variant) -> Script:
	if value is Snapshot.Obj:
		return (value as Snapshot.Obj).of
	if value is Snapshot.Idle:
		return (value as Snapshot.Idle).of
	if value is Snapshot.Seen:
		return _of[(value as Snapshot.Seen).number]
	if value is Snapshot.Keep:
		return (value as Snapshot.Keep).object.get_script() as Script
	return (value as Object).get_script() as Script if typeof(value) == TYPE_OBJECT and value != null else null


# --- Frozen objects ------------------------------------------------------------


## A frozen object by its mark: made and filled, one made before, or one of the copies its script keeps.
func _live_object(mark: int, depth: int) -> Object:
	if mark == StateForm.KEPT:
		var number: int = _u32()
		if problem == "" and number < _frozen.size() and _whole[number] == 1:
			return _frozen[number]
		_wrong("frozen object %d is not there yet" % number)
		return null
	var script: Script = _script()
	if problem != "" or not StateForm.may_make(script):
		_wrong("a frozen object of a script nobody can make")
		return null
	var copies: Array = StateForm.copies_of(script)
	if mark == StateForm.SHARED:
		var which: int = _u16()
		if which < copies.size() and (copies[which] as Object).get_script() == script:
			return copies[which]
		_wrong("copy %d" % which)
		return null
	if not copies.is_empty():
		_wrong("a new copy of what its script keeps a few of")
		return null
	if _of.size() + _frozen.size() >= StateForm.MAX_OBJECTS:
		_wrong("more than %d objects" % StateForm.MAX_OBJECTS)
		return null
	if _nested >= StateForm.MAX_FROZEN_DEPTH:
		_wrong("%d frozen objects one inside the other" % _nested)
		return null
	_nested += 1
	var at: int = _frozen.size()
	var object: Object = script.new()
	_frozen.append(object)
	_whole.append(0)
	var names: Array = StateWalk.plan(script)[0]
	var declared: Array = StateForm.declared(script)
	var state: Dictionary[StringName, Variant] = {}
	var outer: Script = _within
	var outer_name: StringName = _name
	for i in names.size():
		_within = script
		_name = names[i]
		var value: Variant = _live(depth + 1)
		if problem != "":
			return null
		if not _live_fits(value, declared[i]):
			_wrong("holds something else than it is declared to")
			return null
		object.set(names[i], value)
		state[names[i]] = value
	_within = outer
	_name = outer_name
	if StateForm.looks_through(script):
		var found: String = script.call(StateForm.STATE_PROBLEM, state, null)
		if found != "":
			_within = null
			_member = _file_of(script)
			_wrong(found)
	_nested -= 1
	_whole[at] = 1
	return object


## A value a frozen object holds.
func _live(depth: int) -> Variant:
	if depth > StateForm.MAX_FROZEN_VALUES:
		_wrong("too deep")
		return null
	_deepest = maxi(_deepest, depth)
	var mark: int = _u8()
	match mark:
		StateForm.CONTENT:
			return _content()
		StateForm.FROZEN, StateForm.KEPT, StateForm.SHARED:
			return _live_object(mark, depth)
		StateForm.LIST:
			var type: Array = _type()
			if problem != "":
				return null
			var items: Array = Array([], type[0], type[1], type[2]) if type[0] != TYPE_NIL else []
			var count: int = _count()
			for i in count:
				var item: Variant = _live(depth + 1)
				if problem != "" or not _live_is(item, type):
					_wrong("an item that is not of its list's type")
					return null
				items.append(item)
			return items
		StateForm.TABLE:
			var key_type: Array = _type()
			var value_type: Array = _type()
			if problem != "" or key_type[0] >= TYPE_OBJECT:
				_wrong("a table keyed by an object or a list")
				return null
			var table: Dictionary = Dictionary({}, key_type[0], &"", null, value_type[0], value_type[1], value_type[2])
			var size: int = _count()
			for i in size:
				var key: Variant = _key(key_type[0])
				var value: Variant = _live(depth + 1)
				if problem != "" or table.has(key) or not _live_is(value, value_type):
					_wrong("a value that is not of its table's type, or a key there twice")
					return null
				table[key] = value
			return table
	return _plain(mark)


func _live_is(value: Variant, type: Array) -> bool:
	if typeof(value) == TYPE_ARRAY or typeof(value) == TYPE_DICTIONARY:
		return type[0] == TYPE_NIL or type[0] == typeof(value)
	return _fits_type(value, type[0], type[1], type[2])


func _live_fits(value: Variant, declared: Array) -> bool:
	if typeof(value) == TYPE_ARRAY:
		var items: Array = value
		return declared[0] == TYPE_NIL or (declared[0] == TYPE_ARRAY and StateForm.type_is(items.get_typed_builtin(), items.get_typed_class_name(), items.get_typed_script() as Script, declared[1]))
	if typeof(value) == TYPE_DICTIONARY:
		var table: Dictionary = value
		return declared[0] == TYPE_NIL or (declared[0] == TYPE_DICTIONARY and StateForm.type_is(table.get_typed_key_builtin(), &"", null, declared[1]) \
				and StateForm.type_is(table.get_typed_value_builtin(), table.get_typed_value_class_name(), table.get_typed_value_script() as Script, declared[2]))
	return _fits(value, declared[0], declared[1], declared[2])
