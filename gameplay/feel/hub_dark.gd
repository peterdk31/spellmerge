extends Node2D
## The hub's dark, its rings and its reveal (hub awakening HA5, docs/milestones/hub-awakening.md, "The
## dark, in Feel", "The reveal", "The wow, beat by beat"): what a first player meets as the staffs land.
##
## **The dark** (on while HubRules tells `hub_dark_shown(true)`: the guide has not reached its third
## pulse): the room's light nearly none (`Spectacle.set_dark`), so only what gives light shows (a
## bolt, the Runekeeper's rune, the rings); the carried lights out (`CarriedLights.out`, eased as ever);
## the edge's motes, the void's (HA6) and the air hushed but round the guide (`SourceMotes.lit_at`,
## `Spectacle.air_hushed`); the void's layers dark with the light (`hub_void.gd`);
## each seat's wizard's **eyes over the dark** (its face's eye layer lifted over the light,
## `Face.lift_eyes`, plain white), glancing at the Runekeeper for their first second; and the Runekeeper's own pair, dim and
## half shut, blinking in three frames, under the rune on its crook breathing by whole steps (three up
## and three down over two seconds). With the spell light off the dark is a black veil, the eyes over it.
##
## **Hit 2** (`awakening_pulsed(2)`): the camera's first small kick, `KICK_ART_PIXELS` for
## `KICK_FRAMES` frames. **Hit 3** (`awakening_pulsed(3)`, the explosive pulse): a flash of Bone's light
## over the whole picture, up over three frames and down over three, a step each (`FLASH_STEPS`; none
## with `Feel.flash_enabled` off); a shake in whole art pixels, strong for a quarter of a second and
## falling (none with `Feel.shake_enabled` off); and **the reveal**: the dark lifts behind ring 3's live
## front (`PulseView`, the guide's ring) in blocks of `BLOCK` units, each block through three light
## levels over three frames (Smooth), what was hushed given back as the front passes; past the ring's
## end the front goes on into the void until the whole room is lit, the void's motes kindling outward
## behind it past the coast (`hub_void.gd`). As the front reaches the coast the
## view pulls out (`PartyCamera.pull_zoom` to `PULL_ZOOM` for `PULL_SECONDS`, eased by the camera, never
## past its limits). After the reveal the hub is in full light.
##
## **A restore or a joiner** draws the level it is told: `hub_dark_shown(false)` with no third pulse just
## told is the hub lit at once; `hub_dark_shown(true)` the dark at once (a landing, under its loading
## screen). The rings are `awakening_rings.gd`'s, made and stepped here.
##
## View only: it reads the actor table's view, the shots' view of the rings and what the bus tells;
## nothing in the game reads it, and its dice are its own. **Off for automation** (`enabled`: the dark,
## the flash, the shake and the pull), and in tests unless a test turns it on; the rings are drawn always.
##
## **Its sound** is `hub_sound.gd`'s (HA7), told from here each frame: the dark's bed while dark, the
## music held until the reveal's front reaches the coast (both only while it is `enabled`), the blinks
## in the dark, and the rune chimes as the guide's rings cross the places (always, as the rings are).

const ActorsScript := preload("res://core/actors/actors.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const AwakeningRingsScript := preload("res://gameplay/feel/awakening_rings.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const EventsScript := preload("res://core/events/events.gd")
const SourceMotesScript := preload("res://gameplay/feel/source_motes.gd")
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const HubVoidScript := preload("res://gameplay/feel/hub_void.gd")
const HubLifeScript := preload("res://gameplay/feel/hub_life.gd")
const HubSoundScript := preload("res://gameplay/feel/hub_sound.gd")

enum Mode { LIT, DARK, REVEAL }

## One art pixel at 2x detail, in world units.
const ART_PIXEL: float = 0.5
## The veil (the reveal's dark, and the dark with the spell light off): over the bodies, under the motes.
const VEIL_Z: int = SpectacleScript.LIGHT_Z
## The rings over the veil and the motes; the eyes and the rune over them.
const RINGS_Z: int = SpectacleScript.MOTE_Z + 1
const EYES_Z: int = SpectacleScript.MOTE_Z + 2
## The flash over everything in the world (the HUD is drawn over it).
const FLASH_Z: int = RenderingServer.CANVAS_ITEM_Z_MAX
## How far past the room the veil and the flash reach (px): past any picture's edge.
const FAR: float = 4096.0
const VEIL := Color(0.0, 0.0, 0.0, 1.0)

## The reveal's blocks (world units, on the world's grid), each block's veil the frames after the
## front passed it (three light levels, then none), and how far ahead of the front blocks are drawn
## whole black before the drawn edge of the far dark (more than a block's half diagonal and a chord's sag).
const BLOCK: float = 8.0
const STEP_VEILS: PackedFloat32Array = [0.75, 0.5, 0.25]
const BELT: float = 16.0
const EDGE_IN: float = 7.0
const SEGMENTS: int = 96
## The front past ring 3's end (into the void, px/s), and without a ring found within LOST_FRAMES
## frames of the pulse (the motes off, a ring cut short): about ring 3's own speed.
const AFTER_SPEED: float = 700.0
const LOST_SPEED: float = 470.0
const LOST_FRAMES: int = 6
## Round the guide the dark keeps its motes (its rune's embers), px.
const GUIDE_REACH: float = 40.0

## The pull-out: as the front passes the island's coast (about 470 from the Runekeeper; HA4's
## island), the view out to at least PULL_ZOOM for PULL_SECONDS, then back.
const COAST: float = 470.0
const PULL_ZOOM: float = 0.6
const PULL_SECONDS: float = 2.0

## Hit 3's flash: four steps of FLASH_PEAK, one a frame (1, 2 and 4 up, 3, 2 and 1 down), Bone's light.
const FLASH_STEPS: PackedInt32Array = [1, 2, 4, 3, 2, 1]
const FLASH_PEAK: float = 0.9
const FLASH_COLOUR := Color("f4f1ea")
## Hit 2's kick (whole art pixels, up, for its frames) and hit 3's shake (its most art pixels, held
## for SHAKE_STRONG seconds, then falling to none at SHAKE_SECONDS).
const KICK_ART_PIXELS: int = 2
const KICK_FRAMES: int = 3
const SHAKE_ART_PIXELS: int = 6
const SHAKE_STRONG: float = 0.25
const SHAKE_SECONDS: float = 0.5

## The wizards' eyes in the dark: plain white, as ever (the owner, 2026-12-04, on #1147: players are
## not told apart in the dark); a glance at the Runekeeper on landing.
const GLANCE_SECONDS: float = 1.0
## The Runekeeper's eyes in its art (content/props/runekeeper/, from its feet, world units): two
## slits, dim, half shut (EYE_OPEN art pixels tall), blinking every GUIDE_BLINK_SECONDS in three
## frames (half, shut, half).
const GUIDE_EYES: Array[Rect2] = [Rect2(-4.5, -33.5, 3.0, 1.0), Rect2(1.0, -33.5, 3.0, 1.0)]
const GUIDE_EYE_COLOUR := Color("a39fb8")
const GUIDE_BLINK: PackedInt32Array = [1, 0, 1]
const EYE_OPEN: int = 2
const GUIDE_BLINK_SECONDS: float = 1.7
## The rune's breath: a glow of up to RUNE_STEPS steps of RUNE_STEP world pixels round its light (the
## guide's look's `light_at`), a step every RUNE_SECONDS / (2 × RUNE_STEPS), in Fire's light round a
## core of Spark's.
const RUNE_STEPS: int = 3
const RUNE_STEP: float = 1.5
const RUNE_SECONDS: float = 2.0
const RUNE_GLOW := Color(1.0, 0.635, 0.235, 0.16)
const RUNE_CORE := Color(1.0, 0.953, 0.651, 0.9)


## A layer drawn by its owner (`paint` is handed the layer to draw on).
class Layer extends Node2D:
	var paint: Callable = Callable()

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)


## Whether the dark, the flash, the shake and the pull are shown (off under automation).
var enabled: bool = not CommandLine.automated()
## What it draws: the hub lit, its dark, or the reveal riding ring 3. Read only.
var mode: Mode = Mode.LIT
## The reveal's front (radius from its origin, whole art pixels) and origin. Read only.
var front: float = 0.0
var origin: Vector2 = Vector2.ZERO
## This frame's shake (world units, whole art pixels; zero with shake off), and whether it shook last
## frame (so Feel puts the camera back once). Read only.
var shake: Vector2 = Vector2.ZERO
var shook: bool = false
## The flash's veil this frame (0: none). Read only.
var flash: float = 0.0
## The rune's breath now (0 to RUNE_STEPS) and the Runekeeper's eyes' height (art pixels). Read only.
var rune_step: int = 0
var guide_eyes: int = EYE_OPEN

var _spectacle: SpectacleScript = null
var _camera: PartyCameraScript = null
var _rings: AwakeningRingsScript = null
var _field: HubFieldScript = null
var _void: HubVoidScript = null
## The hub's small life (`hub_life.gd`): the mouse, what falls down the shaft, the washing, the moths.
var _life: HubLifeScript = null
var _sound: HubSoundScript = HubSoundScript.new()
var _over: Layer = null
var _flash_layer: Layer = null
## What the bus told: the dark shown, and the third pulse heard (its reveal not yet started).
var _told_dark: bool = false
var _reveal_due: bool = false
var _guide: int = ActorsScript.NONE
var _frame: int = 0
var _clock: float = 0.0
var _reveal_frame: int = 0
var _ring_seen: bool = false
var _pull_left: float = 0.0
var _pulled: bool = false
var _flash_at: int = -1000
var _kick_at: int = -1000
var _shake_at: float = -1000.0
var _blink_at: int = -1000
var _next_blink: float = 0.0
## The room's blocks (`_grid_at` their first corner, `_cols` by `_rows`): the frame the front passed
## each (-1: not yet), and the blocks passed in the last frames, still stepping up.
var _grid_at: Vector2 = Vector2.ZERO
var _cols: int = 0
var _rows: int = 0
var _passed: PackedInt32Array = PackedInt32Array()
var _fresh: PackedInt32Array = PackedInt32Array()
var _fresh_count: int = 0
var _far_corner: float = 0.0
var _bounds: Rect2 = Rect2()
## A row's columns in an annulus: up to two runs, first and last column each.
var _runs: PackedInt32Array = PackedInt32Array([0, -1, 0, -1])
## The far dark's edge, a unit circle (SEGMENTS + 1 points) and one quad's points.
var _circle: PackedVector2Array = PackedVector2Array()
var _quad: PackedVector2Array = PackedVector2Array()
## The faces whose eyes are lifted over the dark (instance ids).
var _faces: PackedInt64Array = PackedInt64Array()
## The guide's feet and its rune this frame (INF: none drawn).
var _guide_at: Vector2 = Vector2.INF
var _rune: Vector2 = Vector2.INF
var _rng: RandomNumberGenerator = FeelDice.made(0xDA4C)
## Whether the last frame drew anything (so the next clears it).
var _drew: bool = false


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = VEIL_Z
	_rings = AwakeningRingsScript.new()
	_rings.name = "AwakeningRings"
	_rings.z_as_relative = false
	_rings.z_index = RINGS_Z
	add_child(_rings)
	# The magic field over the light (HA-R): after the veil at its z, so a woken mote shows in the dark.
	_field = HubFieldScript.new()
	_field.name = "HubField"
	_field.z_index = VEIL_Z
	add_child(_field)
	# The deep void's slow life and its answer to the reveal (HA6).
	_void = HubVoidScript.new()
	_void.name = "HubVoid"
	add_child(_void)
	_life = HubLifeScript.new()
	_life.name = "HubLife"
	add_child(_life)
	_sound.field = _field
	_over = _layer("Eyes", EYES_Z, _paint_over)
	_flash_layer = _layer("Flash", FLASH_Z, _paint_flash)
	_circle.resize(SEGMENTS + 1)
	for i in SEGMENTS + 1:
		var angle: float = TAU * float(i) / float(SEGMENTS)
		_circle[i] = Vector2(cos(angle), sin(angle))
	_quad.resize(4)


func _layer(layer_name: String, z: int, paint: Callable) -> Layer:
	var layer := Layer.new()
	layer.name = layer_name
	layer.z_as_relative = false
	layer.z_index = z
	layer.paint = paint
	add_child(layer)
	return layer


## Where it draws into: the spectacle (its light, its carried lights, its motes) and the party camera.
func setup(spectacle: SpectacleScript, camera: PartyCameraScript) -> void:
	_spectacle = spectacle
	_camera = camera


## Hear the hub's dark, the guide and its pulses (as views: after the tick's steps).
func bind(events: EventsScript) -> void:
	if events == null:
		return
	ViewLater.hear(events.hub_dark_shown, _on_dark_shown)
	ViewLater.hear(events.awakening_pulsed, _on_pulsed)
	ViewLater.hear(events.awakening_level, _on_level)
	ViewLater.hear(events.guide_placed, _on_guide_placed)
	_field.bind(events)


## The awakening's rings (for tests).
func rings() -> AwakeningRingsScript:
	return _rings


## The magic field (HA-R; for tests and the screenshots).
func field() -> HubFieldScript:
	return _field


## The deep void (HA6; for tests and the screenshots).
func deep_void() -> HubVoidScript:
	return _void


## The hub's small life (for tests and the screenshots).
func life() -> HubLifeScript:
	return _life


## The hub's sound (HA7; Feel sets it up, and tests).
func sound() -> HubSoundScript:
	return _sound


func _on_dark_shown(shown: bool) -> void:
	_told_dark = shown
	if shown:
		_reveal_due = false
		_set_mode(Mode.DARK)
	elif _reveal_due and mode == Mode.DARK:
		_reveal_due = false
		_begin_reveal()
	elif mode != Mode.REVEAL:
		_set_mode(Mode.LIT)


func _on_pulsed(level: int, at: Vector2) -> void:
	_rings.pulsed(level)
	_sound.pulsed(level)
	if level == 2:
		_kick_at = _frame + 1
	elif level == 3:
		_flash_at = _frame + 1
		_shake_at = -1.0
		origin = at
		_reveal_due = true


func _on_level(level: int) -> void:
	_rings.level_told(level)
	_sound.level_told()


func _on_guide_placed(actor: int, _at: Vector2, _lines: GuideLines) -> void:
	_guide = actor
	_rings.guide = actor
	_sound.guide_placed(actor)
	# The hub's void layers are the room's: taken as its guide stands, let go as it is left.
	if actor == ActorsScript.NONE:
		_void.clear()
		_life.clear()
	elif is_inside_tree():
		_void.take(get_tree())
		_life.take(get_tree())
	if actor == ActorsScript.NONE:
		# The hub left (or no guide in it): nothing of the dark or its reveal goes with the party.
		_reveal_due = false
		_set_mode(Mode.LIT)
		_pull_left = 0.0


func _begin_reveal() -> void:
	front = 0.0
	_reveal_frame = _frame
	_ring_seen = false
	_pulled = false
	_fresh_count = 0
	_passed.fill(-1)
	_measure_far_corner()
	_set_mode(Mode.REVEAL)


## The farthest corner of the room from the reveal's origin: where the reveal is done.
func _measure_far_corner() -> void:
	_far_corner = 0.0
	for k in 4:
		var corner := Vector2(_bounds.end.x if k & 1 else _bounds.position.x, _bounds.end.y if k & 2 else _bounds.position.y)
		_far_corner = maxf(_far_corner, corner.distance_to(origin))


func _set_mode(to: Mode) -> void:
	mode = to
	# The pull-out outlives the reveal (it holds its two seconds); a new dark ends it.
	if to == Mode.DARK:
		_pull_left = 0.0


## True while the hub is drawn dark, or not yet all revealed.
func is_dark() -> bool:
	return enabled and mode != Mode.LIT


## A frame: `delta` seconds of Feel's clock; `table` the actor table, `rings` the live pulses (the
## shots' view), `bounds` the room's (world px), the settings `flash_on` and `shake_on`, the motes'
## pool for ring 3's burst (null: off), and the shots' view for the magic field's trails (null: none).
func step(delta: float, table: ActorsScript, rings: PulseView, bounds: Rect2, flash_on: bool, shake_on: bool, pool: MotesScript, shots: ShotView = null) -> void:
	_frame += 1
	_clock += delta
	_fit_grid(bounds)
	# The rings first: the reveal rides ring 3 as they read it this frame.
	_rings.step(rings, delta, pool)
	if mode == Mode.REVEAL:
		_ride(delta)
	var view: ActorsView = table.view if table != null else null
	var guide_at: Vector2 = _guide_feet(view)
	_guide_at = guide_at.round() if guide_at.is_finite() else Vector2.INF
	_rune = _guide_at + _rune_at(view.node_of(_guide) as Actor) if _guide_at.is_finite() else Vector2.INF
	_step_shake(shake_on)
	var k: int = _frame - _flash_at
	flash = float(FLASH_STEPS[k]) / 4.0 * FLASH_PEAK if enabled and flash_on and k >= 0 and k < FLASH_STEPS.size() else 0.0
	_step_breath()
	_step_pull(delta)
	_step_spectacle(guide_at)
	_step_eyes(view, guide_at)
	_step_sound(delta, view, rings)
	var low: bool = _spectacle != null and _spectacle.quality.level == EffectsQualityScript.Level.LOW
	_field.step(delta, view, rings, shots, bounds, low)
	_void.step_void(delta, enabled and mode == Mode.REVEAL, front, origin, pool)
	_life.step(delta, view)
	# Drawn again while there is something to draw, and once after (to clear it).
	var drawing: bool = is_dark() or flash > 0.0
	if drawing or _drew:
		queue_redraw()
		_over.queue_redraw()
		_flash_layer.queue_redraw()
	_drew = drawing


func _fit_grid(bounds: Rect2) -> void:
	if bounds == _bounds or not bounds.has_area():
		return
	_bounds = bounds
	if mode == Mode.REVEAL:
		# Another room under a reveal (none should be): the blocks passed are not this room's.
		_set_mode(Mode.LIT)
	_grid_at = (bounds.position / BLOCK).floor() * BLOCK
	_cols = ceili((bounds.end.x - _grid_at.x) / BLOCK)
	_rows = ceili((bounds.end.y - _grid_at.y) / BLOCK)
	_passed.resize(_cols * _rows)
	_passed.fill(-1)
	_fresh.resize(_cols * _rows)
	_fresh_count = 0


## The reveal's front this frame: on ring 3's own live radius (`AwakeningRings`: never a wider ring 1
## or 2 still going out, as three fast hits leave them), past its end on into the void; the blocks it
## passed start their steps up, and the reveal ends with the room lit.
func _ride(delta: float) -> void:
	var ring: float = _rings.radii[3] if _guide != ActorsScript.NONE else 0.0
	var centre: Vector2 = _rings.centres[3] if ring > 0.0 else origin
	var to: float = front
	if ring > 0.0:
		if not _ring_seen and _fresh_count == 0 and front == 0.0:
			# The ring goes out from where it was cast (its caster's hand), not its feet.
			origin = centre.snapped(Vector2.ONE * ART_PIXEL)
			_measure_far_corner()
		_ring_seen = true
		to = snappedf(ring, ART_PIXEL)
	elif _ring_seen or _frame - _reveal_frame >= LOST_FRAMES:
		to = snappedf(front + (AFTER_SPEED if _ring_seen else LOST_SPEED) * clampf(delta, 0.0, 0.1), ART_PIXEL)
	to = maxf(to, front)
	if to > front:
		_mark(front, to)
	front = to
	# The blocks done stepping are dropped.
	var kept: int = 0
	for i in _fresh_count:
		var block: int = _fresh[i]
		if _frame - _passed[block] < STEP_VEILS.size():
			_fresh[kept] = block
			kept += 1
	_fresh_count = kept
	if front >= COAST and not _pulled:
		_pulled = true
		_pull_left = PULL_SECONDS
	if front >= _far_corner + BLOCK and _fresh_count == 0:
		_set_mode(Mode.LIT)


## Every block whose middle is from `inner` to `outer` from the origin, not passed before, passed now.
func _mark(inner: float, outer: float) -> void:
	for j in range(_row_first(outer), _row_last(outer)):
		_annulus_runs(j, inner, outer)
		for run in 2:
			for c in range(_runs[run * 2], _runs[run * 2 + 1] + 1):
				var block: int = j * _cols + c
				if _passed[block] >= 0:
					continue
				var d: float = _block_middle(c, j).distance_to(origin)
				if d >= inner and d < outer:
					_passed[block] = _frame
					_fresh[_fresh_count] = block
					_fresh_count += 1


## The block rows within `outer` of the origin: from the first to before the last.
func _row_first(outer: float) -> int:
	return clampi(floori((origin.y - outer - _grid_at.y) / BLOCK), 0, _rows)


func _row_last(outer: float) -> int:
	return clampi(ceili((origin.y + outer - _grid_at.y) / BLOCK), 0, _rows)


func _block_middle(c: int, j: int) -> Vector2:
	return _grid_at + Vector2((float(c) + 0.5) * BLOCK, (float(j) + 0.5) * BLOCK)


## Row `j`'s columns whose middles may lie from `inner` to `outer` from the origin, into `_runs`.
func _annulus_runs(j: int, inner: float, outer: float) -> void:
	_runs[0] = 0
	_runs[1] = -1
	_runs[2] = 0
	_runs[3] = -1
	var dy: float = _grid_at.y + (float(j) + 0.5) * BLOCK - origin.y
	if absf(dy) >= outer:
		return
	var out_x: float = sqrt(outer * outer - dy * dy)
	if absf(dy) >= inner:
		_set_run(0, origin.x - out_x, origin.x + out_x)
		return
	var in_x: float = sqrt(inner * inner - dy * dy)
	_set_run(0, origin.x - out_x, origin.x - in_x)
	_set_run(1, origin.x + in_x, origin.x + out_x)


func _set_run(run: int, low: float, high: float) -> void:
	_runs[run * 2] = clampi(floori((low - _grid_at.x) / BLOCK - 0.5), 0, _cols)
	_runs[run * 2 + 1] = clampi(ceili((high - _grid_at.x) / BLOCK - 0.5), -1, _cols - 1)


## The guide's feet in the world (INF: none drawn).
func _guide_feet(view: ActorsView) -> Vector2:
	if view == null or _guide == ActorsScript.NONE:
		return Vector2.INF
	var body := view.node_of(_guide) as Node2D
	return view.place_of(body) if body != null and body.is_inside_tree() else Vector2.INF


## Hit 2's kick and hit 3's shake, by whole art pixels.
func _step_shake(shake_on: bool) -> void:
	shook = shake != Vector2.ZERO
	shake = Vector2.ZERO
	if not enabled or not shake_on:
		return
	var kick: int = _frame - _kick_at
	if kick >= 0 and kick < KICK_FRAMES:
		shake = Vector2(0.0, -float(KICK_ART_PIXELS) * ART_PIXEL)
	if _frame == _flash_at:
		_shake_at = _clock
	var since: float = _clock - _shake_at
	if _shake_at >= 0.0 and since < SHAKE_SECONDS:
		var fall: float = 1.0 if since < SHAKE_STRONG else 1.0 - (since - SHAKE_STRONG) / (SHAKE_SECONDS - SHAKE_STRONG)
		var most: int = ceili(float(SHAKE_ART_PIXELS) * fall)
		shake += Vector2(_rng.randi_range(-most, most), _rng.randi_range(-most, most)) * ART_PIXEL


## The rune's breath (three steps up, three down, over RUNE_SECONDS) and the Runekeeper's blink.
func _step_breath() -> void:
	var phase: int = floori(fposmod(_clock, RUNE_SECONDS) / RUNE_SECONDS * float(2 * RUNE_STEPS))
	rune_step = phase if phase <= RUNE_STEPS else 2 * RUNE_STEPS - phase
	if _clock >= _next_blink:
		_next_blink = _clock + GUIDE_BLINK_SECONDS
		_blink_at = _frame
	var k: int = _frame - _blink_at
	guide_eyes = GUIDE_BLINK[k] if k >= 0 and k < GUIDE_BLINK.size() else EYE_OPEN


## The hub's sound: the dark's bed while dark, the music held until the front reaches the coast, the
## blinks while the eyes are drawn over the dark, and the rings' chimes.
func _step_sound(delta: float, view: ActorsView, rings: PulseView) -> void:
	var dark: bool = enabled and mode == Mode.DARK
	_sound.hold(dark, dark or (enabled and mode == Mode.REVEAL and front < COAST))
	_sound.step_blinks(view, dark)
	if dark and _blink_at == _frame and _guide_at.is_finite():
		_sound.guide_blinked(_guide_at)
	_sound.step_rings(delta, rings)


func _step_pull(delta: float) -> void:
	if _pull_left > 0.0:
		_pull_left = maxf(_pull_left - delta, 0.0)
	if _camera != null:
		_camera.pull_zoom = PULL_ZOOM if enabled and _pull_left > 0.0 else PartyCameraScript.MAX_ZOOM


## What the spectacle shows: its light dark, the carried lights out, the motes hushed but round the
## guide (in the dark) or inside the front (in the reveal).
func _step_spectacle(guide_at: Vector2) -> void:
	if _spectacle == null:
		return
	var dark: bool = is_dark()
	_spectacle.set_dark(enabled and mode == Mode.DARK)
	_spectacle.carried_lights.out = dark
	_spectacle.air_hushed = dark
	var motes: SourceMotesScript = _spectacle.source_motes
	if not dark:
		motes.lit_reach = INF
	elif mode == Mode.DARK:
		motes.lit_at = guide_at if guide_at.is_finite() else Vector2.ZERO
		motes.lit_reach = GUIDE_REACH if guide_at.is_finite() else 0.0
	else:
		motes.lit_at = origin
		motes.lit_reach = maxf(front, GUIDE_REACH)


## Each seat's wizard's eyes over the dark, in their own white; put back among their body's layers
## once the front passes them, or as the hub is lit (their look the same either way).
func _step_eyes(view: ActorsView, guide_at: Vector2) -> void:
	if is_dark() and view != null:
		for seat in ActorsScript.SEATS:
			var body := view.node_of(view.shown_of_seat(seat)) as Actor
			if body == null or not body.is_inside_tree():
				continue
			var face: Face = body.face()
			if face == null or _faces.has(face.get_instance_id()):
				continue
			_faces.append(face.get_instance_id())
			face.lift_eyes(EYES_Z, face.glow)
			if guide_at.is_finite() and mode == Mode.DARK:
				face.glance(guide_at - view.place_of(body), GLANCE_SECONDS)
	for i in range(_faces.size() - 1, -1, -1):
		var face := instance_from_id(_faces[i]) as Face
		var passed: bool = not is_dark() or (face != null and mode == Mode.REVEAL and face.global_position.distance_to(origin) < front)
		if face == null or passed:
			if face != null:
				face.lower_eyes()
			_faces.remove_at(i)


## How dark the veil is at world point `at` this frame (0 lit, 1 dark; for tests): in the dark 1,
## in the reveal its block's step behind the front and 1 ahead of it, lit 0.
func veil_at(at: Vector2) -> float:
	if not is_dark():
		return 0.0
	if mode == Mode.DARK:
		return 1.0
	var c: int = floori((at.x - _grid_at.x) / BLOCK)
	var j: int = floori((at.y - _grid_at.y) / BLOCK)
	if c < 0 or j < 0 or c >= _cols or j >= _rows:
		return 1.0
	var passed: int = _passed[j * _cols + c]
	if passed < 0:
		return 1.0
	var age: int = _frame - passed
	return STEP_VEILS[age] if age < STEP_VEILS.size() else 0.0


## How many faces have their eyes over the dark now (for tests).
func lifted_faces() -> int:
	return _faces.size()


## The veil: the dark with the spell light off, or the reveal's dark beyond its front.
func _draw() -> void:
	if not is_dark():
		return
	if mode == Mode.DARK:
		if _spectacle == null or _spectacle.light == null:
			draw_rect(_bounds.grow(FAR), VEIL)
		return
	# Behind the front: each block passed in the last frames at its step's veil.
	for i in _fresh_count:
		var block: int = _fresh[i]
		var age: int = _frame - _passed[block]
		if age >= 0 and age < STEP_VEILS.size():
			draw_rect(Rect2(_block_middle(block % _cols, block / _cols) - Vector2.ONE * BLOCK * 0.5, Vector2.ONE * BLOCK), Color(0.0, 0.0, 0.0, STEP_VEILS[age]))
	# Ahead of it: whole blocks black for a belt, then the far dark drawn whole.
	for j in range(_row_first(front + BELT), _row_last(front + BELT)):
		_annulus_runs(j, front, front + BELT)
		for run in 2:
			for c in range(_runs[run * 2], _runs[run * 2 + 1] + 1):
				if _passed[j * _cols + c] < 0:
					draw_rect(Rect2(_block_middle(c, j) - Vector2.ONE * BLOCK * 0.5, Vector2.ONE * BLOCK), VEIL)
	var near: float = maxf(front + BELT - EDGE_IN, 0.0)
	var far: float = near + _far_corner + FAR
	for i in SEGMENTS:
		_quad[0] = origin + _circle[i] * near
		_quad[1] = origin + _circle[i] * far
		_quad[2] = origin + _circle[i + 1] * far
		_quad[3] = origin + _circle[i + 1] * near
		draw_colored_polygon(_quad, VEIL)


## The Runekeeper's eyes and its rune's breath over the dark.
func _paint_over(layer: Layer) -> void:
	if not is_dark() or mode != Mode.DARK or not _guide_at.is_finite():
		return
	# Each step a rounded square one RUNE_STEP wider, laid over the last: brighter inward, by whole pixels.
	for k in range(rune_step, 0, -1):
		var long: float = float(k) * RUNE_STEP + ART_PIXEL
		var short: float = long - RUNE_STEP
		layer.draw_rect(Rect2(_rune - Vector2(long, short), Vector2(long, short) * 2.0), RUNE_GLOW)
		layer.draw_rect(Rect2(_rune - Vector2(short, long), Vector2(short, long) * 2.0), RUNE_GLOW)
	layer.draw_rect(Rect2(_rune - Vector2.ONE * ART_PIXEL, Vector2.ONE * ART_PIXEL * 2.0), RUNE_CORE)
	if guide_eyes <= 0:
		return
	var height: float = float(guide_eyes) * ART_PIXEL
	for eye: Rect2 in GUIDE_EYES:
		layer.draw_rect(Rect2(_guide_at + eye.position + Vector2(0.0, eye.size.y - height), Vector2(eye.size.x, height)), GUIDE_EYE_COLOUR)


## Where the guide's rune is from its feet: its first look's light (`PropStateLook.light_at`).
static func _rune_at(body: Actor) -> Vector2:
	if body != null and body.prop != null:
		for look: PropStateLook in body.prop.looks:
			if look != null and look.light_reach > 0.0:
				return look.light_at
	return Vector2.ZERO


func _paint_flash(layer: Layer) -> void:
	if flash > 0.0 and _bounds.has_area():
		layer.draw_rect(_bounds.grow(FAR), Color(FLASH_COLOUR, flash))
