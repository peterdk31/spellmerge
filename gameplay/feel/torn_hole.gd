extends Node2D
## The way home as the view draws it (the portal home, a world's last gate too; the owner, 2026-12-25: "the
## hole, without the wizard"): the wizard's floor torn open from the other side, by the hole the staffs were
## once dropped through. The ground cracks with light, the boards burst up and rain down, and there is a room
## far away in the hole, a candle burning in it. Nobody is seen there; once in a while the light dims, as if
## somebody passed.
##
## On its rim stands a candle for each standing wizard in its colour, which takes flame as that wizard steps
## in: `gather_door_looks.gd` says which (`show_candles`) and when it opens (`open_at`) or goes (`close`).
##
## Its art is tools/last_gate_art.py's (art/last_gate/). It lies on the floor, under the bodies; what lifts it
## out of a dark room are two of the room's own lights (`LightSpot`), one close in and one far round it, and the
## warm air over it (`_air`), added over the night and over who stands in it: a dark room's light alone never
## brings the art all the way back. **Smooth** (docs/STYLE.md): it opens over its frames, everything else eases.
## It is heard as it is seen (`audio`): the crack, one knock from below, the boards bursting, each once, then
## the far room's low tone, hardly there, held while it is open.
##
## View only, on the frame's own time: never state, nothing in the game reads it.

const AudioScript := preload("res://core/audio/audio.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const HOLE_ART: Texture2D = preload("res://art/last_gate/hole@2x.png")
const ROOM_ART: Texture2D = preload("res://art/last_gate/room@2x.png")
const CANDLE_ART: Texture2D = preload("res://art/last_gate/candle@2x.png")
const FLAME_ART: Texture2D = preload("res://art/last_gate/flame@2x.png")
const PLANK_ART: Texture2D = preload("res://art/last_gate/plank@2x.png")
const GLOW_ART: Texture2D = preload("res://gameplay/feel/hole_glow.tres")
const GLOW_BLEND: Material = preload("res://gameplay/feel/hole_glow_blend.tres")

## The sheets' frames (tools/last_gate_art.py): the hole's (the last is it open), the candles' and flames' a
## colour (a player's ramp, then the spark's for nobody known), the flames' shapes and the planks.
const FRAMES: int = 11
const RAMPS: int = 5
const FLICKERS: int = 4
const PLANKS: int = 4
## The hole's middle in its frame, from the frame's own (art pixels).
const HOLE_OFFSET: Vector2 = Vector2(0.0, 2.0)
## When each frame of the hole begins, in seconds from the first crack: it cracks, holds a moment as it is
## knocked on, and bursts (BURST, the first frame of the hole itself).
const FRAME_AT: PackedFloat32Array = [0.0, 0.07, 0.24, 0.32, 0.46, 0.50, 0.54, 0.59, 0.65, 0.72, 0.80]
const BURST: float = 0.46
## Its sounds (`audio/sfx`), when each is heard, and the tone held from the burst on.
const SOUNDS: Array[StringName] = [&"gate_cracks", &"gate_knock", &"gate_bursts"]
const SOUND_AT: PackedFloat32Array = [0.0, 0.32, BURST]
const ROOM_TONE: StringName = &"gate_room"
## When the candles have come up, and when everything of its opening is over.
const CANDLES_AT: float = 0.7
const CANDLE_SECONDS: float = 0.35
const OPENED: float = 1.6
## Where the candles stand on its rim, by the order of the standing (pixels from its middle).
const CANDLES: Array[Vector2] = [Vector2(-28.0, -3.0), Vector2(28.0, -6.0), Vector2(-24.0, 20.0), Vector2(26.0, 18.0)]
## How high a candle's wick is over its foot, and how fast a flame grows or goes, in its size a second.
const WICK: float = 7.0
const FLAME_GROWS: float = 5.0
const FLAME_FPS: float = 6.0
## The planks thrown up: how each flies (pixels a second across and up), how it turns (radians a second), and
## which it is. They fall back and sink into the ground over PLANK_SINKS seconds.
const THROWN: Array[Vector2] = [Vector2(-64.0, 150.0), Vector2(48.0, 172.0), Vector2(-26.0, 196.0), Vector2(78.0, 132.0), Vector2(14.0, 142.0), Vector2(-88.0, 118.0)]
const TURNS: PackedFloat32Array = [7.0, -6.0, 9.0, 5.0, -10.0, -5.0]
const FALLS: float = 520.0
const PLANK_SINKS: float = 0.35
## The far candle's slow flicker (its two waves, radians a second), and how often somebody passes before it
## (seconds from one to the next, the least and what is added), and for how long.
const FLICKER_WAVES: Vector2 = Vector2(1.7, 2.9)
const PASS_EVERY: Vector2 = Vector2(14.0, 16.0)
const PASS_SECONDS: float = 2.4
const PASS_DEEP: float = 0.8
## Its light: close in and far round it (reach, strength), warm, and the steps the strength is told in.
const NEAR_LIGHT: Vector2 = Vector2(58.0, 1.0)
const FAR_LIGHT: Vector2 = Vector2(150.0, 0.7)
const LIGHT_FLICKER: float = 0.08
const LIGHT_STEP: float = 0.1
const WARM: Color = Color("ffd9a0")
const GLOW_SIZE: Vector2 = Vector2(150.0, 118.0)
const GLOW: Color = Color(1.0, 0.66, 0.28, 0.34)
const AIR_SIZE: Vector2 = Vector2(76.0, 66.0)
const AIR: Color = Color(1.0, 0.5, 0.08, 0.26)
## The dust that rises in its light: how many motes, how high each rises and how long that takes.
const MOTES: int = 9
const MOTE_RISE: float = 34.0
const MOTE_SECONDS: float = 4.5

## Told the hole's middle (world pixels) as it bursts open: Feel's one jolt (none: nobody hears it).
var jolt: Callable = Callable()

## The Audio service it is heard on (Feel's; null: silent), its sounds played so far and the tone's handle.
var audio: AudioScript = null
var _heard: int = 0
var _tone: int = 0

## Seconds since it began to open (OPENED and past: open), and the frame's time it runs on.
var _age: float = 0.0
var _clock: float = 0.0
## When somebody passes next, and how many have (each wait its own).
var _passes_at: float = 0.0
var _passed: int = 0
var _hole: Sprite2D = null
var _high: Sprite2D = null
var _low: Sprite2D = null
var _glow: Sprite2D = null
var _air: Sprite2D = null
var _dust: Node2D = null
var _near: Marker2D = null
var _far: Marker2D = null
var _planks: Array[Sprite2D] = []
var _candles: Array[Sprite2D] = []
var _flames: Array[Sprite2D] = []
## The colour each candle is to have (a frame of its sheet): another's, it sinks away and comes up in it.
var _ramps: PackedInt32Array = PackedInt32Array()
## Each candle's flame as it is wanted and drawn (0 out ... 1 whole), and whether it stands and how far up it is.
var _burns: PackedFloat32Array = PackedFloat32Array()
var _burning: PackedFloat32Array = PackedFloat32Array()
var _stands: PackedFloat32Array = PackedFloat32Array()
var _standing: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_glow = _sprite(GLOW_ART, 1)
	_glow.material = GLOW_BLEND
	_glow.scale = GLOW_SIZE / GLOW_ART.get_size()
	_hole = _sprite(HOLE_ART, FRAMES)
	_low = _sprite(ROOM_ART, 2)
	_low.frame = 1
	_high = _sprite(ROOM_ART, 2)
	for part: Sprite2D in [_hole, _low, _high]:
		part.offset = HOLE_OFFSET
	_dust = Node2D.new()
	_dust.draw.connect(_draw_dust)
	add_child(_dust)
	for k in CANDLES.size():
		_candles.append(_sprite(CANDLE_ART, RAMPS))
		_candles[k].offset = Vector2(0.0, -9.0)
	for k in CANDLES.size():
		_flames.append(_sprite(FLAME_ART, RAMPS * FLICKERS))
		_flames[k].offset = Vector2(0.0, -10.0)
	for k in THROWN.size():
		_planks.append(_sprite(PLANK_ART, PLANKS))
		_planks[k].frame = k % PLANKS
	_air = _sprite(GLOW_ART, 1)
	_air.material = GLOW_BLEND
	_air.scale = AIR_SIZE / GLOW_ART.get_size()
	_air.z_index = SpectacleScript.LIGHT_Z + 1
	for list: PackedFloat32Array in [_burns, _burning, _stands, _standing]:
		list.resize(CANDLES.size())
	_ramps.resize(CANDLES.size())
	_near = _light(NEAR_LIGHT.x)
	_far = _light(FAR_LIGHT.x)
	close()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# The lights stand in the tree only while it is open.
	for spot: Marker2D in [_near, _far]:
		if is_instance_valid(spot) and spot.get_parent() == null:
			spot.free()


func _sprite(art: Texture2D, frames: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = art
	sprite.hframes = frames
	sprite.scale = Vector2.ONE / float(ArtDetail.DETAIL)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite


func _light(reach: float) -> Marker2D:
	var spot := Marker2D.new()
	LightSpot.mark(spot, reach, 0.0, LIGHT_FLICKER, WARM)
	return spot


## It opens at `at` (world pixels), from its first crack; `as_it_stands` (after a restore): it is open already.
func open_at(at: Vector2, as_it_stands: bool) -> void:
	position = at
	_age = OPENED if as_it_stands else 0.0
	_clock = 0.0
	_passed = 0
	_heard = SOUNDS.size() if as_it_stands else 0
	_passes_at = _wait()
	_standing.fill(0.0)
	_burning.fill(0.0)
	# A light spot keeps the place it comes into the tree at.
	for spot: Marker2D in [_near, _far]:
		if spot.is_inside_tree():
			remove_child(spot)
		add_child(spot)
	set_process(true)
	show()
	_pose()


## It is gone (the world left, or told again after a restore).
func close() -> void:
	set_process(false)
	hide()
	if audio != null and _tone != 0:
		audio.release(_tone)
	_tone = 0
	for spot: Marker2D in [_near, _far]:
		if spot.is_inside_tree():
			remove_child(spot)
	for list: PackedFloat32Array in [_burns, _burning, _stands, _standing]:
		list.fill(0.0)


func is_open() -> bool:
	return is_processing()


## The candles on its rim: `lit` how bright each one's flame is (0 to 1; one a standing wizard), `ramps` its
## player's colour (-1: nobody known). `at_once`: as they stand, nothing eases (after a restore).
func show_candles(lit: PackedFloat32Array, ramps: PackedInt32Array, at_once: bool = false) -> void:
	for k in CANDLES.size():
		var there: bool = k < lit.size()
		_stands[k] = 1.0 if there else 0.0
		_burns[k] = lit[k] if there else 0.0
		if there:
			_ramps[k] = ramps[k] if k < ramps.size() and ramps[k] >= 0 and ramps[k] < RAMPS - 1 else RAMPS - 1
		if at_once:
			_candles[k].frame = _ramps[k]
			_standing[k] = _stands[k]
			_burning[k] = _burns[k]
	_pose()


## The frame its hole is drawn at, and how big candle `k`'s flame is now (for tests).
func frame_now() -> int:
	return _hole.frame


func flame_of(k: int) -> float:
	return _burning[k]


## How far up candle `k` stands (0 to 1), and the colour it is drawn in (for tests).
func standing_of(k: int) -> float:
	return _standing[k]


func ramp_of(k: int) -> int:
	return _candles[k].frame


## How far the light is dimmed now, 0 to PASS_DEEP (for tests).
func dimmed() -> float:
	return _low.modulate.a


func _process(delta: float) -> void:
	var before: float = _age
	_age = minf(_age + delta, OPENED)
	_clock += delta
	if before < BURST and _age >= BURST and jolt.is_valid():
		jolt.call(global_position)
	_sound()
	if _clock > _passes_at + PASS_SECONDS:
		_passed += 1
		_passes_at = _clock + _wait()
	for k in CANDLES.size():
		if _standing[k] == 0.0:
			_candles[k].frame = _ramps[k]
		var its_own: bool = _candles[k].frame == _ramps[k]
		_burning[k] = move_toward(_burning[k], _burns[k] if its_own else 0.0, delta * FLAME_GROWS)
		if _age >= CANDLES_AT:
			_standing[k] = move_toward(_standing[k], _stands[k] if its_own else 0.0, delta / CANDLE_SECONDS)
	_pose()


## The sounds its age has come to; the tone again if Audio let go of it (every sound stopped at once).
func _sound() -> void:
	if audio == null:
		return
	while _heard < SOUNDS.size() and _age >= SOUND_AT[_heard]:
		audio.play(SOUNDS[_heard], global_position)
		_heard += 1
	if _age >= BURST and not audio.is_held(_tone):
		_tone = audio.hold(ROOM_TONE, null, global_position, INF)


## How long till somebody passes: a little different each time.
func _wait() -> float:
	return PASS_EVERY.x + PASS_EVERY.y * fposmod(float(_passed) * 0.618 + 0.3, 1.0)


## Everything where the hole's age and the clock have it.
func _pose() -> void:
	var frame: int = 0
	while frame < FRAMES - 1 and _age >= FRAME_AT[frame + 1]:
		frame += 1
	_hole.frame = frame
	var whole: bool = frame == FRAMES - 1
	var passing: float = clampf((_clock - _passes_at) / PASS_SECONDS, 0.0, 1.0) if whole else 0.0
	var dim: float = PASS_DEEP * smoothstep(0.0, 0.35, passing) * (1.0 - smoothstep(0.6, 1.0, passing))
	_low.modulate.a = dim
	_high.modulate.a = (1.0 - dim) * (0.5 + 0.28 * sin(_clock * FLICKER_WAVES.x) + 0.22 * sin(_clock * FLICKER_WAVES.y)) * _open_share(0.8, 1.1) if whole else 0.0
	_low.visible = dim > 0.0
	_high.visible = whole
	# The light flares as it bursts, then settles.
	var bright: float = _open_share(0.0, BURST) * 0.35 + _open_share(BURST, BURST + 0.1) * 0.65
	_glow.modulate = Color(GLOW, GLOW.a * bright * (1.0 - dim * 0.6) * (1.9 - 0.9 * _open_share(BURST + 0.1, OPENED)))
	_air.modulate = Color(AIR, AIR.a * bright * (1.0 - dim * 0.7))
	_shine(_near, NEAR_LIGHT.y * bright * (1.0 - dim * 0.35))
	_shine(_far, FAR_LIGHT.y * bright * (1.0 - dim * 0.6))
	_pose_planks()
	_pose_candles()
	_dust.visible = whole
	if whole:
		_dust.modulate.a = _open_share(0.9, OPENED)
		_dust.queue_redraw()


## 0 at `from` seconds of its opening, 1 from `to` on.
func _open_share(from: float, to: float) -> float:
	return clampf((_age - from) / (to - from), 0.0, 1.0)


## Told in steps: each new strength writes the room's lights again.
func _shine(spot: Marker2D, strength: float) -> void:
	if spot.is_inside_tree():
		LightSpot.set_strength(spot, clampf(snappedf(strength, LIGHT_STEP), 0.0, 1.0))


func _pose_planks() -> void:
	var since: float = _age - BURST
	for k in _planks.size():
		var plank: Sprite2D = _planks[k]
		# Up and down again, to the ground a little below where it broke off.
		var down: float = 2.0 * THROWN[k].y / FALLS
		var flown: float = clampf(since, 0.0, down)
		var left: float = 1.0 - clampf((since - down) / PLANK_SINKS, 0.0, 1.0)
		plank.visible = since > 0.0 and left > 0.0 and _age < OPENED
		if not plank.visible:
			continue
		plank.position = Vector2(THROWN[k].x * (0.12 + flown), FALLS * 0.5 * flown * flown - THROWN[k].y * flown + THROWN[k].x * 0.1)
		plank.rotation = TURNS[k] * flown
		plank.modulate.a = left


func _pose_candles() -> void:
	for k in _candles.size():
		var up: float = _standing[k]
		var eased: float = 1.0 - (1.0 - up) * (1.0 - up)
		_candles[k].visible = up > 0.0
		_candles[k].modulate.a = up
		_candles[k].position = CANDLES[k] + Vector2(0.0, -9.0 * (1.0 - eased))
		var burns: float = _burning[k] * up
		_flames[k].visible = burns > 0.01
		_flames[k].position = _candles[k].position + Vector2(0.0, -WICK)
		_flames[k].scale = _candles[k].scale * Vector2(0.6 + 0.4 * burns, burns)
		_flames[k].frame = _candles[k].frame * FLICKERS + (int(_clock * FLAME_FPS) + k) % FLICKERS


## Dust in the light over the hole, each mote on its own way up, out of nothing and into it again.
func _draw_dust() -> void:
	for k in MOTES:
		var way: float = fposmod(_clock / MOTE_SECONDS + float(k) * 0.618, 1.0)
		var x: float = 4.0 + 19.0 * sin(float(k) * 2.4) + 2.5 * sin(_clock * 0.9 + float(k))
		var y: float = 12.0 * cos(float(k) * 1.9) - MOTE_RISE * (way - 0.3)
		_dust.draw_rect(Rect2(x, y, 1.0, 1.0), Color(WARM, sin(way * PI) * 0.8))
