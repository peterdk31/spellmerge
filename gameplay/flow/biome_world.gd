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

const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## How far a water gate's band reaches out onto its bridge past the mouth, in pixels (`water_gate_rect`):
## three cells, more than a wizard's step across.
const WATER_GATE_DEPTH: float = 24.0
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
const DERIVED: Array[StringName] = [&"registry", &"projectiles", &"built", &"_into", &"_layouts", &"_laid", &"_shapes", &"_room_places"]

var registry: RegistryScript = null
var projectiles: ProjectileManagerScript = null
## Told each piece as it is laid (connected biomes CB3): `built.call(template, number, layout)`,
## before its placements and zones are taken out (Flow sends `room_built`). Unset: nobody is told.
var built: Callable = Callable()
## The biome's map (null: none laid). The state.
var map: BiomeMap = null
var _into: Node2D = null
var _layouts: Array[Node] = []
var _laid: BiomeMap = null
var _shapes: Dictionary = {}
## What is where in each room laid, in the world (`room_places`).
var _room_places: Array[RoomPlaces] = []


## Lay `new_map` into `into` (the world), replacing any biome laid before: the map is kept as the
## state, its pieces and the grid laid from it. Returns the map's problems (`BiomeMap.problems`); a
## map with problems is not laid (nothing is, and `map` is null).
func lay(into: Node2D, new_map: BiomeMap) -> PackedStringArray:
	_into = into
	var problems: PackedStringArray = new_map.problems(shapes_of(new_map)) if new_map != null else PackedStringArray(["No map."])
	if not problems.is_empty():
		clear()
		return problems
	map = new_map
	_lay_now(false)
	return problems


## Take the biome's pieces out of the world and forget its map (the grid is the next room's to lay).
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
	_laid = null
	map = null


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
		var shape: PieceShape = PieceShape.of_room(room)
		if shape != null:
			_shapes[id] = shape
	return _shapes


## The world rectangle of room `room` and of bridge `bridge` in the map laid (empty when none).
func room_rect(room: int) -> Rect2:
	var shape: PieceShape = map.room_shape(room, _shapes) if map != null else null
	return shape.rect_at(map.room_places[room]) if shape != null else Rect2()


func bridge_rect(bridge: int) -> Rect2:
	var shape: PieceShape = map.bridge_shape(bridge, _shapes) if map != null else null
	return shape.rect_at(map.bridge_places[bridge]) if shape != null else Rect2()


## The world rectangle of the mouth where bridge `bridge`'s end `end` (0 or 1) meets its room (as
## `_lay_grid` lays it; empty when none is laid): the doorway a gather door shuts (CB7).
func mouth_rect(bridge: int, end: int) -> Rect2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Rect2()
	var room: int = map.end_room(bridge, end)
	var shape: PieceShape = map.room_shape(room, _shapes)
	return _moved(shape.mouth_rect(map.end_socket(bridge, end)), map.room_places[room]) if shape != null else Rect2()


## The world rectangle of a water gate's band where bridge `bridge`'s end `end` meets its room
## (open-world OW5, `WaterGates`): `gate_band_rect` WATER_GATE_DEPTH deep.
func water_gate_rect(bridge: int, end: int) -> Rect2:
	return gate_band_rect(bridge, end, WATER_GATE_DEPTH)


## The world rectangle of a gate's band where bridge `bridge`'s end `end` meets its room (open-world
## OW5: water's, `WaterGates`; OW5b: vines, a block, the dark, a hole, `BuildGates`): across the
## doorway, from just past its mouth `depth` pixels out onto the bridge, a cell wider each side (its
## walls, laid first, keep their cells); empty when none is laid.
func gate_band_rect(bridge: int, end: int, depth: float) -> Rect2:
	if map == null or bridge < 0 or bridge >= map.bridges():
		return Rect2()
	var room: int = map.end_room(bridge, end)
	var shape: PieceShape = map.room_shape(room, _shapes)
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
	var shape: PieceShape = map.room_shape(map.end_room(bridge, end), _shapes)
	return shape.way_of(map.end_socket(bridge, end)) if shape != null else Vector2.ZERO


## Bridge `bridge`'s ends on its layout (`PieceShape.BRIDGE_ENDS_META`, `BRIDGE_JOINTS_META`).
func _set_bridge_ends(layout: Node, bridge: int) -> void:
	var ends := PackedInt32Array()
	var joints := PackedVector2Array()
	for end in 2:
		var room: int = map.end_room(bridge, end)
		var socket: int = map.end_socket(bridge, end)
		var shape: PieceShape = map.room_shape(room, _shapes)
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
	var shape: PieceShape = map.room_shape(room, _shapes)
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


## Lay the map's pieces and the grid (the class doc); `restored`: after a snapshot, over the bounds
## and the state it restored (see `_lay_grid`).
func _lay_now(restored: bool) -> void:
	if TreeLater.held():
		push_error("BiomeWorld: laid in the tick's steps outside Flow._swap_world (perf plan change 4).")
	for layout: Node in _layouts:
		if is_instance_valid(layout):
			if layout.get_parent() != null:
				layout.get_parent().remove_child(layout)
			layout.free()
	_layouts.clear()
	_room_places.clear()
	shapes_of(map)
	var at: int = 0
	for room in map.rooms():
		_layouts.append(_place(ROOM_NODE % room, map.room_templates[room], map.room_places[room], map.room_mirrors[room], at, room))
		at += 1
	for bridge in map.bridges():
		_layouts.append(_place(BRIDGE_NODE % bridge, map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge], at, map.rooms() + bridge))
		at += 1
	_lay_grid(restored)
	_laid = map.copy()


## One piece's layout, at `place` in the world, as the `index`-th child, piece `number` of the biome
## (a room's, else a bridge's after the rooms); null when its template is missing (the map's problems
## name it). A room's places are read first (`room_places`), and the piece is told (`built`).
func _place(named: String, template: StringName, place: Vector2, mirror: int, index: int, number: int) -> Node:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, template) as RoomBase if registry != null else null
	var layout: Node = room.build() if room != null else null
	if number < map.rooms():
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
	# A bridge's ends, for the view (which room it leaves, which it reaches; the owner, 2026-11-20).
	if number >= map.rooms():
		_set_bridge_ends(layout, number - map.rooms())
	var piece := layout as Node2D
	if piece != null:
		piece.position = place
	if built.is_valid():
		built.call(template, number, layout)
	RoomPlaces.strip(layout)
	if _into != null:
		_into.add_child(layout)
		_into.move_child(layout, mini(index, _into.get_child_count() - 1))
	return layout


## Lay the grid from the map (the class doc), over the biome's bounds. A first lay sets the projectile
## manager's bounds (its shots' area and target grid; its solid shots lay themselves again). After a
## snapshot (`restored`) the manager's bounds and its solid shots' cells are the snapshot's state,
## the biome's already: only the grid's layers are laid again over them, the footprints and the solid
## shots' stones put back (`RoomGrid.size_to`, `relay_solids`), and no state is touched.
func _lay_grid(restored: bool) -> void:
	if projectiles == null:
		return
	var grid: RoomGrid = projectiles.grid()
	if restored:
		grid.size_to(projectiles.bounds())
	else:
		projectiles.set_bounds(bounds())
		# A new world: the last one's ice is not its own (open-world OW5; a restore keeps it).
		grid.clear_ice()
	var pieces: Array[Rect2] = []
	for room in map.rooms():
		var shape: PieceShape = map.room_shape(room, _shapes)
		_lay_piece(grid, shape, map.room_places[room])
		pieces.append(room_rect(room))
	for bridge in map.bridges():
		pieces.append(bridge_rect(bridge))
	grid.wall_outside(pieces)
	for bridge in map.bridges():
		for end in 2:
			var room: int = map.end_room(bridge, end)
			var shape: PieceShape = map.room_shape(room, _shapes)
			grid.cut(_moved(shape.cut_rect(map.end_socket(bridge, end)), map.room_places[room]))
	for bridge in map.bridges():
		_lay_piece(grid, map.bridge_shape(bridge, _shapes), map.bridge_places[bridge])
	for bridge in map.bridges():
		for end in 2:
			grid.add_mouth(mouth_rect(bridge, end))
	# Every piece a place, rooms first (connected biomes CB3); the seals are Flow's to set again.
	var biggest: float = 0.0
	for room in map.rooms():
		grid.add_place(room_rect(room))
		biggest = maxf(biggest, maxf(room_rect(room).size.x, room_rect(room).size.y))
	for bridge in map.bridges():
		# Over the lips of its rooms past their mouths: a body there is on the bridge (CB8).
		grid.add_place(bridge_rect(bridge), true)
	if not restored:
		projectiles.set_room_size(biggest)
	if restored:
		projectiles.relay_solids()


## A piece's walls and holes at `place`: its ground's edge walls as the void (no built wall, Void Step:
## `RoomGrid.add_wall`'s `built`), laid first, then its own walls built (`PieceShape.own_walls`).
func _lay_piece(grid: RoomGrid, shape: PieceShape, place: Vector2) -> void:
	for rect: Rect2 in shape.edge_walls:
		grid.add_wall(_moved(rect, place), false)
	# A shape with no edge (made by hand: its walls all its own) lays every wall built.
	for rect: Rect2 in (shape.own_walls if not shape.edge_walls.is_empty() else shape.walls):
		grid.add_wall(_moved(rect, place))
	for rect: Rect2 in shape.holes:
		grid.add_hole(_moved(rect, place))
	for rect: Rect2 in shape.water:
		grid.add_water(_moved(rect, place))


static func _moved(rect: Rect2, by: Vector2) -> Rect2:
	return Rect2(rect.position + by, rect.size)
