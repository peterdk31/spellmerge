extends "res://tests/support/screenshot.gd"
## A playtest run: 1-4 fighter bots play a whole crypt biome, fight after fight to the boss, and
## the script prints what went wrong on the way (a playtest report; gates nothing, runs in no build).
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/bots/playtest.gd -- --players=4 --seed=11
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --script res://tests/bots/playtest.gd -- --players=2 --seed=3 --split=equal --shots
##
## Lines (`PLAYTEST <game seconds>: ...`): each room entered and fight cleared, each down and revive,
## `stuck` (a standing bot out of a fight that moved under STUCK_MOVE pixels in STUCK_TICKS ticks),
## `STANDSTILL` (no bot got anywhere for a minute, in a fight or not: where and what each wants,
## tests/bots/standstill.gd), `long fight` (over LONG_FIGHT seconds); at the end `PLAYTEST RESULT`, the actor ids the run held
## (`actor ids`), the world's sounds started
## (`sounds`, and `doubled sound`: one id started twice at one place in one frame), `one body hit
## twice in a frame by one caster's card`, and every error logged; `PLAYTEST downs` the downs by
## bot. The arguments are in tests/README.md (`bots/`). The bots start in the hub (the owner,
## 2026-11-20, after #886), as players do: each plays its hub errand (bench/bots/bot_hub.gd), drawing
## its build from the hub's dice (bench/bots/bot_builds.gd: a fighter's strong staff and a dash, and
## with two or more P2's mend, dash and the premade Firebolt as its attack, asked for with the cheat
## code since the hub shows no premade staff: hub awakening HA-C), and all walk onto
## the teleporter stone, where P1 starts the run; `PLAYTEST heals` says what each bot's heals gave to
## teammates and to foes. `--plain` plays the starter staffs instead and `--build` the smoke test's
## old random staffs (set as the run starts); with either the bots only walk to the stone. With `--shots` (on a display) it saves screenshots as `playtest_<seed>_<players>_<what>`
## in the hub as a premade staff is put on a hand and as the party stands on the lit stone, at the first
## room of each kind, the first reward offer, the boss's intro, every stuck spot and long fight, and
## with `--every=S` one every S game seconds.
##
## The bots page a boss's intro on as a player's A would (`boss_intro_next_requested`, seat 0), and
## `--pocket` has P1 use a rift shard once the run is under way (open-world OW13): the bots walk into
## the pocket world, clear it and come out by its ways out, and its opening and close are timed.
## `--direct` plays the direct way (open-world OW11b's timed runs): the bots go for the bosses still
## standing alone, fighting what stands on the way (bench/bots/bot.gd, `direct`); without it they clear
## every fight they can reach, the full exploring run. `--near-shops` has them shop only in the place they are in, never
## back through the whole world. A world of several biomes ends through the last
## gate (open-world OW12): once every boss is down the bots walk into the portal home the last boss left,
## the rest brought in, and the run's end (`run_ended`) ends the playtest.
##
## `--biomes=N` makes the run's world of N of its listed biomes (`WorldRules.biomes_held`, for this
## process alone), as tests/benchmark/biome_start.gd does.
##
## `--sturdy` heals the standing wizards every half second (`--sturdy=H`: with H health each,
## 1,000 for a run that is to reach its end whatever it meets: a boss's burst can take 100 at once): a playtest looks for rough edges on the way
## to the boss, not at the balance (the seed sweep's, tests/smoke/four_bot_sweep.gd). `--sturdy-until=<place>`
## keeps them so only until one of them is in a room of that place (its biome's id, `castle`): there each has its
## own health again, full, and nobody heals it, so the run says how hard that place is.
## `--braided` has each wear a Kindred Braid (content/relics/kindred_braid: its spells pass through its
## teammates), so what a group loses is the foes' doing and its own spells'. A mender's heals pass through them
## too: such a group mends nobody.
##
## `PLAYTEST ... toll of room` (room_toll.gd), at the end: the health each room cost each wizard and which foes took it
## (wounds.gd: burns too).
##
## `--place=N` plays only the N-th place of a chamber run (`--run`), as hard as it is in the whole run and the bots' builds
## (`--grown`) grown for it.
## `--grown` gives the bots stronger staffs as the run goes on, as a person's grow (grown_builds.gd: the
## build drawn for each seat, one step at the run's start and one more as each boss falls), in place of the
## Armory's they would wear to the end: for whether a whole run can be finished. Such a run cannot be
## replayed.
##
## `--boosts=most_health:5000,power:3000` gives every wizard that much more of a stat, in basis points, as the tome's ranks
## do (`WizardBoosts`): what the top of an upgrade is worth late in a run.
##
## `--run=chambers` plays that run definition in place of the game's own (docs/milestones/chamber-runs.md):
## a chamber run ends at its last boss's portal home, and `PLAYTEST chambers` says at the end how its
## seconds went, by level, and how many of them were fights. In any run each boss's fight is told in
## numbers, and what each wizard was given before it (boss_tally.gd).
##
## **The long bench** (meta progression MP15; docs/milestones/meta-progression.md, "Balance: a first
## sketch"): `--runs=N` plays N runs one after another from a new save (a slot of its own,
## BENCH_PREFIX), the game going back to the hub after each as it does for players. In each hub before
## the errands the party spends the save's Runedust by a written strategy (bench/bots/bot_spend.gd, its
## data bench/bots/bot_spend.tres: islets raised, then blueprints, tome ranks, Armory ranks, boons and
## perks, cheapest first), P1 sending each act as the place menu does. Each run says its `BENCH run`
## line (tests/bots/meta_bench.gd: Runedust taken, blueprints found, folk rescued, deeds done, what the
## hub bought before it, its outcome and time) and the end how much of everything is owned
## (`BENCH owned`) and the pace measured (`BENCH pace`). `--minutes=M` (25 unless told) starts no run
## after M minutes of wall time (the lines say how many were played); `--farm` has the bots take the
## pile of Runedust first at a Rune Hollow's shrine (a farming party, answer 32), where they otherwise
## take an offer's first choice. Run it under the shared bench lock (tests/bots/README.md).
##
## **The measures** (docs/milestones/chamber-runs.md, "What the trial decides"): `--measure` measures the
## run (tests/bots/run_measures.gd) to its own end (`run_ended`, so a boss down does not end it), prints
## it (`PLAYTEST measures`) and saves it in MEASURES_DIR, which tests/bots/run_measures_report.gd puts in
## a table.
##
## `--profile` says where the wall time goes, every PROFILE_SECONDS game seconds (`PLAYTEST profile`): the
## wall seconds they took, and the milliseconds of them in the Tick's steps, its closes and Feel's parts
## (tests/benchmark/frame_parts.gd); what is left is the bots' own looking about, the physics and the engine.
##
## `--fail-on-errors` exits with 1 when an error was logged (`PLAYTEST error` lines) or a font drew a
## glyph in play that was not warmed (`PLAYTEST glyphs drawn in play`, core/base/glyph_warmup.gd: a
## glyph drawn in play writes the font's atlas as a separate render thread reads it), so a run, even
## headless, checks the separate render thread's safety, and on it (`--rendering-method mobile
## --render-thread separate`) that it logs none.

const BotScript := preload("res://bench/bots/bot.gd")
## The relic of `--braided`.
const BRAID: StringName = &"kindred_braid"
const StandstillScript := preload("res://tests/bots/standstill.gd")
const RoomTollScript := preload("res://tests/bots/room_toll.gd")
const WoundsScript := preload("res://tests/bots/wounds.gd")
const LastBlowsScript := preload("res://tests/bots/last_blows.gd")
const BossTallyScript := preload("res://tests/bots/boss_tally.gd")
const ErrorLogScript := preload("res://bench/error_log.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
const BuildsScript := preload("res://bench/bots/bot_builds.gd")
const FramePartsScript := preload("res://tests/benchmark/frame_parts.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SpendScript := preload("res://bench/bots/bot_spend.gd")
const BenchSaveScript := preload("res://tests/bots/bench_save.gd")
const MetaBenchScript := preload("res://tests/bots/meta_bench.gd")
const MeasuresScript := preload("res://tests/bots/run_measures.gd")
const FindsScript := preload("res://tests/bots/run_finds.gd")
const TallyScript := preload("res://gameplay/run/run_tally.gd")
## Where a measured run's record is saved (`--measure`).
const MEASURES_DIR: String = "user://run_measures"
## The bench's spending strategy (`--runs`; bench/bots/bot_spend.gd says it).
const SPEND: Resource = preload("res://bench/bots/bot_spend.tres")

const STUCK_TICKS: int = 600
const STUCK_MOVE: float = 24.0
## A bot stuck on is said again each time it stood this many ticks more, so a run that stands still
## does not look like one that hung (2026-12-24).
const STUCK_AGAIN: int = 3600
const LONG_FIGHT: float = 90.0
const DEFAULT_LIMIT: float = 1500.0
const PROFILE_SECONDS: int = 60
## Ticks with nothing told after which it is told where each bot is and what it wants.
const QUIET_TICKS: int = 3600
## Real seconds after which the profile is told all the same, so a game that all but stands still says why.
const PROFILE_REAL: float = 60.0
## Game seconds the bots are given in the hub to start the run.
const HUB_LIMIT: float = 60.0
## The bench's save slot (`--runs`): a slot of its own, never a player's.
const BENCH_PREFIX: String = "user://bench_meta_slot_"
## The acts one hub's spending makes at most.
const SPEND_MOST: int = 200
## Game seconds a run's end is given to bring the party back to the hub before the hub is asked again
## (and as many again before the bench stops).
const RETURN_LIMIT: float = 60.0
## The bench's default wall-clock budget, minutes (`--minutes`): no run starts after it.
const BENCH_MINUTES: float = 25.0

var _players: int = 4
var _seed: int = 11
var _limit: float = DEFAULT_LIMIT
## With `--profile`: what the wall time went to, and the clock at the last line (microseconds).
var _time_told: bool = false
var _parts: FramePartsScript = null
var _profiled_tick: int = 0
var _said_tick: int = 0
var _profiled_at: int = 0
var _shots: bool = false
var _sturdy: bool = false
## With `--sturdy=H`: the health each wizard has (0: its own).
var _sturdy_health: float = 0.0
## With `--sturdy-until=<place>`: the place they are kept up to (empty: to the end), whether they are there, and
## by seat the most health each has of its own.
var _sturdy_until: StringName = &""
var _let_go: bool = false
var _own_health: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _grown: bool = false
## `--braided`: each wears BRAID, and whether they do in this run.
var _braided: bool = false
var _braids_on: bool = false
## Which boss the bots' builds are grown for so far (`--grown`).
var _grown_for: int = 0
## `--boosts`: basis points by the wizard's stat, and whether this run's wizards have them.
var _boosts: Dictionary[StringName, int] = {}
var _boosted: bool = false
var _direct: bool = false
var _near_shops: bool = false
## `--biomes=N`: how many of its listed biomes the run's world holds (0: as the run says).
var _biomes: int = 0
## `--pocket` (open-world OW13): P1 uses a rift shard in the first calm room of the run past the start,
## opening a pocket world; its opening, its rooms and its close are logged with their game times.
var _pocket: bool = false
var _pocket_used: bool = false
var _pocket_opened_at: int = -1
## `--run=<id>`: the run definition played (empty: the game's own).
var _run_id: StringName = &""
## `--place=N`: only that place (from 1) of the chamber run is played (0: all of it).
var _place: int = 0
## By level of a chamber run: ticks in a fight under way, and ticks in all.
var _fight_ticks: PackedInt32Array = PackedInt32Array()
var _level_ticks: PackedInt32Array = PackedInt32Array()
var _build: bool = false
var _plain: bool = false
## `--pick=a,b,...`: the starter build each bot picks at the Armory, by seat (none: the default).
var _picks: Array[StringName] = []
var _bag_had: Array[StringName] = []
var _built: bool = false
var _split: int = SplitScreenSetting.DYNAMIC
var _bots: Array[BotScript] = []
var _flow: Node
var _events: EventBus
var _log: Logger = ErrorLogScript.new()
var _ticks: int = 0
var _ended: int = -1
var _last_at: Array[Vector2] = []
var _last_tick: PackedInt32Array = PackedInt32Array()
var _stuck_said: Array[Vector2] = []
## Since which tick each bot has stood where it stands.
var _still_since: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _standstill := StandstillScript.new()
var _started_at: Dictionary = {}
var _long_said: Dictionary = {}
var _kinds_shot: Dictionary = {}
var _reward_shot: bool = false
var _intro_page: int = -1
var _intro_wait: int = 0
var _cleared: int = 0
var _boss_cleared: bool = false
var _fights: int = 0
var _downs: int = 0
var _bosses := BossTallyScript.new()
var _blows := LastBlowsScript.new()
var _toll := RoomTollScript.new()
var _wounds := WoundsScript.new()
## The tick the party last entered a boss's room.
var _boss_from: int = 0
## By seat: the offers it picked from (a chest, a shrine; `reward_taken`).
var _picked: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## True once the run from the stone entered its start room, and the tick it did.
var _run_started: bool = false
## The actor ids open as the run began (-1: not yet), and the most open and in play since (`_count_ids`).
var _ids_start: int = -1
var _ids_most: int = 0
var _ids_play_most: int = 0
var _run_tick: int = 0
var _downs_by: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _shot_queue: Array[String] = []
var _every: int = 0
var _audio: Node
var _sounds_seen: int = 0
var _doubles: Dictionary = {}
var _sound_counts: Dictionary = {}
var _hits_now: Dictionary = {}
## The tick a hit was last counted on (a frame a tick: `--fixed-fps 60`).
var _hits_tick: int = -1
var _hit_twice: Dictionary = {}
## The heals the bots' spells landed: by seat, health given to a teammate (itself too), to the
## world's bodies (a prop: `Actors.TEAM_WORLD`) and to a foe, and how many heals each.
var _healed_mates: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _healed_foes: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _healed_world: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _heals: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## `--fail-on-errors`: the run fails (exit 1) when the engine logged an error on the way (the render
## thread's check, 2026-11-22: a whole biome played on a separate render thread logs none).
var _fail_on_errors: bool = false
## The long bench (`--runs=N`, meta progression MP15): N runs from a new save, spending between them.
var _bench: bool = false
var _runs: int = 1
var _minutes: float = BENCH_MINUTES
var _farm: bool = false
var _save: BenchSaveScript = null
var _spend: SpendScript = null
var _tally: MetaBenchScript = null
## `--measure`: the run's measures (null without it).
var _measures: MeasuresScript = null
## What the run gave, by source and place (`--measure`).
var _finds := FindsScript.new()
## When the run's bosses fell, as the run's line says them ("412 s").
var _boss_times: Array[String] = []


func _init() -> void:
	pin_room = false
	# Watched on a display, and its render-thread check needs the frames drawn.
	draw_between = true


func take() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--players="):
			_players = clampi(arg.trim_prefix("--players=").to_int(), 1, 4)
		elif arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--limit="):
			_limit = arg.trim_prefix("--limit=").to_float()
		elif arg.begins_with("--biomes="):
			_biomes = arg.trim_prefix("--biomes=").to_int()
		elif arg == "--shots":
			_shots = DisplayServer.get_name() != "headless"
		elif arg.begins_with("--every="):
			_every = arg.trim_prefix("--every=").to_int() * 60
		elif arg == "--sturdy":
			_sturdy = true
		elif arg.begins_with("--sturdy="):
			_sturdy = true
			_sturdy_health = arg.trim_prefix("--sturdy=").to_float()
		elif arg.begins_with("--sturdy-until="):
			_sturdy = true
			_sturdy_until = StringName(arg.trim_prefix("--sturdy-until="))
		elif arg == "--grown":
			_grown = true
		elif arg == "--direct":
			_direct = true
		elif arg == "--braided":
			_braided = true
		elif arg.begins_with("--boosts="):
			for boost: String in arg.trim_prefix("--boosts=").split(",", false):
				_boosts[StringName(boost.get_slice(":", 0))] = boost.get_slice(":", 1).to_int()
		elif arg == "--near-shops":
			_near_shops = true
		elif arg == "--pocket":
			_pocket = true
		elif arg == "--fail-on-errors":
			_fail_on_errors = true
		elif arg == "--build":
			_build = true
		elif arg == "--plain":
			_plain = true
		elif arg.begins_with("--pick="):
			for id: String in arg.trim_prefix("--pick=").split(","):
				_picks.append(StringName(id))
		elif arg == "--split=equal":
			_split = SplitScreenSetting.EQUAL
		elif arg.begins_with("--run="):
			_run_id = StringName(arg.trim_prefix("--run="))
		elif arg.begins_with("--place="):
			_place = arg.trim_prefix("--place=").to_int()
		elif arg.begins_with("--runs="):
			_bench = true
			_runs = maxi(arg.trim_prefix("--runs=").to_int(), 1)
		elif arg.begins_with("--minutes="):
			_minutes = arg.trim_prefix("--minutes=").to_float()
		elif arg == "--profile":
			_time_told = true
		elif arg == "--farm":
			_farm = true
		elif arg == "--measure":
			_measures = MeasuresScript.new()
	_flow = root.get_node("Flow")
	for stat: StringName in _boosts:
		if not WizardSection.STATS.has(stat):
			fail("--boosts: no stat '%s' (%s)" % [stat, ", ".join(WizardSection.STATS)])
			return
	if _place > 0 and _run_id == &"":
		fail("--place needs the --run it is a place of")
		return
	if _run_id != &"":
		if root.get_node("Registry").call("get_resource", &"runs", _run_id) == null:
			fail("no run '%s' in content/runs" % _run_id)
			return
		if _place > 0:
			var places: int = (root.get_node("Registry").call("get_resource", &"runs", _run_id) as RunDefinition).chambers.size()
			if _place > places:
				fail("--place=%d: run '%s' has %d places of chambers" % [_place, _run_id, places])
				return
			_run_id = _one_place(root.get_node("Registry"), _run_id, _place)
		_flow.set(&"run_id_to_play", _run_id)
	_events = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	var feel: Node = root.get_node_or_null("Feel")
	if feel != null:
		feel.call("set_split_mode", _split)
	if _biomes > 0:
		var crypt := root.get_node("Registry").call(&"get_resource", &"runs", &"crypt") as RunDefinition
		crypt.world.biomes_held = _biomes
	OS.add_logger(_log)
	_audio = root.get_node_or_null("Audio")
	for index in _players:
		var bot := BotScript.new()
		bot.direct = _direct
		bot.near_shops = _near_shops
		bot.dust_first = _farm
		if not bot.join(index, BotScript.Mode.FIGHTER, input, _flow):
			fail("bot %d could not join" % (index + 1))
			return
		if not _bench:
			# The hub's errand, planned before the hub starts (the bench plans it after its spending).
			_plan_errand(bot)
		_bots.append(bot)
		_last_at.append(Vector2.INF)
		_last_tick.append(0)
	_events.connect("room_entered", _on_room_entered)
	_events.connect("room_cleared", _on_room_cleared)
	_events.connect("player_downed", func(p: int) -> void: _downs += 1; _downs_by[clampi(p, 0, 3)] += 1; _say("downed P%d" % (p + 1)); _blows.down(p))
	_events.connect("player_revived", func(p: int, r: int) -> void: _say("revived P%d by P%d" % [p + 1, r + 1]))
	_events.connect("run_ended", func(victory: bool) -> void: _say("run ended, victory %s, at %.0f game s" % [victory, float(_ticks - _run_tick) / 60.0]); _ended = 1 if victory else 0)
	_events.connect("rewards_waiting_changed", _on_rewards)
	_events.connect("reward_taken", func(seat: int, _offer: int, _choice: int, _view: Dictionary) -> void: _picked[seat] += 1)
	_events.connect("pocket_opened", func(source: int, _at: Vector2) -> void: _pocket_opened_at = _ticks; _say("pocket opened (source %d)" % source); _queue_shot("pocket_opened"))
	_events.connect("pocket_closed", func(source: int, _area: Rect2) -> void: _say("pocket closed (source %d), open %.1f game s" % [source, float(_ticks - _pocket_opened_at) / 60.0]))
	_events.connect("hit_landed", _on_hit_landed)
	_blows.hear(_events, func() -> int: return _ticks, root.get_node("Actors") as LastBlowsScript.ActorsScript)
	var actors := root.get_node("Actors") as WoundsScript.ActorsScript
	_wounds.hear(_events, actors)
	_toll.hear(_events, _wounds)
	_bosses.hear(_events, actors, _wounds)
	_events.connect("boss_intro_opened", func(_a: int, _n: String, _l: String, _i: Resource, page: int, _f: bool) -> void: _intro_page = page; _intro_wait = 150; _queue_shot("boss_intro"))
	_events.connect("boss_intro_paged", func(page: int) -> void: _intro_page = page; _intro_wait = 90)
	_events.connect("boss_intro_closed", func(_a: int) -> void: _intro_page = -1)
	if _measures != null:
		_measures.hear(_events, _seat_playing)
		_measures.look = _party_now
		_finds.hear(_events, _seat_playing)
	if not _plain and not _build and not _bench:
		_bag_had = BuildsScript.stock(_flow)
	if _bench and not _new_save():
		return
	var frames: Node = root.get_node("Frames")
	frames.call("record", &"hub_requested", 0, _seed)
	print("PLAYTEST start in the hub: %d players, replay seed %d, split %d" % [_players, _seed, _split])
	var started_ms: int = Time.get_ticks_msec()
	var played: int = 0
	for index in _runs:
		if index > 0 and float(Time.get_ticks_msec() - started_ms) / 60000.0 >= _minutes:
			print("BENCH stopped after %d runs: past %.0f minutes of wall time" % [played, _minutes])
			break
		_begin_run()
		if _bench:
			await _spend_at_hub()
			for bot in _bots:
				_plan_errand(bot)
		await _play_hub()
		await _play_run()
		played += 1
		_say_result()
		if _measures != null:
			_say_measures()
		if not _bench:
			continue
		var seconds: float = float(_ticks - _run_tick) / 60.0 if _run_started else 0.0
		# Back in the hub, the run's line is told (`meta_told`: at its end, or for a run left, at the
		# hub's start) and the hub's meta is the one after it.
		var back: bool = await _back_in_hub(frames, index + 1)
		print(_tally.run_line(index + 1, _outcome(), seconds, _cleared, _fights, _boss_times))
		if not back:
			print("BENCH stopped after %d runs: the hub did not stand again" % played)
			break
	if _bench:
		var registry: Node = root.get_node("Registry")
		for line: String in _tally.owned_lines(registry):
			print(line)
		for line: String in _tally.pace_lines(registry, float(Time.get_ticks_msec() - started_ms) / 1000.0):
			print(line)
	_say_totals()
	OS.remove_logger(_log)
	for bot in _bots:
		bot.leave()
	if not _plain and not _build and not _bench:
		_flow.set(&"play_bag", _bag_had)
	if _bench:
		_save.delete()
	var unwarmed: PackedStringArray = GlyphWarmup.drawn_since_warm()
	for line: String in unwarmed:
		print("PLAYTEST glyphs drawn in play: " + line)
	var errors: int = _log.call("get_lines").size()
	if _fail_on_errors and errors + unwarmed.size() > 0:
		fail("%d engine errors logged (PLAYTEST error lines), %d font sizes drew glyphs in play (PLAYTEST glyphs lines: list them in GlyphWarmup)" % [errors, unwarmed.size()])


## A bot's hub errand (bench/bots/bot_hub.gd): a drawn build for the whole team (none with `--plain`
## or `--build`, nor in the bench: it plays the Armory's builds, with the rank cards it bought, as a
## player can), its Armory pick, P1 starts; a fighter again (the bench holds it an idler in the hub
## while it spends).
func _plan_errand(bot: BotScript) -> void:
	bot.mode = BotScript.Mode.FIGHTER
	bot.plan_hub(0 if _plain or _build or _bench else _players, bot.player == 0, _picks[bot.player] if bot.player < _picks.size() else &"")


## The bench's new save (`--runs`): a slot of its own made anew (BENCH_PREFIX, never a player's),
## chosen for the save keeper (the one writer) and Run (which reads it at each hub's start), as the
## save picker chooses one; its meta heard (`meta_bench.gd`). False (failed) without them.
func _new_save() -> bool:
	if not need(["Hud", "Run", "Registry"]):
		return false
	_save = BenchSaveScript.new()
	var why: String = _save.open(root, BENCH_PREFIX)
	if why != "":
		fail(why)
		return false
	_spend = SPEND
	_tally = MetaBenchScript.new()
	_tally.hear(_events)
	_events.connect("dust_taken", func(seat: int, amount: int) -> void: _say("P%d took %d Runedust" % [seat + 1, amount]))
	_events.connect("blueprint_kept", func(seat: int, id: StringName) -> void: _say("P%d kept the blueprint of %s" % [seat + 1, id]))
	_events.connect("folk_rescued", func(seat: int, id: StringName) -> void: _say("P%d rescued %s" % [seat + 1, id]))
	_events.connect("deed_done", func(id: StringName) -> void: _say("deed done: %s" % id))
	print("BENCH a new save, %d runs at most in %.0f minutes, %d players%s; spending at %s" % [_runs, _minutes, _players, ", farming (the pile first at a shrine)" if _farm else "", ", ".join(_spend.order)])
	return true


## A run's counts start again (the bench plays several in one go).
func _begin_run() -> void:
	_ended = -1
	_run_started = false
	_ids_start = -1
	_ids_most = 0
	_ids_play_most = 0
	_run_tick = _ticks
	_cleared = 0
	_fights = 0
	_boss_cleared = false
	_built = false
	_pocket_used = false
	_intro_page = -1
	_started_at.clear()
	_long_said.clear()
	_boss_times.clear()
	_toll.clear()
	_let_go = false
	_braids_on = false
	_grown_for = 0
	_boosted = false
	if _bench:
		_tally.begin_run()


## After run `index` (from 1): the party back in the hub (the game goes back by itself, a run lost
## or won through the last gate; a run that ran out of time, or a world won with no last gate walked
## into, is left as a quit is: the hub asked again). The bots stand still as idlers meanwhile. False
## when the hub never stood.
func _back_in_hub(frames: Node, index: int) -> bool:
	for bot in _bots:
		bot.mode = BotScript.Mode.IDLER
	if _bench:
		_tally.meta = null
	var waited: int = 0
	# A run out of time is left at once; one that ended is given RETURN_LIMIT to come back by itself.
	var leave_at: int = 1 if _ended < 0 and _flow.get("mode") == _flow.get("MODE_RUN") else int(RETURN_LIMIT * 60.0)
	while not _hub_stands():
		await process_frame
		_ticks += 1
		waited += 1
		if waited == leave_at:
			# As a quit to the main menu and Play again: the run stopped, the hub asked for anew.
			_say("not back in the hub after %.1f game s: the run left, the hub asked again" % (float(waited) / 60.0))
			_flow.call("stop_run")
			frames.call("record", &"hub_requested", 0, _seed + index)
		elif waited >= int(RETURN_LIMIT * 120.0):
			return false
	return true


## Whether the hub stands with P1's wizard in it, and (the bench) the hub's meta told.
func _hub_stands() -> bool:
	return _flow.get("mode") == _flow.get("MODE_HUB") and _flow.call("get_wizard", 0) != null and (not _bench or _tally.meta != null)


## The bench's spending (`bot_spend.gd`, `bot_spend.tres`): while the policy names an act with the hub's
## meta now, P1 sends it as the place menu does, and the next is asked once the act came back (and, done,
## the hub's meta changed). Stops at a refusal (said at the end) or SPEND_MOST acts.
func _spend_at_hub() -> void:
	_tally.begin_hub()
	var registry: Node = root.get_node("Registry")
	for act in SPEND_MOST:
		var next: Dictionary = _spend.pick(_tally.meta, registry)
		if next.is_empty():
			return
		var why: String = await _save.act(next, _next_frame)
		_tally.act_done(next["place"], next["row"], why, int(next["price"]))
		if why != "":
			return


func _next_frame() -> void:
	await process_frame
	_ticks += 1


## The hub: each bot plays its errand and P1 starts the run from the stone, within HUB_LIMIT game s.
func _play_hub() -> void:
	var premade_shot: bool = false
	var hub_from: int = _ticks
	while not _run_started and float(_ticks - hub_from) / 60.0 < HUB_LIMIT:
		await process_frame
		_ticks += 1
		# In the hub: a shot as a premade staff is put on a hand (the cheat code gave it) and one as the
		# party stands in the rune circle.
		for bot in _bots:
			var wizard := _flow.call("get_wizard", bot.player) as Actor
			var premade: StaffItem = BuildsScript.premade_of(bot.build)
			if not premade_shot and premade != null and BotScript.HubScript.holds_premade(wizard, premade):
				premade_shot = true
				_say("P%d holds the premade %s, from the cheat code" % [bot.player + 1, premade.id])
				_queue_shot("hub_premade")
		if bool(_flow.call("is_stone_lit")) and not _kinds_shot.has(&"rune_circle"):
			_kinds_shot[&"rune_circle"] = true
			_say("the party stands in the lit rune circle")
			_queue_shot("hub_circle")
		await _take_shots()
	var tick: Node = root.get_node("Tick")
	if not _run_started:
		_say("the run never started from the hub's stone")
		_ended = 0
	else:
		_say("the run started from the hub's stone, run seed %d" % int(tick.get("sim").get("run_seed")))


## The run, until its end, the party back in the hub, or `--limit` game s of it.
func _play_run() -> void:
	if not _run_started:
		return
	while _ended < 0 and float(_ticks - _run_tick) / 60.0 < _limit:
		await process_frame
		_ticks += 1
		if _flow.get("mode") != _flow.get("MODE_RUN"):
			_say("back in the hub")
			_ended = 1 if _boss_cleared else 0
			break
		if _measures != null and not (root.get_node("Tick").get("sim") as Sim).is_stopped():
			_measures.step(_rooms_of_wizards())
			_finds.step(_rooms_of_wizards(), _coins_now())
		if _time_told:
			_say_profile()
		_count_ids()
		_watch()
		_listen()
		if _pocket and not _pocket_used:
			_use_shard()
		for line: String in _blows.told():
			_say(line)
		if _grown:
			_grow()
		if _braided:
			_wear_braids()
		if not _boosts.is_empty():
			_boost()
		var map: BiomeMap = (_flow.get("biome") as BiomeWorld).map
		_wounds.step(_wizards())
		if map != null:
			_toll.step(_rooms_of_wizards(), map)
		if _intro_page < 0:
			_bosses.step()
		if map != null and _sturdy and not _let_go and _ticks % 30 == 0:
			_keep_up(map)
		if _intro_page >= 0:
			_intro_wait -= 1
			if _intro_wait == 0:
				_events.emit_signal("boss_intro_next_requested", 0, _intro_page)
				_intro_wait = 90
		if _shots and _every > 0 and _ticks % _every == 0:
			_queue_shot("t%04d" % (_ticks / 60))
		await _take_shots()


## `--sturdy`: every standing wizard is healed, up to the place `--sturdy-until` names.
func _keep_up(map: BiomeMap) -> void:
	if _sturdy_until != &"" and _sturdy_until != map.biome and not map.biome_ids.has(_sturdy_until):
		fail("--sturdy-until: this run has no place '%s' (it has %s)" % [_sturdy_until, map.biome_ids])
		return
	var there: bool = false
	for room in _rooms_of_wizards():
		there = there or (_sturdy_until != &"" and room >= 0 and room < map.rooms() and map.biome_id_of(room) == _sturdy_until)
	for index in _bots.size():
		var wizard := _flow.call("get_wizard", index) as Actor
		if wizard == null or wizard.health == null:
			continue
		if wizard.health.max_health < _sturdy_health:
			_own_health[index] = wizard.health.max_health
			wizard.health.rescale(_sturdy_health)
		if there and _own_health[index] > 0.0:
			wizard.health.rescale(_own_health[index])
		if not wizard.is_down():
			wizard.health.heal(wizard.health.max_health)
	if there:
		_let_go = true
		var own: Array = _wizards().map(func(wizard: Actor) -> float: return wizard.health.max_health if wizard != null and wizard.health != null else 0.0)
		_say("in the %s: from here each on its own health, %s" % [_sturdy_until, own])


## The profile's line, each PROFILE_SECONDS game seconds or PROFILE_REAL real ones (`--profile`).
func _say_profile() -> void:
	if _parts == null:
		_parts = FramePartsScript.new(root)
		_profiled_at = Time.get_ticks_usec()
		_profiled_tick = _ticks
	elif _ticks - _profiled_tick >= PROFILE_SECONDS * 60 or float(Time.get_ticks_usec() - _profiled_at) / 1000000.0 > PROFILE_REAL:
		var now: int = Time.get_ticks_usec()
		_say("profile: %.1f game s took %.1f s; ms of them: %s" % [float(_ticks - _profiled_tick) / 60.0, float(now - _profiled_at) / 1000000.0, _parts.take()])
		_profiled_at = now
		_profiled_tick = _ticks


## The actor ids open and in play now, for the result's `PLAYTEST actor ids` line.
func _count_ids() -> void:
	var actors: ActorsScript = _flow.get("actors") as ActorsScript
	if actors == null:
		return
	if _ids_start < 0:
		_ids_start = actors.open_count()
	_ids_most = maxi(_ids_most, actors.open_count())
	_ids_play_most = maxi(_ids_play_most, actors.open_count() - actors.dormant_count())


## The screenshots queued (`--shots`), saved.
func _take_shots() -> void:
	while not _shot_queue.is_empty():
		var what: String = _shot_queue.pop_front()
		save(await grab(), "playtest_%d_%d%s_%s" % [_seed, _players, "e" if _split == SplitScreenSetting.EQUAL else "", what])


## The run's outcome as the result line says it.
func _outcome() -> String:
	return "WON" if _ended == 1 else ("LOST" if _ended == 0 else "TIMEOUT")


## The run's `PLAYTEST RESULT` line, its builds at the end, and the rooms left of a run out of time.
func _say_result() -> void:
	var world: BiomeWorld = _flow.get("biome") as BiomeWorld
	var map: BiomeMap = world.map if world != null else null
	print("PLAYTEST RESULT: %s, %d players, seed %d: %d of %d fights cleared, %d downs, %.0f game s, errors %d" % [
		_outcome(), _players, _seed, _cleared, _fights, _downs, float(_ticks) / 60.0, _log.call("get_lines").size()])
	print("PLAYTEST actor ids: %d open at the run's start, %d at the most, %d in play at the most, of %d" % [_ids_start, _ids_most, _ids_play_most, ActorsScript.ACTORS])
	_say_builds("at the end")
	for line in _toll.lines():
		_say(line)
	var lost_to: String = _bosses.down(float(_ticks - _boss_from) / 60.0)
	if lost_to != "":
		_say("not beaten: " + lost_to)
		for line in _bosses.phase_lines():
			_say(line)
	for level in _level_ticks.size():
		if _level_ticks[level] > 0:
			print("PLAYTEST chambers: level %d, %.0f s, %.0f of them fighting" % [level + 1, float(_level_ticks[level]) / 60.0, float(_fight_ticks[level]) / 60.0])
	if _ended < 0 and map != null and _flow.get("mode") == _flow.get("MODE_RUN"):
		var life: RoomLife = _flow.get("life") as RoomLife
		for room in map.rooms():
			print("PLAYTEST left: room %d %s %s flags %d" % [room, map.room_templates[room], map.room_kinds[room], life.flags[room] if room < life.flags.size() else -1])


## The seat actor `actor` is played by (its wizard's, or a body it drives), -1 for none.
func _seat_playing(actor: int) -> int:
	var actors: ActorsScript = _flow.get("actors") as ActorsScript
	if actors == null or actor < 0:
		return -1
	var home: int = actors.home_seat_of(actor)
	return home if home >= 0 else actors.seat_of(actor)


## By seat, the room (or bridge) its wizard stands or lies in, -1 with no wizard.
func _rooms_of_wizards() -> PackedInt32Array:
	var rooms := PackedInt32Array()
	for index in _bots.size():
		var wizard := _flow.call("get_wizard", index) as Actor
		rooms.append(wizard.room if wizard != null else -1)
	return rooms


## The party's coins, and its health of its most (0 to 1), a wizard on average (the measures' `look`).
func _party_now() -> Dictionary:
	var rewards: Node = root.get_node_or_null("Rewards")
	var coins: float = 0.0
	var health: float = 0.0
	for bot in _bots:
		var wizard := _flow.call("get_wizard", bot.player) as Actor
		coins += float(rewards.call("coins_of", bot.player)) if rewards != null else 0.0
		if wizard != null and wizard.health != null:
			health += wizard.health.health / maxf(wizard.health.max_health, 1.0)
	return {"coins": coins / float(_bots.size()), "health": health / float(_bots.size())}


## Each bot's coins.
func _coins_now() -> PackedInt32Array:
	var rewards: Node = root.get_node_or_null("Rewards")
	var out := PackedInt32Array()
	for bot in _bots:
		out.append(int(rewards.call("coins_of", bot.player)) if rewards != null else 0)
	return out


## The run's measures (`--measure`): said as JSON, checked against the run's tally, and saved.
func _say_measures() -> void:
	if not _run_started:
		fail("no run to measure: it never started")
		return
	var tally: TallyScript = root.get_node("Run").get("tally") as TallyScript
	if _run_id != &"" and tally.run_id != _run_id:
		fail("the run '%s' was asked for, but '%s' was played" % [_run_id, tally.run_id])
		return
	var bots: String = ("direct" if _direct else "explore") + ("-sturdy" if _sturdy else "") + ("-to-%s" % _sturdy_until if _sturdy_until != &"" else "") + ("-braided" if _braided else "")
	var record: Dictionary = _measures.record(tally, _players, bots)
	# The seed asked for: with the bots it is what makes the run the same again (it deals the run's own).
	record["replay_seed"] = _seed
	record["finds"] = _finds.places.duplicate(true)
	print("PLAYTEST measures: " + JSON.stringify(record))
	var why: String = _measures.mismatch(tally)
	if why != "":
		print("PLAYTEST measures differ from the run's tally: " + why)
	DirAccess.make_dir_recursive_absolute(MEASURES_DIR)
	var path: String = "%s/%s_%s_%d_%d.json" % [MEASURES_DIR, record["run"], bots, _players, record["seed"]]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		fail("the measures could not be saved at %s" % path)
		return
	file.store_string(JSON.stringify(record))


## The lines over every run played: the sounds, the downs by bot, a body hit twice, a doubled sound,
## the heals and every error logged.
func _say_totals() -> void:
	var counts: Array = []
	for id: StringName in _sound_counts:
		counts.append("%s %d" % [id, _sound_counts[id]])
	print("PLAYTEST sounds: " + ", ".join(counts))
	var by: Array[String] = []
	for seat in _bots.size():
		by.append("P%d %d" % [seat + 1, _downs_by[seat]])
	print("PLAYTEST downs: " + ", ".join(by))
	for what: String in _hit_twice:
		print("PLAYTEST one body hit twice in a frame by one caster's card: %s, %d times" % [what, _hit_twice[what]])
	for id: StringName in _doubles:
		print("PLAYTEST doubled sound: %s, %d times two or more at one place in one frame" % [id, _doubles[id]])
	for seat in _bots.size():
		if _heals[seat] > 0:
			print("PLAYTEST heals: P%d healed %d times, %.0f health to teammates, %.0f to props, %.0f to foes" % [seat + 1, _heals[seat], _healed_mates[seat], _healed_world[seat], _healed_foes[seat]])
	for line: String in _log.call("get_lines"):
		print("PLAYTEST error: " + line)


## A `PLAYTEST builds` line a bot (run loop RL9b): what its shopping did (`bot_shop.gd`: takes, buys,
## merges, sales sent) and how its build grew (card levels above the first, relics), with its coins.
func _say_builds(when: String) -> void:
	var rewards: Node = root.get_node_or_null("Rewards")
	for bot in _bots:
		var wizard := _flow.call("get_wizard", bot.player) as Actor
		var grown: Dictionary = BotScript.ShopScript.growth_of(wizard)
		var coins: int = int(rewards.call("coins_of", bot.player)) if rewards != null else 0
		_say("builds %s: P%d picked %d rewards, took %d, bought %d, rerolled %d, merged %d, sold %d, gathered %d, healed at %d pools; levels %d, relics %d, coins %d" % [when, bot.player + 1, _picked[bot.player], bot.shop.takes, bot.shop.buys, bot.shop.altar_rerolls, bot.shop.merges, bot.shop.sales, bot.shop.gathers, bot.shop.heals, int(grown["levels"]), int(grown["relics"]), coins])


## The run `run_id` with its place `place` alone, as hard as in the whole run (its foes' health, how hard they hit, its
## elites), put in the registry: its id. (What goes by the depth in the run is shallower:
## an elite's staffs, and the foes with a `min_depth`, which its first two rows have none of.)
static func _one_place(registry: Node, run_id: StringName, place: int) -> StringName:
	var made: RunDefinition = (registry.call("get_resource", &"runs", run_id) as RunDefinition).copied()
	made.id = StringName("%s_place_%d" % [run_id, place])
	var before: int = 0
	for at in place - 1:
		before += made.chambers[at].rows
	var level: ChamberRules = made.chambers[place - 1]
	made.chambers = [level] as Array[ChamberRules]
	var curve: ScaleCurve = made.scaling.per_depth
	var first: float = curve.at(float(before) / level.rules.scale_depth)
	made.scaling.per_depth = ScaleCurve.make(first, first + curve.end - curve.start)
	level.rules.elite_depth = maxi(level.rules.elite_depth - before, 0) if level.rules.elite_depth >= 0 else -1
	made.scaling.per_place = made.scaling.per_place.slice(place - 1, place)
	registry.call("add", &"runs", made)
	return made.id


## `--grown`: every bot's build as it is by the next boss, once a boss (between two ticks, never in one).
func _grow() -> void:
	var wanted: int = mini(_boss_times.size() + maxi(_place, 1), GrownScript.STEPS)
	if not _run_started or _grown_for >= wanted:
		return
	_grown_for = wanted
	for bot in _bots:
		if bot.build.is_empty():
			bot.draw(_bots.size())
		var held: bool = GrownScript.grow(_flow.call("get_wizard", bot.player) as Actor, bot.build, _grown_for)
		_say("P%d holds %s%s, grown for boss %d" % [bot.player + 1, "" if held else "NOT ", bot.build.get("name", "no build"), _grown_for])


## `--boosts`, once a run (between two ticks, as `_grow`).
func _boost() -> void:
	if not _run_started or _boosted:
		return
	_boosted = true
	for bot in _bots:
		var wizard := _flow.call("get_wizard", bot.player) as Actor
		WizardBoosts.apply(wizard, {} as Dictionary[StringName, int], _boosts)
		_say("P%d has %d health, %s" % [bot.player + 1, roundi(wizard.health.max_health), _boosts])


## `--braided`: a braid on each wizard, once a run (between two ticks, as `_grow`).
func _wear_braids() -> void:
	if not _run_started or _braids_on:
		return
	_braids_on = true
	for wizard in _wizards():
		wizard.inventory.give_relics([BRAID])
		_say("P%d wears a braid: %s" % [wizard.seat() + 1, wizard.inventory.wear_relic(0, BRAID) == Inventory.Refusal.NONE])


## The bots' wizards, by seat.
func _wizards() -> Array[Actor]:
	var out: Array[Actor] = []
	for bot in _bots:
		out.append(_flow.call("get_wizard", bot.player) as Actor)
	return out


## `--pocket`: P1 uses a rift shard (as the player controller says it, `pocket_open_requested`) once it
## stands in a calm room of the world past the start room (open-world OW13).
func _use_shard() -> void:
	var wizard := _flow.call("get_wizard", 0) as Actor
	var biome: BiomeWorld = _flow.get("biome") as BiomeWorld
	var life: RoomLife = _flow.get("life") as RoomLife
	if wizard == null or wizard.is_down() or biome == null or biome.map == null or life == null:
		return
	var room: int = wizard.room
	if room <= 0 or room >= biome.map.rooms() or biome.map.pocket_of(room) >= 0 or not MapTeleport.calm(room, life) or not life.has(room, RoomLife.CLEARED):
		return
	_pocket_used = true
	_say("P1 uses a rift shard in room %d" % room)
	_events.emit_signal("pocket_open_requested", wizard.id, wizard.place(), &"curio", &"rift_shard")


## A report line, with the game time.
func _say(text: String) -> void:
	_said_tick = _ticks
	print("PLAYTEST %.1f: %s" % [float(_ticks) / 60.0, text])


## A screenshot `what` saved after this frame (with `--shots`).
func _queue_shot(what: String) -> void:
	if _shots:
		_shot_queue.append(what)


func _on_room_entered(_room_id: StringName, room: int) -> void:
	var biome: BiomeWorld = _flow.get("biome") as BiomeWorld
	var map: BiomeMap = biome.map if biome != null and _flow.get("mode") == _flow.get("MODE_RUN") else null
	if map == null or room < 0 or room >= map.rooms():
		return
	var kind: StringName = map.room_kinds[room]
	var life: RoomLife = _flow.get("life") as RoomLife
	if life.fights[room].has_enemies():
		_fights = 0
		for r in map.rooms():
			if life.fights[r].has_enemies():
				_fights += 1
	if room == 0 and not _run_started:
		_run_started = true
		_run_tick = _ticks
		_bosses.begin(_wizards())
	_say("entered room %d (%s, %s)" % [room, map.room_templates[room], kind])
	if room == 0 and not _plain and not _built:
		_built = true
		for index in _bots.size():
			if _build:
				_bots[index].build_random(2026 + index)
				_say("P%d built %s" % [index + 1, _bots[index].built_cards])
			else:
				# Built in the hub, but the run takes the Armory's build it picked, else the default (run
				# loop RL8, RL9b): it says whether it holds it.
				var bot: BotScript = _bots[index]
				var pick: StringName = _picks[index] if index < _picks.size() else &""
				var carried: bool = bot.holds_starter(_flow.call("get_wizard", index) as Actor, pick)
				_say("P%d holds %s%s" % [index + 1, "" if carried else "NOT ", "the default starter build" if pick == &"" else "the %s it picked" % pick])
	if _is_boss(room) and not _started_at.has(room):
		_say_builds("at the boss")
		_boss_from = _ticks
		for line: String in _bosses.enter(_wizards()):
			_say(line)
	_started_at[room] = _ticks
	if not _kinds_shot.has(kind):
		_kinds_shot[kind] = true
		_queue_shot("room_%s_%s" % [kind, map.room_templates[room]])


## True when room `room` is a boss's, as the world's own bosses say (`WorldBosses`).
func _is_boss(room: int) -> bool:
	return (_flow.get("world_joins") as WorldJoins).bosses.is_boss(room)


func _on_room_cleared(_room_id: StringName, room: int) -> void:
	var life: RoomLife = _flow.get("life") as RoomLife
	if _flow.get("mode") != _flow.get("MODE_RUN") or life == null or room < 0 or room >= life.fights.size() or not life.fights[room].has_enemies():
		return
	_cleared += 1
	var map: BiomeMap = (_flow.get("biome") as BiomeWorld).map
	if map != null and _is_boss(room):
		# A world of several biomes (open-world OW11b) is won once every biome's boss is down.
		var joins: WorldJoins = _flow.get("world_joins") as WorldJoins
		_say("boss of biome %d down at %.0f game s" % [map.biome_of(room), float(_ticks - _run_tick) / 60.0])
		_say(_bosses.down(float(_ticks - int(_started_at.get(room, _ticks))) / 60.0))
		for line in _bosses.phase_lines():
			_say(line)
		_boss_times.append("%.0f s" % (float(_ticks - _run_tick) / 60.0))
		if map is ChamberMap:
			# A chamber run ends through its last boss's portal home (`run_ended`).
			_boss_cleared = (map as ChamberMap).is_end(room)
		elif joins == null or joins.joins() == 0:
			_boss_cleared = true
			# The bench and a measured run play on to the run's end (`run_ended`): what the boss dropped
			# is gathered and the run's line told, and a run may go on past a boss.
			if not _bench and _measures == null:
				_ended = 1
		elif joins.bosses.all_down(life):
			# A world's run ends through the last gate (open-world OW12): the bots walk into it and
			# the run's end (`run_ended`) ends the playtest.
			_boss_cleared = true
			_say("every boss down at %.0f game s: to the last gate" % (float(_ticks - _run_tick) / 60.0))
	_say("cleared room %d after %.1f s" % [room, float(_ticks - int(_started_at.get(room, _ticks))) / 60.0])
	if _measures != null and int(_finds.places.size()) > 0:
		# Said as the run goes, so one cut short by its time still tells what it found.
		print("PLAYTEST finds: " + JSON.stringify(_finds.places))


func _on_rewards(_seat: int, offers: Array[Dictionary]) -> void:
	if not offers.is_empty() and not _reward_shot:
		_reward_shot = true
		_queue_shot("reward")


## A fight running past LONG_FIGHT, and a standing bot out of a fight that has not moved.
func _watch() -> void:
	var life: RoomLife = _flow.get("life") as RoomLife
	var map: BiomeMap = (_flow.get("biome") as BiomeWorld).map
	if map == null:
		return
	if map is ChamberMap:
		var here: int = (_flow.get("chamber_doors") as ChamberDoors).room
		var level: int = map.biome_of(here)
		while _level_ticks.size() <= level:
			_level_ticks.append(0)
			_fight_ticks.append(0)
		_level_ticks[level] += 1
		_fight_ticks[level] += 1 if life.has(here, RoomLife.STARTED) and not life.has(here, RoomLife.CLEARED) else 0
	for room: int in _started_at:
		if room < life.rooms() and life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED) and not _long_said.has(room):
			if float(_ticks - int(_started_at[room])) / 60.0 > LONG_FIGHT:
				_long_said[room] = true
				_say("long fight in room %d (%s): over %d s" % [room, map.room_templates[room], int(LONG_FIGHT)])
				_queue_shot("long_fight_%d" % room)
	var wizards: Array[Actor] = []
	for index in _bots.size():
		wizards.append(_flow.call("get_wizard", index) as Actor)
	for line in _standstill.lines(wizards, _wants, _ticks):
		_say(line)
	# Nothing told for a minute, yet they move: on a long way, or to and fro between two goals.
	if _ticks - _said_tick >= QUIET_TICKS:
		for seat in _bots.size():
			if wizards[seat] != null:
				_say("on the way, P%d%s at %s: %s" % [seat + 1, " (down)" if wizards[seat].is_down() else "", wizards[seat].global_position.round(), _wants(seat)])
	for index in _bots.size():
		var wizard: Actor = wizards[index]
		if wizard == null or wizard.is_down():
			_last_at[index] = Vector2.INF
			continue
		var here: Vector2 = wizard.global_position
		var in_fight: bool = wizard.room >= 0 and wizard.room < life.rooms() and life.has(wizard.room, RoomLife.STARTED) and not life.has(wizard.room, RoomLife.CLEARED)
		if in_fight or _last_at[index] == Vector2.INF or here.distance_to(_last_at[index]) > STUCK_MOVE:
			_last_at[index] = here
			_last_tick[index] = _ticks
			_still_since[index] = _ticks
			continue
		if _ticks - _still_since[index] > 0 and (_ticks - _still_since[index]) % STUCK_AGAIN == 0:
			_say("P%d still stuck at %s: %d s" % [index + 1, here, (_ticks - _still_since[index]) / 60])
		if _ticks - _last_tick[index] >= STUCK_TICKS:
			_last_tick[index] = _ticks
			var said: bool = false
			for spot in _stuck_said:
				if spot.distance_to(here) < 48.0:
					said = true
			var where: String = _place_name(map, wizard.room)
			if not said:
				_stuck_said.append(here)
				_say("stuck P%d at %s in %s" % [index + 1, here, where])
				# Whom it may be waiting for: a shut door waits for the whole party.
				for seat in _bots.size():
					if wizards[seat] != null:
						_say("  P%d%s at %s: %s" % [seat + 1, " (down)" if wizards[seat].is_down() else "", wizards[seat].global_position.round(), _wants(seat)])
				_queue_shot("stuck_p%d_%d" % [index + 1, _ticks])


## Place `room` of `map` (a room, or a bridge past them) by number and template.
static func _place_name(map: BiomeMap, room: int) -> String:
	if room >= 0 and room < map.rooms():
		return "room %d %s" % [room, map.room_templates[room]]
	var bridge: int = room - map.rooms()
	return "bridge %d %s" % [bridge, map.bridge_templates[bridge] if room >= 0 and bridge < map.bridges() else "?"]


## Where bot `seat` is and what it is after (`standstill.gd`): its brain's behaviour, the way it walks
## and the rooms its travel goes to.
func _wants(seat: int) -> String:
	var map: BiomeMap = (_flow.get("biome") as BiomeWorld).map
	var gates := _flow.get("gates") as GatherDoors
	var bot := _bots[seat] as BotScript
	var goals := PackedStringArray()
	for room in bot.goals():
		if room < map.rooms():
			goals.append(_place_name(map, room) + ("" if gates == null or gates.is_open(room) else " (shut)"))
	var behaviour: String = bot.brain.behaviour.name() if bot.brain.behaviour != null else "nothing"
	var wizard := _flow.call("get_wizard", seat) as Actor
	return "in %s, its brain at \"%s\", walking %s, its goals %s" % [_place_name(map, wizard.room), behaviour, bot.wanted_frame().move_vector(), ", ".join(goals) if not goals.is_empty() else "none"]


## The world's one-shots started this frame (Voices' own members, read by name: a playtest tool):
## counted by id, and an id started twice or more at one place (within 12 px) in one frame noted as
## doubled.
func _listen() -> void:
	if _audio == null:
		return
	var voices: Node = _audio.get("voices")
	if voices == null:
		return
	var started: int = int(voices.get("started"))
	if started == _sounds_seen:
		return
	var fresh: int = started - _sounds_seen
	_sounds_seen = started
	var got_ids: Variant = voices.get("_voice_id")
	var got_from: Variant = voices.get("_from")
	var got_placed: Variant = voices.get("_placed")
	if not (got_ids is Array and got_from is PackedFloat64Array and got_placed is Array) or (got_placed as Array).size() != (got_ids as Array).size():
		# Voices' members changed (this reads them by name), or its voices are flat (no place).
		return
	var ids: Array = got_ids
	var from: PackedFloat64Array = got_from
	var placed: Array = got_placed
	var clock: float = float(voices.get("_clock"))
	var now: Array[int] = []
	for i in ids.size():
		if from[i] == clock and ids[i] != &"":
			now.append(i)
	for i in now:
		_sound_counts[ids[i]] = int(_sound_counts.get(ids[i], 0)) + 1
	if fresh < 2:
		return
	var said: Dictionary = {}
	for a in now.size():
		for b in range(a + 1, now.size()):
			var i: int = now[a]
			var j: int = now[b]
			if ids[i] == ids[j] and not said.has(ids[i]) and (placed[i] as Node2D).global_position.distance_to((placed[j] as Node2D).global_position) < 12.0:
				said[ids[i]] = true
				_doubles[ids[i]] = int(_doubles.get(ids[i], 0)) + 1


## A body hit twice in one frame by one caster's card of one kind (a step's hits of one spell on one
## body are one hit: the owner, 2026-11-17; two casts of one card are two spells).
func _on_hit_landed(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	if kind == &"heal":
		_count_heal(caster, target, amount)
		return
	if kind == &"status":
		return
	if _hits_tick != _ticks:
		_hits_tick = _ticks
		_hits_now.clear()
	var key: String = "%d %d %s %s" % [caster, target.get_instance_id(), kind, card]
	if _hits_now.has(key):
		var what: String = "%s %s" % [kind, card]
		_hit_twice[what] = int(_hit_twice.get(what, 0)) + 1
	_hits_now[key] = true


## A heal of the actor `caster` on `target`: counted for the bot whose wizard cast it, as given to a
## teammate (its own team), to a prop (the world's team) or to a foe.
func _count_heal(caster: int, target: Node, amount: float) -> void:
	for seat in _bots.size():
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard == null or wizard.id != caster:
			continue
		var body := target as Actor
		_heals[seat] += 1
		if body == null:
			# A body that is no actor (none heals today): counted as a prop's, never a foe's.
			_healed_world[seat] += amount
		elif body.team() == wizard.team():
			_healed_mates[seat] += amount
		elif body.team() == ActorsScript.TEAM_WORLD:
			_healed_world[seat] += amount
		else:
			_healed_foes[seat] += amount
		return
