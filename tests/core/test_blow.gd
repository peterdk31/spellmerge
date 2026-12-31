extends "res://tests/support/suite.gd"
## Homing, Bounce, Chain and Pierce on the melee weapons (core/spells/blow.gd; docs/CARRIERS.md, "A blow
## goes on"): what each does on each of the eight, beside the same cast without the card.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const WEAPONS: Array[StringName] = [&"katana", &"scythe", &"claws", &"flail", &"whip", &"javelin", &"hammer", &"chakram"]
## Long enough for a whirl or a throw to be over.
const SECONDS: float = 2.0

## The bodies hit in the last `_play`, in order.
var _hits: Array[Node] = []


## A cast of `cards` along +x at imps standing at `places`, with a wall over each of `walls`: how often each
## imp was hit.
func _play(cards: Array, places: Array[Vector2], walls: Array[Rect2] = [], health: float = ArenaScript.IMP_HEALTH, mate: Vector2 = Vector2.INF) -> PackedInt32Array:
	var arena := ArenaScript.new(root)
	_hits.clear()
	arena.bus.hit_landed.connect(func(_caster: int, target: Node, _amount: int, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void: _hits.append(target))
	for wall: Rect2 in walls:
		arena.add_wall(wall)
	var imps: Array[Node2D] = []
	for i in places.size():
		imps.append(arena.add_imp(places[i], health if i == 0 else ArenaScript.IMP_HEALTH))
	if mate.is_finite():
		arena.add_mate(mate, 1)
	arena.install_cards(0, 0, cards)
	arena.cast(0, 0)
	arena.run(SECONDS)
	var out := PackedInt32Array()
	for imp in imps:
		out.append(_hits.count(imp))
	arena.free_all()
	return out


func _spell(cards: Array) -> CompiledSpell:
	var arena := ArenaScript.new(root)
	var spell: CompiledSpell = arena.install_cards(0, 0, cards).casts[0].group.spells[0]
	arena.free_all()
	return spell


## How far out `weapon` strikes, and a place it surely strikes on its aim.
func _reach(weapon: StringName) -> float:
	return Carriers.of(_spell([weapon]).carrier).reach_of(_spell([weapon]))


func _in_reach(weapon: StringName) -> Vector2:
	return Vector2(_spell([weapon]).ray_length * 0.9, 0.0)


func test_chain_jumps_from_who_it_struck_to_the_nearest_others() -> void:
	for weapon in WEAPONS:
		var first: Vector2 = _in_reach(weapon)
		var places: Array[Vector2] = [first, first + Vector2(40.0, 70.0), first + Vector2(40.0, 150.0), first + Vector2(40.0, 330.0)]
		var bare: PackedInt32Array = _play([weapon], places)
		var chained: PackedInt32Array = _play([&"chain", weapon], places)
		check(bare[0] > 0 and bare[1] == 0 and bare[2] == 0, "a bare %s strikes the one in reach: %s" % [weapon, bare])
		check(chained[1] > 0 and chained[2] > 0, "Chain on a %s jumps twice: %s" % [weapon, chained])
		check_equal(chained[3], 0, "and not past its range (%s)" % weapon)
		# (A chakram's ring flies on itself, and may miss it on its way home.)
		check(chained[0] == bare[0] or weapon == &"chakram", "never back to the one it came from (%s)" % weapon)
		check_equal(_play([&"chain", weapon], [first])[0], bare[0], "with nobody else near it does nothing more (%s)" % weapon)


func test_chain_goes_on_from_one_it_killed_and_stops_at_a_wall() -> void:
	for weapon in WEAPONS:
		var first: Vector2 = _in_reach(weapon)
		var places: Array[Vector2] = [first, first + Vector2(40.0, 70.0)]
		check(_play([&"chain", weapon], places, [], 0.5)[1] > 0, "the blow of a %s that kills jumps on" % weapon)
		var wall: Array[Rect2] = [Rect2(first.x - 200.0, 32.0, 500.0, 8.0)]
		check_equal(_play([&"chain", weapon], places, wall)[1], 0, "a wall between stops it (%s)" % weapon)


func test_bounce_comes_back_off_a_wall_to_the_same_foe() -> void:
	for weapon in WEAPONS:
		var first: Vector2 = _in_reach(weapon)
		var wall: Array[Rect2] = [Rect2(first.x + 60.0, -200.0, 32.0, 400.0)]
		var bare: PackedInt32Array = _play([weapon], [first], wall)
		check(_play([&"bounce", weapon], [first], wall)[0] > bare[0], "a %s's blow comes back off the wall" % weapon)
		check_equal(_play([&"bounce", weapon], [first])[0], bare[0], "with no wall it does not (%s)" % weapon)


## What sets Bounce and Chain apart: Chain aims at the next foe wherever it stands, Bounce goes straight on.
func test_bounce_flies_straight_on_where_chain_turns() -> void:
	for weapon in WEAPONS:
		var first: Vector2 = _in_reach(weapon)
		var ahead: Array[Vector2] = [first, first + Vector2(170.0, 0.0)]
		var aside: Array[Vector2] = [first, first + Vector2(0.0, 85.0)]
		check(_play([&"bounce", weapon], ahead)[1] > 0, "Bounce on a %s flies on to one far ahead" % weapon)
		check_equal(_play([&"chain", weapon], ahead)[1], 0, "too far for Chain to jump (%s)" % weapon)
		check_equal(_play([&"bounce", weapon], aside)[1], 0, "and past one beside it (%s)" % weapon)
		check(_play([&"chain", weapon], aside)[1] > 0, "to which Chain jumps (%s)" % weapon)


func test_pierce_goes_through_to_the_one_behind() -> void:
	for weapon in WEAPONS:
		if weapon == &"whip":
			# A lash's hits spend its pierce, and always did (content/spells/carriers/whip/test_whip.gd).
			continue
		var first := Vector2(_reach(weapon) + 4.0, 0.0) if weapon != &"hammer" else _in_reach(weapon) + Vector2(16.0, 0.0)
		var places: Array[Vector2] = [first, first + Vector2(42.0, 0.0), first + Vector2(0.0, 45.0)]
		var bare: PackedInt32Array = _play([weapon], places)
		var pierced: PackedInt32Array = _play([&"pierce", weapon], places)
		check(bare[0] > 0 and bare[1] == 0, "a bare %s strikes the front one: %s" % [weapon, bare])
		check(pierced[1] > 0, "Pierce on a %s goes on to the one behind: %s" % [weapon, pierced])
		check_equal(pierced[0], bare[0], "the front one is struck no more (%s)" % weapon)
		# Two the weapon strikes by itself are each struck as often as without it.
		var near: Vector2 = _in_reach(weapon)
		var both: Array[Vector2] = [near - Vector2(6.0, 0.0), near + Vector2(4.0, 0.0)]
		check_equal(_play([&"pierce", weapon], both), _play([weapon], both), "no more for two both in reach (%s)" % weapon)
		# Not Reach: with nobody in front it goes no further.
		check_equal(_play([&"pierce", weapon], [first + Vector2(42.0, 0.0)])[0], 0, "alone out there it is out of reach (%s)" % weapon)


func test_a_whirl_leans_and_any_other_blow_turns_with_homing() -> void:
	for weapon in WEAPONS:
		var spell: CompiledSpell = _spell([weapon])
		# Well off the aim: a sweep's wedge is wide already.
		var at: Vector2 = DMath.rotated(_in_reach(weapon), deg_to_rad(95.0 if spell.arc > 0.0 else 84.0))
		if Carriers.of(spell.carrier).whirls(spell):
			at = Vector2(0.0, _reach(weapon) + 18.0)
		check_equal(_play([weapon], [at])[0], 0, "a bare %s misses a foe at %s" % [weapon, at])
		check(_play([&"homing", weapon], [at])[0] > 0, "Homing brings a %s to it" % weapon)


func test_bounce_goes_on_where_a_wall_stops_the_chain() -> void:
	# The one Chain would jump to stands behind a wall below; Bounce still comes back off the wall ahead.
	var places: Array[Vector2] = [Vector2(40.0, 0.0), Vector2(40.0, 70.0)]
	var walls: Array[Rect2] = [Rect2(-100.0, 36.0, 400.0, 8.0), Rect2(100.0, -200.0, 32.0, 230.0)]
	check_equal(_play([&"chain", &"bounce", &"katana"], places, walls), PackedInt32Array([2, 0]), "back to the first, and not through the wall")


## The caster is hurt by their own bounce as by any (docs/CARRIERS.md, `ATTACHED`): back off a wall with the foe
## it struck gone.
func test_a_bounce_may_come_back_to_its_caster() -> void:
	for foe_health: float in [0.5, ArenaScript.IMP_HEALTH]:
		var arena := ArenaScript.new(root)
		var guard: Node2D = arena.add_guard(0, Vector2.ZERO)
		var hits: Array[Node] = []
		arena.bus.hit_landed.connect(func(_caster: int, target: Node, _amount: int, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void: hits.append(target))
		arena.add_wall(Rect2(100.0, -200.0, 32.0, 400.0))
		arena.add_imp(Vector2(40.0, 0.0), foe_health)
		arena.install_cards(0, 0, [&"bounce", &"katana"])
		arena.cast(0, 0)
		arena.run(0.6)
		check_equal(hits.has(guard), foe_health < 1.0, "it hits its caster only with nobody left between (foe's health %s)" % foe_health)
		arena.free_all()


func test_homing_looks_without_striking_a_bell() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 1, [&"bell"])
	arena.cast(0, 1)
	arena.run(1.0)
	var bells: CarrierBell = CarrierBell.of(arena.spells)
	# Beside the katana's own sweep, within what Homing looks over.
	arena.place_caster(0, Vector2(-10.0, 84.0))
	arena.install_cards(0, 0, [&"homing", &"katana"])
	check(arena.cast(0, 0), "it swings")
	arena.run(0.6)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH, "a bell only looked past is not rung")
	arena.free_all()


func test_homing_goes_for_foes_only() -> void:
	var foe := Vector2(40.0, 60.0)
	check(_play([&"homing", &"whip"], [foe])[0] > 0, "it finds the foe")
	check(_play([&"homing", &"whip"], [foe], [], ArenaScript.IMP_HEALTH, Vector2(30.0, -30.0))[0] > 0, "with a teammate nearer it still goes for the foe")


func test_what_goes_on_carries_the_cards_of_the_blow() -> void:
	var arena := ArenaScript.new(root)
	arena.add_imp(Vector2(40.0, 0.0))
	var second: Node2D = arena.add_imp(Vector2(80.0, 60.0))
	arena.install_cards(0, 0, [&"chain", &"fire", &"katana"])
	arena.cast(0, 0)
	arena.run(0.6)
	check(arena.was_given(second, &"burn"), "the one it jumped to burns too")
	arena.free_all()


## The owner's standing choice: foes must not get harder to face. Their weapons are as they were.
func test_a_foes_weapon_does_not_have_them() -> void:
	var arena := ArenaScript.new(root)
	for weapon in WEAPONS:
		for card: StringName in [&"homing", &"bounce", &"chain", &"pierce"]:
			var ids: Array[StringName] = [card, weapon]
			var foe: CompiledStaff = arena.spells.compile_staff(ids, ArenaScript.plain_staff(2), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], true)
			var before: bool = (card == &"chain" and weapon == &"chakram") or (card == &"pierce" and weapon == &"whip")
			check_equal(foe.wasted.has(0), not before, "%s on a foe's %s" % [card, weapon])
			check(not arena.install_cards(0, 0, ids).wasted.has(0), "%s on a wizard's %s" % [card, weapon])
	arena.free_all()
