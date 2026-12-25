class_name ScarfPlay
extends TrickPlay
## The endless scarf as it is played (docs/milestones/magician.md, "The endless scarf"; `ScarfTrickBase`).
## Each pull brings a few knots into the room, a prop each (KNOT_PROP), so whatever hits a body hits a
## knot; any hit of a seat's spell opens one (`hit`). The next pull comes on its clock, or at once when every
## knot out is open. It is over when all are open or he runs out of scarf; the knots still tied go with it.
## It is won together: with every knot open, each player who opened one gets a pick.
##
## Flow stands and takes away the knots (`stand`, `let_go`). **State** (Flow's): by trick the players it
## was tied for and the pulls made; by knot its place, the body standing there and who opened it. The knots'
## places are rolled as it begins (purpose PURPOSE, keyed by the room).

const ActorsScript := preload("res://core/actors/actors.gd")
const DERIVED: Array[StringName] = [&"stand", &"let_go"]

const PURPOSE: StringName = &"scarf"
## The prop a knot is, and its state once it is open or gone.
const KNOT_PROP: StringName = &"scarf_knot"
const LOOSE: StringName = &"loose"
## `openers`: nobody yet.
const TIED: int = -1

## Stand a knot in a room at a place on the nearest ground (room, world place): its actor id. Take one away
## (actor id).
var stand: Callable = Callable()
var let_go: Callable = Callable()

## By trick: how many knots its scarf has, how many pulls were made and how many of them have their knots
## standing, and the phase's second of the last.
var totals: PackedByteArray = PackedByteArray()
var pulled: PackedByteArray = PackedByteArray()
var stood: PackedByteArray = PackedByteArray()
var pulled_at: PackedFloat32Array = PackedFloat32Array()
## By trick, MOST_KNOTS each: the knot's place (world pixels), the body that is it (NONE: not standing)
## and the seat that opened it (TIED).
var places: PackedVector2Array = PackedVector2Array()
var bodies: PackedInt32Array = PackedInt32Array()
var openers: PackedInt32Array = PackedInt32Array()


func fresh(count: int) -> void:
	totals.resize(count)
	totals.fill(0)
	pulled.resize(count)
	pulled.fill(0)
	stood.resize(count)
	stood.fill(0)
	pulled_at.resize(count)
	pulled_at.fill(0.0)
	places.resize(count * ScarfTrickBase.MOST_KNOTS)
	places.fill(Vector2.ZERO)
	bodies.resize(count * ScarfTrickBase.MOST_KNOTS)
	bodies.fill(ActorsScript.NONE)
	openers.resize(count * ScarfTrickBase.MOST_KNOTS)
	openers.fill(TIED)


func begin(tricks: TrickRooms, trick: int, driven: Array[Node2D], game: Sim) -> void:
	var rules := tricks.rules_of(trick) as ScarfTrickBase
	totals[trick] = rules.knots_for(tricks.in_room(trick, driven))
	var row: PackedVector2Array = spots(game, tricks.room_of(trick), rules, totals[trick])
	for at in row.size():
		places[_first(trick) + at] = (tricks.middle_of(trick) + row[at]).floor()
	tricks.clear_places(trick)
	tricks.go_to(trick, TrickLook.Phase.SCARF)
	_pull(tricks, trick)


## Where room `room`'s `count` knots lie, from the zone's middle.
static func spots(game: Sim, room: int, rules: ScarfTrickBase, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for at in count:
		var off := Vector2.ZERO
		if game != null:
			off = Vector2(game.chance_range(PURPOSE, room, at * 2, -rules.scatter, rules.scatter), game.chance_range(PURPOSE, room, at * 2 + 1, -rules.scatter, rules.scatter))
		out.append(rules.path[at] + off)
	return out


func step(tricks: TrickRooms, trick: int, _delta: float, _driven: Array[Node2D], _game: Sim) -> bool:
	var rules := tricks.rules_of(trick) as ScarfTrickBase
	var now: float = tricks.seconds[trick]
	var out: int = out_of(tricks, trick)
	if stood[trick] < pulled[trick] and now >= pulled_at[trick] + rules.slide_seconds:
		stood[trick] = pulled[trick]
		for at in range(out - rules.knots_a_pull, out):
			bodies[_first(trick) + at] = stand.call(tricks.room_of(trick), places[_first(trick) + at])
	var open: int = open_of(trick)
	if out < totals[trick] and (open == out or now >= pulled_at[trick] + rules.pull_seconds):
		_pull(tricks, trick)
	if open < totals[trick] and now < rules.scarf_seconds:
		return false
	for at in totals[trick]:
		var body: int = bodies[_first(trick) + at]
		if body != ActorsScript.NONE:
			bodies[_first(trick) + at] = ActorsScript.NONE
			let_go.call(body)
	return true


## The body `actor` was hit by seat `seat`'s spell: a knot still tied opens.
func hit(tricks: TrickRooms, actor: int, seat: int) -> void:
	var at: int = bodies.find(actor) if actor != ActorsScript.NONE else -1
	if at < 0 or seat < 0 or seat >= TrickRooms.SEATS:
		return
	@warning_ignore("integer_division")
	var trick: int = at / ScarfTrickBase.MOST_KNOTS
	bodies[at] = ActorsScript.NONE
	openers[at] = seat
	tricks.right[trick * TrickRooms.SEATS + seat] += 1
	tricks.played[trick * TrickRooms.SEATS + seat] = 1
	let_go.call(actor)
	tricks.tell(trick)
	tell(tricks, trick)


## True while a knot stands somewhere.
func has_knots() -> bool:
	for body: int in bodies:
		if body != ActorsScript.NONE:
			return true
	return false


## How many of trick `trick`'s knots are open, and how many the pulls so far brought.
func open_of(trick: int) -> int:
	var count: int = 0
	for at in totals[trick]:
		count += 1 if openers[_first(trick) + at] != TIED else 0
	return count


func out_of(tricks: TrickRooms, trick: int) -> int:
	return pulled[trick] * (tricks.rules_of(trick) as ScarfTrickBase).knots_a_pull


func gives(tricks: TrickRooms, trick: int, seat: int) -> int:
	var rules := tricks.rules_of(trick) as ScarfTrickBase
	if tricks.rights_of(trick)[seat] == 0:
		return 0
	var open: int = open_of(trick)
	if open == totals[trick]:
		return A_PICK
	return rules.coins[1 if open >= totals[trick] * rules.good_share else 0]


## The view hears the pulls made as its round.
func round_of(trick: int) -> int:
	return pulled[trick]


func _pull(tricks: TrickRooms, trick: int) -> void:
	pulled[trick] += 1
	pulled_at[trick] = tricks.seconds[trick]
	tricks.tell(trick)
	tell(tricks, trick)


func tell(tricks: TrickRooms, trick: int) -> void:
	if tricks.events == null or totals[trick] == 0:
		return
	var knots := PackedByteArray()
	var out: int = out_of(tricks, trick)
	for at in totals[trick]:
		var state: int = TrickLook.Knot.OPEN if openers[_first(trick) + at] != TIED else TrickLook.Knot.TIED
		knots.append(state if at < out else TrickLook.Knot.TO_COME)
	tricks.events.scarf_shown.emit(tricks.room_of(trick), places.slice(_first(trick), _first(trick) + totals[trick]), knots, openers.slice(_first(trick), _first(trick) + totals[trick]))


static func _first(trick: int) -> int:
	return trick * ScarfTrickBase.MOST_KNOTS
