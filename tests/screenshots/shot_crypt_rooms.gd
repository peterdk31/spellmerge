extends "res://tests/support/screenshot.gd"
## The crypt's rooms as they are played (docs/milestones/crypt-looks.md, "The candle bank"): the whole room from
## further off as `crypt_<room>_whole`, and, where foes come, a fight in it as `crypt_<room>`: the wizard at the
## players' places, foes at the enemies', everyone's shots in the air. `SHOTS_PART=arena_01,crypt_lair`, say:
## those rooms alone; `SHOTS_LOOK=whole` leaves the fights out,
## `SHOTS_LOOK=party` has four wizards of all colours fight with fire, the whole room in the picture (`crypt_<room>_party`);
## `SHOTS_MIRROR=2` lays them mirrored (`PieceShape.MIRROR_X` 1, `MIRROR_Y` 2), as `crypt_<room>_whole_mirror_2`.

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const FOES: Array[EnemyBase] = [
	preload("res://content/enemies/splinter/splinter.tres"),
	preload("res://content/enemies/crypt_mite/crypt_mite.tres"),
	preload("res://content/enemies/spitter/spitter.tres"),
	preload("res://content/enemies/ember_imp/ember_imp.tres"),
]
const ROOMS: Dictionary[String, RoomBase] = {
	"arena_01": preload("res://content/rooms/crypt/arena_01.tres"),
	"arena_02": preload("res://content/rooms/crypt/arena_02.tres"),
	"arena_03": preload("res://content/rooms/crypt/arena_03.tres"),
	"arena_04": preload("res://content/rooms/crypt/arena_04.tres"),
	"arena_05": preload("res://content/rooms/crypt/arena_05/arena_05.tres"),
	"arena_06": preload("res://content/rooms/crypt/arena_06/arena_06.tres"),
	"arena_07": preload("res://content/rooms/crypt/arena_07/arena_07.tres"),
	"arena_08": preload("res://content/rooms/crypt/arena_08/arena_08.tres"),
	"arena_09": preload("res://content/rooms/crypt/arena_09/arena_09.tres"),
	"arena_10": preload("res://content/rooms/crypt/arena_10/arena_10.tres"),
	"arena_11": preload("res://content/rooms/crypt/arena_11/arena_11.tres"),
	"arena_12": preload("res://content/rooms/crypt/arena_12/arena_12.tres"),
	"arena_13": preload("res://content/rooms/crypt/arena_13/arena_13.tres"),
	"arena_14": preload("res://content/rooms/crypt/arena_14/arena_14.tres"),
	"arena_15": preload("res://content/rooms/crypt/arena_15/arena_15.tres"),
	"arena_16": preload("res://content/rooms/crypt/arena_16/arena_16.tres"),
	"arena_17": preload("res://content/rooms/crypt/arena_17/arena_17.tres"),
	"arena_18": preload("res://content/rooms/crypt/arena_18/arena_18.tres"),
	"arena_19": preload("res://content/rooms/crypt/arena_19/arena_19.tres"),
	"arena_20": preload("res://content/rooms/crypt/arena_20/arena_20.tres"),
	"boss_broom": preload("res://content/rooms/crypt/boss_broom/boss_broom.tres"),
	"crypt_challenge": preload("res://content/rooms/crypt/crypt_challenge/crypt_challenge.tres"),
	"crypt_fountain": preload("res://content/rooms/crypt/crypt_fountain/crypt_fountain.tres"),
	"crypt_lair": preload("res://content/rooms/crypt/crypt_lair/crypt_lair.tres"),
	"crypt_magician": preload("res://content/rooms/crypt/crypt_magician/crypt_magician.tres"),
	"crypt_puzzle_beam": preload("res://content/rooms/crypt/crypt_puzzle_beam/crypt_puzzle_beam.tres"),
	"crypt_puzzle_runes": preload("res://content/rooms/crypt/crypt_puzzle_runes/crypt_puzzle_runes.tres"),
	"crypt_rescue": preload("res://content/rooms/crypt/crypt_rescue/crypt_rescue.tres"),
	"crypt_secret_a": preload("res://content/rooms/crypt/crypt_secret_a/crypt_secret_a.tres"),
	"crypt_secret_b": preload("res://content/rooms/crypt/crypt_secret_b/crypt_secret_b.tres"),
	"crypt_shop": preload("res://content/rooms/crypt/crypt_shop/crypt_shop.tres"),
	"crypt_spellmerger": preload("res://content/rooms/crypt/crypt_spellmerger/crypt_spellmerger.tres"),
	"crypt_treasure": preload("res://content/rooms/crypt/crypt_treasure/crypt_treasure.tres"),
	"crypt_treasure_b": preload("res://content/rooms/crypt/crypt_treasure_b/crypt_treasure_b.tres"),
	"crypt_treasure_c": preload("res://content/rooms/crypt/crypt_treasure_c/crypt_treasure_c.tres"),
	"crypt_start": preload("res://content/rooms/crypt/start/crypt_start.tres"),
}
## How far before its place a shot starts (px).
const REACH: float = 15.0

var _party: bool = false


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Cover"]):
		return
	_party = OS.get_environment("SHOTS_LOOK") == "party"
	for seat in 4 if _party else 1:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	var asked: PackedStringArray = OS.get_environment("SHOTS_PART").split(",", false)
	var fights: bool = OS.get_environment("SHOTS_LOOK") != "whole"
	for shot_name: String in ROOMS:
		if asked.is_empty() or asked.has(shot_name):
			await _room(shot_name, ROOMS[shot_name], fights)


func _room(shot_name: String, room: RoomBase, fights: bool) -> void:
	var flow: Node = root.get_node("Flow")
	var mirror: int = OS.get_environment("SHOTS_MIRROR").to_int()
	if not (_start_mirrored(flow, room, mirror) if mirror != 0 else _start(flow, room)):
		fail("the run did not start in %s" % room.id)
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	await settle(120)
	for body: Variant in (flow.get("_enemies") as Array) + (flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var places: PackedVector2Array = _points(room, &"EnemySpawns")
	if fights and mirror == 0 and not places.is_empty():
		await _fight(shot_name, wizard, _middle(_points(room, &"PlayerSpawns")), places)
		if _party:
			await _party_fight(shot_name, room, places)
			flow.call("stop_run")
			await settle(10)
			return
	await _whole(shot_name + "_whole" + ("_mirror_%d" % mirror if mirror != 0 else ""), room)
	flow.call("stop_run")
	await settle(10)


func _start(flow: Node, room: RoomBase) -> bool:
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	return flow.call("start_run", 0)


## `room` alone, laid mirrored by `mirror`.
func _start_mirrored(flow: Node, room: RoomBase, mirror: int) -> bool:
	var map := BiomeMap.new()
	map.biome = room.biome
	map.add_room(room.id, Vector2.ZERO, mirror, &"start")
	map.work_out_depths()
	return flow.call("start_biome", 0, map, [RoomFight.new()] as Array[RoomFight])


func _fight(shot_name: String, wizard: Actor, at: Vector2, places: PackedVector2Array) -> void:
	var foes: Array[Actor] = []
	for i in mini(FOES.size(), places.size()):
		var foe: Actor = RoomContents.make_body(FOES[i]) as Actor
		wizard.get_parent().add_child(foe)
		foe.set_place(places[i])
		foes.append(foe)
	wizard.set_place(at)
	_install(wizard, [&"plus_two", &"bolt"])
	for foe in foes:
		_install(foe, [&"bolt"])
	await settle(20)
	for volley in 3:
		wizard.set_place(at)
		var up: Vector2 = at.direction_to(places[0])
		_cast(wizard, at + up * REACH, up)
		for i in foes.size():
			if not is_instance_valid(foes[i]):
				continue
			foes[i].set_place(places[i])
			var way: Vector2 = places[i].direction_to(at)
			_cast(foes[i], places[i] + way * REACH, way)
		await settle(9)
	await shot("crypt_" + shot_name)


## Four wizards at the players' places, fire from all of them at what foes are left.
func _party_fight(shot_name: String, room: RoomBase, places: PackedVector2Array) -> void:
	var spots: PackedVector2Array = _points(room, &"PlayerSpawns")
	var wizards: Array[Actor] = []
	for seat in 4:
		var wizard := root.get_node("Flow").call("get_wizard", seat) as Actor
		if wizard != null:
			_install(wizard, [&"plus_two", &"fire", &"bolt"])
			wizards.append(wizard)
	if wizards.size() < 4:
		fail("%d of four wizards in %s" % [wizards.size(), room.id])
	for volley in 4:
		for i in wizards.size():
			var at: Vector2 = spots[i % spots.size()]
			wizards[i].set_place(at)
			var way: Vector2 = at.direction_to(places[i % places.size()])
			_cast(wizards[i], at + way * REACH, way)
		await settle(9)
	await _whole(shot_name + "_party", room)


## The whole room in one picture, what stands over its lips too. Feel is held for it: its party camera eases the zoom back every frame.
func _whole(shot_name: String, room: RoomBase) -> void:
	var feel: Node = root.get_node("Feel")
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	var size: Vector2 = PieceShape.of_room(room).size
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, size * 0.5 + Vector2(0.0, -8.0))
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / (size.y + 128.0)) * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()
	await settle(3)
	await shot("crypt_" + shot_name)
	feel.process_mode = Node.PROCESS_MODE_INHERIT


## The markers' places under `holder` in `room`'s layout.
func _points(room: RoomBase, holder: StringName) -> PackedVector2Array:
	var layout: Node = room.scene.instantiate()
	var found := PackedVector2Array()
	if layout.has_node(NodePath(holder)):
		for marker: Node in layout.get_node(NodePath(holder)).get_children():
			found.append((marker as Node2D).position)
	layout.free()
	return found


func _middle(places: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for place: Vector2 in places:
		sum += place
	return sum / maxf(places.size(), 1.0)


func _install(body: Actor, cards: Array[StringName]) -> void:
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", body.id, 1, spells.call("compile_staff", cards, STAFF))


func _cast(body: Actor, from: Vector2, way: Vector2) -> void:
	root.get_node("Spells").call("cast_staff", body.id, 1, from, way, 100.0)
