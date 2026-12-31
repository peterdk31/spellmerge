extends "res://tests/support/suite.gd"
## The Snuffer's fight as the game plays it (docs/milestones/wizards-castle.md, "The mini boss"): by its trial run, in
## its own round, on the real autoloads. It goes from candle to candle and is open as its hood is off; in the dark it
## hunts, and one candle calls it back; its bell never costs a lone wizard more than one candle; and as it falls the
## twelve hours light again, one after another.
##
## This test is the Snuffer's own: deleting its folder deletes it (decision 28).
# unit-test-heavy

const StaffKit := preload("res://tests/support/staff_kit.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const TRIAL: StringName = &"snuffer_trial"
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026
const HOURS: int = 12
## So many are lit again before it puts any out (`LightSnuff.rekindled`).
const RELIT: int = 3
## Its room's floor round the middle.
const FLOOR := Rect2(-384.0, -204.0, 768.0, 408.0)
## Places in its list of staffs (snuffer.tres).
const SMOKE: int = 1
const CAP: int = 3
const DIAL: int = 8
const CLOCK: int = 10
const BELL: int = 7
const BELL_SECONDS: float = 3.0

## Out of the way at its room's end, and how wide a shot of its smoke is.
const FAR := Vector2(416.0, 510.0)
const SHOT: float = 5.0
## Where the way through a round of the lights has them aim.
const AIMED := Vector2(-40.0, 90.0)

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
	tick.sim.run_seed = RUN_SEED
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


func _brain() -> AIBrain:
	return (boss.home_controller as AIController).brain


## Whether it winds up staff number `staff` of its list.
func _winds(staff: int) -> bool:
	var hand: int = AIAttackPlans.hand_of(_brain(), staff)
	return hand >= 0 and boss.caster.is_winding(hand)


## Every candle out but those of these hours.
func _only(hours: PackedInt32Array) -> void:
	var candles: Array[Actor] = _candles()
	for n in candles.size():
		var state: StringName = &"lit" if hours.has(n) else &"unlit"
		if candles[n].state_triggers.state_id() != state:
			candles[n].state_triggers.enter(state)


func _all(state: StringName) -> void:
	for candle: Actor in _candles():
		candle.state_triggers.enter(state)


## Whether what `entry` casts puts candles out.
func _puts_out(entry: StaffCards) -> bool:
	return not entry.staff.spares_own and (entry.cards.has(&"void") or entry.cards.has(&"bell"))


func test_its_data_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	var data: EnemyBase = registry.call("get_resource", &"bosses", &"snuffer") as EnemyBase
	check_equal(data.problems(), PackedStringArray(), "no problems")
	check(StoryValidator.check_lore("snuffer.tres", data.lore, true).is_empty(), "its story fits its card")
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = registry
	for entry: StaffCards in data.staffs + data.phases[0].staffs:
		var called: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s is a sound staff" % called)
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % called)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % called)
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s is seen coming" % called)
	for at in 2:
		var held: Array[StaffCards] = data.staffs if at == 0 else data.phases[0].staffs
		for plan: AttackPlan in (data.profile if at == 0 else data.phases[0].profile).attack_plans:
			for staff: int in plan.staffs:
				check(plan.lights_least >= RELIT or not _puts_out(held[staff]), "%s puts out none of the first candles lit after a dark" % held[staff].staff.display_name)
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


## As its cap comes down over a candle the shades that candle throws draw in with its light, a little a frame, and it is
## none of the room's lights once it is out; the clock's light and the other eleven throw theirs as before.
func test_the_shades_draw_in_with_the_candle_it_covers() -> void:
	var shades := own(LitShadesScript.new()) as LitShadesScript
	root.add_child(shades)
	shades.bind(EventBus.of(root), root.get_node("Registry"))
	_begin()
	for n in 60:
		await process_frame
		shades.step(STEP)
	var room: LitShadesScript.RoomsScript.LitRoom = shades.rooms.rooms[0]
	check_equal(room.points.size(), HOURS + 1, "every candle and the clock is a light of the room")
	check(Array(room.strengths).min() > 0.0, "and each burns: %s" % room.strengths)
	check(_until(func() -> bool: return boss.snuffing.stage == Snuffing.Stage.LOWERS, 12.0) >= 0.0, "it is at one")
	var foot: Vector2 = root.get_node("Actors").call("node_of", boss.snuffing.light).global_position
	var at: int = 0
	for n in room.points.size():
		at = n if room.points[n].distance_to(foot) < room.points[at].distance_to(foot) else at
	var others: PackedFloat32Array = room.reaches.duplicate()
	var whole: float = room.reaches[at]
	var least: float = whole
	# (How far it shades as strongly as it burns: what one sees of it.)
	var was: float = whole * room.strengths[at]
	var step: float = 0.0
	for n in 300:
		if room.strengths[at] <= 0.0:
			break
		await process_frame
		shades.step(STEP)
		var now: float = room.reaches[at] * room.strengths[at]
		step = maxf(step, absf(now - was))
		was = now
		least = minf(least, room.reaches[at])
	check(least < whole * 0.2, "its light draws in: %.0f of %.0f px" % [least, whole])
	check(step < whole * 0.25, "a little a frame: %.0f px at most" % step)
	check_equal(room.strengths[at], 0.0, "and is out")
	others[at] = room.reaches[at]
	check_equal(room.reaches, others, "the others reach as far as before")


func test_in_the_dark_it_hunts_until_candles_are_lit() -> void:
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
	check(_until(func() -> bool:
		# (Smoke it threw before may put one out on the way.)
		for n in 3:
			if _candles()[n].state_triggers.state_id() != &"lit":
				_candles()[n].state_triggers.enter(&"lit")
		return boss.snuffing.stage == Snuffing.Stage.LOWERS, 14.0) >= 0.0, "three candles, and it is back at them")


func test_its_bell_costs_a_lone_wizard_one_candle_at_most() -> void:
	_begin()
	boss.health.health = boss.health.max_health * 0.45
	var bells: int = 0
	var worst: int = 0
	for n in 3:
		# (It rings only over a room with some lit.)
		if _until(func() -> bool:
			if _lit() < 3:
				_all(&"lit")
			return _winds(BELL), 60.0) < 0.0:
			break
		_until(func() -> bool: return not _winds(BELL), 5.0)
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


## A quarter of its health gone it breathes in and puts all twelve out itself, from twelve o'clock back to one; nothing strikes
## meanwhile, no candle takes light for a while after, by nobody, and it hunts. Then one lit calls it back.
func test_as_it_wakes_it_puts_out_every_hour_and_hunts() -> void:
	_begin()
	var candles: Array[Actor] = _candles()
	_all(&"lit")
	candles[4].state_triggers.enter(&"unlit")
	wizard.health.invincible = false
	wizard.health.max_health = 100000.0
	wizard.health.health = 100000.0
	_until(func() -> bool: return boss.caster.is_winding(1), 20.0)
	boss.health.health = boss.health.max_health * 0.45
	check(_until(func() -> bool: return boss.phases.current == 0, 2.0) >= 0.0, "it wakes")
	var whole: float = wizard.health.health
	var order := PackedInt32Array()
	var took: float = _until(func() -> bool:
		for n in HOURS:
			if candles[n].state_triggers.state_id() == &"stifled" and not order.has(n):
				order.append(n)
		return order.size() == HOURS, 5.0)
	var back := PackedInt32Array(range(HOURS))
	back.reverse()
	check_equal(order, back, "the hours backwards, the one that was out too")
	check(took > 2.0 and took < 3.0, "a breath, and out they go (%.2f s)" % took)
	check_equal(_lit(), 0, "all dark")
	check_equal(wizard.health.health, whole, "and nothing struck")
	# Somebody at a candle: it does not light yet.
	var at: Vector2 = candles[2].place() + Vector2(-14.0, 6.0)
	var lit_at: float = _until(func() -> bool:
		wizard.set_place(at)
		return _lit() > 0, 8.0)
	check(lit_at > 3.5 and lit_at < 6.0, "no candle takes light for about four seconds (%.2f)" % lit_at)
	wizard.set_place(Vector2(416.0, 420.0))
	_until(func() -> bool: return false, 2.0)
	# (The hours it strikes light candles too: none but these are left burning.)
	_only([2])
	check(_until(func() -> bool:
		if candles[2].state_triggers.state_id() != &"lit":
			return true
		_only([2])
		return boss.snuffing.is_busy(), 9.0) < 0.0, "that one alone it leaves: not dark twice running by its doing")
	check(_until(func() -> bool:
		_only([2, 3, 4])
		return boss.snuffing.stage == Snuffing.Stage.LOWERS, 14.0) >= 0.0, "three, and it is back at its candles")


## In that first dark the dead candles themselves throw: each of the twelve flares up in its turn, clockwise, glowing
## before it does, its flames go across the dial and light what they reach, and smoke comes the other way round. Nothing
## cast there would put out the first candle lit.
func test_in_the_first_dark_the_candles_throw_in_turn() -> void:
	_begin()
	var data: EnemyBase = boss.data
	boss.health.health = boss.health.max_health * 0.45
	_until(func() -> bool: return boss.phases.current == 0, 2.0)
	check(_until(func() -> bool: return _lit() == 0, 5.0) >= 0.0, "all dark")
	var wound: Dictionary[int, bool] = {}
	var glowing: Array[Vector2] = []
	var early: Array[int] = [0, 0]
	var known: Array[int] = [0]
	var half: Array[int] = [HOURS]
	var hear: Callable = func(_by: int, cue: StringName, at: Vector2, _way: Vector2, _size: float, _tint: Color, _cards: int) -> void:
		if cue == &"snuffer_wick_glows":
			glowing.append(at)
	boss.events.cue_shown.connect(hear)
	var aimed: Array[int] = [0, 0]
	var hours := PackedInt32Array()
	var candles: Array[Actor] = _candles()
	var took: float = _until(func() -> bool:
		wizard.set_place(Vector2(416.0, 480.0))
		for staff in data.phases[0].staffs.size():
			if _winds(staff):
				wound[staff] = true
		var hand: int = AIAttackPlans.hand_of(_brain(), DIAL)
		if hand >= 0 and boss.spells.is_standing(boss.caster_number(), hand):
			var from: Vector2 = boss.spells.cast_origin_of(boss.caster_number(), hand)
			for n in HOURS:
				if candles[n].place().distance_to(from) < 80.0 and candles[n].place().distance_to(from) <= _nearest(candles, from) and (hours.is_empty() or hours[-1] != n):
					hours.append(n)
					# (The first glows as its staff winds up there.)
					early[0] += int(hours.size() > 1)
					early[1] += int(hours.size() > 1 and _glowed(glowing.slice(0, known[0]), candles[n]))
					if hours.size() == HOURS / 2:
						half[0] = _lit()
		known[0] = glowing.size()
		var other: int = AIAttackPlans.hand_of(_brain(), DIAL + 1)
		if other >= 0 and boss.spells.is_standing(boss.caster_number(), other):
			aimed[0] += 1
			var to: Vector2 = wizard.place() - boss.spells.cast_origin_of(boss.caster_number(), other)
			aimed[1] += int(absf(to.angle_to(boss.spells.cast_way_of(boss.caster_number(), other))) < 0.2)
		return hours.size() >= HOURS, 18.0)
	var glows: int = glowing.size()
	var lit: int = _lit()
	check(took > 10.0 and took < 15.0, "about a second an hour (%.1f s)" % took)
	check(glows >= HOURS and glows <= HOURS + 1, "one glow an hour (%d)" % glows)
	# Then it is over, and the hours strike in the light it left, before any more of it.
	var again: Array[int] = [0]
	check(_until(func() -> bool:
		wizard.set_place(Vector2(416.0, 480.0))
		again[0] += int(_winds(DIAL) and glowing.size() > HOURS + 2)
		return _winds(CLOCK), 12.0) >= 0.0, "soon the hours strike")
	check_equal(again[0], 0, "and the candles do not begin again")
	boss.events.cue_shown.disconnect(hear)
	check(wound.has(DIAL) and wound.has(DIAL + 1), "flames and smoke: %s" % [wound.keys()])
	check_equal(early[1], early[0], "each glows before its turn")
	check(aimed[0] > 60 and aimed[1] > aimed[0] * 0.95, "the smoke comes at the wizard (%d of %d steps)" % [aimed[1], aimed[0]])
	var clockwise := PackedInt32Array([HOURS - 1])
	clockwise.append_array(PackedInt32Array(range(HOURS - 1)))
	check_equal(hours, clockwise, "from every hour in its turn, twelve o'clock first")
	for n in HOURS:
		check(_glowed(glowing, candles[n]), "the wick of hour %d glows" % (n + 1))
	check(half[0] <= HOURS / 2 and lit > half[0], "and the light comes back with the hours struck: %d by the sixth, %d by the last" % [half[0], lit])
	for staff: int in wound:
		var entry: StaffCards = data.phases[0].staffs[staff]
		check(not _puts_out(entry), "%s puts no candle out in the dark" % entry.staff.display_name)


## Whoever keeps far off has something to dodge within two seconds, and it goes on with its round as it throws it.
func test_it_opens_at_once_and_from_afar_as_it_walks() -> void:
	_begin()
	wizard.health.invincible = false
	wizard.health.max_health = 1000.0
	wizard.health.health = 1000.0
	var from: Vector2 = boss.place()
	var winds: float = _until(func() -> bool:
		wizard.set_place(FAR)
		return _winds(SMOKE), 2.0)
	check(winds >= 0.0 and winds < 1.0, "its smoke winds up at once (%.2f s)" % winds)
	var struck: float = _until(func() -> bool:
		wizard.set_place(FAR)
		return wizard.health.health < 1000.0, 6.0)
	check(struck >= 0.0, "and one who stands still at the room's other end is hit (%.2f s)" % struck)
	check(boss.place().distance_to(from) > 60.0, "it has walked on meanwhile (%.0f px)" % boss.place().distance_to(from))


## Regression: up close its smoke was no fight. It poured ring after ring on one warning, so a wizard who dodged at arm's
## length lost several times what the Castaway takes there. Now it breathes in before each ring, and whoever stands near as it
## begins to can walk out of it with one of its shots at most.
func test_it_breathes_in_before_each_ring_and_one_near_walks_out_of_it() -> void:
	for half in 2:
		_begin()
		wizard.set_place(FAR)
		if half == 1:
			boss.health.health = boss.health.max_health * 0.45
			check(_until(func() -> bool: return boss.phases.current == 0, 3.0) >= 0.0, "its second half")
		var rings: int = 0
		for time in 900:
			if rings == 3:
				break
			wizard.set_place(FAR)
			tick.run(STEP)
			if not _winds(SMOKE):
				continue
			var ring: Dictionary = _ring_begun()
			if ring.is_empty():
				continue
			rings += 1
			check(ring["warned"] >= 0.5, "half %d, ring %d: it breathes in first (%.2f s)" % [half, rings, ring["warned"]])
			check(_struck_at_most(ring) <= 1, "half %d, ring %d: whoever is near walks out of it (%d shots)" % [half, rings, _struck_at_most(ring)])
		check_equal(rings, 3, "half %d: it smokes" % half)
		check_equal(_rings_unwarned(10.0), 0, "half %d: no ring comes without its breath" % half)
		after_each()
		before_each()


## How many rings of its smoke leave it in `seconds` with less than half a second's breath before them.
func _rings_unwarned(seconds: float) -> int:
	var found: int = 0
	var all: int = 0
	var wound: int = 0
	var made: int = -1
	var was: int = -1
	for time in roundi(seconds / STEP):
		wizard.set_place(FAR)
		tick.run(STEP)
		var hand: int = AIAttackPlans.hand_of(_brain(), SMOKE)
		var now: int = boss.spells.casts_made(boss.caster_number(), hand) if hand >= 0 else -1
		if hand == was and now > made:
			all += 1
			found += 1 if wound < 30 else 0
		wound = wound + 1 if hand >= 0 and boss.caster.is_winding(hand) else 0
		made = now
		was = hand
	check(all > 0, "it smokes meanwhile")
	return found


## The ring its smoke winds up now: the seconds it was `warned`, where the body stood as it began (`from`), and by tick from
## then where each of its shots is (`ticks`, slot to place). Empty when it was cut short.
func _ring_begun() -> Dictionary:
	var hand: int = AIAttackPlans.hand_of(_brain(), SMOKE)
	var from: Vector2 = boss.place()
	var made: int = boss.spells.casts_made(boss.caster_number(), hand)
	var ticks: Array[Dictionary] = []
	while _winds(SMOKE) and ticks.size() < 120:
		ticks.append({})
		wizard.set_place(FAR)
		tick.run(STEP)
	var warned: float = ticks.size() * STEP
	if boss.spells.casts_made(boss.caster_number(), hand) == made:
		return {}
	var slots: Array = range(boss.projectiles.get_cap()).filter(func(slot: int) -> bool:
		return boss.projectiles.is_alive(slot) and boss.projectiles.get_position_of(slot).distance_to(boss.place() + boss.body_offset) < 40.0)
	check(slots.size() >= 20, "a ring leaves it (%d)" % slots.size())
	for time in 90:
		# (One that is gone is not looked at again: another shot may take its slot.)
		slots = slots.filter(func(slot: int) -> bool: return boss.projectiles.is_alive(slot))
		var now: Dictionary = {}
		for slot: int in slots:
			now[slot] = boss.projectiles.get_position_of(slot)
		ticks.append(now)
		wizard.set_place(FAR)
		tick.run(STEP)
	return {"warned": warned, "from": from, "ticks": ticks}


## How many shots of `ring` strike the wizard worst placed of those 60 and 70 px from it as its warning begins, each
## walking straight on the best of sixteen ways.
func _struck_at_most(ring: Dictionary) -> int:
	var speed: float = wizard.mover.speed * STEP
	var reach: float = wizard.hurtbox.outer_radius() + SHOT
	var worst: int = 0
	for start in 32:
		var at: Vector2 = ring["from"] + Vector2.from_angle(TAU * start / 16.0) * (60.0 if start < 16 else 70.0)
		var best: int = 1000
		for turn in 16:
			var way: Vector2 = Vector2.from_angle(TAU * turn / 16.0) * speed
			var struck: Dictionary[int, bool] = {}
			for time in (ring["ticks"] as Array).size():
				var now: Dictionary = ring["ticks"][time]
				for slot: int in now:
					if (now[slot] as Vector2).distance_to(at + way * time + wizard.body_offset) < reach:
						struck[slot] = true
			best = mini(best, struck.size())
		worst = maxi(worst, best)
	return worst


## Each pattern of shots, played again and again from one spot, leaves a wizard who only walks a way through, from
## wherever they start.
func test_every_pattern_leaves_a_way_through() -> void:
	var data: EnemyBase = root.get_node("Registry").call("get_resource", &"bosses", &"snuffer") as EnemyBase
	for at in 2:
		var profile: AIProfile = data.profile if at == 0 else data.phases[0].profile
		var staffs: Array[StaffCards] = data.staffs if at == 0 else data.phases[0].staffs
		for plan: AttackPlan in profile.attack_plans:
			# (Nobody in it: a wizard there would have the rings leave from where they stand.)
			var fx := AIFixture.new(root, 0)
			var way := WayThrough.new(fx.spells, fx.projectiles)
			var compiled: Array[CompiledStaff] = []
			var waits := PackedFloat32Array()
			var words := PackedStringArray()
			for number: int in plan.staffs:
				var entry: StaffCards = staffs[number]
				compiled.append(StaffKit.foes_staff(fx.spells, entry.cards, entry.staff, data.stats.spell_scale))
				waits.append(entry.staff.cooldown if entry.staff.pours else entry.staff.wind_up + entry.staff.cooldown)
				words.append(entry.staff.display_name)
			way.room = FLOOR
			if plan.plants != null:
				way.goes = _round_the_dial.bind(plan.plants.rounds)
			way.play(compiled, waits, maxf(plan.seconds, plan.stays) + 3.0, plan.gap)
			check(way.struck, "%s strikes somewhere" % " and ".join(words))
			check(way.lost().is_empty(), "%s: no way out from %s" % [" and ".join(words), way.lost()])
			fx.free_all()


## Where staff number `number` of a round of the lights casts for the time `cast`: from an hour of the dial (its size as
## the room has it) across it, or at whom it is for, here one who stands at `AIMED`.
func _round_the_dial(number: int, cast: int, rounds: LightRound) -> Transform2D:
	var way: Vector2 = Vector2.UP.rotated(TAU * float(rounds.light_of(number, cast)) / HOURS)
	var from: Vector2 = way * Vector2(230.0, 150.0)
	return Transform2D(((AIMED if rounds.at_target.has(number) else -from) - from).angle(), from)


## Whether the wick of `candle` is among `glowing`.
static func _glowed(glowing: Array[Vector2], candle: Actor) -> bool:
	return glowing.any(func(at: Vector2) -> bool: return absf(at.x - candle.place().x) < 1.0 and at.y < candle.place().y - 20.0)


static func _nearest(candles: Array[Actor], from: Vector2) -> float:
	var best: float = INF
	for candle in candles:
		best = minf(best, candle.place().distance_to(from))
	return best


func test_struck_down_in_that_dark_the_hours_light_all_the_same() -> void:
	_begin()
	boss.health.health = boss.health.max_health * 0.45
	_until(func() -> bool: return boss.phases.current == 0, 2.0)
	_until(func() -> bool: return _lit() == 0, 5.0)
	_until(func() -> bool: return false, 1.0)
	boss.combat.hit(wizard.id, boss, 100000.0)
	check(_until(func() -> bool:
		wizard.set_place(Vector2(416.0, 420.0))
		return _lit() == HOURS, 5.0) >= 0.0, "all twelve")
