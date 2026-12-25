extends RefCounted
## What reads the light by the screen, drawn in each view (connected biomes CB6; the performance
## pass, the owner's decisions of 2026-11-20). The spell light's (`spell_light.gd`): it knows nothing
## of what the readers are.
##
## While the screen is split every view draws the world again, and what reads the light by its
## pixel's place on the screen (the apply rect, the lit-only motes, the mist: every canvas item drawn
## with a material handed to `watch`) must read its own view's buffer. A canvas item is drawn the
## same way in every viewport, so:
##
## - **The first two views share the item** (SHARED; the owner, 2026-11-20, after #890: a copy a view
##   cost about 1.5 ms of CPU a split frame, and most splits are of two). It is on the first views'
##   layer (`view_layer(0)`, which views 0 and 1 both draw), and its shader tells the two apart by
##   what it is drawn through: each view's canvas transform and size are handed to its material each
##   frame (`follow`: SHARED_KEYS and SHARED_SIZES, and SHARED_ON while two views or more are drawn),
##   and `light_views.gdshaderinc`'s `light_view_of` picks the nearer of the two by `CANVAS_MATRIX`
##   and `SCREEN_MATRIX` (`view_of` here, line for line). Two views only draw through the same
##   transform at the same size when they draw the same picture, and then either buffer holds its
##   light.
## - **The third and fourth views each draw a copy of it** (a sibling just after it sharing its
##   MultiMesh or rect, on that view's visibility layer only, `view_layer`), drawn with **a material
##   a view**: a copy of the item's whose uniform `light_view_id` (VIEW_ID) names its view; every other
##   uniform is set on it where it is set on the item's material (`set_uniform`, below). (Not an instance uniform: the compatibility renderer holds few items
##   with instance uniforms, 256, fewer than a split's motes chunks and their copies.)
##
## A view's SubViewport keeps the world's layer and its own (`view_mask`, set by the split screen),
## so it draws the world and its own copy of each reader (or the shared item), never another view's.
## The root viewport, drawing the one picture, keeps every layer: it draws the items themselves, and
## the copies are hidden while there are fewer than three views.
##
## The copies follow their item every frame (`follow`, once, just before the draw: shown, placed, z),
## are made the first frame a third view is drawn (`use`, from the light's `use_views`, while the game
## steps, so they draw that frame) and kept; an item that appears while split in three (a motes chunk made in a fight) has its
## copies from the next frame. Nothing is made a frame once every reader has its copies. A reader the
## light lets go (the light switched off, the item gone or drawn with another material) is drawn as
## any of the world's again. The equal split's void quarter is one more view (after the others: its
## own layer, and a light buffer that is none, black: the void has no light).
##
## **Only what changed is followed** (the perf plan's F2, 2026-11-28: a 4-view frame spent 5.7 ms here,
## following each copy twice, nearly all of it unchanged): what each item showed when its copies last
## followed it (`_seen_*`) is kept, and a copy is touched only when its item shows something else,
## when the views drawn changed, or when it is new. Nothing but this script sets a copy.
##
## **Only the items told changed are looked at** (the perf plan's F2c, 2026-11-28: at four views 111
## items were compared a frame, about 0.5 ms, for about one that changed): an item is looked at only
## when it says it changed (`_changed`, a set), by the engine's own signals where it has them (its
## `visibility_changed`, a control's `item_rect_changed`, a sprite's or a batch's `texture_changed`,
## its parent's `child_order_changed`) and by `mark_changed` from whoever sets the rest (its place, z,
## top level, colours, material or MultiMesh) after the light took it: `cover_flat.gd`'s `lay` and
## `placed_motes.gd`'s material, as the game stands (what an item is made with comes with it). Every
## item is looked at when the views drawn change, and a new one (or a new copy) when it comes.
##
## **A reader's numbers are handed where they are set** (the perf plan's F2b, 2026-11-28: a 4-view
## frame read back about 2,200 uniforms of the watched materials to find the 50 that changed, 1.9 ms):
## a uniform of a material the light may watch (the light's own and its grid's, the motes', the
## mists', the cover's flat looks', the stirs') is set with `set_uniform` alone, never with the
## material's `set_shader_parameter`: it sets the material's and, while the light watches it, each of
## its views' materials' (`_handed_to`, filled by `watch`; static, so a setter needs no path to the
## light). A view's material is made as a copy of the material as it stands, so what was set before is
## in it. Nothing is read back a frame; `unhanded` (for tests) tells a uniform set past it.

const ViewReadersSelf := preload("res://gameplay/feel/view_readers.gd")

## The visibility layer of the world's canvas items (every canvas item's default), the one the root
## keeps for its canvas layers while split (the split screen's), and the first views' own.
const WORLD_LAYER: int = 1
const SCREEN_LAYER: int = 1 << 1
const VIEW_FIRST_BIT: int = 2
const VIEWS_MOST: int = 4
## The views that draw the reader itself (each told apart in its shader); a copy for each past them.
const SHARED: int = 2
## The uniform naming the view a copy's material is drawn in (`light_views.gdshaderinc`; 0 the item's
## own: the one picture or a shared view), and those telling the item's material the shared views'
## canvas transforms (scale, origin x, origin y, 0) and sizes (px), and whether they are drawn.
const VIEW_ID: StringName = &"light_view_id"
const SHARED_ON: StringName = &"light_views_shared"
const SHARED_KEYS: Array[StringName] = [&"light_view_0", &"light_view_1"]
const SHARED_SIZES: Array[StringName] = [&"light_view_size_0", &"light_view_size_1"]
## How much a pixel of size counts against a pixel of origin in telling two views apart (`view_of`;
## the shader's LIGHT_SIZE_WEIGHT): only where their transforms are the same.
const SIZE_WEIGHT: float = 0.001
## Every view's own layers together (the root drops them while split: its world is not drawn).
const ALL_VIEW_LAYERS: int = ((1 << (VIEWS_MOST - SHARED + 1)) - 1) << VIEW_FIRST_BIT

## The views drawn now (0 or 1: the one picture). Read only.
var views: int = 0
## Copies made, all told (for tests).
var made: int = 0
## By watched material: its copies' materials by view (from view SHARED; null until needed).
var _materials: Dictionary = {}
## By watched material, every readers' object's: its views' materials (the array of `_materials`),
## where `set_uniform` sets a uniform besides the material. One light watches a material (the
## spell light's alone makes a readers' object).
static var _handed_to: Dictionary = {}
## The readers: each item and its copies (by view, from view SHARED; null until made).
var _items: Array[CanvasItem] = []
var _copies: Array[Array] = []
## The shared views' keys as last handed to the materials (`follow`).
var _keys: PackedVector4Array = PackedVector4Array()
var _sizes: PackedVector2Array = PackedVector2Array()
var _shared_on: bool = false
## Whether the shared views' keys changed since they were last handed to every watched material.
var _keys_changed: bool = true
## The walks `use` made over the readers, all told (for tests: none while no view past SHARED is drawn).
var walks: int = 0
## Copies followed, all told (for tests: nothing is followed while nothing changes).
var followed: int = 0
## Items looked at by `follow`, all told (for tests: only those told changed, `_changed`).
var looked_at: int = 0
## The items told changed since the last `follow` (a set: item to true), and the views drawn at the
## last `follow` (-1: none yet; another count looks at every item).
var _changed: Dictionary = {}
var _looking: Dictionary = {}
var _looked_views: int = -1
## The most passes a `follow` makes over the items told changed: a copy moved among its siblings
## moves the others' items (`child_order_changed`), looked at again in the same `follow`.
const PASSES_MOST: int = 4
## Below one item told changed in this many, those few are found by their place, not by a walk over
## every item.
const FEW_TOLD: int = 8
## The parents whose children's order is heard (`child_order_changed`), and every readers' object
## that watches a material (for `mark_changed`; static, so a writer needs no path to the light).
var _parents: Dictionary = {}
static var _watching: Array[RefCounted] = []
## What each item showed when its copies last followed it (by item, as `_items`): visible, top
## level and its index among its siblings (bits), z, modulate and self modulate (2 a reader), transform (3 vectors a reader: its x, y
## and origin; a control's position, size and zero; a sprite's region and offset: SEEN_VECTORS a
## reader), material, MultiMesh and texture (3 a reader).
## `_seen_views`: the views drawn then (-1: not yet; a copy made since, or another count, follows all).
var _seen_bits: PackedInt32Array = PackedInt32Array()
var _seen_z: PackedInt32Array = PackedInt32Array()
var _seen_colors: PackedColorArray = PackedColorArray()
var _seen_vectors: PackedVector2Array = PackedVector2Array()
## The vectors kept a reader: its transform's three (or a control's place and size), then a sprite's
## region (place, size; -1 when it has none) and offset.
const SEEN_VECTORS: int = 6
var _seen_refs: Array[Object] = []
var _seen_views: PackedInt32Array = PackedInt32Array()

func _init() -> void:
	_keys.resize(SHARED)
	_sizes.resize(SHARED)


## `item` (a reader's: its place, z, top level, colours, material or MultiMesh, what has no signal of
## its own) changed since the light took it: its copies follow it at the next `follow`.
static func mark_changed(item: CanvasItem) -> void:
	for readers: RefCounted in _watching:
		var watching := readers as ViewReadersSelf
		if watching._items.has(item):
			watching._mark(item)


## `item`, a reader of this object's (its own signals are bound to it: `take`), looked at by the next
## `follow`.
func _mark(item: Object) -> void:
	_changed[item] = true


## Every reader under `parent` looked at by the next `follow` (its children's order changed: the
## copies are drawn just after their items).
func _mark_children(parent: Node) -> void:
	# Read as Variants: a reader freed before it was let go errs in a typed variable.
	for held: Variant in _items:
		if is_instance_valid(held) and (held as CanvasItem).get_parent() == parent:
			_changed[held] = true


## The visibility layer of view `view`'s own readers (0 to VIEWS_MOST - 1): the first SHARED views
## share the first.
static func view_layer(view: int) -> int:
	return 1 << (VIEW_FIRST_BIT + maxi(clampi(view, 0, VIEWS_MOST - 1) - SHARED + 1, 0))


## What view `view`'s SubViewport draws: the world, and its own readers.
static func view_mask(view: int) -> int:
	return WORLD_LAYER | view_layer(view)


## A view's key, as its shader reads it: the canvas transform `drawn` it draws the world through
## (its scale, its origin) (`CANVAS_MATRIX`).
static func key_of(drawn: Transform2D) -> Vector4:
	return Vector4(drawn.x.x, drawn.origin.x, drawn.origin.y, 0.0)


## The shared view (0 or 1) an item drawn through the canvas transform `drawn` into a viewport of
## `size` is in, the views' keys `keys` and sizes `sizes` (`key_of`, as handed to its material): the
## nearer of the two. `light_views.gdshaderinc`'s `light_view_of`, line for line (for tests).
static func view_of(drawn: Transform2D, size: Vector2, keys: PackedVector4Array, sizes: PackedVector2Array) -> int:
	var best: int = 0
	var nearest: float = 1e30
	for k in SHARED:
		var v: Vector4 = keys[k]
		var d: float = absf(drawn.x.x - v.x) * 4096.0 + absf(drawn.origin.x - v.y) + absf(drawn.origin.y - v.z)
		d += (absf(size.x - sizes[k].x) + absf(size.y - sizes[k].y)) * SIZE_WEIGHT
		if d < nearest:
			nearest = d
			best = k
	return best


## `uniform` of `material` set to `value`, and of each of its views' materials while a light watches
## it (`watch`): the one way to set a uniform of a material the light may watch.
static func set_uniform(material: ShaderMaterial, uniform: StringName, value: Variant) -> void:
	material.set_shader_parameter(uniform, value)
	var by_view: Variant = _handed_to.get(material)
	if by_view == null:
		return
	for own: Variant in by_view as Array:
		if own != null:
			(own as ShaderMaterial).set_shader_parameter(uniform, value)


## The items drawn with `material` read the light by the screen from now on: those in `tree` now
## (null: none) and those that come (`take`).
func watch(material: Material, tree: SceneTree, under: Node = null) -> void:
	watch_all([material], tree, under)


## `watch` of each of `materials`, the tree walked once for them all (a view's flat looks laid
## together bring several: a walk of the tree each cost milliseconds, the crossing task of 2026-12-11).
## `under`: the only branch of the tree whose items can be drawn with them (materials just made for the
## nodes in it: a mist, a cover's flat looks), walked alone; one not in the tree is walked as its nodes
## come (`take`).
func watch_all(materials: Array, tree: SceneTree, under: Node = null) -> void:
	var fresh: Dictionary = {}
	for material: Variant in materials:
		var shading := material as ShaderMaterial
		if shading == null or _materials.has(shading):
			continue
		var by_view: Array = []
		by_view.resize(VIEWS_MOST - SHARED)
		_materials[shading] = by_view
		_handed_to[shading] = by_view
		if not _watching.has(self):
			_watching.append(self)
		_hand_keys(shading)
		fresh[shading] = true
	if fresh.is_empty():
		return
	if under != null:
		if under.is_inside_tree():
			_scan(under, fresh)
	elif tree != null and tree.root != null:
		_scan(tree.root, fresh)


## The items drawn with `material` read the light no more: they are drawn as any of the world's
## again, their copies go.
func forget(material: Material) -> void:
	if material == null or not _materials.has(material):
		return
	for i in range(_items.size() - 1, -1, -1):
		var held: Variant = _items[i]
		if not is_instance_valid(held) or (held as CanvasItem).material == material:
			_drop_at(i)
	(material as ShaderMaterial).set_shader_parameter(SHARED_ON, false)
	_materials.erase(material)
	_handed_to.erase(material)


## `node`, just come into the tree: a reader when it is drawn with a watched material.
func take(node: Node) -> void:
	var item := node as CanvasItem
	if item == null or item.material == null or not _materials.has(item.material) or _is_copy(item) or _items.has(item):
		return
	item.visibility_layer = view_layer(0)
	_items.append(item)
	var copies: Array = []
	copies.resize(VIEWS_MOST - SHARED)
	_copies.append(copies)
	_seen_bits.append(0)
	_seen_z.append(0)
	for k in 2:
		_seen_colors.append(Color())
	for k in SEEN_VECTORS:
		_seen_vectors.append(Vector2.ZERO)
	for k in 3:
		_seen_refs.append(null)
	_seen_views.append(-1)
	_changed[item] = true
	item.visibility_changed.connect(_mark.bind(item))
	if item is Control:
		item.item_rect_changed.connect(_mark.bind(item))
	if item is Sprite2D:
		(item as Sprite2D).texture_changed.connect(_mark.bind(item))
	elif item is MultiMeshInstance2D:
		(item as MultiMeshInstance2D).texture_changed.connect(_mark.bind(item))
	var parent: Node = item.get_parent()
	if parent != null and not _parents.has(parent):
		_parents[parent] = true
		parent.child_order_changed.connect(_mark_children.bind(parent))


## `node`, leaving the tree: a reader's copies go with it.
func release(node: Node) -> void:
	var item := node as CanvasItem
	if item == null:
		return
	var at: int = _items.find(item)
	if at >= 0:
		_drop_at(at)


## `count` views are drawn from now on (0 or 1: the one picture): each reader gets its copies for
## the views past SHARED (made now, while the game steps, so they draw this frame). The copies are
## shown, hidden and placed by `follow`, which runs before every draw.
##
## Only while a view past SHARED is drawn are the readers walked (the web's frame of 2026-12-13: the
## open world's floor looks made ~200 readers, walked every frame for nothing, ~0.35 ms on the
## desktop). With none there is no copy to make, and a reader gone stale (drawn with a material no
## longer watched) is drawn as the world's is: the root keeps every layer, and the shared views keep
## the first views' layer with the world's. It is let go at the first `use` with a third view, before
## any copy is made. (A reader freed is let go as it leaves the tree, `release`.)
func use(count: int) -> void:
	views = clampi(count, 0, VIEWS_MOST)
	if views <= SHARED:
		return
	walks += 1
	for i in range(_items.size() - 1, -1, -1):
		if not is_instance_valid(_items[i]):
			_drop_at(i)
			continue
		# An item drawn with a material no longer watched (a pool made anew): a reader no more.
		if not _materials.has(_items[i].material):
			_drop_at(i)
			continue
		for view in range(SHARED, views):
			if _copies[i][view - SHARED] == null:
				_copies[i][view - SHARED] = _copy_of(_items[i], view)
				_seen_views[i] = -1
				_changed[_items[i]] = true


## The copies set as their items are (shown only for the views drawn), and placed just after them;
## the shared views' keys handed to the items' materials, from `shown` (the views drawn, in order; view k's canvas transform and size).
## Run once every frame before drawing (the light's `follow`, after the game has set this frame's
## numbers).
func follow(shown: Array[Viewport]) -> void:
	var shared_on: bool = views >= SHARED
	if shared_on != _shared_on:
		_shared_on = shared_on
		_keys_changed = true
	for k in SHARED:
		var view: Viewport = shown[k] if _shared_on and k < shown.size() else null
		var key: Vector4 = Vector4.ZERO
		var size: Vector2 = Vector2.ZERO
		if view != null and is_instance_valid(view):
			key = key_of(view.global_canvas_transform * view.canvas_transform)
			size = view.get_visible_rect().size
		if key != _keys[k] or size != _sizes[k]:
			_keys[k] = key
			_sizes[k] = size
			_keys_changed = true
	if _keys_changed:
		_keys_changed = false
		for material: ShaderMaterial in _materials:
			_hand_keys(material)
	_follow_copies()


## How many uniforms of the views' materials differ from their watched materials' (the light's own
## and the shared views' keys aside): one set past `set_uniform` (for tests; reads every uniform).
func unhanded() -> int:
	var own: Array[StringName] = [VIEW_ID, SHARED_ON]
	own.append_array(SHARED_KEYS)
	own.append_array(SHARED_SIZES)
	var wrong: int = 0
	for material: ShaderMaterial in _materials:
		if material.shader == null:
			continue
		for uniform: Dictionary in material.shader.get_shader_uniform_list(true):
			var named := StringName(String(uniform.get("name", "")))
			if int(uniform.get("type", TYPE_NIL)) == TYPE_NIL or named == &"" or own.has(named):
				continue
			for by_view: Variant in _materials[material]:
				var view_material := by_view as ShaderMaterial
				if view_material != null and view_material.get_shader_parameter(named) != material.get_shader_parameter(named):
					wrong += 1
	return wrong


## The shared views' keys (`view_of`'s, as handed to the materials; for tests).
func keys() -> PackedVector4Array:
	return _keys


func sizes() -> PackedVector2Array:
	return _sizes


## `material` told the shared views' keys (set only where they changed).
func _hand_keys(material: ShaderMaterial) -> void:
	if material.get_shader_parameter(SHARED_ON) != _shared_on:
		material.set_shader_parameter(SHARED_ON, _shared_on)
	for k in SHARED:
		if material.get_shader_parameter(SHARED_KEYS[k]) != _keys[k]:
			material.set_shader_parameter(SHARED_KEYS[k], _keys[k])
		if material.get_shader_parameter(SHARED_SIZES[k]) != _sizes[k]:
			material.set_shader_parameter(SHARED_SIZES[k], _sizes[k])


## The copies set as their items are (shown only for the views drawn), and placed just after them:
## only those of items that show something else than when their copies last followed them.
func _follow_copies() -> void:
	if views != _looked_views:
		# The views drawn changed: every item looked at.
		_looked_views = views
		for held: Variant in _items:
			_changed[held] = true
	for pass_number in PASSES_MOST:
		if _changed.is_empty():
			return
		# The set looked at now, and a fresh one for what this pass's moves tell (two kept, swapped).
		var looking: Dictionary = _changed
		_changed = _looking
		_looking = looking
		_follow_told(looking)
		looking.clear()


## The copies of the items in `told` (a set) set as their items are: a few found by their place in
## `_items`, many (a change of views) in one walk over them all.
func _follow_told(told: Dictionary) -> void:
	if told.size() * FEW_TOLD < _items.size():
		for told_item: Object in told:
			var at: int = _items.find(told_item as CanvasItem) if is_instance_valid(told_item) else -1
			if at >= 0:
				_follow_item(at)
		return
	for i in _items.size():
		if told.has(_items[i]):
			_follow_item(i)


## Item `i`'s copies set as it is, when it shows anything else than when they last followed it.
func _follow_item(i: int) -> void:
	var held: Variant = _items[i]
	if not is_instance_valid(held):
		return
	var item := held as CanvasItem
	looked_at += 1
	# With no third view every copy is hidden once the views drawn last changed, whatever its item
	# shows (a third view back follows them all, `_seen_changed`).
	if views <= SHARED and _seen_views[i] == views:
		return
	if not _seen_changed(i, item):
		return
	var copies: Array = _copies[i]
	for view in range(SHARED, VIEWS_MOST):
		var held_copy: Variant = copies[view - SHARED]
		if not is_instance_valid(held_copy):
			continue
		var copy := held_copy as CanvasItem
		var shown: bool = view < views and item.visible
		if copy.visible != shown:
			copy.visible = shown
		if shown:
			_follow(copy, item, view)


## Whether item `i` (`item`) shows anything else than when its copies last followed it, or the views
## drawn changed, or a copy was made since; what it shows now is kept.
func _seen_changed(i: int, item: CanvasItem) -> bool:
	var changed: bool = _seen_views[i] != views
	_seen_views[i] = views
	# Its place among its siblings too: the copies are drawn just after it (`_follow`).
	var bits: int = (1 if item.visible else 0) | (2 if item.top_level else 0) | (item.get_index() << 2)
	if _seen_bits[i] != bits:
		_seen_bits[i] = bits
		changed = true
	if _seen_z[i] != item.z_index:
		_seen_z[i] = item.z_index
		changed = true
	if _seen_colors[i * 2] != item.modulate:
		_seen_colors[i * 2] = item.modulate
		changed = true
	if _seen_colors[i * 2 + 1] != item.self_modulate:
		_seen_colors[i * 2 + 1] = item.self_modulate
		changed = true
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO
	var c: Vector2 = Vector2.ZERO
	var mesh: Object = null
	var texture: Object = null
	var node := item as Node2D
	if node != null:
		var to: Transform2D = node.transform
		a = to.x
		b = to.y
		c = to.origin
		var batch := item as MultiMeshInstance2D
		if batch != null:
			mesh = batch.multimesh
			texture = batch.texture
		var sprite := item as Sprite2D
		if sprite != null:
			texture = sprite.texture
	var control := item as Control
	if control != null:
		a = control.position
		b = control.size
	var at: int = i * SEEN_VECTORS
	if _seen_vectors[at] != a or _seen_vectors[at + 1] != b or _seen_vectors[at + 2] != c:
		_seen_vectors[at] = a
		_seen_vectors[at + 1] = b
		_seen_vectors[at + 2] = c
		changed = true
	# A sprite's region and offset (a flat cover's sprite cut to the cells it draws, cover_flat.gd).
	var region_at := Vector2.ZERO
	var region_size := Vector2(-1.0, -1.0)
	var offset := Vector2.ZERO
	var cut := item as Sprite2D
	if cut != null:
		offset = cut.offset
		if cut.region_enabled:
			region_at = cut.region_rect.position
			region_size = cut.region_rect.size
	if _seen_vectors[at + 3] != region_at or _seen_vectors[at + 4] != region_size or _seen_vectors[at + 5] != offset:
		_seen_vectors[at + 3] = region_at
		_seen_vectors[at + 4] = region_size
		_seen_vectors[at + 5] = offset
		changed = true
	var material: Object = item.material
	if _seen_refs[i * 3] != material or _seen_refs[i * 3 + 1] != mesh or _seen_refs[i * 3 + 2] != texture:
		_seen_refs[i * 3] = material
		_seen_refs[i * 3 + 1] = mesh
		_seen_refs[i * 3 + 2] = texture
		changed = true
	return changed


## The readers (for tests).
func items() -> Array[CanvasItem]:
	return _items


## The copy of `item` for view `view` (null for none, and for a shared view; for tests).
func copy_of(item: CanvasItem, view: int) -> CanvasItem:
	var at: int = _items.find(item)
	if at < 0 or view < SHARED or view >= VIEWS_MOST:
		return null
	return _copies[at][view - SHARED]


## Every reader let go (drawn as any of the world's again), its copies freed (the light freed).
func clear() -> void:
	for i in range(_items.size() - 1, -1, -1):
		_drop_at(i)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(SHARED_ON, false)
		_handed_to.erase(material)
	_materials.clear()
	_watching.erase(self)
	for parent: Variant in _parents:
		# A parent freed first (a room's teardown) has let go of its connection with it.
		if not is_instance_valid(parent):
			continue
		var node := parent as Node
		if node.child_order_changed.is_connected(_mark_children.bind(node)):
			node.child_order_changed.disconnect(_mark_children.bind(node))
	_parents.clear()
	_changed.clear()
	_looking.clear()
	_looked_views = -1


## View `view`'s material for items drawn with `material` (made the first time: a copy naming it).
func _material_of(material: ShaderMaterial, view: int) -> ShaderMaterial:
	var by_view: Array = _materials[material]
	if by_view[view - SHARED] == null:
		var own := material.duplicate() as ShaderMaterial
		own.set_shader_parameter(VIEW_ID, view)
		own.set_shader_parameter(SHARED_ON, false)
		by_view[view - SHARED] = own
	return by_view[view - SHARED]


func _scan(node: Node, materials: Dictionary) -> void:
	var item := node as CanvasItem
	if item != null and item.material != null and materials.has(item.material):
		take(item)
	for child in node.get_children():
		_scan(child, materials)


## Reader `at` let go: its copies freed, and the item on the world's layer again, so with the light
## gone every view draws it.
func _drop_at(at: int) -> void:
	# A copy or the item may be freed already (a teardown before the light's `clear`): checked before
	# any cast, which errs on a freed object.
	for copy: Variant in _copies[at]:
		if is_instance_valid(copy):
			(copy as CanvasItem).queue_free()
	var held: Variant = _items[at]
	_changed.erase(held)
	_looking.erase(held)
	if is_instance_valid(held):
		var item := held as CanvasItem
		item.visibility_layer = WORLD_LAYER
		_disconnect(item)
	_items.remove_at(at)
	_copies.remove_at(at)
	_seen_bits.remove_at(at)
	_seen_z.remove_at(at)
	_seen_views.remove_at(at)
	for k in 2:
		_seen_colors.remove_at(at * 2)
	for k in SEEN_VECTORS:
		_seen_vectors.remove_at(at * SEEN_VECTORS)
	for k in 3:
		_seen_refs.remove_at(at * 3)


## `item`'s signals heard no more (a reader let go).
func _disconnect(item: CanvasItem) -> void:
	var told: Callable = _mark.bind(item)
	if item.visibility_changed.is_connected(told):
		item.visibility_changed.disconnect(told)
	if item is Control and item.item_rect_changed.is_connected(told):
		item.item_rect_changed.disconnect(told)
	if item is Sprite2D and (item as Sprite2D).texture_changed.is_connected(told):
		(item as Sprite2D).texture_changed.disconnect(told)
	elif item is MultiMeshInstance2D and (item as MultiMeshInstance2D).texture_changed.is_connected(told):
		(item as MultiMeshInstance2D).texture_changed.disconnect(told)


func _is_copy(item: CanvasItem) -> bool:
	return item.has_meta(VIEW_ID)


## A copy of `item` drawn in view `view` alone, a sibling just after it (its earlier views' copies
## between), with that view's material.
func _copy_of(item: CanvasItem, view: int) -> CanvasItem:
	if not item.is_inside_tree() or item.get_parent() == null or not _materials.has(item.material):
		return null
	var copy := item.duplicate(0) as CanvasItem
	if copy == null:
		return null
	copy.name = "%sView%d" % [item.name, view]
	copy.set_meta(VIEW_ID, view)
	copy.visibility_layer = view_layer(view)
	copy.material = _material_of(item.material as ShaderMaterial, view)
	copy.visible = false
	item.add_sibling(copy)
	made += 1
	_follow(copy, item, view)
	return copy


## `copy` (view `view`'s) drawn as `item` is: the same place, z and look, just after it (and its
## copies for the views before).
func _follow(copy: CanvasItem, item: CanvasItem, view: int) -> void:
	followed += 1
	var shading := item.material as ShaderMaterial
	if shading != null and _materials.has(shading):
		var own: ShaderMaterial = _material_of(shading, view)
		if copy.material != own:
			copy.material = own
	if copy.z_index != item.z_index:
		copy.z_index = item.z_index
	if copy.top_level != item.top_level:
		copy.top_level = item.top_level
	if copy.modulate != item.modulate:
		copy.modulate = item.modulate
	if copy.self_modulate != item.self_modulate:
		copy.self_modulate = item.self_modulate
	var node := item as Node2D
	if node != null:
		var to := copy as Node2D
		if to.transform != node.transform:
			to.transform = node.transform
		var batch := item as MultiMeshInstance2D
		if batch != null:
			var into := copy as MultiMeshInstance2D
			if into.multimesh != batch.multimesh:
				into.multimesh = batch.multimesh
			if into.texture != batch.texture:
				into.texture = batch.texture
		var sprite := item as Sprite2D
		if sprite != null:
			var onto := copy as Sprite2D
			if onto.texture != sprite.texture:
				onto.texture = sprite.texture
			if onto.region_enabled != sprite.region_enabled:
				onto.region_enabled = sprite.region_enabled
			if onto.region_rect != sprite.region_rect:
				onto.region_rect = sprite.region_rect
			if onto.offset != sprite.offset:
				onto.offset = sprite.offset
	var control := item as Control
	if control != null:
		var to := copy as Control
		if to.position != control.position:
			to.position = control.position
		if to.size != control.size:
			to.size = control.size
	var parent: Node = item.get_parent()
	if copy.get_parent() == parent:
		var want: int = mini(item.get_index() + view - SHARED + 1, parent.get_child_count() - 1)
		if copy.get_index() != want:
			parent.move_child(copy, want)
