class_name SnapshotAhead
extends RefCounted
## The records of what rests in the world, made in the ticks before a snapshot, so the tick it is taken in copies only
## what moves and what changed since (docs/milestones/online-runs.md, step 2b):
##
##     var ahead := SnapshotAhead.new()
##     # each tick, until it says it is through:
##     ahead.prepare(Tick.state_areas(), get_tree().root, budget_usec)
##     # between two ticks:
##     var snapshot := Snapshot.take(Tick.state_areas(), get_tree().root, ahead)
##
## The snapshot is the very one a take without it makes (tests/core/test_snapshot_ahead.gd). A body's record is made
## ahead only while the body sums itself up at rest (`rest_leaf`, core/sim/state_walk.gd) and its state is its own: no
## other actor named, no object shared with another area. It is used only while the body still says the same of itself;
## else that body is copied as ever. One serves one snapshot, which owns the records after.

## A body's record, made ahead.
class Ready:
	var node: Node = null
	## What the body said of itself (`rest_leaf`) as bytes (0.0 and -0.0 are two), and how many children it had.
	var leaf: PackedByteArray = PackedByteArray()
	var children: int = 0
	var body: Snapshot.Body = null
	var record: Snapshot.Obj = null
	## Its records with a number and the instance id of what each is of, both in the order of the numbers; an idle one
	## is null in `objects` and in `idles` (few).
	var objects: Array[Snapshot.Obj] = []
	var idles: Array[Snapshot.Idle] = []
	var ids: PackedInt64Array = PackedInt64Array()
	## Where it meets one of its own objects again, and which of them.
	var again: Array[Snapshot.Seen] = []
	var again_of: PackedInt32Array = PackedInt32Array()

## Area to its record.
var _ready: Dictionary[String, Ready] = {}
## Areas looked at in this round.
var _seen: Dictionary[String, bool] = {}


## Goes on making records for about `budget_usec` (0: all). True when every area was looked at: a next call goes round
## again, for what changed since.
func prepare(areas: Dictionary, world: Node, budget_usec: int = 0) -> bool:
	var until: int = Time.get_ticks_usec() + budget_usec
	var taker: Snapshot.Taker = null
	var looked: bool = false
	for name: String in areas:
		if _seen.has(name):
			continue
		# One at least each time, one that is ready already too: asking it whether it still is costs time as well.
		if budget_usec > 0 and looked and Time.get_ticks_usec() >= until:
			return false
		looked = true
		_seen[name] = true
		var node: Node = areas[name] as Node if is_instance_valid(areas[name]) else null
		if node == null or not node.has_method(&"rest_leaf") or _holds(name, node):
			continue
		_ready.erase(name)
		var leaf: Variant = node.call(&"rest_leaf")
		if leaf == null:
			continue
		if taker == null:
			taker = Snapshot.Taker.new(Snapshot.new(), areas, world)
		var made: Ready = _made(taker, name, node, leaf)
		if made != null:
			_ready[name] = made
	_seen.clear()
	return true


## The record of the body `node` (the area `name`), its objects numbered from `numbers`' next on and added to it, or
## null for one to be copied now. Hands it out once.
func take(name: String, node: Node, numbers: Dictionary[int, int]) -> Ready:
	if not _holds(name, node):
		return null
	var made: Ready = _ready[name]
	for id in made.ids:
		if numbers.has(id):
			# One of its objects is another area's too, and was met there.
			return null
	var first: int = numbers.size()
	for id in made.ids:
		numbers[id] = numbers.size()
	for record in made.objects:
		if record != null:
			record.number += first
	for idle in made.idles:
		idle.number += first
	for at in made.again.size():
		made.again[at].number = first + made.again_of[at]
	_ready.erase(name)
	return made


## How many bodies' records are ready.
func count() -> int:
	return _ready.size()


## Whether `node` has a record made ahead that still is what it is.
func _holds(name: String, node: Node) -> bool:
	var made: Ready = _ready.get(name)
	if made == null or made.node != node or node.get_child_count() != made.children:
		return false
	var leaf: Variant = node.call(&"rest_leaf")
	return leaf != null and var_to_bytes(leaf) == made.leaf


## The record of `node` alone, or null where its state names something outside it.
static func _made(taker: Snapshot.Taker, name: String, node: Node, leaf: Array) -> Ready:
	var made := Ready.new()
	made.node = node
	made.leaf = var_to_bytes(leaf)
	made.children = node.get_child_count()
	taker.alone()
	made.body = taker.body_of(name, node)
	made.record = taker.area(name, node) as Snapshot.Obj
	if made.record == null or not taker.is_alone():
		return null
	var ids: Dictionary[int, int] = taker.numbers()
	made.ids = PackedInt64Array(ids.keys())
	made.objects.resize(ids.size())
	return made if _own(made.record, made, int(node.get(&"id"))) else null


## Notes every record of `value` with a number in `into`; false for a value that names another actor.
static func _own(value: Variant, into: Ready, id: int) -> bool:
	if value is Snapshot.Obj:
		var record: Snapshot.Obj = value
		into.objects[record.number] = record
		for item: Variant in record.values:
			if typeof(item) == TYPE_OBJECT and item != null and not _own(item, into, id):
				return false
		return record.added.is_empty()
	if value is Snapshot.Idle:
		into.idles.append(value)
	elif value is Snapshot.Seen:
		into.again.append(value)
		into.again_of.append((value as Snapshot.Seen).number)
	elif value is Snapshot.Ref:
		return (value as Snapshot.Ref).id == id
	elif value is Snapshot.List or value is Snapshot.Table:
		var items: Array = (value as Snapshot.List).items if value is Snapshot.List else (value as Snapshot.Table).values
		for item: Variant in items:
			if typeof(item) == TYPE_OBJECT and item != null and not _own(item, into, id):
				return false
	return true
