extends "res://tests/support/suite.gd"
## The state's wire form (core/sim/README.md, "The state on the wire"): what `StateWriter` writes, `StateReader` reads
## the same, and what anybody else could send is refused before a thing of the game is touched. Every card, enemy and
## room goes through it where it is played (tests/support/snapshot_same.gd). A refusal logs nothing: the unit runner
## fails a test that logs an error.

const SimScenes := preload("res://tests/core/sim_scenes.gd")
const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

const SCENES: Array[StringName] = [&"fight", &"possessed", &"storm", &"fading", &"uses"]
const TICKS: int = 120
## How many times a byte, a number or a stretch is changed at random.
const TRIES: int = 80

var _scene: SimScenes = null
var _areas: Dictionary = {}
## What the writer wrote, and the same unpacked.
var _bytes: PackedByteArray = PackedByteArray()
var _raw: PackedByteArray = PackedByteArray()


func _played(name: StringName, ticks: int = TICKS) -> void:
	_scene = SimScenes.new(root, name)
	for _tick in ticks:
		_scene.step()
		# A moment with a shot in the air, for the tests that change its row.
		if name == &"storm" and int(_scene.areas()[_shots_area(_scene.areas())].get(&"_high")) > 0:
			break
	_areas = _scene.areas()


func _written() -> void:
	_bytes = StateWriter.written(Snapshot.take(_areas, root), _areas)
	_raw = _bytes.slice(StateForm.HEAD_BYTES).decompress(_bytes.decode_u32(2), FileAccess.COMPRESSION_ZSTD)


## `raw` packed as the writer packs.
func _packed(raw: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(StateForm.HEAD_BYTES)
	out.encode_u16(0, StateForm.FORMAT)
	out.encode_u32(2, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


func _refused(bytes: PackedByteArray, what: String, why: String = "") -> void:
	var reader := StateReader.new(bytes, _areas)
	check(reader.problem != "" and reader.snapshot == null, "%s: refused" % what)
	check(why == "" or reader.problem.contains(why), "%s: because of \"%s\", not \"%s\"" % [what, why, reader.problem])


## The state with one member of one area changed as nobody's game would have it, written and read.
func _with(area: String, member: StringName, change: Callable, why: String) -> void:
	var snapshot := Snapshot.take(_areas, root)
	var record: Snapshot.Obj = snapshot.areas[area]
	var at: int = StateWalk.plan(record.of)[0].find(member)
	check(at >= 0, "%s has a %s" % [area, member])
	record.values[at] = change.call(record.values[at])
	_refused(StateWriter.written(snapshot, _areas), "%s changed" % member, why)


static func _shots_area(areas: Dictionary) -> String:
	for name: String in areas:
		if (areas[name] as Object).get_script() == Manager:
			return name
	return ""


func test_the_scenes_are_read_as_they_were_written() -> void:
	for name in SCENES:
		_played(name)
		var snapshot := Snapshot.take(_areas, root)
		var read: Snapshot = SnapshotSame.over_the_wire(snapshot, _areas)
		check(read != snapshot, "%s went over the wire" % name)
		_scene.free_all()


func test_no_path_is_written() -> void:
	_played(&"fight")
	_written()
	for word: String in ["res://", "user://", ".gd", ".tres", ".tscn"]:
		check(not _raw.get_string_from_ascii().contains(word) and _find(_raw, word.to_utf8_buffer()) < 0, "no \"%s\" in it" % word)
	_scene.free_all()


static func _find(within: PackedByteArray, what: PackedByteArray) -> int:
	var at: int = within.find(what[0])
	while at >= 0:
		if within.slice(at, at + what.size()) == what:
			return at
		at = within.find(what[0], at + 1)
	return -1


func test_written_in_steps_it_is_the_same() -> void:
	_played(&"fight")
	_written()
	var writer := StateWriter.new(Snapshot.take(_areas, root), StateWriter.services_of(_areas))
	var steps: int = 1
	while not writer.step(1):
		steps += 1
	check(steps > _areas.size(), "an area at a time (%d steps)" % steps)
	check(writer.bytes == _bytes, "the same bytes")
	_scene.free_all()


func test_what_is_cut_or_no_state_is_refused() -> void:
	_played(&"fight")
	_written()
	_refused(PackedByteArray(), "nothing")
	_refused(_bytes.slice(0, StateForm.HEAD_BYTES), "a head alone")
	_refused(_bytes.slice(0, _bytes.size() - 1), "a byte short")
	@warning_ignore("integer_division")
	_refused(_bytes.slice(0, _bytes.size() / 2), "half")
	var other: PackedByteArray = _bytes.duplicate()
	other.encode_u16(0, StateForm.FORMAT + 1)
	_refused(other, "another form", "form")
	other = _bytes.duplicate()
	other.encode_u32(2, 0xFFFFFFFF)
	_refused(other, "four gigabytes unpacked", "unpacked")
	other = _bytes.duplicate()
	other.encode_u32(2, StateForm.MAX_BYTES)
	_refused(other, "a length that is not the frame's", "not packed")
	other = _raw.duplicate()
	other.encode_s64(0, GameFiles.stamp() + 1)
	_refused(_packed(other), "another game's files", "other files")
	_refused(_packed(_raw + PackedByteArray([0])), "a byte more", "too many")
	for part: int in [9, 40, 400, 4000, _raw.size() - 1]:
		_refused(_packed(_raw.slice(0, part)), "cut after %d bytes" % part)
	_scene.free_all()


## Whatever is changed, the reader ends by itself, logs nothing, and either refuses or reads a state in which every
## number a table is read by is sound.
func test_changed_at_random_it_is_refused_or_sound() -> void:
	for name: StringName in [&"storm", &"fight"]:
		_changed_at_random(name)


func _changed_at_random(name: StringName) -> void:
	_played(name)
	_written()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# The first part holds the bodies and the small areas; most of the rest is empty rows.
	var filled := PackedInt32Array()
	for at in _raw.size():
		if _raw[at] != 0:
			filled.append(at)
	var refused: int = 0
	for i in TRIES:
		var raw: PackedByteArray = _raw.duplicate()
		var at: int = filled[rng.randi() % filled.size()]
		match i % 3:
			0:
				raw[at] = rng.randi() % 256
			1:
				raw.encode_u32(mini(at, raw.size() - 4), [0xFFFFFFFF, 0x7FFFFFFF, 0x80000000, rng.randi()][rng.randi() % 4])
			2:
				for n in mini(24, raw.size() - at):
					raw[at + n] = rng.randi() % 256
		var reader := StateReader.new(_packed(raw), _areas)
		refused += 1 if reader.problem != "" else 0
		check((reader.snapshot == null) == (reader.problem != ""), "try %d: a state or a reason, never both" % i)
	check(refused > TRIES / 10, "%s: many are refused (%d of %d)" % [name, refused, TRIES])
	_scene.free_all()


func test_bytes_at_random_are_refused() -> void:
	_played(&"fight", 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for size: int in [1, 6, 7, 20, 300, 5000]:
		var noise := PackedByteArray()
		for _i in size:
			noise.append(rng.randi() % 256)
		_refused(noise, "%d bytes of noise" % size)
		var stamp := PackedByteArray()
		stamp.resize(8)
		stamp.encode_s64(0, GameFiles.stamp())
		_refused(_packed(stamp + noise), "%d bytes of noise after the stamp" % size)
	_scene.free_all()


## A count is held to the bytes left before a slot is made for it, and what no byte stands for to the limits.
func test_huge_counts_take_no_memory() -> void:
	_played(&"storm")
	var shots: String = _shots_area(_areas)
	var huge := func(value: Variant) -> Variant:
		var list := Snapshot.List.new()
		list.items.resize(StateForm.MAX_SLOTS + 1)
		return list if value != null else list
	_with(shots, &"_stuck_to", huge, "slots")
	var spares := func(_value: Variant) -> Variant:
		var list := Snapshot.List.new()
		list.builtin = TYPE_OBJECT
		list.class_named = &"RefCounted"
		list.of = CompiledSpell
		list.spares = 0x7FFFFFFF
		return list
	_with(shots, &"_stuck_to", spares, "spares")
	# Too deep: lists in lists.
	var deep := func(_value: Variant) -> Variant:
		var inner := Snapshot.List.new()
		for _i in StateForm.MAX_DEPTH + 2:
			var outer := Snapshot.List.new()
			outer.items.append(inner)
			inner = outer
		return inner
	_with(shots, &"_stuck_to", deep, "deep")
	var before: int = OS.get_static_memory_usage()
	_written()
	var at: int = _raw.size() - 4
	var asked: int = 0
	while at > _raw.size() - 4000:
		var raw: PackedByteArray = _raw.duplicate()
		raw.encode_u32(at, 0xFFFFFFF0)
		var reader := StateReader.new(_packed(raw), _areas)
		asked = maxi(asked, OS.get_static_memory_usage() - before)
		reader = null
		at -= 97
	check(asked < 6 * StateForm.MAX_BYTES, "no more memory than a state takes (%d MB)" % (asked >> 20))
	_scene.free_all()


func test_another_type_than_declared_is_refused() -> void:
	_played(&"storm")
	var shots: String = _shots_area(_areas)
	_with(shots, &"_high", func(_v: Variant) -> Variant: return 1.5, "declared")
	_with(shots, &"_pos", func(_v: Variant) -> Variant: return PackedFloat32Array([1.0]), "declared")
	_with(shots, &"_bounds", func(_v: Variant) -> Variant: return "wide", "declared")
	_with(shots, &"_solids", func(_v: Variant) -> Variant: return 3, "declared")
	_with(shots, &"sim_time", func(_v: Variant) -> Variant: return NAN, "number")
	_scene.free_all()


## The numbers the native code reads its tables by (`ProjectileStateCheck`).
func test_numbers_out_of_their_tables_are_refused() -> void:
	_played(&"storm")
	var shots: String = _shots_area(_areas)
	var manager: Manager = _areas[shots]
	var cap: int = manager.get(&"_cap")
	check(int(manager.get(&"_high")) > 0, "shots are in the air")
	var set_first := func(to: Variant) -> Callable:
		return func(row: Variant) -> Variant:
			row[0] = to
			return row
	var to := func(value: Variant) -> Callable:
		return func(_v: Variant) -> Variant: return value
	_with(shots, &"_cap", to.call(cap + 1), "_cap")
	_with(shots, &"_high", to.call(cap + 1), "_high")
	_with(shots, &"_high", to.call(-1), "_high")
	_with(shots, &"_resume", to.call(-1), "_resume")
	_with(shots, &"_mark_stamp", to.call(-1), "_mark_stamp")
	_with(shots, &"_grid_w", to.call(1), "grid")
	_with(shots, &"_bounds", to.call(Rect2(0, 0, INF, 10)), "bounds")
	_with(shots, &"_bounds", to.call(Rect2(0, 0, 1.0e6, 1.0e6)), "grid")
	_with(shots, &"_threat_w", to.call(65), "threat")
	_with(shots, &"_actor", set_first.call(Manager.ACTORS), "actor")
	_with(shots, &"_group", set_first.call(-1), "group")
	_with(shots, &"_member_count", set_first.call(cap + 1), "behaviour")
	_with(shots, &"_radius", set_first.call(-1.0), "_radius")
	_with(shots, &"_radius", set_first.call(NAN), "_radius")
	_with(shots, &"_pos", set_first.call(Vector2(NAN, 0)), "_pos")
	_with(shots, &"_vel", set_first.call(Vector2(INF, 0)), "_vel")
	_with(shots, &"_prev", set_first.call(Vector2(1.0e12, 0)), "_prev")
	_with(shots, &"_mem_head", set_first.call(1 << 20), "_mem_next")
	_with(shots, &"_mem_free", to.call(-2), "_mem_next")
	# A list that bites its own tail.
	_with(shots, &"_mem_next", func(next: PackedInt32Array) -> Variant:
		next[manager.get(&"_mem_free")] = manager.get(&"_mem_free")
		return next, "_mem_next")
	_with(shots, &"_pos", func(row: PackedVector2Array) -> Variant: return row.slice(1), "rows")
	_with(shots, &"_mem_seen", func(row: PackedInt32Array) -> Variant: return row.slice(1), "as long as")
	_with(shots, &"_target_radius", func(row: PackedFloat32Array) -> Variant: return row + PackedFloat32Array([1.0]), "as long as")
	_scene.free_all()


func test_a_body_is_its_own() -> void:
	_played(&"fight")
	var body: String = ""
	for name: String in _areas:
		body = name if name.begins_with(StateWriter.BODY_AREA) else body
	_with(body, &"velocity", func(_v: Variant) -> Variant: return Vector2(1.0e9, 0), "velocity")
	_with(body, &"id", func(_v: Variant) -> Variant: return 1000, "id")
	# An object of a script that is none of the member's, and content of another kind.
	_with(body, &"prop", func(_v: Variant) -> Variant: return load("res://content/wizard/base/wizard.tscn"), "declared")
	_with(body, &"prop", func(_v: Variant) -> Variant:
		var keep := Snapshot.Keep.new()
		keep.object = CompiledGroup.new()
		return keep, "declared")
	var snapshot := Snapshot.take(_areas, root)
	snapshot.bodies[0].scene = "res://content/props/base/prop.tscn" if snapshot.bodies[0].scene != "res://content/props/base/prop.tscn" else "res://content/wizard/base/wizard.tscn"
	snapshot.bodies[0].of = CompiledGroup
	_refused(StateWriter.written(snapshot, _areas), "a body of a script that is no body's", "body")
	_scene.free_all()


func test_nodes_and_areas_are_this_games() -> void:
	_played(&"possessed")
	for path: String in ["/root", "..", "Arena/../..", "Arena//A", "A:position", ""]:
		check(not StateForm.is_way_down(path), "\"%s\" is no way down" % path)
	for path: String in [".", "Arena", "Arena/@Node2D@12", "World/Arena/EmberImp 2"]:
		check(StateForm.is_way_down(path), "\"%s\" is" % path)
	_written()
	var fewer: Dictionary = _areas.duplicate()
	fewer.erase(_shots_area(_areas))
	var reader := StateReader.new(_bytes, fewer)
	check(reader.snapshot == null, "a world with another area does not take it")
	_scene.free_all()


func test_files_by_number() -> void:
	check(GameFiles.path_of(GameFiles.SCRIPTS, -1) == "" and GameFiles.load_at(GameFiles.CONTENT, 1 << 30) == null, "a number outside names nothing")
	check(StateForm.script_at(-1) == null and StateForm.script_at(0xFFFFFFFF) == null and StateForm.content_at(0, 9999) == null, "nor a script or a resource")
	for number in range(0, GameFiles.count(GameFiles.SCRIPTS), 37):
		var script: Script = StateForm.script_at(number * StateForm.INNER)
		check_equal(StateForm.script_number(script), number * StateForm.INNER, "%s there and back" % script.resource_path)
	var solid: Script = Manager.Solid
	check(StateForm.script_at(StateForm.script_number(solid)) == solid, "an inner class too")
	check_equal(StateForm.script_number(load("res://net/net_message.gd") as Script), -1, "no script but the simulation's")
	check_equal(StateForm.script_number(load("res://gameplay/feel/feel.gd") as Script) if ResourceLoader.exists("res://gameplay/feel/feel.gd") else -1, -1, "nor one that only draws")
