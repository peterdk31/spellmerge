extends "res://tests/support/screenshot.gd"
## Every room of a biome, the graveyard's unless `-- --biome=<id>` names another (docs/milestones/graveyard.md, GY8;
## docs/milestones/crypt-looks.md):
##
## - `<id>_rest`: the whole room with nobody fighting in it, the camera held out to show all of it, and
##   the chests of a room that holds some (its kind's, a treasure or a secret room's) lying in it;
## - `<id>_fight`: the room as four players see it a few seconds into its fight, casting at the nearest
##   foe (the boss's hall: its boss; a room no fight stands in has none);
## - `<id>_open`: a special room (a shop, a Spellmerger, a fountain) as four players walk into it, what
##   it holds standing in it, as it does in its rest picture.
##
## `-- --room=<id>` takes one room only (`--room=<id>,<id>` a few); `--ambient=<share>` shows them in another light
## (bodies lifted out of it as much more) and names the
## pictures `<id>_rest_<percent>`, for a choice between looks. A fight is played from one seed, so two
## runs of a room show the same moment.

## Frames the room settles for its rest picture, and the fight runs for its own.
const REST_FRAMES: int = 120
const FIGHT_FRAMES: int = 240
const BUDGET: int = 18
const FIGHT_SEED: int = 5
const ELITE_CARDS: Array[StringName] = [&"faster", &"bigger", &"pierce", &"homing"]

## What `--ambient` named (-1: the rooms' own light), and the end of the pictures' names for it.
var _ambient: float = -1.0
var _biome: StringName = &"graveyard"
var _named: String = ""

var _flow: Node = null
var _input: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	for seat in 4:
		_input.call("add_virtual_device", seat)
	root.get_node("Feel").call("set_spell_light", true)
	var only: PackedStringArray = []
	for word: String in OS.get_cmdline_user_args():
		only = word.trim_prefix("--room=").split(",") if word.begins_with("--room=") else only
		if word.begins_with("--biome="):
			_biome = StringName(word.trim_prefix("--biome="))
		if word.begins_with("--ambient="):
			_ambient = word.trim_prefix("--ambient=").to_float()
			_named = "_%d" % roundi(_ambient * 100.0)
	for item: Resource in root.get_node("Registry").call("get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != _biome or room.kinds.is_empty() or String(room.id).begins_with(PinnedRun.PREFIX):
			continue
		if not only.is_empty() and not only.has(String(room.id)):
			continue
		var kind: RoomKind = _kind_of(room)
		var special: bool = RoomKind.SPECIAL_FILLS.has(kind.fill)
		await _rest(room, kind.fill if special else RoomKind.FILL_NONE)
		if special:
			save(await grab(), "%s_open%s" % [room.id, _named])
		elif kind.holds_fight():
			await _fight(room, kind.fill)


## The first kind `room` hosts.
func _kind_of(room: RoomBase) -> RoomKind:
	return root.get_node("Registry").call("get_resource", &"room_kinds", room.kinds[0]) as RoomKind


## The whole room, filled by `fill` (none: its foes taken out) and the wizards hidden; as it was after.
func _rest(room: RoomBase, fill: StringName) -> void:
	if not await _start(room, fill):
		return
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	var feel: Node = root.get_node("Feel")
	var size: Vector2 = room.places().size
	var wizard := _flow.call("get_wizard", 0) as Actor
	var middle: Vector2 = wizard.global_position - room.places().player_spawns[0] + size * 0.5
	_wizards(false)
	await settle(REST_FRAMES)
	# Feel held for the picture: its party camera eases the zoom back every frame.
	feel.set_process(false)
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / size.y) * float(PictureGrid.scale_in(root)))
	camera.position = middle
	_hud(false)
	await settle(2)
	save(await grab(), "%s_rest%s" % [room.id, _named])
	_hud(true)
	_wizards(true)
	feel.set_process(true)
	await settle(REST_FRAMES)


func _fight(room: RoomBase, fill: StringName) -> void:
	if not await _start(room, fill):
		return
	for seat in 4:
		_input.call("send_virtual", seat, &"staff_1", 1.0)
	for frame in FIGHT_FRAMES:
		for seat in 4:
			_input.call("send_virtual_aim", seat, _aim(seat))
		await physics_frame
	save(await grab(), "%s_fight%s" % [room.id, _named])
	for seat in 4:
		_input.call("send_virtual", seat, &"staff_1", 0.0)


## A run of `room` alone, filled by `fill`.
func _start(room: RoomBase, fill: StringName) -> bool:
	_flow.call("stop_run")
	var copy := room.duplicate() as RoomBase
	copy.id = StringName("%s_%s" % [room.id, fill])
	if _ambient >= 0.0:
		copy.ambient = _ambient
		copy.body_lift = snappedf(clampf(0.93 / _ambient, 1.0, 3.0), 0.05)
	seed(FIGHT_SEED)
	var registry: Node = root.get_node("Registry")
	var run_id: StringName = PinnedRun.pin(registry, copy, &"", fill, BUDGET)
	# What a shop sells and an elite is given, which a pinned run names none of.
	(registry.call("get_resource", &"room_kinds", run_id) as RoomKind).shelf = _kind_of(room).shelf
	(registry.call("get_resource", &"runs", run_id) as RunDefinition).biomes[0].elite_cards = ELITE_CARDS
	if fill == RoomKind.FILL_NONE and _kind_of(room).fill == RoomKind.FILL_NONE:
		(registry.call("get_resource", &"room_kinds", run_id) as RoomKind).rewards = _kind_of(room).rewards
	_flow.set("run_id_to_play", run_id)
	# A pinned run's room is its first, where the biome's mini boss does not fight yet: its depth is put
	# back once the map is made.
	var depths: Dictionary[EnemyBase, int] = {}
	if fill == RoomKind.FILL_MINI_BOSS:
		for boss: EnemyBase in (registry.call("run_content") as RunContent).mini_boss_pool(room.biome, EnemyBase.MOST_MIN_DEPTH):
			depths[boss] = boss.min_depth
			boss.min_depth = 0
	var started: bool = _flow.call("start_run", 0)
	for boss in depths:
		boss.min_depth = depths[boss]
	if not started:
		fail("the run of %s did not start" % room.id)
		return false
	await settle(30)
	return true


## From the wizard of `seat` to the nearest foe standing (up with none).
func _aim(seat: int) -> Vector2:
	var wizard := _flow.call("get_wizard", seat) as Actor
	var way := Vector2.UP
	var nearest: float = INF
	for foe: Variant in _flow.get("_enemies"):
		if wizard == null or not is_instance_valid(foe):
			continue
		var to: Vector2 = (foe as Node2D).global_position - wizard.global_position
		if to.length() < nearest and to.length() > 1.0:
			nearest = to.length()
			way = to.normalized()
	return way


func _wizards(shown: bool) -> void:
	for seat in 4:
		var body := _flow.call("get_wizard", seat) as Actor
		if body != null:
			body.visible = shown


func _hud(on: bool) -> void:
	var hud: Node = root.get_node_or_null("Hud")
	if hud != null:
		hud.set("visible", on)
