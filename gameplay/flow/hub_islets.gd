class_name HubIslets
extends RefCounted
## The hub's islets (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and islets";
## the owner's answer 14: "Rescue raises it. But the first time a player needs to interact, to raise it
## in a cool animation"): the hub laid from the meta's islets raised. Flow's (it holds one).
##
## - **What there is:** every islet of the registry (`IsletBase`, `content/islets/<name>/`; a
##   new folder is a new islet, nothing here names one), each at the first island's coast socket it
##   names (`RoomPlaces.coast_at`, the hub's `CoastSocket`s).
## - **Its stage** (`IsletBase.Stage`): UP when the run's meta (`Sim.meta`, the header's: the save's) has it
##   raised, or its raising here is done; RISING while its raising plays; READY when the meta has its
##   folk rescued and it is not raised (a dark rune at its coast socket, where a seat's A raises it:
##   a place of its own with no prop, `spots`, told by `HubRules`); else HIDDEN.
## - **The raising is the tick's** (`raise`, from `islet_raised`, Progression's, at the command's tick):
##   its ticks count in `step`, the same on every machine and through a snapshot. For `IsletBase.RISE_TICKS` the
##   islet climbs out of the void under its socket (laid at its place from the first tick; the look is
##   Feel's, from `islet_shown`), then its bridge's glyphs light one a tick from the coast outward
##   (`CoastSocket.glyphs`), and once the last is lit (`IsletBase.lit_at`) it is UP: its floor and its bridge are
##   cut out of the void in the room grid (`lay_grid`), so it is walked.
## - **Laid from state** (`lay`, `lay_grid`): its ground's scene (`IsletBase.ground`) under the hub's
##   layout (`Islets/<id>/Ground`, its holes' bodies taken out: the grid is laid from its data,
##   `IsletBase.floor_rects`, and the bridge's rectangle), again after a restore.
##
## State: `raising` and `ticks` (hashed, snapshotted); the rest is derived from the registry, the hub's
## places and the run's meta.

const EventsScript := preload("res://core/events/events.gd")

## The node under the hub's layout the islets' grounds are laid in, each under its id.
const HOLDER: StringName = &"Islets"
const GROUND: StringName = &"Ground"

## Not state: the islets the registry has (by id), the coast's sockets, what was last told.
const DERIVED: Array[StringName] = [&"_islets", &"_coast", &"_told", &"_spot_places", &"_spots", &"_offering"]

## The islets raised in this hub (by the place command, in the order heard) and the ticks since each
## raising began (capped at its `lit_at`).
var raising: Array[StringName] = []
var ticks: PackedInt32Array = PackedInt32Array()

var _islets: Array[IsletBase] = []
var _coast: RoomPlaces = null
## By islet id: the stage and ticks last told (a Vector2i).
var _told: Dictionary[StringName, Vector2i] = {}
## The places with no prop now (READY islets' coast sockets), rebuilt by `spots`.
var _spot_places: Array[StringName] = []
var _spots: PackedVector2Array = PackedVector2Array()
## The folk places that offer rows (`PlaceRow.rows_at`), read with the islets: an islet up tells its
## folk's place only once its menu has something (the codex's pages, MP12; the others' in their steps).
var _offering: Array[StringName] = []


## The hub begins (its layout's places `places`; the registry `registry`): nothing raising, the islets
## and the coast read.
func begin(places: RoomPlaces, registry: Object) -> void:
	clear()
	read(places, registry)


## The islets and the coast read again (a restore keeps the state), nothing told yet.
func read(places: RoomPlaces, registry: Object) -> void:
	_coast = places
	_islets = islets_of(registry)
	_offering.clear()
	for data: IsletBase in _islets:
		if data.place != &"" and not _offering.has(data.place) and not PlaceRow.rows_at(registry, data.place).is_empty():
			_offering.append(data.place)
	_told.clear()


## Out of the hub: nothing raising, nothing known.
func clear() -> void:
	raising.clear()
	ticks = PackedInt32Array()
	_islets.clear()
	_coast = null
	_told.clear()
	_offering.clear()
	_spot_places.clear()
	_spots.clear()


## Every islet of `registry` (an `IsletBase` in any folder), by id.
static func islets_of(registry: Object) -> Array[IsletBase]:
	var found: Array[IsletBase] = []
	if registry == null:
		return found
	for folder: StringName in registry.call(&"get_folders"):
		for resource: Resource in registry.call(&"get_all", folder):
			var islet := resource as IsletBase
			if islet != null and islet.id != &"":
				found.append(islet)
	found.sort_custom(func(a: IsletBase, b: IsletBase) -> bool: return String(a.id) < String(b.id))
	return found


## The islets known (by id).
func islets() -> Array[IsletBase]:
	return _islets


## The islet `id` (null: none).
func islet(id: StringName) -> IsletBase:
	for one: IsletBase in _islets:
		if one.id == id:
			return one
	return null


## The islet `id` raised (`islet_raised`): its raising begins now. False (nothing changes) for an islet
## not known, one up or rising already.
func raise(id: StringName, meta: RunMeta) -> bool:
	var data: IsletBase = islet(id)
	if data == null or raising.has(id) or (meta != null and data.is_raised(meta)) or _socket_of(data) < 0:
		return false
	raising.append(id)
	ticks.append(0)
	return true


## A tick: each raising one step on. Returns true when one was done this tick (its floor and bridge are
## walked from now: the grid is laid again).
func step() -> bool:
	var done: bool = false
	for i in raising.size():
		var data: IsletBase = islet(raising[i])
		var whole: int = data.lit_at() if data != null else 0
		if ticks[i] < whole:
			ticks[i] += 1
			done = done or ticks[i] == whole
	return done


## The stage of `data` with the run's meta `meta` (and its ticks: RISING's since it began, else 0).
func stage_of(data: IsletBase, meta: RunMeta) -> Vector2i:
	if data == null or _socket_of(data) < 0:
		return Vector2i(IsletBase.Stage.HIDDEN, 0)
	if data.is_raised(meta):
		return Vector2i(IsletBase.Stage.UP, 0)
	var at: int = raising.find(data.id)
	if at >= 0:
		return Vector2i(IsletBase.Stage.UP, 0) if ticks[at] >= data.lit_at() else Vector2i(IsletBase.Stage.RISING, ticks[at])
	return Vector2i(IsletBase.Stage.READY, 0) if data.is_ready(meta) else Vector2i(IsletBase.Stage.HIDDEN, 0)


## Whether `data` stands laid (rising or up) with `meta`.
func is_laid(data: IsletBase, meta: RunMeta) -> bool:
	var stage: int = stage_of(data, meta).x
	return stage == IsletBase.Stage.RISING or stage == IsletBase.Stage.UP


## Where coast socket `data` names is in the hub's places (-1: none).
func _socket_of(data: IsletBase) -> int:
	return _coast.coast_of(data.socket) if _coast != null and data != null else -1


## The socket `data` stands at (room pixels) and the way it faces.
func socket_at(data: IsletBase) -> Vector2:
	var at: int = _socket_of(data)
	return _coast.coast_at[at] if at >= 0 else Vector2.ZERO


func facing_of(data: IsletBase) -> int:
	var at: int = _socket_of(data)
	return _coast.coast_facing[at] if at >= 0 else RoomSocket.Facing.NORTH


## Where `data`'s ground stands (its top left, room pixels).
func origin_of(data: IsletBase) -> Vector2:
	return CoastSocket.islet_origin(socket_at(data), facing_of(data), data.bridge, data.landing)


## `data`'s bridge (room pixels).
func bridge_of(data: IsletBase) -> Rect2:
	return CoastSocket.bridge_rect(socket_at(data), facing_of(data), data.bridge)


## The box round `data`'s floor (room pixels; empty with no floor).
func floor_of(data: IsletBase) -> Rect2:
	var box := Rect2()
	var origin: Vector2 = origin_of(data)
	for rect: Rect2 in data.floor_rects():
		var placed := Rect2(rect.position + origin, rect.size)
		box = placed if not box.has_area() else box.merge(placed)
	return box


## The places with no prop and where each is, for HubRules: a READY islet's rescue row (its id, at its
## coast socket), and an islet UP's folk's place (its `place`, at its `place_at`: the codex at the
## Archivist's, meta progression MP12), where the folk keeps it, once that place offers rows (no folk
## is a prop, so no keeper tells it).
func spots(meta: RunMeta) -> void:
	_spot_places.clear()
	_spots.clear()
	for data: IsletBase in _islets:
		var stage: int = stage_of(data, meta).x
		if stage == IsletBase.Stage.READY:
			_spot_places.append(data.row_place())
			_spots.append(socket_at(data))
		elif stage == IsletBase.Stage.UP and _offering.has(data.place):
			_spot_places.append(data.place)
			_spots.append(origin_of(data) + data.place_at)


func spot_places() -> Array[StringName]:
	return _spot_places


func spot_points() -> PackedVector2Array:
	return _spots


## Lay the grounds of the islets standing (rising or up) with `meta` under `layout` (the hub's), and
## take away any laid that no longer stands (a restore to before a raising). Their holes' bodies are
## taken out: the grid is laid from their data (`lay_grid`).
func lay(layout: Node, meta: RunMeta) -> void:
	if layout == null:
		return
	var holder: Node2D = layout.get_node_or_null(NodePath(HOLDER)) as Node2D
	if holder == null:
		holder = Node2D.new()
		holder.name = HOLDER
		layout.add_child(holder)
	for old: Node in holder.get_children():
		var data: IsletBase = islet(StringName(old.name))
		if data == null or not is_laid(data, meta):
			holder.remove_child(old)
			old.free()
	for data: IsletBase in _islets:
		if not is_laid(data, meta) or data.ground == null or holder.has_node(NodePath(String(data.id))):
			continue
		var place := Node2D.new()
		place.name = String(data.id)
		place.position = origin_of(data)
		var ground: Node = data.ground.instantiate()
		ground.name = GROUND
		for body: Node in ground.find_children("*", "StaticBody2D", true, false):
			body.get_parent().remove_child(body)
			body.free()
		ground.add_to_group(IsletBase.LOOK_GROUP)
		ground.set_meta(IsletBase.ID_META, data.id)
		place.add_child(ground)
		holder.add_child(place)


## Cut the floors and bridges of the islets up with `meta` out of the void in `grid` (after the hub's
## holes are laid: `Flow._set_walls`).
func lay_grid(grid: RoomGrid, meta: RunMeta) -> void:
	if grid == null:
		return
	for data: IsletBase in _islets:
		if stage_of(data, meta).x != IsletBase.Stage.UP:
			continue
		grid.lay_rects(RoomGrid.LAY_CUT, data.floor_rects(), origin_of(data))
		grid.cut(bridge_of(data))


## Tell the view each islet's stage that changed (`islet_shown`; a rising one every tick).
func tell(events: EventsScript, meta: RunMeta) -> void:
	if events == null:
		return
	for data: IsletBase in _islets:
		var now: Vector2i = stage_of(data, meta)
		if _told.get(data.id, Vector2i(-1, -1)) == now:
			continue
		_told[data.id] = now
		events.islet_shown.emit(data.id, now.x, now.y, socket_at(data), facing_of(data), bridge_of(data), floor_of(data))


## Tell everything again at the next `tell` (a restore).
func forget_told() -> void:
	_told.clear()
