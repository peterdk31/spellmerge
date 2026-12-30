class_name TrickRooms
extends RefCounted
## The Magician's rooms (docs/milestones/magician.md; the owner, 2026-12-24: "You meet him in a side
## room with a small stage, where he plays a trick with you for a reward"). A room of a trick kind
## (`RoomKind.FILL_TRICK`) holds his stage and one trick (a `TrickBase`), played once. No enemies, never
## sealed. What every trick shares is here: how it starts and ends, who takes part and how they did; how each
## kind is played is a `TrickPlay` of its own (`HatsPlay`, `ScarfPlay`, `CardPlay`).
##
## - **It starts** as a standing player has been on the star in front of his stage for `settle_seconds`
##   (`Phase.WAITING`), with the drum roll (ROLL). Who is elsewhere then can still play what is left.
## - **Nobody waits for anybody:** only standing bodies near count (`standing`), so one who walks off is
##   out, and every phase ends on a clock.
## - **At its end** (FINALE, then OVER) Flow clears the room and pays each seat what `gives` says.
##
## **State** (Flow's, hashed and snapshotted): by trick, in the rooms' order, here and in each play. Its
## places are read from the map (`lay`), its rolls are the run's chance. His stage's stones go on the grid
## with its other layers (`relay`).
##
## **The view** is told each trick (`trick_shown`) as its phase or anything in it changes; -1 as they are all
## forgotten.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus; each trick as read from the map (its room, numbers and middle).
const DERIVED: Array[StringName] = [&"events", &"_rooms", &"_rules", &"_middles"]

const SEATS: int = 4

## A saved run keeps (`RunKeep`, by `KeptWorld`) which tricks are over; one under way is waiting again (`go_on`).
const SAVED: Array[StringName] = [&"ids", &"phases", &"right", &"played"]
const ANEW: Array[StringName] = [&"hats", &"scarf", &"card", &"seconds", &"settled", &"picks"]

var events: EventsScript = null
## How each kind is played.
var hats: HatsPlay = HatsPlay.new()
var scarf: ScarfPlay = ScarfPlay.new()
var card: CardPlay = CardPlay.new()
## By trick: which it is (a `TrickBase` id), its phase (`TrickLook.Phase`), the seconds in it, and how long
## everybody has stood before a hat (or somebody on the star).
var ids: Array[StringName] = []
var phases: PackedByteArray = PackedByteArray()
var seconds: PackedFloat32Array = PackedFloat32Array()
var settled: PackedFloat32Array = PackedFloat32Array()
## By trick and seat: the place it stands at (`TrickLook.NONE`: none), and how many it had right (rounds) or
## did (knots opened, a card that came to something).
var picks: PackedInt32Array = PackedInt32Array()
var right: PackedByteArray = PackedByteArray()
## And whether it took part (1).
var played: PackedByteArray = PackedByteArray()

var _rooms: PackedInt32Array = PackedInt32Array()
var _rules: Array[TrickBase] = []
var _middles: PackedVector2Array = PackedVector2Array()


## A new biome's tricks: `rooms` (each of a trick kind, with its trick in `rules`) laid from `world` into
## `grid`, each waiting.
func begin(world: BiomeWorld, grid: RoomGrid, rooms: PackedInt32Array, rules: Array[TrickBase]) -> void:
	ids.clear()
	for trick: TrickBase in rules:
		ids.append(trick.id if trick != null else &"")
	_read(world, rooms, rules)
	_fresh_state()
	relay(grid)
	tell_all()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for phase: int in phases:
		if phase > TrickLook.Phase.OVER:
			return "a trick in no phase"
	if right.size() != phases.size() * SEATS:
		return "a trick with no row for each player"
	return RunKeep.uneven(self, [[&"ids", &"phases"], [&"right", &"played"]])


## A saved run goes on (`KeptWorld`): a trick that was being played waits to be played anew, by everybody;
## one over but for his bow, or a card trick somebody gave a card in, ends with the bow. (What a scarf's
## end gives is counted from its knots, which are not kept: it is played anew.)
func go_on() -> void:
	for trick in phases.size():
		if phases[trick] == TrickLook.Phase.WAITING or phases[trick] == TrickLook.Phase.OVER:
			continue
		var given: bool = phases[trick] == TrickLook.Phase.FINALE and play_of(trick) != scarf
		given = given or (phases[trick] == TrickLook.Phase.CARD and played_of(trick).count(1) > 0)
		phases[trick] = TrickLook.Phase.FINALE if given else TrickLook.Phase.WAITING
		for seat in SEATS:
			if not given:
				right[trick * SEATS + seat] = 0
				played[trick * SEATS + seat] = 0


## Read `rooms`' tricks from the biome laid in `world` again (after a restore), their state as it is (`rules`
## are those of `ids`); the view is told them as they stand. With no world, every trick is forgotten.
func lay(world: BiomeWorld, rooms: PackedInt32Array, rules: Array[TrickBase]) -> void:
	_read(world, rooms, rules)
	if phases.size() != _rooms.size():
		_fresh_state()
	tell_all()


## Every trick forgotten (a run's end, a new world).
func forget() -> void:
	ids.clear()
	lay(null, PackedInt32Array(), [] as Array[TrickBase])


func _read(world: BiomeWorld, rooms: PackedInt32Array, rules: Array[TrickBase]) -> void:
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
		if places == null or at >= rules.size() or rules[at] == null:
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
	settled.resize(count)
	settled.fill(0.0)
	picks.resize(count * SEATS)
	picks.fill(TrickLook.NONE)
	right.resize(count * SEATS)
	right.fill(0)
	played.resize(count * SEATS)
	played.fill(0)
	hats.fresh(count)
	scarf.fresh(count)
	card.fresh(count)


## How trick `trick` is played.
func play_of(trick: int) -> TrickPlay:
	if _rules[trick] is ScarfTrickBase:
		return scarf
	return card if _rules[trick] is CardTrickBase else hats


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


func rules_of(trick: int) -> TrickBase:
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


## By seat: whether it took part in trick `trick` (1).
func played_of(trick: int) -> PackedByteArray:
	return played.slice(trick * SEATS, trick * SEATS + SEATS)


## By seat: how many of trick `trick`'s rounds it had right, or knots it opened.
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
	var rules: TrickBase = _rules[trick]
	seconds[trick] += delta
	for seat in SEATS:
		# Who joins on a seat somebody left begins with nothing right.
		if seat >= driven.size() or not is_instance_valid(driven[seat]):
			right[trick * SEATS + seat] = 0
			played[trick * SEATS + seat] = 0
	var now: float = seconds[trick]
	match phases[trick]:
		TrickLook.Phase.WAITING:
			var here: int = read_places(trick, driven, true)
			settled[trick] = settled[trick] + delta if here > 0 else 0.0
			if settled[trick] >= rules.settle_seconds:
				go_to(trick, TrickLook.Phase.ROLL)
		TrickLook.Phase.ROLL:
			if now >= rules.roll_seconds:
				play_of(trick).begin(self, trick, driven, game)
		TrickLook.Phase.FINALE:
			if now >= rules.finale_seconds:
				go_to(trick, TrickLook.Phase.OVER)
				return true
		_:
			if play_of(trick).step(self, trick, delta, driven, game):
				clear_places(trick)
				go_to(trick, TrickLook.Phase.FINALE)
	return false


## Trick `trick` goes to `phase`, its clock at 0, and the view is told.
func go_to(trick: int, phase: int) -> void:
	phases[trick] = phase
	seconds[trick] = 0.0
	settled[trick] = 0.0
	tell(trick)


## No seat stands anywhere (a round begins, the trick ends).
func clear_places(trick: int) -> void:
	for seat in SEATS:
		picks[trick * SEATS + seat] = TrickLook.NONE


func nobody_placed(trick: int) -> bool:
	for seat in SEATS:
		if picks[trick * SEATS + seat] != TrickLook.NONE:
			return false
	return true


## What seat `seat` gets for trick `trick` (`TrickPlay.gives`).
func gives(trick: int, seat: int) -> int:
	return play_of(trick).gives(self, trick, seat)


## The standing body of seat `seat` in trick `trick`'s room (null: none, downed, away or gone).
func body_of(trick: int, driven: Array[Node2D], seat: int) -> Actor:
	if seat >= driven.size() or not is_instance_valid(driven[seat]):
		return null
	var body := driven[seat] as Actor
	return body if body != null and body.is_present() and body.room == _rooms[trick] else null


## How many players stand in trick `trick`'s room.
func in_room(trick: int, driven: Array[Node2D]) -> int:
	var count: int = 0
	for seat in SEATS:
		count += 1 if body_of(trick, driven, seat) != null else 0
	return count


## How many standing bodies are near enough to take part.
func standing(trick: int, driven: Array[Node2D]) -> int:
	var count: int = 0
	for seat in SEATS:
		var body: Actor = body_of(trick, driven, seat)
		if body != null and TrickLook.is_near(body.local_place(), _middles[trick]):
			count += 1
	return count


## The seats' picks read from where their bodies stand (`only_star`: only at the star that starts him),
## told when one changed. How many stand at one.
func read_places(trick: int, driven: Array[Node2D], only_star: bool) -> int:
	var count: int = 0
	var changed: bool = false
	for seat in SEATS:
		var body: Actor = body_of(trick, driven, seat)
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
		tell(trick)
	return count


## Tell the view every trick as it stands.
func tell_all() -> void:
	for trick in _rooms.size():
		tell(trick)
		play_of(trick).tell(self, trick)


## Tell it trick `trick`'s phase, and how each seat does.
func tell(trick: int) -> void:
	if events != null:
		var play: TrickPlay = play_of(trick)
		events.trick_shown.emit(_rooms[trick], _rules[trick].id, _middles[trick], phases[trick], seconds[trick], play.round_of(trick), play.star_of(trick), play.moves_of(trick), picks.slice(trick * SEATS, trick * SEATS + SEATS), rights_of(trick), played_of(trick))
