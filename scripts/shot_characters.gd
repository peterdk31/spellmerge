extends "res://tests/support/screenshot.gd"
## Throwaway: the four characters' rooms, mocked in the real game (docs/milestones/character-rooms.md).
## SHOTS_ART: the folder of the drawn pieces.

const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const ROOMS: Array[Dictionary] = [
	{"id": "angel", "tall": 124, "lift": 1.5, "biome": &"crypt", "room": &"crypt_fountain", "say": "You fell? Good. That's how I got here too.",
		"who": Vector2(0, 0), "player": Vector2(-34, 50), "props": [["fir", Vector2(-76, -22)]], "flat": []},
	{"id": "mentor", "tall": 124, "lift": 1.7, "biome": &"graveyard", "room": &"grave_rest", "say": "Who taught you that? Oh. I did.",
		"who": Vector2(28, -14), "player": Vector2(-34, 46), "props": [["blackboard", Vector2(-52, -36)], ["stool", Vector2(-70, 38)], ["stool", Vector2(-10, 62)], ["stool", Vector2(30, 52)]], "flat": []},
	{"id": "trickster", "tall": 124, "lift": 1.45, "biome": &"gardens", "room": &"gardens_rest", "say": "Nobody reads the small print. I adore nobody.",
		"who": Vector2(0, 0), "player": Vector2(-30, 54), "props": [["bunting", Vector2(0, -24)]], "flat": [["rug", Vector2(0, 2)]]},
	{"id": "veteran", "tall": 134, "lift": 1.0, "biome": &"shore", "room": &"shore_rest", "say": "Forty wasps, there were. Four hundred.",
		"who": Vector2(18, 0), "player": Vector2(-36, 52), "props": [["camp", Vector2(-50, 6)], ["nest", Vector2(74, -14)], ["wasp", Vector2(92, -50)]], "flat": []},
]


var _lift: float = 1.0
var _sheet: ImageTexture = null


class Over extends Node2D:
	var line: String = ""
	var at: Vector2 = Vector2.ZERO
	func _draw() -> void:
		FolkSpeech.draw(self, line, at, 1.0, 10)


class Shade extends Node2D:
	var wide: float = 16.0
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, wide, Color(0.05, 0.04, 0.08, 0.45))


func _init() -> void:
	pin_room = false


func take() -> void:
	settle_frames = 30
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var flow: Node = root.get_node("Flow")
	var only: String = OS.get_environment("SHOTS_PART")
	if only == "" or only == "doors":
		await _doors(flow)
	for plan: Dictionary in ROOMS:
		if only != "" and only != plan.id:
			continue
		var map: ChamberMap = HandMade.made([plan.room, &"arena_05"] as Array[StringName], [&"start", &"chamber_cards"] as Array[StringName], [Vector2i(0, 1)] as Array[Vector2i])
		map.biome = plan.biome
		map.biome_ids = [plan.biome, &"crypt"] as Array[StringName]
		if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new()] as Array[RoomFight]):
			fail("no run: %s" % [HandMade.problems(root.get_node("Registry"), map)])
			return
		await settle(100)
		var wizard := flow.call("get_wizard", 0) as Actor
		var biome: BiomeWorld = flow.get("biome") as BiomeWorld
		var middle: Vector2 = biome.room_rect(0).get_center() + Vector2(0, 8)
		var world: Node2D = wizard.get_parent() as Node2D
		_lift = plan.lift * 0.9
		for row: Array in plan.flat:
			_put(world, row[0], middle + (row[1] as Vector2), 0.0, -1)
		for row: Array in plan.props:
			_put(world, row[0], middle + (row[1] as Vector2), 0.0 if row[0] in ["bunting", "wasp"] else 15.0)
		var at: Vector2 = middle + (plan.who as Vector2)
		_lift = plan.lift
		_put(world, "who_%s" % plan.id, at, 17.0)
		for i in 3:
			_put(world, "%s_%d" % [plan.id, i + 1], at + Vector2(float(i - 1) * 30.0, 30.0 + (4.0 if i == 1 else 0.0)), 7.0, 0, 11.0)
		var over := Over.new()
		over.line = plan.say
		over.at = at + Vector2(0, -float(plan.tall))
		over.z_index = 100
		world.add_child(over)
		wizard.set_place(middle + (plan.player as Vector2))
		await settle(120)
		var feel: Node = root.get_node("Feel")
		feel.set_process(false)
		var camera: Camera2D = root.get_viewport().get_camera_2d()
		camera.offset = Vector2.ZERO
		camera.global_position = middle + Vector2(0.0, -16.0)
		camera.reset_smoothing()
		await settle(4)
		await shot("room_%s" % plan.id)
		feel.set_process(true)
		flow.call("stop_run")
		await settle(10)


## The drawing `name` with its foot at `at`, `up` over the floor, a shadow `wide` under it.
func _put(world: Node2D, name: String, at: Vector2, wide: float, z: int = 0, up: float = 0.0) -> void:
	var image := Image.load_from_file(OS.get_environment("SHOTS_ART").path_join(name + ".png"))
	var held := Node2D.new()
	held.position = at
	held.z_index = z
	if wide > 0.0:
		var shade := Shade.new()
		shade.wide = wide
		held.add_child(shade)
	var art := Sprite2D.new()
	art.texture = ImageTexture.create_from_image(image)
	art.scale = Vector2(0.5, 0.5)
	art.centered = true
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The foot of a standing piece lies 6 art units over its picture's lower edge, a character's 8; flat ones lie on their middle.
	var foot: float = 0.0 if z < 0 else float(image.get_height()) * 0.25 - (8.0 if name.begins_with("who_") else 6.0)
	art.position = Vector2(0, -foot - up)
	art.modulate = Color(_lift, _lift, _lift)
	held.add_child(art)
	world.add_child(held)


## Two doors side by side: the Angel's sign painted over the treasure room's on the sheet, beside a relic fight's.
func _doors(flow: Node) -> void:
	var registry: Node = root.get_node("Registry")
	var icon: AtlasTexture = (registry.call("get_resource", &"room_kinds", &"treasure") as RoomKind).icon as AtlasTexture
	var sheet: Image = Image.load_from_file("res://art/room_kinds/icons@2x.png")
	var sign: Image = Image.load_from_file(OS.get_environment("SHOTS_ART").path_join("sign_angel_64.png"))
	sheet.convert(Image.FORMAT_RGBA8)
	sign.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(sign, Rect2i(0, 0, 64, 64), Vector2i(icon.region.position))
	var small: Image = Image.load_from_file(OS.get_environment("SHOTS_ART").path_join("sign_angel_48.png"))
	small.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(small, Rect2i(0, 0, 48, 48), Vector2i(icon.region.position) + Vector2i(0, 64))
	for row: Array in [[32, 112], [24, 144]]:
		var less: Image = sign.duplicate() as Image
		less.resize(row[0], row[0], Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(less, Rect2i(0, 0, row[0], row[0]), Vector2i(icon.region.position) + Vector2i(0, row[1]))
	_sheet = ImageTexture.create_from_image(sheet)
	RenderingServer.texture_replace(icon.atlas.get_rid(), _sheet.get_rid())
	var map: ChamberMap = HandMade.made([&"crypt_start", &"crypt_fountain", &"arena_05"] as Array[StringName], [&"start", &"treasure", &"chamber_relic"] as Array[StringName], [Vector2i(0, 1), Vector2i(0, 2)] as Array[Vector2i])
	if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]):
		fail("no run")
		return
	await settle(60)
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	(flow.call("get_wizard", 0) as Actor).set_place((doors.zone_of(0).get_center() + doors.zone_of(1).get_center()) * 0.5 + Vector2(0, 20))
	await settle(200)
	await shot("doors")
	flow.call("stop_run")
	await settle(10)
