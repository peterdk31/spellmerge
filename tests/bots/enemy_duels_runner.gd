extends Node
## A fighter bot against FOES of one kind in the crypt's antechamber, SEEDS times a kind, its health
## out of reach so every fight is fought to its end. For each kind it prints a `DUEL:` line: what the
## three cost the wizard (its health is 100 in play), how long they stood, and both a room-budget point
## (`EnemyBase.cost`). A new enemy should land among the others of its cost. Prints `DUELS OK` and quits
## 0, or `DUELS FAILED` and 1. `--only=paddle,spitter` plays those; `--bots=2` (up to 4) sends so many wizards together
## (what they all lose is counted); `--foes=1` sends so many of the kind, `--company=splinter,torch` those beside them,
## `--scale=3` makes their health so many times as much (a later place's; 1000: a fight of a whole LIMIT);
## `--seeds=4` plays so many seeds.
## A line says how long the wizards were sheep (the Shepherd): how often each was turned, the share of the fight, and
## the longest and the shortest time between two turns. Started by `enemy_duels.gd`.

const BotScript := preload("res://bench/bots/bot.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ROOM: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const KINDS: Array[EnemyBase] = [
	preload("res://content/enemies/paddle/paddle.tres"),
	preload("res://content/enemies/blowpipe/blowpipe.tres"),
	preload("res://content/enemies/rain_stick/rain_stick.tres"),
	preload("res://content/enemies/palm_crook/palm_crook.tres"),
	preload("res://content/enemies/torch/torch.tres"),
	preload("res://content/enemies/parasol/parasol.tres"),
	preload("res://content/enemies/moth_rod/moth_rod.tres"),
	preload("res://content/enemies/spitter/spitter.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
	preload("res://content/enemies/rime_crook/rime_crook.tres"),
	preload("res://content/enemies/bone_scepter/bone_scepter.tres"),
	preload("res://content/enemies/splinter/splinter.tres"),
	preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres"),
	preload("res://content/enemies/pallbearer/pallbearer.tres"),
	preload("res://content/enemies/shepherd/shepherd.tres"),
	preload("res://content/enemies/hoar_stave/hoar_stave.tres"),
	preload("res://content/enemies/whirl_rod/whirl_rod.tres"),
	preload("res://content/enemies/root_stave/root_stave.tres"),
	preload("res://content/enemies/brand_stave/brand_stave.tres"),
	preload("res://content/enemies/tide_rod/tide_rod.tres"),
	preload("res://content/enemies/glare_rod/glare_rod.tres"),
	preload("res://content/enemies/twain_staff/twain_staff.tres"),
]
const FOES: int = 3
const SEEDS: int = 12
const FOREVER: float = 1.0e6
const LIMIT: int = 60 * 60
const WAIT_FRAMES: int = 600

var _flow: FlowScript = null
var _bots: Array[BotScript] = []
var _foes: int = FOES
var _scale: float = 1.0
var _seeds: int = SEEDS
var _company: Array[EnemyBase] = []
## Of a kind's fights, by wizard and tick: the ticks as a sheep, the times turned, all ticks and the fewest between two turns.
var _sheep: int = 0
var _turned: int = 0
var _ticks: int = 0
var _fewest_free: int = LIMIT


func _ready() -> void:
	var root: Window = get_tree().root
	_flow = root.get_node("Flow") as FlowScript
	var bots: int = 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bots="):
			bots = clampi(arg.trim_prefix("--bots=").to_int(), 1, 4)
		elif arg.begins_with("--foes="):
			_foes = maxi(arg.trim_prefix("--foes=").to_int(), 0)
		elif arg.begins_with("--scale="):
			_scale = maxf(arg.trim_prefix("--scale=").to_float(), 1.0)
		elif arg.begins_with("--seeds="):
			_seeds = maxi(arg.trim_prefix("--seeds=").to_int(), 1)
		elif arg.begins_with("--company="):
			for id in arg.trim_prefix("--company=").split(",", false):
				_company.append(root.get_node("Registry").call("get_resource", &"enemies", StringName(id)) as EnemyBase)
	for seat in bots:
		_bots.append(BotScript.new())
		if not _bots[seat].join(seat, BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			_finish("the bot could not take its virtual device")
			return
	_run.call_deferred()


func _run() -> void:
	var only: PackedStringArray = PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_flow.run_id_to_play = PinnedRun.pin(get_tree().root.get_node("Registry"), ROOM, &"", RoomKind.FILL_NONE)
	var played: int = 0
	for kind in KINDS:
		if not only.is_empty() and not only.has(String(kind.id)):
			continue
		played += 1
		_sheep = 0
		_turned = 0
		_ticks = 0
		_fewest_free = LIMIT
		var lost: Array[float] = []
		var stood: Array[float] = []
		for at in _seeds:
			seed(100 + at)
			if not _flow.start_run(0):
				_finish("the room did not start")
				return
			var waited: int = 0
			while _wizards().size() < _bots.size():
				waited += 1
				if waited > WAIT_FRAMES:
					_finish("no wizard came")
					return
				await get_tree().physics_frame
			var fight: Vector2 = await _fight(kind)
			lost.append(fight.x)
			stood.append(fight.y)
			_flow.stop_run()
			await get_tree().physics_frame
		var points: int = maxi(_foes * kind.cost + _cost_of(_company), 1)
		print("DUEL: %d x %s (cost %d)%s: lost %.1f %s, stood %.1f s %s; a point: %.1f health, %.1f s" % [_foes, kind.id, kind.cost, " and %d more" % _company.size() if not _company.is_empty() else "", _mean(lost), lost, _mean(stood), stood, _mean(lost) / points, _mean(stood) / points])
		if _turned > 0:
			print("SHEEP: %s: each wizard turned %.2f times a fight, %.1f%% of it a sheep; at least %.1f s between two" % [kind.id, float(_turned) / (_seeds * _bots.size()), 100.0 * _sheep / maxi(_ticks, 1), _fewest_free / 60.0])
	_finish("" if played > 0 else "no enemy of KINDS is named in --only")


## The health the wizard lost and the seconds the foes stood.
func _fight(kind: EnemyBase) -> Vector2:
	var wizards: Array[Actor] = _wizards()
	for one in wizards:
		one.health.max_health = FOREVER
		one.health.health = FOREVER
	var wizard: Actor = wizards[0]
	var foes: Array[Actor] = []
	var middle: Vector2 = wizard.place()
	var kinds: Array[EnemyBase] = []
	for i in _foes:
		kinds.append(kind)
	kinds.append_array(_company)
	for i in kinds.size():
		var spot: Vector2 = wizard.projectiles.grid().nearest_ground(middle + Vector2(130.0 + 30.0 * floorf(i / 3.0), -50.0 + 50.0 * (i % 3)), 12.0)
		var foe: Actor = _flow._stand_enemy(_flow.world, kinds[i], spot)
		foe.health.max_health *= _scale
		foe.health.health *= _scale
		foes.append(foe)
	var free: PackedInt32Array = []
	free.resize(wizards.size())
	free.fill(LIMIT)
	var ticks: int = 0
	while ticks < LIMIT and foes.any(func(foe: Variant) -> bool: return is_instance_valid(foe) and not (foe as Actor).is_dying()):
		ticks += 1
		await get_tree().physics_frame
		for at in wizards.size():
			_ticks += 1
			if not wizards[at].is_polymorphed():
				free[at] += 1
				continue
			_sheep += 1
			if free[at] > 0:
				_turned += 1
				_fewest_free = mini(_fewest_free, free[at])
			free[at] = 0
	var lost: float = 0.0
	for one in wizards:
		lost += FOREVER - one.health.health
	return Vector2(snappedf(lost, 0.1), snappedf(ticks / 60.0, 0.1))


static func _cost_of(kinds: Array[EnemyBase]) -> int:
	var sum: int = 0
	for kind in kinds:
		sum += kind.cost
	return sum


## The bots' wizards that stand in the room.
func _wizards() -> Array[Actor]:
	var found: Array[Actor] = []
	for seat in _bots.size():
		var one := _flow.get_wizard(seat) as Actor
		if one != null:
			found.append(one)
	return found


static func _mean(values: Array[float]) -> float:
	var total: float = 0.0
	for value in values:
		total += value
	return total / maxf(values.size(), 1.0)


func _finish(problem: String) -> void:
	for bot in _bots:
		bot.leave()
	if problem == "":
		print("DUELS OK")
		get_tree().quit(0)
	else:
		printerr("DUELS FAILED: " + problem)
		get_tree().quit(1)
