extends "res://tests/support/screenshot.gd"
## The players' staffs doing everything a body does (docs/milestones/player-looks.md), as strips of
## frames at the game's zoom, twice as big: one staff in an empty room, a cell every few ticks,
## so a stiff or jumping look shows. Each moment is a `player_<name>` strip; `--moments=<name>,<name>`
## (after `--`) takes those alone.
##
## A moment is a row of MOMENTS: its method, called with the tick each cell is about to be drawn at
## (`_<name>(tick)`: it presses, hits or casts), the ticks between its cells and how many there are.
##
## `--moments=fight` is the one that is no strip: four players among imps and their shots, whole
## screens a few ticks apart (`player_fight_<n>`), to see that the looks stay readable in a crowd.

const STAFF: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")
const IMP_SCENE := preload("res://content/enemies/ember_imp/ember_imp.tscn")
const IMP_DATA := preload("res://content/enemies/ember_imp/ember_imp.tres")
## Half of what a cell shows (px).
const HALF: Vector2i = Vector2i(34, 26)
const ZOOM: int = 2
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const MOMENTS: Dictionary[StringName, Vector2i] = {
	&"hover": Vector2i(16, 9),
	&"start": Vector2i(2, 9),
	&"turn": Vector2i(2, 9),
	&"stop": Vector2i(3, 9),
	&"walk_up": Vector2i(3, 9),
	&"aim": Vector2i(3, 9),
	&"cast_light": Vector2i(2, 9),
	&"cast_heavy": Vector2i(4, 9),
	&"cast_beam": Vector2i(6, 9),
	&"cast_fire": Vector2i(4, 9),
	&"cast_frost": Vector2i(6, 9),
	&"cast_lightning": Vector2i(6, 9),
	&"cast_empty": Vector2i(2, 9),
	&"dash": Vector2i(3, 12),
	&"hit": Vector2i(2, 9),
	&"hit_dash": Vector2i(2, 12),
	&"burn": Vector2i(10, 9),
	&"freeze": Vector2i(6, 9),
	&"low_health": Vector2i(10, 9),
	&"downed": Vector2i(3, 12),
	&"downed_cast": Vector2i(3, 12),
	&"revived": Vector2i(3, 12),
	&"swap": Vector2i(2, 9),
	&"arrive_teleport": Vector2i(2, 12),
	&"pick_up": Vector2i(2, 9),
	&"win": Vector2i(7, 12),
	&"possess": Vector2i(4, 12),
	&"possess_home": Vector2i(4, 12),
	&"morph_hammer": Vector2i(3, 12),
	&"morph_katana": Vector2i(2, 12),
	&"morph_spear": Vector2i(3, 12),
	&"morph_scythe": Vector2i(3, 12),
	&"morph_whip": Vector2i(3, 12),
	&"morph_flail": Vector2i(3, 12),
	&"morph_claws": Vector2i(2, 12),
	&"morph_chakram": Vector2i(3, 12),
	&"morph_bazooka": Vector2i(3, 12),
	&"morph_broken": Vector2i(3, 12),
}

## The moments whose cells follow the staff (it goes far).
const FOLLOWED: Array[StringName] = [&"dash", &"hit_dash", &"arrive_teleport", &"morph_broken"]

## The fight: how many screens and the ticks between them, and where its players and imps stand from its middle.
const FIGHT: Vector2i = Vector2i(7, 3)
const FIGHTERS: Array[Vector2] = [Vector2(-70.0, -20.0), Vector2(-30.0, 45.0), Vector2(60.0, 40.0), Vector2(45.0, -40.0)]
const FOES: Array[Vector2] = [Vector2(-130.0, 0.0), Vector2(0.0, -70.0), Vector2(130.0, 0.0), Vector2(20.0, 80.0), Vector2(-90.0, 70.0), Vector2(110.0, -60.0)]
## Its middle from where the first player starts, in the open of the room.
const FIGHT_MIDDLE: Vector2 = Vector2(45.0, -45.0)
const FIGHT_CARDS: Array[StringName] = [&"bolt", &"hammer", &"bolt", &"katana"]

var _input: Node = null
var _flow: Node = null
var _spells: Node = null
var _combat: Node = null
var _body: Actor = null
var _home: Vector2 = Vector2.ZERO
var _imp: Actor = null
var _possession: Possession = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Combat", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_combat = root.get_node("Combat")
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), PINNED_ROOM, &"", RoomKind.FILL_NONE))
	# A second player far off, so the first going down does not end the run.
	_input.call("add_virtual_device", 0)
	_input.call("add_virtual_device", 1)
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--moments="):
			only = arg.trim_prefix("--moments=").split(",")
	if only.has("fight"):
		_input.call("add_virtual_device", 2)
		_input.call("add_virtual_device", 3)
	_flow.call("start_run", 0)
	await settle(90)
	_body = _flow.call("get_wizard", 0) as Actor
	if _body == null:
		fail("there is no wizard for player 1")
		return
	_home = _body.global_position
	Actor.set_place_of(_flow.call("get_wizard", 1) as Actor, _home + Vector2(120.0, 60.0))
	if only.has("fight"):
		await _fight()
		return
	for moment in MOMENTS:
		if only.is_empty() or only.has(String(moment)):
			await _strip(moment, MOMENTS[moment])


## Four players at once: one casting on the walk, one hit, one going down and one swinging a morph.
func _fight() -> void:
	var players: Array[Actor] = []
	for seat in FIGHTERS.size():
		players.append(_flow.call("get_wizard", seat) as Actor)
		Actor.set_place_of(players[seat], _home + FIGHT_MIDDLE + FIGHTERS[seat])
		_input.call("send_virtual_aim", seat, -FIGHTERS[seat].normalized() if seat % 2 == 0 else FIGHTERS[seat].normalized())
		_spells.call("install_staff", players[seat].id, 0, _spells.call("compile_staff", [FIGHT_CARDS[seat]] as Array[StringName], STAFF))
	await settle(60)
	var foes: Array[Actor] = []
	for at in FOES:
		_bring_imp(_home + FIGHT_MIDDLE + at - _body.global_position)
		foes.append(_imp)
	await settle(130)
	_input.call("send_virtual", 0, &"move_right", 1.0)
	_input.call("send_virtual", 2, &"move_left", 1.0)
	for seat in FIGHTERS.size():
		_spells.call("cast_staff", players[seat].id, 0, players[seat].muzzle_position(), players[seat].aim, 100.0)
	await settle(8)
	_combat.call("hit", foes[2].id, players[2], 12.0, Vector2.LEFT, 0.0)
	_combat.call("hit", foes[1].id, players[1], 500.0, Vector2.DOWN, 0.0)
	for n in FIGHT.x:
		save(await grab(), "player_fight_%d" % n)
		await settle(FIGHT.y)


func _strip(moment: StringName, times: Vector2i) -> void:
	await _rest()
	var cell: Vector2i = HALF * 2 * sheet_scale()
	var strip := Image.create_empty((cell.x + 2) * times.y - 2, cell.y, false, Image.FORMAT_RGBA8)
	var tick: int = 0
	var play := Callable(self, "_" + String(moment))
	for at in times.y:
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var middle: Vector2 = (_body.global_position if FOLLOWED.has(moment) else _home) + Vector2(0.0, -12.0)
		strip.blit_rect(crop_round(image, on_screen(middle), HALF), Rect2i(Vector2i.ZERO, cell), Vector2i(at * (cell.x + 2), 0))
		for n in times.x:
			play.call(tick)
			tick += 1
			await process_frame
	strip.resize(strip.get_width() * ZOOM, strip.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	save(strip, "player_" + String(moment))


## The staff standing whole in the middle of its room, aiming to the right, nothing in the air.
func _rest() -> void:
	if _possession != null:
		if _possession.left > 0.0:
			_possession.end()
		_possession = null
	if is_instance_valid(_imp):
		_imp.queue_free()
	_imp = null
	if _body.is_downed():
		Downed.of(_body).revive(0, 100.0)
	_walk(Vector2.ZERO)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(150)
	_body.health.reset(_body.health.max_health)
	_wear([&"bolt"])
	Actor.set_place_of(_body, _home)
	await settle(40)


func _wear(cards: Array[StringName]) -> void:
	_spells.call("install_staff", _body.id, 0, _spells.call("compile_staff", cards, STAFF))


func _cast(cards: Array[StringName], way: Vector2 = Vector2.RIGHT) -> void:
	_wear(cards)
	_spells.call("cast_staff", _body.id, 0, _body.global_position, way, 100.0)


func _walk(way: Vector2) -> void:
	var strengths: Array[float] = [-way.x, way.x, -way.y, way.y]
	for at in MOVES.size():
		_input.call("send_virtual", 0, MOVES[at], maxf(strengths[at], 0.0))


## A blow that pushes it along `push`, by an imp standing on the side it comes from.
func _hurt(push: Vector2, amount: float = 12.0) -> void:
	if _imp == null:
		_bring_imp(-push * 80.0)
	_combat.call("hit", _imp.id, _body, amount, push, 0.0)


func _bring_imp(off: Vector2) -> void:
	_imp = IMP_SCENE.instantiate() as Actor
	_imp.data = IMP_DATA
	root.add_child(_imp)
	Actor.set_place_of(_imp, _body.global_position + off)


func _hover(_tick: int) -> void:
	pass


func _start(tick: int) -> void:
	if tick == 2:
		_walk(Vector2.RIGHT)


func _turn(tick: int) -> void:
	if tick == 0:
		_walk(Vector2.RIGHT)
	elif tick == 8:
		_walk(Vector2.LEFT)


func _stop(tick: int) -> void:
	if tick == 0:
		Actor.set_place_of(_body, _home + Vector2(-18.0, 0.0))
		_walk(Vector2.RIGHT)
	elif tick == 11:
		_walk(Vector2.ZERO)


func _walk_up(tick: int) -> void:
	if tick == 0:
		Actor.set_place_of(_body, _home + Vector2(0.0, 14.0))
		_walk(Vector2.UP)
	elif tick == 16:
		_walk(Vector2.ZERO)


func _aim(tick: int) -> void:
	_input.call("send_virtual_aim", 0, Vector2.RIGHT.rotated(tick * TAU / 24.0))


func _cast_light(tick: int) -> void:
	if tick == 2:
		tap(0, &"staff_1")


func _cast_heavy(tick: int) -> void:
	if tick == 2:
		_cast([&"heavy", &"bigger", &"rocket"])


func _cast_beam(tick: int) -> void:
	if tick == 2:
		_cast([&"beam"])


## A light spell, a heavy one and a held one, each in an element of its own.
func _cast_fire(tick: int) -> void:
	if tick == 2:
		_cast([&"fire", &"bolt"])


func _cast_frost(tick: int) -> void:
	if tick == 2:
		_cast([&"frost", &"heavy", &"bigger", &"lob"])


func _cast_lightning(tick: int) -> void:
	if tick == 2:
		_cast([&"lightning", &"beam"])


func _cast_empty(tick: int) -> void:
	_body.caster.set_mana(0, 0.0)
	if tick == 2:
		tap(0, &"staff_1")


func _dash(tick: int) -> void:
	if tick == 0:
		Actor.set_place_of(_body, _home + Vector2(-26.0, 0.0))
	elif tick == 4:
		_cast([&"dash"])


func _hit(tick: int) -> void:
	if tick == 2:
		_hurt(Vector2.LEFT)


func _hit_dash(tick: int) -> void:
	_dash(tick)
	if tick == 10:
		_hurt(Vector2.LEFT)


func _burn(tick: int) -> void:
	if tick == 2:
		_combat.call("apply_status", 41, _body, &"burn", 2.0, 3.0)


func _freeze(tick: int) -> void:
	if tick == 2 or tick == 4 or tick == 6:
		_combat.call("apply_status", 41, _body, &"chill", 1.0, 30.0)


func _low_health(tick: int) -> void:
	if tick == 0:
		_body.health.reset(12.0)


func _downed(tick: int) -> void:
	if tick == 2:
		_hurt(Vector2.LEFT, 500.0)


func _downed_cast(tick: int) -> void:
	if tick == 0:
		_cast([&"hammer"])
	elif tick == 12:
		_hurt(Vector2.LEFT, 500.0)


func _revived(tick: int) -> void:
	if tick == 0 and not _body.is_downed():
		_hurt(Vector2.LEFT, 500.0)
	elif tick == 6:
		Downed.of(_body).revive(0)


func _swap(tick: int) -> void:
	if tick == 2:
		tap(0, &"staff_2")


func _arrive_teleport(tick: int) -> void:
	if tick == 0:
		Actor.set_place_of(_body, _home + Vector2(-26.0, 0.0))
	elif tick == 4:
		_cast([&"teleport"])


func _pick_up(tick: int) -> void:
	if tick == 2:
		_body.events.item_picked_up.emit(_body.id, &"card", &"bolt", _body.global_position)


## The moment alone (the run goes on: its end's screen would cover it).
func _win(tick: int) -> void:
	if tick == 4:
		_wins()


func _wins() -> void:
	for look in _body.get_children():
		if look.has_method(&"_on_run_ended"):
			look.call(&"_on_run_ended", true)


func _possess(tick: int) -> void:
	if tick == 0:
		_bring_imp(Vector2(24.0, 0.0))
	elif tick == 6:
		_possession = Possession.begin(_body, _imp, 30.0)


func _possess_home(tick: int) -> void:
	_possess(tick)
	if tick == 20 and _possession != null:
		_possession.end()
		_possession = null


func _morph_hammer(tick: int) -> void:
	_cast_at(tick, [&"hammer"])


func _morph_katana(tick: int) -> void:
	_cast_at(tick, [&"katana"])


func _morph_spear(tick: int) -> void:
	_cast_at(tick, [&"javelin"])


func _morph_scythe(tick: int) -> void:
	_cast_at(tick, [&"scythe"])


func _morph_whip(tick: int) -> void:
	_cast_at(tick, [&"whip"])


func _morph_flail(tick: int) -> void:
	_cast_at(tick, [&"flail"])


func _morph_claws(tick: int) -> void:
	_cast_at(tick, [&"claws"])


func _morph_chakram(tick: int) -> void:
	_cast_at(tick, [&"chakram"])


func _morph_bazooka(tick: int) -> void:
	_cast_at(tick, [&"rocket"])


## A scythe broken off by a dash.
func _morph_broken(tick: int) -> void:
	_cast_at(tick, [&"scythe"])
	if tick == 12:
		_spells.call("install_staff", _body.id, 1, _spells.call("compile_staff", [&"dash"] as Array[StringName], STAFF))
		_spells.call("cast_staff", _body.id, 1, _body.global_position, Vector2.LEFT, 100.0)


func _cast_at(tick: int, cards: Array[StringName]) -> void:
	if tick == 2:
		_cast(cards)
