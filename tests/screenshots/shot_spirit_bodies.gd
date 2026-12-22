extends "res://tests/support/screenshot.gd"
## Every body made of light (`SpiritBody`, gameplay/actor/README.md), through all it shows: each boss
## of the registry whose scene has one is stood in a crypt arena beside one protected wizard, and
## taken in the game's own states: hovering, drifting (its afterimages), winding up, its beams on,
## fading out as they burn, hurt, fading out and in, in ghost form (a phase change), dazed by a full stagger meter, dying.
##
## Its data is played as a copy with a beam staff and a phase of the script's own, so a body whose
## fight is not made yet shows all of it, and one whose fight is made is taken the same way.
##
## Saves a still a state (`spirit_<id>_<state>`, 3x). `-- --clip` saves every CLIP_EVERY-th frame of
## each state instead (`clip_<id>_<state>_<n>`), and `-- --clip=<state>` of that one. `-- --eight` gives
## it eight beams (a Nova) in place of two.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_spirit_bodies.gd

const ROOM: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const ALONE: StringName = &"shot_spirit_alone"
const HALF: Vector2i = Vector2i(110, 80)
const ZOOM: int = 3
## The states whose clip shows more: its beams reach further, and it fades elsewhere.
const WIDE: Array[StringName] = [&"beams", &"beams_fading", &"fading"]
const FADING: Array[StringName] = [&"beams_fading", &"fading"]
const HALF_WIDE: Vector2i = Vector2i(200, 150)
const CLIP_EVERY: int = 2
## The turning beams it is given: two, opposite, or with `--eight` one every way.
const EIGHT: Array[StringName] = [&"nova", &"slow", &"slow", &"orbit", &"beam"]
const BEAMS: Array[StringName] = [&"mirror", &"slow", &"slow", &"orbit", &"beam"]
## Each state's length in a clip and the tick its still is taken at.
const TICKS: Dictionary[StringName, Vector2i] = {
	&"hovering": Vector2i(240, 60), &"drifting": Vector2i(210, 110), &"winding": Vector2i(86, 62), &"beams": Vector2i(220, 120), &"beams_fading": Vector2i(210, 30),
	&"hurt": Vector2i(110, 5), &"fading": Vector2i(210, 32), &"ghost": Vector2i(270, 100), &"stunned": Vector2i(230, 70), &"dying": Vector2i(200, 60),
}

var _flow: Node = null
var _combat: Node = null
var _boss: Actor = null
## The fade it is given.
var _fade: FadeMove = FadeMove.new()
## A driver that asks for nothing.
var _still: ActorController = ActorController.new()
var _wizard: Actor = null
var _shroud: SpiritBody = null
var _home: Vector2 = Vector2.ZERO
var _last_at: Vector2 = Vector2.ZERO
var _clip: bool = false
var _only: StringName = &""
var _beams: Array[StringName] = BEAMS


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Combat", "Projectiles", "Spells"]):
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--eight":
			_beams = EIGHT
		if arg.begins_with("--clip"):
			_clip = true
			_only = StringName(arg.trim_prefix("--clip").trim_prefix("="))
	_flow = root.get_node("Flow")
	_combat = root.get_node("Combat")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var registry: Node = root.get_node("Registry")
	for id: StringName in registry.call("get_ids", &"bosses"):
		var data := registry.call("get_resource", &"bosses", id) as EnemyBase
		if _has_spirit(data):
			await _play(registry, data)
	_still.free()


static func _has_spirit(data: EnemyBase) -> bool:
	var body: Node = data.scene.instantiate()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node_or_null("Sprite"), parts)
	var found: bool = parts.any(func(part: BodyPart) -> bool: return part is SpiritBody)
	body.free()
	return found


func _play(registry: Node, data: EnemyBase) -> void:
	var kept: Array = [data.biomes, data.staffs, data.phases, data.min_depth, data.boss_intro, data.profile, data.entrance]
	data.biomes = [ALONE] as Array[StringName]
	data.min_depth = 0
	data.boss_intro = null
	data.entrance = null
	data.profile = data.profile.duplicate() as AIProfile
	data.profile.fade = _fade
	data.staffs = [_beam_staff()] as Array[StaffCards]
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.transition = 3.0
	data.phases = [phase] as Array[EnemyPhase]
	var alone := ROOM.duplicate() as RoomBase
	alone.id = ALONE
	_flow.set("run_id_to_play", PinnedRun.pin(registry, alone, ALONE, RoomKind.FILL_BOSS))
	_flow.call("start_run", 0)
	await wait_for(func() -> bool: return _find(data.id), 600)
	if _boss == null:
		fail("the boss '%s' did not show" % data.id)
	else:
		# Its name's banner first.
		await settle(300)
		for state: StringName in TICKS:
			if _only == &"" or _only == state:
				await _take(data.id, state)
	_flow.call("stop_run")
	await settle(3)
	data.biomes = kept[0]
	data.staffs = kept[1]
	data.phases = kept[2]
	data.min_depth = kept[3]
	data.boss_intro = kept[4]
	data.profile = kept[5]
	data.entrance = kept[6]


func _beam_staff() -> StaffCards:
	var staff := StaffBase.new()
	staff.id = &"shot_spirit_staff"
	staff.slots = _beams.size()
	staff.wind_up = 1.2
	staff.cooldown = 30.0
	staff.max_mana = 1000.0
	staff.mana_regen = 1000.0
	var entry := StaffCards.new()
	entry.staff = staff
	entry.cards = _beams
	return entry


## Finds the boss and its wizard, and stands them where every state is taken. False until they are in.
func _find(id: StringName) -> bool:
	_boss = null
	_wizard = _flow.call("get_wizard", 0) as Actor
	for node: Node in root.find_children("*", "Node2D", true, false):
		var actor := node as Actor
		if actor != null and actor.data != null and actor.data.id == id and not actor.is_leaving():
			_boss = actor
	if _boss == null or _wizard == null:
		return false
	var room: Rect2 = root.get_node("Projectiles").call("bounds")
	_home = room.get_center() + Vector2(-120.0, 70.0)
	_boss.set_place(_home)
	# Its AI's hands off it: it does only what is asked of it here.
	_boss.drive(_still)
	_wizard.set_place(_home + Vector2(100.0, 30.0))
	Downed.of(_wizard).protect(3600.0)
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(_boss.get_node("Sprite"), parts)
	for part in parts:
		if part is SpiritBody:
			_shroud = part as SpiritBody
	return true


func _take(id: StringName, state: StringName) -> void:
	match state:
		&"winding":
			# Its own AI casts.
			_boss.release()
		&"beams", &"beams_fading":
			# Its own AI casts; its beams are out once its wind-up is done.
			_boss.release()
			await wait_for(func() -> bool: return _shroud.looks().y > 0.0, 240)
			_boss.drive(_still)
			# It may have walked while it cast before.
			_boss.set_place(_home)
		&"stunned":
			_fill_stagger()
		&"ghost":
			# Its own AI stands it through the phase change.
			_boss.release()
			# Its health alone, not a hit: one this big would daze it too.
			_boss.health.take(_boss.health.health - _boss.health.max_health * 0.48)
		&"dying":
			_boss.health.protect(0.0)
			_hit(_boss.health.health + 1.0)
	if state == &"hurt":
		_end_beams()
		await settle(40)
	var ticks: Vector2i = TICKS[state]
	for tick in ticks.x:
		_act(state, tick)
		await physics_frame
		if _boss != null and is_instance_valid(_boss):
			_last_at = _boss.global_position
		if _clip and tick % CLIP_EVERY == 0:
			save(crop_round(await grab(), on_screen(_home + Vector2(0.0, -70.0 if state in FADING else -46.0)), HALF_WIDE if state in WIDE else HALF), "clip_%s_%s_%03d" % [id, state, tick / CLIP_EVERY])
		elif not _clip and tick == ticks.y:
			await snap(_last_at + Vector2(0.0, -46.0), "spirit_%s_%s" % [id, state], HALF, ZOOM)
	if state == &"drifting":
		_boss.set_place(_home)
	elif state == &"ghost":
		_boss.drive(_still)
		_boss.set_place(_home)
		await settle(40)


func _act(state: StringName, tick: int) -> void:
	var share: float = float(tick) / float(TICKS[state].x)
	match state:
		&"drifting":
			_boss.set_place(_home + Vector2(sin(share * TAU) * 62.0, sin(share * TAU * 2.0) * 14.0))
		&"hurt":
			if tick % 45 == 0:
				_hit(3.0)
		&"fading", &"beams_fading":
			# Out, gone while a glow shows where it will be, and in again there.
			if tick == 10:
				_boss.fade.rested = _fade.every
				_fade_into_the_clip()
				if not _boss.fade.start(_fade):
					fail("it does not fade")
			if tick == TICKS[state].x - 1:
				_boss.set_place(_home)


## Its fade rolls a place as it starts and again as the glow comes: begin where that second roll lies in
## the clip, clear of the HUD.
func _fade_into_the_clip() -> void:
	var seen := Rect2(_home + Vector2(-110.0, -110.0), Vector2(230.0, 130.0))
	for roll in range(1, 400):
		_boss.fade.rolls = roll
		var to: Vector2 = _boss.fade._find_place(_fade)
		_boss.fade.rolls = roll - 1
		if seen.has_point(to) and to.distance_to(_home) > 70.0:
			return
	fail("no place of its fade lies in the clip")


func _hit(amount: float) -> void:
	_combat.call("hit", _wizard.id, _boss, amount)


func _fill_stagger() -> void:
	(_combat.get("stagger") as CombatStagger).fill(_boss.id, 100000.0)


func _end_beams() -> void:
	root.get_node("Spells").call("clear")
