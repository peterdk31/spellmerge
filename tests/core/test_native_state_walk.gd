extends "res://tests/support/suite.gd"
## The state hash's walk in C++ (`BodyKernel.state_members`, native/src/state_walk.cpp) against its GDScript
## (`StateWalk._members_of` with `reference`): the same leaves, bit for bit, in the same order, and the same
## problems. On a made-up object that holds one of everything a walk tells apart, then on every area of
## the determinism tests' scenes (tests/core/sim_scenes.gd) as they are played.
## Skipped (with a note) where the module is not built; SPELLMERGE_NATIVE=required fails it then.

const NativeScript := preload("res://core/native/native.gd")
const SimScenes := preload("res://tests/core/sim_scenes.gd")

## A FROZEN object's hash is kept once worked out: forgotten before each walk here, or the second would
## take the first's.
const KEPT_HASHES: StringName = &"_frozen_hashes"

## The scenes played, and how long; the areas are compared every so many ticks.
const SCENES: Array[StringName] = [&"fight", &"possessed", &"storm", &"fading", &"uses"]
const TICKS: int = 240
const EVERY: int = 12


class Leaf:
	extends RefCounted
	var number: float = 1.5


## Says when it is idle, as a carrier's homing row does.
class Row:
	extends RefCounted
	var reach: float = 0.0
	var next: Row = null

	func idle() -> bool:
		return reach == 0.0


class Built:
	extends RefCounted
	const FROZEN: bool = true
	var power: float = 2.0


class Body:
	extends Node2D
	var id: int = 4


class Everything:
	extends RefCounted
	const REFS: Array[StringName] = [&"target", &"targets", &"none", &"struck", &"by_id", &"times", &"no_times"]
	const SPARES: Array[StringName] = [&"spare"]
	var whole: int = -3
	var minus_zero: float = -0.0
	var nan: float = NAN
	var text: String = "text"
	var key: StringName = &"key"
	var way: NodePath = ^"a/b"
	var at: Vector2 = Vector2(0.1, -0.0)
	var bytes: PackedByteArray = PackedByteArray([1, 2])
	var floats: PackedFloat32Array = PackedFloat32Array([0.1, NAN])
	var points: PackedVector2Array = PackedVector2Array([Vector2.ONE])
	var words: PackedStringArray = PackedStringArray(["a", "b"])
	var any: Variant = null
	var any_array: Variant = PackedInt32Array([7])
	var ints: Array[int] = [1, 2]
	var names: Array[StringName] = [&"b", &"a"]
	var loose: Array = [1, null, "x", [2, [3.5]], {&"z": 1, &"a": [null]}, PackedInt64Array([5])]
	var nulls: Array = [null, null]
	var nothing: Array = []
	var tables: Array[Dictionary] = [{2: "b", 1: "a"}, {}]
	var lists: Array[Array] = [[1], []]
	var table: Dictionary = {&"zeta": 1, &"alpha": 2, 3: 4, 1.5: 5, "beta": 6}
	var typed: Dictionary[StringName, int] = {&"zeta": 1, &"alpha": 2}
	var by_number: Dictionary[int, Leaf] = {}
	var one: Leaf = Leaf.new()
	var same: Leaf = one
	var missing: Leaf = null
	var freed: Object = null
	var freed_too: Array = []
	var by_place: Dictionary = {Vector2i(2, 1): 1, Vector2i(1, 2): [2]}
	var leaves: Array[Leaf] = [null, one, Leaf.new()]
	var rows: Array[Row] = []
	var no_rows: Array[Row] = [null, null]
	var row: Row = Row.new()
	var built: Built = Built.new()
	var builts: Array[Built] = [built, Built.new()]
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	var spare: Array[Leaf] = [Leaf.new(), Leaf.new()]
	var target: Node = null
	var targets: Array[Node] = []
	var none: Array[Node] = [null, null]
	var struck: Array[Array] = [[], []]
	var by_id: Dictionary = {}
	var times: Array[int] = [4, 5]
	var no_times: Array[int] = []
	# What may not be state: the walk names each, by the same text.
	var call_me: Callable = Callable()
	var handle: RID = RID()
	var keyed_by_object: Dictionary = {}
	var engine: RefCounted = RefCounted.new()

	func _init() -> void:
		by_number = {9: one, 2: Leaf.new()}
		dice.seed = 5
		for i in 6:
			rows.append(null if i == 2 else Row.new())
		rows[1].reach = 2.0
		rows[1].next = Row.new()
		rows[4].reach = 3.0
		rows[4].next = rows[1]
		keyed_by_object = {built: 1}


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## [the leaves, the problems] of `object` walked as the hash walks it.
func _walked(name: String, object: Object, reference: bool) -> Array:
	(StateWalk as Script).get(KEPT_HASHES).clear()
	var walk := StateWalk.new()
	walk.with_paths = false
	walk.reference = reference
	var leaves: Array = []
	if object is SimHash.ActorPart and (object as SimHash.ActorPart).id >= 0:
		var part: SimHash.ActorPart = object
		walk.values_of(name, part.value, part.area, leaves)
	elif object is SimHash.ActorPart:
		walk.values(name, (object as SimHash.ActorPart).area, leaves, true)
	else:
		walk.values(name, object, leaves)
	return [leaves, walk.problems]


## Whether both walks of `object` agree; the first leaf that does not is named.
func _agree(name: String, object: Object, what: String) -> int:
	var native: Array = _walked(name, object, false)
	var script: Array = _walked(name, object, true)
	var a: Array = native[0]
	var b: Array = script[0]
	if var_to_bytes(a) != var_to_bytes(b):
		var at: int = 0
		while at < mini(a.size(), b.size()) and var_to_bytes(a[at]) == var_to_bytes(b[at]):
			at += 1
		check(false, "%s: %s: leaf %d of %d natively, %d by GDScript: %s, %s" % [what, name, at, a.size(), b.size(),
				str(a.slice(maxi(0, at - 3), at + 3)), str(b.slice(maxi(0, at - 3), at + 3))])
	check_equal(native[1], script[1], "%s: %s: the same problems" % [what, name])
	return b.size()


func test_one_of_everything_walks_the_same() -> void:
	if not _native_loaded():
		return
	var body := own(Body.new()) as Body
	var gone := Body.new()
	var all := Everything.new()
	all.target = body
	all.targets = [body, null, gone]
	all.struck[1].append(body)
	all.by_id = {3: body, &"b": gone, &"a": null}
	all.freed = gone
	all.freed_too = [1, gone, null]
	gone.free()
	var leaves: int = _agree("all", all, "one of everything")
	check(leaves > 150, "it was walked (%d leaves)" % leaves)
	check(not (_walked("all", all, true)[1] as PackedStringArray).is_empty(), "with problems to name")
	# Again, now that every script is known to the kernel: the first walk hands more back.
	_agree("all", all, "the second walk")


func test_a_changed_value_changes_the_native_walk() -> void:
	if not _native_loaded():
		return
	var all := Everything.new()
	var before: PackedByteArray = var_to_bytes(_walked("all", all, false)[0])
	all.rows[4].next = Row.new()
	check(var_to_bytes(_walked("all", all, false)[0]) != before, "who a row points at counts")
	before = var_to_bytes(_walked("all", all, false)[0])
	all.minus_zero = 0.0
	check(var_to_bytes(_walked("all", all, false)[0]) != before, "-0.0 is not 0.0")


func test_the_scenes_walk_the_same_as_they_are_played() -> void:
	if not _native_loaded():
		return
	for name in SCENES:
		var scene := SimScenes.new(root, name)
		var leaves: int = 0
		for tick in TICKS:
			scene.step()
			if tick % EVERY != 0:
				continue
			var areas: Dictionary = SimHash.split_by_actor(scene.areas())
			for area: Variant in areas:
				leaves += _agree(String(area), areas[area] as Object, "%s, tick %d" % [name, tick])
		check(leaves > 10000, "%s: its state was walked (%d leaves)" % [name, leaves])
		scene.free_all()
