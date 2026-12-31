class_name BiomeWorld
extends RefCounted
## A biome laid out (connected biomes CB2, docs/milestones/connected-biomes.md, "The model"): every
## room and bridge of its map (`BiomeMap`, the state) at its place in one world, and the projectile
## manager's grid laid from them, its bounds the whole biome's. Flow's, as its room's contents are
## (`RoomContents`); the row run lays no biome (CB8 switches the crypt over).
##
## **What is laid** (`lay`): each piece's layout (`RoomBase.build`, its placements, zones and sockets
## taken out, `RoomPlaces.strip`) at its place, rooms first, under everything else in the world; then
## the grid: every piece's walls and holes (mirrored as the map says, `PieceShape`), the dark between
## the pieces a wall (`RoomGrid.wall_outside`: nothing stands or flies there), each joined room socket
## cut open to its edge (`PieceShape.cut_rect`, `RoomGrid.cut`), the bridges' walls and holes over
## it, and a mouth where each bridge meets a room (`PieceShape.mouth_rect`, `RoomGrid.add_mouth`):
## shots stop there, a wizard walks through, a free enemy does not. A bridge's mouth is the doorway
## (decision 11).
##
## **Not state but the map** (connected biomes CB2, "The wall grid"): the nodes and the grid's layers
## are laid again from the map, never saved. After a snapshot (`rebuild_derived`) a world whose map
## differs from the one it laid (a joining machine, a snapshot of another biome) lays the restored
## map over the restored bounds, touching no state; the same map is left as it lies (the grid's layers
## are the restored world's own, `RoomGrid`). A map with problems is not laid (`lay`), and the grid
## keeps whatever was laid before.
##
## **Mirroring** (decision 6) is the map's and the collision's: a mirrored piece's walls, holes and
## sockets are mirrored in whole cells. Its layout says how it is placed (`PieceShape.GROUND_MIRROR_META`)
## for Feel, which draws a room's ground from its mirrored shape as it hears the room built (CB4);
## the pieces are announced to the view with CB3's room events, so until then a mirrored piece shows
## its template's baked art. The art never reaches the simulation.
##
## **Room life** (connected biomes CB3): each piece is announced to whoever draws or reads its layout
## as it is laid (`built`, Flow's `room_built`: its template, its number, rooms first and then the
## bridges after them, and the layout at its place, its placements and zones still in it), so Feel
## draws a mirrored piece's ground from its shape. What is where in each room is read before the
## placements go, mirrored and moved to its place (`room_places`), for Flow to stand its bodies and
## fights. The grid gets every piece as a place (`RoomGrid.add_place`, the same numbers), where a
## seal holds (`RoomGrid.set_sealed`, Flow's), and the projectile manager the biggest room's side
## as what a growing shot grows to (`set_room_size`). Room state is Flow's (`RoomLife`).
##
## **Laid around the players** (open-world OW10a, docs/milestones/open-world.md, "Laid around the
## players"): a whole lay (`lay`, and a restore's `rebuild_derived`) lays and announces every piece;
## then only the pieces Flow's `PieceLaying` says are laid stay (`lay_pieces`): a piece freed loses
## its layout node and its grid cells (they read as built walls, `RoomGrid.build_unlaid`: nothing
## walks, falls or flies into it), never its places (every piece keeps its place in the grid, so a
## sleeping body there keeps its room) nor any area's state. Laying a piece again builds its layout
## from its template and mirroring and lays the grid again the one way a restore does (`_lay_grid`
## over the restored bounds: the solid shots and footprints put back, no state touched), told to
## Flow (`relaid`: `piece_laid`); a piece freed is told first (`unlaid`: `piece_unlaid`). A bridge is
## laid only with both its rooms. What is where in every room (`room_places`) is read at the whole
## lay and kept, laid or not.
##
## **Only what changed is laid again** (open-world OW10c): a laying lays again only the cells the
## pieces laid or freed reach (`_reach`: a piece's box and every rectangle it lays, a bridge's rooms
## with it), through the grid's relay window (`RoomGrid.open_relay`): those cells' layers taken out,
## then the whole lay told again (every piece that reaches them, and Flow's areas' layers, `retell`),
## each write bound to the window. A restore and a forced laying lay the whole grid the same way with
## no window, and both give the same grid byte for byte (tests/gameplay/flow/test_relay_window.gd).
##
## **Placed apart from laid** (open-world OW10c, a laying in stages, `PieceLaying`'s class doc): a
## piece's layout may be placed (in the world) a laying before its cells are laid, and its cells freed a
## laying before its layout goes (`lay_pieces`' `placed`); its layout may be told (`relaid`, its
## placements taken out) a laying before it is placed (`told`: off the tree, kept for its placing); and
## built a laying before that (`ahead`: off the tree, nothing told). A laying that changes only what is
## placed or told lays nothing of the grid. A layout freed is taken out of the world (`_let_go`) and
## freed, one a laying, at a later laying that tells nothing and lays no cells (`_drop_leaving`: a
## piece's layout going, placed or built ahead; each of those, a telling and a laying of cells cost up
## to about 1.5 ms on the desktop: the laying's dips, 2026-12-13 and 14), so a laying stays near one
## stage's cost.
##
## **A laying's cost follows what changed** (the laying's dips, 2026-12-13): it walks the pieces once
## and lays again only the laid ones the window reaches (`_touched`), in the order a whole lay does.

const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## The rooms' registry folder.
const ROOM_FOLDER: StringName = &"rooms"
## Extra room round the biome where shots may still fly, in pixels (Flow's PROJECTILE_MARGIN).
const MARGIN: float = 32.0
## What a laid piece's layout node is named: `Room<n>` and `Bridge<n>` (a world names its nodes the
## same on every machine).
const ROOM_NODE: String = "Room%d"
const BRIDGE_NODE: String = "Bridge%d"

## Not state: services, the world laid into, the nodes laid and the map they were laid from (a copy),
## and the templates' shapes (a cache), all laid again from the map (see the class doc).
## The pieces laid now (`lay_pieces`) and who is told of a piece laid again or freed are this
## machine's too: the laid set is Flow's state (`PieceLaying`), laid again after a restore.
const DERIVED: Array[StringName] = [&"registry", &"projectiles", &"built", &"relaid", &"unlaid", &"retell", &"_into", &"_layouts", &"_laid", &"_shapes", &"_room_places", &"_laid_pieces", &"_placed_pieces", &"_ahead", &"_ahead_node", &"_told", &"_told_node", &"_reaches", &"_boxes", &"_mirrored", &"_touched", &"_leaving"]
## No piece (`lay_pieces`' `ahead`).
const NONE: int = -1
## Layouts let go and waiting to be freed past which the next laying frees every one, whatever else it
## does (`_drop_leaving`): a biome's start or a far move lets many go at once, and its own frames free
## them (a load's, the first frames or the fade's dark), never one more on each stage after.
const LEAVING_MOST: int = 3

var registry: RegistryScript = null
var projectiles: ProjectileManagerScript = null
## Told each piece as it is laid (connected biomes CB3): `built.call(template, number, layout)`,
## before its placements and zones are taken out (Flow sends `room_built`). Unset: nobody is told.
var built: Callable = Callable()
## Told each piece laid again after it was freed (`lay_pieces`): `relaid.call(template, number,
## layout)`, before its placements go (Flow sends `piece_laid`). Unset: nobody is told.
var relaid: Callable = Callable()
## Told each piece about to be freed (`lay_pieces`): `unlaid.call(number)`, its layout still there
## (Flow sends `piece_unlaid`). Unset: nobody is told.
var unlaid: Callable = Callable()
## Told once the grid is laid again by `lay_pieces`, the relay's window still open over what changed
## (the class doc): `retell.call()`, the grid's other layers told again (Flow's `_retell_grid`), each
## write bound to the window. Unset: nobody is told.
var retell: Callable = Callable()
## The biome's map (null: none laid). The state.
var map: BiomeMap = null
var _into: Node2D = null
var _layouts: Array[Node] = []
var _laid: BiomeMap = null
var _shapes: Dictionary = {}
## What is where in each room laid, in the world (`room_places`).
var _room_places: Array[RoomPlaces] = []
## By piece, 1 where its cells are laid now (`lay_pieces`; every piece after a whole lay).
var _laid_pieces: PackedByteArray = PackedByteArray()
## By piece, 1 where its layout is placed now (`lay_pieces`' `placed`: the laid ones and a piece in
## stages; every piece after a whole lay).
var _placed_pieces: PackedByteArray = PackedByteArray()
## The piece whose layout was built ahead (`lay_pieces`' `ahead`), and that layout (off the tree), or
## NONE and null.
var _ahead: int = NONE
var _ahead_node: Node = null
## The piece whose layout is told and not yet placed (`lay_pieces`' `told`), and that layout (off the
## tree, its placements taken out), or NONE and null.
var _told: int = NONE
var _told_node: Node = null
## By piece, what its laying reaches in the world (`_reach`), and its box (`room_rect`,
## `bridge_rect`; worked out once a map is laid).
var _reaches: Array[Rect2] = []
var _boxes: Array[Rect2] = []
## By template id, its shape in each mirroring (`_shape_of`; made as first asked, kept: a template's
## shape never changes once in `_shapes`).
var _mirrored: Dictionary = {}
## A laying's scratch: the laid pieces whose cells it lays again (`_lay_grid`), lowest first.
var _touched: PackedInt32Array = PackedInt32Array()
## Freed pieces' layouts, out of the world and not yet freed (`_let_go`), first let go first: freed at
## a later laying that tells nothing and lays no cells (the class doc). Nothing reads them.
var _leaving: Array[Node] = []


## The layouts kept off the tree go with it (the game closed in a run): nobody else frees them.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# No call of its own functions here: it is going.
		for layout: Variant in _leaving + [_ahead_node, _told_node]:
			if is_instance_valid(layout):
				(layout as Node).free()


## Lay `new_map` into `into` (the world), replacing any biome laid before: the map is kept as the
## state, its pieces and the grid laid from it. Returns the map's problems (`BiomeMap.problems`); a
## map with problems is not laid (nothing is, and `map` is null).
func lay(into: Node2D, new_map: BiomeMap) -> PackedStringArray:
	var problems: PackedStringArray = begin_lay(into, new_map)
	if problems.is_empty():
		TreeLater.do_slices([lay_next])
	return problems


## `lay` in parts (a run's start, a frame drawn between them): the map taken and the last one's pieces gone,
## its problems returned; then `lay_next` until it answers false.
func begin_lay(into: Node2D, new_map: BiomeMap) -> PackedStringArray:
	_into = into
	var problems: PackedStringArray = new_map.problems(shapes_of(new_map), false) if new_map != null else PackedStringArray(["No map."])
	if not problems.is_empty():
		clear()
		return problems
	map = new_map
	_begin_whole()
	return problems


## How many pieces a lay under way has laid.
func laid_count() -> int:
	return _layouts.size()


## The next piece laid, or after the last one the grid: true while there is more. A slice (`TreeLater`): the piece is told,
## what its listeners add (`TreeLater.add_slice`) reads its layout whole, and only then it is stripped and placed.
func lay_next(restored: bool = false) -> bool:
	var piece: int = _layouts.size()
	if piece < places():
		TreeLater.add_slice(_place_whole.bind(_tell_piece(piece, true)))
		return true
	_lay_grid(restored)
	_laid = map.copy()
	return false


## Take the biome's pieces out of the world and forget its map (the grid is the next room's to lay), and that world:
## it goes too, and a restore before it is freed laid the map into it (`rebuild_derived` is called here before Flow
## says which world stands now, `attach`), so the layouts were freed with it and no piece was ever laid again.
func clear() -> void:
	if TreeLater.held():
		push_error("BiomeWorld: cleared in the tick's steps outside Flow._swap_world (perf plan change 4).")
	for layout: Node in _layouts:
		if is_instance_valid(layout):
			if layout.get_parent() != null:
				layout.get_parent().remove_child(layout)
			layout.free()
	_layouts.clear()
	_room_places.clear()
	_laid_pieces.clear()
	_placed_pieces.clear()
	_drop_ahead()
	_drop_told()
	_drop_leaving()
	_reaches.clear()
	_laid = null
	map = null
	_into = null


## Lay into `into` from now on, with these services and telling `on_built` each piece (Flow's, as a
## biome starts and after a restore into a world that laid none).
func attach(into: Node2D, with_registry: RegistryScript, with_projectiles: ProjectileManagerScript, on_built: Callable) -> void:
	_into = into
	registry = with_registry
	projectiles = with_projectiles
	built = on_built


## After a snapshot was restored (core/sim/README.md, "Snapshots"): a world that laid another map, or
## none, lays the restored one (see the class doc).
func rebuild_derived() -> void:
	if _into == null or not is_instance_valid(_into):
		return
	if map == null:
		if _laid != null:
			clear()
		return
	if _laid == null or not _laid.same_as(map):
		_lay_now(true)


## The layout node of room `room` (null when none is laid).
func room_layout(room: int) -> Node:
	return _layouts[room] if map != null and room >= 0 and room < map.rooms() and room < _layouts.size() else null


## What is where in room `room` (spawns, placements, zones, holes), mirrored and at its place in
## the world (`RoomPlaces.placed_in`); null when none is laid.
func room_places(room: int) -> RoomPlaces:
	return _room_places[room] if room >= 0 and room < _room_places.size() else null


## How many places the biome has: its rooms, then its bridges (the grid's, `RoomGrid.add_place`).
func places() -> int:
	return map.rooms() + map.bridges() if map != null else 0


## True while piece `piece` (a room, or a bridge after the rooms) is laid: its layout and its cells.
func is_laid(piece: int) -> bool:
	return piece >= 0 and piece < _laid_pieces.size() and _laid_pieces[piece] != 0


## By piece, 1 where it is laid now.
func laid_set() -> PackedByteArray:
	return _laid_pieces.duplicate()


## Every piece's world rectangle, rooms then bridges (the laying's boxes, `PieceLaying`).
func piece_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if map == null:
		return rects
	for room in map.rooms():
		rects.append(room_rect(room))
	for bridge in map.bridges():
		rects.append(bridge_rect(bridge))
	return rects


## Each bridge's two rooms (bridge * 2 + end).
func bridge_ends() -> PackedInt32Array:
	var ends := PackedInt32Array()
	if map == null:
		return ends
	for bridge in map.bridges():
		ends.append(map.end_room(bridge, 0))
		ends.append(map.end_room(bridge, 1))
	return ends


## Lay exactly the pieces `want` says (by piece, 1 laid; a bridge only with both its rooms): each
## laid one no longer wanted freed (told first, `unlaid`), each wanted one not laid built again from
## its template and mirroring (told, `relaid`), then the grid laid again over the restored bounds
## (`_lay_grid`, the restore's way: no state touched) where those pieces reach (the class doc), and the
## grid's other layers (seals, doors, gates) told again by their areas (`retell`), as after a restore.
## Nothing when the set is the same, unless `force`: then the whole grid is laid (after a restore:
## `lay_whole_grid`). `placed` (by piece; empty: the laid ones) also keeps placed the layouts of pieces
## whose cells are not laid (a laying in stages, the class doc): only the layouts change when only it
## does. `told` (NONE: none) is a piece whose layout is told now and kept off the tree for its placing,
## and `ahead` (NONE: none) one whose layout is built now, off the tree, for its telling.
func lay_pieces(want: PackedByteArray, force: bool = false, placed: PackedByteArray = PackedByteArray(), ahead: int = NONE, told: int = NONE) -> void:
	if map == null:
		return
	if TreeLater.held():
		push_error("BiomeWorld: pieces laid in the tick's steps, not at its boundary (TreeLater.lay, open-world OW10a).")
	var next: PackedByteArray = _closed(want)
	# What is placed: every piece laid, and those `placed` names (a piece in stages).
	var shown: PackedByteArray = next.duplicate()
	if not placed.is_empty():
		shown = _closed(placed)
		for piece in shown.size():
			shown[piece] = shown[piece] | next[piece]
	if told < 0 or told >= places() or shown[told] != 0:
		told = NONE
	var grid_changed: bool = force or next != _laid_pieces
	# Many layouts let go at once before (a biome's start, a far move): every one freed now (LEAVING_MOST).
	if _leaving.size() > LEAVING_MOST:
		_drop_leaving()
	# What this laying does of weight (the class doc): a piece told, or the grid laid.
	var busy: bool = grid_changed
	var waiting: int = _leaving.size()
	for piece in shown.size():
		if _placed_pieces[piece] != 0 and shown[piece] == 0:
			if unlaid.is_valid():
				unlaid.call(piece)
			_let_go(_layouts[piece])
			_layouts[piece] = null
	if _told != NONE and _told != told and shown[_told] == 0:
		# Told and no longer coming (held, or a restore's other stage): told freed, let go.
		if unlaid.is_valid():
			unlaid.call(_told)
		_let_go(_told_node)
		_told = NONE
		_told_node = null
	for piece in shown.size():
		if _placed_pieces[piece] == 0 and shown[piece] != 0:
			if piece == _told:
				# Told a laying before (a piece in stages): only placed now, a light laying.
				_layouts[piece] = _add_layout(_told_node, _laid_before(shown, piece))
				_told = NONE
				_told_node = null
			else:
				_layouts[piece] = _add_layout(_tell_piece(piece, false), _laid_before(shown, piece))
				busy = true
	_placed_pieces = shown
	if told != NONE and told != _told:
		# Told now, kept off the tree for its placing (it takes the layout built ahead).
		_told = told
		_told_node = _tell_piece(told, false)
		busy = true
	# The next piece's layout built ahead (after the telling, which takes the one built before).
	_build_ahead(ahead if ahead >= 0 and ahead < places() and shown[ahead] == 0 and ahead != _told else NONE)
	# The first layout let go before this laying freed at one that tells nothing and lays no cells (the
	# class doc).
	if not busy and waiting > 0:
		_drop_leaving(1)
	if not grid_changed:
		return
	# What the pieces laid or freed reach: the cells laid again (none listed: the whole grid).
	var changed: Array[Rect2] = []
	if not force:
		for piece in next.size():
			if (_laid_pieces[piece] != 0) != (next[piece] != 0):
				changed.append(_reach(piece))
	_laid_pieces = next
	_lay_grid(true, true, changed)
	if retell.is_valid():
		retell.call()
	if projectiles != null:
		projectiles.grid().close_relay()


## Piece `piece`'s layout built ahead, off the tree, for its telling (`lay_pieces`' `ahead`; NONE: none
## kept). Nothing is told and nothing of the game sees it until it is told.
func _build_ahead(piece: int) -> void:
	if piece == _ahead:
		# Kept (or none can be built: the registry lacks its template).
		return
	_drop_ahead()
	if piece == NONE:
		return
	_ahead = piece
	_ahead_node = _build_layout(_template_of(piece))


## The layout built ahead freed (none kept).
func _drop_ahead() -> void:
	if _ahead_node != null and is_instance_valid(_ahead_node):
		_ahead_node.free()
	_ahead = NONE
	_ahead_node = null


## The layout told and not placed freed (none kept): the world cleared or laid whole, where every
## piece is told again.
func _drop_told() -> void:
	if _told_node != null and is_instance_valid(_told_node):
		_told_node.free()
	_told = NONE
	_told_node = null


## A freed piece's layout taken out of the world and kept to be freed at the next laying (`_leaving`).
func _let_go(layout: Node) -> void:
	if layout == null or not is_instance_valid(layout):
		return
	if layout.get_parent() != null:
		layout.get_parent().remove_child(layout)
	_leaving.append(layout)


## The layouts let go freed now, the first `count` of them in the order let go (-1: every one, the world
## cleared or laid whole).
func _drop_leaving(count: int = -1) -> void:
	var freed: int = _leaving.size() if count < 0 else mini(count, _leaving.size())
	for _at in freed:
		var layout: Node = _leaving.pop_front()
		if is_instance_valid(layout):
			layout.free()


## Piece `piece`'s template.
func _template_of(piece: int) -> StringName:
	return map.room_templates[piece] if piece < map.rooms() else map.bridge_templates[piece - map.rooms()]


## A new layout of `template` (`RoomBase.build`; null when the registry lacks it).
func _build_layout(template: StringName) -> Node:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, template) as RoomBase if registry != null else null
	return room.build() if room != null else null


## What laying or freeing piece `piece` (a room, or a bridge after the rooms) reaches in the world: its
## box and every rectangle it lays (walls, holes); a bridge's also its rooms' (its cuts and
## mouths, and the gates' bands on it, lie there), grown by two cells (worked out once a map).
func _reach(piece: int) -> Rect2:
	_know_boxes()
	return _reaches[piece]


## Piece `piece`'s box, as `room_rect` and `bridge_rect` give it (worked out once a map).
func _box(piece: int) -> Rect2:
	_know_boxes()
	return _boxes[piece]


## `_reaches` and `_boxes` worked out for the map, once.
func _know_boxes() -> void:
	if _reaches.size() == places() and _boxes.size() == places():
		return
	_reaches.clear()
	_boxes.clear()
	for each in places():
		_reaches.append(_reach_of(each))
		_boxes.append(room_rect(each) if each < map.rooms() else bridge_rect(each - map.rooms()))


func _reach_of(piece: int) -> Rect2:
	var rooms: int = map.rooms()
	if piece < rooms:
		return _laid_box(_room_shape(piece), map.room_places[piece], room_rect(piece)).grow(2.0 * RoomGrid.WALL_CELL)
	var bridge: int = piece - rooms
	var whole: Rect2 = _laid_box(_bridge_shape(bridge), map.bridge_places[bridge], bridge_rect(bridge))
	for end in 2:
		var room: int = map.end_room(bridge, end)
		var shape: PieceShape = _room_shape(room)
		whole = whole.merge(_laid_box(shape, map.room_places[room], room_rect(room)))
		if shape != null:
			whole = whole.merge(_moved(shape.cut_rect(map.end_socket(bridge, end)), map.room_places[room]))
			whole = whole.merge(mouth_rect(bridge, end))
	return whole.grow(2.0 * RoomGrid.WALL_CELL)


## `box` and every rectangle `shape` lays at `place`, together.
static func _laid_box(shape: PieceShape, place: Vector2, box: Rect2) -> Rect2:
	if shape == null:
		return box
	for list: Array[Rect2] in [shape.walls, shape.edge_walls, shape.own_walls, shape.holes]:
		for rect: Rect2 in list:
			if rect.has_area():
				box = box.merge(_moved(rect, place))
	return box


## The grid laid again as it lies (the pieces laid now) over the restored bounds: the laying's one
## way (`lay_pieces`; a benchmark times it).
func relay_grid() -> void:
	if map != null:
		_lay_grid(true, true)


## The grid laid over the restored bounds as if every piece were laid, the layouts as they are: what
## the walls' readers read of the whole map after a restore into the same map (Flow's; a restore of
## another map has laid every piece already, `rebuild_derived`), before `lay_pieces` lays the pieces
## laid (forced). Nothing when every piece is laid.
func lay_whole_grid() -> void:
	if map == null or not _laid_pieces.has(0):
		return
	var laid: PackedByteArray = _laid_pieces
	_laid_pieces = PackedByteArray()
	_laid_pieces.resize(places())
	_laid_pieces.fill(1)
	_lay_grid(true, true)
	_laid_pieces = laid


## `want` sized to the pieces, a bridge kept only with both its rooms.
func _closed(want: PackedByteArray) -> PackedByteArray:
	var next := PackedByteArray()
	next.resize(places())
	for piece in next.size():
		next[piece] = 1 if piece < want.size() and want[piece] != 0 else 0
	for bridge in map.bridges():
		if next[map.rooms() + bridge] != 0 and (next[map.end_room(bridge, 0)] == 0 or next[map.end_room(bridge, 1)] == 0):
			next[map.rooms() + bridge] = 0
	return next


## How many pieces before `piece` are laid in `laid`: where its layout goes among the world's children.
static func _laid_before(laid: PackedByteArray, piece: int) -> int:
	var count: int = 0
	for before in piece:
		if laid[before] != 0:
			count += 1
	return count


## The unmirrored shape of every template `of_map` names (template id to `PieceShape`), from the
## registry; a template the registry lacks is left out (the map's problems name it).
func shapes_of(of_map: BiomeMap) -> Dictionary:
	var ids: Array[StringName] = []
	if of_map != null:
		ids.append_array(of_map.room_templates)
		ids.append_array(of_map.bridge_templates)
	for id: StringName in ids:
		if _shapes.has(id):
			continue
		var room: RoomBase = registry.get_resource(ROOM_FOLDER, id) as RoomBase if registry != null else null
		# The registry's, where it keeps its biome's (`Registry.piece_shapes`: the generator's, made
		# once a game, `PieceShape.of_room` as here), else made here.
		var kept: Dictionary = registry.piece_shapes(room.biome) if room != null else {}
		var shape: PieceShape = kept.get(id) as PieceShape if kept.has(id) else PieceShape.of_room(room)
		if shape != null:
			_shapes[id] = shape
	return _shapes


## Room `room`'s and bridge `bridge`'s shapes as placed (`BiomeMap.room_shape`), each made once a
## template and mirroring (`_shape_of`): every laying asks them of what it lays. Read only.
func _room_shape(room: int) -> PieceShape:
	return _shape_of(map.room_templates[room], map.room_mirrors[room])


func _bridge_shape(bridge: int) -> PieceShape:
	return _shape_of(map.bridge_templates[bridge], map.bridge_mirrors[bridge])


## Template `template`'s shape mirrored by `mirror` (`PieceShape.mirrored`), kept; null when the
## template has none.
func _shape_of(template: StringName, mirror: int) -> PieceShape:
	var shape: PieceShape = _shapes.get(template) as PieceShape
	if shape == null:
		return null
	var kept: Array = _mirrored.get(template, [])
	if kept.is_empty():
		kept.resize(PieceShape.MIRRORINGS.size())
		_mirrored[template] = kept
	if kept[mirror] == null:
		kept[mirror] = shape.mirrored(mirror)
	return kept[mirror]


## The world rectangle of room `room` and of bridge `bridge` in the map laid (empty when none): the
## template's size at its place (a mirroring keeps the size, so no mirrored shape is made: every
## laying asks it of every piece, `_lay_grid`).
func room_rect(room: int) -> Rect2:
	var shape: PieceShape = _shapes.get(map.room_templates[room]) as PieceShape if map != null else null
	return shape.rect_at(map.room_places[room]) if shape != null else Rect2()


func bridge_rect(bridge: int) -> Rect2:
	var shape: PieceShape = _shapes.get(map.bridge_templates[bridge]) as PieceShape if map != null else null
	return shape.rect_at(map.bridge_places[bridge]) if shape != null else Rect2()


## The world rectangle of the mouth where bridge `bridge`'s end `end` (0 or 1) meets its room (as
## `_lay_grid` lays it; empty when none is laid): the doorway a gather door shuts (CB7).
func mouth_rect(bridge: int, end: int) -> Rect2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Rect2()
	var room: int = map.end_room(bridge, end)
	var shape: PieceShape = _room_shape(room)
	return _moved(shape.mouth_rect(map.end_socket(bridge, end)), map.room_places[room]) if shape != null else Rect2()


## The world rectangle across socket `socket` of room `room`, from `from` to `to` pixels out along the way
## it faces (`PieceShape.strip`; below 0: inside the room), as a chamber run's doors stand there
## (`ChamberDoors`); and where the socket is, and the way it faces.
func socket_strip(room: int, socket: int, from: float, to: float) -> Rect2:
	return _moved(_room_shape(room).strip(socket, from, to), map.room_places[room])


func socket_point(room: int, socket: int) -> Vector2:
	return map.room_places[room] + _room_shape(room).socket_at[socket]


func socket_way(room: int, socket: int) -> Vector2:
	return _room_shape(room).way_of(socket)


## The world rectangle of a gate's band where bridge `bridge`'s end `end` meets its room (open-world
## OW5b: vines, a block, the dark, a hole, `BuildGates`): across the
## doorway, from just past its mouth `depth` pixels out onto the bridge, a cell wider each side (its
## walls, laid first, keep their cells); empty when none is laid.
func gate_band_rect(bridge: int, end: int, depth: float) -> Rect2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Rect2()
	var room: int = map.end_room(bridge, end)
	var shape: PieceShape = _room_shape(room)
	if shape == null:
		return Rect2()
	var socket: int = map.end_socket(bridge, end)
	var band: Rect2 = shape.strip(socket, PieceShape.MOUTH_DEPTH, PieceShape.MOUTH_DEPTH + depth)
	# A cell wider each side: a body never slips past its corner (the walls there keep their cells).
	var side: Vector2 = Vector2(absf(shape.way_of(socket).y), absf(shape.way_of(socket).x)) * PieceShape.CELL
	return _moved(Rect2(band.position - side, band.size + side * 2.0), map.room_places[room])


## The way out of the room at bridge `bridge`'s end `end` onto the bridge (a unit vector, as laid and
## mirrored): along a gate's band toward the room at the bridge's other end. Zero when none is laid.
func gate_band_way(bridge: int, end: int) -> Vector2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Vector2.ZERO
	var shape: PieceShape = _room_shape(map.end_room(bridge, end))
	return shape.way_of(map.end_socket(bridge, end)) if shape != null else Vector2.ZERO


## Bridge `bridge`'s ends on its layout (`PieceShape.BRIDGE_ENDS_META`, `BRIDGE_JOINTS_META`).
func _set_bridge_ends(layout: Node, bridge: int) -> void:
	var ends := PackedInt32Array()
	var joints := PackedVector2Array()
	for end in 2:
		var room: int = map.end_room(bridge, end)
		var socket: int = map.end_socket(bridge, end)
		var shape: PieceShape = _room_shape(room)
		ends.append(room)
		ends.append(shape.socket_facing[socket] if shape != null else 0)
		joints.append(map.room_places[room] + shape.socket_at[socket] if shape != null else Vector2.ZERO)
	layout.set_meta(PieceShape.BRIDGE_ENDS_META, ends)
	layout.set_meta(PieceShape.BRIDGE_JOINTS_META, joints)


## The world rectangle of the doorway where bridge `bridge`'s end `end` meets its room: from the
## landing inside the room's socket (`PieceShape.LANDING`) out to the far side of its mouth
## (`PieceShape.MOUTH_DEPTH`), across the mouth; where a secret room's rock stands (`LockDoors`).
func doorway_rect(bridge: int, end: int) -> Rect2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Rect2()
	var room: int = map.end_room(bridge, end)
	var shape: PieceShape = _room_shape(room)
	return _moved(shape.strip(map.end_socket(bridge, end), -PieceShape.LANDING, PieceShape.MOUTH_DEPTH), map.room_places[room]) if shape != null else Rect2()


## The world's bounds for the biome: every piece (`area`), and MARGIN round them.
func bounds() -> Rect2:
	return area().grow(MARGIN)


## What the biome's pieces cover together, from the first room's corner: what the camera keeps to.
func area() -> Rect2:
	var whole := Rect2()
	var first: bool = true
	for room in map.rooms():
		whole = room_rect(room) if first else whole.merge(room_rect(room))
		first = false
	for bridge in map.bridges():
		whole = whole.merge(bridge_rect(bridge))
	return whole


## What biome `of_biome`'s rooms and its own bridges cover together in a world's map (open-world
## OW11b; the whole map's `area` for a biome's own map), empty for no such biome.
func biome_area(of_biome: int) -> Rect2:
	var whole := Rect2()
	var first: bool = true
	if map == null:
		return whole
	for room in range(map.first_room(of_biome), map.first_room(of_biome + 1)):
		whole = room_rect(room) if first else whole.merge(room_rect(room))
		first = false
	for bridge in map.bridges():
		if map.join_of(bridge) == BiomeMap.JOIN_NONE and map.biome_of(map.end_room(bridge, 0)) == of_biome and not first:
			whole = whole.merge(bridge_rect(bridge))
	return whole


## Lay the map's pieces and the grid (the class doc); `restored`: after a snapshot, over the bounds
## and the state it restored (see `_lay_grid`).
func _lay_now(restored: bool) -> void:
	_begin_whole()
	TreeLater.do_slices([lay_next.bind(restored)])


## A whole lay begins: the pieces laid before it go.
func _begin_whole() -> void:
	if TreeLater.held():
		push_error("BiomeWorld: laid in the tick's steps outside Flow._swap_world (perf plan change 4).")
	for layout: Node in _layouts:
		if is_instance_valid(layout):
			if layout.get_parent() != null:
				layout.get_parent().remove_child(layout)
			layout.free()
	_layouts.clear()
	_room_places.clear()
	_reaches.clear()
	_drop_ahead()
	_drop_told()
	_drop_leaving()
	shapes_of(map)
	_laid_pieces.resize(places())
	_laid_pieces.fill(1)
	_placed_pieces = _laid_pieces.duplicate()


## The next piece of a whole lay, told and heard: its placements taken out of `layout` (null when its template is missing;
## the map's problems name it), and it is placed in the world after those before it.
func _place_whole(layout: Node) -> void:
	if layout != null:
		RoomPlaces.strip(layout)
	_layouts.append(_add_layout(layout, _layouts.size()))


## Piece `piece`'s layout made and told, off the tree (`_tell`; null when its template is missing): what
## `_add_layout` places.
func _tell_piece(piece: int, whole: bool) -> Node:
	if piece < map.rooms():
		return _tell(ROOM_NODE % piece, map.room_templates[piece], map.room_places[piece], map.room_mirrors[piece], piece, whole)
	var bridge: int = piece - map.rooms()
	return _tell(BRIDGE_NODE % bridge, map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge], piece, whole)


## `layout` (a piece's, told: `_tell_piece`) placed in the world as the `index`-th child.
func _add_layout(layout: Node, index: int) -> Node:
	if layout != null and _into != null:
		_into.add_child(layout)
		_into.move_child(layout, mini(index, _into.get_child_count() - 1))
	return layout


## One piece's layout, at `place` in the world, piece `number` of the biome (a room's, else a bridge's
## after the rooms), off the tree for `_add_layout` to place; null when its template is missing (the
## map's problems name it). On a whole lay a room's places are read first (`room_places`) and the piece
## is told (`built`), its placements still in it (`_place_whole` takes them out); laid again, it is told `relaid`
## and they are taken out.
func _tell(named: String, template: StringName, place: Vector2, mirror: int, number: int, whole: bool = true) -> Node:
	var layout: Node = null
	if number == _ahead and is_instance_valid(_ahead_node):
		# Built ahead (`_build_ahead`): the same layout a build now would give.
		layout = _ahead_node
		_ahead = NONE
		_ahead_node = null
	else:
		layout = _build_layout(template)
	if whole and number < map.rooms():
		var shape: PieceShape = _shapes.get(template) as PieceShape
		var read: RoomPlaces = RoomPlaces.read(layout) if layout != null else RoomPlaces.new()
		_room_places.append(read.placed_in(place, mirror, shape.size if shape != null else read.size))
	if layout == null:
		return null
	layout.name = named
	# How it is placed, for the view: Feel draws a room's ground mirrored from its shape as it hears
	# the room built (connected biomes CB4, `GroundShape.MIRROR_META`). The node is never flipped.
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(1 if (mirror & PieceShape.MIRROR_X) != 0 else 0, 1 if (mirror & PieceShape.MIRROR_Y) != 0 else 0))
	# A room's kind, for the view (connected biomes CB12: its music, air and light by kind).
	if number < map.rooms() and map.room_kinds[number] != &"":
		layout.set_meta(RoomKind.LAYOUT_META, map.room_kinds[number])
	# The biome it stands in, for the view: its music and ambience are that biome's, even in a borrowed room.
	if number < map.rooms() and map.biome_id_of(number) != &"":
		layout.set_meta(RoomBase.BIOME_META, map.biome_id_of(number))
	# A bridge's ends, for the view (which room it leaves, which it reaches; the owner, 2026-11-20).
	if number >= map.rooms():
		_set_bridge_ends(layout, number - map.rooms())
	var piece := layout as Node2D
	if piece != null:
		piece.position = place
	var told: Callable = built if whole else relaid
	if told.is_valid():
		told.call(template, number, layout)
	if not whole:
		RoomPlaces.strip(layout)
	return layout


## Lay the grid from the map (the class doc), over the biome's bounds. A first lay sets the projectile
## manager's bounds (its shots' area and target grid; its solid shots lay themselves again). After a
## snapshot (`restored`) the manager's bounds and its solid shots' cells are the snapshot's state,
## the biome's already: only the grid's layers are laid again over them, the footprints and the solid
## shots' stones put back (`RoomGrid.size_to`, `relay_solids`), and no state is touched. Over the same
## places (`keep_places`), `window` (world rectangles; none: the whole grid) is where the layers are
## laid again: the grid's relay window opened over it, which the caller closes (`lay_pieces`), and
## only the pieces that reach it laid.
func _lay_grid(restored: bool, keep_places: bool = false, window: Array[Rect2] = []) -> void:
	if projectiles == null:
		return
	var grid: RoomGrid = projectiles.grid()
	# Pieces laid or freed over the same places (`lay_pieces`): the places kept, the layers alone laid.
	keep_places = keep_places and restored and grid.bounds() == projectiles.bounds() and grid.places() == places()
	var all: bool = not keep_places or window.is_empty()
	if keep_places and window.is_empty():
		grid.clear_layers()
	elif keep_places:
		grid.open_relay(window)
	elif restored:
		grid.size_to(projectiles.bounds())
	else:
		projectiles.set_bounds(bounds())
	var rooms: int = map.rooms()
	var laid: Array[Rect2] = []
	var unlaid: Array[Rect2] = []
	# One walk of the pieces (the boxes worked out once a map): the laid ones the window reaches are
	# the only ones laid again, in the same order as a whole lay (a laying's cost follows what it
	# changed, not the world's size: the laying's dips, 2026-12-13).
	_know_boxes()
	_touched.resize(0)
	for piece in places():
		if piece < _laid_pieces.size() and _laid_pieces[piece] != 0:
			laid.append(_boxes[piece])
			if all or grid.relay_touches(_reaches[piece]):
				_touched.append(piece)
		else:
			unlaid.append(_boxes[piece])
	for piece: int in _touched:
		if piece < rooms:
			_lay_piece(grid, _room_shape(piece), map.room_places[piece])
	grid.wall_outside(laid)
	# A piece not laid is built wall where no laid piece is (open-world OW10a, the class doc).
	if not unlaid.is_empty():
		grid.build_unlaid(laid, unlaid)
	for piece: int in _touched:
		if piece < rooms:
			continue
		var bridge: int = piece - rooms
		for end in 2:
			var room: int = map.end_room(bridge, end)
			var shape: PieceShape = _room_shape(room)
			grid.cut(_moved(shape.cut_rect(map.end_socket(bridge, end)), map.room_places[room]))
	for piece: int in _touched:
		if piece >= rooms:
			_lay_piece(grid, _bridge_shape(piece - rooms), map.bridge_places[piece - rooms])
	for piece: int in _touched:
		if piece >= rooms:
			for end in 2:
				grid.add_mouth(mouth_rect(piece - rooms, end))
	# Every piece a place, rooms first (connected biomes CB3), laid or not (a sleeping body keeps its
	# room); the seals are Flow's to set again.
	if keep_places:
		projectiles.relay_solids()
		grid.settle_holes()
		return
	var biggest: float = 0.0
	for room in rooms:
		grid.add_place(room_rect(room))
		biggest = maxf(biggest, maxf(room_rect(room).size.x, room_rect(room).size.y))
	for bridge in map.bridges():
		# Over the lips of its rooms past their mouths: a body there is on the bridge (CB8).
		grid.add_place(bridge_rect(bridge), true)
	if not restored:
		projectiles.set_room_size(biggest)
	if restored:
		projectiles.relay_solids()
	# Every laying ends with the holes' flag told from the cells (a window never lowers it).
	grid.settle_holes()


## A piece's walls and holes at `place`: its ground's edge walls as the void (no built wall, Void Step:
## `RoomGrid.add_wall`'s `built`), laid first, then its own walls built (`PieceShape.own_walls`).
func _lay_piece(grid: RoomGrid, shape: PieceShape, place: Vector2) -> void:
	grid.lay_rects(RoomGrid.LAY_VOID, shape.edge_walls, place)
	# A shape with no edge (made by hand: its walls all its own) lays every wall built.
	grid.lay_rects(RoomGrid.LAY_WALL, shape.own_walls if not shape.edge_walls.is_empty() else shape.walls, place)
	grid.lay_rects(RoomGrid.LAY_HOLE, shape.holes, place)


static func _moved(rect: Rect2, by: Vector2) -> Rect2:
	return Rect2(rect.position + by, rect.size)
