class_name RoomContents
extends RefCounted
## The bodies a room stands (props W8c, docs/milestones/props.md, "W8c: a room foundation"): one a
## placement of its layout (`RoomPlaces.placed`, in the tree's order), made from the placement's
## data by its class (`make_body`: a prop through `PropBody`, an enemy from its scene), so a new kind
## of placed thing is a branch here and nothing in Flow. It keeps them standing (a slot a
## placement, null once its body went, forgotten in the tick it goes) and answers by kind and role.
##
## A room's zone named for a prop role is a place for
## the registry's prop of that role (`stand`): the first by id stands with its feet at the zone's
## middle, after the placements. So such a prop is found by folder, never named by the
## room's scene: deleting its folder leaves the zone empty and the room whole.
## Flow's state (it holds one), stepped by Flow.

const TickScript := preload("res://core/sim/tick.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PROP_FOLDER: StringName = &"props"
const LOOK_AGAIN: int = -1

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"bodies"]
## Not state: what was wrong with the room's laying, for Flow to tell (`problems`), and the slots
## whose bodies are in play (`_in_play`, worked out again as `_in_play_for` changes, `_slots` counting the
## slots cleared; `_gone_for`: the goings they were last looked through for).
const DERIVED: Array[StringName] = [&"problems", &"_in_play", &"_in_play_for", &"_slots", &"_gone_for"]

## The bodies standing, a slot a placement in `RoomPlaces.placed`'s order (null: none or it went).
## A far prop with no actor id (`FarProps`) is null here too, until it has one again.
var bodies: Array[Node] = []
## The slot of each room's first placement, by room, in the order they stood (`stand_more`): a slot is
## then a room and a number in its layout (`room_of`), however a far prop is named.
var starts: PackedInt32Array = PackedInt32Array()
## The wizards in play: what the enemies a room places itself (a boss on its roof) count their health for, as one of
## a room's fight does (`EnemyBase.health_per_player`).
var players: int = 1
## What was wrong as the room was laid (`stand`): a body whose footprint reaches over a hole (hub
## rework HR-H2), one line each.
var problems: PackedStringArray = PackedStringArray()
## The slots whose bodies are in play (not dormant), lowest first: a tick walks these, never every body
## of the world (the performance pass of 2026-12-13). A dormant body rests out of play: nothing steps
## or strikes it, and one that goes anyway (its id closed as it is freed or leaves play) is a change of
## the table's dormancy, so it is forgotten at the next step. Worked out again whenever the actor
## table's dormancy changes, the slots change (`_slots`), or after a restore (the table counts a restore
## as a change): `_in_play_for` holds the counts it was worked out for.
var _in_play: PackedInt32Array = PackedInt32Array()
var _in_play_for: PackedInt64Array = PackedInt64Array([-1, -1, -1])
var _slots: int = 0
## The actor table's count of ids closed and bodies dying (`Actors.goings`) as the bodies in play were
## last looked through: while it holds, none of them went. LOOK_AGAIN while one of them has no open id
## to be counted by.
var _gone_for: int = LOOK_AGAIN


## A new body for the placed data `data` (not yet in the tree; its position is the caller's): a
## prop's (`PropBody.make`) or an enemy's scene (an `elite`'s own, where it has one) with its data; null, with a warning, for data of a
## class nothing makes.
static func make_body(data: Resource, elite: bool = false) -> Node2D:
	if is_item(data):
		# An item lies on the ground, no body (items I6): the Items area lays it (`room_items_placed`).
		return null
	if data is PropBase:
		return PropBody.make(data as PropBase)
	if data is EnemyBase:
		var enemy := data as EnemyBase
		var scene: PackedScene = enemy.elite_scene if elite and enemy.elite_scene != null else enemy.scene
		var node: Node = scene.instantiate() if scene != null else null
		var body := node as Actor
		if body == null:
			push_warning("RoomContents: the enemy '%s' has no actor scene, so it is not stood." % enemy.id)
			if node != null:
				node.free()
			return null
		body.data = enemy
		return body
	push_warning("RoomContents: nothing makes a body of %s." % data)
	return null


## True when the placed data `data` is an item (`ItemKinds.stack_of`): no body stands for it.
static func is_item(data: Resource) -> bool:
	return ItemKinds.kind_of(data) != &""


## The items `places` places (data `is_item`) and where each lies, in order: [Array[Resource],
## PackedVector2Array].
static func items_of(places: RoomPlaces) -> Array:
	var items: Array[Resource] = []
	var at := PackedVector2Array()
	for i in places.placed.size():
		if is_item(places.placed[i]):
			items.append(places.placed[i])
			at.append(places.placed_at[i])
	return [items, at]


## Stand a body for every placement of `places` in `world` (one not yet in the tree, or one that
## is), in order, then the props of `registry` its role zones place (`stand_in_role_zones`).
func stand(world: Node2D, places: RoomPlaces, registry: RegistryScript) -> void:
	clear()
	stand_more(world, places, registry)


## As `stand`, keeping what stands already (a biome's every room, one after another: connected
## biomes CB3). With `enemies` false the placed enemies are left for later (a biome's later room:
## they stand as the room is entered, `stand_enemies`; connected biomes CB8), each its slot empty.
## With `far` the props it may keep stand aside with no actor id until their room is laid.
func stand_more(world: Node2D, places: RoomPlaces, registry: RegistryScript, enemies: bool = true, far: FarProps = null) -> void:
	starts.append(bodies.size())
	for i in places.placed.size():
		if far != null and FarProps.may_keep(places, i):
			far.stand(world, bodies.size(), make_placed(places, i))
			bodies.append(null)
			continue
		bodies.append(_stand(world, places, i) if enemies or not places.placed[i] is EnemyBase else null)
	stand_in_role_zones(world, places, registry)


## Stand the placed enemies of `places` in `world` now (a biome's room entered, its other placements
## stood with the world: `stand_more`), each in a slot of its own; the bodies stood.
func stand_enemies(world: Node2D, places: RoomPlaces, services: ActorServices = null) -> Array[Node]:
	var stood: Array[Node] = []
	for i in places.placed.size():
		if places.placed[i] is EnemyBase:
			var body: Node = _stand(world, places, i, services)
			bodies.append(body)
			if body != null:
				stood.append(body)
	return stood


## Stand the prop `data` in `world` with its feet at `at` (whole pixels), in a slot of its own (a run's
## prop, MP8: the folk's cage, `RunProps`); its ground checked against `places`' holes. In the tick's
## steps `services` hands it the events and the actor table (as `stand_enemies`). With `spawn` it spawns
## in in that style. The body, or null when none could be made.
func stand_prop(world: Node2D, data: PropBase, at: Vector2, places: RoomPlaces = null, services: ActorServices = null, spawn: SpawnStyle = null) -> Node:
	var body: Node2D = make_body(data)
	if body == null:
		return null
	body.position = at.floor()
	if spawn != null:
		(body as Actor).spawn(spawn.seconds, spawn.id)
	_enter(world, body, services)
	if places != null:
		_check_ground(body, places)
	bodies.append(body)
	return body


## For each zone of `places` named for the role of a prop of `registry` (`PropBase.role`), stand
## that role's first prop by id in `world`, its feet at the zone's middle (whole pixels), after the
## placements' bodies (`stand` calls it). A zone no prop's role names stands nothing.
func stand_in_role_zones(world: Node2D, places: RoomPlaces, registry: RegistryScript) -> void:
	if registry == null:
		return
	for at in places.zone_names.size():
		var data: PropBase = first_of_role(registry, places.zone_names[at])
		if data == null:
			continue
		var body: Node2D = make_body(data)
		if body == null:
			continue
		body.position = places.zone_rects[at].get_center().floor()
		_enter(world, body)
		_check_ground(body, places)
		bodies.append(body)


## The prop of `registry` of the role `role` with the least id (null for none, or no role).
static func first_of_role(registry: RegistryScript, role: StringName) -> PropBase:
	var found: PropBase = null
	if role == &"":
		return found
	for resource: Resource in registry.get_all(PROP_FOLDER):
		var data := resource as PropBase
		if data != null and data.role == role and data.scene != null and (found == null or String(data.id) < String(found.id)):
			found = data
	return found


## `count` wizards are in play now: every placed enemy standing counts them again, as do those still to come; with
## `as_laid` one standing never counts more than it was laid for.
func count_players(count: int, as_laid: bool = false) -> void:
	players = count
	for body in bodies:
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and actor.data != null:
			actor.count_players(mini(count, actor.laid_for) if as_laid else count)


## The bodies standing whose data is of class `kind`, in order.
func of_kind(kind: Script) -> Array[Node]:
	var found: Array[Node] = []
	for body in bodies:
		if body != null and is_instance_valid(body) and is_instance_of(_data_of(body), kind):
			found.append(body)
	return found


## Whether a foe the layout of room `room` placed still stands in it: none to practise on (`EnemyBase.for_practice`), and
## none a player drives.
func has_foe_in(room: int) -> bool:
	for body: Node in bodies:
		var actor := body as Actor if is_instance_valid(body) else null
		if actor == null or actor.room != room or actor.is_dying() or (actor.controller != null and actor.controller.seat >= 0):
			continue
		var foe := actor.data as EnemyBase
		if foe != null and not foe.for_practice:
			return true
	return false


## The props standing whose `PropBase.role` is `role`, in order: each an `Actor` (the caller casts).
## An array of the engine's type: a step fills it, and a body in the tree is not put into an array
## typed by a script from the tick's thread (the typed check asks the node its script, which the
## engine refuses there: perf plan T4-11e, core/sim/README.md, "The tick's thread").
func with_role(role: StringName) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for body in bodies:
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and actor.prop != null and actor.prop.role == role:
			found.append(actor)
	return found


## The first prop standing of role `role`, or null. It fills no array, so a step may ask each tick.
func first_with_role(role: StringName) -> Actor:
	for body in bodies:
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and actor.prop != null and actor.prop.role == role:
			return actor
	return null


## The props standing that keep a hub place (`PropBase.place`, meta progression MP6), in order: each
## an `Actor` (the caller casts), an engine-typed array as `with_role`'s.
func with_place() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for body in bodies:
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and actor.prop != null and actor.prop.place != &"":
			found.append(actor)
	return found


## The slot of `body` emptied (it died: a dummy).
func forget(body: Node) -> void:
	var at: int = bodies.find(body)
	if at >= 0:
		bodies[at] = null


## Slot `slot` holds `body`, back in play, from now on (a far prop that took an actor id: `FarProps`).
func put(slot: int, body: Node) -> void:
	bodies[slot] = body
	_slots += 1


## Slot `slot`, placement `number` of `places`, holds a body of its own in state `state` from now on, or none
## with "" (a saved run's: `KeptProps`), as its world is swapped in: outside the tick's steps or on the main thread.
func stand_changed(world: Node2D, places: RoomPlaces, number: int, slot: int, state: StringName) -> void:
	if TreeLater.held():
		push_error("RoomContents: a prop swapped in the tick's steps outside Flow._swap_world (perf plan change 4).")
	if bodies[slot] != null and is_instance_valid(bodies[slot]):
		var old: Node = bodies[slot]
		if old.get_parent() != null:
			old.get_parent().remove_child(old)
		old.free()
	var body: Node2D = make_placed(places, number) if state != &"" else null
	put(slot, body)
	if body != null:
		PropBody.start_in(body as Actor, state)
		_enter(world, body)


## The room slot `slot` is a placement of, by `starts`; a slot past a room's placements (a role's zone, a
## body stood later) counts to that room too, with a number its layout has not.
func room_of(slot: int) -> int:
	return starts.bsearch(slot, false) - 1


## The slots of room `room` run from `starts[room]` to this one.
func end_of(room: int) -> int:
	return starts[room + 1] if room + 1 < starts.size() else bodies.size()


## Bodies that went (freed, or dying: freed at the frame's end) are forgotten, their slots kept, so
## the state never points at a freed body. With `actors` (the actor table), only the bodies in play
## are looked at (`_in_play`), and only when an id closed or a body died since (`Actors.goings`):
## with nothing gone a tick asks no body. Without, every one.
func forget_gone(actors: ActorsScript = null) -> void:
	if actors == null:
		for i in bodies.size():
			_forget_if_gone(i)
		return
	if _in_play_for[0] != actors.dormancy_changes or _in_play_for[1] != bodies.size() or _in_play_for[2] != _slots:
		_in_play_for[0] = actors.dormancy_changes
		_in_play_for[1] = bodies.size()
		_in_play_for[2] = _slots
		_in_play.resize(0)
		for i in bodies.size():
			_forget_if_gone(i)
			var actor := bodies[i] as Actor
			if bodies[i] != null and not (actor != null and actor.id != ActorsScript.NONE and actors.is_dormant(actor.id)):
				_in_play.append(i)
		_gone_for = _looked_through(actors)
		return
	if _gone_for == actors.goings and _gone_for != LOOK_AGAIN:
		return
	for i: int in _in_play:
		_forget_if_gone(i)
	_gone_for = _looked_through(actors)


## `_gone_for` after the bodies in play were looked through: the table's count, or LOOK_AGAIN while one
## of them has no open id (its going is counted by nothing: it is asked each time).
func _looked_through(actors: ActorsScript) -> int:
	for i: int in _in_play:
		if bodies[i] == null:
			continue
		var actor := bodies[i] as Actor
		if actor == null or not actors.is_open(actor.id):
			return LOOK_AGAIN
	return actors.goings


## Slot `i`'s body forgotten when it went.
func _forget_if_gone(i: int) -> void:
	var body: Node = bodies[i]
	if body != null and (not is_instance_valid(body) or (body is Actor and (body as Actor).is_dying())):
		bodies[i] = null


## Nothing stands (the world they stood in goes with them).
func clear() -> void:
	bodies.clear()
	starts.clear()
	problems.clear()
	_slots += 1


## The body of placement `i` of `places`, at its place and in the state it starts in, not yet in the
## tree (null: none is made of it).
static func make_placed(places: RoomPlaces, i: int) -> Node2D:
	var body: Node2D = make_body(places.placed[i])
	if body != null:
		body.position = places.placed_at[i]
		PropBody.start_in(body as Actor, places.starts_in(i))
	return body


func _stand(world: Node2D, places: RoomPlaces, i: int, services: ActorServices = null) -> Node:
	var body: Node2D = make_placed(places, i)
	if body == null:
		return null
	(body as Actor).lay_for(players)
	_come_in(body as Actor, places.placed[i] as EnemyBase)
	_enter(world, body, services)
	_check_ground(body, places)
	return body


## A boss placed by its room does not stand with the world, which waits behind its loading screen: it stands
## on the game's next tick, so its bar and its intro come then (`BossEntrances`), or by its entrance.
static func _come_in(body: Actor, data: EnemyBase) -> void:
	if data == null or not data.boss:
		return
	if data.entrance != null:
		body.wait_to_enter(data.entrance)
	else:
		body.spawn(TickScript.DT, &"")


## `body` (an Actor: every body `make_body` makes is one) in play in `world`: at once; in the tick's
## steps its node joins the world after them (`Actor.enter_play`, perf plan change 4).
static func _enter(world: Node2D, body: Node2D, services: ActorServices = null) -> void:
	(body as Actor).enter_play(world, services)


## A body stood whose footprint reaches over a hole of `places` is a problem (hub rework HR-H2): it is
## kept in `problems` (Flow tells it) and the body stands as placed.
func _check_ground(body: Node2D, places: RoomPlaces) -> void:
	var actor := body as Actor
	if actor == null or actor.footprint == null or places.holes.is_empty():
		return
	var hole: Rect2 = places.hole_under(actor.footprint.rect_at(Actor.local_place_of(body)))
	if hole.has_area():
		problems.append("%s at %s stands over the hole %s: move it onto the ground." % [body.name, Actor.local_place_of(body), hole])


## What a standing body was made from: a prop's data, else an enemy's.
static func _data_of(body: Node) -> Resource:
	var actor := body as Actor
	if actor == null:
		return null
	return actor.prop if actor.prop != null else actor.data
