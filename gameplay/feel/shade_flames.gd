extends RefCounted
## The flames of the rooms whose light they are (`ShadeLight.flames`), as they burn now: each `LightSpot` over a foot
## (`LightSpot.FOOT`) in such a room is one of its lights (shade_rooms.gd), as strong as it is and no farther than it
## reaches. One that goes out or is lit eases there over EASE. A place keeps its light, so a candle lit again is the one
## it was. View only: a flame's look is read, never written.
##
## **What a frame costs:** nothing in a world without such a room; else three comparisons, and the spots are looked
## through only as one comes, goes or is given another strength.

const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
## How long a flame's light takes to come or go (s).
const EASE: float = 0.4
## Lights over one foot no farther apart than this are one place's (px).
const SAME: float = 4.0

var _rooms: RoomsScript = null
var _tree: SceneTree = null
var _stale: bool = true
var _strengths_seen: int = -1
## The rooms with a flame on its way.
var _easing: Array[RoomsScript.LitRoom] = []


func _init(rooms: RoomsScript) -> void:
	_rooms = rooms


## Once a frame, `delta` seconds on, in `tree`: the rooms whose lights are others than a frame ago (read only).
func step(tree: SceneTree, delta: float) -> Array[RoomsScript.LitRoom]:
	if not _rooms.any_flames:
		let_go()
		return _easing
	_hear(tree)
	if _stale or _strengths_seen != LightSpot.strengths_set or _rooms.flames_stale:
		_stale = false
		_rooms.flames_stale = false
		_strengths_seen = LightSpot.strengths_set
		_look()
	for at in range(_easing.size() - 1, -1, -1):
		if not _easing[at].ease_flames(delta / EASE):
			_easing.remove_at(at)
		else:
			_rooms.write_lights(_easing[at])
	return _easing


## Heard no more, and nothing on its way.
func let_go() -> void:
	_easing.clear()
	if _tree != null:
		_tree.node_added.disconnect(_on_node)
		_tree.node_removed.disconnect(_on_node)
		_tree = null
		_stale = true


func _hear(tree: SceneTree) -> void:
	if _tree == null:
		_tree = tree
		tree.node_added.connect(_on_node)
		tree.node_removed.connect(_on_node)


func _on_node(node: Node) -> void:
	if not _stale and node.is_in_group(LightSpot.GROUP):
		_stale = true


## What burns now, each at its place in its room.
func _look() -> void:
	for number: int in _rooms.rooms:
		if _rooms.rooms[number].light.flames:
			_rooms.rooms[number].burns.fill(0.0)
	for node: Node in _tree.get_nodes_in_group(LightSpot.GROUP):
		var spot := node as Node2D
		if spot == null or not spot.has_meta(LightSpot.FOOT) or spot.is_queued_for_deletion():
			continue
		var foot: Vector2 = LightSpot.foot_of(spot)
		var room: RoomsScript.LitRoom = _rooms.room_at(foot)
		if room != null and room.light.flames:
			room.burn(foot, LightSpot.strength_of(spot), LightSpot.reach_of(spot), SAME)
	for number: int in _rooms.rooms:
		var room: RoomsScript.LitRoom = _rooms.rooms[number]
		if room.light.flames and (room.reach_changed or room.strengths != room.burns) and not _easing.has(room):
			_easing.append(room)
