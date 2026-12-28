extends "res://tests/support/screenshot.gd"
## Live beams in a dark room (the owner, 2026-12-14: shots and beams cast no light into the spell
## light; their own glow is their light). The crypt's nave (arena_02) with its candles lit,
## at a dark ambient (AMBIENT), and a plain, a fire, a frost and a lightning beam held on across it
## (`hold`). `beams_dark_room` is the whole screen, `beams_dark_room_3x` a crop round the middle.

const ActorSeats := preload("res://tests/support/actor_seats.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ROOM := preload("res://content/rooms/crypt/arena_02.tscn")
const STARTER := preload("res://content/wizard/staffs/curl/curl.tres")
## The room's light: a dark room, so a light that lifts it shows.
const AMBIENT: float = 0.55
const MIDDLE := Vector2(300.0, 170.0)
## Each row: the cards and the beam's start (each fires right).
const ROWS: Array = [
	[[&"hold", &"beam"], Vector2(70.0, 90.0)],
	[[&"hold", &"fire", &"beam"], Vector2(70.0, 150.0)],
	[[&"hold", &"frost", &"beam"], Vector2(70.0, 210.0)],
	[[&"hold", &"lightning", &"beam"], Vector2(70.0, 270.0)],
]


func take() -> void:
	if not need(["Spells", "Projectiles", "Feel"]):
		return
	settle_frames = 6
	var spells: Node = root.get_node("Spells")
	var projectiles: Node = root.get_node("Projectiles")
	var feel: Node = root.get_node("Feel")
	var actors: ActorSeats.ActorsScript = ActorSeats.autoload()
	if actors == null:
		fail("there is no Actors autoload")
		return
	var wizards: PackedInt32Array = ActorSeats.seat_wizards(actors, 1)
	var room: Node = ROOM.instantiate()
	GroundArtScript.wear_now(room, root.get_node("Registry") as RegistryScript, true)
	root.add_child(room)
	projectiles.call("set_bounds", Rect2(Vector2.ZERO, SCREEN))
	feel.call("set_spell_light", true)
	var light: Node = feel.call("light")
	if light == null:
		fail("no spell light with the setting on")
		return
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var cards: Array[StringName] = []
		cards.assign(row[0])
		spells.call("install_staff", wizards[0], i, spells.call("compile_staff", cards, STARTER))
		spells.call("cast_staff", wizards[0], i, row[1], Vector2.RIGHT, 100.0)
	await settle(20)
	if int(light.call("spot_count")) < 2:
		fail("the room's candles do not light, got %d" % int(light.call("spot_count")))
		return
	light.call("set_bands", 3)
	light.call("set_ambient", AMBIENT)
	await settle(6)
	var image: Image = await grab()
	save(image, "beams_dark_room")
	save_crop(image, MIDDLE, "beams_dark_room_3x", Vector2i(200, 110), 3)
