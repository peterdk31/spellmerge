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
##   Flow then has the wizard wear the build at once (`worn`, `Inventory.wear_loadout`), so the hub
##   shows exactly what the run will start with (the owner, 2026-12-04).
## - **Kept across a restart** (`begin`, `kept`): the pick rides in each seat's loadout
##   (`PlayerLoadout.starter`), so a hub begun anew (after a run, or for a machine joining) has it
##   back from the frames service's party; after a run each picked seat gets a fresh copy of its build
##   (`kept`), nothing of the run; a run begun reads it from the loadout each seat took along.
## - **Worn in the hub** (`worn`): every seat's wizard wears its pick's build, or the default with no
##   pick, from the hub's start (the owner, 2026-12-04), so what it holds there is what it takes along.
## - **The run's start** (`party`): each seat takes its wizard as it stands in the hub, the build it
##   wears with all it changed and gathered there (the cheat code's too; the owner, 2026-12-04: "Carry
##   everything"); a seat with no wizard's loadout the default build (`StarterBuild.loadout`). Always
##   the loadout itself, never an id, so a recording carries it. Nothing is rolled.
## - **Its ranks** (`ranks`; meta progression MP11, the owner, 2026-12-15: "More cards to the starter
##   builds at the armory"): every build is worn with its first `ranks` rank cards in its bag
##   (`StarterBuild.loadout`), the count the meta rules (`StarterSection`, the `starter` section of
##   `Sim.meta_ruling`) as a run or the hub begins (`begin`). A rank built in the hub (`ranks_built`,
##   Flow hearing `meta_built`) raises it at once and hands each wizard there the new rank cards of the
##   build it wears (`rank_cards_between`), so what it holds is what the run starts with; a run from the
##   circle takes the same count from the meta the hub holds then, and the party carries the cards.

const EventsScript := preload("res://core/events/events.gd")
const PlayerScript := preload("res://gameplay/player/player.gd")

## What a prop is to the Armory (`PropBase.role`).
const ROLE_STAND: StringName = &"armory_stand"
const SEATS: int = 4

## Not state: what was last told (only drawn or heard outside the simulation), so a game whose state a
## snapshot replaced tells it again (`tell_all`).
## `_set`: the registry's builds in the Armory's order, read once (content never changes in a game).
## `_told`: false until the stands and every seat's reach were told once since `begin` or a restore.
## The rest are a count's scratch, reused (no allocation a tick).
const DERIVED: Array[StringName] = [&"_near_sent", &"_near_at_sent", &"_picked_sent", &"_shown_places", &"_shown_builds", &"_set", &"_set_of", &"_told", &"_places", &"_builds", &"_stands_now"]

## By seat: the id of the build it picked (`&""`: none).
var picks: Array[StringName] = [&"", &"", &"", &""]
## True while the run under way began from the Armory (a party of builds): a seat joining it takes the
## default build.
var from_armory: bool = false
## How many of each build's rank cards the builds are worn with (the Armory's ranks built: the meta's
## `starter` section as the run began, and each rank built in the hub since).
var ranks: int = 0
var _near_sent: Array[StringName] = [&"", &"", &"", &""]
var _near_at_sent: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _picked_sent: Array[StringName] = [&"", &"", &"", &""]
var _shown_places: PackedVector2Array = PackedVector2Array()
var _shown_builds: Array[StringName] = []
var _set: Array[StarterBuild] = []
var _set_of: Node = null
var _told: bool = false
var _places: PackedVector2Array = PackedVector2Array()
var _builds: Array[StringName] = []
var _stands_now: Array[Node2D] = []


## A run (or the hub) begins with `party` (null: none): each seat's pick is the one its loadout
## carries, when the registry knows that build; a seat with none has none. `in_run`: a run, not the
## hub (it began from the Armory when its party takes something along). `rank_cards`: the rank cards the
## run's meta gives each build (`StarterSection.cards_of`). Everything is told again.
func begin(party: PartyLoadout, content_registry: Node, in_run: bool = false, rank_cards: int = 0) -> void:
	from_armory = in_run and party != null and not party.is_empty()
	ranks = maxi(rank_cards, 0)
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


## `build`'s loadout as the Armory dresses a seat in it: its staffs, hands and bag with its first `ranks`
## rank cards (`StarterBuild.loadout`). Null for no build.
func dressed(build: StarterBuild, content_registry: Node) -> PlayerLoadout:
	return build.loadout(content_registry, ranks) if build != null else null


## A rank of a hub entry was built (`meta_built`), giving each build `more` rank cards (its share,
## `StarterSection.cards_at`): the builds are worn with them from now on. Returns the count before, for
## `rank_cards_between` (the same count when it gives none).
func ranks_built(more: int) -> int:
	var before: int = ranks
	ranks += maxi(more, 0)
	return before


## The rank cards seat `seat`'s build (its pick's, else the default) has past `before` up to `ranks`:
## what a wizard wearing it is handed as ranks are built in the hub. Empty with no build.
func rank_cards_between(seat: int, before: int, content_registry: Node) -> Array[StringName]:
	var picked: StringName = picks[seat] if seat >= 0 and seat < SEATS else &""
	var build: StarterBuild = build_of(content_registry, picked)
	if build == null:
		build = default_of(content_registry)
	if build == null:
		return [] as Array[StringName]
	return build.rank_cards_of(ranks).slice(mini(maxi(before, 0), build.rank_cards.size()))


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


## What a run's start takes along for `seats` (each a seat with a wizard), from `in_hub` (each seat's
## wizard's loadout as it stands, `Flow._party_of`): each seat its own, as it stands (the build it
## wears, with what it changed and gathered in the hub; the owner, 2026-12-04), with its pick (none for
## the default); a seat missing from `in_hub` the build it would wear (`worn`), or nothing with no
## build at all (its mode's staffs).
func party(seats: Array[int], in_hub: PartyLoadout, content_registry: Node) -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat: int in seats:
		var held: PlayerLoadout = in_hub.of(seat) if in_hub != null else null
		if held == null:
			held = worn(seat, content_registry)
		if held != null:
			held.set_starter(picks[seat] if seat >= 0 and seat < SEATS else &"")
			out.put(seat, held)
	return out


## What seat `seat`'s wizard wears in the hub: its pick's build, else the default, as a fresh loadout
## (staffs, hands and bag with its rank cards, `dressed`) with its pick in it (none for the default); null
## with no build at all (the hub's own staffs).
func worn(seat: int, content_registry: Node) -> PlayerLoadout:
	var picked: StringName = picks[seat] if seat >= 0 and seat < SEATS else &""
	var build: StarterBuild = build_of(content_registry, picked)
	if build == null:
		picked = &""
		build = default_of(content_registry)
	if build == null:
		return null
	var loadout: PlayerLoadout = dressed(build, content_registry)
	loadout.set_starter(picked)
	return loadout


## What a restart to the hub gives back from a run: each picked seat a fresh copy of its build with
## its pick (`worn`), nothing of the run. Seats with no pick take nothing (the hub dresses them in the
## default).
func kept(content_registry: Node) -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat in SEATS:
		if picks[seat] != &"":
			out.put(seat, worn(seat, content_registry))
	return out


## Seat `seat` takes `build` as its pick (`&""`: none, a seat gone from the hub), and it is told.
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
## changed (the stands as they stand, each seat's stand in reach); out of the hub, none of either.
func count(in_hub: bool, party: Array[Node2D], contents: RoomContents, content_registry: Node, events: EventsScript) -> void:
	if events == null:
		return
	if not in_hub and _told and _shown_places.is_empty() and _none_near():
		# Out of the hub with nothing shown: nothing to count, nothing allocated.
		for seat in SEATS:
			_tell_pick(seat, events)
		return
	_places.clear()
	_builds.clear()
	_stands_now.clear()
	if in_hub:
		_stands(contents, content_registry)
	if not _told or _places != _shown_places or _builds != _shown_builds:
		_shown_places = _places.duplicate()
		_shown_builds = _builds.duplicate()
		events.armory_shown.emit(_places.duplicate(), _builds.duplicate())
	for seat in SEATS:
		var near: StringName = &""
		var near_at: Vector2 = Vector2.ZERO
		var wizard: Node2D = _wizard_of(party, seat) if not _builds.is_empty() else null
		if wizard != null and not _is_gone(wizard):
			var at: int = _stand_at(Actor.local_place_of(wizard))
			if at >= 0:
				near = _builds[at]
				near_at = _places[at]
		if not _told or near != _near_sent[seat] or near_at != _near_at_sent[seat]:
			_near_sent[seat] = near
			_near_at_sent[seat] = near_at
			events.armory_near_changed.emit(seat, near, near_at)
		_tell_pick(seat, events)
	_told = true


func _none_near() -> bool:
	for seat in SEATS:
		if _near_sent[seat] != &"":
			return false
	return true


## Everything is told again at the next count (a snapshot replaced the state, a hub begun).
func tell_all() -> void:
	_forget_told()


func _forget_told() -> void:
	_told = false
	_picked_sent = [&"\n", &"\n", &"\n", &"\n"]


## True for a wizard that is nowhere now (`Actor.is_gone`): it stands at nothing.
static func _is_gone(wizard: Node2D) -> bool:
	return wizard is Actor and (wizard as Actor).is_gone()


## Seat `seat`'s wizard among `party`, or null.
static func _wizard_of(party: Array[Node2D], seat: int) -> Node2D:
	for wizard: Node2D in party:
		if is_instance_valid(wizard):
			var controller: PlayerScript = PlayerScript.of(wizard)
			if controller != null and controller.seat == seat:
				return wizard
	return null


func _tell_pick(seat: int, events: EventsScript) -> void:
	if events != null and picks[seat] != _picked_sent[seat]:
		_picked_sent[seat] = picks[seat]
		events.starter_picked.emit(seat, picks[seat])


## The stands of `contents` left to right (a tie top to bottom), into the scratch: each stand's body
## (`_stands_now`), its foot (`_places`) and its build's id (`_builds`); stands past the last build hold
## none, and are left out.
func _stands(contents: RoomContents, content_registry: Node) -> void:
	var all: Array[StarterBuild] = builds_of(content_registry)
	_sorted_stands_into(contents, _stands_now)
	if _stands_now.size() > all.size():
		_stands_now.resize(all.size())
	for at in _stands_now.size():
		_places.append(Actor.local_place_of(_stands_now[at]))
		_builds.append(all[at].id)


## The props of ROLE_STAND among `contents`, left to right, a tie top to bottom (a new array).
static func _sorted_stands(contents: RoomContents) -> Array[Node2D]:
	var stands: Array[Node2D] = []
	_sorted_stands_into(contents, stands)
	return stands


static func _sorted_stands_into(contents: RoomContents, stands: Array[Node2D]) -> void:
	stands.clear()
	if contents == null:
		return
	for body: Node in contents.bodies:
		var actor := body as Actor if body != null and is_instance_valid(body) else null
		if actor != null and actor.prop != null and actor.prop.role == ROLE_STAND:
			stands.append(actor)
	stands.sort_custom(_left_of)


static func _left_of(a: Node2D, b: Node2D) -> bool:
	var pa: Vector2 = Actor.local_place_of(a)
	var pb: Vector2 = Actor.local_place_of(b)
	return pa.x < pb.x or (pa.x == pb.x and pa.y < pb.y)


## The index (in this count's `_stands_now`) of the stand whose area holds `point`, or -1.
func _stand_at(point: Vector2) -> int:
	for at in _stands_now.size():
		var stand := _stands_now[at] as Actor
		if stand != null and HubRules.area_at(stand.prop, _places[at]).has_point(point):
			return at
	return -1


## The build of the stand of `contents` whose area holds `point` (`&""`: none).
func _build_at(point: Vector2, contents: RoomContents, content_registry: Node) -> StringName:
	_places.clear()
	_builds.clear()
	_stands(contents, content_registry)
	var at: int = _stand_at(point)
	return _builds[at] if at >= 0 else &""
