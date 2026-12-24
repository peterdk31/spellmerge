extends RefCounted
## What stands along a floating room's rim (`RoomBase.rim`, `RoomRim`; docs/milestones/crypt-looks.md,
## "The rim"): as `room_built` or `piece_laid` hands a layout over, its rim's pieces are laid along its
## top and bottom lip, where the slab ends and nobody walks. The lip is read from the piece as it stands
## in the world (its ground's edge walls, `PieceShape.laid_ground_walls`), so a mirrored room has its own
## pieces standing on its own top lip, never the template's turned over.
##
## A piece stands only where the lip under all of it is even (`RoomRim.uneven`) and clear of the sockets
## on that lip (`RoomRim.clear`). Which pieces and how far apart is by the template and its mirroring, so
## a room always looks the same, and it is worked out once for each (`_spots`).
##
## Drawn over the slab and under every body (Z), from the place's shared page, so all of a room's pieces
## are one draw call. Feel hears after the ground part, which moves a mirrored layout's own art
## (`mirrored_art.gd`) and must not move these. View only: nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const ROOM_FOLDER: StringName = &"rooms"
## The node that holds a layout's pieces.
const HOLDER: StringName = &"Rim"
## The floor's own depth, after it and its flat things: with those, on the same page, one draw call.
const Z: int = RoomBase.FLOOR_Z
const CELL: float = PieceShape.CELL
## How far a piece stands in over the lip (px), so its foot is on the stone.
const FOOT_IN: float = 2.0
## How far along the lip it looks on when a piece does not fit (px).
const STEP: float = 8.0
## No lip in a column of the slab.
const NONE: float = -1.0
## No limit on how many pieces stand on a lip.
const MANY: int = 1 << 16

## Each template and mirroring's pieces: [the pictures, where each one's middle is on the layout].
static var _spots: Dictionary[String, Array] = {}

var registry: RegistryScript = null


## Hear the layouts laid on `events`; the rooms are `from`'s.
func bind(events: EventsScript, from: RegistryScript) -> void:
	registry = from
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		# A piece laid again round the players is a new layout (open-world OW10a).
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room != null and room.rim != null:
		lay(layout_root as Node2D, room.rim, LaidPlaces.of_piece(number))


## Lays `rim`'s pieces on `layout`, drawn from the page of `place`; how many. None on a layout that has
## them already.
static func lay(layout: Node2D, rim: RoomRim, place: StringName = TexturePage.ANYWHERE) -> int:
	if layout == null or layout.has_node(NodePath(HOLDER)):
		return 0
	var mirror: int = PieceShape.mirror_of(layout)
	var key: String = key_of(layout.scene_file_path, mirror, rim)
	var spots: Array = _spots.get(key, [])
	if spots.is_empty():
		spots = spots_of(PieceShape.of(layout).mirrored(mirror), rim, hash(key))
		if layout.scene_file_path != "" and rim.resource_path != "":
			_spots[key] = spots
	var pictures: Array[Texture2D] = spots[0]
	var places: PackedVector2Array = spots[1]
	var holder := Node2D.new()
	holder.name = HOLDER
	holder.z_index = Z
	for i in pictures.size():
		var sprite := Sprite2D.new()
		sprite.texture = TexturePage.shared_of(pictures[i], place)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ArtDetail.fit(sprite)
		sprite.position = places[i]
		holder.add_child(sprite)
	layout.add_child(holder)
	return pictures.size()


## What a template's pieces are kept by and chosen by (its hash): its scene, its mirroring and its rim.
static func key_of(scene: String, mirror: int, rim: RoomRim) -> String:
	return "%s#%d#%s" % [scene, mirror, rim.resource_path]


## Where `rim`'s pieces stand on `shape` (its own pixels, as it is mirrored), chosen by `seed`: [the
## pictures, each one's middle].
static func spots_of(shape: PieceShape, rim: RoomRim, seed: int) -> Array:
	var pictures: Array[Texture2D] = []
	var places := PackedVector2Array()
	var lips: Array[PackedFloat32Array] = lips_of(shape)
	_along(lips[0], rim.standing, _sockets_on(shape, RoomSocket.Facing.NORTH), rim, seed, true, MANY, pictures, places)
	_along(lips[1], rim.hanging, _sockets_on(shape, RoomSocket.Facing.SOUTH), rim, seed + 1, false, rim.hanging_most, pictures, places)
	return [pictures, places]


## The slab's top and bottom lip by column (CELL px wide): the y where its floor starts and ends, NONE
## where it has none, or where a hole or a wall of the room's own comes right up to it. The lip is the
## ground's edge alone (`PieceShape.edge_walls`).
static func lips_of(shape: PieceShape) -> Array[PackedFloat32Array]:
	var w: int = ceili(shape.size.x / CELL)
	var h: int = ceili(shape.size.y / CELL)
	var dark := PackedByteArray()
	dark.resize(w * h)
	for wall: Rect2 in shape.edge_walls:
		for y in range(maxi(floori(wall.position.y / CELL), 0), mini(ceili(wall.end.y / CELL), h)):
			for x in range(maxi(floori(wall.position.x / CELL), 0), mini(ceili(wall.end.x / CELL), w)):
				dark[y * w + x] = 1
	var blocked: PackedByteArray = shape.blocked_cells()
	var top := PackedFloat32Array()
	var bottom := PackedFloat32Array()
	for x in w:
		var from: int = 0
		while from < h and dark[from * w + x] == 1:
			from += 1
		var to: int = h
		while to > from and dark[(to - 1) * w + x] == 1:
			to -= 1
		top.append(from * CELL if from < h and blocked[from * w + x] == 0 else NONE)
		bottom.append(to * CELL if from < h and blocked[(to - 1) * w + x] == 0 else NONE)
	return [top, bottom]


static func _sockets_on(shape: PieceShape, facing: RoomSocket.Facing) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for i in shape.sockets():
		if shape.socket_facing[i] == facing:
			found.append(shape.socket_at[i].x)
	return found


## Walks `lip` from the left, a gap and a piece at a time, each only where it fits, at most `most`: a picture
## comes again only once every one that fits has been. A lip with few pieces is walked from anywhere along it.
static func _along(lip: PackedFloat32Array, from: Array[Texture2D], sockets: PackedFloat32Array, rim: RoomRim, seed: int, stands: bool, most: int, pictures: Array[Texture2D], places: PackedVector2Array) -> void:
	if from.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	var bag: Array[Texture2D] = []
	var wide: float = lip.size() * CELL
	var x: float = dice.randf_range(0.0, rim.gap_most if most == MANY else wide)
	# A lip walked from its middle goes on from its left end, back to where it began.
	var end: float = wide if most == MANY else x + wide
	var laid: int = 0
	while x < end and laid < most:
		if bag.is_empty():
			bag = _shuffled(from, dice, pictures.back() as Texture2D if laid > 0 else null)
		# Past its right end a lip goes on from its left.
		var left: float = fposmod(x, wide)
		# The next picture that fits here, a wide one kept for a better place.
		var pick: int = bag.size() - 1
		var at: float = NONE
		while pick >= 0:
			var across: float = _size_of(bag[pick]).x
			if x + across <= end and _is_clear(left + across * 0.5, across * 0.5, sockets, rim.clear):
				at = _lip_under(lip, left, left + across, rim.uneven, stands)
			if at != NONE:
				break
			pick -= 1
		if pick < 0:
			x += STEP
			continue
		var size: Vector2 = _size_of(bag[pick])
		var middle: float = at + FOOT_IN - size.y * 0.5 if stands else at - FOOT_IN + size.y * 0.5
		pictures.append(bag[pick])
		places.append(Vector2(roundf(left + size.x * 0.5), roundf(middle)))
		x = snappedf(x + size.x + dice.randf_range(rim.gap_least, rim.gap_most), 1.0)
		bag.remove_at(pick)
		laid += 1


## A picture's size in the world.
static func _size_of(picture: Texture2D) -> Vector2:
	return picture.get_size() / float(ArtDetail.of(picture))


## `from` in a new order, `last` not the next one taken (from the back) unless it is the only one.
static func _shuffled(from: Array[Texture2D], dice: RandomNumberGenerator, last: Texture2D) -> Array[Texture2D]:
	var bag: Array[Texture2D] = from.duplicate()
	for i in range(bag.size() - 1, 0, -1):
		var other: int = dice.randi_range(0, i)
		var held: Texture2D = bag[i]
		bag[i] = bag[other]
		bag[other] = held
	if bag.size() > 1 and bag.back() == last:
		bag.push_front(bag.pop_back())
	return bag


## The lip from `x0` to `x1`, as a piece there stands on it: its innermost, so no part of the piece is
## over the dark. NONE where the slab does not run under all of it or is too uneven.
static func _lip_under(lip: PackedFloat32Array, x0: float, x1: float, uneven: float, stands: bool) -> float:
	var least: float = INF
	var most: float = -INF
	for column in range(floori(x0 / CELL), ceili(x1 / CELL)):
		if column < 0 or column >= lip.size() or lip[column] == NONE:
			return NONE
		least = minf(least, lip[column])
		most = maxf(most, lip[column])
	if most - least > uneven:
		return NONE
	return most if stands else least


static func _is_clear(middle: float, half: float, sockets: PackedFloat32Array, clear: float) -> bool:
	for at: float in sockets:
		if absf(at - middle) < clear + half:
			return false
	return true
