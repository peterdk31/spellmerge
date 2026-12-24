extends Node
## A fighter bot against FOES of one kind in the crypt's antechamber, SEEDS times a kind, its health
## out of reach so every fight is fought to its end. For each kind it prints a `DUEL:` line: what the
## three cost the wizard (its health is 100 in play), how long they stood, and both a room-budget point
## (`EnemyBase.cost`). A new enemy should land among the others of its cost. Prints `DUELS OK` and quits
## 0, or `DUELS FAILED` and 1. `--only=paddle,spitter` plays those; `--bots=2` sends two wizards together (what
## both lose is counted). Started by `enemy_duels.gd`.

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
]
const FOES: int = 3
const SEEDS: int = 12
const FOREVER: float = 1.0e6
const LIMIT: int = 60 * 60
const WAIT_FRAMES: int = 600

var _flow: FlowScript = null
var _bots: Array[BotScript] = []


func _ready() -> void:
	var root: Window = get_tree().root
	_flow = root.get_node("Flow") as FlowScript
	for seat in 2 if OS.get_cmdline_user_args().has("--bots=2") else 1:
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
		var lost: Array[float] = []
		var stood: Array[float] = []
		for at in SEEDS:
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
		print("DUEL: %d x %s (cost %d): lost %.1f %s, stood %.1f s %s; a point: %.1f health, %.1f s" % [FOES, kind.id, kind.cost, _mean(lost), lost, _mean(stood), stood, _mean(lost) / (FOES * kind.cost), _mean(stood) / (FOES * kind.cost)])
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
	for i in FOES:
		var spot: Vector2 = wizard.projectiles.grid().nearest_ground(middle + Vector2(130.0, -50.0 + 50.0 * i), 12.0)
		foes.append(_flow._stand_enemy(_flow.world, kind, spot))
	var ticks: int = 0
	while ticks < LIMIT and foes.any(func(foe: Variant) -> bool: return is_instance_valid(foe) and not (foe as Actor).is_dying()):
		ticks += 1
		await get_tree().physics_frame
	var lost: float = 0.0
	for one in wizards:
		lost += FOREVER - one.health.health
	return Vector2(snappedf(lost, 0.1), snappedf(ticks / 60.0, 0.1))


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
