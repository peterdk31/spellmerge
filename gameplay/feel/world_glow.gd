extends RefCounted
## The spells light the world (the owner, 2026-12-26: "Spell lights. But not the way it was done previously";
## of the films, the third way without its lightning arms, and "Glowing edges"): what holds its parts together.
## The spectacle makes one with the spell light ("Dynamic lighting") and steps it once a frame.
##
##     lights    `spell_glow.gd`: a light a shot, lob, disc, wisp, beam's stretch, fence's half, hit and blast, eased
##     field     `glow_field.gd`: this frame's lights on a small grid a view, one picture
##     still     `still_glow.gd`: the lamps and other lights that stand (`still_on`)
##     floor     `ground/lit_floor.gdshader`: the baked floor's own shader reads the field
##     bodies    `lit_bodies.gd`, `lit_body.gdshader`: the bodies' and props' own sprites read it
##
## So nothing is drawn that was not drawn before, and many lights cost a pixel what one does. Here is where the
## lights come from, and what each is told as it begins: its colour (as the shots' drawing shows it), its kind by
## its element's card, and its place's strength (`RoomLights.glow_at`). In a dark hall, where the light's pass
## leaves nothing, each light also uncovers the floor round it, softly (`uncover`). View only.

const GlowScript := preload("res://gameplay/feel/spell_glow.gd")
const FieldScript := preload("res://gameplay/feel/glow_field.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const StillGlowScript := preload("res://gameplay/feel/still_glow.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## The fences' halves lit a frame (a line of light each, as a beam's stretch), how strongly and how far.
const FENCE_HALVES: int = 8
const FENCE_STRENGTH: float = 0.45
const FENCE_REACH: float = 44.0
## A thunderbolt's light: how far, how strong, how long.
const BOLT_REACH: float = 110.0
const BOLT_STRENGTH: float = 1.1
const BOLT_SECONDS: float = 0.45
## How many lights a frame are asked again where they are.
const PLACES_A_FRAME: int = 4
## What a light uncovers of a dark hall: how far by its reach, at most (a burst farther), and how strongly.
const HALL_SHARE: float = 1.35
const HALL_REACH: float = 78.0
const HALL_BURST_REACH: float = 130.0
const HALL_STRENGTH: float = 0.3
const HALL_WHITE: float = 0.55
const HALL_MOST: float = 0.5
## The colours remembered, by look.
const COLOURS_MOST: int = 256

## The longest the lights leap on after steps let by: a hit's light is shorter than a long wait and would go unseen.
const LATE_MOST: float = 0.05

## The lights that stand still too (still_glow.gd): `still_on`; the spell light they are read from.
var still_on: bool = StillGlowScript.ON
var light: SpellLightScript = null
var still: StillGlowScript = StillGlowScript.new()
## The spells' views (`hand_spells`; null: none), and the places' strengths.
var spells: SpellsView = null
var rooms: RoomLightsScript = null
## Feel's worker threads (null: none used).
var jobs: FeelJobsScript = null
## Set in the hub's dark: the place's strength while it lasts (x < 0: the rooms').
var dark_place: Vector2 = Vector2(-1.0, 0.0)
## Whether anything is lit (a benchmark holds it against none).
var on: bool = true:
	set(value):
		if on and not value:
			let_go()
		on = value
var lights: GlowScript = GlowScript.new()
var field: FieldScript = FieldScript.new()
var bodies: LitBodiesScript = LitBodiesScript.new()
var _boxes: PackedVector4Array = PackedVector4Array()
var _grounds: PackedVector2Array = PackedVector2Array()
var _all: PackedByteArray = PackedByteArray()
var _bolt_last: int = -1
## The seconds of the steps let by while a worker was at the last one (`LATE_MOST` at most), and whether this
## frame's step handed over a picture the last draw had not waited for.
var _late: float = 0.0
var _behind: bool = false
var _place_next: int = 0
var _colours: Dictionary[int, Color] = {}
var _row: PackedFloat32Array = PackedFloat32Array()
## The actors as this frame draws them (their ramps).
var _table: ActorsView = null
## The light's look colours (`LightGrid.glow_of`).
var _looks: LightGridScript = null


func _init(looks: LightGridScript) -> void:
	_looks = looks
	_row.resize(16)
	LitBodiesScript.warm()


## Whether the light lies on the floors too, or on things and bodies alone.
func light_floors(on: bool) -> void:
	FloorBakeScript.light_floors(on)


## Every light `delta` seconds on at the clock `now`, from the shots of `manager` and the spells' views, in the
## views `seen`, and the field worked out; the bodies of `table` near them drawn lit.
func step(now: float, delta: float, manager: ProjectileManagerScript, table: ActorsView, near: NearBodiesScript, seen: ViewBoxesScript) -> void:
	if not on:
		return
	# A worker still reads the last step's lights: they stand a frame more, and this one's time is the next step's.
	_behind = field.begun()
	if not field.hand_over():
		_behind = false
		_late = minf(_late + delta, LATE_MOST)
		return
	delta += _late
	_late = 0.0
	_table = table
	var shown: int = 0
	if seen != null:
		if _boxes.size() < seen.count:
			_boxes.resize(seen.count)
		for k in seen.count:
			var box: Rect2 = seen.boxes[k]
			if box.has_area():
				_boxes[shown] = Vector4(box.position.x, box.position.y, box.end.x, box.end.y)
				shown += 1
	if _boxes.size() != shown:
		_boxes.resize(shown)
	lights.begin()
	if manager != null and not _boxes.is_empty():
		# The beams first: they hold theirs for as long as they shine.
		if spells != null:
			_follow_beams()
		_follow_shots(manager.shot_view, delta)
		_follow_spells(delta)
		# Last: they take only the room that is left.
		if spells != null:
			_follow_fences(Engine.get_physics_interpolation_fraction())
	_ask_places()
	lights.write(now, delta)
	if still_on and light != null:
		still.step(field, light, rooms, dark_place)
	elif still.count > 0:
		still.let_go(field)
	field.fit(_boxes)
	field.begin(lights.rows, lights.count, now, jobs)
	bodies.step(table, near)


## The light worked out handed over, if it is done: just before every draw (the spectacle connects it).
## A frame has one picture: with the last one handed over by its step, this one is the next frame's (a texture takes
## one upload a frame, so a second would be drawn in the first one's place with its own corner).
func hand_over() -> void:
	if not _behind:
		field.hand_over()
	_behind = false


## A hit's or a blast's light, as a cue's `light` part tells it (`SpellLight.flash`'s numbers).
func flash(at: Vector2, reach: float, strength: float, seconds: float, core: Color, ramp: int, look: int) -> void:
	if not on or reach <= 0.0 or strength <= 0.0 or seconds <= 0.0 or not at.is_finite():
		return
	var slot: int = lights.burst(at, reach, strength, seconds, _colour_of(ramp, look, core))
	if slot >= 0:
		_place(slot, true)


func _follow_shots(shots: ShotView, delta: float) -> void:
	lights.follow(GlowScript.SHOT, shots._seq, shots._pos, shots._prev, shots._alive, shots._radius, shots.slot_high(), Engine.get_physics_interpolation_fraction(), _boxes, delta)
	for b in lights.begun_count:
		var slot: int = lights.begun[b]
		var shot: int = lights.index[slot]
		_dress(slot, shots.get_actor_of(shot), shots.get_look_of(shot), shots.get_core_of(shot))


func _follow_spells(delta: float) -> void:
	if spells == null:
		return
	var lobs: LobView = spells.lobs()
	if lobs != null and lobs.lobs > 0:
		if _grounds.size() < lobs.lobs:
			_grounds.resize(lobs.lobs)
		# A lob lights the ground under it.
		for r in lobs.lobs:
			_grounds[r] = lobs.ground(r) - Vector2(0.0, GlowScript.HEIGHT)
		_follow_list(GlowScript.LOB, lobs.id, _grounds, lobs.radius, lobs.lobs, lobs.caster, lobs.look, lobs.core, delta)
	var saws: SawView = spells.saws()
	if saws != null and saws.discs > 0:
		_follow_list(GlowScript.SAW, saws.id, saws.at, saws.radius, saws.discs, saws.caster, saws.look, saws.core, delta)
	var wisps: WispView = spells.wisps()
	if wisps != null and wisps.wisps > 0:
		_follow_list(GlowScript.WISP, wisps.id, wisps.at, wisps.radius, wisps.wisps, wisps.caster, wisps.look, wisps.core, delta)
	var bolts: ThunderboltView = spells.bolts()
	if bolts != null:
		_strike(bolts)


## One list of carriers that move, each row's place its thing's now.
func _follow_list(from: int, ids: PackedInt64Array, places: PackedVector2Array, sizes: PackedFloat32Array, of: int, casters: PackedInt32Array, looks: PackedInt32Array, cores: PackedColorArray, delta: float) -> void:
	lights.follow(from, ids, places, places, _all, sizes, of, 1.0, _boxes, delta)
	for b in lights.begun_count:
		var slot: int = lights.begun[b]
		var r: int = lights.index[slot]
		_dress(slot, casters[r], looks[r], cores[r])


## The beams' stretches as far as each is drawn (`BeamView.reach`), each a line of light.
func _follow_beams() -> void:
	var beams: BeamView = spells.beams()
	if beams == null:
		return
	var parts: int = 0
	for r in beams.rows:
		if beams.on[r] == 0:
			continue
		var left: float = beams.reach[r]
		for n in range(1, beams.count[r]):
			if left <= 0.0:
				break
			if parts >= GlowScript.BEAM_PARTS:
				return
			var from: Vector2 = beams.points[r * beams.stride + n - 1]
			var to: Vector2 = beams.points[r * beams.stride + n]
			var length: float = from.distance_to(to)
			if length > left:
				to = from.move_toward(to, left)
			left -= length
			parts += 1
			var slot: int = lights.hold(GlowScript.BEAM, beams.born[r] * GlowScript.BEAM_PARTS + n)
			if slot < 0:
				lights.make_room(from, GlowScript.BEAM_STRENGTH, _boxes)
				continue
			lights.at[slot] = from
			lights.end[slot] = to
			if lights.begun_count > 0:
				lights.most[slot] = GlowScript.BEAM_STRENGTH
				lights.reach[slot] = GlowScript.BEAM_REACH
				_dress(slot, beams.caster[r], beams.look(r), beams.tint(r))


## The first FENCE_HALVES halves of the fences in a view, each a line in its own end's light. Their shots have lights
## of their own, so these only join them, and push none out.
func _follow_fences(fraction: float) -> void:
	var fences: FenceView = spells.fences()
	if fences == null:
		return
	var halves: int = 0
	for n in fences.arcs:
		var a: Vector2 = fences.a_was[n].lerp(fences.a_at[n], fraction)
		var b: Vector2 = fences.b_was[n].lerp(fences.b_at[n], fraction)
		var middle: Vector2 = (a + b) * 0.5
		if fences.age[n] < SpellLimits.FENCE_GROW or not _seen(middle):
			continue
		for second in 2:
			if halves >= FENCE_HALVES:
				return
			halves += 1
			# A beam's stretch has an id over 0.
			var slot: int = lights.hold(GlowScript.BEAM, -((fences.a_seq[n] * 65536 + fences.b_seq[n] % 65536) * 2 + second) - 1)
			if slot < 0:
				# No room for a new one; those after it may have theirs already.
				continue
			lights.at[slot] = b if second == 1 else a
			lights.end[slot] = middle
			if lights.begun_count > 0:
				lights.most[slot] = FENCE_STRENGTH
				lights.reach[slot] = FENCE_REACH
				_dress(slot, fences.b_caster[n] if second == 1 else fences.a_caster[n], fences.b_look[n] if second == 1 else fences.a_look[n], fences.b_core[n] if second == 1 else fences.a_core[n])


## Whether `place` is in one of this frame's views.
func _seen(place: Vector2) -> bool:
	for box: Vector4 in _boxes:
		if place.x >= box.x and place.y >= box.y and place.x <= box.z and place.y <= box.w:
			return true
	return false


## A burst for each thunderbolt that struck since the last frame.
func _strike(bolts: ThunderboltView) -> void:
	# Numbers lower than any seen: a snapshot was restored, or a new run began.
	var highest: int = -1
	for r in bolts.bolts:
		highest = maxi(highest, bolts.id[r])
	if highest >= 0 and highest < _bolt_last:
		_bolt_last = -1
	var newest: int = _bolt_last
	for r in bolts.bolts:
		if bolts.id[r] <= _bolt_last:
			continue
		newest = maxi(newest, bolts.id[r])
		var slot: int = lights.burst(bolts.at[r], BOLT_REACH, BOLT_STRENGTH, BOLT_SECONDS, _colour_of(_ramp_of(bolts.caster[r]), bolts.look[r], bolts.core[r]))
		if slot >= 0:
			_place(slot, true)
	_bolt_last = newest


## A light begun by `caster`'s spell: its colour, how it behaves and its place's strength.
func _dress(slot: int, caster: int, look: int, core: Color) -> void:
	lights.colour[slot] = _colour_of(_ramp_of(caster), look, core)
	lights.kind[slot] = GlowScript.kind_of_look(look)
	_place(slot, true)


## The ramp `caster`'s spells are drawn in (NONE for no actor: the enemy ramp).
func _ramp_of(caster: int) -> int:
	return _table.ramp_of(caster) if _table != null else ActorsScript.NONE


func _colour_of(ramp: int, look: int, core: Color) -> Color:
	return _glow_of(ProjectileManagerScript.look_color(ramp, 1, look), core)


## The glow a shot of instance colour `data` and core `core` is drawn with.
func _glow_of(data: Color, core: Color) -> Color:
	var key: int = hash(data) ^ (hash(core) << 20)
	var known: Color = _colours.get(key, Color.TRANSPARENT)
	if known.a > 0.0:
		return known
	_row[8] = data.r
	_row[9] = data.g
	_row[10] = data.b
	_row[11] = data.a
	_row[12] = core.r
	_row[13] = core.g
	_row[14] = core.b
	var glow: Vector3 = _looks.glow_of(_row, 0)
	if _colours.size() >= COLOURS_MOST:
		_colours.clear()
	var made := Color(glow.x, glow.y, glow.z)
	_colours[key] = made
	return made


## The strength of the place light `slot` is in; at once for a new one, else eased to.
func _place(slot: int, new: bool = false) -> void:
	var shows: Vector2 = dark_place
	if shows.x < 0.0:
		shows = rooms.glow_at(lights.at[slot]) if rooms != null else Vector2.ONE
	lights.gain_to[slot] = shows.x
	lights.hall_to[slot] = shows.y
	if new:
		lights.gain[slot] = shows.x
		lights.hall[slot] = shows.y


## A few lights a frame asked where they are now: a shot crosses into another room.
func _ask_places() -> void:
	for n in PLACES_A_FRAME:
		_place_next = (_place_next + 1) % GlowScript.LIGHTS
		if lights.source[_place_next] != GlowScript.NONE:
			_place(_place_next)


## In a dark hall nothing is seen that the light's grid leaves black: a faint light of its own for each of this
## frame's lights there, after the `carried` ones. How many rows there are then.
func uncover(carried: CarriedLightsScript) -> int:
	var out: int = carried.count
	var most: int = carried.rows.size() / SpellLightScript.STRIDE
	for k in lights.count:
		var i: int = k * GlowScript.ROW
		var hall: float = lights.rows[i + GlowScript.R_HALL]
		if hall <= 0.0 or out >= most:
			continue
		var farthest: float = HALL_BURST_REACH if lights.rows[i + GlowScript.R_BURST] > 0.0 else HALL_REACH
		var foot := Vector2(lights.rows[i], lights.rows[i + 1])
		# Nearly white: it lifts the dark off the floor's own drawing, whose colour is the field's to give. In the
		# spell's own colour the stones went, and a round flat glow was left.
		var tint := Color(lights.rows[i + GlowScript.R_COLOUR], lights.rows[i + GlowScript.R_COLOUR + 1], lights.rows[i + GlowScript.R_COLOUR + 2]).lerp(Color.WHITE, HALL_WHITE)
		SpellLightScript.write_spot_row(carried.rows, out, foot, minf(lights.rows[i + GlowScript.R_REACH] * HALL_SHARE, farthest), tint, minf(lights.rows[i + GlowScript.R_STRENGTH] * HALL_STRENGTH, HALL_MOST) * hall, 0.0, 0.0)
		out += 1
	return out


## Another world laid: nothing of the last one's lights shows in it.
func new_world() -> void:
	lights.clear()
	field.dark()
	_bolt_last = -1


## No light, and nothing drawn through it any more ("Dynamic lighting" off).
func let_go() -> void:
	lights.clear()
	still.let_go(field)
	field.dark()
	# The field may be freed next: this once the worker is waited for.
	field.finish()
	bodies.let_go()
