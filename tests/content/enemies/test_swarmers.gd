extends "res://tests/support/suite.gd"
## The swarmers (the `swarmer` profile): the Crypt Mite and the Bone Husk are cheap strays, made for
## crowds. Each is an actor with one small body (loose parts, `StaffPart`), the stray Face and one
## short melee staff, a Swing
## with a telegraphed wind-up (the owner, 2026-12-14: no enemy hurts by touch, so the swing is their
## only attack). The mite is small, fast and dies to two plain bolts, its swing weak and quick
## (about 3 a hit); the husk is slow and tough, its swing slow and heavy (about 12). Touching either
## hurts nobody. Both die like any enemy (`enemy_died`).
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EnemyPicture := preload("res://tests/support/enemy_picture.gd")
const MiteData: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")
const HuskData: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const SwingData: Resource = preload("res://content/spells/carriers/katana/katana.tres")
const BoltData: Resource = preload("res://content/spells/carriers/bolt/bolt.tres")
## What each swing about deals (the touch it replaces: 3 and 12), as `damage_mult` x the Swing's damage.
const SWING_HIT: Dictionary = {&"crypt_mite": 3.0, &"bone_husk": 12.0}

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


func _swarmers() -> Array[EnemyBase]:
	return [MiteData, HuskData]


func test_each_has_its_own_id() -> void:
	check_equal(MiteData.id, &"crypt_mite", "the mite's id is its folder")
	check_equal(HuskData.id, &"bone_husk", "the husk's id is its folder")
	for data in _swarmers():
		check_equal(data.problems(), PackedStringArray(), "%s: its data is sound" % data.id)
		check_equal(data.staffs.size(), 1, "%s: one staff" % data.id)
		if data.staffs.size() == 1:
			check_equal(data.staffs[0].cards, [&"katana"] as Array[StringName], "%s: a short melee Swing" % data.id)
			check(data.staffs[0].staff.wind_up > 0.0, "%s: its swing is telegraphed by a wind-up" % data.id)
			check(is_equal_approx(_swing_hit(data), SWING_HIT[data.id]), "%s: its swing deals about its old touch (%.1f)" % [data.id, _swing_hit(data)])
		check_equal(data.contact_damage, 0, "%s: touching it hurts nobody" % data.id)


func test_each_is_a_cheap_body_with_a_stray_face() -> void:
	for data in _swarmers():
		var body: Node = own(data.scene.instantiate()) as Node
		var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(sprite, parts)
		check(sprite != null and (sprite.texture != null or not parts.is_empty()), "%s: a body sprite, or a body of parts" % data.id)
		check(parts.size() <= 4, "%s: few parts, for it comes in crowds (%d)" % [data.id, parts.size()])
		var drawn: Vector2 = Vector2(EnemyPicture.of(data.scene).get_image().get_used_rect().size) / float(ArtDetail.DETAIL)
		var hit: float = 2.0 * (body.get_node(^"Hurtbox") as Hurtbox).radius
		# A staff on its tip: about as wide as it is hit, and twice as high at most.
		check(drawn.x <= hit * 1.35 and drawn.y <= hit * 2.0, "%s: a small body, near the size it is hit at (%s, hit %.0f px wide)" % [data.id, drawn, hit])
		check(body.get_node_or_null(^"Caster") != null, "%s: a caster for its swing" % data.id)
		var look := body.get_node_or_null(^"CreatureLook")
		var face := body.get_node_or_null(^"Face") as Face
		check(look != null and face != null and look.get_index() < face.get_index(), "%s: the look steps before the face" % data.id)
		if face != null:
			check(face.style == Face.Style.STRAY or face.style == Face.Style.STRAY_ONE, "%s: a stray's eyes" % data.id)
			check_equal(face.resting_mood, Face.Mood.ANGRY, "%s: angry at rest" % data.id)
		# No more nodes than the Cinder Rod's scene: nothing per enemy that a crowd would multiply.
		check(_nodes_in_play(body) <= _nodes_in_play(own(ImpData.scene.instantiate()) as Node), "%s: no more nodes than the Cinder Rod" % data.id)


func test_the_mite_is_fast_and_fragile_the_husk_slow_and_tough() -> void:
	var bolt: int = int(BoltData.get("base_damage"))
	check(MiteData.max_health > 0 and MiteData.max_health <= bolt, "the mite dies to one plain bolt (%d health, a bolt does %d)" % [MiteData.max_health, bolt])
	check(MiteData.move_speed > ImpData.move_speed and HuskData.move_speed < ImpData.move_speed, "the mite outruns the Cinder Rod, the husk lags behind it")
	check(HuskData.max_health > ImpData.max_health, "the husk is tougher than the Cinder Rod")
	check(_swing_hit(HuskData) > _swing_hit(MiteData), "the husk hits harder than the mite")
	var mite_staff: StaffBase = MiteData.staffs[0].staff
	var husk_staff: StaffBase = HuskData.staffs[0].staff
	check(mite_staff.wind_up < husk_staff.wind_up and mite_staff.cooldown < husk_staff.cooldown, "the mite swings quick, the husk slow")
	var wizard_speed: float = _world.players[0].mover.speed
	check(MiteData.move_speed < wizard_speed, "a wizard still outruns the mite (%.0f < %.0f)" % [MiteData.move_speed, wizard_speed])


func test_each_chases_a_wizard_and_hits_it_in_reach_with_its_swing() -> void:
	for data in _swarmers():
		var world := AiFixture.new(root)
		var wizard: Actor = world.players[0]
		Actor.set_local_place_of(wizard, Vector2(60.0, 0.0))
		var body: Actor = world.enemy(data.scene, data, Vector2.ZERO)
		check(body.caster != null, "%s: a caster" % data.id)
		var hits: Array[float] = []
		world.bus.hit_landed.connect(func(caster: int, target: Node, amount: float, _at: Vector2, _kind: StringName, _shot: int, card: StringName) -> void:
			if caster == body.id and target == wizard and card == &"katana":
				hits.append(amount))
		var wound: bool = false
		var start: int = wizard.health.health
		for i in int(6.0 / AiFixture.STEP):
			world.run(body, 1)
			if AiFixture.ai(body).state == AIController.State.WINDUP and hits.is_empty():
				wound = true
		check(wound, "%s: winds up before its first hit (the telegraph)" % data.id)
		check(not hits.is_empty(), "%s: its swing hits the wizard in reach" % data.id)
		if not hits.is_empty():
			check(absf(hits[0] - SWING_HIT[data.id]) <= 1.0, "%s: a hit of about %.0f (%.1f)" % [data.id, SWING_HIT[data.id], hits[0]])
		check(wizard.health.health < start, "%s: the wizard is hurt (%d of %d left)" % [data.id, wizard.health.health, start])
		world.free_all()


func test_touching_either_hurts_nobody() -> void:
	for data in _swarmers():
		var world := AiFixture.new(root)
		var wizard: Actor = world.players[0]
		var body: Actor = world.enemy(data.scene, data, Vector2.ZERO)
		Actor.set_local_place_of(wizard, Vector2(2.0, 0.0))
		check_equal(body.contact.damage, 0, "%s: no contact damage" % data.id)
		var start: int = wizard.health.health
		# Only the systems step, never the body: it stands in the wizard and never swings.
		for i in int(2.0 / AiFixture.STEP):
			world.combat.step(AiFixture.STEP)
		check_equal(wizard.health.health, start, "%s: standing in it for two seconds costs nothing" % data.id)
		world.free_all()


## What a hit of this swarmer's swing deals: the Swing's damage times its staff's factor.
func _swing_hit(data: EnemyBase) -> float:
	return float(SwingData.get("base_damage")) * float(SwingData.get("foes_damage")) * data.staffs[0].staff.damage_mult


func test_each_dies_and_sends_enemy_died() -> void:
	for data in _swarmers():
		var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
		var died: Array[Node] = []
		_world.bus.enemy_died.connect(func(_killer: int, enemy: Node, _at: Vector2, _shot: int) -> void: died.append(enemy))
		var bolt: int = int(BoltData.get("base_damage"))
		var hits: int = ceili(float(data.max_health) / float(bolt))
		for i in hits:
			_world.combat.hit(_world.players[0].id, body, bolt)
		_world.run_all(1)
		check(died.has(body), "%s: dies to %d bolts and sends enemy_died" % [data.id, hits])


## The nodes a body of this scene has in play: its scene's, and the Footprint the actor adds when the
## scene has none (props W4: every actor stands on one).
func _nodes_in_play(body: Node) -> int:
	for child in body.get_children():
		if child is Footprint:
			return body.get_child_count()
	return body.get_child_count() + 1
