class_name RuneShrines
extends RefCounted
## The rune shrines of the Rune Hollows (meta progression MP5c, docs/milestones/meta-progression.md,
## "Where it comes from", 1: a room kind whose `RoomKind.dust` is above 0): once such a room is
## cleared, its shrine stands where the seats' rewards lie and offers each seat its own pick, a pile of
## Runedust or one of its power rewards (the kind's `rewards` table, `RewardTable.choices` of them). A
## part of the Rewards area (gameplay/rewards/rewards.gd), which rolls the offers (`RewardOffer.shrine`),
## takes the picks and says what changed; state like the area's, walked and snapshotted member by member
## (core/sim/README.md); `new()` with no arguments makes a blank one. It reads no node and says nothing.
##
## - **Due** (`due`, `pile_due`): Flow's `room_dust_due` (the kind's pile and its biome's depth in the
##   world) comes just before the room's `room_rewards_due`; the pile, grown by the depth
##   (`MetaRules.depth_pile`), waits here for the area's step, which rolls the clear.
## - **Each seat's pile** (`pile_for`): the run's scale (the pacts' shares), then the party's factor for
##   the players there (`MetaRules.party_bp`), each a floor; kept on the offer as its pile choice's count.
##   The seat's **streak** (`taken`, `shown_pile`) is applied as it is shown and taken, so a pile waiting
##   while another is taken grows with it: each Hollow pile a seat takes makes its next one
##   `MetaRules.dust_streak_bp` bigger, up to `dust_streak_cap_bp`, all run (rejoins too).
## - **Its place among the choices** (`pile_slot`; the owner, 2026-12-16: "I think this should inheritly
##   just be random"): always offered (answer 26), in a slot rolled with the run's chance under
##   `SLOT_PURPOSE`, keyed by the seat and counted by `slot_rolls`, so one seat's roll never shifts
##   another's; a reroll keeps it where it is.
## - **Standing** (`stand`, `index_of`): one shrine a room, where the room's reward spots meet
##   (`place_of`); gone with its world (`clear`; a pocket world closed: `clear_in`). An offer at a shrine
##   whose world goes waits on its seat's corner panel (rule 4), never lost.

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"due_rooms", &"due_piles", &"rooms", &"at", &"taken", &"slot_rolls"]

## By room, the clears due a shrine since the last step: the room and its pile (the kind's, grown by
## its biome's depth), by the same index.
var due_rooms: PackedInt32Array = PackedInt32Array()
var due_piles: PackedInt32Array = PackedInt32Array()
## The shrines standing in the world: each one's room and where (world pixels), by the same index.
var rooms: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
## The run's chance's purpose for the slot a seat's pile takes among its shrine's choices.
const SEATS: int = 4
const SLOT_PURPOSE: StringName = &"shrine_pile_slot"

## By seat: the Hollow piles it took this run (its streak).
var taken: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: the pile slots it rolled this run (`SLOT_PURPOSE`'s counter).
var slot_rolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if taken.size() != SEATS or slot_rolls.size() != SEATS:
		return "not one for each player"
	return RunKeep.uneven(self, [[&"due_rooms", &"due_piles"], [&"rooms", &"at"]])


## The slot (0 to `others`, each as likely) seat `seat`'s pile takes among its `others` power choices,
## rolled with `sim`'s chance under SLOT_PURPOSE and counted.
func pile_slot(sim: Sim, seat: int, others: int) -> int:
	var slot: int = sim.chance_int(SLOT_PURPOSE, seat, slot_rolls[seat], others + 1)
	slot_rolls[seat] += 1
	return slot


## Room `room`'s clear offers a shrine's pile of `pile` (grown already): due at the next roll of it.
func due(room: int, pile: int) -> void:
	var i: int = due_rooms.find(room)
	if i >= 0:
		due_piles[i] = pile
		return
	due_rooms.append(room)
	due_piles.append(pile)


## The pile due at room `room`'s clear, no longer due: -1 when its clear offers no shrine.
func pile_due(room: int) -> int:
	var i: int = due_rooms.find(room)
	if i < 0:
		return -1
	var pile: int = due_piles[i]
	due_rooms.remove_at(i)
	due_piles.remove_at(i)
	return pile


## Room `room`'s shrine stands at `where` (once a room: a second roll there keeps the first's place).
## Its index.
func stand(room: int, where: Vector2) -> int:
	var i: int = index_of(room)
	if i >= 0:
		return i
	rooms.append(room)
	at.append(where)
	return rooms.size() - 1


## The index of room `room`'s shrine standing (-1: none).
func index_of(room: int) -> int:
	return rooms.find(room)


## Every shrine gone (its world went). The piles due stay: their clears are rolled, waiting.
func clear() -> void:
	rooms.clear()
	at.clear()


## Room `room`'s shrine gone (the party left it for good); false when none stood there.
func remove(room: int) -> bool:
	var i: int = index_of(room)
	if i < 0:
		return false
	rooms.remove_at(i)
	at.remove_at(i)
	return true


## The shrines standing in `area` gone (a pocket world closed); the rooms they stood in.
func clear_in(area: Rect2) -> PackedInt32Array:
	var gone := PackedInt32Array()
	var i: int = 0
	while i < rooms.size():
		if area.has_point(at[i]):
			gone.append(rooms[i])
			rooms.remove_at(i)
			at.remove_at(i)
		else:
			i += 1
	return gone


## Seat `seat` took a Hollow pile: its streak grows.
func took(seat: int) -> void:
	if seat >= 0 and seat < taken.size():
		taken[seat] += 1


## The pile `base` (grown already) for one seat of `players` present, at the run's scale with the
## pacts' shares `shares_bp`, by `rules`: before the seat's streak.
static func pile_for(rules: MetaRules, base: int, shares_bp: int, players: int) -> int:
	if rules == null:
		return maxi(base, 0)
	return MetaRules.times(MetaRules.dropped_pile(base, shares_bp), rules.party_bp(players))


## Seat `seat`'s pile `pile` (as `pile_for` gave it) with its streak now, by `rules`.
func shown_pile(rules: MetaRules, seat: int, pile: int) -> int:
	if rules == null or seat < 0 or seat >= taken.size():
		return maxi(pile, 0)
	return MetaRules.times(pile, rules.streak_bp(taken[seat]))


## Where a shrine stands among the reward spots `spots` (by seat; INF: none): their middle, or INF when
## none is given.
static func place_of(spots: PackedVector2Array) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var count: int = 0
	for spot: Vector2 in spots:
		if spot.is_finite():
			sum += spot
			count += 1
	return (sum / float(count)).round() if count > 0 else Vector2.INF
