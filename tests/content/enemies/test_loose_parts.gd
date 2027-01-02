extends "res://tests/support/suite.gd"
## The enemies' bodies in loose parts (docs/milestones/enemy-looks.md): every ordinary enemy carries
## itself by a `StaffManner`; one drawn in parts has each part where tools/enemy_art.py drew it
## (its `places.json`; that they draw from its place's page: tests/core/test_shared_pages.gd), an elite's
## ring round the whole of it, a height to rise by, and is drawn about as wide as it is hit.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const Motion := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
## How much wider or narrower than what is hit a body in parts may be drawn (a share).
const WIDTH_SLACK: float = 0.35
## Where the middle of a body's cell is, from its feet.
const CELL_MIDDLE: Vector2 = Vector2(0.0, -14.0)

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


## The enemies whose look is a `CreatureLook` (the dummies are props) with loose parts, and those with a look
## of their own as an elite (`EnemyBase.elite_scene`) once more with that.
func _in_parts() -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for data in _enemies():
		if FileAccess.file_exists(_folder(data).path_join("places.json")):
			found.append(data)
		if data.elite_scene != null:
			var elite := data.duplicate() as EnemyBase
			elite.scene = data.elite_scene
			found.append(elite)
	return found


## The folder its scene and its parts' art are in.
static func _folder(data: EnemyBase) -> String:
	return data.scene.resource_path.get_base_dir()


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
	check(_in_parts().size() >= 7, "the Splinter, the Rime Crook and the graveyard's five at least")
	for data in _in_parts():
		var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_folder(data).path_join("places.json")))
		var body: Node = own(data.scene.instantiate()) as Node
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(body.get_node(^"Sprite") as Sprite2D, parts)
		var shown: Dictionary = {}
		for part in parts:
			if part is TurnedPart:
				# Held out before the body, a sheet of its own (the Pallbearer's slab).
				continue
			if part.texture.resource_path.get_base_dir() != _folder(data):
				# A thing of the place's own picture (what a Topiary lies in wait as).
				check(not part.stands(), "%s: %s, not its own art, is no part of its standing body" % [data.id, part.name])
				continue
			var art: String = part.texture.resource_path.get_file().trim_suffix("@2x.png")
			var place: Dictionary = places.get(art, {})
			check(not place.is_empty(), "%s: %s is one of its drawn parts" % [data.id, part.name])
			if place.is_empty():
				continue
			check_equal(part.offset, Vector2(place["offset"][0], place["offset"][1]), "%s: %s's picture on its pivot" % [data.id, part.name])
			check(part.use_parent_material, "%s: %s is flashed with the body (use_parent_material)" % [data.id, part.name])
			# The first that wears it: another of the same art, or one that grows out of the body, may be anywhere.
			if not shown.has(art) and not (part is StaffPart and (part as StaffPart).grows and not (part as StaffPart).fades):
				# A place is told from the middle of a body's cell, wherever its `Sprite` stands.
				var from: Vector2 = (part.get_parent() as Node2D).position - CELL_MIDDLE if part.get_parent().name == &"Sprite" else Vector2.ZERO
				check_equal(from + part.position, Vector2(place["position"][0], place["position"][1]), "%s: %s at its place" % [data.id, part.name])
			shown[art] = true
			if part is MomentPart:
				# What it wears for a bed's element is cut as its own is.
				for lent: Texture2D in (part as MomentPart).lent_art.values():
					var other: String = lent.resource_path.get_file().trim_suffix("@2x.png")
					check(places.has(other) and places[other] == place, "%s: %s is cut as %s is" % [data.id, other, art])
					shown[other] = true
		for art: String in places:
			check(shown.has(art), "%s: %s is worn" % [data.id, art])


## Whether it flies lying down: then its shaft trails out of what is hit of it, where its head is
## (tests/gameplay/actor/test_staff_flight.gd), and shut or with its wings up it is slim.
func _flies(body: Actor) -> bool:
	return (body.get_node(^"CreatureLook") as CreatureLook).motion().flight != null


func test_a_body_in_parts_is_as_wide_as_it_is_hit() -> void:
	for data in _in_parts():
		# Alone: in one heap they push each other about, and lean.
		if _world != null:
			_world.free_all()
		_world = Fixture.new(root, 1)
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		_world.run_all(30)
		if _flies(body):
			continue
		var look := body.get_node(^"CreatureLook") as CreatureLook
		var box := Rect2()
		for part in look.parts():
			# (Not the slab one holds before it.)
			if part.is_visible_in_tree() and not part is TurnedPart:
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


## What sits over a staff goes by how tall it is drawn, not by its hurt circle: its eyes stay clear.
func test_what_sits_over_it_clears_its_eyes() -> void:
	_world = Fixture.new(root, 1)
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var face := body.get_node(^"Face") as Face
		var eyes: float = -(face.position.y + face.anchor.y) * body.seen.size
		check(body.seen.drawn_tall > 0.0, "%s: its look tells how tall it is drawn" % data.id)
		check(body.seen_back.drawn_tall == body.seen.drawn_tall and body.seen_back.cast_look == body.seen.cast_look, "%s: both its view rows are told, as they trade places" % data.id)
		check(body.seen.top() >= maxf(eyes, body.seen.hurt_top()), "%s: its top (%.1f) is over its eyes (%.1f)" % [data.id, body.seen.top(), eyes])
		var number: float = body.place().y - body.damage_numbers.start_position().y
		check(number > eyes, "%s: its numbers start %.1f up, over its eyes" % [data.id, number])


## A tall staff's wind-up is drawn at its head, over its eyes, and goes with it as it leans; a short one's
## stays at its hand, and so does every cast.
func test_a_tall_staff_winds_up_at_its_head() -> void:
	_world = Fixture.new(root, 1)
	var tall: int = 0
	for data in _in_parts():
		# Alone: in one heap they push each other about, and lean.
		_world.free_all()
		_world = Fixture.new(root, 1)
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var look := body.get_node(^"CreatureLook") as CreatureLook
		var face := body.get_node(^"Face") as Face
		check_equal(body.aim_pivot(), body.place() + body.hand_offset, "%s: it casts from its hand" % data.id)
		if body.seen.drawn_tall < CreatureLook.TALL:
			check_equal(body.seen.cast_rise(), Vector2.ZERO, "%s: short, it winds up at its hand" % data.id)
			continue
		tall += 1
		var most: float = 0.0
		# (Its parts settle on their springs first.)
		_world.run_all(10)
		for i in 40:
			_world.run_all(1)
			var up: float = -(body.hand_offset + body.seen.cast_rise()).y
			var eyes: float = -(face.position.y + face.anchor.y + face.body_offset.y)
			most = maxf(most, absf(up - eyes))
			if up < eyes - 3.0 or up > body.seen.top() * 1.2 + 4.0:
				check(false, "%s: its wind-up is %.1f up, its eyes %.1f, its top %.1f" % [data.id, up, eyes, body.seen.top()])
				break
		check(look.motion() != null and most < 16.0, "%s: it goes with its head (%.1f px from its eyes at most)" % [data.id, most])
		# Knocked over, its head goes over with it, and so does its wind-up.
		look.motion().struck(Vector2.RIGHT)
		var from: Vector2 = body.seen.cast_rise()
		var farthest: float = 0.0
		for i in 20:
			_world.run_all(1)
			farthest = maxf(farthest, body.seen.cast_rise().distance_to(from))
		check(look.planted or farthest > 3.0, "%s: its wind-up goes over with it (%.1f px)" % [data.id, farthest])
	check(tall > 5, "most staffs are tall: %d" % tall)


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
		# What it holds out before itself (a `TurnedPart`) and what is there in some moments only wear none.
		var parts: Array[BodyPart] = (body.get_node(^"CreatureLook") as CreatureLook).parts().filter(func(part: BodyPart) -> bool: return part.stands() and not part is TurnedPart)
		check_equal(ring.stage(), EliteLook.STAGES, "%s: whole" % data.id)
		check_equal(ring.rings().size(), parts.size(), "%s: a ring a part" % data.id)
		check(ring.show_behind_parent, "%s: behind the body" % data.id)
		for i in parts.size():
			var worn: EliteLook.Ring = ring.rings()[i]
			check_equal(worn.visible, parts[i].is_visible_in_tree(), "%s: %s's shows with it" % [data.id, parts[i].name])
			check(worn.pixels.size() > 8, "%s: %s's ring has pixels" % [data.id, parts[i].name])
			var apart: float = worn.global_transform.origin.distance_to(parts[i].global_transform.origin)
			check(apart < 0.01 and is_equal_approx(worn.global_transform.get_rotation(), parts[i].global_transform.get_rotation()), "%s: %s's lies on it (%f px off)" % [data.id, parts[i].name, apart])


## What copies a body as one sprite (a totem's staff, a stand-in's) has a picture of the whole of it.
func test_a_copy_of_a_body_in_parts_is_a_picture_of_it() -> void:
	_world = Fixture.new(root, 1)
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var copy := own(CopyLook.new()) as CopyLook
		copy.copy_look(body)
		check(copy.sprite.texture != null, "%s: a picture" % data.id)
		if copy.sprite.texture == null:
			continue
		var image: Image = copy.sprite.texture.get_image()
		var used: Rect2i = image.get_used_rect()
		var hit: float = 2.0 * body.seen.hurt_radius() * float(ArtDetail.DETAIL)
		check((_flies(body) or used.size.x > hit * (1.0 - WIDTH_SLACK)) and used.size.y > hit, "%s: of all of it (%s)" % [data.id, used])
		# (Its square is wider than most for a body that reaches farther.)
		var tip: float = (used.end.y - image.get_height() * 0.5) / float(ArtDetail.DETAIL) + (body.get_node(^"Sprite") as Node2D).position.y
		check(tip < 4.0 and tip > -2.0, "%s: its tip at its feet (%s)" % [data.id, used])
		check_equal(copy.sprite.scale, Vector2(0.5, 0.5), "%s: at its art's size" % data.id)
		check_equal(StaffMorph.profile(copy.sprite).size(), StaffMorph.PROFILE_TEXELS, "%s: a stand-in's form reads its outline" % data.id)


## A warning gets clearer, never fainter: soon after it starts, and at its end, a wind-up is as bright as
## the flash of a look with no manner.
func test_a_wind_up_glows_as_bright_as_the_plain_flash() -> void:
	_world = Fixture.new(root, 1)
	for data in _enemies():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
		if look == null or look.manner == null:
			continue
		check(look.glows >= 0.5, "%s: its wind-up is seen" % data.id)
		look._glow_shown = 0.0
		for i in 60:
			look._glow_up(1.0 / 60.0, float(i) / 60.0)
			var shown: Color = look.sprite.modulate
			# (Pale art takes less of it, by its look's `glows`, and no less than half.)
			var plain: Color = Color.WHITE.lerp(CreatureLook.TELEGRAPH_COLOR if i < 55 else CreatureLook.TELEGRAPH_COLOR_LAST, look.glows)
			if i >= 6:
				check(shown.r >= plain.r and shown.g >= plain.g and shown.b >= plain.b, "%s, %d frames in: %s, the flash %s" % [data.id, i, shown, plain])


## Where `part` stands at rest, from its body's feet: through each part it hangs from.
func _rest_of(part: BodyPart) -> Transform2D:
	var rest := Transform2D(part.rest_rotation, part.rest_scale, 0.0, part.rest_position)
	var above := part.get_parent() as BodyPart
	return _rest_of(above) * rest if above != null else Transform2D(0.0, CELL_MIDDLE) * rest


## A face that rides a loose part (a skull) keeps to the place of its art it is drawn on, however far the
## part is thrown: its eyes stay in their sockets.
func test_a_face_stays_on_the_part_it_rides() -> void:
	_world = Fixture.new(root, 1)
	var seen_any: int = 0
	for data in _in_parts():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		_world.run_all(30)
		var look := body.get_node(^"CreatureLook") as CreatureLook
		var face := body.get_node(^"Face") as Face
		for part in look.parts():
			if not part.carries_face:
				continue
			seen_any += 1
			var middle: Vector2 = face.position + face.anchor + face.middle_drawn()
			var at_rest: Vector2 = _rest_of(part).affine_inverse() * middle
			var furthest: float = 0.0
			look.motion().struck(Vector2.LEFT)
			for i in 40:
				look.step(Fixture.STEP)
				var drawn: Vector2 = (body.global_transform.affine_inverse() * part.global_transform) * at_rest
				check(drawn.distance_to(middle + face.body_offset) < 0.05, "%s: its face on %s (%s, %s)" % [data.id, part.name, drawn, middle + face.body_offset])
				furthest = maxf(furthest, absf(part.global_rotation))
			check(furthest > 0.08, "%s: %s was thrown (%.2f rad)" % [data.id, part.name, furthest])
	check(seen_any >= 1, "the Bone Husk's skull at least")


## A body whips into its aim as its cast leaves, not as its wind-up begins (`Caster.cast_done` is sent at
## the press).
func test_a_body_whips_as_its_wind_up_ends_not_as_it_begins() -> void:
	for data: EnemyBase in [load("res://content/enemies/ember_imp/ember_imp.tres"), load("res://content/enemies/rime_crook/rime_crook.tres")]:
		_world = Fixture.new(root, 1)
		_world.players[0].health.protect(1.0e9)
		var body: Actor = _world.enemy(data.scene, data, Vector2(-90.0, 0.0))
		var look := body.get_node(^"CreatureLook") as CreatureLook
		var early: int = 0
		var ends: int = 0
		var whips: int = 0
		var before: int = 0
		var winding: bool = false
		var since: int = 0
		for i in 900:
			_world.run_all(1)
			var now: bool = look.seen.is_telegraphing()
			if now and not winding:
				before = look.motion().casts
			elif now and look.motion().casts != before:
				early += 1
			elif winding and not now:
				since = 4
				ends += 1
			if since > 0:
				since -= 1
				if since == 0 and look.motion().casts > before:
					whips += 1
			winding = now
		check(ends > 0, "%s: it winds up" % data.id)
		check_equal(early, 0, "%s: it does not whip while it winds up" % data.id)
		check(whips >= ends - 1, "%s: it whips as each cast leaves (%d of %d)" % [data.id, whips, ends])
		_world.free_all()
		_world = null


## A slow body is stepped every other step, its face with it, and one struck at the next.
func test_a_slow_body_waits_every_other_step() -> void:
	_world = Fixture.new(root, 1)
	var data := load("res://content/enemies/rime_crook/rime_crook.tres") as EnemyBase
	var body: Actor = data.scene.instantiate() as Actor
	body.data = data
	body.get_node(^"AIController").free()
	body.position = Vector2(-300.0, 0.0)
	_world.wire(body)
	root.add_child(body)
	own(body)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	for i in 90:
		look.step(1.0 / 60.0)
	check(look.motion().slow, "it stands")
	var steps: int = 0
	var began: float = look.motion().time
	for i in 60:
		var time: float = look.motion().time
		look.step(1.0 / 60.0)
		steps += 1 if look.motion().time != time else 0
	check(steps == 30, "stepped every other step (%d of 60)" % steps)
	check(absf(look.motion().time - began - 1.0) < 0.04, "and no time is lost (%f)" % (look.motion().time - began))
	look.motion().struck(Vector2.LEFT)
	var stood: float = look.motion().time
	look.step(1.0 / 60.0)
	check(look.motion().time > stood, "struck, it is stepped at once")
	# Struck as it waits: the step it waited is not lost.
	for i in 90:
		look.step(1.0 / 60.0)
	if look._owed == 0.0:
		look.step(1.0 / 60.0)
	check(look._owed > 0.0, "it waits")
	stood = look.motion().time
	look.motion().struck(Vector2.LEFT)
	look.step(1.0 / 60.0)
	check(absf(look.motion().time - stood - 2.0 / 60.0) < 0.001, "both steps are taken (%f)" % (look.motion().time - stood))


## The picture of a body in parts leaves their art as it is (a texture may hand out the very image it keeps).
func test_a_picture_of_parts_leaves_their_art_alone() -> void:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var art := ImageTexture.create_from_image(image)
	var sprite := own(Sprite2D.new()) as Sprite2D
	var part := StaffPart.new()
	part.texture = art
	sprite.add_child(part)
	part.take_rest()
	check(PartsPicture.of(sprite) != null, "a picture")
	check_equal(art.get_image().get_size(), Vector2i(16, 16), "the art is as large as it was")


## A wind-up broken before its end lets nothing go; one of a cast that left while nobody saw it neither.
func test_a_broken_wind_up_does_not_whip() -> void:
	_world = Fixture.new(root, 1)
	var data := load("res://content/enemies/ember_imp/ember_imp.tres") as EnemyBase
	var look := _world.enemy(data.scene, data, Vector2(-300.0, 0.0)).get_node(^"CreatureLook") as CreatureLook
	for ends: float in [0.5, 1.0]:
		var before: int = look.motion().casts
		look._pressed = true
		for i in 30:
			look._let_go(1.0 / 60.0, ends * float(i) / 30.0)
		look._let_go(1.0 / 60.0, -1.0)
		check_equal(look.motion().casts - before, 1 if ends == 1.0 else 0, "wound up to %.1f" % ends)
	# Its mind steps less often than its look: the last of its wind-up is seen twice.
	var held: int = look.motion().casts
	look._pressed = true
	for i in 10:
		for twice in 2:
			look._let_go(1.0 / 60.0, float(i) / 10.0)
	look._let_go(1.0 / 60.0, -1.0)
	check_equal(look.motion().casts, held + 1, "seen the same twice, it still lets go")
	var seen: int = look.motion().casts
	look._pressed = true
	look._let_go(0.5, -1.0)
	check_equal(look.motion().casts, seen, "long gone")


## A part worn mirrored is mirrored in the picture, and a body no look has set up yet is laid as it stands.
func test_a_picture_of_parts_mirrors_a_mirrored_part() -> void:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 8, 16), Color.RED)
	image.fill_rect(Rect2i(8, 0, 8, 16), Color.BLUE)
	var sprite := own(Sprite2D.new()) as Sprite2D
	var part := StaffPart.new()
	part.texture = ImageTexture.create_from_image(image)
	part.position = Vector2(20.0, 0.0)
	part.scale = Vector2(-1.0, 1.0)
	sprite.add_child(part)
	var picture: Image = PartsPicture.of(sprite).get_image()
	var at := Vector2i(PartsPicture.SIDE / 2 + 40, PartsPicture.SIDE / 2)
	check_equal(picture.get_pixelv(at + Vector2i(-6, 0)), Color.BLUE, "its right side is on its left")
	check_equal(picture.get_pixelv(at + Vector2i(6, 0)), Color.RED, "and its left on its right")
