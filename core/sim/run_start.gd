class_name RunStart
extends RefCounted
## What a run began with, what was given it since and how far its clock is (run saves RS2, docs/milestones/run-saves.md): the
## record `RECORD` of a `RunCheckpoint`. The Tick gives a continued run its seed, unlocks and meta from it
## (`apply_to`), so its chance and its pool of content go on as they were; its rules are this machine's as
## it is continued. The unlocks and the meta are kept by their ids, never by places in the content.

## Its record's name in a checkpoint.
const RECORD: StringName = &"start"

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"run_id", &"run_seed", &"ticks", &"rate", &"unlocks", &"all_unlocked", &"runedust", &"host_seats", &"waking", &"built", &"ranks", &"set_kinds", &"set_ids", &"heartwood", &"bosses", &"beaten", &"rack", &"gifts"]

## The run's definition (content/runs) and its seed.
var run_id: StringName = &""
var run_seed: int = 0
## The ticks it had played, and how many a second it played (`SessionRules.sim_rate`).
var ticks: int = 0
var rate: int = SessionRules.SIM_RATES[0]
## Its unlocks' flags (`RunUnlocks`).
var unlocks: Array[StringName] = []
## Its meta (`RunMeta`): the plain numbers, what is built with its ranks, each set's ids (its kind
## beside each), its Heartwood, the bosses beaten with how often, and the rack.
var all_unlocked: bool = false
var runedust: int = 0
var host_seats: int = 0
var waking: int = 0
var built: Array[StringName] = []
var ranks: PackedInt32Array = PackedInt32Array()
var set_kinds: Array[StringName] = []
var set_ids: Array[StringName] = []
var heartwood: int = 0
var bosses: Array[StringName] = []
var beaten: PackedInt32Array = PackedInt32Array()
var rack: Array[KeptStaff] = []
## The folk it freed, whose gifts it has (`Sim.gifts`).
var gifts: Array[StringName] = []


## The run `id` as `sim` plays it now.
static func of(sim: Sim, id: StringName) -> RunStart:
	var made := RunStart.new()
	made.run_id = id
	made.run_seed = sim.run_seed
	made.ticks = sim.tick
	made.rate = sim.rules.sim_rate
	made.unlocks = sim.unlocks.flags.duplicate()
	made.all_unlocked = sim.meta.all_unlocked
	made.runedust = sim.meta.runedust
	made.host_seats = sim.meta.host_seats
	made.waking = sim.meta.waking
	var has: Dictionary[StringName, int] = sim.meta.built()
	for entry: StringName in has:
		made.built.append(entry)
		made.ranks.append(has[entry])
	made.heartwood = sim.meta.heartwood
	var fell: Dictionary[StringName, int] = sim.meta.beaten()
	for boss: StringName in fell:
		made.bosses.append(boss)
		made.beaten.append(fell[boss])
	made.rack = sim.meta.rack.duplicate()
	made.gifts = sim.gifts.duplicate()
	for kind: StringName in RunMeta.SETS:
		for one: StringName in sim.meta.ids(kind):
			made.set_kinds.append(kind)
			made.set_ids.append(one)
	return made


## What `checkpoint` keeps of its run's start; null when there is none, or none that can be read (then
## said in `checkpoint.problem`).
static func in_checkpoint(checkpoint: RunCheckpoint) -> RunStart:
	if checkpoint == null or not checkpoint.has(RECORD):
		return null
	var made := RunStart.new()
	return made if checkpoint.give_back(RECORD, made) == "" else null


## The run `sim` starts is this one: its seed, unlocks, meta and gifts.
func apply_to(sim: Sim) -> void:
	sim.run_seed = run_seed
	sim.unlocks = RunUnlocks.of(unlocks)
	var meta := RunMeta.new()
	meta.all_unlocked = all_unlocked
	meta.set_runedust(runedust)
	meta.host_seats = host_seats
	meta.waking = waking
	for at in built.size():
		meta.set_rank(built[at], ranks[at])
	for at in set_ids.size():
		meta.add(set_kinds[at], set_ids[at])
	meta.set_heartwood(heartwood)
	for at in bosses.size():
		meta.set_beaten(bosses[at], beaten[at])
	for staff: KeptStaff in rack:
		meta.hang(staff)
	sim.meta = meta
	sim.gifts = gifts.duplicate()


## Which run it is, the same through every save of it (`RunCheckpoint.run`): its kind and its seed.
func told_as() -> String:
	return ("%s_%x" % [run_id, run_seed]).right(RunKeep.MAX_ID).replace("-", "m")


## A blank object for `RunKeep` to read a staff of the rack into.
func saved_blank(_member: StringName) -> Object:
	return KeptStaff.new()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if ticks < 0 or not SessionRules.SIM_RATES.has(rate) or run_id == &"":
		return "no run, or a clock that is none"
	for number: int in [host_seats, waking]:
		if number < 0 or number > 0x0f:
			return "seats that are none"
	if rack.has(null) or rack.size() > RunMeta.MOST_RACK:
		return "a rack of none, or too many"
	for kind: StringName in set_kinds:
		if not RunMeta.SETS.has(kind):
			return "a set of the meta that is none (%s)" % kind
	return RunKeep.uneven(self, [[&"built", &"ranks"], [&"set_kinds", &"set_ids"], [&"bosses", &"beaten"]])
