extends RefCounted
## Whether two snapshots of the same moment are the same, record by record and bit for bit: the native copy
## (`BodyKernel.state_copy`) against the GDScript one. The tests that play every card, enemy and room take
## their snapshots here, so each is copied by both ways.
##
##     const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
##     var snapshot := SnapshotSame.take(areas, root)


## Each frozen object met in the comparison under way to the one it stands for, both ways.
static var _paired: Dictionary[Object, Object] = {}


## The state of `areas`, as `Snapshot.take` gives it; an error where the GDScript copy says otherwise
## (the unit runner, ci/build/unit_tests.sh, fails a test that logs one; tests/support/run.gd alone does not).
static func take(areas: Dictionary, world: Node = null) -> Snapshot:
	var script: Snapshot = by_script(areas, world)
	var snapshot := Snapshot.take(areas, world)
	var parted: String = apart(snapshot, script)
	if parted != "":
		push_error("the native copy and the GDScript one part at %s" % parted)
	return over_the_wire(snapshot, areas)


## `snapshot` as another machine reads it: written as bytes and read again (`StateWriter`, `StateReader`), an error
## where that is not the same; `snapshot` itself where it cannot be taken at all.
static func over_the_wire(snapshot: Snapshot, areas: Dictionary) -> Snapshot:
	if not snapshot.problems.is_empty():
		return snapshot
	var writer := StateWriter.new(snapshot, StateWriter.services_of(areas))
	writer.step()
	if writer.problem != "":
		push_error("the state cannot be written: %s" % writer.problem)
		return snapshot
	var reader := StateReader.new(writer.bytes, areas)
	if reader.problem != "":
		push_error("the state written cannot be read: %s" % reader.problem)
		return snapshot
	var parted: String = apart(snapshot, reader.snapshot)
	if parted != "":
		push_error("the state read is not the one written, at %s" % parted)
	return reader.snapshot


## The state of `areas` copied in GDScript.
static func by_script(areas: Dictionary, world: Node = null) -> Snapshot:
	Snapshot.by_gdscript = true
	var snapshot := Snapshot.take(areas, world)
	Snapshot.by_gdscript = false
	return snapshot


## Where `a` and `b` first part, or "".
static func apart(a: Snapshot, b: Snapshot) -> String:
	_paired.clear()
	if a.problems != b.problems:
		return "the problems: %s, %s" % [a.problems, b.problems]
	if a.areas.keys() != b.areas.keys():
		return "the areas: %s, %s" % [a.areas.keys(), b.areas.keys()]
	if a.bodies.size() != b.bodies.size():
		return "the bodies: %d, %d" % [a.bodies.size(), b.bodies.size()]
	for i in a.bodies.size():
		var parted: String = _members(a.bodies[i].area, a.bodies[i], b.bodies[i])
		if parted != "":
			return parted
	for name: String in a.areas:
		var parted: String = _value(name, a.areas[name], b.areas[name])
		if parted != "":
			return parted
	return ""


static func _value(path: String, a: Variant, b: Variant) -> String:
	# An empty object slot and nothing at all are both null to a restore.
	if a == null and b == null:
		return ""
	if typeof(a) != typeof(b):
		return "%s: %s, %s" % [path, type_string(typeof(a)), type_string(typeof(b))]
	match typeof(a):
		TYPE_OBJECT:
			return _object(path, a, b)
		TYPE_ARRAY:
			var one: Array = a
			var other: Array = b
			if one.size() != other.size() or not one.is_same_typed(other):
				return "%s: %d items, %d, or of another type" % [path, one.size(), other.size()]
			for i in one.size():
				var parted: String = _value("%s[%d]" % [path, i], one[i], other[i])
				if parted != "":
					return parted
			return ""
	return "" if var_to_bytes(a) == var_to_bytes(b) else "%s: %s, %s" % [path, a, b]


static func _object(path: String, a: Object, b: Object) -> String:
	if a == b:
		return ""
	if a == null or b == null or a.get_script() != b.get_script():
		return "%s: %s, %s" % [path, a, b]
	if a is Snapshot.Keep:
		return _frozen(path, (a as Snapshot.Keep).object, (b as Snapshot.Keep).object)
	return _members(path, a, b) if _is_record(a) else "%s: %s, %s" % [path, a, b]


## A frozen object read from the wire is another one, with the same in it.
static func _frozen(path: String, a: Object, b: Object) -> String:
	if a == b:
		return ""
	if a == null or b == null or a.get_script() != b.get_script() or a.get_script() == null:
		return "%s: %s, %s" % [path, a, b]
	# One object stays one, and two stay two.
	if _paired.has(a) or _paired.has(b):
		return "" if _paired.get(a) == b and _paired.get(b) == a else "%s: another object than where it was met before" % path
	_paired[a] = b
	_paired[b] = a
	for name: StringName in StateWalk.plan(a.get_script() as Script)[0]:
		var parted: String = _live("%s.%s" % [path, name], a.get(name), b.get(name))
		if parted != "":
			return parted
	return ""


static func _live(path: String, a: Variant, b: Variant) -> String:
	if a == null and b == null:
		return ""
	if typeof(a) != typeof(b):
		return "%s: %s, %s" % [path, type_string(typeof(a)), type_string(typeof(b))]
	match typeof(a):
		TYPE_OBJECT:
			return _frozen(path, a, b)
		TYPE_ARRAY:
			var one: Array = a
			var other: Array = b
			if one.size() != other.size() or not one.is_same_typed(other):
				return "%s: %d items, %d, or of another type" % [path, one.size(), other.size()]
			for i in one.size():
				var parted: String = _live("%s[%d]" % [path, i], one[i], other[i])
				if parted != "":
					return parted
			return ""
		TYPE_DICTIONARY:
			var one: Dictionary = a
			var other: Dictionary = b
			if one.keys() != other.keys() or not one.is_same_typed(other):
				return "%s: other keys, or of another type" % path
			for key: Variant in one:
				var parted: String = _live("%s[%s]" % [path, key], one[key], other[key])
				if parted != "":
					return parted
			return ""
	return "" if var_to_bytes(a) == var_to_bytes(b) else "%s: %s, %s" % [path, a, b]


static func _is_record(object: Object) -> bool:
	return (object is Snapshot.Obj or object is Snapshot.List or object is Snapshot.Table or object is Snapshot.Idle or object is Snapshot.Seen
			or object is Snapshot.Keep or object is Snapshot.Ref or object is Snapshot.ObjectRef)


static func _members(path: String, a: Object, b: Object) -> String:
	for info: Dictionary in (a.get_script() as Script).get_script_property_list():
		# A reference's instance is the taker's note of whom it means, until it has the number.
		if int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not (a is Snapshot.ObjectRef and info["name"] == "instance"):
			var parted: String = _value("%s.%s" % [path, info["name"]], a.get(info["name"]), b.get(info["name"]))
			if parted != "":
				return parted
	return ""
