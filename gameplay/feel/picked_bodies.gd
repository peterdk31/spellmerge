extends RefCounted
## The ids of the bodies for which a fact that never changes holds (a boss, a body of phases), wherever in the
## world they stand: a look that asks after such a body every frame goes through these few instead of every body of
## a world of many rooms. Where a look only matters near a view, `NearBodies` is the one to walk.
##
## Picked again only when the table's bodies are others than at the last `gather` (another node under an id) or one
## was not made yet (`BodyView.is_made`: nothing is known of it); a frame with the same bodies compares one array and
## makes nothing. A body closed or dormant since is still listed: who walks the list asks `ActorsView.node_of`, which
## gives null for it. View only: it reads the table's view and changes nothing.

## The bodies' ids, lowest first, as the last `gather` left them. Read only.
var ids: PackedInt32Array = PackedInt32Array()

## The nodes picked from, by id, and whether one of them was not made yet.
var _from: PackedInt64Array = PackedInt64Array()
var _unmade: bool = false
var _wanted: Callable


## `wanted` (`func(body: Actor) -> bool`): the fact, asked of a body once it is made.
func _init(wanted: Callable) -> void:
	_wanted = wanted


## The list for the bodies `table` has now (null: none).
func gather(table: ActorsView) -> PackedInt32Array:
	if table == null:
		_from.resize(0)
		ids.resize(0)
		return ids
	var nodes: PackedInt64Array = table.nodes()
	if not _unmade and nodes == _from:
		return ids
	_from = nodes.duplicate()
	_unmade = false
	ids.resize(0)
	for id in _from.size():
		if _from[id] == 0:
			continue
		var body := instance_from_id(_from[id]) as Actor
		if body == null:
			continue
		if not body.seen.is_made:
			_unmade = true
		if _wanted.call(body):
			ids.append(id)
	return ids
