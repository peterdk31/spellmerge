extends Node
## The Items area (autoload `Items`; items I6, docs/milestones/items.md, "The ground" and "Picking
## up"): what lies on the ground, and taking it. A row an item (`GroundItem`: its number, where it
## lies and its stack), state like any area's, the same on every machine, saved and restored with
## everything else. An item is not a body: nothing hits, pushes or is blocked by it. It belongs to
## the room it lies in: a run's start (one room a run) clears the ground.
##
## - **Laid:** the room's placements (`room_items_placed`, from flow: each `ItemStandIn`'s data, one
##   copy each, `ItemKinds.stack_of`), and a drop (`item_drop_requested`, from an actor's Inventory:
##   a card given back to a full bag), which lands a step from the body at the first free spot of
##   DIRECTIONS (no item lying there, no wall, no standing body's ground, no wall between:
##   `ProjectileManager`'s grid),
##   tried from the side away from the item the body would take next, the same on every machine.
##   A foe's loot (`loot_drop_requested`, from rewards; docs/milestones/run-loop.md, RL3a) lands the
##   same way from where it fell: shared, first come. At most LOOT_LYING_MOST drops lie in a biome:
##   past it the oldest still lying in that biome is gone (`_loot`, in the order laid), the biome a
##   row lies in worked out from its position (`biome_of`: the areas Flow tells, `biome_areas_told`;
##   open-world OW10a), so loot left on the floor of one biome stays while another fills.
## - **In reach:** each tick (its step, `Tick.STEPS` "Items", after the bodies moved) it finds, for
##   the body each seat drives, the item in reach (`PickupRule.nearest`; none for a body with no
##   Inventory or down) and says so when it changes (`item_near_changed`).
## - **Walked over** (the owner, 2026-11-19): a coin lying there is taken by the first body (seats
##   in order, each seat's driven body, standing, with room) whose feet come over it
##   (`PickupRule.walked_over`), into its own bag: one's own, never shared (a floor coin of the
##   Rewards area is the shared kind). A coin dropped waits for its dropper's feet to leave it first.
##   A foe's walk-over drop (`walk_over_drop_requested`, Rewards'; meta progression MP6b: a Mending
##   Drops potion) lies as its loot does and is taken the same way, into the bag of the first with room.
## - **Taken:** `take(actor, item)` gives the item to the actor's Inventory as the pickup rule says,
##   if it still lies in reach and there is room (`PickupRule.take`); keyed by actor, so a seat's
##   request (`item_take_requested`, a command at the tick's start: seats in order, so the first of
##   two takes it) is one caller and an AI another (`actor_take_requested`, items I9: during the
##   tick, as its brain decides). No room is `item_refused` for the seat.
## - **Looked at** (items I9): `ground_looked` asks what lies within a reach of some feet; `look`
##   fills the asker's `GroundSight` at once, nearest first, each with whether the pickup rule's
##   reach takes it. So the AI sees the ground without calling this area.
## - **Said:** `ground_item_changed` as each item is laid and goes, with its view (`view_of`: plain
##   values for Feel's look and the HUD's hint). After a snapshot is restored it says everything
##   again (`rebuild_derived`), for the looks of the machine it was restored on: gone for what they
##   drew that no longer lies there, then every row. The ground is cleared at a run's start (also
##   the one back to the main menu), never by a room left alone.
##
## It knows nothing of the HUD, the AI or `net/`, and calls no other area: it hears events, reads
## the actor table and asks the projectile manager's wall grid.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")

const SEATS: int = 4
## No item (`item_near_changed`'s and `nearest`'s none).
const NONE: int = -1
## What a take came to (`take`).
enum Take { TAKEN, GONE, NO_HOLDER, OUT_OF_REACH, NO_ROOM }
## How far from the feet a drop lands, then nearer if every way is blocked, in pixels; past both,
## at the feet.
const DROP_STEPS: PackedFloat32Array = [18.0, 9.0]
## The room an item takes on the ground: a drop's spot is free of walls this far round, and of
## every item lying there twice as far (no piles on the ground).
const DROP_RADIUS: float = 4.0
## The most foes' drops (`loot_drop_requested`) that lie in a biome at once; past it the oldest still
## lying goes, so the ground's state stays small (docs/milestones/run-loop.md, RL3a).
const LOOT_LYING_MOST: int = 64
## The ways a drop may land, clockwise from below (towards the camera); tried in order of how far
## each points away from the item the body would take next, this order on a tie.
const DIRECTIONS: Array[Vector2] = [
	Vector2(0.0, 1.0), Vector2(-0.70710678, 0.70710678), Vector2(-1.0, 0.0), Vector2(-0.70710678, -0.70710678),
	Vector2(0.0, -1.0), Vector2(0.70710678, -0.70710678), Vector2(1.0, 0.0), Vector2(0.70710678, 0.70710678),
]

## Not state: services, set up again, and what this machine's looks were told (core/sim/README.md).
const DERIVED: Array[StringName] = [&"events", &"actors", &"projectiles", &"spells", &"registry", &"frames", &"_said", &"_biome_areas"]

## The services. Only tests set these, before adding the node; otherwise the autoloads.
var events: EventsScript = null
var actors: ActorsScript = null
var projectiles: ProjectilesScript = null
var spells: SpellsScript = null
var registry: RegistryScript = null
var frames: FramesScript = null

## A saved run keeps (`RunKeep`, its record `RECORD`) what lies on the ground.
const RECORD: StringName = &"ground"
const SAVED: Array[StringName] = [&"_rows", &"_next_number", &"_loot"]
const ANEW: Array[StringName] = [&"_room", &"_near"]

## The room the ground is (`room_items_placed`'s; `&""` before one).
var _room: StringName = &""
## What lies on the ground, in the order it was laid (numbers rising).
var _rows: Array[GroundItem] = []
## The number the next item laid gets.
var _next_number: int = 0
## The item numbers this machine's looks were last told lie there (`ground_item_changed`): a
## restore tells them gone for those it no longer holds. Not state: what was said here.
var _said: Dictionary = {}
## The foes' drops still lying (their numbers), oldest first, for LOOT_LYING_MOST.
var _loot: PackedInt32Array = PackedInt32Array()
## The world's biomes' areas, by biome (`biome_areas_told`, Flow's, told again after a restore: the
## map's, not state here); none: the world is one biome.
var _biome_areas: Array[Rect2] = []
## By seat: the item last said in reach (`item_near_changed`), NONE for none.
var _near: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	SimArea.join(self, &"Items").steps(&"Items", step).renewed_by(begin_run)
	if events == null:
		events = EventBus.of(self)
	if actors == null:
		actors = get_node_or_null("/root/Actors") as ActorsScript
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectilesScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if frames == null:
		frames = get_node_or_null("/root/Frames") as FramesScript
	if frames != null:
		# What lies on the ground goes into a recording's header (core/sim/ground_loadout.gd).
		frames.set_ground_source(ground_now)
	if events == null:
		push_warning("Items: the Events autoload is missing, so nothing lies on the ground.")
		return
	events.room_items_placed.connect(_on_room_items_placed)
	events.biome_areas_told.connect(_on_biome_areas_told)
	events.pocket_closed.connect(_on_pocket_closed)
	events.run_checkpoint_asked.connect(_on_run_checkpoint_asked)
	events.run_checkpoint_tried.connect(_on_run_checkpoint_tried)
	events.run_checkpoint_given.connect(_on_run_checkpoint_given)
	events.item_drop_requested.connect(_on_item_drop_requested)
	events.loot_drop_requested.connect(_on_loot_drop_requested)
	events.item_place_requested.connect(_on_item_place_requested)
	events.walk_over_drop_requested.connect(_on_walk_over_drop_requested)
	events.ground_looked.connect(_on_ground_looked)
	events.actor_take_requested.connect(_on_actor_take_requested)
	# A command, heard at the tick's start (core/events, online-ready N2).
	events.listen(&"item_take_requested", _on_item_take_requested)


## A run's start (one room a run): the ground is cleared, every item said gone, and the area is a
## fresh one's.
func begin_run() -> void:
	clear()
	SimFresh.renew(self)


## Nothing lies on the ground any more, and no seat has an item in reach (each said).
func clear() -> void:
	var gone: Array[GroundItem] = _rows.duplicate()
	_rows.clear()
	_loot.clear()
	for row: GroundItem in gone:
		_say_gone(row)
	for seat in SEATS:
		_set_near(seat, NONE)


## The tick's step: what lies here recharges on (`ItemStack.step_recharge`: an active relic dropped
## mid-recharge keeps recharging on the ground, the owner's of 2026-11-20); then each seat's driven
## body takes the coins and walk-over drops it walks over (seats in order), then the item in reach of it, said when it
## changed.
func step(delta: float) -> void:
	for row: GroundItem in _rows:
		if row.stack.recharge_left > 0.0:
			row.stack.step_recharge(delta)
	for seat in SEATS:
		var found: int = NONE
		var body: Actor = _holder(actors.actor_of_seat(seat)) if actors != null else null
		if body != null and body.is_present():
			_walk_over(body)
			var at: int = PickupRule.nearest(_rows, body.place())
			if at >= 0:
				found = _rows[at].number
		_set_near(seat, found)


# --- Laying and taking -----------------------------------------------------------------

## Lay `stack` (a copy of it) at `at`, shown as `title` (empty: its content's name); over a hole, at
## the nearest ground instead (hub rework HR-H2). Returns its number.
## Taken by walking over it when `walk_over` (`GroundItem.walk_over`), else as its kind is.
func lay(stack: ItemStack, at: Vector2, title: String = "", walk_over: bool = false) -> int:
	if projectiles != null and projectiles.grid().touches_hole(at, DROP_RADIUS):
		# Nothing lies over a hole (hub rework HR-H2): it lands at the nearest ground.
		at = projectiles.grid().nearest_ground(at, DROP_RADIUS)
	var row := GroundItem.make(_next_number, at, stack.copy(), title, walk_over)
	_next_number += 1
	_rows.append(row)
	_say_laid(row)
	return row.number


## Give the item `item` to the actor `actor` (its Inventory), as the pickup rule says: it must
## still lie there and in reach of the actor's feet, and the rule must find room. Returns what it
## came to; only TAKEN changes anything.
func take(actor: int, item: int) -> Take:
	var at: int = _index_of(item)
	if at < 0:
		return Take.GONE
	var body: Actor = _holder(actor)
	if body == null or not body.is_present():
		return Take.NO_HOLDER
	var row: GroundItem = _rows[at]
	if not PickupRule.in_reach(body.place(), row.at):
		return Take.OUT_OF_REACH
	if not PickupRule.take(body.inventory, row.stack):
		return Take.NO_ROOM
	_rows.remove_at(at)
	_say_gone(row)
	_say_picked(body, row)
	return Take.TAKEN


## Fill `sight` with what lies within `reach` of `feet` (`GroundSight`: the nearest first, the
## lower number on a tie, at most its MOST), each marked in reach as the pickup rule says.
func look(feet: Vector2, reach: float, sight: GroundSight) -> void:
	sight.clear()
	var most: float = reach * reach
	for row: GroundItem in _rows:
		var far: float = feet.distance_squared_to(row.at)
		if far <= most:
			sight.add(row.number, row.at, far, PickupRule.in_reach(feet, row.at), row.stack)


## Where a drop from feet at `feet` lands: a step away (DROP_STEPS), the first free way of
## DIRECTIONS taken from the side away from `away` (the item the body would take next; none: from
## below), at the feet when every way is blocked (by walls or by items lying there).
func drop_spot(feet: Vector2, away: Vector2 = Vector2.INF) -> Vector2:
	var order: Array[int] = _ways_from(feet, away)
	for distance in DROP_STEPS:
		for way: int in order:
			var spot: Vector2 = feet + DIRECTIONS[way] * distance
			if _free(feet, spot):
				return spot
	return feet


## What lies on the ground: a copy of each row, in the order laid.
func lying() -> Array[GroundItem]:
	var out: Array[GroundItem] = []
	for row: GroundItem in _rows:
		out.append(GroundItem.make(row.number, row.at, row.stack.copy(), row.title, row.walk_over))
	return out


## The item in reach of seat `seat`'s driven body as last said, NONE for none.
func near_of(seat: int) -> int:
	return _near[seat] if seat >= 0 and seat < SEATS else NONE


## The plain view of `row` for the looks (`ground_item_changed` says what is in it), its rarity
## `tier` among it (`LootTier`, read from the item: Feel and the HUD never work it out again).
func view_of(row: GroundItem) -> Dictionary:
	var stack: ItemStack = row.stack
	var view: Dictionary = {"kind": stack.kind, "id": stack.id, "name": row.title, "icon": null, "tier": LootTier.of(stack, registry, spells)}
	if stack.staff != null:
		# Its numbers through the stack: a rolled staff's own (run loop RL5a), else its staff's.
		var numbers: StaffNumbers = stack.numbers()
		if row.title == "":
			view["name"] = stack.shown_name()
		view["head"] = stack.staff.still_head()
		view["slots"] = numbers.slots
		view["cooldown"] = numbers.cooldown
		view["max_mana"] = numbers.max_mana
		view["mana_regen"] = numbers.mana_regen
		view["damage_mult"] = numbers.damage_mult
		view["spread"] = numbers.spread
		view["cards"] = stack.cards.duplicate()
		return view
	# Any other kind looks as it does everywhere (`ItemLooks`: a card's name and icon are Spells', a
	# potion's or the coin's its content's).
	var look: Dictionary = ItemLooks.of(stack.kind, stack.id, registry, spells)
	if row.title == "":
		view["name"] = look["name"]
	view["icon"] = look["icon"]
	if String(view["name"]) == "":
		view["name"] = String(stack.id)
	return view


## What lies on the ground now, and in which room, as a run's start takes it along (the frames
## service's ground source: a recording's header). What passes the loadout's limits is left out.
## A walk-over drop's mark (`GroundItem.walk_over`) is not carried: laid again it waits for A. Only the
## hub's ground is laid from it (`_on_room_items_placed`), where no foe drops one.
func ground_now() -> GroundLoadout:
	var made := GroundLoadout.new()
	made.set_room(_room)
	for row: GroundItem in _rows:
		if not made.add_item(row.stack.kind, row.stack.id, row.title, row.stack.count, row.at, row.stack.mana, row.stack.cards, row.stack.level, row.stack.levels, row.stack.sigils, row.stack.rolled):
			push_warning("Items: %s %s at %s passes what a recording carries of the ground, so a machine joining will not see it." % [row.stack.kind, row.stack.id, row.at])
	return made


## Lay what `ground` says lies there, in its order (each as its kind's content has it; one whose
## content the registry has none of is left out).
func lay_ground(ground: GroundLoadout) -> void:
	for item in ground.count():
		var stack: ItemStack = _stack_of(ground.kind_of(item), ground.id_of(item))
		if stack == null:
			continue
		stack.count = ground.copies_of(item)
		if stack.kind == ItemKinds.CARD:
			# A card keeps its level on the ground into the next run (run loop RL6c).
			stack.level = CardLevels.clamp_level(ground.level_of(item))
		if stack.staff != null:
			# A rolled staff's numbers first: its slots are theirs, not its look's (a staff moves whole).
			stack.rolled = ground.rolled_of(item)
			stack.cards = stack.fit(ground.cards_of(item))
			stack.levels = stack.fit_levels(ground.levels_of(item))
			stack.mana = ground.mana_of(item)
			# Its sigils with it.
			stack.sigils = ground.sigils_of(item)
		lay(stack, ground.place_of(item), ground.title_of(item))


## Say everything again (a snapshot restored: the looks of this machine drew what lay here
## before): gone for what it told them of that no longer lies there, then every row.
func rebuild_derived() -> void:
	if events == null:
		return
	for number: int in _said.keys():
		if _index_of(number) < 0:
			_said.erase(number)
			events.ground_item_changed.emit(number, Vector2.ZERO, {})
	for row: GroundItem in _rows:
		_say_laid(row)
	for seat in SEATS:
		var item: int = _near[seat]
		var at: int = _index_of(item)
		if at >= 0:
			events.item_near_changed.emit(seat, item, _rows[at].at, view_of(_rows[at]))
		else:
			events.item_near_changed.emit(seat, NONE, Vector2.ZERO, {})


# --- A saved run ------------------------------------------------------------------------

func _on_run_checkpoint_asked(checkpoint: RunCheckpoint) -> void:
	checkpoint.take(RECORD, self)


func _on_run_checkpoint_tried(checkpoint: RunCheckpoint) -> void:
	checkpoint.try_on(RECORD, self)


## A saved run goes on: what lay on the ground lies there again, in place of what its rooms place. A thing
## the content has no more is left out.
func _on_run_checkpoint_given(checkpoint: RunCheckpoint) -> void:
	# In a new map (`moved`) what lay in the old one's rooms stays behind.
	if not checkpoint.has(RECORD) or checkpoint.moved:
		return
	clear()
	checkpoint.give_back(RECORD, self)
	for at in range(_rows.size() - 1, -1, -1):
		if not KnownItems.settle(_rows[at].stack, registry):
			_rows.remove_at(at)
	for row: GroundItem in _rows:
		_say_laid(row)


## A thing on the ground for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return GroundItem.new()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	var last: int = NONE
	for row: GroundItem in _rows:
		if row == null or row.stack == null or row.number <= last or row.number >= _next_number or not row.at.is_finite():
			return "a thing on the ground that is none"
		last = row.number
	return ""


# --- Heard ------------------------------------------------------------------------------

## The run's room `room_id` was stood: when the run takes along what lay on this room's ground
## (`Frames.next_run_ground`, a recording's header: the hub recorded anew for a joining machine, on
## every machine; with no recording on the deck the ground was cleared at the run's start, so
## nothing), that is laid again;
## otherwise (a host starting it, a party back from a run, any other room) what its scene places,
## one copy each, in its order: the ground is fresh then (owner, 2026-11-14; the hub places none since hub awakening HA-C).
func _on_room_items_placed(room_id: StringName, room: int, items: Array[Resource], at: PackedVector2Array) -> void:
	if room != EventsScript.FIRST_ROOM:
		# A biome's later room (connected biomes CB3): its items join what lies on the ground.
		_lay_placed(items, at)
		return
	# A room the party went on into (run generation RG4): what lay in the room left goes with it.
	clear()
	var carried: GroundLoadout = frames.next_run_ground() if frames != null else null
	_room = room_id
	if carried != null and room_id != &"" and carried.room == room_id:
		lay_ground(carried)
		return
	_lay_placed(items, at)


## Lay the items a room's scene places (`items`, each at `at`), one of each.
func _lay_placed(items: Array[Resource], at: PackedVector2Array) -> void:
	for i in mini(items.size(), at.size()):
		var stack: ItemStack = ItemKinds.stack_of(items[i])
		if stack == null:
			push_warning("Items: %s is no item, so nothing lies at %s." % [items[i], at[i]])
			continue
		stack.count = 1
		lay(stack, at[i], (items[i] as StaffItem).shown_name() if items[i] is StaffItem else "")


## An actor's Inventory let `stack` go: it lands beside the actor (`drop_spot`), away from the item
## it would take next. An actor with no body lays nothing; nor does a staff lent from the rack in the hub, where it hangs
## again (Flow's rack hears this too).
func _on_item_drop_requested(actor: int, stack: ItemStack) -> void:
	var body := actors.node_of(actor) as Node2D if actors != null else null
	if body == null or stack == null or (stack.is_lent() and _room == RoomBase.HUB):
		return
	var feet: Vector2 = Actor.place_of(body)
	if body is Actor and (body as Actor).is_dying() and projectiles != null:
		feet = BossBurial.beside((body as Actor).data, feet, projectiles.grid())
	var next: int = PickupRule.nearest(_rows, feet)
	lay(stack, drop_spot(feet, _rows[next].at if next >= 0 else Vector2.INF))
	# Not walked over by its dropper till its feet leave it (a drop at the feet when all is blocked);
	# a dying body's drop waits for nobody (its id may be given again).
	if not (body is Actor and (body as Actor).is_dying()):
		_rows.back().waits_for = actor


## A dying foe dropped `stack` at `place` (`loot_drop_requested`, the Rewards area's; its home room
## `_room` is the budget's, not where it lies): laid as `_lay_loot` says, taken with A.
func _on_loot_drop_requested(stack: ItemStack, place: Vector2, _room: int) -> void:
	_lay_loot(stack, place, false)


## `stack` lies right at `place` (`item_place_requested`, the Rewards area's: an island's pedestals,
## docs/milestones/across-the-void.md), taken with A.
func _on_item_place_requested(stack: ItemStack, place: Vector2) -> void:
	if stack != null:
		lay(stack, place, stack.staff.shown_name() if stack.staff != null else "")


## A dying foe dropped `stack` at `place` to be walked over (`walk_over_drop_requested`, the Rewards
## area's; meta progression MP6b): laid as `_lay_loot` says, taken by walking over it.
func _on_walk_over_drop_requested(stack: ItemStack, place: Vector2, _room: int) -> void:
	_lay_loot(stack, place, true)


## A foe's drop `stack` from `place`: it lands as a drop does (`drop_spot`), any seat's to take, by
## walking over it when `walk_over`. Past LOOT_LYING_MOST drops lying in its biome, the oldest still
## lying there is gone first.
func _lay_loot(stack: ItemStack, place: Vector2, walk_over: bool) -> void:
	if stack == null:
		return
	var at: int = 0
	while at < _loot.size():
		if _index_of(_loot[at]) < 0:
			_loot.remove_at(at)
		else:
			at += 1
	# The cap is a biome's (open-world OW10a): the oldest still lying in the biome it falls in goes.
	var biome: int = biome_of(place)
	var lying: int = 0
	for number: int in _loot:
		if biome_of(_rows[_index_of(number)].at) == biome:
			lying += 1
	at = 0
	while lying >= LOOT_LYING_MOST and at < _loot.size():
		var index: int = _index_of(_loot[at])
		var row: GroundItem = _rows[index]
		if biome_of(row.at) != biome:
			at += 1
			continue
		_loot.remove_at(at)
		_rows.remove_at(index)
		_say_gone(row)
		lying -= 1
	var next: int = PickupRule.nearest(_rows, place)
	_loot.append(lay(stack, drop_spot(place, _rows[next].at if next >= 0 else Vector2.INF), "", walk_over))


## The biome `at` lies in: the first of the areas Flow told that holds it, else one past them (with
## none told, every place is biome 0).
func biome_of(at: Vector2) -> int:
	for biome in _biome_areas.size():
		if _biome_areas[biome].has_point(at):
			return biome
	return _biome_areas.size()


## The world's biomes' areas (`biome_areas_told`, Flow's: as a biome is laid and after a restore).
func _on_biome_areas_told(areas: Array[Rect2]) -> void:
	_biome_areas = areas.duplicate()


## A pocket world closed for good (`pocket_closed`, Flow's; open-world OW13): whatever lies on the
## ground in its `area` is dropped with it (said gone), nothing to come back to.
func _on_pocket_closed(_source: int, area: Rect2) -> void:
	var at: int = _rows.size() - 1
	while at >= 0:
		var row: GroundItem = _rows[at]
		if area.has_point(row.at):
			_rows.remove_at(at)
			_say_gone(row)
		at -= 1


## Seat `player` asked for `item` (a command): taken as `take` says for the body it drives; no
## room is said (`item_refused`), anything else is silent.
func _on_item_take_requested(player: int, item: int) -> void:
	if player < 0 or player >= SEATS or actors == null:
		return
	if take(actors.actor_of_seat(player), item) == Take.NO_ROOM and events != null:
		events.item_refused.emit(player, item)


## An actor looked round its feet (`ground_looked`, items I9): its sight is filled at once.
func _on_ground_looked(_actor: int, feet: Vector2, reach: float, sight: GroundSight) -> void:
	if sight != null:
		look(feet, reach, sight)


## An actor takes `item` (`actor_take_requested`, items I9: an AI): as `take` says, silently.
func _on_actor_take_requested(actor: int, item: int) -> void:
	take(actor, item)


# --- Inside -----------------------------------------------------------------------------

## A stack of one `kind` `id`, its content found in its kind's folders (a staff its staff, full
## and empty), or null for a kind or an id there is none of.
func _stack_of(kind: StringName, id: StringName) -> ItemStack:
	if registry == null or not ItemKinds.has(kind):
		return null
	for folder: StringName in ItemKinds.content_of(kind):
		var found: Resource = registry.get_resource(folder, id)
		if ItemKinds.is_content(kind, found):
			return ItemKinds.stack_of(found)
	return null


## The body of actor `actor` if it can hold things (it has an Inventory), else null.
func _holder(actor: int) -> Actor:
	if actors == null or actor == ActorsScript.NONE:
		return null
	var body := actors.node_of(actor) as Actor
	return body if body != null and body.inventory != null else null


## `body` takes every coin and walk-over drop its feet are over (`PickupRule.walked_over`) it has room
## for; a coin waiting for it to step off is free of that once its feet are away.
func _walk_over(body: Actor) -> void:
	var feet: Vector2 = Actor.place_of(body)
	for row: GroundItem in _rows:
		if row.waits_for == body.id and feet.distance_squared_to(row.at) > PickupRule.WALK_REACH * PickupRule.WALK_REACH:
			row.waits_for = ActorsScript.NONE
	var skipped: int = 0
	while true:
		var at: int = PickupRule.walked_over(_rows, feet, body.id, skipped)
		if at < 0:
			return
		var row: GroundItem = _rows[at]
		if PickupRule.take(body.inventory, row.stack):
			_rows.remove_at(at)
			_say_gone(row)
			_say_picked(body, row)
			skipped = at
		else:
			skipped = at + 1


func _index_of(item: int) -> int:
	if item == NONE:
		return -1
	for at in _rows.size():
		if _rows[at].number == item:
			return at
	return -1


func _set_near(seat: int, item: int) -> void:
	if _near[seat] == item:
		return
	_near[seat] = item
	if events == null:
		return
	var at: int = _index_of(item)
	if at >= 0:
		events.item_near_changed.emit(seat, item, _rows[at].at, view_of(_rows[at]))
	else:
		events.item_near_changed.emit(seat, NONE, Vector2.ZERO, {})


func _say_laid(row: GroundItem) -> void:
	_said[row.number] = true
	if events != null:
		events.ground_item_changed.emit(row.number, row.at, view_of(row))


func _say_gone(row: GroundItem) -> void:
	_said.erase(row.number)
	if events != null:
		events.ground_item_changed.emit(row.number, row.at, {})


## `body` took `row`'s item (for its pickup sound: `item_picked_up`, the owner's ask of 2026-11-19).
func _say_picked(body: Actor, row: GroundItem) -> void:
	if events != null and row.stack != null:
		events.item_picked_up.emit(body.id, row.stack.kind, row.stack.id, row.at)


## DIRECTIONS' indices, the way pointing furthest from `away` first (as seen from `feet`), the
## table's order on a tie; the table's order with no `away` or one at the feet.
func _ways_from(feet: Vector2, away: Vector2) -> Array[int]:
	var order: Array[int] = []
	for way in DIRECTIONS.size():
		order.append(way)
	if away == Vector2.INF or away == feet:
		return order
	var from: Vector2 = feet - away
	var score: Array[float] = []
	for way in DIRECTIONS.size():
		score.append(DIRECTIONS[way].dot(from))
	# A stable insertion sort, highest score first: eight entries.
	for i in range(1, order.size()):
		var way: int = order[i]
		var j: int = i - 1
		while j >= 0 and score[order[j]] < score[way]:
			order[j + 1] = order[j]
			j -= 1
		order[j + 1] = way
	return order


## True when an item may lie at `spot`, dropped from `feet`: no item lying there, no wall or
## standing ground round it and none between.
func _free(feet: Vector2, spot: Vector2) -> bool:
	for row: GroundItem in _rows:
		if row.at.distance_squared_to(spot) < 4.0 * DROP_RADIUS * DROP_RADIUS:
			return false
	if projectiles == null:
		return true
	return not projectiles.grid().circle_blocked(spot, DROP_RADIUS, true) and projectiles.grid().line_clear(feet, spot)
