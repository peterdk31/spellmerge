extends "res://tests/support/screenshot.gd"
## A boss's bullet patterns, each cast alone in its hall by the boss standing at one spot, for looking at
## them and for working out where a wizard can stand (a file of numbers a tick,
## read by any script). The boss is driven by this script, not by its AI, and a wizard walks the way it is given.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/screenshots/shot_boss_patterns.gd -- --lists=user://patterns.json --boss=last_mourner --room=boss_mourner
##
## `--lists=<file>`: a list of patterns, `{name, seconds, after, aimed, staffs: [{cards, wind_up, cooldown,
## ring_turn, pours, spread, back, levels: {card: level}, from, to}]}`: each staff is held from `from` to `to` seconds, and
## one that is `aimed` follows the wizard (another holds the line it began with). `--only=<name>,...`.
## `--walk=1`: the wizard casts bolts at the boss and walks `user://patterns/<name>.walk` (a place a tick) where there is one.
## `--dodge=1`: the wizard casts at the boss and dodges what it sees, each shot reckoned to fly straight on.
## `--cover=whole|none`: what stands in the room and breaks is whole as each pattern begins, or all broken
## (neither: as the patterns before left it).
## `--phase=N`: in place of the lists, every attack of that phase of the boss's data (0 its first) as the
## boss itself makes it by its plans, each once, its adds standing and kept whole (a circle's attacks:
## `AttackPlan.by_circle`; those it makes alone are left out). `--stand=X,Y`: where the wizard stands from the boss.
## `--clip=N`: every N-th frame as `clip_<name>_<n>` (needs a display). Each pattern's shots and beams a
## tick go to `user://patterns/<name>.shots`.

const BotScript := preload("res://bench/bots/bot.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const ALONE: StringName = &"shot_patterns_alone"


## Holds what it is told to, aims at a body and walks to a point.
class Told extends ActorController:
	var held: int = 0
	var aim_at: Actor = null
	var goal: Vector2 = Vector2.INF
	var fixed := Vector2.ZERO

	func think(actor: Actor, _delta: float) -> void:
		for at in ActorIntent.STAFFS:
			var on: bool = held & (1 << at) != 0
			if on and not actor.intent.is_held(at):
				actor.intent.press(at)
			actor.intent.hold(at, on)
		if fixed != Vector2.ZERO:
			actor.intent.aim = fixed
		elif aim_at != null:
			actor.intent.aim = aim_at.place() - actor.place()
		actor.intent.move = Vector2.ZERO
		if goal.is_finite():
			var way: Vector2 = goal - actor.place()
			actor.intent.move = (way / 2.5).limit_length(1.0)


var _flow: Node = null
var _boss: Actor = null
var _wizard: Actor = null
var _boss_mind := Told.new()
var _walker := Told.new()
var _every: int = 0
var _walks: bool = false
var _dodges: bool = false
var _quiet: bool = false
var _from: int = 0
var _dark: float = 0.0
var _beside: bool = false
var _cover: String = ""
var _reader := ReaderScript.new()
var _hits: int = 0
var _floor := Rect2()
var _phase: int = -1
var _stand := Vector2(0.0, -110.0)


func _init() -> void:
	pin_room = false
	warm_first = DisplayServer.get_name() != "headless"


func take() -> void:
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var lists: String = "user://patterns.json"
	var only: PackedStringArray = []
	var boss: StringName = &"last_mourner"
	var room_id: StringName = &"boss_mourner"
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--lists": lists = value
			"--only": only = value.split(",")
			"--boss": boss = StringName(value)
			"--room": room_id = StringName(value)
			"--walk": _walks = true
			"--dodge": _dodges = true
			"--from": _from = value.to_int()
			"--quiet": _quiet = true
			"--dark": _dark = value.to_float()
			"--beside": _beside = true
			"--clip": _every = value.to_int()
			"--cover": _cover = value
			"--phase": _phase = value.to_int()
			"--stand": _stand = Vector2(value.get_slice(",", 0).to_float(), value.get_slice(",", 1).to_float())
	SessionRules.machine().boss_intros = 0
	DirAccess.make_dir_recursive_absolute("user://patterns")
	EventBus.of(root).hit_landed.connect(_on_hit)
	var bot := BotScript.new()
	bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow)
	var data := registry.call("get_resource", &"bosses", boss) as EnemyBase
	data.biomes = [ALONE] as Array[StringName]
	data.max_health = 1000000.0
	data.phases = data.phases.slice(_phase, _phase + 1) if _phase >= 0 else ([] as Array[EnemyPhase])
	var room := (registry.call("get_resource", &"rooms", room_id) as RoomBase).duplicate() as RoomBase
	room.id = ALONE
	room.regrowth = null
	if boss == &"the_wizard": _flow.set("run_id_to_play", &"king_trial")
	else: _flow.set("run_id_to_play", PinnedRun.pin(registry, room, ALONE, RoomKind.FILL_BOSS))
	if boss == &"the_wizard":
		data.biomes = [] as Array[StringName]
		root.get_node("PlayerInput").call("add_virtual_device", 0)
		EventBus.of(root).hub_requested.emit(0)
		_flow.call("step", 1.0 / 60.0)
		EventBus.of(root).apply_command(&"dev_run_requested", [0, &"king_trial"])
	else:
		_flow.call("start_run", 0)
	if not await wait_for(_find.bind(boss), 1500):
		print("LOG ", _flow.get("mode"), " ", _flow.get("state"), " ", _flow.get("contents").get("bodies"), " ", _flow.call("get_wizard", 0), " ", _flow.get("boss_intro"))
		fail("no boss")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_walker.team = ActorController.ActorsScript.TEAM_WIZARDS
	_walker.seat = 0
	root.add_child(_boss_mind)
	root.add_child(_walker)
	_wizard.drive(_walker)
	_walker.aim_at = _boss
	var plain := StaffBase.new()
	plain.cooldown = 0.25
	plain.mana_regen = 100.0
	_wizard.caster.replace_staffs([plain] as Array[StaffBase], [[&"bolt"]])
	_walker.goal = _boss.place() + Vector2(70.0, -40.0)
	for n in 60 * 30:
		await physics_frame
		if not _boss.is_spawning():
			break
	if _phase >= 0:
		await _play_phase(data.phases[0], only)
		_flow.call("stop_run")
		bot.leave()
		return
	_boss.drive(_boss_mind)
	_boss_mind.aim_at = _wizard
	_boss_mind.goal = AIStation.rest_spot((_boss.home_controller as AIController).brain)
	_floor = _boss.projectiles.grid().bounds()
	if _boss.projectiles.grid().places() > 0:
		_floor = _boss.projectiles.grid().place_rect(_boss.projectiles.grid().place_at(_boss.place()))
	_floor = _floor.grow(-48.0)
	_walker.goal = _boss_mind.goal + Vector2(0.0, -110.0)
	await _wait(200)
	_no_desk(root)
	if _dark > 0.0:
		for item: Node in root.find_children("*", "Sprite2D", true, false):
			var pic := (item as Sprite2D).texture
			if pic != null and pic.resource_path.contains("content/") and pic.resource_path.contains("props") and not pic.resource_path.contains("candle"): (item as Sprite2D).self_modulate = Color(0.35, 0.3, 0.5)
		var shade := ColorRect.new(); shade.color = Color(0.02, 0.015, 0.05, _dark); shade.size = Vector2(2000, 1600); shade.position = Vector2(-500, -500)
		var holder := Node2D.new(); holder.z_index = 0; holder.add_child(shade); _boss.get_parent().add_child(holder); _boss.get_parent().move_child(holder, 0)
	if _beside:
		for kid: Array in [[Vector2(-210, 0), "res://content/bosses/last_mourner/last_mourner.tscn"]]:
			var scene := (load(kid[1]) as PackedScene).instantiate()
			var spirit := scene.get_node("Sprite").get_child(0) as Sprite2D
			spirit.get_parent().remove_child(spirit); spirit.set_script(null)
			for k in spirit.get_children(): (k as Node).set_script(null)
			spirit.position += Vector2(290, 330); spirit.scale = Vector2(0.5, 0.5); spirit.z_index = 1
			(spirit.material as ShaderMaterial).set_shader_parameter("clock", 1.3)
			_boss.get_parent().add_child(spirit)
	for pattern: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(lists)):
		if only.is_empty() or only.has(pattern["name"]):
			await _play(pattern)
	_flow.call("stop_run")
	bot.leave()


## Every attack of `phase` as the boss makes it, one after another.
func _play_phase(phase: EnemyPhase, only: PackedStringArray) -> void:
	if _boss.phases.current < 0:
		_boss.phases.begin(0)
	var brain: AIBrain = (_boss.home_controller as AIController).brain
	_floor = _boss.projectiles.grid().place_rect(_boss.projectiles.grid().place_at(_boss.place())).grow(-48.0)
	var circle: Array[StaffCards] = []
	for entry: EnemyAdds in phase.adds:
		if entry.circles():
			circle = entry.staffs
	for at in phase.profile.attack_plans.size():
		var plan: AttackPlan = phase.profile.attack_plans[at]
		var names := PackedStringArray()
		for n: int in plan.staffs:
			var staff: StaffBase = (circle if plan.by_circle else phase.staffs)[n].staff
			names.append(staff.display_name)
		var name: String = "_".join(names).to_snake_case()
		if plan.alone or (not only.is_empty() and not only.has(name)):
			continue
		brain.attack_due = INF
		for n in 60 * 12:
			await _wait(1)
			_walker.goal = AIStation.rest_spot(brain) + _stand
			if n > 150 and _boss.circled_coming == 0 and AIStation.is_there(brain) and brain.state != AIBrain.State.ATTACK:
				break
		_set_cover()
		brain.attack_next = at
		brain.attack_due = brain.clock
		var out := FileAccess.open("user://patterns/%s.shots" % name, FileAccess.WRITE)
		_hits = 0
		var most: int = 0
		var ticks: int = int((plan.seconds + 3.0) * 60.0)
		for tick in ticks:
			if brain.state == AIBrain.State.ATTACK:
				brain.attack_due = INF
			elif tick > 30:
				brain.attack_due = INF
			if _dodges and tick % ReaderScript.LOOK_EVERY == 0:
				_walker.goal = _reader.way_out(_wizard, _boss.place(), _floor)
			_walker.held = 1 if _dodges else 0
			await physics_frame
			most = maxi(most, _write(out))
			_heal()
			if _every > 0 and tick % _every == 0:
				save(await grab(), "clip_%s_%04d" % [name, tick / _every])
		out.close()
		print("PATTERN %s: %d hits on the wizard, %d shots at most" % [name, _hits, most])


func _pose(told: Dictionary) -> void:
	_boss.hand_offset = Vector2(0, told.get("source", -60.0))
	var spirit := _boss.find_child("Shroud", true, false) as Sprite2D
	if spirit == null: return
	var all: Array[ShaderMaterial] = [spirit.material as ShaderMaterial]
	var front := spirit.get_node_or_null("Front") as Sprite2D
	if front != null: all.append(front.material as ShaderMaterial)
	var king := spirit.get_node_or_null("King") as Sprite2D
	if king == null:
		king = Sprite2D.new(); king.name = "King"; king.centered = false; king.offset = Vector2(-107, -292); king.modulate = Color(0.86, 0.82, 0.93); spirit.add_child(king)
		var glow := Sprite2D.new(); glow.name = "Glow"; var ramp := Gradient.new(); ramp.colors = PackedColorArray([Color(0.75, 0.8, 1.0, 0.75), Color(0.45, 0.35, 0.9, 0.22), Color(0.2, 0.1, 0.6, 0.0)]); ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		var pic := GradientTexture2D.new(); pic.gradient = ramp; pic.fill = GradientTexture2D.FILL_RADIAL; pic.fill_from = Vector2(0.5, 0.5); pic.fill_to = Vector2(1.0, 0.5); pic.width = 300; pic.height = 300; glow.texture = pic
		glow.position = Vector2(67, -126); var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; glow.material = add; king.add_child(glow)
		var fist := Sprite2D.new(); fist.name = "Fists"; fist.texture = spirit.texture; fist.material = spirit.material.duplicate(); (fist.material as ShaderMaterial).set_shader_parameter("fists", true); spirit.add_child(fist)
	BodyPart.draw_over_beams(king); BodyPart.draw_over_beams(spirit.get_node("Fists") as Sprite2D)
	all.append((spirit.get_node("Fists") as Sprite2D).material as ShaderMaterial)
	var by: Array = told.get("shift", [0, 0]); spirit.offset = Vector2(by[0], by[1]) * 2.0
	king.offset = Vector2(-107, -292) + Vector2.ZERO
	(spirit.get_node("Fists") as Sprite2D).offset = spirit.offset
	if front != null: front.offset = spirit.offset
	var l: Array = told.get("l", [0, 0]); var r: Array = told.get("r", [68, 24])
	king.texture = load("res://content/bosses/the_wizard/king_shut@2x.png") if told.get("face", "shut") == "shut" else load("res://content/bosses/the_wizard/king_open@2x.png")
	king.position = (Vector2(r[0], r[1]) + Vector2(by[0], by[1])) * 2.0; king.rotation = told.get("staff", 0.06)
	(king.get_node("Glow") as Sprite2D).modulate.a = told.get("glow", 0.6)
	for old in king.get_parent().get_children():
		if (old as Node).name.begins_with("Ghost"): old.free()
	for g in int(told.get("ghosts", 0)):
		var ghost := Sprite2D.new(); ghost.name = "Ghost%d" % g; ghost.texture = king.texture; ghost.centered = false; ghost.offset = king.offset; ghost.position = king.position
		ghost.rotation = king.rotation + 0.17 * (g + 1); ghost.modulate = Color(1.0, 0.92, 0.75, 0.34 - 0.07 * g); ghost.show_behind_parent = true; spirit.add_child(ghost); spirit.move_child(ghost, king.get_index())
	if told.has("lies"): king.position = Vector2(told["lies"][0], told["lies"][1]) * 2.0
	king.visible = not told.has("noking")
	if told.has("end"):
		for hud: Node in root.find_children("*", "CanvasLayer", true, false):
			if String(hud.get_path()).to_lower().contains("hud"): (hud as CanvasLayer).visible = false
		for lit: bool in [true, false]:
			var sketch := (load("res://tests/screenshots/end_sketch.gd") as GDScript).new() as Node2D
			sketch.stage = told["end"]; sketch.light = lit; sketch.position = _boss.place(); sketch.z_as_relative = false; sketch.z_index = 90 if not lit or told["end"] == 3 else 80; sketch.set_meta("end", true)
			if lit: sketch.material = (king.get_node("Glow") as Sprite2D).material
			if lit and told["end"] < 5: spirit.add_child(sketch); sketch.show_behind_parent = told["end"] < 3; sketch.position = Vector2(0, 98 * 2); sketch.scale = Vector2(2, 2); sketch.z_as_relative = true; sketch.z_index = 0
			else: _boss.get_parent().add_child(sketch)
	for shade in all:
		shade.set_shader_parameter("heap", told.has("heap")); shade.set_shader_parameter("parting", told.get("parting", 0.0))
		shade.set_shader_parameter("opened", told.get("opened", 0.0)); shade.set_shader_parameter("looks", told.get("looks", 0.0)); shade.set_shader_parameter("lean", told.get("lean", 0.0))
		shade.set_shader_parameter("hand_l", Vector2(l[0], l[1])); shade.set_shader_parameter("hand_r", Vector2(r[0], r[1]))
		shade.set_shader_parameter("staff", told.get("staff", 0.06)); shade.set_shader_parameter("grip_r", 0.0 if told.has("lies") else 1.0); shade.set_shader_parameter("grip_l", told.get("gl", 0.0)); shade.set_shader_parameter("drape", told.get("drape", 0.0 if told.has("r") or told.has("heap") else 1.0))


func _no_desk(node: Node) -> void:
	for kid in node.get_children():
		if kid is Sprite2D and (kid as Sprite2D).texture != null and (kid as Sprite2D).texture.resource_path.contains("wizards_desk/wizard"): (kid as Sprite2D).visible = false
		_no_desk(kid)


func _find(id: StringName) -> bool:
	for enemy: Node in _flow.get("contents").get("bodies"):
		if not is_instance_valid(enemy): continue
		var actor := enemy as Actor
		if actor != null and actor.data != null and actor.data.id == id:
			_boss = actor
	return _boss != null and _flow.call("get_wizard", 0) != null


func _wait(ticks: int) -> void:
	for n in ticks:
		await physics_frame
		_heal()


## The room's breakable props whole, or broken, as `--cover` says.
func _set_cover() -> void:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if _cover == "" or prop == null or prop.prop.invincible or prop.state_triggers == null or prop.prop.states.state_at(&"rubble") < 0:
			continue
		if _cover == "none" and prop.state_triggers.state_id() != &"rubble":
			prop.state_triggers.enter(&"rubble")
		elif _cover == "whole":
			prop.health.heal(prop.health.max_health)
			prop.state_triggers.enter(prop.prop.states.list[0].state_id)


func _heal() -> void:
	for body: Actor in [_wizard, _boss]:
		body.health.heal(body.health.max_health)
	for enemy: Node in _flow.get("contents").get("bodies"):
		if is_instance_valid(enemy) and enemy is Actor and (enemy as Actor).is_add:
			(enemy as Actor).health.heal((enemy as Actor).health.max_health)


func _play(pattern: Dictionary) -> void:
	var name: String = pattern["name"]
	var staffs: Array = pattern["staffs"]
	var bases: Array[StaffBase] = []
	var lists: Array = []
	for told: Dictionary in staffs:
		var base := StaffBase.new()
		base.id = &"pattern"
		base.slots = (told["cards"] as Array).size()
		base.max_mana = 100000.0
		base.mana_regen = 100000.0
		base.wind_up = told.get("wind_up", 0.6)
		base.cooldown = told.get("cooldown", 0.0)
		base.ring_turn = told.get("ring_turn", SpellLimits.RING_STEP)
		base.pours = told.get("pours", false)
		base.spread = told.get("spread", 0.0)
		base.orbit_turns_back = told.get("back", false)
		var cards: Array[StringName] = []
		cards.assign(told["cards"])
		bases.append(base)
		lists.append(cards)
	_boss.spells.clear_air(_boss.id)
	_boss.caster.replace_staffs(bases, lists)
	for at in staffs.size():
		var levels: Dictionary = staffs[at].get("levels", {})
		if not levels.is_empty():
			var by_slot := PackedInt32Array()
			for card: StringName in lists[at]:
				by_slot.append(int(levels.get(String(card), 1)))
			_boss.caster.set_staff(at, lists[at], by_slot)
	var walk := PackedVector2Array()
	var path: String = "user://patterns/%s.walk" % name
	if _walks and FileAccess.file_exists(path):
		walk = FileAccess.get_file_as_bytes(path).to_vector2_array()
	_set_cover()
	_boss_mind.goal = AIStation.rest_spot((_boss.home_controller as AIController).brain)
	if pattern.has("at"): _boss_mind.goal = Vector2(pattern["at"][0], pattern["at"][1])
	_walker.goal = walk[0] if not walk.is_empty() else (Vector2(pattern["me"][0], pattern["me"][1]) if pattern.has("me") else _boss_mind.goal + Vector2(-88.0, -72.0))
	_boss_mind.aim_at = _wizard
	_boss_mind.fixed = Vector2.ZERO if pattern.get("aimed", false) else Vector2.from_angle(float(pattern.get("dir", 2.85))) * 100.0
	if not walk.is_empty():
		_wizard.global_position = walk[0]
		_wizard.reset_physics_interpolation()
	if not walk.is_empty(): _wizard.global_position = walk[0]
	else: _wizard.global_position = _walker.goal
	await _wait(150)
	var out := FileAccess.open("user://patterns/%s.shots" % name, FileAccess.WRITE)
	var ticks: int = int((float(pattern["seconds"]) + float(pattern.get("after", 2.0))) * 60.0)
	_boss_mind.aim_at = _wizard if pattern.get("aimed", false) else null
	_pose(pattern.get("pose", {}))
	_hits = 0; print("PATTSTART ", Engine.get_physics_frames())
	var most: int = 0
	var spent: int = 0
	var worst: int = 0
	for tick in ticks:
		var now: float = tick / 60.0
		var held: int = 0
		for at in staffs.size():
			if now >= float(staffs[at].get("from", 0.0)) and now < float(staffs[at].get("to", pattern["seconds"])):
				held |= 1 << at
		_boss_mind.held = held
		if pattern.get("hunts", false): _boss_mind.goal = _wizard.place() + (_boss.place() - _wizard.place()).normalized() * 40.0
		if _dodges and tick % ReaderScript.LOOK_EVERY == 0:
			_walker.goal = _reader.way_out(_wizard, _boss.place(), _floor)
		_walker.held = 1 if (_walks or _dodges) and not _quiet else 0
		if not walk.is_empty():
			_walker.goal = walk[mini(tick + 2, walk.size() - 1)]
		var began: int = Time.get_ticks_usec()
		await physics_frame
		var took: int = Time.get_ticks_usec() - began
		spent += took
		worst = maxi(worst, took)
		most = maxi(most, _write(out))
		_heal()
		if _every > 0 and tick % _every == 0 and tick >= _from:
			save(await grab(), "clip_%s_%04d" % [name, tick / _every])
	_boss_mind.held = 0
	_walker.held = 0
	out.close()
	print("PATTERN %s: %d hits on the wizard, %d shots at most, frame %.1f / %.1f ms" % [name, _hits, most, spent / 1000.0 / ticks, worst / 1000.0])


## This tick's shots (place, radius, 0) and beams (place, end, width as a second row), and first how many
## of each, the boss's place and the wizard's.
func _write(out: FileAccess) -> int:
	_reader.look(_boss.projectiles, _boss.spells)
	var hurt: Vector2 = _wizard.place() + _wizard.body_offset
	var rows := PackedFloat32Array([_reader.shots.size(), _reader.beams.size(), _boss.place().x, _boss.place().y, hurt.x, hurt.y])
	for shot: Vector3 in _reader.shots.values():
		rows.append_array([shot.x, shot.y, shot.z])
	for beam: PackedFloat32Array in _reader.beams.values():
		rows.append_array(beam)
	out.store_buffer(rows.to_byte_array())
	return _reader.shots.size()


func _on_hit(_caster: int, target: Node, _amount: float, _at: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
	if target == _wizard and kind != &"heal":
		_hits += 1
		print("PATTHIT ", Engine.get_physics_frames(), " ", kind, " ", _shot, " ", _card, " ", _amount, " me ", _wizard.place(), " at ", _at, " by ", _caster)
