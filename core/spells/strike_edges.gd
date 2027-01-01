class_name StrikeEdges
extends RefCounted
## The edges strikes send flying ahead (the sigil Flying Edge's, `FlyingEdge`; docs/CARRIERS.md, "A strike's flying edge").
## An edge is a plain flying shot, fired by its own card's carrier (the atom, or a Pulse's ring), so every shot card runs on
## it through the shot path. The runtime owns one of these; what is here is when and where an edge leaves, and whom it spares:
##
## - **When:** as the strike's blow is over, which every strike tells (`CarrierKit.land`). A launch of strikes waits
##   here as one row from `wait` (before it is launched) to the end of its last strike, and sends its edges out once. One
##   that never lands (its caster down, its build gone) sends none.
## - **Where:** of an arc (and of a strike that goes with the aim, `Carrier.tracks_aim`) from the hand as it is then, its
##   front at the strike's reach; of any other from where its blow fell. A whole turn sends a ring out from its reach
##   (`CarrierPulse.launch_ring`).
## - **Whom it spares:** everybody its own strike hit (`struck`), until a wall or a Return turns it back.
##
## Strikes are told apart by their tag alone, all the weapons tell: of two launches of one spell at once (a payload set off
## twice, a Mirror's two) the older one's blow is taken to fall first, and both spare whom either hit.
##
## Its rows: a launch that waits (WAITING), one that has sent its edges and whose strikes are not all over (SENT), and each
## edge in the air with somebody to spare (FLYING). No weapon knows of them: the runtime hands over the launch, the struck
## bodies, the landing and the end.

## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_ed_source", &"_ed_struck"]

const ROWS_START: int = 4
const OFF: int = 0
const WAITING: int = 1
const SENT: int = 2
const FLYING: int = 3
## How far short of a wall it starts when its strike reached into one (pixels).
const WALL_GAP: float = 1.0

## The runtime these edges belong to (`CarrierKit`): its projectile manager and its carriers.
var kit: CarrierKit = null
## What each row is, and its birth (a launch's strikes are over in the order they were cast).
var _ed_on: PackedByteArray = PackedByteArray()
var _ed_born: PackedInt64Array = PackedInt64Array()
var _ed_next_born: int = 0
## A launch: its strike's spell and tag, whose it is, who casts it, where from and along, how far that is turned off the
## aim it goes with (INF: it does not), what it spares at its start, whether it is an echo's and a mirror's; its strikes not over yet
## and not landed yet, both -1 while it is being launched (how many there are is not known).
var _ed_spell: Array[CompiledSpell] = []
var _ed_source: Array[Node] = []
var _ed_tag: PackedInt64Array = PackedInt64Array()
var _ed_actor: PackedInt32Array = PackedInt32Array()
var _ed_caster: PackedInt32Array = PackedInt32Array()
var _ed_caster_seq: PackedInt64Array = PackedInt64Array()
var _ed_origin: PackedVector2Array = PackedVector2Array()
var _ed_dir: PackedVector2Array = PackedVector2Array()
var _ed_turn: PackedFloat32Array = PackedFloat32Array()
var _ed_echo: PackedByteArray = PackedByteArray()
var _ed_mirrored: PackedByteArray = PackedByteArray()
var _ed_made: PackedInt32Array = PackedInt32Array()
var _ed_over: PackedInt32Array = PackedInt32Array()
var _ed_landed: PackedInt32Array = PackedInt32Array()
## The bodies the launch's strikes hit, and a flying edge's own list of them.
var _ed_struck: Array[Array] = []
## An edge in the air: the launch it is of (its birth), its shot and that one's birth, and the bounces it had left.
var _ed_of: PackedInt64Array = PackedInt64Array()
var _ed_slot: PackedInt32Array = PackedInt32Array()
var _ed_seq: PackedInt64Array = PackedInt64Array()
var _ed_bounces: PackedInt32Array = PackedInt32Array()


func _init(runtime_kit: CarrierKit) -> void:
	kit = runtime_kit
	_grow(ROWS_START)
	clear()


## A launch of the strike `spell` (with `tag`, by `actor` from `origin` along `heading`) is about to be made: its row,
## which `launched` tells how many strikes it made.
func wait(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, source: Node, echoed: bool) -> int:
	var at: int = _take()
	_ed_on[at] = WAITING
	_ed_spell[at] = spell
	_ed_source[at] = source
	_ed_tag[at] = tag
	_ed_actor[at] = actor
	_ed_caster[at] = kit.caster()
	_ed_caster_seq[at] = kit.caster_seq()
	_ed_origin[at] = origin
	_ed_dir[at] = heading.normalized() if heading.is_finite() and not heading.is_zero_approx() else Vector2.RIGHT
	_ed_turn[at] = INF
	var body: int = kit.caster_body(actor)
	if body >= 0 and body < SpellRuntime.ACTORS and kit.carrier_of(spell).tracks_aim():
		var aim: Vector2 = kit.aim_dir(body)
		if not echoed and aim.is_finite() and not aim.is_zero_approx():
			_ed_turn[at] = DMath.angle_to(aim, _ed_dir[at])
	_ed_echo[at] = 1 if echoed else 0
	_ed_mirrored[at] = 1 if kit.is_mirrored() else 0
	_ed_made[at] = -1
	return at


## The launch waiting in row `at` made `strikes` strikes (0: none, so nothing waits).
func launched(at: int, strikes: int) -> void:
	if (_ed_on[at] == WAITING or _ed_on[at] == SENT) and _ed_made[at] < 0:
		_ed_made[at] = strikes
		_rest(at)


## The strikes of `tag` hit `bodies[first..]`: those of its launches not over yet, and the edges they sent, spare them.
func struck(tag: int, bodies: Array[Node], first: int) -> void:
	for at in _ed_on.size():
		if (_ed_on[at] != WAITING and _ed_on[at] != SENT) or _ed_tag[at] != tag:
			continue
		for n in range(first, bodies.size()):
			if not _ed_struck[at].has(bodies[n]):
				_ed_struck[at].append(bodies[n])
				for other in _ed_on.size():
					if _ed_on[other] == FLYING and _ed_of[other] == _ed_born[at]:
						_ed_struck[other].append(bodies[n])
						kit.projectiles.spare(_ed_slot[other], bodies[n])


## The blow of one strike of `tag` is over, at `point`: its launch sends its edges with the first.
func landed(tag: int, point: Vector2) -> void:
	var at: int = _oldest(tag, _ed_landed)
	if at < 0:
		return
	_ed_landed[at] += 1
	if _ed_on[at] == WAITING:
		_ed_on[at] = SENT
		_send(at, point)


## One strike of `tag` ended, landed or not.
func ended(tag: int) -> void:
	var at: int = _oldest(tag, _ed_over)
	if at >= 0:
		_ed_over[at] += 1
		_rest(at)


## The edges of row `at`'s launch leave, its blow fallen at `point`.
func _send(at: int, point: Vector2) -> void:
	var strike: CompiledSpell = _ed_spell[at]
	var edge: CompiledSpell = strike.edge
	var on: Carrier = kit.carrier_of(strike)
	var actor: int = _ed_actor[at]
	var dir: Vector2 = _ed_dir[at]
	var reach: float = on.reach_of(strike)
	var base: Vector2 = _hand_of(at)
	# Its front leaves from where the strike's ends.
	var ahead: float = maxf(reach - edge.radius, 0.0)
	var body: int = SpellRuntime.body_of(_ed_caster[at], actor)
	if is_finite(_ed_turn[at]):
		var aim: Vector2 = kit.aim_dir(body)
		if aim.is_finite() and not aim.is_zero_approx():
			dir = DMath.rotated(aim.normalized(), _ed_turn[at])
	elif strike.arc <= 0.0 and point.is_finite():
		# Its launch's first strike fell there, on the first line of its fan: as far out on the others.
		ahead = minf(base.distance_to(point), reach)
		base = point - DMath.rotated(dir, kit.fan_angle(0, strike.shots, strike)) * ahead
	var tag: int = SpellTag.with_node(_ed_tag[at], edge.node)
	var source: Node = _ed_source[at] if is_instance_valid(_ed_source[at]) else null
	var spared: Array = _ed_struck[at].duplicate()
	var born: int = _ed_born[at]
	kit.cast_as(_ed_caster[at], _ed_caster_seq[at])
	var was: CompiledSpell = kit.echo_of(edge if _ed_echo[at] != 0 else null)
	var mirrored: bool = kit.mirror(_ed_mirrored[at] != 0)
	var rings: CarrierPulse = kit.carrier_of(edge) as CarrierPulse
	if rings != null:
		# One a strike, as a Nova's rings on one another.
		for n in maxi(strike.shots, 1):
			rings.launch_ring(edge, tag, actor, base, dir, source, edge.chain_jumps, 0, reach, spared)
	else:
		var count: int = kit.launch_count(edge, actor, base, dir)
		for n in count:
			var way: Vector2 = DMath.from_angle(DMath.angle(dir) + kit.fan_angle(n, count, edge))
			var from: Vector2 = kit.shot_origin(n, count, edge, base, dir)
			_throw(born, edge, tag, actor, _ahead(edge, from, way * ahead), dir, way, n, count, source, spared)
	kit.mirror(mirrored)
	kit.echo_of(was)
	kit.cast_done()


## One edge, from `origin` along `way`, that spares `spared`.
func _throw(born: int, edge: CompiledSpell, tag: int, actor: int, origin: Vector2, dir: Vector2, way: Vector2, n: int, count: int, source: Node, spared: Array) -> void:
	var slot: int = kit.carrier_of(edge).spawn_row(edge, tag, actor, origin, dir, way, n, count, edge.lifetime)
	if kit.land_shot(slot, edge, tag, source, edge.chain_jumps, 0) == 0 or not kit.projectiles.is_alive(slot):
		return
	var at: int = _take()
	_ed_on[at] = FLYING
	_ed_tag[at] = tag
	_ed_actor[at] = actor
	_ed_of[at] = born
	_ed_slot[at] = slot
	_ed_seq[at] = kit.projectiles.get_seq_of(slot)
	_ed_bounces[at] = kit.projectiles.get_bounce_of(slot)
	_ed_struck[at] = spared.duplicate()
	_spare(at)


## Where an edge starts that is `reach` from `from`: there, or just short of a wall between (one that passes walls goes on).
func _ahead(edge: CompiledSpell, from: Vector2, reach: Vector2) -> Vector2:
	if kit.ghost(edge):
		return from + reach
	var to: Vector2 = kit.projectiles.grid().clip_to_walls(from, from + reach)
	return to if to.is_equal_approx(from + reach) else to.move_toward(from, WALL_GAP)


## Where the launch of row `at` is held now: its body's hand, the shot that cast it, or where it was cast.
func _hand_of(at: int) -> Vector2:
	var body: int = SpellRuntime.body_of(_ed_caster[at], _ed_actor[at])
	if body >= 0 and body < SpellRuntime.ACTORS:
		var hand: Vector2 = kit.aim_pivot(body)
		if not hand.is_finite():
			hand = kit.aim_origin(body)
		if hand.is_finite():
			return hand
	elif body < 0:
		var shot: int = kit.live_caster_shot(_ed_caster[at], _ed_caster_seq[at])
		if shot >= 0:
			return kit.projectiles.get_position_of(shot)
	return _ed_origin[at]


## Every edge in the air goes on sparing those its strike hit, until it is over, turned back at a wall or for home, or
## another's (a deflect).
func step() -> void:
	for at in _ed_on.size():
		if _ed_on[at] != FLYING:
			continue
		var slot: int = _ed_slot[at]
		if kit.projectiles.is_alive(slot) and kit.projectiles.get_seq_of(slot) == _ed_seq[at] and kit.projectiles.get_bounce_of(slot) == _ed_bounces[at] and not kit.projectiles.is_returning(slot) and kit.projectiles.get_actor_of(slot) == _ed_actor[at]:
			_spare(at)
		else:
			_free(at)


## Whoever the edge in row `at` spares is as one it hit already and has not left (`ProjectileManager.spare`).
func _spare(at: int) -> void:
	for node: Variant in _ed_struck[at]:
		if is_instance_valid(node):
			kit.projectiles.spare(_ed_slot[at], node as Node)


## The oldest launch of `tag` with strikes `counts` has not counted yet, -1 for none.
func _oldest(tag: int, counts: PackedInt32Array) -> int:
	var found: int = -1
	for at in _ed_on.size():
		if (_ed_on[at] == WAITING or _ed_on[at] == SENT) and _ed_tag[at] == tag and (_ed_made[at] < 0 or counts[at] < _ed_made[at]):
			if found < 0 or _ed_born[at] < _ed_born[found]:
				found = at
	return found


## Row `at` is done once every strike of its launch is over.
func _rest(at: int) -> void:
	if _ed_made[at] >= 0 and _ed_over[at] >= _ed_made[at]:
		_free(at)


func _take() -> int:
	var at: int = _ed_on.find(OFF)
	if at < 0:
		at = _ed_on.size()
		_grow(at * 2)
	_ed_born[at] = _ed_next_born
	_ed_next_born += 1
	_ed_over[at] = 0
	_ed_landed[at] = 0
	return at


func _free(at: int) -> void:
	_ed_on[at] = OFF
	_ed_spell[at] = null
	_ed_source[at] = null
	_ed_struck[at] = []


func clear() -> void:
	for at in _ed_on.size():
		_free(at)


## The launches of `tag` that wait send nothing (a revoked build).
func end_of(tag: int) -> void:
	for at in _ed_on.size():
		if (_ed_on[at] == WAITING or _ed_on[at] == SENT) and _ed_tag[at] == tag:
			_free(at)


## The launches of `actor` that wait send nothing (its caster closed).
func end_actor(actor: int) -> void:
	for at in _ed_on.size():
		if (_ed_on[at] == WAITING or _ed_on[at] == SENT) and _ed_actor[at] == actor:
			_free(at)


## How many launches wait for their blow to fall.
func waiting() -> int:
	return _ed_on.count(WAITING)


func _grow(size: int) -> void:
	var old: int = _ed_on.size()
	_ed_on.resize(size)
	_ed_born.resize(size)
	_ed_spell.resize(size)
	_ed_source.resize(size)
	_ed_tag.resize(size)
	_ed_actor.resize(size)
	_ed_caster.resize(size)
	_ed_caster_seq.resize(size)
	_ed_origin.resize(size)
	_ed_dir.resize(size)
	_ed_turn.resize(size)
	_ed_echo.resize(size)
	_ed_mirrored.resize(size)
	_ed_made.resize(size)
	_ed_over.resize(size)
	_ed_landed.resize(size)
	_ed_of.resize(size)
	_ed_slot.resize(size)
	_ed_seq.resize(size)
	_ed_bounces.resize(size)
	for i in range(old, size):
		_ed_struck.append([])
