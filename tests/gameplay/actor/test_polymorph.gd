extends "res://tests/support/suite.gd"
## Being a sheep (`Polymorph`, gameplay/actor/README.md; the owner, 2026-12-27): what turns a body and what does
## not, what ends as it turns, what it can still do, how long, and what a sheep's own mind does. Real actors
## (tests/gameplay/ai/ai_fixture.gd).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
## The seconds it is one here.
const FOR: float = 5.0
const STEP: float = 1.0 / 60.0

var fx: Fixture
var caster: Actor
var _cues: Array[StringName] = []


func before_each() -> void:
	fx = Fixture.new(root, 0)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	_cues.clear()
	fx.bus.cue_shown.connect(func(_id: int, cue: StringName, _at: Vector2, _way: Vector2, _length: float, _tint: Color, _look: int) -> void: _cues.append(cue))
	caster = _wizard(0, Vector2(100.0, 240.0), [&"polymorph"])
	caster.aim = Vector2.RIGHT


func after_each() -> void:
	fx.free_all()


func _wizard(seat: int, at: Vector2, cards: Array) -> Actor:
	var staff := StaffBase.new()
	staff.id = &"shepherd"
	staff.slots = 3
	staff.max_mana = 1000.0
	staff.mana_regen = 0.0
	var body: Actor = fx.wizard(seat, at, null, staff, [cards, [], [], []])
	fx.players.append(body)
	return body


func _foe(at: Vector2, rows: Array = [], change: Callable = Callable()) -> Actor:
	var data: EnemyBase = Fixture.staffed(rows)
	data.max_health = 100.0
	if change.is_valid():
		change.call(data)
	return fx.imp(at, data)


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for body: Actor in fx.enemies + fx.players:
			if is_instance_valid(body) and body.is_inside_tree():
				body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)


## The caster's shot leaves and has had the time to arrive `at` pixels off.
func _cast(cards_seconds: float = 0.9) -> void:
	check(caster.caster.cast(0), "it is cast")
	_run(cards_seconds)


func test_the_shot_turns_an_enemy_for_three_seconds() -> void:
	var foe: Actor = _foe(Vector2(180.0, 240.0))
	foe.drive(null)
	var health: float = foe.health.health
	_cast()
	check(foe.is_polymorphed(), "a sheep")
	check(foe.health.health < health, "and hurt a little")
	check(_cues.has(SHEEP.turn_cue), "shown as it turns")
	var turned: float = foe.polymorph.age
	_run(3.0 - turned - 0.1)
	check(foe.is_polymorphed(), "still a sheep")
	check(_cues.has(SHEEP.warn_cue) and foe.polymorph.is_warning(), "it trembles")
	_run(0.2)
	check(not foe.is_polymorphed(), "itself again")
	check(_cues.has(SHEEP.back_cue), "shown as it turns back")
	check(Polymorph.turn(foe, SHEEP, FOR), "and may be turned again at once")


func test_a_hit_while_a_sheep_starts_its_time_anew_and_never_adds_to_it() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0))
	Polymorph.turn(foe, SHEEP, FOR)
	_run(3.0)
	_cues.clear()
	check(Polymorph.turn(foe, SHEEP, FOR), "hit again")
	check_equal(_cues, [SHEEP.refused_cue] as Array[StringName], "a little wool, not turned anew")
	check_equal(foe.polymorph.left, FOR, "all of its time from here")
	check(foe.polymorph.age > 2.9, "a sheep all along: %s" % foe.polymorph.age)
	check(Polymorph.turn(foe, SHEEP, 3.0), "by a shorter one")
	check_equal(foe.polymorph.left, FOR, "never for less")


func test_an_elite_is_one_for_as_long_and_a_boss_never() -> void:
	var elite: Actor = _foe(Vector2(300.0, 100.0))
	elite.elite_card = &"bolt"
	check(Polymorph.turn(elite, SHEEP, FOR), "an elite turns")
	check_equal(elite.polymorph.left, FOR, "for as long as anyone")
	var boss: Actor = _foe(Vector2(300.0, 200.0), [], func(data: EnemyBase) -> void: data.boss = true)
	check(not Polymorph.turn(boss, SHEEP, FOR), "a boss does not")
	check(boss.polymorph == null, "and nothing is made for it")
	var mini: Actor = _foe(Vector2(300.0, 300.0), [], func(data: EnemyBase) -> void: data.stagger = EnemyBase.MINI_BOSS)
	check(not Polymorph.turn(mini, SHEEP, FOR), "nor a mini boss")
	var soul: Actor = _foe(Vector2(300.0, 400.0))
	soul.belongs_to = caster.id
	check(not Polymorph.turn(soul, SHEEP, FOR), "nor what belongs to somebody")


func test_a_barrier_stops_it() -> void:
	var foe: Actor = _foe(Vector2(180.0, 240.0))
	foe.drive(null)
	fx.combat.give_barrier(foe, 1, 10.0, 0)
	_cast()
	check(not foe.is_polymorphed(), "the barrier took the hit whole")


func test_a_blast_of_it_turns_nobody_else() -> void:
	var foe: Actor = _foe(Vector2(180.0, 240.0))
	var near: Actor = _foe(Vector2(186.0, 262.0))
	foe.drive(null)
	near.drive(null)
	caster.caster.set_staff(0, [&"blast", &"polymorph"] as Array[StringName])
	_cast()
	check(foe.is_polymorphed(), "whom it hits")
	check(near.health.health < 100.0 and not near.is_polymorphed(), "its blast only hurts")


## An enemy that winds up when it is turned: the cast breaks and nothing leaves it while it is a sheep; it
## fights again after.
func test_an_enemy_casts_nothing_until_it_is_itself() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0), [["bolt"]])
	var casts: Array[int] = []
	fx.bus.actor_cast.connect(func(by: int, _body: Node) -> void:
		if by == foe.id:
			casts.append(0))
	for i in 240:
		if foe.caster.is_casting():
			break
		_run(STEP)
	check(foe.caster.is_casting(), "it winds up")
	var before: int = casts.size()
	Polymorph.turn(foe, SHEEP, FOR)
	check(not foe.caster.is_winding(0), "broken at once")
	_run(4.9)
	check_equal(casts.size(), before, "no cast as a sheep")
	check(not foe.caster.cast(0), "nor when asked")
	_run(4.0)
	check(casts.size() > before, "and it fights again")


## Whatever a wizard's hands hold ends: a beam, an orbit held on, a cast waiting, a burst still to leave.
func test_what_it_holds_ends() -> void:
	for cards: Array in [[&"beam"], [&"hold", &"orbit", &"bolt"], [&"scythe"], [&"nova", &"bolt"]]:
		after_each()
		before_each()
		var body: Actor = _wizard(1, Vector2(300.0, 240.0), cards)
		_run(0.05)
		body.caster.cast(0)
		_run(0.2)
		Polymorph.turn(body, SHEEP, FOR)
		_run(3.0 * STEP)
		var loose: int = fx.projectiles.get_count()
		check(not body.caster.is_holding(0), "%s: nothing held on" % [cards])
		for carrier: Carrier in (fx.spells.get("_carriers") as Dictionary).values():
			check(not carrier.in_hand(body.id), "%s: %s in no hand" % [cards, carrier.id()])
		_run(0.3)
		check(fx.projectiles.get_count() <= loose, "%s: and nothing more leaves" % [cards])


func test_a_dash_ends_where_it_is() -> void:
	var body: Actor = _wizard(1, Vector2(300.0, 240.0), [&"dash"])
	body.aim = Vector2.RIGHT
	_run(0.05)
	fx.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(160.0, 0.0), 0.4, SpellTag.make(body.caster_number(), 0, 0, 0))
	_run(0.1)
	check(body.mover.is_moving(), "it dashes")
	Polymorph.turn(body, SHEEP, FOR)
	_run(0.05)
	check(not body.mover.is_moving(), "no more")
	var at: Vector2 = body.place()
	_run(0.5)
	check(body.place().distance_to(at) < 2.0, "it stays there")


func test_a_player_walks_slowly_by_their_own_stick() -> void:
	var body: Actor = _wizard(1, Vector2(200.0, 100.0), [&"bolt"])
	var stick := Stick.new()
	own(stick)
	body.drive(stick)
	Polymorph.turn(body, SHEEP, FOR)
	_run(1.0)
	var way: float = body.place().x - 200.0
	check(way > 30.0 and way < 40.0, "%.1f px in a second" % way)
	check_equal(fx.projectiles.get_count(), 0, "its pressed staff casts nothing")


func test_time_runs_while_it_is_frozen() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0))
	Polymorph.turn(foe, SHEEP, FOR)
	for i in 3:
		fx.combat.apply_status(caster.id, foe, &"chill", 3.0, 1.0)
	check(foe.is_held(), "frozen")
	_run(1.0)
	check(foe.polymorph.left < 4.05, "%.2f s left" % foe.polymorph.left)


func test_its_touch_hurts_nobody_until_it_is_itself() -> void:
	var foe: Actor = _foe(caster.place() + Vector2(6.0, 0.0), [], func(data: EnemyBase) -> void: data.contact_damage = 5)
	foe.drive(null)
	Polymorph.turn(foe, SHEEP, FOR)
	var health: float = caster.health.health
	_run(2.0)
	check_equal(caster.health.health, health, "a sheep's touch")
	# Even when its hurt shape was registered again meanwhile (it fell and came back).
	foe.hurtbox.set_enabled(false)
	foe.hurtbox.set_enabled(true)
	_run(1.5)
	check_equal(caster.health.health, health, "registered again")
	_run(3.0)
	check(caster.health.health < health, "its own touch, after")


func test_it_dies_as_itself() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0))
	var died: Array = []
	fx.bus.enemy_died.connect(func(killer: int, enemy: Node, _at: Vector2, _shot: int) -> void: died.append([killer, enemy]))
	Polymorph.turn(foe, SHEEP, FOR)
	fx.combat.hit(caster.id, foe, 1000.0)
	_run(0.05)
	check_equal(died.size(), 1, "one death")
	if died.size() == 1:
		check(died[0][0] == caster.id and died[0][1] == foe, "its own, and its killer's")


func test_placed_anew_it_is_itself() -> void:
	Polymorph.turn(caster, SHEEP, FOR)
	check(caster.is_polymorphed(), "a wizard turns too")
	caster.placed()
	check(not caster.is_polymorphed(), "in the next room it is itself, with nothing left of it")


func test_a_wizard_that_goes_down_is_itself() -> void:
	Polymorph.turn(caster, SHEEP, FOR)
	caster.set_down(true)
	_run(0.05)
	check(not caster.is_polymorphed(), "downed as itself")


func test_whom_it_possessed_is_let_go_and_a_possessed_sheep_stays_possessed() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0))
	check(Possession.begin(caster, foe, 5.0) != null, "possessed")
	Polymorph.turn(foe, SHEEP, FOR)
	_run(0.1)
	check(foe.possessed_by != null and foe.is_polymorphed(), "a possessed sheep: still driven")
	Polymorph.turn(caster, SHEEP, FOR)
	_run(0.1)
	check(foe.possessed_by == null, "its possessor turned: it is let go")
	check_equal(caster.controller, caster.home_controller, "who comes home, a sheep")
	check(caster.is_polymorphed(), "as one")


## Its own mind: it grazes and wanders, presses nothing, runs from who hurts it, and stays on the floor.
func test_an_enemy_sheep_wanders_and_runs_when_hurt() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0), [["bolt"]])
	_run(0.2)
	Polymorph.turn(foe, SHEEP, FOR)
	var stood: int = 0
	var walked: int = 0
	for i in 180:
		var before: Vector2 = foe.place()
		_run(STEP)
		var went: float = before.distance_to(foe.place()) / STEP
		check(went <= SHEEP.walk_speed + 0.5, "never faster than its walk (%.1f)" % went)
		if went < 0.5:
			stood += 1
		else:
			walked += 1
		check(foe.intent.held_bits == 0, "it holds no staff")
	check(stood > 30 and walked > 30, "stood %d ticks, walked %d" % [stood, walked])
	var far: float = foe.place().distance_to(caster.place())
	fx.combat.hit(caster.id, foe, 1.0)
	_run(0.8)
	check(foe.polymorph.runs, "frightened")
	check(foe.place().distance_to(caster.place()) > far + 25.0, "it runs from the wizard: %.1f px" % (foe.place().distance_to(caster.place()) - far))


## Walks right and holds the first staff.
class Stick:
	extends ActorController

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = Vector2.RIGHT
		actor.intent.aim = Vector2.RIGHT
		if not actor.intent.is_held(0):
			actor.intent.press(0)
		actor.intent.hold(0, true)


## A Bell falls over it: it can walk about in it, and turns back there; and a bell it cast itself, left its
## hand, stands on.
func test_under_a_bell_it_is_a_sheep_in_a_bell() -> void:
	var ringer: Actor = _wizard(1, Vector2(200.0, 100.0), [&"bell"])
	ringer.aim = Vector2.RIGHT
	check(ringer.caster.cast(0), "a bell")
	_run(0.4)
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	check_equal(bells.bell_count(), 1, "it fell")
	if bells.bell_count() == 0:
		return
	var foe: Actor = _foe(bells.bell_at(0))
	check(Polymorph.turn(foe, SHEEP, FOR), "turned under it")
	check(Polymorph.turn(ringer, SHEEP, FOR), "and so is who cast it")
	_run(1.0)
	check(foe.is_polymorphed(), "a sheep")
	check(foe.place().distance_to(bells.bell_at(0)) < 26.0, "inside still")
	check(bells.bell_stands(0), "the bell stands")


## It walks into no pit by itself, and one that hovered over a pit hovers on as a sheep and falls when its hover
## ends, as anyone does: nobody is stuck or lost over one.
func test_over_a_pit() -> void:
	fx.projectiles.set_holes([Rect2(300.0, 160.0, 120.0, 160.0)] as Array[Rect2])
	var foe: Actor = _foe(Vector2(280.0, 240.0))
	check(Polymorph.turn(foe, SHEEP, FOR), "a sheep beside a pit")
	for i in 40:
		_run(0.1)
		check(not foe.is_falling(), "it keeps out of it")
	var flyer: Actor = _wizard(1, Vector2(280.0, 200.0), [])
	flyer.mover.hover_for(1.5)
	flyer.set_local_place(Vector2(340.0, 200.0))
	check(Polymorph.turn(flyer, SHEEP, FOR), "a sheep in the air")
	_run(0.5)
	check(flyer.is_polymorphed() and flyer.hovers() and not flyer.is_falling(), "it hovers on")
	_run(1.1)
	check(flyer.is_falling() or not fx.projectiles.grid().is_hole(flyer.place()), "and falls as its hover ends")
	_run(4.5)
	check(not flyer.is_falling() and not flyer.is_polymorphed(), "out of it again, and itself")


## The HUD is told while its seat's staffs are shut, and once as they open.
func test_the_seat_is_told_how_long_its_staffs_are_shut() -> void:
	var told: Array = []
	fx.bus.staffs_shut.connect(func(player: int, left: float, whole: float) -> void: told.append([player, left, whole]))
	_run(0.1)
	check(told.is_empty(), "nothing told while they are open: %s" % [told])
	check(Polymorph.turn(caster, SHEEP, FOR), "turned")
	_run(1.0)
	check(told.size() > 30, "told as it runs")
	check(told[-1][0] == 0 and absf(told[-1][1] - 4.0) < 0.1 and told[-1][2] == FOR, "four seconds of five left: %s" % [told[-1]])
	_run(FOR)
	check_equal(told[-1], [0, 0.0, 0.0], "and open again")


## Turned in the middle of a dash whose card blasts where it ends: it blasts nobody, now or later.
func test_a_dash_cut_short_strikes_nothing() -> void:
	# Where the dash ends; one hurt there by its blast; and nobody beside one cut short.
	var lands := Vector2.INF
	for pass_at in 3:
		after_each()
		before_each()
		var body: Actor = _wizard(1, Vector2(200.0, 100.0), [&"blast", &"dash"])
		body.aim = Vector2.RIGHT
		_run(0.05)
		check(body.caster.cast(0), "it dashes")
		for i in 60:
			_run(STEP)
			if body.mover.is_moving():
				break
		check(body.mover.is_moving(), "on its way")
		if pass_at == 0:
			_run(1.0)
			lands = body.place()
			continue
		var foe: Actor = _foe((lands if pass_at == 1 else body.place()) + Vector2(0.0, 24.0))
		foe.drive(null)
		if pass_at == 1:
			_run(1.0)
			check(foe.health.health < 100.0, "its blast hurts where it lands")
		else:
			Polymorph.turn(body, SHEEP, FOR)
			_run(1.0)
			check_equal(foe.health.health, 100.0, "beside where it was turned nobody is hurt")


## A frightened foe that is taken over walks at a sheep's walk, not its fright's.
func test_its_fright_is_its_own_mind_s() -> void:
	var foe: Actor = _foe(Vector2(300.0, 240.0))
	Polymorph.turn(foe, SHEEP, FOR)
	fx.combat.hit(caster.id, foe, 1.0)
	_run(0.2)
	check(foe.polymorph.runs, "it runs")
	var stick := Stick.new()
	own(stick)
	foe.drive(stick)
	_run(0.1)
	check(not foe.polymorph.runs, "driven by another it does not")


## A Chakram thrown before its thrower was turned flies on and home, never gone from one frame to the next.
func test_a_thrown_ring_flies_home_without_its_hand() -> void:
	var body: Actor = _wizard(1, Vector2(200.0, 100.0), [&"chakram"])
	body.aim = Vector2.RIGHT
	_run(0.05)
	check(body.caster.cast(0), "thrown")
	var rings := CarrierChakram.of(fx.spells)
	for i in 90:
		_run(STEP)
		if rings._ck_on.has(1) and rings._ck_at[rings._ck_on.find(1)].distance_to(body.place()) > 30.0:
			break
	var at: int = rings._ck_on.find(1)
	check(at >= 0, "in the air")
	if at < 0:
		return
	Polymorph.turn(body, SHEEP, FOR)
	_run(STEP * 2.0)
	check(rings._ck_on[at] == 1 and not rings.on_staff(at), "still in the air, on its own")
	var last: Vector2 = rings._ck_at[at]
	var most: float = 0.0
	for i in 120:
		_run(STEP)
		if rings._ck_on[at] == 0:
			break
		most = maxf(most, last.distance_to(rings._ck_at[at]))
		last = rings._ck_at[at]
	check(rings._ck_on[at] == 0, "caught")
	check(last.distance_to(body.place()) < 40.0, "where the hand was: %s" % last)
	check(most < 20.0, "in no jump: %.1f" % most)
