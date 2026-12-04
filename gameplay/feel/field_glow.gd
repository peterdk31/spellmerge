extends RefCounted
## The magic field's glow field (hub awakening HA-R, docs/milestones/hub-awakening.md, "How it is
## drawn, for cost"): the stamps of walking, the shots' trails and the blasts' ripples, a texel every
## CELL world units over the whole room, each texel one byte: its level (low 3 bits, `FieldLook`'s
## REST to FLARE) and its colour (the high 5: 0 the field's own family, else a spell ramp,
## `FieldLook.SPELL_RAMPS`). `magic_field.gdshader` reads it as a texture; the low-effects path
## (`field_low.gd`) reads its lists.
##
## **A stamp** sets a texel's target level and takes the texel if the level is the texel's or higher
## (an equal one's colour replaces the old; a lower one changes nothing). **The climb and the fall**
## (`step`): a texel below its target climbs a level a frame (rest straight to half, then lit, flare:
## Smooth, as under the feet); one at its target that is not stamped again steps down a level every
## FALL_SECONDS (lit, half, dim, rest), each a whole step.
##
## **The lists:** every lit texel is on one of two lists of fixed size, made once, each texel at most
## once (`_where` says where; a texel already on a list is refreshed in place): walking's
## (WALK_ENTRIES) and the spells' (SPELL_ENTRIES). When the spells' list is full a new spell stamp is
## dropped, never an old light put out, and spells never take walking's entries, so the players'
## trails stay whole however many shots fly. A texel that falls to rest leaves its list.
##
## No allocation a frame: the bytes, the lists and the picture are made once a room (`fit`); the
## picture is written a changed texel at a time and handed to the GPU through `TextureUpload` on a
## frame it changed. View only.

const FieldLook := preload("res://gameplay/feel/field_look.gd")

## World units a texel each way.
const CELL: float = 4.0
## The lists' sizes.
const WALK_ENTRIES: int = 2048
const SPELL_ENTRIES: int = 8192
## A level's fall, every this many seconds of Feel's clock.
const FALL_SECONDS: float = 0.15
## Who stamped a texel (what the low-effects path draws first): walking, a ripple, a shot.
enum Source { WALK, RIPPLE, SHOT }

## The room's first corner (world) and its size in texels. Read only.
var origin: Vector2 = Vector2.ZERO
var width: int = 0
var height: int = 0
## Each texel's byte (level | colour << 3), as the picture holds it. Read only.
var bytes: PackedByteArray = PackedByteArray()
## The lists (texel indices) and how much of each is used. Read only.
var walk_list: PackedInt32Array = PackedInt32Array()
var walk_count: int = 0
var spell_list: PackedInt32Array = PackedInt32Array()
var spell_count: int = 0
## Who last took each texel (`Source`). Read only.
var source: PackedByteArray = PackedByteArray()
## Spell stamps dropped with the spells' list full, all told (for tests).
var dropped: int = 0
## Whether the picture changed since the last hand.
var changed: bool = false

## Each texel's target level, and the time since it last stepped (or was stamped).
var _target: PackedByteArray = PackedByteArray()
var _fall: PackedFloat32Array = PackedFloat32Array()
## Where each texel is listed: 0 nowhere, i + 1 at walking's entry i, -(i + 1) at the spells' entry i.
var _where: PackedInt32Array = PackedInt32Array()
var _image: Image = null
var _upload: TextureUpload = TextureUpload.new()
var _texture: ImageTexture = null


func _init() -> void:
	walk_list.resize(WALK_ENTRIES)
	spell_list.resize(SPELL_ENTRIES)


## The field over `room` (world): made again only for another size; cleared.
func fit(room: Rect2) -> void:
	origin = room.position
	var w: int = maxi(ceili(room.size.x / CELL), 1)
	var h: int = maxi(ceili(room.size.y / CELL), 1)
	if w != width or h != height:
		width = w
		height = h
		var n: int = w * h
		bytes.resize(n)
		source.resize(n)
		_target.resize(n)
		_fall.resize(n)
		_where.resize(n)
		_image = Image.create_empty(w, h, false, Image.FORMAT_R8)
	clear()


## Every texel put out at once (a new landing: `awakening_level(0)`).
func clear() -> void:
	bytes.fill(0)
	source.fill(0)
	_target.fill(0)
	_fall.fill(0.0)
	_where.fill(0)
	walk_count = 0
	spell_count = 0
	if _image != null:
		_image.fill(Color(0.0, 0.0, 0.0, 0.0))
		changed = true


## The picture the shader reads (R8, `width` by `height`); handed this frame if it changed.
func texture() -> Texture2D:
	if _image == null:
		return null
	if changed or _texture == null:
		changed = false
		_texture = _upload.hand(_image)
	return _texture


## The texel at world `at` (-1: outside the room).
func texel_at(at: Vector2) -> int:
	var x: int = floori((at.x - origin.x) / CELL)
	var y: int = floori((at.y - origin.y) / CELL)
	if x < 0 or y < 0 or x >= width or y >= height:
		return -1
	return y * width + x


## The level of texel `t` (REST outside).
func level_of(t: int) -> int:
	return bytes[t] & 7 if t >= 0 and t < bytes.size() else FieldLook.REST


## The colour (spell ramp, 0 the field's own) of texel `t`.
func colour_of(t: int) -> int:
	return bytes[t] >> 3 if t >= 0 and t < bytes.size() else 0


## The level texel `t` is climbing to.
func target_of(t: int) -> int:
	return _target[t] if t >= 0 and t < _target.size() else FieldLook.REST


## Stamp texel `t` to `level` in `colour` by `who` (`Source`; walking's list for WALK, the spells'
## for the rest): true when it took the texel (false: lower than it is, or the spells' list full).
func stamp(t: int, level: int, colour: int, who: int) -> bool:
	if t < 0 or t >= bytes.size() or level <= FieldLook.REST:
		return false
	var now: int = maxi(bytes[t] & 7, _target[t])
	if level < now:
		return false
	if _where[t] == 0:
		if who == Source.WALK:
			if walk_count >= WALK_ENTRIES:
				return false
			walk_list[walk_count] = t
			walk_count += 1
			_where[t] = walk_count
		else:
			if spell_count >= SPELL_ENTRIES:
				dropped += 1
				return false
			spell_list[spell_count] = t
			spell_count += 1
			_where[t] = -spell_count
	_target[t] = level
	_fall[t] = 0.0
	source[t] = who
	_put(t, (bytes[t] & 7) | (colour << 3))
	return true


## A frame of `delta` seconds: each listed texel climbs a level toward its target or, at it, steps
## down a level every FALL_SECONDS; one at rest leaves its list.
func step(delta: float) -> void:
	walk_count = _step_list(walk_list, walk_count, delta, 1)
	spell_count = _step_list(spell_list, spell_count, delta, -1)


func _step_list(list: PackedInt32Array, count: int, delta: float, sign_of: int) -> int:
	var i: int = 0
	while i < count:
		var t: int = list[i]
		var byte: int = bytes[t]
		var level: int = byte & 7
		var target: int = _target[t]
		if level < target:
			level = FieldLook.HALF if level < FieldLook.HALF else level + 1
			_fall[t] = 0.0
			_put(t, (byte & ~7) | mini(level, target))
		else:
			_fall[t] += delta
			if _fall[t] >= FALL_SECONDS:
				_fall[t] = 0.0
				level -= 1
				_target[t] = level
				_put(t, ((byte & ~7) | level) if level > FieldLook.REST else 0)
		if level <= FieldLook.REST and _target[t] <= FieldLook.REST:
			# Off its list: the last entry takes its place.
			count -= 1
			var last: int = list[count]
			list[i] = last
			_where[last] = (i + 1) * sign_of
			_where[t] = 0
			continue
		i += 1
	return count


## Texel `t`'s byte now `byte`, in the picture too.
func _put(t: int, byte: int) -> void:
	if bytes[t] == byte:
		return
	bytes[t] = byte
	# A quarter over the byte, so a rounding or a truncating write both land on it.
	_image.set_pixel(t % width, t / width, Color((float(byte) + 0.25) / 255.0, 0.0, 0.0, 1.0))
	changed = true


## Walking's disc at world `at`: the texel under the feet to flare, within `lit` to lit and within
## `half` to half, in the field's own colour; at most `budget` texels. Returns the texels stamped.
func disc(at: Vector2, lit: float, half: float, budget: int) -> int:
	var under: int = texel_at(at)
	if budget <= 0:
		return 0
	# The texel under the feet first, so a short budget never drops the flare.
	stamp(under, FieldLook.FLARE, 0, Source.WALK)
	var used: int = 1 if under >= 0 else 0
	var reach: int = ceili(half / CELL)
	var cx: int = floori((at.x - origin.x) / CELL)
	var cy: int = floori((at.y - origin.y) / CELL)
	for dy in range(-reach, reach + 1):
		var y: int = cy + dy
		if y < 0 or y >= height:
			continue
		for dx in range(-reach, reach + 1):
			var x: int = cx + dx
			if x < 0 or x >= width:
				continue
			if used >= budget:
				return used
			var t: int = y * width + x
			var d: float = (origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL).distance_to(at)
			var level: int = FieldLook.FLARE if t == under else (FieldLook.LIT if d <= lit else (FieldLook.HALF if d <= half else FieldLook.REST))
			if level > FieldLook.REST and t != under:
				stamp(t, level, 0, Source.WALK)
				used += 1
	return used


## The texels of a line from world `from` to `to` (both ends), in `out` from its start; their count
## (0: longer than `most` texels, or off the room at both ends).
func line(from: Vector2, to: Vector2, out: PackedInt32Array, most: int) -> int:
	var x0: int = floori((from.x - origin.x) / CELL)
	var y0: int = floori((from.y - origin.y) / CELL)
	var x1: int = floori((to.x - origin.x) / CELL)
	var y1: int = floori((to.y - origin.y) / CELL)
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	if steps + 1 > most or steps + 1 > out.size():
		return 0
	var n: int = 0
	for i in steps + 1:
		var f: float = float(i) / float(maxi(steps, 1))
		var x: int = roundi(lerpf(float(x0), float(x1), f))
		var y: int = roundi(lerpf(float(y0), float(y1), f))
		if x >= 0 and y >= 0 and x < width and y < height:
			out[n] = y * width + x
			n += 1
	return n
