extends RefCounted
## The guide's live rings, each with the awakening's level of the pulse that cast it (hub awakening,
## docs/milestones/hub-awakening.md, "The awakening: three hits, three pulses"). With no cooldown
## between the hits (the owner, 2026-12-04) the rings may overlap: ring 1 still going out as ring 3
## starts, or all four leaving on one tick. The views that draw them (`awakening_rings.gd`,
## `hub_field.gd`, `hub_dark.gd`'s reveal) ask this which ring is which, so ring 3's reveal rides ring
## 3's own front and never a wider ring 1's.
##
## **How a ring gets its level:** by the order the guide cast it since the landing, as the Runekeeper's
## staffs are cast, once each: its first ring is pulse 1's, its second pulse 2's, and every later one
## pulse 3's (rings 3 and 4, void and fire, leave together). New rings are taken in the order they were
## cast (`PulseView.id` grows with each ring cast), so it does not matter whether a pulse is told before
## or after its ring is first seen, nor how many leave on one frame. A restore (`reset`) counts from the
## level told, and a ring already live then is taken as that level's: coarse when rings overlapped at
## the restore (a ring 1 still out at a restore to level 3 is drawn as ring 3's), as the look before
## this was; and a ring cast on the very frame of a restore is counted as live then. Both are rare
## (a restore mid-awakening) and only drawn.
##
## View only: it reads the shots' view of the rings and what the views are told. It allocates only
## when a frame has more rings than ever before.

## The highest level a ring is drawn at (pulse 3's).
const TOP: int = 3

## The guide's actor id (-1: none).
var guide: int = -1
## The level of each ring of the view last read (`read`): index `r` of the `PulseView`, 0 for a ring
## that is not the guide's. Read only.
var level_of: PackedInt32Array = PackedInt32Array()

## The guide's rings counted since the landing (or the level a restore told).
var _counted: int = 0
## True from a restore until the next read: the rings live then are the level told's, uncounted.
var _restored: bool = false
var _restored_level: int = 0
## The guide's rings seen (their ids) and their levels; `_known` of them are in use.
var _ids: PackedInt64Array = PackedInt64Array()
var _levels: PackedInt32Array = PackedInt32Array()
var _known: int = 0


## The island told at `level` with no pulse (a landing at 0, a restore, a new guide): the next ring
## cast is pulse `level + 1`'s, and a ring live now is taken as that level's (ring 1's at a landing).
func reset(level: int) -> void:
	_counted = clampi(level, 0, TOP)
	_restored = true
	_restored_level = clampi(level, 1, TOP)
	_known = 0


## This frame's rings from `view` (null: none): the guide's new ones given their levels, the gone ones
## forgotten, `level_of` filled.
func read(view: PulseView) -> void:
	var count: int = view.rings if view != null else 0
	if level_of.size() < count:
		level_of.resize(count)
	# Forget the rings that are over.
	var kept: int = 0
	for k in _known:
		if _index_of(view, _ids[k]) >= 0:
			_ids[kept] = _ids[k]
			_levels[kept] = _levels[k]
			kept += 1
	_known = kept
	# The new ones, in the order they were cast.
	var after: int = -1
	while true:
		var next: int = -1
		for r in count:
			if view.caster[r] != guide or view.id[r] <= after or _level_known(view.id[r]) >= 0:
				continue
			if next < 0 or view.id[r] < view.id[next]:
				next = r
		if next < 0:
			break
		after = view.id[next]
		if _restored:
			_remember(view.id[next], _restored_level)
		else:
			_counted = mini(_counted + 1, TOP)
			_remember(view.id[next], _counted)
	_restored = false
	for r in count:
		level_of[r] = maxi(_level_known(view.id[r]), 0) if view.caster[r] == guide else 0


## The guide's ring with the highest level in `view` (the widest of those), as last read: its index,
## -1 for none.
func strongest(view: PulseView) -> int:
	var best: int = -1
	var count: int = mini(view.rings, level_of.size()) if view != null else 0
	for r in count:
		if level_of[r] <= 0:
			continue
		if best < 0 or level_of[r] > level_of[best] or (level_of[r] == level_of[best] and view.radius[r] > view.radius[best]):
			best = r
	return best


## The widest of the guide's rings of `level` in `view`, as last read: its index, -1 for none.
func widest_of(view: PulseView, level: int) -> int:
	var best: int = -1
	var count: int = mini(view.rings, level_of.size()) if view != null else 0
	for r in count:
		if level_of[r] == level and (best < 0 or view.radius[r] > view.radius[best]):
			best = r
	return best


func _index_of(view: PulseView, id: int) -> int:
	if view == null:
		return -1
	for r in view.rings:
		if view.id[r] == id and view.caster[r] == guide:
			return r
	return -1


func _level_known(id: int) -> int:
	for k in _known:
		if _ids[k] == id:
			return _levels[k]
	return -1


func _remember(id: int, level: int) -> void:
	if _known >= _ids.size():
		_ids.resize(maxi(8, _ids.size() * 2))
		_levels.resize(_ids.size())
	_ids[_known] = id
	_levels[_known] = level
	_known += 1
