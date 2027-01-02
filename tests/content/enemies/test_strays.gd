extends "res://tests/support/suite.gd"
## The strays (living staffs H5, docs/milestones/M2-living-staffs.md, "The strays"): the Cinder
## Rod (`ember_imp`), the Splinter, the Storm Fork, the Rime Crook, the Bone Scepter, the Spitter, the Tomb Cudgel,
## the beach's five (the Paddle, the Blowpipe, the Rain Stick, the Palm Crook and the Torch), the two that fly lying down (the Moth Rod
## and the Parasol) and the crypt's seven with a trick each (docs/milestones/crypt-enemies.md) are actors
## whose art is one 32 px body, or loose parts (`StaffPart`) as large; each wears the shared Face in a stray
## style (one eye on the Splinter, the Spitter and the Blowpipe), angry at rest, its eyes in its
## element's colour, and the face goes furious while it winds up; each has the telegraph parts;
## each staff compiles from player cards and its first cast is affordable on full mana; and they
## hop on their tips while they walk (the face goes with the body) and sway on them while they stand.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FakeSpells := preload("res://tests/gameplay/player/fixtures/fake_spells.gd")
const STRAYS: Array[EnemyBase] = [
	preload("res://content/enemies/ember_imp/ember_imp.tres"),
	preload("res://content/enemies/splinter/splinter.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
	preload("res://content/enemies/rime_crook/rime_crook.tres"),
	preload("res://content/enemies/bone_scepter/bone_scepter.tres"),
	preload("res://content/enemies/spitter/spitter.tres"),
	preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres"),
	preload("res://content/enemies/paddle/paddle.tres"),
	preload("res://content/enemies/blowpipe/blowpipe.tres"),
	preload("res://content/enemies/rain_stick/rain_stick.tres"),
	preload("res://content/enemies/moth_rod/moth_rod.tres"),
	preload("res://content/enemies/parasol/parasol.tres"),
	preload("res://content/enemies/palm_crook/palm_crook.tres"),
	preload("res://content/enemies/torch/torch.tres"),
	preload("res://content/enemies/hoar_stave/hoar_stave.tres"),
	preload("res://content/enemies/whirl_rod/whirl_rod.tres"),
	preload("res://content/enemies/root_stave/root_stave.tres"),
	preload("res://content/enemies/brand_stave/brand_stave.tres"),
	preload("res://content/enemies/tide_rod/tide_rod.tres"),
	preload("res://content/enemies/glare_rod/glare_rod.tres"),
	preload("res://content/enemies/twain_staff/twain_staff.tres"),
]
## Each stray's face style and eye glow (its element's light shade, docs/STYLE.md).
const STYLES: Array[Face.Style] = [Face.Style.STRAY, Face.Style.STRAY_ONE, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY_ONE, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY_ONE, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY, Face.Style.STRAY]
const GLOWS: Array[Color] = [
	Color(1, 0.635, 0.235, 1),
	Color(1, 0.635, 0.235, 1),
	Color(0.706, 0.91, 0.165, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(0.878, 0.541, 0.847, 1),
	Color(1, 0.953, 0.651, 1),
	Color(1, 0.953, 0.651, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(1, 0.635, 0.235, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(0.878, 0.541, 0.847, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(1, 0.953, 0.651, 1),
	Color(1, 0.635, 0.235, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(0.957, 0.945, 0.918, 1),
	Color(0.706, 0.91, 0.165, 1),
	Color(1, 0.635, 0.235, 1),
	Color(0.769, 0.965, 0.949, 1),
	Color(1, 0.953, 0.651, 1),
	Color(1, 0.635, 0.235, 1),
]
## The cards of each stray's staffs, staff by staff, in the same order. Four strays hold a second
## staff for a role (enemy AI L7, the owner's picks of 2026-11-27), and the Tomb Cudgel a small one
## to hop with (the owner, 2026-12-01).
const CARDS: Array[Array] = [
	[[&"fire", &"bolt"]],
	[[&"dash"], [&"katana"]],
	[[&"triple", &"lightning", &"bolt"], [&"wall"]],
	[[&"frost", &"bolt"], [&"frost", &"pull", &"bolt"]],
	[[&"on_hit", &"bolt", &"skyfall", &"void", &"bolt"], [&"dash"]],
	[[&"spray"]],
	[[&"on_expire", &"slow", &"reach", &"homing", &"leap", &"nova", &"slow", &"bolt"], [&"leap", &"leap"]],
	[[&"water", &"spray"], [&"overcharge", &"hammer"]],
	[[&"faster", &"sniper", &"bolt"]],
	[[&"on_expire", &"homing", &"water", &"lob", &"skyfall", &"plus_two", &"slow", &"water", &"bolt"]],
	[[&"slow", &"second_look", &"frost", &"bolt"]],
	[[&"storm", &"pulse"]],
	[[&"on_expire", &"bigger", &"hammer", &"nova", &"slow", &"bolt"]],
	[[&"bigger", &"fire", &"pool"]],
	[[&"totem", &"slow", &"frost", &"bolt"]],
	[[&"reach", &"bigger", &"saw"]],
	[[&"slow", &"burrow"]],
	[[&"fence", &"broadside", &"broadside", &"broadside", &"plus_two", &"slow", &"fire", &"bolt"]],
	[[&"on_expire", &"spill", &"water", &"lob", &"skyfall", &"slow", &"spill", &"lightning", &"bolt"]],
	[[&"pierce", &"pierce", &"bigger", &"beam"]],
	[[&"swap"]],
]
const FRAME: int = 32

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


func _face(body: Actor) -> Face:
	return body.get_node_or_null(^"Face") as Face


func test_each_stray_is_one_body_with_its_telegraph_parts() -> void:
	for data in STRAYS:
		var body: Node = own(data.scene.instantiate()) as Node
		var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(sprite, parts)
		check(sprite != null and (sprite.texture != null or not parts.is_empty()), "%s: a body sprite, or a body of parts" % data.id)
		if sprite != null and sprite.texture != null:
			check_equal(ArtDetail.size_of(sprite.texture), Vector2(FRAME, FRAME), "%s: one 32 px body (in world units; 64 art pixels at 2x)" % data.id)
		check(body.get_node_or_null(^"Telegraph") == null, "%s: no telegraph node: its lane is Feel's (docs/milestones/cast-timing.md, T6b)" % data.id)
		var look := body.get_node_or_null(^"CreatureLook")
		var face := body.get_node_or_null(^"Face")
		check(look != null and face != null and look.get_index() < face.get_index(), "%s: the body's look steps before the face" % data.id)


func test_each_stray_wears_an_angry_face_in_its_element() -> void:
	for i in STRAYS.size():
		var body: Actor = _world.enemy(STRAYS[i].scene, STRAYS[i], Vector2(-500.0, 0.0))
		var face := _face(body)
		check(face != null, "%s wears a Face" % STRAYS[i].id)
		if face == null:
			continue
		check_equal(face.style, STYLES[i], "%s: its eye style" % STRAYS[i].id)
		check_equal(face.resting_mood, Face.Mood.ANGRY, "%s: angry at rest" % STRAYS[i].id)
		check(face.glow.is_equal_approx(GLOWS[i]), "%s: eyes in its element's colour" % STRAYS[i].id)


func test_the_face_goes_furious_while_it_winds_up() -> void:
	var body: Actor = _world.imp_facing_player()
	var mind: AIController = AiFixture.ai(body)
	var steps: int = 0
	while not mind.is_telegraphing() and steps < 60:
		_world.run(body, 1)
		steps += 1
	check(mind.is_telegraphing(), "the Cinder Rod winds up")
	check_equal(_face(body).mood(), Face.Mood.FURIOUS, "and its brows go furious")


func test_each_staff_compiles_and_its_first_cast_is_affordable() -> void:
	for data in STRAYS:
		check(data.has_staffs(), "%s has a staff of cards" % data.id)
		if not data.has_staffs():
			continue
		check_equal(data.problems(), PackedStringArray(), "%s: its data is sound" % data.id)
		var body: Actor = _world.enemy(data.scene, data, Vector2(-500.0, 300.0))
		check(body.caster != null, "%s has a caster" % data.id)
		if body.caster == null:
			continue
		for index in data.staffs.size():
			var staff: StaffBase = data.staffs[index].staff
			check_equal(SpellValidator.check_staff(staff).size(), 0, "%s: staff %d is valid" % [data.id, index])
			check(body.caster.has_staff(index), "%s: staff %d compiles and casts" % [data.id, index])
			if body.caster.has_staff(index):
				var cost: float = body.caster.next_cast_mana(index)
				check(cost >= 0.0 and cost <= staff.max_mana, "%s: staff %d's first cast (%.1f mana) fits its pool (%.1f)" % [data.id, index, cost, staff.max_mana])


func test_each_stray_casts_the_cards_it_was_planned_with() -> void:
	for i in STRAYS.size():
		var held: Array = []
		for entry in STRAYS[i].staffs:
			var cards: Array = []
			for card in entry.cards:
				cards.append(card)
			held.append(cards)
		check_equal(held, CARDS[i], "%s: its staffs' cards" % STRAYS[i].id)


## Four players in the room: the Rime Crook, the Bone Scepter and the Spitter wind up, cast their
## spells (a frost bolt, a bolt and a void bolt falling where it hit, a spray) at the nearest of them and nobody waits (they are actors on the enemy team).
func test_the_new_strays_attack_four_players() -> void:
	for data in [STRAYS[3], STRAYS[4], STRAYS[5]]:
		var world := AiFixture.new(root, 4)
		for seat in 4:
			world.players[seat].set_local_place(Vector2(60.0 + 20.0 * seat, 10.0 * seat))
		var start: Array[Vector2] = []
		for player in world.players:
			start.append(player.position)
		var body: Actor = world.enemy(data.scene, data, Vector2.ZERO)
		var hits: Array[int] = []
		world.bus.hit_landed.connect(func(caster: int, _t: Node, _a: int, _p: Vector2, _k: StringName, _shot: int, _card: StringName) -> void: hits.append(caster))
		var casts: Array[int] = []
		world.bus.actor_cast.connect(func(actor_id: int, _actor: Node) -> void: casts.append(actor_id))
		var winded_up: bool = false
		var mind: AIController = AiFixture.ai(body)
		for step in 480:
			world.run_all(1)
			winded_up = winded_up or mind.is_telegraphing()
		check(winded_up, "%s: winds up against four players" % data.id)
		check(not casts.is_empty(), "%s: casts its staff (%d casts)" % [data.id, casts.size()])
		var moved: bool = false
		var hurt: bool = false
		for seat in 4:
			moved = moved or not world.players[seat].position.is_equal_approx(start[seat])
			hurt = hurt or world.players[seat].health.health < world.players[seat].health.max_health
		check(not hits.is_empty() or moved or hurt, "%s: its spell reaches a player (%d hits)" % [data.id, hits.size()])
		check(body.is_inside_tree() and not body.is_down(), "%s: stays a live actor" % data.id)
		world.free_all()



## The strays with a role (enemy AI L7) play both their staffs against a player, each the way its role
## means: the Splinter dashes in and swings; the Storm Fork, under fire, raises its wall; the Rime
## Crook, with a foe close, casts its frost pull by itself (Cast when Close) and is pulled in on its
## hit; the Bone Scepter, low and crowded, steps away with its dash. The AI picks the staff by what it
## casts (it never names a card), so this is the check that each role's staff gets played at all.
func test_the_role_strays_cast_their_second_staff() -> void:
	for data in [STRAYS[1], STRAYS[2], STRAYS[3], STRAYS[4]]:
		var world := AiFixture.new(root, 1)
		world.players[0].set_local_place(Vector2(90.0, 0.0))
		var body: Actor = world.enemy(data.scene, data, Vector2.ZERO)
		# Only the Storm Fork is shot at: its wall is a guard. The others see no shot, so nothing
		# but their role (the Bone Scepter's: low on health, a foe near) makes them cast.
		var shot_at: bool = data == STRAYS[2]
		if data == STRAYS[4]:
			body.health.health = body.health.max_health * 0.25
		var cast_at: Array[int] = []
		body.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: cast_at.append(at))
		var before: float = 0.0
		for step in 1200:
			if shot_at and step % 30 == 0:
				world.projectiles.spawn(world.players[0].id, body.position + Vector2(120.0, -12.0), Vector2(-200.0, 0.0), 2.0, 4.0, AiFixture.ProjectileManagerScript.ACTOR_LAYERS)
			before = body.position.distance_to(world.players[0].position)
			world.run_all(1)
			if cast_at.has(1):
				break
		check(cast_at.has(1), "%s: casts its second staff (%s) in a fight (casts by staff: %s)" % [data.id, data.staffs[1].cards, cast_at])
		if cast_at.has(1) and (data == STRAYS[3] or data == STRAYS[4]):
			world.run_all(40)
			var after: float = body.position.distance_to(world.players[0].position)
			if data == STRAYS[3]:
				check(after < before - 10.0, "the Rime Crook's frost pull pulls it in (%.0f to %.0f px)" % [before, after])
			else:
				check(after > before + 20.0, "the Bone Scepter's dash takes it away (%.0f to %.0f px)" % [before, after])
		world.free_all()

func test_strays_hop_while_walking_and_the_face_goes_with_them() -> void:
	var body: Actor = _world.imp(Vector2(-400.0, 0.0))
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var face := _face(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var highest: float = 0.0
	for i in 32:
		_world.run(body, 1)
		body.velocity = Vector2(40.0, 0.0)
		highest = maxf(highest, look.lift())
		# Its face stays on the place of its art it is drawn on, however the body leans and hops.
		var middle: Vector2 = face.position + face.anchor + face.middle_drawn()
		var on_art: Vector2 = (middle - Vector2(0.0, -14.0)) * float(ArtDetail.of(sprite.texture))
		var drawn: Vector2 = sprite.transform * on_art
		check(drawn.distance_to(middle + face.body_offset) < 0.75, "the face goes with the body (%s, %s)" % [drawn, middle + face.body_offset])
	check(highest >= look.manner.hop - 0.5, "walking, it hops %.0f px (got %.1f)" % [look.manner.hop, highest])
	highest = 0.0
	for i in 60:
		body.velocity = Vector2.ZERO
		look.step(AiFixture.STEP)
		if i < 28:
			continue
		highest = maxf(highest, look.lift())
	check(highest <= 0.01, "standing, it stays on its tip (got %.1f)" % highest)


func test_a_stray_plays_its_carriers_staff_animation() -> void:
	# A Bone Scepter with a slam: the slam's animation raises the staff, glowing, before it strikes,
	# as a wizard's does (ActorLook's pose, shared by every look).
	var slammer := StaffCards.new()
	slammer.staff = STRAYS[4].staffs[0].staff
	slammer.cards = [&"hammer"]
	var data := STRAYS[4].duplicate() as EnemyBase
	data.staffs = [slammer]
	var world := AiFixture.new(root, 1)
	world.players[0].set_local_place(Vector2(20.0, 0.0))
	var body: Actor = world.enemy(data.scene, data, Vector2.ZERO)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var glowed: bool = false
	var stretched: bool = false
	var highest: float = 0.0
	# Steps after it played with its glow or stretch still on the sprite (the look passes over the
	# animation's work while none plays and nothing is left to put back: `ActorLook.show_pose`).
	var lingered: int = 0
	for step in 480:
		world.run_all(1)
		glowed = glowed or look.is_glowing(sprite)
		# With none its scale is its art's (a 2x body at half: ArtDetail) and its own motion's.
		var rest: Vector2 = look.motion().stretch_drawn() * ArtDetail.draw_scale(sprite.texture)
		stretched = stretched or sprite.scale != rest
		highest = maxf(highest, look.lift())
		if look.pose_dir().is_zero_approx() and (look.is_glowing(sprite) or sprite.scale != rest):
			lingered += 1
	check(glowed, "its staff glowed while it cast")
	check(stretched, "and stretched the body")
	check(highest > CreatureLook.HOP_HEIGHT + 1.0, "and rose higher than a hop: %f" % highest)
	check_equal(lingered, 0, "nothing of it stays on the sprite once it is over")
	world.free_all()


## An animation that ends while it still stretches and lights the body (its strike cut short, a new
## cast) gives the sprite back the step after: the look passes over the animation's work only while
## nothing of it is left on the sprite (`ActorLook.show_pose`).
func test_a_stray_gives_its_sprite_back_when_its_animation_ends_stretched_and_glowing() -> void:
	var body: Actor = _world.enemy(STRAYS[0].scene, STRAYS[0], Vector2.ZERO)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var fake := FakeSpells.new()
	body.spells = fake
	look.step(AiFixture.STEP)
	check(not look.is_glowing(sprite) and sprite.scale == look.motion().stretch_drawn() * ArtDetail.draw_scale(sprite.texture), "at rest: no glow, no stretch but its own")
	# [aim, pose (turn, lift, push), glow, stretch], as the fake's poses read them.
	fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(0.0, 3.0, 0.0), 0.8, 0.5]
	look.step(AiFixture.STEP)
	check(look.is_glowing(sprite), "glowing while it plays")
	var rest: Vector2 = ArtDetail.draw_scale(sprite.texture)
	check(sprite.scale.x > rest.x, "stretched along its aim (%s)" % sprite.scale)
	fake.staff_poses.erase(body.id)
	look.step(AiFixture.STEP)
	check(not look.is_glowing(sprite) and sprite.material == null, "the glow given back the step it ends")
	check_equal(sprite.scale, look.motion().stretch_drawn() * rest, "and the stretch (back to its art's scale and its own motion's)")
	body.spells = null
	fake.free()
