class_name CopyLook
extends ActorLook
## A copy of a caster's body (`Entities`' bodies' base look): the `Sprite` and its `Hat` copied when
## it is placed (`copy_look`), drawn by the shots' sprite shader part fallen apart in its caster's
## colour with a glow (`tint`), so it never reads as a second wizard; never see-through (the glow
## look, 2026-10-27). A copy of a living staff (a head sheet of `StaffLook.DIRECTIONS` columns)
## turns to the way its body aims, as the staff it copies does. A totem's look (`TotemLook`) is one,
## its staff copy whole on a carved post.
##
## The same copy, with no actor and out of the tree, is the stand-in of a swing or slam no staff
## holds (Feel's `stand_ins.gd`): it is never set up or stepped there, only copied and placed, and
## Feel's ghost batch draws it as this look's shader would.

## How far the copy has fallen apart (`shot_sprite.gdshader`'s dissolve) and how bright its glow is.
const DISSOLVE: float = 0.3
const GLOW: float = 0.6

var sprite: Sprite2D = null
var hat: Sprite2D = null

## Its own ask, an object's that is no Node, so a step may send it on the tick's thread
## (`copy_look`).
class Asks extends RefCounted:
	signal copy_asked(body: Node2D)

var _asks: Asks = Asks.new()


## The totem look of `body` (a totem actor), or null when it has none: what a stand-in of a carrier
## that poses itself (a swing, a slam, a javelin, a whip, a flail) the totem holds fades while it
## plays the animation for it (Feel's `stand_ins.gd`).
static func of(body: Node) -> CopyLook:
	if body == null or not is_instance_valid(body):
		return null
	for i in body.get_child_count():
		var look := body.get_child(i) as CopyLook
		if look != null:
			return look
	return null


func _init() -> void:
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.material = _material()
	add_child(sprite)
	hat = Sprite2D.new()
	hat.name = "Hat"
	hat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hat.material = _material()
	sprite.add_child(hat)


func step(_delta: float) -> void:
	if sprite.texture != null and sprite.hframes == StaffLook.DIRECTIONS:
		var column: int = StaffLook.direction_of(seen.aim)
		if sprite.frame_coords.x != column:
			sprite.frame_coords = Vector2i(column, sprite.frame_coords.y)


func _material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SPRITE_SHADER
	material.set_shader_parameter(&"core_override", Color.WHITE)
	material.set_shader_parameter(&"dissolve", DISSOLVE)
	material.set_shader_parameter(&"sprite_glow", GLOW)
	return material


## Turn the copy to `colour` (its caster's).
func tint(colour: Color) -> void:
	(sprite.material as ShaderMaterial).set_shader_parameter(&"dissolve_color", colour)
	(hat.material as ShaderMaterial).set_shader_parameter(&"dissolve_color", colour)


## How far the copy has fallen apart: DISSOLVE as a copy stands, 1 gone (a stand-in comes and
## goes by it, pixel by pixel).
func dissolve(amount: float) -> void:
	(sprite.material as ShaderMaterial).set_shader_parameter(&"dissolve", amount)
	(hat.material as ShaderMaterial).set_shader_parameter(&"dissolve", amount)


## With `on`, the copy is an echo of a staff (Feel's stand-ins, `StandInView.echo`): its own art and
## colours, whole, with no glow and no hat, so the look above it can make it see-through (a glow
## would draw its faded pixels as light); off, a copy's look again (`dissolve`, `glow` set after).
func as_echo(on: bool) -> void:
	_as_echo(sprite, on)
	_as_echo(hat, on)
	hat.visible = not on


static func _as_echo(part: Sprite2D, on: bool) -> void:
	var material: ShaderMaterial = part.material as ShaderMaterial
	material.set_shader_parameter(&"core_override", Color(0.0, 0.0, 0.0, 0.0) if on else Color.WHITE)
	if on:
		material.set_shader_parameter(&"dissolve", 0.0)
		material.set_shader_parameter(&"sprite_glow", 0.0)


## How bright the copy's glow is: GLOW as a copy stands.
func glow(amount: float) -> void:
	(sprite.material as ShaderMaterial).set_shader_parameter(&"sprite_glow", amount)
	(hat.material as ShaderMaterial).set_shader_parameter(&"sprite_glow", amount)


## Look like `body` does now (its `Sprite`, and a `Sprite/Hat` if it has one); plain when it has
## none. Asked in the Tick's steps (a totem placed by a cast), it is copied after them: `body` is a
## node in the tree, the main thread's to read (perf plan T4-11e), so the ask is heard as a view
## hears (`ViewLater`), before the totem's node joins the tree. Outside the steps, at once.
func copy_look(body: Node2D) -> void:
	if not ViewLater.hears(_asks.copy_asked, _copy_look):
		ViewLater.hear(_asks.copy_asked, _copy_look)
	_asks.copy_asked.emit(body)


func _copy_look(body: Node2D) -> void:
	if body != null and not is_instance_valid(body):
		body = null
	var from: Sprite2D = body.get_node_or_null("Sprite") as Sprite2D if body != null else null
	var own := CopyArt.of(from)
	if own != null:
		# A body that says itself what its copy looks like.
		_copy(sprite, own)
		sprite.position += from.position
		hat.texture = null
		return
	_copy(sprite, from)
	var store := from.get_node_or_null(^"Store") as StaffStore if from != null else null
	if store != null and store.whole != null:
		sprite.texture = store.whole
	if from != null and from.texture == null:
		# A body in loose parts: one picture of them all.
		sprite.texture = PartsPicture.of(from)
		ArtDetail.fit(sprite)
	_copy(hat, from.get_node_or_null("Hat") as Sprite2D if from != null else null)


func _copy(to: Sprite2D, from: Sprite2D) -> void:
	to.texture = from.texture if from != null else null
	if from == null:
		return
	to.hframes = from.hframes
	to.vframes = from.vframes
	to.frame = from.frame
	to.flip_h = from.flip_h
	to.position = from.position
	to.offset = from.offset
	to.centered = from.centered
	# At its art's size in the world (a 2x head at half: ArtDetail), not the body's stretch of the moment.
	ArtDetail.fit(to)
