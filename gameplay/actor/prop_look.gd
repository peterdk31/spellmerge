class_name PropLook
extends ActorLook
## A prop's look (props W7, docs/milestones/props.md, "W7: the look"): it shows the look of the
## state the prop is in (`PropBase.look_of`, from the body's `prop`), and the next one as its
## `PropStateTriggers` enters it. A look is data (`PropStateLook`), so this holds no art of its own:
##
## - **its layers:** the first is the body, the actor's own `Sprite` (which a hit flashes and
##   squashes, as any body's); the rest are sprites of its own. Each is drawn as its `drawn` says:
##   among the bodies, over them, on the floor (a slab), or not at all (a mask only). Each frame of a layer's picture stands
##   with its bottom middle on the feet, moved by its `offset`; a layer of several frames plays them
##   on this look's own clock, from its first as its state is entered (the frames between the last
##   look and this one, `PropLayer.loop_from`), from where it rests when the look is only shown
##   (set up, or a snapshot gave the state back: nothing changed, so nothing plays its change).
## - **its motes:** a node in the group `mote_source` for every `MoteSource` of a layer, a mask's
##   reading that layer's sprite (`mote_art`); Feel gives them off (gameplay/feel/source_motes.gd),
##   so they come and go with the state.
## - **its light:** a marker in the group `light_spot` (core/base/light_spot.gd) where it says, in its
##   tint or its layer's art colour; Feel's spell light draws it. It shines in its window on the look's clock
##   (`PropStateLook.light_after`, `light_until`), so it comes and goes with the art.
## - **its cue,** played on the bus where the body stands as its state is entered (never for the
##   state it starts in, nor for one a snapshot gave it back: `sync`, after which it shows the state
##   with no cue). Entering a state of the same look plays the cue and keeps what is shown.
## - **the way in** (hub awakening HA3): a look may name a passage from the state the body comes
##   from (`PropStateLook.passages`): its frames play once, with its cue, and then the look shows as
##   entered. A state entered while a passage plays waits for its end, then shows (no passage of
##   its own: the passage under way already leads out of the look before).
## - **its flare** (`PropStateLook.flare`): a strip played once over the look each time a hit lands
##   on the body (`Actor.damaged`), again from its first frame on each hit, hidden on its last; the
##   body sprite says so (`OWN_HIT`), so Feel's hit flash and squash leave it alone.
## - **its hit cue** (`PropStateLook.hit_cue`): played at the body's top on each hit (a pillar's dust).
## - **its talking frames** (`PropStateLook.talk`, hub awakening HA-N): while the speech box is
##   open on the body (`speech_changed` naming it), the body's layer loops the look's talking strip
##   instead, from its first frame each time it starts (the body's layer starting again from its own
##   first frame, which the strip's first is); once the box shuts the strip plays on to its
##   first frame and the body's layer takes over from its first (Smooth: no jump either way). Each line
##   shown plays the look's talk cue (`talk_cue`) where the body stands.
## - **layers that run on:** a layer that the look before showed too, at the same place in its list
##   with the same picture, runs on from the frame it was on (a turning ring keeps turning across a
##   change of state; its speed may change), never back to its first (a whole frame carried: the
##   picture shown; a strip with fewer frames holds its last).
## - **smooth** (docs/STYLE.md, "Smooth"): a layer with a `blend` cross-fades each frame into the next
##   (a sprite of the next frame over its own, `_blends`, fading in as its own fades out); one with
##   `sway`, `bob` or `pulse` leans, rises and breathes on a clock that runs on across changes
##   (`_motion_clock`), so nothing jumps as a state changes; and a look with a `fade` cross-fades from
##   the look before: what that showed fades out over it (`_ghosts`, still copies of its sprites)
##   while its own layers past the body fade in. Layers that run on take no part in the fade.
## - **its guise** (`PropStateLook.guise`, `prop_guise_changed`): told another, it cross-fades to that guise's look of the
##   state it is in, with no cue; a passage under way plays on, and the look after it is the new guise's.
## - **its long shade** (`PropStateLook.casts`): a `CastShade` at its feet, kept across its looks, that eases
##   to each look's height and comes up as it spawns (`prop_shade.gd`).
##
## The nodes it adds are written by their own schema's writers (`MoteSource.put`, `LightSpot.mark`)
## and point at its sprites by the paths the tree gives, so it assumes nothing of where they sit.
## A still prop is never stepped, so its animated layers run on `_process` (the rule in
## `ActorLook`). Out of sight (SEEN_MARGIN past every view) only its clocks and its light run: its
## layers are functions of the clocks, so the frame it comes near they are where they would have been.
## View only: nothing in the game reads it.

const PropFireScript := preload("res://gameplay/actor/prop_fire.gd")
const PropShadeScript := preload("res://gameplay/actor/prop_shade.gd")

## The node the body's own picture is (Feel flashes a hit body's `Sprite`).
const BODY_SPRITE: StringName = &"Sprite"
## The body sprite's metadata while the look shown answers hits with a flare of its own
## (`PropStateLook.flare`): Feel's hit flash and squash leave such a body alone.
const OWN_HIT: StringName = &"prop_own_hit"
## The body sprite's meta with the cue a hit shows where it lands (`PropStates.hit_cue`).
const HIT_CUE: StringName = &"prop_hit_cue"
## How high up the body's picture a hit's cue plays (`PropStateLook.hit_cue`; 1: its frame's top).
const HIT_CUE_AT: float = 0.85
## The share of its spawn from which a prop's light comes up (it stands lit).
const LIGHTS_FROM: float = 0.4
## How far past a view a prop's layers are still moved (world px): past the widest prop's art and a
## frame of the fastest camera.
const SEEN_MARGIN: float = 256.0

## The look shown now (null: none), and the nodes made for it.
var shown: PropStateLook = null
var _parts: Array[Node] = []
## Where the prop stood as this look was set up: which of its drawings it shows, in every state
## (`PropLayer.drawing_at`), wherever it is pushed.
var _drawn_for: Vector2 = Vector2.ZERO
## The layers' sprites, one a layer (the body's first; null for an empty layer), and how long the
## look has shown (s, its animations' clock).
var _sprites: Array[Sprite2D] = []
var _clock: float = 0.0
## True when the look was only shown (not entered): each layer runs on from its own rest, and the
## light is past its start.
var _rested: bool = false
## The look's light while it shines (null: not now).
var _light: Marker2D = null
## The tint of the look before's light, which this one's starts from and comes over from as the look fades in (clear: none).
var _light_from: Color = Color(0.0, 0.0, 0.0, 0.0)
## The state the body was last seen entering (or shown in), for the way in (`passages`); while a
## passage plays, the state whose look follows it (empty: none).
var _was: StringName = &""
var _next: StringName = &""
## The guise it is in (`PropStateLook.guise`; empty: as it is).
var _guise: StringName = &""
## How far each layer's clock is ahead of the look's (s): at rest when the look was only shown, on
## from the frame it was on when the look before showed it too, else 0.
var _ahead: PackedFloat64Array = PackedFloat64Array()
## The flare playing over the look (null: none since the look was shown) and its clock (s).
var _flare: Sprite2D = null
var _flare_clock: float = 0.0
## True while the speech box is open on the body (`speech_changed`), and how long its talking frames
## have played (s).
var _talked: bool = false
var _talk_clock: float = 0.0
## True while the talking frames play on to their first after every box shut.
var _talk_ending: bool = false
## Each layer's sprite of the frame it cross-fades into (null: no `blend`), a child of the layer's
## own sprite (so a hit's flash and squash take it too).
var _blends: Array[Sprite2D] = []
## Whether each layer fades in as its look was entered (`PropStateLook.fade`), and from how much of it: one that runs on
## before it was whole goes on from there.
var _fades_in: PackedByteArray = PackedByteArray()
var _fades_from: PackedFloat32Array = PackedFloat32Array()
## A gust that passed (`Gusts`): how it rocks what it blew (its side and strength), and for how long yet (s).
const ROCKS_FOR: float = 1.4
const ROCKS_RATE: float = 9.0
## The share of its light a gust takes at most.
const GUTTERS: float = 0.6
var _felt: Gusts.Felt = Gusts.Felt.new()
var _rocks: float = 0.0
## How far a breath drawn leans it now (`Gusts.draw_in`).
var _drawn: float = 0.0
var _rocks_for: float = 0.0
## The idle motions' clock (s): never set back, so a sway runs on across a change of state.
var _motion_clock: float = 0.0
## Still copies of what the look before showed, fading out over the look shown, each its clock and
## how long it takes (s).
var _ghosts: Array[Sprite2D] = []
var _ghost_clock: PackedFloat32Array = PackedFloat32Array()
var _ghost_fade: PackedFloat32Array = PackedFloat32Array()
## Its top was just cut off: the look before leaves no fading copy.
var _cut_clean: bool = false
## How it is jerked now (`jerk`: px up, radians).
var _jerked: Vector2 = Vector2.ZERO
## The long shade it casts (`PropStateLook.casts`), kept across its looks.
var _shade: PropShadeScript = PropShadeScript.new()
## The place it was set up in, whose shared page its layers are drawn from (`TexturePage`).
var _place: StringName = &""


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	set_process(false)
	_place = page_place()
	if actor.state_triggers != null and not ViewLater.hears(actor.state_triggers.entered, _on_entered):
		ViewLater.hear(actor.state_triggers.entered, _on_entered)
	if not ViewLater.hears(actor.damaged, _on_damaged):
		ViewLater.hear(actor.damaged, _on_damaged)
	# Only a prop that talks hears the bus: each hearing looks through every one before it, and a world
	# stands hundreds of props at its start (over a second of a 3-biome start, 2026-12-23).
	if actor.events != null and actor.prop != null and actor.prop.talks():
		ViewLater.hear(actor.events.speech_changed, _on_speech_changed)
	if actor.events != null and actor.prop != null and actor.prop.has_guises():
		ViewLater.hear(actor.events.prop_guise_changed, _on_guise_changed)
	if actor.prop != null and actor.prop.is_tall():
		# What goes over its head (a damage number) goes over all of it, not over what hits meet.
		actor.take_drawn(-actor.prop.body_rect().position.y, null)
	_drawn_for = seen.place_seen()
	sync()


## The sprites of what it shows that stand among the bodies (never a slab on the floor nor a mask) put into
## `found` from `at` on, as many as it has room for; how many it holds then. They hide what flies behind it
## (gameplay/feel/prop_tops.gd), which asks every frame: nothing is made here.
func stand_into(found: Array[Sprite2D], at: int) -> int:
	for i in _sprites.size():
		if at >= found.size():
			break
		if _sprites[i] != null and (shown.layers[i].drawn == PropLayer.Drawn.AMONG_BODIES or shown.layers[i].drawn == PropLayer.Drawn.OVER_BODIES):
			found[at] = _sprites[i]
			at += 1
	return at


## Show the look of the state the body is in now, with no cue (set up, or a snapshot gave the body
## its state back).
func sync() -> void:
	_was = seen.state_id() if actor != null else &""
	# At rest: no look before it fades out, and its own layers are whole.
	_drop_ghosts()
	_fades_in.fill(0)
	show_state(_was, false)
	_show_frames()


## Show the look of the state `state_id` (`entered`: it was just entered, so its cue plays); a
## passage under way ends here.
func show_state(state_id: StringName, entered: bool) -> void:
	_next = &""
	_show(actor.prop.look_of(state_id, _guise) if actor != null and actor.prop != null else null, entered)


## Show `look` (a state's or a passage's; `entered`: just entered, so its cue plays, unless not `cued`).
func _show(look: PropStateLook, entered: bool, cued: bool = true) -> void:
	if look != shown or look == null:
		if not is_processing():
			_felt.miss()
			_drawn = 0.0
			_rocks_for = 0.0
		if not _talked:
			_talk_ending = false
		_build(look, entered)
		if _talking():
			_dress_body()
		_show_frames()
		set_process(_animated())
	if entered and cued and look != null and look.cue != &"" and actor.events != null:
		# From the middle of its whole body and as big, however little of it hits meet (`PropBase.hurt_rect`).
		var size: float = actor.prop.body_rect().size.length() * 0.5 * seen.size if actor.prop != null and actor.prop.is_box() else maxf(seen.hurt_radius(), 8.0)
		actor.events.cue_shown.emit(actor.id, look.cue, seen.place_seen() + actor.hand_offset, Vector2.UP, size, Color.WHITE, 0)


## What is shown made anew for `look` (null: nothing); `entered`: just entered, so its layers play
## from their first frame (or run on, those the look before showed too), else they rest.
func _build(look: PropStateLook, entered: bool) -> void:
	# What the look before showed, for the layers that run on.
	var before: Array[PropLayer] = []
	var frames_before: PackedInt32Array = PackedInt32Array()
	var come_before: PackedFloat32Array = PackedFloat32Array()
	if shown != null and entered:
		# Out of sight its sprites were left behind its clocks (`_process`).
		_show_layers()
		for i in _sprites.size():
			before.append(shown.layers[i] if i < shown.layers.size() else null)
			frames_before.append(_sprites[i].frame if _sprites[i] != null else 0)
			come_before.append(_come_in(i))
		if look != null and look.fade > 0.0 and not _cut_clean:
			_leave_ghosts(look)
		_cut_clean = false
	var lit_in: Color = _light_tint() if entered and _light != null and look != null and look.fade > 0.0 else Color(0.0, 0.0, 0.0, 0.0)
	_clear()
	_light_from = lit_in
	shown = look
	_rested = not entered
	if look == null:
		_shade.none()
		return
	_ahead.resize(look.layers.size())
	_fades_in.resize(look.layers.size())
	_fades_from.resize(look.layers.size())
	_fades_from.fill(0.0)
	for i in look.layers.size():
		var layer: PropLayer = look.layers[i]
		_ahead[i] = 0.0
		_fades_in[i] = 0
		if layer == null:
			# Kept in line with the layers (`PropStateLook.problems` names it).
			_sprites.append(null)
			_blends.append(null)
			continue
		var runs_on: bool = i < before.size() and before[i] != null and before[i].texture == layer.texture
		if _rested:
			_ahead[i] = layer.settle_seconds() + _place_ahead(layer)
		elif runs_on and layer.is_animated():
			_ahead[i] = float(mini(frames_before[i], layer.frames - 1)) / layer.fps
		# Past the body, a layer new to the look fades in as it is entered.
		_fades_in[i] = 1 if entered and i > 0 and look.fade > 0.0 and (not runs_on or come_before[i] < 1.0) else 0
		if runs_on:
			_fades_from[i] = come_before[i]
		var sprite: Sprite2D = _sprite_for(i)
		_draw_layer(sprite, layer)
		if layer.on_body and i > 0 and _sprites[0] != null:
			_put_on_body(sprite)
		_sprites.append(sprite)
		_blends.append(_blend_for(sprite, layer))
		if i == 0:
			sprite.set_meta(OWN_HIT, look.flare != null or not _hit_flashes())
			sprite.set_meta(HIT_CUE, _hit_cue())
		for k in layer.motes.size():
			if layer.motes[k] != null:
				_add_motes(layer.motes[k], sprite, "Motes%d_%d" % [i, k])
	# A passage leaves its shade as it was.
	if _next == &"":
		_shade.show_look(self, look, actor.prop.ground_rect(), _drawn_for, _rested)
	_shade.step(0.0, _come())
	set_process(_animated())


## How far into its round the loop of `layer` starts (s) by where the prop stands: 0 for a layer that
## does not ask for it (`PropLayer.starts_by_place`) or does not loop whole.
func _place_ahead(layer: PropLayer) -> float:
	if not layer.starts_by_place or not layer.is_animated() or layer.loop_from > 0:
		return 0.0
	var at: Vector2 = seen.place_seen()
	return fposmod(at.x * 0.037 + at.y * 0.061, float(layer.frames) / layer.fps)


## A sprite of the frame `layer` cross-fades into, over `sprite` (null: it does not blend).
func _blend_for(sprite: Sprite2D, layer: PropLayer) -> Sprite2D:
	if layer.blend <= 0.0 or not layer.is_animated() or layer.drawn == PropLayer.Drawn.HIDDEN:
		return null
	var next := Sprite2D.new()
	next.name = "Blend"
	next.texture = sprite.texture
	next.hframes = sprite.hframes
	next.centered = sprite.centered
	next.offset = sprite.offset
	next.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The layer's material (a hit's flash on the body) is its too.
	next.use_parent_material = true
	next.visible = false
	sprite.add_child(next)
	_parts.append(next)
	return next


## Still copies of what is shown, but the layers `look` runs on, left to fade out over it.
func _leave_ghosts(look: PropStateLook) -> void:
	for i in _sprites.size():
		var sprite: Sprite2D = _sprites[i]
		if sprite == null or not sprite.visible or sprite.texture == null:
			continue
		var layer: PropLayer = look.layers[i] if i < look.layers.size() else null
		if layer != null and i < shown.layers.size() and shown.layers[i] != null and shown.layers[i].texture == layer.texture:
			continue
		_add_ghost(sprite, look.fade)
		if i < _blends.size() and _blends[i] != null and _blends[i].visible:
			_add_ghost(_blends[i], look.fade, sprite)


## A still copy of `sprite` (drawn where `on` is, when it is a cross-fade's sprite over `on`) that
## fades out over `seconds`.
func _add_ghost(sprite: Sprite2D, seconds: float, on: Sprite2D = null) -> void:
	var from: Sprite2D = on if on != null else sprite
	var ghost := Sprite2D.new()
	ghost.name = "Ghost"
	ghost.texture = sprite.texture
	ghost.material = sprite.material
	ghost.hframes = sprite.hframes
	ghost.frame = sprite.frame
	ghost.centered = sprite.centered
	ghost.offset = sprite.offset
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.position = from.position
	ghost.rotation = from.rotation
	ghost.scale = from.scale
	ghost.z_index = from.z_index
	ghost.self_modulate = Color(1.0, 1.0, 1.0, sprite.self_modulate.a)
	add_child(ghost)
	_ghosts.append(ghost)
	_ghost_clock.append(0.0)
	_ghost_fade.append(seconds)


## Every ghost gone at once.
func _drop_ghosts() -> void:
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			remove_child(ghost)
			ghost.queue_free()
	_ghosts.clear()
	_ghost_clock.clear()
	_ghost_fade.clear()


## The ghosts on by `delta`: each fades out, eased, and goes once clear.
func _step_ghosts(delta: float) -> void:
	var at: int = _ghosts.size() - 1
	while at >= 0:
		_ghost_clock[at] += delta
		var ghost: Sprite2D = _ghosts[at]
		var left: float = 1.0 - smoothstep(0.0, _ghost_fade[at], _ghost_clock[at])
		if left <= 0.0 or not is_instance_valid(ghost):
			if is_instance_valid(ghost):
				remove_child(ghost)
				ghost.queue_free()
			_ghosts.remove_at(at)
			_ghost_clock.remove_at(at)
			_ghost_fade.remove_at(at)
		else:
			ghost.modulate.a = left
		at -= 1


## The sprite of layer `i`: the body's own for the first (when the body has one), else a new one.
func _sprite_for(i: int) -> Sprite2D:
	var body: Sprite2D = actor.get_node_or_null(NodePath(BODY_SPRITE)) as Sprite2D
	if i == 0 and body != null:
		return body
	var sprite := Sprite2D.new()
	sprite.name = "Layer%d" % i
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_parts.append(sprite)
	return sprite


## `sprite`, drawn where its layer says, made part of the body's own picture (`PropLayer.on_body`): it stays
## where it is and goes with the body's sprite from here on, its hit's flash and squash too.
func _put_on_body(sprite: Sprite2D) -> void:
	# The body's sprite was just drawn at rest (its layer comes first), so no squash is in it.
	var body: Sprite2D = _sprites[0]
	var placed: Transform2D = body.transform.affine_inverse() * sprite.transform
	sprite.reparent(body, false)
	sprite.transform = placed
	sprite.use_parent_material = true


## `sprite` as `layer` says: its picture's first frame, its bottom middle on the feet moved by its
## offset (whole pixels), drawn among the bodies or over them, or hidden.
func _draw_layer(sprite: Sprite2D, layer: PropLayer) -> void:
	if layer.burns > 0.0:
		sprite.material = PropFireScript.material_of(layer.burns)
	layer.dress(sprite, _place)
	layer.redraw(sprite, _drawn_for, _place)


## The sprite of the layer whose picture is `art` in the look shown (null: none).
func sprite_of(art: Texture2D) -> Sprite2D:
	if shown == null:
		return null
	for i in mini(_sprites.size(), shown.layers.size()):
		if shown.layers[i] != null and shown.layers[i].texture == art:
			return _sprites[i]
	return null


## A node giving off `source` from the feet, its mask (if any) `sprite`'s art.
func _add_motes(source: MoteSource, sprite: Sprite2D, label: String) -> void:
	var node := Node2D.new()
	node.name = label
	MoteSource.put(node, source, _path_from_child(sprite))
	add_child(node)
	_parts.append(node)


## Its light: a marker in the light spots' group where the look says, in its tint or its layer's
## art colour.
func _add_light(look: PropStateLook) -> void:
	var marker := Marker2D.new()
	marker.name = "Light"
	_light = marker
	marker.position = look.light_at
	var art := NodePath()
	if look.light_tint.a <= 0.0 and look.light_layer >= 0 and look.light_layer < _sprites.size() and _sprites[look.light_layer] != null:
		art = _path_from_child(_sprites[look.light_layer])
	LightSpot.mark(marker, look.light_reach, look.light_strength * _come(), look.light_flicker, _light_tint(), art, look.light_flame)
	marker.set_meta(LightSpot.FOOT, -look.light_at)
	add_child(marker)
	_parts.append(marker)


## The path to `sprite` from a child of this look, as the tree gives it (the look is in the tree).
func _path_from_child(sprite: Sprite2D) -> NodePath:
	return NodePath("../%s" % get_path_to(sprite))


## The nodes of the look shown are taken out, and the body's own picture emptied.
func _clear() -> void:
	for node in _parts:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_parts.clear()
	_sprites.clear()
	_blends.clear()
	_fades_in.clear()
	_ahead.clear()
	_flare = null
	_flare_clock = 0.0
	shown = null
	_clock = 0.0
	_rested = false
	_light = null
	var body: Sprite2D = actor.get_node_or_null(NodePath(BODY_SPRITE)) as Sprite2D if actor != null else null
	if body != null:
		body.set_meta(OWN_HIT, not _hit_flashes())
		body.rotation = 0.0
		body.self_modulate = Color.WHITE
		body.texture = null
		body.hframes = 1
		body.frame = 0


## True while something still changes: a layer that loops, a strip played once not yet at its
## last frame, or a light still to come or go.
func _animated() -> bool:
	if shown == null:
		return false
	if _next != &"" or _flaring() or _talking() or not _ghosts.is_empty():
		return true
	if not _rested and shown.fade > 0.0 and _clock < shown.fade:
		return true
	for i in shown.layers.size():
		var layer: PropLayer = shown.layers[i]
		if layer != null and layer.is_moving():
			return true
		if layer != null and layer.is_animated() and not (layer.rest_frame() == layer.frames - 1 and _layer_clock(i) >= layer.settle_seconds()):
			return true
	if _shade.eases() or ((shown.light_reach > 0.0 or shown.casts > 0.0) and actor != null and actor.seen.is_spawning()):
		return true
	if shown.light_reach > 0.0 and not _rested:
		return _clock < shown.light_after or (shown.light_until > 0.0 and _clock < shown.light_until)
	return false


## Layer `i`'s own clock: the look's, ahead by where it starts (`_ahead`).
func _layer_clock(i: int) -> float:
	return _clock + (_ahead[i] if i < _ahead.size() else 0.0)


## The animated layers' frames, on this look's own clock.
func _process(delta: float) -> void:
	if shown == null:
		set_process(false)
		return
	_clock += delta
	_motion_clock += delta
	if not PropLayer.waters_move:
		_hold_waters(delta)
	_shade.step(delta, _come())
	_rocks_for = maxf(_rocks_for - delta, 0.0)
	var gust: Vector2 = _felt.step(delta, seen.place_seen()) if seen != null else Vector2.ZERO
	if gust != Vector2.ZERO:
		_rocks = signf(gust.x) * minf(gust.length() * 2.0, 1.0)
		_rocks_for = ROCKS_FOR
	_drawn = _felt.drawn(delta, seen.place_seen()) if seen != null else 0.0
	_step_ghosts(delta)
	if _talking():
		_talk_clock += delta
		if _talk_ending and shown.talk.frame_at(_talk_clock) == 0:
			# Back on its first frame: the body's own layer from its first.
			_talk_ending = false
			_restart_body_layer()
			_dress_body()
	_step_flare(delta)
	# A passage played to its rest: the look of the state it led into shows, as entered.
	if _next != &"" and _clock + PropLayer.FRAME_SLACK >= shown.settle_seconds():
		show_state(_next, true)
		return
	var moves: bool = _animated()
	# The last frame is always shown: nothing shows it later.
	if not moves or SeenWorld.shows(get_viewport(), seen.place_seen(), SEEN_MARGIN):
		_show_layers()
	_show_light()
	# Every strip held on its last frame and the light settled: nothing moves any more.
	set_process(moves)


## The layers of quiet water stay on the frame they are on: their clocks fall back by what the look's ran on.
func _hold_waters(delta: float) -> void:
	for i in mini(_ahead.size(), shown.layers.size()):
		if shown.layers[i] != null and shown.layers[i].calm:
			_ahead[i] -= delta


## The look as it is at its clocks: its layers and its light.
func _show_frames() -> void:
	if shown == null:
		return
	_show_layers()
	_show_light()


## Each animated layer's frame at its clock (`PropLayer.frame_at`).
func _show_layers() -> void:
	for i in _sprites.size():
		var layer: PropLayer = shown.layers[i] if i < shown.layers.size() else null
		var blend: Sprite2D = _blends[i] if i < _blends.size() else null
		if i == 0 and _talking():
			_sprites[0].frame = shown.talk.frame_at(_talk_clock)
			# Its talking frames stand upright and whole (`talk.dress` has put them where they stand).
			_sprites[0].rotation = 0.0
			_sprites[0].self_modulate.a = 1.0
			if blend != null:
				blend.visible = false
		elif layer != null and _sprites[i] != null:
			if layer.is_animated():
				_sprites[i].frame = layer.frame_at(_layer_clock(i))
			_smooth_layer(i, layer, blend)


## The light in its window, as bright as the prop has come.
func _show_light() -> void:
	var shine: bool = shown.light_reach > 0.0
	if shine and not _rested:
		shine = _clock + PropLayer.FRAME_SLACK >= shown.light_after and (shown.light_until <= 0.0 or _clock < shown.light_until)
	elif shine:
		shine = shown.light_until <= 0.0
	if shine and _light == null:
		_add_light(shown)
	elif not shine and _light != null:
		_parts.erase(_light)
		remove_child(_light)
		_light.queue_free()
		_light = null
	if _light != null:
		LightSpot.set_strength(_light, shown.light_strength * _come() * _guttering())
		if shown.light_tint.a > 0.0:
			LightSpot.set_tint(_light, _light_tint())


## Its light's tint now: from the look before's over the look's fade (clear: its art's).
func _light_tint() -> Color:
	if shown == null or shown.light_tint.a <= 0.0 or _light_from.a <= 0.0 or _clock >= shown.fade:
		return shown.light_tint if shown != null else Color(0.0, 0.0, 0.0, 0.0)
	return _light_from.lerp(shown.light_tint, smoothstep(0.0, shown.fade, _clock))


## How bright its light burns as a gust passes a prop that is `blown` by them: low at first, up and down till it rests.
func _guttering() -> float:
	if _rocks_for <= 0.0 or _rocks == 0.0 or shown.layers.is_empty() or shown.layers[0].blown <= 0.0:
		return 1.0
	var into: float = ROCKS_FOR - _rocks_for
	return 1.0 - absf(_rocks) * GUTTERS * absf(sin(into * ROCKS_RATE)) * _rocks_for / ROCKS_FOR


## How far its light and its shade have come up as the prop spawns in (1: it stands).
func _come() -> float:
	return smoothstep(LIGHTS_FROM, 1.0, actor.seen.spawn_share()) if actor != null and actor.seen.is_spawning() else 1.0


## Layer `i`'s cross-fade into its next frame, its idle motion and its fade in (docs/STYLE.md,
## "Smooth"): how see-through its sprite and its blend's are, and where it leans and stands.
func _smooth_layer(i: int, layer: PropLayer, blend: Sprite2D) -> void:
	var sprite: Sprite2D = _sprites[i]
	var kept: float = 1.0
	var into: float = 0.0
	if blend != null:
		var next: Vector2 = layer.blend_at(_layer_clock(i))
		into = next.y if next.x >= 0.0 else 0.0
		blend.visible = into > 0.0
		if blend.visible:
			blend.frame = int(next.x)
		# Its own frame fades out more slowly than the next fades in, so the two together hardly
		# thin where both are drawn.
		kept = 1.0 - into * into * into
	var motion: Vector3 = layer.motion_at(_motion_clock)
	if layer.stirs > 0.0:
		var stirred: Vector2 = BodySweep.stirred_at(seen.place_seen())
		motion.y += stirred.x * layer.stirs
		motion.x += stirred.y
	if layer.blown > 0.0 and _rocks_for > 0.0:
		var rocked: float = ROCKS_FOR - _rocks_for
		motion.x += deg_to_rad(layer.blown) * _rocks * sin(rocked * ROCKS_RATE) * _rocks_for / ROCKS_FOR
	motion.x += deg_to_rad(layer.indrawn) * _drawn
	if layer.smoulders:
		motion.z *= BodySweep.hottest()
	var shown_share: float = motion.z * _come_in(i)
	sprite.self_modulate.a = kept * shown_share
	if blend != null:
		blend.self_modulate.a = into * shown_share
	layer.lean(sprite, motion)


## How much of layer `i` its look's fade has brought in (1: whole).
func _come_in(i: int) -> float:
	if _rested or i >= _fades_in.size() or _fades_in[i] == 0:
		return 1.0
	return lerpf(_fades_from[i], 1.0, smoothstep(0.0, shown.fade, _clock))


## A hit landed on the body: the look's hit cue plays at its top, and its flare over it from its first
## frame (none: nothing).
func _on_damaged(_by: int, _amount: float, _element: StringName) -> void:
	if shown == null or actor == null:
		return
	if shown.hit_cue != &"" and actor.events != null and not shown.layers.is_empty() and shown.layers[0] != null:
		var size: Vector2i = shown.layers[0].frame_size()
		actor.events.cue_shown.emit(actor.id, shown.hit_cue, seen.place_seen() + Vector2(0.0, -float(size.y) * HIT_CUE_AT), Vector2.DOWN, float(size.x) * 0.5, Color.WHITE, 0)
	if shown.flare == null:
		return
	if _flare == null:
		_flare = Sprite2D.new()
		_flare.name = "Flare"
		add_child(_flare)
		_parts.append(_flare)
		shown.flare.dress(_flare, _place)
	_flare_clock = 0.0
	_flare.frame = 0
	_flare.visible = true
	set_process(true)


## True while a flare plays (not yet on its last, clear frame).
func _flaring() -> bool:
	return _flare != null and _flare.visible


## The flare on by `delta`: its frame at its clock, hidden once it rests on its last (clear) frame.
func _step_flare(delta: float) -> void:
	if not _flaring() or shown == null or shown.flare == null:
		return
	_flare_clock += delta
	var layer: PropLayer = shown.flare
	_flare.frame = layer.frame_at(_flare_clock)
	if _flare_clock + PropLayer.FRAME_SLACK >= float(layer.frames) / layer.fps:
		_flare.visible = false


## The speech box shows `line` said by `speaker` (empty: shut): the body talks while the box is open
## on it, and each line shown plays the look's talk cue.
func _on_speech_changed(speaker: int, line: String) -> void:
	if actor == null or speaker != actor.id:
		return
	var was: bool = _talked
	var says: bool = line != ""
	_talked = says
	if says and shown != null and shown.talk_cue != &"" and actor.events != null:
		actor.events.cue_shown.emit(actor.id, shown.talk_cue, seen.place_seen() + actor.hand_offset, Vector2.UP, 8.0, Color.WHITE, 0)
	if was == _talked:
		return
	if not _talked:
		# The box shut: the talking frames play on to their first, then the body's layer.
		_talk_ending = _talking_look()
		if not _talk_ending:
			_dress_body()
		set_process(_animated())
		return
	if _talk_ending:
		# Talked to again before it settled: it talks on.
		_talk_ending = false
		return
	_talk_clock = 0.0
	_restart_body_layer()
	_dress_body()
	_show_frames()
	set_process(_animated())


## True while the body talks: a seat's box is open on it (or its frames play on to their first) and
## the look shown has talking frames.
func _talking() -> bool:
	return (_talked or _talk_ending) and _talking_look()


## True when the look shown has talking frames and a body sprite to play them on.
func _talking_look() -> bool:
	return shown != null and shown.talk != null and not _sprites.is_empty() and _sprites[0] != null


## The body's layer's clock back to its first frame (where the talking frames start and end).
func _restart_body_layer() -> void:
	if not _ahead.is_empty():
		_ahead[0] = -_clock


## The body's sprite dressed as its talking frames while it talks, else as the look's first layer.
func _dress_body() -> void:
	if shown == null or _sprites.is_empty() or _sprites[0] == null:
		return
	if _talking():
		shown.talk.dress(_sprites[0], _place)
	elif not shown.layers.is_empty() and shown.layers[0] != null:
		_draw_layer(_sprites[0], shown.layers[0])


func _on_entered(state_id: StringName) -> void:
	var was: StringName = _was
	_was = state_id
	if _next != &"":
		_next = state_id
		return
	var look: PropStateLook = actor.prop.look_of(state_id, _guise) if actor != null and actor.prop != null else null
	var passage: PropStateLook = look.passage_from(was) if look != null else null
	if passage == null:
		_lop(actor.prop.states.stump_of(state_id) if actor.prop != null and actor.prop.states != null else 0.0)
		show_state(state_id, true)
		return
	_next = state_id
	_show(passage, true)
	set_process(true)


## The prop `prop_id` is in the guise `guise` from now on.
func _on_guise_changed(prop_id: int, guise: StringName) -> void:
	if actor == null or prop_id != actor.id or guise == _guise:
		return
	_guise = guise
	if _next != &"":
		return
	var look: PropStateLook = actor.prop.look_of(_was, _guise)
	if look != shown:
		_show(look, true, false)
		set_process(true)


## Whether a hit flashes and squashes its body (`PropStates.hit_flashes`).
func _hit_flashes() -> bool:
	return actor.prop == null or actor.prop.states == null or actor.prop.states.hit_flashes


## What a hit shows where it lands in place of that (`PropStates.hit_cue`).
func _hit_cue() -> StringName:
	return actor.prop.states.hit_cue if actor.prop != null and actor.prop.states != null else &""


## All of the body's picture over its lowest `stump` pixels comes off (`PropState.stump`; 0: nothing does), and nothing of
## what was shown fades out: what is left of it is what stays.
func _lop(stump: float) -> void:
	if stump <= 0.0:
		return
	_cut_clean = true
	var body: Sprite2D = _sprites[0] if not _sprites.is_empty() else null
	if body == null or body.texture == null or actor.events == null:
		return
	var size: Vector2 = body.get_rect().size
	var tall: float = size.y - stump * float(ArtDetail.of(body.texture))
	if tall < 1.0:
		return
	var corner: Vector2 = body.region_rect.position if body.region_enabled else Vector2.ZERO
	corner += Vector2(body.frame_coords) * size
	var at: Vector2 = body.global_transform * (body.get_rect().position + Vector2(size.x, tall) * 0.5)
	actor.events.prop_lopped.emit(actor.id, body.texture, Rect2(corner, Vector2(size.x, tall)), at, seen.place_seen().y)


## Its body jerked where it stands (something pulls at it: `LineLook`): `lift` px up and turned by `turn` radians
## from how its look has it; 0 and 0: at rest again.
func jerk(lift: float, turn: float) -> void:
	if _sprites.is_empty() or _sprites[0] == null:
		return
	var body: Sprite2D = _sprites[0]
	body.position += Vector2(0.0, _jerked.x - lift)
	body.rotation += turn - _jerked.y
	_jerked = Vector2(lift, turn)
