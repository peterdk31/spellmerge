extends "res://tests/support/screenshot.gd"
## How long a mini boss's fight takes bots that read the shots in its room and walk clear of them, by its trial run, at
## the health it has as deep in a run as `--growth` says. Not run in the build. One line a fight, then the middle of them.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/mini_boss_fights.gd -- --run=rake_trial --players=2
##
## `--fights=0-4` picks the fights (their dice), `--growth=2.57` what its health is multiplied by on top of what more
## players add, `--limit=120` the most seconds of one, `--treads` has the bot it lies in wait for tread on it and step
## aside, as a player who knows it would, and `--fighters` leaves out the mender a team has.

const BotScript := preload("res://bench/bots/bot.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const Elites := preload("res://tests/bots/elite_fights.gd")


## One of those bots that treads on a body that lies in wait for it.
class Treading extends Elites.Reading:
	var treads: bool = false

	func fill_frame(frame: InputFrame, delta: float) -> void:
		super.fill_frame(frame, delta)
		if not treads or not is_instance_valid(foe) or foe.ambush == null or foe.ambush.after != wizard.id:
			return
		var lies: Ambush = foe.ambush
		var to: Vector2 = Vector2.INF
		if lies.stage == Ambush.Stage.LIES and lies.age > 0.3:
			to = foe.place() + lies.way * lies.lie.hit_at + lies.way.orthogonal() * lies.lie.head_half * 0.7
		elif lies.stage == Ambush.Stage.SPRUNG:
			to = foe.place() + lies.way * lies.lie.hit_at + lies.way.orthogonal() * 90.0
		if to.is_finite():
			frame.set_move((to - wizard.place()).limit_length(1.0))


var _flow: Node = null
var _players: int = 2
var _growth: float = 2.57
var _limit: float = 120.0
var _treads: bool = false
var _mender: bool = true
var _bots: Array[Treading] = []
var _boss: Actor = null
var _downs: int = 0
var _taken: float = 0.0
var _stages: Dictionary[int, int] = {}
## Of one that puts lights out: those lit now, the fewest, the seconds in and with none lit, each such dark's seconds,
## and what was taken and who fell in it.
var _lit: int = 0
var _fewest: int = 0
var _dark_from: float = -1.0
var _dark: float = 0.0
var _darks := PackedFloat32Array()
var _dark_taken: float = 0.0
var _dark_downs: int = 0


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles"]):
		return
	_flow = root.get_node("Flow")
	var fights := Vector2i(0, 4)
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--run": _flow.set(&"run_id_to_play", StringName(value))
			"--fights": fights = Vector2i(value.get_slice("-", 0).to_int(), value.get_slice("-", 1).to_int())
			"--players": _players = clampi(value.to_int(), 1, 4)
			"--growth": _growth = value.to_float()
			"--limit": _limit = value.to_float()
			"--treads": _treads = true
			"--fighters": _mender = false
	var events: EventBus = EventBus.of(root)
	events.player_downed.connect(func(_player: int) -> void:
		_downs += 1
		_dark_downs += int(_lit == 0))
	events.damage_dealt.connect(func(caster: int, target: Node, amount: float, _at: Vector2) -> void:
		if _boss != null and caster == _boss.id and target != _boss:
			_taken += amount
			_dark_taken += amount if _lit == 0 else 0.0)
	for index in _players:
		var bot := Treading.new()
		bot.treads = _treads
		if not bot.join(index, BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return
		_bots.append(bot)
	SessionRules.machine().boss_intros = 0
	var took: Array[float] = []
	for fight in range(fights.x, fights.y + 1):
		var seconds: float = await _play(fight)
		if seconds < 0.0:
			break
		took.append(seconds)
	for bot in _bots:
		bot.leave()
	took.sort()
	if not took.is_empty():
		@warning_ignore("integer_division")
		print("FIGHTS %d bots%s: %d, median %.0f s, %.0f to %.0f s" % [_players, " that tread" if _treads else "", took.size(), took[took.size() / 2], took[0], took[-1]])


## The seconds fight `fight` took (-1: it did not start).
func _play(fight: int) -> float:
	seed(fight + 1)
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", _players - 1) != null):
		fail("fight %d did not start" % fight)
		return -1.0
	for bot in _bots:
		# Its whole build, as it leaves the hub: the premade staff the hub's errand would put on its hand with it.
		if not bot.draw(_players if _mender else 1) or not GrownScript.grow(_flow.call("get_wizard", bot.player) as Actor, bot.build, 0):
			fail("P%d has no build" % (bot.player + 1))
	await settle(10)
	_boss = (_flow.get(&"entrances") as BossEntrances).bodies[0] as Actor
	var reader := ReaderScript.new()
	var grid: RoomGrid = _boss.projectiles.grid()
	var box: Rect2 = grid.place_rect(grid.place_at(_boss.place())).grow(-40.0)
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		var bot: Treading = _bots[seat]
		bot.reader = reader
		bot.foe = _boss
		bot.wizard = wizard
		bot.floor_box = box
		Actor.set_place_of(wizard, _boss.place() + Vector2.from_angle(TAU * float(seat) / float(_players) + PI) * 120.0)
	if not await wait_for(func() -> bool: return not _boss.is_spawning(), 600):
		fail("fight %d: it did not come in" % fight)
		return -1.0
	_boss.health.max_health *= _growth
	_boss.health.health = _boss.health.max_health
	var most: float = _boss.health.max_health
	_downs = 0
	_taken = 0.0
	_stages.clear()
	_fewest = 99
	_dark_from = -1.0
	_dark = 0.0
	_darks.clear()
	_dark_taken = 0.0
	_dark_downs = 0
	var stage: int = 0
	var ticks: int = 0
	while is_instance_valid(_boss) and not _boss.is_dying() and ticks < _limit * 60.0 and not _all_down():
		await physics_frame
		ticks += 1
		if not is_instance_valid(_boss):
			break
		reader.look(_boss.projectiles, _boss.spells)
		if _boss.snuffing != null:
			var were: int = _lit
			_lit = RoomLights.count(_boss, 99)
			_fewest = mini(_fewest, _lit)
			if _lit == 0:
				_dark += 1.0 / 60.0
				if were > 0 or _darks.is_empty():
					_darks.append(0.0)
				_darks[-1] += 1.0 / 60.0
				_dark_from = ticks / 60.0 if _dark_from < 0.0 else _dark_from
		if _boss.ambush != null and _boss.ambush.stage != stage:
			stage = _boss.ambush.stage
			_stages[stage] = _stages.get(stage, 0) + 1
	print("FIGHT %d\t%.1f s\tof %.0f health\t%.0f taken\t%d downed\tstages %s%s" % [fight, ticks / 60.0, most, _taken, _downs, _stages, "" if not is_instance_valid(_boss) or _boss.is_dying() else "\tnot over"])
	if _fewest < 99:
		print("  LIGHTS %d\t%d lit at the end, %d the fewest\tall out from %.1f s, for %.1f s (%s); %.0f taken and %d downed in it" % [fight, _lit, _fewest, _dark_from, _dark, ", ".join(Array(_darks).map(func(one: float) -> String: return "%.1f" % one)), _dark_taken, _dark_downs])
	_boss = null
	_flow.call("stop_run")
	await settle(30)
	return ticks / 60.0


func _all_down() -> bool:
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null and not wizard.is_down():
			return false
	return true
