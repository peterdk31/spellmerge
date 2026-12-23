extends "res://tests/support/suite.gd"
## The enemies' bodies in loose parts (docs/milestones/enemy-looks.md): every ordinary enemy carries
## itself by a `StaffManner`; one drawn in parts has each part where tools/enemy_art.py drew it
## (its `places.json`), all of them and its face on one texture page (one draw call), an elite's ring
## round the whole of it, a height to rise by, and is drawn about as wide as it is hit.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const Motion := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
## How much wider or narrower than what is hit a body in parts may be drawn (a share).
const WIDTH_SLACK: float = 0.35

var _world: Fixture = null


func after_each() -> void:
	if _world != null:
		_world.free_all()
		_world = null


func _enemies() -> Array[EnemyBase]:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var found: Array[EnemyBase] = []
	for item in registry.get_all(&"enemies"):
		var data := item as EnemyBase
		if data != null and not data.boss and data.scene != null:
			found.append(data)
	return found


## The enemies whose look is a `CreatureLook` (the dummies are props) with loose parts.
func _in_parts() -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for data in _enemies():
		if FileAccess.file_exists("res://content/enemies/%s/places.json" % data.id):
			found.append(data)
	return found


func test_every_ordinary_enemy_has_a_manner() -> void:
	var seen_any: int = 0
	for data in _enemies():
		var body: Node = own(data.scene.instantiate()) as Node
		var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
		if look == null or not (body.get_node_or_null(^"Face") is Face):
			continue
		seen_any += 1
		check(look.manner != null, "%s: a manner on its CreatureLook (content/enemies/manners/)" % data.id)
	check(seen_any >= 13, "%d enemies looked at" % seen_any)


func test_each_part_is_where_the_tool_drew_it() -> void:
	check(_in_parts().size() >= 2, "the Splinter and the Rime Crook at least")
	for data in _in_parts():
		var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/enemies/%s/places.json" % data.id))
		var body: Node = own(data.scene.instantiate()) as Node
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(body.get_node(^"Sprite") as Sprite2D, parts)
		var shown: Dictionary = {}
		for part in parts:
			var art: String = part.texture.resource_path.get_file().trim_suffix("@2x.png")
			var place: Dictionary = places.get(art, {})
			check(not place.is_empty(), "%s: %s is one of its drawn parts" % [data.id, part.name])
			if place.is_empty():
				continue
			check_equal(part.offset, Vector2(place["offset"][0], place["offset"][1]), "%s: %s's picture on its pivot" % [data.id, part.name])
			check(part.use_parent_material, "%s: %s is flashed with the body (use_parent_material)" % [data.id, part.name])
			if part.position == Vector2(place["position"][0], place["position"][1]):
				shown[art] = true
			check(not (part is StaffPart) or shown.has(art) or (part as StaffPart).grows or part.phase > 0.0, "%s: %s at its place" % [data.id, part.name])
		for art: String in places:
			check(parts.any(func(part: BodyPart) -> bool: return part.texture.resource_path.ends_with("/%s@2x.png" % art)), "%s: %s is worn" % [data.id, art])


func test_a_body_in_parts_is_one_page_and_as_wide_as_it_is_hit() -> void:
	_world = Fixture.new(root, 1)
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		_world.run_all(30)
		var look := body.get_node(^"CreatureLook") as CreatureLook
		var page: Texture2D = null
		var box := Rect2()
		for part in look.parts():
			var region := part.texture as AtlasTexture
			check(region != null, "%s: %s on a page" % [data.id, part.name])
			if region == null:
				continue
			check(page == null or region.atlas == page, "%s: %s on the others' page" % [data.id, part.name])
			page = region.atlas
			if part.is_visible_in_tree():
				var to_body: Transform2D = body.global_transform.affine_inverse() * part.global_transform
				var rect: Rect2 = to_body * part.get_rect()
				box = rect if not box.has_area() else box.merge(rect)
		var hit: float = 2.0 * body.seen.hurt_radius()
		check(box.size.x > hit * (1.0 - WIDTH_SLACK) and box.size.x < hit * (1.0 + WIDTH_SLACK), "%s: drawn %.1f px wide, hit %.1f px wide" % [data.id, box.size.x, hit])


func test_it_rises_by_its_whole_height() -> void:
	_world = Fixture.new(root, 1)
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var top: float = 0.0
		for part in (body.get_node(^"CreatureLook") as CreatureLook).parts():
			if part.is_visible_in_tree():
				top = minf(top, ((body.global_transform.affine_inverse() * part.global_transform) * part.get_rect()).position.y)
		check(Motion.body_height(body) >= -top, "%s: %f px, its art reaches %f up" % [data.id, Motion.body_height(body), -top])


func test_an_elite_in_parts_wears_a_ring_round_all_of_it() -> void:
	_world = Fixture.new(root, 1)
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var ring := EliteLook.new()
		body.add_child(ring)
		ring.setup(body)
		for i in 30:
			_world.run_all(1)
			ring.step(1.0 / 60.0)
		var parts: Array[BodyPart] = (body.get_node(^"CreatureLook") as CreatureLook).parts()
		check_equal(ring.stage(), EliteLook.STAGES, "%s: whole" % data.id)
		check_equal(ring.rings().size(), parts.size(), "%s: a ring a part" % data.id)
		check(ring.show_behind_parent, "%s: behind the body" % data.id)
		for i in parts.size():
			var worn: EliteLook.Ring = ring.rings()[i]
			check_equal(worn.visible, parts[i].is_visible_in_tree(), "%s: %s's shows with it" % [data.id, parts[i].name])
			check(worn.pixels.size() > 8, "%s: %s's ring has pixels" % [data.id, parts[i].name])
			var apart: float = worn.global_transform.origin.distance_to(parts[i].global_transform.origin)
			check(apart < 0.01 and is_equal_approx(worn.global_transform.get_rotation(), parts[i].global_transform.get_rotation()), "%s: %s's lies on it (%f px off)" % [data.id, parts[i].name, apart])
