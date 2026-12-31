class_name StateWriter
extends RefCounted
## Writes a snapshot as bytes for another machine (core/sim/README.md, "The state on the wire"): `StateForm`'s marks,
## packed, with no path and no script or resource by name. `StateReader` reads them.
##
##     var writer := StateWriter.new(snapshot, StateWriter.services_of(Tick.state_areas()))
##     while not writer.step(2000):  # as many areas as fit in 2 ms; the game goes on between two calls
##         await frame
##     if writer.problem == "":
##         send(writer.bytes)
##
## The snapshot is apart from the game, so the game may play on while it is written, but for its frozen objects, which
## never change.

## A body's area is "actor 7" (`Tick.state_areas`).
const BODY_AREA: String = "actor "


## The bytes being packed: apart from the writer, which may be let go meanwhile (`_left`).
class Packing:
	extends RefCounted
	var raw: PackedByteArray
	var packed: PackedByteArray = PackedByteArray()
	var task: int = -1

	func _init(of: PackedByteArray) -> void:
		raw = of

	func pack() -> void:
		packed = raw.compress(FileAccess.COMPRESSION_ZSTD)


## The packed bytes, once `step` says it is done.
var bytes: PackedByteArray = PackedByteArray()
## Why the snapshot cannot be written ("": it can).
var problem: String = ""
## How long the bytes were before they were packed.
var length: int = 0

var _snapshot: Snapshot
var _services: Dictionary[String, int] = {}
var _out := StreamPeerBuffer.new()
var _names: Array[String] = []
var _at: int = -1
var _done: bool = false
## The packing under way, on another thread, or null.
var _packing: Packing = null
## Packings whose writer was let go before they were done (the machine they were for is gone): kept until they are,
## since a thread still works on them.
static var _left: Array[Packing] = []
## Text to its number.
var _texts: Dictionary[String, int] = {}
## How many objects were written: the next one's number.
var _objects: int = 0
## Instance ids of the frozen objects being written, one inside the other.
var _open: Dictionary[int, bool] = {}
## Slots of lists and tables written so far.
var _slots: int = 0
## Instance id of a frozen object to its number.
var _frozen: Dictionary[int, int] = {}
## Script to its number, asked once.
var _numbers: Dictionary[Script, int] = {}
## What is being written, for a problem: the area, and the member of a script within it (null: none).
var _member: String = ""
var _within: Script = null
var _name: StringName = &""
## False only in the tests, which send a reader what no game would: more than it takes, out of order, not a number.
var strict: bool = true


func _init(snapshot: Snapshot, services: PackedStringArray) -> void:
	_snapshot = snapshot
	for i in services.size():
		_services[services[i]] = i
	_names.assign(snapshot.areas.keys())
	_out.big_endian = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _packing != null and _packing.task >= 0:
		_left.append(_packing)


## The packings left that are done are let go.
static func _clear_left() -> void:
	for at in range(_left.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_left[at].task):
			WorkerThreadPool.wait_for_task_completion(_left[at].task)
			_left.remove_at(at)


## The areas that are no bodies, in the order both machines number them.
static func services_of(areas: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for name: Variant in areas:
		if not String(name).begins_with(BODY_AREA):
			names.append(String(name))
	names.sort()
	return names


## `snapshot` as bytes at once, or nothing where it cannot be written (`push_warning` says why).
static func written(snapshot: Snapshot, areas: Dictionary) -> PackedByteArray:
	var writer := StateWriter.new(snapshot, services_of(areas))
	writer.step(0)
	if writer.problem != "":
		push_warning("StateWriter: %s" % writer.problem)
	return writer.bytes


## Writes on for about `budget_usec` (0: to the end), whole areas at a time. True when it is done, or cannot be.
func step(budget_usec: int = 0) -> bool:
	var until: int = Time.get_ticks_usec() + budget_usec
	while not _done:
		if _at < 0:
			_start()
		elif _at < _names.size():
			_area(_names[_at])
		else:
			_finish(budget_usec)
			if not _done and problem == "":
				break
		_at += 1
		if problem != "":
			_done = true
		if budget_usec > 0 and Time.get_ticks_usec() >= until:
			break
	return _done


func _start() -> void:
	if not _snapshot.problems.is_empty():
		_wrong("the snapshot was not taken whole: %s" % _snapshot.problems[0])
		return
	_out.put_64(GameFiles.stamp())
	_out.put_u16(_snapshot.bodies.size())
	for body in _snapshot.bodies:
		_body(body)
	_out.put_u16(_names.size())


## Packs what was written; false in `_done` while that goes on beside the game.
func _finish(budget_usec: int) -> void:
	if _packing == null:
		_clear_left()
		_packing = Packing.new(_out.data_array)
		length = _packing.raw.size()
		if budget_usec > 0:
			# 40 ms and more: beside the game.
			_packing.task = WorkerThreadPool.add_task(_packing.pack)
		else:
			_packing.pack()
	if _packing.task >= 0:
		if budget_usec > 0 and not WorkerThreadPool.is_task_completed(_packing.task):
			return
		WorkerThreadPool.wait_for_task_completion(_packing.task)
	var packed: PackedByteArray = _packing.packed
	_packing = null
	if length > StateForm.MAX_BYTES or packed.size() > StateForm.MAX_PACKED_BYTES:
		_wrong("%d bytes (%d packed) are more than a reader takes; raise StateForm's limits" % [length, packed.size()])
		return
	bytes.resize(StateForm.HEAD_BYTES)
	bytes.encode_u16(0, StateForm.FORMAT)
	bytes.encode_u32(2, length)
	bytes.append_array(packed)
	_done = true


func _body(body: Snapshot.Body) -> void:
	_member = body.area
	_within = null
	if body.area != BODY_AREA + str(body.id):
		_wrong("a body's area is not named by its id")
	_out.put_u16(body.id)
	var scene: int = GameFiles.number_of(GameFiles.CONTENT, body.scene) if body.scene != "" else -1
	if body.scene != "" and scene < 0:
		_wrong("a scene that is no file of the game (%s)" % body.scene)
	_out.put_32(scene)
	_script(body.of)
	_node_name(String(body.name))
	_way(String(body.parent))
	_out.put_u16(body.added.size())
	for added: Array in body.added:
		_way(String(added[0]))
		_node_name(String(added[1]))
		_script(added[2] as Script)


func _area(name: String) -> void:
	_member = name
	_within = null
	var service: int = _services.get(name, -1)
	if service < 0 and not name.begins_with(BODY_AREA):
		_wrong("an area that is no service and no body")
	_out.put_8(1 if service < 0 else 0)
	_out.put_u16(service if service >= 0 else name.trim_prefix(BODY_AREA).to_int())
	_value(_snapshot.areas[name], 0)


## Something a reader would refuse. True when the writing ends for it.
func _over(why: String) -> bool:
	if strict:
		_wrong(why)
	return strict


func _wrong(why: String) -> void:
	if problem == "":
		problem = "%s: %s" % [_member if _within == null else "%s.%s" % [_within.resource_path, _name], why]


func _script(script: Script) -> void:
	if not _numbers.has(script):
		_numbers[script] = StateForm.script_number(script)
	var number: int = _numbers[script]
	if number < 0:
		_wrong("an object of a script that is no simulation script (%s); keep it in GameFiles.SCRIPT_FOLDERS" % (script.resource_path if script != null else "none"))
	_out.put_32(number)


## A text's number, and the text itself the first time.
func _text(text: String) -> void:
	if _texts.has(text):
		_out.put_u16(_texts[text])
		return
	var letters: PackedByteArray = text.to_utf8_buffer()
	if letters.size() > StateForm.MAX_TEXT_BYTES or _texts.size() >= StateForm.MAX_TEXTS or letters.get_string_from_utf8() != text:
		_wrong("a text of %d bytes, text %d, is more than a reader takes" % [letters.size(), _texts.size()])
		return
	_out.put_u16(_texts.size())
	_texts[text] = _texts.size()
	_out.put_u16(letters.size())
	_out.put_data(letters)


func _node_name(name: String) -> void:
	if not StateForm.is_node_name(name):
		_wrong("a node's name is not plain (%s)" % name)
	_text(name)


func _way(path: String) -> void:
	if not StateForm.is_way_down(path):
		_wrong("a node's path does not lead down by plain names (%s)" % path)
	_text(path)


## A value as a snapshot keeps it, `depth` values deep.
func _value(value: Variant, depth: int) -> void:
	if depth > StateForm.MAX_DEPTH:
		if _over("%d values deep, more than a reader takes" % depth):
			return
	if typeof(value) != TYPE_OBJECT:
		_plain(value)
	elif value == null:
		_out.put_8(StateForm.NOTHING)
	elif value is Snapshot.Obj:
		_object(value as Snapshot.Obj, depth)
	elif value is Snapshot.List:
		_list(value as Snapshot.List, depth)
	elif value is Snapshot.Idle:
		_count_object((value as Snapshot.Idle).number)
		_out.put_8(StateForm.IDLE)
		_script((value as Snapshot.Idle).of)
	elif value is Snapshot.Seen:
		_out.put_8(StateForm.SEEN)
		_out.put_u32((value as Snapshot.Seen).number)
	elif value is Snapshot.Table:
		var table: Snapshot.Table = value
		_out.put_8(StateForm.TABLE)
		_type(table.key_builtin, table.key_class, table.key_of)
		_type(table.value_builtin, table.value_class, table.value_of)
		_count(table.keys.size())
		for i in table.keys.size():
			_plain(table.keys[i])
			_value(table.values[i], depth + 1)
	elif value is Snapshot.Ref:
		_out.put_8(StateForm.NODE)
		_out.put_u16((value as Snapshot.Ref).id)
		_way(String((value as Snapshot.Ref).path) if not (value as Snapshot.Ref).path.is_empty() else ".")
	elif value is Snapshot.ObjectRef:
		_out.put_8(StateForm.LINK)
		_out.put_u32((value as Snapshot.ObjectRef).number)
	elif value is Snapshot.Keep:
		_live_object((value as Snapshot.Keep).object, depth)
	else:
		_live_object(value as Object, depth)


## The length of a list or a table, held to what a reader takes.
func _count(slots: int) -> void:
	_slots += slots
	if _slots > StateForm.MAX_SLOTS:
		_over("more than %d slots" % StateForm.MAX_SLOTS)
	_out.put_u32(slots)


## An object's number is how many came before it, which the reader counts too.
func _count_object(number: int) -> void:
	if number != _objects:
		_over("object %d comes as number %d" % [number, _objects])
	_objects += 1
	_hold_objects()


func _hold_objects() -> void:
	if _objects + _frozen.size() > StateForm.MAX_OBJECTS:
		_over("more than %d objects" % StateForm.MAX_OBJECTS)


func _object(record: Snapshot.Obj, depth: int) -> void:
	_count_object(record.number)
	_out.put_8(StateForm.OBJECT)
	_script(record.of)
	_out.put_8((StateForm.IS_NODE if record.is_node else 0) | (StateForm.HAS_ADDED if not record.added.is_empty() else 0))
	if record.is_node:
		_way(String(record.path) if not record.path.is_empty() else ".")
		_out.put_float(record.position.x)
		_out.put_float(record.position.y)
	var names: Array = StateWalk.plan(record.of)[0]
	for i in record.values.size():
		_within = record.of
		_name = names[i]
		_value(record.values[i], depth + 1)
	if not record.added.is_empty():
		_out.put_u16(record.added.size())
		for added: Variant in record.added:
			_value(added, depth + 1)


## An array's or a table's type.
func _type(builtin: int, native: StringName, of: Variant) -> void:
	_out.put_8(builtin)
	if builtin != TYPE_OBJECT:
		return
	var place: int = StateForm.NATIVES.find(native)
	if place < 0:
		_wrong("a type of the engine class %s; list it in StateForm.NATIVES" % native)
	_out.put_8(place)
	_out.put_8(1 if of != null else 0)
	if of != null:
		_script(of as Script)


func _list(list: Snapshot.List, depth: int) -> void:
	var items: Array = list.items
	if list.spares >= 0:
		_out.put_8(StateForm.SPARES)
		_type(list.builtin, list.class_named, list.of)
		_count(list.spares)
		return
	var untyped: bool = list.builtin == TYPE_NIL or list.builtin == TYPE_OBJECT
	var empty: int = items.count(null) if untyped else 0
	var mark: int = StateForm.LIST
	if empty == items.size():
		mark = StateForm.EMPTY
	elif empty * 2 > items.size():
		mark = StateForm.SPARSE
	_out.put_8(mark)
	_type(list.builtin, list.class_named, list.of)
	_count(items.size())
	if mark == StateForm.LIST:
		for item: Variant in items:
			_value(item, depth + 1)
	elif mark == StateForm.SPARSE:
		_out.put_u32(items.size() - empty)
		for i in items.size():
			if items[i] != null:
				_out.put_u32(i)
				_value(items[i], depth + 1)


## A value that is no object.
func _plain(value: Variant) -> void:
	var type: int = typeof(value)
	match type:
		TYPE_NIL:
			_out.put_8(StateForm.NOTHING)
		TYPE_BOOL:
			_out.put_8(StateForm.TRUE if value else StateForm.FALSE)
		TYPE_INT:
			_out.put_8(StateForm.WHOLE)
			_out.put_64(value)
		TYPE_FLOAT:
			if is_nan(value):
				_over("not a number")
			_out.put_8(StateForm.REAL)
			_out.put_double(value)
		TYPE_STRING:
			_out.put_8(StateForm.TEXT)
			_text(value as String)
		TYPE_STRING_NAME:
			_out.put_8(StateForm.NAME)
			_text(String(value as StringName))
		TYPE_ARRAY:
			_plains(value as Array)
		_:
			if StateForm.FIXED.has(type):
				_out.put_8(StateForm.PARTS)
				_out.put_8(type)
				_parts(value, type)
			elif type >= TYPE_PACKED_BYTE_ARRAY and (StateForm.ITEM_BYTES.has(type) or type == TYPE_PACKED_STRING_ARRAY):
				_packed(value, type)
			else:
				_wrong("a %s has no form on the wire" % type_string(type))


func _parts(value: Variant, type: int) -> void:
	var parts: PackedFloat32Array = PackedFloat32Array()
	match type:
		TYPE_VECTOR2:
			parts = [value.x, value.y]
		TYPE_VECTOR3:
			parts = [value.x, value.y, value.z]
		TYPE_VECTOR4:
			parts = [value.x, value.y, value.z, value.w]
		TYPE_RECT2:
			parts = [value.position.x, value.position.y, value.size.x, value.size.y]
		TYPE_COLOR:
			parts = [value.r, value.g, value.b, value.a]
		TYPE_VECTOR2I:
			_out.put_data(PackedInt32Array([value.x, value.y]).to_byte_array())
		TYPE_RECT2I:
			_out.put_data(PackedInt32Array([value.position.x, value.position.y, value.size.x, value.size.y]).to_byte_array())
	for part in parts:
		if is_nan(part):
			_over("not a number")
	_out.put_data(parts.to_byte_array())


func _packed(value: Variant, type: int) -> void:
	_out.put_8(StateForm.PACKED)
	_out.put_8(type)
	_out.put_u32(value.size())
	if type == TYPE_PACKED_STRING_ARRAY:
		for text: String in value:
			_text(text)
	elif not value.is_empty():
		_out.put_data(value if type == TYPE_PACKED_BYTE_ARRAY else value.to_byte_array())


## A typed array of plain values.
func _plains(items: Array) -> void:
	if not items.is_typed() or items.get_typed_builtin() == TYPE_OBJECT:
		_wrong("an array the snapshot did not keep as a list")
		return
	_out.put_8(StateForm.PLAINS)
	_out.put_8(items.get_typed_builtin())
	_count(items.size())
	for item: Variant in items:
		_plain(item)


## An object the snapshot keeps as itself: content by its file's number, a frozen one member by member.
func _live_object(object: Object, depth: int) -> void:
	var script: Script = object.get_script() as Script
	if object is Resource and (script == null or (object as Resource).resource_path != ""):
		var number: PackedInt32Array = StateForm.content_number(object as Resource)
		if number.is_empty():
			_wrong("a resource that is in no file of the game (%s)" % (object as Resource).resource_path)
			return
		_out.put_8(StateForm.CONTENT)
		_out.put_u32(number[0])
		_out.put_u16(number[1])
		return
	var id: int = object.get_instance_id()
	if _open.has(id) or _open.size() >= StateForm.MAX_FROZEN_DEPTH:
		if _over("a frozen object inside itself, or %d one inside the other" % _open.size()):
			return
	if _frozen.has(id):
		_out.put_8(StateForm.KEPT)
		_out.put_u32(_frozen[id])
		return
	if script == null or not StateForm.may_make(script):
		_wrong("a frozen object nobody can make again (%s)" % object)
		return
	var copies: Array = StateForm.copies_of(script)
	if not copies.is_empty():
		if not copies.has(object):
			_wrong("a copy its script does not keep (%s)" % script.resource_path)
		_out.put_8(StateForm.SHARED)
		_script(script)
		_out.put_u16(maxi(copies.find(object), 0))
		return
	_frozen[id] = _frozen.size()
	_hold_objects()
	_out.put_8(StateForm.FROZEN)
	_script(script)
	_open[id] = true
	for name: StringName in StateWalk.plan(script)[0]:
		_live(object.get(name), depth + 1)
	_open.erase(id)


## A value a frozen object holds.
func _live(value: Variant, depth: int) -> void:
	if depth > StateForm.MAX_FROZEN_VALUES:
		if _over("%d values deep in a frozen object, more than a reader takes" % depth):
			return
	match typeof(value):
		TYPE_OBJECT:
			if value == null:
				_out.put_8(StateForm.NOTHING)
			else:
				_live_object(value as Object, depth)
		TYPE_ARRAY:
			var items: Array = value
			if items.is_typed() and items.get_typed_builtin() < TYPE_RID:
				_plains(items)
				return
			_out.put_8(StateForm.LIST)
			_type(items.get_typed_builtin(), items.get_typed_class_name(), items.get_typed_script())
			_count(items.size())
			for item: Variant in items:
				_live(item, depth + 1)
		TYPE_DICTIONARY:
			var table: Dictionary = value
			_out.put_8(StateForm.TABLE)
			_type(table.get_typed_key_builtin(), table.get_typed_key_class_name(), table.get_typed_key_script())
			_type(table.get_typed_value_builtin(), table.get_typed_value_class_name(), table.get_typed_value_script())
			_count(table.size())
			for key: Variant in table:
				_plain(key)
				_live(table[key], depth + 1)
		_:
			_plain(value)
