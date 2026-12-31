extends "res://tests/support/suite.gd"
## The wizard (content/bosses/wizard, docs/milestones/wizard-boss.md) keeps his promises in the real game: the same
## order each time, every attack warned of for half a second or more, no blow within a second of a hammer or a scythe, a
## shot of no more than his page says, his patterns made from the same place along the same line, and going on there under
## his blows.

const StaffKit := preload("res://tests/support/staff_kit.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const StepAway := preload("res://tests/support/step_away.gd")
const DATA: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
const DT: float = 1.0 / 60.0
## The seed of the fight whose bolts are counted: a run rolls its own, and by it a moon strikes a wall three times in the
## room's phase or only twice.
const BOLT_SEED: int = 28122026
const LEAST_WARNING: float = 0.5
const REST: float = 1.0
## How long a player takes to see a warning, seconds.
const REACTS: float = 0.2

var flow: FlowScript
var tick: TickScript
var events: EventBus
var boss: Actor = null
var ticks: int = 0
## How far past the place it lands the hammer's shock goes (a Pulse and its width; `BearerGesture.hurts` shows it).
const SHOCK: float = 41.0
## The longest its ring is seen to spread over the floor (s), from the blow.
const SHOCK_LASTS: float = 0.5
## How far over a wizard's feet the middle of them is hurt: the light on the floor lies that far under his hand (test_wizard_look.gd).
const WIZARD_HIGH: float = 12.0
## Open floor in his room, in front of the hole.
const OPEN_FLOOR: Vector2 = Vector2(400.0, 420.0)
const HAND: int = -1
const LESSON: int = 0
const ROOM: int = 1
const NIGHT: int = 3
const FALL: int = 5
const EVERYONE: int = 6

## His casts (the staff's name, the tick, where from, which way, whether from a staff that stands on the floor) and wind-ups (its name, the seconds; how far it reaches).
var casts: Array[Array] = []
var warnings: Dictionary[String, float] = {}
var hits: Dictionary[String, float] = {}
var reaches: Dictionary[String, float] = {}
## The tick a shot last struck the player (whoever is shoved by one is not where they walked to), and the blows that struck them with none in the second before.
var shot_at: int = -1000
var clean: Array[String] = []
## The patterns he has planted, by name, in the order they first sounded.
var stood: Array[String] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	casts.clear()
	warnings.clear()
	hits.clear()
	reaches.clear()
	shot_at = -1000
	clean.clear()
	stood.clear()
	events.cast_winding.connect(_on_winding)
	events.cast_left.connect(_on_left)
	events.hit_landed.connect(_on_hit)


func after_each() -> void:
	events.cast_winding.disconnect(_on_winding)
	events.cast_left.disconnect(_on_left)
	events.hit_landed.disconnect(_on_hit)
	boss = null
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	await commands_applied()
	tick.begin_run()


func _name_of(hand: int) -> String:
	return boss.caster.staff_of(hand).display_name


@warning_ignore("unused_parameter")
func _on_winding(by: int, hand: int, _card: StringName, _from: Vector2, _way: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
	# A pour's later casts follow on from the first, which warned of them all.
	if boss != null and by == boss.id and boss.spells.is_standing(boss.id, hand):
		if not stood.has(_name_of(hand)):
			stood.append(_name_of(hand))
			warnings[_name_of(hand)] = seconds
		return
	if boss != null and by == boss.id and ticks - _last_cast(_name_of(hand)) > 30:
		reaches[_name_of(hand)] = boss.caster.next_cast_sense(hand).close_reach
		warnings[_name_of(hand)] = minf(warnings.get(_name_of(hand), INF), seconds)


## The tick `named` last left at (long ago: never).
func _last_cast(named: String) -> int:
	for at in range(casts.size() - 1, -1, -1):
		if casts[at][0] == named:
			return casts[at][1]
	return -1000


func _on_left(by: int, hand: int) -> void:
	if boss != null and by == boss.id:
		casts.append([_name_of(hand), ticks, boss.spells.cast_origin_of(boss.id, hand), boss.spells.cast_way_of(boss.id, hand), boss.spells.is_standing(boss.id, hand), hand])


func _on_hit(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	# What stands along the walls is struck too, and does not count.
	if boss != null and by == boss.id and target == flow.get_wizard(0):
		var what: String = "%s %s" % [kind, card]
		hits[what] = maxf(hits.get(what, 0.0), amount)
		if what.contains("bolt"):
			shot_at = ticks
		elif (ticks - shot_at) * DT > 1.0:
			clean.append("%s for %.1f" % [what, amount])


## He stands, in his phase `phase` (-1: his first), and plays `seconds` against a player beside him who does not die, or who walks by `steps`;
## `meanwhile` is called before each tick. `run_seed`: the run's (0: the one it rolls).
func _play(phase: int, seconds: float, steps: StepsOut = null, meanwhile: Callable = Callable(), run_seed: int = 0) -> void:
	flow.run_id_to_play = &"wizard_trial"
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	events.play_requested.emit(0)
	if run_seed != 0:
		tick.sim.run_seed = run_seed
	_run_until(func() -> bool: return flow.fallen_boss.stands, 600)
	events.crumble_requested.emit((flow.fallen_boss.boss as Actor).id)
	# The Favourite's body goes as a frame ends.
	await tree.physics_frame
	await tree.process_frame
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS and not flow.boss_intro.opened, 900)
	# He has come in, staff in hand, before the fight is timed.
	_run_until(func() -> bool: return flow.last_foe.body != null and not (flow.last_foe.body as Actor).is_spawning(), 900)
	boss = flow.last_foe.body as Actor
	if boss == null:
		check(false, "he stands")
		return
	if phase >= 0:
		boss.health.health = boss.health.max_health * DATA.phases[phase].health_below
		boss.phases.begin(phase)
	var player := flow.get_wizard(0) as Actor
	# More than any one shot of his takes: a bolt on a hexed player takes over 100, and with them down he has nobody to fight.
	player.health.max_health = 10000.0
	if steps != null:
		steps.boss = boss
		steps.body = player
		root.get_node("Frames").call("set_source", 0, steps)
	for at in roundi(seconds / DT):
		player.health.heal(10000.0)
		if steps == null and at % 30 == 0:
			player.set_local_place(player.local_place() + (boss.place() + Vector2(-56.0, 0.0) - player.place()).limit_length(40.0))
		if meanwhile.is_valid():
			meanwhile.call()
		tick.run(DT)
		ticks += 1


func _run_until(done: Callable, most: int) -> void:
	for at in most:
		if done.call():
			return
		if flow.boss_intro.opened:
			events.boss_intro_next_requested.emit(0, flow.boss_intro.page)
		tick.run(DT)


func _names() -> Array:
	return casts.map(func(cast: Array) -> String: return cast[0])


## His blows and what he points: every cast but his patterns'.
func _blows() -> Array:
	return casts.filter(func(cast: Array) -> bool: return not cast[4])


func _blow_names() -> Array:
	return _blows().map(func(cast: Array) -> String: return cast[0])


## Every wind-up was long enough, and nothing swung within a second of a heavy blow.
func _check_fair() -> void:
	for staff in warnings:
		check(warnings[staff] >= LEAST_WARNING - 0.001, "%s is warned of for %.2f s" % [staff, warnings[staff]])
	var blows: Array = _blows()
	for at in range(1, blows.size()):
		if (blows[at - 1][0] as String) in ["The Late One", "The Scythe"]:
			check((blows[at][1] - blows[at - 1][1]) * DT >= REST, "%s leaves %.2f s after %s" % [blows[at][0], (blows[at][1] - blows[at - 1][1]) * DT, blows[at - 1][0]])


## A pattern of his went on from its mark while he struck: casts of it left on both sides of a blow.
func _check_patterns_go_on() -> void:
	var under: int = 0
	for at in range(1, casts.size() - 1):
		if not casts[at][4] and casts[at - 1][4] and casts[at + 1][4]:
			under += 1
	check(under >= 3, "his patterns go on under his blows (%d of them)" % under)


## Every staff of a pattern that stands on casts, the one whose turn comes after the attack too (the Bloom's fourth, the
## Galaxy's third): no blow in between takes the hand it is on.
func _check_every_voice() -> void:
	var staffs: Array[StaffCards] = DATA.phases[boss.phases.current].staffs if boss.phases.current >= 0 else DATA.staffs
	for plan: AttackPlan in (boss.controller as AIController).brain.profile.attack_plans:
		var named: String = staffs[plan.staffs[0]].staff.display_name
		if not (plan.stays > 0.0) or not stood.has(named):
			continue
		var hands: Dictionary[int, bool] = {}
		var first: int = -1
		for cast: Array in casts:
			if cast[0] != named or not cast[4]:
				continue
			first = cast[1] if first < 0 else first
			if (cast[1] - first) * DT < plan.stays:
				hands[cast[5]] = true
		check_equal(hands.size(), plan.staffs.size(), "%s: each of its staffs casts" % named)


## A blow he walks up for is walked out of, with no dash: from as far out as he strikes, seen late, a player is past its
## reach as it lands. (It reached 123 px at first, and nobody ever got out.)
func _check_way_out() -> void:
	var player := flow.get_wizard(0) as Actor
	var staffs: Array[StaffCards] = DATA.phases[boss.phases.current].staffs if boss.phases.current >= 0 else DATA.staffs
	var brain: AIBrain = (boss.controller as AIController).brain
	for plan: AttackPlan in brain.profile.attack_plans:
		var staff: String = staffs[plan.staffs[0]].staff.display_name
		if plan.within <= 0.0:
			continue
		check(reaches.has(staff), "%s was cast" % staff)
		var walks: float = plan.within + (warnings.get(staff, 0.0) - REACTS) * player.mover.speed
		var reach: float = reaches.get(staff, INF) + player.hurtbox.outer_radius()
		check(walks >= reach, "%s: %.0f px off as it lands, and it reaches %.0f" % [staff, walks, reach])


func test_the_hand_has_its_order_and_its_beat() -> void:
	await _play(HAND, 34.0)
	check_equal(_blow_names().slice(0, 8), ["The Blade", "The Blade", "The Late One", "The Blade", "The Blade", "The Blade", "The Late One", "The Blade"], "a blade, the Rings, a blade and the hammer slowly; then runs, with the Rows under them")
	check_equal(stood, ["The Rings", "The Rows", "The Bloom"], "a pattern at a time")
	_check_fair()
	_check_way_out()
	_check_patterns_go_on()
	_check_every_voice()
	check_equal(hits.is_empty(), false, "it strikes")
	for what in hits:
		if what.contains("shot"):
			continue
		check(hits[what] <= (17.0 if what.contains("katana") else 30.0), "phase 1 is the teacher, a hex on them or not: %s for %.1f" % [what, hits[what]])


func test_the_room_has_its_order() -> void:
	await _play(ROOM, 42.0)
	check_equal(_blow_names().slice(0, 8), ["The Crescent", "The Blade", "The Needle", "The Late One", "The Needle", "The Seals", "The Blade", "The Late One"], "a crescent and a blade, needle, hammer; needle, seals, blade, hammer")
	check_equal(stood, ["The Ring That Waits", "The Petals", "The Tide", "The Moon That Breaks"], "four patterns, one after another")
	check(_blow_names().has("The Answer"), "and the answer")
	_check_fair()
	_check_way_out()
	_check_patterns_go_on()
	_check_every_voice()
	check_equal(boss.health.health, boss.health.max_health * DATA.phases[ROOM].health_below, "his own seals do him no harm")
	_check_costs()


func test_the_night_has_its_order() -> void:
	await _play(NIGHT, 42.0)
	check_equal(_blow_names().slice(0, 9), ["The Scythe", "The Needle", "The Needle", "The Late One", "The Three", "The Three", "The Three", "The Scythe", "The Needle"], "scythe, two needles, hammer; three shots, scythe, needle")
	check_equal(stood, ["The Two Lights", "The Stars", "The Hours"], "three patterns, one after another")
	_check_fair()
	_check_way_out()
	_check_patterns_go_on()
	_check_every_voice()
	_check_costs()


func test_the_fall_has_its_order() -> void:
	await _play(FALL, 42.0)
	check_equal(_blow_names().slice(0, 9), ["The Crescent", "The Blade", "The Scythe", "The Needle", "The Late One", "The Needle", "The Needle", "The Blade", "The Late One"], "his blows come in runs")
	check_equal(stood, ["The Rose", "The Galaxy", "The Curtains"], "three patterns, one after another")
	_check_fair()
	_check_way_out()
	_check_patterns_go_on()
	_check_every_voice()
	_check_costs()


## The end is all of him: he plants its three voices and strikes in them.
func test_everyone_has_its_order() -> void:
	await _play(EVERYONE, 28.0)
	check_equal(_blow_names().slice(0, 8), ["The Scythe", "The Crescent", "The Blade", "The Needle", "The Needle", "The Late One", "The Crescent", "The Blade"], "his blows fall into it")
	check_equal(stood, ["Everyone"], "one pattern")
	_check_fair()
	_check_way_out()
	_check_patterns_go_on()
	_check_every_voice()
	_check_costs()


## A bolt his shots call has no warning of its own: a ring lay whole where it struck, long enough to walk out of it.
func test_every_bolt_is_shown_on_the_floor() -> void:
	for told: Array in [[ROOM, 54.0], [NIGHT, 80.0], [EVERYONE, 27.0]]:
		var watch := BoltWatch.new()
		await _play(told[0], told[1], null, func() -> void: watch.look(boss), BOLT_SEED)
		check(watch.bolts >= 3, "phase %d calls bolts (%d)" % [told[0], watch.bolts])
		check(watch.bare.is_empty(), "phase %d: %d bolts, not shown for %.1f s: %s" % [told[0], watch.bolts, BoltWatch.LEAST, watch.bare.slice(0, 5)])
		# (A shot that hits somebody strikes before its beat, so one second alone may have one more.)
		check(watch.most_in(2.0) <= 6, "phase %d: at most three flashes a second, over two (%d)" % [told[0], watch.most_in(2.0)])
		check(watch.most_in(1.0) <= 4, "phase %d: never more than four in one second (%d)" % [told[0], watch.most_in(1.0)])
		if told[0] == NIGHT:
			_check_clocks()
		check(watch.idle < 10, "and no ring lies on with nothing to come (%d ticks)" % watch.idle)
		await after_each()
		before_each()


## Each clock he sets up has twelve hours, in the first round of the night and the next, and no third voice of its own.
func _check_clocks() -> void:
	var clocks: Array[int] = []
	# The hand that opens a clock casts its hours; whichever is free takes them.
	var hours_hand: int = -1
	var hands: Dictionary[int, bool] = {}
	var last: int = 0
	for cast: Array in casts:
		if cast[0] != "The Hours":
			continue
		if clocks.is_empty() or (cast[1] - last) * DT > 5.0:
			clocks.append(0)
			hands.clear()
			hours_hand = cast[5]
		last = cast[1]
		hands[cast[5]] = true
		check(hands.size() <= 2, "the hours and their thin rays, no third voice")
		if cast[5] == hours_hand:
			clocks[-1] += 1
	check_equal(clocks, [12, 12] as Array[int], "each clock has twelve hours")


## What lay on the floor before each bolt from the sky that he calls.
class BoltWatch extends RefCounted:
	const LEAST: float = 0.7
	## A shot ends a little short of where it flies (`SpellLimits.EXPIRE_BACKOFF`), and a ring lies on whole pixels.
	const NEAR: float = 6.0

	var bolts: int = 0
	## The bolts with no ring in time: where, and how long one lay there (s).
	var bare: Array[String] = []
	## The most ticks a ring lay on after its time was over.
	var idle: int = 0
	var _lain: Dictionary[int, float] = {}
	var _last: Dictionary[int, int] = {}
	var _n: int = 0
	var _at: Dictionary[int, Vector2] = {}
	var _seen: Dictionary[int, bool] = {}
	var _when: Array[int] = []

	## The most bolts in any `seconds`.
	func most_in(seconds: float) -> int:
		var most: int = 0
		for at in _when.size():
			var near: int = 0
			while at + near < _when.size() and (_when[at + near] - _when[at]) * DT < seconds:
				near += 1
			most = maxi(most, near)
		return most

	func look(boss: Actor) -> void:
		_n += 1
		for carrier: Object in boss.spells.get("_carriers").values():
			if &"_tb_on" in carrier:
				for row in carrier._tb_on.size():
					if carrier._tb_on[row] != 0 and not _seen.has(carrier._tb_born[row]):
						_seen[carrier._tb_born[row]] = true
						_struck(carrier._tb_at[row])
		var rings := boss.get_node(^"StrikeRings") as StrikeRings
		rings._process(DT)
		for row in rings._seq.size():
			if rings._of[row] == StrikeRings.Of.NONE:
				continue
			idle = maxi(idle, roundi(-rings._left[row] / DT) if rings._shown[row] >= 1.0 else 0)
			if rings._shown[row] < 1.0:
				continue
			_last[rings._seq[row]] = _n
			_at[rings._seq[row]] = rings._rings[row].position
			_lain[rings._seq[row]] = _lain.get(rings._seq[row], 0.0) + (DT if rings._shown[row] >= 1.0 else 0.0)

	func _struck(at: Vector2) -> void:
		bolts += 1
		_when.append(_n)
		var most: float = 0.0
		var shown: int = -1
		for seq: int in _at:
			if _at[seq].distance_to(at) <= NEAR and _n - _last[seq] <= 2 and _lain[seq] > most:
				most = _lain[seq]
				shown = seq
		# (A ring shows one bolt.)
		_at.erase(shown)
		if most < LEAST:
			bare.append("%s %.2f" % [at.round(), most])


## No one blow, burst or bolt costs more than his page says. (Shots that strike in one tick come as one hit, and nothing
## limits how many do, the owner, 2026-12-29; what one shot costs: `test_no_one_shot_costs_more_than_his_page_says`.)
func _check_costs() -> void:
	for what in hits:
		check(what.contains("shot") or hits[what] <= 45.0, "%s for %.1f" % [what, hits[what]])


func test_a_big_pattern_is_the_same_each_time() -> void:
	await _play(LESSON, 6.0)
	check(not casts.is_empty() and casts.all(func(cast: Array) -> bool: return cast[0] == "The Lesson"), "the Lesson alone (%s)" % [_names().slice(0, 4)])
	var plant: StaffPlant = DATA.phases[LESSON].profile.attack_plans[0].plants
	for cast: Array in casts:
		check((cast[2] as Vector2).distance_to(casts[0][2]) < 0.5, "from one place")
		check(absf((cast[3] as Vector2).angle_to(plant.way())) < 0.001, "along one line")
	check(boss.health.waiting, "and his health waits")


## Nobody hides from his patterns behind him: his own shots fly on through him.
func test_his_shots_pass_him() -> void:
	await _play(HAND, 1.0)
	check(boss.projectiles.spared_by(boss.id) == boss.id, "his spells pass his own body")


## The walk of one who sees each blow REACTS late: the shortest way out of its light on the floor, round what stands in
## it; between two they stand where he strikes from, on the side of
## the open floor (a blade is not walked out of with a wall at one's back: that is the dash's). No dash.
class StepsOut extends FrameSource:
	var boss: Actor
	var body: Actor
	## How far from the middle of its light the blow hurts, and how far along his aim that middle is (0: round himself).
	var far: float = 0.0
	var lands: float = 0.0
	var since: float = 0.0
	var left: float = 0.0
	## Where they last stood as they walked out, and how often they were blocked (each: the other side, then farther
	## aside).
	var stood: Vector2 = Vector2.INF
	var blocked: int = 0

	func fill_frame(frame: InputFrame, delta: float) -> void:
		frame.clear()
		var middle: Vector2 = boss.place() + boss.hand_offset + Vector2(0.0, WIZARD_HIGH)
		var out: Vector2 = body.place() - middle
		left -= delta
		since += delta
		if left > 0.0 and since >= REACTS:
			var away: Vector2 = body.place() - (middle + boss.aim * lands)
			if away.length() < far + 14.0:
				if body.place().distance_to(stood) < 0.1:
					blocked = mini(blocked + 1, 4)
				stood = body.place()
				var aside: float = ceilf(blocked * 0.5) * PI / 4.0 * (1.0 if blocked % 2 == 1 else -1.0)
				frame.set_move((away.normalized() if away.length() > 1.0 else boss.aim.orthogonal()).rotated(aside))
		elif left <= 0.0:
			var open: float = clampf(out.angle_to(OPEN_FLOOR - middle), -0.6, 0.6)
			var to: Vector2 = middle + out.normalized().rotated(open) * 66.0 - body.place()
			if to.length() > 4.0:
				frame.set_move(to.normalized())


## The whole search for a way through him is `tests/bots/wizard_perfect.gd`; this is what every blow asks of a player.
func test_whoever_steps_out_of_each_blow_is_never_struck_by_one() -> void:
	var steps := StepsOut.new()
	var shown := func(by: int, hand: int, _card: StringName, _from: Vector2, _way: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
		var sense: CastSense = boss.caster.next_cast_sense(hand) if boss != null and by == boss.id else null
		if sense != null and sense.reach > 0.0 and sense.close_reach > 30.0 and sense.close_reach < 120.0:
			# The hammer lands on a spot, and its shock goes round that.
			steps.lands = (sense.strikes_from + sense.close_reach) * 0.5 if sense.strikes_from > 0.0 else 0.0
			steps.far = SHOCK if steps.lands > 0.0 else sense.close_reach
			steps.since = 0.0
			steps.stood = Vector2.INF
			steps.blocked = 0
			steps.left = seconds + (SHOCK_LASTS if steps.lands > 0.0 else 0.1)
	events.cast_winding.connect(shown)
	await _play(-1, 24.0, steps)
	events.cast_winding.disconnect(shown)
	root.get_node("Frames").call("set_source", 0, null)
	check(_names().count("The Blade") >= 4 and _names().has("The Late One"), "he struck: %s" % [_names()])
	check(clean.is_empty(), "struck by %s" % [clean])


## The owner, 2026-12-27: "No, nothing stops him." What dazes, freezes, breaks a cast or takes over a body does its damage, and no more.
func test_nothing_stops_him() -> void:
	for phase: int in [HAND, NIGHT]:
		casts.clear()
		var lost: Array[float] = [0.0]
		var stopped: Array[String] = []
		var pound: Callable = func() -> void:
			var by: int = (flow.get_wizard(0) as Actor).id
			var full: float = boss.health.health
			boss.combat.stagger.hit(boss.id, 10000.0, 1000.0, 4.0)
			boss.combat.hit(by, boss, 10.0)
			for n in 3:
				boss.combat.apply_status(by, boss, &"chill", 5.0, 0.5)
			lost[0] += full - boss.health.health
			if boss.combat.pace(boss) < 1.0 or boss.combat.dazed_left(boss) > 0.0:
				stopped.append("at tick %d" % ticks)
			boss.health.health = full
		await _play(phase, 12.0, null, pound)
		var order: Array = ["The Blade", "The Blade", "The Late One"] if phase < 0 else ["The Scythe", "The Needle"]
		check(stopped.is_empty(), "phase %d: never slowed, frozen or dazed: %s" % [phase, stopped.slice(0, 3)])
		check_equal(_blow_names().slice(0, order.size()), order, "phase %d: each blow as it comes to him alone" % phase)
		check(lost[0] > 0.0, "phase %d: the damage is done" % phase)
		check_equal(boss.combat.stagger.broke_of(boss.id), 0, "phase %d: no cast broken" % phase)
		flow.stop_run()
	for stats: ActorStats in [DATA.stats, DATA.phases[1].stats]:
		check_equal([stats.resist_frost, stats.resist_possess], [1.0, 1.0], "nor chilled or taken over, in any phase")
	check_equal(DATA.stagger, &"", "no meter to fill")


func test_his_health_waits_as_his_page_says() -> void:
	check_equal(DATA.phases.map(func(phase: EnemyPhase) -> float: return phase.health_waits), [13.0, 0.0, 14.0, 0.0, 14.0, 0.0, 20.0], "his health waits at the big patterns")


func test_no_one_shot_costs_more_than_his_page_says() -> void:
	var spells: SpellsScript = root.get_node("Spells") as SpellsScript
	var sets: Array[Array] = [[DATA.staffs, DATA.stats]]
	for phase in DATA.phases:
		sets.append([phase.staffs, phase.stats if phase.stats != null else sets[-1][1]])
	var seen: int = 0
	for told in sets:
		var stats: ActorStats = told[1]
		for entry: StaffCards in told[0]:
			for spell: CompiledSpell in StaffKit.foes_staff(spells, entry.cards, entry.staff, stats.spell_scale).nodes:
				if spell.hit == null or spell.hit.kind != &"shot" or not spell.has_trait(CarrierTraits.HIT):
					continue
				seen += 1
				check(spell.hit.damage * stats.power <= (38.0 if entry.staff.display_name == "The Crescent" else 30.5), "%s: one shot costs %.1f" % [entry.staff.display_name, spell.hit.damage * stats.power])
	check(seen > 20, "his shots were seen (%d)" % seen)


## Regression: whoever walked away from his feet as the hammer was warned of came to where its ring of shots is born just
## as it fell, and took 75 to 171 health at once. Nothing limits what one cast takes (the owner, 2026-12-29: "Attacks
## should hurt"), so its warning must be long enough to walk out of its middle.
func test_who_walks_from_the_warning_is_out_of_the_hammer() -> void:
	var away := StepAway.new(root)
	var met: int = 0
	for at in range(-1, DATA.phases.size()):
		var profile: AIProfile = DATA.profile if at < 0 else DATA.phases[at].profile
		var staffs: Array[StaffCards] = DATA.staffs if at < 0 else DATA.phases[at].staffs
		for plan: AttackPlan in profile.attack_plans:
			var entry: StaffCards = staffs[plan.staffs[0]]
			if entry.staff.display_name != "The Late One":
				continue
			met += 1
			if at >= 0:
				var stands: float = away.costs(DATA, entry, plan, 1.0, Vector2(80.0, 0.0), Vector2.ZERO)
				check(stands >= 60.0, "phase %d: who stands where it lands pays (%.0f)" % [at + 1, stands])
			for far: float in [15.0, 35.0]:
				for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
					var cost: float = away.costs(DATA, entry, plan, 1.0, Vector2(far, 0.0), way)
					check(cost >= 0.0 and cost <= 45.0, "phase %d: from %s px along %s it takes %.0f" % [at + 1, far, way, cost])
			if at < 0:
				break
	check_equal(met, 5, "the phases it is met in")


## In his last phase, from his feet to 100 px off, there is a straight walk out of the Crescent and out of the hammer, aimed
## anew until his aim stands: one cut or one shot of its ring at most. (Under the phase's pattern too: measured with
## snapshots of the real fight, docs/milestones/wizard-boss.md, "Walked out of".)
func test_a_walk_gets_out_of_his_last_blows() -> void:
	var away := StepAway.new(root)
	var met: Array[String] = []
	for plan: AttackPlan in DATA.phases[EVERYONE].profile.attack_plans:
		var entry: StaffCards = DATA.phases[EVERYONE].staffs[plan.staffs[0]]
		if not entry.staff.display_name in ["The Crescent", "The Late One"]:
			continue
		met.append(entry.staff.display_name)
		var data := DATA.duplicate() as EnemyBase
		data.profile = DATA.phases[EVERYONE].profile
		for far: float in [0.0, 30.0, 60.0, 100.0]:
			# (The hammer lands 82 px off: alone it does not reach who stands at his feet.)
			if entry.staff.display_name == "The Crescent" or far >= 60.0:
				away.costs_on(data, entry, plan, 1.0, Vector2(far, 0.0), func(_from_body: Vector2) -> Vector2: return Vector2.ZERO)
				check(away.whole >= 60.0, "%s from %.0f px: who stands still pays (%.0f)" % [entry.staff.display_name, far, away.whole])
			var least: float = INF
			for way in 8:
				var walks: Vector2 = Vector2.from_angle(TAU * (way + 2) / 8.0)
				if away.costs_on(data, entry, plan, 1.0, Vector2(far, 0.0), func(_from_body: Vector2) -> Vector2: return walks) >= 0.0:
					least = minf(least, away.whole)
				if least <= 25.0:
					break
			check(least <= 25.0, "%s from %.0f px: the best walk takes %.0f" % [entry.staff.display_name, far, least])
	check_equal(met, ["The Crescent", "The Late One"], "his last phase has both")
