extends "res://tests/support/screenshot.gd"
## A boss's whole fight, played by one to four fighter bots (bench/bots/bot.gd) in a room of its own,
## with a line for each thing that happens (`FIGHT <seconds of the fight>: ...`): the bots walk up to it
## when it lies asleep and fight it to its end (no intro is shown). For looking at a boss and for its
## numbers; it checks only that the boss came. Each phase's line says what a frame of the one before it
## cost (all of the game's work when headless, where nothing waits: `frame ms mean / worst`), and what it
## drew (`drawn`, the means: draw calls and canvas items on a display, live motes). A boss with
## partners (`EnemyBase.partners`) is followed to the last of them: each one's attacks are said as they
## begin, and as the one followed falls, the next that stands is. So are the pieces of one that bursts.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/screenshots/shot_boss_fight.gd -- --boss=last_mourner --room=boss_mourner --players=4
##
## At its end, and at each phase's: how long it could be hurt, was held unhurt, and had adds circling it,
## the damage a second the players did to it and to its adds, and the health a player lost to it a minute (`pace`).
##
## `--boss=<id>` (none: a still of each boss of a biome, a few seconds into its fight), `--room=<id>` (its
## room; a crypt arena), `--run=<id>` (in place of a room: a run whose first room stands the boss itself, as the
## castle's trials do), `--players=N` (1), `--limit=S` (most seconds of fight, 420), `--sturdy` (the
## wizards are healed as they are hurt, so nobody goes down), `--phase=N` (the fight starts with that phase of
## its data, 0 its first, at the health it begins at; of two partners the last form of the one named by `--left=ID`), `--dazed=S` (with `--phase`: it is dazed first, and the phase begins S seconds into the fight), `--read` (the bots read the shots of the whole
## room and walk by that, as a player does who dodges: `pattern_reader.gd`), `--idle` (the wizards stand where they came in and cast nothing: the boss's patterns by themselves), `--seed=N` (the run's), `--scale=S` (its health, and its adds', that many times as much, as it is met deeper in a run), `--grown=N` (the bots' attack staffs as a person has them by the Nth boss of a world run, 1 to 3: grown_builds.gd; 0, as the hub gives them), `--clip=FROM,TO` (every `--every`-th frame,
## 3, of those seconds of the fight as `clip_fight_<id>_<players>_<n>`; needs a display), `--bare` (the clip
## without the HUD and the banners), `--close` (the picture stays on the boss, whole, for a strip of its
## moves: cut `CLOSE` px round it), `--fell=S` (it is killed S seconds into the fight, and the clip goes on
## AFTER seconds past its end), `--prop=<id>,<state>,S,X,Y` (the prop `id` nearest that place takes that state S seconds into the
## fight, as if a player had done it), `--wakes` (a clip of its entrance from the moment it stirs, as
## `clip_wakes_<id>_<n>`).

const BotScript := preload("res://bench/bots/bot.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const ALONE: StringName = &"shot_fight_alone"
## How long into its fight a boss's still is taken, seconds.
const STILL_AT: float = 8.0
const AFTER: float = 5.0
## Half the world px a close clip shows, and how far over its boss's feet its middle is.
const CLOSE := Vector2i(130, 125)
const CLOSE_UP: float = 78.0
## A frame slower than this is told (microseconds).
const SLOW: int = 60000
## How far down the boss bar reaches (px of the picture).
const BAR: float = 36.0

var _flow: Node = null
var _events: EventBus = null
var _boss: Actor = null
## Every body of a boss with partners, itself first, whether each attacked at the last tick, and the ticks
## two of them made a big attack at once.
var _team: Array[Actor] = []
var _attacking: Array[bool] = []
var _both: int = 0
var _players: int = 1
var _limit: float = 420.0
var _every: int = 3
var _clip := Vector2(-1.0, -1.0)
var _sturdy: bool = false
var _bare: bool = false
var _close: bool = false
var _close_at: Vector2 = Vector2.ZERO
var _fell: float = -1.0
## `--prop`: its kind, the state it takes, when (seconds) and near where; when, below 0: never.
var _prop: PackedStringArray = PackedStringArray()
var _prop_at: float = -1.0
var _wakes: bool = false
var _bots: Array[BotScript] = []
var _ticks: int = 0
var _hurt: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _by_card: Dictionary = {}
var _hits: Dictionary = {}
var _downs: int = 0
## Ticks the HUD's red vignette was over 0.2, and over 0.5.
var _red: Array[int] = [0, 0]
## Ticks its eyes were out of the picture or under the boss bar, all told and while it wound up.
var _hidden: Array[int] = [0, 0]
var _seed: int = 0
var _run: StringName = &""
var _scale: float = 1.0
## Which boss of a world run the bots' builds have grown to (`--grown`; 0: as they leave the hub).
var _grown: int = 0
## Of the phase under way and of the whole fight: ticks it could be hurt, ticks it was held or protected,
## ticks adds circled it, the players' damage to it and to its adds, and what they lost to it.
var _pace: Dictionary[StringName, PackedFloat64Array] = {&"phase": PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]), &"fight": PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])}
## Summed over a phase's frames: draw calls, canvas items, live motes, and the frames.
var _drawn := PackedInt64Array([0, 0, 0, 0])
var _from_phase: int = -1
## Of two partners the one that is left standing for the phase asked for (empty: the boss).
var _left: StringName = &""
var _dazed: float = 0.0
var _boss_hurt: Dictionary[String, float] = {}
## What its adds took, by the players and by the attack the rest came from.
var _adds_hurt: Dictionary[String, float] = {}
var _last_attack: String = ""
var _winding: PackedByteArray = PackedByteArray([0, 0, 0, 0])



## A fighter that reads the shots in the room (`pattern_reader.gd`) and walks by that while a boss stands.
class Reading extends "res://bench/bots/bot.gd":
	var reader: ReaderScript = null
	var boss: Actor = null
	var wizard: Actor = null
	var floor_box := Rect2()
	var goal: Vector2 = Vector2.INF
	var ticks: int = 0

	func fill_frame(frame: InputFrame, delta: float) -> void:
		super.fill_frame(frame, delta)
		if not is_instance_valid(boss) or not is_instance_valid(wizard) or boss.is_dying() or wizard.is_down():
			return
		if ticks % ReaderScript.LOOK_EVERY == 0:
			goal = reader.way_out(wizard, boss.place(), floor_box)
		ticks += 1
		var way: Vector2 = goal - wizard.place()
		frame.set_move(way.limit_length(1.0) if way.length() > 1.0 else Vector2.ZERO)


var _reader := ReaderScript.new()
var _reads: bool = false
var _idle: bool = false
var _panels: Node = null
## Hits on the players by the staffs of the attack under way (or last made).
var _by_attack: Dictionary[String, int] = {}


func _init() -> void:
	pin_room = false
	warm_first = DisplayServer.get_name() != "headless"


func take() -> void:
	# (`--write-movie`: every frame is drawn, the fight with its sound; with `--bare`, give it a `--clip` too.)
	if OS.has_feature("movie"):
		draw_between = true
		_set_drawing(true)
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles"]):
		return
	_flow = root.get_node("Flow")
	_panels = root.get_node_or_null("Hud")
	_events = EventBus.of(root)
	var registry: Node = root.get_node("Registry")
	var wanted: StringName = &""
	var template: RoomBase = ARENA
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--boss": wanted = StringName(value)
			"--room": template = registry.call("get_resource", &"rooms", StringName(value)) as RoomBase
			"--run": _run = StringName(value)
			"--players": _players = clampi(value.to_int(), 1, 4)
			"--limit": _limit = value.to_float()
			"--every": _every = maxi(value.to_int(), 1)
			"--sturdy": _sturdy = true
			"--bare": _bare = true
			"--close": _close = true
			"--fell": _fell = value.to_float()
			"--wakes": _wakes = true
			"--prop":
				_prop = value.split(",")
				_prop_at = _prop[2].to_float()
			"--read": _reads = true
			"--idle": _idle = true
			"--phase": _from_phase = value.to_int()
			"--left": _left = StringName(value)
			"--dazed": _dazed = value.to_float()
			"--seed": _seed = value.to_int()
			"--scale": _scale = value.to_float()
			"--grown": _grown = value.to_int()
			"--clip": _clip = Vector2(value.get_slice(",", 0).to_float(), value.get_slice(",", 1).to_float())
	SessionRules.machine().boss_intros = 0
	_events.player_downed.connect(_on_downed)
	_events.hit_landed.connect(_on_hit)
	for index in _players:
		var bot: BotScript = Reading.new() if _reads else BotScript.new()
		if not bot.join(index, BotScript.Mode.IDLER if _idle else BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return
		_bots.append(bot)
	for id: StringName in registry.call("get_ids", &"bosses"):
		var data := registry.call("get_resource", &"bosses", id) as EnemyBase
		if id == wanted or (wanted == &"" and not data.biomes.is_empty()):
			await _play(registry, data, template, wanted == &"")
	for bot in _bots:
		bot.leave()


func _play(registry: Node, data: EnemyBase, template: RoomBase, still: bool) -> void:
	var kept: Array[StringName] = data.biomes
	data.biomes = [ALONE] as Array[StringName]
	var room := template.duplicate() as RoomBase
	room.id = StringName("%s_%s" % [ALONE, data.id])
	# (A run of one room is at the first depth.)
	var depth: int = data.min_depth
	data.min_depth = 0
	_flow.set("run_id_to_play", _run if _run != &"" else PinnedRun.pin(registry, room, ALONE, RoomKind.FILL_MINI_BOSS if data.is_mini_boss() else RoomKind.FILL_BOSS))
	if _seed != 0:
		seed(_seed)
	_flow.call("start_run", 0)
	_boss = null
	if await wait_for(_find.bind(data.id), 600):
		for bot in _bots:
			# Its whole build, the premade staff the hub's errand would put on its hand with it.
			if not bot.draw(_players) or not GrownScript.grow(_flow.call("get_wizard", bot.player) as Actor, bot.build, _grown):
				fail("P%d has no build" % (bot.player + 1))
		await _fight(data, STILL_AT if still else _limit)
		if still:
			await shot("fight_%s" % data.id)
	else:
		fail("the boss '%s' did not come" % data.id)
	_flow.call("stop_run")
	await settle(3)
	data.biomes = kept
	data.min_depth = depth


func _find(id: StringName) -> bool:
	# One a room stands itself is among its bodies.
	for enemy: Variant in (_flow.get("_enemies") as Array) + Array(_flow.get("contents").bodies):
		var actor: Actor = enemy as Actor if is_instance_valid(enemy) else null
		if actor != null and actor.data != null and actor.data.id == id:
			_boss = actor
	return _boss != null and _flow.call("get_wizard", _players - 1) != null


func _fight(data: EnemyBase, limit: float) -> void:
	_ticks = 0
	var slept: int = 0
	while is_instance_valid(_boss) and _boss.is_spawning() and slept < 60 * 60:
		await physics_frame
		slept += 1
		if _wakes and not _boss.spawn_waits and slept % _every == 0:
			await _clip_to("clip_wakes_%s_%04d" % [data.id, slept / _every])
	_say("it stands, %.1f s after the players came" % (slept / 60.0))
	_team = [_boss]
	for partner: Actor in _boss.partners:
		_team.append(partner)
	_attacking.resize(_team.size())
	_attacking.fill(false)
	var grid: RoomGrid = _boss.projectiles.grid()
	for seat in _players:
		if _reads:
			var bot := _bots[seat] as Reading
			bot.reader = _reader
			bot.wizard = _flow.call("get_wizard", seat) as Actor
			bot.floor_box = (grid.place_rect(grid.place_at(_boss.place())) if grid.places() > 0 else grid.bounds()).grow(-48.0)
	_follow(_boss)
	if _scale != 1.0:
		# Its adds are scaled as they stand, by the room's level.
		root.get_node("Difficulty").set("level", _scale)
		_boss.health.max_health *= _scale
		_boss.health.health = _boss.health.max_health
	if _from_phase >= 0 and _from_phase < data.phases.size() and data.phases[_from_phase].partner_falls:
		for body: Actor in [_boss] + _boss.partners:
			if body.data.id != (_left if _left != &"" else data.id):
				_boss.combat.hit(-1, body, body.health.max_health * 10.0)
	elif _from_phase >= 0 and _from_phase < data.phases.size():
		_boss.health.health = _boss.health.max_health * data.phases[_from_phase].health_below
		if _dazed > 0.0:
			# Its phases wait for the last one's daze: they are held back by it, not by its own.
			_boss.phases.daze_left = _dazed + 1.0
			_boss.combat.daze(_boss, _dazed + 1.0)
		else:
			_boss.phases.begin(_from_phase)
	var phase: int = -2
	var spent: Array[int] = [0, 0, 0]
	_drawn.fill(0)
	var adds: int = 0
	while _find_standing() and _seconds() < limit and _anyone_stands():
		var began: int = Time.get_ticks_usec()
		await physics_frame
		var took: int = Time.get_ticks_usec() - began
		spent = [spent[0] + took, spent[1] + 1, maxi(spent[2], took)]
		_ticks += 1
		_count_drawn()
		if _dazed > 0.0 and _seconds() >= _dazed and is_instance_valid(_boss):
			_dazed = 0.0
			_boss.phases.begin(_from_phase)
		if took > SLOW:
			_say("a frame of %.0f ms" % (took / 1000.0))
		if _panels != null:
			var red: float = _panels.call("get_vignette").get("strength")
			_red[0] += int(red > 0.2)
			_red[1] += int(red > 0.5)
		if is_instance_valid(_boss):
			_count_hidden()
		if _reads and is_instance_valid(_boss):
			_reader.look(_boss.projectiles, _boss.spells, _boss)
			if _ticks % ReaderScript.LOOK_EVERY == 0:
				_reader.look_cover(_flow.call("room_props"))
		if not is_instance_valid(_boss) or _boss.is_dying():
			phase = -2
			continue
		_watch_team()
		_count_pace()
		if _boss.phases != null and _boss.phases.current != phase:
			if phase > -2:
				_say_pace(&"phase")
			phase = _boss.phases.current
			_say("phase %d, %.0f health; hurt so far %s" % [phase, _boss.health.health, _hurt.slice(0, _players)])
			_say_cost(spent)
			spent = [0, 0, 0]
		var up: int = _boss.phases.adds_left() if _boss.phases != null else 0
		if up != adds:
			adds = up
			_say("%d adds up or to come" % up)
		for at in _boss.caster.staff_count:
			var now: bool = _boss.caster.is_winding(at)
			if now and _winding[at] == 0:
				var held: StaffBase = _boss.caster.staff_of(at)
				_say("winds up %s at %s, %.0f health" % [held.display_name, _boss.position.round(), _boss.health.health])
			_winding[at] = 1 if now else 0
		var led: String = _attack_now() if (_boss.controller as AIController) != null else ""
		if led != _last_attack:
			_last_attack = led
			if not led.begins_with("before") and led != "none":
				_say("%s, with %d round it, %.0f health" % [led, _boss.circled_by, _boss.health.health])
		if _sturdy:
			_heal()
		if _prop_at >= 0.0 and _seconds() >= _prop_at:
			_prop_at = -1.0
			_turn_prop()
		if _seconds() >= _clip.x and _seconds() < _clip.y and _ticks % _every == 0:
			await _clip_to("clip_fight_%s_%d_%04d" % [data.id, _players, roundi((_seconds() - _clip.x) * 60.0) / _every])
		if _fell >= 0.0 and _seconds() >= _fell:
			(root.get_node("Combat") as Node).call("hit", (_flow.call("get_wizard", 0) as Actor).id, _boss, _boss.health.health + 1.0)
			break
	_say_cost(spent)
	var how: String = "it fell" if not is_instance_valid(_boss) or _boss.is_dying() else "the players fell" if not _anyone_stands() else "time is up"
	if _team.size() > 1:
		_say("two big attacks at once in %d ticks" % _both)
	_say("%s; %d downs, hurt %s" % [how, _downs, _hurt.slice(0, _players)])
	if _fell >= 0.0:
		for tick in roundi(AFTER * 60.0):
			await physics_frame
			if tick % _every == 0:
				await _clip_to("clip_fell_%s_%04d" % [data.id, tick / _every])
	_say_pace(&"phase")
	_say_pace(&"fight")
	_say("hurt by card: %s, in hits: %s" % [_by_card, _hits])
	_say("hits by its attack: %s" % _by_attack)
	_say("the red edge: over 0.2 for %.0f%% of the time, over 0.5 for %.0f%%" % [100.0 * _red[0] / maxi(_ticks, 1), 100.0 * _red[1] / maxi(_ticks, 1)])
	_say("its eyes were out of the picture or under the boss bar for %.0f%% of the time (%.0f%% while it wound up)" % [100.0 * _hidden[0] / maxi(_ticks, 1), 100.0 * _hidden[1] / maxi(_ticks, 1)])
	_say("the boss was hurt by %s" % _boss_hurt)
	_say("its adds were hurt by %s" % _adds_hurt)


## The prop of `--prop` takes its state.
func _turn_prop() -> void:
	var near := Vector2(_prop[3].to_float(), _prop[4].to_float())
	var found: Actor = null
	for body: Node in root.find_children("*", "Actor", true, false):
		var one := body as Actor
		if one.prop != null and one.prop.id == StringName(_prop[0]) and (found == null or one.place().distance_to(near) < found.place().distance_to(near)):
			found = one
	if found != null:
		found.state_triggers.enter(StringName(_prop[1]))


## Counts a tick by whether the boss could be hurt in it, and whether adds circled it.
func _count_pace() -> void:
	var shut: bool = _boss.health.invincible or _boss.health.is_protected()
	for of: StringName in _pace:
		_pace[of][1 if shut else 0] += 1.0
		_pace[of][2] += float(_boss.circled_by > 0)
		_pace[of][6] += float(_boss.rod_fences != null and not _boss.rod_fences.from.is_empty())


## The players' damage to the boss (3) or to its adds (4), or what they lost to it (5).
func _add_pace(which: int, amount: float) -> void:
	for of: StringName in _pace:
		_pace[of][which] += amount


## Says how the phase or the whole fight went (`of`), and starts it anew.
func _say_pace(of: StringName) -> void:
	var told: PackedFloat64Array = _pace[of]
	var open: float = told[0] / 60.0
	var whole: float = maxf((told[0] + told[1]) / 60.0, 1.0)
	_say("pace of the %s: %.0f s, %.0f s it could be hurt, %.0f s circled; players' damage %.0f to it (%.1f a second it could be hurt), %.0f to its adds (%.0f%%), %.1f a second in all; a player lost %.1f a minute to it; a fence stood or was warned of for %.0f s" % [of, whole, open, told[2] / 60.0, told[3], told[3] / maxf(open, 1.0), told[4], 100.0 * told[4] / maxf(told[3] + told[4], 1.0), (told[3] + told[4]) / whole, 60.0 * told[5] / whole / _players, told[6] / 60.0])
	_pace[of] = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])


## Counts a tick its eyes cannot be seen in: past the picture's edge, or behind the boss bar at its top.
func _count_hidden() -> void:
	var eyes: Face = _boss.get_node_or_null("Face")
	if eyes == null:
		return
	var at: Vector2 = root.canvas_transform * (eyes.global_position + Vector2(0.0, eyes.anchor.y + eyes.middle.y * 0.5))
	var clear: Rect2 = root.get_visible_rect().grow_side(SIDE_TOP, -BAR)
	if not clear.has_point(at):
		_hidden[0] += 1
		_hidden[1] += int(_boss.controller.telegraph_progress() > 0.0)


## Whether the boss followed stands, or another of its team or a piece of one that burst (`EnemyPhase.bursts`),
## who is followed from then on.
func _find_standing() -> bool:
	if is_instance_valid(_boss) and not _boss.is_dying():
		return true
	for at in _team.size():
		if is_instance_valid(_team[at]) and not _team[at].is_dying():
			_say("one of them fell; on with %s, %.0f health" % [_team[at].data.shown_name(), _team[at].health.health])
			_follow(_team[at])
			return true
	for piece: Node in (_flow.get("bursts") as BurstLines).pieces:
		var body: Actor = piece as Actor if is_instance_valid(piece) else null
		if body != null and not body.is_dying():
			_say("on with a piece of it, %s, %.0f health" % [body.data.shown_name(), body.health.health])
			_follow(body)
			return true
	return false


func _follow(body: Actor) -> void:
	_boss = body
	_last_attack = ""
	if _reads:
		for seat in _players:
			(_bots[seat] as Reading).boss = body


## The team's attacks as they begin, and how long two big ones were under way at once.
func _watch_team() -> void:
	var big: int = 0
	for at in _team.size():
		if not is_instance_valid(_team[at]) or _team[at].is_dying():
			continue
		var mind := _team[at].controller as AIController
		var plan: AttackPlan = AIAttackPlans.current(mind.brain) if mind != null else null
		var now: bool = plan != null and mind.brain.state == AIBrain.State.ATTACK
		big += int(now and plan.takes_turn)
		if now and not _attacking[at] and _team[at] != _boss:
			var held: StaffBase = _team[at].staff_entries()[plan.staffs[0]].staff
			_say("%s: %s, %.0f health" % [_team[at].data.shown_name(), held.display_name, _team[at].health.health])
		_attacking[at] = now
	_both += int(big > 1)


## The boss's middle in the middle of the screen, as the next frame is drawn (the camera's own view is back
## after); where it stood last once it is gone.
func _look_at_boss() -> void:
	if is_instance_valid(_boss) and not _boss.is_dying():
		_close_at = BodyView.drawn_of(_boss) - Vector2(0.0, CLOSE_UP)
	var view: Transform2D = root.canvas_transform
	view.origin = (root.get_visible_rect().size * 0.5 - view.basis_xform(_close_at)).round()
	root.canvas_transform = view


func _clip_to(name: String) -> void:
	if _close and not RenderingServer.frame_pre_draw.is_connected(_look_at_boss):
		RenderingServer.frame_pre_draw.connect(_look_at_boss)
	if _bare:
		for layer: Node in root.find_children("*", "CanvasLayer", true, false):
			if (layer as CanvasLayer).layer > 0:
				(layer as CanvasLayer).visible = false
	var image: Image = await grab()
	if _close:
		var scale: int = roundi(root.canvas_transform.get_scale().x * image.get_width() / root.get_visible_rect().size.x)
		var half: Vector2i = CLOSE * maxi(scale, 1)
		image = image.get_region(Rect2i(image.get_size() / 2 - half, half * 2))
	save(image, name)


func _say_cost(spent: Array[int]) -> void:
	if spent[1] > 1:
		_say("frame ms %.2f / %.2f over %d frames" % [spent[0] / 1000.0 / spent[1], spent[2] / 1000.0, spent[1]])
		_say("drawn: %d draw calls, %d canvas items, %d motes" % [_drawn[0] / _drawn[3], _drawn[1] / _drawn[3], _drawn[2] / _drawn[3]])
	_drawn.fill(0)


## Counted outside the frame's time (`_fight`).
func _count_drawn() -> void:
	_drawn[0] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_drawn[1] += RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	for view: Node in root.find_children("*", "SubViewport", true, false):
		_drawn[1] += RenderingServer.viewport_get_render_info((view as SubViewport).get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	var feel: Node = root.get_node_or_null("Feel")
	var motes: Object = feel.call(&"motes") if feel != null and feel.has_method(&"motes") else null
	_drawn[2] += int(motes.call(&"rows_alive", motes.call(&"clock"))) if motes != null else 0
	_drawn[3] += 1


func _heal() -> void:
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null and not wizard.is_down() and wizard.health.health < wizard.health.max_health:
			wizard.health.heal(wizard.health.max_health)


func _anyone_stands() -> bool:
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null and not wizard.is_downed():
			return true
	return false


func _seconds() -> float:
	return _ticks / 60.0


func _say(what: String) -> void:
	print("FIGHT %.1f: %s" % [_seconds(), what])


func _on_downed(player: int) -> void:
	_downs += 1
	_say("downed P%d" % (player + 1))


func _on_hit(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	if kind == &"heal":
		return
	if is_instance_valid(_boss) and target == _boss:
		var from: String = "itself (%s, %s)" % [card, _attack_now()] if caster == _boss.id else "players" if _is_mate(caster) else "others"
		if from == "players":
			_add_pace(3, amount)
		_boss_hurt[from] = snappedf(float(_boss_hurt.get(from, 0.0)) + amount, 0.1)
		return
	var struck := target as Actor
	if struck != null and struck.is_add:
		var whose: String = "players" if _is_mate(caster) else "its %s" % _attack_now()
		if whose == "players":
			_add_pace(4, amount)
		_adds_hurt[whose] = snappedf(float(_adds_hurt.get(whose, 0.0)) + amount, 0.1)
		return
	for seat in _players:
		if _flow.call("get_wizard", seat) == target:
			_hurt[seat] += amount
			if is_instance_valid(_boss) and caster == _boss.id:
				_add_pace(5, amount)
			var by: String = "%s %s" % ["boss" if is_instance_valid(_boss) and caster == _boss.id else "mates" if _is_mate(caster) else _teammate(caster), card]
			_by_card[by] = snappedf(float(_by_card.get(by, 0.0)) + amount, 0.1)
			_hits[by] = int(_hits.get(by, 0)) + 1
			var under_way: String = _attack_now()
			_by_attack[under_way] = _by_attack.get(under_way, 0) + 1


## The id of the boss's partner whose actor id is `caster`, "adds" for any other's.
func _teammate(caster: int) -> String:
	for at in _team.size():
		if is_instance_valid(_team[at]) and _team[at].id == caster:
			return String(_team[at].data.id)
	return "adds"


## The staffs of the boss's attack under way, or of the next one while it pauses.
func _attack_now() -> String:
	var mind := _boss.controller as AIController if is_instance_valid(_boss) else null
	var plan: AttackPlan = AIAttackPlans.current(mind.brain) if mind != null else null
	if plan == null:
		return "none"
	var names := PackedStringArray()
	for at: int in plan.staffs:
		var cast: StaffBase = (_circle_entries() if plan.by_circle else _boss.staff_entries())[at].staff
		names.append(cast.display_name)
	return " + ".join(names) if mind.brain.state == AIBrain.State.ATTACK else "before " + " + ".join(names)


## The staffs of the adds that circle the boss in its phase.
func _circle_entries() -> Array[StaffCards]:
	for adds: EnemyAdds in _boss.data.phases[_boss.phases.current].adds:
		if adds.circles():
			return adds.staffs
	return [] as Array[StaffCards]


func _is_mate(caster: int) -> bool:
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null and wizard.id == caster:
			return true
	return false
