class_name RodFences
extends ActorComponent
## A body that makes lightning jump between the props of a room and stay there (the Lightning Rod:
## docs/milestones/boss-lightning-rod.md, "Fences").
##
## A fence is a prop's own cast: the prop turns to another of its kind and casts its first staff, a beam it holds
## (`hold`), no farther than that other one (`Spells.set_ray_most`: it ends at that one's side,
## and never strikes it), and it passes through this body (`ProjectileManager.set_pass_actor`). So its warning is that staff's wind-up, a lane as any beam's, and its look and its
## sound are the beam's.
##
## - **Between two props** of the kind `rod`, both in one of the states `stands`, `apart` px from each other at
##   most, with no wall between them and no other prop of the kind in
##   the way. One that falls ends its fences; a lighter hit does not.
## - **Never a cage:** `FenceWays` is asked first, of this fence with every other there is; one that would shut
##   anybody in is not made, and the next pair is tried.
## - **How many:** `at_once` by phase, a new round `every` seconds, each fence of a round SOON after the last.
## - It ends them all as a phase begins, while the body is dazed, and as it falls.
## - **While the body calls the storm** (`SkyCall`) it makes none, and one still warned of goes: that ring is all
##   there is to look at.
## - **While a staff it planted stands** (`Spells.stand_staff`: the feather it left in the roof) the same: the storm goes
##   down through that one, and its pattern is all there is to walk through beside the body's own attacks.
## - A prop somebody possesses is theirs: no fence stands on it.

const ActorsScript := preload("res://core/actors/actors.gd")
## Seconds between two fences of a round, and before the first of a phase.
const SOON: float = 0.6
const FIRST: float = 4.0
## How far before the other prop's hurt box the beam's middle ends (px): half its width and a little.
const SHORT: float = 6.0
## A third prop this near a fence's line (px) is in its way.
const BESIDE: float = 24.0
## The prop's staff that is the fence.
const STAFF: int = 0

## Not state: scratch.
const DERIVED: Array[StringName] = [&"_ids"]

@export var rod: StringName = &""
@export var stands: Array[StringName] = []
@export var apart: float = 240.0
## Seconds a fence stays, once warned of.
@export var stays: float = 1.6
## By phase (the first: before any): the most fences at once, and the seconds between two rounds. The last goes on.
@export var at_once: PackedInt32Array = PackedInt32Array([1])
@export var every: PackedFloat32Array = PackedFloat32Array([6.0])

## Each fence there is: the prop that casts it, the other, and the seconds it still stays (its warning not counted).
var from: PackedInt32Array = PackedInt32Array()
var to: PackedInt32Array = PackedInt32Array()
var left: PackedFloat64Array = PackedFloat64Array()
## Seconds until the next is looked for; how many this round has made; how many rolls there were.
var due: float = FIRST
var made: int = 0
var rolls: int = 0
## The pairs still to try, two ids each; the first is being asked of.
var pairs: PackedInt32Array = PackedInt32Array()
var way: FenceWays = FenceWays.new()
var _phase: int = -1
var _ids: PackedInt32Array = PackedInt32Array()


func detach() -> void:
	end_all()


func at_rest() -> bool:
	return false


## One tick, after the body's own staffs.
func step(delta: float) -> void:
	if actor.actors == null or actor.spells == null or actor.projectiles == null or rod == &"":
		return
	var phase: int = actor.phases.current if actor.phases != null else -1
	if phase != _phase:
		_phase = phase
		_rest(FIRST)
	if actor.is_down() or actor.is_dying() or (actor.combat != null and actor.combat.own_dazed(actor, actor.id)):
		_rest(FIRST)
		return
	_run(delta)
	if (actor.sky_call != null and actor.sky_call.calling) or _planted():
		_hush()
		return
	if not way.is_ready() and pairs.is_empty():
		if way.stage == FenceWays.Stage.UNREAD:
			way.read(_room(), actor.place())
		way.step(actor.projectiles.grid())
		return
	if not pairs.is_empty():
		_ask()
		return
	due -= delta
	if due <= 0.0:
		_look()


## Whether a staff the body planted stands apart from it now, but one that only rains (`StaffBase.rains`).
func _planted() -> bool:
	for hand in SpellLimits.STAFFS:
		if actor.spells.is_standing(actor.caster_number(), hand) and not actor.caster.staff_of(hand).rains:
			return true
	return false


## What is only warned of goes, and the pairs being tried.
func _hush() -> void:
	_forget_pairs()
	for n in range(from.size() - 1, -1, -1):
		var one: Actor = _standing(from[n])
		if one != null and one.caster.is_winding(STAFF):
			_end(n)


func _forget_pairs() -> void:
	pairs.clear()
	if way.stage > FenceWays.Stage.READY:
		way.stage = FenceWays.Stage.READY


## Every fence ends, and none is made for `wait` seconds.
func _rest(wait: float) -> void:
	end_all()
	made = 0
	due = wait


func end_all() -> void:
	_forget_pairs()
	while not from.is_empty():
		_end(from.size() - 1)


func _run(delta: float) -> void:
	for n in range(from.size() - 1, -1, -1):
		var one: Actor = _standing(from[n])
		if one == null or _standing(to[n]) == null:
			_end(n)
		elif not one.caster.is_winding(STAFF) and not one.caster.is_holding(STAFF):
			# Its cast was broken: there is no fence.
			_end(n)
		elif not one.caster.is_winding(STAFF):
			left[n] -= delta
			if left[n] <= 0.0:
				_end(n)


func _end(n: int) -> void:
	var id: int = from[n]
	var one: Actor = actor.actors.node_of(id) as Actor if actor.actors != null and is_instance_valid(actor.actors) else null
	# Also one somebody just took over: the fence is held until it is ended, and nothing of theirs is out yet.
	if one != null and one.spells != null:
		one.spells.clear_air(id)
	# Its id's, whoever has it: one handed out again passes nobody.
	if actor.spells != null and is_instance_valid(actor.spells):
		actor.spells.set_ray_most(id, INF)
	if actor.projectiles != null and is_instance_valid(actor.projectiles):
		actor.projectiles.set_pass_actor(id, ActorsScript.NONE)
	from.remove_at(n)
	to.remove_at(n)
	left.remove_at(n)


static func _of_phase(phase: int, many: int) -> int:
	return clampi(phase + 1, 0, many - 1)


## The pairs that could be joined now, from one of them on, by chance.
func _look() -> void:
	var most: int = at_once[_of_phase(_phase, at_once.size())] if not at_once.is_empty() else 0
	if from.size() >= most or made >= most:
		made = 0
		due = every[_of_phase(_phase, every.size())] if not every.is_empty() else FIRST
		return
	var rods: PackedInt32Array = PackedInt32Array()
	for n in actor.actors.all_ids(_ids):
		if _standing(_ids[n]) != null:
			rods.append(_ids[n])
	rods.sort()
	var found: PackedInt32Array = PackedInt32Array()
	for a in rods.size():
		for b in range(a + 1, rods.size()):
			if _joins(rods[a], rods[b], rods):
				# The one that casts is one that casts nothing yet.
				found.append_array([rods[b], rods[a]] if from.has(rods[a]) else [rods[a], rods[b]])
	due = SOON
	if found.is_empty():
		made = most
		return
	@warning_ignore("integer_division")
	var start: int = 2 * actor.sim.chance_int(&"fence", actor.id, rolls, found.size() / 2) if actor.sim != null else 0
	rolls += 1
	pairs = found.slice(start)
	pairs.append_array(found.slice(0, start))


func _joins(a: int, b: int, rods: PackedInt32Array) -> bool:
	var here: Vector2 = actor.actors.places[a]
	var there: Vector2 = actor.actors.places[b]
	if here.distance_to(there) > apart or (from.has(a) and from.has(b)) or not actor.projectiles.grid().line_clear(here, there):
		return false
	for n in from.size():
		if (from[n] == a and to[n] == b) or (from[n] == b and to[n] == a):
			return false
	for other in rods:
		var place: Vector2 = actor.actors.places[other]
		if other != a and other != b and Geometry2D.get_closest_point_to_segment(place, here, there).distance_to(place) < BESIDE:
			return false
	return true


func _ask() -> void:
	if _standing(pairs[0]) == null or _standing(pairs[1]) == null:
		pairs.clear()
		way.stage = FenceWays.Stage.READY
		return
	if way.is_ready():
		var ends: PackedVector2Array = PackedVector2Array([actor.actors.places[pairs[0]], actor.actors.places[pairs[1]]])
		for n in from.size():
			ends.append_array([actor.actors.places[from[n]], actor.actors.places[to[n]]])
		way.ask(ends)
		return
	match way.step(actor.projectiles.grid()):
		FenceWays.Answer.OPEN:
			_begin(pairs[0], pairs[1])
			pairs.clear()
		FenceWays.Answer.SHUT:
			pairs = pairs.slice(2)
			if pairs.is_empty():
				made = 1 << 16


func _begin(a: int, b: int) -> void:
	var one: Actor = _standing(a)
	if one.caster.is_winding(STAFF) or one.caster.is_holding(STAFF):
		# Another body's fence, or what is left of a possessor's.
		return
	var long: Vector2 = actor.actors.places[b] - actor.actors.places[a]
	one.aim = long.normalized()
	actor.spells.set_ray_most(a, maxf(long.length() - _side_of(_standing(b), one.aim), 1.0))
	actor.projectiles.set_pass_actor(a, actor.id)
	from.append(a)
	to.append(b)
	left.append(stays)
	if one.caster.cast(STAFF, true, true):
		made += 1
	else:
		_end(from.size() - 1)


## How far from its middle a beam that comes along `heading` ends, so that it does not strike `body` (px).
static func _side_of(body: Actor, heading: Vector2) -> float:
	var half: Vector2 = body.hurtbox.size * 0.5 if body.hurtbox != null else Vector2.ZERO
	half += Vector2(SHORT, SHORT)
	return minf(half.x / maxf(absf(heading.x), 0.001), half.y / maxf(absf(heading.y), 0.001))


## The prop `id` if a fence may stand on it, else null.
func _standing(id: int) -> Actor:
	var body := actor.actors.node_of(id) as Actor
	if body == null or body.is_dying() or body.prop == null or body.prop.id != rod or body.possessed_by != null or body.caster == null or body.state_triggers == null:
		return null
	return body if stands.has(body.state_triggers.state_id()) else null


func _room() -> Rect2:
	var grid: RoomGrid = actor.projectiles.grid()
	var place: int = grid.place_at(actor.place()) if grid.places() > 0 else RoomGrid.NO_PLACE
	return grid.place_rect(place) if place != RoomGrid.NO_PLACE else grid.bounds()
