class_name SpellStrikes
extends Object
## A hit with no shot of its own (core/spells/spells.gd): the hit path as a ray (`_ray_begin`,
## `_ray_end`), what strikes an area or a list of bodies (`_strike`, `_strike_round`, `_blast`), a
## beam's or a swing's ray (`_shoot_ray`) and its guard against shots, and what a carrier leaves on
## the floor and on the way (`_touch_floor`, `_spill`, the passed elements). Methods working on the
## runtime (`rt`), whose members hold all of it (core/README.md, "The spell runtime").

const Runtime := preload("res://core/spells/spells.gd")

## Not state (core/sim/README.md): the runtime, the other jobs this one calls and the runtime's
## arrays it works on, each the runtime's own (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"rt", &"_job_fires", &"_pass_casters", &"_pass_tags", &"_pass_elements", &"_pass_at", &"_rec_chain", &"_rec_prev", &"_rays", &"_strike_bodies", &"_strike_marks", &"_ray_guard_points"]
## The floors that lend nothing now (`_trail_ways`).
const NO_FLOORS: Array[FloorLends] = []

var rt: Runtime = null
var _job_fires: SpellFires = null
var _pass_casters: PackedInt32Array
var _pass_tags: PackedInt64Array
var _pass_elements: Array[StringName]
var _pass_at: PackedVector2Array
var _rec_chain: PackedInt32Array
var _rec_prev: PackedInt64Array
var _rays: Array[RayHit]
var _strike_bodies: Array[Node]
var _strike_marks: PackedVector2Array
var _ray_guard_points: PackedVector2Array


## Takes the runtime's arrays and jobs, by the names in DERIVED: again whenever the runtime's
## arrays may have been replaced (`SpellRuntime._link_jobs`).
func link(runtime: Runtime) -> void:
	rt = runtime
	for name: StringName in DERIVED:
		if name != &"rt":
			set(name, runtime.get(name))


## Sends a ray: until `_ray_end`, every hit with no shot slot is this one (`_on_hit`, `hit_profile`),
## with `tag`'s cards, going along `dir`, with `chain` jumps left after `prev`, hitting
## with `hit` when not its spell's own (null), as a zap of shot `zap_slot` (-1 for none). Returns the
## record, so a sweep can turn `dir` from body to body.
func _ray_begin(tag: int, dir: Vector2, chain: int, prev: int, hit: HitProfile, zap_slot: int) -> RayHit:
	rt._ray_depth += 1
	if rt._ray_depth == _rays.size():
		_rays.append(RayHit.new())
	rt._ray = _rays[rt._ray_depth]
	rt._ray.set_to(tag, dir, chain, prev, hit, zap_slot)
	return rt._ray


## Ends the ray `_ray_begin` sent: the one it was sent from (or none) is the ray again.
func _ray_end() -> void:
	rt._ray.hit = null
	rt._ray_depth -= 1
	rt._ray = _rays[rt._ray_depth]


## The one strike (rules R4 F2): the carrier `spell` with `tag` hits each of the first `found`
## bodies of the last `Projectiles.sweep` round `centre` that is not in `struck` yet (and adds it),
## where the sweep met it, as a ray (`_ray_begin`) that `_on_hit` reads: its infusions, heavy,
## chain (`chain` jumps left, `prev` the body before), siphon, possess and `on hit` go with
## it, and the hit's push throws the body outward from `centre` (a whole circle strikes from
## `centre`, `Projectiles.sweep`). `hit` is what it hits with when not its spell's own (an echo's),
## else null. A swing, a slam, a dash, a teleport and a blast all strike through here. The
## bodies are copied out first (onto `_strike_bodies`): what a hit sets off can sweep.
func _strike(spell: CompiledSpell, tag: int, actor: int, found: int, struck: Array, centre: Vector2, chain: int, prev: int, hit: HitProfile, way: Vector2 = Vector2.ZERO) -> void:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	var first: int = _strike_bodies.size()
	for i in found:
		var node: Node = projectiles.sweep_nodes[i]
		if not struck.has(node):
			struck.append(node)
			_strike_bodies.append(node)
			_strike_marks.append(projectiles.sweep_points[i])
			_strike_marks.append(projectiles.sweep_heads[i])
	_strike_listed(spell, tag, actor, first, centre, chain, prev, hit, way)


## `hit`, what a carrier of `spell` hits with when not its spell's own (null): its spell's own too for
## one that a flower bed lent an element, since its tag is the spell's as compiled (`hit_profile`).
static func _own_hit(spell: CompiledSpell, hit: HitProfile) -> HitProfile:
	return spell.hit if hit == null and spell.unlent != null else hit


## `_strike` of bodies a carrier picked itself (a Pulse's ring: those its segments reach): the
## first `count` of `nodes`, each struck at its `points` entry going along its `heads` entry, those
## not in `struck` yet (and adds them).
func _strike_bodies_at(spell: CompiledSpell, tag: int, actor: int, nodes: Array[Node], points: PackedVector2Array, heads: PackedVector2Array, count: int, struck: Array, centre: Vector2, chain: int, prev: int, hit: HitProfile) -> void:
	var first: int = _strike_bodies.size()
	for i in count:
		var node: Node = nodes[i]
		if not struck.has(node):
			struck.append(node)
			_strike_bodies.append(node)
			_strike_marks.append(points[i])
			_strike_marks.append(heads[i])
	_strike_listed(spell, tag, actor, first, centre, chain, prev, hit)


## Strikes the bodies `_strike_bodies[first..]` (and their marks), then drops them: the ray every
## strike hits through, going `way` (ZERO: outward from `centre` to each, else along its mark's head).
func _strike_listed(spell: CompiledSpell, tag: int, actor: int, first: int, centre: Vector2, chain: int, prev: int, hit: HitProfile, way: Vector2 = Vector2.ZERO) -> void:
	var last: int = _strike_bodies.size()
	if last == first:
		return
	var ray: RayHit = _ray_begin(tag, Vector2.RIGHT, chain, prev, _own_hit(spell, hit), -1)
	for n in range(first, last):
		var point: Vector2 = _strike_marks[n * 2]
		var head: Vector2 = _strike_marks[n * 2 + 1]
		if not way.is_zero_approx():
			ray.dir = way
		else:
			ray.dir = centre.direction_to(point) if not centre.is_equal_approx(point) else head
		rt.projectiles.strike(actor, _strike_bodies[n], point, head, tag, spell.carrier_card_id)
	_ray_end()
	_strike_bodies.resize(first)
	_strike_marks.resize(first * 2)
	_job_fires._cast_jumps()


## Where the front a body of another team holds up (`ShotFronts`) stops what `actor` shot, `width` px either
## side, on its way from `from` to `to`; INF for none. For a carrier's own flying thing that is no shot of the
## manager's (a saw disc, a wisp, a chakram's ring, a jet): its body is told, as of a ray, and what it would have done:
## a hit of the spell `tag`, with `hit` when not its spell's own.
func _front_stop(actor: int, from: Vector2, to: Vector2, width: float, tag: int, hit: HitProfile = null) -> Vector2:
	var fronts: ShotFronts = rt.projectiles.fronts if rt.projectiles != null else null
	if fronts == null or fronts.live == 0:
		return Vector2.INF
	var along: float = fronts.cut(from, to, width, rt._team(actor), true)
	if along < 0.0:
		return Vector2.INF
	var at: Vector2 = from.lerp(to, along)
	var row: int = fronts.found
	fronts.strike(row, at, _stopped_damage(tag, hit))
	return at


## What a hit of the spell `tag` that a front stopped would have done (0: `tag` is 0).
func _stopped_damage(tag: int, hit: HitProfile) -> float:
	if tag == 0:
		return 0.0
	_ray_begin(tag, Vector2.RIGHT, 0, 0, hit, -1)
	var damage: float = rt.projectiles.damage_of(tag)
	_ray_end()
	return damage


## Whether `body` holds a front up at what `actor` strikes with from `from` (`ShotFronts.covers`, `beyond` as
## there); it is told then, as of a ray (`_front_stop`; `tag` 0: with no damage, it was told of that already).
func _behind_front(actor: int, from: Vector2, body: Node, beyond: bool, tag: int, hit: HitProfile = null) -> bool:
	var fronts: ShotFronts = rt.projectiles.fronts
	for row in fronts.live:
		if rt.projectiles.actor_table().node_of(fronts.actor_at(row)) == body:
			if not fronts.covers(row, rt._team(actor), from, beyond):
				return false
			fronts.strike(row, fronts.edge(row, from), _stopped_damage(tag, hit))
			return true
	return false


## Adds to `struck` those of the first `found` bodies of the last sweep behind a front toward `from`
## (`_behind_front`), so the strike from there passes over them.
func _spare_fronts(actor: int, from: Vector2, found: int, struck: Array, beyond: bool, tag: int, hit: HitProfile = null) -> void:
	if rt.projectiles.fronts.live == 0:
		return
	for i in found:
		var body: Node = rt.projectiles.sweep_nodes[i]
		if not struck.has(body) and _behind_front(actor, from, body, beyond, tag, hit):
			struck.append(body)


## The carrier `spell` with `tag` strikes every body within `reach` of `at` at once (`_strike`),
## with `hit` (null: its own): a teleport where it lands, a blast. It strikes
## every body there, its caster's own too, but `spare` (a melee carrier's body, `CarrierKit.spared`:
## a teleport's, which lands with it), and a wall hides none (owner, 2026-11-06). `fronts`: a front a body holds
## up toward `at` does (an explosion).
func _strike_round(spell: CompiledSpell, tag: int, actor: int, at: Vector2, way: Vector2, reach: float, hit: HitProfile, spare: Node = null, fronts: bool = false) -> void:
	var found: int = rt.projectiles.sweep(actor, at, way, 1, -PI, PI, reach, Runtime.LOW_HITS, spare, false)
	if found > 0:
		var struck: Array = []
		if fronts:
			_spare_fronts(actor, at, found, struck, true, tag, hit)
		# Nothing of a strike all round flies on: its hits never chain (a lob that chains flies on
		# itself, `CarrierLob._chain_on`).
		_strike(spell, tag, actor, found, struck, at, 0, 0, hit)


## A `blast` at the end point `at` of the carrier with `tag`: its explosion (`cue_shown`, the cue
## its blast card names) and a strike of everything within its strength (`_strike_round`,
## `everyone`): each body it catches is a hit of the carrier (rules R4 F2), with what the carrier
## hits with now as `burst` (`CompiledSpell.blast_hit`). Its hits blast no more, and chain no more:
## nothing of a blast flies on (the owner, 2026-12-18: a chain flies on the thing that hit). Nothing
## without a blast.
func _blast(spell: CompiledSpell, tag: int, actor: int, at: Vector2, shot: int = -1) -> void:
	var radius: float = spell.behaviour(ModifierBase.Behaviour.BLAST)
	if radius <= 0.0 or rt.events == null or not at.is_finite():
		return
	rt.cue_tag = tag
	rt.events.cue_shown.emit(actor, spell.cue_of(ModifierBase.Behaviour.BLAST), at, Vector2.ZERO, radius, spell.tint, spell.look)
	rt.cue_tag = 0
	_touch_floor(spell, actor, at, radius, tag, shot)
	var was: bool = rt._blasting
	rt._blasting = true
	_strike_round(spell, tag, actor, at, Vector2.RIGHT, radius, _blast_hit(spell, _own_hit(spell, null) if spell.unlent != null and shot < 0 else rt.hit_profile(tag, shot)), null, true)
	rt._blasting = was


## Each element of `spell` touched the floor within `radius` of `at` (`floor_touched`, ground cover
## GC5, rule 5: one event an element, in its infusions' order), for whatever lies on the floor (the
## cover area); a spell with Spill touches its strength wider (docs/milestones/oil-spill.md). Nothing
## for a spell of no element, but that it struck there (`floor_struck`, open-world OW6: once, of any
## element or none: a puzzle room's mirror turns). A spell that shoves (`shoves`) is sent once more as a shove there, of any
## element or none (`floor_shoved`, open-world OW5b: a heavy block slides).
## With `slot` (a shot's; it may have just ended) its elements are those the shot hits with: its spell's,
## and what was given it on the way. Only with flower beds in the world: elsewhere an infusion on the way
## does not reach the floor.
func _touch_floor(spell: CompiledSpell, actor: int, at: Vector2, radius: float, tag: int, slot: int = -1) -> void:
	if rt.events == null or spell == null or not at.is_finite():
		return
	var wide: float = maxf(radius, 0.0) + spell.behaviour(ModifierBase.Behaviour.SPILL)
	rt.events.floor_struck.emit(actor, at, wide, tag)
	var own: HitProfile = rt._rec_own_hit[slot] if rt._beds.live and slot >= 0 and rt._same(slot) and rt.projectiles.get_tag_of(slot) == tag else null
	var elements: Array[StringName] = own.element_ids if own != null else spell.element_ids
	if not elements.is_empty():
		# The views hear of a tick's touches together (`_tell_floors`).
		var outer: bool = ViewLater.apart
		ViewLater.apart = true
		for element: StringName in elements:
			rt.events.floor_touched.emit(actor, element, at, wide, tag)
			rt._floor_elements.append(element)
			rt._floor_at.append(at)
			rt._floor_radii.append(wide)
			if rt._floor_at.size() == 1:
				ViewLater.call_later(rt._tell_floors, [])
		ViewLater.apart = outer
	if shoves(spell):
		rt.events.floor_shoved.emit(actor, at, maxf(radius, 0.0), spell.behaviour(ModifierBase.Behaviour.PULL) > 0.0, tag)


## The behaviours `GateRule.PUSH_BEHAVIOURS` names (`test_floor_touched.gd` holds the two together):
## asked where every shot ends.
const PUSHES: Array[int] = [ModifierBase.Behaviour.BLAST, ModifierBase.Behaviour.RECOIL, ModifierBase.Behaviour.PULL, ModifierBase.Behaviour.HEAVY]


## True when `spell` shoves what it strikes hard enough to slide a heavy block (open-world OW5b): it
## has a modifier of `GateRule.PUSH_BEHAVIOURS`, or its hit's knockback is `GateRule.PUSH_LEAST` or
## more (a slam's, a leap's) — what `GateRule.card_meets` counts as meeting the block's need.
static func shoves(spell: CompiledSpell) -> bool:
	if spell == null:
		return false
	if spell.hit != null and spell.hit.knockback >= GateRule.PUSH_LEAST:
		return true
	if spell.behaviours.is_empty():
		return false
	for behaviour: int in PUSHES:
		if spell.behaviour(behaviour) > 0.0:
			return true
	return false


## A carrier of `spell` that only passes over the floor (a dash, a swing, a beam) or strikes where it
## lands (a slam, a leap) landed at `at`: with Spill its elements touch the floor Spill's strength round
## it (`_touch_floor`, which shoves too); without, nothing touches (its passing touches are its own,
## `_pass_floor`), but it struck there (`floor_struck`, open-world OW6) and a spell that shoves
## (`shoves`: a slam's, a leap's knock) is sent as a shove within its radius (`floor_shoved`, OW5b).
func _spill(spell: CompiledSpell, actor: int, at: Vector2, tag: int) -> void:
	if spell == null:
		return
	if spell.behaviour(ModifierBase.Behaviour.SPILL) > 0.0:
		_touch_floor(spell, actor, at, 0.0, tag)
		return
	if rt.events == null or not at.is_finite():
		return
	# As wide as its carrier strikes round a point (`Carrier.hit_radius`: a slam's head's end).
	var wide: float = maxf(rt._carrier_of(spell).hit_radius(spell), 0.0)
	rt.events.floor_struck.emit(actor, at, wide, tag)
	if shoves(spell):
		rt.events.floor_shoved.emit(actor, at, wide, spell.behaviour(ModifierBase.Behaviour.PULL) > 0.0, tag)


## The shots the projectile manager's last step handed back as entering a new floor cell
## (`Projectiles.trail_slot`, in slot order): each element of what each hits with (an infusion's too) passes over the floor along its step's way, every 16 px (a fast shot crosses more than a
## cell a step: no gap is left along its line). In a world with flower beds every flying shot is handed
## back, of an element or none, and first takes what the beds on that way lend (`SpellBeds`).
func _trail_shots() -> void:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	if projectiles == null:
		return
	var beds: SpellBeds = rt._beds
	var open: bool = beds.live and beds.any_open()
	if open:
		beds.begin_crossing()
	var count: int = projectiles.trail_count()
	var n: int = 0
	while n < count:
		var next: int = _trail_ways(n, count, beds.floors() if open else NO_FLOORS)
		if next >= count:
			break
		_trail_shot(projectiles.trail_slot(maxi(next, n)), open)
		n = maxi(next, n) + 1


## The most rows one call of the kernel is given room for: a shot it leaves costs no more than this to
## ask again past, however many shots wait behind it.
const WAYS_ROOM: int = 512


## The ways of the trail pass's shots from the `from`th on, by the native kernel
## (`ProjectileManager.trail_ways`): returns the number of the first `_trail_shot` must see to, which
## the kernel leaves (one a bed of `floors` gives an element, or the first past WAYS_ROOM rows),
## `count` for none, or -1 without the kernel.
func _trail_ways(from: int, count: int, floors: Array[FloorLends]) -> int:
	if not rt.projectiles.knows_trail_ways():
		return -1
	var used: int = _pass_at.size()
	_size_passes(used + clampi((count - from) * 4, SpellLimits.PASS_MOST, WAYS_ROOM))
	var got: int = rt.projectiles.trail_ways(from, rt._profiles, rt._rec_own_hit, rt._rec_seq, rt._ray.tag, floors, used, _pass_casters, _pass_tags, _pass_elements, _pass_at)
	if got < 0:
		_size_passes(used)
		return -1
	_size_passes(got & ((1 << Runtime.ProjectilesScript.WAYS_ROW_BITS) - 1))
	return got >> Runtime.ProjectilesScript.WAYS_ROW_BITS


func _size_passes(size: int) -> void:
	_pass_casters.resize(size)
	_pass_tags.resize(size)
	_pass_elements.resize(size)
	_pass_at.resize(size)


## The shot in `slot`, handed back by the trail pass, takes what the beds on its step's way lend
## (`open`: some flower is) and leaves its elements along it. The native `trail_ways`
## (native/src/shot_asks.cpp) is this for a shot no bed gives an element, to the
## bit (tests/core/test_native_trail_ways.gd).
func _trail_shot(slot: int, open: bool) -> void:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	if not projectiles.is_alive(slot):
		return
	var tag: int = projectiles.get_tag_of(slot)
	var from: Vector2 = projectiles.get_prev_of(slot)
	var to: Vector2 = projectiles.get_position_of(slot)
	if open:
		rt._beds.cross_shot(slot, tag, from, to)
	if rt._rec_own_hit[slot] == null:
		# Most of what a world with beds hands back: a shot of no element, with nothing to leave.
		var spell: CompiledSpell = rt._profiles.get(tag)
		if spell == null or spell.element_ids.is_empty():
			return
	var hit: HitProfile = rt.hit_profile(tag, slot)
	if hit != null and not hit.element_ids.is_empty():
		_add_way(projectiles.get_actor_of(slot), tag, hit.element_ids, from, to)


## Each element of `spell` passes over the floor along `from` to `to` (a dash's way, a swing's tip,
## a beam's end: `CarrierKit.pass_floor`), once every floor cell's side and at `to` (not at `from`,
## the last step's `to`; a way of no length passes at `to`).
func _pass_floor(spell: CompiledSpell, tag: int, actor: int, from: Vector2, to: Vector2) -> void:
	if spell != null:
		_add_way(actor, tag, spell.element_ids, from, to)


## Each of `elements` passes over the floor along `from` to `to`: once every PASS_SPACING px (at
## most PASS_MOST) and at `to`, never at `from` (the last step's `to`).
func _add_way(actor: int, tag: int, elements: Array[StringName], from: Vector2, to: Vector2) -> void:
	if elements.is_empty() or not to.is_finite():
		return
	if from.is_finite():
		var way: Vector2 = to - from
		var steps: int = mini(ceili(way.length() / SpellLimits.PASS_SPACING), SpellLimits.PASS_MOST)
		for n in range(1, steps):
			var at: Vector2 = from + way * (float(n) / float(steps))
			for element: StringName in elements:
				_add_pass(actor, tag, element, at)
	for element: StringName in elements:
		_add_pass(actor, tag, element, to)


func _add_pass(actor: int, tag: int, element: StringName, at: Vector2) -> void:
	_pass_casters.append(actor)
	_pass_tags.append(tag)
	_pass_elements.append(element)
	_pass_at.append(at)


## The tick's passing touches, sent once (`floor_passed`) and emptied.
func _send_passed() -> void:
	if _pass_elements.is_empty():
		return
	if rt.events != null:
		rt.events.floor_passed.emit(_pass_casters, _pass_tags, _pass_elements, _pass_at)
	_pass_casters.resize(0)
	_pass_tags.resize(0)
	_pass_elements.clear()
	_pass_at.resize(0)


## A shot (or a ray) of `spell` ended at `at`: its elements touch the floor there, within its radius
## (rule 5); a shot with a blast touches as its blast does (`_blast`), so not twice.
## `slot` is the shot (`_touch_floor`).
func _touch_end(spell: CompiledSpell, actor: int, at: Vector2, tag: int, slot: int = -1) -> void:
	if spell == null or spell.behaviour(ModifierBase.Behaviour.BLAST) > 0.0:
		return
	_touch_floor(spell, actor, at, spell.radius, tag, slot)


## One beam (a chain jump of any ray): counted while it is cast, with its context set
## for the hit handler. It pierces as its carrier does and passes walls with ghost.
func _shoot_ray(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, length: float = -1.0, hit: HitProfile = null) -> void:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	rt.shot_started(tag)
	# (A jump is a ray of its own, not the head that pressed the body it leaps from.)
	if hit != null:
		hit = hit.uncrushing()
	elif spell.hit != null and spell.hit.crush > 0.0:
		hit = spell.hit.uncrushing()
	var ray: RayHit = _ray_begin(tag, heading, chain, prev, hit, -1)
	var reach: float = spell.ray_length if length < 0.0 else length
	var got: float = projectiles.ray(actor, origin, heading, reach, spell.pierce, Runtime.HITS, tag, spell.radius * 0.5, source, _bounces(spell), Runtime._ghost(spell))
	var end: Vector2 = origin + heading * got
	var end_heading: Vector2 = heading
	if got > 0.0 and (spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0 or spell.behaviour(ModifierBase.Behaviour.SHIELD) > 0.0):
		_ray_guard_points[0] = origin
		_ray_guard_points[1] = end
		var count: int = 2
		if projectiles.ray_path_count > 2:
			count = mini(projectiles.ray_path_count, _ray_guard_points.size())
			for n in count:
				_ray_guard_points[n] = projectiles.ray_path[n]
		# A chain jump of any ray (a swing's or a slam's too) blocks as a ray, never as its carrier: a
		# swing's jump is no parry.
		_guard_path(spell, tag, actor, _ray_guard_points, 0, count, got, spell.radius * 0.5, roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD)), Runtime.RAY_CARD)
	if got > 0.0 and projectiles.ray_path_count > 2:
		# It turned at walls: a cue for every straight leg, and it ends where the last one does.
		end = projectiles.ray_end
		end_heading = projectiles.ray_end_heading
		if rt.events != null:
			for n in projectiles.ray_path_count - 1:
				var from: Vector2 = projectiles.ray_path[n]
				var to: Vector2 = projectiles.ray_path[n + 1]
				if not from.is_equal_approx(to):
					rt.events.carrier_shown.emit(actor, Runtime.RAY_CARD, from, from.direction_to(to), from.distance_to(to), spell.tint, spell.look)
	elif got > 0.0 and rt.events != null:
		rt.events.carrier_shown.emit(actor, Runtime.RAY_CARD, origin, heading, got, spell.tint, spell.look)
	# A `ray()` that did nothing (too deep, or a bad aim) has no end to fire the payload from.
	if got > 0.0:
		_touch_end(spell, actor, end, tag)
		_blast(spell, tag, actor, end)
	if got > 0.0:
		_job_fires._fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, end, end_heading, null)
	_ray_end()
	rt.shot_ended(tag)
	_job_fires._cast_jumps()


## The shots of other teams touching the path `points[first]` to `points[first + count - 1]`
## (cut `reach` pixels along) of a beam with `tag`, `width` pixels either side as its
## hits: each is deflected off the line (`deflect`), else stopped while `charges` last (melee
## I3); a block is sent as the carrier `carrier`'s (`_guard`). Returns the charges left.
func _guard_path(spell: CompiledSpell, tag: int, actor: int, points: PackedVector2Array, first: int, count: int, reach: float, width: float, charges: int, carrier: StringName) -> int:
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if (not deflects and charges <= 0) or count < 2 or reach <= 0.0:
		return charges
	var walked: float = 0.0
	for n in range(first, first + count - 1):
		var a: Vector2 = points[n]
		var b: Vector2 = points[n + 1]
		var piece: float = a.distance_to(b)
		if walked + piece > reach:
			b = a.move_toward(b, reach - walked)
		var found: int = rt.projectiles.shots_on_segment(actor, a, b, width)
		charges = _guard(found, actor, tag, deflects, charges, a, b, carrier)
		walked += piece
		if walked >= reach or (not deflects and charges <= 0):
			break
	return charges


## Deflects (with `deflects`) or stops (while `charges` last) the `found` shots of
## `Projectiles.guard_slots` that touched a carrier of `actor` with `tag`: outward from `a` when
## `b` is INF (a swing's hand), else off the segment from `a` to `b` (a beam's line);
## a block is sent as `carrier`'s, the carrier's id (`block_shot`: Feel tells a swing's parry by it).
## Returns the charges left. The list is copied first: what a deflect sets off can run another guard.
func _guard(found: int, actor: int, tag: int, deflects: bool, charges: int, a: Vector2, b: Vector2, carrier: StringName) -> int:
	if found == 0:
		return charges
	return _guard_shots(rt.projectiles.guard_slots.slice(0, found), actor, tag, deflects, charges, a, b, carrier)


## `_guard` of the shots a carrier picked itself (`slots`, a list it keeps: a Pulse's ring, those its
## segments reach).
func _guard_shots(slots: PackedInt32Array, actor: int, tag: int, deflects: bool, charges: int, a: Vector2, b: Vector2, carrier: StringName) -> int:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	for slot in slots:
		if not projectiles.is_alive(slot):
			continue
		var at: Vector2 = projectiles.get_position_of(slot)
		if deflects:
			var from: Vector2 = a if not b.is_finite() else Geometry2D.get_closest_point_to_segment(at, a, b)
			var normal: Vector2 = at - from
			if normal.is_zero_approx():
				normal = -projectiles.get_velocity_of(slot)
			projectiles.deflect_shot(slot, actor, normal, tag)
		elif charges > 0:
			charges -= 1
			projectiles.block_shot(slot, actor, tag, carrier)
	return charges


## How many times `spell`'s beam turns at a wall: its bounce cards' count.
func _bounces(spell: CompiledSpell) -> int:
	return roundi(spell.behaviour(ModifierBase.Behaviour.BOUNCE))


## What a blast of `spell` strikes with when its carrier hits with `hit`: the compiled `burst` copy
## of its own hit or its echo's, else (a portal's infusion, a jump's parent hit) a new one.
func _blast_hit(spell: CompiledSpell, hit: HitProfile) -> HitProfile:
	if hit == spell.hit and spell.blast_hit != null:
		return spell.blast_hit
	if hit == spell.echo_hit and spell.echo_blast_hit != null:
		return spell.echo_blast_hit
	var base: HitProfile = hit if hit != null else spell.hit
	return StaffCompiler.blast_hit(base, rt._carrier_of(spell).blast_knockback(spell, base))
