extends "res://tests/support/screenshot.gd"
## Builds against each other in fights with foes that move and strike (build_table.gd), by the same fighter bot: against
## one strong foe, a crowd and a boss, at three points of a chamber run. What the balance test's dummy cannot say: how
## long a build takes to clear, what that costs, how much of the time it stands where it is struck, whether its mana
## holds. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_fights.gd -- --builds=katana,bolt_burst
##
## `--builds=a,b` (all, the starter builds too), `--fights=one,crowd,boss`, `--stages=1-3`, `--seeds=1-8`, `--limit=S`
## (90: the most seconds of a fight), `--part=1/4` (the first of four parts, to play them at the same time), `--table`
## (plays nothing: the table of all that was played). A starter build is played at the first stage alone.
##
## `--pilot=player` plays them as a person does: slower to see what comes (HANDS), and with a build that shoots
## (`Builds.keeps_far`) as far away as the picture lets it (far_bot.gd). The bot itself (`fighter`) stands in the midst of
## the foes with every build, and sees everything at once, which flatters those that fight up close.
##
## The wizard cannot fall: what it loses is counted. Each fight is kept as a line in
## `user://build_fights/<pilot>_<build>_<stage>_<fight>_<seed>.json`; clear that folder after a card is changed.

const BotScript := preload("res://bench/bots/bot.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const Builds := preload("res://tests/bots/build_table.gd")
const FarFights := preload("res://tests/bots/far_fights.gd")
const FarBot := preload("res://tests/bots/far_bot.gd")
const ThreatReader := preload("res://tests/support/threat_reader.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const CHAMBERS: RunDefinition = preload("res://content/runs/chambers.tres")
const KEPT: String = "user://build_fights"
const FOREVER: float = 1.0e6
## Who stands in a fight, by its name ("boss": the first place's own, in its own room). The one strong foe is a brute that
## closes in or one that shoots, by the seed.
const CROWD: Array[StringName] = [&"crypt_mite", &"crypt_mite", &"crypt_mite", &"ember_imp", &"ember_imp", &"bone_husk", &"spitter"]
const ONE: Array[StringName] = [&"bone_husk", &"ember_imp"]
## What the one foe stands for is an elite: so many times a common one's health, by who it is.
const ONE_HEALTH: Dictionary[StringName, float] = {&"bone_husk": 6.0, &"ember_imp": 12.0}
const BOSS: StringName = &"old_broom"
const BOSS_ROOM: StringName = &"boss_broom"
const FIGHTS: Array[String] = ["one", "crowd", "boss"]
## By stage: the place (from 0) and the row of the chamber run its foes are as hard as.
const DEPTHS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 10), Vector2i(1, 10)]
## Within this of a foe's body the wizard can be struck by its melee (the Katana's 48 px and half a body).
const NEAR: float = 56.0
## How soon a person sees what comes, in seconds, and how much of it they dodge (`AIProfile`).
const HANDS := Vector2(0.35, 0.4)

var _flow: FlowScript = null
var _registry: Node = null
var _limit: float = 90.0
var _casts: int = 0
var _pilot: String = "fighter"
## The one who keeps far away, and what it reads by (null: the bot plays by its own brain).
var _far: FarBot = null


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles", "Actors"]):
		return
	_flow = root.get_node("Flow") as FlowScript
	_registry = root.get_node("Registry")
	var builds := PackedStringArray()
	for build: StarterBuild in StarterBuild.all_of(_registry):
		builds.append(build.id)
	builds.append_array(PackedStringArray(Builds.GROWN.keys()))
	var fights := PackedStringArray(FIGHTS)
	var stages := Vector2i(1, Builds.STAGES)
	var seeds := Vector2i(1, 8)
	var part := Vector2i(1, 1)
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--builds": builds = value.split(",")
			"--fights": fights = value.split(",")
			"--stages": stages = _span(value)
			"--seeds": seeds = _span(value)
			"--limit": _limit = value.to_float()
			"--hammer": (load("res://tests/screenshots/hammer_variants.gd") as GDScript).call("use", value)
			"--pilot": _pilot = value
			"--part": part = Vector2i(value.get_slice("/", 0).to_int(), value.get_slice("/", 1).to_int())
			"--table":
				_tell_table()
				return
	DirAccess.make_dir_recursive_absolute(KEPT)
	SessionRules.machine().boss_intros = 0
	if _pilot == "player":
		var hands: AIProfile = BotScript.PROFILE
		hands.reaction = HANDS.x
		hands.dodge = HANDS.y
	EventBus.of(root).spell_cast.connect(func(_player: int, _spell: StringName, _origin: Vector2, _direction: Vector2) -> void: _casts += 1)
	var number: int = 0
	for dice in range(seeds.x, seeds.y + 1):
		for fight: String in fights:
			for build: String in builds:
				for stage in range(stages.x, (stages.y if Builds.GROWN.has(StringName(build)) else 1) + 1):
					number += 1
					if number % part.y == part.x % part.y and not await _play(StringName(build), stage, fight, dice):
						return


static func _span(value: String) -> Vector2i:
	return Vector2i(value.get_slice("-", 0).to_int(), value.get_slice("-", value.get_slice_count("-") - 1).to_int())


## The run a fight of `stage` is played in: its one room, as hard as that point of a chamber run.
func _run_of(fight: String, stage: int) -> StringName:
	var where: Vector2i = DEPTHS[stage - 1]
	var depth: int = where.y
	for before in where.x:
		depth += CHAMBERS.chambers[before].rows
	var rules: ChamberRules = CHAMBERS.chambers[where.x]
	var scale: float = CHAMBERS.biome_room_scale(rules.rules, depth, 1) * rules.row_scale(where.y, 1)
	var run: StringName = &""
	if fight == "boss":
		var alone := StringName("build_fight_boss")
		var data := _registry.call("get_resource", &"bosses", BOSS) as EnemyBase
		data.biomes = [alone] as Array[StringName]
		data.min_depth = 0
		run = PinnedRun.pin(_registry, _registry.call("get_resource", &"rooms", BOSS_ROOM) as RoomBase, alone, RoomKind.FILL_BOSS)
	else:
		run = PinnedRun.pin(_registry, ARENA, &"", RoomKind.FILL_NONE)
	(_registry.call("get_resource", &"runs", run) as RunDefinition).scaling = FarFights.scaling_of(Vector2(scale, scale), 1, CHAMBERS.scaling.per_place[where.x])
	return run


func _play(build: StringName, stage: int, fight: String, dice: int) -> bool:
	_far = FarBot.new() if _pilot == "player" and Builds.keeps_far(build) else null
	var bot: BotScript = _far if _far != null else BotScript.new()
	if not bot.join(0, BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
		fail("the bot could not join")
		return false
	_flow.run_id_to_play = _run_of(fight, stage)
	seed(dice)
	var party: PartyLoadout = null
	var starter := _registry.call("get_resource", StarterBuild.FOLDER, build) as StarterBuild if not Builds.GROWN.has(build) else null
	if starter != null:
		party = PartyLoadout.new()
		party.put(0, starter.loadout(_registry))
	if not _flow.start_run(0, party) or not await wait_for(func() -> bool: return _flow.get_wizard(0) != null, 900):
		fail("%s's fight did not start" % build)
		return false
	var wizard := _flow.get_wizard(0) as Actor
	if starter == null and not Builds.hold(wizard, build, stage):
		fail("no build '%s'" % build)
		return false
	wizard.health.max_health = FOREVER
	wizard.health.health = FOREVER
	if fight == "boss":
		if not await wait_for(func() -> bool: return _foes().any(func(foe: Actor) -> bool: return foe.data.id == BOSS), 3600):
			fail("the boss did not rise")
			return false
	else:
		_stand(wizard, fight, dice)
	var row: Dictionary = await _fight(wizard)
	row.merge({"pilot": _pilot, "build": build, "stage": stage, "fight": fight, "seed": dice})
	FileAccess.open("%s/%s_%s_%d_%s_%d.json" % [KEPT, _pilot, build, stage, fight, dice], FileAccess.WRITE).store_string(JSON.stringify(row))
	print("BUILD ", JSON.stringify(row))
	bot.leave()
	_flow.stop_run()
	await settle(5)
	return true


func _stand(wizard: Actor, fight: String, dice: int) -> void:
	var kinds: Array[StringName] = CROWD.duplicate()
	if fight == "one":
		kinds = [ONE[dice % ONE.size()]]
	for at in kinds.size():
		var spot: Vector2 = wizard.projectiles.grid().nearest_ground(wizard.place() + Vector2(130.0 + 30.0 * floorf(at / 3.0), -50.0 + 50.0 * (at % 3)), 12.0)
		var foe: Actor = _flow._stand_enemy(_flow.world, _registry.call("get_resource", &"enemies", kinds[at]) as EnemyBase, spot)
		if fight == "one":
			foe.health.max_health *= ONE_HEALTH[kinds[at]]
			foe.health.health = foe.health.max_health


## The foes that stand.
func _foes() -> Array[Actor]:
	var out: Array[Actor] = []
	var actors := root.get_node("Actors") as ActorsScript
	var ids := PackedInt32Array()
	ids.resize(ActorsScript.ACTORS)
	for at in actors.open_ids(ids):
		var body := actors.node_of(ids[at]) as Actor
		if body != null and body.data != null and actors.team_of(ids[at]) != ActorsScript.TEAM_WIZARDS and not body.is_dying() and not body.is_spawning():
			out.append(body)
	return out


## Plays the fight to its end or the limit: its seconds, the damage a second its foes took, the health the wizard lost
## and how much of it to its own spells, the shares of time it stood near a foe and could not pay for a cast, and its casts.
func _fight(wizard: Actor) -> Dictionary:
	_casts = 0
	var ticks: int = 0
	var near: int = 0
	var dry: int = 0
	var dealt: float = 0.0
	var health: Dictionary[int, float] = {}
	var foes: Array[Actor] = _foes()
	if _far != null:
		_far.reader = ThreatReader.new()
		_far.wizard = wizard
		_far.grid = wizard.projectiles.grid()
		_far.floor_box = _far.grid.place_rect(_far.grid.place_at(wizard.place())).grow(-40.0)
	var own: Array[float] = [0.0]
	var hurt: Callable = func(caster: int, target: Node, amount: float, _at: Vector2) -> void:
		if target == wizard and caster == wizard.id:
			own[0] += amount
	var bus: EventBus = EventBus.of(root)
	bus.damage_dealt.connect(hurt)
	while ticks < _limit * 60.0 and not foes.is_empty():
		for foe in foes:
			health[foe.get_instance_id()] = foe.health.health
		if _far != null:
			_far.foe = foes.reduce(func(best: Actor, foe: Actor) -> Actor: return foe if foe.place().distance_to(wizard.place()) < best.place().distance_to(wizard.place()) else best)
			(_far.reader as ThreatReader).look_all(_far.foe, foes, foes)
		await physics_frame
		ticks += 1
		foes = _foes()
		var close: bool = false
		for id: int in health:
			var foe := instance_from_id(id) as Actor
			dealt += maxf(health[id] - (foe.health.health if foe != null and not foe.is_dying() else 0.0), 0.0)
			close = close or (foe != null and not foe.is_dying() and foe.place().distance_to(wizard.place()) < NEAR)
		health.clear()
		near += int(close)
		dry += int(wizard.caster.mana_of(Builds.HAND) < wizard.caster.next_cast_mana(Builds.HAND))
	bus.damage_dealt.disconnect(hurt)
	var seconds: float = ticks / 60.0
	var lost: float = FOREVER - wizard.health.health
	return {"seconds": seconds, "cleared": foes.is_empty(), "dps": dealt / maxf(seconds, 0.1), "lost": lost, "own": own[0], "near": near / maxf(ticks, 1.0), "dry": dry / maxf(ticks, 1.0), "casts": _casts}


## A row a build, stage and fight: each number's mean over the seeds, and the spread (standard deviation) of the two
## that matter the most.
func _tell_table() -> void:
	var rows: Dictionary[String, Array] = {}
	for name: String in DirAccess.get_files_at(KEPT):
		var one: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEPT.path_join(name)))
		if one is Dictionary:
			var key: String = "%s | %s | %d | %s" % [one["pilot"], one["fight"], int(one["stage"]), one["build"]]
			rows[key] = rows.get(key, []) + [one]
	var keys: Array = rows.keys()
	keys.sort()
	print("| Pilot | Fight | Stage | Build | Fights | Cleared | Seconds | Damage a second | Health lost | Near a foe | No mana | Lost to its own spells |\n|---|---|---|---|---|---|---|---|---|---|---|---|")
	for key: String in keys:
		var of: Array = rows[key]
		print("| %s | %d | %.0f %% | %.1f ± %.1f | %.1f | %.0f ± %.0f | %.0f %% | %.0f %% | %.0f |" % [key, of.size(), 100.0 * _mean(of, "cleared"), _mean(of, "seconds"), _spread(of, "seconds"), _mean(of, "dps"), _mean(of, "lost"), _spread(of, "lost"), 100.0 * _mean(of, "near"), 100.0 * _mean(of, "dry"), _mean(of, "own")])


static func _mean(of: Array, what: String) -> float:
	return of.reduce(func(sum: float, one: Dictionary) -> float: return sum + float(one[what]), 0.0) / of.size()


static func _spread(of: Array, what: String) -> float:
	var mean: float = _mean(of, what)
	return sqrt(of.reduce(func(sum: float, one: Dictionary) -> float: return sum + (float(one[what]) - mean) ** 2.0, 0.0) / of.size())
