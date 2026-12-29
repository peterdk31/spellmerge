extends RefCounted
## Whether a pattern can be dodged by walking (gameplay/run/elite_staffs.gd, content/staff_recipes): it
## plays staffs cast again and again from one spot and works out, over a grid of the floor, every place a
## wizard could stand by now without having been touched, whatever way they walked. Exact but for its grid:
## a way found is a way there is, for a wizard a little slower and wider than the game's.
##
##     var way := WayThrough.new(spells, projectiles)
##     way.play([compiled_pattern, compiled_aimed], [1.4, 1.1], 8.0)
##     way.lost()        # the starts (degrees round the caster, pixels off) from which there is none

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const DT: float = 1.0 / 60.0
## The floor round the caster: a small fight room's. A cell, and the ticks a wizard takes to walk one
## (80 pixels a second along the grid; a wizard's is 90 any way).
const HALF := Vector2(240.0, 150.0)
const CELL: float = 4.0
const STEP: int = 3
## A wizard's hurtbox (content/wizard/base/wizard.tscn) and a pixel over.
const BODY: float = 9.0
## Where wizards stand as the first cast begins: all round, near and at the range an elite keeps.
const ANGLES: int = 8
const RANGES: PackedFloat32Array = [90.0, 130.0]
const MANA: float = 10000.0

var spells: SpellsScript = null
var projectiles: ProjectilesScript = null
var actor: int = 0
## How far off wizards stand as the first cast begins (at most eight).
var ranges: PackedFloat32Array = RANGES
## How far round its middle a wizard is kept clear.
var body: float = BODY
## By hand: where its staff casts from and which way (its x axis), for one planted off the body (none: the middle, along +x).
var places: Array[Transform2D] = []
## The room round the caster, walls and all: what is thrown past it falls short, as in the game.
var room: Rect2 = Rect2(-HALF, HALF * 2.0).grow(BODY)
## Where each staff casts from and the angle of its line, by its number, for a pattern whose staffs stand about the
## room (`StaffPlant.marks`). Empty: all from the caster along +x.
var stands: PackedVector2Array = PackedVector2Array()
var angles: PackedFloat32Array = PackedFloat32Array()
## For staffs that go on after each cast (`StaffPlant.rounds`), when set: given a staff's number and its cast (from 0),
## where it casts from (x, y) and the angle of its line (z).
var goes: Callable = Callable()
## By step: the fastest shot met past `FAR_OFF` of the caster (pixels a second), and the most shots at once.
var fastest: float = 0.0
var most: int = 0
## Whether anything touched the floor at all.
var struck: bool = false
## Whether each step's places are kept, for `path_from` (a picture's).
var keep: bool = false
## Called after each step with the time so far (a picture's), when set.
var each_step: Callable = Callable()

var _wide: int = int(HALF.x * 2.0 / CELL) + 1
var _high: int = int(HALF.y * 2.0 / CELL) + 1
## By cell: a bit for each start that can stand there now.
var _here: PackedInt64Array = PackedInt64Array()
var _shut: PackedByteArray = PackedByteArray()
var _live: int = 0
var _flying: int = 0
var _last: Dictionary[int, Vector2] = {}
const FAR_OFF: float = 60.0
## By step: what `_here` was after it, and the shots in mid-flight round the caster (with `keep`).
var _kept: Array[PackedInt64Array] = []
var shots_at: PackedInt32Array = PackedInt32Array()


func _init(of_spells: SpellsScript, of_projectiles: ProjectilesScript) -> void:
	spells = of_spells
	projectiles = of_projectiles


## Plays `staffs` (compiled, one a hand) for `seconds`, in turn as an elite does: each is cast along +x as
## soon as its `waits` seconds since its own last cast are over and `gap` seconds since any cast.
func play(staffs: Array[CompiledStaff], waits: PackedFloat32Array, seconds: float, gap: float = 0.8) -> void:
	_here.resize(_wide * _high)
	_here.fill(0)
	_shut.resize(_wide * _high)
	for start in ANGLES * ranges.size():
		var at: Vector2 = start_at(start)
		_here[_cell(at)] |= 1 << start
	for hand in staffs.size():
		spells.install_staff(actor, hand, staffs[hand])
	projectiles.set_bounds(room)
	projectiles.set_anchor(actor, Vector2.ZERO)
	var since := PackedFloat32Array()
	since.resize(staffs.size())
	since.fill(INF)
	var casts := PackedInt32Array()
	casts.resize(staffs.size())
	var quiet: float = INF
	for tick in int(seconds / DT):
		for hand in staffs.size():
			if since[hand] >= waits[hand] and quiet >= gap:
				var place: Transform2D = places[hand] if hand < places.size() else Transform2D.IDENTITY
				var from: Vector2 = stands[hand] if hand < stands.size() else place.origin
				var way: Vector2 = Vector2.from_angle(angles[hand]) if hand < angles.size() else place.x
				if goes.is_valid():
					var there: Vector3 = goes.call(hand, casts[hand])
					from = Vector2(there.x, there.y)
					way = Vector2.from_angle(there.z)
				if spells.cast_staff(actor, hand, from, way, MANA) != SpellsScript.REFUSED:
					since[hand] = 0.0
					casts[hand] += 1
					quiet = 0.0
		projectiles.set_anchor(actor, Vector2.ZERO)
		projectiles.step(DT)
		spells.step(DT)
		for hand in staffs.size():
			since[hand] += DT
		quiet += DT
		_mark()
		if tick % STEP == STEP - 1:
			_wall_in()
			_walk()
			_shut.fill(0)
			if keep:
				_kept.append(_here)
				shots_at.append(_flying)
			if each_step.is_valid():
				each_step.call(float(tick) * DT)


## Where start `start` stands.
func start_at(start: int) -> Vector2:
	var at: Vector2 = Vector2.from_angle(TAU * float(start % ANGLES) / float(ANGLES)) * ranges[floori(float(start) / float(ANGLES))]
	return at.clamp(-HALF, HALF)


## The starts from which every way was cut off by now.
func lost() -> Array[Vector2]:
	var left: int = 0
	for bits: int in _here:
		left |= bits
	var out: Array[Vector2] = []
	for start in ANGLES * ranges.size():
		if left & (1 << start) == 0:
			out.append(start_at(start).round())
	return out


## A way start `start` got through, its place after each step (STEP ticks), the one that ends nearest where it
## began and stands still where it can; empty when it is lost, or with `keep` off.
func path_from(start: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if _kept.is_empty():
		return out
	var bit: int = 1 << start
	var at: int = -1
	var home: Vector2 = start_at(start)
	for cell in _here.size():
		if _here[cell] & bit != 0 and (at < 0 or _spot(cell).distance_squared_to(home) < _spot(at).distance_squared_to(home)):
			at = cell
	if at < 0:
		return out
	for step in range(_kept.size() - 1, -1, -1):
		out.append(_spot(at))
		if step == 0:
			break
		var from: int = -1
		for near: int in [at, at - 1, at + 1, at - _wide, at + _wide]:
			if near >= 0 and near < _here.size() and _kept[step - 1][near] & bit != 0 and (from < 0 or _spot(near).distance_squared_to(home) < _spot(from).distance_squared_to(home)):
				from = near
		at = from
	out.reverse()
	return out


## Shuts the cells anything touches this tick.
func _mark() -> void:
	_live = 0
	_flying = 0
	for slot in int(projectiles.get(&"_high")):
		if not projectiles.is_alive(slot):
			_last.erase(slot)
			continue
		_live += 1
		var at: Vector2 = projectiles.get_position_of(slot)
		_flying += int(at.length() > FAR_OFF and at.length() < HALF.y)
		if _last.has(slot) and at.length() > FAR_OFF and at.distance_to(_last[slot]) < 40.0:
			fastest = maxf(fastest, at.distance_to(_last[slot]) / DT)
		_last[slot] = at
		_shut_round(at, projectiles.get_radius_of(slot) + body)
	most = maxi(most, _live)
	# A ring strikes at its edge; the floor inside is taken as struck too.
	var rings: PulseView = spells.view.pulses()
	for ring in rings.rings:
		_shut_round(rings.centre[ring], rings.radius[ring] + body)
	_mark_blades()
	# A lob strikes as it lands.
	var lobs: LobView = spells.view.lobs()
	for lob in lobs.lobs:
		if (1.0 - lobs.share[lob]) * lobs.seconds[lob] <= DT * 1.5:
			_shut_round(lobs.to[lob], lobs.radius[lob] + body)


## Shuts what the blades out can reach, more than they strike at once: all round a swing and a whirl, all of a
## thrust's line, a hammer's face from its first tick, a thrown ring where it is.
func _mark_blades() -> void:
	var swings: CarrierSwing = CarrierSwing.of(spells)
	for row in swings.swing_slots():
		if swings.swing_on(row) and swings.swing_age(row) >= swings.swing_wind(row):
			_shut_round(swings.swing_origin(row), swings.swing_reach(row) + body)
	var rakes: SwingView = spells.view.rakes()
	for row in rakes.rows:
		if rakes.on[row] != 0 and rakes.age[row] >= rakes.wind[row]:
			_shut_round(rakes.origin[row], rakes.reach(row) + body)
	var flails: CarrierFlail = CarrierFlail.of(spells)
	for row in flails._fl_on.size():
		if flails.whirl_on(row):
			_shut_round(flails._fl_origin[row], flails.whirl_reach_of(row) + flails._fl_spell[row].radius + body)
	var slams: CarrierHammer = CarrierHammer.of(spells)
	for row in slams.slam_slots():
		if slams.slam_on(row):
			_shut_round(slams.slam_impact(row), CarrierHammer.face_reach(slams._sl_spell[row]) + body)
	var throws: CarrierChakram = CarrierChakram.of(spells)
	for row in throws._ck_on.size():
		if throws.throw_on(row):
			_shut_round(throws.head_of(row), throws._ck_spell[row].radius + body)
	var thrusts: CarrierJavelin = CarrierJavelin.of(spells)
	for row in thrusts._jv_on.size():
		if thrusts.thrust_on(row) and thrusts._jv_age[row] >= thrusts._jv_wind[row]:
			var half: float = maxf(thrusts._jv_spell[row].radius, CarrierJavelin.LINE_HALF_MIN)
			var from: Vector2 = thrusts._jv_origin[row]
			for along in range(0, int(thrusts.reach_of(thrusts._jv_spell[row])) + 1, int(CELL)):
				_shut_round(from + thrusts._jv_dir[row] * along, half + body)


func _shut_round(at: Vector2, far: float) -> void:
	var from_x: int = maxi(ceili((at.x - far + HALF.x) / CELL), 0)
	var to_x: int = mini(floori((at.x + far + HALF.x) / CELL), _wide - 1)
	for y in range(maxi(ceili((at.y - far + HALF.y) / CELL), 0), mini(floori((at.y + far + HALF.y) / CELL), _high - 1) + 1):
		for x in range(from_x, to_x + 1):
			if Vector2(x * CELL, y * CELL).distance_squared_to(at + HALF) <= far * far:
				_shut[y * _wide + x] = 1
				struck = true


## Shuts the cells a wizard cannot stand on, by the wall or past it.
func _wall_in() -> void:
	var floor_in: Rect2 = room.grow(-BODY)
	if floor_in.encloses(Rect2(-HALF, HALF * 2.0)):
		return
	for cell in _shut.size():
		if not floor_in.has_point(_spot(cell)):
			_shut[cell] = 1


## Every start's places a step on: where it stood or a cell beside, if nothing touches there.
func _walk() -> void:
	var next := PackedInt64Array()
	next.resize(_here.size())
	for y in _high:
		var row: int = y * _wide
		for x in _wide:
			var cell: int = row + x
			if _shut[cell] != 0:
				continue
			var bits: int = _here[cell]
			if x > 0:
				bits |= _here[cell - 1]
			if x < _wide - 1:
				bits |= _here[cell + 1]
			if y > 0:
				bits |= _here[cell - _wide]
			if y < _high - 1:
				bits |= _here[cell + _wide]
			next[cell] = bits
	_here = next


func _spot(cell: int) -> Vector2:
	return Vector2(cell % _wide, floori(float(cell) / float(_wide))) * CELL - HALF


func _cell(at: Vector2) -> int:
	return roundi((at.y + HALF.y) / CELL) * _wide + roundi((at.x + HALF.x) / CELL)
