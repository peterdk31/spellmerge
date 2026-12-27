extends "res://tests/support/suite.gd"
## The wizard (content/bosses/wizard, docs/milestones/wizard-boss.md) keeps his promises in the real game: the same
## order each time, every attack warned of for half a second or more, no blow within a second of a hammer or a scythe, a
## hit of no more than his page says, and his big patterns made from the same place along the same line.

const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const DATA: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
const DT: float = 1.0 / 60.0
const LEAST_WARNING: float = 0.5
const REST: float = 1.0
## How long a player takes to see a warning, seconds.
const REACTS: float = 0.2

var flow: FlowScript
var tick: TickScript
var events: EventBus
var boss: Actor = null
var ticks: int = 0
## His casts (the staff's name, the tick) and wind-ups (its name, the seconds; how far it reaches), and where and which way each left.
var casts: Array[Array] = []
var warnings: Dictionary[String, float] = {}
var hits: Dictionary[String, float] = {}
var reaches: Dictionary[String, float] = {}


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
	if boss != null and by == boss.id and (casts.is_empty() or casts[-1][0] != _name_of(hand) or ticks - (casts[-1][1] as int) > 30):
		reaches[_name_of(hand)] = boss.caster.next_cast_sense(hand).close_reach
		warnings[_name_of(hand)] = minf(warnings.get(_name_of(hand), INF), seconds)


func _on_left(by: int, hand: int) -> void:
	if boss != null and by == boss.id:
		casts.append([_name_of(hand), ticks, boss.global_position + boss.hand_offset, boss.aim])


func _on_hit(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	if boss != null and by == boss.id and target != boss:
		var what: String = "%s %s" % [kind, card]
		hits[what] = maxf(hits.get(what, 0.0), amount)


## He stands, in his phase `phase` (-1: his first), and plays `seconds` against a player beside him who does not die, or who walks by `steps`;
## `meanwhile` is called before each tick.
func _play(phase: int, seconds: float, steps: StepsOut = null, meanwhile: Callable = Callable()) -> void:
	flow.run_id_to_play = &"wizard_trial"
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	events.play_requested.emit(0)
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
	if steps != null:
		steps.boss = boss
		steps.body = player
		root.get_node("Frames").call("set_source", 0, steps)
	for at in roundi(seconds / DT):
		player.health.heal(1000.0)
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


## Every wind-up was long enough, and nothing swung within a second of a heavy blow.
func _check_fair() -> void:
	for staff in warnings:
		check(warnings[staff] >= LEAST_WARNING - 0.001, "%s is warned of for %.2f s" % [staff, warnings[staff]])
	for at in range(1, casts.size()):
		if (casts[at - 1][0] as String) in ["The Late One", "The Scythe"]:
			check((casts[at][1] - casts[at - 1][1]) * DT >= REST, "%s leaves %.2f s after %s" % [casts[at][0], (casts[at][1] - casts[at - 1][1]) * DT, casts[at - 1][0]])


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
	await _play(-1, 21.0)
	check_equal(_names().slice(0, 8), ["The Blade", "The Blade", "The Late One", "The Ring", "The Blade", "The Ring", "The Blade", "The Late One"], "blade, blade, hammer, ring; then the ring between the blades")
	_check_fair()
	_check_way_out()
	check_equal(hits.is_empty(), false, "it strikes")
	for what in hits:
		check(hits[what] <= (12.0 if what.contains("katana") else 25.0), "phase 1 is the teacher, two shots at once or the hammer the worst of it: %s for %.1f" % [what, hits[what]])


func test_the_room_has_its_order() -> void:
	await _play(1, 21.0)
	check_equal(_names().slice(0, 10), ["The Ring That Waits", "The Blade", "The Blade", "The Needle", "The Seals", "The Blade", "The Late One", "The Answer", "The Answer", "The Answer"], "hanging ring, blades, needle; seals, blade, hammer; the answer, three turns")
	_check_fair()
	_check_way_out()
	check_equal(boss.health.health, boss.health.max_health * DATA.phases[1].health_below, "his own seals do him no harm")
	for what in hits:
		check(hits[what] <= (16.0 if what.contains("swing") and not what.contains("hammer") else 35.0), "%s for %.1f" % [what, hits[what]])


func test_the_night_has_its_order() -> void:
	await _play(3, 23.0)
	check_equal(_names().slice(0, 9), ["The Ring That Waits", "The Scythe", "The Three", "The Three", "The Three", "The Seals", "The Needle", "The Late One", "The Pull"], "hanging ring, scythe, three shots; seals, needle, hammer; the pull")
	_check_fair()
	_check_way_out()
	for what in hits:
		check(hits[what] <= 35.0, "%s for %.1f" % [what, hits[what]])


func test_a_big_pattern_is_the_same_each_time() -> void:
	await _play(0, 6.0)
	check(not casts.is_empty() and casts.all(func(cast: Array) -> bool: return cast[0] in ["The Ring", "The Lesson"]), "the Lesson alone (%s)" % [_names().slice(0, 4)])
	var plant: StaffPlant = DATA.phases[0].profile.attack_plans[0].plants
	for cast: Array in casts:
		check((cast[2] as Vector2).distance_to(casts[0][2]) < 0.5, "from one place")
		check(absf((cast[3] as Vector2).angle_to(plant.way())) < 0.001, "along one line")
	check(boss.health.waiting, "and his health waits")


## The walk of one who sees each blow REACTS late: out of it, or in under the one that lands farther off; between two they
## stand where he strikes from. No dash.
class StepsOut extends FrameSource:
	var boss: Actor
	var body: Actor
	var near: float = 0.0
	var far: float = 0.0
	var since: float = 0.0
	var left: float = 0.0

	func fill_frame(frame: InputFrame, delta: float) -> void:
		frame.clear()
		var out: Vector2 = body.place() - boss.place()
		var off: float = out.length()
		left -= delta
		since += delta
		if left > 0.0 and since >= REACTS:
			var under: bool = near > 0.0 and off - near < far - off
			if off < far + 14.0 and off > near - 14.0:
				frame.set_move((-out if under else out).normalized())
		elif left <= 0.0 and absf(off - 66.0) > 4.0:
			frame.set_move((out if off < 66.0 else -out).normalized())


## The whole search for a way through him is `tests/bots/wizard_perfect.gd`; this is what every blow asks of a player.
func test_whoever_steps_out_of_each_blow_is_never_struck_by_one() -> void:
	var steps := StepsOut.new()
	var shown := func(by: int, hand: int, _card: StringName, _from: Vector2, _way: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
		var sense: CastSense = boss.caster.next_cast_sense(hand) if boss != null and by == boss.id else null
		if sense != null and sense.reach > 0.0 and sense.close_reach > 30.0 and sense.close_reach < 120.0:
			steps.near = sense.strikes_from
			steps.far = sense.close_reach
			steps.since = 0.0
			steps.left = seconds + 0.1
	events.cast_winding.connect(shown)
	await _play(-1, 24.0, steps)
	events.cast_winding.disconnect(shown)
	root.get_node("Frames").call("set_source", 0, null)
	check(_names().count("The Blade") >= 4 and _names().has("The Late One"), "he struck: %s" % [_names()])
	for what in hits:
		check(what.contains("bolt"), "struck by %s for %.1f" % [what, hits[what]])


## The owner, 2026-12-27: "No, nothing stops him." What dazes, freezes, breaks a cast or takes over a body does its damage, and no more.
func test_nothing_stops_him() -> void:
	for phase: int in [-1, 3]:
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
		var order: Array = ["The Blade", "The Blade", "The Late One", "The Ring"] if phase < 0 else ["The Ring That Waits", "The Scythe", "The Three", "The Three", "The Three"]
		check(stopped.is_empty(), "phase %d: never slowed, frozen or dazed: %s" % [phase, stopped.slice(0, 3)])
		check_equal(_names().slice(0, order.size()), order, "phase %d: each blow as it comes to him alone" % phase)
		check(lost[0] > 0.0, "phase %d: the damage is done" % phase)
		check_equal(boss.combat.stagger.broke_of(boss.id), 0, "phase %d: no cast broken" % phase)
		flow.stop_run()
	for stats: ActorStats in [DATA.stats, DATA.phases[1].stats]:
		check_equal([stats.resist_chill, stats.resist_possess], [1.0, 1.0], "nor chilled or taken over, in any phase")
	check_equal(DATA.stagger, &"", "no meter to fill")


func test_nothing_he_does_costs_more_than_his_page_says() -> void:
	check_equal([DATA.stats.cast_at_most, DATA.phases[1].stats.cast_at_most], [25.0, 35.0], "a cast, in the phase that teaches and after it")
	check_equal(DATA.stats.returned_at_most, 20.0, "an answer")
	check_equal(DATA.phases.map(func(phase: EnemyPhase) -> float: return phase.health_waits), [12.0, 0.0, 14.0, 0.0, 9.0], "his health waits at the big patterns")
