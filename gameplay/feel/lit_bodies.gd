extends RefCounted
## Every body's and prop's own sprites drawn through `lit_body.gdshader`, so a spell lights the side that faces
## it (the owner, 2026-12-26: "Glowing edges"; `spell_glow.gd` is the light). Made while "Dynamic lighting" is on.
##
## The bodies near a view (`NearBodies`) are walked once as they come, BODIES_A_FRAME at most, and one more every
## LOOK_AGAIN frames, for what a body took up since (a staff, a hat). Left out: the face (eyes and brows keep
## their colours), what is drawn over the room's dark or under the bodies (warnings, bars, floor pieces), a drawn
## shadow or painted light, and a sprite with a material of its own.
##
## A few paints (`LitArt`): a prop's, a creature's, so bodies share a draw call as they did with none.
##
## **In a room with a low light** the long shades lie on them by the same shader (core/display/body_shade.gdshaderinc),
## each pixel at its height over the ground its body stands on. So a creature's sprites carry its number there
## (NUMBERED; its actor id and 1), a whole body or none, `numbers_most` sprites at most: the web's renderer keeps few
## such numbers. A body past that looks for itself among the bodies near by its sprites' places, the same but where
## one stands right in another. What a body draws by lines (a staff's tassel) takes the shade alone (LINES).
##
## The same walk tells which sprites a body is made of (`parts_of`), for the shade it throws (body_shades.gd): not
## its face, nothing of light or spirit. View only.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const StaffTasselScript := preload("res://gameplay/player/staff_tassel.gd")
const SHADER: Shader = preload("res://gameplay/feel/lit_body.gdshader")
const NUMBERED_SHADER: Shader = preload("res://gameplay/feel/lit_body_numbered.gdshader")

## The paints: a prop's, a creature's (softer), a creature's that carries its number, and its lines' (LINES: that looks
## for its body; NUMBERED_LINES).
const PROP: int = 0
const CREATURE: int = 1
const NUMBERED: int = 2
const LINES: int = 3
const NUMBERED_LINES: int = 4
## Sprites that may carry a number where the renderer keeps them in one small table (Compatibility: 64 KB, 256 a
## sprite), some left for others; and elsewhere.
const NUMBERS_FEW: int = 224
const NUMBERS_MANY: int = 4096
const BODIES_A_FRAME: int = 6
const LOOK_AGAIN: int = 2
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
## How many sprites may carry their body's number, and whether any is to (a room with a low light is laid).
var numbers_most: int = NUMBERS_MANY if RenderingServer.get_rendering_device() != null else NUMBERS_FEW
var numbered: bool = false:
	set(value):
		if value != numbered:
			numbered = value
			_walked.fill(0)
			_changes = -1
## By actor id: how many of its sprites carry its number, and all of them together.
var _numbers: PackedInt32Array = PackedInt32Array()
var _numbers_used: int = 0
## By actor id: the node its sprites were listed for, them (instance ids), and how often that list changed.
var _parts_node: PackedInt64Array = PackedInt64Array()
var _parts: Array[PackedInt64Array] = []
var _parts_changes: PackedInt32Array = PackedInt32Array()
## The walk's own: the sprites that stand for the body, and those that take a paint.
var _found: PackedInt64Array = PackedInt64Array()
var _taken: Array[CanvasItem] = []
var _lines: Array[CanvasItem] = []


static func warm() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(NUMBERED_SHADER, ShaderWarmupScript.RECT)


func _init() -> void:
	_walked.resize(ActorsScript.ACTORS)
	var rids: Array[RID] = []
	_numbers.resize(ActorsScript.ACTORS)
	_parts_node.resize(ActorsScript.ACTORS)
	_parts.resize(ActorsScript.ACTORS)
	_parts_changes.resize(ActorsScript.ACTORS)
	for kind: int in [PROP, CREATURE, NUMBERED, LINES, NUMBERED_LINES]:
		var paint := ShaderMaterial.new()
		paint.shader = NUMBERED_SHADER if kind == NUMBERED or kind == NUMBERED_LINES else SHADER
		if paint.shader == SHADER:
			paint.set_shader_parameter(&"body", 0.0 if kind == PROP else 1.0)
		paint.set_shader_parameter(&"drawn", kind == LINES or kind == NUMBERED_LINES)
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
		if _light(table, id):
			_walked[id] = table.nodes()[id]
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


## Body `id` walked; false: it is not there (yet), so it is still new when the bodies near change again.
func _light(table: ActorsView, id: int) -> bool:
	var body := table.node_of(id) as Actor
	if body == null or not body.is_inside_tree():
		return false
	if body.prop != null and body.prop.body_rect().size.y < FLAT:
		return true
	_found.clear()
	_taken.clear()
	_lines.clear()
	_walk(body, 0)
	if body.prop != null:
		for item: CanvasItem in _taken:
			_paint(item, PROP)
		return true
	_list(id, table.nodes()[id])
	_dress(id)
	return true


## Whether body `id`, now `node`, was walked and is a creature.
func has_parts(id: int, node: int) -> bool:
	return _parts_node[id] == node


## The sprites body `id` is made of, as its last walk found them (instance ids; none for a prop), and how often they
## changed.
func parts_of(id: int) -> PackedInt64Array:
	return _parts[id]


func parts_changes(id: int) -> int:
	return _parts_changes[id]


func _list(id: int, node: int) -> void:
	if _parts_node[id] != node:
		# Another body at this id: the last one's numbers went with it.
		_numbers_used -= _numbers[id]
		_numbers[id] = 0
		_parts_node[id] = node
	elif _parts[id] == _found:
		return
	_parts[id] = _found.duplicate()
	_parts_changes[id] += 1


## The sprites last walked, body `id`'s, wear their paint: all with its number, or none.
func _dress(id: int) -> void:
	var wanted: int = _taken.size() + _lines.size() if numbered else 0
	if _numbers_used - _numbers[id] + wanted > numbers_most:
		_make_room(id)
	if _numbers_used - _numbers[id] + wanted > numbers_most:
		wanted = 0
	_numbers_used += wanted - _numbers[id]
	_numbers[id] = wanted
	for item: CanvasItem in _taken:
		_paint(item, NUMBERED if wanted > 0 else CREATURE, id + 1)
	for item: CanvasItem in _lines:
		_paint(item, NUMBERED_LINES if wanted > 0 else LINES, id + 1)


## The numbers of bodies that are gone given back.
func _make_room(but: int) -> void:
	for id in _numbers.size():
		if id != but and _numbers[id] > 0 and not is_instance_id_valid(_parts_node[id]):
			_numbers_used -= _numbers[id]
			_numbers[id] = 0


func _paint(item: CanvasItem, paint: int, number: int = 0) -> void:
	if item.has_meta(LitArt.META):
		if int(item.get_meta(LitArt.META)) == paint:
			return
	else:
		_worn.append(weakref(item))
	LitArt.wear(item, paint)
	if paint == NUMBERED or paint == NUMBERED_LINES:
		RenderingServer.canvas_item_set_instance_shader_parameter(item.get_canvas_item(), &"shade_body", number)


## The sprites under `node`, drawn at z `z`: into `_taken` those that take a paint, into `_lines` what is drawn by
## lines, into `_found` those the body is made of.
func _walk(node: Node, z: int) -> void:
	for child in node.get_children():
		if child is Face:
			continue
		var item := child as Node2D
		if item == null:
			_walk(child, z)
			continue
		var own: int = item.z_index + (z if item.z_as_relative else 0)
		if own < 0 or own >= RoomBase.LIT_Z or item.is_in_group(LightSpot.DRAWN_SHADOW) or item.is_in_group(LightSpot.PAINTED):
			continue
		if item is Sprite2D or item is AnimatedSprite2D:
			if not item.use_parent_material:
				_taken.append(item)
			if item is Sprite2D and not item is SpiritBody:
				_found.append(item.get_instance_id())
		elif item is StaffTasselScript or item.get_parent() is StaffTasselScript:
			_lines.append(item)
		_walk(item, own)


## No body lit any more ("Dynamic lighting" off, the world gone).
func let_go() -> void:
	for held: WeakRef in _worn:
		var item := held.get_ref() as CanvasItem
		if item != null:
			LitArt.take_off(item)
	_worn.clear()
	_walked.fill(0)
	_numbers.fill(0)
	_numbers_used = 0
	_changes = -1
	LitArt.lay_out([])
