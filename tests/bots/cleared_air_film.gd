extends "res://tests/support/screenshot.gd"
## A room won, or a boss fallen, with the air full of what the foes shot (`ClearedAir`, gameplay/flow/README.md), for
## films and for measuring it. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/cleared_air_film.gd -- --room=arena_01 --at=6
##
## `--room=`: a fight room by its name, filled as its biome fills it; or `--run=`: a trial (content/runs), its boss met.
## `--at=`: the second everybody falls, the last `--last=` s after the others (a boss: at once). `--seconds=`: how long it goes on.
## `--volley=`: staged: every foe with a bolt has cast it so many times all round, just before they fall.
## `--cards=pool,wall`: staged: the first foe has cast the first of them, the next the next, `--before=` s before.
## `--full=`: not before so many shots fly. `--budget=`: what the room's foes cost together. The player walks to `--near=` px from the first of
## them and is healed after every hit.
## `--use=singing_glass`: nobody falls; the player uses that relic then instead, and with `--every=` again each so many seconds,
## past its recharge (four players who each hold one: a quarter of it).
## `--write-movie` films all of it with its sound. It prints how many shots flew, broke and hit from the fall on.

const BotScript := preload("res://bench/bots/bot.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HEALS: float = 1000.0
## So many shots or fewer are as good as none.
const FEW: int = 5

var _room: String = "arena_01"
var _run: StringName = &""
var _at: float = 6.0
var _seconds: float = 9.0
var _budget: int = 40
var _near: float = 110.0
var _last: float = 0.4
var _cards: PackedStringArray = PackedStringArray()
var _before: float = 0.8
var _full: int = 0
var _volley: int = 0
var _most: int = 0
var _sum: float = 0.0
var _hits: int = 0
var _fallen: bool = false
var _use: StringName = &""
var _every: float = 0.0
## From the first use on, ticks with a foe up: with nothing of theirs in the air, with next to nothing, all of them; and what
## each use broke.
var _empty: int = 0
var _few: int = 0
var _watched: int = 0
var _broke: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	pin_room = false
	warm_first = false
	draw_between = OS.has_feature("movie")


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles", "Tick"]):
		return
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--room": _room = value
			"--run": _run = StringName(value)
			"--at": _at = value.to_float()
			"--seconds": _seconds = value.to_float()
			"--near": _near = value.to_float()
			"--volley": _volley = value.to_int()
			"--last": _last = value.to_float()
			"--cards": _cards = value.split(",")
			"--before": _before = value.to_float()
			"--full": _full = value.to_int()
			"--use": _use = StringName(value)
			"--every": _every = value.to_float()
			"--budget": _budget = value.to_int()
	var flow: Node = root.get_node("Flow")
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), flow):
		fail("the bot could not join")
		return
	SessionRules.machine().boss_intros = 0
	if _run == &"":
		_run = PinnedRun.pin(root.get_node("Registry"), root.get_node("Registry").call("get_resource", &"rooms", StringName(_room)) as RoomBase, &"", RoomKind.FILL_ENEMIES, _budget)
	flow.set(&"run_id_to_play", _run)
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null and not _foes(flow).is_empty(), 2400):
		fail("no fight stands")
		return
	for tick in 2400:
		if _foes(flow).all(func(foe: Actor) -> bool: return not foe.is_spawning()):
			break
		await physics_frame
		_come_near(flow)
	await _play(flow)
	bot.leave()


func _play(flow: Node) -> void:
	var wizard := flow.call("get_wizard", 0) as Actor
	var shots: Node = root.get_node("Projectiles")
	EventBus.of(root).hit_landed.connect(func(by: int, target: Node, _amount: float, _where: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
		_hits += 1 if _fallen and target == wizard and by != wizard.id else 0)
	EventBus.of(root).room_cleared.connect(func(_id: StringName, _number: int) -> void: print("the room is cleared; %d shots fly" % shots.call("get_count")))
	var falls: int = roundi(_at * 60.0)
	for tick in roundi(_seconds * 60.0):
		await physics_frame
		_come_near(flow)
		var foes: Array[Actor] = _foes(flow)
		var flying: int = shots.call("get_count")
		_most = maxi(_most, flying)
		_sum += flying
		if tick == falls and flying < _full:
			falls += 1
		if tick == falls - 6 and _volley > 0:
			for foe: Actor in foes:
				_cast_round(foe)
		if tick == falls - roundi(_before * 60.0):
			for n in mini(_cards.size(), foes.size()):
				_cast_card(foes[n], StringName(_cards[n]))
		if tick >= falls and not foes.is_empty():
			var theirs: int = _theirs(shots)
			_empty += int(theirs == 0)
			_few += int(theirs <= FEW)
			_watched += 1
		if _use != &"":
			var since: int = tick - falls
			if since == 0 or (since > 0 and _every > 0.0 and since % roundi(_every * 60.0) == 0):
				_use_it(wizard, shots)
				_fallen = true
			continue
		if tick == falls:
			print("at %.2f s" % (tick / 60.0))
			print("%d foes, %d shots fly" % [foes.size(), shots.call("get_count")])
			for foe: Actor in foes.slice(1) if foes.size() > 1 else foes:
				EventBus.of(root).crumble_requested.emit(foe.id)
		elif tick == falls + roundi(_last * 60.0):
			for foe: Actor in foes:
				EventBus.of(root).crumble_requested.emit(foe.id)
		_fallen = _fallen or (tick > falls and foes.is_empty())
	print("at most %d shots flew, %.1f as a rule" % [_most, _sum / (_seconds * 60.0)])
	print("%d hits on the player after it" % _hits)
	if _watched > 0:
		print("from then on, of %.0f s with a foe up: %.1f%% with no shot of theirs, %.1f%% with %d or fewer; broken by each use: %s" % [_watched / 60.0, 100.0 * _empty / _watched, 100.0 * _few / _watched, FEW, _broke])


## The relic's effect, at once.
func _use_it(wizard: Actor, shots: Node) -> void:
	var relic := root.get_node("Registry").call("get_resource", &"relics", _use) as RelicBase
	var before: int = _theirs(shots)
	if relic == null:
		return
	relic.active_use.effect.begin(wizard)
	_broke.append(before - _theirs(shots))
	print("at %.2f s it is used: %d of %d gone" % [Engine.get_physics_frames() / 60.0, _broke[-1], before])


## How many shots of the foes fly.
func _theirs(shots: Node) -> int:
	var count: int = 0
	for slot: int in shots.get("_high"):
		count += int(shots.call("is_alive", slot) and shots.get("_team")[slot] == ActorsScript.TEAM_ENEMIES)
	return count


## The player a step towards its place by the first foe, and whole.
func _come_near(flow: Node) -> void:
	var wizard := flow.call("get_wizard", 0) as Actor
	var foes: Array[Actor] = _foes(flow)
	wizard.health.heal(HEALS)
	if foes.is_empty():
		return
	var to: Vector2 = foes[0].place()
	var way: Vector2 = Vector2.DOWN if to.is_equal_approx(wizard.place()) else (wizard.place() - to).normalized()
	wizard.set_local_place(wizard.local_place() + (to + way * _near - wizard.place()).limit_length(1.5))


## Staged: `foe`'s first staff's first cast, `_volley` times all round, past its wind-up and its cooldown; swings pass.
func _cast_round(foe: Actor) -> void:
	var staff: CompiledStaff = foe.spells._installed[foe.id * SpellLimits.STAFFS]
	if staff == null or staff.casts.is_empty() or not staff.cards.has(&"bolt"):
		return
	var tag: int = foe.spells.current_tag(foe.id, 0)
	for n in _volley:
		foe.spells._job_launches._fire_group(staff.casts[0].group, foe.id, 0, SpellTag.generation_of(tag), foe.place(), Vector2.from_angle(TAU * (n + 0.3) / _volley), foe, true)


## Staged: `foe` casts `card` alone, at once, towards the player.
func _cast_card(foe: Actor, card: StringName) -> void:
	var staff := StaffBase.new()
	staff.id = &"film"
	staff.slots = 1
	var compiled: CompiledStaff = foe.spells.compile_staff([card] as Array[StringName], staff)
	var tag: int = foe.spells.install_staff(foe.id, 0, compiled)
	var way: Vector2 = ((root.get_node("Flow").call("get_wizard", 0) as Actor).place() - foe.place()).normalized()
	var made: int = foe.spells._job_launches._fire_group(compiled.casts[0].group, foe.id, 0, SpellTag.generation_of(tag), foe.place(), way, foe, true)
	print("%s from %s: %d" % [card, foe.place().round(), made])


func _foes(flow: Node) -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.get(&"_enemies") as Array:
		if is_instance_valid(body) and body is Actor and not (body as Actor).is_dying():
			found.append(body as Actor)
	return found
