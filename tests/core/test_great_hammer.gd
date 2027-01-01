extends "res://tests/support/suite.gd"
## The Hammer in a wizard's hands (`CarrierHammer` with a `weapon_size`; the owner, 2027-01-01: "it needs to feel more
## impactful"): a head twice a foe's, the same pace and damage, that flattens who it lands on and comes down on whoever
## stands nearest along the aim however long its handle. A foe's is the card itself: content/spells/carriers/hammer/test_hammer.gd.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const CreatureLookScript := preload("res://gameplay/ai/creature_look.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const CARD: CarrierCard = preload("res://content/spells/carriers/hammer/hammer.tres")
const STEP: float = 1.0 / 60.0
const SIDES: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var _arena: ArenaScript = null


func before_each() -> void:
	_arena = ArenaScript.new(root)


func after_each() -> void:
	_arena.free_all()


func _again() -> void:
	after_each()
	before_each()


## One slam of `cards` along `aim` from (0, 0), and its spell.
func _slam(cards: Array, aim: Vector2 = Vector2.RIGHT) -> CompiledSpell:
	var spell: CompiledSpell = _arena.install_cards(0, 0, cards).nodes[0]
	_arena.spells.cast_staff(0, 0, Vector2.ZERO, aim, 100.0)
	_arena.run(1.5)
	return spell


func test_it_keeps_the_pace_and_damage_of_a_foes_and_is_twice_its_size() -> void:
	var move: CarrierCard = CARD.in_hands(false)
	check(CARD.in_hands(true) == CARD, "a foe's is the card itself")
	check_equal([move.base_damage, move.wind_up, move.wind_down, move.lifetime], [CARD.base_damage, CARD.wind_up, CARD.wind_down, CARD.lifetime], "as fast and as hard")
	check_equal([move.weapon_size, CARD.weapon_size, CARD.crush, CARD.lands_cue], [2.0, 1.0, 0.0, &""], "only the wizard's is great")
	var mine: CompiledSpell = _arena.install_cards(0, 0, ["hammer"]).nodes[0]
	check_equal(CarrierHammer.face_reach(mine), floorf(CarrierHammer.FACE_HALF * 2.0 + 0.5), "its head's end is twice as wide")


func test_only_what_is_under_its_head_is_hit() -> void:
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["hammer"]).nodes[0]
	var reach: float = CarrierHammer.face_reach(spell) + ArenaScript.IMP_RADIUS
	var under: Array[Node2D] = []
	var beside: Array[Node2D] = []
	var middle := Vector2(spell.ray_length, 0.0)
	for way: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		under.append(_arena.add_imp(middle + way * (reach - 1.0)))
		beside.append(_arena.add_imp(middle + way * (reach + 1.5)))
	var behind: Node2D = _arena.add_imp(Vector2(-14.0, 0.0))
	_slam(["hammer"])
	for foe in under:
		check_equal(_arena.lost(foe), 5, "under its end")
	for foe in beside:
		check_equal(_arena.lost(foe), 0, "beside it, nobody")
	check_equal(_arena.lost(behind), 0, "nor behind its caster")


## Lumber's and Reach's longer handles used to carry the head past whoever stood close (today's a foe's still does).
func test_a_longer_handle_still_lands_on_who_stands_close() -> void:
	for cards: Array in [["hammer"], ["reach", "hammer"], ["lumber", "hammer"], ["bigger", "hammer"], ["bigger", "reach", "hammer"]]:
		for away: float in [12.0, 16.0, 22.0, 40.0]:
			var near: Node2D = _arena.add_imp(Vector2(away, 0.0))
			var spell: CompiledSpell = _slam(cards)
			check(_arena.lost(near) > 0, "%s strikes one %.0f px off (%.0f px long)" % [cards, away, spell.ray_length])
			_again()


func test_it_lands_on_the_nearest_and_at_its_full_reach_on_nobody() -> void:
	var near: Node2D = _arena.add_imp(Vector2(40.0, 0.0))
	var far: Node2D = _arena.add_imp(Vector2(85.0, 0.0))
	var aside: Node2D = _arena.add_imp(Vector2(30.0, 45.0))
	_slam(["lumber", "hammer"])
	check(_arena.lost(near) > 0 and _arena.lost(far) == 0 and _arena.lost(aside) == 0, "the nearest along the aim, and only who is under the head")
	_again()
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["lumber", "hammer"]).nodes[0]
	_arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	_arena.cast(0, 0)
	_arena.run(spell.wind_up + STEP * 2.0)
	check(_arena.spells.poses().staff_land_point(0).distance_to(Vector2(spell.ray_length, 0.0)) < 1.0, "with nobody there, at its handle's end")


## A wall beside the aim hides who stands behind it: the head goes on to whoever it can strike.
func test_it_does_not_stop_for_who_a_wall_hides() -> void:
	var hidden: Node2D = _arena.add_imp(Vector2(44.0, 17.0))
	var far: Node2D = _arena.add_imp(Vector2(80.0, -2.0))
	_arena.add_wall(Rect2(32.0, 8.0, 24.0, 8.0))
	_slam(["lumber", "hammer"])
	check_equal(_arena.lost(hidden), 0, "not through the wall")
	check(_arena.lost(far) > 0, "the one beyond it is struck")


## A wall on any side, and a corner: who stands between it and the caster is struck, and nobody through it.
func test_walls_on_every_side_and_a_corner() -> void:
	for way in SIDES:
		for cards: Array in [["hammer"], ["lumber", "hammer"]]:
			var foe: Node2D = _arena.add_imp(way * 10.0)
			var beyond: Node2D = _arena.add_imp(way * 60.0)
			_arena.projectiles.set_walls([Rect2(way * 32.0 - Vector2(16.0, 16.0), Vector2(32.0, 32.0))] as Array[Rect2])
			_slam(cards, way)
			check(_arena.lost(foe) > 0, "%s %s: who has their back to the wall" % [cards, way])
			check_equal(_arena.lost(beyond), 0, "%s %s: nobody beyond it" % [cards, way])
			_again()
	var cornered: Node2D = _arena.add_imp(Vector2(9.0, -9.0))
	_arena.projectiles.set_walls([Rect2(16.0, -48.0, 32.0, 96.0), Rect2(-48.0, -48.0, 96.0, 32.0)] as Array[Rect2])
	_slam(["hammer"], Vector2(1.0, -1.0).normalized())
	check(_arena.lost(cornered) > 0, "in a corner")


func test_it_strikes_over_and_beside_a_pit() -> void:
	var foe: Node2D = _arena.add_imp(Vector2(34.0, 0.0))
	_arena.projectiles.grid().add_hole(Rect2(10.0, 10.0, 60.0, 40.0))
	_slam(["hammer"])
	check_equal(_arena.lost(foe), 5, "at a pit's edge")
	_again()
	foe = _arena.add_imp(Vector2(40.0, 0.0))
	_arena.projectiles.grid().add_hole(Rect2(10.0, -20.0, 16.0, 40.0))
	_slam(["hammer"])
	check_equal(_arena.lost(foe), 5, "across one")


func test_it_throws_who_it_strikes_ahead_never_back() -> void:
	_arena.pushable = true
	var foes: Array[Node2D] = []
	for at: Vector2 in [Vector2(20.0, 0.0), Vector2(30.0, 0.0), Vector2(38.0, 0.0), Vector2(30.0, 9.0)]:
		foes.append(_arena.add_imp(at))
	var was: PackedFloat32Array = PackedFloat32Array()
	for foe in foes:
		was.append(foe.global_position.x)
	_slam(["hammer"])
	for n in foes.size():
		check(foes[n].global_position.x > was[n] + 10.0, "foe %d is thrown on ahead (%.0f to %.0f)" % [n, was[n], foes[n].global_position.x])


func test_a_hit_and_a_miss_have_cues_of_their_own() -> void:
	var told: Array[StringName] = []
	_arena.bus.cue_shown.connect(func(_actor: int, cue: StringName, _at: Vector2, _aim: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == &"hammer_slam" or cue == &"hammer_thud":
			told.append(cue))
	var ends: Array[int] = [0]
	_arena.bus.carrier_ended.connect(func(_actor: int, _card: StringName, _at: Vector2, _aim: Vector2, _size: float, _tint: Color, _look: int) -> void: ends[0] += 1)
	_slam(["hammer"])
	check_equal(told, [&"hammer_thud"] as Array[StringName], "the floor alone")
	told.clear()
	_arena.add_imp(Vector2(30.0, 0.0))
	_arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0)
	_arena.run(1.0)
	check_equal(told, [&"hammer_slam"] as Array[StringName], "somebody")
	check_equal(ends[0], 0, "and not its card's own besides")


## Its head stays where it struck while its caster walks on.
func test_its_head_stays_where_it_struck() -> void:
	_arena.install_cards(0, 0, ["hammer"])
	_arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT, Vector2.ZERO)
	_arena.cast(0, 0)
	_arena.run(0.25)
	_arena.run(STEP)
	var struck: Vector2 = _arena.spells.poses().staff_land_point(0)
	_arena.move_caster(0, Vector2(-5.0, 3.0))
	_arena.spells.set_aim(0, Vector2(-5.0, 3.0), Vector2.RIGHT, Vector2(-5.0, 3.0))
	_arena.run(STEP * 2.0)
	check((_arena.spells.poses().staff_land_point(0) + Vector2(-5.0, 3.0)).distance_to(struck) < 0.5, "stuck in the floor")


## Every card that works on a foe's works on this: a hit, a burst where it lands, more slams.
func test_cards_work_on_it() -> void:
	for cards: Array in [["bigger", "hammer"], ["hold", "hammer"], ["blast", "hammer"], ["echo", "hammer"], ["penta", "hammer"], ["nova", "hammer"], ["mirror", "hammer"], ["fire", "hammer"], ["frost", "hammer"], ["on_hit", "hammer", "bolt"], ["on_expire", "hammer", "bolt"]]:
		var foe: Node2D = _arena.add_imp(Vector2(30.0, 0.0))
		var one: int = _slam(["hammer"]).hit.damage as int
		var plain: int = _arena.lost(foe)
		_again()
		# (Penta's five meet in the middle of their ring, round their caster here.)
		foe = _arena.add_imp(Vector2(4.0 if cards[0] == "penta" else 30.0, 0.0))
		_slam(cards)
		check(plain == one and _arena.lost(foe) > 0, "%s: %d of %d" % [cards, _arena.lost(foe), plain])
		_again()


## The hold its crash gives its caster fits in its wind-down: held down, blows come as fast as a foe's, whose hold is shorter.
func test_held_down_its_blows_come_as_fast_on_a_foe_as_on_the_floor() -> void:
	var gaps: Array[PackedFloat32Array] = [_gaps(false), _gaps(true)]
	for of in gaps.size():
		check(gaps[of].size() >= 3, "it strikes again and again")
		for gap in gaps[of]:
			check(absf(gap - (CARD.wind_up + CARD.wind_down)) <= 2.5 * STEP, "%s: %.3f s between two blows" % ["on a foe" if of == 1 else "on the floor", gap])


## The seconds between a wizard's blows while its button is held, with an imp under each or nobody.
func _gaps(on_a_foe: bool) -> PackedFloat32Array:
	var world := WizardFixture.new(root)
	var body: Actor = world.wizard(0, Vector2(300.0, 300.0), [[&"hammer"], [], [], []], ArenaScript.plain_staff(1))
	var target: Node2D = null
	if on_a_foe:
		target = own(Node2D.new()) as Node2D
		root.add_child(target)
		world.combat.register_actor(target, 1000.0, 7.0)
		Actor.set_place_of(target, body.aim_pivot() + Vector2(30.0, 0.0))
	var at: PackedFloat32Array = PackedFloat32Array()
	var now: Array[float] = [0.0]
	world.bus.cue_shown.connect(func(_actor: int, cue: StringName, _at: Vector2, _aim: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == (&"hammer_slam" if on_a_foe else &"hammer_thud"):
			at.append(now[0]))
	world.input.send_virtual_aim(0, Vector2.RIGHT)
	world.hold(0, &"staff_1")
	for n in 200:
		now[0] += STEP
		world.step_one(body, STEP)
		world.projectiles.step(STEP)
		world.spells.step(STEP)
		world.combat.step(STEP)
	world.free_all()
	var out: PackedFloat32Array = PackedFloat32Array()
	for n in range(1, at.size()):
		out.append(at[n] - at[n - 1])
	return out


## Who it crushes stands flat as long as the blow lies on them; a boss is not pressed, nor is who a foe's Hammer hits.
func test_it_presses_a_foe_flat_but_no_boss() -> void:
	var move: CompiledSpell = _arena.install_cards(0, 0, ["hammer"]).nodes[0]
	check(is_equal_approx(move.hit.crush, 0.22), "its hit says how long")
	check_equal(_arena.install_cards(0, 0, ["hammer"], 0.0, true).nodes[0].hit.crush, 0.0, "a foe's does not")
	check_equal(move.hit.scaled(0.5, 0.5).crush, 0.22, "an echo's blow lies on them too")
	var blast: CompiledSpell = _arena.install_cards(0, 0, ["blast", "hammer"]).nodes[0]
	check_equal([blast.blast_hit.crush, StaffCompiler.zap_hit(blast.hit).crush], [0.0, 0.0], "but no blast or zap")
	check_equal(CreatureLookScript.pressed(0.0), 1.0, "flat at once")
	check_equal(CreatureLookScript.pressed(CreatureLookScript.PRESS_SPRINGS), 0.0, "and whole again")
	var least: float = 0.0
	for n in 20:
		least = minf(least, CreatureLookScript.pressed(CreatureLookScript.PRESS_SPRINGS * float(n) / 20.0))
	check(least < -0.05, "springing up past whole")


## A crushing hit holds the foe down for its seconds and tells its look so; a boss, a wizard and a thing are hit and no more.
func test_its_hit_holds_a_foe_down_and_nobody_else() -> void:
	var world := Fixture.new(root)
	var boss: EnemyBase = ImpData.duplicate() as EnemyBase
	boss.boss = true
	var spell := CompiledSpell.new()
	spell.hit = HitProfile.new()
	spell.hit.damage = 5
	spell.hit.crush = 0.22
	var caster: Actor = world.actor(Vector2(200.0, 0.0), [&"health", &"hurtbox"] as Array[StringName], Fixture.Scripted.new())
	var tag: int = SpellTag.make(caster.id, 0, 1, 1)
	world.spells._profiles[tag] = spell
	for data: EnemyBase in [ImpData, boss, null]:
		var body: Actor = world.actor(Vector2.ZERO, [&"health", &"hurtbox"] as Array[StringName], Fixture.Scripted.new())
		body.data = data
		var told: Array[float] = []
		body.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void: told.append(world.combat.told_crush))
		world.bus.projectile_hit.emit(caster.id, body, Vector2.ZERO, tag, -1)
		var crushed: float = 0.22 if data == ImpData else 0.0
		check_equal(told, [crushed] as Array[float], "its look is told how long")
		check(world.table.held_left(body.id) >= 0.21 if crushed > 0.0 else world.table.held_left(body.id) < 0.2, "held down as long: %.2f s" % world.table.held_left(body.id))
	check_equal(world.combat.told_crush, 0.0, "and told of no other hit")
	world.free_all()


## One already held by a lighter hit is shown flat as soon as it is crushed, not when its first stop ends.
func test_one_already_held_is_shown_flat_at_once() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.actor(Vector2.ZERO, [&"health", &"hurtbox"] as Array[StringName], Fixture.Scripted.new())
	body.data = ImpData
	world.table.hold(body.id, 0.2)
	body.step(STEP)
	check(body._hold_shown, "its first stop is shown")
	var spell := CompiledSpell.new()
	spell.hit = HitProfile.new()
	spell.hit.damage = 5
	spell.hit.crush = 0.22
	var tag: int = SpellTag.make(0, 0, 1, 1)
	world.spells._profiles[tag] = spell
	world.bus.projectile_hit.emit(0, body, Vector2.ZERO, tag, -1)
	check(not body._hold_shown, "the crush is to be shown anew")
	body.step(STEP)
	check(body._hold_shown, "at its next step, still held")
	world.free_all()


## Where it will come down is found in the simulation's step: a look that asks (a drawn frame, as many as there are) leaves
## the targets' grid as it is, or two machines drawing at other rates part (`Carrier.lands_within`).
func test_a_look_that_asks_where_it_lands_changes_nothing() -> void:
	_arena.add_imp(Vector2(16.0, 0.0))
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["penta", "lumber", "hammer"]).nodes[0]
	_arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT, Vector2.ZERO)
	_arena.cast(0, 0)
	_arena.run(STEP * 4.0)
	var found: Vector2 = _arena.spells.poses().staff_land_point(0)
	check(found.length() < 31.0, "its staff winding up, it knows who stands close (%.0f px)" % found.length())
	_fills_nothing(func() -> void: _arena.spells.poses().staff_land_point(0), "the staff's look")
	# Its copies wind up once it has left, each played by a stand-in.
	_arena.run(spell.wind_up)
	var slams: CarrierHammer = CarrierHammer.of(_arena.spells)
	var winding: int = 0
	for at in slams.slam_slots():
		if slams.slam_on(at) and not slams.slam_impact(at).is_finite():
			winding += 1
	check(winding > 0, "copies wind up")
	var seen := StandInView.new()
	_fills_nothing(func() -> void: _arena.spells.read_stand_ins(seen), "the stand-ins' look")
	check(seen.count > 0, "and they are seen")


## `look` leaves the targets' grid as it is, though one came after the step, so the grid is due a filling.
func _fills_nothing(look: Callable, what: String) -> void:
	_arena.add_imp(Vector2(90.0, 90.0))
	check(_arena.projectiles._grid_stale, "due a filling")
	var fill: int = _arena.projectiles._grid_fill
	look.call()
	check_equal(_arena.projectiles._grid_fill, fill, "%s does not fill it" % what)
