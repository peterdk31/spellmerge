extends "res://tests/support/suite.gd"
## The Tomb Cudgel (content/enemies/tomb_cudgel/; the owner, 2026-12-01: "a 'fat' staff that uses
## on_expire, slow, reach, leap, nova, point blank, bolt"): a fat, heavy stray whose one staff is
## that row, in that order. It compiles to one cast: a Leap made slow and far (the same way in more
## time, so a higher jump), and where it lands a Nova of Point Blank bolts, eight ways, each ending
## a few pixels out. Its telegraph is the leap's ring on the floor where it will land, through its
## wind-up and its whole time in the air. It is in the crypt's pool from the third row on.
##
## The fights here step at the game's own tick (`Tick.DT`), not the AI fixture's coarse step
## (`AiFixture.STEP`, 1/16 s): a Point Blank shot lives 0.05 s, so a step longer than that ends it
## before it can hit anything.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CUDGEL: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const HUSK: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const LEAP: CarrierCard = preload("res://content/spells/carriers/leap/leap.tres")
const BOLT: CarrierCard = preload("res://content/spells/carriers/bolt/bolt.tres")
const SLOW: ModifierBase = preload("res://content/spells/modifiers/slow/slow.tres")
const REACH: ModifierBase = preload("res://content/spells/modifiers/reach/reach.tres")
const NOVA: ModifierBase = preload("res://content/spells/modifiers/nova/nova.tres")
const POINT_BLANK: ModifierBase = preload("res://content/spells/modifiers/point_blank/point_blank.tres")
## The row the owner gave, in his order.
const ROW: Array[StringName] = [&"on_expire", &"slow", &"reach", &"leap", &"nova", &"point_blank", &"bolt"]

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


## The Tomb Cudgel in the fixture's world at `at`, playing by its own profile.
func _cudgel(at: Vector2 = Vector2.ZERO) -> Actor:
	var body: Actor = CUDGEL.scene.instantiate() as Actor
	AiFixture.ai(body).profile = CUDGEL.profile
	body.data = CUDGEL
	body.position = at
	_world.wire(body)
	root.add_child(body)
	body.ticking = false
	_world.enemies.append(body)
	return body


## One tick of the game's length: `AiFixture.run`'s order, at `Tick.DT`.
func _tick(body: Actor) -> void:
	body.step(Tick.DT)
	body.set_local_place(body.position + body.velocity * Tick.DT)
	_world.combat.step(Tick.DT)
	_world.projectiles.step(Tick.DT)
	_world.spells.call("step", Tick.DT)
	_world.board.step(Tick.DT)
	if _world.feel != null:
		_world.feel.call("step", Tick.DT)


## How far its leap takes it: the Leap card's distance, as far as Reach makes it.
func _jump() -> float:
	return LEAP.ray_length * REACH.reach_mult


## Its staff compiled as the game compiles it.
func _compiled() -> CompiledStaff:
	return _world.spells.call("compile_staff", CUDGEL.staffs[0].cards, CUDGEL.staffs[0].staff) as CompiledStaff


## One leap of a Tomb Cudgel at the origin, the player at `player_at` (and, with `flee`, walking
## away along +y from the moment it leaves the floor): when it first telegraphed, left the floor and
## landed (seconds; -1 never), where it landed, the hits on the player by card id, the hits on
## itself, the most shots alive at once after a tick (one that hits as it is cast is never counted), and whether a bolt hit while it was still in the air.
func _leap(player_at: Vector2, flee: float = 0.0) -> Dictionary:
	_world.players[0].set_local_place(player_at)
	var body: Actor = _cudgel()
	var mind: AIController = AiFixture.ai(body)
	var hits: Dictionary = {}
	var own: Array[int] = [0]
	var early: Array[bool] = [false]
	var first_hit: Array[float] = [-1.0]
	var now: Array[float] = [0.0]
	_world.bus.hit_landed.connect(func(_caster: int, target: Node, _amount: float, _at: Vector2, _kind: StringName, _shot: int, card: StringName) -> void:
		if target == body:
			own[0] += 1
			return
		hits[card] = int(hits.get(card, 0)) + 1
		if first_hit[0] < 0.0:
			first_hit[0] = now[0]
		if card == &"bolt" and body.is_airborne():
			early[0] = true)
	var telegraphed: float = -1.0
	var left: float = -1.0
	var landed: float = -1.0
	var shots: int = 0
	var start: float = _world.players[0].health.health
	for step in int(6.0 / Tick.DT):
		_tick(body)
		now[0] += Tick.DT
		if telegraphed < 0.0 and mind.is_telegraphing():
			telegraphed = now[0]
		if left < 0.0 and body.is_airborne():
			left = now[0]
		if left >= 0.0 and landed < 0.0:
			if flee > 0.0:
				_world.players[0].set_local_place(_world.players[0].position + Vector2(0.0, flee * Tick.DT))
			if not body.is_airborne():
				landed = now[0]
		shots = maxi(shots, _world.projectiles.get_count())
		if landed >= 0.0 and now[0] > landed + 0.5:
			break
	return {
		"telegraphed": telegraphed, "left": left, "landed": landed, "at": body.position, "hits": hits, "own": own[0],
		"shots": shots, "early": early[0], "first_hit": first_hit[0], "lost": start - _world.players[0].health.health, "body": body,
	}


func test_its_data_is_a_sound_fat_stray_with_the_owner_s_row() -> void:
	check_equal(CUDGEL.id, &"tomb_cudgel", "its id is its folder")
	check_equal(CUDGEL.problems(), PackedStringArray(), "its data is sound")
	check_equal(CUDGEL.staffs.size(), 1, "it holds one staff")
	if CUDGEL.staffs.size() != 1:
		return
	check_equal(CUDGEL.staffs[0].cards, ROW, "the owner's row, card for card, in his order")
	var staff: StaffBase = CUDGEL.staffs[0].staff
	check_equal(SpellValidator.check_staff(staff).size(), 0, "its staff is valid")
	check(staff.slots >= ROW.size(), "with a slot a card (%d)" % staff.slots)
	check(staff.wind_up >= 0.5, "every attack is telegraphed long enough to read (%.2f s)" % staff.wind_up)
	check_equal(CUDGEL.contact_damage, 0, "its only damage is its telegraphed landing")
	check(CUDGEL.max_health > HUSK.max_health, "a heavier body than the Bone Husk's (%.0f health)" % CUDGEL.max_health)
	check(CUDGEL.move_speed < HUSK.move_speed, "and slower on foot: its leap is how it closes (%.0f px/s)" % CUDGEL.move_speed)
	check(CUDGEL.stats != null and CUDGEL.stats.mass > 1.0 and CUDGEL.stats.problems().is_empty(), "a heavy body: a shove moves it less")
	check_equal(CUDGEL.profile.name, "rusher", "it plays by the rusher profile")


func test_it_is_a_stray_drawn_wider_than_the_others() -> void:
	var body: Node = own(CUDGEL.scene.instantiate()) as Node
	var face := body.get_node_or_null(^"Face") as Face
	check(face != null and face.style == Face.Style.STRAY and face.resting_mood == Face.Mood.ANGRY, "it wears an angry stray face")
	check(body.get_node_or_null(^"AIController") != null, "it plays by the enemy AI")
	var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
	check(sprite != null and sprite.texture != null, "a body sprite")
	if sprite == null or sprite.texture == null:
		return
	check_equal(ArtDetail.size_of(sprite.texture), Vector2(32, 32), "one 32-unit body, as every stray")
	# Fat: at the height of its middle its body is far wider than the Bone Husk's shaft there.
	var mine: int = _width_at_middle(sprite.texture)
	var husk_body: Node = own(HUSK.scene.instantiate()) as Node
	var husk: int = _width_at_middle((husk_body.get_node(^"Sprite") as Sprite2D).texture)
	check(mine >= 2 * husk, "its middle is at least twice as wide as the Bone Husk's (%d against %d art pixels)" % [mine, husk])
	var hurt := body.get_node_or_null(^"Hurtbox") as Hurtbox
	var husk_hurt := husk_body.get_node_or_null(^"Hurtbox") as Hurtbox
	check(hurt != null and husk_hurt != null and hurt.radius > husk_hurt.radius, "and it is hit as wide as it is drawn")


## The opaque pixels across the middle row of `texture`.
func _width_at_middle(texture: Texture2D) -> int:
	var image: Image = texture.get_image()
	var row: int = image.get_height() >> 1
	var count: int = 0
	for x in image.get_width():
		if image.get_pixel(x, row).a > 0.5:
			count += 1
	return count


func test_its_row_compiles_to_a_slow_far_leap_and_a_nova_of_point_blank_bolts() -> void:
	var compiled: CompiledStaff = _compiled()
	check(compiled.wasted.is_empty(), "no card of the row is wasted: %s" % [compiled.wasted])
	check_equal(compiled.casts.size(), 1, "the row is one cast")
	check_equal(compiled.nodes.size(), 2, "of two spells")
	if compiled.casts.size() != 1 or compiled.nodes.size() != 2:
		return
	var leap: CompiledSpell = compiled.nodes[0]
	var bolt: CompiledSpell = compiled.nodes[1]
	check_equal(leap.carrier_card_id, &"leap", "the cast is the Leap")
	check_equal(leap.modifier_ids, [&"slow", &"reach"] as Array[StringName], "with Slow and Reach on it")
	check_equal(leap.trigger_id, &"on_expire", "and On Expire, which fires where it lands")
	check(is_equal_approx(leap.ray_length, _jump()), "Reach: it jumps farther (%.1f px)" % leap.ray_length)
	check(is_equal_approx(leap.speed, LEAP.speed * SLOW.speed_mult), "Slow: the same way in more time (%.0f px/s)" % leap.speed)
	check_equal(bolt.carrier_card_id, &"bolt", "what fires there is the Bolt")
	check_equal(bolt.modifier_ids, [&"nova", &"point_blank"] as Array[StringName], "with Nova and Point Blank on it")
	check_equal(bolt.behaviour(ModifierBase.Behaviour.NOVA), NOVA.behaviour_strength, "Nova: eight ways at once")
	check(is_equal_approx(bolt.lifetime, POINT_BLANK.lifetime_most), "Point Blank: each ends almost at once (%.2f s)" % bolt.lifetime)
	check(is_equal_approx(bolt.damage, BOLT.base_damage * NOVA.damage_mult), "each bolt a Nova's share of a Bolt (%.1f)" % bolt.damage)
	var cast: CompiledCast = compiled.casts[0]
	var staff: StaffBase = CUDGEL.staffs[0].staff
	check(cast.mana <= staff.max_mana, "its pool pays for a leap (%.1f of %.1f mana)" % [cast.mana, staff.max_mana])
	check(cast.mana * 2.0 > staff.max_mana, "and never for two in a row")
	var air: float = leap.ray_length / leap.speed
	check(staff.mana_regen * (cast.wind_up + air) < cast.mana, "nor for a second one before the first has landed (%.2f s in the air)" % air)
	check(is_equal_approx(cast.wind_up, staff.wind_up + LEAP.wind_up), "it winds up its staff's time and the Leap's own before it jumps (%.2f s)" % cast.wind_up)
	check(cast.wind_up >= 1.0, "a second to read the ring")
	check(cast.sense.moves_caster and cast.sense.harms(), "the AI reads it as a move that harms")


func test_it_joins_the_crypt_pool_from_its_depth_on() -> void:
	check(CUDGEL.biomes.has(&"crypt"), "it fights in the crypt")
	check(CUDGEL.cost >= 3, "a heavy enemy in a room's budget (%d)" % CUDGEL.cost)
	var content: RunContent = _world.registry.call("run_content") as RunContent
	var ids: Array[StringName] = []
	for enemy: EnemyBase in content.enemy_pool(&"crypt", CUDGEL.min_depth):
		ids.append(enemy.id)
	check(ids.has(&"tomb_cudgel"), "the crypt's pool at its first row has it (%s)" % [ids])
	if CUDGEL.min_depth > 0:
		var before: Array[StringName] = []
		for enemy: EnemyBase in content.enemy_pool(&"crypt", CUDGEL.min_depth - 1):
			before.append(enemy.id)
		check(not before.has(&"tomb_cudgel"), "and not the row before")


func test_it_telegraphs_leaps_and_its_landing_fires_the_nova() -> void:
	var out: Dictionary = _leap(Vector2(_jump(), 0.0))
	var telegraphed: float = out["telegraphed"]
	var left: float = out["left"]
	var landed: float = out["landed"]
	var hits: Dictionary = out["hits"]
	check(telegraphed >= 0.0, "it winds up")
	check(left > telegraphed, "then leaves the floor")
	var wind_up: float = _compiled().casts[0].wind_up
	check(left - telegraphed >= wind_up - 2.0 * Tick.DT, "after a whole telegraph (%.2f s, wind-up %.2f s)" % [left - telegraphed, wind_up])
	var air: float = _jump() / (LEAP.speed * SLOW.speed_mult)
	check(landed > 0.0 and absf((landed - left) - air) <= 0.1, "it is in the air as long as a slow, far leap takes (%.2f s of %.2f s)" % [landed - left, air])
	var at: Vector2 = out["at"]
	check(at.distance_to(Vector2(_jump(), 0.0)) <= 12.0, "and comes down a leap away, on the player (%s)" % at)
	check_equal(int(hits.get(&"leap", 0)), 1, "its landing strikes the player once")
	check(int(hits.get(&"bolt", 0)) >= 1, "and the nova's bolts go off there: %s" % [hits])
	check(int(hits.get(&"bolt", 0)) <= int(NOVA.behaviour_strength) and int(out["shots"]) <= int(NOVA.behaviour_strength), "at most eight of them (%d hit, %d flying on at once)" % [int(hits.get(&"bolt", 0)), int(out["shots"])])
	check(not bool(out["early"]), "none before it is back on the floor")
	check(float(out["first_hit"]) >= telegraphed + wind_up + air - 0.1, "the player is hurt only after the telegraph and the whole jump (%.2f s)" % float(out["first_hit"]))
	check(float(out["lost"]) >= float(LEAP.base_damage) + BOLT.base_damage * NOVA.damage_mult, "by the landing and at least a bolt (%.0f lost)" % float(out["lost"]))
	check_equal(int(out["own"]), 0, "its own nova does not hit it")
	var body: Actor = out["body"]
	check(is_equal_approx(body.health.health, body.health.max_health), "it is unhurt")


func test_its_point_blank_bolts_reach_only_just_round_the_landing() -> void:
	# At the landing ring's rim the leap's strike reaches, and the bolts, ended a few pixels out, do not.
	var out: Dictionary = _leap(Vector2(_jump() + LEAP.radius - 4.0, 0.0))
	var hits: Dictionary = out["hits"]
	check_equal(int(hits.get(&"leap", 0)), 1, "the landing strikes a player at its rim")
	check_equal(int(hits.get(&"bolt", 0)), 0, "the bolts end before they get there: %s" % [hits])
	check(is_equal_approx(float(out["lost"]), float(LEAP.base_damage)), "so the rim costs only the landing (%.0f lost)" % float(out["lost"]))


func test_a_player_who_leaves_the_ring_is_not_hurt() -> void:
	# Its time in the air is the player's to walk out of the ring: a slow walk is enough.
	var out: Dictionary = _leap(Vector2(_jump(), 0.0), 40.0)
	check(float(out["landed"]) > 0.0, "it lands")
	check((out["hits"] as Dictionary).is_empty(), "nothing hits a player who walked off: %s" % [out["hits"]])
	check(is_equal_approx(float(out["lost"]), 0.0), "no health lost")


func test_its_telegraph_is_a_ring_where_it_will_land_until_it_lands() -> void:
	_world.players[0].set_local_place(Vector2(_jump(), 0.0))
	var body: Actor = _cudgel()
	_world.with_feel()
	var mind: AIController = AiFixture.ai(body)
	var guard: int = 0
	while not mind.is_telegraphing() and guard < 120:
		_tick(body)
		guard += 1
	_tick(body)
	var ring: Vector3 = _world.lanes().call("ring_of", body.id)
	check_equal(ring.z, LEAP.radius, "a ring on the floor as wide as its landing strikes")
	var feet: Vector2 = _world.projectiles.get_anchor(body.id)
	check(Vector2(ring.x, ring.y).distance_to(feet + body.aim * _jump()) <= 1.0, "a leap away along its aim (%s)" % ring)
	guard = 0
	while not body.is_airborne() and guard < 240:
		_tick(body)
		guard += 1
	check(body.is_airborne(), "it jumps")
	for step in 30:
		_tick(body)
	var flying: Vector3 = _world.lanes().call("ring_of", body.id)
	check(body.is_airborne() and flying.z > 0.0, "the ring stays while it is in the air")
	guard = 0
	while body.is_airborne() and guard < 300:
		_tick(body)
		guard += 1
	check(Vector2(flying.x, flying.y).distance_to(_world.projectiles.get_anchor(body.id)) <= 2.0, "it lands on its ring")
	_tick(body)
	check_equal(_world.lanes().call("ring_of", body.id), Vector3.ZERO, "and the ring is gone")
