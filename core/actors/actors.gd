extends Node
## The actor table (autoload `Actors`; actors G2, docs/milestones/M2-actors.md, "Core: the actor
## table and one caster number"): the one place an actor's id, team, look and seat are known, so
## core never infers them from a number. An actor is anything that acts: a wizard, an enemy. Its
## id (0 to ACTORS - 1) is the row every system keeps it in.
##
## - `open(team, ramp, seat)` gives a new actor the lowest free id (-1 when every id is taken),
##   `close(id)` frees it. The lowest free id first, so a run hands out the same ids every time.
## - `team_of` says whom it aims at (teams are for aim only, never for whether a hit lands),
##   `ramp_of` which colour ramp draws its spells (0-3 the hat colours, `RAMP_ENEMY` Blight),
##   `seat_of` which human drives it (0-3, or NONE).
## - `set_driver(id, team, seat)` is a controller change: a possession, or a controller going
##   home. A seat drives one actor at a time: giving a seat to an actor takes it from the actor
##   that held it, which is left with no seat (the newer driver wins). `actor_of_seat(seat)` is
##   the actor a seat drives now.
## - `set_home(id, seat)` names the seat whose own body an actor is (a wizard, from its home
##   controller), and `home_of_seat(seat)` finds it while the seat drives another actor or
##   another controller drives it (possess, G9); `shown_of_seat(seat)` is the body the seat's HUD
##   is about (items I8): the one it drives, else its home body.
## - `budget_of(id)` is whose share of the shared limits it spends: its seat's when a seat drives
##   it, else `SHARED`, the one budget every actor no seat drives shares.
## - `set_node(id, node)` and `node_of(id)` find the actor's node; only its instance id is kept,
##   so a freed node gives null.
## - `key_of(id)` is the actor's identity (online-ready N5): its id and its birth, the number of
##   opens in this run when it was opened, so an id handed out again is another identity, as a new
##   body is. It is what the simulation keeps for "that body" (a shot's homing target, what it hit,
##   a chain's last body, an AI's target), never an instance id, which differs between machines
##   and runs. The births count from 0 at each run's start (`begin_run`).
## - `set_touch_area(id, area)` gives an actor a box in room pixels that hears a body walk into it
##   (a prop in a state with a `touched` trigger, boss plan OB5: `PropStateTriggers`), and
##   `touching(centre, radius, out)` names the actors whose box a body's circle overlaps, lowest id
##   first (the walking body asks after its move, `Actor.move`). Closing an id takes its box away.
##
## - The body table (perf plan change 2, C1, docs/milestones/perf-plan.md): columns by actor id of
##   what the bodies' kernels will read, `places`, `velocities`, `radii` and `body_flags` (`FLAG_*`),
##   beside `teams()`. The body is their one writer (`write_row`, `Actor.write_row`). `places` is the
##   state of where each body stands (C6): a body is put somewhere only through it (`Actor.set_place`),
##   and its node's position is the view, set from it after every tick (`Actor.show_places`).
##   `velocities` is the state of its velocity (C6e: `Actor.velocity` is a property over it). `radii`
##   and `body_flags` follow the nodes (DERIVED). When they are current: see "The body table" in
##   core/actors/README.md.
##
## - The views' copy (perf plan T4-10c): `view` (core/actors/actors_view.gd) is what the drawn frame
##   reads of the table (Feel, the HUD, the frame's looks pass), never the table itself. Attached
##   (today) it is the table's own arrays; detached (`detach_view`, for the tick's thread) a copy the
##   tick's end fills (`hand_view`).
##
## - `stopped` says whose time stands still (`StoppedTime`: the Pocket Watch): the one answer every area
##   that steps asks.
##
## Packed arrays sized ACTORS, nothing allocated after start. An id outside the table or not
## open is safe everywhere: the questions answer NONE (`budget_of` SHARED, `node_of` null) and
## the changes do nothing. The bodies open their own ids (wizards, enemies that cast, the actor
## kit's actors); every system keys its arrays by them (actors G3).

## How many actors there can be at once: four seats and a crowd of 500+ enemies with room to
## spare (2026-10-30; kept by the owner, 2026-11-09). It is also the caster field of a spell
## tag (`SpellTag.CASTER_MASK` + 1, 10 bits). Every system sizes per-actor arrays by it; the
## largest is the spell runtime's per staff (ACTORS x 4 rows of a few arrays), a few hundred KB
## in all, allocated once at start.
const ACTORS: int = 1024
## Seats: the humans, 0 to 3.
const SEATS: int = 4
## The budget of every actor no seat drives (`budget_of`); 0-3 are the seats' own.
const SHARED: int = SEATS
## No actor, no seat, no team: the world.
const NONE: int = -1
## An id's state in the table (`_open`): open and in play, or open and dormant (`set_dormant`).
const OPEN: int = 1
const DORMANT: int = 2
## The teams. The world's (props W4, docs/milestones/props.md) is the props': nobody's foe, so
## nothing aims at it (`is_foe`), and every team is its foe, so its spells (a barrel's blast) go for
## everyone. Hits land on every team alike, the world's too.
const TEAM_WIZARDS: int = 0
const TEAM_ENEMIES: int = 1
const TEAM_WORLD: int = 2
## The enemy ramp (Blight); 0-3 are the four hat colours.
const RAMP_ENEMY: int = 4

## The body table's flags (`body_flags`): bits of one byte a row. FLAG_BODY: a body wrote the row
## (an open id with no body has none, so a kernel skips it); FLAG_DOWN: out of play to everything
## that asks (`Actor.is_down`: downed, falling or spawning in); FLAG_DYING: it died this tick
## (`Actor.is_dying`); FLAG_SPAWNING and FLAG_FALLING: the two downs a kernel tells apart (it does
## not walk while it spawns in; it is out of the move while it falls). FLAG_AIR: a jump has it in the
## air (`Actor.is_airborne`, its Mover's moves, the state): what core/spells asks before a body casts
## (a body in the air casts nothing until it lands; the owner, 2026-12-01). FLAG_BOSS: a boss's or a
## mini boss's body (its data's): nothing shuts it in (`CarrierBell`: it lifts a bell off itself).
const FLAG_BODY: int = 1
const FLAG_DOWN: int = 2
const FLAG_DYING: int = 4
const FLAG_SPAWNING: int = 8
const FLAG_FALLING: int = 16
const FLAG_AIR: int = 32
const FLAG_BOSS: int = 64

## Not state: services, caches and scratch, set up again (core/sim/README.md); the node of each id,
## kept by its instance id: a lookup from the id (`node_of`), set again by each body as it opens
## (equality only, never an identity: N5). The body table's radii and flags follow the bodies (C1):
## written by them, set again by each body after a restore (`Actor.rebuild_derived`), the rows of the
## ids not open emptied here (`rebuild_derived`).
## `view`: what the views read of the table (`ActorsView`), the table's arrays or a copy of them.
## `_live`: the ids in play (`open_ids`), worked out from `_open`.
## `openings`, `_opened_at`: a count of the openings and each id's number in it, for the close's views.
## `dormancy_changes`: a count of the changes to which ids are dormant, for the areas that follow them.
const DERIVED: Array[StringName] = [&"_node", &"radii", &"body_flags", &"shown", &"node_moved", &"parent_xforms", &"node_places_read", &"doors_watched", &"view", &"_live", &"dormancy_changes", &"goings", &"openings", &"_opened_at"]
## State, but not the table's to walk (perf plan C6): each open body's place is walked and saved as
## its body's (`Actor.state_position`, its `.position` in the hash and a snapshot), and taken back by
## it (`Actor.set_state_position`), and each one's velocity is its body's `velocity`, walked and
## saved as that member (C6e); a row of an id not open is empty (`rebuild_derived`).
const DERIVED_BY_BODY: Array[StringName] = [&"places", &"velocities"]

## Per id: 0 free, OPEN, or DORMANT (open, its body resting out of play: `set_dormant`).
var _open: PackedByteArray = PackedByteArray()
## The ids in play (OPEN, not DORMANT), lowest first: what `open_ids` hands out, kept as ids open,
## close and rest, so a loop over the bodies in play never walks the dormant ones (dormant pieces,
## gameplay/flow/README.md). Changed in place only: an attached view shares it.
var _live: PackedInt32Array = PackedInt32Array()
## Counts up whenever an id goes dormant or comes back (`set_dormant`), a dormant id closes, and after
## a restore or a clear: an area that keeps its own rows of the bodies in play (Combat's; Flow's
## `RoomContents`) follows the dormancy again when it changed, never walking the dormant rows
## meanwhile. Not state.
var dormancy_changes: int = 0
## Counts up whenever an id closes or its body's row says it is dying (`FLAG_DYING`): a list of bodies
## is looked through for the gone only when it changed (Flow's `RoomContents`). Not state.
var goings: int = 0
var _team: PackedInt32Array = PackedInt32Array()
## The team each actor is aimed at as (`aim_teams`): its own, or the world's while it is passed over (`set_passed_over`).
var _aim_team: PackedInt32Array = PackedInt32Array()
var _ramp: PackedInt32Array = PackedInt32Array()
var _seat: PackedInt32Array = PackedInt32Array()
## The node's instance id, 0 for none.
var _node: PackedInt64Array = PackedInt64Array()
## The actor each seat drives, or NONE.
var _seat_actor: PackedInt32Array = PackedInt32Array()
## Per actor: the seat whose own body it is, or NONE; per seat: its own body, or NONE.
var _home_seat: PackedInt32Array = PackedInt32Array()
var _seat_home: PackedInt32Array = PackedInt32Array()
## Seconds each actor is still held by a local stop (hit-stop in co-op, melee I7), and how many
## actors are held now, so a step with none held costs one comparison.
var _held: PackedFloat32Array = PackedFloat32Array()
var held_count: int = 0
## Each open id's birth (`key_of`): `_births` when it was opened; 0 for an id not open.
var _birth: PackedInt64Array = PackedInt64Array()
## How many births this run has counted: the next one less one.
var _births: int = 0
## The ids opened since the game began, and by which of them each id was (`opened_at`): the Tick reads
## them on either side of the tree's changes to see an id opened there (perf plan T4-11h), one opened
## with a birth of its own too. Not state: only compared within one tick's close.
var openings: int = 0
var _opened_at: PackedInt64Array = PackedInt64Array()
## Seconds of each actor's own steps until a plain hold (`hold` with `plain`) takes it again: its
## hold and its rest after it (online-ready N4; Feel kept it in real time before), so a stream of
## hits cannot keep one body held for ever. Spent by its steps, as its hold is (`spend_hold`), so
## it follows the game's time whoever steps the actor. And how many actors rest now.
var _rest: PackedFloat32Array = PackedFloat32Array()
var resting_count: int = 0
## Per actor, 1 while its body is still (props W2, docs/milestones/props.md): no controller drives
## it and it has no Mover, so nothing it does changes from tick to tick and the Tick never steps it
## (a prop; a possession gives it a driver, and it is stepped while that lasts). Set by the body when
## its id opens and whenever its driver changes (`set_still`); state, like its team. Read only.
var still: PackedByteArray = PackedByteArray()
## Per actor, 1 while the place it is in sleeps (connected biomes CB3, "Room life": nothing acts in
## that room or bridge, Flow's room life, `set_asleep`): the Tick does not step it and Combat counts
## none of its statuses down, the same on every machine, until the place wakes. State. Read only.
var asleep: PackedByteArray = PackedByteArray()
## No id below this is free: where `open` starts looking.
var _lowest_free: int = 0
var _count: int = 0
## One past the highest open id (0 when none is open): where `open_ids` stops looking.
var _high: int = 0
## The touch areas (`set_touch_area`): per actor its box's corners (nothing: both zero), and the ids
## that have one, lowest first, so a body walking asks only them (none: one comparison). Read only.
var _touch_low: PackedVector2Array = PackedVector2Array()
var _touch_high: PackedVector2Array = PackedVector2Array()
var touch_ids: PackedInt32Array = PackedInt32Array()
## The body table (C1; see the class doc): per actor id, where its body stands (its global
## position, room pixels), its velocity, its radius against the walls (`Actor.wall_radius`) and its
## `FLAG_*` bits. An id not open, or open with no body yet, has an empty row (zeros). The table's own
## arrays, for a kernel to read in place: read only. Written by the body's script alone
## (gameplay/actor/actor.gd): through `write_row`, or, for its place (`Actor.set_place`) and its
## velocity (`Actor.velocity`'s setter), straight into these arrays, an open id's only. `places` and
## `velocities` are the state (C6, C6e); the others follow the nodes.
var places: PackedVector2Array = PackedVector2Array()
var velocities: PackedVector2Array = PackedVector2Array()
## Whose time stands still now (core/actors/stopped_time.gd).
var stopped: StoppedTime = StoppedTime.new()
## Where each open body's node was last put (perf plan C6f, `Actor.show_places`): a node found
## elsewhere was moved past the table. The view's bookkeeping, not the game's state.
var shown: PackedVector2Array = PackedVector2Array()
## Per actor, 1 when its node's transform changed since `show_places` last showed it (the node's
## transform notification, `Actor._notification`): an asleep body is walked by `show_places` only
## then or when its row moved, so a node moved past the table is still put back (the 2026-12-14 still
## bodies pass). The view's bookkeeping, not the game's state.
var node_moved: PackedByteArray = PackedByteArray()
var radii: PackedFloat32Array = PackedFloat32Array()
var body_flags: PackedByteArray = PackedByteArray()
## Each open body's parent's global transform (perf plan change 4, T4-4): what its moves in the
## tick's steps place it under (`Actor.set_place`, `set_local_place`, `local_place`), so the steps
## read no node's transform. Kept by the body: as its id opens, after a restore, after every tick's
## steps (`Actor.show_places`) and whenever its node is set outside them. The view's bookkeeping, not
## the game's state: a body's parent stays put during the steps (the world is placed outside them).
var parent_xforms: Array[Transform2D] = []
## How many places were read from a node no open body is (`place_of`'s fallback, `node_place`):
## a plain body, tests' stand-ins alone. A real game reads none (tests/core/test_tick_nodes_game.gd),
## so the tick reads no node's place.
static var node_places_read: int = 0
## `SimDoors.watched` for this script's doors, kept here because they are hot: a static of the
## door's own class costs a tenth of another class's to test (core/sim/sim_doors.gd; perf plan
## T4-11f). Written by `SimDoors.watch` alone.
static var doors_watched: bool = false
## What the views read of the table (perf plan T4-10c, core/actors/actors_view.gd): the drawn frame
## asks it, never the table. Attached (today, and the web for good) its arrays are the table's own;
## detached (`detach_view`) they are a copy, filled at each tick's end (`hand_view`).
var view: ActorsView = null


func _init() -> void:
	_open.resize(ACTORS)
	_team.resize(ACTORS)
	_aim_team.resize(ACTORS)
	_ramp.resize(ACTORS)
	_seat.resize(ACTORS)
	_node.resize(ACTORS)
	_birth.resize(ACTORS)
	_opened_at.resize(ACTORS)
	_held.resize(ACTORS)
	_rest.resize(ACTORS)
	still.resize(ACTORS)
	asleep.resize(ACTORS)
	_seat_actor.resize(SEATS)
	_home_seat.resize(ACTORS)
	_seat_home.resize(SEATS)
	_touch_low.resize(ACTORS)
	_touch_high.resize(ACTORS)
	places.resize(ACTORS)
	shown.resize(ACTORS)
	node_moved.resize(ACTORS)
	velocities.resize(ACTORS)
	radii.resize(ACTORS)
	body_flags.resize(ACTORS)
	parent_xforms.resize(ACTORS)
	parent_xforms.fill(Transform2D.IDENTITY)
	clear()
	view = ActorsView.new(self)


## Opens an actor and returns its id, the lowest free one, or NONE when every id is taken. A
## `seat` of 0-3 makes a seat drive it (taken from the actor that held it); anything else is no
## seat. With a `birth` (a body given its id back earlier, `reserve_birth`: a far prop laid again,
## gameplay/flow/README.md) that body's birth is kept and none is counted.
func open(team: int, ramp: int, seat: int = NONE, birth: int = 0) -> int:
	assert(not doors_watched or SimDoors.called(&"Actors.open"))
	var id: int = _lowest_free
	while id < ACTORS and _open[id] != 0:
		id += 1
	if id >= ACTORS:
		_lowest_free = ACTORS
		return NONE
	_open[id] = OPEN
	_live_add(id)
	_team[id] = team
	_aim_team[id] = team
	_ramp[id] = ramp
	_seat[id] = NONE
	_home_seat[id] = NONE
	_node[id] = 0
	still[id] = 0
	asleep[id] = 0
	_empty_row(id)
	if birth <= 0:
		birth = reserve_birth()
	_birth[id] = birth
	openings += 1
	_opened_at[id] = openings
	_release_hold(id)
	_lowest_free = id + 1
	_high = maxi(_high, id + 1)
	_count += 1
	_take_seat(id, seat)
	return id


## The next birth, counted now for a body made without an id (a far prop at a run's start), which
## `open` is given as it first takes one: so the births are the same as if it had opened one here.
func reserve_birth() -> int:
	_births += 1
	return _births


## Which of the `openings` the open id `id` was opened by.
func opened_at(id: int) -> int:
	return _opened_at[id]


## Frees an actor's id (its seat too): the next `open` may hand it out again.
## `kept`: its body is not gone, it only rests without an id (a far prop's, which opens another with the
## birth it had: `FarProps`), so it is no going (`goings`).
func close(id: int, kept: bool = false) -> void:
	assert(not doors_watched or SimDoors.called(&"Actors.close"))
	if not is_open(id):
		return
	_take_seat(id, NONE)
	set_home(id, NONE)
	if _open[id] == OPEN:
		_live_drop(id)
	elif _open[id] == DORMANT:
		# A dormant id gone changes which ids are dormant (its followers drop it: `RoomContents`).
		dormancy_changes += 1
	_open[id] = 0
	# Hashed with the closed ids too: a closed body leaves nothing of its own behind, so a run plays
	# the same after any other (a still prop's flag was left, and a hub after a hub parted at tick 0).
	still[id] = 0
	asleep[id] = 0
	_team[id] = NONE
	_aim_team[id] = NONE
	_ramp[id] = NONE
	_node[id] = 0
	_birth[id] = 0
	_release_hold(id)
	set_touch_area(id, Rect2())
	_empty_row(id)
	if not kept:
		goings += 1
	_count -= 1
	if id < _lowest_free:
		_lowest_free = id
	while _high > 0 and _open[_high - 1] == 0:
		_high -= 1


## True while `id` is an open actor.
func is_open(id: int) -> bool:
	return id >= 0 and id < ACTORS and _open[id] != 0


## Actors open now.
func open_count() -> int:
	return _count


## The ids in play (open and not dormant), lowest first, written into `out` (grown when short, never
## shrunk, so a caller reuses it); returns how many. The tick steps the bodies in this order
## (core/sim/tick.gd). Every loop of a step or a frame over the bodies walks these: a dormant body is
## in none (`set_dormant`).
func open_ids(out: PackedInt32Array) -> int:
	var n: int = _live.size()
	if out.size() < n:
		out.resize(ACTORS)
	for at in n:
		out[at] = _live[at]
	return n


## Every open id, the dormant ones too, lowest first, written into `out` as `open_ids`: the state's
## walks (the hash's areas, a snapshot) and a laying's look at who rests.
func all_ids(out: PackedInt32Array) -> int:
	if out.size() < _count:
		out.resize(ACTORS)
	var n: int = 0
	for id in _high:
		if _open[id] != 0:
			out[n] = id
			n += 1
	return n


## True while the open actor `id` is dormant (`set_dormant`).
func is_dormant(id: int) -> bool:
	return id >= 0 and id < ACTORS and _open[id] == DORMANT


## The open actor `id` made dormant (`on`) or back in play (dormant pieces, gameplay/flow/README.md):
## a dormant actor keeps its id, its row, its team and everything every area keeps by its id, but it
## is in no `open_ids`, so no step or frame walks it; its body rests out of the tree
## (`Actor.rest`). State. Only a laying changes it (Flow's, at a tick's boundary or a restore).
func set_dormant(id: int, on: bool) -> void:
	if not is_open(id) or (_open[id] == DORMANT) == on:
		return
	_open[id] = DORMANT if on else OPEN
	dormancy_changes += 1
	if on:
		# Asleep while it rests (as its piece slept before it was freed): nothing of it counts down.
		asleep[id] = 1
		_live_drop(id)
	else:
		_live_add(id)


## How many open ids are dormant.
func dormant_count() -> int:
	return _count - _live.size()


func _live_add(id: int) -> void:
	_live.insert(_live.bsearch(id), id)


func _live_drop(id: int) -> void:
	var at: int = _live.bsearch(id)
	if at < _live.size() and _live[at] == id:
		_live.remove_at(at)


## After a snapshot wrote the table's state, before any area's `rebuild_derived` (core/sim/snapshot.gd:
## the outermost first): the ids in play follow the restored `_open` at once.
func restore_nodes() -> void:
	_relive()


## `_live` worked out from `_open` again, in place (a restore, a clear).
func _relive() -> void:
	dormancy_changes += 1
	_live.resize(0)
	for id in _high:
		if _open[id] == OPEN:
			_live.append(id)


## Whom it aims at: TEAM_WIZARDS, TEAM_ENEMIES, ...; NONE for no actor.
func team_of(id: int) -> int:
	return _team[id] if is_open(id) else NONE


## Aim's one rule: whether a body of team `them` is a foe of team `us`, to aim at (homing, a chain's
## jump, a zap, the AI's target, a touch's damage; a discharge jumps to anyone). Another team than
## ours, and never the world's (props W4: nobody's foe, hit only by accident); a body of no team is everyone's foe,
## and with no team of our own (NONE) every team but the world's is ours to aim at. Never asked for
## whether a hit lands: every hit does.
static func is_foe(us: int, them: int) -> bool:
	return them != TEAM_WORLD and (us == NONE or them != us)


## Every actor's team by id (ACTORS of them), NONE for an id not open: `team_of` of every id at
## once, for a system that reads the teams of hundreds of actors each step (the projectile target
## grid and Combat's step, 2026-10-31: a call per actor cost more than the rest of their work).
## It is the table's own array, not a copy (packed arrays are passed by reference): it always shows
## the teams as they are, and it is read only: never write to it.
func teams() -> PackedInt32Array:
	return _team


## Every actor's team as aim sees it, by id: `teams`, but the world's for one passed over (`set_passed_over`).
## What the target grid is filled with, so every search for a foe skips such a body. The table's own array: read only.
func aim_teams() -> PackedInt32Array:
	return _aim_team


## The team aim sees the actor `id` on (`aim_teams`); NONE for no actor.
func aim_team_of(id: int) -> int:
	return _aim_team[id] if is_open(id) else NONE


## Whether aim passes the open actor `id` over, as a thing of the world's (one lying in wait, `AIProfile.wakes_within`):
## nothing seeks it, but a hit lands on it as ever, and its team (`team_of`) stays its own. Its controller says so;
## a new driver or a new id is aimed at again.
func set_passed_over(id: int, over: bool) -> void:
	if is_open(id):
		_aim_team[id] = TEAM_WORLD if over else _team[id]


## The colour ramp its spells are drawn in (0-3 the hat colours, RAMP_ENEMY); NONE for no actor.
func ramp_of(id: int) -> int:
	return _ramp[id] if is_open(id) else NONE


## The seat (0-3) that drives it, or NONE.
func seat_of(id: int) -> int:
	return _seat[id] if is_open(id) else NONE


## A controller change: the team and seat of whoever drives the actor now (a seat of NONE for an
## AI or no controller). The seat is taken from any actor that held it.
func set_driver(id: int, team: int, seat: int) -> void:
	if not is_open(id):
		return
	_team[id] = team
	_aim_team[id] = team
	_take_seat(id, seat)


## The actor a seat drives now, or NONE.
func actor_of_seat(seat: int) -> int:
	return _seat_actor[seat] if seat >= 0 and seat < SEATS else NONE


## `id` is seat `seat`'s own body (NONE, or anything outside 0-3: no seat's). A seat has one
## home body: naming a new one takes it from the old.
func set_home(id: int, seat: int) -> void:
	if not is_open(id):
		return
	if seat < 0 or seat >= SEATS:
		seat = NONE
	var old: int = _home_seat[id]
	if old == seat:
		return
	if old != NONE and _seat_home[old] == id:
		_seat_home[old] = NONE
	if seat != NONE:
		var holder: int = _seat_home[seat]
		if holder != NONE:
			_home_seat[holder] = NONE
		_seat_home[seat] = id
	_home_seat[id] = seat


## The seat whose own body `id` is (`set_home`: its wizard's), or NONE.
func home_seat_of(id: int) -> int:
	return _home_seat[id] if is_open(id) else NONE


## A seat's own body (its wizard, also while the seat drives another actor or another controller
## drives it), or NONE.
func home_of_seat(seat: int) -> int:
	return _seat_home[seat] if seat >= 0 and seat < SEATS else NONE


## The body a seat's HUD is about (items I8): the one it drives now, else its own body (while
## another controller drives that, or it drives nothing); NONE for neither.
func shown_of_seat(seat: int) -> int:
	var driven: int = actor_of_seat(seat)
	return driven if driven != NONE else home_of_seat(seat)


## Whose share of the shared limits it spends: its seat (0-3) while a seat drives it, else SHARED.
func budget_of(id: int) -> int:
	var seat: int = seat_of(id)
	return seat if seat != NONE else SHARED


## The identity of the open actor `id` (online-ready N5): its id and its birth in one number, never
## 0, the same on every machine and in every run that opens the same ids in the same order; an id
## opened again is another key. 0 for an id not open.
func key_of(id: int) -> int:
	return _birth[id] * ACTORS + id if is_open(id) else 0


## The births counted since the run began (an id's birth is its number among them, `key_of`).
func births() -> int:
	return _births


## A saved run goes on: its births count on from `count`, never back.
func births_go_on(count: int) -> void:
	_births = maxi(_births, count)


## The open id `id`'s birth (its number among the ids opened since the run began, `births`), or 0
## for an id not open.
func birth_of(id: int) -> int:
	return _birth[id] if is_open(id) else 0


## The open actor whose key is `key` (`key_of`), or NONE: closed since, or never.
func id_of_key(key: int) -> int:
	if key <= 0:
		return NONE
	var id: int = key % ACTORS
	return id if key_of(id) == key else NONE


## Where `node` stands (global, room pixels): its row of the body table when it is the body an open
## id keeps (`places`, the state, perf plan C6), else its node's place (a plain body, a node no
## actor is). What the simulation's areas in `core/` read a body's place by (perf plan C6d); the
## actor kit and the areas of `gameplay/` read `Actor.place()` / `Actor.place_of`.
func place_of(node: Node2D) -> Vector2:
	var id: Variant = node.get(&"id")
	if typeof(id) == TYPE_INT and int(id) >= 0 and int(id) < ACTORS and _node[id] == node.get_instance_id() and body_flags[id] & FLAG_BODY != 0:
		return places[id]
	return node_place(node)


## `place_of` by the actor key `key` (`key_of`) the caller keeps with `node` (the projectile
## manager's targets): no property read of the node.
func place_of_key(key: int, node: Node2D) -> Vector2:
	if key > 0:
		var id: int = key % ACTORS
		# The node that holds the id is the body (a closed id's row is empty: no FLAG_BODY).
		if _node[id] == node.get_instance_id() and body_flags[id] & FLAG_BODY != 0:
			return places[id]
	return node_place(node)


## The place of a node no open body is (a plain body: tests' stand-ins), read from the node and
## counted (`node_places_read`): a real game reads none. Every simulation read of such a node's place
## in core/ goes through here (the projectile manager's targets too).
static func node_place(node: Node2D) -> Vector2:
	node_places_read += 1
	return node.global_position


## A run starts (`Tick.begin_run`, after every area that frees bodies): the births count from 0
## again, so a run's keys are the same whatever ran before it in the game. Every body of the last
## run has closed its id by now (it left the tree, or its area's `begin_run` freed it); an id still
## open would keep a key of the last run's count, so it is named.
func begin_run() -> void:
	if _count > 0:
		var open: PackedStringArray = PackedStringArray()
		for id in _high:
			if _open[id] != 0:
				var node: Node = node_of(id)
				open.append("%d (%s)" % [id, node.get_path() if node != null and node.is_inside_tree() else "no node"])
		push_error("Actors.begin_run: %d actors are still open (%s); the last run's bodies must close their ids before a run starts" % [_count, ", ".join(open)])
		return
	_births = 0
	_birth.fill(0)
	stopped.clear()
	hand_view()


## The node of an actor (null to forget it). Only its instance id is kept.
func set_node(id: int, node: Node) -> void:
	if is_open(id):
		_node[id] = node.get_instance_id() if node != null else 0


## The instance id of each actor's node by actor id (0 for none), for a kernel that reads the bodies
## (`RoomGrid.find_places`): the table's own array, read only.
func nodes() -> PackedInt64Array:
	return _node


## The actor's node, or null: none set, the actor closed, or the node freed.
func node_of(id: int) -> Node:
	if not is_open(id) or _node[id] == 0:
		return null
	return instance_from_id(_node[id]) as Node


## Holds the actor `id` where it stands for `seconds` (a local stop: its body does nothing
## meanwhile while the rest of the game runs on). The longer of two stops stands. After it the
## actor rests for `rest` seconds more of its own steps, and a `plain` hold (a plain hit's) does
## not take it while it rests; any other hold (a kill, a reaction, a cue's) always does. Returns
## false for an actor that is not open or still, or a plain hold refused. An actor that rests or is held is
## stepped through `spend_hold` (`held_count` or `resting_count` above 0).
func hold(id: int, seconds: float, rest: float = 0.0, plain: bool = false) -> bool:
	if not is_open(id) or seconds <= 0.0 or still[id] != 0:
		# A still body is never stepped, so it has no steps to stop (props W2).
		return false
	if plain and _rest[id] > 0.0:
		return false
	if _rest[id] <= 0.0:
		resting_count += 1
	_rest[id] = maxf(_rest[id], seconds + rest)
	if _held[id] <= 0.0:
		held_count += 1
	_held[id] = maxf(_held[id], seconds)
	return true


## Whether the body of `id` sleeps with its place (`asleep`, connected biomes CB3): the Tick does
## not step it, Combat counts none of its statuses down.
func set_asleep(id: int, on: bool) -> void:
	if id >= 0 and id < ACTORS:
		asleep[id] = 1 if on else 0


## Whether the body of `id` is still (`still`): the Tick does not step it.
func set_still(id: int, on: bool) -> void:
	if is_open(id):
		still[id] = 1 if on else 0
		if on:
			# A still body takes no steps to spend a hold in.
			_release_hold(id)


## Every one of the `count` bodies `ids` asleep or awake with its place (`places[n]`, the place of
## `ids[n]`; one outside `awake` is awake): asleep while its place's `awake` is 0 (Flow's room life,
## each tick; one call for them all, the performance pass, 2026-11-21).
func sleep_with_places(ids: PackedInt32Array, count: int, places: PackedInt32Array, awake: PackedByteArray) -> void:
	var size: int = awake.size()
	for n in count:
		var id: int = ids[n]
		if id < 0 or id >= ACTORS:
			continue
		var place: int = places[n]
		asleep[id] = 1 if place >= 0 and place < size and awake[place] == 0 else 0


func is_still(id: int) -> bool:
	return id >= 0 and id < ACTORS and still[id] != 0


## The box in room pixels where a body walking into `id` touches it (a prop's `touched` trigger,
## `PropStateTriggers`), in place of any before; an empty one takes it away. Only an open id has
## one. The list of ids changes only here (a prop entering or leaving such a state), never each step.
func set_touch_area(id: int, area: Rect2) -> void:
	if id < 0 or id >= ACTORS:
		return
	var at: int = touch_ids.bsearch(id)
	var had: bool = at < touch_ids.size() and touch_ids[at] == id
	var has: bool = is_open(id) and area.has_area() and area.is_finite()
	if has:
		_touch_low[id] = area.position
		_touch_high[id] = area.end
		if not had:
			touch_ids.insert(at, id)
	else:
		_touch_low[id] = Vector2.ZERO
		_touch_high[id] = Vector2.ZERO
		if had:
			touch_ids.remove_at(at)


## The touch area of `id` (`set_touch_area`), empty for none.
func touch_area_of(id: int) -> Rect2:
	if id < 0 or id >= ACTORS or _touch_high[id] == _touch_low[id]:
		return Rect2()
	return Rect2(_touch_low[id], _touch_high[id] - _touch_low[id])


## The actors whose touch area a circle of `radius` round `centre` overlaps (a body's feet and its
## circle against the walls; radius 0: the point alone), lowest id first, written into `out` (grown
## when short, never shrunk, so a caller reuses it); returns how many.
func touching(centre: Vector2, radius: float, out: PackedInt32Array) -> int:
	var found: int = 0
	var reach_sq: float = radius * radius
	for id in touch_ids:
		var low: Vector2 = _touch_low[id]
		var high: Vector2 = _touch_high[id]
		var near: Vector2 = Vector2(clampf(centre.x, low.x, high.x), clampf(centre.y, low.y, high.y))
		if near.distance_squared_to(centre) > reach_sq:
			continue
		if found >= out.size():
			out.resize(found + 4)
		out[found] = id
		found += 1
	return found


## Seconds left of the local stop on `id` (0 when it is not held).
func held_left(id: int) -> float:
	return _held[id] if id >= 0 and id < ACTORS else 0.0


## Spends the actor's local stop on a step of `delta` seconds and returns how many seconds of the
## step it still runs: `delta` when it is not held, 0 while the stop covers the whole step (the
## actor's own step calls it, and does nothing then).
func spend_hold(id: int, delta: float) -> float:
	if id < 0 or id >= ACTORS:
		return delta
	if _rest[id] > 0.0:
		_spend_rest(id, delta)
	if _held[id] <= 0.0:
		return delta
	var held: float = _held[id]
	if held > delta:
		_held[id] = held - delta
		return 0.0
	_held[id] = 0.0
	held_count -= 1
	return delta - held


func _spend_rest(id: int, delta: float) -> void:
	_rest[id] -= delta
	if _rest[id] <= 0.0:
		_rest[id] = 0.0
		resting_count -= 1


func _release_hold(id: int) -> void:
	if _rest[id] > 0.0:
		_rest[id] = 0.0
		resting_count -= 1
	if _held[id] > 0.0:
		_held[id] = 0.0
		held_count -= 1


## Every actor closed and every seat free (a new run, and tests).
func clear() -> void:
	_open.fill(0)
	_live.resize(0)
	dormancy_changes += 1
	still.fill(0)
	_team.fill(NONE)
	_aim_team.fill(NONE)
	_ramp.fill(NONE)
	_seat.fill(NONE)
	_node.fill(0)
	_birth.fill(0)
	_births = 0
	_held.fill(0.0)
	_rest.fill(0.0)
	resting_count = 0
	held_count = 0
	_seat_actor.fill(NONE)
	_home_seat.fill(NONE)
	_seat_home.fill(NONE)
	_lowest_free = 0
	_high = 0
	_count = 0
	_touch_low.fill(Vector2.ZERO)
	_touch_high.fill(Vector2.ZERO)
	touch_ids.clear()
	places.fill(Vector2.ZERO)
	shown.fill(Vector2.ZERO)
	node_moved.fill(1)
	velocities.fill(Vector2.ZERO)
	radii.fill(0.0)
	body_flags.fill(0)
	stopped.clear()
	hand_view()


## The views' copy holds the table as it is now (perf plan T4-10c): the Tick calls it at each
## tick's end, after the steps and before the views hear what the tick told (`ViewLater.run`), and
## the table itself where its ids change outside a tick's steps (`clear`, a run's start, a snapshot
## restored). Nothing while the view is attached: it is the table's own arrays.
func hand_view() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"Actors.hand_view"))
	if view != null and view.detached:
		view.copy_from(self)


## The views read a copy of the table from now on (`ActorsView.detach`), filled by `hand_view`: for
## a tick on a thread of its own (perf plan T4-11). Nothing in the game detaches yet.
func detach_view() -> void:
	view.detach()


## The body table's row of the open actor `id` (C1): its body's place, velocity, radius against the
## walls and `FLAG_*` bits (FLAG_BODY is added here). Only the body writes its row (`Actor.write_row`);
## an id not open is left empty.
func write_row(id: int, place: Vector2, velocity: Vector2, radius: float, flags: int) -> void:
	if not is_open(id):
		return
	places[id] = place
	velocities[id] = velocity
	radii[id] = radius
	body_flags[id] = flags | FLAG_BODY
	if flags & FLAG_DYING != 0:
		goings += 1


## After a snapshot gave the table its state back (core/sim/README.md, "Snapshots"): the rows of
## the ids not open are emptied (the bodies of the open ones write theirs, `Actor.rebuild_derived`,
## in whichever order the restore calls them).
func rebuild_derived() -> void:
	for id in ACTORS:
		if _open[id] == 0 and body_flags[id] != 0:
			_empty_row(id)
	_relive()
	# A restore set arrays of its own in place of the table's: the view reads those now.
	view.link()
	hand_view()


func _empty_row(id: int) -> void:
	places[id] = Vector2.ZERO
	shown[id] = Vector2.ZERO
	node_moved[id] = 1
	velocities[id] = Vector2.ZERO
	radii[id] = 0.0
	body_flags[id] = 0


## True while a jump has the body of the actor `id` in the air (`FLAG_AIR`, its row as its body wrote
## it last: on every change, `Actor.air_changed`). False for an id with no body.
func in_air(id: int) -> bool:
	return id >= 0 and id < ACTORS and body_flags[id] & FLAG_AIR != 0


## True when the actor `id` has no body in play: none wrote its row (closed, or never there), or it
## is down or dying (`FLAG_DOWN`, `FLAG_DYING`).
func out_of_play(id: int) -> bool:
	return id < 0 or id >= ACTORS or body_flags[id] & FLAG_BODY == 0 or body_flags[id] & (FLAG_DOWN | FLAG_DYING) != 0


## Seats `id` at `seat` (NONE, or anything outside 0-3, unseats it); whoever held that seat
## loses it.
func _take_seat(id: int, seat: int) -> void:
	if seat < 0 or seat >= SEATS:
		seat = NONE
	var old: int = _seat[id]
	if old == seat:
		return
	if old != NONE:
		_seat_actor[old] = NONE
	if seat != NONE:
		var holder: int = _seat_actor[seat]
		if holder != NONE:
			_seat[holder] = NONE
		_seat_actor[seat] = id
	_seat[id] = seat
