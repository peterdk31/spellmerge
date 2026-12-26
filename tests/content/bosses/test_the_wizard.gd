extends "res://tests/support/suite.gd"
## The wizard (content/bosses/the_wizard, docs/milestones/wizard-boss.md) keeps his promises in the real game: the same
## order each time, every attack warned of for half a second or more, no blow within a second of a hammer or a scythe, a
## hit of no more than his page says, and his big patterns made from the same place along the same line.

const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const DATA: EnemyBase = preload("res://content/bosses/the_wizard/the_wizard.tres")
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


## He stands, in his phase `phase` (-1: his first), and plays `seconds` against a player beside him who does not die.
func _play(phase: int, seconds: float) -> void:
	flow.run_id_to_play = &"wizard_trial"
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	events.play_requested.emit(0)
	_run_until(func() -> bool: return flow.fallen_boss.stands, 600)
	events.crumble_requested.emit((flow.fallen_boss.boss as Actor).id)
	# The Favourite's body goes as a frame ends.
	await tree.physics_frame
	await tree.process_frame
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS and not flow.boss_intro.opened, 900)
	boss = flow.last_foe.body as Actor
	if boss == null:
		check(false, "he stands")
		return
	if phase >= 0:
		boss.health.health = boss.health.max_health * DATA.phases[phase].health_below
		boss.phases.begin(phase)
	var player := flow.get_wizard(0) as Actor
	for at in roundi(seconds / DT):
		player.health.heal(1000.0)
		if at % 30 == 0:
			player.set_local_place(player.local_place() + (boss.place() + Vector2(-56.0, 0.0) - player.place()).limit_length(40.0))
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
	check_equal(_names().slice(0, 8), ["The Hand", "The Hand", "The Late One", "The Ring", "The Hand", "The Ring", "The Hand", "The Late One"], "blade, blade, hammer, ring; then the ring between the blades")
	_check_fair()
	_check_way_out()
	check_equal(hits.is_empty(), false, "it strikes")
	for what in hits:
		check(hits[what] <= (12.0 if what.contains("katana") else 25.0), "phase 1 is the teacher, two shots at once or the hammer the worst of it: %s for %.1f" % [what, hits[what]])


func test_the_room_has_its_order() -> void:
	await _play(1, 21.0)
	check_equal(_names().slice(0, 10), ["The Ring That Waits", "The Hand", "The Hand", "The Needle", "The Seals", "The Hand", "The Late One", "The Answer", "The Answer", "The Answer"], "hanging ring, blades, needle; seals, blade, hammer; the answer, three turns")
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


func test_nothing_he_does_costs_more_than_his_page_says() -> void:
	check_equal([DATA.stats.cast_at_most, DATA.phases[1].stats.cast_at_most], [25.0, 35.0], "a cast, in the phase that teaches and after it")
	check_equal(DATA.stats.returned_at_most, 20.0, "an answer")
	check_equal(DATA.phases.map(func(phase: EnemyPhase) -> float: return phase.health_waits), [12.0, 0.0, 14.0, 0.0, 9.0], "his health waits at the big patterns")
