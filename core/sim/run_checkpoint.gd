class_name RunCheckpoint
extends RefCounted
## A run as it was when the party entered a room (run saves RS1, docs/milestones/run-saves.md): named
## records of plain values, one a part of the game (`keep`, `give_back`; what each holds is its script's
## SAVED list, `RunKeep`), with no live object, script or path in it. A later build reads it: a record or
## a value it does not know is passed over, one the save lacks stays as a fresh run has it.
##
## **The bytes** (`encode`, `decode`) are JSON text: the format's version, the run's id, the build that
## wrote it and the records. Read strictly: at most MAX_BYTES, every type checked, a version past this
## build's refused, and nothing taken from a text with a problem. The file round them is `RunFile`'s
## (core/save), which knows a cut or damaged one.
##
## VERSION rises only when what an old name means changes; `decode` then brings an older one up to date.
## Every version's own save is kept in `tests/core/fixtures/run_saves/`, and read by every later build.

const VERSION: int = 1
## The most bytes the text takes (the largest map there is takes about 30 KB).
const MAX_BYTES: int = 1024 * 1024
const MAX_RECORDS: int = 64
## The most items of a list written at a time (`encode_next`).
const PIECE: int = 32

## Which run this is (an id made at its start), so its end is counted once.
var run: String = ""
## The build that wrote it, for a report.
var build: String = ""
## The first record that could not be kept, or not given back, and why (""): such a run is not to be saved,
## and one with a record that cannot be read is not continued (`try_on`).
var problem: String = ""
## True once its map turned out to be none of this build's (a room of it is gone, or its doorways moved): the
## run goes on in a new map of its seed, and what a room of the old one held stays behind. Set as it goes on,
## never saved.
var moved: bool = false
## The records by name.
var _records: Dictionary[String, Dictionary] = {}
## Those copied and not written yet (`take`): the members still to do, and those done.
var _taken: Dictionary[String, Dictionary] = {}
var _begun: Dictionary[String, Dictionary] = {}
## By record, the next item of the long list being written (`PIECE`).
var _items: Dictionary[String, int] = {}
## By record, the text of its members made so far (sorted).
var _lines: Dictionary[String, PackedStringArray] = {}
## The text of the records written, made ahead (`encode_next`).
var _texts: Dictionary[String, String] = {}


## Copy `object` as the record `name`, to be written later (`encode_next`, or `encode`): what a step does
## (a new room's entering), since the writing is ten times the work. What cannot be kept is `problem`'s.
func take(name: StringName, object: Object) -> void:
	if not RunKeep.is_id(String(name)) or (_records.size() + _taken.size() >= MAX_RECORDS and not has(name)):
		_said("%s: no name for a record, or one too many" % name)
		return
	var problems: Array[String] = []
	var taken: Dictionary = RunKeep.take(object, problems)
	if not problems.is_empty():
		_said("%s: %s" % [name, problems[0]])
		return
	_items.erase(String(name))
	_records.erase(String(name))
	_texts.erase(String(name))
	_lines.erase(String(name))
	_begun[String(name)] = {}
	_taken[String(name)] = taken


## Keep `object` as the record `name`: "" when done, else what of it cannot be kept, and nothing is.
func keep(name: StringName, object: Object) -> String:
	var before: String = problem
	problem = ""
	take(name, object)
	_write(String(name))
	var why: String = problem
	problem = before if before != "" else why
	return why


## A piece of `encode`'s work (one member of a record or PIECE items of a long list, written, or one member's
## text): true while more is left, so the drawn frames after a save's step do it a little at a time.
func encode_next() -> bool:
	if not _taken.is_empty():
		_write_member(_taken.keys()[0] as String)
		return true
	for name: String in _records:
		if not _texts.has(name):
			_text_member(name)
			return true
	return false


## One member more of the record `name`'s text, as `JSON.stringify` gives the whole; the text at the last.
func _text_member(name: String) -> void:
	var record: Dictionary = _records[name]
	var members: Array = record.keys()
	members.sort()
	var parts: PackedStringArray = _lines.get(name, PackedStringArray())
	if parts.size() < members.size():
		var member: String = members[parts.size()]
		parts.append("%s:%s" % [JSON.stringify(member), JSON.stringify(record[member])])
		_lines[name] = parts
	if parts.size() == members.size():
		_texts[name] = _plain("{%s}" % ",".join(parts))
		_lines.erase(name)


func _write(name: String) -> void:
	while _taken.has(name):
		_write_member(name)


func _write_member(name: String) -> void:
	var left: Dictionary = _taken[name]
	if not left.is_empty():
		var member: String = left.keys()[0]
		var value: Variant = left[member]
		var problems: Array[String] = []
		var count: int = value.size() if typeof(value) >= TYPE_ARRAY else 0
		if count <= PIECE or count > RunKeep.MAX_ITEMS:
			_begun[name].merge(RunKeep.as_json({member: value}, problems))
			left.erase(member)
		else:
			# A long list some items at a time.
			var at: int = _items.get(name, 0)
			var part: Dictionary = RunKeep.as_json({member: value.slice(at, at + PIECE)}, problems)
			if problems.is_empty():
				if at == 0:
					_begun[name][member] = []
				(_begun[name][member] as Array).append_array(part[member] as Array)
			_items[name] = at + PIECE
			if at + PIECE >= count or not problems.is_empty():
				_items.erase(name)
				left.erase(member)
		if not problems.is_empty():
			_said("%s: %s" % [name, problems[0]])
			_taken.erase(name)
			_begun.erase(name)
			return
	if left.is_empty():
		_records[name] = _begun[name]
		_taken.erase(name)
		_begun.erase(name)


func has(name: StringName) -> bool:
	return _records.has(String(name)) or _taken.has(String(name))


## Put `object` as the record `name` says: "" when done, or when there is no such record (the object
## stays as a fresh run has it); else what is wrong, and nothing is changed.
func give_back(name: StringName, object: Object) -> String:
	_write(String(name))
	if not _records.has(String(name)):
		return ""
	var record: Variant = _records[String(name)]
	return _said(RunKeep.read(RunKeep.moving(record, object) if moved else record, object, String(name)))


## Whether `give_back` would take the record `name` into `object` (else `problem` says why): nothing is
## changed. Asked of every record before a saved run's start touches anything (`run_checkpoint_tried`).
func try_on(name: StringName, object: Object) -> void:
	_write(String(name))
	if _records.has(String(name)):
		_said(RunKeep.read(_records[String(name)], object, String(name), true))


func _said(what: String) -> String:
	if problem == "":
		problem = what
	return what


## The bytes. What was taken and not written is written first, so `problem` is whole only after this.
func encode() -> PackedByteArray:
	while encode_next():
		pass
	var names: Array = _records.keys()
	names.sort()
	var parts := PackedStringArray()
	for name: String in names:
		parts.append("%s:%s" % [JSON.stringify(name), _texts[name]])
	return ('{"build":%s,"records":{%s},"run":%s,"version":%d}' % [_plain(JSON.stringify(build)), ",".join(parts), JSON.stringify(run), VERSION]).to_ascii_buffer()


## `text` as plain text only: any other letter by its number, as JSON writes one.
static func _plain(text: String) -> String:
	if text.to_utf8_buffer().size() == text.length() and not text.contains("\u007f"):
		return text
	var out := PackedStringArray()
	var from: int = 0
	for at in text.length():
		var code: int = text.unicode_at(at)
		if code < 127:
			continue
		out.append(text.substr(from, at - from))
		if code > 0xffff:
			out.append("\\u%04x\\u%04x" % [0xd800 + ((code - 0x10000) >> 10), 0xdc00 + ((code - 0x10000) & 0x3ff)])
		else:
			out.append("\\u%04x" % code)
		from = at + 1
	out.append(text.substr(from))
	return "".join(out)


## Whether `bytes` are a saved run of a later version than this build knows.
static func is_newer(bytes: PackedByteArray) -> bool:
	var json := JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	var version: Variant = RunKeep.int_in((json.data as Dictionary).get("version"))
	return version != null and (version as int) > VERSION


## Take `bytes` (`encode`'s) in place of what this holds: "" when they are whole and valid, else why
## not, and nothing is changed.
func decode(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return "a saved run of %d bytes" % bytes.size()
	# Asked first: the engine reports bytes that are no text as an error of its own.
	for byte in bytes:
		if byte < 32 or byte > 126:
			return "a saved run that is not plain text"
	var text: String = bytes.get_string_from_ascii()
	# (A letter of number 0, not a backslash and `u0000`: the pairs of backslashes are left out first.)
	if text.replace("\\\\", "").contains("\\u0000"):
		return "a saved run that is not plain text"
	var json := JSON.new()
	if json.parse(text) != OK:
		return "a saved run that cannot be read (%s)" % json.get_error_message()
	if typeof(json.data) != TYPE_DICTIONARY:
		return "a saved run that is no record"
	var table: Dictionary = json.data
	var version: Variant = RunKeep.int_in(table.get("version"))
	if version == null or (version as int) < 1:
		return "a saved run with no version"
	if (version as int) > VERSION:
		return "a saved run of a later version (%d)" % version
	var named: Variant = table.get("run")
	if typeof(named) != TYPE_STRING or not RunKeep.is_id(named as String):
		return "a saved run with no id"
	var written_by: Variant = table.get("build", "")
	if typeof(written_by) != TYPE_STRING or (written_by as String).length() > RunKeep.MAX_TEXT:
		return "a saved run whose build is no text"
	var found: Variant = table.get("records")
	if typeof(found) != TYPE_DICTIONARY or (found as Dictionary).size() > MAX_RECORDS:
		return "a saved run with no records"
	var read: Dictionary[String, Dictionary] = {}
	for name: String in found as Dictionary:
		if not RunKeep.is_id(name) or typeof(found[name]) != TYPE_DICTIONARY:
			return "a saved run with a record that is none"
		read[name] = found[name]
	run = named
	build = written_by
	_records = read
	_taken.clear()
	_begun.clear()
	_items.clear()
	_texts.clear()
	_lines.clear()
	return ""
