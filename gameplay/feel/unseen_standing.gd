extends RefCounted
## What stands where nobody has seen yet is not drawn (the owner, 2026-11-21, on #899: hide what
## stands in an unvisited room one by one, so no cover need be drawn over it): each body (a foe, a
## prop, a totem: any open body of the actor table) whose feet are where the mask hides
## (`unseen_mask.gd`), and each room's floor mist (the spectacle's) whose room is. From the frame the
## room's reveal begins they are drawn again, as they stand, under its opening blocks. A body's
## shadow and its carried light go with it (both draw only a body drawn in its tree; Feel steps this
## before them). A player's wizard is hidden there too, as the dark covered it (the owner,
## 2026-11-21, on #901): one on a bridge's end inside an unvisited room's rectangle (still the
## bridge's place until it passes the mouth) is not drawn until the room's reveal begins. Since run
## loop RL10 an unvisited room is drawn dimmed, so a wizard and a prop (the world's team: a pillar, a
## barrel, part of the room's look) are hidden only where the void itself is (`UnseenMask.hides_void`:
## a secret room not found, its hidden way): a wizard walking over a dimmed room's lip and the room's
## props are drawn, dimmed with it; foes and every other body stay hidden.
##
## View only: it sets `visible` (no member of any simulation script, and no step reads it back:
## tests/core/test_view_reads_sim.gd holds that) and reads the bodies' places. It shows again only what it hid, so a body another look hides
## (the intro's wizard) is left as that look has it; a body made again (a restore) is a new node,
## drawn until the next frame finds it. Nothing is made a frame.

const ActorsScript := preload("res://core/actors/actors.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")

## By actor id: the instance id of the body it hid (0: none).
var _hid: PackedInt64Array = PackedInt64Array()
## How many bodies it has hidden now.
var _hidden_count: int = 0
var _ids: PackedInt32Array = PackedInt32Array()
## The mask's changes and the near bodies' (`NearBodies.changes`) every near body was last asked for (-1: not
## yet): while neither changes, a still prop stays as it is and only the movers are asked.
var _asked_mask: int = -1
var _asked_near: int = -1
## The mask's changes and the mists' count the mists were switched for (-1: not yet).
var _mists_laid: int = -1
var _mists_count: int = -1


func _init() -> void:
	_hid.resize(ActorsScript.ACTORS)
	_ids.resize(ActorsScript.ACTORS)


## Once a frame: the bodies of `table` (null: none) and the mists `first` and `later` (each may be
## null or empty) hidden where `mask` hides, and shown again where it no longer does.
func step(mask: UnseenMaskScript, table: ActorsScript, first: MistScript, later: Array[MistScript], near: NearBodiesScript = null) -> void:
	if mask == null:
		return
	_step_bodies(mask, table, near)
	var mists: int = later.size() + (1 if first != null else 0)
	if mask.changes == _mists_laid and mists == _mists_count:
		return
	_mists_laid = mask.changes
	_mists_count = mists
	if first != null:
		_switch_mist(mask, first)
	for mist in later:
		_switch_mist(mask, mist)


func _step_bodies(mask: UnseenMaskScript, actor_table: ActorsScript, near: NearBodiesScript) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null or (mask.is_empty() and _hidden_count == 0):
		return
	# Only the bodies near the views while the mask hides anything (one far away is found again as it
	# comes near); every body once it hides nothing, so each one it hid is shown again.
	var by_near: bool = near != null and not mask.is_empty()
	var ids: PackedInt32Array = _ids
	var open: int = 0
	if not by_near:
		_asked_near = -1
		open = table.open_ids(_ids)
	elif mask.changes == _asked_mask and near.changes == _asked_near:
		ids = near.movers
		open = near.mover_count
	else:
		_asked_mask = mask.changes
		_asked_near = near.changes
		ids = near.ids
		open = near.count
	for at in open:
		var id: int = ids[at]
		var body := table.node_of(id) as Node2D
		if body == null or not body.is_inside_tree():
			continue
		if _hid[id] != 0 and _hid[id] != body.get_instance_id():
			# The body it hid went and the id is another's now (a restore made it again): not its own.
			_hid[id] = 0
			_hidden_count -= 1
		var mine: bool = _hid[id] != 0
		# A wizard and a prop (the world's team: a pillar, a barrel) are hidden only in the void: a
		# dimmed room shows its props and a wizard on its lip, dimmed (RL10); a foe stays hidden.
		var in_dim_too: bool = table.seat_of(id) >= 0 or table.team_of(id) == ActorsScript.TEAM_WORLD
		var hide: bool = not mask.is_empty() and (mask.hides_void(body.global_position) if in_dim_too else mask.hides(body.global_position))
		if hide and not mine:
			if body.visible:
				body.visible = false
				_hid[id] = body.get_instance_id()
				_hidden_count += 1
		elif mine and not hide:
			body.visible = true
			_hid[id] = 0
			_hidden_count -= 1
	if mask.is_empty() and _hidden_count != 0:
		# A body it hid that went (freed, or its id handed to another) is no longer its to show.
		_hid.fill(0)
		_hidden_count = 0


func _switch_mist(mask: UnseenMaskScript, mist: MistScript) -> void:
	# By its room's corner (its place's own; the mist may be laid wider than its room).
	if is_instance_valid(mist):
		mist.set_unseen(mask.hides(mist.room_origin + Vector2.ONE))


## Whether it hides body `id` now (for tests).
func hides_body(id: int) -> bool:
	return id >= 0 and id < _hid.size() and _hid[id] != 0
