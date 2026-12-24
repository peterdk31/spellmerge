extends "res://tests/support/suite.gd"
## Tests for the measures that compare the kinds of run (tests/bots/run_measures.gd and its table,
## run_measures_report.gd) on a short made-up run: two levels, each a start, a fight and a boss, two
## seats, told through an event bus of its own.

const MeasuresScript := preload("res://tests/bots/run_measures.gd")
const ReportScript := preload("res://tests/bots/run_measures_report.gd")
const TallyScript := preload("res://gameplay/run/run_tally.gd")
## The made-up run's rooms: level 0's start, fight and boss, then level 1's.
const KINDS: Array[StringName] = [&"start", &"fight", &"boss", &"rest", &"fight", &"boss"]
const LEVELS: Array[int] = [0, 0, 0, 1, 1, 1]
## An actor no seat plays.
const FOE: int = 9

var _events: EventBus
var _measures: MeasuresScript


func before_each() -> void:
	_events = own(EventBus.new()) as EventBus
	_measures = MeasuresScript.new()
	_measures.hear(_events, func(actor: int) -> int: return actor if actor < 4 else -1)
	_measures.look = func() -> Dictionary: return {"coins": 40.0}


static func _map() -> BiomeMap:
	var map := BiomeMap.new()
	map.biome_ids = [&"first", &"second"]
	for room in KINDS.size():
		map.add_room(&"arena", Vector2.ZERO, 0, KINDS[room])
		map.room_scales.append(1.0)
		if KINDS[room] == &"fight" or KINDS[room] == &"boss":
			map.room_enemies.append(&"foe")
		map.room_enemy_ends.append(map.room_enemies.size())
	map.room_biomes = PackedByteArray(LEVELS)
	map.depths = PackedInt32Array(range(KINDS.size()))
	return map


func _begin() -> void:
	# As the game says them: Run answers with the map before the last listener has heard `run_begun`.
	_events.run_biome_chosen.emit(_map())
	_events.run_begun.emit(&"made_up", 2)


func _steps(ticks: int, rooms: Array[int]) -> void:
	for tick in ticks:
		_measures.step(PackedInt32Array(rooms))


func _tally(outcome: int) -> TallyScript:
	var tally := TallyScript.new()
	tally.begin(7, &"made_up", &"first", 0)
	if outcome != TallyScript.OUTCOME_NONE:
		tally.finish(outcome == TallyScript.OUTCOME_VICTORY, 1)
	return tally


## Plays the made-up run: 60 s in the start room, a fight of 60 s with one seat in it for its first
## half, 60 s to the boss, who downs P2 and then both; lost.
func _play() -> void:
	_begin()
	_steps(3600, [0, 0])
	_events.room_fight_begun.emit(1, PackedInt32Array([0]))
	_steps(1800, [1, 0])
	_steps(1800, [1, 1])
	_events.room_cleared.emit(&"arena", 1)
	_events.item_picked_up.emit(FOE, ItemKinds.CARD, &"ember", Vector2.ZERO)
	_events.item_picked_up.emit(0, ItemKinds.COIN, &"coin", Vector2.ZERO)
	_events.item_picked_up.emit(0, ItemKinds.RELIC, &"ward", Vector2.ZERO)
	_steps(600, [1, 1])
	_events.reward_taken.emit(1, 0, 0, {"kind": ItemKinds.STAFF})
	_events.item_picked_up.emit(0, ItemKinds.CARD, &"ember", Vector2.ZERO)
	_events.card_merged.emit(0, &"ember", 2, 10, Vector2.ZERO)
	# P2 goes down on the bridge (past the last room's number) after room 1.
	_steps(3000, [2, KINDS.size()])
	_events.player_downed.emit(1)
	_events.room_fight_begun.emit(2, PackedInt32Array([0, 1]))
	_steps(3600, [2, 2])
	_events.player_downed.emit(0)
	_events.run_ended.emit(false)
	_steps(600, [2, 2])
	_events.item_picked_up.emit(0, ItemKinds.CARD, &"late", Vector2.ZERO)


func test_times_and_changes() -> void:
	_play()
	var record: Dictionary = _measures.record(_tally(TallyScript.OUTCOME_DEFEAT), 2, "explore")
	check_equal(record["seconds"], 240.0, "nothing counts after the run's end")
	check_equal(record["first_new"], 130.0, "a relic, a coin and a foe's card are no new card; the staff is")
	check_equal(record["changes"], {ItemKinds.RELIC: 1, ItemKinds.STAFF: 1, ItemKinds.CARD: 1, &"merge": 1} as Dictionary[StringName, int], "each change by kind")
	check_equal(record["seat_seconds"], 480.0, "two seats, four minutes")
	check_equal(record["fight_seconds"], 210.0, "90 s of the fight and 120 s of the boss, by seat")
	check_equal(record["outcome"], "lost", "the tally's outcome")


func test_levels_and_downs() -> void:
	_play()
	var levels: Array = _measures.record(_tally(TallyScript.OUTCOME_DEFEAT), 2, "explore")["levels"]
	check_equal(levels.size(), 2, "both levels")
	check_equal(levels[0], {"biome": "first", "fights": 1, "fights_before_boss": 1, "held": 1, "boss_begun": 180.0, "boss_down": -1.0, "boss_health": 0.0, "at_boss": {"coins": 40.0, "changes": {ItemKinds.RELIC: 1, ItemKinds.STAFF: 1, ItemKinds.CARD: 1, &"merge": 1} as Dictionary[StringName, int]}}, "the boss is no fight of the level, begun and not beaten")
	check_equal(levels[1]["fights"], 0, "the second level was never reached")
	check_equal(_measures.down_depths, PackedInt32Array([1, 2]), "on a bridge, as deep as the room before it")
	check_equal(_measures.down_levels, PackedInt32Array([0, 0]), "both in the first level")


func test_a_boss_beaten_and_the_next_level() -> void:
	_begin()
	_steps(60, [0, 0])
	_events.room_fight_begun.emit(2, PackedInt32Array([0, 1]))
	_steps(60, [2, 2])
	_events.room_cleared.emit(&"arena", 2)
	# A fight of the first level after its boss, then the second level's; a room with no fight is none.
	for room: int in [1, 4]:
		_events.room_fight_begun.emit(room, PackedInt32Array([0, 1]))
		_steps(60, [room, room])
		_events.room_cleared.emit(&"arena", room)
	_events.room_cleared.emit(&"arena", 3)
	var levels: Array = _measures.record(_tally(TallyScript.OUTCOME_NONE), 2, "explore")["levels"]
	check_equal(levels[0], {"biome": "first", "fights": 1, "fights_before_boss": 0, "held": 1, "boss_begun": 1.0, "boss_down": 2.0, "boss_health": 0.0, "at_boss": {"coins": 40.0, "changes": {} as Dictionary[StringName, int]}}, "the boss beaten, its level's fight after it")
	check_equal(levels[1], {"biome": "second", "fights": 1, "fights_before_boss": 1, "held": 1, "boss_begun": -1.0, "boss_down": -1.0, "boss_health": 0.0, "at_boss": {}}, "the second level's own fight")


## A body that stands as a boss's does, with `health` health.
func _boss_body(health: float, stagger: StringName = &"boss") -> Actor:
	var body := own(Actor.new()) as Actor
	body.data = EnemyBase.new()
	body.data.stagger = stagger
	body.health = own(Health.new()) as Health
	body.health.max_health = health
	return body


func test_a_boss_s_health_is_its_bodies_together() -> void:
	_begin()
	_events.enemy_standing.emit(_boss_body(50.0))
	_events.room_fight_begun.emit(2, PackedInt32Array([0, 1]))
	var gone := _boss_body(300.0)
	_events.enemy_standing.emit(gone)
	_events.enemy_standing.emit(_boss_body(200.0))
	_events.enemy_standing.emit(_boss_body(40.0, &""))
	_steps(10, [2, 2])
	check_equal(_measures.boss_health[0], 500.0, "both bosses, no add, none from before the fight")
	gone.health.free()
	gone.free()
	_steps(10, [2, 2])
	check_equal(_measures.boss_health[0], 500.0, "the most they had, one of them gone")
	_events.room_cleared.emit(&"arena", 2)
	_events.enemy_standing.emit(_boss_body(9000.0))
	_steps(10, [0, 0])
	check_equal(_measures.boss_health[0], 500.0, "nothing counts to a boss that is down")
	_begin()
	check_equal(Array(_measures.boss_health), [0.0, 0.0], "a new run starts from none")


func test_a_mini_boss_is_measured_apart() -> void:
	var map: BiomeMap = _map()
	map.room_kinds[1] = MeasuresScript.MINI_BOSS_KIND
	_events.run_biome_chosen.emit(map)
	_steps(60, [0, 0])
	_events.room_fight_begun.emit(1, PackedInt32Array([0, 1]))
	_events.enemy_standing.emit(_boss_body(700.0, EnemyBase.MINI_BOSS))
	_events.enemy_standing.emit(_boss_body(900.0, EnemyBase.MINI_BOSS))
	_steps(120, [1, 1])
	_events.player_downed.emit(1)
	_events.room_cleared.emit(&"arena", 1)
	_steps(60, [0, 0])
	var levels: Array = _measures.record(_tally(TallyScript.OUTCOME_NONE), 2, "explore")["levels"]
	check_equal(levels[0].get("mini_boss"), {"begun": 1.0, "down": 3.0, "health": 700.0, "downs": 1}, "its fight, its first body's health, the downs there")
	check(not levels[1].has("mini_boss"), "a level that met none has none")
	var lines: PackedStringArray = ReportScript.table([_measures.record(_tally(TallyScript.OUTCOME_NONE), 2, "explore")] as Array[Dictionary])
	check(lines.has("| Seconds level 1's mini boss took | 2 (2 to 2) |"), "in the table")
	check(lines.has("| Seconds level 2's mini boss took | none |"), "and none where none was met")


func test_a_new_run_starts_from_nothing() -> void:
	_play()
	_begin()
	_steps(60, [0, 0])
	var record: Dictionary = _measures.record(_tally(TallyScript.OUTCOME_NONE), 2, "explore")
	check_equal(record["seconds"], 1.0, "the run's own time")
	check_equal(record["first_new"], -1.0, "no card yet")
	check(record["changes"].is_empty() and record["down_depths"].is_empty(), "no changes and no downs")
	check_equal(record["outcome"], "timeout", "a run not ended")


func test_the_tally_checks_it() -> void:
	_play()
	var tally := _tally(TallyScript.OUTCOME_NONE)
	tally.add(0, TallyScript.Stat.CARDS)
	tally.add(0, TallyScript.Stat.MERGES)
	tally.add(0, TallyScript.Stat.DOWNED)
	check_equal(_measures.mismatch(tally), "downs 2, the tally's 1", "it names what differs")
	tally.add(1, TallyScript.Stat.DOWNED)
	check_equal(_measures.mismatch(tally), "", "and nothing when they agree")


func test_the_table() -> void:
	_play()
	var lost: Dictionary = _measures.record(_tally(TallyScript.OUTCOME_DEFEAT), 2, "explore")
	var won: Dictionary = lost.duplicate(true)
	won["outcome"] = "won"
	won["seconds"] = 600.0
	won["levels"][0]["boss_down"] = 300.0
	won["levels"][0]["fights"] = 5
	won["levels"][1]["boss_begun"] = 400.0
	won["levels"][1]["boss_down"] = 580.0
	won["levels"][1]["boss_health"] = 4207.0
	won["levels"][1]["at_boss"] = {"coins": 100.0, "health": 0.5, "changes": {"card": 8}}
	# Through JSON, as the records are saved.
	var records: Array[Dictionary] = []
	for record: Dictionary in [lost, won]:
		records.append(JSON.parse_string(JSON.stringify(record)) as Dictionary)
	var lines: PackedStringArray = ReportScript.table(records)
	check_equal(lines[0], "| Measure | made_up, explore, 2 bots |", "a column a set")
	check(lines.has("| Runs: won, lost, out of time | 1, 1, 0 |"), "the outcomes")
	check(lines.has("| Seconds to the first new card or staff | 130 (130 to 130) |"), "the first new card")
	check(lines.has("| Build changes a minute, a wizard | 0.50 (0.50 to 0.50) |"), "four changes in eight wizard minutes")
	check(lines.has("| Share of time in a fight, % | 44 (44 to 44) |"), "the share")
	check(lines.has("| Fights cleared in level 1 | 5 (5 to 5), 1 of 2 |"), "only where the boss fell")
	check(lines.has("| Fights cleared before level 1's boss | 1 (1 to 1) |"), "wherever the boss was met")
	check(lines.has("| Fights cleared before level 2's boss | 0 (0 to 0), 1 of 2 |"), "not where it never was")
	check(lines.has("| Cards a wizard got before the last boss | 4 (4 to 4), 1 of 2 |"), "eight cards, two wizards")
	check(lines.has("| Coins a wizard had left at the last boss | 100 (100 to 100), 1 of 2 |"), "the coins")
	check(lines.has("| A wizard's health at the last boss, % | 50 (50 to 50), 1 of 2 |"), "the health")
	check(lines.has("| The last boss's health | 4207 (4207 to 4207), 1 of 2 |"), "the boss's")
	check(lines.has("| Minutes the last boss took, where it fell | 3.0 (3.0 to 3.0), 1 of 2 |"), "its fight")
	check(lines.has("| Minutes, a run won | 10.0 (10.0 to 10.0), 1 of 2 |"), "only a run won has a whole length")
	check(lines.has("| Downs by depth (depth: downs) | 1: 2, 2: 2 |"), "the downs of both runs")
	check(lines.has("| Runs lost, by the depth of the last down | 2: 1 |"), "the run lost")
