extends "res://tests/support/suite.gd"
## The castle gardens' rooms (docs/milestones/castle-gardens.md, CG3), found by their biome: what lies there
## is baked into the floor, every shade starts at the thing that casts it, no two shades darken one place
## twice, nobody starts inside what stands there, and a hedge of any length is one kind of hedge. Each template's own rules are
## test_room_sockets.gd's, test_template_layout.gd's and test_template_art.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const CastShadesScript := preload("res://gameplay/feel/cast_shades.gd")
const BIOME: StringName = &"gardens"
const HEDGES: Array[StringName] = [&"hedge", &"hedge_wide", &"hedge_long"]
## Each shade picture and the prop it is of.
const SHADES: Dictionary[String, StringName] = {
	"shade_statue": &"garden_statue", "shade_lamp": &"garden_lamp", "shade_bush_cone": &"bush_cone", "shade_bush_balls": &"bush_balls",
}
## How far from what stands there a body starts, in pixels.
const CLEAR: float = 10.0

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
	return thing.texture.resource_path.get_file().trim_suffix("@2x.png")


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
				gravel.append(Rect2(Vector2(points[0][0], points[0][1]), Vector2(points[2][0] - points[0][0], points[2][1] - points[0][1])))
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			if _picture(thing).begins_with("rake"):
				var at: Rect2 = thing.transform * thing.get_rect()
				check(gravel.any(func(walk: Rect2) -> bool: return walk.encloses(at)), "%s: %s at %s lies on gravel" % [room.id, thing.name, at])


## Two of them over each other would darken the ground, or draw the rake's lines, twice.
func test_no_shade_and_no_rakes_lines_lie_over_another() -> void:
	for room in _rooms():
		var layout: Node = own(room.build())
		for kind: String in ["shade_", "rake"]:
			var taken: Dictionary[Vector2i, String] = {}
			var twice: Dictionary[String, int] = {}
			for thing: Sprite2D in BakeScript.lying(layout):
				if not _picture(thing).begins_with(kind):
					continue
				var image: Image = thing.texture.get_image()
				var corner := Vector2i(thing.position * 2.0) - image.get_size() / 2
				for y in image.get_height():
					for x in image.get_width():
						if image.get_pixel(x, y).a == 0.0:
							continue
						var at: Vector2i = corner + Vector2i(x, y)
						if taken.has(at):
							var pair: String = "%s over %s" % [thing.name, taken[at]]
							twice[pair] = twice.get(pair, 0) + 1
						taken[at] = thing.name
			check_equal(twice, {} as Dictionary[String, int], "%s: each %s alone on its ground" % [room.id, kind])


## A hedge's live shade (`CastShade`) darkens no ground a baked one already did.
func test_no_hedges_shade_lies_over_a_baked_one() -> void:
	for room in _rooms():
		var places: RoomPlaces = room.places()
		var props: Array[Resource] = places.placed_of(PropBase)
		var at: PackedVector2Array = places.placed_at_of(PropBase)
		var grounds: Array[Rect2] = []
		var heights := PackedFloat32Array()
		for i in props.size():
			var prop := props[i] as PropBase
			if prop.id in HEDGES:
				var ground: Rect2 = prop.ground_rect()
				grounds.append(Rect2(at[i] + ground.position, ground.size))
				heights.append(prop.look_of(&"tall").casts)
		var live: PackedVector2Array = CastShadesScript.pieces(grounds, heights)
		for thing: Sprite2D in BakeScript.lying(own(room.build())):
			if not _picture(thing).begins_with("shade_"):
				continue
			var image: Image = thing.texture.get_image()
			var twice: int = 0
			for y in range(0, image.get_height(), 2):
				for x in range(0, image.get_width(), 2):
					if image.get_pixel(x, y).a > 0.0:
						var point: Vector2 = thing.position + (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(image.get_size()) / 2.0) / 2.0
						for piece in range(0, live.size(), 4):
							if Geometry2D.is_point_in_polygon(point, live.slice(piece, piece + 4)):
								twice += 1
			check_equal(twice, 0, "%s: %s at %s lies clear of the hedges' shade" % [room.id, _picture(thing), thing.position])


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
			var found: int = -1
			for i in props.size():
				if (props[i] as PropBase).id == id and at[i].distance_to(thing.position) < 1.0:
					found = i
			check(found >= 0, "%s: a %s stands where %s starts, at %s" % [room.id, id, picture, thing.position])
			casting[found] = casting.get(found, 0) + 1
		for i in props.size():
			if SHADES.values().has((props[i] as PropBase).id):
				check_equal(casting.get(i, 0), 1, "%s: the %s at %s casts one shade" % [room.id, (props[i] as PropBase).id, at[i]])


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
