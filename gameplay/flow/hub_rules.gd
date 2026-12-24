class_name HubRules
extends RefCounted
## The hub's rules (online lobby L1/L2, props W8c, docs/milestones/props.md, "W8c: a room
## foundation"): who stands on the teleporter stone and on the multiplayer altar, read from the props
## standing in the room by what they are (`PropBase.role`: ROLE_RUN_START, ROLE_PARTY_ALTAR), each
## stood on where its own area is (`PropBase.area_rect`), never by a content id; the stone lit while
## every wizard of the hub stands on one, asked of each stone by the bus (`prop_state_requested`:
## LIT, UNLIT, the states a `run_start` prop has; one ASLEEP, the great rune circle before the hub
## is woken, is asked only for LIT: hub awakening HA3). It tells the party where it is (`hub_changed`),
## the HUD who stands on the altar (`altar_changed`), the view where the altar is (`altar_placed`),
## the stone's count (`start_stone_changed`) and where the stone is (`start_stone_placed`). The guide (ROLE_GUIDE, the Runekeeper: hub awakening
## HA-N) is read the same way: where it stands and what it says (`guide_placed`), which seats' wizards
## stand in its talking reach (`guide_near_changed`), and its pulses as it enters each
## (`awakening_pulsed`), or the level it is at when no pulse was just told (`awakening_level`: 0 as the
## hub starts, a restore), and whether the hub's dark is shown (`hub_dark_shown`: until the third
## pulse; hub awakening HA5). A prop that keeps a hub place (`PropBase.place`, meta progression MP6:
## the Runekeeper's) tells each seat whose wizard stands within its place zone (`place_reach` from its
## feet; the nearest, the first on a tie) that it is there (`place_near_changed`), so the HUD opens
## that seat's place menu on its A; so does a place with no prop (`count`'s `spots`, room pixels: an
## islet's coast socket while the islet waits to be raised, meta progression MP7, `HubIslets`), within
## SPOT_REACH of the spot. All of that is for the view: talking changes nothing in the game. (The
## lectern of run generation RG7 and its start depth went with the row map, connected biomes CB8: a
## biome's run starts in its start room.)
## Flow's state (it holds one), counted by Flow each tick and as a wizard joins or leaves.

const EventsScript := preload("res://core/events/events.gd")
const PlayerScript := preload("res://gameplay/player/player.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## What a prop is to these rules (`PropBase.role`), and the states a `run_start` prop has.
const ROLE_RUN_START: StringName = &"run_start"
const ROLE_PARTY_ALTAR: StringName = &"party_altar"
const LIT: StringName = &"lit"
const UNLIT: StringName = &"unlit"
## The state a `run_start` prop may start in, asleep until something wakes it (the great rune circle,
## woken by void: hub awakening HA3). Asleep it still starts a run: it is asked for LIT when every
## wizard is in, and otherwise left alone, so the first tick never wakes it; once lit and left, it is
## asked for UNLIT, so a circle that was used stays awake. A prop with no ASLEEP state never is.
const ASLEEP: StringName = &"asleep"
const SEATS: int = 4
## The prop that guides the staffs that land, and talks (`PropBase.ROLE_GUIDE`).
const ROLE_GUIDE: StringName = PropBase.ROLE_GUIDE
## The guide's states by the awakening's level: its pulses (level 1 to 3, each told as it is entered)
## and its rests (level 0 to 3), the Runekeeper's (content/props/runekeeper/).
const PULSES: Array[StringName] = [&"pulse_1", &"pulse_2", &"pulse_3"]
const RESTS: Array[StringName] = [&"smoulder", &"stirred", &"roused", &"awake"]
## `_guide_sent` before anything was told (no actor has it).
const UNTOLD: int = -2
## A seat's place before anything was told (no place has the id).
const UNTOLD_PLACE: StringName = &"?"
## How near a place's spot (`count`'s `spots`: an islet's coast socket, meta progression MP7) a wizard's
## feet are that it stands at it, and how far over the spot its hint sits.
const SPOT_REACH: float = 40.0
const SPOT_HINT: Vector2 = Vector2(0.0, -24.0)

## Not state: what was last told, only drawn or heard outside the simulation, so a game whose state
## a snapshot replaced tells it again (DERIVED).
const DERIVED: Array[StringName] = [&"_stone_sent", &"_altar_sent", &"_hub_sent", &"_place_sent", &"_place_stands", &"_stone_place_sent", &"_stone_stands", &"_guide_sent", &"_guide_at_sent", &"_lines_sent", &"_near_sent", &"_level_sent", &"_dark_sent", &"_places_sent", &"_places_at_sent"]

## The wizards on a stone and in the hub at the last count (none out of the hub).
var standing: int = 0
var wizards: int = 0
var _stone_sent: Vector2i = Vector2i(-1, -1)
var _altar_sent: int = -1
var _hub_sent: bool = false
var _place_stands: bool = false
var _place_sent: Vector2 = Vector2.ZERO
## Whether a stone stood and where, as last told (`start_stone_placed`).
var _stone_stands: bool = false
var _stone_place_sent: Vector2 = Vector2.ZERO
## The guide last told (its actor id, where its box sits, its lines), the seats last told in its reach
## and the awakening's level last told (-1: none, so the next is told as the hub's start).
var _guide_sent: int = UNTOLD
var _guide_at_sent: Vector2 = Vector2.ZERO
var _lines_sent: GuideLines = null
var _near_sent: int = -1
var _level_sent: int = -1
## Whether the hub's dark was last told shown (1), not shown (0) or not told yet (-1).
var _dark_sent: int = -1
## By seat: the place its wizard stands at as last told (`place_near_changed`; UNTOLD_PLACE: not yet),
## and where its hint sits.
var _places_sent: Array[StringName] = [UNTOLD_PLACE, UNTOLD_PLACE, UNTOLD_PLACE, UNTOLD_PLACE]
var _places_at_sent: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## True while every wizard of the hub stands on a stone, and there is one.
func is_lit() -> bool:
	return wizards > 0 and standing == wizards


## Where standing on a prop of `data` whose feet are at `at` counts, in room pixels (empty: none).
static func area_at(data: PropBase, at: Vector2) -> Rect2:
	var area: Rect2 = data.area_rect() if data != null else Rect2()
	return Rect2(area.position + at, area.size) if area.has_area() else Rect2()


## Where standing on the first prop of `role` a room places counts (`RoomPlaces`; tests and tools).
static func area_of(places: RoomPlaces, role: StringName) -> Rect2:
	for i in places.placed.size():
		var data := places.placed[i] as PropBase
		if data != null and data.role == role:
			return area_at(data, places.placed_at[i])
	return Rect2()


## Count `party` (the wizards, by seat through their controller) on the props of `contents` while
## `in_hub`, ask the stones to light or go out when that changes, and tell what changed.
##
## `spot_places` and `spots` (room pixels; the same length): the places with no prop and where each is
## (the islets' coast sockets, `HubIslets.spots`), stood at within SPOT_REACH.
func count(in_hub: bool, party: Array[Node2D], contents: RoomContents, events: EventsScript, spot_places: Array[StringName] = [], spots: PackedVector2Array = PackedVector2Array()) -> void:
	standing = 0
	wizards = 0
	var at_altar: int = 0
	var near_guide: int = 0
	# Props, each an Actor (`RoomContents.with_role`: an engine-typed array, filled in a step).
	var stones: Array[Node2D] = []
	var altars: Array[Node2D] = []
	var guide: Actor = null
	var keepers: Array[Node2D] = []
	if in_hub:
		keepers = contents.with_place()
		stones = contents.with_role(ROLE_RUN_START)
		altars = contents.with_role(ROLE_PARTY_ALTAR)
		var guides: Array[Node2D] = contents.with_role(ROLE_GUIDE)
		guide = guides[0] as Actor if not guides.is_empty() else null
		var reach: float = guide.prop.lines.reach if guide != null and guide.prop != null and guide.prop.lines != null else -1.0
		for wizard: Node2D in party:
			if not is_instance_valid(wizard):
				continue
			wizards += 1
			if wizard is Actor and (wizard as Actor).is_gone():
				# Nowhere until it is back: it stands on nothing.
				continue
			if _on_any(stones, Actor.local_place_of(wizard)):
				standing += 1
			var controller: PlayerScript = PlayerScript.of(wizard)
			var seat: int = controller.seat if controller != null else -1
			if seat >= 0 and seat < SEATS and _on_any(altars, Actor.local_place_of(wizard)):
				at_altar |= 1 << seat
			if seat >= 0 and seat < SEATS and reach >= 0.0 and Actor.place_of(wizard).distance_to(Actor.place_of(guide)) <= reach:
				near_guide |= 1 << seat
	if events == null:
		return
	# Where the party is, for whoever lets other machines join it (net/): told as it changes.
	if in_hub != _hub_sent:
		_hub_sent = in_hub
		events.hub_changed.emit(in_hub)
	# Who stands on the altar is told to the HUD only (A there opens the room, net/'s to do).
	if at_altar != _altar_sent:
		_altar_sent = at_altar
		events.altar_changed.emit(at_altar)
	# Where the first altar is, for what the view draws over it (the room's code).
	var stands: bool = not altars.is_empty()
	var place: Vector2 = Vector2.ZERO
	if stands:
		var area: Rect2 = area_at((altars[0] as Actor).prop, Actor.local_place_of(altars[0]))
		place = Vector2(area.get_center().x, area.position.y)
	if stands != _place_stands or place != _place_sent:
		_place_stands = stands
		_place_sent = place
		events.altar_placed.emit(stands, place)
	# Where the first stone is, for the HUD's prompts over it.
	var stone_stands: bool = not stones.is_empty()
	var stone_place: Vector2 = Vector2.ZERO
	if stone_stands:
		var stone_area: Rect2 = area_at((stones[0] as Actor).prop, Actor.local_place_of(stones[0]))
		stone_place = Vector2(stone_area.get_center().x, stone_area.position.y)
	if stone_stands != _stone_stands or stone_place != _stone_place_sent:
		_stone_stands = stone_stands
		_stone_place_sent = stone_place
		events.start_stone_placed.emit(stone_stands, stone_place)
	_tell_guide(guide, near_guide, events)
	var offered: Array[StringName] = []
	if in_hub:
		offered = spot_places
	_tell_places(party, keepers, events, offered, spots)
	var lit: bool = is_lit()
	# Asked whenever a stone is not in the state wanted (a stone stood again, or one that left it
	# by its own triggers, follows at once); an asleep one only to light.
	var want: StringName = LIT if lit else UNLIT
	for body in stones:
		var stone := body as Actor
		if stone.state_triggers == null:
			continue
		var at: StringName = stone.state_triggers.state_id()
		if at != want and (lit or at != ASLEEP):
			events.prop_state_requested.emit(stone.id, want)
	var now := Vector2i(standing, wizards)
	if now != _stone_sent:
		_stone_sent = now
		events.start_stone_changed.emit(standing, wizards, lit)


## Tell each seat what changed of the place its wizard (of `party`) stands at among `keepers` (the props
## keeping a place, `RoomContents.with_place`; none out of the hub) and the `spots` of `spot_places`:
## the nearest whose reach its feet are within, the first on a tie; `&""` for none or a seat with no
## wizard.
func _tell_places(party: Array[Node2D], keepers: Array[Node2D], events: EventsScript, spot_places: Array[StringName], spots: PackedVector2Array) -> void:
	for seat in SEATS:
		var place: StringName = &""
		var at: Vector2 = Vector2.ZERO
		var wizard: Node2D = null
		for body: Node2D in party:
			if is_instance_valid(body):
				var controller: PlayerScript = PlayerScript.of(body)
				if controller != null and controller.seat == seat:
					wizard = body
					break
		if wizard != null and not (wizard is Actor and (wizard as Actor).is_gone()):
			var best: float = INF
			for node: Node2D in keepers:
				var keeper := node as Actor
				var far: float = Actor.place_of(wizard).distance_to(Actor.place_of(keeper))
				if far <= keeper.prop.place_reach and far < best:
					best = far
					place = keeper.prop.place
					at = Actor.place_of(keeper) + Vector2(0.0, keeper.prop.body_rect().position.y)
			for i in mini(spot_places.size(), spots.size()):
				var near: float = Actor.local_place_of(wizard).distance_to(spots[i])
				if near <= SPOT_REACH and near < best:
					best = near
					place = spot_places[i]
					at = Actor.place_of(wizard) - Actor.local_place_of(wizard) + spots[i] + SPOT_HINT
		if place != _places_sent[seat] or at != _places_at_sent[seat]:
			_places_sent[seat] = place
			_places_at_sent[seat] = at
			events.place_near_changed.emit(seat, place, at)


## Tell what changed of the guide `guide` (null: none, or out of the hub) with `near` the seats in its
## reach: where it stands and its lines, who is near, the awakening's level (a pulse just entered
## from the level before it as `awakening_pulsed`, any other change as `awakening_level`) and whether
## the hub's dark is shown (`hub_dark_shown`).
func _tell_guide(guide: Actor, near: int, events: EventsScript) -> void:
	var id: int = guide.id if guide != null else ActorsScript.NONE
	var at: Vector2 = Vector2.ZERO
	var lines: GuideLines = null
	if guide != null:
		at = Actor.place_of(guide) + Vector2(0.0, guide.prop.body_rect().position.y if guide.prop != null else 0.0)
		lines = guide.prop.lines if guide.prop != null else null
	if id != _guide_sent or at != _guide_at_sent or lines != _lines_sent:
		if id != _guide_sent:
			# Another guide: its level is told as a start (the view forgets the last one's).
			_level_sent = -1
		_guide_sent = id
		_guide_at_sent = at
		_lines_sent = lines
		events.guide_placed.emit(id, at, lines)
	if near != _near_sent:
		_near_sent = near
		events.guide_near_changed.emit(near)
	var level: int = -1
	var pulsed: bool = false
	if guide != null and guide.state_triggers != null:
		var state: StringName = guide.state_triggers.state_id()
		var pulse: int = PULSES.find(state)
		pulsed = pulse >= 0
		level = pulse + 1 if pulsed else RESTS.find(state)
	if level < 0:
		# No guide (or one in no state of the awakening's): the next level told is a start.
		_level_sent = -1
	elif level != _level_sent:
		# A pulse entered from a level told before it is told, and so is every pulse between: with no
		# cooldown (the owner, 2026-12-04) hits in one tick go through pulses 1 to 3 at once, and each
		# is told in order. (A pulse re-simulated after a restore to a level before it is told again: a
		# view replays it.) Anything else (a rest, a restore back, a start) is a level, no ring.
		if pulsed and _level_sent >= 0 and level > _level_sent:
			for passed in range(_level_sent + 1, level + 1):
				events.awakening_pulsed.emit(passed, Actor.place_of(guide))
		else:
			events.awakening_level.emit(level)
		_level_sent = level
	# Dark until the third pulse, told after it (the view's reveal rides that pulse's ring).
	var dark: int = 1 if level >= 0 and level < PULSES.size() else 0
	if dark != _dark_sent:
		_dark_sent = dark
		events.hub_dark_shown.emit(dark == 1)


static func _on_any(props: Array[Node2D], point: Vector2) -> bool:
	for prop in props:
		if area_at((prop as Actor).prop, Actor.local_place_of(prop)).has_point(point):
			return true
	return false
