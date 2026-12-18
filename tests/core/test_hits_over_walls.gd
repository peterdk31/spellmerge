extends "res://tests/support/suite.gd"
## Hits on a body drawn over a wall (the owner, 2026-12-08: "I can't hit enemies that are right in
## front of the decorations (tables with skulls)", the crypt's ossuary niches): a body's hit shape is
## drawn above its feet (`Hurtbox.offset`), so one standing right in front of a wall has its shape
## up over the wall's face, and a bolt, a beam or a swing was cut short at the wall's foot before it
## got there (`ProjectileTargets.drawn_over_wall`, `past_wall`, `sight_point`). A foe here stands as
## the ossuary in arena_08 and arena_14 would have it: a 128 x 32 block of wall, the foe's feet a
## body's radius in front of its foot, its shape a bone husk's offset above them.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")

## The ossuary block, its foot (south face) on y = 0.
const WALL: Rect2 = Rect2(-64.0, -32.0, 128.0, 32.0)
## Where the foe's shape is drawn from its feet (a bone husk's `Hurtbox.offset`).
const OFFSET: Vector2 = Vector2(0.0, -14.0)
## A foe standing right in front of the block: its feet a body's radius off the foot.
const IN_FRONT: Vector2 = Vector2(0.0, 7.0)
## A foe standing right behind it.
const BEHIND: Vector2 = Vector2(0.0, -39.0)
## A second block north of the first, so a foe standing BEHIND (between the two) is itself drawn over
## a wall: one the new rule is asked about, and must still hide.
const WALL_NORTH: Rect2 = Rect2(-64.0, -80.0, 128.0, 32.0)
## The foe's drawn head, from its feet (aimed at with a mouse).
const HEAD: Vector2 = Vector2(0.0, -27.0)


## Health the foe standing at `feet` lost to one cast of `card` from `from` aimed at `aim_at`.
func _lost(card: StringName, feet: Vector2, from: Vector2, aim_at: Vector2, walls: Array[Rect2] = [WALL]) -> int:
	var arena := ArenaScript.new(root)
	arena.projectiles.set_walls(walls)
	var foe: Node2D = arena.add_imp(feet, ArenaScript.IMP_HEALTH, OFFSET)
	arena.place_caster(0, from)
	arena.install_cards(0, 0, [card])
	arena.cast(0, 0, (aim_at - from).normalized())
	arena.run(0.8)
	var lost: int = arena.lost(foe)
	arena.free_all()
	return lost


## A caster `distance` from the drawn body of a foe in front of the block, `degrees` round from
## its east (90: straight below), never inside the wall.
func _round_foe(degrees: float, distance: float) -> Vector2:
	var at: Vector2 = IN_FRONT + OFFSET + Vector2(cos(deg_to_rad(degrees)), sin(deg_to_rad(degrees))) * distance
	return Vector2(at.x, maxf(at.y, 4.0))


func test_a_bolt_aimed_at_the_head_of_a_foe_in_front_of_a_wall_hits_it() -> void:
	for degrees: float in [45.0, 135.0]:
		check(_lost(&"bolt", IN_FRONT, _round_foe(degrees, 80.0), IN_FRONT + HEAD) > 0, "a bolt from %d degrees aimed at the head of a foe in front of the ossuary hits it" % degrees)


func test_a_bolt_from_low_aside_hits_a_foe_in_front_of_a_wall() -> void:
	for degrees: float in [20.0, 160.0]:
		check(_lost(&"bolt", IN_FRONT, _round_foe(degrees, 80.0), IN_FRONT + OFFSET) > 0, "a bolt from %d degrees aimed at the body of a foe in front of the ossuary hits it" % degrees)


func test_a_beam_hits_a_foe_in_front_of_a_wall() -> void:
	for degrees: float in [20.0, 45.0, 135.0]:
		check(_lost(&"beam", IN_FRONT, _round_foe(degrees, 80.0), IN_FRONT + OFFSET + Vector2(0.0, -7.0)) > 0, "a beam from %d degrees hits a foe in front of the ossuary" % degrees)


func test_a_swing_hits_a_foe_in_front_of_a_wall_from_beside_it() -> void:
	for degrees: float in [0.0, 45.0, 70.0, 135.0, 180.0]:
		check(_lost(&"katana", IN_FRONT, _round_foe(degrees, 20.0), IN_FRONT + OFFSET) > 0, "a swing from %d degrees hits a foe in front of the ossuary" % degrees)


func test_a_foe_behind_a_wall_is_still_hidden_by_it() -> void:
	var below: Vector2 = Vector2(0.0, 60.0)
	for card: StringName in [&"bolt", &"beam"]:
		check(_lost(card, BEHIND, below, BEHIND + OFFSET) == 0, "a %s from in front of the ossuary does not hit a foe behind it" % card)
	check(_lost(&"katana", BEHIND, Vector2(0.0, 6.0), BEHIND + OFFSET) == 0, "a swing from in front of the ossuary does not hit a foe behind it")


func test_a_foe_behind_a_wall_drawn_over_another_is_still_hidden() -> void:
	var both: Array[Rect2] = [WALL, WALL_NORTH]
	var below: Vector2 = Vector2(0.0, 60.0)
	for card: StringName in [&"bolt", &"beam"]:
		check(_lost(card, BEHIND, below, BEHIND + OFFSET, both) == 0, "a %s from in front of the ossuary does not hit a foe behind it, drawn over the next wall" % card)
		check(_lost(card, BEHIND, below + Vector2(40.0, 0.0), BEHIND + OFFSET, both) == 0, "a %s from aside does not hit a foe behind the ossuary, drawn over the next wall" % card)
	check(_lost(&"katana", BEHIND, Vector2(0.0, 6.0), BEHIND + OFFSET, both) == 0, "a swing from in front of the ossuary does not hit a foe behind it, drawn over the next wall")


func test_a_foe_in_front_of_a_wall_is_not_hit_through_it_from_behind() -> void:
	var above: Vector2 = Vector2(0.0, -90.0)
	for card: StringName in [&"bolt", &"beam"]:
		check(_lost(card, IN_FRONT, above, IN_FRONT + OFFSET) == 0, "a %s from behind the ossuary does not hit a foe in front of it" % card)
