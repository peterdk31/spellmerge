extends "res://tests/support/suite.gd"
## Every boss's scene, by its points (gameplay/actor/README.md): what aims at a body goes for its `body_offset`,
## so that lies inside what can be hit (its `Hurtbox`).

const RegistryScript := preload("res://core/registry/registry.gd")


func test_what_aims_at_a_boss_aims_at_what_can_be_hit() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var looked: int = 0
	for res: Resource in registry.get_all(&"bosses"):
		var data := res as EnemyBase
		if data == null or data.scene == null:
			continue
		var body: Actor = own(data.scene.instantiate()) as Actor
		var hurt := body.get_node_or_null(^"Hurtbox") as Hurtbox
		check(hurt != null, "%s has a hurtbox" % data.id)
		if hurt == null:
			continue
		looked += 1
		var off: Vector2 = body.body_offset - hurt.offset
		var inside: bool = Rect2(-hurt.half(), hurt.size).has_point(off) if hurt.is_box() else off.length() <= hurt.radius
		check(inside, "%s: body_offset %s lies in its hurtbox round %s" % [data.id, body.body_offset, hurt.offset])
	check(looked >= 8, "every boss: %d" % looked)
