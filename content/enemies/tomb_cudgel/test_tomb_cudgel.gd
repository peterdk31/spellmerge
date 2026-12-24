extends "res://tests/support/suite.gd"
## The Tomb Cudgel (content/enemies/tomb_cudgel/; the owner, 2026-12-01): a fat, heavy stray that
## does not walk. It holds two staffs. Its big one, for fighting (`uses`: `fight`), is the row "on
## expire, slow, reach, homing, leap, nova, slow, bolt": one cast, a Leap made slow and far (the
## same way in more time, so a higher jump) that homes on a target in its reach, and where it lands
## a Nova of Slow bolts, eight ways, crawling out from the landing. Its small one, for getting about
## (`uses`: `hop`), is two plain Leaps and a rest after them (the owner, 2026-12-02: "Two hops in a
## row"): it hops into the big leap's reach, two hops and a pause, and strikes from there
## (gameplay/ai/README.md, "Moves" and "Uses"). Each staff has its own mana, so its hops never cost
## the big leap anything. Its telegraph is a leap's ring on the floor, through its wind-up and its
## time in the air. It is in the crypt's pool from the third row on.
##
## The fights here step at the game's own tick (`TickScript.DT`), as the game plays them.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const TickScript := preload("res://core/sim/tick.gd")
const CUDGEL: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const HUSK: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const LEAP: CarrierCard = preload("res://content/spells/carriers/leap/leap.tres")
const BOLT: CarrierCard = preload("res://content/spells/carriers/bolt/bolt.tres")
const SLOW: ModifierBase = preload("res://content/spells/modifiers/slow/slow.tres")
const REACH: ModifierBase = preload("res://content/spells/modifiers/reach/reach.tres")
const HOMING: ModifierBase = preload("res://content/spells/modifiers/homing/homing.tres")
const NOVA: ModifierBase = preload("res://content/spells/modifiers/nova/nova.tres")
## Its staffs: the big leap it fights with, and the plain one it hops with.
const BIG: int = 0
const HOP: int = 1
## The big staff's row as the owner gave it, in his order, and the small staff's.
const ROW: Array[StringName] = [&"on_expire", &"slow", &"reach", &"homing", &"leap", &"nova", &"slow", &"bolt"]
const HOP_ROW: Array[StringName] = [&"leap", &"leap"]
## The same row without Homing and the two Slows: what the cast costs without them.
const PLAIN_ROW: Array[StringName] = [&"on_expire", &"reach", &"leap", &"nova", &"bolt"]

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


## One tick of the game's length: `AiFixture.run`'s order, at `TickScript.DT`.
func _tick(body: Actor) -> void:
	body.step(TickScript.DT)
	body.set_local_place(body.position + body.velocity * TickScript.DT)
	_world.combat.step(TickScript.DT)
	_world.projectiles.step(TickScript.DT)
	_world.spells.call("step", TickScript.DT)
	_world.board.step(TickScript.DT)
	if _world.feel != null:
		_world.feel.call("step", TickScript.DT)


## How far its big leap is long: the Leap card's distance, as far as Reach makes it.
func _jump() -> float:
	return LEAP.ray_length * REACH.reach_mult


## Its staff `at` compiled as the game compiles it (or that staff holding `cards`).
func _compiled(at: int = BIG, cards: Array[StringName] = []) -> CompiledStaff:
	return _world.spells.call("compile_staff", CUDGEL.staffs[at].cards if cards.is_empty() else cards, CUDGEL.staffs[at].staff) as CompiledStaff


## A Tomb Cudgel at the origin played for `seconds`, or until `after` seconds past its first big
## leap's landing, the player at `player_at` (and, with `flee`, walking away along +y from the
## moment the big leap leaves the floor). What happened: its presses by staff, and when each hop
## was pressed (seconds); when the big leap
## first telegraphed, left the floor and landed (seconds; -1 never) and where, and where the player
## stood as it left the floor; the hits on the
## player by card id after the big leap was pressed, and the hop staff's landings that hit; the
## hits on itself; the most shots alive at once after a tick; whether a bolt hit while it was in the
## air; the health the player lost; the least mana its big staff held before its first press; how
## far it moved on the floor (not in the air) in all; and the shots still flying a second after the
## big leap landed.
func _play(player_at: Vector2, seconds: float, flee: float = 0.0, after: float = 0.5) -> Dictionary:
	var player: Actor = _world.players[0]
	player.set_local_place(player_at)
	var body: Actor = _cudgel()
	var mind: AIController = AiFixture.ai(body)
	var presses: Array[int] = [0, 0]
	var hits: Dictionary = {}
	var hop_hits: Array[int] = [0]
	var own: Array[int] = [0]
	var early: Array[bool] = [false]
	var first_hit: Array[float] = [-1.0]
	var now: Array[float] = [0.0]
	var hop_times: Array[float] = []
	body.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void:
		presses[at] += 1
		if at == HOP:
			hop_times.append(now[0]))
	_world.bus.hit_landed.connect(func(_caster: int, target: Node, _amount: float, _at: Vector2, _kind: StringName, _shot: int, card: StringName) -> void:
		if target == body:
			own[0] += 1
			return
		if presses[BIG] == 0:
			hop_hits[0] += 1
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
	var later: int = -1
	var walked: float = 0.0
	var least: float = INF
	var stood: Vector2 = Vector2.INF
	var start: float = player.health.health
	for step in int(seconds / TickScript.DT):
		var was: Vector2 = body.position
		var on_floor: bool = not body.is_airborne()
		_tick(body)
		now[0] += TickScript.DT
		if on_floor and not body.is_airborne():
			walked += was.distance_to(body.position)
		if presses[BIG] == 0:
			least = minf(least, body.caster.mana_of(BIG))
		if telegraphed < 0.0 and mind.is_telegraphing() and body.caster.is_winding(BIG):
			telegraphed = now[0]
		if left < 0.0 and presses[BIG] > 0 and body.is_airborne():
			left = now[0]
			stood = player.position
		if left >= 0.0 and landed < 0.0:
			if flee > 0.0:
				player.set_local_place(player.position + Vector2(0.0, flee * TickScript.DT))
			if not body.is_airborne():
				landed = now[0]
		shots = maxi(shots, _world.projectiles.get_count())
		if landed >= 0.0 and later < 0 and now[0] >= landed + 1.0:
			later = _world.projectiles.get_count()
		if landed >= 0.0 and now[0] > landed + after:
			break
	return {
		"presses": presses, "hop_times": hop_times, "telegraphed": telegraphed, "left": left, "landed": landed, "at": body.position, "hits": hits,
		"hop_hits": hop_hits[0], "own": own[0], "shots": shots, "early": early[0], "first_hit": first_hit[0],
		"lost": start - player.health.health, "least": least, "walked": walked, "later": later, "stood": stood, "body": body,
	}


func test_its_data_is_a_sound_fat_stray_with_the_owner_s_two_staffs() -> void:
	check_equal(CUDGEL.id, &"tomb_cudgel", "its id is its folder")
	check_equal(CUDGEL.problems(), PackedStringArray(), "its data is sound")
	check_equal(CUDGEL.staffs.size(), 2, "it holds two staffs")
	if CUDGEL.staffs.size() != 2:
		return
	check_equal(CUDGEL.staffs[BIG].cards, ROW, "the big staff: the owner's row, card for card, in his order")
	check_equal(CUDGEL.staffs[BIG].uses, [StaffUses.FIGHT] as Array[StringName], "for fighting")
	check_equal(CUDGEL.staffs[HOP].cards, HOP_ROW, "the small staff: only plain Leaps, two of them")
	check_equal(CUDGEL.staffs[HOP].uses, [StaffUses.HOP] as Array[StringName], "for getting about")
	for at in 2:
		var staff: StaffBase = CUDGEL.staffs[at].staff
		check_equal(SpellValidator.check_staff(staff).size(), 0, "staff %d is valid" % at)
		check(staff.slots >= CUDGEL.staffs[at].cards.size(), "with a slot a card (%d)" % staff.slots)
		check(staff.wind_up >= 0.5, "every jump is telegraphed long enough to read (%.2f s)" % staff.wind_up)
	check_equal(CUDGEL.contact_damage, 0, "its only damage is its telegraphed landings")
	check(CUDGEL.max_health > HUSK.max_health, "a heavier body than the Bone Husk's (%.0f health)" % CUDGEL.max_health)
	check_equal(CUDGEL.move_speed, 0.0, "it does not walk by itself")
	var body: Node = own(CUDGEL.scene.instantiate()) as Node
	check(body.get_node_or_null(^"Mover") is Mover, "and keeps its Mover: a jump needs one")
	check(CUDGEL.stats != null and CUDGEL.stats.mass > 1.0 and CUDGEL.stats.problems().is_empty(), "a heavy body: a shove moves it less")
	check_equal(CUDGEL.profile.name, "rusher", "it plays by the rusher profile")


func test_it_is_a_stray_drawn_wider_than_the_others() -> void:
	var body: Node = own(CUDGEL.scene.instantiate()) as Node
	var face := body.get_node_or_null(^"Face") as Face
	check(face != null and face.style == Face.Style.STRAY and face.resting_mood == Face.Mood.ANGRY, "it wears an angry stray face")
	check(body.get_node_or_null(^"AIController") != null, "it plays by the enemy AI")
	var picture: Texture2D = _picture_of(body)
	check(picture != null, "a body drawn")
	if picture == null:
		return
	# Fat: at the height of its middle its body is far wider than the Bone Husk's shaft there.
	var mine: int = _width_at_middle(picture)
	var husk_body: Node = own(HUSK.scene.instantiate()) as Node
	var husk: int = _width_at_middle(_picture_of(husk_body))
	check(mine >= 2 * husk, "its middle is at least twice as wide as the Bone Husk's (%d against %d art pixels)" % [mine, husk])
	var hurt := body.get_node_or_null(^"Hurtbox") as Hurtbox
	var husk_hurt := husk_body.get_node_or_null(^"Hurtbox") as Hurtbox
	check(hurt != null and husk_hurt != null and hurt.radius > husk_hurt.radius, "and its hurt shape is wider than the Bone Husk's (%.0f against %.0f)" % [hurt.radius if hurt != null else 0.0, husk_hurt.radius if husk_hurt != null else 0.0])


## The picture of `body` as it stands: its `Sprite`'s own, or its loose parts laid together.
func _picture_of(body: Node) -> Texture2D:
	var sprite := body.get_node(^"Sprite") as Sprite2D
	return sprite.texture if sprite.texture != null else PartsPicture.of(sprite)


## The opaque pixels across the middle row of `texture`.
func _width_at_middle(texture: Texture2D) -> int:
	var image: Image = texture.get_image()
	var row: int = image.get_height() >> 1
	var count: int = 0
	for x in image.get_width():
		if image.get_pixel(x, row).a > 0.5:
			count += 1
	return count


func test_its_big_row_compiles_to_a_slow_far_homing_leap_and_a_nova_of_slow_bolts() -> void:
	var compiled: CompiledStaff = _compiled()
	check(compiled.wasted.is_empty(), "no card of the row is wasted: %s" % [compiled.wasted])
	check_equal(compiled.casts.size(), 1, "the row is one cast")
	check_equal(compiled.nodes.size(), 2, "of two spells")
	if compiled.casts.size() != 1 or compiled.nodes.size() != 2:
		return
	var leap: CompiledSpell = compiled.nodes[0]
	var bolt: CompiledSpell = compiled.nodes[1]
	check_equal(leap.carrier_card_id, &"leap", "the cast is the Leap")
	check_equal(leap.modifier_ids, [&"slow", &"reach", &"homing"] as Array[StringName], "with Slow, Reach and Homing on it")
	check_equal(leap.trigger_id, &"on_expire", "and On Expire, which fires where it lands")
	check(is_equal_approx(leap.ray_length, _jump()), "Reach: it jumps farther (%.1f px)" % leap.ray_length)
	check(is_equal_approx(leap.speed, LEAP.speed * SLOW.speed_mult), "Slow: the same way in more time (%.0f px/s)" % leap.speed)
	check(is_equal_approx(leap.damage, LEAP.base_damage * HOMING.damage_mult), "Homing: its landing strikes a little softer (%.1f)" % leap.damage)
	check_equal(bolt.carrier_card_id, &"bolt", "what fires there is the Bolt")
	check_equal(bolt.modifier_ids, [&"nova", &"slow"] as Array[StringName], "with Nova and Slow on it")
	check_equal(bolt.behaviour(ModifierBase.Behaviour.NOVA), NOVA.behaviour_strength, "Nova: eight ways at once")
	check(is_equal_approx(bolt.speed, BOLT.speed * SLOW.speed_mult), "Slow: each bolt crawls (%.0f px/s)" % bolt.speed)
	check(is_equal_approx(bolt.lifetime, BOLT.lifetime * SLOW.lifetime_mult), "and lives three times as long (%.1f s)" % bolt.lifetime)
	check(bolt.speed * bolt.lifetime > LEAP.radius * 2.0, "so the nova goes out well past the landing's ring (%.0f px)" % (bolt.speed * bolt.lifetime))
	check(is_equal_approx(bolt.damage, BOLT.base_damage * NOVA.damage_mult), "each bolt a Nova's share of a Bolt (%.1f)" % bolt.damage)
	var cast: CompiledCast = compiled.casts[0]
	var staff: StaffBase = CUDGEL.staffs[BIG].staff
	var plain: CompiledStaff = _compiled(BIG, PLAIN_ROW)
	check(is_equal_approx(cast.mana, plain.casts[0].mana * SLOW.mana_mult), "Slow makes the cast dearer, Homing does not (%.1f mana, %.1f without them)" % [cast.mana, plain.casts[0].mana])
	check(cast.mana <= staff.max_mana, "its pool pays for a leap (%.1f of %.1f mana)" % [cast.mana, staff.max_mana])
	check(cast.mana * 2.0 > staff.max_mana, "and never for two in a row")
	var air: float = leap.ray_length / leap.speed
	check(staff.mana_regen * (cast.wind_up + air) < cast.mana, "nor for a second one before the first has landed (%.2f s in the air)" % air)
	check(is_equal_approx(cast.wind_up, staff.wind_up + LEAP.wind_up), "it winds up its staff's time and the Leap's own before it jumps (%.2f s)" % cast.wind_up)
	check(cast.wind_up >= 1.0, "a second to read the ring")
	var sense: CastSense = cast.sense
	check(sense.moves_caster and sense.harms() and sense.lands, "the AI reads it as a jump that strikes where it lands")
	check(is_equal_approx(sense.home_reach, HOMING.behaviour_reach), "and that homes: it lands on a target within %.0f px" % sense.home_reach)


func test_its_small_staff_is_two_plain_leaps_and_a_rest_with_its_own_mana() -> void:
	var compiled: CompiledStaff = _compiled(HOP)
	check(compiled.wasted.is_empty() and compiled.casts.size() == 2 and compiled.nodes.size() == 2, "two casts of one spell each")
	if compiled.casts.size() != 2 or compiled.nodes.size() != 2:
		return
	var staff: StaffBase = CUDGEL.staffs[HOP].staff
	var spent: float = 0.0
	for at in 2:
		var leap: CompiledSpell = compiled.nodes[at]
		check(leap.carrier_card_id == &"leap" and leap.modifier_ids.is_empty(), "hop %d: a Leap with nothing on it" % at)
		check(is_equal_approx(leap.ray_length, LEAP.ray_length), "a smaller step than the big leap (%.0f px of %.0f)" % [leap.ray_length, _jump()])
		var cast: CompiledCast = compiled.casts[at]
		spent += cast.mana
		check(cast.wind_up >= 0.5, "a hop is telegraphed too: its landing strikes (%.2f s)" % cast.wind_up)
		check(cast.sense.moves_caster and not cast.sense.homing, "the AI reads it as a move it can send where it wants to stand")
	check(spent <= staff.max_mana, "its own pool pays for the two hops in a row (%.1f of %.1f mana)" % [spent, staff.max_mana])
	check(spent + compiled.casts[0].mana > staff.max_mana, "and not for a third")
	check(staff.cooldown >= 3.0, "after the two it rests (%.1f s)" % staff.cooldown)
	check(staff.mana_regen * staff.cooldown < spent, "longer than its mana alone would make it (%.0f a second)" % staff.mana_regen)
	check(CUDGEL.staffs[HOP].staff != CUDGEL.staffs[BIG].staff, "the two staffs are two pools: a hop spends none of the big leap's mana")


func test_it_hops_twice_in_a_row_then_rests_and_never_three() -> void:
	# Far out of every reach, so it only hops: pairs of hops, a rest between the pairs.
	var out: Dictionary = _play(Vector2(1500.0, 0.0), 22.0)
	var times: Array[float] = out["hop_times"]
	check(times.size() >= 6, "it hopped on for 22 s (%d hops)" % times.size())
	if times.size() < 6:
		return
	var hop: float = _compiled(HOP).casts[0].wind_up + LEAP.ray_length / LEAP.speed + LEAP.wind_down
	var rest: float = CUDGEL.staffs[HOP].staff.cooldown
	for at in range(1, 6):
		var gap: float = times[at] - times[at - 1]
		if at % 2 == 1:
			check(gap <= hop + 0.25, "hop %d follows hop %d at once (%.2f s after; a hop is %.2f s)" % [at + 1, at, gap, hop])
		else:
			check(gap >= rest + LEAP.wind_down, "and never a third in a row: hop %d comes after the staff's rest (%.2f s after, a rest of %.1f s)" % [at + 1, gap, rest])
	check((times[4] - times[0]) / 4.0 <= 3.5, "about a hop every three seconds over all (%.2f s)" % ((times[4] - times[0]) / 4.0))
	check_equal((out["presses"] as Array[int])[BIG], 0, "out of reach it did not press the big leap")
	var pool: float = CUDGEL.staffs[BIG].staff.max_mana
	check(is_equal_approx(float(out["least"]), pool), "whose pool the hops never touched (%.1f of %.1f mana at the least)" % [float(out["least"]), pool])
	check(float(out["walked"]) <= 0.5, "it moved only in the air (%.1f px on the floor)" % float(out["walked"]))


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


func test_it_does_not_walk_and_hops_into_its_big_leap_s_reach() -> void:
	# From far beyond its homing reach: only its small staff's hops bring it in, then the big leap.
	var far: float = HOMING.behaviour_reach + 2.5 * LEAP.ray_length
	var out: Dictionary = _play(Vector2(far, 0.0), 40.0)
	var presses: Array[int] = out["presses"]
	check(presses[HOP] >= 2, "from %.0f px it hopped in with its small staff (%d hops)" % [far, presses[HOP]])
	check(float(out["walked"]) <= 0.5, "and moved only in the air: it does not walk (%.1f px on the floor)" % float(out["walked"]))
	check_equal(int(out["hop_hits"]), 0, "a hop is no strike: it lands short of the player")
	check_equal(presses[BIG], 1, "then, in its reach, it pressed the big leap")
	var pool: float = CUDGEL.staffs[BIG].staff.max_mana
	check(is_equal_approx(float(out["least"]), pool), "whose pool the hops never touched (%.1f of %.1f mana at the least)" % [float(out["least"]), pool])
	check_equal(int((out["hits"] as Dictionary).get(&"leap", 0)), 1, "and its landing struck the player: %s" % [out["hits"]])
	check_equal(int(out["own"]), 0, "nothing of its own hit it")


func test_its_big_leap_is_telegraphed_homes_on_the_player_and_its_landing_fires_the_nova() -> void:
	# The player nearer than the leap is long, and off its line: without Homing it would jump over.
	var stood: Vector2 = Vector2(96.0, 30.0)
	var out: Dictionary = _play(stood, 8.0, 0.0, 1.5)
	var presses: Array[int] = out["presses"]
	var telegraphed: float = out["telegraphed"]
	var left: float = out["left"]
	var landed: float = out["landed"]
	var hits: Dictionary = out["hits"]
	check_equal(presses[HOP], 0, "in its homing reach it does not hop first")
	check(telegraphed >= 0.0, "it winds up")
	check(left > telegraphed, "then leaves the floor")
	var wind_up: float = _compiled().casts[0].wind_up
	check(left - telegraphed >= wind_up - 2.0 * TickScript.DT, "after a whole telegraph (%.2f s, wind-up %.2f s)" % [left - telegraphed, wind_up])
	var air: float = _jump() / (LEAP.speed * SLOW.speed_mult)
	check(landed > 0.0 and absf((landed - left) - air) <= 0.1, "it is in the air as long as a slow, far leap takes (%.2f s of %.2f s)" % [landed - left, air])
	var at: Vector2 = out["at"]
	check(at.distance_to(stood) <= LEAP.radius * 0.5, "and comes down on the player, not a leap away (%.0f px off, %.0f px from where it stood)" % [at.distance_to(stood), at.length()])
	check_equal(int(hits.get(&"leap", 0)), 1, "its landing strikes the player once")
	check(int(hits.get(&"bolt", 0)) >= 1, "and the nova's bolts go off there: %s" % [hits])
	check(int(hits.get(&"bolt", 0)) <= int(NOVA.behaviour_strength) and int(out["shots"]) <= int(NOVA.behaviour_strength), "at most eight of them (%d hit, %d flying on at once)" % [int(hits.get(&"bolt", 0)), int(out["shots"])])
	check(int(out["later"]) >= 1, "the others crawl on, still flying a second after (%d)" % int(out["later"]))
	check(not bool(out["early"]), "none before it is back on the floor")
	check(float(out["first_hit"]) >= telegraphed + wind_up + air - 0.1, "the player is hurt only after the telegraph and the whole jump (%.2f s)" % float(out["first_hit"]))
	var strike: float = _compiled().nodes[0].damage
	check(float(out["lost"]) >= strike + BOLT.base_damage * NOVA.damage_mult, "by the landing and at least a bolt (%.1f lost)" % float(out["lost"]))
	check_equal(int(out["own"]), 0, "its own nova does not hit it")
	var body: Actor = out["body"]
	check(is_equal_approx(body.health.health, body.health.max_health), "it is unhurt")


func test_a_player_who_leaves_the_landing_is_not_struck() -> void:
	# Homing picks its landing as the leap leaves the floor: its time in the air is the player's to
	# walk off in, and a slow walk is enough to be clear of the strike.
	var out: Dictionary = _play(Vector2(120.0, 0.0), 8.0, 40.0)
	check(float(out["landed"]) > 0.0, "it lands")
	var at: Vector2 = out["at"]
	var stood: Vector2 = out["stood"]
	check(at.distance_to(stood) <= LEAP.radius * 0.5, "where the player stood as it left the floor (%.0f px off)" % at.distance_to(stood))
	check(at.distance_to(_world.players[0].position) > LEAP.radius + 16.0, "which the player has left by then (%.0f px away)" % at.distance_to(_world.players[0].position))
	check_equal(int((out["hits"] as Dictionary).get(&"leap", 0)), 0, "its landing does not strike a player who walked off: %s" % [out["hits"]])


func test_its_telegraph_is_a_ring_on_the_floor_until_it_lands() -> void:
	_world.players[0].set_local_place(Vector2(_jump(), 0.0))
	var body: Actor = _cudgel()
	_world.with_feel()
	var guard: int = 0
	while not body.caster.is_winding(BIG) and guard < 120:
		_tick(body)
		guard += 1
	_tick(body)
	# Homing picks its landing only as it leaves: through the wind-up the ring is round its feet and
	# marks no landing (the owner, 2026-12-02; it sat a whole leap along its aim, 67 px off).
	var ring: Vector3 = _world.lanes().call("feet_ring_of", body.id)
	check_equal(ring.z, LEAP.radius, "a ring on the floor as wide as its landing strikes")
	check(Vector2(ring.x, ring.y).distance_to(_world.projectiles.get_anchor(body.id)) <= 1.0, "round its feet while it winds up: %s" % ring)
	check_equal(_world.lanes().call("ring_of", body.id), Vector3.ZERO, "marking no landing before Homing has picked one")
	guard = 0
	while not body.is_airborne() and guard < 240:
		_tick(body)
		guard += 1
	check(body.is_airborne(), "it jumps")
	for step in 30:
		_tick(body)
	var flying: Vector3 = _world.lanes().call("ring_of", body.id)
	check(body.is_airborne() and flying.z > 0.0, "the ring stays while it is in the air")
	var stood: Vector2 = _world.players[0].global_position
	check(Vector2(flying.x, flying.y).distance_to(stood) <= LEAP.radius, "on its true landing, the player: %s of %s" % [flying, stood])
	guard = 0
	while body.is_airborne() and guard < 300:
		_tick(body)
		guard += 1
	check(not body.is_airborne(), "it lands")
	_tick(body)
	check_equal(_world.lanes().call("ring_of", body.id), Vector3.ZERO, "and the ring is gone")
	# Not in one frame (the owner, 2026-12-02, "Smooth"): it closes where it was, then goes.
	var closing: Vector3 = _world.lanes().call("closing_ring_of", body.id)
	check(closing.z > 0.0 and closing.z < flying.z and Vector2(closing.x, closing.y) == Vector2(flying.x, flying.y), "which closes where it was: %s" % closing)


## The widths of the landing rings on screen now (the ring shader's sprites).
func _rings_drawn() -> Array[float]:
	var drawn: Array[float] = []
	for child: Node in _world.lanes().get_children():
		var sprite: Sprite2D = child as Sprite2D
		if sprite != null and sprite.visible and (sprite.material as ShaderMaterial).shader.resource_path == "res://gameplay/feel/telegraph_ring.gdshader":
			drawn.append(float((sprite.material as ShaderMaterial).get_shader_parameter(&"ring_radius")))
	return drawn


## Its two hops in a row and what follows: no ring ever goes in one frame. Each whole ring that
## leaves the screen is drawn closing for at least three frames first, the first hop's beside the
## second hop's wind-up ring.
func test_no_ring_of_its_hops_goes_in_one_frame() -> void:
	_world.players[0].set_local_place(Vector2(HOMING.behaviour_reach + 2.5 * LEAP.ray_length, 0.0))
	var body: Actor = _cudgel()
	_world.with_feel()
	var whole_before: int = 0
	var closing_frames: int = 0
	var ends: int = 0
	var popped: int = 0
	for tick in 900:
		_tick(body)
		var whole: int = 0
		var closing: int = 0
		for wide: float in _rings_drawn():
			if wide >= LEAP.radius:
				whole += 1
			else:
				closing += 1
		if whole < whole_before and closing == 0:
			popped += 1
		if closing > 0:
			closing_frames += 1
		elif closing_frames > 0:
			check(closing_frames >= 3, "a ring's end is at least three frames (%d), at tick %d" % [closing_frames, tick])
			ends += 1
			closing_frames = 0
		whole_before = whole
		if ends >= 3:
			break
	check_equal(popped, 0, "no whole ring left the screen without closing")
	check(ends >= 3, "the rings of both hops and of what came next closed (%d ends)" % ends)
