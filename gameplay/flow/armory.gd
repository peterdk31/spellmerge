class_name Armory
extends RefCounted
## The hub's Armory (run loop RL8, docs/milestones/run-loop.md, "The start: the Armory"): a row of
## stands, a starter build on each (`StarterBuild`, content/starter_builds), and each seat's pick for
## the next run. Flow's state (it holds one); its picks are hashed and snapshotted.
##
## - **The stands** are the hub's props of ROLE_STAND (`PropBase.role`, content/props/armory_stand),
##   read by what they are, never by id: left to right (a tie top to bottom) they hold the builds in
##   the Armory's order (`StarterBuild.all_of`: the first is the default). A seat's driven standing
##   wizard is at a stand while its feet are in the stand's area (`HubRules.area_at`); told as it
##   changes (`armory_near_changed`), the stands and their builds as the hub is laid out
##   (`armory_shown`).
## - **A pick** (`pick`, the command `starter_pick_requested`): only in the hub, only for a wizard at
##   that build's stand; a seat may change it any time there, nobody waits for it (`starter_picked`).
## - **Kept across a restart** (`begin`, `kept`): the pick rides in each seat's hub loadout
##   (`PlayerLoadout.starter`), so a hub begun anew (after a run, or for a machine joining) has it
##   back from the frames service's party; a run begun reads it from the build each seat took along.
## - **The run's start** (`party`): each seat's build (its pick, else the default) as its staffs, hands
##   and bag (`StarterBuild.loadout`), never its id alone, so a recording carries the build itself.
##   Nothing is rolled.

const EventsScript := preload("res://core/events/events.gd")
const PlayerScript := preload("res://gameplay/player/player.gd")

## What a prop is to the Armory (`PropBase.role`).
const ROLE_STAND: StringName = &"armory_stand"
const SEATS: int = 4

## Not state: what was last told (only drawn or heard outside the simulation), so a game whose state a
## snapshot replaced tells it again (`tell_all`).
## `_set`: the registry's builds in the Armory's order, read once (content never changes in a game).
const DERIVED: Array[StringName] = [&"_near_sent", &"_near_at_sent", &"_picked_sent", &"_shown_places", &"_shown_builds", &"_set", &"_set_of"]

## By seat: the id of the build it picked (`&""`: none).
var picks: Array[StringName] = [&"", &"", &"", &""]
var _near_sent: Array[StringName] = [&"", &"", &"", &""]
var _near_at_sent: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _picked_sent: Array[StringName] = [&"", &"", &"", &""]
var _shown_places: PackedVector2Array = PackedVector2Array()
var _shown_builds: Array[StringName] = []
var _set: Array[StarterBuild] = []
var _set_of: Node = null


## A run (or the hub) begins with `party` (null: none): each seat's pick is the one its loadout
## carries, when the registry knows that build; a seat with none has none. Everything is told again.
func begin(party: PartyLoadout, content_registry: Node) -> void:
	for seat in SEATS:
		var loadout: PlayerLoadout = party.of(seat) if party != null else null
		var build: StringName = loadout.starter() if loadout != null else &""
		picks[seat] = build if build_of(content_registry, build) != null else &""
	_forget_told()


## The build `build` of `content_registry`, or null (none, or not a build).
static func build_of(content_registry: Node, build: StringName) -> StarterBuild:
	if content_registry == null or build == &"":
		return null
	return content_registry.call(&"get_resource", StarterBuild.FOLDER, build) as StarterBuild


## The set's first build (the default), or null with none.
func default_of(content_registry: Node) -> StarterBuild:
	var all: Array[StarterBuild] = builds_of(content_registry)
	return all[0] if not all.is_empty() else null


## The builds of `content_registry` in the Armory's order (`StarterBuild.all_of`), read once.
func builds_of(content_registry: Node) -> Array[StarterBuild]:
	if _set_of != content_registry or (_set.is_empty() and content_registry != null):
		_set_of = content_registry
		_set = StarterBuild.all_of(content_registry)
	return _set


## The build seat `seat` starts a run with: its pick, else the default (null: no build at all).
func build_for(seat: int, content_registry: Node) -> StarterBuild:
	var picked: StarterBuild = build_of(content_registry, picks[seat]) if seat >= 0 and seat < SEATS else null
	return picked if picked != null else default_of(content_registry)


## What a run's start takes along for `seats` (each a seat with a wizard): each one's build as its
## staffs, hands and bag, and the build as its pick. A seat with no build at all takes nothing (its
## mode's staffs).
func party(seats: Array[int], content_registry: Node) -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat: int in seats:
		var build: StarterBuild = build_for(seat, content_registry)
		if build != null:
			out.put(seat, build.loadout(content_registry))
	return out


## The picks alone, as each seat's loadout (`PlayerLoadout.only_starter`): what a restart to the hub
## gives back from a run. Seats with no pick take nothing.
func kept() -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat in SEATS:
		if picks[seat] != &"":
			var loadout := PlayerLoadout.new()
			loadout.set_starter(picks[seat])
			out.put(seat, loadout)
	return out


## True when some seat has a pick (a run started from the Armory, or a hub where one was made).
func any_pick() -> bool:
	for seat in SEATS:
		if picks[seat] != &"":
			return true
	return false


## Seat `seat` took `build` (a joiner's default in a run): kept as its pick, and told.
func take(seat: int, build: StringName, events: EventsScript) -> void:
	if seat < 0 or seat >= SEATS:
		return
	picks[seat] = build
	_tell_pick(seat, events)


## The command `starter_pick_requested`: seat `seat`'s `wizard` takes `build` while it stands at that
## build's stand among `contents` (in the hub only: `in_hub`). False, and nothing changes, otherwise.
func pick(seat: int, build: StringName, wizard: Node2D, in_hub: bool, contents: RoomContents, content_registry: Node, events: EventsScript) -> bool:
	if not in_hub or seat < 0 or seat >= SEATS or wizard == null or not is_instance_valid(wizard):
		return false
	if build_of(content_registry, build) == null or _build_at(Actor.local_place_of(wizard), contents, content_registry) != build:
		return false
	take(seat, build, events)
	return true


## Count each seat's wizard among `party` at the stands of `contents` while `in_hub`, and tell what
## changed (the stands as they stand, each seat's stand in reach).
func count(in_hub: bool, party: Array[Node2D], contents: RoomContents, content_registry: Node, events: EventsScript) -> void:
	if events == null:
		return
	var places := PackedVector2Array()
	var builds: Array[StringName] = []
	if in_hub:
		_stands(contents, content_registry, places, builds)
	if places != _shown_places or builds != _shown_builds:
		_shown_places = places
		_shown_builds = builds
		events.armory_shown.emit(places.duplicate(), builds.duplicate())
	var near: Array[StringName] = [&"", &"", &"", &""]
	var near_at := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	if in_hub and not builds.is_empty():
		for wizard: Node2D in party:
			if not is_instance_valid(wizard):
				continue
			var controller: PlayerScript = PlayerScript.of(wizard)
			var seat: int = controller.seat if controller != null else -1
			if seat < 0 or seat >= SEATS:
				continue
			var at: int = _stand_at(Actor.local_place_of(wizard), contents)
			if at >= 0 and at < builds.size():
				near[seat] = builds[at]
				near_at[seat] = places[at]
	for seat in SEATS:
		if near[seat] != _near_sent[seat] or near_at[seat] != _near_at_sent[seat]:
			_near_sent[seat] = near[seat]
			_near_at_sent[seat] = near_at[seat]
			events.armory_near_changed.emit(seat, near[seat], near_at[seat])
		_tell_pick(seat, events)


## Everything is told again at the next count (a snapshot replaced the state, a hub begun).
func tell_all() -> void:
	_forget_told()


func _forget_told() -> void:
	# Told from nothing: every seat's reach and pick, the stands (an empty row stays untold).
	_near_sent = [&"", &"", &"", &""]
	_near_at_sent = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	_picked_sent = [&"\n", &"\n", &"\n", &"\n"]
	_shown_places = PackedVector2Array()
	_shown_builds = []


func _tell_pick(seat: int, events: EventsScript) -> void:
	if events != null and picks[seat] != _picked_sent[seat]:
		_picked_sent[seat] = picks[seat]
		events.starter_picked.emit(seat, picks[seat])


## The stands of `contents` left to right (a tie top to bottom), each with the build it holds: its
## foot in `places`, its build's id in `builds` (stands past the last build hold none, and are left out).
func _stands(contents: RoomContents, content_registry: Node, places: PackedVector2Array, builds: Array[StringName]) -> void:
	var all: Array[StarterBuild] = builds_of(content_registry)
	var stands: Array[Node2D] = _sorted_stands(contents)
	for at in mini(stands.size(), all.size()):
		places.append(Actor.local_place_of(stands[at]))
		builds.append(all[at].id)


## The props of ROLE_STAND among `contents`, left to right, a tie top to bottom.
static func _sorted_stands(contents: RoomContents) -> Array[Node2D]:
	var stands: Array[Node2D] = []
	if contents == null:
		return stands
	stands.assign(contents.with_role(ROLE_STAND))
	stands.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		var pa: Vector2 = Actor.local_place_of(a)
		var pb: Vector2 = Actor.local_place_of(b)
		return pa.x < pb.x or (pa.x == pb.x and pa.y < pb.y))
	return stands


## The index (in `_sorted_stands`) of the stand whose area holds `point`, or -1.
static func _stand_at(point: Vector2, contents: RoomContents) -> int:
	var stands: Array[Node2D] = _sorted_stands(contents)
	for at in stands.size():
		var stand := stands[at] as Actor
		if stand != null and HubRules.area_at(stand.prop, Actor.local_place_of(stand)).has_point(point):
			return at
	return -1


## The build of the stand whose area holds `point` (`&""`: none).
func _build_at(point: Vector2, contents: RoomContents, content_registry: Node) -> StringName:
	var at: int = _stand_at(point, contents)
	var all: Array[StarterBuild] = builds_of(content_registry)
	return all[at].id if at >= 0 and at < all.size() else &""
