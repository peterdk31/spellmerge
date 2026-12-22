extends Node2D
## The look of a body that fades out and in again elsewhere (`FadeAway`, graveyard GY13): it is drawn as
## clear as it has faded (`BodyView.fade_shown`), and while it is gone a glow lies on the floor where it
## will appear (`BodyView.fade_glow`): a ring as wide as the body's footprint and GLOW_PAD more, the
## landing ring of a leap (telegraph_ring.gdshader), opening from its middle as it begins, a second ring
## closing on its edge as the time runs out, in the colour of the body's own spells. As the body goes and
## as it comes back the cues of Teleport play (`vanish`, `appear`), and the ring closes under it as it
## fades in.
##
## All of it is drawn from the body's state, never from an event, so a machine that joins or a snapshot
## restored in the middle of one draws it as it is; only the two cues need the moment itself seen. What
## else is drawn at a body fades with it where it is drawn (its shadow, carried light, status, shell and
## stagger bar each read `fade_shown`). Only the body's canvas item is written, no member of a node.
##
## Feel steps it once a frame over the bodies near the views. Its sprites are made as they are first
## needed and kept. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
const RING_TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")

const VIEW_ONLY: bool = true

const VANISH: StringName = &"vanish"
const APPEAR: StringName = &"appear"
## How far the glow reaches past the body's footprint, the pixels its sprite is wider, and the share of
## its time it takes to open.
const GLOW_PAD: float = 8.0
const GLOW_EDGE: float = 4.0
const OPENS: float = 0.25
## How much lighter than its colour its light shade is (as the lanes').
const LIGHTER: float = 0.45
## How hot it is by the end of its time (the ring shader's beat, which fills it).
const GLOW_HEAT: float = 0.6

## Plays the cue (id, actor, at): Feel's.
var play_cue: Callable = Callable()

var _ids: PackedInt32Array = PackedInt32Array()
## The bodies drawn fading (by instance id): whether each was gone at the last frame.
var _drawn: Dictionary[int, bool] = {}
## Where each was last seen before it went, and which come back from being gone (a ring closes there).
var _places: Dictionary[int, Vector2] = {}
var _returning: Dictionary[int, bool] = {}
var _rings: Array[Sprite2D] = []
var _rings_used: int = 0


func _init() -> void:
	_ids.resize(ActorsScript.ACTORS)


func _ready() -> void:
	top_level = true
	ShaderWarmupScript.want(RING_SHADER, ShaderWarmupScript.RECT)


## Draw every fading body of `actor_table` as it is now, and put back the ones whole again; with `near`,
## only its bodies.
func step(actor_table: ActorsScript, near: NearBodiesScript = null) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	var fading: int = 0
	var rings_before: int = _rings_used
	_rings_used = 0
	if table != null:
		var ids: PackedInt32Array = near.ids if near != null else _ids
		var count: int = near.count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			if body == null or not _is_fading(body):
				continue
			fading += 1
			_draw_body(table, body)
	for at in range(_rings_used, rings_before):
		_rings[at].visible = false
	if _drawn.size() > fading:
		_put_back()


static func _is_fading(body: Actor) -> bool:
	return body.is_inside_tree() and (body.seen.is_gone() or body.seen.fade_shown() < 1.0)


func _draw_body(table: ActorsView, body: Actor) -> void:
	var key: int = body.get_instance_id()
	var gone: bool = body.seen.is_gone()
	var shown: float = body.seen.fade_shown()
	var was_drawn: bool = _drawn.has(key)
	if was_drawn and _drawn[key] != gone and play_cue.is_valid():
		# It went from where it was last drawn, before it was put at its new place.
		play_cue.call(APPEAR if not gone else VANISH, body.id, _places.get(key, body.seen.place_seen()) if gone else body.seen.place_seen())
	if not gone and was_drawn and _drawn[key]:
		_returning[key] = true
	_drawn[key] = gone
	if not gone:
		_places[key] = body.seen.place_seen()
	RenderingServer.canvas_item_set_modulate(body.get_canvas_item(), Color(1.0, 1.0, 1.0, smoothstep(0.0, 1.0, shown)))
	if gone:
		_ring(table, body, smoothstep(0.0, OPENS, body.seen.fade_glow()), body.seen.fade_glow())
	elif _returning.has(key):
		_ring(table, body, 1.0 - smoothstep(0.0, 1.0, shown), 1.0)


## The glow of `body`, `open` (0 to 1) of its width, its time `through` (0 to 1) run.
func _ring(table: ActorsView, body: Actor, open: float, through: float) -> void:
	var radius: float = (body.seen.wall_radius() + GLOW_PAD) * open
	if radius < 1.0:
		return
	if _rings_used == _rings.size():
		_rings.append(_new_ring())
	var sprite: Sprite2D = _rings[_rings_used]
	_rings_used += 1
	var side: float = 2.0 * ceilf(radius + GLOW_EDGE)
	var tint: Color = ProjectileManagerScript.ramp_light(table.ramp_of(body.id))
	sprite.visible = true
	sprite.position = body.seen.place_seen().round()
	sprite.offset = Vector2(-side * 0.5, -side * 0.5)
	sprite.region_rect = Rect2(0.0, 0.0, side, side)
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"ring_radius", radius)
	material.set_shader_parameter(&"ring_side", side)
	material.set_shader_parameter(&"telegraph_progress", through)
	material.set_shader_parameter(&"telegraph_beat", through * GLOW_HEAT)


func _new_ring() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = RING_TEXTURE
	sprite.centered = false
	sprite.region_enabled = true
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	sprite.material = material
	add_child(sprite)
	return sprite


## Every body drawn fading that is whole again (or went, or is far from every view) has its own look back.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and _is_fading(body):
			continue
		if body != null:
			RenderingServer.canvas_item_set_modulate(body.get_canvas_item(), Color.WHITE)
		_drawn.erase(key)
		_places.erase(key)
		_returning.erase(key)


## How many bodies it draws fading now, and how many glows (tests).
func drawn() -> int:
	return _drawn.size()


func glows() -> int:
	return _rings_used


## The glow `at` of `glows()` (tests).
func glow(at: int) -> Sprite2D:
	return _rings[at]
