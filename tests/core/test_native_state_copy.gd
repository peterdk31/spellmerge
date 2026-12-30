extends "res://tests/support/suite.gd"
## A snapshot's copy in C++ (`BodyKernel.state_copy`, native/src/state_copy.cpp) against its GDScript
## (`Snapshot.Taker` with `Snapshot.by_gdscript`): the same records with the same numbers, bit for bit. On the same
## made-up object that holds one of everything as the hash's walk is tried on (test_native_state_walk.gd), then on
## the determinism tests' scenes as they are played. Every card, enemy and room is compared where it is played
## (tests/support/snapshot_same.gd: test_content_determinism.gd, test_snapshot_game.gd).
## Skipped (with a note) where the module is not built; SPELLMERGE_NATIVE=required fails it then.

const NativeScript := preload("res://core/native/native.gd")
const SimScenes := preload("res://tests/core/sim_scenes.gd")
const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
const Walked := preload("res://tests/core/test_native_state_walk.gd")

const SCENES: Array[StringName] = [&"fight", &"possessed", &"storm", &"fading", &"uses"]
const TICKS: int = 240
const EVERY: int = 24


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## A taker that counts the values it copies itself: few where the native copy is at work.
class Counting:
	extends Snapshot.Taker
	var met: int = 0

	func _value(path: String, value: Variant, holder: Object) -> Variant:
		met += 1
		return super(path, value, holder)

	func _object(path: String, value: Variant, holder: Object, is_root: bool = false) -> Variant:
		met += 1
		return super(path, value, holder, is_root)


## What the last copy's taker met itself.
var _met: int = 0


## One copy of `areas`. The one of everything holds what can't be saved too, for which `Snapshot.take` copies once
## more in GDScript to name it: here the first copy is what is compared.
func _copied(areas: Dictionary, reference: bool) -> Snapshot:
	Snapshot.by_gdscript = reference
	var snapshot := Snapshot.new()
	var taker := Counting.new(snapshot, areas, root)
	taker.take_all()
	_met = taker.met
	Snapshot.by_gdscript = false
	return snapshot


func _agree(areas: Dictionary, what: String) -> Snapshot:
	var script: Snapshot = _copied(areas, true)
	var met: int = _met
	var native: Snapshot = _copied(areas, false)
	check(_met < met / 2, "%s: copied natively (%d values by GDScript, %d without the module)" % [what, _met, met])
	check_equal(native.problems.size(), script.problems.size(), "%s: as many problems" % what)
	# A problem's path is not kept in a first copy.
	native.problems.clear()
	script.problems.clear()
	check_equal(SnapshotSame.apart(native, script), "", what)
	return native


func test_one_of_everything_is_copied_the_same() -> void:
	if not _native_loaded():
		return
	var body := own(Walked.Body.new()) as Walked.Body
	var gone := Walked.Body.new()
	var all := Walked.Everything.new()
	all.target = body
	all.targets = [body, null, gone]
	all.struck[1].append(body)
	all.by_id = {3: body, &"b": gone, &"a": null}
	all.freed = gone
	all.freed_too = [1, gone, null]
	gone.free()
	_agree({"all": all}, "one of everything")
	# Again, now that every script is known to the kernel: the first copy hands more back.
	_agree({"all": all}, "the second copy")
	# An object under two areas is one object, by one number.
	_agree({"all": all, "row": all.rows[1], "again": all}, "met again")


func test_the_copy_is_apart_from_what_is_copied() -> void:
	if not _native_loaded():
		return
	var all: Walked.Everything = Walked.Everything.new()
	var before: Snapshot = _agree({"all": all}, "as it is")
	var kept: Snapshot = _copied({"all": all}, true)
	kept.problems.clear()
	all.bytes[0] = 9
	all.floats[0] = 7.0
	all.points[0] = Vector2.ZERO
	all.words[0] = "z"
	all.ints[0] = 8
	(all.loose[3] as Array)[0] = 5
	all.table[3] = 0
	all.rows[4].reach = 1.0
	all.tables[0][2] = "c"
	check_equal(SnapshotSame.apart(before, kept), "", "the game played on, the copy as it was")
	var now: Snapshot = _copied({"all": all}, false)
	now.problems.clear()
	check(SnapshotSame.apart(now, kept).begins_with("all.values"), "and a copy made now is another")


func test_what_cannot_be_saved_is_named_by_its_path() -> void:
	var all: Walked.Everything = Walked.Everything.new()
	var named: PackedStringArray = Snapshot.take({"all": all}, root).problems
	check(not named.is_empty(), "a callable and a handle can't be saved")
	check_equal(named, SnapshotSame.by_script({"all": all}, root).problems, "the same by both ways")
	check("\n".join(named).contains("all.call_me holds a Callable"), "by its path: %s" % [named])


func test_the_scenes_are_copied_the_same_as_they_are_played() -> void:
	if not _native_loaded():
		return
	for name in SCENES:
		var scene := SimScenes.new(root, name)
		var native: Snapshot = null
		var script: Snapshot = null
		for tick in TICKS:
			scene.step()
			if tick % EVERY != 0:
				continue
			if native != null:
				# The kernels write into the game's packed arrays in place: a copy that shared one would have changed.
				check_equal(SnapshotSame.apart(native, script), "", "%s, tick %d: the last copy as it was" % [name, tick])
			native = _agree(scene.areas(), "%s, tick %d" % [name, tick])
			script = _copied(scene.areas(), true)
			script.problems.clear()
		scene.free_all()
