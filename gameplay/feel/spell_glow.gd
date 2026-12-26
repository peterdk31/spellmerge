extends RefCounted
## The spells' light on the world (the owner, 2026-12-26: "Spell lights. But not the way it was done
## previously"; of the films, the third way without its lightning arms, and "Glowing edges"): the lights
## themselves. Every shot, lob, disc, beam, hit and blast near a view is a light here, eased in and out, and
## each frame's lights are written as rows (`rows`, `count`), which `glow_field.gd` works out on a small grid
## that the floor's and the bodies' own shaders read. Nothing is drawn here.
##
## - **Each element its own way:** fire flickers and leaves a warm wake that cools, frost holds still and
##   shines on the edges that face it, lightning beats; any other element holds still. A hit or a blast
##   catches on edges alone, or it would be a disc.
## - **Never at once:** a light comes in over COMES seconds, flares as its shot ends and goes over GOES; one
##   let go for a stronger one goes as softly (`_let_go`).
## - **Few:** at most MOVING lights that move and BURSTS that do not, the strongest and nearest the middle of
##   a view first; many at once each give a little less (`crowding`), and the field caps what they add up to.
## - **By place:** how strong they show is the room's (`RoomBase.spell_glow`, `RoomLights.glow_at`), eased as a light
##   crosses into another's.
## - **"Flashes" off:** no beat, no flicker, no flare, and a blast's light fainter.
##
## The native module walks the shots and writes the rows where it is loaded (`LightKernel.glow_follow`,
## `glow_rows`); the GDScript here is the reference and the fallback, the same to the bit
## (tests/gameplay/feel/test_spell_glow.gd). View only: it reads the shots' views and changes nothing.

const NativeScript := preload("res://core/native/native.gd")

const MOVING: int = 48
const BURSTS: int = 16
const LIGHTS: int = MOVING + BURSTS
## What a light is of (`source`): none, a shot, a lob, a saw's disc, a beam's stretch, a hit or a blast, one
## that goes out, and a wisp.
const NONE: int = 0
const SHOT: int = 1
const LOB: int = 2
const SAW: int = 3
const BEAM: int = 4
const BURST: int = 5
const GONE: int = 6
const WISP: int = 7
## How each kind of light behaves (`kind`).
const PLAIN: int = 0
const FIRE: int = 1
const FROST: int = 2
const LIGHTNING: int = 3
## Floats a light's row holds, and where: its foot on the floor and its wake's end, its colour, strength,
## reach, kind, whether it is a burst and a line (a beam), the way it flies, its place's gain and how far it
## uncovers a dark hall.
const ROW: int = 16
const R_AT: int = 0
const R_END: int = 2
const R_COLOUR: int = 4
const R_STRENGTH: int = 7
const R_REACH: int = 8
const R_KIND: int = 9
const R_BURST: int = 10
const R_LINE: int = 11
const R_WAY: int = 12
const R_GAIN: int = 14
const R_HALL: int = 15
## How high over the floor a light flies (px).
const HEIGHT: float = 12.0
## How long a light takes to come and to go, and a change of place's strength of 1 (s).
const COMES: float = 0.09
const GOES: float = 0.4
const PLACE_EASE: float = 0.35
## How fast a wake's end follows its light, by kind (a share a second).
const WAKES: PackedFloat64Array = [3.4, 2.2, 5.0, 9.0]
## A light that moved farther than this in a frame jumped (a portal, a swap): its wake does not cross the room.
const JUMP: float = 90.0
## A shot this small gives the least light, one this much bigger the most.
const SMALL: float = 1.5
const BIG: float = 7.0
const STRENGTHS: Vector2 = Vector2(0.62, 1.25)
const REACHES: Vector2 = Vector2(46.0, 92.0)
## How far past a view a light is still followed (px), how many start a frame, and how much more a new one must
## be worth than the least one held to take its place.
const NEAR: float = 70.0
const BEGIN_MOST: int = 8
const BETTER: float = 1.5
## The beams' stretches lit a frame.
const BEAM_PARTS: int = 12
const BEAM_STRENGTH: float = 0.75
const BEAM_REACH: float = 56.0
## A burst's light by its cue's, its least reach, and its share with "Flashes" off. A second one this near a young
## one of its colour is the same one, lit again.
const BURST_STRENGTH: float = 1.6
const BURST_REACH: float = 1.5
const BURST_LEAST: float = 70.0
const BURST_FAINT: float = 0.45
const BURST_SAME: float = 26.0
## How much brighter a second one may be and still be the same, how faint a burst may be taken over, and how soon one
## ends that others need the room of (s).
const BURST_LIKE: float = 1.6
const BURST_OUT: float = 0.06
const BURST_ENDS: float = 0.1
## From how many lights each gives less, and by how much a light more.
const CROWD_FROM: float = 6.0
const CROWD_SHARE: float = 0.03

## The lights, by slot: the first MOVING those that move, then the bursts. Read only.
var source: PackedByteArray = PackedByteArray()
var id: PackedInt64Array = PackedInt64Array()
var index: PackedInt32Array = PackedInt32Array()
var held: PackedByteArray = PackedByteArray()
var at: PackedVector2Array = PackedVector2Array()
var end: PackedVector2Array = PackedVector2Array()
var way: PackedVector2Array = PackedVector2Array()
var strength: PackedFloat32Array = PackedFloat32Array()
var most: PackedFloat32Array = PackedFloat32Array()
var reach: PackedFloat32Array = PackedFloat32Array()
## How far it has gone out (from 1 to 0; it flares meanwhile), a burst's age and how long it lasts.
var pop: PackedFloat32Array = PackedFloat32Array()
var age: PackedFloat32Array = PackedFloat32Array()
var seconds: PackedFloat32Array = PackedFloat32Array()
var kind: PackedByteArray = PackedByteArray()
var colour: PackedColorArray = PackedColorArray()
## Its place's strength and how dark a hall it stands in, and what they ease to.
var gain: PackedFloat32Array = PackedFloat32Array()
var gain_to: PackedFloat32Array = PackedFloat32Array()
var hall: PackedFloat32Array = PackedFloat32Array()
var hall_to: PackedFloat32Array = PackedFloat32Array()
## This frame's lights (`count` rows), and the slots begun by the last `follow` (`begun_count` of them).
var rows: PackedFloat32Array = PackedFloat32Array()
var count: int = 0
var begun: PackedInt32Array = PackedInt32Array()
var begun_count: int = 0
## Which shots are held already, by their number in the list followed (`follow`'s own, all 0 between calls).
var taken: PackedByteArray = PackedByteArray()
## The share each light gives of itself in a crowd (eased).
var crowding: float = 1.0
var flashes: bool = true
var _kernel: Object = null
var _scores: PackedFloat64Array = PackedFloat64Array()


func _init() -> void:
	for name: StringName in [&"source", &"id", &"index", &"held", &"at", &"end", &"way", &"strength", &"most", &"reach", &"pop", &"age", &"seconds", &"kind", &"colour", &"gain", &"gain_to", &"hall", &"hall_to"]:
		var column: Variant = get(name)
		column.resize(LIGHTS)
	rows.resize(LIGHTS * ROW)
	begun.resize(BEGIN_MOST)
	_scores.resize(BEGIN_MOST)
	use_native(true)


## The native module's loops while `on` and it is loaded and knows this script's members; the GDScript's else.
func use_native(on: bool) -> bool:
	_kernel = NativeScript.light_kernel() if on else null
	if _kernel != null and not _kernel.has_method(&"check_glow"):
		_kernel = null
	if _kernel != null:
		var wrong: PackedStringArray = _kernel.call(&"check_glow", self)
		if not wrong.is_empty():
			push_error("Spell glow: the native module does not know this script: %s" % ", ".join(wrong))
			_kernel = null
	return _kernel != null


## A new frame: no light is held until a list that has it is followed.
func begin() -> void:
	held.fill(0)


## The lights of the first `of` things of one list (`from`: SHOT, LOB, SAW or WISP): each held one moved to where its
## thing is now, `fraction` of the way from `was` to `places`, and the strongest and nearest new ones begun
## (`begun`: their colour, kind and place are the caller's to give). `ids` tells the things apart; `alive`, where
## not empty, which of them there are; `sizes` how big each is; `views` the views' boxes.
func follow(from: int, ids: PackedInt64Array, places: PackedVector2Array, was: PackedVector2Array, alive: PackedByteArray, sizes: PackedFloat32Array, of: int, fraction: float, views: PackedVector4Array, delta: float) -> void:
	begun_count = 0
	of = mini(of, mini(ids.size(), mini(places.size(), mini(was.size(), sizes.size()))))
	if taken.size() < of:
		taken.resize(of)
	if _kernel != null:
		begun_count = int(_kernel.call(&"glow_follow", self, from, ids, places, was, alive, sizes, of, fraction, views, delta))
	else:
		begun_count = _follow(from, ids, places, was, alive, sizes, of, fraction, views, delta)


func _follow(from: int, ids: PackedInt64Array, places: PackedVector2Array, was: PackedVector2Array, alive: PackedByteArray, sizes: PackedFloat32Array, of: int, fraction: float, views: PackedVector4Array, delta: float) -> int:
	var gated: bool = not alive.is_empty()
	var turn: float = minf(delta * 14.0, 1.0)
	for k in MOVING:
		if source[k] != from:
			continue
		var n: int = index[k]
		if n >= of or ids[n] != id[k] or (gated and alive[n] == 0):
			n = -1
			if not gated:
				# A list with no slots of its own closes up as its things end.
				for other in of:
					if ids[other] == id[k]:
						n = other
						break
		if n < 0:
			continue
		index[k] = n
		held[k] = 1
		taken[n] = 1
		var x: float = lerpf(was[n].x, places[n].x, fraction)
		var y: float = lerpf(was[n].y, places[n].y, fraction)
		var dx: float = x - at[k].x
		var dy: float = y - at[k].y
		var far: float = sqrt(dx * dx + dy * dy)
		if far > JUMP:
			end[k] = Vector2(x, y)
		elif far > 0.2:
			way[k] = Vector2(lerpf(way[k].x, dx / far, turn), lerpf(way[k].y, dy / far, turn))
		at[k] = Vector2(x, y)
	# The best new ones, the best first.
	var found: int = 0
	for n in of:
		if taken[n] != 0 or (gated and alive[n] == 0):
			continue
		var score: float = _worth(places[n].x, places[n].y, _strength_of(sizes[n]), views)
		if score <= 0.0 or (found == BEGIN_MOST and score <= _scores[found - 1]):
			continue
		var to: int = mini(found, BEGIN_MOST - 1)
		while to > 0 and _scores[to - 1] < score:
			_scores[to] = _scores[to - 1]
			begun[to] = begun[to - 1]
			to -= 1
		_scores[to] = score
		begun[to] = n
		found = mini(found + 1, BEGIN_MOST)
	for k in MOVING:
		if source[k] == from and held[k] != 0:
			taken[index[k]] = 0
	var free: int = 0
	var out: int = 0
	for b in found:
		while free < MOVING and source[free] != NONE:
			free += 1
		if free >= MOVING:
			_let_go(_scores[b], views)
			break
		var n: int = begun[b]
		var place := Vector2(lerpf(was[n].x, places[n].x, fraction), lerpf(was[n].y, places[n].y, fraction))
		var big: float = clampf((sizes[n] - SMALL) / BIG, 0.0, 1.0)
		source[free] = from
		id[free] = ids[n]
		index[free] = n
		held[free] = 1
		at[free] = place
		end[free] = place
		way[free] = Vector2.ZERO
		strength[free] = 0.0
		most[free] = _strength_of(sizes[n])
		reach[free] = lerpf(REACHES.x, REACHES.y, big)
		pop[free] = 0.0
		begun[out] = free
		out += 1
	return out


## The light of a thing of size `size` at its most.
static func _strength_of(size: float) -> float:
	return lerpf(STRENGTHS.x, STRENGTHS.y, clampf((size - SMALL) / BIG, 0.0, 1.0))


## What a light `strong` at (x, y) is worth: most in the middle of a view, nothing out of every one.
func _worth(x: float, y: float, strong: float, views: PackedVector4Array) -> float:
	var best: float = 0.0
	for view: Vector4 in views:
		if x < view.x - NEAR or y < view.y - NEAR or x > view.z + NEAR or y > view.w + NEAR:
			continue
		var dx: float = x - (view.x + view.z) * 0.5
		var dy: float = y - (view.y + view.w) * 0.5
		best = maxf(best, strong * (1.0 - 0.5 * minf(sqrt(dx * dx + dy * dy) / 400.0, 1.0)))
	return best


## With no room for a light worth `score`: the least one held goes out for it, softly, one at a time.
func _let_go(score: float, views: PackedVector4Array) -> void:
	var least: int = -1
	var worth: float = 0.0
	for k in MOVING:
		if source[k] == GONE:
			return
		var own: float = _worth(at[k].x, at[k].y, most[k], views)
		if least < 0 or own < worth:
			least = k
			worth = own
	if score > worth * BETTER:
		source[least] = GONE
		pop[least] = 0.0


## No room for a light `strong` at `place` (`hold` said -1): the least one held goes out for it, if it is worth less.
func make_room(place: Vector2, strong: float, views: PackedVector4Array) -> void:
	_let_go(_worth(place.x, place.y, strong, views), views)


## The slot of the light of `from` with the id `of`, held from now on (-1: none yet, and room for none). A new one
## (`begun_count` 1) starts dark.
func hold(from: int, of: int) -> int:
	begun_count = 0
	var free: int = -1
	for k in MOVING:
		if source[k] == from and id[k] == of:
			held[k] = 1
			return k
		if free < 0 and source[k] == NONE:
			free = k
	if free < 0:
		return -1
	source[free] = from
	id[free] = of
	# No wake of its own (`write`): its caller lays both its ends.
	index[free] = -1
	held[free] = 1
	strength[free] = 0.0
	pop[free] = 0.0
	way[free] = Vector2.ZERO
	begun_count = 1
	begun[0] = free
	return free


## A hit's or a blast's light (a cue's `light` part): round `place`, `far` px, `strong` at its most, over `lasts`
## seconds, in `tint`. The slot it took (-1: none). With every slot taken the faintest soon goes out for the next ones,
## and this one takes its place only if it is all but out: none is cut off.
func burst(place: Vector2, far: float, strong: float, lasts: float, tint: Color) -> int:
	var slot: int = MOVING
	var least: float = INF
	var bright: float = strong * BURST_STRENGTH
	for k in range(MOVING, LIGHTS):
		if source[k] == NONE:
			if least > 0.0:
				least = 0.0
				slot = k
			continue
		var left: float = most[k] * (1.0 - age[k] / seconds[k])
		if at[k].distance_squared_to(place) < BURST_SAME * BURST_SAME and colour[k].is_equal_approx(tint) and age[k] < seconds[k] * 0.5 and bright <= left * BURST_LIKE:
			# Lit again where it is: it lasts on, exactly as bright now as it was. (A brighter one is a light of its own.)
			_last_until(k, maxf(seconds[k], age[k] + lasts * 0.6), left)
			return k
		if left < least:
			least = left
			slot = k
	if source[slot] == BURST and least > BURST_OUT:
		_last_until(slot, minf(seconds[slot], age[slot] + BURST_ENDS), least)
		return -1
	source[slot] = BURST
	id[slot] = 0
	at[slot] = place
	end[slot] = place
	way[slot] = Vector2.ZERO
	strength[slot] = 0.0
	most[slot] = bright
	reach[slot] = maxf(far * BURST_REACH, BURST_LEAST)
	age[slot] = 0.0
	seconds[slot] = lasts
	colour[slot] = tint
	kind[slot] = kind_of(tint)
	return slot


## Burst `k`, `left` bright now, lasts until its age is `ends`, fading from what it is.
func _last_until(k: int, ends: float, left: float) -> void:
	seconds[k] = ends
	most[k] = left / maxf(1.0 - age[k] / ends, 0.001)


## How a light behaves by its look's bits (the element cards').
static func kind_of_look(look: int) -> int:
	if look & 1 != 0:
		return FIRE
	if look & 2 != 0:
		return FROST
	return LIGHTNING if look & 16 != 0 else PLAIN


## A cue tells no element: by its colour.
static func kind_of(tint: Color) -> int:
	if tint.r > tint.b * 1.8 and tint.r > tint.g * 1.25:
		return FIRE
	return FROST if tint.b > tint.r * 1.4 else PLAIN


## Every light eased `delta` seconds on at the clock `now`, those not held since `begin` going out, and written into
## `rows`.
func write(now: float, delta: float) -> void:
	var wakes := Vector4(1.0 - exp(-WAKES[0] * delta), 1.0 - exp(-WAKES[1] * delta), 1.0 - exp(-WAKES[2] * delta), 1.0 - exp(-WAKES[3] * delta))
	if _kernel != null:
		count = int(_kernel.call(&"glow_rows", self, now, delta, wakes, crowding, flashes))
	else:
		count = _write(now, delta, wakes, crowding, flashes)
	crowding = lerpf(crowding, 1.0 / (1.0 + maxf(float(count) - CROWD_FROM, 0.0) * CROWD_SHARE), 1.0 - exp(-3.0 * delta))


func _write(now: float, delta: float, wakes: Vector4, share: float, beats: bool) -> int:
	var out: int = 0
	for k in LIGHTS:
		var from: int = source[k]
		if from == NONE:
			continue
		var power: float = 0.0
		var wide: float = reach[k]
		var far: Vector2 = end[k]
		if from == BURST:
			age[k] = age[k] + delta
			if age[k] >= seconds[k]:
				source[k] = NONE
				continue
			power = most[k] * (1.0 - age[k] / seconds[k]) * _smooth(age[k] / minf(0.07, seconds[k] * 0.4))
			if not beats:
				power *= BURST_FAINT
		else:
			if from != GONE and held[k] == 0:
				from = GONE
				source[k] = GONE
				pop[k] = 1.0
			if from == GONE:
				pop[k] = maxf(pop[k] - delta / GOES, 0.0)
				strength[k] = maxf(strength[k] - delta * most[k] / GOES, 0.0)
				if strength[k] <= 0.0:
					source[k] = NONE
					continue
			else:
				strength[k] = minf(strength[k] + delta * most[k] / COMES, most[k])
			power = strength[k]
			# It flares as it ends: up over the first fifth of its going, then out.
			if pop[k] > 0.0 and beats:
				var up: float = minf((1.0 - pop[k]) * 5.0, 1.0)
				var flare: float = up * (2.0 - up) * pop[k] * pop[k]
				power += flare * 0.6 * most[k]
				wide *= 1.0 + 0.35 * flare
			if index[k] >= 0:
				var by: float = wakes[kind[k]]
				far = Vector2(lerpf(end[k].x, at[k].x, by), lerpf(end[k].y, at[k].y, by))
				end[k] = far
		var step: float = delta / PLACE_EASE
		gain[k] = move_toward(gain[k], gain_to[k], step)
		hall[k] = move_toward(hall[k], hall_to[k], step)
		if beats:
			power *= beat(kind[k], k, now)
		var i: int = out * ROW
		rows[i + R_AT] = at[k].x
		rows[i + R_AT + 1] = at[k].y + HEIGHT
		rows[i + R_END] = far.x
		rows[i + R_END + 1] = far.y + HEIGHT
		rows[i + R_COLOUR] = colour[k].r
		rows[i + R_COLOUR + 1] = colour[k].g
		rows[i + R_COLOUR + 2] = colour[k].b
		rows[i + R_STRENGTH] = power * share
		rows[i + R_REACH] = wide
		rows[i + R_KIND] = float(kind[k])
		rows[i + R_BURST] = 1.0 if from == BURST else 0.0
		rows[i + R_LINE] = 1.0 if index[k] < 0 else 0.0
		rows[i + R_WAY] = way[k].x
		rows[i + R_WAY + 1] = way[k].y
		rows[i + R_GAIN] = gain[k]
		rows[i + R_HALL] = hall[k]
		out += 1
	return out


static func _smooth(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## How bright the light in slot `slot` is now by its kind: fire breathes, lightning beats, the rest hold still.
static func beat(of: int, slot: int, now: float) -> float:
	if of == FIRE:
		return 0.72 + 0.5 * _noise(now * 9.0, slot) * (0.6 + 0.8 * _noise(now * 3.1, slot + 101))
	if of == LIGHTNING:
		# Beats of uneven strength some nine a second, each up at once (two frames) and dying away.
		var t: float = now * 9.0 + float(slot) * 0.37
		var whole: int = floori(t)
		var part: float = t - float(whole)
		var last: float = hashed(whole - 1, slot)
		var next: float = hashed(whole, slot)
		return 0.35 + 1.2 * (next * next * _smooth(part / 0.3) * _tail(part) + last * last * _tail(1.0 + part))
	return 1.0


## A beat's dying away (exp(-2.6 t), near enough, with no curve that differs between platforms).
static func _tail(t: float) -> float:
	var d: float = 1.0 + 0.65 * t
	return 1.0 / (d * d * d * d)


static func _noise(t: float, of: int) -> float:
	var whole: int = floori(t)
	var part: float = _smooth(t - float(whole))
	var a: float = hashed(whole, of)
	return a + (hashed(whole + 1, of) - a) * part


## A number from 0 to 1 by `n` and `of`.
static func hashed(n: int, of: int) -> float:
	var h: int = (n * 374761393 + of * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h) / 4294967295.0


## Every light out at once (a new world).
func clear() -> void:
	source.fill(NONE)
	count = 0
