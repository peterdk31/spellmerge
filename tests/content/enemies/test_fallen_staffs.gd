extends "res://tests/support/suite.gd"
## The Fallen Staffs (graveyard GY7, docs/milestones/graveyard.md): broken staffs stuck in the ground
## that wake. Each rises from the ground, never walks, lights its eyes on the very picture of an
## ordinary stuck staff, and casts its element's cards about every two and a half seconds after half a
## second's wind-up. Each is in the graveyard's pool, and a seat that possesses one casts its staff.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const FALLEN: Array[EnemyBase] = [
	preload("res://content/enemies/fallen_fire/fallen_fire.tres"),
	preload("res://content/enemies/fallen_frost/fallen_frost.tres"),
	preload("res://content/enemies/fallen_storm/fallen_storm.tres"),
]
## The ordinary stuck staff each looks like.
const STUCK: Array[PropBase] = [
	preload("res://content/props/broken_crook_stuck/broken_crook_stuck.tres"),
	preload("res://content/props/broken_claw_stuck/broken_claw_stuck.tres"),
	preload("res://content/props/broken_ring_stuck/broken_ring_stuck.tres"),
]
const CARDS: Array[Array] = [
	[&"mirror", &"bigger", &"slow", &"fire", &"bolt"],
	[&"plus_two", &"bigger", &"slow", &"frost", &"bolt"],
	[&"nova", &"bigger", &"slow", &"lightning", &"bolt"],
]
## Bolts a cast sends: a mirrored pair, a fan of three, a ring of eight.
const BOLTS: Array[int] = [2, 3, 8]
## Seconds from one cast to the next, at least and at most.
const EVERY: Vector2 = Vector2(2.3, 2.8)


func test_each_holds_its_cards_and_stands_in_the_graveyards_pool() -> void:
	for i in FALLEN.size():
		var data: EnemyBase = FALLEN[i]
		check_equal(data.staffs.size(), 1, "%s: one staff" % data.id)
		check_equal(data.staffs[0].cards, Array(CARDS[i], TYPE_STRING_NAME, &"", null), "%s: its cards" % data.id)
		check_equal([data.max_health, data.move_speed], [20.0, 0.0], "%s: its health, and it stands still" % data.id)
		check_equal(data.staffs[0].staff.wind_up, 0.5, "%s: its wind-up" % data.id)
		check_equal(data.spawn_style, &"rise", "%s: it rises from the ground" % data.id)
		check_equal(data.biomes, [&"graveyard"] as Array[StringName], "%s: met in the graveyard alone" % data.id)


## A picture of its parts at rest is the prop's, pixel for pixel, as deep in the ground.
func test_each_looks_just_like_a_staff_stuck_in_the_ground() -> void:
	for i in FALLEN.size():
		var body: Node = own(FALLEN[i].scene.instantiate()) as Node
		var sprite := body.get_node(^"Sprite") as Sprite2D
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(sprite, parts)
		for part in parts:
			part.take_rest()
		var layer: PropLayer = STUCK[i].looks[0].layers[0]
		var prop: Image = layer.texture.get_image()
		prop.convert(Image.FORMAT_RGBA8)
		# The prop's middle over the feet, in the picture's art pixels from the body's sprite.
		var middle: Vector2 = Vector2(0.0, layer.offset.y - ArtDetail.size_of(layer.texture).y * 0.5) - sprite.position
		var corner := Vector2i(Vector2.ONE * PartsPicture.SIDE * 0.5 + middle * float(ArtDetail.DETAIL)) - prop.get_size() / 2
		var picture: Image = PartsPicture.of(sprite).get_image().get_region(Rect2i(corner, prop.get_size()))
		var apart: int = 0
		for y in prop.get_height():
			for x in prop.get_width():
				var one: Color = prop.get_pixel(x, y)
				var other: Color = picture.get_pixel(x, y)
				if one.a != other.a or (one.a > 0.0 and one != other):
					apart += 1
		check_equal(apart, 0, "%s: the picture of %s" % [FALLEN[i].id, STUCK[i].id])
		check_equal(picture.get_used_rect(), prop.get_used_rect(), "%s: whole" % FALLEN[i].id)


## It comes out of the ground folded over its break, gets up, and strains off the break as it winds up,
## its earth where it was; never in one jump.
func test_each_gets_up_out_of_its_mound_and_strains_off_its_break() -> void:
	for data in FALLEN:
		var world := AiFixture.new(root)
		world.players[0].set_local_place(Vector2(100.0, 0.0))
		var body: Actor = world.enemy(data.scene, data)
		var head := body.get_node(^"Sprite/Head") as MendedPart
		var foot := body.get_node(^"Sprite/Foot") as StaffPart
		var at: Transform2D = foot.transform
		world.run(body, 1)
		check(absf(rad_to_deg(head.rotation)) > absf(head.folded) * 0.6, "%s: folded over (%f)" % [data.id, rad_to_deg(head.rotation)])
		var before: Vector2 = Vector2(head.rotation, head.position.y)
		var most: float = 0.0
		var up: float = 0.0
		var upright: float = INF
		for step in 180:
			world.run(body, 1)
			most = maxf(most, rad_to_deg(absf(head.rotation - before.x)))
			up = maxf(up, head.rest_position.y - head.position.y)
			before = Vector2(head.rotation, head.position.y)
			if step > 20:
				upright = minf(upright, absf(head.fold))
		check(upright < 0.1, "%s: it is up (%f)" % [data.id, upright])
		check(up > head.lifts * 0.8, "%s: it strains off its break by %f px" % [data.id, up])
		# A fixture's step is a sixteenth of a second: under 8 degrees a drawn frame.
		check(most < 30.0, "%s: no jump: %f degrees in a step at most" % [data.id, most])
		check(foot.position == at.origin and foot.rotation == at.get_rotation(), "%s: its earth stays" % data.id)
		world.free_all()


func test_each_casts_its_bolts_at_its_pace_and_never_moves() -> void:
	for i in FALLEN.size():
		var world := AiFixture.new(root)
		var id: StringName = FALLEN[i].id
		world.players[0].set_local_place(Vector2(100.0, 0.0))
		var body: Actor = world.enemy(FALLEN[i].scene, FALLEN[i])
		var casts: Array[int] = []
		var sent: Array[int] = []
		var mana: float = body.caster.mana_of(0)
		var sprite := body.get_node(^"Sprite") as Sprite2D
		var rest: Vector2 = ArtDetail.draw_scale(sprite.texture)
		var moved: int = 0
		for step in 200:
			var before: int = world.projectiles.get_count()
			world.run(body, 1)
			if sprite.offset != Vector2.ZERO or not sprite.scale.is_equal_approx(rest):
				moved += 1
			if body.caster.mana_of(0) < mana:
				casts.append(step)
				sent.append(world.projectiles.get_count() - before)
			mana = body.caster.mana_of(0)
		check(casts.size() >= 4, "%s: it keeps casting: %s" % [id, casts])
		if casts.size() >= 4:
			var every: float = float(casts[3] - casts[1]) * 0.5 * AiFixture.STEP
			check(every >= EVERY.x and every <= EVERY.y, "%s: a cast every %.2f s" % [id, every])
			check_equal(sent[0], BOLTS[i], "%s: the bolts of a cast" % id)
		check_equal(body.position, Vector2.ZERO, "%s: it never moves" % id)
		check_equal(moved, 0, "%s: nor does its picture bob, push or stretch, casts included" % id)
		world.free_all()


func test_a_seat_that_possesses_one_casts_its_staff_from_where_it_stands() -> void:
	for data in FALLEN:
		var world := WizardFixture.new(root)
		world.projectiles.set_cap(512)
		var wizard: Actor = world.wizard(0)
		var body: Actor = world.add(_made(data, Vector2(0.0, 60.0)))
		Possession.begin(wizard, body, 3.0)
		check(body.controller == WizardFixture.controller(wizard), "%s: driven by the seat" % data.id)
		var mana: float = body.caster.mana_of(0)
		world.hold(0, &"move_right")
		world.hold(0, &"staff_1")
		var least: float = mana
		for step in 40:
			world.run(1)
			least = minf(least, body.caster.mana_of(0))
		check(least < mana, "%s: the seat's button casts its staff" % data.id)
		check_equal(body.position, Vector2(0.0, 60.0), "%s: and it stays where it stands" % data.id)
		world.free_all()


func _made(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	body.position = at
	return body
