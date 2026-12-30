class_name FarProps
extends RefCounted
## The props of the rooms not laid that hold no actor id (docs/milestones/prop-ids.md, D): one a room's
## layout placed, exactly as it was made, gives its id back once its piece is freed (`give_due`) and takes
## the lowest free one as it is laid again (`take_laid`), so the ids a world needs follow what is near
## the players, not its size. The one owner of the rule: Flow asks it at a laying, nothing else knows it.
##
## - **What it keeps** is the short form a snapshot saves: a slot of `RoomContents.bodies` (that is the
##   room and the number in its layout, `RoomContents.starts`) and the prop's birth, which it keeps
##   (what it drops is rolled by that alone). Everything else is as the layout says.
## - **Its node** stays, set up, out of the tree (`Actor.give_up_id`, `Actor.stand_aside`): not state,
##   made again from the layout where a restore finds none (`rebuild`).
## - **In doubt a prop keeps its id** and rests as every far body does (`Actors.set_dormant`): one hit,
##   wet, in another state, moved or named by a list, one the hub's rules know by its role or place, one
##   with a staff (its row in Spells), and any prop not of the layout.
## - **When:** only at a laying (a tick's close), the same on every machine. A prop rests first, with its
##   id, as its piece is freed (`due`: lowest id first), and gives it back in its turn; those of a piece
##   laid take theirs in the order of the slots.
## - **A few a tick** (MOST_A_TICK: taking an id costs about 0.2 ms, and a room holds up to 40 props): a room is
##   laid a good way before a view can show it (`PieceLaying.EARLY`), so its props come in over the next
##   ticks. One with a body of the party within AT_ONCE takes the rest at once, as a run's start does; a
##   move to a far place waits for those near where it goes (`waits_near`).
## Flow's state (it holds one).

const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")

## The most ids a tick's laying gives back, and takes for the rooms nobody is near yet.
const MOST_A_TICK: int = 4
## How near a body of the party, each way, a laid room takes all its props at once (world px): more than a view
## at the widest the one picture zooms out to before it splits (`SplitCamera.SPLIT_FIT`, 0.8: 800 by 450 of
## the world) can show round a wizard at its corner. A room is laid hundreds of ticks of a wizard's walk
## before that, and its props take about 10.
const AT_ONCE: Vector2 = Vector2(832.0, 736.0)
## The actor ids far props leave free, for what comes later and must have one (foes, adds, a player who
## joins): those of a room somebody is near, and those of any other.
const SPARE_NEAR: int = 96
const SPARE: int = 192
## No such bound (`take_laid`).
const ALL: int = 1 << 30

## Not state: the nodes, by slot.
const DERIVED: Array[StringName] = [&"_bodies"]

## A row a prop with no id, in the order of the slots: its slot, and the birth it keeps.
var slots: PackedInt32Array = PackedInt32Array()
var births: PackedInt64Array = PackedInt64Array()
## The actor ids of the props at rest still to be looked at (`give_due`), in the order they rested.
var due: PackedInt32Array = PackedInt32Array()
## True while props of a laid room are still to take an id, in the next ticks (`take_laid`).
var waits: bool = false
## True while props of a laid room are out of play for want of a free id: tried again each tick, and no
## move waits for them.
var short: bool = false
var _bodies: Dictionary[int, Actor] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# No call of its own functions here: it is going.
		for body: Actor in _bodies.values():
			if is_instance_valid(body):
				body.free()


## Whether placement `number` of `places` may ever be kept with no id: a plain prop with no staff.
static func may_keep(places: RoomPlaces, number: int) -> bool:
	if number < 0 or number >= places.placed.size():
		return false
	return _may_keep_kind(places.placed[number] as PropBase)


static func _may_keep_kind(data: PropBase) -> bool:
	if data == null or data.place != &"" or not data.staffs.is_empty():
		return false
	# A prop an add may wake is asked for only by a call in its own room, laid while its caller is in play.
	return data.role == &"" or String(data.role).begins_with(PropBase.ROLE_WAKES)


## As the world is built: `body`, the prop of `slot` (past every slot so far), stands in `world` with no
## id. Its birth is counted once the world is shown (`rest_all`).
func stand(world: Node2D, slot: int, body: Node2D) -> void:
	var prop := body as Actor
	if prop == null:
		return
	prop.stand_aside()
	world.add_child(prop)
	slots.append(slot)
	births.append(0)
	_bodies[slot] = prop


## The world is shown, so every prop `stand` stood is set up: each has a birth counted, in order, and
## rests out of the tree.
func rest_all(actors: ActorsScript) -> void:
	for row in slots.size():
		births[row] = actors.reserve_birth()
		_bodies[slots[row]].rest()


## `body` went to rest with its id, its piece freed: it is looked at in its turn (`give_due`).
func rested(body: Actor) -> void:
	if body.prop != null and _may_keep_kind(body.prop):
		due.append(body.id)


## True while there is something to do at a tick's close.
func is_busy() -> bool:
	return waits or short or not due.is_empty()


## The next MOST_A_TICK props at rest looked at: each a layout placed, exactly as it was made, gives its
## actor id back. `may_go` says whether Flow still needs a body's id ((body: Actor) -> bool), `biome` what
## each room's layout places; `gone` hears each id given back, and its room, when one
## is handed ((id: int, room: int) -> void).
func give_due(contents: RoomContents, biome: BiomeWorld, combat: CombatScript, actors: ActorsScript, may_go: Callable, gone: Callable) -> void:
	var count: int = mini(due.size(), MOST_A_TICK)
	for n in count:
		var id: int = due[n]
		var body := actors.node_of(id) as Actor
		# One back in play since its piece was laid again keeps its id; so does another body that has it now.
		if body == null or body.prop == null or not actors.is_dormant(id) or not may_go.call(body):
			continue
		var slot: int = _slot_as_placed(body, contents, biome.room_places(body.room))
		if slot < 0 or not combat.is_untouched(id):
			continue
		if gone.is_valid():
			gone.call(id, body.room)
		var row: int = slots.bsearch(slot)
		contents.bodies[slot] = null
		slots.insert(row, slot)
		births.insert(row, body.give_up_id())
		_bodies[slot] = body
	due = due.slice(count)


## The slot of `body`, a prop of its room's layout (`places`) exactly as it was made, or -1.
static func _slot_as_placed(body: Actor, contents: RoomContents, places: RoomPlaces) -> int:
	var slot: int = contents.bodies.find(body)
	if places == null or slot < 0 or contents.room_of(slot) != body.room:
		return -1
	var number: int = slot - contents.starts[body.room]
	return slot if may_keep(places, number) and _is_as_placed(body, places, number) else -1


## The props of the rooms `laying` says are laid take the lowest free ids, in the order of the slots: all
## of a room's where one of the first `count` of `points` (the party's places) is within AT_ONCE of it, else
## `most` of them, the rest waiting (`waits`). They never take the last ids (SPARE_NEAR, SPARE): what is
## left out so comes in once ids are free again (`short`).
func take_laid(contents: RoomContents, laying: PieceLaying, actors: ActorsScript, points: PackedVector2Array, count: int, most: int) -> void:
	waits = false
	short = false
	if slots.is_empty():
		return
	for room in contents.starts.size():
		if not laying.is_laid(room):
			continue
		var row: int = slots.bsearch(contents.starts[room])
		var end: int = contents.end_of(room)
		if row >= slots.size() or slots[row] >= end:
			continue
		var at_once: bool = laying.is_within(room, points, count, AT_ONCE)
		var most_open: int = ActorsScript.ACTORS - (SPARE_NEAR if at_once else SPARE)
		while row < slots.size() and slots[row] < end:
			if actors.open_count() >= most_open:
				short = true
				break
			if not at_once:
				if most <= 0:
					waits = true
					break
				most -= 1
			_take(row, contents)


## True while a prop of a laid room within AT_ONCE of `at` is still to take an id: a move there waits.
func waits_near(at: Vector2, contents: RoomContents, laying: PieceLaying) -> bool:
	if not waits:
		return false
	var points := PackedVector2Array([at])
	for room in contents.starts.size():
		if laying.is_laid(room) and laying.is_within(room, points, 1, AT_ONCE):
			var row: int = slots.bsearch(contents.starts[room])
			if row < slots.size() and slots[row] < contents.end_of(room):
				return true
	return false


## The prop of row `row` back in play.
func _take(row: int, contents: RoomContents) -> void:
	var slot: int = slots[row]
	var birth: int = births[row]
	var body: Actor = _bodies[slot]
	slots.remove_at(row)
	births.remove_at(row)
	_bodies.erase(slot)
	body.take_id(birth)
	contents.put(slot, body)


## After a restore gave the rows back: each has its node, the one that stood there when it is the prop the
## layout says, else a new one stood in `world`; the rest are freed. `biome` lays the rooms (none: no row).
func rebuild(world: Node2D, contents: RoomContents, biome: BiomeWorld) -> void:
	var had: Dictionary[int, Actor] = _bodies.duplicate()
	_bodies.clear()
	for slot: int in slots:
		var room: int = contents.room_of(slot)
		var places: RoomPlaces = biome.room_places(room)
		var number: int = slot - contents.starts[room]
		var body: Actor = had.get(slot)
		if body != null and body.rest_parent() == world and _is_same(body, places, number):
			had.erase(slot)
		else:
			body = RoomContents.make_placed(places, number) as Actor
			body.stand_aside()
			world.add_child(body)
			body.rest()
		_bodies[slot] = body
	for body: Actor in had.values():
		body.free()


## True when the prop of `slot` rests here with no id.
func has(slot: int) -> bool:
	var row: int = slots.bsearch(slot)
	return row < slots.size() and slots[row] == slot


## The prop of `slot` is here no more (a saved run's, that is not as it was placed: `KeptProps`), freed, as its
## world is swapped in: outside the tick's steps or on the main thread.
func drop(slot: int) -> void:
	if TreeLater.held():
		push_error("FarProps: a prop freed in the tick's steps outside Flow._swap_world (perf plan change 4).")
	if not has(slot):
		return
	var row: int = slots.bsearch(slot)
	slots.remove_at(row)
	births.remove_at(row)
	_bodies[slot].free()
	_bodies.erase(slot)


## The world they stood in goes.
func clear() -> void:
	slots.clear()
	births.clear()
	due.clear()
	waits = false
	short = false
	_free_bodies()


## The prop kept for `slot`, resting out of the tree, or null.
func body_of(slot: int) -> Actor:
	return _bodies.get(slot)


## Whether `body`, kept with no id (so in no system, and changed by nothing), was made as placement `number` of
## `places` is.
static func _is_same(body: Actor, places: RoomPlaces, number: int) -> bool:
	return body.prop == places.placed[number] and body.local_place() == places.placed_at[number] and (body.state_triggers == null or body.state_triggers.is_as_started(places.starts_in(number)))


## Whether `body` is placement `number` of `places` as it was made: what it is, where it stands and all it
## holds itself.
static func _is_as_placed(body: Actor, places: RoomPlaces, number: int) -> bool:
	return body.prop == places.placed[number] and body.local_place() == places.placed_at[number] and body.is_as_made(places.starts_in(number))


func _free_bodies() -> void:
	for body: Actor in _bodies.values():
		if is_instance_valid(body):
			body.free()
	_bodies.clear()
