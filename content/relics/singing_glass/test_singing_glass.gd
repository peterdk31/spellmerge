extends "res://tests/support/relic_rig.gd"
## The Singing Glass (content/relics/singing_glass/; the owner, 2026-12-28): used, every enemy shot in its user's room
## is gone in that tick and breaks outwards from its user; nothing it carried comes, and it hurts nobody.
const ActorsScript := preload("res://core/actors/actors.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ID: StringName = &"singing_glass"
const HERE := Rect2(-200.0, -200.0, 400.0, 400.0)
const NEXT := Rect2(200.0, -200.0, 400.0, 400.0)
const LONG: float = 20.0

var _refused: Array[String] = []
var _shots: ManagerScript


func before_each() -> void:
	super()
	_refused.clear()
	_world.bus.inventory_refused.connect(func(_player: int, reason: String) -> void: _refused.append(reason))
	_shots = _world.projectiles
	_shots.grid().add_place(HERE)
	_shots.grid().add_place(NEXT)


func _use(body: Actor) -> void:
	_refused.clear()
	_world.bus.quick_use_requested.emit(0, body.inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), ID))


## A shot of `caster`'s spells at `at`, standing nearly still.
func _shot(caster: int, at: Vector2) -> int:
	return _shots.spawn(caster, at, Vector2(1.0, 0.0), LONG, 3.0, ManagerScript.LAYER_POST, 0, SpellTag.make(caster, 0, 0, 1))


func test_it_is_an_active_relic_that_breaks_shots() -> void:
	var relic: RelicBase = _check_active_relic(ID)
	check(relic != null and relic.tier == LootTier.VERY_RARE, "a very rare relic")
	var breaks := relic.active_use.effect as BreakShotsUse
	check(breaks != null and breaks.shatter != null, "it breaks shots")
	check(relic.active_use.cooldown >= 45.0, "a long wait between")
	check(relic.description.length() <= 90, "its text is short")
	check(BreakShotsUse.new().problems().size() == 1, "one with no shatter is a mistake")


func test_no_enemy_may_wear_it() -> void:
	var relic := root.get_node("Registry").call(&"get_resource", &"relics", ID) as RelicBase
	check(not relic.foe_problems(true).is_empty(), "refused in an enemy's data")


func test_every_enemy_shot_in_the_room_is_gone_and_breaks_from_its_user() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var target: Node2D = _foe(Vector2(100.0, 0.0))
	var foe: int = body.actors.open(ActorsScript.TEAM_ENEMIES, 0)
	var seen: Dictionary = _watch(target)
	var theirs: Array[int] = [_shot(foe, Vector2(60.0, 0.0)), _shot(foe, Vector2(-150.0, -150.0))]
	var other_room: int = _shot(foe, Vector2(420.0, 0.0))
	var mine: int = _shot(body.id, Vector2(30.0, 30.0))
	var turned: int = _shot(foe, Vector2(40.0, 40.0))
	_shots.deflect_shot(turned, body.id, Vector2.ZERO, _world.spells.current_tag(body.id, 0))
	_use(body)
	check_equal(_refused, [] as Array[String], "nothing refused")
	check(not theirs.any(func(slot: int) -> bool: return _shots.is_alive(slot)), "the room's are gone in that tick")
	check(_shots.is_alive(other_room), "another room's fly on")
	check(_shots.is_alive(mine) and _shots.is_alive(turned), "its user's own and one turned back fly on")
	check_equal(_shots.breaks.rows, theirs.size(), "each is told to break, once")
	check_equal(_shots.breaks.origin.count(body.place()), theirs.size(), "outwards from its user")
	check_equal(_landed_on(seen), [0, 0, 0.0], "nobody is hurt")
	check(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID) > 0.0, "it recharges")


func test_with_nothing_in_the_air_it_is_spent_all_the_same() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	_use(body)
	check_equal(_refused, [] as Array[String], "not refused")
	check(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID) > 0.0, "it recharges")
	check_equal(_shots.breaks.rows, 0, "nothing breaks")


func test_a_broken_black_hole_does_not_collapse() -> void:
	var body: Actor = _wizard([&"black_hole"], ID)
	var hole: CarrierBlackHole = _world.spells._carriers[&"black_hole"] as CarrierBlackHole
	body.spells.cast_staff(body.id, 0, body.place(), Vector2.RIGHT, 200.0)
	for n in 240:
		if hole._bh_slot.size() > 0:
			break
		_world.run(1)
	check_equal(hole._bh_slot.size(), 1, "a hole is open")
	var ends: Array[int] = [0, 0]
	_world.bus.carrier_ended.connect(func(_caster: int, _card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void: ends[0] += 1)
	_world.bus.carrier_spell_ended.connect(func(_actor: int, _tag: int) -> void: ends[1] += 1)
	# (For whom every wizard's shot is an enemy's.)
	_world.spells.break_shots(HERE.merge(NEXT), ActorsScript.TEAM_ENEMIES)
	check_equal(hole._bh_slot.size(), 0, "it is gone with its shot")
	_world.run(1)
	check_equal(ends, [0, 1] as Array[int], "without its collapse, and its look is told to go")
