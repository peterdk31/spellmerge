extends "res://tests/support/screenshot.gd"
## One save from nothing, played by one person alone (docs/milestones/first-playthrough.md): the beginner
## (bench/bots/novice.gd), or the good bot beside it, plays `--runs` chamber runs one after another, going round the hub
## between them, and each run's record (tests/bots/play_record.gd) is a line of JSON at the end of OUT.
## tools/first_playthrough.py plays many saves side by side and makes the tables; it gives each its own user folder.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/first_playthrough.gd -- --save=3 --runs=8
##
## - `--player=` `novice` (the beginner), `good` (bench/bots/bot.gd as it is: it never touches its staffs), `hands` (the
##   good one's hands with the beginner's head), `head` (the beginner's hands, what it
##   finds left in the bag) `reader` (a beginner that picks cards by the
##   builder's numbers) or `planner` (the beginner's hands, what it finds laid as well as the builder's numbers allow).
## - `--starter=` the starter build it picks at the Armory every time (none: it walks past the Armory and has the default).
## - `--spend=` `novice` (`novice_spend.tres`), `none` (never anything), or the places it buys at alone, by comma. The
##   islets are raised but for `none`.
## - `--kept=` what the save begins with, for what a beginner may not reach by itself: `staff` (a staff on the rack),
##   `grown` (and the HEARTWOOD all eight bosses leave). `_fill` says which staff.
## - `--owned=` a place of the hub: the save begins with everything Runedust buys there (every blueprint found first), which
##   tells in one run what many runs of spending would leave in doubt. `all`: every place. `unlocked`: a fully unlocked save.
## - `--run=` the run definition (chambers).
## - `--trial=` changes tried out in this bench alone, by comma (`_try_out`): what a proposal would do, before anybody makes
##   it. `cages`: every folk's cage stands at the first mini boss. `tome_first`: the Scribe is the first to be found.
##   `dust`: the first mini boss and the first boss leave the FIRST_DUST most. `rested`: the first place's breather after
##   its mini boss stands right behind it, not a fight later. `unchallenged`: the first place has no challenge room.
## - `--early-dust=` a trial too: a pile of that much Runedust lies where the wizard stands as a run's first room is cleared.
## - `--health=` a trial: the health every wizard starts with.
## - `--ranks=` a trial: what one rank of an upgrade gives, by comma, `<id>:<number>` in its own file's unit
##   (`might:2000`, basis points of a wizard's stat; `mending_drops:0.06`, of a run's), or each rank's own
##   (`vitality:5000/5000/10000`).
## - `--first-rank=` a trial: `<id>:<price>`, an upgrade whose first rank is sold at the Runekeeper, whom every save has, at that price;
##   its later ones are where they were.
## - `--first=` upgrades, by comma, bought before anything else, in that order and each to its last rank; while the next of
##   them stands and is not paid for yet, it saves for it.
## - `--built=` a trial: cards, by comma, whose blueprint the save has built before its first run, so they can be found.
## - `--early-chests=` a trial: how many of a run's first fights leave a chest of cards whatever their door promised
##   (`ChamberRules.early_rows`; without it, as the game has it).
## - `--drawn` steps the view too (a film, a look at it); the run is the same to the tick.
##
## **The seeds:** run `n` of save `s` has the seed of `seed_of(s, n)` whoever plays it and whatever it bought, so two ways of
## playing meet the same maps (as far as what is unlocked leaves them the same).
##
## Nothing of the game is changed for it but the run the circle starts (`Flow.run_id_to_play`): on a new save that is the
## world run until the gong beside it is struck, and the report says so.

const BotScript := preload("res://bench/bots/bot.gd")
const NoviceScript := preload("res://bench/bots/novice.gd")
const SteppedBoostScript := preload("res://tests/bots/stepped_boost.gd")
const ReaderBuilderScript := preload("res://bench/bots/reader_builder.gd")
const SearchBuilderScript := preload("res://bench/bots/search_builder.gd")
const SpendScript := preload("res://bench/bots/novice_spend.gd")
const SPEND: Resource = preload("res://bench/bots/novice_spend.tres")
const BenchSaveScript := preload("res://tests/bots/bench_save.gd")
const BuilderScript := preload("res://bench/bots/novice_builder.gd")
const RecordScript := preload("res://tests/bots/play_record.gd")
const WoundsScript := preload("res://tests/bots/wounds.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const TallyScript := preload("res://gameplay/run/run_tally.gd")

const PREFIX: String = "user://first_playthrough_"
## Where its runs are told, a line each (the folder is made anew for each save by tools/first_playthrough.py).
const OUT: String = "user://first_playthrough.jsonl"
const PLAYERS: Array[String] = ["novice", "good", "hands", "head", "reader", "planner"]
## Game seconds: for the hub's errands, a whole run, one room (past it the run is stuck), and the way back to the hub.
const HUB_LIMIT: float = 90.0
const RUN_LIMIT: float = 5400.0
const ROOM_LIMIT: float = 900.0
const RETURN_LIMIT: float = 120.0
## The staffs `--kept` picks from, the place whose boss left them, and the Heartwood all eight bosses leave together.
const BOSS_STAFFS: StaffRollRules = preload("res://content/staff_rolls/boss.tres")
const KEPT_PLACE: int = 3
const HEARTWOOD: int = 250
## What the trial `dust` has the first mini boss and the first boss leave (8 and 15 in the game).
const FIRST_DUST: Dictionary[StringName, int] = {&"bound_three": 20, &"old_broom": 40}
const RUNEKEEPER: StringName = &"runekeeper"
const WIZARD_SCENE: String = "res://content/wizard/base/wizard.tscn"
## The reward table of a fight for cards.
const CARD_TABLE: StringName = &"chamber_cards"
const TRIALS: Array[String] = ["cages", "tome_first", "dust", "rested", "unchallenged"]
## Acts one hub's spending makes at the most.
const ACTS_MOST: int = 100
const OWNED_ACTS: int = 400
## Frames a boss's intro page is read.
const INTRO_TICKS: int = 90

var _save_number: int = 1
var _runs: int = 8
var _player: String = "novice"
var _starter: StringName = &""
var _spend_at: String = "novice"
var _kept: String = ""
var _owned: StringName = &""
var _run_id: StringName = &"chambers"
var _trials: PackedStringArray = []
var _early_dust: int = 0
var _early_paid: bool = false
var _built: PackedStringArray = []
var _early_chests: int = -1
var _health: float = 0.0
var _ranks: PackedStringArray = []
var _first_rank: String = ""
## Where the upgrade of `--first-rank` stands but for its first rank.
var _later_place: StringName = &""
var _first: Array[StringName] = []
var _drawn: bool = false
var _bot: BotScript = null
var _flow: Node = null
var _events: EventBus = null
var _bench := BenchSaveScript.new()
var _wounds := WoundsScript.new()
var _record := RecordScript.new()
var _meta: RunMeta = null
var _ended: String = ""
var _intro_page: int = -1
var _intro_wait: int = 0


func _init() -> void:
	pin_room = false


static func seed_of(save_number: int, run: int) -> int:
	return 270000 + save_number * 100 + run


func take() -> void:
	if not need(["Hud", "Run", "Registry", "Flow", "Frames", "PlayerInput"]) or not _read_args():
		return
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_flow.set(&"run_id_to_play", _run_id)
	# The view is not stepped: nobody looks, the game never reads it, and a run takes half as long.
	root.get_node("Feel").set_process(_drawn)
	_try_out(root.get_node("Registry"))
	_bot = _player_of(_player)
	if not _bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow):
		fail("the player could not join")
		return
	_events.hub_meta_told.connect(func(meta: RunMeta) -> void: _meta = meta)
	_events.run_ended.connect(func(victory: bool) -> void: _ended = "won" if victory else "lost")
	_events.boss_intro_opened.connect(func(_a: int, _n: String, _l: String, _i: Resource, page: int, _f: bool) -> void: _intro_page = page; _intro_wait = INTRO_TICKS)
	_events.boss_intro_paged.connect(func(page: int) -> void: _intro_page = page; _intro_wait = INTRO_TICKS)
	_events.boss_intro_closed.connect(func(_a: int) -> void: _intro_page = -1)
	_events.room_cleared.connect(_pay_early)
	_wounds.hear(_events, root.get_node("Actors") as ActorsScript)
	_record.hear(_events, _wounds, _seat_playing)
	var why: String = _bench.open(root, PREFIX, _fill)
	if why != "":
		fail(why)
		return
	for run in range(1, _runs + 1):
		_bot.mode = BotScript.Mode.IDLER
		_meta = null
		root.get_node("Frames").call("record", &"hub_requested", 0, seed_of(_save_number, run))
		if not await _until(_hub_stands, RETURN_LIMIT):
			fail("run %d: the hub did not stand" % run)
			return
		var before: Dictionary = meta_of(_meta)
		var bought: Array = await _go_round_the_hub()
		var line: Dictionary = await _play(run)
		line.merge({"save": _save_number, "run_number": run, "player": _player, "starter": _starter, "spend": _spend_at, "kept": _kept, "save_before": before, "bought": bought, "save_after_hub": meta_of(_meta)}, true)
		_write(line)
		print("RUN %d: %s at place %d, depth %d (%s), %.0f s, by %s" % [run, line["outcome"], line["place"], line["depth"], line["ended_in"], line["seconds"], line["ended_by"]])
		if _ended in ["won", "lost"]:
			# The run is counted and paid, and the party brought back, before the next hub is asked for.
			await _until(_hub_stands, RETURN_LIMIT)
		if _flow.get(&"mode") == _flow.get(&"MODE_RUN"):
			_flow.call("stop_run")
	_bot.leave()
	_bench.delete()


func _read_args() -> bool:
	for arg in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--save": _save_number = value.to_int()
			"--runs": _runs = maxi(value.to_int(), 1)
			"--player": _player = value
			"--starter": _starter = StringName(value)
			"--spend": _spend_at = value
			"--kept": _kept = value
			"--drawn": _drawn = true
			"--trial": _trials = value.split(",", false)
			"--early-dust": _early_dust = value.to_int()
			"--built": _built = value.split(",", false)
			"--health": _health = value.to_float()
			"--first-rank": _first_rank = value
			"--first": _first.assign(Array(value.split(",", false)).map(func(id: String) -> StringName: return StringName(id)))
			"--ranks": _ranks = value.split(",", false)
			"--early-chests": _early_chests = value.to_int()
			"--owned": _owned = StringName(value)
			"--run": _run_id = StringName(value)
			_:
				fail("no such argument: %s" % arg)
				return false
	if not PLAYERS.has(_player) or not ["", "staff", "grown"].has(_kept):
		fail("--player is one of %s, --kept staff or grown" % ", ".join(PLAYERS))
		return false
	if _starter != &"" and not StarterBuild.all_of(root.get_node("Registry")).any(func(build: StarterBuild) -> bool: return build.id == _starter):
		fail("no starter build '%s'" % _starter)
		return false
	for trial in _trials:
		if not TRIALS.has(trial):
			fail("--trial is some of %s" % ", ".join(TRIALS))
			return false
	if root.get_node("Registry").call("get_resource", &"runs", _run_id) == null:
		fail("no run '%s'" % _run_id)
		return false
	return true


## The trials' changes, on the loaded content of this process only: nothing of them is the game's.
func _try_out(registry: Node) -> void:
	var levels: Array[ChamberRules] = (registry.call("get_resource", &"runs", _run_id) as RunDefinition).chambers
	if _trials.has("rested"):
		_rest_sooner(levels[0])
	if _trials.has("unchallenged"):
		levels[0].rules.kinds.assign(levels[0].rules.kinds.filter(func(line: KindRule) -> bool: return line.kind != &"challenge"))
	if _early_chests >= 0:
		levels[0].early_rows = _early_chests
		levels[0].early_chest = CARD_TABLE
	if _health > 0.0:
		node_added.connect(_start_with)
	for asked: String in _ranks:
		_rank_gives(registry, StringName(asked.get_slice(":", 0)), asked.get_slice(":", 1))
	if _first_rank != "":
		var sold := registry.call("get_resource", ContentPool.ENTRY_FOLDER, StringName(_first_rank.get_slice(":", 0))) as MetaEntry
		_later_place = sold.place
		sold.place = RUNEKEEPER
		sold.costs[0] = _first_rank.get_slice(":", 1).to_int()
	if _trials.has("cages"):
		for level in levels.size():
			levels[level].cage_kinds.assign([&"chamber_mini_boss"] if level == 0 else [])
	if _trials.has("tome_first"):
		for folk: FolkBase in FolkBase.all_of(registry):
			if folk.place == &"tome":
				folk.order = -1
	if _trials.has("dust"):
		for resource: Resource in registry.call("get_all", ContentPool.ENTRY_FOLDER):
			var drops := resource as MetaDrops
			if drops != null and FIRST_DUST.has(drops.enemy):
				drops.dust = FIRST_DUST[drops.enemy]


## The next breather row past `level`'s mini boss, moved right behind it.
func _rest_sooner(level: ChamberRules) -> void:
	for at in level.breather_rows.size():
		var breather: BreatherRow = level.breather_rows[at]
		if breather.row > level.mini_boss_row:
			# A row of its own: the run's other places share this one.
			level.breather_rows[at] = BreatherRow.make(level.mini_boss_row + 1, breather.kinds)
			return


## `--early-dust`: the first room a run clears leaves a pile of Runedust at the wizard's feet.
func _pay_early(_room_id: StringName, _room: int) -> void:
	var wizard := _flow.call("get_wizard", 0) as Actor
	if _early_dust <= 0 or _early_paid or wizard == null or _flow.get(&"mode") != _flow.get(&"MODE_RUN"):
		return
	_early_paid = true
	(root.get_node("Rewards") as RewardsScript).dust.lay(wizard.place(), _early_dust)


## `--health`: a wizard's health as it stands, before it is ready and before any boost of its run.
func _start_with(node: Node) -> void:
	var life := node as Health
	if life != null and life.owner != null and life.owner.scene_file_path == WIZARD_SCENE:
		life.max_health = _health


## `--ranks`: a rank of the upgrade `id` gives `given`, or each rank its own of several.
func _rank_gives(registry: Node, id: StringName, given: String) -> void:
	var entry := registry.call("get_resource", ContentPool.ENTRY_FOLDER, id) as MetaEntry
	if entry == null:
		push_error("--ranks: no upgrade '%s'" % id)
		return
	for effect: MetaEffect in entry.effects:
		if effect is WizardEffect and given.contains("/"):
			var stepped := SteppedBoostScript.new()
			stepped.stat = (effect as WizardEffect).stat
			for step: String in given.split("/"):
				stepped.steps.append(step.to_int())
			entry.effects[entry.effects.find(effect)] = stepped
		elif effect is WizardEffect:
			(effect as WizardEffect).share_bp = given.to_int()
		elif effect is StatEffect:
			(effect as StatEffect).change.amount = given.to_float()


func _player_of(what: String) -> BotScript:
	if what == "good":
		return BotScript.new()
	var novice := NoviceScript.new()
	novice.dice = _save_number * 7919
	novice.builds = what != "head"
	if what == "reader":
		novice.builder = ReaderBuilderScript.new()
	if what == "planner":
		novice.builder = SearchBuilderScript.new()
	if what == "hands":
		novice.steady()
	return novice


## What the save is given before its first run: everything of a place (`--owned`), and for `--kept` the best, by the beginner's own eye, of three staffs as the
## KEPT_PLACE th place's boss leaves them, and for `grown` HEARTWOOD beside it.
func _fill(file: SaveFile) -> void:
	_own(file)
	if _kept == "":
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_of(_save_number, 0)
	var best: ItemStack = null
	for staff in 3:
		var rolls := PackedFloat64Array()
		for die in StaffRoll.DICE:
			rolls.append(dice.randf())
		var rolled: ItemStack = StaffRoll.roll(BOSS_STAFFS, rolls, null, KEPT_PLACE)
		if best == null or BuilderScript.score(rolled.numbers()) > BuilderScript.score(best.numbers()):
			best = rolled
	file.hang_staff(KeptStaff.of(best, seed_of(_save_number, 0)))
	if _kept == "grown":
		file.beat_boss(seed_of(_save_number, 0), &"bench", HEARTWOOD)


## Everything of the place `--owned` bought, through its rows, and written to the save.
func _own(file: SaveFile) -> void:
	var registry: Node = root.get_node("Registry")
	for id: String in _built:
		file.add_meta_id(RunMeta.BLUEPRINTS, StringName(id))
		file.raise_meta_rank(StringName(id), 1)
	if _owned == &"unlocked":
		file.add_meta(SaveMeta.everything(registry))
		return
	var meta := RunMeta.new()
	for place: StringName in (SPEND as SpendScript).order if _owned == &"all" else ([_owned] as Array[StringName]):
		for row: PlaceRow in PlaceRow.rows_at(registry, place):
			if row is BlueprintRow:
				meta.add(RunMeta.BLUEPRINTS, row.row_id())
		for act in OWNED_ACTS:
			meta.set_runedust(RunMeta.MAX_RUNEDUST)
			var next: Dictionary = (SPEND as SpendScript).cheapest_at(place, meta, registry)
			if next.is_empty():
				break
			PlaceRow.find(registry, place, next["row"]).apply(meta, 0)
	var ranks: Dictionary[StringName, int] = meta.built()
	for id: StringName in ranks:
		file.raise_meta_rank(id, ranks[id])
	for kind: StringName in RunMeta.SETS:
		for id: StringName in meta.ids(kind):
			file.add_meta_id(kind, id)


## The save's meta in plain values.
static func meta_of(meta: RunMeta) -> Dictionary:
	if meta == null:
		return {}
	return {"dust": meta.runedust, "heartwood": meta.heartwood, "ranks": meta.built(), "blueprints": meta.ids(RunMeta.BLUEPRINTS).size(), "folk": meta.ids(RunMeta.FOLK).size(), "islets": meta.ids(RunMeta.ISLETS).size(), "rack": meta.rack.size()}


## The hub between two runs: what there is to spend is spent, then it walks to the Armory, the rack and the stone. What it
## bought: [place, row, price, why not ("" done)].
func _go_round_the_hub() -> Array:
	var bought: Array = []
	if _spend_at != "none":
		var strategy: SpendScript = SPEND.duplicate() as SpendScript
		if _spend_at != "novice":
			strategy.order.assign(Array(_spend_at.split(",")).map(func(place: String) -> StringName: return StringName(place)))
		for wanted: Callable in [strategy.pick, SpendScript.next_growth]:
			for act in ACTS_MOST:
				_place_ranks()
				var next: Dictionary = wanted.call(_meta, root.get_node("Registry"))
				if wanted == strategy.pick:
					next = _wanted_first(next)
				if next.is_empty():
					break
				var why: String = await _bench.act(next, _frame)
				bought.append([next["place"], next["row"], next["price"], why])
				if why != "":
					break
	_bot.mode = BotScript.Mode.FIGHTER
	_bot.plan_hub(0, true, _starter)
	return bought


## `--first-rank`: its first rank stands at the Runekeeper, its later ones where the game has it.
func _place_ranks() -> void:
	if _first_rank == "":
		return
	var sold := _upgrade(StringName(_first_rank.get_slice(":", 0)))
	sold.place = RUNEKEEPER if _meta.rank_of(sold.id) == 0 else _later_place


## What `--first` buys before `next`: {} while it saves for it. A raised islet costs nothing and is never put off.
func _wanted_first(next: Dictionary) -> Dictionary:
	if int(next.get("price", -1)) == 0:
		return next
	for id: StringName in _first:
		var entry := _upgrade(id)
		if entry == null or _meta.rank_of(id) >= entry.ranks or not SpendScript.stands(entry.place, _meta, root.get_node("Registry")):
			continue
		var price: int = entry.cost_of(_meta.rank_of(id) + 1)
		return {"place": entry.place, "row": id, "price": price} if price <= _meta.runedust else {}
	return next


func _upgrade(id: StringName) -> MetaEntry:
	return root.get_node("Registry").call("get_resource", ContentPool.ENTRY_FOLDER, id) as MetaEntry


## Plays run `run` from the hub to its end, and tells it.
func _play(run: int) -> Dictionary:
	_ended = ""
	_intro_page = -1
	_early_paid = false
	_record.clear()
	if not await _until(_run_stands, HUB_LIMIT):
		_ended = "never began"
	var room: int = -1
	var since: int = 0
	while _ended == "":
		await process_frame
		if _flow.get(&"mode") != _flow.get(&"MODE_RUN"):
			_ended = "left"
			break
		var wizard := _flow.call("get_wizard", 0) as Actor
		_wounds.step([wizard] as Array[Actor])
		_page_intro()
		if (root.get_node("Tick").get("sim") as Sim).is_stopped():
			continue
		_record.step(wizard, wizard.room if wizard != null else -1)
		if wizard != null and wizard.room != room:
			room = wizard.room
			since = _record.ticks
		if _record.ticks - since > ROOM_LIMIT * 60.0 or _record.ticks > RUN_LIMIT * 60.0:
			_ended = "stuck"
			print("STUCK in run %d: room %d at %s, %s" % [run, room, wizard.global_position.round() if wizard != null else Vector2.ZERO, _bot.brain.behaviour.name() if _bot.brain.behaviour != null else "no behaviour"])
	var line: Dictionary = _record.lines(_ended, root.get_node("Run").get("tally") as TallyScript)
	var novice := _bot as NoviceScript
	if novice != null:
		line.merge({"changes_made": novice.changes, "drinks": novice.drinks, "sent_home": novice.sent_home, "doors": novice.doors_seen})
	return line


func _page_intro() -> void:
	if _intro_page < 0:
		return
	_intro_wait -= 1
	if _intro_wait == 0:
		_events.boss_intro_next_requested.emit(0, _intro_page)
		_intro_wait = INTRO_TICKS


func _hub_stands() -> bool:
	return _flow.get(&"mode") == _flow.get(&"MODE_HUB") and _flow.call("get_wizard", 0) != null and _meta != null


func _run_stands() -> bool:
	return _flow.get(&"mode") == _flow.get(&"MODE_RUN") and _flow.call("get_wizard", 0) != null


## Waits for `what` for `seconds` of the game at the most; whether it came.
func _until(what: Callable, seconds: float) -> bool:
	for waited in int(seconds * 60.0):
		if what.call():
			return true
		await process_frame
	return what.call()


func _frame() -> void:
	await process_frame


func _seat_playing(actor: int) -> int:
	var actors := root.get_node("Actors") as ActorsScript
	if actor < 0:
		return -1
	var home: int = actors.home_seat_of(actor)
	return home if home >= 0 else actors.seat_of(actor)


func _write(line: Dictionary) -> void:
	var file: FileAccess = FileAccess.open("user://first_playthrough.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists(OUT) else FileAccess.WRITE)
	if file == null:
		fail("cannot write %s" % OUT)
		return
	file.seek_end()
	file.store_line(JSON.stringify(line))
	file.close()
