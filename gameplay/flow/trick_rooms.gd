class_name TrickRooms
extends RefCounted
## The Magician's rooms (docs/milestones/magician.md; the owner, 2026-12-24: "You meet him in a side
## room with a small stage, where he plays a trick with you for a reward"). A room of a trick kind
## (`RoomKind.FILL_TRICK`) holds his stage and one trick (`RoomKind.trick`, a `TrickBase`), played once:
## the three hats (`HatsTrickBase`, `HatsTrick`'s rolls). No enemies, never sealed.
##
## - **It starts** as a standing player has been on the star in front of his stage for `settle_seconds`
##   (`Phase.WAITING`). Who is elsewhere then can still play the rounds left.
## - **A round** is HIDE (the star under a hat), SHUFFLE (the round's moves, one after another), PICK
##   and REVEAL. A player picks by standing before a hat (`TrickLook.PICK_AREA`), and may change until the time is up; any number
##   may share one.
## - **Nobody waits for anybody:** only standing bodies near the hats count (`_standing`), so one who
##   walks off is out; every phase ends on a clock, and a round nobody picks in ends the trick. A pick is over at once when every standing
##   player near has been before a hat for `settle_seconds` (`pick_least` into it at the earliest).
## - **At its end** Flow clears the room and pays each seat by how many it had right (`right`).
##
## **State** (Flow's, hashed and snapshotted): by trick, in the rooms' order. Its places are read from the map (`lay`),
## its rolls are the run's chance. His stage's stones go on the grid with its other layers (`relay`).
##
## **The view** is told each trick (`trick_shown`) as its phase, a move or a pick changes; -1 as they
## are all forgotten.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; each trick as read from the map (its room, numbers and middle).
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_rules", &"_middles"]

const SEATS: int = 4

var events: EventsScript = null
## By trick: its phase (`TrickLook.Phase`), the seconds in it, its round, the place the star went under,
## how many moves of the shuffle were told, and how long everybody has stood before a hat (or somebody on
## the star).
var phases: PackedByteArray = PackedByteArray()
var seconds: PackedFloat32Array = PackedFloat32Array()
var rounds: PackedByteArray = PackedByteArray()
var stars: PackedByteArray = PackedByteArray()
var begun: PackedByteArray = PackedByteArray()
var settled: PackedFloat32Array = PackedFloat32Array()
## By trick, MOST_SWAPS each: the round's moves (0 past them), and how many it has.
var moves: PackedByteArray = PackedByteArray()
var move_counts: PackedByteArray = PackedByteArray()
## By trick and seat: the place it stands at (`TrickLook.NONE`: none), and how many it had right.
var picks: PackedInt32Array = PackedInt32Array()
var right: PackedByteArray = PackedByteArray()
## And whether it picked in any round (1).
var played: PackedByteArray = PackedByteArray()

var _rooms: PackedInt32Array = PackedInt32Array()
var _rules: Array[HatsTrickBase] = []
var _middles: PackedVector2Array = PackedVector2Array()


## A new biome's tricks: `rooms` (each of a trick kind, with its trick in `rules`) laid from `world` into
## `grid`, each waiting.
func begin(world: BiomeWorld, grid: RoomGrid, rooms: PackedInt32Array, rules: Array[HatsTrickBase]) -> void:
	_read(world, rooms, rules)
	_fresh_state()
	relay(grid)
	tell_all()


## Read `rooms`' tricks from the biome laid in `world` again (after a restore), their state as it is; the
## view is told them as they stand. With no world, every trick is forgotten.
func lay(world: BiomeWorld, rooms: PackedInt32Array, rules: Array[HatsTrickBase]) -> void:
	_read(world, rooms, rules)
	if phases.size() != _rooms.size():
		_fresh_state()
	tell_all()


## Every trick forgotten (a run's end, a new world).
func forget() -> void:
	lay(null, PackedInt32Array(), [] as Array[HatsTrickBase])


func _read(world: BiomeWorld, rooms: PackedInt32Array, rules: Array[HatsTrickBase]) -> void:
	var had: bool = not _rooms.is_empty()
	_rooms.resize(0)
	_rules.clear()
	_middles.resize(0)
	if had and events != null:
		events.trick_shown.emit(-1, &"", Vector2.ZERO, 0, 0.0, 0, 0, PackedByteArray(), PackedInt32Array(), PackedByteArray(), PackedByteArray())
	if world == null or world.map == null:
		return
	for at in rooms.size():
		var places: RoomPlaces = world.room_places(rooms[at])
		if places == null or rules[at] == null:
			continue
		var zone: Rect2 = places.zone(TrickLook.ZONE)
		_rooms.append(rooms[at])
		_rules.append(rules[at])
		_middles.append((zone if zone.has_area() else world.room_rect(rooms[at])).get_center().floor())


func _fresh_state() -> void:
	var count: int = _rooms.size()
	# Each its own (packed rows are values: a loop over copies would change none).
	phases.resize(count)
	phases.fill(TrickLook.Phase.WAITING)
	seconds.resize(count)
	seconds.fill(0.0)
	rounds.resize(count)
	rounds.fill(0)
	stars.resize(count)
	stars.fill(0)
	begun.resize(count)
	begun.fill(0)
	settled.resize(count)
	settled.fill(0.0)
	moves.resize(count * HatsTrickBase.MOST_SWAPS)
	moves.fill(0)
	move_counts.resize(count)
	move_counts.fill(0)
	picks.resize(count * SEATS)
	picks.fill(TrickLook.NONE)
	right.resize(count * SEATS)
	right.fill(0)
	played.resize(count * SEATS)
	played.fill(0)


## Every stage laid on `grid` as stones, in the rooms `laid` says are laid (as `PuzzleRooms.relay`).
func relay(grid: RoomGrid, laid: PackedByteArray = PackedByteArray()) -> void:
	if grid == null:
		return
	for trick in _rooms.size():
		var room: int = _rooms[trick]
		var stage: Rect2 = stage_of(trick)
		if (laid.is_empty() or (room < laid.size() and laid[room] != 0)) and grid.relay_touches(stage):
			grid.relay_solid(_cells(grid, stage))


static func _cells(grid: RoomGrid, rect: Rect2) -> PackedInt32Array:
	var cells := PackedInt32Array()
	var half: float = RoomGrid.WALL_CELL * 0.5
	var y: float = rect.position.y + half
	while y < rect.end.y:
		var x: float = rect.position.x + half
		while x < rect.end.x:
			var cell: int = grid.cell_of(Vector2(x, y))
			if cell >= 0:
				cells.append(cell)
			x += RoomGrid.WALL_CELL
		y += RoomGrid.WALL_CELL
	return cells


## How many tricks are laid, trick `trick`'s room, numbers, zone's middle and stage (world pixels), and
## the trick of room `room` (-1: none).
func tricks() -> int:
	return _rooms.size()


func room_of(trick: int) -> int:
	return _rooms[trick]


func rules_of(trick: int) -> HatsTrickBase:
	return _rules[trick]


func middle_of(trick: int) -> Vector2:
	return _middles[trick]


func stage_of(trick: int) -> Rect2:
	return Rect2(_middles[trick] + TrickLook.STAGE.position, TrickLook.STAGE.size)


func trick_of(room: int) -> int:
	return _rooms.find(room)


## True while room `room`'s trick is being played: from the drum roll to its end.
func is_playing(room: int) -> bool:
	var trick: int = trick_of(room)
	return trick >= 0 and phases[trick] != TrickLook.Phase.WAITING and phases[trick] != TrickLook.Phase.OVER


## True when room `room` waits for somebody to start its trick: a party may pass it by.
func is_waiting(room: int) -> bool:
	var trick: int = trick_of(room)
	return trick >= 0 and phases[trick] == TrickLook.Phase.WAITING


## The place whose hat holds the star, once the round's shuffle is over.
func star_place(trick: int) -> int:
	return TrickLook.place_after(stars[trick], moves_of(trick), move_counts[trick])


## Trick `trick`'s moves of this round.
func moves_of(trick: int) -> PackedByteArray:
	var first: int = trick * HatsTrickBase.MOST_SWAPS
	return moves.slice(first, first + move_counts[trick])


## By seat: whether it picked in any of trick `trick`'s rounds (1).
func played_of(trick: int) -> PackedByteArray:
	return played.slice(trick * SEATS, trick * SEATS + SEATS)


## By seat: how many of trick `trick`'s rounds it had right.
func rights_of(trick: int) -> PackedByteArray:
	return right.slice(trick * SEATS, trick * SEATS + SEATS)


## Every trick `delta` seconds on, `driven` the seats' driven bodies (by seat). The rooms whose trick
## ended in it, in order.
func step(delta: float, driven: Array[Node2D], game: Sim) -> PackedInt32Array:
	var over := PackedInt32Array()
	for trick in _rooms.size():
		if phases[trick] == TrickLook.Phase.OVER:
			continue
		if _step_one(trick, delta, driven, game):
			over.append(_rooms[trick])
	return over


## One trick's step. True when it ended.
func _step_one(trick: int, delta: float, driven: Array[Node2D], game: Sim) -> bool:
	var rules: HatsTrickBase = _rules[trick]
	seconds[trick] += delta
	for seat in SEATS:
		# Who joins on a seat somebody left begins with nothing right.
		if seat >= driven.size() or not is_instance_valid(driven[seat]):
			right[trick * SEATS + seat] = 0
			played[trick * SEATS + seat] = 0
	var now: float = seconds[trick]
	match phases[trick]:
		TrickLook.Phase.WAITING:
			var here: int = _count(trick, driven, true)
			settled[trick] = settled[trick] + delta if here > 0 else 0.0
			if settled[trick] >= rules.settle_seconds:
				_go_to(trick, TrickLook.Phase.ROLL)
		TrickLook.Phase.ROLL:
			if now >= rules.roll_seconds:
				_begin_round(trick, 0, game)
		TrickLook.Phase.HIDE:
			if now >= rules.hide_seconds:
				begun[trick] = 0
				_go_to(trick, TrickLook.Phase.SHUFFLE)
		TrickLook.Phase.SHUFFLE:
			var each: float = rules.move_seconds(rounds[trick])
			var at: int = floori(now / each)
			if at >= move_counts[trick]:
				_go_to(trick, TrickLook.Phase.PICK)
			elif at != begun[trick]:
				begun[trick] = at
				_tell(trick)
		TrickLook.Phase.PICK:
			var here: int = _count(trick, driven, false)
			settled[trick] = settled[trick] + delta if here > 0 and here == _standing(trick, driven) else 0.0
			if now >= rules.pick_seconds or (now >= rules.pick_least and settled[trick] >= rules.settle_seconds):
				_score(trick)
				_go_to(trick, TrickLook.Phase.REVEAL)
		TrickLook.Phase.REVEAL:
			if now >= rules.reveal_seconds:
				if _nobody_picked(trick) or rounds[trick] + 1 >= rules.rounds():
					_clear_picks(trick)
					_go_to(trick, TrickLook.Phase.FINALE)
				else:
					_begin_round(trick, rounds[trick] + 1, game)
		TrickLook.Phase.FINALE:
			if now >= rules.finale_seconds:
				_go_to(trick, TrickLook.Phase.OVER)
				return true
	return false


func _go_to(trick: int, phase: int) -> void:
	phases[trick] = phase
	seconds[trick] = 0.0
	settled[trick] = 0.0
	_tell(trick)


func _begin_round(trick: int, number: int, game: Sim) -> void:
	var rules: HatsTrickBase = _rules[trick]
	rounds[trick] = number
	stars[trick] = HatsTrick.star(game, _rooms[trick], number)
	var row: PackedByteArray = HatsTrick.moves(game, _rooms[trick], number, rules)
	move_counts[trick] = row.size()
	for at in row.size():
		moves[trick * HatsTrickBase.MOST_SWAPS + at] = row[at]
	_clear_picks(trick)
	_go_to(trick, TrickLook.Phase.HIDE)


func _clear_picks(trick: int) -> void:
	for seat in SEATS:
		picks[trick * SEATS + seat] = TrickLook.NONE


func _nobody_picked(trick: int) -> bool:
	for seat in SEATS:
		if picks[trick * SEATS + seat] != TrickLook.NONE:
			return false
	return true


func _score(trick: int) -> void:
	var star: int = star_place(trick)
	for seat in SEATS:
		if picks[trick * SEATS + seat] != TrickLook.NONE:
			played[trick * SEATS + seat] = 1
		if picks[trick * SEATS + seat] == star:
			right[trick * SEATS + seat] += 1


## The standing body of seat `seat` in trick `trick`'s room (null: none, downed, away or gone).
func _body(trick: int, driven: Array[Node2D], seat: int) -> Actor:
	if seat >= driven.size() or not is_instance_valid(driven[seat]):
		return null
	var body := driven[seat] as Actor
	return body if body != null and body.is_present() and body.room == _rooms[trick] else null


## How many standing bodies are near enough to take part.
func _standing(trick: int, driven: Array[Node2D]) -> int:
	var count: int = 0
	for seat in SEATS:
		var body: Actor = _body(trick, driven, seat)
		if body != null and TrickLook.is_near(body.local_place(), _middles[trick]):
			count += 1
	return count


## The seats' picks read from where their bodies stand (`only_star`: only at the star that starts him),
## told when one changed. How many stand at one.
func _count(trick: int, driven: Array[Node2D], only_star: bool) -> int:
	var count: int = 0
	var changed: bool = false
	for seat in SEATS:
		var body: Actor = _body(trick, driven, seat)
		var place: int = TrickLook.NONE
		if body != null and only_star:
			place = TrickLook.MIDDLE if TrickLook.on_star(body.local_place(), _middles[trick]) else TrickLook.NONE
		elif body != null:
			place = TrickLook.pick_at(body.local_place(), _middles[trick])
		if place != TrickLook.NONE:
			count += 1
		if picks[trick * SEATS + seat] != place:
			picks[trick * SEATS + seat] = place
			changed = true
	if changed:
		# Whoever moved to another place has a whole second there again.
		settled[trick] = 0.0
		_tell(trick)
	return count


## Tell the view every trick as it stands.
func tell_all() -> void:
	for trick in _rooms.size():
		_tell(trick)


func _tell(trick: int) -> void:
	if events != null:
		events.trick_shown.emit(_rooms[trick], _rules[trick].id, _middles[trick], phases[trick], seconds[trick], rounds[trick], stars[trick], moves_of(trick), picks.slice(trick * SEATS, trick * SEATS + SEATS), rights_of(trick), played_of(trick))
