class_name SessionRules
extends RefCounted
## The settings that change the game (online-ready N11, docs/milestones/online-ready.md): what a
## run plays by, the same on every machine that plays it. A run takes them at its start
## (`Tick.begin_run`: `sim.rules`, handed to the areas by `take_rules` before they are renewed), and
## a replay carries them in its header (core/sim/replay.gd), so a run plays the same on a machine
## whose own settings are others. Offline a run takes this machine's (`machine()`): its defaults,
## and the pause menu's "Max shots". Settings that only change the look (the mote and particle
## budgets, effect slots, shake, light) stay this machine's, outside the simulation's state.
##
## - `shot_cap`: the most shots alive at once (`ProjectileManager.set_cap`; at the cap the oldest
##   shot of the richest budget drops). The "Max shots" setting; a change in a run is a command
##   (`shot_cap_requested`), applied at the next tick and recorded with it.
## - `hit_work`: the hit-test work one projectile step may do (`ProjectileManager.work_per_step`;
##   past it the rest of the shots are tested in the next step). Only benchmarks change it.
## - `fire_shots`: the shots one budget's trigger fires may make in one step
##   (`Spells.fire_shots_per_step`; past it a fire waits for the next step). Only benchmarks change it.
## - `bag_staffs`, `bag_cards`, `bag_relics`, `bag_potions`, `bag_currency`, `bag_sigils` (staff-language L4, after
##   the others in a header): the capacity of each bag of an
##   inventory, in copies (items I4, docs/milestones/items.md; one rule per `ItemKinds.BAGS`
##   entry, named `bag_` and the bag's name). 0, the default: no limit. An inventory takes its
##   bags' at its start (`bag_capacity`); meta progression raises them later. Nothing limits the
##   currency bag (`bag_currency` stays 0): a coin or a key given must never be lost (the owner,
##   2026-11-19).
## - `boss_intros`: 1, the default: a boss with an intro stops the game for it as its fight starts
##   (docs/milestones/boss-intro.md, rule 4; `BossIntroHold`); 0: none, the entrance banner. A rule,
##   not a setting of the machine, because it changes when the game stops: a replay recorded with
##   it on would not play back the same with it off. Off for automation (tests, bots, the smoke
##   test, screenshots): Flow turns this machine's off where it turns its opening off, and the test
##   suite does at each test's start; a test of the intro turns it on.
## - `relic_slots` (the owner, 2026-12-07): how many relics a body wears at once (`Inventory`'s relic
##   slots: only a worn relic does anything), RELIC_SLOTS by default, 1 to MOST_RELIC_SLOTS. The meta
##   progression's hook: the hub's upgrades (not built yet) raise this one number in the save.
## - `hit_stop` (the owner, 2026-12-14): 1, the default: the hit stop holds bodies and shots on
##   hits and stops the whole game for a downed wizard or a boss's death (`HitStop`, Combat's);
##   0: it holds and stops nothing (Feel's flash, shake and sound still play). The pause menu's
##   "Pause on big hits" (`HitStopSetting` in core/settings), heard by the frames service
##   (`hit_stop_changed`): the next run takes it, and the run playing by the command
##   `hit_stop_requested`, applied at the next tick (the host's alone online). A rule, not a setting of the machine, because the
##   holds are the game's state: a replay recorded with it on would not play back the same with it off.
## - `sim_rate` (the owner's trial of 2026-12-14): the ticks a second the run plays at, one of
##   SIM_RATES: 60, the default, or 30 (experimental: about half the simulation's work a second, the
##   picture drawn between ticks, input and hits a tick coarser). The Tick takes it at the run's start
##   (`Tick.take_rate`: DT, and the engine's physics steps); every count of ticks in the game was tuned
##   at 60 and is read at the run's rate (`Tick.at_rate`). The "Sim rate (experimental)" setting
##   (`SimRateSetting` in core/settings) or `--sim-rate=30`, for the next run; never changed in a run.
##   A rule because every tick's state follows it: a replay recorded at 30 plays back only at 30.
## - `screen_waits` (the owner, 2026-12-15: "the run's simulation must not step while the loading
##   screen is held; the run starts when the screen goes"): 1, the default: a run's world stands
##   stopped from its start (`Sim.WORLD_SHOWN`, Flow's `ScreenWait`) until a seat's machine has
##   drawn it behind its loading screen and said so (the command `world_shown_requested`); 0: it
##   starts at once. A rule, because it changes when the game stops: a replay plays its run's. Off
##   for automation (nobody's screen to wait for), as `boss_intros`.
## - `run` (chamber runs CH1c, docs/milestones/chamber-runs.md, "The run's kind in replays and online"):
##   which run is played, the run definition's place among the registry's runs sorted by id, counted
##   from 1 (`RunKinds`, gameplay/flow); 0, the default: none said, so the game plays its own. Never a
##   setting of this machine (`machine()` keeps it 0): the game says the kind chosen
##   (`Frames.set_run_source`, Flow's), and a replay's header carries it for the run it starts with.
##
## A run takes them from the frames service (`Frames.next_run_rules`): the replay's while one
## records or plays (its header), otherwise a copy of this machine's. Online (later), the host's
## rules apply to everyone, capped at what the weakest machine allows.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## The ranges a replay's header is held to (the decoder refuses any other value).
const MAX_SHOT_CAP: int = 1 << 20
const MAX_WORK: int = 0x7fffffff
const MAX_BAG: int = 0xffff
## A bag with no limit, as `bag_capacity` answers (the rule's 0).
const NO_LIMIT: int = -1
## What a bag's rule is named: this and the bag's name.
const BAG_RULE: String = "bag_"
## The relic slots a body has by default, and the most a run may give (`relic_slots`).
const RELIC_SLOTS: int = 2
const MOST_RELIC_SLOTS: int = 10
## The most runs a header may count to (`run`; what the registry holds is the game's to check).
const MAX_RUN: int = 0xffff
## The ticks a second a run may play at (`sim_rate`): the default first.
const SIM_RATES: PackedInt32Array = [60, 30]
## Every rule, in a replay header's order: its member, its name in a decoder's message, and the
## range a header may hold. A new rule is a member and a row here (and its default); copying,
## comparing, encoding and decoding follow (tests/core/test_session_rules.gd checks each member is
## a row).
const FIELDS: Array = [
	[&"shot_cap", "shot cap", 1, MAX_SHOT_CAP],
	[&"hit_work", "hit work", 1, MAX_WORK],
	[&"fire_shots", "fire shots", 0, MAX_WORK],
	[&"bag_staffs", "staff bag", 0, MAX_BAG],
	[&"bag_cards", "card bag", 0, MAX_BAG],
	[&"bag_relics", "relic bag", 0, MAX_BAG],
	[&"bag_potions", "potion bag", 0, MAX_BAG],
	[&"bag_currency", "currency bag", 0, MAX_BAG],
	[&"boss_intros", "boss intros", 0, 1],
	[&"bag_sigils", "sigil bag", 0, MAX_BAG],
	[&"relic_slots", "relic slots", 1, MOST_RELIC_SLOTS],
	[&"hit_stop", "hit stop", 0, 1],
	[&"sim_rate", "sim rate", 30, 60],
	[&"screen_waits", "screen waits", 0, 1],
	[&"run", "run", 0, MAX_RUN],
]
## The header's bytes: a 32-bit number for each of FIELDS.
const BYTES: int = 60

var shot_cap: int = ManagerScript.DEFAULT_CAP_DESKTOP
var hit_work: int = ManagerScript.WORK_PER_STEP
var fire_shots: int = SpellLimits.FIRE_SHOTS_PER_STEP
var bag_staffs: int = 0
var bag_cards: int = 0
var bag_relics: int = 0
var bag_potions: int = 0
var bag_currency: int = 0
var boss_intros: int = 1
var bag_sigils: int = 0
var relic_slots: int = RELIC_SLOTS
var hit_stop: int = 1
var sim_rate: int = SIM_RATES[0]
var screen_waits: int = 1
var run: int = 0

## Not state: this machine's rules.
const DERIVED: Array[StringName] = [&"_machine"]

## This machine's rules (`machine`), made on first use from its defaults: its settings, as the
## saved settings are this machine's. Nothing but the frames service reads them for a run.
static var _machine: SessionRules = null


## The defaults of this platform: the web's lower shot cap.
static func defaults() -> SessionRules:
	var made := SessionRules.new()
	if OS.has_feature("web"):
		made.shot_cap = ManagerScript.DEFAULT_CAP_WEB
	return made


## This machine's rules, which a run takes when no replay deals any: its defaults, changed by its
## settings (the frames service hears the "Max shots" setting, `projectile_cap_changed`, and the
## "Pause on big hits" setting, `hit_stop_changed`) and by
## benchmarks.
static func machine() -> SessionRules:
	if _machine == null:
		_machine = defaults()
	return _machine


## This machine's rules take the saved settings that are rules (`settings`, the machine's settings
## file), those saved alone: "Max shots" (`ShotCap.KEY`), "Pause on big hits" (`HitStopSetting.KEY`) and the tick
## rate (`SimRateSetting`: its argument, else its saved switch). The frames service calls
## it as the game starts, so a run that starts before the pause menu is bound plays by them too.
static func take_saved(settings: SettingsFile) -> void:
	var rules: SessionRules = machine()
	# The tick rate: `--sim-rate=N`, else the saved switch (not under a test script, whose runs play
	# what its arguments ask for).
	var saved_rate: int = rules.sim_rate
	if settings != null and settings.has_setting(SimRateSetting.KEY) and not CommandLine.scripted():
		saved_rate = SimRateSetting.rate_of(SimRateSetting.saved(settings))
	rules.sim_rate = SimRateSetting.chosen(CommandLine.user_arguments(), saved_rate)
	if settings == null:
		return
	if settings.has_setting(ShotCap.KEY):
		rules.shot_cap = ShotCap.snap(int(settings.get_setting(ShotCap.KEY, rules.shot_cap)))
	if settings.has_setting(HitStopSetting.KEY):
		rules.hit_stop = HitStopSetting.rule_of(bool(settings.get_setting(HitStopSetting.KEY, HitStopSetting.DEFAULT)))


## This machine's rules back to its defaults (each test starts so, tests/support/suite.gd).
static func reset_machine() -> void:
	_machine = defaults()


func copy() -> SessionRules:
	var made := SessionRules.new()
	for field: Array in FIELDS:
		made.set(field[0], get(field[0]))
	return made


func equals(other: SessionRules) -> bool:
	if other == null:
		return false
	for field: Array in FIELDS:
		if get(field[0]) != other.get(field[0]):
			return false
	return true


## The capacity of the bag `bag` in copies, or NO_LIMIT (its rule is 0, or no rule names it).
func bag_capacity(bag: StringName) -> int:
	for field: Array in FIELDS:
		if field[0] == StringName(BAG_RULE + bag):
			var copies: int = get(field[0])
			return copies if copies > 0 else NO_LIMIT
	return NO_LIMIT


## How many relics a body wears at once (`relic_slots`, kept within 1 to MOST_RELIC_SLOTS).
func relic_slot_count() -> int:
	return clampi(relic_slots, 1, MOST_RELIC_SLOTS)


## Append the rules to `out` (BYTES bytes, a replay's header): each of FIELDS as 32 bits, in order.
func encode_into(out: PackedByteArray) -> void:
	var at: int = out.size()
	out.resize(at + BYTES)
	for field: Array in FIELDS:
		out.encode_u32(at, get(field[0]) as int)
		at += 4


## Read the rules from `bytes` at `at` (BYTES bytes): "" when every value is in its range, else why
## not (and nothing is changed).
func decode_at(bytes: PackedByteArray, at: int) -> String:
	if at < 0 or at + BYTES > bytes.size():
		return "the rules are cut short"
	var values := PackedInt64Array()
	for field: Array in FIELDS:
		var value: int = bytes.decode_u32(at)
		at += 4
		if value < (field[2] as int) or value > (field[3] as int):
			return "%s %d" % [field[1], value]
		values.append(value)
	for i in FIELDS.size():
		if FIELDS[i][0] == &"sim_rate" and not SIM_RATES.has(values[i]):
			return "sim rate %d" % values[i]
	for i in FIELDS.size():
		set(FIELDS[i][0], values[i])
	return ""


func _to_string() -> String:
	var parts := PackedStringArray()
	for field: Array in FIELDS:
		parts.append("%s %d" % [field[1], get(field[0]) as int])
	return "SessionRules(%s)" % ", ".join(parts)
