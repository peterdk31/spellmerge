extends "res://tests/support/suite.gd"
## The Armory's builds are tuned together (run loop RL8, docs/milestones/run-loop.md, "The start: the
## Armory"; the owner: "Balance is important"): each starter build (content/starter_builds) is played
## by fighter bots (bench/bots/bot.gd, every build by the same bot profile, so the AI's bias weighs on
## all alike) through one fixed set of waves in the split test map (tests/support/biome_maps.gd: WAVE
## in the antechamber west of the start room and again in the court east of it), at 1 and at 4
## players, each seat holding the build; and alone against a training dummy in the hub, every staff
## that is not a dash fired at it for DUMMY_SECONDS. It prints a `STARTER BALANCE:` line a build and
## party size (clear time, damage taken from foes and from the party's own spells, damage a second on
## the dummy), for the PR and the owner's read: the numbers are relative, the owner's playtest has the
## last word.
## What it holds (`hold_fights` false, see the PR of RL8): each build's damage a second on the dummy
## within SPREAD of the set's median (a build whose strength is not its damage, `StarterBuild.
## measured_damage` false: the Warden's summons and control, is not held on it), every bot run
## measuring a fight. The bots' fights are chaotic (one seed's numbers move a lot with a small change;
## their mean over RUN_SEEDS less, but still past SPREAD), so the clear time and damage taken are
## reported, not held (the owner, 2026-12-03: report only until bots shop and merge, RL9b; `HOLD_FIGHTS`
## holds them to SPREAD of the median when that changes). A build may hit its own caster (the owner
## dropped that rule on 2026-12-03).
## **With the Armory's ranks** (meta progression MP11; the owner, 2026-12-02: "Balance is important"):
## every build is measured at each count of its rank cards built (`StarterBuild.ranked`: its first N
## rank cards in front of its rank staff's cards, where the build means them), from none to every one;
## the dummy's damage a second is held at each, and the fights are played with none and with every one.
## **With the tome's ranks** (meta progression MP10; the owner, 2026-12-15: "Small boosts too"): once
## more with every rank card and every tome entry at its top rank (the run's meta held, as a run from
## the hub's circle takes it: every wizard's most health, power, walk and staff regen raised), the
## dummy's damage held and the fights printed, to show what the tome's ceiling does.
## **Every melee card alone** against a plain Bolt from the same staff (MELEE_FLOOR).
## Deterministic: the bots' brains are seeded by seat and the run's seed is the biome's own. Run it
## under the shared bench lock (it measures).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

const DT: float = 1.0 / 60.0
## The party sizes played.
const COUNTS: Array[int] = [1, 4]
## The fixed wave in each of the two fight rooms.
const WAVE: Array[StringName] = [&"crypt_mite", &"crypt_mite", &"ember_imp"]
## The runs' seeds: each build at each party size plays one run a seed, and is measured by their mean
## (a fight of bots is chaotic: one seed's numbers move a lot with a small change, their mean little).
const RUN_SEEDS: Array[int] = [0x5ba1_a2ce, 0x0a2b_3c4d, 0x1357_9bdf]
## The rooms of the split map that fight (west and east of the start room).
const FIGHT_ROOMS: Array[int] = [1, 2]
## How long a run may take (seconds): one not cleared by then is a fail of its own.
const TIME_LIMIT: float = 150.0
## How far off the set's median a build's number may be (a share of the median).
const SPREAD: float = 0.15
## Builds allowed a wider spread than SPREAD, by build id. The Brawler: the owner, 2026-12-20, chose
## "Accept a stronger Brawler" (melee takes more risk, so it may deal more), at 18-21% over the median and
## held to 25%. Since the weapons were raised (the owner, 2026-12-30: "Melee is too weak") it deals 35-36%
## over it, so it is held to 40% (this session's number, asked of the owner in its PR). No other build is loosened.
const BUILD_SPREAD: Dictionary = {&"brawler": 0.4}
## Whether the fights' clear time and damage taken are held to SPREAD of the median (reported only
## while false: the owner's answer of 2026-12-03, until RL9b). RL9b measured it with bots that shop
## and merge: on this map they only take drops, the numbers did not move, and over 8 seeds one build's
## clear time still spread far past SPREAD (the stormcaller alone 22 to 130 s, the builds' means 11 to
## 35 s at 4 players), so they stay reported (the RL9b PR has the table).
const HOLD_FIGHTS: bool = false
## The training dummy: how long every attack is fired at it, and from how far.
const DUMMY_SECONDS: float = 12.0
const DUMMY_GAP: float = 26.0
## The least a plain melee card does a second next to a foe, as a share of a plain Bolt's from the same staff. The
## fighter who stands in reach must not be doing half of what the one far away does (the owner, 2026-12-30: "Melee is
## too weak"; the Katana did 40% then, the Whip 44%, the Scythe and the Claws 52%).
const MELEE_FLOOR: float = 0.55
## The theme of the cards held to it (`CardBase.themes`), the carriers only.
const MELEE: StringName = &"melee"

var _flow: FlowScript
var _tick: TickScript
var _input: Node
var _events: EventBus
var _registry: Node
## A run's tally: the wizards' actor ids, the damage they took and dealt to the dummy.
var _wizard_ids: Array[int] = []
var _taken: float = 0.0
var _friendly: float = 0.0
var _dealt: float = 0.0
var _dummy: Node = null


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_events = EventBus.of(root)
	_registry = root.get_node("Registry")
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)
	_events.connect("actor_hurt", _on_actor_hurt)
	_events.connect("damage_dealt", _on_damage_dealt)


func after_each() -> void:
	_events.disconnect("actor_hurt", _on_actor_hurt)
	_events.disconnect("damage_dealt", _on_damage_dealt)
	_flow.stop_run()
	_flow.world_parent = null
	root.get_node("Frames").call(&"hold_meta", null)
	for seat in 4:
		_input.leave(seat)
	await commands_applied()


func _on_actor_hurt(actor: int, amount: float, _at: Vector2, _tag: int, _kind: StringName) -> void:
	if _wizard_ids.has(actor):
		_taken += amount



func _on_damage_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	if _dummy != null and target == _dummy:
		_dealt += amount
	var hurt := target as Actor
	if hurt != null and _wizard_ids.has(hurt.id) and _wizard_ids.has(caster):
		_friendly += amount




func test_every_build_deals_within_its_spread_of_the_median() -> void:
	var builds: Array[StarterBuild] = StarterBuild.all_of(_registry)
	check(builds.size() >= 2, "a set to hold together")
	var top: int = _top_rank(builds)
	check(top >= 1, "the builds have rank cards, the Armory's ranks to measure")
	for ranks in top + 1:
		await _measure(builds, ranks, ranks == 0 or ranks == top)
	await _measure(builds, top, true, _tome_top())


## Every melee weapon alone, a plain Bolt alone, each on one staff of the same numbers: next to a foe the weapon is
## worth its risk (MELEE_FLOOR). The builds' own spread cannot tell: it holds four mixed staffs to one another.
func test_a_plain_melee_card_keeps_up_with_a_plain_bolt() -> void:
	var bolt: float = await _dummy_dps(_of_one_card(&"bolt"))
	check(bolt > 0.0, "a Bolt reaches the dummy")
	var weapons: int = 0
	for resource: Resource in _registry.call(&"get_all", &"spells"):
		var card := resource as CarrierCard
		if card == null or not card.themes.has(MELEE):
			continue
		weapons += 1
		var dps: float = await _dummy_dps(_of_one_card(card.id))
		print("STARTER BALANCE: a plain %s: %.1f damage a second on the dummy, %d%% of a plain Bolt's" % [card.id, dps, roundi(100.0 * dps / bolt)])
		check(dps >= MELEE_FLOOR * bolt, "a plain %s does at least %d%% of a plain Bolt's damage a second (%.1f against %.1f)" % [card.id, roundi(MELEE_FLOOR * 100.0), dps, bolt])
	check(weapons >= 8, "the melee cards are found by their theme")


## A build of one staff, the default build's attack staff at the pace most staffs have, with `card` alone in it.
func _of_one_card(card: StringName) -> StarterBuild:
	var staff := (StarterBuild.all_of(_registry)[0].staffs[1].staff.duplicate()) as StaffBase
	staff.cooldown = 0.35
	staff.damage_mult = 1.0
	var item := StaffItem.new()
	item.staff = staff
	item.cards = [card]
	var made := StarterBuild.new()
	made.id = card
	made.staffs = [item]
	return made


## A meta of everything unlocked with every entry the tome sells at its top rank (found by its place,
## never a list: a new tome entry is measured by itself).
func _tome_top() -> RunMeta:
	var meta: RunMeta = RunMeta.everything()
	for row: PlaceRow in PlaceRow.rows_at(_registry, &"tome"):
		var entry := row as MetaEntry
		if entry != null:
			meta.set_rank(entry.id, entry.ranks)
	return meta


## The most rank cards a build of `builds` has (the Armory's ranks, every one built).
static func _top_rank(builds: Array[StarterBuild]) -> int:
	var top: int = 0
	for build: StarterBuild in builds:
		top = maxi(top, build.rank_cards.size())
	return top


## Every build of `builds` with its first `ranks` rank cards on (`StarterBuild.ranked`): its damage a
## second on the dummy held within SPREAD of the median, and with `fights`, its fights played and printed.
## With `meta`, every run and the hub take it (held on the frames service, as Progression holds the hub's).
func _measure(all: Array[StarterBuild], ranks: int, fights: bool, meta: RunMeta = null) -> void:
	var frames: Node = root.get_node("Frames")
	frames.call(&"hold_meta", meta)
	var tome: String = " and every tome rank" if meta != null else ""
	var builds: Array[StarterBuild] = []
	for build: StarterBuild in all:
		builds.append(build.ranked(ranks))
	var dps: Dictionary = {}
	for build: StarterBuild in builds:
		dps[build.id] = await _dummy_dps(build)
	for count: int in (COUNTS if fights else ([] as Array[int])):
		var rows: Dictionary = {}
		for build: StarterBuild in builds:
			var row: Dictionary = {"cleared": true, "seconds": 0.0, "taken": 0.0, "friendly": 0.0}
			for run_seed: int in RUN_SEEDS:
				var one: Dictionary = await _fight(build, count, run_seed)
				row["cleared"] = bool(row["cleared"]) and bool(one["cleared"])
				for key: String in ["seconds", "taken", "friendly"]:
					row[key] = float(row[key]) + float(one[key]) / float(RUN_SEEDS.size())
			rows[build.id] = row
			print("STARTER BALANCE: %s with %d rank cards%s at %d players: clear %.1f s, damage taken from foes %.0f (and %.0f from the party's own spells), %.1f damage a second on the dummy%s" % [build.id, ranks, tome, count, float(row["seconds"]), float(row["taken"]), float(row["friendly"]), float(dps[build.id]), "" if bool(row["cleared"]) else " (NOT CLEARED)"])
			check(float(row["seconds"]) > 0.0, "%s at %d players fought" % [build.id, count])
			if HOLD_FIGHTS:
				check(bool(row["cleared"]), "%s at %d players clears both waves within %d s" % [build.id, count, int(TIME_LIMIT)])
		if HOLD_FIGHTS:
			_hold(builds, rows, "seconds", "clear time", count, false)
			_hold(builds, rows, "taken", "damage taken from foes", count, false)
	var held: Dictionary = {}
	for build: StarterBuild in builds:
		held[build.id] = {"dps": dps[build.id]}
		if not fights:
			print("STARTER BALANCE: %s with %d rank cards%s: %.1f damage a second on the dummy" % [build.id, ranks, tome, float(dps[build.id])])
	_hold(builds, held, "dps", "damage a second on the dummy with %d rank cards%s" % [ranks, tome], 1, true)
	frames.call(&"hold_meta", null)


## Each build's number `key` of `rows` (by build id) within SPREAD of the set's median (of the builds
## held on it: with `damage_only`, those with `measured_damage`).
func _hold(builds: Array[StarterBuild], rows: Dictionary, key: String, what: String, count: int, damage_only: bool) -> void:
	var values: Array[float] = []
	for build: StarterBuild in builds:
		if not damage_only or build.measured_damage:
			values.append(float((rows[build.id] as Dictionary)[key]))
	var median: float = _median(values)
	for build: StarterBuild in builds:
		if damage_only and not build.measured_damage:
			continue
		var value: float = float((rows[build.id] as Dictionary)[key])
		var spread: float = float(BUILD_SPREAD.get(build.id, SPREAD))
		check(absf(value - median) <= spread * median, "%s's %s at %d players is within %d%% of the median (%.1f against %.1f)" % [build.id, what, count, roundi(spread * 100.0), value, median])


static func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var middle: int = sorted.size() / 2
	return sorted[middle] if sorted.size() % 2 == 1 else (sorted[middle - 1] + sorted[middle]) * 0.5


## `count` fighter bots, each holding `build`, play WAVE in both fight rooms of the split map: the
## seconds a fight was under way (each room from its seal to its clear), the damage the wizards took
## from the foes, and whether both were cleared.
func _fight(build: StarterBuild, count: int, run_seed: int) -> Dictionary:
	var bots: Array[BotScript] = []
	var party := PartyLoadout.new()
	for seat in count:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, _input, _flow), "bot %d takes its seat" % seat)
		bots.append(bot)
		party.put(seat, build.loadout(_registry))
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(WAVE), RoomFight.of(WAVE)]
	var result: Dictionary = {"cleared": false, "seconds": TIME_LIMIT, "taken": 0.0}
	if not _flow.start_biome(0, BiomeMaps.split(_registry), fights, party):
		check(false, "%s: the biome starts" % build.id)
		return result
	# The run's chance from the seed given, every time (a biome's run takes no replay's).
	_tick.sim.run_seed = run_seed
	_wizard_ids.clear()
	for seat in count:
		var wizard := _flow.get_wizard(seat) as Actor
		if wizard != null:
			_wizard_ids.append(wizard.id)
	_taken = 0.0
	_friendly = 0.0
	var ticks: int = 0
	var fighting: int = 0
	var limit: int = roundi(TIME_LIMIT / DT)
	while ticks < limit and not _all_cleared() and _flow.mode == FlowScript.MODE_RUN and not _flow.departure.is_under_way():
		_tick.run(DT)
		ticks += 1
		# The clear time is the fights' own: a fight room begun and not yet cleared (the walk between
		# the rooms is the same for every build).
		for room: int in FIGHT_ROOMS:
			if _flow.life.has(room, RoomLife.STARTED) and not _flow.life.has(room, RoomLife.CLEARED):
				fighting += 1
				break
	result["cleared"] = _all_cleared()
	result["seconds"] = float(fighting) * DT
	# The foes' damage: the party's own (a dash through a teammate, a nova's bolt) is told apart.
	result["taken"] = _taken - _friendly
	result["friendly"] = _friendly
	for bot in bots:
		bot.leave()
	_flow.stop_run()
	for seat in 4:
		_input.leave(seat)
	await commands_applied()
	return result


func _all_cleared() -> bool:
	if _flow.life == null or _flow.world == null:
		return false
	for room: int in FIGHT_ROOMS:
		if not _flow.life.has(room, RoomLife.CLEARED):
			return false
	return true


## `build`'s damage a second on a training dummy in the hub: its wizard by the dummy, every staff that
## does not move its caster held and pressed at it for DUMMY_SECONDS.
func _dummy_dps(build: StarterBuild) -> float:
	var source := HoldAll.new()
	_input.add_virtual_device(0)
	(root.get_node("Frames")).call("set_source", 0, source)
	var party := PartyLoadout.new()
	party.put(0, build.loadout(_registry))
	_flow.mode = FlowScript.MODE_HUB
	if not _flow.start_run(0, party):
		check(false, "%s: the hub starts" % build.id)
		return 0.0
	var wizard := _flow.get_wizard(0) as Actor
	_dummy = _flow.dummies()[0]
	var spells: SpellsScript = root.get_node("Spells") as SpellsScript
	source.staffs = 0
	for at in build.staffs.size():
		var item: StaffItem = build.staffs[at]
		var compiled: CompiledStaff = spells.compile_staff(item.cards, item.staff)
		var moves: bool = false
		for cast: CompiledCast in compiled.casts:
			moves = moves or (cast.sense != null and cast.sense.moves_caster)
		if not moves:
			source.staffs |= 1 << at

	var target: Vector2 = Actor.local_place_of(_dummy as Node2D)
	Actor.set_local_place_of(wizard, target + Vector2(-DUMMY_GAP, 0.0))
	source.aim = Vector2.RIGHT
	_dealt = 0.0
	for tick in roundi(DUMMY_SECONDS / DT):
		# Kept by the dummy (a cast's knockback or a dash would walk it off).
		Actor.set_local_place_of(wizard, target + Vector2(-DUMMY_GAP, 0.0))
		_tick.run(DT)
	var dps: float = _dealt / DUMMY_SECONDS
	_dummy = null
	(root.get_node("Frames")).call("set_source", 0, null)
	_flow.stop_run()
	_input.leave(0)
	await commands_applied()
	return dps


## A seat's frames: the staffs of `staffs` (a bit each) pressed and held every tick, aimed along `aim`.
class HoldAll extends FrameSource:
	var staffs: int = 0
	var aim: Vector2 = Vector2.RIGHT

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_aim(aim)
		for staff in InputFrame.STAFFS:
			if staffs & (1 << staff) != 0:
				frame.press(staff)
				frame.hold(staff, true)
