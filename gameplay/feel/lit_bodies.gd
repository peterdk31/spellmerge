extends RefCounted
## Every body's and prop's own sprites drawn through `lit_body.gdshader`, so a spell lights the side that faces
## it (the owner, 2026-12-26: "Glowing edges"; `spell_glow.gd` is the light). Made while "Dynamic lighting" is on.
##
## The bodies near a view (`NearBodies`) are walked once as they come, BODIES_A_FRAME at most, and one more every
## LOOK_AGAIN frames, for what a body took up since (a staff, a hat). Left out: the face (eyes and brows keep
## their colours), what is drawn over the room's dark or under the bodies (warnings, bars, floor pieces), a drawn
## shadow or painted light, and a sprite with a material of its own.
##
## A few paints (`LitArt`), so bodies share draw calls as they did with none: a prop's, a creature's, and on the web
## PAGED, for what is drawn from a shared page, the foes' faces too (a wizard's face has a page of its own and is left
## out): the picture's region tells the shader how it is lit (`TexturePage.lit_as`; 2026-12-27: 20 to 30 fewer a frame
## in the castle's rooms).
##
## **In a room with a low light** the long shades lie on them by the same shader (core/display/body_shade.gdshaderinc),
## each pixel at its height over the ground its body stands on. So a creature's sprites carry its number there
## (NUMBERED; its actor id and 1), a whole body or none, `numbers_most` sprites at most: the web's renderer keeps few
## such numbers. A body past that looks for itself among the bodies near by its sprites' places, the same but where
## one stands right in another; on the web all do where the light says so (`ShadeLight.numbers_on_web`). Its face on a shared page carries it too, for the draw call alone. What a body draws by lines (a staff's tassel, a pixel
## wide) stays as it is: a paint on it would cost a draw call a body.
##
## The same walk tells which sprites a body is made of (`parts_of`), for the shade it throws (body_shades.gd): not
## its face, nothing of light or spirit. View only.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/lit_body.gdshader")
const NUMBERED_SHADER: Shader = preload("res://gameplay/feel/lit_body_numbered.gdshader")

## The paints: a prop's, a creature's (softer), that of all on the shared pages, and a creature's that carries its number.
const PROP: int = 0
const CREATURE: int = 1
const PAGED: int = 2
const NUMBERED: int = 3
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

## Whether what is on a shared page wears PAGED: where the shader reads a region's mark right. The web's renderer hands
## it a region as it is; the desktop's rounds it (past a page's middle to whole texels: the mark is gone), and its draw
## calls are not what costs there.
var reads_pages: bool = can_read_pages()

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
var parts_node: PackedInt64Array = PackedInt64Array()
var _parts: Array[PackedInt64Array] = []
var parts_changes: PackedInt32Array = PackedInt32Array()
## The walk's own: the sprites that stand for the body, those that take a paint, and those drawn with their parent's.
var _found: PackedInt64Array = PackedInt64Array()
var _taken: Array[CanvasItem] = []
var _sharing: Array[CanvasItem] = []
## And the eyes and brows drawn from a shared page.
var _eyes: Array[CanvasItem] = []


static func can_read_pages() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


static func warm() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(NUMBERED_SHADER, ShaderWarmupScript.RECT)


func _init() -> void:
	_walked.resize(ActorsScript.ACTORS)
	var rids: Array[RID] = []
	_numbers.resize(ActorsScript.ACTORS)
	parts_node.resize(ActorsScript.ACTORS)
	_parts.resize(ActorsScript.ACTORS)
	parts_changes.resize(ActorsScript.ACTORS)
	for kind: int in [PROP, CREATURE, PAGED, NUMBERED]:
		var paint := ShaderMaterial.new()
		paint.shader = NUMBERED_SHADER if kind == NUMBERED else SHADER
		if paint.shader == SHADER:
			paint.set_shader_parameter(&"body", -1.0 if kind == PAGED else float(kind))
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
	_sharing.clear()
	_eyes.clear()
	_walk(body, 0)
	if body.prop != null:
		for item: CanvasItem in _taken:
			_paint(item, _paint_of(item, PROP))
		return true
	_list(id, table.nodes()[id])
	_dress(id)
	return true


## The sprites body `id` is made of, as its last walk found them (instance ids; none for a prop).
func parts_of(id: int) -> PackedInt64Array:
	return _parts[id]


func _list(id: int, node: int) -> void:
	if parts_node[id] != node:
		# Another body at this id: the last one's numbers went with it.
		_numbers_used -= _numbers[id]
		_numbers[id] = 0
		parts_node[id] = node
	elif _parts[id] == _found:
		return
	_parts[id] = _found.duplicate()
	parts_changes[id] += 1


## The sprites last walked, body `id`'s, wear their paint: all with its number, or none. (One drawn with its parent's
## paint takes a place in the renderer's table as any other.)
func _dress(id: int) -> void:
	var wanted: int = _taken.size() + _sharing.size() + _eyes.size() if numbered else 0
	if _numbers_used - _numbers[id] + wanted > numbers_most:
		_make_room(id)
	if _numbers_used - _numbers[id] + wanted > numbers_most:
		wanted = 0
	_numbers_used += wanted - _numbers[id]
	_numbers[id] = wanted
	for item: CanvasItem in _taken:
		_paint(item, NUMBERED if wanted > 0 else _paint_of(item, CREATURE), id + 1)
	for item: CanvasItem in _eyes:
		_paint(item, NUMBERED if wanted > 0 else PAGED, id + 1)
	if wanted > 0:
		for item: CanvasItem in _sharing:
			_tell_number(item, id + 1)


## The numbers of bodies that are gone given back.
func _make_room(but: int) -> void:
	for id in _numbers.size():
		if id != but and _numbers[id] > 0 and not is_instance_id_valid(parts_node[id]):
			_numbers_used -= _numbers[id]
			_numbers[id] = 0


func _paint(item: CanvasItem, paint: int, number: int = 0) -> void:
	if not item.has_meta(LitArt.META):
		_worn.append(weakref(item))
	if int(item.get_meta(LitArt.META, -1)) != paint:
		LitArt.wear(item, paint)
	elif paint != NUMBERED:
		return
	if paint == NUMBERED:
		_tell_number(item, number)


static func _tell_number(item: CanvasItem, number: int) -> void:
	RenderingServer.canvas_item_set_instance_shader_parameter(item.get_canvas_item(), &"shade_body", number)


## The sprites under `node`, drawn at z `z`: into `_taken` those that take a paint, into `_found` those the
## body is made of.
func _walk(node: Node, z: int) -> void:
	for child in node.get_children():
		if child is Face:
			_walk_face(child as Face)
			continue
		var item := child as Node2D
		if item == null:
			_walk(child, z)
			continue
		var own: int = item.z_index + (z if item.z_as_relative else 0)
		if own < 0 or own >= RoomBase.LIT_Z or item.is_in_group(LightSpot.DRAWN_SHADOW) or item.is_in_group(LightSpot.PAINTED):
			continue
		if item is Sprite2D or item is AnimatedSprite2D:
			if item.use_parent_material:
				_sharing.append(item)
			else:
				_taken.append(item)
			if item is Sprite2D and not item is SpiritBody:
				_found.append(item.get_instance_id())
		_walk(item, own)


## The eyes and brows of `face` into `_eyes`, while they are drawn from a shared page: the shader leaves them their
## colours.
func _walk_face(face: Face) -> void:
	for at in face.get_child_count():
		var layer := face.get_child(at) as Sprite2D
		if layer == null:
			continue
		if reads_pages and TexturePage.lit_as(layer.texture) == TexturePage.Lit.OWN_COLOURS:
			_eyes.append(layer)
		else:
			# (It may have taken a face of its own since.)
			LitArt.take_off(layer)


## PAGED where the page tells that all `item` wears a paint for is lit as `paint` is, else `paint`.
func _paint_of(item: CanvasItem, paint: int) -> int:
	return PAGED if reads_pages and _all_told(item, TexturePage.Lit.THING if paint == PROP else TexturePage.Lit.CREATURE) else paint


## Whether `item`, and what under it draws with its material (a body's parts), is drawn from a shared page as `lit`.
static func _all_told(item: CanvasItem, lit: TexturePage.Lit) -> bool:
	var sprite := item as Sprite2D
	if sprite == null or (sprite.texture != null and TexturePage.lit_as(sprite.texture) != lit):
		return false
	for at in item.get_child_count():
		var part := item.get_child(at) as Node2D
		if part != null and part.use_parent_material and not _all_told(part, lit):
			return false
	return true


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
