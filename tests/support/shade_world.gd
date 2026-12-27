extends RefCounted
## A small world for the long shades' tests: rooms with a low light, things that cast, and bodies of real sprites, with
## all that works their shades out (gameplay/feel/shade_rows.gd, body_shades.gd), as a frame of the game does.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const BodyShadesScript := preload("res://gameplay/feel/body_shades.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const STAFF: Texture2D = preload("res://content/props/iron_lantern/post@2x.png")
const STONE: Texture2D = preload("res://content/props/tombstone_ring/intact@2x.png")

var world: Fixture = null
var lit: LitShadesScript = LitShadesScript.new()
var worn: LitBodiesScript = LitBodiesScript.new()
var near: NearBodiesScript = NearBodiesScript.new()
var seen: ViewBoxesScript = ViewBoxesScript.new()
var shadows: BodyShadowsScript = BodyShadowsScript.new(0)
var layouts: Array[Node2D] = []
var now: float = 1.0
var _things: Array[Node] = []


func _init(root: Node) -> void:
	world = Fixture.new(root)
	CastShade.take_changed()
	root.add_child(lit)
	root.add_child(shadows)
	seen.set_one(Rect2(0, 0, 640, 360))


func free_all() -> void:
	worn.let_go()
	lit.free()
	shadows.free()
	for node: Variant in _things:
		if is_instance_valid(node):
			(node as Node).free()
	for layout: Node2D in layouts:
		layout.free()
	world.free_all()


## Room `number`, 400 by 300 at `at`, a light burning at each of `points` (none: an endless sky's, from straight north).
## (`way`: the way that sky's shades fall; `alike`: `ShadeLight.bodies_alike`; `flames`: `ShadeLight.flames`, see `flame`.)
func lay(number: int, at: Vector2, points: Array[Vector2], long: float = 2.0, way: Vector2 = Vector2.DOWN, alike: bool = false, flames: bool = false) -> void:
	var layout := Node2D.new()
	layouts.append(layout)
	layout.position = at
	var ground := Sprite2D.new()
	ground.name = String(PieceShape.GROUND_NODE)
	layout.add_child(ground)
	var shown := Node2D.new()
	shown.name = FloorBakeScript.SHOWN
	ground.add_child(shown)
	var body := StaticBody2D.new()
	ground.add_child(body)
	var side := CollisionShape2D.new()
	side.shape = RectangleShape2D.new()
	(side.shape as RectangleShape2D).size = Vector2(400, 8)
	side.position = Vector2(200, 296)
	body.add_child(side)
	for point in points:
		var marker := Marker2D.new()
		marker.position = point
		marker.add_to_group(ShadeLight.GROUP)
		layout.add_child(marker)
	var light := ShadeLight.new()
	light.long = long
	light.way = way
	light.bodies_alike = alike
	light.flames = flames
	var room := RoomBase.new()
	room.shade_light = light
	lit.lay(number, room, layout)


## A flame that burns over the ground at `at`, 50 px up. Free it: it is out.
func flame(at: Vector2, strength: float = 1.0, reach: float = 400.0) -> Marker2D:
	var spot := Marker2D.new()
	spot.position = at - Vector2(0, 50)
	LightSpot.mark(spot, reach, strength, 0.1, Color.WHITE)
	spot.set_meta(LightSpot.FOOT, Vector2(0, 50))
	lit.get_parent().add_child(spot)
	_things.append(spot)
	return spot


func thing(at: Vector2, height: float, art: Texture2D = null, below: float = 0.0) -> CastShade:
	var shade := CastShade.new()
	shade.ground = Rect2(-12, -8, 24, 8)
	shade.art = art
	shade.below = below
	shade.height = height
	shade.position = at
	lit.get_parent().add_child(shade)
	_things.append(shade)
	return shade


## A body that walks, its staff standing on its feet.
func body(at: Vector2, art: Texture2D = STAFF) -> Actor:
	var made: Actor = world.actor(at, [&"mover"])
	sprite(made, art)
	return made


func sprite(under: Node2D, art: Texture2D) -> Sprite2D:
	var drawn := Sprite2D.new()
	drawn.texture = art
	ArtDetail.fit(drawn)
	drawn.position = Vector2(0.0, -ArtDetail.size_of(art).y * 0.5)
	under.add_child(drawn)
	return drawn


## What comes before the shades' numbers, `delta` seconds on: the things' rows, the bodies near, their sprites and
## their small shadows.
func before(delta: float, long_shades: RowsScript = null) -> void:
	now += delta
	lit.step(delta)
	near.gather(world.table.view, seen)
	for n in 8:
		worn.step(world.table.view, near)
	shadows.long_shades = long_shades
	shadows.step_in(world.table, now, seen, null, near)


## `rows` a frame on, its slots `bodies`'.
func work(rows: RowsScript, bodies: BodyShadesScript, delta: float) -> void:
	bodies.step(world.table.view, near, seen, worn, shadows)
	rows.views = PackedVector4Array([Vector4(0, 0, 640, 360)])
	rows.rooms = lit.rooms.rows
	rows.thing_rows = lit.rows
	rows.thing_quads = lit.quads
	rows.thing_rooms = lit.room_of
	if lit.pictures.page != null:
		rows.pictures = lit.pictures.pixels()
		rows.pictures_wide = lit.pictures.page.get_width()
	rows.work(delta)


## How dark it is at the ground place `at`, `height` over it, for body `number` (0: none), as the shaders work it out for
## what stands, the light coming the way `way`.
static func dark_at(rows: RowsScript, at: Vector2, height: float, way: Vector2, number: int = 0) -> float:
	var was: PackedFloat32Array = rows.rows_was
	var cells: PackedByteArray = rows.cells_was
	rows.rows_was = rows.rows
	rows.cells_was = rows.cells
	var dark: float = rows._darkest_was(at.x, at.y, height, number, way.x, way.y)
	rows.rows_was = was
	rows.cells_was = cells
	return dark
