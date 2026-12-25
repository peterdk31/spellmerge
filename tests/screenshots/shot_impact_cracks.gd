extends "res://tests/support/screenshot.gd"
## The impact star and the floor cracks at size (the owner, 2026-12-18: "The star impact cracks does
## not look very well when they are enlarged. Please rework it and allow it to scale well in size"):
## a Hammer's impact cue played at a plain hammer's size, two Bigger's and four Bigger's (its head's
## striking end, `CarrierHammer.face_reach`: 6, 14 and 36), each its own caster, then a Leap's
## landing and a Lob's burst at their plain sizes. `impact_cracks_star` is a few frames after the
## blow (the star, the cracks white-hot), `impact_cracks_cooling` half a second on (the cracks cooled,
## fading), `impact_cracks_left` when the flashes are gone (the marks left on the floor); `impact_landings`
## is the Leap's and the Lob's, a few frames after and when they are gone.

const ActorsScript := preload("res://core/actors/actors.gd")
## The hammer's sizes (plain, two Bigger, four Bigger) and where each strikes.
const SIZES: Array[float] = [6.0, 14.0, 36.0]
const SPOTS: Array[Vector2] = [Vector2(60.0, 150.0), Vector2(170.0, 150.0), Vector2(450.0, 228.0)]
const NAMES: Array[String] = ["plain", "two Bigger", "four Bigger"]
## Frames from the blow to each shot (60 a second).
const STAR_FRAMES: int = 3
const COOLING_FRAMES: int = 30
const LEFT_FRAMES: int = 150


func take() -> void:
	if not need(["Feel", "Actors", "Events"]):
		return
	var feel: Node = root.get_node("Feel")
	var actors: ActorsScript = root.get_node("Actors") as ActorsScript
	var events: EventBus = EventBus.of(root)
	feel.set("drive_engine", false)
	_enter_room()
	actors.clear()
	_lay_floor()
	for i in SIZES.size():
		var actor: int = actors.open(ActorsScript.TEAM_WIZARDS, 0)
		_label("hammer, %s" % NAMES[i], SPOTS[i] + Vector2(-30.0, -128.0 if i == 2 else -50.0))
		events.emit_signal(&"cue_shown", actor, &"hammer", SPOTS[i], Vector2.RIGHT, SIZES[i], Color.WHITE, 0)
	for frame in STAR_FRAMES:
		await physics_frame
	save(await grab(), "impact_cracks_star")
	for frame in COOLING_FRAMES - STAR_FRAMES:
		await physics_frame
	save(await grab(), "impact_cracks_cooling")
	for frame in LEFT_FRAMES - COOLING_FRAMES:
		await physics_frame
	save(await grab(), "impact_cracks_left")
	# A Leap's landing and a Lob's burst at their plain sizes (leap.tres, lob.tres: 32 and 26).
	var leap: int = actors.open(ActorsScript.TEAM_WIZARDS, 0)
	var lob: int = actors.open(ActorsScript.TEAM_WIZARDS, 1)
	_label("leap_land", Vector2(40.0, 245.0))
	_label("lob_burst", Vector2(150.0, 245.0))
	events.emit_signal(&"cue_shown", leap, &"leap_land", Vector2(60.0, 300.0), Vector2.RIGHT, 32.0, Color.WHITE, 0)
	events.emit_signal(&"cue_shown", lob, &"lob_burst", Vector2(170.0, 300.0), Vector2.RIGHT, 26.0, Color.WHITE, 0)
	for frame in STAR_FRAMES:
		await physics_frame
	save(await grab(), "impact_landings")
	for frame in LEFT_FRAMES - STAR_FRAMES:
		await physics_frame
	save(await grab(), "impact_landings_left")


## The room as Flow gives it (shot_blast.gd's way), so Feel's floor marks and walls are fitted.
func _enter_room() -> void:
	var projectiles: Node = root.get_node_or_null("Projectiles")
	if projectiles != null:
		projectiles.call("set_bounds", Rect2(Vector2.ZERO, Vector2(640.0, 384.0)))
	EventBus.of(root).emit_signal(&"room_entered", &"arena_01", 0)


## The crypt floor over the world's screen, and a camera at the game's zoom (a world pixel two of the
## picture's), so the art's pixels show as they do in play.
func _lay_floor() -> void:
	var floor_sprite := Sprite2D.new()
	floor_sprite.texture = FLOOR
	floor_sprite.centered = false
	floor_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_sprite.region_enabled = true
	floor_sprite.region_rect = Rect2(Vector2.ZERO, SCREEN * float(ArtDetail.of(FLOOR)))
	floor_sprite.scale = ArtDetail.draw_scale(FLOOR)
	floor_sprite.z_index = -10
	root.add_child(floor_sprite)
	var camera := Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.position = SCREEN * 0.5
	root.add_child(camera)
	camera.make_current()


## `text` at `at` (world pixels), over the floor.
func _label(text: String, at: Vector2) -> void:
	var line := Label.new()
	line.text = text
	line.position = at
	line.add_theme_font_size_override("font_size", 8)
	line.z_index = 100
	root.add_child(line)
