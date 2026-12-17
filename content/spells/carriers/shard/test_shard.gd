extends "res://tests/support/card_rig.gd"
## The Shard card (content/spells/carriers/shard/; the owner, 2026-12-17): a crystal that flies as a
## bolt does and shatters on the first body it hits into a fan of lesser shards that fly on, hitting
## what stands behind; the shards shatter no more (`CarrierShard`).
const World := preload("res://tests/support/card_rules_world.gd")

## Every projectile_hit's shot, in order, beside `_hits`.
var _shots: Array[int] = []


func before_each() -> void:
	super()
	_seat_wizards()
	_shots.clear()
	_bus.projectile_hit.connect(func(_player: int, _target: Node, _at: Vector2, _tag: int, shot: int) -> void: _shots.append(shot))


func test_the_card_is_a_shard() -> void:
	_check_card(&"shard", 2)
	check_equal(_carrier_card(&"shard").carrier, &"shard", "a shard is its own carrier")
	check(Carriers.exists(&"shard"), "found by its name")
	var shard: Carrier = Carriers.of(&"shard")
	check(shard.has(CarrierTraits.PROJECTILE) and shard.has(CarrierTraits.HIT) and shard.has(CarrierTraits.STEERABLE), "a projectile that hits and homing steers")
	check(shard.uses(CarrierNumbers.PIERCE) and shard.uses(CarrierNumbers.SHOTS), "pierce and shots count on it")
	check(_carrier_card(&"shard").blueprint != null, "behind a blueprint, as every new carrier")


func test_it_works_for_all_four_players_at_once() -> void:
	_four_players_cast([&"shard"], false)
	for player in 4:
		check(_mgr.get_count_for(player) > 0, "player %d has a crystal" % player)


## The crystal flies as one shot; the first foe it hits breaks it into SHARDS shards that fly on past
## that foe and hit the one behind it, each for SHARD_DAMAGE of the crystal's hit.
func test_it_shatters_on_its_first_hit_and_its_shards_hit_what_stands_behind() -> void:
	var front := _target(Vector2(80.0, 0.0))
	var behind := _target(Vector2(130.0, 0.0))
	var tag: int = _cast_carrier(&"shard", 0, Vector2.ZERO)
	check_equal(_mgr.get_count(), 1, "one crystal")
	var steps: int = _steps_to_first_hit(60)
	check(steps > 0, "it hits")
	check_equal(_hit_targets(), [front] as Array, "the foe in front first")
	check_equal(_spells.hit_profile(tag, _shots[0]).damage, _carrier_card(&"shard").base_damage, "the crystal hits for its base damage")
	check_equal(_slots(tag).size(), CarrierShard.SHARDS, "it broke into its shards: %s" % [_slots(tag)])
	var slot: int = _slots(tag)[0]
	check(_mgr.get_radius_of(slot) < _carrier_card(&"shard").radius, "a shard is smaller than the crystal")
	_tick(30)
	check(_hit_targets().has(behind), "a shard flew on and hit the foe behind")
	var front_hits: int = 0
	for n in _hits.size():
		if _hits[n][1] == front:
			front_hits += 1
		elif _hits[n][1] == behind:
			check(is_equal_approx(_spells.hit_profile(tag, _shots[n]).damage, _carrier_card(&"shard").base_damage * CarrierShard.SHARD_DAMAGE), "a shard hits for its share")
	check_equal(front_hits, 1, "no shard hits the foe the crystal broke on")


## A shard is a lesser shot: it shatters no more, so the foes behind are hit by the first fan alone.
func test_its_shards_do_not_shatter_again() -> void:
	_target(Vector2(60.0, 0.0))
	for n in 5:
		_target(Vector2(110.0, -40.0 + 20.0 * n), 14.0)
	var tag: int = _cast_carrier(&"shard", 0, Vector2.ZERO)
	_tick(90)
	check_equal(_born(tag), 1 + CarrierShard.SHARDS, "one crystal and one fan, never a fan of a shard")
	check_equal(_hits.size(), 1 + CarrierShard.SHARDS, "the crystal's hit and one a shard: %d" % _hits.size())


## Missing, it is a bolt: it ends after its life, whole.
func test_a_crystal_that_hits_nothing_ends_whole() -> void:
	var tag: int = _cast_carrier(&"shard", 0, Vector2.ZERO)
	_tick(ceili(_carrier_card(&"shard").lifetime / DT) + 4)
	check_equal(_mgr.get_count(), 0, "it expired")
	check_equal(_born(tag), 1, "and broke into nothing")


## Pierce is its shards': the crystal still breaks on its first foe, and each shard goes on through
## that many more.
func test_pierce_goes_to_its_shards() -> void:
	var front := _target(Vector2(60.0, 0.0))
	var tag: int = _cast_with(&"shard", [&"pierce"], 0, Vector2.ZERO)
	var spell: CompiledSpell = _compile_with(&"shard", [&"pierce"])
	check(spell.pierce > 0, "pierce adds to it")
	_steps_to_first_hit(60)
	check_equal(_hit_targets(), [front] as Array, "it hit")
	var slots: Array[int] = _slots(tag)
	check_equal(slots.size(), CarrierShard.SHARDS, "the crystal broke on its first foe")
	for slot in slots:
		check_equal(_mgr._pierce[slot], spell.pierce, "each shard pierces")


## More shots are more crystals (+x makes more of the thing), each breaking on its own: two that break
## on one foe in one step each shatter (each hits alone; merged, only the first would).
func test_more_shots_are_more_crystals_each_shattering() -> void:
	_target(Vector2(30.0, 0.0), 30.0)
	var tag: int = _cast_with(&"shard", [&"plus_two"], 0, Vector2.ZERO)
	var crystals: int = _compile_with(&"shard", [&"plus_two"]).shots
	check(crystals > 1 and _mgr.get_count() == crystals, "a crystal a shot: %d" % _mgr.get_count())
	_tick(20)
	check_equal(_born(tag), crystals * (1 + CarrierShard.SHARDS), "every crystal broke into its own fan")


## A chain jumps on from the crystal's hit as a crystal (which breaks where it lands); its shards
## carry no chain of their own, so a chain is never a shard's.
func test_a_chain_is_the_crystal_s_alone() -> void:
	_target(Vector2(60.0, 0.0))
	_target(Vector2(60.0, 70.0))
	var tag: int = _cast_with(&"shard", [&"chain"], 0, Vector2.ZERO)
	_tick(120)
	# The crystal, its fan, its jump (a crystal) and that one's fan: never a fan of a shard's jump.
	check(_born(tag) <= 2 + 2 * CarrierShard.SHARDS, "bounded: %d" % _born(tag))
	check(_hits.size() >= 2, "it jumped: %d" % _hits.size())


## Its own look (docs/milestones/card-looks.md): its crystal and shards are drawn by its folder's
## head shader, a shard at its own smaller radius.
func test_it_is_drawn_by_its_own_head_shader() -> void:
	var card: CarrierCard = _carrier_card(&"shard")
	check(card.look_shader == preload("res://content/spells/carriers/shard/shard.gdshader"), "drawn by its folder's shader")
	check(card.look_problems().is_empty(), "a canvas-item shader")
	_target(Vector2(40.0, 0.0))
	var tag: int = _cast_carrier(&"shard", 0, Vector2.ZERO)
	_steps_to_first_hit(60)
	for slot in _slots(tag):
		var body: int = _mgr._body[slot]
		check(body > 0 and _mgr.body_shader(body) == card.look_shader, "a shard carries its card's body")


## With real bodies and a real Combat (the card rules' world): the foe in front takes the crystal's
## whole hit once and nothing of its shards; the foe behind takes shards' hits, each its share.
func test_real_foes_the_one_in_front_breaks_it_the_one_behind_takes_shards() -> void:
	var world := _real_world()
	world.add_wizard([&"shard"] as Array[StringName])
	var front: Node2D = world.add_enemy(&"F", Vector2(73.0, 0.0))
	var behind: Node2D = world.add_enemy(&"B", Vector2(125.0, 0.0))
	world.press()
	world.run(1.5, 1.5)
	var card: CarrierCard = _carrier_card(&"shard")
	check_equal(World.HEALTH - world.combat.health_of(front), float(card.base_damage), "the front foe took the crystal's hit alone")
	var lost: float = World.HEALTH - world.combat.health_of(behind)
	var share: float = card.base_damage * CarrierShard.SHARD_DAMAGE
	check(lost >= share - 0.01 and lost <= share * CarrierShard.SHARDS + 0.01, "the foe behind took shards' hits: %s" % lost)
	check(is_equal_approx(fmod(lost + 0.001, share), 0.001), "each a shard's share: %s" % lost)
	world.free_all()


## Plow makes a crystal a battering ram: it rams on carrying the foe it broke on, its shards bursting
## out of that hit all the same.
func test_with_plow_it_rams_on_and_still_shatters() -> void:
	_target(Vector2(60.0, 0.0))
	var tag: int = _cast_with(&"shard", [&"plow"], 0, Vector2.ZERO)
	_steps_to_first_hit(60)
	check_equal(_slots(tag).size(), 1 + CarrierShard.SHARDS, "the crystal lives on beside its shards")


## The body it broke on is never hit by its shards, wherever along a step the crystal met it: they
## burst out of its middle, on it, and spare it until they have left it (from the hit's point, a shard
## smaller than the crystal was off it at some distances, and all five hit it at once).
func test_its_shards_never_hit_the_body_it_broke_on() -> void:
	var card: CarrierCard = _carrier_card(&"shard")
	for x: float in [70.0, 73.0, 77.0, 81.0]:
		var world := _real_world()
		world.add_wizard([&"shard"] as Array[StringName])
		var front: Node2D = world.add_enemy(&"F", Vector2(x, 0.0))
		world.press()
		world.run(1.0, 1.0)
		check_equal(World.HEALTH - world.combat.health_of(front), float(card.base_damage), "a foe %d px off took the crystal's hit alone" % roundi(x))
		world.free_all()


## The card rules' world (real actors and Combat) with a staff of no cooldown.
func _real_world() -> World:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"thrower"
	staff.slots = 16
	staff.cooldown = 0.0
	return World.new(root, shelf, staff)


## A crystal that lives on through its hit (Plow) shatters once: the foe after the first breaks
## nothing more.
func test_a_ramming_crystal_shatters_once() -> void:
	_target(Vector2(60.0, 0.0))
	_target(Vector2(120.0, 0.0))
	var tag: int = _cast_with(&"shard", [&"plow"], 0, Vector2.ZERO)
	_tick(90)
	check_equal(_born(tag), 1 + CarrierShard.SHARDS, "one crystal and one fan")
