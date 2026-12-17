extends "res://tests/support/suite.gd"
## The Scattershot card (content/spells/carriers/scattershot/; the owner, 2026-12-17): a point-blank
## blast of seven pellets in a cone whose hits fall off fast with the way they have flown, ending
## after a short flight. Real actors, a real Combat and the real spell runtime (the card rules' world).
const World := preload("res://tests/support/card_rules_world.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const COMBOS: Array[String] = ["scattershot_point_blank", "scattershot_fire_blast", "scattershot_reach"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/scattershot/scattershot.tres") as CarrierCard


## A world with the wizard's first staff `cards`, pressed once at the first step, and an enemy at
## each of `foes`: [world, enemies].
func _world(cards: Array[StringName], foes: Array[Vector2] = []) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"blaster"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	var enemies: Array[Node2D] = []
	for at in foes:
		enemies.append(world.add_enemy(&"E", at))
	world.press()
	return [world, enemies]


## What one blast at an enemy standing at `at` takes off it.
func _lost_at(at: Vector2) -> float:
	var made: Array = _world([&"scattershot"], [at])
	var world: World = made[0]
	var enemy: Node2D = made[1][0]
	world.run(0.6, 0.6)
	var lost: float = World.HEALTH - world.combat.health_of(enemy)
	world.free_all()
	return lost


## The compiled scattershot spell of `cards`.
func _compiled(cards: Array[StringName]) -> CompiledSpell:
	var made: Array = _world([])
	var world: World = made[0]
	var staff := StaffBase.new()
	staff.slots = 16
	var compiled: CompiledStaff = world.spells.compile_staff(cards, staff)
	world.free_all()
	for node: CompiledSpell in compiled.nodes:
		if node.carrier == &"scattershot":
			return node
	return null


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "scattershot.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"scattershot", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check_equal(card.carrier, &"scattershot", "it is a scattershot")
	check_equal(card.shots, 7, "a blast of seven pellets")
	check(card.speed > 0.0 and card.radius > 0.0 and card.lifetime > 0.0, "it has a speed, a size and a life")
	check(card.speed * card.lifetime < 120.0, "its pellets end after a short range")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.description.length() <= 60, "its builder description is short (%d)" % card.description.length())
	check(card.staff_form == &"", "a ranged cast pose of its own keys, no staff form")
	check(card.blueprint != null, "it is found by a blueprint, as the Saw and the Lob")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_say_how_the_cards_meet_it() -> void:
	var carrier: Carrier = Carriers.of(&"scattershot")
	check(carrier is CarrierScattershot, "its own carrier")
	check(carrier.has(CarrierTraits.PROJECTILE), "its pellets are shots of the manager's: every shot card works on them")
	check(carrier.uses(CarrierNumbers.SWARMS), "a card that adds shots adds whole blasts")
	check(carrier.rows_only(), "a launch's pellets are made together")


func test_its_hit_falls_off_fast_with_range() -> void:
	check_equal(CarrierScattershot.share(0.0), 1.0, "full as it leaves the staff")
	check(is_equal_approx(CarrierScattershot.share(1.0), CarrierScattershot.FLOOR), "its floor at its flight's end")
	check(CarrierScattershot.share(0.5) < 0.4, "fast: under 40% half way")
	var last: float = 2.0
	for k in 11:
		var now: float = CarrierScattershot.share(k / 10.0)
		check(now < last, "it only falls (%.2f)" % now)
		last = now


func test_its_compiled_hits_step_down_its_flight() -> void:
	var spell: CompiledSpell = _compiled([&"scattershot"])
	check(spell != null, "it compiles")
	if spell == null:
		return
	check_equal(spell.range_hits.size(), CarrierScattershot.BANDS, "a hit for each step of its flight")
	check_equal(spell.range_hit(0.0), spell.range_hits[0], "as it leaves: the first")
	check_equal(spell.range_hits[0].damage, spell.hit.damage, "the first is its whole hit")
	check_equal(spell.range_hit(1.0), spell.range_hits[CarrierScattershot.BANDS - 1], "at its end: the last")
	check(spell.range_hits[CarrierScattershot.BANDS - 1].damage < spell.hit.damage * 0.2, "the last is a scrap of it")
	check(spell.range_hits[CarrierScattershot.BANDS - 1].knockback < spell.hit.knockback * 0.2, "and pushes as little")
	var bolt: CompiledSpell = null
	var made: Array = _world([])
	var world: World = made[0]
	var staff := StaffBase.new()
	staff.slots = 16
	bolt = world.spells.compile_staff([&"bolt"] as Array[StringName], staff).nodes[0]
	world.free_all()
	check(bolt.range_hits.is_empty(), "a bolt hits the same all its way")


func test_plus_cards_add_whole_blasts() -> void:
	var plain: CompiledSpell = _compiled([&"scattershot"])
	var more: CompiledSpell = _compiled([&"plus_two", &"scattershot"])
	check_equal(plain.shots, 7, "one blast of seven")
	check(more != null and more.shots == 21, "+2 adds two blasts: %d pellets" % (more.shots if more != null else -1))


func test_huge_up_close_little_far_off_nothing_past_its_range() -> void:
	var close: float = _lost_at(Vector2(26.0, 0.0))
	var far: float = _lost_at(Vector2(78.0, 0.0))
	var past: float = _lost_at(Vector2(170.0, 0.0))
	var card: CarrierCard = _card()
	check(close >= card.base_damage * 4.0, "point blank most pellets hit near whole (lost %.2f)" % close)
	check(far > 0.0, "far off it still stings (lost %.2f)" % far)
	check(close > far * 3.0, "up close it hits far harder than far off (%.2f against %.2f)" % [close, far])
	check_equal(past, 0.0, "past its range it is never reached")


func test_its_pellets_fan_and_end_soon() -> void:
	var made: Array = _world([&"scattershot"])
	var world: World = made[0]
	var most: Array[int] = [0]
	for step in 40:
		world._later(step, func() -> void:
			most[0] = maxi(most[0], world.projectiles.get_count()))
	world.run(1.0, 1.0)
	check_equal(most[0], 7, "a blast is seven pellets")
	check_equal(world.projectiles.get_count(), 0, "all gone well inside a second")
	world.free_all()


func test_its_blast_falls_off_with_its_hit_made_once() -> void:
	var spell: CompiledSpell = _compiled([&"blast", &"scattershot"])
	check(spell != null and spell.blast_hit != null, "it blasts")
	if spell == null or spell.blast_hit == null:
		return
	check_equal(spell.range_blast_hits.size(), CarrierScattershot.BANDS, "a blast for each step of its flight, made as it compiles")
	check(spell.range_blast_hits[CarrierScattershot.BANDS - 1].damage < spell.range_blast_hits[0].damage * 0.2, "a far pellet's blast is a scrap of a near one's")
	check(_compiled([&"scattershot"]).range_blast_hits.is_empty(), "none without a blast")


func test_a_pellet_hits_by_the_share_of_its_life_it_flew_and_a_reused_slot_does_not() -> void:
	var made: Array = _world([&"scattershot"])
	var world: World = made[0]
	world.run(0.05, 0.05)
	var slot: int = -1
	for at in world.projectiles.get_cap():
		if world.projectiles.is_alive(at):
			slot = at
			break
	check(slot >= 0, "a pellet flies")
	if slot >= 0:
		var tag: int = world.projectiles.get_tag_of(slot)
		var spell: CompiledSpell = world.spells._profiles.get(tag)
		check_equal(world.spells.hit_profile(tag, slot), spell.range_hit(world.projectiles.get_flown_of(slot)), "its band for its flight")
		check(world.spells.hit_profile(tag, slot) != spell.hit, "past its first step, not its whole hit")
		check_equal(world.spells.hit_profile(tag + 1, slot), null if not world.spells._profiles.has(tag + 1) else world.spells.hit_profile(tag + 1, -1), "another spell's tag on its slot is not its band")
	world.free_all()


func test_a_chain_from_a_pellet_hits_as_the_pellet_did() -> void:
	# Two foes: the chain jumps from the first, struck point blank, to the second further off.
	var made: Array = _world([&"chain", &"scattershot"], [Vector2(24.0, 0.0), Vector2(24.0, 70.0)])
	var world: World = made[0]
	var far: Node2D = made[1][1]
	var hits: Array[float] = []
	world.bus.hit_landed.connect(func(_caster: int, target: Node, amount: float, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
		if target == far:
			hits.append(amount))
	world.run(1.2, 1.2)
	check(not hits.is_empty(), "the chain reached the far foe")
	var least: float = INF
	for amount in hits:
		least = minf(least, amount)
	# Point blank a pellet hits in its first steps (over three quarters of its hit); by its own
	# flight's life its jump would hit with a third of it or less.
	check(least >= _card().base_damage * 0.75, "each jump from a point-blank pellet hits near whole (least %.2f of %s)" % [least, hits])
	world.free_all()


func test_a_hit_of_its_own_falls_off_too() -> void:
	var spell: CompiledSpell = _compiled([&"scattershot"])
	var own: HitProfile = spell.hit.scaled(0.55, 1.0)
	var last: float = spell.range_shares[CarrierScattershot.BANDS - 1]
	check(is_equal_approx(spell.range_hit(1.0, own).damage, own.damage * last), "a relay's hit falls off as its own does")
	check(is_equal_approx(spell.range_hit(0.0, own).damage, own.damage), "whole as it leaves")
	check(spell.range_hit(0.5, spell.hit) == spell.range_hit(0.5), "its own hit is its steps")
	var echoed: CompiledSpell = _compiled([&"echo", &"scattershot"])
	check_equal(echoed.echo_range_hits.size(), CarrierScattershot.BANDS, "an echo's steps are made as it compiles")
	check(echoed.range_hit(1.0, echoed.echo_hit) == echoed.echo_range_hits[CarrierScattershot.BANDS - 1], "and an echoed pellet hits with them, nothing made")
	var both: CompiledSpell = _compiled([&"echo", &"blast", &"scattershot"])
	check_equal(both.echo_range_blast_hits.size(), CarrierScattershot.BANDS, "with their blasts")


func test_echoed_pellets_are_weak_at_range_too() -> void:
	# Far off, the echo's pellets fall off as the blast's do: its blast and its echo (at
	# ECHO_DAMAGE of it) take about 1.55 of the blast alone; unscaled, the echo alone would be
	# twice the blast (its whole half against the blast's step there, under a quarter).
	var plain: float = _lost_with([&"scattershot"], Vector2(80.0, 0.0))
	var echoed: float = _lost_with([&"echo", &"scattershot"], Vector2(80.0, 0.0))
	check(plain > 0.0 and echoed > plain, "the echo reached it too (%.2f against %.2f)" % [echoed, plain])
	check(echoed < plain * 1.8, "far off an echoed blast is as weak as its own falloff (%.2f against %.2f)" % [echoed, plain])


## What `cards` cast once take off an enemy at `at`, all said and done.
func _lost_with(cards: Array[StringName], at: Vector2) -> float:
	var made: Array = _world(cards, [at])
	var world: World = made[0]
	var enemy: Node2D = made[1][0]
	world.run(1.5, 1.5)
	var lost: float = World.HEALTH - world.combat.health_of(enemy)
	world.free_all()
	return lost


func test_its_pellets_have_a_look_of_their_own() -> void:
	var card: CarrierCard = _card()
	check(card.look_shader == preload("res://content/spells/carriers/scattershot/scattershot.gdshader"), "drawn by its folder's shader: small pellets")
	check_equal(card.cast_cue, &"cast_scattershot", "a muzzle flash at the staff")
