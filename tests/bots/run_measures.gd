extends RefCounted
## What one run was like, in the measures that compare the kinds of run (docs/milestones/chamber-runs.md,
## "What the trial decides"; steps CH0 and CH5): tests/bots/playtest.gd `--measure` plays the run and
## tests/bots/run_measures_report.gd puts the runs' records in a table.
##
## It hears the game's events and reads the run's map only as every kind of run has it (`BiomeMap`: a
## room's kind, its level, `biome_of`, its depth and its foes), so any run definition is measured the
## same. The run's outcome and seed are its tally's (gameplay/run/run_tally.gd). It changes nothing, and
## times are the ticks it is told of (`step`; a stopped game, as a boss's intro, has none): a slow machine
## measures the same as a fast one.
##
## - **A new card or staff:** picked up, bought or taken as a reward.
## - **A build change:** a card, staff, relic or sigil got that way, or a merge, by any seat.
## - **In a fight:** a wizard (standing or down) in a room whose fight has begun and is not cleared. The
##   share is of the wizards' own time, so a party split over two rooms is not all in the fight.
## - **A fight:** a room whose fight begins (`room_fight_begun`), the boss's counted apart; a puzzle
##   room has none.
## - **Depth:** the map's (the fewest joins from the start room) where the wizard went down, a wizard
##   on a bridge being as deep as the room it came from. POCKET (and that level): a pocket world. -1: a room no
##   join reaches yet.
## - **At a mini boss** (a chamber run's, content/room_kinds/chamber_mini_boss.tres): when its fight began
##   and was won, the downs in its room and the most health its first body had (its pieces left out).
## - **At a boss,** as its fight begins: the build changes so far, and what `look` says of the party (its
##   coins and its health, which the measures cannot hear). `boss_health` is the most health its boss
##   bodies had together.

const TallyScript := preload("res://gameplay/run/run_tally.gd")

## The kinds of item that change a build, and the kinds that are a new card or staff.
const BUILD_KINDS: Array[StringName] = [ItemKinds.CARD, ItemKinds.STAFF, ItemKinds.RELIC, ItemKinds.SIGIL]
const NEW_KINDS: Array[StringName] = [ItemKinds.CARD, ItemKinds.STAFF]
const MERGE: StringName = &"merge"
const TICKS_A_SECOND: float = 60.0
## The depth and level of a down in a pocket world.
const POCKET: int = -2
## The room kind of a level's boss (content/room_kinds/boss.tres).
const BOSS_KIND: StringName = &"boss"
## The room kind of a chamber level's mini boss (content/room_kinds/chamber_mini_boss.tres).
const MINI_BOSS_KIND: StringName = &"chamber_mini_boss"

## The seat an actor is played by, or below 0 (`func(actor: int) -> int`): a foe's pickup is no change.
var seat_of: Callable
## The party as a boss's fight begins (`func() -> Dictionary`, plain values); none: nothing is noted.
var look: Callable = Callable()
## True between a run's start and its end.
var counting: bool = false
## Ticks since the run began.
var ticks: int = 0
## The tick of the first new card or staff (-1: none).
var first_new: int = -1
## Build changes by kind (BUILD_KINDS, MERGE).
var changes: Dictionary[StringName, int] = {}
## The wizards' ticks in all, and in a fight.
var seat_ticks: int = 0
var fight_ticks: int = 0
## By level: the fights cleared, and the ticks its boss's fight began and was won (-1: not); `cleared_before`
## counts the fights cleared before that boss's began.
var cleared: PackedInt32Array = PackedInt32Array()
var cleared_before: PackedInt32Array = PackedInt32Array()
var boss_begun: PackedInt32Array = PackedInt32Array()
var boss_down: PackedInt32Array = PackedInt32Array()
## By level: its boss's health, and what the party had as that fight began (`look`, and `changes`).
var boss_health: PackedFloat32Array = PackedFloat32Array()
var at_boss: Array[Dictionary] = []
## By level: its mini boss's fight in ticks (-1: not), its health, and the downs in its room.
var mini_begun: PackedInt32Array = PackedInt32Array()
var mini_down: PackedInt32Array = PackedInt32Array()
var mini_health: PackedFloat32Array = PackedFloat32Array()
var mini_downs: PackedInt32Array = PackedInt32Array()
## The depth and the level of each down, in order.
var down_depths: PackedInt32Array = PackedInt32Array()
var down_levels: PackedInt32Array = PackedInt32Array()

var _map: BiomeMap = null
## The rooms whose fight is under way.
var _fighting: Dictionary[int, bool] = {}
## By seat, the last room (never a bridge) its wizard stood in.
var _last_room: Dictionary[int, int] = {}
## The boss bodies of the boss's fight under way, and its level (-1: none).
var _bosses: Array[Actor] = []
var _boss_level: int = -1
## The mini boss of the fight under way (null: none stood yet), and its level (-1: none).
var _mini: Actor = null
var _mini_level: int = -1


## Hear `events` (the `Events` autoload); `seats` maps an actor to its seat (`seat_of`).
func hear(events: EventBus, seats: Callable) -> void:
	seat_of = seats
	events.run_biome_chosen.connect(_on_map)
	events.room_fight_begun.connect(_on_fight_begun)
	events.enemy_standing.connect(_on_enemy_standing)
	events.room_cleared.connect(_on_room_cleared)
	events.item_picked_up.connect(_on_item_picked_up)
	events.reward_taken.connect(_on_reward_taken)
	events.card_merged.connect(_on_card_merged)
	events.player_downed.connect(_on_player_downed)
	events.run_ended.connect(_on_run_ended)


## A tick of the run passed, seat `seat`'s wizard standing in room `rooms[seat]` (below 0: no wizard;
## a bridge's number is past the rooms').
func step(rooms: PackedInt32Array) -> void:
	if not counting:
		return
	ticks += 1
	_measure_boss()
	for seat in rooms.size():
		var room: int = rooms[seat]
		if room < 0:
			continue
		seat_ticks += 1
		if _fighting.has(room):
			fight_ticks += 1
		if room < _map.rooms():
			_last_room[seat] = room


## The run in plain values, for a table and for JSON; `tally` is the run's. Times are seconds, -1 where
## it never came to it.
func record(tally: TallyScript, players: int, bots: String) -> Dictionary:
	var levels: Array[Dictionary] = []
	for level in cleared.size():
		levels.append({
			"biome": String(_map.biome_ids[level]) if level < _map.biome_ids.size() else String(_map.biome),
			"fights": cleared[level],
			"fights_before_boss": cleared_before[level],
			"held": _held(level),
			"boss_begun": _seconds(boss_begun[level]),
			"boss_down": _seconds(boss_down[level]),
			"boss_health": snappedf(boss_health[level], 1.0),
			"at_boss": at_boss[level].duplicate(),
		})
		if mini_begun[level] >= 0:
			levels[level]["mini_boss"] = {"begun": _seconds(mini_begun[level]), "down": _seconds(mini_down[level]), "health": snappedf(mini_health[level], 1.0), "downs": mini_downs[level]}
	var outcome: String = "timeout"
	if tally.outcome != TallyScript.OUTCOME_NONE:
		outcome = "won" if tally.outcome == TallyScript.OUTCOME_VICTORY else "lost"
	return {
		"run": String(tally.run_id),
		"seed": tally.run_seed,
		"players": players,
		"bots": bots,
		"outcome": outcome,
		"seconds": _seconds(ticks),
		"first_new": _seconds(first_new),
		"changes": changes.duplicate(),
		"seat_seconds": _seconds(seat_ticks),
		"fight_seconds": _seconds(fight_ticks),
		"levels": levels,
		"down_depths": Array(down_depths),
		"down_levels": Array(down_levels),
	}


## What the run's tally counts too and this counted otherwise ("" when they agree): a check on both.
func mismatch(tally: TallyScript) -> String:
	var said: PackedStringArray = PackedStringArray()
	for pair: Array in [["cards", TallyScript.Stat.CARDS, changes.get(ItemKinds.CARD, 0)], ["merges", TallyScript.Stat.MERGES, changes.get(MERGE, 0)], ["downs", TallyScript.Stat.DOWNED, down_depths.size()]]:
		var told: int = 0
		for seat in TallyScript.SEATS:
			told += roundi(tally.value(seat, int(pair[1])))
		if told != int(pair[2]):
			said.append("%s %d, the tally's %d" % [pair[0], int(pair[2]), told])
	return "; ".join(said)


## A run begins with its map (Run makes it while `run_begun` is still being heard, so that event may come
## after this one): everything counts from nothing.
func _on_map(map: RefCounted) -> void:
	_map = map as BiomeMap
	counting = _map != null
	ticks = 0
	first_new = -1
	changes.clear()
	seat_ticks = 0
	fight_ticks = 0
	cleared.clear()
	cleared_before.clear()
	boss_begun.clear()
	boss_down.clear()
	down_depths.clear()
	down_levels.clear()
	_fighting.clear()
	_last_room.clear()
	_bosses.clear()
	_boss_level = -1
	_mini = null
	_mini_level = -1
	at_boss.clear()
	if _map == null:
		return
	var levels: int = _map.world_biomes()
	cleared.resize(levels)
	cleared.fill(0)
	cleared_before.resize(levels)
	cleared_before.fill(0)
	boss_begun.resize(levels)
	boss_begun.fill(-1)
	boss_down.resize(levels)
	boss_down.fill(-1)
	boss_health.resize(levels)
	boss_health.fill(0.0)
	mini_begun = boss_begun.duplicate()
	mini_down = boss_begun.duplicate()
	mini_health = boss_health.duplicate()
	mini_downs = cleared.duplicate()
	for level in levels:
		at_boss.append({})


func _on_fight_begun(room: int, _seats: PackedInt32Array) -> void:
	if not counting:
		return
	_fighting[room] = true
	if _map.room_kinds[room] == MINI_BOSS_KIND:
		_mini_level = _map.biome_of(room)
		mini_begun[_mini_level] = ticks
	if _is_boss(room) and boss_begun[_map.biome_of(room)] < 0:
		_boss_level = _map.biome_of(room)
		_bosses.clear()
		boss_begun[_boss_level] = ticks
		at_boss[_boss_level] = look.call() if look.is_valid() else {}
		at_boss[_boss_level]["changes"] = changes.duplicate()


func _on_enemy_standing(enemy: Node) -> void:
	var body := enemy as Actor
	if counting and _boss_level >= 0 and body != null and body.data != null and body.data.stagger == &"boss":
		_bosses.append(body)
	if counting and _mini_level >= 0 and _mini == null and body != null and body.data != null and body.data.is_mini_boss():
		_mini = body


## The health of the bosses that stand, once each has the run's scale on it.
func _measure_boss() -> void:
	var health: float = 0.0
	for body: Actor in _bosses:
		if is_instance_valid(body) and body.health != null:
			health += body.health.max_health
	if is_instance_valid(_mini) and _mini.health != null:
		mini_health[_mini_level] = maxf(mini_health[_mini_level], _mini.health.max_health)
	if _boss_level >= 0:
		boss_health[_boss_level] = maxf(boss_health[_boss_level], health)


func _on_room_cleared(_room_id: StringName, room: int) -> void:
	if not counting or not _fighting.erase(room):
		return
	var level: int = _map.biome_of(room)
	if _map.room_kinds[room] == MINI_BOSS_KIND:
		mini_down[level] = ticks
		_mini_level = -1
		_mini = null
	if _is_boss(room):
		boss_down[level] = ticks
		_boss_level = -1
		_bosses.clear()
	elif _map.pocket_of(room) < 0:
		cleared[level] += 1
		if boss_begun[level] < 0:
			cleared_before[level] += 1


func _on_item_picked_up(actor: int, kind: StringName, _id: StringName, _at: Vector2) -> void:
	if int(seat_of.call(actor)) >= 0:
		_changed(kind)


## The pickup of a reward says only that it is one (`EventBus.PICKUP_REWARD`), so its kind is read here.
func _on_reward_taken(_player: int, _offer: int, _choice: int, reward: Dictionary) -> void:
	_changed(StringName(reward.get("kind", &"")))


func _on_card_merged(_player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	if counting:
		changes[MERGE] = changes.get(MERGE, 0) + 1


func _on_player_downed(player: int) -> void:
	if not counting:
		return
	var room: int = _last_room.get(player, 0)
	if _map.room_kinds[room] == MINI_BOSS_KIND:
		mini_downs[_map.biome_of(room)] += 1
	var in_pocket: bool = _map.pocket_of(room) >= 0
	down_depths.append(POCKET if in_pocket else _map.depths[room])
	down_levels.append(POCKET if in_pocket else _map.biome_of(room))


func _on_run_ended(_victory: bool) -> void:
	counting = false


func _changed(kind: StringName) -> void:
	if not counting or not BUILD_KINDS.has(kind):
		return
	changes[kind] = changes.get(kind, 0) + 1
	if first_new < 0 and NEW_KINDS.has(kind):
		first_new = ticks


## The rooms of level `level` with foes on the map, its boss's and the pocket worlds' left out: in a run
## whose doors choose among rooms, more than a party can fight.
func _held(level: int) -> int:
	var held: int = 0
	for room in _map.rooms():
		if _map.biome_of(room) == level and _map.pocket_of(room) < 0 and not _is_boss(room) and not _map.enemies_of(room).is_empty():
			held += 1
	return held


func _is_boss(room: int) -> bool:
	return _map.room_kinds[room] == BOSS_KIND and _map.pocket_of(room) < 0


func _seconds(at: int) -> float:
	return snappedf(float(at) / TICKS_A_SECOND, 0.1) if at >= 0 else -1.0
