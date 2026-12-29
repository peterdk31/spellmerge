extends "res://tests/support/thread_guard_games.gd"
## R1 in the scenes the guard's two games never play (perf plan T4-11e,
## docs/milestones/perf-t4-11.md; tests/core/test_tick_thread_refused.gd is the guard): one scripted
## run of the real game in which a wizard casts every carrier in turn (a totem's, which Entities
## steps; a black hole; a slam's and a swing's local stops; a leap, a swap, a wall, a portal ...), a
## boss is stood and driven into its next phase (its staffs replaced, its face restyled, its adds
## called and stood in a step), bodies are possessed (a puppet for the second), the possessions
## end and the possessed die. It is played on one thread, then waited with the engine's checks on
## (`Tick.waited_checked`):
##
## - nothing is refused on the tick's thread and nothing else is logged (each named, a refused call
##   with its backtrace);
## - the checked run's state hash equals the one-thread run's at every tick;
## - the scenes were played (a run that skips one proves nothing of it).
##
## The script is the test's own (`ReplayRun.at_tick`): commands as the HUD sends them, and bodies
## stood, hurt and possessed between ticks, the same in both runs. **A new kind of thing a step
## does to a body or its nodes gets its scene here.** The checked run's looks are made fresh
## (`fresh_looks`): the spawns, the boss's adds and the possessions' bodies enter play in a step, and
## a look set up there would hang the run on its texture's pixels (perf plan T4-11i; the watchdog
## fails it).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const BROOM: EnemyBase = preload("res://content/bosses/old_broom/old_broom.tres")
## Foes stood before each possession, so it finds bodies whatever the run's map left near the wizard
## (2026-12-15: the boss's hall's doorways re-rolled the maps, and the first room's foes were gone).
const MITE: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")

## The staff the script builds: the bolt's, which the scripted player holds in bursts.
const STAFF: int = 1
## The staffs of the last two builds (a field and a wall hold their staff's build for seconds
## after): the wall goes onto the dash's staff, which the scripted player taps now and then.
const LAST_STAFFS: Array[int] = [1, 0]
## Ticks a build is played before the next.
const BUILD_TICKS: int = 50
const FIRST_BUILD_AT: int = 20
## What the wizard casts, in turn: every carrier, and a bolt that possesses what it hits.
const BUILDS: Array[Array] = [
	[&"totem", &"bolt"], [&"black_hole"], [&"possess", &"bolt"], [&"hammer"], [&"katana"], [&"teleport"],
	[&"leap"], [&"swap"], [&"portal"], [&"pool"], [&"rune"], [&"beam"], [&"spray"], [&"pulse"],
	[&"atom"], [&"dash"], [&"field"], [&"wall"], [&"burrow"],
]
## Ticks played after the last build (the taps of its staff come every two seconds).
const TAIL_TICKS: int = 260
const BOSS_AT: int = 40
const PHASE_AT: int = 300
## After the builds: a wizard away possessing changes no build.
const POSSESS_AT: Array[int] = [930, 1010]
## How many ticks before each possession its two foes are stood.
const FOES_BEFORE: int = 6
const WEAKEN_AT: int = 960
## After every other scene: the boss dies (its presence hidden in a step, `boss_hidden`, which the
## HUD's and Feel's intro waits hear at the close).
const BOSS_DIES_AT: int = 1060
## A body of the test's own calls adds that wake crates, circle it and lend it an element (graveyard
## GY11); the first to wake then falls and leaves its crate. After the last weakening.
const WAKER_AT: int = 1036
const WOKEN_FALLS_AT: int = 1104
const WAKER: EnemyBase = preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const CRATE: PropBase = preload("res://content/props/crate/crate.tres")
## Another is held by one add, dazed as that falls, and then clears the air: its totem and an add go.
const HELD_AT: int = 1030
const HOLDER_FALLS_AT: int = 1096
## A whole comes in two in a step, its half is hurt in its place, and the whole's death takes the half along
## (`EnemyAdds.halves`; found 2026-12-28: the Shears' halves were no partners on the tick's thread).
const HALVES_AT: int = 1042
const WHOLE_FALLS_AT: int = 1090
const WAKES: StringName = &"test_thread_wakes"
const BOTS: int = 2

## What the run in play saw of its scenes.
var _seen: Dictionary[String, int] = {}
var _boss: Actor = null
var _held_body: Actor = null
var _whole: Actor = null
## Whether the script emptied the boss's health (BOSS_DIES_AT).
var _boss_emptied: bool = false
## Ticks of the run in play that the game held (a hit-stop's game-wide hold, `Sim.hold`: a wizard
## downed, a boss's death): a held tick has no steps, so nothing is handed to the tick's thread.
var _held_ticks: int = 0


func before_each() -> void:
	super.before_each()
	replays.ticks = FIRST_BUILD_AT + BUILD_TICKS * BUILDS.size() + TAIL_TICKS


func test_the_scenes_checked_refuse_nothing_and_compute_the_same() -> void:
	if not has_threads():
		return
	replays.at_tick = _script
	var plain := Desync.new()
	_begin()
	await replays.record(&"play_requested", BOTS, 1, plain)
	var seen_plain: Dictionary[String, int] = _seen.duplicate()
	check(replays.problems.is_empty(), "the scenes played on one thread: %s" % ", ".join(replays.problems))
	var errors := ThreadErrors.new()
	replays.waited = true
	replays.waited_checked = true
	var checked := Desync.new()
	_begin()
	check(fresh_looks() > 0, "the one-thread run made texture pages, now forgotten")
	OS.add_logger(errors)
	watch_waits()
	await replays.record(&"play_requested", BOTS, 1, checked)
	_unwatch_held()
	waits_done()
	OS.remove_logger(errors)
	check(pages_made() > 0, "the checked run made its looks' pages afresh (%d)" % pages_made())
	replays.at_tick = Callable()
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed + _held_ticks >= replays.ticks and thread.checked and not thread.is_lost(), "the checked run's steps ran on the tick's thread, the engine's checks on (%d handed, %d held, %d ticks)" % [thread.handed if thread != null else -1, _held_ticks, replays.ticks])
	var names: Array = errors.refused.keys()
	names.sort()
	for name: String in names:
		check(false, "`%s` was refused on the tick's thread (%d times): keep the call out of the tick's steps (test_tick_thread_refused.gd, \"Reading a failure\")\n%s" % [name, errors.refused[name], errors.traces.get(name, "")])
	var others: Array = errors.others.keys()
	others.sort()
	for name: String in others:
		check(false, "an error in the checked run (%d times): %s" % [errors.others[name], name])
	check_equal(errors.total(), 0, "nothing is logged with the engine's checks on")
	check_equal(Desync.first_parting(plain, checked), -1, "the checked run's state hash equals the one-thread run's at every tick (the first tick that parts)")
	check_equal(_seen, seen_plain, "both runs saw the same scenes")
	print("TICK THREAD SCENES: %s" % _seen)
	check_equal(int(_seen.get("builds", 0)), BUILDS.size(), "every build was taken onto the staff")
	for scene: String in ["totems", "boss phases", "adds", "possessions", "puppets", "possessed deaths", "local stops", "boss deaths", "woken props", "props left", "held", "phase dazes", "air cleared", "halves", "halved deaths"]:
		check(int(_seen.get(scene, 0)) > 0, "the run played the scene: %s (%s)" % [scene, _seen])


## The same scenes recorded in the Tick's threaded mode (perf plan T4-11j: the steps on the tick's
## own thread while the frame is drawn, the engine's checks on, the views detached): the one-thread
## run's state hash at every tick, the same scenes (the boss's death among them: its presence hidden
## in a step, which the HUD's and Feel's intro waits hear at the close), nothing logged, and no door
## of the simulation called beside open steps.
func test_the_scenes_threaded_compute_the_same() -> void:
	if not has_threads():
		return
	replays.at_tick = _script
	var plain := Desync.new()
	_begin()
	await replays.record(&"play_requested", BOTS, 1, plain)
	var seen_plain: Dictionary[String, int] = _seen.duplicate()
	var errors := ThreadErrors.new()
	var doors_before: int = SimDoors.found
	replays.threaded = true
	var threaded := Desync.new()
	_begin()
	OS.add_logger(errors)
	watch_waits()
	var frames_before: int = Engine.get_process_frames()
	await replays.record(&"play_requested", BOTS, 1, threaded)
	_unwatch_held()
	var frames: int = Engine.get_process_frames() - frames_before
	waits_done()
	OS.remove_logger(errors)
	replays.at_tick = Callable()
	var tick := game_tick()
	check(tick.threaded and tick.thread != null and tick.thread.handed + _held_ticks >= replays.ticks, "the threaded run's steps ran on the tick's thread (%d handed, %d held, %d ticks)" % [tick.thread.handed if tick.thread != null else -1, _held_ticks, replays.ticks])
	# Of the frames drawn, not of the ticks: a machine slower than the game's time draws one frame for
	# up to `max_physics_steps_per_frame` ticks (3: 373 frames for its 1120 ticks), all beside open steps.
	# A frame draws at most that many ticks, so at least ticks / 3 frames were drawn: half of those is
	# a floor that holds on any machine, and the check never passes on frames not drawn.
	var floor_beside: int = replays.ticks / (2 * Engine.max_physics_steps_per_frame)
	check(tick.frames_beside >= maxi(frames / 2, floor_beside), "its drawn frames ran beside open steps (%d of %d drawn, %d ticks)" % [tick.frames_beside, frames, replays.ticks])
	check_equal(errors.total(), 0, "nothing is logged threaded: %s %s" % [errors.refused.keys(), errors.others.keys()])
	check_equal(SimDoors.found - doors_before, 0, "no door of the simulation was called beside open steps (SimDoors.found)")
	check_equal(Desync.first_parting(plain, threaded), -1, "the threaded run's state hash equals the one-thread run's at every tick (the first tick that parts)")
	check_equal(_seen, seen_plain, "both runs saw the same scenes")
	check(int(_seen.get("boss deaths", 0)) > 0, "the boss died in the threaded run (%s)" % _seen)
	check(replays.problems.is_empty(), "the threaded run played: %s" % ", ".join(replays.problems))


func _begin() -> void:
	_seen = {}
	_boss = null
	_held_body = null
	_whole = null
	_boss_emptied = false
	_held_ticks = 0


## From now, each tick that the game's Tick closes held is counted (`_held_ticks`); once a Tick.
func _watch_held() -> void:
	var tick: TickScript = game_tick()
	if not tick.ticked.is_connected(_on_ticked):
		tick.ticked.connect(_on_ticked)


## The count of held ticks ends (`_watch_held`).
func _unwatch_held() -> void:
	var tick: TickScript = game_tick()
	if tick.ticked.is_connected(_on_ticked):
		tick.ticked.disconnect(_on_ticked)


func _on_ticked() -> void:
	var tick: TickScript = game_tick()
	# The Tick's own word for the tick in hand (set at its open, read at its close): it says it to no
	# one else, and a test may read it (a rename that left this null would fail the count, not pass it).
	var held: Variant = tick.get(&"_held")
	check(held is bool, "the Tick still says whether the tick in hand is held (`_held`, core/sim/tick.gd)")
	if held is bool and held:
		_held_ticks += 1


func _note(scene: String, by: int = 1) -> void:
	_seen[scene] = int(_seen.get(scene, 0)) + by


## The run's script, after tick `i` (the main thread, between ticks).
func _script(i: int, events: EventBus) -> void:
	# On the run's own Tick (`record` makes the game fresh first): tick 0 holds nothing yet.
	_watch_held()
	var flow: Node = root.get_node("Flow")
	var wizard: Actor = flow.call("get_wizard", BOTS) as Actor
	if wizard == null:
		return
	if i == 0:
		# It plays every scene: nothing downs it.
		wizard.health.protect(1.0e9)
	if i == 5:
		# Every card in its bag (the hub's cheat code gives the same; a room's run takes none).
		wizard.inventory.give_cards(Inventory.dev_cards(root.get_node("Registry")))
	var build: int = (i - FIRST_BUILD_AT) / BUILD_TICKS
	if i >= FIRST_BUILD_AT and (i - FIRST_BUILD_AT) % BUILD_TICKS == 0 and build < BUILDS.size():
		# A build is the wizard's own: a body its possessing bolt took (what the bolt hits goes by where
		# the start room's layout leaves things: the short bridges, 2026-12-08) is let go first.
		for node: Node in root.find_children("*", "Node2D", true, false):
			var body := node as Actor
			if body != null and body.possessed_by != null:
				body.possessed_by.end()
		var cards: Array[StringName] = []
		cards.assign(BUILDS[build])
		events.emit_signal("staff_cards_requested", BOTS, _staff_of(build), cards, wizard.key(), PackedInt32Array())
	if i == BOSS_AT:
		_boss = flow.call("_stand_enemy", flow.get("world"), BROOM, wizard.place() + Vector2(110.0, 0.0)) as Actor
	if i == PHASE_AT and _alive(_boss):
		_boss.health.health = _boss.health.max_health * 0.5
	if i == BOSS_DIES_AT and _alive(_boss):
		_boss_emptied = true
		_boss.health.empty()
	if i == BOSS_DIES_AT + 30 and _boss_emptied and not _alive(_boss):
		_note("boss deaths")
	if POSSESS_AT.has(i + FOES_BEFORE):
		for k in 2:
			flow.call("_stand_enemy", flow.get("world"), MITE, wizard.place() + Vector2(-90.0, -40.0 + 80.0 * float(k)))
	if POSSESS_AT.has(i):
		for enemy: Actor in _foes(2, true):
			events.emit_signal("possess_requested", wizard.id, enemy.id, 2.0, 0)
			_note("possessions", 1 if enemy.possessed_by != null else 0)
			_note("puppets", 1 if enemy.possessed_by != null and enemy.possessed_by.puppet != null else 0)
	if i == WEAKEN_AT or i == POSSESS_AT[1] + 20:
		for enemy: Actor in _foes(99):
			enemy.health.health = minf(enemy.health.health, 1.0)
			_note("possessed deaths", 1 if enemy.possessed_by != null else 0)
	if i == HELD_AT:
		_held_body = _stand_held(flow, wizard.place())
	if i == HOLDER_FALLS_AT:
		for enemy: Actor in _foes(99):
			if enemy.called_as != null and enemy.called_as.holds:
				root.get_node("Combat").call("apply_status", -1, enemy, &"burn", 3.0, 1.0e6)
	if _alive(_held_body) and i > HELD_AT:
		_note("held", 1 if _held_body.phases.held else 0)
		_note("phase dazes", 1 if _held_body.phases.daze_left > 0.0 else 0)
		_note("air cleared", 1 if _held_body.phases.current == 1 else 0)
	if i == HALVES_AT:
		_whole = _stand_whole(flow, wizard.place())
	if _alive(_whole) and i > HALVES_AT:
		var half := _whole.partners[0] as Actor if not _whole.partners.is_empty() else null
		_note("halves", 1 if half != null and half.half_of == _whole and half.partners.has(_whole) else 0)
		if i == WHOLE_FALLS_AT:
			# A burn, so it dies within a step.
			root.get_node("Combat").call("apply_status", -1, _whole, &"burn", 3.0, 1.0e6)
	if i == WHOLE_FALLS_AT + 60:
		_note("halved deaths", 1 if not _alive(_whole) and _foes(99).all(func(enemy: Actor) -> bool: return enemy.half_of == null) else 0)
	if i == WAKER_AT:
		_stand_waker(flow, wizard.place())
	if i == WOKEN_FALLS_AT:
		for enemy: Actor in _foes(99):
			if enemy.woke_from != null:
				_note("woken props")
				# A burn, so it dies within a step.
				root.get_node("Combat").call("apply_status", -1, enemy, &"burn", 3.0, 1.0e6)
				break
	if i == WOKEN_FALLS_AT + 60:
		_note("props left", (flow.get("contents") as RoomContents).with_role(WAKES).size())
	if i >= FIRST_BUILD_AT + 2 and (i - FIRST_BUILD_AT) % BUILD_TICKS == 2 and build < BUILDS.size():
		var taken: bool = wizard.caster.cards_of(_staff_of(build)).slice(0, BUILDS[build].size()) == BUILDS[build]
		_note("builds", 1 if taken else 0)
		if not taken:
			print("TICK THREAD SCENES: build %s not taken (the staff holds %s)" % [BUILDS[build], wizard.caster.cards_of(_staff_of(build))])
	# What is in play now.
	var entities: EntitiesScript = root.get_node("Entities") as EntitiesScript
	_note("totems", entities.count(Totem.KIND))
	if _alive(_boss):
		_note("boss phases", 1 if _boss.phases != null and _boss.phases.current >= 0 else 0)
	for enemy: Actor in _foes(99):
		_note("adds", 1 if enemy.is_add else 0)
	_note("local stops", (root.get_node("Actors") as Node).get("held_count") as int)


## The caller of `WAKER_AT` stands by `at` with two crates, its phase due in its next step.
func _stand_waker(flow: Node, at: Vector2) -> void:
	var adds := EnemyAdds.new()
	adds.enemy = &"shooting_dummy"
	adds.count = 2
	adds.gap = 0.1
	adds.at = EnemyAdds.At.PROPS
	adds.prop_roles = [WAKES] as Array[StringName]
	adds.leaves_prop = true
	adds.leaves_state = &"broken"
	adds.lends = &"frost"
	adds.circle_radius = 40.0
	adds.circle_speed = 40.0
	# Not by what fights beside it: the script burns it down.
	adds.health = 10000.0
	var phase := EnemyPhase.new()
	phase.after_seconds = 0.01
	phase.transition = 0.0
	phase.adds = [adds] as Array[EnemyAdds]
	var data: EnemyBase = WAKER.duplicate() as EnemyBase
	data.max_health = 10000.0
	data.phases = [phase] as Array[EnemyPhase]
	var prop: PropBase = CRATE.duplicate() as PropBase
	prop.role = WAKES
	prop.max_health = 10000.0
	var world := flow.get("world") as Node2D
	for k in 2:
		(flow.get("contents") as RoomContents).stand_prop(world, prop, at + Vector2(30.0 + 30.0 * float(k), 30.0))
	flow.call("_stand_enemy", world, data, at + Vector2(40.0, 0.0))


## The body of `HALVES_AT`, which comes in two in its next step.
func _stand_whole(flow: Node, at: Vector2) -> Actor:
	var half := EnemyAdds.new()
	half.enemy = &"shooting_dummy"
	half.count = 1
	half.halves = 60.0
	var phase := EnemyPhase.new()
	phase.after_seconds = 0.01
	phase.transition = 0.0
	phase.adds = [half] as Array[EnemyAdds]
	var data: EnemyBase = WAKER.duplicate() as EnemyBase
	data.max_health = 10000.0
	data.phases = [phase] as Array[EnemyPhase]
	return flow.call("_stand_enemy", flow.get("world"), data, at + Vector2(0.0, 40.0)) as Actor


## The body of `HELD_AT`, which casts totems.
func _stand_held(flow: Node, at: Vector2) -> Actor:
	var holder := EnemyAdds.new()
	holder.enemy = &"shooting_dummy"
	holder.count = 1
	holder.holds = true
	holder.dazes = true
	holder.health = 10000.0
	var other := EnemyAdds.new()
	other.enemy = &"shooting_dummy"
	other.count = 1
	other.health = 10000.0
	var first := EnemyPhase.new()
	first.after_seconds = 0.01
	first.transition = 0.0
	first.adds = [holder, other] as Array[EnemyAdds]
	first.daze_seconds = 0.2
	first.daze_takes = 1.5
	var second := EnemyPhase.new()
	second.after_seconds = 0.02
	second.transition = 0.0
	second.clears_air = true
	var staff: StaffBase = WAKER.staffs[0].staff.duplicate() as StaffBase
	staff.slots = 2
	var data: EnemyBase = WAKER.duplicate() as EnemyBase
	data.max_health = 10000.0
	data.staffs = [StaffCards.make(staff, [&"totem", &"bolt"] as Array[StringName])] as Array[StaffCards]
	data.phases = [first, second] as Array[EnemyPhase]
	return flow.call("_stand_enemy", flow.get("world"), data, at + Vector2(-40.0, 20.0)) as Actor


## The staff build `build` goes onto.
func _staff_of(build: int) -> int:
	var last: int = build - (BUILDS.size() - LAST_STAFFS.size())
	return LAST_STAFFS[last] if last >= 0 else STAFF


func _alive(body: Variant) -> bool:
	if not is_instance_valid(body):
		return false
	var actor := body as Actor
	return actor != null and not actor.is_dying() and TreeLater.in_play(actor)


## The first `most` enemies in play that are no boss, by actor id; with `possessable`, only those a
## possession can take now (`Possession.can_start`: an add the boss has just called is still spawning
## in, and its id may be lower than a standing foe's, ids being reused).
func _foes(most: int, possessable: bool = false) -> Array[Actor]:
	var found: Array[Actor] = []
	var by_id: Dictionary[int, Actor] = {}
	for node: Node in root.get_node("Flow").get("_enemies") as Array[Node]:
		if not is_instance_valid(node):
			continue
		var enemy := node as Actor
		if _alive(enemy) and enemy != _boss and enemy.id >= 0 and (not possessable or Possession.can_start(enemy)):
			by_id[enemy.id] = enemy
	var ids: Array = by_id.keys()
	ids.sort()
	for id: int in ids.slice(0, most):
		found.append(by_id[id])
	return found
