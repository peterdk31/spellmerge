extends "res://tests/support/suite.gd"
## A boss's entrance as the game's (`BossEntrance`, `BossEntrances`), on the real autoloads: a test boss
## made here, the boss of a pinned one-room biome. It lies asleep, out of reach and unannounced, until a
## player's body is near; it then comes to the end whoever leaves, is announced as it stands and its
## intro opens; a hit never reaches it before; the room is not cleared meanwhile; a snapshot asleep and
## one on the way are restored as they were; a recording plays back the same; Feel plays each stage's
## cue once.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const BOSS_ID: StringName = &"test_entrance_boss"
const LAIR: StringName = &"test_entrance_lair"
const NEAR: float = 80.0
const SECONDS: float = 1.0
const TICKS: int = 60

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var frames: Node
var registry: Node
## The ids told by `boss_shown`, and how many intros opened.
var shown: Array[int] = []
var opened: Array[int] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	shown.clear()
	opened.clear()
	events.boss_shown.connect(_on_shown)
	events.boss_intro_opened.connect(_on_opened)
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		registry.call("add", &"bosses", _make_boss())
	SessionRules.machine().boss_intros = 1


func after_each() -> void:
	events.boss_shown.disconnect(_on_shown)
	events.boss_intro_opened.disconnect(_on_opened)
	frames.call("stop_recording")
	frames.call("stop_playing")
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


func _on_shown(actor: int, _name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	shown.append(actor)


func _on_opened(actor: int, _name: String, _lore: String, _intro: BossIntro, _page: int, _fresh: bool) -> void:
	opened.append(actor)


static func _stage(id: StringName, from: float, to: float) -> EntranceStage:
	var stage := EntranceStage.new()
	stage.id = id
	stage.from = from
	stage.to = to
	return stage


static func _entrance() -> BossEntrance:
	var entrance := BossEntrance.new()
	entrance.near = NEAR
	entrance.seconds = SECONDS
	entrance.stages = [_stage(&"up", 0.0, 0.5), _stage(&"whole", 0.4, 1.0)] as Array[EntranceStage]
	return entrance


func _make_boss() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = BOSS_ID
	data.display_name = "The Test Sleeper"
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.max_health = 1000.0
	data.contact_damage = 10
	data.staffs = [] as Array[StaffCards]
	data.phases = [] as Array[EnemyPhase]
	data.entrance = _entrance()
	var intro := BossIntro.new()
	intro.portrait = ImageTexture.create_from_image(Image.create(BossIntro.FRAME * BossIntro.FRAMES, BossIntro.FRAME, false, Image.FORMAT_RGBA8))
	intro.accent = &"spark"
	data.boss_intro = intro
	return data


## A run of the boss's room alone, its wizards out of its reach.
func _play(players: int = 1) -> Actor:
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	for seat in players:
		input.add_virtual_device(seat)
	events.emit_signal("play_requested", 0)
	var boss: Actor = _boss()
	if boss != null:
		for seat in players:
			_stand(seat, NEAR + 40.0 + 20.0 * float(seat))
	return boss


func _boss() -> Actor:
	for enemy: Node in flow.get(&"_enemies"):
		var actor := enemy as Actor
		if is_instance_valid(actor) and actor.data != null and actor.data.id == BOSS_ID:
			return actor
	return null


## Seat `seat`'s wizard `away` px from the boss, toward the room's middle.
func _stand(seat: int, away: float) -> void:
	var wizard := flow.get_wizard(seat) as Actor
	var boss: Actor = _boss()
	var middle: Vector2 = (root.get_node("Projectiles").call("bounds") as Rect2).get_center()
	var way: Vector2 = (middle - boss.place()).normalized() if middle.distance_to(boss.place()) > 8.0 else Vector2.RIGHT
	wizard.set_place(boss.place() + way * away)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func test_it_lies_asleep_until_someone_is_near() -> void:
	var boss: Actor = _play()
	check(boss != null, "it is in the room")
	if boss == null:
		return
	await _ticks(TICKS * 2)
	check(boss.is_spawning() and is_zero_approx(boss.spawn_share()), "asleep however long nobody comes")
	check(boss.is_down() and not boss.hurtbox.registered, "nothing hurts or targets it")
	check(shown.is_empty() and opened.is_empty(), "no bar, no music, no intro")
	check(flow.life.has(boss.room, RoomLife.SEALED) and not flow.life.has(boss.room, RoomLife.CLEARED), "its doors shut as any boss's, the fight still to come")
	_stand(0, NEAR + 3.0)
	await _ticks(5)
	check(boss.spawn_waits, "a step outside its reach leaves it asleep")
	_stand(0, NEAR - 6.0)
	await _ticks(3)
	check(not boss.spawn_waits and boss.spawn_share() > 0.0, "a step inside wakes it")


func test_it_comes_to_the_end_whoever_leaves_and_then_its_fight_starts() -> void:
	var boss: Actor = _play(2)
	var health: float = (flow.get_wizard(1) as Actor).health.health
	_stand(1, 0.0)
	await _ticks(4)
	check(not boss.spawn_waits, "any player wakes it")
	await _ticks(20)
	check_equal((flow.get_wizard(1) as Actor).health.health, health, "one on top of it is not hurt while it comes")
	check((flow.get_wizard(1) as Actor).place().distance_to(boss.place()) < 1.0, "nor pushed")
	_stand(1, NEAR + 60.0)
	await _ticks(20)
	check(boss.is_spawning() and boss.spawn_share() > 0.5 and shown.is_empty(), "alone again it still comes, not yet announced")
	await _ticks(TICKS - 44 + 4)
	check(not boss.is_spawning(), "it stands after its seconds")
	check_equal(shown, [boss.id] as Array[int], "announced once, as it stands")
	check_equal(opened, [boss.id] as Array[int], "its intro opens then")
	check(tick.sim.stopped_for(BossIntroHold.STOP), "and the game stops for it")
	events.emit_signal("boss_intro_next_requested", 0, 0)
	await commands_applied()
	await _ticks(3)
	check(not tick.sim.is_stopped() and boss.hurtbox.registered, "the fight is on: it can be hurt")
	check(flow.entrances.bodies.is_empty(), "nothing is waited for any more")


## Feel's own shake and lights, wired: with the setting off nothing shakes.
func test_the_ground_shakes_by_the_games_own_shake() -> void:
	var data := registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	data.entrance.stages[0].shake = 0.8
	var feel: Node = root.get_node("Feel")
	check((feel.get(&"_entrance_look") as EntranceLook).hush == Callable(feel.get(&"_spectacle") as Object, &"hush"), "the room's lights are the spectacle's to dim")
	var was: bool = feel.get(&"shake_enabled")
	for on: bool in [true, false]:
		feel.set(&"shake_enabled", on)
		var boss: Actor = _play()
		_stand(0, 40.0)
		var most: float = 0.0
		for i in 30:
			await process_frame
			boss.spawn_waits = false
			most = maxf(most, float(feel.call("trauma")))
		check((most > 0.3) == on, "shaken by the setting (%s: %.2f)" % [on, most])
		flow.stop_run()
	feel.set(&"shake_enabled", was)
	data.entrance.stages[0].shake = 0.0


func test_a_downed_player_wakes_nothing() -> void:
	var boss: Actor = _play()
	(flow.get_wizard(0) as Actor).set_down(true)
	_stand(0, 10.0)
	await _ticks(5)
	check(boss.spawn_waits, "asleep")


func test_a_boss_with_no_entrance_stands_at_once() -> void:
	var data := registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	var entrance: BossEntrance = data.entrance
	data.entrance = null
	var boss: Actor = _play()
	check(boss != null and not boss.is_spawning() and shown.size() == 1 and opened.size() == 1, "as every boss before")
	data.entrance = entrance


func test_snapshots_asleep_and_on_the_way_are_restored() -> void:
	var boss: Actor = _play()
	await _ticks(3)
	var asleep: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(asleep.problems, PackedStringArray(), "taken without problems")
	_stand(0, 40.0)
	await _ticks(30)
	var share: float = boss.spawn_share()
	check(share > 0.3 and share < 0.7, "halfway")
	var halfway: Snapshot = Snapshot.take(tick.state_areas(), root)
	await _ticks(45)
	check(shown.size() == 1 and opened.size() == 1, "it stood")
	check_equal(halfway.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
	boss = _boss()
	check_equal(boss.spawn_share(), share, "as far in as it was")
	check(not flow.boss_intro.opened, "its intro not open")
	await _ticks(45)
	check(not boss.is_spawning() and shown.size() == 2 and opened.size() == 2, "it stands and is announced again")
	check_equal(asleep.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
	boss = _boss()
	await _ticks(TICKS)
	check(boss.is_spawning() and boss.spawn_waits, "asleep again, its player far")
	_stand(0, 40.0)
	await _ticks(TICKS + 5)
	check(not boss.is_spawning() and opened.size() == 3, "and woken as before")


func test_a_recording_plays_back_the_same() -> void:
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	input.add_virtual_device(0)
	await physics_frame
	var data := registry.call("get_resource", &"bosses", BOSS_ID) as EnemyBase
	# Woken from anywhere in the room: nothing but its recorded ticks moves the wizard.
	data.entrance.near = 2000.0
	var recorded := Desync.new()
	frames.call("record", &"play_requested", 0)
	for i in TICKS + 10:
		await physics_frame
		recorded.capture(tick.state_areas())
	var replay: Replay = frames.call("stop_recording") as Replay
	check_equal(opened.size(), 1, "it came in and its intro opened")
	flow.stop_run()
	var played := Desync.new()
	frames.call("play", replay)
	for i in replay.tick_count():
		await physics_frame
		played.capture(tick.state_areas())
	check_equal(opened.size(), 2, "again in the replay")
	check(Desync.first_parting(recorded, played) < 0, "tick for tick: %s" % Desync.compare(recorded, played))
	data.entrance.near = NEAR


func test_its_data_is_checked() -> void:
	check_equal(_entrance().problems("it"), PackedStringArray(), "a sound one")
	var wrong: BossEntrance = _entrance()
	wrong.near = 0.0
	wrong.seconds = 30.0
	wrong.accent = &"nothing"
	wrong.wisps_in = &"never"
	wrong.lent_in = &"never"
	wrong.lent_from = 0.0
	wrong.stages.append(_stage(&"up", 2.0, 1.0))
	wrong.stages.append(null)
	check_equal(wrong.problems("it").size(), 9, "each fault told: %s" % ", ".join(wrong.problems("it")))
	var cued: BossEntrance = _entrance()
	cued.stages[0].cue = &"no_such_cue"
	check_equal(cued.problems("it", func(_id: StringName) -> bool: return false).size(), 1, "an unknown cue")
	var foe := EnemyBase.new()
	foe.entrance = _entrance()
	check(", ".join(foe.problems()).contains("is no boss"), "a boss's only")
