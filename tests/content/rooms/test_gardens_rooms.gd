extends "res://tests/support/suite.gd"
## The castle gardens' rooms (docs/milestones/castle-gardens.md, CG3), found by their biome: what lies there
## is baked into the floor, every shade starts at the thing that casts it, no two shades darken one place
## twice, nobody starts inside what stands there, and a hedge of any length is one kind of hedge. Each template's own rules are
## test_room_sockets.gd's, test_template_layout.gd's and test_template_art.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const CastShadesScript := preload("res://gameplay/feel/cast_shades.gd")
const WatchersScript := preload("res://gameplay/feel/window_watchers.gd")
const BIOME: StringName = &"gardens"
const HEDGES: Array[StringName] = [&"hedge", &"hedge_wide", &"hedge_long", &"hedge_ladder"]
## Each shade picture and the prop it is of.
const SHADES: Dictionary[String, StringName] = {
	"shade_statue": &"garden_statue", "shade_lamp": &"garden_lamp", "shade_bush_cone": &"bush_cone", "shade_bush_balls": &"bush_balls",
	"shade_spout": &"garden_spout", "shade_bush_cone_2": &"bush_cone", "shade_bush_cone_3": &"bush_cone",
}
## The shades drawn for a whole rank: how many stand in it, `RANK` apart, the picture in their middle.
const RANKS: Dictionary[String, int] = {"shade_bush_cone_2": 2, "shade_bush_cone_3": 3}
const RANK: float = 44.0
## The one that is a dead lamp's too: gone out, it stands where a lit one would.
const DEAD_LAMP: StringName = &"garden_lamp_dead"
## What falls or grows over a room's floor and is kept on it (`FloorBake.ON_FLOOR`), by how its picture's name begins.
const FALLS: Array[String] = ["shade_", "lamp_light", "window_", "dew", "thicket"]
## The window pictures the wizard's shadow stands in (gameplay/feel/window_watcher.gd).
const HIS_WINDOWS: Array[String] = ["window_great", "window_great_short"]
## How much of a window's light on the floor a room may keep the players from seeing him by, at most (a share).
const HIDDEN: float = 0.25
## What was left lying (or a hedge half clipped).
const UNTIDY: Array[String] = ["fallen_pot", "left_rake", "weeds", "weeds_b"]
## How far from what stands there a body starts, in pixels.
const CLEAR: float = 10.0
## A cell of the walk through a room, and half a wizard's footprint.
const CELL: float = 8.0
const HALF_BODY: float = 8.0

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == BIOME and room.scene != null:
			found.append(room)
	return found


## What the picture of `thing` is called, without its folder and `@2x.png`.
func _picture(thing: Sprite2D) -> String:
	return NearPicture.file_of(thing.texture).get_file().trim_suffix("@2x.png")


func test_what_lies_there_is_baked_into_the_floor_and_inside_the_room() -> void:
	check(_rooms().size() >= 2, "the gardens' rooms are found")
	for room in _rooms():
		var layout: Node = own(room.build())
		var lying := layout.get_node(NodePath(BakeScript.LYING)) as Node2D
		GroundArtScript.wear_now(layout, _registry)
		check(BakeScript.bakeable(layout), "%s: its floor bakes" % room.id)
		check_equal(BakeScript.lying(layout).size(), lying.get_child_count(), "%s: all that lies there with it" % room.id)
		check_equal(lying.z_index, RoomBase.FLOOR_Z, "%s: at the floor's own height" % room.id)


func test_the_rake_leaves_its_lines_on_the_gravel_alone() -> void:
	for room in _rooms():
		var gravel: Array[Rect2] = []
		for area: Dictionary in (room.ground_shape as JSON).data["areas"]:
			if area["ground"] == "raked_gravel":
				var points: Array = area["points"]
				var box := Rect2(Vector2(points[0][0], points[0][1]), Vector2.ZERO)
				for point: Array in points:
					box = box.expand(Vector2(point[0], point[1]))
				gravel.append(box)
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			if _picture(thing).begins_with("rake"):
				var at: Rect2 = thing.transform * thing.get_rect()
				check(gravel.any(func(walk: Rect2) -> bool: return walk.encloses(at)), "%s: %s at %s lies on gravel" % [room.id, thing.name, at])


## No shade nor light falls, and nothing grows, on the void beside the floor: the bake keeps it on (`FloorBake.ON_FLOOR`).
func test_every_shade_and_light_stays_on_the_floor() -> void:
	for room in _rooms():
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			var falls: bool = FALLS.any(func(begins: String) -> bool: return _picture(thing).begins_with(begins))
			check_equal(thing.is_in_group(BakeScript.ON_FLOOR), falls, "%s: %s" % [room.id, thing.name])


## Decided 2026-12-25 (docs/milestones/castle-gardens.md, "Rooms"): one small untidy thing in each room, since nobody has kept the garden since the
## Shears was thrown out; and no two rooms with one outline.
func test_every_room_is_a_little_forgotten_and_has_an_outline_of_its_own() -> void:
	var outlines: Dictionary[String, StringName] = {}
	for room in _rooms():
		if room.kinds.is_empty() or room.id == &"gardens_trial":
			continue
		var untidy: bool = room.places().placed_of(PropBase).any(func(prop: Resource) -> bool: return (prop as PropBase).id == &"hedge_ladder")
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			untidy = untidy or UNTIDY.has(_picture(thing))
		check(untidy, "%s: something lies as it was left" % room.id)
		var shape: Dictionary = (room.ground_shape as JSON).data
		# (A hall in a frame has no points of its own: its size and its frame say how it runs.)
		var outline: String = str(shape["outlines"][0]["points"]) if shape.has("outlines") else str([shape["size"], shape["frame"]])
		check(not outlines.has(outline), "%s: an outline of its own, not %s's" % [room.id, outlines.get(outline, &"")])
		outlines[outline] = room.id


## What was left lying is seen and lies on the ground, however the room is mirrored: no pixel of it over the void,
## and most of it clear of what stands before it (it moves by its middle, a prop by its feet).
func test_what_was_left_lying_lies_on_the_floor_in_sight() -> void:
	for room in _rooms():
		var layout: Node = own(room.build())
		var floor_image: Image = (layout.get_node("Floor") as Sprite2D).texture.get_image()
		var size: Vector2 = PieceShape.of_room(room).size
		var shape: PieceShape = PieceShape.of_room(room)
		for thing: Sprite2D in BakeScript.lying(layout):
			if not UNTIDY.has(_picture(thing)):
				continue
			var image: Image = _image(thing.texture)
			for mirror in PieceShape.MIRRORINGS:
				var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, size)
				var corner: Vector2 = shape.flip_rect(Rect2(thing.position, Vector2.ZERO), mirror).position - Vector2(image.get_size()) * 0.25
				var drawn: int = 0
				var off: int = 0
				var hidden: int = 0
				for y in range(0, image.get_height(), 2):
					for x in range(0, image.get_width(), 2):
						if image.get_pixel(x, y).a == 0.0:
							continue
						drawn += 1
						var at: Vector2 = corner + Vector2(x, y) * 0.5
						var on: Vector2 = shape.flip_rect(Rect2(at, Vector2.ZERO), mirror).position
						if not Rect2(Vector2.ZERO, size - Vector2.ONE).has_point(on) or floor_image.get_pixelv(Vector2i(on)).a == 0.0:
							off += 1
						hidden += int(_is_behind(places, at))
				check_equal(off, 0, "%s, mirrored %d: no pixel of %s over the void (of %d)" % [room.id, mirror, thing.name, drawn])
				check(hidden * 3 < drawn, "%s, mirrored %d: %s is seen, %d of %d hidden" % [room.id, mirror, thing.name, hidden, drawn])


## True when a prop of `places` is drawn over `at`, in the look it starts in.
func _is_behind(places: RoomPlaces, at: Vector2) -> bool:
	for i in places.placed.size():
		var prop := places.placed[i] as PropBase
		if prop == null:
			continue
		for layer: PropLayer in prop.looks[0].layers:
			if layer.drawn != PropLayer.Drawn.AMONG_BODIES or layer.texture == null:
				continue
			var image: Image = _image(layer.texture)
			var wide: int = image.get_width() / layer.frames
			var pixel := Vector2i((at - places.placed_at[i] - layer.offset) * 2.0 + Vector2(wide * 0.5, image.get_height()))
			if Rect2i(0, 0, wide, image.get_height()).has_point(pixel) and image.get_pixelv(pixel).a > 0.0:
				return true
	return false


## Each special, treasure and secret room fits wherever the graveyard's of its kind does: its size and its doorways.
func test_its_rooms_fit_where_the_graveyards_do() -> void:
	for kind: StringName in [&"rest", &"fountain", &"shop", &"spellmerger", &"challenge", &"treasure", &"secret"]:
		check_equal(_doorways(BIOME, kind), _doorways(&"graveyard", kind), "the '%s' rooms" % kind)


func _doorways(biome: StringName, kind: StringName) -> Array[String]:
	var out: Array[String] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != biome or not room.hosts(kind):
			continue
		var sockets: Array = Array(room.places().socket_at)
		sockets.sort()
		out.append("%s %s" % [PieceShape.of_room(room).size, sockets])
	out.sort()
	return out


## Every way a room is laid (`PieceShape.MIRRORINGS`): the sun never turns, so what lies clear one way may not another.
## Two baked pictures over each other would darken the ground, or draw the rake's lines, twice, and so would a
## hedge's live shade (`CastShade`) over a baked one.
func test_no_shade_and_no_rakes_lines_lie_over_another() -> void:
	for room in _rooms():
		var lying: Array[Sprite2D] = BakeScript.lying(own(room.build()))
		var places: RoomPlaces = room.places()
		var shape: PieceShape = PieceShape.of_room(room)
		for mirror in PieceShape.MIRRORINGS:
			for kind: String in ["shade_", "rake"]:
				var taken: Dictionary[Vector2i, String] = {}
				var twice: Dictionary[String, int] = {}
				if kind == "shade_":
					_take_live_shades(places.placed_in(Vector2.ZERO, mirror, shape.size), shape.size, taken)
				for thing: Sprite2D in lying:
					if not _picture(thing).begins_with(kind):
						continue
					var image: Image = _image(thing.texture)
					# A mirrored piece moves what lies by its picture's middle and never flips it.
					var corner := Vector2i(shape.flip_rect(Rect2(thing.position, Vector2.ZERO), mirror).position * 2.0) - image.get_size() / 2
					for y in image.get_height():
						for x in image.get_width():
							if image.get_pixel(x, y).a == 0.0:
								continue
							var at: Vector2i = corner + Vector2i(x, y)
							if taken.has(at):
								var pair: String = "%s over %s" % [thing.name, taken[at]]
								twice[pair] = twice.get(pair, 0) + 1
							taken[at] = thing.name
				check_equal(twice, {} as Dictionary[String, int], "%s, mirrored %d: each %s alone on its ground" % [room.id, mirror, kind])


## The art pixels (half a unit each) the tall hedges of `places` shade put into `taken`.
func _take_live_shades(places: RoomPlaces, size: Vector2, taken: Dictionary[Vector2i, String]) -> void:
	var grounds: Array[Rect2] = []
	var heights := PackedFloat32Array()
	for i in places.placed.size():
		var prop := places.placed[i] as PropBase
		var state: StringName = places.starts_in(i)
		if prop != null and state == &"" and prop.states != null:
			state = prop.states.list[0].state_id
		if prop != null and prop.look_of(state) != null and prop.look_of(state).casts > 0.0:
			grounds.append(Rect2(places.placed_at[i] + prop.ground_rect().position, prop.ground_rect().size))
			heights.append(prop.look_of(state).casts)
	var pieces: PackedVector2Array = CastShadesScript.pieces(grounds, heights)
	for at in range(0, pieces.size(), 4):
		# Upright bands (`CastShades.pieces`): along each row of pixels, from its left edge to its right.
		for y in range(ceili(pieces[at].y * 2.0 - 0.5), ceili(pieces[at + 2].y * 2.0 - 0.5)):
			var share: float = inverse_lerp(pieces[at].y, pieces[at + 2].y, (y + 0.5) * 0.5)
			var from: float = lerpf(pieces[at].x, pieces[at + 3].x, share)
			var to: float = lerpf(pieces[at + 1].x, pieces[at + 2].x, share)
			for x in range(ceili(from * 2.0 - 0.5), ceili(to * 2.0 - 0.5)):
				taken[Vector2i(x, y)] = "a live shade"


var _images: Dictionary[Texture2D, Image] = {}


## The picture of `texture`, read once.
func _image(texture: Texture2D) -> Image:
	if not _images.has(texture):
		_images[texture] = (load(NearPicture.file_of(texture)) as Texture2D).get_image()
	return _images[texture]


func test_every_shade_starts_at_what_casts_it_and_everything_that_stands_casts_one() -> void:
	for room in _rooms():
		var places: RoomPlaces = room.places()
		var props: Array[Resource] = places.placed_of(PropBase)
		var at: PackedVector2Array = places.placed_at_of(PropBase)
		var casting: Dictionary[int, int] = {}
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			var picture: String = _picture(thing)
			if not picture.begins_with("shade_"):
				continue
			var id: StringName = SHADES.get(picture, &"")
			var rank: int = RANKS.get(picture, 1)
			for k in rank:
				var foot: Vector2 = thing.position + Vector2((k - (rank - 1) * 0.5) * RANK, 0.0)
				var found: int = -1
				for i in props.size():
					if _lamp_or(props[i] as PropBase) == id and at[i].distance_to(foot) < 1.0:
						found = i
				check(found >= 0, "%s: a %s stands where %s starts, at %s" % [room.id, id, picture, foot])
				casting[found] = casting.get(found, 0) + 1
		for i in props.size():
			if SHADES.values().has(_lamp_or(props[i] as PropBase)):
				check_equal(casting.get(i, 0), 1, "%s: the %s at %s casts one shade" % [room.id, (props[i] as PropBase).id, at[i]])


## What `prop` is, a dead lamp being a lamp.
func _lamp_or(prop: PropBase) -> StringName:
	return &"garden_lamp" if prop.id == DEAD_LAMP else prop.id


## The owner's picks of 2026-12-25 (docs/milestones/castle-gardens.md, "He is watching"): the castle's lit windows lie
## in every room, he stands in one of them at most and not in every room, and every room has its neglected corner.
func test_the_windows_lie_in_every_room_and_he_stands_in_some() -> void:
	var watched: int = 0
	var rooms: Array[RoomBase] = _rooms()
	var corners: Dictionary[String, StringName] = {}
	for room in rooms:
		var windows: int = 0
		var his: int = 0
		var wild: Array[Rect2] = []
		var pieces: String = ""
		var deep: int = 0
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			windows += int(_picture(thing).begins_with("window_"))
			if _picture(thing).begins_with("thicket"):
				var size: Vector2 = thing.get_rect().size * thing.scale
				wild.append(Rect2(thing.position - size * 0.5, size))
				pieces += "%s %s, " % [_picture(thing), thing.position - (wild[0].get_center())]
				deep += int(_picture(thing).begins_with("thicket_deep"))
			his += int(HIS_WINDOWS.has(_picture(thing)))
			check_equal(thing.is_in_group(WatchersScript.WINDOW), HIS_WINDOWS.has(_picture(thing)), "%s: he is stood in %s" % [room.id, thing.name])
		check(windows > 0, "%s: the castle's windows lie in it" % room.id)
		check(his <= 1, "%s: he stands in one window at most (%d)" % [room.id, his])
		check_equal(deep, 1, "%s: one neglected corner" % room.id)
		check(wild.size() >= 3 and _is_one_patch(wild), "%s: it creeps out of its corner in pieces that touch (%d)" % [room.id, wild.size()])
		check(not corners.has(pieces), "%s: its corner has a shape of its own, not %s's" % [room.id, corners.get(pieces, &"")])
		corners[pieces] = room.id
		watched += his
	check(watched > 0 and watched * 2 < rooms.size(), "he is seen in some rooms, not in most (%d of %d)" % [watched, rooms.size()])


## Whether `pieces` all hang together, each touching another.
func _is_one_patch(pieces: Array[Rect2]) -> bool:
	var reached: Array[int] = [0]
	for from in reached:
		for i in pieces.size():
			if i not in reached and pieces[from].intersects(pieces[i]):
				reached.append(i)
	return reached.size() == pieces.size()


## Nothing grows across the window he stands in. (Every picture moves by its middle, so one way tells for all four.)
func test_a_thicket_leaves_his_window_alone() -> void:
	for room in _rooms():
		var his: Array[Rect2] = []
		var wild: Array[Rect2] = []
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			# A thicket's picture fades out in its outer eighth, and his window's sides lean in.
			var size: Vector2 = thing.get_rect().size * thing.scale * 0.75
			if HIS_WINDOWS.has(_picture(thing)):
				his.append(Rect2(thing.position - size * 0.5, size))
			elif _picture(thing).begins_with("thicket"):
				wild.append(Rect2(thing.position - size * 0.5, size))
		for window in his:
			for piece in wild:
				check(not window.intersects(piece), "%s: the thicket at %s is clear of his window" % [room.id, piece.get_center()])


## A thicket is only looks: it lies over no flower bed, whose edge must be seen, and at no doorway's landing, in every
## mirroring (it moves by its middle).
func test_a_thicket_hides_no_bed_and_no_doorway() -> void:
	for room in _rooms():
		var shape: PieceShape = PieceShape.of_room(room)
		var layout: Node = own(room.build())
		for mirror in PieceShape.MIRRORINGS:
			var laid: PieceShape = shape.mirrored(mirror)
			for thing: Sprite2D in BakeScript.lying(layout):
				if not _picture(thing).begins_with("thicket"):
					continue
				var size: Vector2 = thing.get_rect().size * thing.scale
				var middle: Vector2 = shape.flip_rect(Rect2(thing.position, Vector2.ZERO), mirror).position
				# Its picture fades out in its outer eighth.
				var grown := Rect2(middle - size * 0.375, size * 0.75)
				for field: Node in layout.find_children("Flowers*", "ReferenceRect", true, false):
					check(not grown.intersects(shape.flip_rect((field as Control).get_rect(), mirror)), "%s, mirrored %d: %s clear of %s" % [room.id, mirror, thing.name, field.name])
				for i in laid.sockets():
					check(not grown.has_point(laid.socket_at[i] - laid.way_of(i) * PieceShape.LANDING), "%s, mirrored %d: %s clear of doorway %d" % [room.id, mirror, thing.name, i])


## He is seen: no statue, hedge or lamp stands before more than HIDDEN of his window, however the room is laid.
func test_nothing_stands_before_his_window() -> void:
	for room in _rooms():
		var shape: PieceShape = PieceShape.of_room(room)
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			if not HIS_WINDOWS.has(_picture(thing)):
				continue
			var size: Vector2 = thing.get_rect().size * thing.scale
			for mirror in PieceShape.MIRRORINGS:
				var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, shape.size)
				# He stands in its middle, half as wide as the picture.
				var corner: Vector2 = shape.flip_rect(Rect2(thing.position, Vector2.ZERO), mirror).position - size * Vector2(0.25, 0.5)
				var hidden: int = 0
				var all: int = 0
				for y in range(2, int(size.y), 8):
					for x in range(2, int(size.x * 0.5), 8):
						all += 1
						hidden += int(_is_behind(places, corner + Vector2(x, y)))
				check(hidden <= all * HIDDEN, "%s, mirrored %d: he is seen, %d of %d hidden" % [room.id, mirror, hidden, all])


## The flowers grow in the room's cover cells, so a bed's picture lies on their grid: off it, bare soil shows on
## one side of the flowers and none on the other (the orchestrator, 2026-12-25). A room mirrors about its middle,
## so its size is whole cells too.
func test_the_flowers_grow_in_the_middle_of_their_beds() -> void:
	var beds: int = 0
	for room: RoomBase in _rooms():
		var layout: Node2D = own(room.scene.instantiate()) as Node2D
		var size: Vector2 = PieceShape.of_room(room).size
		check(size.posmod(float(CoverLayout.CELL)) == Vector2.ZERO, "%s is whole cells, mirrored too: %s" % [room.id, size])
		var fields: Array[Rect2] = []
		for field: Node in layout.find_children("Flowers*", "ReferenceRect", true, false):
			fields.append((field as Control).get_rect())
		var pictures: int = 0
		for thing: Node in layout.find_children("Bed*", "Sprite2D", true, false):
			pictures += 1
			var bed := thing as Sprite2D
			var soil := Rect2(bed.position - bed.get_rect().size * bed.scale * 0.5, bed.get_rect().size * bed.scale)
			var grown: Array[Rect2] = fields.filter(func(field: Rect2) -> bool: return field.get_center() == bed.position)
			check(grown.size() == 1, "%s: %s at %s has its flowers about its middle" % [room.id, bed.name, bed.position])
			for field: Rect2 in grown:
				check(field.position.posmod(float(CoverLayout.CELL)) == Vector2.ZERO and field.size.posmod(float(CoverLayout.CELL)) == Vector2.ZERO, "%s: %s's flowers lie on the cells' grid: %s" % [room.id, bed.name, field])
				check(soil.encloses(field), "%s: %s's flowers grow in it" % [room.id, bed.name])
		check(pictures == fields.size(), "%s: a picture for each bed's flowers" % room.id)
		beds += pictures
	check(beds > 20, "the beds are found (%d)" % beds)


## Nobody starts inside a lamp, a bush or a hedge: every spawn and every enemy placed stands `CLEAR` or
## more from what stands there.
func test_nobody_starts_inside_what_stands_there() -> void:
	for room in _rooms():
		var places: RoomPlaces = room.places()
		var starts: PackedVector2Array = places.placed_at_of(EnemyBase)
		for spot in own(room.build()).find_children("*", "Marker2D", true, false):
			if spot.get_parent().name.ends_with("Spawns"):
				starts.append((spot as Marker2D).position)
		check(starts.size() > 0, "%s: somebody starts in it" % room.id)
		var props: Array[Resource] = places.placed_of(PropBase)
		var at: PackedVector2Array = places.placed_at_of(PropBase)
		for i in props.size():
			var ground: Rect2 = (props[i] as PropBase).ground_rect()
			ground.position += at[i]
			for start in starts:
				check(not ground.grow(CLEAR).has_point(start), "%s: %s starts clear of the %s at %s" % [room.id, start, (props[i] as PropBase).id, at[i]])


func test_a_hedge_of_any_length_is_one_kind_of_hedge() -> void:
	var first := _registry.get_resource(&"props", HEDGES[0]) as PropBase
	for id in HEDGES:
		var hedge := _registry.get_resource(&"props", id) as PropBase
		check(hedge.states == first.states, "%s: tall and cut as every hedge" % id)
		check(hedge.invincible, "%s: only the Shears cuts it" % id)
		check_equal(hedge.hit_height, first.hit_height, "%s: met as high" % id)
		check_equal(hedge.size.y, hedge.ground_rect().size.y + hedge.hit_height, "%s: met whole, its ground and as high as a shot flies" % id)
		check_equal(hedge.size.x, hedge.ground_rect().size.x, "%s: as wide as its ground" % id)


## Only the Shears cuts a hedge: with all of them tall, each doorway's landing, each foe's place and each player's
## is reached on foot from the first player's, however the room is laid.
func test_every_room_is_walked_through() -> void:
	for room in _rooms():
		var shape: PieceShape = PieceShape.of_room(room)
		for mirror in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, shape.size)
			var laid: PieceShape = shape.mirrored(mirror)
			var solid: Array[Rect2] = laid.walls + laid.holes
			for i in places.placed.size():
				var prop := places.placed[i] as PropBase
				if prop != null and prop.ground_rect().has_area():
					solid.append(Rect2(places.placed_at[i] + prop.ground_rect().position, prop.ground_rect().size))
			var reached: Dictionary[Vector2i, bool] = _walked(solid, places.player_spawns[0], shape.size)
			var wanted: PackedVector2Array = places.enemy_spawns + places.player_spawns
			for socket in laid.sockets():
				wanted.append(laid.socket_at[socket] - laid.way_of(socket) * PieceShape.LANDING)
			for at: Vector2 in wanted:
				check(reached.has(Vector2i(at / CELL)), "%s, mirrored %d: %s is walked to" % [room.id, mirror, at])


## The cells of `size` a body gets to from `from` past the `solid` rectangles.
func _walked(solid: Array[Rect2], from: Vector2, size: Vector2) -> Dictionary[Vector2i, bool]:
	var shut: Dictionary[Vector2i, bool] = {}
	for rect: Rect2 in solid:
		var grown: Rect2 = rect.grow(HALF_BODY)
		for x in range(floori(grown.position.x / CELL), ceili(grown.end.x / CELL)):
			for y in range(floori(grown.position.y / CELL), ceili(grown.end.y / CELL)):
				shut[Vector2i(x, y)] = true
	var reached: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = [Vector2i(from / CELL)]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		if shut.has(cell) or reached.has(cell) or not Rect2(Vector2.ZERO, size).has_point(Vector2(cell) * CELL):
			continue
		reached[cell] = true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(cell + step)
	return reached
