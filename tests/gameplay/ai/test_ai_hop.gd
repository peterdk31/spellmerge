extends "res://tests/support/suite.gd"
## The AI and a jump of its own (the owner, 2026-12-01; gameplay/ai/README.md, "Moves" and "Uses"):
## a cast that jumps its body and strikes only where it lands is pressed for its strike only when
## that landing reaches a target, and a body that does not walk gets about by its staffs' moves
## (`hop.gd`).
##
## The fixture is a body of `move_speed` 0 with a plain Leap staff and a far, slow Leap staff, small
## pools; no enemy's files. Its data says what each staff is for (`StaffCards.uses`: the plain one
## to hop, the big one to fight), as an enemy's does. With no lists the AI tells them apart itself.
##
## Before the AI knew where a jump lands, the same body with no lists, played from 90, 150, 200 and
## 400 px for 60 s each, struck a still wizard with its big leap 2 times in 88 presses (it jumped
## over it), and a walking one 2 in 88.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

const HOP: int = 0
const BIG: int = 1
const MINUTE: int = 960

var fx: Fixture
var presses: Array[int] = [0, 0]
var hits: Array[int] = [0, 0]
var air_presses: int = 0
## Of the big leap's presses: how far past its strike's slack the landing was off the wizard at
## the worst (pixels; 0 or less: every one would reach), and how many were hops.
var worst_miss: float = -INF
var big_hops: int = 0
## How often the plain leap was pressed as a strike (not a hop).
var hop_strikes: int = 0
## The hop behaviour was the brain's choice at some step.
var hopped: bool = false
var _last: int = -1
var _counted: bool = false


func before_each() -> void:
	fx = Fixture.new(root, 1)
	presses = [0, 0]
	hits = [0, 0]
	air_presses = 0
	worst_miss = -INF
	big_hops = 0
	hop_strikes = 0
	hopped = false
	_last = -1
	_counted = false


func after_each() -> void:
	fx.free_all()


func _body(rows: Array, profile: AIProfile, speed: float = 0.0) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.move_speed = speed
	for row: Variant in rows:
		data.staffs.append(row as StaffCards)
	var body: Actor = Fixture.ImpData.scene.instantiate() as Actor
	Fixture.ai(body).profile = profile if profile != null else Fixture.exact()
	# The leap's own rule is under test, not the enemies' aim: the aim knobs at 1, as the numbers
	# below were found (the shipped knobs, 2026-12-06, tone the aim down: tests/gameplay/ai/test_ai_aim.gd).
	var tuning: AimTuning = AIBrain.AIM_TUNING.duplicate() as AimTuning
	tuning.lead_scale = 1.0
	tuning.error_scale = 1.0
	Fixture.ai(body).brain.aim_tuning = tuning
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	var wizard: Actor = fx.players[0]
	wizard.health.max_health = 1000000.0
	wizard.health.health = 1000000.0
	body.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void:
		if at < 2:
			presses[at] += 1
		_last = at
		_counted = false
		var brain: AIBrain = Fixture.ai(body).brain
		var sense: CastSense = brain.senses[at]
		if at == BIG and sense != null and sense.lands and sense.home_reach <= 0.0:
			var landing: Vector2 = body.place() + _direction.normalized() * sense.land_reach
			worst_miss = maxf(worst_miss, landing.distance_to(wizard.place()) - sense.land_radius * 0.95 - wizard.hurtbox.outer_radius())
			if brain.plan_hop:
				big_hops += 1
		if at == HOP and not brain.plan_hop:
			hop_strikes += 1
		if body.is_airborne():
			air_presses += 1)
	fx.bus.damage_dealt.connect(func(caster: int, target: Node, _amount: float, _position: Vector2) -> void:
		if caster == body.id and target == wizard and _last >= 0 and _last < 2 and not _counted:
			hits[_last] += 1
			_counted = true)
	return body


## A staff entry that is for `uses` (`StaffCards.uses`; none: the AI decides).
func _staff(cards: Array, max_mana: float, regen: float, wind_up: float, uses: Array[StringName]) -> StaffCards:
	var entry: StaffCards = Fixture.staff_entry(cards, max_mana, regen, 0.0, wind_up)
	entry.uses = uses
	return entry


## The fixture: a plain Leap (96 px) to hop with, and a far, slow one (154 px, 2.6 s in the air),
## each marked for its use unless `marked` is false.
func _leaper(profile: AIProfile = null, big: Array = [&"slow", &"reach", &"leap"], marked: bool = true) -> Actor:
	var hop_for: Array[StringName] = []
	var big_for: Array[StringName] = []
	if marked:
		hop_for.append(StaffUses.HOP)
		big_for.append(StaffUses.FIGHT)
	return _body([_staff([&"leap"], 40.0, 12.0, Fixture.WIND_UP, hop_for), _staff(big, 50.0, 8.0, 0.9, big_for)], profile)


func _play(body: Actor, steps: int, walk: float = 0.0) -> void:
	var wizard: Actor = fx.players[0]
	for i in steps:
		if walk > 0.0:
			var way: Vector2 = Vector2.DOWN if (i / 64) % 2 == 0 else Vector2.UP
			wizard.velocity = way * walk
			wizard.set_local_place(wizard.position + wizard.velocity * Fixture.STEP)
		fx.run(body, 1)
		var brain: AIBrain = Fixture.ai(body).brain
		if brain.behaviour != null and brain.behaviour.name() == "hop":
			hopped = true
		if body.is_airborne() and (body.caster.is_waiting(HOP) or body.caster.is_waiting(BIG)):
			air_presses += 1


func _again(far: float) -> void:
	fx.free_all()
	before_each()
	fx.players[0].set_local_place(Vector2(far, 0.0))


func test_it_hops_into_position_and_its_big_leap_strikes_a_still_wizard() -> void:
	var rusher: AIProfile = load("res://content/enemies/profiles/rusher.tres") as AIProfile
	for big: Array in [[&"slow", &"reach", &"leap"], [&"slow", &"reach", &"homing", &"leap"]]:
		var struck: int = 0
		var pressed: int = 0
		for profile: AIProfile in [null, rusher]:
			for far: float in [90.0, 150.0, 200.0, 400.0]:
				_again(far)
				var body: Actor = _leaper(profile, big)
				_play(body, MINUTE)
				struck += hits[BIG]
				pressed += presses[BIG]
				var told: String = "%s from %d px, 60 s: the big leap struck %d of %d, with %d hops" % [Fixture.ai(body).brain.profile.name, int(far), hits[BIG], presses[BIG], presses[HOP]]
				check(hits[BIG] >= 5, told + " (before: 0 or 1 of 11)")
				# The last may still be in the air as the minute ends.
				check(hits[BIG] >= presses[BIG] - 1, "every big leap that landed struck: " + told)
				if not big.has(&"homing"):
					check(presses[HOP] >= 2, "it hopped to get there: " + told)
				elif far > 200.0:
					# One that homes strikes from anywhere in its homing reach: it hops only from beyond it.
					check(presses[HOP] >= 1, "it hopped into its homing reach: " + told)
				check(worst_miss <= 0.5, "no big leap was pressed whose landing would miss: %.1f px past its slack at the worst" % worst_miss)
				check(big_hops == 0, "the big leap was never a hop: its mana is its strike's")
				check(hits[HOP] == 0, "a hop is no strike: the plain leap is for getting about")
				check(air_presses == 0, "it pressed nothing in the air, and left nothing waiting")
		print("STILL %s: the big leap struck %d of %d in 8 x 60 s (before: 2 of 88 without homing)" % ["homing" if big.has(&"homing") else "plain", struck, pressed])


func test_no_hop_and_no_strike_ends_over_a_hole() -> void:
	# A hole on one side of the line to the wizard, then on the other: the hop is turned to the side
	# with floor, whichever side the brain turns to first.
	for side: float in [1.0, -1.0]:
		_again(200.0)
		fx.projectiles.set_bounds(Rect2(-600.0, -600.0, 1200.0, 1200.0))
		fx.projectiles.set_holes([Rect2(-100.0, 12.0 if side > 0.0 else -312.0, 400.0, 300.0)] as Array[Rect2])
		var body: Actor = _leaper()
		var grid: RoomGrid = fx.projectiles.grid()
		var over: int = 0
		for i in 320:
			_play(body, 1)
			if not body.is_airborne() and grid.is_hole(body.place()):
				over += 1
		check(presses[HOP] >= 1, "it hopped beside the hole: %d hops" % presses[HOP])
		check(over == 0, "and never came down over it (hole %s the line): %d steps" % ["below" if side > 0.0 else "above", over])


func test_a_walking_wizard_is_told_as_numbers() -> void:
	# A slow jump with no homing is 3.5 s from its press to its landing: a wizard walking 40 px a
	# second (4 s one way, 4 s back) is seldom where it lands. Told, not asked: the leap's own rule.
	var rusher: AIProfile = load("res://content/enemies/profiles/rusher.tres") as AIProfile
	for big: Array in [[&"slow", &"reach", &"leap"], [&"slow", &"reach", &"homing", &"leap"]]:
		for profile: AIProfile in [null, rusher]:
			var struck: int = 0
			var pressed: int = 0
			for far: float in [90.0, 150.0, 200.0, 400.0]:
				_again(far)
				var body: Actor = _leaper(profile, big)
				_play(body, MINUTE, 40.0)
				struck += hits[BIG]
				pressed += presses[BIG]
				check(air_presses == 0, "it pressed nothing in the air")
			var name: String = "exact" if profile == null else profile.name
			print("WALKING %s %s: the big leap struck %d of %d in 4 x 60 s (before: 2 of 88 without homing)" % [name, "homing" if big.has(&"homing") else "plain", struck, pressed])
			check(pressed > 0, "it found a moment to press the big leap at a walking wizard (%s): %d" % [name, pressed])
			if big.has(&"homing"):
				# Before, 2 of 88 without homing; with it and the hops, a quarter and more.
				check(struck * 4 >= pressed, "with homing a quarter of its big leaps strike a walking wizard (%s): %d of %d" % [name, struck, pressed])


func test_it_does_not_hop_where_it_can_already_strike() -> void:
	fx.players[0].set_local_place(Vector2(154.0, 0.0))
	var body: Actor = _leaper()
	_play(body, 24)
	check(presses[BIG] == 1 and presses[HOP] == 0, "a leap's length from its target it pressed the big leap, with no hop first: %s" % [presses])
	check(not hopped, "and never wanted to hop")


func test_a_wall_that_stops_the_jump_short_is_no_strike() -> void:
	fx.projectiles.set_bounds(Rect2(-400.0, -400.0, 800.0, 800.0))
	fx.projectiles.set_walls([Rect2(70.0, -200.0, 16.0, 400.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(154.0, 0.0))
	var body: Actor = _leaper()
	var brain: AIBrain = Fixture.ai(body).brain
	_play(body, 4)
	check(brain.senses[BIG] != null and not brain.lands_on(brain.senses[BIG]), "a wall on the way: the landing is short of it, and does not reach")
	check(brain.landing(brain.senses[BIG]).x < 70.0, "where it would land is this side of the wall: %s" % brain.landing(brain.senses[BIG]))
	_play(body, 160)
	check(presses[BIG] == 0, "so the big leap was not pressed in 10 s: %d" % presses[BIG])


func test_a_homing_jump_is_judged_by_its_homing_reach() -> void:
	# Homing lands it at a target's edge anywhere within its homing reach (160 px), whatever its length (96).
	fx.players[0].set_local_place(Vector2(140.0, 0.0))
	var near: Actor = _body([Fixture.staff_entry([&"homing", &"leap"], 60.0, 20.0)], null)
	var sense: CastSense = near.caster.next_cast_sense(0)
	check(sense.lands and sense.home_reach > 100.0 and is_equal_approx(sense.close_reach, sense.home_reach), "its reach is its homing reach: %s" % sense.home_reach)
	_play(near, 48)
	check(presses[0] >= 1 and hits[0] >= 1, "140 px off, farther than it is long: pressed, and its landing struck (%s, %s)" % [presses, hits])
	_again(sense.home_reach + 40.0)
	var far: Actor = _body([Fixture.staff_entry([&"homing", &"leap"], 60.0, 20.0)], null)
	_play(far, 160)
	check(presses[0] == 0, "beyond its homing reach it is not pressed: %d" % presses[0])


func test_a_body_whose_only_move_is_its_strike_hops_with_it() -> void:
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	var body: Actor = _body([Fixture.staff_entry([&"leap"], 60.0, 20.0)], null)
	_play(body, 480)
	check(hopped, "one leap and no walk: it hops with it")
	check(hits[0] >= 1, "and strikes once a jump away (%d of %d presses struck)" % [hits[0], presses[0]])


func test_it_hops_to_where_its_profile_wants_to_stand() -> void:
	# A bolt gives it a range band: it hops in to the band, never on to its target.
	fx.players[0].set_local_place(Vector2(900.0, 0.0))
	var body: Actor = _body([Fixture.staff_entry([&"leap"], 60.0, 30.0), Fixture.staff_entry([&"bolt"])], null)
	var brain: AIBrain = Fixture.ai(body).brain
	var nearest: float = INF
	for i in 60:
		_play(body, 16)
		nearest = minf(nearest, body.place().distance_to(fx.players[0].place()))
	var far: float = body.place().distance_to(fx.players[0].place())
	check(hopped and presses[HOP] >= 3, "out of reach it hopped in: %d hops" % presses[HOP])
	check(presses[1] >= 3, "and cast its bolt from there: %d" % presses[1])
	check(far <= brain.band_max + 48.0 and nearest >= brain.band_min - 48.0, "it stands by its band (%.0f to %.0f): now %.0f px off, never nearer than %.0f" % [brain.band_min, brain.band_max, far, nearest])


func test_a_body_that_walks_does_not_hop() -> void:
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	var walker: Actor = _body([Fixture.staff_entry([&"bolt"])], null, 45.0)
	_play(walker, 320)
	check(not hopped and presses[0] >= 3, "a walk and a bolt: it never hops, and casts as before (%d bolts)" % presses[0])
	_again(300.0)
	var leaper: Actor = _body([Fixture.staff_entry([&"leap"]), Fixture.staff_entry([&"bolt"])], null, 45.0)
	check(not Fixture.ai(leaper).brain.hops(), "a body with a speed walks")
	_play(leaper, 320)
	check(not hopped, "a walk, a leap and a bolt: no hop either (it closes in as before)")
	check(presses[1] >= 3, "and it casts its bolt as before: %d" % presses[1])
	_again(120.0)
	var post: Actor = _body([Fixture.staff_entry([&"bolt"])], null)
	_play(post, 160)
	check(not hopped and presses[0] >= 2, "no walk and no move: it stands and casts (%d bolts)" % presses[0])


func test_a_turned_hop_lands_where_its_ring_showed() -> void:
	# From 90 px its hop is turned off the line to the wizard (to land a big leap's length away): the
	# telegraph's ring (`Spells.carrier_landing`) follows that turn.
	fx.players[0].set_local_place(Vector2(90.0, 0.0))
	var body: Actor = _leaper()
	var shown: Array[Vector2] = [Vector2.INF]
	var tags: Array[int] = [0]
	fx.bus.cast_winding.connect(func(caster: int, staff: int, _card: StringName, _origin: Vector2, _aim: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
		if caster == body.id and staff == HOP and tags[0] == 0:
			tags[0] = tag)
	var landed: Vector2 = Vector2.INF
	for i in 80:
		_play(body, 1)
		if tags[0] != 0 and body.caster.is_winding(HOP):
			var ring: Vector3 = fx.spells.call("carrier_landing", tags[0], body.id)
			if ring.z > 0.0:
				shown[0] = Vector2(ring.x, ring.y)
		if tags[0] != 0 and not body.is_airborne() and body.place().length() > 1.0:
			landed = body.place()
			break
	check(shown[0].is_finite() and landed.is_finite(), "it hopped: ring %s, landed %s" % [shown[0], landed])
	check(absf(landed.y) > 20.0, "off the line to the wizard: %s" % landed)
	# The ring is drawn from the body's anchor, as every leap's (`Spells.carrier_landing`).
	check(shown[0].distance_to(landed + body.body_offset) <= 2.0, "its ring showed where it landed: %.1f px off" % shown[0].distance_to(landed + body.body_offset))
	check(absf(landed.distance_to(fx.players[0].place()) - 154.0) <= 4.0, "a big leap's length from the wizard: %.0f" % landed.distance_to(fx.players[0].place()))


func test_with_no_lists_the_ai_tells_the_strike_from_the_hop_itself() -> void:
	# The fallback: the move that costs most mana is the strike, the other is for getting about.
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = _leaper(null, [&"slow", &"reach", &"leap"], false)
	_play(body, MINUTE)
	var brain: AIBrain = Fixture.ai(body).brain
	check(brain.uses[HOP] == 0 and brain.uses[BIG] == 0, "its staffs list no uses")
	check_equal(brain.strike_staff, BIG, "the dearer leap is its strike")
	check(hits[BIG] >= 5 and hits[BIG] >= presses[BIG] - 1, "and it plays the same: the big leap struck %d of %d" % [hits[BIG], presses[BIG]])
	check(hop_strikes == 0 and big_hops == 0, "the plain leap only hopped, the big one only struck")


func test_a_staffs_uses_say_what_it_is_pressed_for() -> void:
	# The plain leap is 96 px long: from 96 px its landing would strike. Marked for hopping it is
	# never pressed for that; it hops to where the big leap strikes.
	fx.players[0].set_local_place(Vector2(96.0, 0.0))
	var body: Actor = _leaper()
	var brain: AIBrain = Fixture.ai(body).brain
	_play(body, 4)
	check(brain.lands_on(brain.senses[HOP]), "from here the hop staff's landing would strike")
	check(brain.offered(HOP, StaffUses.FIGHT_BIT) == null and brain.offered(HOP, StaffUses.HOP_BIT) != null, "but a fight is not offered it, a hop is")
	check(brain.offered(BIG, StaffUses.HOP_BIT) == null and brain.offered(BIG, StaffUses.FIGHT_BIT) != null, "and the big staff the other way round")
	_play(body, 320)
	check(presses[HOP] >= 1 and hop_strikes == 0 and hits[HOP] == 0, "the hop staff only hopped (%d hops, %d strikes)" % [presses[HOP], hop_strikes])
	check(big_hops == 0 and hits[BIG] >= 1, "the fight staff only struck (%d of %d)" % [hits[BIG], presses[BIG]])
	# The lists the other way round win over what the AI would pick by itself (the dearer one).
	_again(96.0)
	var other: Actor = _body([_staff([&"leap"], 40.0, 12.0, Fixture.WIND_UP, [StaffUses.FIGHT] as Array[StringName]), _staff([&"slow", &"reach", &"leap"], 50.0, 8.0, 0.9, [StaffUses.HOP] as Array[StringName])], null)
	_play(other, 160)
	check_equal(Fixture.ai(other).brain.strike_staff, HOP, "marked for fighting, the plain leap is the strike")
	check(hits[HOP] >= 1 and hits[BIG] == 0, "it struck with it (%d), and never with the one for hopping (%d)" % [hits[HOP], hits[BIG]])
	# A body whose one move is for fighting only has nothing to hop with.
	_again(300.0)
	var lone: Actor = _body([_staff([&"leap"], 60.0, 20.0, Fixture.WIND_UP, [StaffUses.FIGHT] as Array[StringName])], null)
	_play(lone, 320)
	check(not hopped and presses[0] == 0, "a fight staff is never used to hop: %d presses from 300 px" % presses[0])
