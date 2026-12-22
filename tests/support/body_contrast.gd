extends RefCounted
## How clearly the bodies that fight in a biome stand out of a floor (test_template_art.gd, rule 6): for
## each foe and boss that lists the biome and each wizard's staff, the mean contrast of its art's pixels
## against the floor's colour (relative luminances, each + 0.05, the larger over the smaller; 1: none).
## Worked out from the art, so it needs no picture: with spell light off, and in a room's own light with
## its bodies lifted, as gameplay/feel/light_apply.gdshaderinc and body_lift.gd draw them where no lamp is.
## A body drawn by a shader of its own (a ghost) has no art to read and is left out.

## A light no body is lifted in and no floor darkened: spell light off.
const OFF: Array = [1.0, Color.WHITE, 1.0]
## Colours are counted in this many steps a channel.
const STEPS: int = 32

## Each body's colours by its id, and how many pixels have each.
var bodies: Dictionary[StringName, Dictionary] = {}
## How many of them are foes and bosses, and wizards' staffs.
var foes: int = 0
var staffs: int = 0


## The bodies of `biome` and the wizards' staffs, from `registry`.
func _init(registry: Object, biome: StringName) -> void:
	for folder: StringName in [&"enemies", &"bosses"]:
		for item: Resource in registry.call(&"get_all", folder):
			var foe := item as EnemyBase
			if foe != null and foe.biomes.has(biome):
				_add_scene(foe.id, foe.scene)
				foes += 1
	for item: Resource in registry.call(&"get_all", &"wizard"):
		var staff := item as StaffBase
		if staff != null and staff.head != null:
			_add(StringName("staff " + String(staff.id)), staff.head.get_image())
			staffs += 1


## The light `room` is drawn in, as `contrast` takes it.
static func light_of(room: RoomBase) -> Array:
	return [room.ambient, room.shade, room.body_lift]


## The mean contrast of the body `id` on a floor of the colour `ground` in `light`.
func contrast(id: StringName, ground: Color, light: Array) -> float:
	var under: float = _luminance(ground, light, 1.0)
	var total: float = 0.0
	var count: int = 0
	var colours: Dictionary = bodies[id]
	for key: Color in colours:
		var over: float = _luminance(key, light, light[2])
		total += maxf(over, under) / minf(over, under) * int(colours[key])
		count += int(colours[key])
	return total / float(count)


static func _luminance(art: Color, light: Array, lift: float) -> float:
	var shade: Color = light[1]
	var ambient: float = light[0]
	var seen := Color(minf(art.r * lift, 1.0) * shade.r * ambient, minf(art.g * lift, 1.0) * shade.g * ambient, minf(art.b * lift, 1.0) * shade.b * ambient).srgb_to_linear()
	return 0.2126 * seen.r + 0.7152 * seen.g + 0.0722 * seen.b + 0.05


func _add_scene(id: StringName, scene: PackedScene) -> void:
	var body: Node = scene.instantiate()
	for sprite: Sprite2D in body.find_children("*", "Sprite2D", true, false):
		if sprite.texture != null and sprite.visible:
			_add(id, sprite.texture.get_image())
	body.free()


func _add(id: StringName, art: Image) -> void:
	if art.is_compressed():
		art.decompress()
	var colours: Dictionary = bodies.get_or_add(id, {})
	for y in art.get_height():
		for x in art.get_width():
			var pixel: Color = art.get_pixel(x, y)
			if pixel.a > 0.5:
				var key := Color(snappedf(pixel.r, 1.0 / STEPS), snappedf(pixel.g, 1.0 / STEPS), snappedf(pixel.b, 1.0 / STEPS))
				colours[key] = int(colours.get(key, 0)) + 1
