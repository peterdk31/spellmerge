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


func test_each_looks_just_like_a_staff_stuck_in_the_ground() -> void:
	for i in FALLEN.size():
		var body: Node = own(FALLEN[i].scene.instantiate()) as Node
		var sprite := body.get_node(^"Sprite") as Sprite2D
		var layer: PropLayer = STUCK[i].looks[0].layers[0]
		check_equal(sprite.texture.get_image().get_data(), layer.texture.get_image().get_data(), "%s: the picture of %s" % [FALLEN[i].id, STUCK[i].id])
		var bottom: float = sprite.position.y + ArtDetail.size_of(sprite.texture).y * 0.5
		check_equal(bottom, layer.offset.y, "%s: as deep in the ground" % FALLEN[i].id)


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
