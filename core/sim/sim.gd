class_name Sim
extends RefCounted
## The simulation's time and chance (online-ready N3c, docs/milestones/online-ready.md): the tick
## and the run's seed, and every roll the game makes. The Tick owns the game's (`Tick.sim`); an
## area or a body takes it the way it takes `combat` (a member `sim`, DERIVED, set by whoever makes
## it, else found: `Sim.found(node)`), so a test hands its own.
##
## **Chance by hash.** A roll is a hash of the run's seed and what the caller names it by: a
## purpose (`&"scatter"`), a key (whose roll: a cast, a seat, an actor) and a counter (which of its
## rolls). No generator holds state, so a new roll in one system never shifts another's, and
## nothing about chance needs saving beyond the counters the callers keep as state. The same
## name gives the same roll, so a caller never rolls twice by one name: it counts its rolls.
##
##     var turn: float = sim.chance(&"scatter", cast_key, _scatter_rolls) * TAU
##     _scatter_rolls += 1
##
## The tick is not in the hash: a roll is the same whenever it is made, so a test that steps an
## area by hand rolls as the game does. A caller that rolls once a tick names the tick itself
## (`sim.tick` as its counter).
##
## The hash is the engine's of a `Vector4i` (murmur3 of four 32-bit words, then its final mix):
## integer code, the same on every platform (online-ready N2b). Key and counter are taken as 32
## bits each.

## 2^32: a 32-bit roll into [0, 1).
const SPAN: float = 4294967296.0

## The run's seed: 0 until a run starts (`Tick.begin_run` deals one, `SimSeed.fresh`), so a test
## that starts none rolls the same every time.
var run_seed: int = 0
## Ticks since the run began: the game's clock, counted by the Tick after each tick (`Tick.count`
## reads it), so during a tick it is the number of that tick.
var tick: int = 0
## What the run plays by (core/sim/session_rules.gd, online-ready N11): set at the run's start
## (`Tick.begin_run`), from a replay's header while one plays, else from this machine's settings.
var rules: SessionRules = SessionRules.defaults()
## The save flags the run plays by (core/sim/run_unlocks.gd, run generation RG6): set at the run's
## start (`Tick.begin_run`), from a replay's header while one plays, else from this machine's save;
## the Run area changes the run's rules by them. Never this machine's save during a run.
var unlocks: RunUnlocks = RunUnlocks.new()
## The meta progression the run plays by (core/sim/run_meta.gd, meta progression MP3a): set at the
## run's start (`Tick.begin_run`, `Frames.next_run_meta`): what the hub's owner holds for a run from
## the circle, else a replay's header while one records or plays (the host's save as the hub took
## it), else this machine's save. Hashed and snapshotted as `unlocks` is; what follows from it is
## worked out from it at the run's start, never stored beside it. Never this machine's save during a
## run.
var meta: RunMeta = RunMeta.everything()
## The folk freed in this run whose gifts it has for the rest of it, in order (`FolkGift`; `give`).
var gifts: Array[StringName] = []

## Not state: worked out from `meta` (meta progression MP3b; core/sim/README.md, "Snapshots").
const DERIVED: Array[StringName] = [&"meta_ruling", &"meta_content", &"content_pool", &"resumes"]
## Not state: the saved run this one goes on from, only while it is being started (`Tick.begin_run`; Flow
## ends it as the party stands in its room); null for any other. What an area would roll anew at a run's
## start it takes from this instead.
var resumes: RunCheckpoint = null

## What the run's meta rules for it (core/base/meta_ruling.gd, `MetaEffects.of`): every effect it
## holds, in its section. Made from `meta` at the run's start (`rule_meta`, by `Tick.begin_run`) and
## again after a restore (`rebuild_derived`), never stored beside it: each reader takes its own
## section in its own `begin_run`.
var meta_ruling: MetaRuling = MetaRuling.new()
## Where `rule_meta` finds the content `meta` names (the registry, set by the Tick; null: none, an
## empty ruling).
var meta_content: Object = null
## What may enter the run (core/base/content_pool.gd, meta progression MP4): its cards, relics and
## sigils, those `meta` has unlocked. Made from `meta` and `meta_content` with the ruling (`rule_meta`)
## and again after a restore, never stored beside it; every roll site reads its pools from it through
## `pool_of`. Null until made.
var content_pool: ContentPool = null
## Ticks the whole simulation still stands still (online-ready N4: the game-wide stop of a downed
## wizard or a boss's death, `hold`). Nothing steps then but the input frames; the drawing runs on.
var hold_left: int = 0
## Why the game stands stopped, one reason each (`stop`): the pause menu, and any
## other stop an area makes. Stopped while any is here; the drawing stops too (the Tick pauses the tree).
var stops: Array[StringName] = []
## Per seat, the staff buttons (a bit a staff) it held as a stop ended that wanted no presses carried
## (`Frames.drop_presses`: a boss's intro): not held for the game until each is let go, so a button
## that closed the stop (a keyboard's Space is A and a staff) casts nothing as the game goes on. State,
## so a snapshot and a joining machine keep it; the frames service applies it to every frame.
var held_through: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])

const TickScript := preload("res://core/sim/tick.gd")

## What `found` gives a node out of the tree: a sim at seed 0, shared.
static var _still: Sim = null
## The sim the Tick steps now (set by the Tick around its steps), or null: what a body made in the
## steps takes (`Actor.enter_play`), with no tree to find it in. Asked only where the steps hold for
## the caller (`TreeLater.held`: the tick's thread in its steps, or anyone on one thread), never by
## a thread beside them (perf plan T4-11d).
static var stepping: Sim = null
## `SimDoors.watched` for this script's doors, kept here because they are hot: a static of the
## door's own class costs a tenth of another class's to test (core/sim/sim_doors.gd; perf plan
## T4-11f). Written by `SimDoors.watch` alone.
static var doors_watched: bool = false


## A sim whose run's seed is `value` (a test's).
static func seeded(value: int) -> Sim:
	var made := Sim.new()
	made.run_seed = value
	return made


## Drops the shared sim of nodes out of the tree, so the next `found` makes a fresh one, as a fresh
## process has: for the tests (tests/support/suite.gd, before each test), since game code may hold
## or stop it.
static func forget_out_of_tree() -> void:
	_still = null


## The game's sim (the Tick's) for a node in the tree, else a shared one at seed 0.
static func found(node: Node) -> Sim:
	var clock: TickScript = TickScript.of(node) as TickScript
	if clock != null and clock.sim != null:
		return clock.sim
	if _still == null:
		_still = Sim.new()
	return _still


## `content_pool` and `meta_ruling` worked out anew from `meta`, `gifts` and `meta_content` (`ContentPool.of`,
## `MetaEffects.of`, `MetaEffects.add_gifts`).
func rule_meta() -> void:
	content_pool = ContentPool.of(meta_content, meta) if meta_content != null else null
	_rule()


func _rule() -> void:
	meta_ruling = MetaEffects.of(meta, content_pool)
	MetaEffects.add_gifts(meta_ruling, gifts, meta_content)


## The folk `folk` was freed in this run: its gift is the run's from now on (once a folk).
func give(folk: StringName) -> void:
	if not gifts.has(folk):
		gifts.append(folk)
		_rule()


## The run's pool of `content` (the registry a roll site holds): `content_pool` when it was made from
## it, as in the game, where the Tick makes it at the run's start; else made now from `meta` and kept
## (a test's sim, or its own registry); for no content, an empty pool. The one way a roll site reaches its cards, relics and sigils.
func pool_of(content: Object) -> ContentPool:
	if content == null:
		return ContentPool.empty()
	if content_pool == null or content_pool.source != content:
		content_pool = ContentPool.of(content, meta)
	return content_pool


## Whether what is being made of this sim is wanted no more. Never the game's (`SimApart.give_up`).
func is_given_up() -> bool:
	return false


## After a restore: the pool and the ruling follow the restored meta.
func rebuild_derived() -> void:
	rule_meta()


## The whole simulation stands still for `ticks` ticks from the next one (a longer hold replaces a
## shorter one; overlapping holds do not add up).
func hold(ticks: int) -> void:
	hold_left = maxi(hold_left, ticks)


## The reason a run's new world stands stopped until every seat's machine has drawn it behind its
## loading screen (Flow's `ScreenWait`; the rule `SessionRules.screen_waits`). Its picture runs on: the
## screens' work is drawing.
const WORLD_SHOWN: StringName = &"world_shown"
## The reason the run's ending stands the game still (Flow's `EndingHold`): the ending is the picture.
const ENDING: StringName = &"ending"
## The reason the party's way to the next place stands the game still (Flow's `JourneyHold`): the new place's
## first looks are drawn behind it.
const JOURNEY: StringName = &"journey"
## The stops whose picture runs on (`stops_picture`).
const PICTURE_RUNS_ON: Array[StringName] = [WORLD_SHOWN, ENDING, JOURNEY]


## The game stops for `reason` until `go(reason)`; stopping twice for one reason is once.
func stop(reason: StringName) -> void:
	if not stops.has(reason):
		stops.append(reason)


## `reason` no longer stops the game (the game goes on once no reason is left).
func go(reason: StringName) -> void:
	stops.erase(reason)


## True while some reason stops the game.
func is_stopped() -> bool:
	return not stops.is_empty()


## True while the game is stopped for `reason`.
func stopped_for(reason: StringName) -> bool:
	return stops.has(reason)


## True while a reason stops the game whose picture stands (the tree paused: every stop but
## PICTURE_RUNS_ON's).
func stops_picture() -> bool:
	for reason: StringName in stops:
		if not PICTURE_RUNS_ON.has(reason):
			return true
	return false


## True when the simulation does not step this tick: stopped, or held.
func stands_still() -> bool:
	return hold_left > 0 or not stops.is_empty()


## 32 random bits (0 to 2^32 - 1) named by `purpose`, `key` and `counter`.
func bits(purpose: StringName, key: int, counter: int) -> int:
	assert(not doors_watched or SimDoors.called(&"Sim.bits"))
	return hash(Vector4i(run_seed, (run_seed >> 32) ^ hash(purpose), key, counter))


## What names the roll of `purpose`, `key` and `counter`: its hash is its bits (`bits`). For a run of
## rolls made together, one counter after the other (`DMath.fan_ways`), so it is a door as `bits` is.
func roll_of(purpose: StringName, key: int, counter: int) -> Vector4i:
	assert(not doors_watched or SimDoors.called(&"Sim.roll_of"))
	return Vector4i(run_seed, (run_seed >> 32) ^ hash(purpose), key, counter)


## A roll in [0, 1).
func chance(purpose: StringName, key: int, counter: int) -> float:
	return float(bits(purpose, key, counter)) / SPAN


## A whole number from 0 to `below` - 1 (0 when `below` is 1 or less).
func chance_int(purpose: StringName, key: int, counter: int, below: int) -> int:
	if below <= 1:
		return 0
	return mini(floori(chance(purpose, key, counter) * float(below)), below - 1)


## A roll in [`from`, `to`).
func chance_range(purpose: StringName, key: int, counter: int, from: float, to: float) -> float:
	return from + (to - from) * chance(purpose, key, counter)
