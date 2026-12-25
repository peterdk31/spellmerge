extends "res://tests/support/screenshot.gd"
## Screenshots of a world that notices (docs/milestones/atmosphere.md, E: the world's stirs,
## gameplay/feel/stirs.gd): filmstrips of FRAMES frames GAP apart, each a close crop at ZOOM.
##
## Shots: `reactions_candle`, a shot passing just under a crypt candle (its light ducks and leans
## away, then eases back) and `reactions_candle_still`, the same with the room's lights' stirs held
## at rest (what it adds); `reactions_shaft`, shots through a light shaft's falling dust (dragged
## along their way, drifting back). The HUD is hidden. (The hub's grass, which `reactions_grass`
## showed a blast in, went with hub awakening HA4.)

const RegistryScript := preload("res://core/registry/registry.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const SpotStirsScript := preload("res://gameplay/feel/spot_stirs.gd")

const ROOM: StringName = &"arena_02"
## Frames in a strip, frames between two, and the zoom of the crops.
const FRAMES: int = 6
const GAP: int = 3
const ZOOM: int = 4
## How far under the candle the shot passes (px) and from how far to its left it starts, its
## speed (px/s), and the crop round the candle (half its size).
const UNDER: float = 7.0
const FROM_LEFT: float = 70.0
const SPEED: float = 220.0
const CANDLE_CROP: Vector2i = Vector2i(40, 26)
## Where the shots cross the shaft (up from its foot), and the crop round it.
const SHAFT_UP: float = 60.0
const SHAFT_CROP: Vector2i = Vector2i(40, 40)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Events", "Projectiles"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	var registry := root.get_node("Registry") as RegistryScript
	var room := registry.get_resource(&"rooms", ROOM) as RoomBase
	if room == null:
		fail("no room %s" % ROOM)
		return
	input.call("add_virtual_device", 0)
	flow.set("run_id_to_play", PinnedRun.pin(registry, room))
	if not flow.call("start_run", 0):
		fail("the run of %s did not start" % ROOM)
		return
	var hud := root.get_node_or_null("Hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	feel.call("set_spell_light", true)
	await settle(40)
	var wizard := flow.call("get_wizard", 0) as Node2D
	if wizard == null:
		fail("no wizard")
		return
	var spectacle: Node = feel.call("spectacle")
	var candle: Node2D = _candle_nearest(wizard.global_position)
	if candle == null:
		fail("no candle in %s" % ROOM)
		return
	# The wizard out of the crop, below and to the left.
	Actor.set_place_of(wizard, candle.global_position + Vector2(-FROM_LEFT - 30.0, 50.0))
	await settle(30)
	await _candle_strip(candle, wizard, "reactions_candle")
	await settle(60)
	spectacle.set("spot_stirs", _Held.new())
	await _candle_strip(candle, wizard, "reactions_candle_still")
	spectacle.set("spot_stirs", SpotStirsScript.new())
	var beam: Node2D = _beam()
	if beam == null:
		fail("no light shaft in %s" % ROOM)
		return
	Actor.set_place_of(wizard, beam.global_position + Vector2(-110.0, 30.0))
	await settle(60)
	var through: Vector2 = beam.global_position + Vector2(0.0, -SHAFT_UP)
	var frames: Array[Image] = []
	for k in 4:
		_fire(wizard, through + Vector2(-36.0 - 12.0 * float(k), float(k % 2) * 6.0 - 3.0), Vector2.RIGHT)
	await settle(3)
	for frame in FRAMES:
		frames.append(crop_round(await grab(), on_screen(through), SHAFT_CROP))
		await settle(GAP - 1)
	_save_strip(frames, "reactions_shaft")


## A shot from left of `candle` passing UNDER px below it; FRAMES frames GAP apart from as it nears.
func _candle_strip(candle: Node2D, wizard: Node2D, shot_name: String) -> void:
	_fire(wizard, candle.global_position + Vector2(-FROM_LEFT, UNDER), Vector2.RIGHT)
	# Until it is a few frames from the candle.
	await settle(int((FROM_LEFT - 12.0) / SPEED * 60.0))
	var frames: Array[Image] = []
	for frame in FRAMES:
		frames.append(crop_round(await grab(), on_screen(candle.global_position + Vector2(0.0, 6.0)), CANDLE_CROP))
		await settle(GAP - 1)
	_save_strip(frames, shot_name)


func _fire(wizard: Node2D, from: Vector2, way: Vector2) -> void:
	var shots: Node = root.get_node("Projectiles")
	shots.call("spawn", int(wizard.get("id")), from, way * SPEED, 3.0, 4.0, 0)


## The frames side by side, a pixel of black between, at ZOOM.
func _save_strip(frames: Array[Image], shot_name: String) -> void:
	if frames.is_empty():
		return
	var w: int = frames[0].get_width()
	var h: int = frames[0].get_height()
	var strip := Image.create_empty((w + 1) * frames.size() - 1, h, false, frames[0].get_format())
	strip.fill(Color.BLACK)
	for k in frames.size():
		strip.blit_rect(frames[k], Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i(k * (w + 1), 0))
	strip.resize(strip.get_width() * ZOOM, strip.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	save(strip, shot_name)


## The room's candle (a light spot not a shaft's) nearest `to`, or null.
func _candle_nearest(to: Vector2) -> Node2D:
	var best: Node2D = null
	for node: Node in get_nodes_in_group(LightSpot.GROUP):
		var spot := node as Node2D
		if spot == null or spot.get_parent().name == &"Beam":
			continue
		if best == null or spot.global_position.distance_to(to) < best.global_position.distance_to(to):
			best = spot
	return best


func _beam() -> Node2D:
	for node: Node in get_nodes_in_group(LightSpot.GROUP):
		if node.get_parent() != null and node.get_parent().name == &"Beam":
			return node.get_parent() as Node2D
	return null


## The room's lights' stirs held at rest (for the comparison strip).
class _Held:
	extends "res://gameplay/feel/spot_stirs.gd"

	func step(_light: SpellLightScript, _stirs: StirsScript, _now: float) -> void:
		pass
