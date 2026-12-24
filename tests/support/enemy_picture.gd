extends RefCounted
## One picture of an enemy, whatever its body is drawn in: its one sprite's art, or its loose parts as
## they rest, laid in one (`PartsPicture`). For a shot that stands a body of one sprite.


static func of(scene: PackedScene) -> Texture2D:
	var body: Node = scene.instantiate()
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	for part in parts:
		part.take_rest()
	var picture: Texture2D = sprite.texture if parts.is_empty() else PartsPicture.of(sprite)
	body.free()
	return picture
