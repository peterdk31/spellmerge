extends "res://tests/support/screenshot.gd"
## The wizard's fight (docs/milestones/wizard-boss.md) from his trial run, tick by tick, for measuring it. Not run in
## the build. The Favourite before him is skipped, or with `--king` is the one it plays (docs/milestones/boss-favourite.md).
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/wizard_fight.gd -- --phase=0 --seconds=30
##
## `--phase=N`: from his Nth phase on (0: his first, 1 the Lesson, 2 the room, 3 the Breath, 4 the night, 5 Everyone).
## `--shoot=2,5.5`: pictures at those seconds.
## `--strip`: pictures of each of his spells once, wound up, struck and just after.
## `--late`: with it, the first of each is 0.2 s before it lands. `--hold=x,y`: he is kept there (px from the room's
## middle).
## `--side=90`: the player stands that way from him (degrees; 90: below him). `--coming`: the seconds begin with his way in, not with his fight. `--dies=4`: he falls at that second.
## `--ends=12`: the phase he is in falls at that second (his health at the next one's mark), his air full.
## `--film=4,2,30`: a picture every 4 ticks from second 2 to 30, `film_<tick>.jpg` in `--into=` (for ffmpeg).
## It prints each attack as it begins, each cast as it leaves and each hit on the player, who stands `--near=` px beside
## him and is healed after every hit.

const BotScript := preload("res://bench/bots/bot.gd")

## The frames drawn before a picture.
const DRAWN: int = 8
## `--late`: asked for so long before the blow (s; it is taken a moment after).
const LATE: float = 0.27

var _flow: Node = null
var _boss: Actor = null
var _wizard: Actor = null
var _phase: int = 0
## `--king`: the Favourite in its own trial, and not the wizard.
var _king: bool = false
var _seconds: float = 30.0
## The seconds it takes a picture at (`wizard_fight_<phase>_<second>`; it needs a display).
var _shoot := PackedFloat64Array()
var _near: float = 60.0
var _coming: bool = false
## Pictures of each spell once: wound up, struck and just after.
var _strip: bool = false
var _stripped: Dictionary[String, bool] = {}
var _after: PackedInt32Array = PackedInt32Array()
## The way from him the player stands (zero: where the player is).
var _side: Vector2 = Vector2.ZERO
## The second he falls at (below 0: he does not).
var _dies: float = -1.0
## The second his phase falls at (below 0: as it comes).
var _ends: float = -1.0
var _late: bool = false
var _hold: Vector2 = Vector2.INF
## How long the blow he winds up takes (s).
var _winds_for: float = 1.0
## A film's ticks to a picture, its first and last second, and its folder.
var _film := Vector3.ZERO
var _into: String = "user://film"
var _tick: int = 0
var _players: int = 1
var _bots: Array[BotScript] = []
var _wizards: Array[Actor] = []


func _init() -> void:
	pin_room = false
	warm_first = false
	draw_between = OS.has_feature("movie")


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles", "Tick"]):
		return
	_flow = root.get_node("Flow")
	for arg: String in OS.get_cmdline_user_args():
		read_arg(arg.get_slice("=", 0), arg.get_slice("=", 1))
	if await stand():
		await play()
	for bot in _bots:
		bot.leave()


func read_arg(name: String, value: String) -> void:
	match name:
		"--phase": _phase = value.to_int()
		"--king": _king = true
		"--seconds": _seconds = value.to_float()
		"--side": _side = Vector2.from_angle(deg_to_rad(value.to_float()))
		"--strip": _strip = true
		"--late": _late = true
		"--hold": _hold = Vector2(value.get_slice(",", 0).to_float(), value.get_slice(",", 1).to_float())
		"--coming": _coming = true
		"--dies": _dies = value.to_float()
		"--ends": _ends = value.to_float()
		"--near": _near = value.to_float()
		"--film": _film = Vector3(value.get_slice(",", 0).to_float(), value.get_slice(",", 1).to_float(), value.get_slice(",", 2).to_float())
		"--into": _into = value
		"--shoot": _shoot = value.split_floats(",")
		"--players": _players = clampi(value.to_int(), 1, 4)


## Starts the trial with `_players` idle seats and has him stand, at the phase asked for.
func stand() -> bool:
	for index in _players:
		var bot: BotScript = make_bot()
		if not bot.join(index, bot_mode(), root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return false
		_bots.append(bot)
	SessionRules.machine().boss_intros = 0
	_flow.set(&"run_id_to_play", &"king_trial" if _king else &"wizard_trial")
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", _players - 1) != null):
		fail("the trial did not start")
		return false
	if not await wait_for(func() -> bool: return _first() != null and not _first().is_spawning(), 1200):
		fail("the Favourite is not there")
		return false
	var first: Actor = _first()
	for seat in _players:
		_wizards.append(_flow.call("get_wizard", seat) as Actor)
	_boss = first if _king else await _wizard_after(first)
	if _boss == null:
		return false
	_wizard = _wizards[0]
	EventBus.of(root).hit_landed.connect(_on_hit)
	EventBus.of(root).cast_winding.connect(func(caster: int, _staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
		if is_instance_valid(_boss) and caster == _boss.id:
			_winds_for = maxf(seconds, 0.05))
	if not _coming and not await wait_for(func() -> bool: return not _boss.is_spawning(), 1200):
		fail("he did not come in")
		return false
	if _phase > 0:
		_boss.health.health = _boss.health.max_health * _boss.data.phases[_phase - 1].health_below
		_boss.phases.begin(_phase - 1)
	return true


## The wizard, as he comes once the Favourite `first` has fallen (null: he did not).
func _wizard_after(first: Actor) -> Actor:
	EventBus.of(root).crumble_requested.emit(first.id)
	var foe: LastFoe = _flow.get(&"last_foe")
	if not await wait_for(func() -> bool: return foe.stage == LastFoe.Stage.FIGHTS, 1200):
		fail("he did not come: stage %d" % foe.stage)
		return null
	return foe.body as Actor


func make_bot() -> BotScript:
	return BotScript.new()


func bot_mode() -> BotScript.Mode:
	return BotScript.Mode.IDLER


func play() -> void:
	var events: EventBus = EventBus.of(root)
	events.cast_left.connect(func(actor: int, staff: int) -> void:
		if actor == _boss.id:
			var cast: StaffBase = _boss.caster.staff_of(staff)
			var sense: CastSense = _boss.caster.next_cast_sense(staff)
			say("  cast %s%s" % [cast.display_name, " (strikes from %.0f to %.0f px)" % [sense.strikes_from, sense.close_reach] if sense != null and sense.close_reach > 30.0 and sense.close_reach < 300.0 else ""]))
	var brain: AIBrain = (_boss.controller as AIController).brain
	var was: AIBrain.State = brain.state
	for i in roundi(_seconds * 60.0):
		await _next_tick()
		if _ends >= 0.0 and _tick == roundi(_ends * 60.0) and _boss.phases.current + 1 < _boss.data.phases.size():
			_boss.health.health = _boss.health.max_health * _boss.data.phases[_boss.phases.current + 1].health_below
		if _dies >= 0.0 and _tick == roundi(_dies * 60.0):
			events.crumble_requested.emit(_boss.id)
			say("he falls")
		_wizard.health.heal(1000.0)
		if not is_instance_valid(_boss) or _boss.is_dying():
			continue
		if _hold.is_finite():
			var room: Rect2 = _boss.projectiles.grid().place_rect(_boss.projectiles.grid().place_at(_boss.place()))
			_boss.set_local_place(_boss.local_place() + room.get_center() + _hold - _boss.place())
		var way: Vector2 = _side if _side != Vector2.ZERO else (_wizard.place() - _boss.place()).normalized()
		_wizard.set_local_place(_wizard.local_place() + ((_boss.place() + way * _near) - _wizard.place()).limit_length(1.5))
		if brain.state == AIBrain.State.ATTACK and was != AIBrain.State.ATTACK:
			say("attack %d (step %d) at %s, player %.0f off" % [brain.attack_next, brain.attack_step, _boss.place().round(), _boss.place().distance_to(_wizard.place())])
		was = brain.state


## A tick, and the pictures due at it.
func _next_tick() -> void:
	# Only the frames just before a picture are drawn (it needs --fixed-fps, and no GPU particles).
	var filmed: bool = _is_filmed(_tick + 1)
	# (`--write-movie`: every frame is drawn, the whole fight with its sound.)
	RenderingServer.render_loop_enabled = filmed or OS.has_feature("movie") or _is_drawn(_tick + 1) or (_strip and is_instance_valid(_boss) and _acts())
	await physics_frame
	_tick += 1
	if filmed:
		DirAccess.make_dir_recursive_absolute(_into)
		(await grab()).save_jpg("%s/film_%05d.jpg" % [_into, _tick], 0.9)
	if _is_drawn(_tick) and not _is_drawn(_tick + 1):
		await shot("wizard_fight_%d_%d" % [_phase, _tick])
	if _strip and is_instance_valid(_boss):
		await _strip_now()


## What he does as it is drawn (null: nothing).
func _pose() -> BodyPose:
	for child in _boss.get_children():
		if child is CreatureLook:
			return (child as CreatureLook).body()
	return null


func _acts() -> bool:
	var pose: BodyPose = _pose()
	return pose != null and (pose.acted > 0.0 or pose.struck > 0.0 or not _after.is_empty())


func _strip_now() -> void:
	var pose: BodyPose = _pose()
	if pose == null or pose.acting == null:
		return
	var spell: String = "%s_%d" % [pose.acting.cue, _phase]
	# (A picture is some frames after it is asked for.)
	if pose.acted >= 0.3 and not _stripped.has(spell):
		_stripped[spell] = false
		if not _late:
			await shot("wizard_strip_%03d_%s_0" % [_stripped.size(), spell])
	elif _late and pose.acted >= 1.0 - LATE / _winds_for and pose.acted > 0.0 and _stripped.get(spell, true) == false and not _stripped.has(spell + "_late"):
		_stripped[spell + "_late"] = true
		await settle(2)
		save(await grab(), "wizard_late_%s" % spell)
	elif pose.acted <= 0.0 and pose.struck > 0.0 and _stripped.get(spell, true) == false:
		_stripped[spell] = true
		await shot("wizard_strip_%03d_%s_1" % [_stripped.size(), spell])
		_after = [_tick + 9]
	elif not _after.is_empty() and _tick >= _after[0]:
		_after.clear()
		await shot("wizard_strip_%03d_%s_2" % [_stripped.size(), spell])


func _is_filmed(tick: int) -> bool:
	return _film.x > 0.0 and tick % int(_film.x) == 0 and tick >= _film.y * 60.0 and tick <= _film.z * 60.0


func _is_drawn(tick: int) -> bool:
	for at: float in _shoot:
		if tick <= roundi(at * 60.0) and tick > roundi(at * 60.0) - DRAWN:
			return true
	return false


## The Favourite.
func _first() -> Actor:
	for body: Node in _flow.get(&"_enemies") as Array:
		if is_instance_valid(body) and body is Actor and (body as Actor).data != null and (body as Actor).data.boss:
			return body as Actor
	return null


func say(what: String) -> void:
	print("%7.2f p%d %s" % [_tick / 60.0, _boss.phases.current if is_instance_valid(_boss) else -1, what])


func _on_hit(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	if target == _boss:
		say("    HE is hit %.1f %s %s by %d" % [amount, kind, card, by])
	if target == _wizard:
		say("    HIT %.1f %s %s by %d" % [amount, kind, card, by])
