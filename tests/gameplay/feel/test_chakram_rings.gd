extends "res://tests/support/suite.gd"
## A chakram's ring stays drawn for its whole flight (the owner, 2026-12-18: "the caster can still
## cast multiple chakrams if the cool downs allow it"): a ring whose staff a newer throw took over
## while it chases foes or flies home is drawn on its own (`StandInView.add_ring`, Feel's
## `stand_in_rings.gd`), and a caught one shrinks and fades into the hand, never gone in one jump.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const StandInsScript := preload("res://gameplay/feel/stand_ins.gd")
const RingsScript := preload("res://gameplay/feel/stand_in_rings.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const STEP: float = 1.0 / 60.0
## Rows looked at (a chakram starts with 4, and doubles).
const ROWS: int = 16

var _arena: ArenaScript = null
var _ins: StandInsScript = null


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_ins = StandInsScript.new(18)
	root.add_child(_ins)


func after_each() -> void:
	_ins.free()
	_arena.free_all()
	_arena = null


## One frame: the game's step, then the stand-ins drawn.
func _frame() -> void:
	_arena.run(STEP)
	_ins.step(_arena.spells.view.stand_ins(), _arena.projectiles.actors, STEP)


## The loose ring of the view at `at` (where its middle is), -1 for none.
static func _ring_at(view: StandInView, at: Vector2) -> int:
	for n in view.rings:
		if view.ring_at[n].is_equal_approx(at):
			return n
	return -1


func test_rings_thrown_in_a_row_are_each_drawn_until_caught() -> void:
	# Imps a jump apart round the caster, so each ring chains on a while: the staff (no cooldown) casts
	# again, taking the staff from the ring still out.
	for at: Vector2 in [Vector2(40.0, 0.0), Vector2(40.0, 95.0), Vector2(135.0, 95.0), Vector2(135.0, 0.0), Vector2(135.0, -95.0), Vector2(40.0, -95.0)]:
		_arena.add_imp(at, 999.0)
	_arena.install_cards(0, 0, ["chain", "chain", "chain", "chakram"], 0.0)
	var chakrams: CarrierChakram = CarrierChakram.of(_arena.spells)
	var casts: int = 0
	var most_out: int = 0
	var most_loose: int = 0
	var unseen: int = 0
	var twice: int = 0
	var caught_loose: int = 0
	var faded_smoothly: bool = true
	var loose_before: Dictionary = {}
	for _n in 600:
		if casts < 3 and _arena.spells.cooldown_left(0, 0) <= 0.0 and _arena.cast(0, 0):
			casts += 1
		_frame()
		var view: StandInView = _arena.spells.view.stand_ins()
		most_out = maxi(most_out, chakrams.throw_count())
		most_loose = maxi(most_loose, view.rings)
		# Every ring in the air is drawn: by its staff, or on its own where it is.
		for at in ROWS:
			if chakrams.throw_on(at) and not chakrams.on_staff(at) and _ring_at(view, chakrams.head_of(at)) < 0:
				unseen += 1
			if chakrams.throw_on(at) and chakrams.on_staff(at) and _ring_at(view, chakrams.head_of(at)) >= 0:
				twice += 1
		# A loose ring caught (gone from the view) is still drawn, going, and gone within GO_SECONDS.
		var loose_now: Dictionary = {}
		for n in view.rings:
			loose_now[view.ring_id[n]] = true
		for id: int in loose_before:
			if loose_now.has(id):
				continue
			caught_loose += 1
			var here: float = _ins.rings().here_of(id)
			faded_smoothly = faded_smoothly and here > 0.0 and here < 1.0
		loose_before = loose_now
		if casts >= 3 and chakrams.throw_count() == 0 and _ins.rings().shown() == 0:
			break
	check_equal(casts, 3, "three rings were thrown in a row")
	check(most_out >= 2, "several rings were in the air at once (%d)" % most_out)
	check(most_loose >= 1, "a ring a newer throw took the staff from was drawn on its own (%d)" % most_loose)
	check_equal(unseen, 0, "every ring in the air was drawn, every frame")
	check_equal(twice, 0, "and none twice: a ring its staff draws is no loose ring")
	check(caught_loose >= 1, "a loose ring was caught (%d)" % caught_loose)
	check(faded_smoothly, "each caught loose ring shrank and faded into the hand, not gone in one jump")
	check_equal(chakrams.throw_count(), 0, "every ring was caught")
	check_equal(_ins.rings().shown(), 0, "and none is drawn after")


func test_a_doubles_echo_ring_stays_see_through_to_its_catch() -> void:
	# A Double's other ring is an echo while its cast plays the staff; once a newer throw takes the
	# staff it is a loose ring, as see-through as its echo was, the same all the way to its catch.
	for at: Vector2 in [Vector2(40.0, 0.0), Vector2(40.0, 95.0), Vector2(135.0, 95.0), Vector2(135.0, 0.0), Vector2(135.0, -95.0), Vector2(40.0, -95.0)]:
		_arena.add_imp(at, 999.0)
	var chained: Array = ["chain", "chain", "chain", "chakram"]
	_arena.install_cards(0, 0, ["double"] + chained + chained, 0.0)
	var casts: int = 0
	var echoed: int = 0
	var changed: int = 0
	var was: Dictionary = {}
	for _n in 600:
		if casts < 2 and _arena.spells.cooldown_left(0, 0) <= 0.0 and _arena.cast(0, 0):
			casts += 1
		_frame()
		var view: StandInView = _arena.spells.view.stand_ins()
		for n in view.rings:
			var id: int = view.ring_id[n]
			if view.ring_echo[n] != 0:
				echoed += 1
				check(is_equal_approx(_ins.rings().alpha_of(id), StandInsScript.ECHO_ALPHA), "drawn as see-through as an echo")
			if was.has(id) and was[id] != view.ring_echo[n]:
				changed += 1
			was[id] = view.ring_echo[n]
		if casts >= 2 and CarrierChakram.of(_arena.spells).throw_count() == 0:
			break
	check_equal(casts, 2, "thrown twice")
	check(echoed > 0, "the first cast's echo ring flew on loose once the second took the staff")
	check_equal(changed, 0, "and no loose ring changed how see-through it is in flight")


func test_one_throw_draws_no_loose_ring() -> void:
	# Its staff draws it, out and back: nothing else does.
	_arena.add_imp(Vector2(40.0, 0.0), 999.0)
	_arena.install_cards(0, 0, ["chakram"], 5.0)
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	for _n in 120:
		_frame()
		most = maxi(most, _arena.spells.view.stand_ins().rings)
	check_equal(most, 0, "no loose ring")
	check_equal(_ins.rings().shown(), 0, "none drawn")


func test_the_batch_draws_each_loose_ring_once() -> void:
	var view := StandInView.new()
	var spell := CompiledSpell.new()
	spell.radius_scale = 1.5
	var poses: StaffPoses = _arena.spells.poses()
	view.add_ring(3, poses, spell, 0.2, 0.0, 0.9, 0, Vector2(30.0, 10.0), false)
	view.add_ring(4, poses, spell, 0.2, 0.0, 0.9, 0, Vector2(-20.0, 5.0), true)
	var rings: RingsScript = _ins.rings()
	rings.step(view, null, STEP)
	check_equal(rings.shown(), 2, "two instances")
	check_equal(rings.alpha_of(3), 1.0, "one its staff threw is opaque")
	check(is_equal_approx(rings.alpha_of(4), StandInsScript.ECHO_ALPHA), "one that was an echo is as see-through as an echo")
	check_equal(rings.batch().multimesh.visible_instance_count, 2, "in one batch")
	check_equal(rings.place_of(4), Vector2(-20.0, 5.0), "each where its ring is")
	view.rings = 1
	rings.step(view, null, STEP)
	check_equal(rings.shown(), 2, "the one caught is still drawn, going")
	check(rings.here_of(4) < 1.0 and rings.here_of(4) > 0.0, "part of the way gone")
	for _n in ceili(RingsScript.GO_SECONDS / STEP):
		rings.step(view, null, STEP)
	check_equal(rings.shown(), 1, "then gone, the other still drawn")


func test_an_infusion_colour_is_packed_whole() -> void:
	var colour := Color8(200, 17, 255)
	var packed: float = RingsScript.packed(colour)
	check_equal(int(packed), 200 * 65536 + 17 * 256 + 255, "8 bits a channel, exact in a float")


## What hurts most is seen best: an enemy's rings in flight are each drawn whole, its Double's other as its own,
## and turn pale over a few frames; a player's stay as they are.
func test_an_enemys_rings_are_drawn_whole_and_pale() -> void:
	var enemy: int = ActorSeats.enemy(_arena.projectiles.actors)
	var cards: Array[StringName] = [&"double", &"chakram", &"chakram"]
	_arena.spells.install_staff(enemy, 0, _arena.spells.compile_staff(cards, _arena.plain_staff(3)))
	_arena.projectiles.set_anchor(enemy, Vector2(100.0, 0.0))
	_arena.spells.cast_staff(enemy, 0, Vector2(100.0, 0.0), Vector2.LEFT, 999.0)
	var chakrams: CarrierChakram = CarrierChakram.of(_arena.spells)
	var most: int = 0
	var unlike: int = 0
	var pales: Dictionary = {}
	for _n in 240:
		_frame()
		var view: StandInView = _arena.spells.view.stand_ins()
		most = maxi(most, view.rings)
		for n in view.rings:
			var id: int = view.ring_id[n]
			unlike += 0 if view.ring_foe[n] == 1 and _ins.rings().alpha_of(id) == 1.0 and not _ins.is_drawn(id) else 1
			(pales.get_or_add(id, []) as Array).append(_ins.rings().foe_of(id))
		if most > 0 and chakrams.throw_count() == 0:
			break
	check_equal(most, 2, "both rings are drawn on their own")
	for id: int in pales:
		var pale: Array = pales[id]
		check(pale[0] > 0.0 and pale[0] < 0.5 and pale[-1] == 1.0, "each turns pale over a few frames")
	check_equal(unlike, 0, "whole, and once: no see-through echo beside it")
