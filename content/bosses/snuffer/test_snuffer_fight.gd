extends "res://tests/support/suite.gd"
## The Snuffer's fight as the game plays it (docs/milestones/wizards-castle.md, "The mini boss"): by its trial run, in
## its own round, on the real autoloads. It goes from candle to candle and is open as its hood is off; in the dark it
## hunts, and one candle calls it back; its bell never costs a lone wizard more than one candle; and as it falls the
## twelve hours light again, one after another.
##
## This test is the Snuffer's own: deleting its folder deletes it (decision 28).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const TRIAL: StringName = &"snuffer_trial"
const STEP: float = 1.0 / 60.0
const HOURS: int = 12
const BELL: int = 3
const BELL_SECONDS: float = 3.0

var flow: FlowScript
var tick: TickScript
var input: Node
var boss: Actor
var wizard: Actor


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	flow.run_id_to_play = TRIAL


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.call("leave", 0)
	await commands_applied()


## The fight begun with one wizard nothing kills in the middle of the dial.
func _begin() -> void:
	input.call("add_virtual_device", 0)
	EventBus.of(root).play_requested.emit(0)
	boss = flow.entrances.bodies[0] as Actor
	wizard = flow.get_wizard(0) as Actor
	wizard.health.invincible = true
	wizard.set_place(Vector2(416.0, 420.0))
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
	return -1.0


func _candles() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.contents.of_kind(PropBase):
		if (body as Actor).state_triggers != null:
			found.append(body as Actor)
	return found


func _lit() -> int:
	return RoomLights.count(boss, HOURS)


func _all(state: StringName) -> void:
	for candle: Actor in _candles():
		candle.state_triggers.enter(state)


func test_its_data_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	var data: EnemyBase = registry.call("get_resource", &"bosses", &"snuffer") as EnemyBase
	check_equal(data.problems(), PackedStringArray(), "no problems")
	check(StoryValidator.check_lore("snuffer.tres", data.lore, true).is_empty(), "its story fits its card")
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = registry
	for entry: StaffCards in data.phases[0].staffs:
		var called: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s is a sound staff" % called)
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % called)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % called)
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s is seen coming" % called)
	for profile: AIProfile in data.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.snuffs != null:
				for cue: StringName in [plan.snuffs.lower_cue, plan.snuffs.cover_cue, plan.snuffs.raise_cue]:
					check(registry.call("get_resource", &"cues", cue) is CueBase, "the cue '%s'" % cue)


func test_it_goes_from_candle_to_candle_and_is_open_at_each() -> void:
	_begin()
	check_equal(_lit(), HOURS, "twelve candles, all lit")
	check(_until(func() -> bool: return boss.snuffing.stage == Snuffing.Stage.COVERS, 12.0) >= 0.0, "it puts one out")
	var first: int = boss.snuffing.light
	var before: float = boss.health.health
	var whole: float = 10.0
	boss.combat.hit(wizard.id, boss, whole)
	check(before - boss.health.health > whole * 1.3, "its bare head takes more: %.1f of %.1f" % [before - boss.health.health, whole])
	check(_until(func() -> bool: return boss.snuffing.stage == Snuffing.Stage.LOWERS, 20.0) >= 0.0, "and goes on")
	check(boss.snuffing.light != first, "to another one")


func test_in_the_dark_it_hunts_until_one_candle_is_lit() -> void:
	_begin()
	_all(&"unlit")
	check(_until(func() -> bool: return boss.snuffing.stage == Snuffing.Stage.NONE, 5.0) >= 0.0, "nothing to put out")
	# (The wizard in the middle, clear of the candles: walking up to one lights it.)
	boss.set_place(Vector2(270.0, 400.0))
	var nearest: Array[float] = [INF]
	_until(func() -> bool:
		nearest[0] = minf(nearest[0], boss.place().distance_to(wizard.place()))
		return nearest[0] < 120.0, 8.0)
	check(nearest[0] < 120.0, "it comes for the wizard: %.0f px" % nearest[0])
	check_equal(_lit(), 0, "with none lit")
	check_equal(boss.snuffing.stage, Snuffing.Stage.NONE, "its hood on its head")
	var candle: Actor = _candles()[5]
	check(_until(func() -> bool:
		# (Smoke it threw before may put it out on the way.)
		if candle.state_triggers.state_id() != &"lit":
			candle.state_triggers.enter(&"lit")
		return boss.snuffing.stage == Snuffing.Stage.LOWERS, 14.0) >= 0.0, "one candle, and it is back at work")


## Whether it winds its bell up.
func _rings() -> bool:
	var plan: AttackPlan = AIAttackPlans.current((boss.home_controller as AIController).brain)
	return plan != null and plan.staffs.has(BELL) and boss.caster.is_winding(AIAttackPlans.hand_of((boss.home_controller as AIController).brain, BELL))


func test_its_bell_costs_a_lone_wizard_one_candle_at_most() -> void:
	_begin()
	boss.health.health = boss.health.max_health * 0.45
	var bells: int = 0
	var worst: int = 0
	for n in 3:
		if _until(_rings, 60.0) < 0.0:
			break
		_until(func() -> bool: return not _rings(), 5.0)
		# (What flew before it is not the bell's.)
		_all(&"lit")
		bells += 1
		var least: Array[int] = [HOURS]
		_until(func() -> bool:
			least[0] = mini(least[0], _lit())
			return false, BELL_SECONDS)
		worst = maxi(worst, HOURS - least[0])
	check(bells >= 2, "%d bells" % bells)
	check(worst <= 1, "%d candles out in one of them" % worst)


func test_as_it_falls_the_hours_light_one_after_another() -> void:
	_begin()
	var candles: Array[Actor] = _candles()
	# Long out, put out by its void a moment ago, and by water: every one lights again.
	var out: Array[StringName] = [&"unlit", &"smothered", &"snuffed"]
	for n in candles.size():
		candles[n].state_triggers.enter(out[n % out.size()])
	tick.run(STEP)
	check_equal(_lit(), 0, "all out")
	boss.combat.hit(wizard.id, boss, 100000.0)
	var order: PackedInt32Array = PackedInt32Array()
	_until(func() -> bool:
		# (The end of the fight walks the wizard to the door, and a walk past a candle lights it.)
		wizard.set_place(Vector2(416.0, 420.0))
		for n in candles.size():
			if candles[n].state_triggers.state_id() == &"lit" and not order.has(n):
				order.append(n)
		return order.size() == HOURS, 6.0)
	check_equal(order, PackedInt32Array(range(HOURS)), "from one o'clock to twelve")


## Taken as its hood is over a candle and as it comes down on one, restored and played on: the same state each tick.
func test_restored_with_its_hood_off_it_plays_on_the_same() -> void:
	_begin()
	for stage: Snuffing.Stage in [Snuffing.Stage.LOWERS, Snuffing.Stage.COVERS] as Array[Snuffing.Stage]:
		check(_until(func() -> bool: return boss.snuffing.stage == stage and boss.snuffing.share() > 0.3, 20.0) >= 0.0, "it is at a candle")
		var snapshot := Snapshot.take(tick.state_areas(), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
		var before: PackedInt64Array = _hashes()
		var was: Array = [boss.snuffing.stage, boss.snuffing.put_out, boss.snuffing.been.duplicate()]
		check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
		check_equal(boss.snuffing.stage, stage, "back at it")
		check_equal(_hashes(), before, "stage %d: the same each tick" % stage)
		check_equal([boss.snuffing.stage, boss.snuffing.put_out, boss.snuffing.been], was, "and it is where it was")


func _hashes() -> PackedInt64Array:
	var walk := StateWalk.new()
	walk.with_paths = false
	var found := PackedInt64Array()
	for i in 240:
		tick.run(STEP)
		found.append(SimHash.whole(SimHash.areas(tick.state_areas(), walk)))
	return found
