extends RefCounted
## Every body's and prop's own sprites drawn through `lit_body.gdshader`, so a spell lights the side that faces
## it (the owner, 2026-12-26: "Glowing edges"; `spell_glow.gd` is the light). Made while "Dynamic lighting" is on.
##
## The bodies near a view (`NearBodies`) are walked once as they come, BODIES_A_FRAME at most, and one more every
## LOOK_AGAIN frames, for what a body took up since (a staff, a hat). Left out: the face (eyes and brows keep
## their colours), what is drawn over the room's dark or under the bodies (warnings, bars, floor pieces), a drawn
## shadow or painted light, and a sprite with a material of its own.
##
## The paints are few, so bodies still share a draw call: how far under its item's origin a sprite stands on the
## floor, by STEP px, and whether it is a creature (`LitArt`). View only.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/lit_body.gdshader")

const STEP: float = 16.0
const STEPS: int = 7
const BODIES_A_FRAME: int = 6
const LOOK_AGAIN: int = 4
## A prop no taller lies flat: nothing of it stands up to be lit.
const FLAT: float = 10.0
## The sprites remembered before those that are gone are forgotten.
const WORN_MOST: int = 512

var _paints: Array[ShaderMaterial] = []
## The sprites lit, to take them off again, and each actor id's node when it was walked.
var _worn: Array[WeakRef] = []
var _walked: PackedInt64Array = PackedInt64Array()
var _new: PackedInt32Array = PackedInt32Array()
var _changes: int = -1
var _worn_most: int = WORN_MOST
var _frame: int = 0
var _next: int = 0


static func warm() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


func _init() -> void:
	_walked.resize(ActorsScript.ACTORS)
	var rids: Array[RID] = []
	for creature in 2:
		for k in STEPS:
			var paint := ShaderMaterial.new()
			paint.shader = SHADER
			paint.set_shader_parameter(&"foot_down", float(k) * STEP)
			paint.set_shader_parameter(&"body", float(creature))
			_paints.append(paint)
			rids.append(paint.get_rid())
	LitArt.lay_out(rids)


## Once a frame: the bodies of `table` near a view (`near`) that came since walked.
func step(table: ActorsView, near: NearBodiesScript) -> void:
	if table == null or near == null:
		return
	if near.changes != _changes:
		_changes = near.changes
		_find_new(table, near)
	for n in mini(BODIES_A_FRAME, _new.size()):
		var id: int = _new[_new.size() - 1]
		_new.resize(_new.size() - 1)
		_walked[id] = table.nodes()[id]
		_light(table, id)
	if _worn.size() > _worn_most:
		_worn = _worn.filter(func(held: WeakRef) -> bool: return held.get_ref() != null)
		_worn_most = maxi(WORN_MOST, _worn.size() * 2)
	_frame += 1
	if _frame % LOOK_AGAIN == 0 and near.mover_count > 0:
		_next = (_next + 1) % near.mover_count
		_light(table, near.movers[_next])


func _find_new(table: ActorsView, near: NearBodiesScript) -> void:
	_new.clear()
	var nodes: PackedInt64Array = table.nodes()
	for n in near.count:
		var id: int = near.ids[n]
		if _walked[id] != nodes[id]:
			_new.append(id)


func _light(table: ActorsView, id: int) -> void:
	var body := table.node_of(id) as Actor
	if body == null or not body.is_inside_tree():
		return
	var foot: float = 0.0
	if body.prop != null:
		if body.prop.body_rect().size.y < FLAT:
			return
		var ground: Rect2 = body.prop.ground_rect()
		foot = ground.end.y if ground.has_area() else 0.0
	_walk(body, body.global_position.y + foot, 0 if body.prop != null else STEPS, 0)


## The sprites under `node`, drawn at z `z`, whose body stands at world y `foot`; `first` its kind's first paint.
func _walk(node: Node, foot: float, first: int, z: int) -> void:
	for child in node.get_children():
		if child is Face:
			continue
		var item := child as Node2D
		if item == null:
			_walk(child, foot, first, z)
			continue
		var own: int = item.z_index + (z if item.z_as_relative else 0)
		if own < 0 or own >= RoomBase.LIT_Z or item.is_in_group(LightSpot.DRAWN_SHADOW) or item.is_in_group(LightSpot.PAINTED):
			continue
		if (item is Sprite2D or item is AnimatedSprite2D) and not item.has_meta(LitArt.META) and not item.use_parent_material:
			LitArt.wear(item, first + clampi(roundi((foot - item.global_position.y) / STEP), 0, STEPS - 1))
			_worn.append(weakref(item))
		_walk(item, foot, first, own)


## No body lit any more ("Dynamic lighting" off, the world gone).
func let_go() -> void:
	for held: WeakRef in _worn:
		var item := held.get_ref() as CanvasItem
		if item != null:
			LitArt.take_off(item)
	_worn.clear()
	_walked.fill(0)
	_changes = -1
	LitArt.lay_out([])
