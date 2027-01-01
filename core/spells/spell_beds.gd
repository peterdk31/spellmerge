class_name SpellBeds
extends Object
## The gardens' flower beds, as the spells know them (docs/milestones/castle-gardens.md): a cell of the
## floor that lends an element (`FloorLends`, told by the cover area, `floor_lends_told`) gives it to every
## spell that crosses it, whoever's it is, until that spell ends. All of it is here: which floor lends
## (`at`, `lent_along`), the rule for a spell that has an element of its own (`_with`), and the spell or
## the hit with the element in it (`lent`, `lent_hit`, `lend_shot`). What crosses a bed and when is each
## carrier's own (docs/CARRIERS.md, "Flower beds").
##
## With no bed in the world `live` is false and nothing here runs. Everything here is worked out again from
## the floor and the compiled spells: no state of its own (DERIVED in the runtime). A lent spell is a
## `CompiledSpell` of its own that a row or a shot keeps as it keeps any; `CompiledSpell.unlent` is the
## one its staff compiled.

const Runtime := preload("res://core/spells/spells.gd")

var rt: Runtime = null
## True while a room of the world has cover that lends.
var live: bool = false
## Those rooms' maps, by the room's number, and in its order.
var _rooms: Dictionary[int, FloorLends] = {}
var _maps: Array[FloorLends] = []
## Each element's own hit (its status alone, `_donor_of`), by its id; and what was worked out already: by
## the spell or the hit, by the element. The hits only for a build's own (`_keeps`), never one made for
## one shot (a portal's infusion).
var _donors: Dictionary = {}
var _lent: Dictionary = {}
var _hits: Dictionary = {}
var _kept: Dictionary = {}
## Scratch of `lent_along` and `crossings`.
var _shares: PackedFloat64Array = PackedFloat64Array()
var _numbers: PackedByteArray = PackedByteArray()
## What the last `crossings` found: how far along the way, and the element.
var found_at: PackedFloat64Array = PackedFloat64Array()
var found: Array[StringName] = []
## The elements told of this tick (`Events.element_lent`), since `begin_crossing`.
var _told: Array[StringName] = []


func _init(runtime: Runtime) -> void:
	rt = runtime


## `Events.floor_lends_told`: what room `room` lends (null: nothing any more).
func told(room: int, lends: FloorLends) -> void:
	FloorLends.tell(_rooms, _maps, room, lends)
	live = not _maps.is_empty()


## The box round each flower bed of every room that has any (world pixels, a new list).
func boxes() -> Array[Rect2]:
	var all: Array[Rect2] = []
	for map in _maps:
		all.append_array(map.beds)
	return all


## A new run: no room lends yet (the next is told as it is laid), and nothing is worked out.
func forget() -> void:
	_rooms.clear()
	_maps.clear()
	live = false
	_donors.clear()
	_lent.clear()
	_hits.clear()
	_kept.clear()


# --- The floor -------------------------------------------------------------------------

## The element the floor at `at` lends now, &"" for none.
func at(point: Vector2) -> StringName:
	for lends in _maps:
		var number: int = lends.number_at(point)
		if number > 0:
			return lends.elements[number - 1]
	return &""


## The beds met along the way from `from` to `to`, in order: `found` (the elements) and `found_at`
## (pixels along the way). Returns how many.
func crossings(from: Vector2, to: Vector2) -> int:
	var count: int = 0
	var length: float = -1.0
	for lends in _maps:
		var met: int = lends.crossed(from, to, _shares, _numbers)
		if met == 0:
			continue
		if length < 0.0:
			length = from.distance_to(to)
		for n in met:
			if count == found.size():
				found.append(&"")
				found_at.append(0.0)
			found[count] = lends.elements[_numbers[n] - 1]
			found_at[count] = _shares[n] * length
			count += 1
	return count


## The floors that lend, in the order a way is looked at (its own list: read, never kept).
func floors() -> Array[FloorLends]:
	return _maps


## True while some flower is open: with none, no way needs looking at.
func any_open() -> bool:
	for lends in _maps:
		if lends.open > 0:
			return true
	return false


# --- What a spell takes ----------------------------------------------------------------

## The one rule for a spell that has an element already (docs/milestones/castle-gardens.md, question 1):
## it takes the bed's as well, so its hit carries both and may set off their reaction. The other answer
## (it keeps its own and takes nothing) is `null` here for a `base` that has an element.
static func _with(base: HitProfile, donor: HitProfile) -> HitProfile:
	return Runtime.merge_hit(base, donor)


## `spell` as it goes on from a bed of `element`: `spell` itself when that adds nothing (no element, one it
## has, a floor that lends nothing).
func lent(spell: CompiledSpell, element: StringName) -> CompiledSpell:
	if spell == null or element == &"" or spell.element_ids.has(element):
		return spell
	var by: Dictionary = _lent.get_or_add(spell, {})
	var made: CompiledSpell = by.get(element)
	if made == null:
		made = _make(spell, element)
		by[element] = made
	return made


## `spell` as it goes on from where it stands or lands, `point`.
func lent_at(spell: CompiledSpell, point: Vector2) -> CompiledSpell:
	return lent(spell, at(point)) if live else spell


## `spell` as it goes on from `from` to `to`, by every bed on the way.
func lent_along(spell: CompiledSpell, from: Vector2, to: Vector2) -> CompiledSpell:
	if not live:
		return spell
	for n in crossings(from, to):
		spell = lent(spell, found[n])
	return spell


## `hit` with `element` (null for null: "its spell's own"); `hit` itself when that adds nothing.
func lent_hit(hit: HitProfile, element: StringName) -> HitProfile:
	if hit == null or element == &"" or hit.element_ids.has(element):
		return hit
	var by: Dictionary = _hits.get(hit, {}) as Dictionary
	var made: HitProfile = by.get(element)
	if made != null:
		return made
	made = _with(hit, _donor_of(element))
	if made == null:
		return hit
	if _kept.has(hit):
		by[element] = made
		_hits[hit] = by
		_kept[made] = true
	return made


## What a row that hit with `hit` (null: with its spell's) hits with once its spell `was` is `now`
## (`lent_along`): an echo's half keeps being half, with the same elements.
func hit_as(was: CompiledSpell, now: CompiledSpell, hit: HitProfile) -> HitProfile:
	if hit == null or was == now:
		return hit
	if hit == was.echo_hit:
		return now.echo_hit
	if hit == was.zap_hit:
		return now.zap_hit
	if hit == was.echo_zap_hit:
		return now.echo_zap_hit
	for element: StringName in now.element_ids:
		if not was.element_ids.has(element):
			hit = lent_hit(hit, element)
	return hit


## A tick's shots are about to cross (`cross_shot`): none has taken anything yet.
func begin_crossing() -> void:
	_told.clear()


## The shot in `slot`, of `tag`, went from `from` to `to`: it takes what the beds on its way lend, for
## its later hits, its zaps and its look.
func cross_shot(slot: int, tag: int, from: Vector2, to: Vector2) -> void:
	for n in crossings(from, to):
		_take(slot, tag, found[n], from.move_toward(to, found_at[n]))


## The shot in `slot`, of `tag`, is let go or placed at `point`: standing in a bed, it has its element at once.
func start_shot(slot: int, tag: int, point: Vector2) -> void:
	_take(slot, tag, at(point), point)


## The shot in `slot`, of `tag`, takes `element` at `point`, and the first since `begin_crossing` to take it
## is told of (`Events.element_lent`).
func _take(slot: int, tag: int, element: StringName, point: Vector2) -> void:
	if not lend_shot(slot, tag, element) or _told.has(element):
		return
	_told.append(element)
	if rt.events != null:
		rt.events.element_lent.emit(element, point)


## The shot in `slot`, of `tag`, takes `element`. Returns whether that added anything.
func lend_shot(slot: int, tag: int, element: StringName) -> bool:
	var spell: CompiledSpell = rt._profiles.get(tag)
	if spell == null or element == &"" or not rt._knows(slot):
		return false
	var base: HitProfile = rt.hit_profile(tag, slot)
	if base == null or base.element_ids.has(element):
		return false
	_keep(spell)
	var hit: HitProfile = lent_hit(base, element)
	if hit == base:
		return false
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	var card: ElementBase = _card(element)
	if card != null:
		if base.element_id == &"":
			projectiles.set_core(slot, card.tint)
		# (A leaf or a fish that takes one is an orb of it: `ProjectileManager.LOOK_LEAF`, which no card infuses.)
		var look: int = projectiles.get_look_of(slot)
		if look & Runtime.ProjectilesScript.LOOK_LEAF_FLAG != 0:
			look = Runtime.ProjectilesScript.LOOK_ORB
		projectiles.set_look(slot, look | Runtime.ProjectilesScript.pack_look(PackedInt32Array([card.look_layer])))
	rt._set_own_hit(slot, hit)
	if spell.zap_hit != null:
		rt._rec_zap[slot] = StaffCompiler.zap_hit(hit)
	return true


## The shot in `slot`, of `tag`, is a copy of `carried`'s (a portal's second exit): it has what that one
## carries besides its spell's own.
func lend_copy(slot: int, tag: int, carried: HitProfile) -> void:
	for element: StringName in carried.element_ids:
		lend_shot(slot, tag, element)


# --- Making them ------------------------------------------------------------------------

func _card(element: StringName) -> ElementBase:
	return rt._job_views._component(element) as ElementBase


## The hit `element` gives: its status, none of its damage (as a portal's infusion).
func _donor_of(element: StringName) -> HitProfile:
	var made: HitProfile = _donors.get(element)
	if made != null:
		return made
	made = HitProfile.new()
	var card: ElementBase = _card(element)
	if card != null:
		made.element_id = element
		made.element_ids = [element] as Array[StringName]
		made.status_id = card.status_id
		made.status_duration = card.status_duration
		made.status_strength = card.status_strength
	_donors[element] = made
	return made


## The hits of `spell` are a build's own: what a bed makes of them is kept.
func _keep(spell: CompiledSpell) -> void:
	for hit: HitProfile in [spell.hit, spell.echo_hit, spell.later_hit, spell.echo_later_hit]:
		if hit != null:
			_kept[hit] = true


## `spell` with `element` added after its own: its hits, its floor, its colours.
func _make(spell: CompiledSpell, element: StringName) -> CompiledSpell:
	var card: ElementBase = _card(element)
	_keep(spell)
	var hit: HitProfile = lent_hit(spell.hit, element)
	if card == null or hit == spell.hit:
		return spell
	var made: CompiledSpell = spell.copy()
	made.unlent = spell.as_compiled()
	made.hit = hit
	made.echo_hit = lent_hit(spell.echo_hit, element)
	made.later_hit = lent_hit(spell.later_hit, element)
	made.echo_later_hit = lent_hit(spell.echo_later_hit, element)
	made.blast_hit = lent_hit(spell.blast_hit, element)
	made.echo_blast_hit = lent_hit(spell.echo_blast_hit, element)
	made.zap_hit = lent_hit(spell.zap_hit, element)
	made.echo_zap_hit = lent_hit(spell.echo_zap_hit, element)
	if spell.fence_arcs > 0:
		made.fence_hit = StaffCompiler.fence_hit(made.zap_hit)
		made.echo_fence_hit = StaffCompiler.fence_hit(made.echo_zap_hit)
	if spell.element_ids.is_empty():
		made.element_id = element
		made.element_name = rt._job_views._name_of(card)
		made.status_id = card.status_id
		made.status_duration = card.status_duration
		made.status_strength = card.status_strength
		made.tint = card.tint
	made.element_ids = spell.element_ids.duplicate()
	made.element_ids.append(element)
	made.infusion_looks = spell.infusion_looks.duplicate()
	made.infusion_looks.append(Color(card.tint.r, card.tint.g, card.tint.b, float(card.look_layer) / 255.0))
	made.look = spell.look | Runtime.ProjectilesScript.pack_look(PackedInt32Array([card.look_layer]))
	return made
