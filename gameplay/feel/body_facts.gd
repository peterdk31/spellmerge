extends RefCounted
## A fact about each actor's body that never changes once the body is made (its view row's
## `BodyView.is_made`: its components found), kept by actor id for the node under it, so a frame's walk over the bodies near
## the views passes a body that can never matter with two array reads instead of asking its node
## (the performance pass of 2026-12-14, "work only on change": the light blockers ask "a prop that
## blocks light", the bodies' shadows "a body that moves"). The node's instance id says whose fact it
## is: a new body under an old id, or a body made again from a snapshot, is a new node and asked anew.
## A body not made yet is asked every frame until it is.
##
## View only: nothing here is the game's.

const ActorsScript := preload("res://core/actors/actors.gd")

## By actor id: the node the fact was worked out for (its instance id; 0: none yet), and the fact.
var _node: PackedInt64Array = PackedInt64Array()
var _fact: PackedByteArray = PackedByteArray()
## What works the fact out of a set-up body (`func(body: Actor) -> bool`).
var _work_out: Callable


func _init(work_out: Callable) -> void:
	_work_out = work_out
	_node.resize(ActorsScript.ACTORS)
	_fact.resize(ActorsScript.ACTORS)


## The fact for actor `id`, whose node's instance id is `node` (`ActorsView.nodes()`; 0: no node,
## false): worked out the first time this node is asked once it is made, read back after. False
## for a node that is gone or no actor.
func of(id: int, node: int) -> bool:
	if node == 0 or id < 0 or id >= _node.size():
		return false
	if _node[id] == node:
		return _fact[id] != 0
	var body := instance_from_id(node) as Actor
	if body == null:
		return false
	var fact: bool = _work_out.call(body)
	if body.seen.is_made:
		_node[id] = node
		_fact[id] = 1 if fact else 0
	return fact
