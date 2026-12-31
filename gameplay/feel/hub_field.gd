extends Node2D
## The hub's magic field, lit (hub awakening HA-R, docs/milestones/hub-awakening.md, "The magic field:
## motes and the places' runes", "Spells light them too", "How it is drawn, for cost"; the owner: "the
## whole hub has a hidden mote layer that react to spells"): the field's mask (tools/magic_field.py,
## HA4) drawn by `magic_field.gdshader` on one sprite at the floor's place and size, over the light so a
## woken mote shows in the dark.
##
## **The rings are uniforms:** the guide's live ring of the highest level (`PulseView`, which ring is
## which pulse's by `guide_rings.gd`; the widest of that level: rings 3 and 4 go out together) gives the
## shader its centre and radius each frame and its level; the island's level reached is one uniform, so
## a restore (`awakening_level`) is one write and no ring is replayed. **Rings 1 and 2 are shockwaves**
## (the owner, 2026-12-04): a bright front that goes out and leaves the ground as it was, dark; only
## ring 3's reveal leaves the island lit. As a ring ends its front runs on past its last radius (drawn
## only within it) until TAIL_FRAMES frames after it, so what it last crossed steps flare, lit, half and
## out (Smooth). With no cooldown the rings may overlap: ring 3, once out, is the one the shader takes.
##
## **The glow field** (`field_glow.gd`) holds what walking and spells stamp, after the awakening only
## (on as the guide enters `pulse_3`, or `awakening_level(3)`; off and cleared at `awakening_level(0)`):
## each seat's wizard that moved stamps a disc under its feet (the field's own colour: flare under the
## feet, lit within WALK_LIT, half within WALK_HALF; at most WALK_BUDGET texels a frame for all);
## then the spells (`field_spells.gd`: the blasts' ripples, the shots' trails). Its picture goes to the
## GPU on a frame it changed. The guide's own pulses stamp nothing.
##
## **Low effects** (Feel's "Effects" row LOW): no shader; `field_low.gd` draws the glow field's lit and
## flare texels' motes and runes, at most 600 a frame; the rings are HA5's line alone.
##
## **The islets** (meta progression MP7, `islet_shown`): each islet up has its own field (its ground's
## mask, `add_islet`, on a sprite of its own with the same rings: walking and spells stamp
## only the first island's glow field), moved and faded with its look while it rises (`islet_look`). Ring
## 3's front runs on past its staff's reach (`REACH`) to the farthest islet floor up (`islet_reach`: the
## reach per islet), so every islet raised wakes with the island.
##
## Hub only: it shows while the room has a guide (`guide_placed`). View only: it reads the actor
## table's view, the shots' view and what the bus tells; nothing in the game reads it.

const FieldLook := preload("res://gameplay/feel/field_look.gd")
const FieldGlow := preload("res://gameplay/feel/field_glow.gd")
const FieldSpells := preload("res://gameplay/feel/field_spells.gd")
const FieldLow := preload("res://gameplay/feel/field_low.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const GuideRingsScript := preload("res://gameplay/feel/guide_rings.gd")
const SHADER: Shader = preload("res://gameplay/feel/magic_field.gdshader")

## The awakening's reach of each ring (world units: the staffs' rings as HA2 built them, `speed` times
## `lifetime` of each staff's compiled pulse; test_hub_field.gd pins them to the staffs).
const REACH: PackedFloat32Array = FieldLook.REACH
## Which cues ripple (field_spells.gd).
const RIPPLE_CUES: Dictionary[StringName, float] = FieldSpells.RIPPLE_CUES
## The mask shown: its detail (art pixels a world unit; 2, the floor's finest; 1 the thinned field).
const DETAIL: int = 2
## Walking's disc (world units) and its texels a frame for all the seats.
const WALK_LIT: float = 6.0
const WALK_HALF: float = 12.0
const WALK_BUDGET: int = 160
## A wizard has walked when it moved this far since the last frame (world units).
const MOVED: float = 0.05
## A ring's front runs on past its end until this many frames after it (then its level); a pulse with no ring seen within LOST_FRAMES
## frames is taken as reached.
const TAIL_FRAMES: int = 3
const LOST_FRAMES: int = 6
## A rune's box at each detail (art pixels a side, by `detail`; tools/magic_field.py's GLYPH).
const RUNE_BOX: PackedInt32Array = [0, 3, 5]
## The guide's hand, where its rings start, above its feet (HubDark's reveal takes the same).
const HAND: Vector2 = Vector2(0.0, -20.0)

## Whether the room is the hub (it has a guide), walking and spells light the field, and the low path
## draws. Read only.
var in_hub: bool = false
var awake: bool = false
var low: bool = false
## The rings as the shader has them. Read only.
var rings: FieldLook.Rings = FieldLook.Rings.new()
## The glow field and the spells' stamps. Read only.
var glow: FieldGlow = FieldGlow.new()
var field_spells: FieldSpells = FieldSpells.new()
## Texels walking stamped this frame (for tests).
var walk_used: int = 0
## The detail of the mask in use (0: none yet), and the floor it lies on (world). Read only.
var detail: int = 0
var floor_rect: Rect2 = Rect2()

var _sprite: Sprite2D = null
var _material: ShaderMaterial = null
var _low: FieldLow = null
var _guide: int = ActorsScript.NONE
var _room: Rect2 = Rect2()
var _mask: Texture2D = null
## The highest pulse told and not yet ended (0: none), frames since it was told, whether its own ring
## was seen, the level of the ring followed and its last radius and speed, the tail's frames left.
var _pulse: int = 0
var _pulse_frames: int = 0
var _pulse_seen: bool = false
var _ring_seen: bool = false
var _ring_level: int = 0
var _ring_last: float = 0.0
var _ring_speed: float = 0.0
var _tail: int = 0
var _origin_known: bool = false
## By islet id: its floor's box (world) while it is up (`islet_shown`), and its own field's sprite.
var _islet_floors: Dictionary[StringName, Rect2] = {}
var _islet_sprites: Dictionary[StringName, Sprite2D] = {}
## The glow the islets' fields read (none: walking stamps only the first island's).
var _no_glow: ImageTexture = null
## Each seat's wizard's place last frame (INF: none).
var _last_place: PackedVector2Array = PackedVector2Array()
## The mask's picture (grey and alpha a pixel) and its size, read once it is asked of (`rune_near`).
var _mask_bytes: PackedByteArray = PackedByteArray()
var _mask_size: Vector2i = Vector2i.ZERO
## Which live ring is which pulse's.
var _which: GuideRingsScript = GuideRingsScript.new()


func _init() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


func _ready() -> void:
	top_level = true
	z_as_relative = false
	_sprite = Sprite2D.new()
	_sprite.name = "Field"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_sprite.visible = false
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_sprite.material = _material
	add_child(_sprite)
	_low = FieldLow.new()
	_low.name = "Low"
	_low.visible = false
	add_child(_low)
	_last_place.resize(ActorsScript.SEATS)
	_last_place.fill(Vector2.INF)
	_set_colours()


## Hear the guide, the awakening and the cues (as views: after the tick's steps).
func bind(events: EventsScript) -> void:
	if events == null:
		return
	ViewLater.hear(events.guide_placed, _on_guide_placed)
	ViewLater.hear(events.awakening_pulsed, _on_pulsed)
	ViewLater.hear(events.awakening_level, _on_level)
	ViewLater.hear(events.cue_shown, _on_cue_shown)
	ViewLater.hear(events.islet_shown, _on_islet_shown)


## An islet as the hub lays it (`islet_shown`): its floor counted in ring 3's reach while it is up.
func _on_islet_shown(id: StringName, stage: int, _ticks: int, _socket: Vector2, _facing: int, _bridge: Rect2, area: Rect2) -> void:
	if stage == IsletBase.Stage.UP and area.has_area():
		_islet_floors[id] = area
	else:
		_islet_floors.erase(id)


## How far ring 3's front goes from the guide's hand: its staff's reach, or the farthest corner of an
## islet up's floor if that is farther (the reach per islet, MP7).
func islet_reach() -> float:
	var reach: float = REACH[2]
	for id: StringName in _islet_floors:
		var area: Rect2 = _islet_floors[id]
		for corner: Vector2 in [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
			reach = maxf(reach, rings.centre.distance_to(corner))
	return reach


## The islet `id`'s own field: its ground's mask `mask` (2x detail) at `origin`
## (its ground's top left, world), drawn with the first island's rings. Again for the same id: kept.
func add_islet(id: StringName, mask: Texture2D, origin: Vector2) -> void:
	if _islet_sprites.has(id) or mask == null:
		return
	if _no_glow == null:
		_no_glow = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	var sprite := Sprite2D.new()
	sprite.name = "Islet_%s" % id
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = mask
	sprite.position = origin
	sprite.scale = ArtDetail.draw_scale(mask)
	var material := _material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"detail", float(ArtDetail.of(mask)))
	material.set_shader_parameter(&"origin", origin)
	material.set_shader_parameter(&"mask_tex", mask)
	material.set_shader_parameter(&"glow_tex", _no_glow)
	material.set_shader_parameter(&"glow_size", Vector2.ONE)
	sprite.material = material
	sprite.set_meta(&"origin", origin)
	sprite.visible = false
	add_child(sprite)
	_islet_sprites[id] = sprite


## The islet `id`'s field drawn `offset` from its place, at `alpha` (its look as it rises; 1: up).
func islet_look(id: StringName, offset: Vector2, alpha: float) -> void:
	var sprite: Sprite2D = _islet_sprites.get(id, null)
	if sprite == null:
		return
	var origin: Vector2 = sprite.get_meta(&"origin", Vector2.ZERO)
	sprite.position = origin + offset
	sprite.modulate.a = alpha
	(sprite.material as ShaderMaterial).set_shader_parameter(&"origin", origin + offset)


## Every islet's field taken away (the hub left).
func clear_islets() -> void:
	for id: StringName in _islet_sprites:
		var sprite: Sprite2D = _islet_sprites[id]
		remove_child(sprite)
		sprite.free()
	_islet_sprites.clear()
	_islet_floors.clear()


## The islets' field sprites, by id (for tests).
func islet_sprites() -> Dictionary[StringName, Sprite2D]:
	return _islet_sprites


## The sprite the shader draws on (for tests).
func sprite() -> Sprite2D:
	return _sprite


## The low-effects drawing (for tests).
func low_path() -> FieldLow:
	return _low


func _on_guide_placed(actor: int, _at: Vector2, _lines: GuideLines) -> void:
	_guide = actor
	_which.guide = actor
	_which.reset(0)
	_origin_known = false
	in_hub = actor != ActorsScript.NONE
	if not in_hub:
		_set_level(0)
		clear_islets()


func _on_pulsed(level: int, at: Vector2) -> void:
	if level <= _pulse:
		return
	# A stronger pulse: the shader takes its ring once it is out (a weaker one still going out is
	# followed until then).
	_pulse = level
	_pulse_frames = 0
	_pulse_seen = false
	if _tail <= 0:
		rings.ring = 0
		rings.centre = at
	_origin_known = true
	if level >= 3:
		awake = true


func _on_level(level: int) -> void:
	_which.reset(level)
	_set_level(level)


## The island at `level` at once, no ring (a restore, a landing: 0 puts every light out).
func _set_level(level: int) -> void:
	rings.reached = clampi(level, 0, 3)
	rings.ring = 0
	_pulse = 0
	_tail = 0
	_ring_seen = false
	_ring_level = 0
	awake = level >= 3
	if level < 3:
		# Walking and spells light nothing below the awakening: what they lit goes with it.
		glow.clear()
		field_spells.clear()
		_last_place.fill(Vector2.INF)


func _on_cue_shown(caster: int, cue: StringName, at: Vector2, _direction: Vector2, size: float, tint: Color, _look: int) -> void:
	if in_hub and awake and caster != _guide:
		field_spells.hear(cue, at, size, tint)


## A frame: `delta` seconds of Feel's clock; the actor table's view, the live rings, the shots' view,
## the room's bounds (world) and whether effects are at their lowest.
func step(delta: float, view: ActorsView, pulses: PulseView, shots: ShotView, room: Rect2, low_effects: bool) -> void:
	if not in_hub or not room.has_area():
		_sprite.visible = false
		_low.visible = false
		for id: StringName in _islet_sprites:
			_islet_sprites[id].visible = false
		return
	rings.clock += delta
	low = low_effects
	if room != _room or detail == 0:
		fit_room(room)
	if shots != null and shots.slot_count() != field_spells.shot_slots():
		field_spells.fit_shots(shots.slot_count())
	_step_ring(delta, view, pulses)
	walk_used = 0
	if awake:
		_walk(view)
		field_spells.step(glow, delta, shots, _guide)
	glow.step(delta)
	if low:
		if not _low.has_mask():
			var image: Image = _mask.get_image()
			if image.get_format() != Image.FORMAT_LA8:
				image.convert(Image.FORMAT_LA8)
			_low.use_mask(image.get_data(), image.get_width(), image.get_height(), detail, floor_rect.position, glow.width, glow.height)
		_low.step(glow)
	_low.visible = low and awake
	# (Rings 1 and 2 leave nothing: only a live ring or the woken island draws.)
	_sprite.visible = not low and (rings.reached >= 3 or rings.ring > 0)
	for id: StringName in _islet_sprites:
		_islet_sprites[id].visible = _sprite.visible
	if _sprite.visible:
		_set_rings()


## The mask and the glow field for `room` (its bounds; the floor lies in their middle; the smoke test's too).
func fit_room(room: Rect2) -> void:
	_room = room
	fit_detail(DETAIL)
	glow.fit(floor_rect)
	_material.set_shader_parameter(&"glow_size", Vector2(glow.width, glow.height))
	_material.set_shader_parameter(&"cell", FieldGlow.CELL)
	_material.set_shader_parameter(&"glow_tex", glow.texture())
	for id: StringName in _islet_sprites:
		var material := _islet_sprites[id].material as ShaderMaterial
		material.set_shader_parameter(&"reached", rings.reached)
		material.set_shader_parameter(&"ring", rings.ring)
		material.set_shader_parameter(&"ring_centre", rings.centre)
		material.set_shader_parameter(&"ring_radius", rings.radius)
		material.set_shader_parameter(&"ring_clip", rings.clip)
		material.set_shader_parameter(&"clock", rings.clock)


## Whether the mask lies on the hub's floor: the room's box is the floor with one margin all round
## (`Flow.PROJECTILE_MARGIN`). On a landing's first frame the box may still be the one a new projectile
## manager starts with, no room's, and the mask lies elsewhere for that frame.
func is_fitted() -> bool:
	var spare: Vector2 = _room.size - floor_rect.size
	return detail > 0 and spare.x >= 0.0 and is_equal_approx(spare.x, spare.y)


## The mask at `at_detail` (1 or 2) on the sprite, at the floor's place and size (for tests too).
func fit_detail(at_detail: int) -> void:
	detail = at_detail
	if at_detail == 1:
		_mask = load("res://art/grounds/hub/hub_ground_field.png")
	else:
		_mask = load("res://art/grounds/hub/hub_ground_field@2x.png")
	# The floor is the room's, which its bounds hold with a margin all round: their middle is its.
	var size: Vector2 = ArtDetail.size_of(_mask)
	floor_rect = Rect2((_room.get_center() - size * 0.5).round(), size)
	_mask_bytes = PackedByteArray()
	_sprite.texture = _mask
	_sprite.position = floor_rect.position
	_sprite.scale = ArtDetail.draw_scale(_mask)
	_material.set_shader_parameter(&"detail", float(ArtDetail.of(_mask)))
	_material.set_shader_parameter(&"origin", floor_rect.position)
	_material.set_shader_parameter(&"mask_tex", _mask)
	if _low.has_mask():
		_low.use_mask(PackedByteArray(), 0, 0, detail, floor_rect.position, glow.width, glow.height)


## The place's rune drawn within an art pixel of world point `at`: its middle (world) and its family
## (FieldLook.FAMILIES' index) as x, y and z; z is -1 where none is. Read from the mask's picture, kept
## once read (the hub's rune chimes, hub awakening HA7, `hub_sound.gd`) until let go (`let_mask_go`: it is 14 MB).
func rune_near(at: Vector2) -> Vector3:
	if _mask == null or detail <= 0:
		return Vector3(0.0, 0.0, -1.0)
	if _mask_bytes.is_empty():
		var image: Image = _mask.get_image()
		if image.get_format() != Image.FORMAT_LA8:
			image.convert(Image.FORMAT_LA8)
		_mask_bytes = image.get_data()
		_mask_size = image.get_size()
	var pixel: Vector2i = Vector2i(((at - floor_rect.position) * float(detail)).floor())
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p: Vector2i = pixel + Vector2i(dx, dy)
			if p.x < 0 or p.y < 0 or p.x >= _mask_size.x or p.y >= _mask_size.y:
				continue
			var i: int = (p.y * _mask_size.x + p.x) * 2
			var grey: int = _mask_bytes[i]
			if FieldLook.kind_of(grey) != FieldLook.KIND_RUNE:
				continue
			var anchor: Vector2i = FieldLook.rune_anchor_of(p, _mask_bytes[i + 1])
			var middle: Vector2 = floor_rect.position + (Vector2(anchor) + Vector2.ONE * float(RUNE_BOX[mini(detail, 2)]) * 0.5) / float(detail)
			return Vector3(middle.x, middle.y, float(FieldLook.family_of(grey)))
	return Vector3(0.0, 0.0, -1.0)


## The mask's picture kept for `rune_near` let go: every rune asked for is found.
func let_mask_go() -> void:
	_mask_bytes = PackedByteArray()


## The guide's live ring this frame (of the highest level, its widest), its tail as it ends, and the
## level reached.
func _step_ring(delta: float, view: ActorsView, pulses: PulseView) -> void:
	_which.read(pulses if _guide != ActorsScript.NONE else null)
	var r: int = _which.strongest(pulses)
	if not _origin_known and view != null:
		var body := view.node_of(_guide) as Node2D
		if body != null and body.is_inside_tree():
			# A restore with no pulse heard: the guide's hand as it first stands (it never moves).
			rings.centre = view.place_of(body) + HAND
			_origin_known = true
	if _pulse <= 0:
		rings.ring = 0
		return
	_pulse_frames += 1
	if r >= 0:
		var at: int = _which.level_of[r]
		var radius: float = pulses.radius[r]
		if at != _ring_level:
			# Another ring followed (a stronger one came out): its speed is measured afresh.
			_ring_seen = false
			_ring_level = at
		_ring_speed = (radius - _ring_last) / delta if _ring_seen and delta > 0.0 else 0.0
		_ring_seen = true
		_pulse_seen = _pulse_seen or at >= _pulse
		_ring_last = radius
		rings.centre = pulses.centre[r]
		rings.ring = at
		rings.reached = mini(rings.reached, at - 1)
		rings.radius = radius
		rings.clip = radius
		_tail = TAIL_FRAMES
		return
	if _ring_seen and _tail > 0:
		var speed: float = maxf(_ring_speed, FieldLook.FRONT_HALF / float(TAIL_FRAMES) / maxf(delta, 0.001))
		rings.radius += speed * delta
		if _ring_level >= 3 and rings.radius < islet_reach() + FieldLook.FRONT_HALF:
			# Ring 3's front runs on over the void to the farthest islet up (MP7), lighting it as it passes.
			rings.clip = rings.radius
			return
		_tail -= 1
		if _tail > 0:
			return
		rings.ring = 0
	if not _pulse_seen and _pulse_frames < LOST_FRAMES:
		# The told pulse's ring is not out yet (or a weaker ring ended before it came).
		return
	# The ring is over (or never came): the island is at its level.
	rings.reached = _pulse
	rings.ring = 0
	_pulse = 0
	_pulse_seen = false
	_ring_seen = false
	_ring_level = 0
	_ring_last = 0.0


## Each seat's wizard that moved since the last frame stamps its disc.
func _walk(view: ActorsView) -> void:
	if view == null:
		return
	for seat in ActorsScript.SEATS:
		var id: int = view.shown_of_seat(seat)
		var body := view.node_of(id) as Node2D if id != ActorsScript.NONE else null
		if body == null or not body.is_inside_tree():
			_last_place[seat] = Vector2.INF
			continue
		var at: Vector2 = view.place_of(body)
		var was: Vector2 = _last_place[seat]
		_last_place[seat] = at
		if was.is_finite() and was.distance_to(at) >= MOVED:
			walk_used += glow.disc(at, WALK_LIT, WALK_HALF, WALK_BUDGET - walk_used)


func _set_rings() -> void:
	_material.set_shader_parameter(&"reached", rings.reached)
	_material.set_shader_parameter(&"ring", rings.ring)
	_material.set_shader_parameter(&"ring_centre", rings.centre)
	_material.set_shader_parameter(&"ring_radius", rings.radius)
	_material.set_shader_parameter(&"ring_clip", rings.clip)
	_material.set_shader_parameter(&"clock", rings.clock)
	_material.set_shader_parameter(&"glow_tex", glow.texture())


## The shader's colours and numbers (field_look.gd's), once.
func _set_colours() -> void:
	var shadow := PackedVector3Array()
	var base := PackedVector3Array()
	var light := PackedVector3Array()
	var dim := PackedVector3Array()
	for f in FieldLook.FAMILIES.size():
		var shades: PackedColorArray = Palette.shades_of(FieldLook.FAMILIES[f])
		shadow.append(_rgb(shades[0]))
		base.append(_rgb(shades[1]))
		light.append(_rgb(shades[2]))
		dim.append(_rgb(FieldLook.rune_dim(f)))
	var spell_light := PackedVector3Array([Vector3.ZERO])
	var spell_base := PackedVector3Array([Vector3.ZERO])
	for s in FieldLook.SPELL_RAMPS.size():
		spell_light.append(_rgb(FieldLook.spell_light(s + 1)))
		spell_base.append(_rgb(FieldLook.spell_base(s + 1)))
	_material.set_shader_parameter(&"family_shadow", shadow)
	_material.set_shader_parameter(&"family_base", base)
	_material.set_shader_parameter(&"family_light", light)
	_material.set_shader_parameter(&"family_dim", dim)
	_material.set_shader_parameter(&"spell_light", spell_light)
	_material.set_shader_parameter(&"spell_base", spell_base)
	_material.set_shader_parameter(&"white_hot", _rgb(Palette.WHITE_HOT))
	_material.set_shader_parameter(&"front", Vector3(FieldLook.FRONT_FLARE, FieldLook.FRONT_LIT, FieldLook.FRONT_HALF))
	_material.set_shader_parameter(&"shimmer_phases", FieldLook.SHIMMER_PHASES)
	_material.set_shader_parameter(&"twinkle_seconds", FieldLook.TWINKLE_SECONDS)
	_material.set_shader_parameter(&"jitter_turns", FieldLook.JITTER_TURNS)


static func _rgb(colour: Color) -> Vector3:
	return Vector3(colour.r, colour.g, colour.b)
