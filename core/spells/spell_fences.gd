class_name SpellFences
extends RefCounted
## Fence (`ModifierBase.Behaviour.FENCE`, content/spells/modifiers/fence/; docs/milestones/
## new-cards.md): a line runs between the shots that have the card, an arc here, and whatever crosses it
## is struck with the shots' elements. `Spells` owns one, tells it of each such shot (`join`) and steps it after its carriers.
##
## - **A post** is any live shot with the card, whoever cast it. Not one still falling (Skyfall) or
##   dissolving, nor one past its caster's oldest SpellLimits.FENCE_POSTS (pacing: a post after them
##   takes its place as they end).
## - **An arc** joins a post to its nearest posts in its card's reach, as many as its cards say (two a
##   card); of two as near, the older. Two posts share one arc. It never passes a wall, unless one of
##   its posts does (Ghost). Who is joined is worked out anew every SpellLimits.FENCE_PAIR steps; an arc
##   that stays keeps its beat, and one whose post ends is gone in that step.
## - **The hit:** once it has grown (SpellLimits.FENCE_GROW) an arc strikes every body its line
##   touches, friend and foe, as soon as one does and then once a beat (SpellLimits.FENCE_BEAT). It is a hit of the
##   end whose turn it is, a zap's (`CompiledSpell.fence_hit`): its infusions, `on hit`, its caster, less
##   with no element on it (SpellLimits.FENCE_PLAIN). The ends take turns, so a fire post and a frost post react on what stands between them.
## - **Its casters,** those of both ends, are spared only until they are clear of it, as by any shot
##   (`CarrierTraits.ATTACHED`). While both stand in it since it formed, it waits.
## - **No cage:** an arc with an end cast by another team than the wizards' is only made where it
##   leaves a way out (`FenceGaps`).
##
## All of it is state but the scratch and the working lists; nothing allocates once the lists have grown.

const TickScript := preload("res://core/sim/tick.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## The card, for its cue as an arc strikes (`carrier_shown`).
const CARD: StringName = &"fence"
## The pairing's grid: BUCKETS lists of posts by cell of CELL pixels (at least `FenceGaps.WAY`), SIDE x
## SIDE cells that repeat (a power of two). RINGS is how many rings of cells round a post are searched at
## most, so that no list is seen twice: a reach past RINGS x CELL counts as that.
const CELL: float = 48.0
const SIDE: int = 16
const BUCKETS: int = SIDE * SIDE
@warning_ignore("integer_division")
const RINGS: int = SIDE / 2 - 1
## An arc's key in the pairing is its older end x KEY + its younger, so sorted keys are sorted arcs.
const KEY: int = 1 << 20
const NO_KEY: int = 0x7FFFFFFFFFFFFFFF
## Every layer a body may be on.
const ANY_LAYER: int = ~0

## Not state: scratch, filled anew by each use (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_near", &"_gaps", &"_at", &"_reach", &"_from", &"_foe", &"_ghost", &"_posts_of", &"_head", &"_next_in", &"_keys", &"_key_count", &"_pick", &"_pick_far", &"_new_a", &"_new_a_seq", &"_new_b", &"_new_b_seq", &"_new_born", &"_new_beat", &"_new_turn", &"_new_spare"]

var kit: CarrierKit = null
## The shots with the card (the first `_posts`): slot and sequence number, oldest first.
var _post_slot: PackedInt32Array = PackedInt32Array()
var _post_seq: PackedInt64Array = PackedInt64Array()
var _posts: int = 0
## The arcs (the first `_arcs`), sorted by their older end and then their younger: each end's slot
## and sequence number; when it formed and when it may strike next (`CarrierKit.clock`); which end's
## turn it is (0 or 1); and which ends' casters (bit 1 the first's, bit 2 the second's) have not been
## clear of it since it formed.
var _a: PackedInt32Array = PackedInt32Array()
var _a_seq: PackedInt64Array = PackedInt64Array()
var _b: PackedInt32Array = PackedInt32Array()
var _b_seq: PackedInt64Array = PackedInt64Array()
var _born: PackedFloat64Array = PackedFloat64Array()
var _beat: PackedFloat64Array = PackedFloat64Array()
var _turn: PackedByteArray = PackedByteArray()
var _spare: PackedByteArray = PackedByteArray()
var _arcs: int = 0
## Steps run with any post: when the next pairing is due, and which arcs look for bodies this step.
var _steps: int = 0

## The bodies an arc touches (`Projectiles.targets_in`).
var _near: Array[Node2D] = []
var _gaps: FenceGaps = FenceGaps.new()
## The posts taken into a pairing: where each is, its reach, its row in the list of posts, 1 for one
## no wizard's side cast, 1 for one that passes walls; and by caster, how many of
## its posts were looked at.
var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _from: PackedInt32Array = PackedInt32Array()
var _foe: PackedByteArray = PackedByteArray()
var _ghost: PackedByteArray = PackedByteArray()
var _posts_of: PackedInt32Array = PackedInt32Array()
## The grid's lists: the first post in each, and the one after each post.
var _head: PackedInt32Array = PackedInt32Array()
var _next_in: PackedInt32Array = PackedInt32Array()
## The arcs being made, by key (the first `_key_count`); and the nearest of the post looked at, with how far (squared).
var _keys: PackedInt64Array = PackedInt64Array()
var _key_count: int = 0
var _pick: PackedInt32Array = PackedInt32Array()
var _pick_far: PackedFloat32Array = PackedFloat32Array()
## The arcs a pairing makes, before they take the old ones' place.
var _new_a: PackedInt32Array = PackedInt32Array()
var _new_a_seq: PackedInt64Array = PackedInt64Array()
var _new_b: PackedInt32Array = PackedInt32Array()
var _new_b_seq: PackedInt64Array = PackedInt64Array()
var _new_born: PackedFloat64Array = PackedFloat64Array()
var _new_beat: PackedFloat64Array = PackedFloat64Array()
var _new_turn: PackedByteArray = PackedByteArray()
var _new_spare: PackedByteArray = PackedByteArray()


func _init(runtime_kit: CarrierKit) -> void:
	kit = runtime_kit
	_head.resize(BUCKETS)
	_posts_of.resize(ActorsScript.ACTORS)


## No post and no arc (`Spells.clear`).
func clear() -> void:
	_posts = 0
	_arcs = 0
	_steps = 0


## The shot in `slot`, born `seq`, has the card.
func join(slot: int, seq: int) -> void:
	if _posts == _post_slot.size():
		var room: int = maxi(_posts * 2, 32)
		_post_slot.resize(room)
		_post_seq.resize(room)
	# Oldest first: a shot joins as it is born, so nearly always at the end.
	var n: int = _posts
	while n > 0 and _post_seq[n - 1] > seq:
		_post_slot[n] = _post_slot[n - 1]
		_post_seq[n] = _post_seq[n - 1]
		n -= 1
	_post_slot[n] = slot
	_post_seq[n] = seq
	_posts += 1


## The arcs there are now, for tests and the benchmark.
func arc_count() -> int:
	return _arcs


func step(_delta: float) -> void:
	if _posts == 0:
		return
	_drop_ended()
	if _steps % TickScript.at_rate(SpellLimits.FENCE_PAIR) == 0:
		_pair()
	_strike()
	_steps += 1


## Shots that ended are posts no more, and their arcs go.
func _drop_ended() -> void:
	var projectiles: ProjectilesScript = kit.projectiles
	var kept: int = 0
	for n in _posts:
		var slot: int = _post_slot[n]
		if projectiles.is_alive(slot) and projectiles.get_seq_of(slot) == _post_seq[n]:
			_post_slot[kept] = slot
			_post_seq[kept] = _post_seq[n]
			kept += 1
	if kept == _posts:
		return
	_posts = kept
	kept = 0
	for n in _arcs:
		if not _stands(n):
			continue
		if kept != n:
			_a[kept] = _a[n]
			_a_seq[kept] = _a_seq[n]
			_b[kept] = _b[n]
			_b_seq[kept] = _b_seq[n]
			_born[kept] = _born[n]
			_beat[kept] = _beat[n]
			_turn[kept] = _turn[n]
			_spare[kept] = _spare[n]
		kept += 1
	_arcs = kept


## Both posts of arc `n` still live.
func _stands(n: int) -> bool:
	var projectiles: ProjectilesScript = kit.projectiles
	return projectiles.is_alive(_a[n]) and projectiles.get_seq_of(_a[n]) == _a_seq[n] and projectiles.is_alive(_b[n]) and projectiles.get_seq_of(_b[n]) == _b_seq[n]


# --- Who is joined -----------------------------------------------------------------------

func _pair() -> void:
	var taken: int = _take_posts()
	_key_count = 0
	if taken > 1:
		for i in taken:
			_pick_nearest(i)
		# Past the count every key sorts last, so the array keeps its room.
		for n in range(_key_count, _keys.size()):
			_keys[n] = NO_KEY
		_keys.sort()
		_drop_blocked()
	_renew_arcs()


## Takes the posts that may be joined now into the pairing's lists, oldest first; returns how many.
func _take_posts() -> int:
	var projectiles: ProjectilesScript = kit.projectiles
	if _at.size() < _posts:
		var room: int = _post_slot.size()
		_at.resize(room)
		_reach.resize(room)
		_from.resize(room)
		_foe.resize(room)
		_ghost.resize(room)
		_next_in.resize(room)
	_head.fill(-1)
	_posts_of.fill(0)
	var taken: int = 0
	for n in _posts:
		var slot: int = _post_slot[n]
		var actor: int = projectiles.get_actor_of(slot)
		if _posts_of[actor] >= SpellLimits.FENCE_POSTS or is_finite(projectiles.get_floor_of(slot)):
			continue
		var spell: CompiledSpell = kit.spell_of(projectiles.get_tag_of(slot))
		if spell == null or spell.fence_arcs <= 0:
			continue
		if kit.carrier_of(spell).active_left(projectiles.get_life_of(slot), projectiles.get_span_of(slot)) <= 0.0:
			continue
		_posts_of[actor] += 1
		var at: Vector2 = projectiles.get_position_of(slot)
		var foe: bool = kit.team(actor) != ActorsScript.TEAM_WIZARDS
		if foe and _crowded(at):
			continue
		_at[taken] = at
		_reach[taken] = spell.fence_reach
		_from[taken] = n
		_foe[taken] = 1 if foe else 0
		_ghost[taken] = 1 if projectiles.has_flags(slot, ProjectilesScript.F_GHOST) else 0
		var bucket: int = _bucket(floori(at.x / CELL), floori(at.y / CELL))
		_next_in[taken] = _head[bucket]
		_head[bucket] = taken
		taken += 1
	return taken


static func _bucket(x: int, y: int) -> int:
	return (x & (SIDE - 1)) + (y & (SIDE - 1)) * SIDE


## True when a post taken so far is within `FenceGaps.WAY` of `at`.
func _crowded(at: Vector2) -> bool:
	var x: int = floori(at.x / CELL)
	var y: int = floori(at.y / CELL)
	for cy in range(y - 1, y + 2):
		for cx in range(x - 1, x + 2):
			var j: int = _head[_bucket(cx, cy)]
			while j >= 0:
				if at.distance_squared_to(_at[j]) < FenceGaps.WAY * FenceGaps.WAY:
					return true
				j = _next_in[j]
	return false


## Adds a key for the arc from post `i` to each of its nearest, as many as its cards join. Looks in
## rings of cells round it, outward, until no post further out can be nearer.
func _pick_nearest(i: int) -> void:
	var most: int = kit.spell_of(kit.projectiles.get_tag_of(_post_slot[_from[i]])).fence_arcs
	if _pick.size() < most:
		_pick.resize(most)
		_pick_far.resize(most)
	var at: Vector2 = _at[i]
	var x: int = floori(at.x / CELL)
	var y: int = floori(at.y / CELL)
	var found: int = 0
	for ring in mini(ceili(_reach[i] / CELL), RINGS) + 1:
		# What is in this ring is at least this far.
		var least: float = (ring - 1) * CELL
		if found == most and ring > 0 and _pick_far[most - 1] < least * least:
			break
		for cy in range(y - ring, y + ring + 1):
			# The whole of the ring's first and last rows, the two ends of the others.
			var across: int = 1 if absi(cy - y) == ring else 2 * ring
			for cx in range(x - ring, x + ring + 1, across):
				found = _pick_in(_head[_bucket(cx, cy)], i, at, most, found)
	if _key_count + found > _keys.size():
		_keys.resize(maxi(_keys.size() * 2, _key_count + found))
	for p in found:
		_keys[_key_count] = mini(i, _pick[p]) * KEY + maxi(i, _pick[p])
		_key_count += 1


## Puts the posts of the list from `j` in their place among the nearest `most` of post `i`: nearer
## first, then older. One on the very same spot (itself, runes laid on each other) is nothing to join.
## `found` are there; returns how many are after.
func _pick_in(j: int, i: int, at: Vector2, most: int, found: int) -> int:
	var far: float = _reach[i] * _reach[i]
	while j >= 0:
		var d: float = at.distance_squared_to(_at[j])
		if d > 0.0 and d <= far:
			var p: int = found
			while p > 0 and (_pick_far[p - 1] > d or (_pick_far[p - 1] == d and _pick[p - 1] > j)):
				if p < most:
					_pick[p] = _pick[p - 1]
					_pick_far[p] = _pick_far[p - 1]
				p -= 1
			if p < most:
				_pick[p] = j
				_pick_far[p] = d
				found = mini(found + 1, most)
		j = _next_in[j]
	return found


## Drops from the sorted keys the second of a pair that picked each other, every arc a wall stands
## in the way of, and every one that would leave somebody no way out.
func _drop_blocked() -> void:
	var projectiles: ProjectilesScript = kit.projectiles
	var kept: int = 0
	var last: int = -1
	var foes: bool = false
	for n in _key_count:
		var key: int = _keys[n]
		if key == last:
			continue
		last = key
		@warning_ignore("integer_division")
		var i: int = key / KEY
		var j: int = key % KEY
		if _ghost[i] == 0 and _ghost[j] == 0 and not projectiles.shots_clear(_post_slot[_from[i]], _post_slot[_from[j]]):
			continue
		foes = foes or _foe[i] != 0 or _foe[j] != 0
		_keys[kept] = key
		kept += 1
	_key_count = kept
	if foes:
		_key_count = _gaps.sift(_keys, _key_count, KEY, _at, _foe, projectiles)


## The arcs become those of the keys: one that was there goes on as it was, any other is new.
func _renew_arcs() -> void:
	var count: int = _key_count
	if _new_a.size() < count:
		var room: int = maxi(count, _new_a.size() * 2)
		for column: Variant in [_new_a, _new_a_seq, _new_b, _new_b_seq, _new_born, _new_beat, _new_turn, _new_spare]:
			column.resize(room)
	var now: float = kit.clock()
	var old: int = 0
	for n in count:
		@warning_ignore("integer_division")
		var i: int = _from[_keys[n] / KEY]
		var j: int = _from[_keys[n] % KEY]
		var a_seq: int = _post_seq[i]
		var b_seq: int = _post_seq[j]
		_new_a[n] = _post_slot[i]
		_new_a_seq[n] = a_seq
		_new_b[n] = _post_slot[j]
		_new_b_seq[n] = b_seq
		while old < _arcs and (_a_seq[old] < a_seq or (_a_seq[old] == a_seq and _b_seq[old] < b_seq)):
			old += 1
		if old < _arcs and _a_seq[old] == a_seq and _b_seq[old] == b_seq:
			_new_born[n] = _born[old]
			_new_beat[n] = _beat[old]
			_new_turn[n] = _turn[old]
			_new_spare[n] = _spare[old]
		else:
			_new_born[n] = now
			_new_beat[n] = now + SpellLimits.FENCE_GROW
			_new_turn[n] = 0
			_new_spare[n] = 3
	# Copied back, not traded: what lies past the count is then this object's own past alone, the
	# same after a snapshot (the scratch is not in one).
	if _a.size() < count:
		for column: Variant in [_a, _a_seq, _b, _b_seq, _born, _beat, _turn, _spare]:
			column.resize(maxi(count, column.size() * 2))
	for n in count:
		_a[n] = _new_a[n]
		_a_seq[n] = _new_a_seq[n]
		_b[n] = _new_b[n]
		_b_seq[n] = _new_b_seq[n]
		_born[n] = _new_born[n]
		_beat[n] = _new_beat[n]
		_turn[n] = _new_turn[n]
		_spare[n] = _new_spare[n]
	_arcs = count


## The slot of the end of arc `n` whose turn it is.
func _turn_slot(n: int) -> int:
	return _a[n] if _turn[n] == 0 else _b[n]


## The arcs whose turn is an end's whose time stands still (`StoppedTime`) grow and beat later by the step.
func stand(rows: StandingRows) -> void:
	for n in _arcs:
		if kit.shot_stands(_turn_slot(n)):
			_born[n] += rows.delta
			_beat[n] += rows.delta


# --- The hit -----------------------------------------------------------------------------

## Every arc past its beat strikes what its line touches (half of them look each step, as a zap's
## shots do: SpellLimits.FENCE_LOOK).
func _strike() -> void:
	var projectiles: ProjectilesScript = kit.projectiles
	var now: float = kit.clock()
	var every: int = TickScript.at_rate(SpellLimits.FENCE_LOOK)
	for n in _arcs:
		if (n + _steps) % every != 0 or now < _beat[n] or projectiles.stands_still(_turn_slot(n)):
			continue
		# A strike before this one may have ended a post.
		if not _stands(n):
			continue
		var slot: int = _turn_slot(n)
		var actor: int = projectiles.get_actor_of(slot)
		var from: Vector2 = projectiles.get_position_of(_a[n])
		var to: Vector2 = projectiles.get_position_of(_b[n])
		var spared: Node = null
		if _spare[n] != 0:
			# Whoever stands in it, not only whom this end's shots hit: its turn says nothing of the other.
			projectiles.targets_in(from, SpellLimits.FENCE_HALF_WIDTH, ANY_LAYER, _near, to)
			spared = _spared(n, 1, _a[n])
			var other: Node = _spared(n, 2, _b[n])
			if spared == null:
				spared = other
			elif other != null and other != spared:
				continue
		var found: int = projectiles.targets_in(from, SpellLimits.FENCE_HALF_WIDTH, projectiles.hits_of(actor), _near, to)
		if spared != null and _near.has(spared):
			found -= 1
		if found > 0:
			_beat[n] = now + SpellLimits.FENCE_BEAT
			_turn[n] = 1 - _turn[n]
			_strike_along(slot, actor, from, to, spared)


## The caster of arc `n`'s post in `slot` while they stand in the arc as it formed (`bit` of its
## `_spare`); null, for good, once they are clear of it. `_near` is what the arc touches now.
func _spared(n: int, bit: int, slot: int) -> Node:
	if _spare[n] & bit == 0:
		return null
	var body: Node = kit.body_node(kit.projectiles.get_actor_of(slot))
	if body != null and _near.has(body):
		return body
	_spare[n] &= ~bit
	return null


## A strike of the shot in `slot` along the arc `from`-`to`, sparing the body `spared` (null: none):
## a ray through every body on it, as a flying shot's zap is (`SpellZaps._zap_ray`): it chains nowhere.
func _strike_along(slot: int, actor: int, from: Vector2, to: Vector2, spared: Node) -> void:
	var projectiles: ProjectilesScript = kit.projectiles
	var tag: int = projectiles.get_tag_of(slot)
	var spell: CompiledSpell = kit.spell_of(tag)
	if spell == null:
		return
	var way: Vector2 = from.direction_to(to)
	var caster: int = kit.shot_caster(slot)
	# As its shot looks now, with what it picked up on its way (the strike may end it).
	var look: int = projectiles.get_look_of(slot)
	var tint: Color = spell.tint if look == spell.look else projectiles.get_core_of(slot)
	kit.cast_as(caster, projectiles.get_seq_of(caster) if caster >= 0 else 0)
	kit.ray_begin(tag, way, 0, 0, kit.shot_fence(slot, spell), slot)
	var got: float = projectiles.ray(actor, from, way, from.distance_to(to), SpellLimits.FENCE_PIERCE, SpellRuntime.HITS, tag, SpellLimits.FENCE_HALF_WIDTH, spared, 0, true)
	kit.ray_end()
	if got > 0.0 and kit.events != null:
		kit.events.carrier_shown.emit(actor, CARD, from, way, got, tint, look)
	kit.cast_jumps()
	kit.cast_done()


# --- What the views draw -----------------------------------------------------------------

## Fills `view` with the arcs as they are now.
func read_view(view: FenceView) -> void:
	var projectiles: ProjectilesScript = kit.projectiles
	view.arcs = 0
	if projectiles == null or _arcs == 0:
		return
	view.hold(_arcs)
	var now: float = kit.clock()
	for n in _arcs:
		if not _stands(n):
			continue
		var v: int = view.arcs
		var a: int = _a[n]
		var b: int = _b[n]
		view.a_seq[v] = _a_seq[n]
		view.b_seq[v] = _b_seq[n]
		view.a_was[v] = projectiles.get_prev_of(a)
		view.a_at[v] = projectiles.get_position_of(a)
		view.b_was[v] = projectiles.get_prev_of(b)
		view.b_at[v] = projectiles.get_position_of(b)
		view.age[v] = now - _born[n]
		view.a_caster[v] = projectiles.get_actor_of(a)
		view.b_caster[v] = projectiles.get_actor_of(b)
		view.a_core[v] = projectiles.get_core_of(a)
		view.b_core[v] = projectiles.get_core_of(b)
		view.a_look[v] = projectiles.get_look_of(a)
		view.b_look[v] = projectiles.get_look_of(b)
		# A beat is set as it strikes, and before the first strike as it forms.
		var struck: bool = _beat[n] - _born[n] > SpellLimits.FENCE_GROW + SpellLimits.FENCE_BEAT * 0.5
		view.struck[v] = now - _beat[n] + SpellLimits.FENCE_BEAT if struck else INF
		view.struck_by_b[v] = 1 - _turn[n]
		view.arcs = v + 1
