extends Node
## The long shades of the things in the rooms that name a low light (`RoomBase.shade_light`, `ShadeLight`): what
## stands there and casts one (`CastShade`) throws it away from the light, its ground's box or its own shape. This
## keeps them: a row of numbers a shade (shade_rows.gd, "A row"), its corners at its highest and the box round them.
## Nothing is drawn here: whoever is drawn asks what lies on it (shade_field.gd). A room that names no light is the
## castle gardens' (cast_shades.gd).
##
## **Live:** a shade follows its node: its height as the node's look eases it; one that comes, goes with its body
## or is hidden fades over FADE. A fade in is done at its half and a fade out begins at its half, so where one
## shape takes another's place (a stone cracked) the ground under both never brightens.
##
## **What a frame costs:** nothing changed and nothing fading, two comparisons. Else only the shades that changed
## (`CastShade.take_changed`) are worked out. At most NEW_A_FRAME come in one frame, so a room laid ahead is spread
## over a few. One that moves every frame, or whose own light does (`CastShade.light`), is worked out alone too.
##
## Pure view.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const PicturesScript := preload("res://gameplay/feel/shade_pictures.gd")
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")

## How long a shade takes to come or go (s).
const FADE: float = 0.4
const NEW_A_FRAME: int = 4
## How far round its thing's ground (px: left, over, right, under) what stands is the thing's own: never in its shade.
## Under it farther than any thing's picture ends below its ground: on the line itself each row would fall as it rounds.
const OWN := Vector4(8.0, 6.0, 8.0, 10.0)


## One shade: of one thing, from one light.
class Shade:
	extends RefCounted
	var row: int = -1
	var room: RoomsScript.LitRoom = null
	var light: Vector2 = Vector2.ZERO
	## Its share of the dark, of all its thing's lights'.
	var share: float = 1.0
	var foot: Vector2 = Vector2.ZERO
	var ground: Rect2 = Rect2()
	var height: float = 0.0
	## The highest it stood: its quad is for that.
	var full: float = 0.0
	var shape: PicturesScript.Shape = null
	## Its corners at its highest.
	var quad: PackedVector2Array = PackedVector2Array()
	## How far it has come (0 to 1), and whether it goes.
	var come: float = 0.0
	var goes: bool = false


var rooms: RoomsScript = RoomsScript.new()
var pictures: PicturesScript = PicturesScript.new()
## How many times something of a shade in a room with no light of its own changed: the gardens' are worked out again then.
var plain_changes: int = 0
## How many rows were written and how many quads were put anew, all told (for tests).
var written: int = 0
var placed: int = 0
## By row: its numbers (ShadeRows.WIDE), its quad's corners (four), and its room's index (-1: a free row).
var rows: PackedFloat32Array = PackedFloat32Array()
var quads: PackedVector2Array = PackedVector2Array()
var room_of: PackedInt32Array = PackedInt32Array()
## By node (instance id): its shades, one a light.
var _of: Dictionary[int, Array] = {}
## By row (null: free), and the rows to write.
var _by_row: Array[Shade] = []
var _free: PackedInt32Array = PackedInt32Array()
var _unwritten: Dictionary[int, bool] = {}
## The shades that come or go now.
var _fading: Array[Shade] = []
var _registry: RegistryScript = null


## Hear the rooms laid on `events`, found in `registry`.
func bind(events: EventsScript, registry: RegistryScript) -> void:
	_registry = registry
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_piece_laid)


func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		clear()
	_on_piece_laid(room_id, number, layout_root)


func _on_piece_laid(room_id: StringName, number: int, layout_root: Node) -> void:
	lay(number, _registry.get_resource(&"rooms", room_id) as RoomBase if _registry != null else null, layout_root as Node2D)


## Piece `number` of the world is laid: `room`, its layout `layout`.
func lay(number: int, room: RoomBase, layout: Node2D) -> void:
	if rooms.lay(number, room, layout):
		# What stood there before its light was known, the gardens' till now.
		plain_changes += 1
		if is_inside_tree():
			for node: Node in get_tree().get_nodes_in_group(CastShade.GROUP):
				CastShade.mark(node.get_instance_id())


## Another world: every shade and room forgotten.
func clear() -> void:
	rooms.clear()
	_of.clear()
	_by_row.clear()
	_free.clear()
	_unwritten.clear()
	_fading.clear()
	rows.clear()
	quads.clear()
	room_of.clear()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(CastShade.GROUP):
			CastShade.mark(node.get_instance_id())


## How many shades there are now.
func count() -> int:
	return _by_row.size() - _free.size()


## Once a frame, `delta` long (s).
func step(delta: float) -> void:
	if CastShade.any_changed():
		_take_changes()
	if not _fading.is_empty():
		_fade(delta)
	if not _unwritten.is_empty():
		_write()


## The shades whose nodes changed follow them; the new ones past NEW_A_FRAME wait for the next frame.
func _take_changes() -> void:
	var made: int = 0
	var any_lit: bool = not rooms.rooms.is_empty()
	for id: int in CastShade.take_changed():
		var node := instance_from_id(id) as CastShade
		if any_lit and made >= NEW_A_FRAME and not _of.has(id) and node != null and not node.replaces:
			CastShade.mark(id)
			continue
		if node != null and (node.is_queued_for_deletion() or not node.is_inside_tree()):
			node = null
		var room: RoomsScript.LitRoom = rooms.room_at(node.global_position) if node != null and any_lit else null
		if room == null:
			plain_changes += 1
			_let_go(id)
		elif not node.is_cast() or node.height <= 0.0:
			_let_go(id)
		elif _of.has(id):
			_follow(node, room)
		else:
			made += 1
			# One pushed in from a room without a light was the gardens' till now.
			plain_changes += 1
			_begin(node, room)


## The shades of `node`, which stands in `room`, one a light of it.
func _begin(node: CastShade, room: RoomsScript.LitRoom) -> void:
	var shape: PicturesScript.Shape = pictures.shape_of(node.art, node.region) if node.art != null else null
	var shades: Array[Shade] = []
	for i in _lights_of(node, room).size():
		var shade := Shade.new()
		shade.shape = shape
		shades.append(shade)
		_fading.append(shade)
	_of[node.get_instance_id()] = shades
	_follow(node, room)


## Where the lights that throw `node`'s shades stand: its own, else its room's.
static func _lights_of(node: CastShade, room: RoomsScript.LitRoom) -> PackedVector2Array:
	return PackedVector2Array([node.light]) if node.light != CastShade.NO_LIGHT else room.lights_for(node.global_position)


## The shades of `node` as it is now; one that was going comes back.
func _follow(node: CastShade, room: RoomsScript.LitRoom) -> void:
	var foot: Vector2 = node.global_position
	var ground: Rect2 = node.world_ground()
	var lights: PackedVector2Array = _lights_of(node, room)
	var near: float = 0.0
	for light: Vector2 in lights:
		near += 1.0 / maxf(foot.distance_squared_to(light), 1.0)
	var shades: Array = _of[node.get_instance_id()]
	for i in shades.size():
		var shade: Shade = shades[i]
		var light: Vector2 = lights[mini(i, lights.size() - 1)]
		var moved: bool = shade.room != room or shade.light != light and node.light != CastShade.NO_LIGHT or shade.foot != foot or shade.ground != ground or shade.row < 0
		shade.height = node.height
		if shade.goes:
			shade.goes = false
			if not _fading.has(shade):
				_fading.append(shade)
		if moved or node.height > shade.full:
			shade.room = room
			shade.light = light
			shade.share = 1.0 / maxf(foot.distance_squared_to(shade.light), 1.0) / near
			shade.foot = foot
			shade.ground = ground
			shade.full = maxf(shade.full, node.height)
			_place(shade)
		_unwritten[shade.row] = true


## The shades of the node `id` go (nothing when it has none).
func _let_go(id: int) -> void:
	for shade: Shade in _of.get(id, []):
		if not shade.goes:
			shade.goes = true
			if not _fading.has(shade):
				_fading.append(shade)


## Those that come or go are `delta` further on their way; one that is gone leaves its row.
func _fade(delta: float) -> void:
	for at in range(_fading.size() - 1, -1, -1):
		var shade: Shade = _fading[at]
		shade.come = move_toward(shade.come, 0.0 if shade.goes else 1.0, delta / FADE)
		_unwritten[shade.row] = true
		if shade.goes and shade.come <= 0.0:
			_drop(shade)
			_fading.remove_at(at)
		elif not shade.goes and shade.come >= 1.0:
			_fading.remove_at(at)


## `shade`'s quad at its highest, in a row of its own.
func _place(shade: Shade) -> void:
	if shade.row < 0:
		if _free.is_empty():
			shade.row = _by_row.size()
			_by_row.append(shade)
			rows.resize(_by_row.size() * RowsScript.WIDE)
			quads.resize(_by_row.size() * 4)
			room_of.resize(_by_row.size())
		else:
			shade.row = _free[_free.size() - 1]
			_free.remove_at(_free.size() - 1)
			_by_row[shade.row] = shade
	shade.quad = quad_of(shade)
	for i in 4:
		quads[shade.row * 4 + i] = shade.quad[i]
	room_of[shade.row] = shade.room.index
	placed += 1


func _drop(shade: Shade) -> void:
	room_of[shade.row] = -1
	_by_row[shade.row] = null
	_free.append(shade.row)
	_unwritten.erase(shade.row)
	for id: int in _of:
		if _of[id].has(shade):
			_of[id].erase(shade)
			if _of[id].is_empty():
				_of.erase(id)
			break


## The two corners of `ground` past which `light` just shines, left and right as it sees them.
static func sides_of(ground: Rect2, light: Vector2) -> PackedVector2Array:
	var ahead: Vector2 = ground.get_center() - light
	var sides := PackedVector2Array([ground.position, ground.position])
	var least: float = INF
	var most: float = -INF
	for corner: Vector2 in [ground.position, Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]:
		# How far aside of straight ahead it is seen: its tangent, exact however far the light is.
		var from: Vector2 = corner - light
		var aside: float = ahead.cross(corner - ground.get_center()) / maxf(ahead.dot(from), 0.001)
		if aside < least:
			least = aside
			sides[0] = corner
		if aside > most:
			most = aside
			sides[1] = corner
	return sides


## The corners round all of `shade` as it is at its highest, an art pixel or two to spare.
static func quad_of(shade: Shade) -> PackedVector2Array:
	var long: float = shade.full * shade.room.light.long
	if shade.shape != null:
		var way: Vector2 = shade.light.direction_to(shade.foot)
		var side: Vector2 = side_of(way)
		var wider: float = 1.0 + long / maxf(shade.light.distance_to(shade.foot), 1.0)
		var left: Vector2 = side * (shade.shape.left - 1.0)
		var right: Vector2 = side * (shade.shape.left + shade.shape.width + 1.0)
		var end: Vector2 = shade.foot + way * (long + 1.0)
		return PackedVector2Array([shade.foot + left - way, shade.foot + right - way, end + right * wider, end + left * wider])
	if shade.ground.has_point(shade.light):
		# The light stands on it: it throws none.
		return PackedVector2Array([shade.foot, shade.foot, shade.foot, shade.foot])
	var sides: PackedVector2Array = sides_of(shade.ground, shade.light)
	var one: Vector2 = shade.light.direction_to(sides[0])
	var two: Vector2 = shade.light.direction_to(sides[1])
	# Its far end is round: the straight line between the sides' ends lies past all of it.
	var past: float = long / maxf(cos(one.angle_to(two) * 0.5), 0.2) + 1.0
	var spare: Vector2 = sides[0].direction_to(sides[1])
	return PackedVector2Array([sides[0] - spare - one, sides[1] + spare - two, sides[1] + spare + two * past, sides[0] - spare + one * past])


## Which way a shape's right side lies, thrown `way`: never left, so it lies as it stands.
static func side_of(way: Vector2) -> Vector2:
	return Vector2(way.y, -way.x) if way.y > 0.0 else Vector2(-way.y, way.x)


func _write() -> void:
	for row: int in _unwritten:
		if _by_row[row] != null:
			_write_row(_by_row[row])
			written += 1
	_unwritten.clear()


## The numbers of `shade` in its row (shade_rows.gd, "A row").
func _write_row(shade: Shade) -> void:
	var light: ShadeLight = shade.room.light
	var long: float = maxf(shade.height * light.long, 0.001)
	var first := Vector4.ZERO
	var second := Vector4.ZERO
	var third := Vector4.ZERO
	var dark: float = smoothstep(0.0, 0.5, shade.come) * shade.share
	if shade.shape != null:
		var way: Vector2 = shade.light.direction_to(shade.foot)
		var on_page: Rect2i = shade.shape.on_page
		first = Vector4(shade.foot.x, shade.foot.y, way.x, way.y)
		second = Vector4(on_page.position.x, on_page.position.y, on_page.size.x, on_page.size.y)
		third = Vector4(shade.shape.left, shade.shape.width, long, maxf(shade.light.distance_to(shade.foot), 1.0))
	elif not shade.ground.has_point(shade.light):
		var sides: PackedVector2Array = sides_of(shade.ground, shade.light)
		var ways: Array[Vector2] = []
		for i in 2:
			var across: Vector2 = shade.light.direction_to(sides[i]).orthogonal()
			ways.append(across if across.dot(sides[1 - i] - sides[i]) > 0.0 else -across)
		first = Vector4(sides[0].x, sides[0].y, sides[1].x, sides[1].y)
		second = Vector4(ways[0].x, ways[0].y, ways[1].x, ways[1].y)
		third = Vector4(shade.light.x, shade.light.y, long, light.soft)
	else:
		dark = 0.0
	var own: Rect2 = shade.ground.grow_individual(OWN.x, OWN.y, OWN.z, OWN.w)
	var at: int = shade.row * RowsScript.WIDE
	for texel: Vector4 in [
		first, second, third,
		Vector4(dark, light.fade, RowsScript.KIND_BOX if shade.shape == null else RowsScript.KIND_SHAPE, maxf(shade.height, 0.01)),
		Vector4(own.position.x, own.position.y, own.end.x, own.end.y),
		Vector4(light.colour.r, light.colour.g, light.colour.b, light.colour.a),
		Vector4(shade.room.box.position.x, shade.room.box.position.y, shade.room.floor_at.x, shade.room.floor_at.y),
		Vector4(shade.room.floor_size.x, shade.room.floor_size.y, 0.0, 0.0),
	]:
		for k in 4:
			rows[at + k] = texel[k]
		at += 4
