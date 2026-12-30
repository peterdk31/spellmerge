class_name GatherDoors
extends RefCounted
## A biome's gather doors (connected biomes CB7, docs/milestones/connected-biomes.md, decisions 7, 23
## and 25): the doors that open only when the party is there together. Flow's state (it holds one, as
## it holds its `RoomLife`); pure rules on it. Flow moves the bodies and sends the room events.
##
## - **A gated room** is one whose kind has a door (`RoomKind.door`): DOOR_GATHER (a challenge room)
##   or DOOR_GATE (the boss's). Each mouth where a bridge of its biome meets it is one of its doors
##   (a join to another biome's is `WorldJoins`'), shut
##   (`RoomGrid.shut_mouth`: a wall to everything, a wizard too) until the room opens.
## - **At a door** is on its bridge (a wizard's own body whose place, `Actor.room`, is that bridge's,
##   or the gated room's own while it is shut, beside that door's mouth: its lip outside the shut
##   mouth, where its place reaches),
##   counted where the wizard's own body stands, as the row run's exits are (a seat driving another
##   body holds the party until it comes back). **Standing** is not downed (one falling into a hole
##   stands: the party waits for its return).
## - **A gather door opens** when there is a standing wizard of its biome and every one is at it
##   (`count_doors`; open-world OW12, decision 17: a wizard counts in the biome Flow's `biome_of` says,
##   and one in another biome, or in none, is not waited for). **The gate** also stays shut (`held`)
##   while a sealed fight of its biome holds a wizard, downed or standing (decision 25), and while the
##   boss behind it waits for one before it (`hold`; the wizard's castle CS8b: `WorldBosses.waits`). As a room
##   opens (`open`), all its doors open: who comes in is Flow's (a gather door's standing wizards, the
##   gate's its biome's, downed too, onto its player spawns; the boss's gate invites the rest,
##   `BossJoins`).
## - **The portal home** (decision 7): a room whose kind has `RoomKind.portal_home` (the boss's),
##   cleared, opens a portal on its floor (`open_portal`); once every standing wizard stands in it,
##   the run is won and ends back in the hub (`count_portal`, Flow's). **The last gate** (open-world
##   OW12), a world of more biomes' portal home, opens where the last boss fell
##   (`WorldJoins.last_boss_fell_in`); it counts its own biome's standing wizards (`count_portal`'s
##   `counts`), and Flow brings the rest.
## - **The view** is told each door as it changes (`gather_door_shown`: its rule, its area, who is
##   gathered of who stands, held, open), the portal after the doors; and door -1 when every door is
##   forgotten (the biome left, a restore: the doors are told again at the next count). Never read
##   back by the simulation.

const EventsScript := preload("res://core/events/events.gd")

## A room's rule (`rules`): none, a gather door, the gate.
const RULE_NONE: int = 0
const RULE_GATHER: int = 1
const RULE_GATE: int = 2
## No room (`count_doors`), no portal (`portal_room`), every door (`gather_door_shown`'s door -1).
const NONE: int = -1
## How far round a door's mouth its room's lip counts as at that door (a room's place reaches up to
## 16 px past its socket, CB2; and a wizard's half).
const LIP_REACH: float = 24.0
## The portal home's floor: a square this wide round its middle (as a room exit's area).
const PORTAL_SIZE: Vector2 = Vector2(48.0, 48.0)

## Not state: the bus (set by Flow), each door's mouth in the world (laid from the map, `lay`), and
## what the view was last told of each door (only drawn, so a game whose state a snapshot replaced
## tells it again).
## And scratch of a count (`_wizard_*`: the party read once a count, not once a door).
const DERIVED: Array[StringName] = [&"events", &"_mouths", &"_shown", &"_wizard_biome", &"_wizard_room", &"_wizard_at", &"_wizard_flags"]

## A saved run keeps (`RunKeep`, by `KeptWorld`) which rooms' doors opened, and the portal home; the doors are the map's.
const SAVED: Array[StringName] = [&"opened", &"portal_room", &"portal_area"]
const ANEW: Array[StringName] = [&"rules", &"homes", &"waiting", &"door_rooms", &"door_bridges", &"door_ends", &"biomes"]

var events: EventsScript = null
## Each room's rule (RULE_*), by its number; 1 in `opened` once it opened; 1 in `homes` for a room
## that opens the portal home once cleared.
var rules: PackedByteArray = PackedByteArray()
var opened: PackedByteArray = PackedByteArray()
var homes: PackedByteArray = PackedByteArray()
## 1 for a room whose gate waits for another room's boss (`hold`).
var waiting: PackedByteArray = PackedByteArray()
## Each door: the room it leads into, and the bridge (and which end of it) whose mouth it is.
var door_rooms: PackedInt32Array = PackedInt32Array()
var door_bridges: PackedInt32Array = PackedInt32Array()
var door_ends: PackedInt32Array = PackedInt32Array()
## The portal home, open once it is there: the room it stands in (NONE: none yet) and its floor in the world.
var portal_room: int = NONE
var portal_area: Rect2 = Rect2()
## Each room's biome in the world (open-world OW12; empty: every room the start biome's).
var biomes: PackedByteArray = PackedByteArray()
var _mouths: Array[Rect2] = []
var _shown: PackedInt32Array = PackedInt32Array()
## A count's party, read once (`count_doors`): each wizard's biome (`biome_of`; ANY_BIOME with none),
## its room (`Actor.room`), its place in the world and its flags (WIZARD_*).
var _wizard_biome: PackedInt32Array = PackedInt32Array()
var _wizard_room: PackedInt32Array = PackedInt32Array()
var _wizard_at: PackedVector2Array = PackedVector2Array()
var _wizard_flags: PackedByteArray = PackedByteArray()
## A wizard's flags (`_wizard_flags`): in a sealed fight's room; standing (not downed).
const WIZARD_SEALED: int = 1
const WIZARD_STANDING: int = 2
## A wizard counted at every door (no `biome_of`).
const ANY_BIOME: int = -2


## A biome's doors begin (every door shut, no portal): `map`'s rooms, each with its rule of
## `room_rules` (RULE_*, by room) and its portal mark of `room_homes`; a door at each mouth of a gated
## room. Laid into the grid by `lay`.
func begin(map: BiomeMap, room_rules: PackedByteArray, room_homes: PackedByteArray) -> void:
	clear()
	var count: int = map.rooms() if map != null else 0
	rules = room_rules.duplicate()
	rules.resize(count)
	homes = room_homes.duplicate()
	homes.resize(count)
	opened.resize(count)
	opened.fill(0)
	waiting.resize(count)
	waiting.fill(0)
	if map == null:
		return
	biomes = map.room_biomes.duplicate()
	for bridge in map.bridges():
		# A join between two biomes is no door of its room: its mouths are `WorldJoins`' (a main join
		# leaves its near biome's boss room, the owner's 2026-12-15, and stays barred until the boss
		# falls, never opened with the boss's gate).
		if map.join_of(bridge) != BiomeMap.JOIN_NONE:
			continue
		for end in 2:
			var room: int = map.end_room(bridge, end)
			if room >= 0 and room < count and rules[room] != RULE_NONE:
				door_rooms.append(room)
				door_bridges.append(bridge)
				door_ends.append(end)


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "" if portal_room >= NONE and portal_room < maxi(opened.size(), 1) else "a portal home in no room"


## No biome: no door, no portal (the view told every door is forgotten, when it had one).
func clear() -> void:
	var had: bool = not door_rooms.is_empty() or portal_room != NONE
	rules.resize(0)
	opened.resize(0)
	homes.resize(0)
	waiting.resize(0)
	door_rooms.resize(0)
	door_bridges.resize(0)
	door_ends.resize(0)
	biomes.resize(0)
	portal_room = NONE
	portal_area = Rect2()
	_mouths.clear()
	_shown.resize(0)
	if had:
		_forget()


## How many doors there are (the portal not among them).
func doors() -> int:
	return door_rooms.size()


## The rule of room `room` (RULE_NONE out of the biome).
func rule_of(room: int) -> int:
	return rules[room] if room >= 0 and room < rules.size() else RULE_NONE


## True once room `room` opened (a room with no door: never shut, so yes).
func is_open(room: int) -> bool:
	return rule_of(room) == RULE_NONE or opened[room] != 0


## Room `room`'s gate waits for another boss (`waits`), or no more.
func hold(room: int, waits: bool) -> void:
	if room >= 0 and room < waiting.size():
		waiting[room] = 1 if waits else 0


## True while room `room`'s gate waits for another room's boss.
func is_waiting(room: int) -> bool:
	return room >= 0 and room < waiting.size() and waiting[room] != 0


## True when room `room` opens the portal home once cleared.
func opens_home(room: int) -> bool:
	return room >= 0 and room < homes.size() and homes[room] != 0


## The biome of room `room` (0 out of a world's map: the start biome's).
func biome_of_room(room: int) -> int:
	return biomes[room] if room >= 0 and room < biomes.size() else 0


## The world rectangle of door `door`'s mouth (laid by `lay`; empty before).
func mouth_of(door: int) -> Rect2:
	return _mouths[door] if door >= 0 and door < _mouths.size() else Rect2()


## Lay the doors into `grid` from the biome laid in `world` (as the biome starts, and after a restore:
## the grid's layers are not state): each door's mouth found, shut while its room is not open, open
## once it is.
func lay(world: BiomeWorld, grid: RoomGrid) -> void:
	_mouths.clear()
	for door in doors():
		_mouths.append(world.mouth_rect(door_bridges[door], door_ends[door]) if world != null else Rect2())
	if grid == null:
		return
	for door in doors():
		grid.shut_mouth(_mouths[door], not is_open(door_rooms[door]))


## The doors laid again into `grid` within its relay's window (a laying's, open-world OW10c: Flow's
## `_retell_grid`): only the mouths that reach the window, from the mouths `lay` found (the map's).
## False, nothing laid, when `lay` found none yet (the caller lays them all).
func relay(grid: RoomGrid) -> bool:
	if _mouths.size() != doors():
		return false
	for door in doors():
		if grid.relay_touches(_mouths[door]):
			grid.shut_mouth(_mouths[door], not is_open(door_rooms[door]))
	return true


## Count `party` (the wizards) at the doors of the rooms not yet open, `life` the rooms' state
## (`rooms()` of them, whose bridges' places follow), tell the view what changed, and return the room
## whose door every standing wizard of its biome is at, free to open (a gate not held), or NONE.
## `biome_of` (a callable of an `Actor`: its biome, or NONE for none) says where each wizard counts
## (open-world OW12); none given, every wizard counts at every door.
func count_doors(party: Array[Node2D], life: RoomLife, biome_of: Callable = Callable()) -> int:
	var found: int = NONE
	# The party read once (its biome asked once a wizard, not once a door: the performance pass of
	# 2026-12-13), each door then counted from these, in the party's order as before.
	var wizards: int = _read_party(party, life, biome_of)
	for door in doors():
		var room: int = door_rooms[door]
		var biome: int = biome_of_room(room)
		var at_door: int = life.rooms() + door_bridges[door] if life != null else NONE
		var standing: int = 0
		var held: bool = false
		var gathered: int = 0
		for w in wizards:
			if _wizard_biome[w] != ANY_BIOME and _wizard_biome[w] != biome:
				continue
			var flags: int = _wizard_flags[w]
			if flags & WIZARD_SEALED != 0:
				held = true
			if flags & WIZARD_STANDING == 0:
				continue
			standing += 1
			# On its bridge, or on the lip of its room outside the shut mouth (the room's place
			# reaches past its socket; nobody is further in before it opens).
			var on: int = _wizard_room[w]
			if on == at_door or (on == room and not is_open(room) and mouth_of(door).grow(LIP_REACH).has_point(_wizard_at[w])):
				gathered += 1
		var gate_held: bool = rules[room] == RULE_GATE and (held or is_waiting(room))
		if not is_open(room):
			if found == NONE and standing > 0 and gathered == standing and not gate_held:
				found = room
		_tell(door, _rule_name(rules[room]), mouth_of(door), gathered, standing, gate_held and not is_open(room), is_open(room))
	return found


## `party` read for a count (`_wizard_*`, in its order; `life` and `biome_of` as `count_doors`'s): how
## many wizards.
func _read_party(party: Array[Node2D], life: RoomLife, biome_of: Callable) -> int:
	if _wizard_biome.size() < party.size():
		_wizard_biome.resize(party.size())
		_wizard_room.resize(party.size())
		_wizard_at.resize(party.size())
		_wizard_flags.resize(party.size())
	var count: int = 0
	for wizard: Node2D in party:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null:
			continue
		var biome: int = ANY_BIOME
		if biome_of.is_valid():
			# A biome's number, or NONE (in none: counted at no door).
			biome = int(biome_of.call(actor))
		var flags: int = 0
		if life != null and life.has(actor.room, RoomLife.SEALED):
			flags |= WIZARD_SEALED
		if not actor.is_downed():
			flags |= WIZARD_STANDING
		_wizard_biome[count] = biome
		_wizard_room[count] = actor.room
		_wizard_at[count] = actor.local_place()
		if actor.is_gone():
			# It counts as a standing wizard, at no door until it is back.
			_wizard_room[count] = RoomGrid.NO_PLACE
		_wizard_flags[count] = flags
		count += 1
	return count


## True when world point `at` (local to the world, as `Actor.local_place`) is on room `room`'s lip at one
## of its doors (within LIP_REACH of its mouth: where a wizard at that door stands in the room's place).
## A wizard in the room's place and at none of them came in past its doors (Void Step: Flow's
## `_step_biome`).
func at_lip(room: int, at: Vector2) -> bool:
	for door in doors():
		if door_rooms[door] == room and mouth_of(door).grow(LIP_REACH).has_point(at):
			return true
	return false


## Room `room` opens: every door of it, in `grid` too, and the view told.
func open(room: int, grid: RoomGrid) -> void:
	if rule_of(room) == RULE_NONE:
		return
	opened[room] = 1
	for door in doors():
		if door_rooms[door] != room:
			continue
		if grid != null:
			grid.shut_mouth(mouth_of(door), false)
		var last: int = _shown[door] if door < _shown.size() else 0
		_tell(door, _rule_name(rules[room]), mouth_of(door), maxi(last, 0) & 15, (maxi(last, 0) >> 4) & 15, false, true)


## The portal home opens in room `room`, its floor centred on `middle` (once: a second is ignored).
func open_portal(room: int, middle: Vector2) -> void:
	if portal_room != NONE:
		return
	portal_room = room
	portal_area = Rect2(middle - PORTAL_SIZE * 0.5, PORTAL_SIZE)


## True while the portal home stands open, a standing wizard is there and every one stands in it
## (where its own body is): the run is won (a last gate: every standing wizard of its biome, `counts`
## a callable of an `Actor`, true for one counted; none given, every one). The view is told who is
## gathered.
func count_portal(party: Array[Node2D], counts: Callable = Callable()) -> bool:
	if portal_room == NONE:
		return false
	var standing: int = 0
	var gathered: int = 0
	for wizard: Node2D in party:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or actor.is_downed() or (counts.is_valid() and not bool(counts.call(actor))):
			continue
		standing += 1
		if not actor.is_gone() and portal_area.has_point(actor.local_place()):
			gathered += 1
	_tell(doors(), RoomKind.DOOR_PORTAL_HOME, portal_area, gathered, standing, false, true)
	return standing > 0 and gathered == standing


## True when every standing wizard of `party` stands in the open portal home (one at least), none
## still materializing there (one brought in by the last gate is seen arriving before the run ends).
func all_in_portal(party: Array[Node2D]) -> bool:
	if portal_room == NONE:
		return false
	var standing: int = 0
	for wizard: Node2D in party:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or actor.is_downed():
			continue
		standing += 1
		if not portal_area.has_point(actor.local_place()) or actor.is_spawning() or actor.is_gone():
			return false
	return standing > 0


## After a snapshot was restored: the view forgets every door, to draw each as it stands when told it
## again (`tell_all`, by Flow once the mouths are laid again, `lay`).
func rebuild_derived() -> void:
	_shown.resize(0)
	_forget(true)


## Tell the view every door and the portal as they stand now, opening nothing (after a restore, which
## may stand still for a while: a boss's intro, a pause; `biome_of` and `counts` as `count_doors`'s
## and `count_portal`'s).
func tell_all(party: Array[Node2D], life: RoomLife, biome_of: Callable = Callable(), counts: Callable = Callable()) -> void:
	count_doors(party, life, biome_of)
	count_portal(party, counts)


static func _rule_name(rule: int) -> StringName:
	match rule:
		RULE_GATHER:
			return RoomKind.DOOR_GATHER
		RULE_GATE:
			return RoomKind.DOOR_GATE
	return RoomKind.DOOR_NONE


## Door `door` told to the view, when it differs from what it was last told.
func _tell(door: int, rule: StringName, area: Rect2, gathered: int, standing: int, held: bool, is_opened: bool) -> void:
	var key: int = mini(gathered, 15) | (mini(standing, 15) << 4) | ((1 if held else 0) << 8) | ((1 if is_opened else 0) << 9)
	if _shown.size() <= door:
		var from: int = _shown.size()
		_shown.resize(door + 1)
		for at in range(from, door + 1):
			_shown[at] = -1
	if _shown[door] == key:
		return
	_shown[door] = key
	if events != null:
		events.gather_door_shown.emit(door, rule, area, gathered, standing, held, is_opened)


## Every door forgotten (door NONE); `restored`: what is told next is drawn as it stands (`open` true).
func _forget(restored: bool = false) -> void:
	if events != null:
		events.gather_door_shown.emit(NONE, &"", Rect2(), 0, 0, false, restored)
