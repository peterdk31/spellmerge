class_name BiomeGenerator
extends RefCounted
## Makes a biome's map (connected biomes CB5, docs/milestones/connected-biomes.md, decisions 1, 2, 4,
## 5 and 6): one pure function from a run definition (its first biome's `MapRules`, `generate`; any
## biome of a world's, `made_biome`, open-world OW11), the content
## there is (`RunContent`), the templates' shapes (`PieceShape`s by id, `Registry.piece_shapes`), the
## run's chance (`Sim`) and its players to a `BiomeMap`. It reads no node and plays nothing, so the
## same inputs give the same map on every machine, in every replay and after every snapshot (the map
## is then state, never made again). Its steps:
##
## 1. **The count and the style:** the rooms (`rooms_min` to `rooms_max`, the start room and the
##    bridges not counted) and one of the rules' `styles` by weight (`MapStyle`).
## 2. **The kinds** (decision 1): each line's `least` (the fixed kinds), each room past it up to
##    `max_per_run` by its `chance` (the chance kinds, within `rooms_max`: the lines with the fewest
##    chance rooms take the slots first, so a challenge room before the treasure rooms; a line `on_top`
##    of the count takes no slot: open-world OW6's puzzle rooms), and the rest the lines
##    with no limit, by weight; one room of the line that stands deepest (the boss). Then each room of
##    a line another replaces (`KindRule.replaces`: the mini boss's lair, a secret room's) is one of
##    that line by its `chance`, up to its `max_per_run`, under REPLACE_PURPOSE; placed where it can,
##    else as the room it replaced (step 4, `_place_off_way`).
## 3. **The way** (decision 4): the style's `way_share` of the rooms, at least `fights_on_way` + 1,
##    from the start room to the boss, one bridge a room deeper: its rooms by chance from the kinds
##    that take their depth and are no dead end, fights enough among them; the boss at its end, so it
##    stands deepest. A room of a line that stands just before the way's end (`KindRule.before_end`:
##    the crypt's fountain, the owner 2026-12-08) takes the way's last place, the boss's room hung off
##    it; the way is a room longer for it.
## 4. **The rest off the way:** each room off a room placed (not a dead end, not the boss) whose depth
##    leaves it shallower than the boss and its kind's depths, by the style's weights: `branch_chain`
##    (off the last room placed off the way), `hub_pull` (off a room with more bridges). Rooms that
##    are no dead end first, so a dead end leads nowhere.
## 5. **The loops:** up to the style's `loops` extra bridges between two rooms' free sockets that a
##    bridge's ends meet, each kept only where the rules still hold (the boss still deepest, fights
##    enough on every way to it, every kind at a depth it takes).
## 5b. **The extra entrances** (the owner, 2026-11-20): in every style, once every room stands, every
##    two free sockets of two rooms not yet joined that a walkway spans clear of every other piece,
##    joined where the rules still hold, one at a time and with no roll (`joins_left` counts what a
##    map still leaves: none for a map made).
## 6. **The fill:** each room's scale (`RunDefinition.biome_room_scale`: its depth, the run's
##    players) and a fight's enemies bought by its scaled budget, the boss's one boss (`RoomFill`);
##    its elites (connected biomes CB11, decision 24): a fight room from `MapRules.elite_depth` on is
##    an elite room by `elite_chance` (its first enemy an elite), a challenge room's
##    (`RoomKind.FILL_ELITES`) every enemy, each elite one card of `elite_cards` by chance.
## 7. **The gates** (open-world OW4, docs/milestones/open-world.md, "A. Come back with the right
##    build"): each room past the start room, in order, whose kind a line of `MapRules.gates` names
##    (`GateRule`) rolls one of those lines by weight, among those whose gate has a need the biome's
##    loot gives (`MapRules.gate_needs`), and stands behind it by its `chance`, its need rolled among
##    those needs; a room whose gate would leave a fight or the boss reached only through gates
##    stands behind none. Under GATE_PURPOSE, so the rooms and their fill roll as before.
##
## **A secret room's way** (the owner, 2026-11-20: three ways, all good, mixed in a biome): as each
## room of a kind entering by a secret (`RoomKind.DOOR_SECRET`) is placed in step 4, its way is rolled
## by `MapRules.secret_way_weights` under SECRET_PURPOSE (keyed by the attempt, counted): a **hidden
## bridge** (placed as any room, by a walkway), **wall to wall** (placed against the wall of the room
## it hangs off, their slabs' dark margins touching, by a seam: `RoomBase.seam`, the short doorway its
## cracked wall opens; the pair's `MapRules.room_gap` waived) or a **rune** (placed where a walkway off one of that
## room's free sockets would take it, but joined by no piece: a rune, `BiomeMap.add_rune`, the socket
## left free). A way with no placement falls back to the others the rules weigh, in that order. The rules hold as for
## any dead end: one join, never a loop's or an extra entrance's.
##
## A line with no limit (the fights) fills the rooms past the fixed and chance ones while a template
## is left to host it once; only where the count rolled wants more do the lines with no limit take
## repeats (up to each template in every mirroring), rolled the same way after the unique ones, so a
## biome whose templates suffice rolls as it did before repeats were allowed.
##
## **Layouts that repeat** (decision 11, the owner, 2026-12-02; answer K: a safety net, so a biome
## never runs short): unique first, then mirrored repeats, never two neighbours alike. A room takes a
## template the biome does not hold yet whenever one hosts its kind (the start room's not counted);
## only once every one does, it takes one again, in a mirroring that template has not had in this
## biome (`used` keeps each template's mirrorings), and never off a room of the same template. A
## template with every mirroring used is out. No loop or extra entrance joins two rooms of one
## template (a bridge, a seam and a rune are all joins).
##
## **Placing a room** (decisions 2 and 6): over a free socket of the room it hangs off, a bridge
## (a walkway of the biome, straight or a corner, any mirroring whose end faces the socket), and at the bridge's far end
## a template that hosts the room's kind with a socket facing it, in any of its four mirrorings
## (`BiomeMap.room_mirrors`: BiomeWorld lays its collision mirrored and Feel draws its ground so,
## CB4), a template the biome holds already only as "Layouts that repeat" says (bridges repeat), with
## its slab `MapRules.room_gap` clear of every other room and the bridge over its own two rooms only. A placement is
## picked by chance among every one that fits, a loop's `loop_pull` favouring those that leave a
## bridge's span between two free sockets, and the style's `compact_pull` those that leave pockets
## (the owner, 2026-12-08: "have the rooms be laid out more together"; a cluster, not a strip): a free
## doorway of the room and one of another room that a template not yet placed would join, a bridge
## from each, so a later room can close a loop there or step 5b an extra entrance; and its `near_pull`
## those whose room stands within a bridge's reach of more rooms. A style with a loop or a compact pull weighs every
## template's placements off every room at once (a pocket is rare, so it is looked for wherever it is);
## any other takes a template by chance, then weighs its placements. A biome's walkways are those no
## longer than its `MapRules.longest_bridge` (the crypt's: 64 px, a short neck from doorway to
## doorway, its rooms' slabs touching: `MapRules.room_gap` 0). Every place is on the 32 px grid, as the sockets are; the
## map is moved last so its corner is at (0, 0).
##
## Rolls are `sim.chance(PURPOSE, key, counter)` through `MapDice`, the key a step's and the
## attempt's, the attempt's numbered by the biome's index in its world too (`dice_attempt`: the first
## biome's as they always were). The graph logic a world's level shares (depths, the way to the boss,
## what is reached, the cheapest way, a dead end's one join) is `GraphBuilder`'s, read through
## `MapGraph`. A seed whose shapes leave a room no placement is tried again with the next attempt's
## rolls, up to ATTEMPTS; then the map is not made and says why (`BiomeMap.not_made`), as a
## definition with problems does (`RunDefinition.biome_problems`). `rule_problems` checks a made map
## against the rules (the tests read every seed by it).

## What the generator's rolls are named by.
const PURPOSE: StringName = &"biome_map"
## What each secret room's way is rolled by (`MapRules.secret_ways`), its key the attempt's.
const SECRET_PURPOSE: StringName = &"biome_secret_ways"
## What each room's chance of standing in place of another line's is rolled by (`KindRule.replaces`),
## its key the attempt's: a purpose of its own, so a biome whose content leaves such a line out rolls
## its maps as before.
const REPLACE_PURPOSE: StringName = &"biome_replaced_rooms"
## What each room's gate and its need are rolled by (`MapRules.gates`), its key the attempt's: a purpose
## of its own, so a biome's rooms and fill roll as before gates.
const GATE_PURPOSE: StringName = &"biome_gates"
## A biome's purposes in `_attempt`'s order (its map, secret ways, replaced rooms, gates).
const BIOME_PURPOSES: Array[StringName] = [PURPOSE, SECRET_PURPOSE, REPLACE_PURPOSE, GATE_PURPOSE]
## A pocket world's (open-world OW13), apart from every biome's.
const POCKET_PURPOSES: Array[StringName] = [&"pocket", &"pocket_secret_ways", &"pocket_replaced_rooms", &"pocket_gates"]
## How many times a map is tried before it is given up.
const ATTEMPTS: int = 24
## How far past a biome's kept entrance stays clear, in pixels (`Growth.entrance`): past any room a
## biome holds.
const ENTRANCE_REACH: float = 100000.0
## How many times over a later biome grown toward its neighbour (`grown_toward`, open-world OW11b)
## favours a placement for each of its new room's sockets that meets a neighbour's free doorway a
## walkway apart (`JoinSpots.meetings`), over all its style favours.
const TARGET_PULL: float = 1.0e9
## And for each socket one room short of such a meeting (`JoinSpots.leads`).
const LEAD_PULL: float = 1.0e6
## And how many times over for a room by one of those doorways, lined up or not (falling with the
## square of how far it stands, `Growth._target_closeness`): the pull that draws the biome's rooms to
## its neighbour's edge, where doorways can line up.
const TARGET_NEAR_PULL: float = 200.0
## How far from a neighbour's doorway a room still counts as by it, in pixels.
const TARGET_NEAR: float = 320.0
## How many rooms, those nearest a neighbour's doorway, a biome that meets none yet tries to hang each
## room off the way on before any other.
const TARGET_PARENTS: int = 3
## How many rooms off the way such a biome lays at most before a try that meets no doorway is given up.
const SEEK_ROOMS: int = 8

## The steps, each rolling under a key of its own.
enum Step { ROOMS, STYLE, KINDS, WAY, PLACE, PARENT, ORDER, LOOPS, FILL }


## The biome map of `definition`'s first biome, made from `content` and `shapes` by `sim`'s chance
## (its run's seed) for a run of `players` players. A map not made (`BiomeMap.is_made` false) says
## why in `BiomeMap.not_made`.
static func generate(definition: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1) -> BiomeMap:
	var map := BiomeMap.new()
	if definition == null:
		map.not_made = PackedStringArray(["No run definition."])
		return map
	var problems: PackedStringArray = definition.biome_problems(content, shapes)
	if not problems.is_empty():
		map.not_made = problems
		return map
	return made_biome(definition, 0, content, shapes, sim, players)


## The biome map of `definition`'s biome `index` (open-world OW11: a world's biome, `WorldGenerator`),
## its definition's problems already asked (`RunDefinition.biome_problems`). Its rolls are keyed by its
## index as well as each attempt (`dice_attempt`), so one biome's map never shifts another's, and the
## first biome's keys are the ones `generate` always rolled. A biome entered from another (`entrance`:
## every biome past the first) keeps a socket of its start room free, its way out clear of every room
## and bridge (`Growth.entrance`), for the world's main join to meet. `remade`: how many times the world
## made it afresh for want of a place beside another biome (each time under keys of its own). `tables`:
## the book of `GrowthTables` a world's making shares (`WorldGenerator.generate`; empty: this call's).
static func made_biome(definition: RunDefinition, index: int, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1, entrance: bool = false, remade: int = 0, tables: Dictionary = {}) -> BiomeMap:
	var map := BiomeMap.new()
	var rules: MapRules = definition.biomes[index]
	map.biome = rules.biome
	if rules.start_only():
		return _start_alone(definition, rules, content, shapes, sim, players)
	var why: String = ""
	for tried in ATTEMPTS:
		if sim.is_given_up():
			break
		var tried_map: Array = _attempt(definition, rules, content, shapes, sim, players, entrance, BIOME_PURPOSES, dice_attempt(index, tried, remade), tables)
		if tried_map[0] != null:
			return tried_map[0]
		why = tried_map[1]
	map.not_made = PackedStringArray(["%s: %s: no map after %d tries (the templates' shapes and sockets leave no room for it; the last try: %s)." % [definition.id, rules.biome, ATTEMPTS, why]])
	return map


## A pocket world's map (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds"), made by
## its own `rules` (a biome's `MapRules.pocket_rules`) as a biome's is, but under purposes of its own
## (POCKET_PURPOSES: `pocket` and its kin), each try keyed by `key` (its source's, `PocketMaker.key_of`)
## so a pocket's rolls never shift a biome's or another pocket's. Its first room is where its portal
## lands; no entrance is kept (nothing joins it). `tables` as `made_biome`'s.
static func made_pocket(definition: RunDefinition, rules: MapRules, key: int, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1, tables: Dictionary = {}) -> BiomeMap:
	var map := BiomeMap.new()
	map.biome = rules.biome
	var why: String = ""
	for tried in ATTEMPTS:
		if sim.is_given_up():
			break
		var tried_map: Array = _attempt(definition, rules, content, shapes, sim, players, false, POCKET_PURPOSES, key * ATTEMPTS + tried, tables)
		if tried_map[0] != null:
			return tried_map[0]
		why = tried_map[1]
	map.not_made = PackedStringArray(["%s: a pocket of %s: no map after %d tries (the last try: %s)." % [definition.id, rules.biome, ATTEMPTS, why]])
	return map


## One try at a map by `rules` under `purposes` (the map's, its secret ways', its replaced rooms' and
## its gates', in that order) keyed by `attempt`: [the map made, filled and gated, ""], or [null, why].
## Its growth's tables from the book `tables` (`GrowthTables.of`).
static func _attempt(definition: RunDefinition, rules: MapRules, content: RunContent, shapes: Dictionary, sim: Sim, players: int, entrance: bool, purposes: Array[StringName], attempt: int, tables: Dictionary) -> Array:
	var dice := MapDice.new(sim, purposes[0], attempt, Step.size())
	var of_tables: GrowthTables = GrowthTables.of(tables, rules, content, shapes)
	var growth := Growth.new(rules, content, shapes, dice, of_tables)
	growth.entrance = entrance
	growth.secret_dice = MapDice.new(sim, purposes[1], attempt, 1)
	growth.replace_dice = MapDice.new(sim, purposes[2], attempt, 1)
	var why: String = growth.grow()
	if why != "":
		return [null, why]
	var made: BiomeMap = growth.to_map()
	_fill(made, definition, rules, content, players, dice)
	place_gates(made, rules, content, shapes, MapDice.new(sim, purposes[3], attempt, 1), of_tables.look)
	var gated: PackedStringArray = gate_problems(made, rules, content, shapes, made.room_kinds.find(_end_kind(rules)), of_tables.look)
	if gated.is_empty():
		return [made, ""]
	# Gates that break their rules (a secret room left with no rock, a fight cut off): the next attempt.
	return [null, gated[0]]


## Biome `index` of `definition` made again toward its neighbours (open-world OW11b, the owner's
## option (c) of 2026-12-10: "grow later biomes toward their neighbour's free doorways"), as
## `made_biome` makes it (`entrance` kept, its `remade` keys, filled and gated alike), each attempt's
## rooms weighed toward the spots where a socket meets a neighbour's free doorway (`spots`, in a frame
## whose origin is its start room), up to `JoinSpots.wants` of them kept free for hidden joins, and
## everything kept clear of `avoid_rooms` and `avoid_pieces` (`Growth`). Every try starts at `start`'s
## start room (its template, mirroring and kept socket `entrance_socket`), whatever it rolls, so the
## world's main join still meets it; null when no try makes a map. The start biome is never made so:
## its maps stay as they are. Its tries are taken from `from_try` up to (not with) `to_try`; the last
## one made is in `made_try` (one past for the next). `tables` as `made_biome`'s.
static func grown_toward(definition: RunDefinition, index: int, content: RunContent, shapes: Dictionary, sim: Sim, players: int, remade: int, start: BiomeMap, entrance_socket: int, spots: JoinSpots, avoid_rooms: Array[Rect2], avoid_pieces: Array[Rect2], from_try: int = 0, to_try: int = ATTEMPTS, made_try: PackedInt32Array = PackedInt32Array(), tables: Dictionary = {}) -> BiomeMap:
	var rules: MapRules = definition.biomes[index]
	if rules.start_only() or start == null or not start.is_made():
		return null
	var want_start: Array = [start.room_templates[0], start.room_mirrors[0], entrance_socket]
	var of_tables: GrowthTables = GrowthTables.of(tables, rules, content, shapes)
	var avoided := Avoided.new(avoid_rooms, avoid_pieces, of_tables.largest + Vector2.ONE)
	for tried in range(from_try, mini(to_try, ATTEMPTS)):
		if sim.is_given_up():
			break
		if not made_try.is_empty():
			made_try[0] = tried
		var attempt: int = dice_attempt(index, tried, remade)
		var dice := MapDice.new(sim, PURPOSE, attempt, Step.size())
		var growth := Growth.new(rules, content, shapes, dice, of_tables)
		growth.entrance = true
		growth.secret_dice = MapDice.new(sim, SECRET_PURPOSE, attempt, 1)
		growth.replace_dice = MapDice.new(sim, REPLACE_PURPOSE, attempt, 1)
		growth.spots = spots
		growth.wants = spots.wants.duplicate()
		growth.keep_clear_of(avoid_rooms, avoid_pieces, avoided)
		growth.want_start = want_start
		if growth.grow() != "":
			continue
		var made: BiomeMap = growth.to_map()
		_fill(made, definition, rules, content, players, dice)
		place_gates(made, rules, content, shapes, MapDice.new(sim, GATE_PURPOSE, attempt, 1), of_tables.look, growth.met_rooms)
		if gate_problems(made, rules, content, shapes, made.room_kinds.find(_end_kind(rules)), of_tables.look).is_empty():
			return made
	return null


## Biome `index`'s start room alone, as its first try rolls it (`made_biome`, its `remade` keys): the
## room a later biome is grown from (`grown_toward`). Not made (`BiomeMap.not_made`) where no template
## can be one.
static func start_alone(definition: RunDefinition, index: int, content: RunContent, shapes: Dictionary, sim: Sim, remade: int, tables: Dictionary) -> BiomeMap:
	var rules: MapRules = definition.biomes[index]
	var hosts: Array[RoomBase] = start_hosts(GrowthTables.of(tables, rules, content, shapes).look, true)
	var start: Array = start_rolled(hosts, shapes, MapDice.new(sim, PURPOSE, dice_attempt(index, 0, remade), Step.size()), true)
	var map := BiomeMap.new()
	map.biome = rules.biome
	if start.is_empty():
		map.not_made.append("no template of kind '%s' has a socket for the way in and one to go on by." % rules.start_kind)
		return map
	map.add_room(start[0], Vector2.ZERO, start[1], rules.start_kind)
	map.work_out_depths()
	return map


## The attempt number biome `index`'s try `tried` rolls under (`MapDice`), made afresh `remade` times:
## the first biome's tries 0 to ATTEMPTS - 1 as they always were, each later biome's (and each remake's)
## a span of ATTEMPTS of its own, so no two biomes of a world share a key (open-world OW11: one biome's
## map never shifts another's rolls).
static func dice_attempt(index: int, tried: int, remade: int = 0) -> int:
	return (index + remade * WorldRules.MOST_BIOMES) * ATTEMPTS + tried


## The templates a start room by `look`'s rules may be (`Growth._place_start`): those hosting the start
## kind that may stand first (`RoomBase.stands_at`), with two sockets for a biome entered from another
## (`entrance`: one kept for the way in).
static func start_hosts(look: MapLookups, entrance: bool) -> Array[RoomBase]:
	return RoomBase.standing_at(look.templates(look.rules.start_kind, 2 if entrance else 1), 0, 1)


## The start room an attempt rolls by `dice` (its PLACE step's first rolls, made before any other of
## that step) among `hosts` (`start_hosts`): [its template, its mirroring, the socket kept for the way
## in (-1 without `entrance`)]; empty when there is no host.
static func start_rolled(hosts: Array[RoomBase], shapes: Dictionary, dice: MapDice, entrance: bool) -> Array:
	if hosts.is_empty():
		return []
	var host: RoomBase = hosts[dice.below(Step.PLACE, hosts.size())]
	var shape: PieceShape = shapes[host.id]
	var mirrorings: PackedInt32Array = shape.mirrorings()
	var mirror: int = mirrorings[dice.below(Step.PLACE, mirrorings.size())]
	if not entrance:
		return [host.id, mirror, -1]
	var ways_in: Array = range(shape.sockets()).filter(shape.is_open_to_any)
	return [host.id, mirror, ways_in[dice.below(Step.PLACE, ways_in.size())]]


## What breaks `rules` in `map` (made of `content`, with `shapes`), one line each; empty for a map
## that keeps them: room 0 the start room; the rooms' count (`rooms_min` to `rooms_max`); one room
## of the line that stands deepest, deeper than every other; every room of a kind of the table at a
## depth its line takes, and filled there; each line's `least` and `max_per_run`; a dead end's one
## bridge; at least `fights_on_way` fights on every way from the start room to the boss; no bridge
## from a kind a room may not follow (`not_after`); each template hosting its room's kind, repeated
## only as decision 11 lets it (`_repeat_problems`); every room's slab `MapRules.room_gap` clear of
## every other's. With `whole` false (a map still growing), the counts (of rooms and of each line)
## are not checked.
static func rule_problems(map: BiomeMap, rules: MapRules, content: RunContent, shapes: Dictionary, whole: bool = true, look: MapLookups = null) -> PackedStringArray:
	var found := PackedStringArray()
	if not map.is_made():
		found.append("no map: %s" % "; ".join(map.not_made))
		return found
	if look == null:
		look = MapLookups.new(rules, content, shapes)
	var lines: Array[KindRule] = look.lines()
	var by_kind: Dictionary = {}
	for rule: KindRule in lines:
		by_kind[rule.kind] = rule
	# Who joins whom, read once (`GraphBuilder`: the graph logic the world's level shares).
	var joined: Array[PackedInt32Array] = map.joined()
	if map.room_kinds[0] != rules.start_kind:
		found.append("room 0 is a '%s', not the start room ('%s')." % [map.room_kinds[0], rules.start_kind])
	# The rooms past the start room, less those of a line on top of the count (`KindRule.on_top`).
	var count: int = map.rooms() - 1
	for room in map.rooms():
		if by_kind.has(map.room_kinds[room]) and (by_kind[map.room_kinds[room]] as KindRule).on_top:
			count -= 1
	if whole and (count < rules.rooms_min or count > rules.rooms_max):
		found.append("%d rooms past the start room; %d to %d." % [count, rules.rooms_min, rules.rooms_max])
	var deepest: int = -1
	var end_kind: StringName = &""
	for rule: KindRule in lines:
		if rule.stands_deepest():
			end_kind = rule.kind
	var counts: Dictionary = {}
	for room in range(1, map.rooms()):
		var kind: StringName = map.room_kinds[room]
		counts[kind] = int(counts.get(kind, 0)) + 1
		if kind == end_kind:
			deepest = room
	found.append_array(_repeat_problems(map, look, whole, map.depths[deepest] if deepest >= 0 else 0))
	var rects: Array[Rect2] = []
	for room in map.rooms():
		var shape: PieceShape = map.room_shape(room, shapes)
		rects.append(shape.rect_at(map.room_places[room]).grow(rules.room_gap * 0.5) if shape != null else Rect2())
	# Two rooms a seam joins stand wall to wall (their rectangles touch; `BiomeMap.problems` has them
	# not overlap): the gap is waived for that pair alone. With a gap of 0 the rectangles may touch
	# anywhere, never overlap: `Rect2.intersects` counts a shared edge as no overlap.
	var touching: Dictionary = {}
	for bridge in map.bridges():
		var bridge_shape: PieceShape = shapes.get(map.bridge_templates[bridge]) as PieceShape
		if bridge_shape == null or not bridge_shape.seam:
			continue
		var pair := Vector2i(mini(map.end_room(bridge, 0), map.end_room(bridge, 1)), maxi(map.end_room(bridge, 0), map.end_room(bridge, 1)))
		touching[pair] = true
		if not _enters_by_secret(content, map.room_kinds[pair.x]) and not _enters_by_secret(content, map.room_kinds[pair.y]):
			found.append("bridge %d is a seam (wall to wall) between rooms %d and %d, neither a secret room: a seam leads only into one." % [bridge, pair.x, pair.y])
	for rune in map.runes():
		var to: int = map.rune_room(rune, 1)
		if to >= 0 and to < map.rooms() and not _enters_by_secret(content, map.room_kinds[to]):
			found.append("rune %d leads to room %d, a '%s': a rune leads only into a secret room." % [rune, to, map.room_kinds[to]])
	for a in rects.size():
		for b in range(a + 1, rects.size()):
			if rects[a].intersects(rects[b]) and not touching.has(Vector2i(a, b)):
				found.append("rooms %d and %d are less than %d px apart." % [a, b, int(rules.room_gap)])
	for room in map.rooms():
		var host: RoomBase = look.template(map.room_templates[room])
		if host == null or not host.hosts(rules.hosted_by(content, map.room_kinds[room])):
			found.append("room %d's template %s does not host its kind '%s'." % [room, map.room_templates[room], map.room_kinds[room]])
		elif not look.templates(map.room_kinds[room], 0).has(host):
			found.append("room %d's template %s is of '%s', whose rooms stand for no '%s' in %s (MapRules.rooms_from)." % [room, map.room_templates[room], host.biome, map.room_kinds[room], rules.biome])
		elif deepest >= 0 and not host.stands_at(map.depths[room], map.depths[deepest]):
			found.append("room %d's template %s stands %d of %d bridges deep, outside its share of the way (RoomBase.depth_from, depth_to)." % [room, host.id, map.depths[room], map.depths[deepest]])
	if deepest < 0 or int(counts.get(end_kind, 0)) != 1:
		found.append("%d rooms of '%s', the kind that stands deepest; one." % [int(counts.get(end_kind, 0)), end_kind])
		return found
	var end_depth: int = map.depths[deepest]
	for room: int in GraphBuilder.not_shallower(map.depths, deepest):
		found.append("room %d (%s) is %d bridges deep, the boss's room %d only %d: the boss stands deepest." % [room, map.room_kinds[room], map.depths[room], deepest, end_depth])
	var dead_ends := PackedByteArray()
	dead_ends.resize(map.rooms())
	for room in range(1, map.rooms()):
		var rule: KindRule = by_kind.get(map.room_kinds[room]) as KindRule
		if rule == null:
			found.append("room %d's kind '%s' is no line of the biome's table the content fills." % [room, map.room_kinds[room]])
		elif not look.fills_at(rule, map.depths[room], end_depth):
			found.append("room %d's kind '%s' stands %d bridges deep, a depth its line does not take or nothing fills there." % [room, rule.kind, map.depths[room]])
		elif rule.dead_end:
			dead_ends[room] = 1
	for room: int in GraphBuilder.not_dead_ends(joined, dead_ends):
		found.append("room %d's kind '%s' is a dead end, but %d joins reach it (bridges and runes)." % [room, map.room_kinds[room], joined[room].size()])
	# A line's rooms stand in place of the line it replaces (`KindRule.replaces`), so they count as its.
	for rule: KindRule in lines:
		if rule.replaces != &"":
			counts[rule.replaces] = int(counts.get(rule.replaces, 0)) + int(counts.get(rule.kind, 0))
	for rule: KindRule in lines:
		var of_kind: int = int(counts.get(rule.kind, 0))
		if not whole:
			break
		if of_kind < rule.least or (rule.max_per_run > 0 and of_kind > rule.max_per_run):
			found.append("%d rooms of '%s'; at least %d%s." % [of_kind, rule.kind, rule.least, (", %d at most" % rule.max_per_run) if rule.max_per_run > 0 else ""])
	# A room of a line that stands just before the way's end is the one room the boss's room is joined
	# to (the boss is a dead end; the owner, 2026-12-08: the fountain right before the boss).
	for room in range(1, map.rooms()):
		var line: KindRule = by_kind.get(map.room_kinds[room]) as KindRule
		if line != null and line.before_end and not joined[deepest].has(room):
			found.append("room %d's kind '%s' stands just before the boss, but no bridge joins it to the boss's room %d." % [room, line.kind, deepest])
	found.append_array(_off_way_problems(map, joined, by_kind, deepest))
	found.append_array(_written_way_problems(map, joined, rules, content, deepest))
	var fights: int = _fights_on_way(joined, map, content, deepest)
	if fights < rules.fights_on_way:
		found.append("a way to the boss passes %d fights; %d at least." % [fights, rules.fights_on_way])
	if map.has_gates():
		# A map still growing (or grown, before step 7) has no gates yet: they are checked once placed.
		found.append_array(gate_problems(map, rules, content, shapes, deepest, look))
	for a in map.rooms():
		for b: int in joined[a]:
			if b < 0 or b >= map.rooms() or map.depths[a] > map.depths[b]:
				continue
			var rule: KindRule = by_kind.get(map.room_kinds[b]) as KindRule
			if rule != null and not rule.may_follow(map.room_kinds[a]):
				found.append("the join from room %d to room %d leads from a '%s' to a '%s', which may not follow it." % [a, b, map.room_kinds[a], map.room_kinds[b]])
	return found


## What breaks the written way (`MapRules.way_kinds`) in `map`, whose way's end is room `goal`, one line
## each: an end not as deep as the way is long (a shorter way was opened), and a boss's room on the way
## that is not the one way on: another way round it, or a kind other than the way names at its depth.
static func _written_way_problems(map: BiomeMap, joined: Array[PackedInt32Array], rules: MapRules, content: RunContent, goal: int) -> PackedStringArray:
	var found := PackedStringArray()
	if rules.way_kinds.is_empty():
		return found
	if map.depths[goal] != rules.way_kinds.size() + 1:
		found.append("the boss's room %d stands %d bridges deep, the written way's end %d." % [goal, map.depths[goal], rules.way_kinds.size() + 1])
	for room in range(1, map.rooms()):
		var of_kind: RoomKind = content.kind(map.room_kinds[room])
		if room == goal or of_kind == null or of_kind.fill != RoomKind.FILL_BOSS:
			continue
		var depth: int = map.depths[room]
		if depth < 1 or depth > rules.way_kinds.size() or rules.way_kinds[depth - 1] != map.room_kinds[room]:
			found.append("room %d, a boss's ('%s'), stands %d bridges deep, not where the written way has it." % [room, map.room_kinds[room], depth])
		var past := PackedByteArray()
		past.resize(map.rooms())
		past[room] = 1
		if GraphBuilder.reached_past(joined, past)[goal] != 0:
			found.append("a way to the boss goes round room %d, the '%s' that falls before it." % [room, map.room_kinds[room]])
	return found


## What breaks the off-way rule in `map` (open-world OW2, `KindRule.off_way`), one line each: a room of
## an off-way line nearer the way to the boss's room `goal` than its `off_way_least` joins (on it: 0).
static func _off_way_problems(map: BiomeMap, joined: Array[PackedInt32Array], by_kind: Dictionary, goal: int) -> PackedStringArray:
	var found := PackedStringArray()
	var off: PackedInt32Array = PackedInt32Array()
	for room in range(1, map.rooms()):
		var rule: KindRule = by_kind.get(map.room_kinds[room]) as KindRule
		if rule == null or not rule.off_way:
			continue
		if off.is_empty():
			off = GraphBuilder.way_distances(joined, goal)
		if off[room] < rule.off_way_least:
			found.append("room %d's kind '%s' stands off the way, %d joins from it at least, but stands %d from it." % [room, rule.kind, rule.off_way_least, off[room]])
	return found


## What breaks the gate rules in `map` (open-world OW4), one line each: gate rows not laid; a gate
## the biome's table does not put before its room's kind, or one before the start room; a need its
## gate's line cannot name (`MapRules.gate_needs`: not in the biome's loot); a gated room on a shortest
## way from the start room to the boss's room `goal`; the boss or a fight reached only through a gate;
## a kind entering by a secret with no rock before it.
static func gate_problems(map: BiomeMap, rules: MapRules, content: RunContent, shapes: Dictionary, goal: int, look: MapLookups = null) -> PackedStringArray:
	var found := PackedStringArray()
	if not map.has_gates():
		found.append("its gates were never placed (BiomeMap.room_gates has %d rows for %d rooms)." % [map.room_gates.size(), map.rooms()])
		return found
	if look == null:
		look = MapLookups.new(rules, content, shapes)
	var needs: Dictionary = {}
	for gate: StringName in GateRule.GATES:
		needs[gate] = look.gate_needs(gate)
	var gated := PackedByteArray()
	gated.resize(map.rooms())
	for room in map.rooms():
		var gate: StringName = map.gate_of(room)
		if _enters_by_secret(content, map.room_kinds[room]) and gate != GateRule.GATE_ROCK:
			found.append("room %d's kind '%s' enters by a secret, but stands behind '%s', not a rock." % [room, map.room_kinds[room], gate])
		if gate == &"":
			continue
		gated[room] = 1
		var named: bool = false
		for rule: GateRule in rules.gates_before(map.room_kinds[room]):
			named = named or rule.gate == gate
		if room == 0 or not named:
			found.append("room %d (%s) stands behind a '%s', which the biome's gates put before no such room." % [room, map.room_kinds[room], gate])
		if not (needs.get(gate, []) as Array).has(map.need_of(room)):
			found.append("room %d's '%s' needs '%s', which the biome's loot does not give (MapRules.gate_needs)." % [room, gate, map.need_of(room)])
	if goal < 0 or goal >= map.rooms():
		return found
	var off: PackedInt32Array = map.way_distances(goal)
	var reached: PackedByteArray = reached_past(map, gated)
	for room in map.rooms():
		if gated[room] != 0 and off[room] == 0:
			found.append("room %d (%s) stands behind a gate on the way to the boss." % [room, map.room_kinds[room]])
		if (room == goal or _fights(content, map.room_kinds[room])) and gated[room] == 0 and reached[room] == 0:
			found.append("room %d (%s) is reached only through a gate: a gate is never on a way to the boss, and a fight never stands behind one alone." % [room, map.room_kinds[room]])
	return found


## The rooms of `map` reached from the start room passing no room of `blocked` (1 by room), 1 each
## (`GraphBuilder.reached_past`).
static func reached_past(map: BiomeMap, blocked: PackedByteArray) -> PackedByteArray:
	return GraphBuilder.reached_past(map.joined(), blocked)


## Step 7 (open-world OW4): `map`'s gates placed by `rules.gates`, rolled by `dice` (the class doc).
## Every room's row is laid, so a map with no gate still `has_gates`.
static func place_gates(map: BiomeMap, rules: MapRules, content: RunContent, shapes: Dictionary, dice: MapDice, look: MapLookups = null, kept: PackedInt32Array = PackedInt32Array()) -> void:
	map.clear_gates()
	if rules.gates.is_empty() or map.rooms() == 0:
		return
	if look == null:
		look = MapLookups.new(rules, content, shapes)
	var needs: Array = []
	for rule: GateRule in rules.gates:
		needs.append(look.gate_needs(rule.gate) if rule != null else ([] as Array[StringName]))
	var goal: int = map.room_kinds.find(_end_kind(rules))
	var gated := PackedByteArray()
	gated.resize(map.rooms())
	for room in range(1, map.rooms()):
		var lines := PackedInt32Array()
		var weights := PackedFloat32Array()
		for at in rules.gates.size():
			var rule: GateRule = rules.gates[at]
			if rule != null and rule.kinds.has(map.room_kinds[room]) and not (needs[at] as Array).is_empty():
				lines.append(at)
				weights.append(rule.weight)
		if lines.is_empty():
			continue
		var picked: int = dice.pick(0, weights) if lines.size() > 1 else 0
		if picked < 0:
			continue
		var line: int = lines[picked]
		var chosen: GateRule = rules.gates[line]
		if chosen.chance < 1.0 and dice.roll(0) >= chosen.chance:
			continue
		gated[room] = 1
		if map.joins_of(room) > 1 and _cuts_off(map, content, gated, goal):
			# A room with more than one join (off the way, never a dead end) whose gate would leave a
			# fight or the boss reached only through gates stands behind none.
			gated[room] = 0
			continue
		if not kept.is_empty() and _shuts_off(map, gated, kept):
			# A room kept for a hidden join (`grown_toward`) stands behind no gate.
			gated[room] = 0
			continue
		var of_needs: Array = needs[line]
		map.set_gate(room, chosen.gate, of_needs[dice.below(0, of_needs.size())])


## The kind of the line that stands deepest (the boss's; empty: none).
static func _end_kind(rules: MapRules) -> StringName:
	for rule: KindRule in rules.kinds:
		if rule != null and rule.stands_deepest():
			return rule.kind
	return &""


## True when, past the rooms of `gated`, the boss's room `goal` or a fight of `map` is not reached.
static func _cuts_off(map: BiomeMap, content: RunContent, gated: PackedByteArray, goal: int) -> bool:
	var reached: PackedByteArray = reached_past(map, gated)
	for room in map.rooms():
		if gated[room] == 0 and reached[room] == 0 and (room == goal or _fights(content, map.room_kinds[room])):
			return true
	return false


## True when, past the rooms of `gated`, one of `rooms` of `map` is not reached (or is gated itself).
static func _shuts_off(map: BiomeMap, gated: PackedByteArray, rooms: PackedInt32Array) -> bool:
	var reached: PackedByteArray = reached_past(map, gated)
	for room: int in rooms:
		if gated[room] == 1 or reached[room] == 0:
			return true
	return false


## Each room's loot scale in `map` (open-world OW2, decision 10): `MapRules.off_way_loot` for a fight
## (a room filled with enemies, `RoomKind.FILL_ENEMIES`) off every shortest way to the boss, 1 for any
## other room. Worked out from the map as made, so derived: Run sends it in `run_room_filled`.
static func loot_scales(map: BiomeMap, rules: MapRules, content: RunContent) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(map.rooms())
	out.fill(1.0)
	if rules.off_way_loot == 1.0 or map.rooms() == 0:
		return out
	var goal: int = -1
	for rule: KindRule in rules.kinds:
		if rule != null and rule.stands_deepest():
			goal = map.room_kinds.find(rule.kind)
	if goal < 0:
		return out
	var off: PackedInt32Array = map.way_distances(goal)
	for room in map.rooms():
		if off[room] > 0 and _fights(content, map.room_kinds[room]):
			out[room] = rules.off_way_loot
	return out


## What breaks decision 11 in `map` ("unique first, then mirrored repeats, never two neighbours
## alike"; the class doc, "Layouts that repeat"), one line each: a room repeating a template while a
## template hosting its kind (with the sockets its joins need, two at most) stood in no room before it
## (rooms are numbered as placed; the start room's not counted), a repeat in a mirroring its template
## has had already, and two rooms joined (a bridge, a seam or a rune) of one template. With `whole`
## false (a map still growing) the free template is not looked for: a room on the way has its one
## join until the next is placed, so the sockets it needs are not known yet.
static func _repeat_problems(map: BiomeMap, look: MapLookups, whole: bool, end_depth: int) -> PackedStringArray:
	var found := PackedStringArray()
	var had: Dictionary = {}  # template -> [its first room, its mirrorings so far (a bit each)]
	for room in range(1, map.rooms()):
		var template: StringName = map.room_templates[room]
		var bit: int = 1 << map.room_mirrors[room]
		if not had.has(template):
			had[template] = [room, bit]
			continue
		var first: int = had[template][0]
		if (int(had[template][1]) & bit) != 0:
			found.append("rooms %d and %d are both %s in mirroring %d: a template repeats only in a mirroring it has not had." % [first, room, template, map.room_mirrors[room]])
		if whole:
			for free: RoomBase in look.templates(map.room_kinds[room], mini(2, map.joins_of(room))):
				if not had.has(free.id) and free.stands_at(map.depths[room], end_depth):
					found.append("room %d repeats %s while %s, hosting its kind, stood in no room yet: every template once before a repeat." % [room, template, free.id])
					break
		had[template][1] = int(had[template][1]) | bit
	for bridge in map.bridges():
		_neighbours_alike(map, map.end_room(bridge, 0), map.end_room(bridge, 1), found)
	for rune in map.runes():
		_neighbours_alike(map, map.rune_room(rune, 0), map.rune_room(rune, 1), found)
	return found


## Into `found`, rooms `a` and `b` (joined) where both are of one template (a made-up room's, &"",
## never counts).
static func _neighbours_alike(map: BiomeMap, a: int, b: int, found: PackedStringArray) -> void:
	if a < 0 or b < 0 or a >= map.rooms() or b >= map.rooms() or a == b:
		return
	if map.room_templates[a] == map.room_templates[b] and map.room_templates[a] != &"":
		found.append("rooms %d and %d are joined and both %s: never two neighbours alike." % [mini(a, b), maxi(a, b), map.room_templates[a]])


## How many bridges between two free sockets of two rooms not yet joined, spanned by a walkway of
## the biome clear of every other piece and keeping the rules, `map` still leaves (step 5b, the extra
## entrances): none for a map the generator made, so no two doorways face each other a bridge apart
## unjoined where they could be (the owner, 2026-11-20). The tests read every seed by it.
static func joins_left(map: BiomeMap, rules: MapRules, content: RunContent, shapes: Dictionary) -> int:
	if not map.is_made():
		return 0
	var growth := Growth.new(rules, content, shapes, null)
	growth.style = rules.styles[0] if not rules.styles.is_empty() else null
	growth.take_map(map)
	return growth.joins_left()


## The fewest fights (rooms of a kind filled with enemies) on any way from the start room to room
## `goal` over `map`'s joins (bridges and runes; the goal not counted).
static func fights_on_way(map: BiomeMap, content: RunContent, goal: int) -> int:
	return _fights_on_way(map.joined(), map, content, goal)


## `fights_on_way` over `joined` (`map`'s joins, read once): the cheapest way where each room costs its
## own fight to enter (`GraphBuilder.cheapest_way`).
static func _fights_on_way(joined: Array[PackedInt32Array], map: BiomeMap, content: RunContent, goal: int) -> int:
	if goal < 0 or goal >= map.rooms():
		return 0
	var costs := PackedInt32Array()
	costs.resize(map.rooms())
	for room in map.rooms():
		costs[room] = 1 if _fights(content, map.room_kinds[room]) else 0
	return GraphBuilder.cheapest_way(joined, goal, costs)


static func _fights(content: RunContent, kind: StringName) -> bool:
	var of_kind: RoomKind = content.kind(kind)
	return of_kind != null and of_kind.fill == RoomKind.FILL_ENEMIES


## True when a room of kind `kind` enters by a secret (`RoomKind.DOOR_SECRET`).
static func _enters_by_secret(content: RunContent, kind: StringName) -> bool:
	var of_kind: RoomKind = content.kind(kind) if kind != &"" else null
	return of_kind != null and of_kind.door == RoomKind.DOOR_SECRET


## The map of the start room alone (`MapRules.start_only`: a test's pinned room): the first template
## of the biome hosting the start room's kind, unmirrored at (0, 0), filled as its kind fills.
static func _start_alone(definition: RunDefinition, rules: MapRules, content: RunContent, shapes: Dictionary, sim: Sim, players: int) -> BiomeMap:
	var map := BiomeMap.new()
	map.biome = rules.biome
	var host: RoomBase = rules.biome_templates(content, shapes, rules.start_kind, 0)[0]
	map.add_room(host.id, Vector2.ZERO, 0, rules.start_kind)
	map.work_out_depths()
	map.clear_gates()
	_fill(map, definition, rules, content, players, MapDice.new(sim, PURPOSE, 0, Step.size()))
	return map


## Step 6: each room its scale (its depth, the run's players) and its enemies, as its kind fills.
static func _fill(map: BiomeMap, definition: RunDefinition, rules: MapRules, content: RunContent, players: int, dice: MapDice) -> void:
	for room in map.rooms():
		var filled: Array = room_fill(map, room, definition, rules, content, players, dice)
		map.fill_room(room, filled[0], filled[1], filled[2], filled[3])


## Room `room`'s fill as step 6 rolls it: [its scale, its enemies, their elite cards, its depth's
## level: its scale with one player, which an enemy's aim sharpens by (`AimTuning`; the owner,
## 2026-11-19: depth only, never the players)].
static func room_fill(map: BiomeMap, room: int, definition: RunDefinition, rules: MapRules, content: RunContent, players: int, dice: MapDice) -> Array:
	var depth: int = map.depths[room]
	var scale: float = definition.biome_room_scale(rules, depth, players)
	var enemies: Array[StringName] = []
	var elites: int = 0
	var kind: RoomKind = content.kind(map.room_kinds[room])
	var fill: StringName = kind.fill
	match fill:
		RoomKind.FILL_ENEMIES, RoomKind.FILL_ELITES:
			enemies = RoomFill.spend(rules.foe_pool(content, kind, depth), RunScaling.scaled_budget(rules.room_budget, scale), dice, Step.FILL)
			if fill == RoomKind.FILL_ELITES:
				elites = enemies.size()
			elif rules.elite_depth >= 0 and depth >= rules.elite_depth and dice.roll(Step.FILL) < rules.elite_chance:
				elites = 1
		RoomKind.FILL_BOSS, RoomKind.FILL_MINI_BOSS:
			var bosses: Array[EnemyBase] = rules.foe_pool(content, kind, depth)
			enemies = [bosses[dice.below(Step.FILL, bosses.size())].id] as Array[StringName]
	var cards: Array[StringName] = []
	if elites > 0 and not rules.elite_cards.is_empty():
		for at in enemies.size():
			cards.append(rules.elite_cards[dice.below(Step.FILL, rules.elite_cards.size())] if at < elites else &"")
	return [scale, enemies, cards, definition.biome_room_scale(rules, depth, 1)]


## The crossings of `walkways` (their shapes in `shapes`), by the facing of the room socket each
## leaves (`Crossing`): every way a bridge of them may join two rooms' sockets. The world's level joins
## two biomes' border rooms by them (`WorldGenerator`), as a biome joins its rooms.
static func walkway_crossings(walkways: Array[RoomBase], shapes: Dictionary) -> Array:
	var into: Array = [[], [], [], []]
	var cache: Dictionary = {}
	for walkway: RoomBase in walkways:
		add_crossings(walkway.id, shapes, cache, into)
	return into


## The crossings of walkway `id` (its shape in `shapes`, mirrored ones kept in `cache`) into `into`
## (by facing): for each of its mirrorings and each end, the facing of the room socket that end meets,
## grouped where they place the bridge alike.
static func add_crossings(id: StringName, shapes: Dictionary, cache: Dictionary, into: Array) -> void:
	for mirror: int in PieceShape.MIRRORINGS:
		var shape: PieceShape = mirrored_shape(id, mirror, shapes, cache)
		for end in 2:
			var facing: int = RoomSocket.opposite(shape.socket_facing[end])
			var span: Vector2 = shape.socket_at[1 - end] - shape.socket_at[end]
			var far_facing: int = shape.socket_facing[1 - end]
			var same: Crossing = null
			for crossing: Crossing in into[facing]:
				if crossing.template == id and crossing.from_at == shape.socket_at[end] and crossing.span == span and crossing.far_facing == far_facing:
					same = crossing
			if same == null:
				same = Crossing.new()
				same.template = id
				same.from_at = shape.socket_at[end]
				same.span = span
				same.far_facing = far_facing
				same.size = shape.size
				into[facing].append(same)
			same.mirrors.append(mirror)
			same.ends.append(end)


## Template `id`'s shape (in `shapes`) in mirroring `mirror`, made once into `cache` ("id:mirroring").
static func mirrored_shape(id: StringName, mirror: int, shapes: Dictionary, cache: Dictionary) -> PieceShape:
	var key: String = "%s:%d" % [id, mirror]
	if not cache.has(key):
		cache[key] = (shapes[id] as PieceShape).mirrored(mirror)
	return cache[key]


## One attempt's map as it grows (steps 1 to 5): a generator's scratch, never state.
class Growth:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"rules", &"content", &"shapes", &"dice", &"style", &"mirrored", &"look", &"tables", &"crossings", &"room_templates", &"room_places", &"room_mirrors", &"room_lines", &"room_kinds", &"room_shapes", &"room_rects", &"room_depths", &"room_off", &"room_free", &"room_bridges", &"bridge_templates", &"bridge_places", &"bridge_mirrors", &"bridge_ends", &"bridge_rects", &"free_at", &"used", &"end_depth", &"last_off_way", &"loops_left", &"secret_dice", &"replace_dice", &"seam_crossings", &"rune_ends", &"placing", &"whole_spans", &"loop_ends", &"loop_ends_made", &"loops_known", &"pocket_rects", &"pocket_from_rects", &"loop_clear", &"ways_out", &"nears", &"avoided", &"reach", &"pockets", &"pocket_reach", &"pocket_keys_by_far", &"pocket_spots", &"pocket_spots_more", &"spots_indexed", &"sockets_indexed", &"spots_to_index", &"lines_by_kind", &"entrance", &"entrance_side", &"entrance_socket", &"spots", &"wants", &"met", &"met_rooms", &"target_points", &"room_closeness", &"avoid_rooms", &"avoid_pieces", &"avoid_box", &"avoid_box_made", &"want_start"]
	## Every mirroring's bit (`used`; the four of `PieceShape.MIRRORINGS`, 0 to 3): a template that
	## has had them all repeats no more (those an upright one is never laid in count as had, `barred`).
	const ALL_MIRRORINGS: int = 0b1111
	## Why a growth stops that leaves no hidden join (`_meets_too_few`).
	const NO_MEETING: String = "no room of it meets a neighbour's doorway."

	var rules: MapRules = null
	var content: RunContent = null
	var shapes: Dictionary = {}
	var dice: MapDice = null
	var style: MapStyle = null
	## Mirrored shapes by "id:mirroring".
	var mirrored: Dictionary = {}
	## What the rules read of the content, each asked once (`MapLookups`, the tables').
	var look: MapLookups = null
	## What the growth reads of its rules, worked out once a making (`GrowthTables`).
	var tables: GrowthTables = null
	## For each facing of a room's socket (`RoomSocket.Facing`), the bridges that cross from it
	## (`Crossing`), one for each walkway and placement of its ends, its mirrorings that place it so
	## together.
	var crossings: Array = [[], [], [], []]
	var room_templates: Array[StringName] = []
	var room_places: Array[Vector2] = []
	var room_mirrors: Array[int] = []
	## Each room's line (null for the start room) and kind.
	var room_lines: Array[KindRule] = []
	var room_kinds: Array[StringName] = []
	var room_shapes: Array[PieceShape] = []
	var room_rects: Array[Rect2] = []
	## Each room's depth, the fewest bridges from the start room (worked out again after a loop).
	var room_depths: Array[int] = []
	## Each room's joins from the way as placed (0: the start room, the way and the boss's room; an
	## off-way line's room hangs off a room this far from it, `KindRule.off_way_least`). A loop may
	## bring a room nearer: `rule_problems` keeps the rule then.
	var room_off: Array[int] = []
	## Each room's sockets, 1 where free.
	var room_free: Array[PackedByteArray] = []
	var room_bridges: Array[int] = []
	var bridge_templates: Array[StringName] = []
	var bridge_places: Array[Vector2] = []
	var bridge_mirrors: Array[int] = []
	var bridge_ends: PackedInt32Array = PackedInt32Array()
	var bridge_rects: Array[Rect2] = []
	## The free sockets of rooms a loop may join, by where they are and the way they face
	## (`Vector3i(x, y, facing)`), to their room and socket (`Vector2i`).
	var free_at: Dictionary = {}
	## The templates the biome holds (the start room's not counted), each to the mirrorings it has had
	## (a bit for each, `1 << mirroring`).
	var used: Dictionary = {}
	## How deep the boss stands.
	var end_depth: int = 0
	## The room placed off the way last (-1: none yet).
	var last_off_way: int = -1
	## How many loops the style may still close.
	var loops_left: int = 0
	## The rolls of each secret room's way (SECRET_PURPOSE; null: every secret room by a bridge).
	var secret_dice: MapDice = null
	## The rolls of each room standing in place of another line's (REPLACE_PURPOSE; null: none does).
	var replace_dice: MapDice = null
	## As `crossings`, the seams' (`MapRules.biome_seams`): a wall-to-wall join's crossings.
	var seam_crossings: Array = [[], [], [], []]
	## The runes placed, `BiomeMap.RUNE_FIELDS` numbers each (host room, the room it leads to).
	var rune_ends: PackedInt32Array = PackedInt32Array()
	## How the room being placed is joined (`MapRules.SECRET_BRIDGE`, `SECRET_WALL`, `SECRET_RUNE`).
	var placing: int = MapRules.SECRET_BRIDGE
	## `_closable`'s scratch while the map stands as it is (`_changed` drops it as a piece is laid;
	## #972: a style with a loop pull weighs every placement of every template, tens of thousands a
	## map, and looking each of its sockets' crossings up in `free_at` was most of a map's time):
	## `loop_ends`, by where a room's socket would stand and the way it faces (`Vector3i(x, y,
	## facing)`), each crossing from there whose far end meets a free socket a loop may join, as
	## [crossing, that socket's room] (`loop_ends_made` once worked out); `loops_known`, what
	## `_loop_keeps` answered, by [parent, kind, other]. `whole_spans`: every crossing spans whole
	## pixels, so a socket at whole pixels is looked up exactly (else `_closable` asks `free_at` as
	## before).
	var whole_spans: bool = true
	var loop_ends: Dictionary = {}
	var loop_ends_made: bool = false
	var loops_known: Dictionary = {}
	## `_pocket_rects`' answers while the map stands as it is (`_changed` drops them), by the spot
	## asked (`Vector3i(x, y, facing)`); `pocket_from_rects`, `_pocket_from`'s, by the socket's spot;
	## `loop_clear`, `_closable_at`'s rooms a clear bridge meets, by the socket's spot.
	var pocket_rects: Dictionary = {}
	var pocket_from_rects: Dictionary = {}
	var loop_clear: Dictionary = {}
	## The ways out of each room a room more may hang by (`_ways_out`), by (the room, `placing`).
	var ways_out: Dictionary = {}
	## What stands near each spot a room was tried at (`_near_of`), by the spot.
	var nears: Dictionary = {}
	## What stands of the world (`avoid_rooms`, `avoid_pieces` as the growth began), by area: one for every
	## try of `grown_toward`.
	var avoided: Avoided = null
	## The longest a bridge reaches across the void, in pixels.
	var reach: float = 0.0
	## The compact pull's table (`GrowthTables`): templates by how two of their sockets stand apart.
	var pockets: Dictionary = {}
	var pocket_reach: float = 0.0
	var pocket_keys_by_far: Array = []
	## Where the pockets may stand (`_pocket_rects`), kept as sockets are freed (whole spans only):
	## by where a template not yet placed would have its first socket and the way it faces
	## (`Vector3i(x, y, facing)`), a free socket a bridge from its second socket meets, and the pocket, as
	## (the socket's number in `sockets_indexed`, the pocket's in `GrowthTables.pocket_spot_keys`); a second
	## and later one of the same spot in `pocket_spots_more`. A socket taken since is passed over.
	## `spots_indexed`: the sockets so kept, in `sockets_indexed`' order.
	var pocket_spots: Dictionary = {}
	var pocket_spots_more: Dictionary = {}
	var spots_indexed: Dictionary = {}
	var sockets_indexed: Array[Vector3i] = []
	## The sockets freed since, not kept there yet: they are as a pocket is next asked for.
	var spots_to_index: Array[Vector3i] = []
	## The biome's lines by kind.
	var lines_by_kind: Dictionary = {}
	## A biome entered from another (open-world OW11, `made_biome`): its start room is the room the
	## world's main join meets, so one of its sockets (rolled, of a start template with two at least)
	## stays free, and `entrance_side`, everything past the line through that socket across the way it
	## faces, stays clear of every room and bridge: the whole biome lies behind its entrance, which
	## faces out of it, so the world sets it beside another biome's outer edge.
	var entrance: bool = false
	var entrance_side: Rect2 = Rect2()
	## The start room's socket kept for the way in (-1: none).
	var entrance_socket: int = -1
	## A later biome grown toward its neighbours (open-world OW11b, `grown_toward`), in this growth's
	## frame (its start room at the origin): where its sockets would meet its neighbours' free doorways
	## a walkway apart (`spots`; null: not grown so); how many such meetings are still wanted with each
	## neighbour (`wants`, by its biome: each one a room lands on is kept free for a hidden join,
	## `_keep_meetings`); the doorways met so far, each with its walkway's rectangle (`met`); and what
	## already stands of the world, which nothing of it may lie over: the other biomes' rooms grown by
	## the gap between biomes (`avoid_rooms`, for its rooms) and their rooms, bridges and joins as they
	## lie (`avoid_pieces`, for its bridges, and their bridges and joins for its rooms; the walkways of
	## the meetings kept too).
	var spots: JoinSpots = null
	var wants: Dictionary = {}
	var met: Dictionary = {}
	## The rooms that keep them.
	var met_rooms: PackedInt32Array = PackedInt32Array()
	## The places of the doorways still wanted (`_target_closeness`), read again as one is met.
	var target_points: Array[Vector2] = []
	## How close each room placed comes to them (`_nearest_to_targets`), by the room.
	var room_closeness: Dictionary[int, float] = {}
	var avoid_rooms: Array[Rect2] = []
	var avoid_pieces: Array[Rect2] = []
	## The box round both (`_avoid_near`; made again as a meeting is kept).
	var avoid_box: Rect2 = Rect2()
	var avoid_box_made: bool = false
	## The start room a biome grown toward its neighbours must have (`grown_toward`): its template, its
	## mirroring and its kept socket (empty: any).
	var want_start: Array = []

	## A growth by `of_rules`, its tables (`GrowthTables`: the crossings, the pockets' table, ...)
	## `of_tables`, worked out afresh when null.
	func _init(of_rules: MapRules, of_content: RunContent, of_shapes: Dictionary, of_dice: MapDice, of_tables: GrowthTables = null) -> void:
		rules = of_rules
		content = of_content
		shapes = of_shapes
		dice = of_dice
		tables = of_tables if of_tables != null else GrowthTables.new(rules, content, shapes)
		look = tables.look
		mirrored = tables.mirrored
		crossings = tables.crossings
		seam_crossings = tables.seam_crossings
		whole_spans = tables.whole_spans
		reach = tables.reach
		pockets = tables.pockets
		pocket_reach = tables.pocket_reach
		pocket_keys_by_far = tables.pocket_keys_by_far
		lines_by_kind = tables.lines_by_kind

	## Nothing of it lies over `rooms` (its rooms) and `pieces` (its bridges, and its rooms): what stands of
	## the world, `by_area` the same.
	func keep_clear_of(rooms: Array[Rect2], pieces: Array[Rect2], by_area: Avoided) -> void:
		avoid_rooms = rooms
		avoid_pieces = pieces.duplicate()
		avoided = by_area

	## Grows the map: "" when it is made, else why not.
	func grow() -> String:
		var count: int = rules.rooms_min + dice.below(Step.ROOMS, rules.rooms_max - rules.rooms_min + 1)
		var weights := PackedFloat32Array()
		for of_style: MapStyle in rules.styles:
			weights.append(of_style.weight)
		style = rules.styles[dice.pick(Step.STYLE, weights)]
		loops_left = style.loops
		var lines: Array[KindRule] = look.lines()
		var end_line: KindRule = null
		for rule: KindRule in lines:
			if rule.stands_deepest():
				end_line = rule
		var pool: Array[KindRule] = _roll_kinds(lines, end_line, count)
		var open_way: int = 0
		for rule: KindRule in pool:
			if not rule.dead_end and not rule.off_way:
				open_way += 1
		var way: int = roundi(style.way_share * float(pool.size() + 1))
		# A room standing just before the boss (`KindRule.before_end`: the fountain) is no fight, so
		# the way takes one room more for it.
		var before_end: int = 1 if _before_end_of(pool) != null else 0
		way = clampi(way, rules.fights_on_way + 1 + before_end, open_way + 1)
		if not rules.way_kinds.is_empty():
			way = rules.way_kinds.size() + 1
		if way < 2 and not pool.is_empty():
			way = mini(2, open_way + 1)
		end_depth = way
		var on_way: Array[KindRule] = []
		var why: String = _pick_way(pool, way, end_line, on_way) if rules.way_kinds.is_empty() else _written_way(pool, end_line, on_way)
		if why != "":
			return why
		why = _place_start()
		if why != "":
			return why
		_read_target_points()
		for depth in range(1, way):
			why = _place(on_way[depth - 1], depth - 1, 2)
			if why != "":
				return "on the way, %s" % why
		why = _place(end_line, way - 1, 1)
		if why != "":
			return "the boss's room: %s" % why
		for rule: KindRule in _off_way_order(pool):
			# The dead ends come last and meet no doorway: a try that has met none by then never will.
			# Nor will most that have met none by their first SEEK_ROOMS rooms off the way.
			if (rule.dead_end or room_templates.size() > end_depth + SEEK_ROOMS) and _meets_too_few():
				return NO_MEETING
			why = _place_off_way(rule)
			if why != "":
				return why
			# A loop is closed as soon as it can be, before a later room stands in its way.
			_close_loops()
		if _meets_too_few():
			return NO_MEETING
		_add_entrances()
		var problems: PackedStringArray = BiomeGenerator.rule_problems(to_map(), rules, content, shapes, true, look)
		return problems[0] if not problems.is_empty() else ""

	## True when only a map that meets a doorway of one neighbour will do (`JoinSpots.needed`) and none
	## of its is met.
	func _meets_too_few() -> bool:
		return spots != null and spots.needed >= 0 and not _met_enough()

	## True when a doorway is met: of the neighbour needed (`JoinSpots.needed`), or of any where none is.
	func _met_enough() -> bool:
		if spots.needed < 0:
			return not met.is_empty()
		for doorway: Vector3i in met:
			if doorway.x == spots.needed:
				return true
		return false

	## The map grown so far, moved so its corner is at (0, 0), its depths worked out.
	func to_map() -> BiomeMap:
		var map := BiomeMap.new()
		map.biome = rules.biome
		map.style = style.id if style != null else &""
		var corner := Vector2(INF, INF)
		for rect: Rect2 in room_rects + bridge_rects:
			corner = corner.min(rect.position)
		if room_rects.is_empty():
			corner = Vector2.ZERO
		for room in room_templates.size():
			map.add_room(room_templates[room], room_places[room] - corner, room_mirrors[room], room_kinds[room])
		for bridge in bridge_templates.size():
			var at: int = bridge * BiomeMap.END_FIELDS
			map.add_bridge(bridge_templates[bridge], bridge_places[bridge] - corner, bridge_mirrors[bridge], bridge_ends[at], bridge_ends[at + 1], bridge_ends[at + 2], bridge_ends[at + 3])
		for rune in rune_ends.size() / BiomeMap.RUNE_FIELDS:
			map.add_rune(rune_ends[rune * BiomeMap.RUNE_FIELDS], rune_ends[rune * BiomeMap.RUNE_FIELDS + 1])
		map.work_out_depths()
		return map

	# --- Step 2: the kinds ---------------------------------------------------------------------

	## The rooms' lines past the start room and the boss: each line's least, the chance rooms within
	## `rooms_max`, then the lines with no limit by weight until `count` rooms (the boss's counted).
	func _roll_kinds(lines: Array[KindRule], end_line: KindRule, count: int) -> Array[KindRule]:
		var pool: Array[KindRule] = []
		for rule: KindRule in lines:
			if rule != end_line:
				for k in rule.least:
					pool.append(rule)
		# The chance rooms: every line's rolls made in line order, then the rooms won take the slots
		# left within `rooms_max` line by line, the lines with the fewest chance rooms first (line
		# order between two alike), so a one-off (a challenge room) is never crowded out by a line of
		# many (the treasure rooms fill what is left: the owner, 2026-11-19). Added in line order.
		var won := PackedInt32Array()
		won.resize(lines.size())
		for at in lines.size():
			var rule: KindRule = lines[at]
			# A line standing in place of another's adds no room of its own (`_replace_rooms`).
			if rule == end_line or rule.chance <= 0.0 or rule.replaces != &"":
				continue
			for k in rule.max_per_run - rule.least:
				if dice.roll(Step.KINDS) < rule.chance:
					won[at] += 1
		var granted := PackedInt32Array()
		granted.resize(lines.size())
		var slots: int = maxi(rules.rooms_max - 1 - _counted(pool), 0)
		for at: int in _chance_order(lines):
			# A line on top of the count takes every room it won and no slot.
			var take: int = won[at] if lines[at].on_top else mini(won[at], slots)
			granted[at] = take
			if not lines[at].on_top:
				slots -= take
		for at in lines.size():
			for k in granted[at]:
				pool.append(lines[at])
		# Unique first: a filler takes no more rooms than templates host it; only a count that wants
		# more takes repeats, each template in every mirroring at most (decision 11).
		_add_fillers(lines, end_line, pool, count, 1)
		_add_fillers(lines, end_line, pool, count, PieceShape.MIRRORINGS.size())
		_replace_rooms(lines, pool)
		return pool

	## How many rooms of `pool` the room count counts: all but those of a line on top of it
	## (`KindRule.on_top`).
	static func _counted(pool: Array[KindRule]) -> int:
		var counted: int = 0
		for rule: KindRule in pool:
			if not rule.on_top:
				counted += 1
		return counted

	## The lines with no limit into `pool` by weight until `count` rooms (the boss's counted), each
	## taking no more rooms than `per_template` for each template hosting it, nor than its mirrorings.
	func _add_fillers(lines: Array[KindRule], end_line: KindRule, pool: Array[KindRule], count: int, per_template: int) -> void:
		if _counted(pool) + 1 >= count:
			return
		var fillers: Array[KindRule] = []
		var weights := PackedFloat32Array()
		var room_left := PackedInt32Array()
		for rule: KindRule in lines:
			var left: int = -pool.count(rule)
			for host: RoomBase in look.templates(rule.kind, 1):
				left += mini(per_template, (shapes[host.id] as PieceShape).mirrorings().size())
			if rule != end_line and rule.max_per_run == 0 and left > 0:
				fillers.append(rule)
				weights.append(rule.weight)
				room_left.append(left)
		while _counted(pool) + 1 < count and not fillers.is_empty():
			var at: int = dice.pick(Step.KINDS, weights)
			pool.append(fillers[at])
			room_left[at] -= 1
			if room_left[at] <= 0:
				fillers.remove_at(at)
				weights.remove_at(at)
				room_left.remove_at(at)

	## Each room of `pool` of a line another line replaces (`KindRule.replaces`: the mini boss's lair
	## for a secret room) is a room of that line instead by its `chance`, in pool order, up to its
	## `max_per_run` and the templates hosting it; rolled under REPLACE_PURPOSE.
	func _replace_rooms(lines: Array[KindRule], pool: Array[KindRule]) -> void:
		if replace_dice == null:
			return
		for rule: KindRule in lines:
			if rule.replaces == &"":
				continue
			var most: int = mini(rule.max_per_run, look.templates(rule.kind, 1).size())
			var made: int = 0
			for at in pool.size():
				if made >= most:
					break
				if pool[at].kind == rule.replaces and replace_dice.roll(0) < rule.chance:
					pool[at] = rule
					made += 1

	## The lines' indices in the order their chance rooms take slots: the fewest chance rooms
	## (`max_per_run` - `least`) first, line order between two alike.
	static func _chance_order(lines: Array[KindRule]) -> PackedInt32Array:
		var order := PackedInt32Array()
		for at in lines.size():
			var rooms: int = lines[at].max_per_run - lines[at].least
			var put: int = order.size()
			while put > 0 and lines[order[put - 1]].max_per_run - lines[order[put - 1]].least > rooms:
				put -= 1
			order.insert(put, at)
		return order

	# --- Step 3: the way -----------------------------------------------------------------------

	## The rooms on the way, depth 1 to `way` - 1, taken out of `pool` into `on_way`: by chance among
	## those that take their depth, are no dead end and may follow the room before, fights only once
	## the fights still needed fill every place left. "" when the way is found, else why not.
	func _pick_way(pool: Array[KindRule], way: int, end_line: KindRule, on_way: Array[KindRule]) -> String:
		var fights_left: int = rules.fights_on_way
		var before: StringName = rules.start_kind
		# A room of a line that stands just before the way's end (`KindRule.before_end`) takes the
		# way's last place, and no other.
		var last: KindRule = _before_end_of(pool)
		for depth in range(1, way):
			var places_left: int = way - depth - (1 if last != null else 0)
			var open: Array[int] = []
			for i in pool.size():
				var rule: KindRule = pool[i]
				if last != null and (rule == last) != (depth == way - 1):
					continue
				if rule.dead_end or rule.off_way or not rule.may_follow(before) or not look.fills_at(rule, depth, way):
					continue
				if rule != last and fights_left >= places_left and not BiomeGenerator._fights(content, rule.kind):
					continue
				open.append(i)
			if open.is_empty():
				return "no kind may stand %d bridges deep on the way to the boss." % depth
			var rule: KindRule = pool.pop_at(open[dice.below(Step.WAY, open.size())])
			on_way.append(rule)
			if BiomeGenerator._fights(content, rule.kind):
				fights_left -= 1
			before = rule.kind
		if not end_line.may_follow(before) or not look.fills_at(end_line, way, way):
			return "the boss may not stand %d bridges deep, after a '%s'." % [way, before]
		return ""

	## The rooms of a written way (`MapRules.way_kinds`), in its order, taken out of `pool` into `on_way`.
	## "" when each is there and may stand at its depth, else why not.
	func _written_way(pool: Array[KindRule], end_line: KindRule, on_way: Array[KindRule]) -> String:
		var way: int = rules.way_kinds.size() + 1
		var before: StringName = rules.start_kind
		for depth in range(1, way):
			var kind: StringName = rules.way_kinds[depth - 1]
			var rule: KindRule = lines_by_kind.get(kind) as KindRule
			if rule == null or not pool.has(rule) or not rule.may_follow(before) or not look.fills_at(rule, depth, way):
				return "no '%s' may stand %d bridges deep on the written way to the boss, after a '%s'." % [kind, depth, before]
			pool.erase(rule)
			on_way.append(rule)
			before = kind
		if not end_line.may_follow(before) or not look.fills_at(end_line, way, way):
			return "the boss may not stand %d bridges deep, after a '%s'." % [way, before]
		return ""

	## The line of `pool` whose room stands just before the way's end (`KindRule.before_end`; null:
	## none in the pool).
	static func _before_end_of(pool: Array[KindRule]) -> KindRule:
		for rule: KindRule in pool:
			if rule.before_end:
				return rule
		return null

	# --- Step 4: the rest off the way ----------------------------------------------------------

	## The rooms off the way in the order they are placed: those that are no dead end first, then
	## the dead ends, each in an order by chance.
	func _off_way_order(pool: Array[KindRule]) -> Array[KindRule]:
		var open: Array[KindRule] = []
		var ends: Array[KindRule] = []
		for rule: KindRule in pool:
			if rule.dead_end:
				ends.append(rule)
			else:
				open.append(rule)
		_shuffle(open)
		_shuffle(ends)
		return open + ends

	func _shuffle(rules_list: Array[KindRule]) -> void:
		for i in range(rules_list.size() - 1, 0, -1):
			var j: int = dice.below(Step.ORDER, i + 1)
			var held: KindRule = rules_list[i]
			rules_list[i] = rules_list[j]
			rules_list[j] = held

	## A room of `rule` off a room placed (`_place_off_way_now`); a secret room by the way rolled for
	## it (the class doc, "A secret room's way"), else the next way in order. "" when it is placed,
	## else why not.
	func _place_off_way(rule: KindRule) -> String:
		var why: String = _place_off_way_by(rule)
		if why == "" or rule.replaces == &"":
			return why
		# A room standing in place of another line's that cannot be placed (no depth its content fills,
		# no room for it) is a room of that line after all.
		var replaced: KindRule = lines_by_kind.get(rule.replaces) as KindRule
		return _place_off_way_by(replaced) if replaced != null else why

	## A room of `rule` off a room placed, by its secret's way where it enters by one (`_place_off_way`).
	func _place_off_way_by(rule: KindRule) -> String:
		if not BiomeGenerator._enters_by_secret(content, rule.kind):
			return _place_off_way_now(rule)
		var weights: PackedFloat32Array = rules.secret_way_weights()
		var first: int = secret_dice.pick(0, weights) if secret_dice != null else MapRules.SECRET_BRIDGE
		var order := PackedInt32Array([first])
		for way in MapRules.SECRET_WAYS:
			# Only a way the rules weigh: weighed 0, it is never taken, not even to fall back on.
			if way != first and weights[way] > 0.0:
				order.append(way)
		var why: String = ""
		for way: int in order:
			placing = way
			why = _place_off_way_now(rule)
			placing = MapRules.SECRET_BRIDGE
			if why == "":
				return ""
		return why

	## A room of `rule` off a room placed: the last room off the way by the style's `branch_chain`,
	## else one by weight (1, and `hub_pull` for each of its bridges), each tried until one has a
	## placement. "" when it is placed, else why not.
	func _place_off_way_now(rule: KindRule) -> String:
		var parents: Array[int] = []
		for room in room_templates.size():
			if _may_lead_to(room, rule):
				parents.append(room)
		if not target_points.is_empty() and not _met_enough() and _opens(rule.kind) and _door_open(rule.kind):
			# Grown toward its neighbours and at none of their doorways yet: off the rooms nearest one,
			# a few at a time.
			while not parents.is_empty():
				var nearest: Array[int] = _nearest_to_targets(parents)
				if _place_seeking(rule, nearest):
					last_off_way = room_templates.size() - 1
					return ""
				for room: int in nearest:
					parents.erase(room)
		if last_off_way >= 0 and parents.has(last_off_way) and dice.roll(Step.PARENT) < style.branch_chain:
			if _place(rule, last_off_way, 1) == "":
				last_off_way = room_templates.size() - 1
				return ""
			parents.erase(last_off_way)
		if (style.loop_pull > 0.0 or style.compact_pull > 0.0) and not parents.is_empty():
			# A style that closes loops weighs every placement off every room at once, so one that
			# leaves a loop to close is found wherever it is.
			var all_weights := PackedFloat32Array()
			for room: int in parents:
				all_weights.append(1.0 + style.hub_pull * float(room_bridges[room]))
			if _place_among(rule, parents, all_weights, 1) == "":
				last_off_way = room_templates.size() - 1
				return ""
			parents.clear()
		while not parents.is_empty():
			var weights := PackedFloat32Array()
			for room: int in parents:
				weights.append(1.0 + style.hub_pull * float(room_bridges[room]))
			var at: int = dice.pick(Step.PARENT, weights)
			if _place(rule, parents[at], 1) == "":
				last_off_way = room_templates.size() - 1
				return ""
			parents.remove_at(at)
		return "no room placed may lead to a '%s' (a free socket, a depth it takes, room round it)." % rule.kind

	## The TARGET_PARENTS rooms of `parents` that stand closest to a neighbour's doorway still wanted
	## (`_target_closeness`), the closest first (the first placed of two alike).
	func _nearest_to_targets(parents: Array[int]) -> Array[int]:
		var out: Array[int] = []
		var left: Array[int] = parents.duplicate()
		while out.size() < TARGET_PARENTS and not left.is_empty():
			var best: int = left[0]
			var closest: float = -1.0
			for room: int in left:
				if not room_closeness.has(room):
					room_closeness[room] = _target_closeness(room_rects[room])
				var close: float = room_closeness[room]
				if close > closest:
					closest = close
					best = room
			out.append(best)
			left.erase(best)
		return out

	## True when room `room` may lead to a room of `rule`: it is no dead end and not the boss's, it
	## has a free socket, and a room one bridge deeper is shallower than the boss and at a depth
	## `rule` takes, after a kind it may follow.
	func _may_lead_to(room: int, rule: KindRule) -> bool:
		var line: KindRule = room_lines[room]
		if line != null and (line.dead_end or line.stands_deepest()):
			return false
		if not room_free[room].has(1):
			return false
		if rule.off_way and room_off[room] + 1 < rule.off_way_least:
			return false
		var depth: int = room_depths[room] + 1
		return depth < end_depth and rule.may_follow(room_kinds[room]) and look.fills_at(rule, depth, end_depth)

	# --- Placing -------------------------------------------------------------------------------

	## The start room: a template hosting the start kind, any mirroring, at (0, 0).
	func _place_start() -> String:
		var start: Array = BiomeGenerator.start_rolled(BiomeGenerator.start_hosts(look, entrance), shapes, dice, entrance)
		# Grown toward its neighbours: the start room the main join meets, whatever was rolled.
		if not want_start.is_empty():
			start = want_start
		if start.is_empty():
			return "no start room%s." % (" with two sockets (one kept for the way in)" if entrance else "")
		_add_room(start[0], start[1], Vector2.ZERO, null, rules.start_kind, 0)
		if entrance:
			_keep_entrance(start[2])
		return ""

	## The start room's socket `socket` kept free for the world's main join, and everything past it
	## clear (`entrance`).
	func _keep_entrance(socket: int) -> void:
		var shape: PieceShape = room_shapes[0]
		entrance_socket = socket
		room_free[0][socket] = 0
		free_at.erase(_key(0, socket))
		if not avoid_pieces.is_empty():
			# Grown toward its neighbours (`grown_toward`): what stands of the world is known, so the
			# biome keeps clear of it alone, free to wrap round its neighbour's edge.
			entrance_side = Rect2()
			return
		var at: Vector2 = room_places[0] + shape.socket_at[socket]
		var way: Vector2 = shape.way_of(socket)
		var side: Vector2 = Vector2(absf(way.y), absf(way.x)) * ENTRANCE_REACH
		var a: Vector2 = at - side
		var b: Vector2 = at + way * ENTRANCE_REACH + side
		entrance_side = Rect2(a.min(b), (b - a).abs())

	## A room of `rule` off room `parent`, of a template with `sockets` sockets at least (`_place_among`).
	func _place(rule: KindRule, parent: int, sockets: int) -> String:
		return _place_among(rule, [parent] as Array[int], PackedFloat32Array([1.0]), sockets)

	## A room of `rule` off one of `parents` (each by its weight in `weights`), of a template with
	## `sockets` sockets at least: a template by chance, then every placement of it that fits (the
	## class doc), one picked by its parent's weight (the next template by chance where none fits);
	## in a style with a `loop_pull`, every template's placements at once, each weighed also by 1 and
	## the pull for each bridge's span it leaves between two free sockets.
	## "" when it is placed, else why not.
	func _place_among(rule: KindRule, parents: Array[int], weights: PackedFloat32Array, sockets: int) -> String:
		var hosts: Array[RoomBase] = []
		# By parent: one that may stand off it, unique first, then a repeat of a template with a mirroring
		# left (decision 11). A room that names its depth (`RoomBase.stands_at`) may stand off one parent
		# and not off another, so each is asked for itself.
		var templates: Array[RoomBase] = look.templates(rule.kind, sockets)
		var repeats: Array[bool] = []
		for parent: int in parents:
			repeats.append(not templates.any(func(room: RoomBase) -> bool: return not used.has(room.id) and _stands_off(room, parent)))
		for room: RoomBase in templates:
			for k in parents.size():
				if _may_stand_off(room, parents[k], repeats[k]):
					hosts.append(room)
					break
		if hosts.is_empty():
			return "every %s template hosting '%s' with %d sockets that stands so deep stands in the biome already, in every mirroring." % [rules.biome, rule.kind, sockets]
		var opens: bool = not (rule.dead_end or rule.stands_deepest())
		var pull: float = style.loop_pull if opens else 0.0
		# A style with no loop pull may still lean toward doorways for the extra entrances, among the
		# placements of the template picked (`MapStyle.entrance_pull`).
		var lean: float = pull if pull > 0.0 else (style.entrance_pull if opens else 0.0)
		while not hosts.is_empty():
			# A style that closes loops weighs every template's placements at once (a loop's corner
			# is rare, so it is looked for wherever it is); any other takes a template by chance.
			var trying: Array[RoomBase] = []
			if pull > 0.0 or (opens and style.compact_pull > 0.0):
				trying = hosts.duplicate()
				hosts.clear()
			else:
				trying.append(hosts.pop_at(dice.below(Step.PLACE, hosts.size())))
			var found: Array = []  # [parent, socket, crossing, template, mirroring, its socket, its place, the bridge's place]
			var found_weights := PackedFloat32Array()
			for host: RoomBase in trying:
				for k in parents.size():
					if _may_stand_off(host, parents[k], repeats[k]):
						_gather(parents[k], weights[k], lean, host.id, rule.kind, repeats[k], found, found_weights)
			if found.is_empty():
				continue
			_lay_found(found[dice.pick(Step.PLACE, found_weights)], rule)
			return ""
		return "no placement for a '%s' off room %d (%s)." % [rule.kind, parents[0], room_templates[parents[0]]]

	## How deep the boss's room stands as the map is now: a loop closed may have brought it nearer than
	## the way it was placed at the end of (`end_depth`, its number too).
	func _boss_depth() -> int:
		return room_depths[end_depth] if room_depths.size() > end_depth else end_depth

	## True when template `room` may stand as deep as a room off room `parent` (`RoomBase.stands_at`).
	func _stands_off(room: RoomBase, parent: int) -> bool:
		return room.stands_at(room_depths[parent] + 1, _boss_depth())

	## True when it may, and is one not used yet, or with `repeat` one with a mirroring left.
	func _may_stand_off(room: RoomBase, parent: int, repeat: bool) -> bool:
		return (int(used.get(room.id, 0)) != ALL_MIRRORINGS if repeat else not used.has(room.id)) and _stands_off(room, parent)

	## The placement `pick` (as `_gather` finds them) of a room of `rule` laid, with its way there.
	func _lay_found(pick: Array, rule: KindRule) -> void:
		var parent: int = pick[0]
		var crossing: Crossing = pick[2]
		var way: int = dice.below(Step.PLACE, crossing.mirrors.size())
		var room: int = _add_room(pick[3], pick[4], pick[6], rule, rule.kind, room_depths[parent] + 1)
		# The start room, the way and the boss's room are placed first (rooms 0 to `end_depth`).
		if room > end_depth:
			room_off[room] = room_off[parent] + 1
		if placing == MapRules.SECRET_RUNE:
			_add_rune(parent, room)
		else:
			_add_bridge(crossing, way, pick[7], parent, pick[1], room, pick[5])
		_keep_meetings(room)

	## A room of `rule` off one of `parents` for a biome that still looks for its first doorway of a
	## neighbour's (`spots`): that alone counts, the style's pulls wait until one is met. Every
	## placement of every template is looked at, and one picked by chance among the best there are: those
	## that meet a doorway, else those one room short of one (`JoinSpots.leads`), else any, weighed by
	## how near a doorway it stands. What a placement is worth is looked up before whether it is clear,
	## the dearer question. False when none fits. Only rooms with no door of their own look (`_door_open`), so
	## never a secret one: each way out is a bridge's.
	func _place_seeking(rule: KindRule, parents: Array[int]) -> bool:
		var all_templates: Array[RoomBase] = look.templates(rule.kind, 1)
		var best: int = 0
		var found: Array = []  # [parent, socket, crossing, template, mirroring, its socket, its place, the bridge's place]
		for parent: int in parents:
			var templates: Array[RoomBase] = RoomBase.standing_at(all_templates, room_depths[parent] + 1, _boss_depth())
			var fresh: bool = templates.any(func(room: RoomBase) -> bool: return not used.has(room.id))
			for way: WayOut in _ways_out(parent):
				for host: RoomBase in templates:
					var had: int = int(used.get(host.id, 0))
					# Unique first, then a mirroring it has not had (`_place_among`).
					if room_templates[parent] == host.id or (fresh and had != 0):
						continue
					for hang: GrowthTables.Hang in tables.hangs(host.id, way.facing):
						if (had & (1 << hang.mirror)) != 0:
							continue
						var place: Vector2 = way.far - hang.at
						var worth: int = _worth(hang, place)
						if worth < best or not way.near.is_clear(Rect2(place, hang.size)):
							continue
						if worth > best:
							best = worth
							found.clear()
						found.append([parent, way.socket, way.crossing, host.id, hang.mirror, hang.its, place, way.bridge_rect.position])
		if found.is_empty():
			return false
		var weights := PackedFloat32Array()
		for fit: Array in found:
			weights.append(1.0 if best > 0 else 1.0 + TARGET_NEAR_PULL * _target_closeness(Rect2(fit[6], tables.shapes_of(fit[3])[fit[4]].size)))
		_lay_found(found[dice.pick(Step.PLACE, weights)], rule)
		return true

	## What a room hung as `hang` at `place` is worth to a biome that looks for a
	## doorway: 2 when a free socket of it meets one, 1 when one is a room short of it, else 0.
	func _worth(hang: GrowthTables.Hang, place: Vector2) -> int:
		var worth: int = 0
		var whole: bool = hang.whole and place == place.round()
		var corner := Vector3i(roundi(place.x), roundi(place.y), 0)
		for other in hang.others_at.size():
			var spot: Vector3i = corner + hang.others_key[other] if whole else JoinSpots.key_of(place + hang.others_at[other], hang.others_facing[other])
			if spots.meetings.has(spot) and _meeting_at(spot) != null:
				return 2
			if worth == 0 and spots.leads.has(spot):
				worth = 1
		return worth

	## Every placement of template `host` off room `parent` (the class doc) into `found`, each
	## weighed in `found_weights` by `weight` times 1 and `pull` for each loop it leaves to close. As
	## `placing` says: by a walkway (a bridge), by a seam against `parent`'s wall (wall to wall: the
	## two rooms' rectangles may touch, never overlap), or where a walkway would take it, no piece
	## laid (a rune: its way need not be clear). Never off a room of `host` (no two neighbours alike);
	## with `repeat`, only in a mirroring `host` has not had (decision 11).
	func _gather(parent: int, weight: float, pull: float, host: StringName, kind: StringName, repeat: bool, found: Array, found_weights: PackedFloat32Array) -> void:
		if room_templates[parent] == host:
			return
		var had: int = int(used.get(host, 0)) if repeat else 0
		var against: int = parent if placing == MapRules.SECRET_WALL else -1
		# What the room's free sockets are weighed by, as its kind allows (`_loops_left`,
		# `_meeting_at`, `_pockets_left`): asked once for the kind, then socket by socket below.
		var opens: bool = _opens(kind)
		# Off the way only: a way drawn along its neighbour's edge is soon left no room to go on.
		var to_targets: bool = not target_points.is_empty() and room_templates.size() > end_depth and opens and _door_open(kind)
		var to_pockets: bool = style.compact_pull > 0.0 and opens and not free_at.is_empty()
		var ends: Dictionary = _loop_ends() if pull > 0.0 else {}
		for way: WayOut in _ways_out(parent):
			for hang: GrowthTables.Hang in tables.hangs(host, way.facing):
				if (had & (1 << hang.mirror)) != 0:
					continue
				var place: Vector2 = way.far - hang.at
				var rect := Rect2(place, hang.size)
				# Wall to wall a room may touch its parent, so all that stands is asked; else what is near.
				if not (way.near.is_clear(rect) if against < 0 else _room_clear(rect, against) and not _crosses_bridges(rect)):
					continue
				found.append([parent, way.socket, way.crossing, host, hang.mirror, hang.its, place, way.bridge_rect.position])
				# Its free sockets (all but the one it hangs by), each by where it stands and faces.
				var leaves: float = 1.0 + (pull * float(_loops_left(hang, place, parent, kind, ends)) if pull > 0.0 else 0.0)
				var together: float = 1.0
				if style.compact_pull > 0.0:
					together += style.compact_pull * float(_pockets_left(hang, place, rect) if to_pockets else 0)
				if style.near_pull > 0.0:
					together += style.near_pull * float(_near(rect, parent))
				if to_targets:
					var meets: int = 0
					var leading: int = 0
					for other in hang.others_at.size():
						var spot: Vector3i = JoinSpots.key_of(place + hang.others_at[other], hang.others_facing[other])
						if spots.meetings.has(spot) and _meeting_at(spot) != null:
							meets += 1
						elif spots.leads.has(spot):
							leading += 1
					together *= 1.0 + TARGET_PULL * float(meets) + LEAD_PULL * float(leading) + TARGET_NEAR_PULL * _target_closeness(rect)
				found_weights.append(weight * leaves * together)

	## How many loops the free sockets of a room hung as `hang` at `place` could close (`_closable_at`, one
	## by one). At whole pixels only a socket some crossing takes to a free one is asked (`ends`, `_loop_ends`'):
	## there are few.
	func _loops_left(hang: GrowthTables.Hang, place: Vector2, parent: int, kind: StringName, ends: Dictionary) -> int:
		var count: int = 0
		if whole_spans and hang.whole and place == place.round():
			if ends.is_empty():
				return 0
			var corner := Vector3i(roundi(place.x), roundi(place.y), 0)
			for other in hang.others_key.size():
				if ends.has(corner + hang.others_key[other]):
					count += _closable_at(place + hang.others_at[other], hang.others_facing[other], parent, kind)
			return count
		for other in hang.others_at.size():
			count += _closable_at(place + hang.others_at[other], hang.others_facing[other], parent, kind)
		return count

	## How many of the free sockets of a room hung as `hang` at `place` (covering `rect`) leave a pocket
	## (`_pocket_from`). At whole pixels only one a bridge from which meets a pocket's spot is asked.
	func _pockets_left(hang: GrowthTables.Hang, place: Vector2, rect: Rect2) -> int:
		var count: int = 0
		var whole: bool = whole_spans and hang.whole and place == place.round()
		for key: Vector3i in spots_to_index:
			_index_pocket_spots(key)
		spots_to_index.clear()
		var corner := Vector3i(roundi(place.x), roundi(place.y), 0)
		for other in hang.others_at.size():
			var facing: int = hang.others_facing[other]
			var may: bool = not whole
			if whole:
				var at := Vector3i(corner.x + hang.others_key[other].x, corner.y + hang.others_key[other].y, 0)
				for hop: Vector3i in tables.pocket_hops[facing]:
					if pocket_spots.has(at + hop):
						may = true
						break
			if may and _pocket_from(place + hang.others_at[other], facing, rect):
				count += 1
		return count

	## True when a room of kind `kind` may take a join of its own beyond the one it hangs by: its
	## line is the biome's, no dead end and not the boss's (what `_meeting_at`, `_target_closeness`
	## and `_pocket_from` count only for such a room).
	func _opens(kind: StringName) -> bool:
		var line: KindRule = lines_by_kind.get(kind) as KindRule
		return line != null and not line.dead_end and not line.stands_deepest()

	## True when a room of kind `kind` has no door of its own (a gate, a gathering, a secret's) a
	## neighbour's join could not meet (`_meeting_at`).
	func _door_open(kind: StringName) -> bool:
		var of_kind: RoomKind = content.kind(kind)
		return of_kind == null or of_kind.door == RoomKind.DOOR_NONE or of_kind.door == RoomKind.DOOR_PORTAL_HOME

	## The meeting (`JoinSpots.meetings`) a free socket at `key` (`_key`) of room `room` (-1: one not
	## placed yet) would keep: with a doorway not met yet, of a neighbour one is still wanted with, its
	## walkway clear (`_meeting_clear`); null when there is none.
	func _meeting_at(key: Vector3i, room: int = -1) -> JoinSpots.Meeting:
		if not spots.meetings.has(key):
			return null
		for meeting: JoinSpots.Meeting in spots.meetings[key]:
			if int(wants.get(meeting.doorway.x, 0)) > 0 and not met.has(meeting.doorway) and _meeting_clear(meeting.rect, room):
				return meeting
		return null

	## True when a meeting's walkway at `rect` lies over nothing this growth laid but room `room`, and
	## over no walkway kept before (what stood of the world was looked through as the meeting was found).
	## Rooms' rectangles reach a little past their sockets, so a walkway always lies over its own two.
	func _meeting_clear(rect: Rect2, room: int) -> bool:
		for other: Rect2 in bridge_rects:
			if rect.intersects(other):
				return false
		for kept: Rect2 in met.values():
			if rect.intersects(kept):
				return false
		for at in room_rects.size():
			if at != room and rect.intersects(room_rects[at]):
				return false
		return true

	## Room `room`, just placed (one off the way alone, `_gather`): each of its free sockets that meets a
	## neighbour's doorway still wanted (`_meeting_at`) kept free for a hidden join, as the entrance is:
	## no bridge of the biome takes it, and no piece laid later lies over its walkway.
	func _keep_meetings(room: int) -> void:
		if target_points.is_empty() or room <= end_depth or not _opens(room_kinds[room]) or not _door_open(room_kinds[room]):
			return
		var shape: PieceShape = room_shapes[room]
		for socket in shape.sockets():
			if room_free[room][socket] == 0:
				continue
			var meeting: JoinSpots.Meeting = _meeting_at(_key(room, socket), room)
			if meeting == null:
				continue
			room_free[room][socket] = 0
			free_at.erase(_key(room, socket))
			avoid_pieces.append(meeting.rect)
			avoid_box_made = false
			met[meeting.doorway] = meeting.rect
			if not met_rooms.has(room):
				met_rooms.append(room)
			wants[meeting.doorway.x] -= 1
			_changed()
			_read_target_points()

	## `target_points` from the meetings with doorways not met yet, of neighbours still wanted.
	func _read_target_points() -> void:
		target_points.clear()
		room_closeness.clear()
		if spots == null:
			return
		var read: Dictionary = {}
		for key: Vector3i in spots.meetings:
			for meeting: JoinSpots.Meeting in spots.meetings[key]:
				if int(wants.get(meeting.doorway.x, 0)) > 0 and not met.has(meeting.doorway) and not read.has(meeting.doorway):
					read[meeting.doorway] = true
					target_points.append(meeting.at)

	## How close a room at `rect` comes to the nearest of the neighbours' doorways still wanted
	## (`target_points`): 1 within TARGET_NEAR, falling as the square of `TARGET_NEAR / distance` past
	## it: the pull that draws the biome's rooms toward its neighbour's doorways, wherever they are, so
	## they can line up.
	func _target_closeness(rect: Rect2) -> float:
		var nearest: float = INF
		var from: Vector2 = rect.position
		var to: Vector2 = rect.end
		for point: Vector2 in target_points:
			var dx: float = maxf(maxf(from.x - point.x, point.x - to.x), 0.0)
			var dy: float = maxf(maxf(from.y - point.y, point.y - to.y), 0.0)
			nearest = minf(nearest, maxf(dx, dy))
			if nearest <= TARGET_NEAR:
				return 1.0
		return (TARGET_NEAR / nearest) * (TARGET_NEAR / nearest)

	## How many rooms placed but `parent` stand within a bridge's reach of a room at `rect` (the near
	## pull's count, `MapStyle.near_pull`).
	func _near(rect: Rect2, parent: int) -> int:
		var grown: Rect2 = rect.grow(reach)
		var count: int = 0
		for room in room_rects.size():
			if room != parent and grown.intersects(room_rects[room]):
				count += 1
		return count

	## True when from a socket at `at` facing `facing` (of a room at `own`) a bridge reaches a room
	## socket of a template not yet placed whose other socket, a bridge on, meets a free socket of a
	## room placed, the template's rectangle clear.
	##
	## A room's free sockets that leave a pocket are the compact pull's count (`MapStyle.compact_pull`,
	## for a room that `_opens`): it draws the rooms together where their doorways line up, so loops
	## and extra entrances can close. The rectangles from a spot at whole pixels are asked once while
	## the map stands as it is (`pocket_from_rects`); only `own` differs between the rooms asking.
	func _pocket_from(at: Vector2, facing: int, own: Rect2) -> bool:
		if whole_spans and at == at.round():
			var key := Vector3i(roundi(at.x), roundi(at.y), facing)
			if not pocket_from_rects.has(key):
				var rects: Array[Rect2] = []
				for crossing: Crossing in crossings[facing]:
					rects.append_array(_pocket_rects(at + crossing.span, RoomSocket.opposite(crossing.far_facing)))
				pocket_from_rects[key] = rects
			for rect: Rect2 in pocket_from_rects[key]:
				if not rect.intersects(own):
					return true
			return false
		for crossing: Crossing in crossings[facing]:
			for rect: Rect2 in _pocket_rects(at + crossing.span, RoomSocket.opposite(crossing.far_facing)):
				if not rect.intersects(own):
					return true
		return false

	## Where a template not yet placed may stand with a socket at `near` facing `near_facing`, its
	## other socket a bridge from a free socket of a room placed, its rectangle clear (`_room_clear`,
	## `_crosses_bridges`): each such rectangle. Asked once for each spot at whole pixels while the
	## map stands as it is (`pocket_rects`): the placements weighed in one go meet the same spots
	## again and again.
	func _pocket_rects(near: Vector2, near_facing: int) -> Array[Rect2]:
		if near != near.round():
			return _pocket_rects_made(near, near_facing)
		var key := Vector3i(roundi(near.x), roundi(near.y), near_facing)
		if not pocket_rects.has(key):
			pocket_rects[key] = _pocket_rects_at(key) if whole_spans else _pocket_rects_made(near, near_facing)
		return pocket_rects[key]

	## `_pocket_rects` at the spot `spot` (whole pixels, whole spans), read from `pocket_spots`: the
	## same rectangles `_pocket_rects_made` finds by looking through every free socket (one within
	## `pocket_reach` is the only kind a pocket's two sockets and two bridges can meet).
	func _pocket_rects_at(spot: Vector3i) -> Array[Rect2]:
		var out: Array[Rect2] = []
		if not pocket_spots.has(spot):
			return out
		var near := Vector2(spot.x, spot.y)
		var entries: Array = [pocket_spots[spot]]
		entries.append_array(pocket_spots_more.get(spot, []))
		for entry: Vector2i in entries:
			var key: Vector3i = sockets_indexed[entry.x]
			if not free_at.has(key):
				continue
			for fit: Array in pockets[tables.pocket_spot_keys[key.z][entry.y]]:
				if used.has(fit[0]):
					continue
				var rect := Rect2(near - (fit[1] as Vector2), fit[2])
				if _room_clear(rect) and not _crosses_bridges(rect):
					out.append(rect)
		return out

	## The free socket `key` of `free_at` kept in `pocket_spots` (once; whole spans only): for each
	## crossing from it and each pocket whose second socket that crossing's far end meets, the spot of
	## the pocket's first socket.
	func _index_pocket_spots(key: Vector3i) -> void:
		if not whole_spans or spots_indexed.has(key):
			return
		var number: int = spots_indexed.size()
		spots_indexed[key] = true
		sockets_indexed.append(key)
		var at := Vector3i(key.x, key.y, 0)
		var spots_from: Array = tables.pocket_spots[key.z]
		for k in spots_from.size():
			var spot: Vector3i = at + spots_from[k]
			if pocket_spots.has(spot):
				(pocket_spots_more.get_or_add(spot, []) as Array).append(Vector2i(number, k))
			else:
				pocket_spots[spot] = Vector2i(number, k)

	## `_pocket_rects` worked out: for each free socket within `pocket_reach`, each crossing from it,
	## each template of the pockets' table whose two sockets stand so (`pockets`) and is not placed.
	func _pocket_rects_made(near: Vector2, near_facing: int) -> Array[Rect2]:
		var out: Array[Rect2] = []
		for key: Vector3i in free_at:
			var far_at := Vector2(key.x, key.y)
			if absf(far_at.x - near.x) > pocket_reach or absf(far_at.y - near.y) > pocket_reach:
				continue
			for back: Crossing in crossings[key.z]:
				var far: Vector2 = far_at + back.span
				var key4 := Vector4i(roundi(far.x - near.x), roundi(far.y - near.y), near_facing, RoomSocket.opposite(back.far_facing))
				if not pockets.has(key4):
					continue
				for fit: Array in pockets[key4]:
					if used.has(fit[0]):
						continue
					var rect := Rect2(near - (fit[1] as Vector2), fit[2])
					if _room_clear(rect) and not _crosses_bridges(rect):
						out.append(rect)
		return out

	## The ways out of room `parent` a room may hang by, as `placing` says (`_gather`): by each free socket, then
	## each crossing from it, in order, those whose bridge lies clear (a rune's need not) with room for some
	## room at its end. Worked out once and then only looked through for what was laid since: pieces are only
	## ever laid, so a way that is shut stays shut.
	func _ways_out(parent: int) -> Array[WayOut]:
		var key := Vector2i(parent, placing)
		var ways: Ways = ways_out.get(key)
		var laid: int = room_rects.size() + bridge_rects.size() + avoid_pieces.size()
		if ways != null and ways.laid == laid:
			return ways.open
		var by_wall: bool = placing == MapRules.SECRET_WALL
		var by_rune: bool = placing == MapRules.SECRET_RUNE
		if ways == null:
			ways = Ways.new()
			ways_out[key] = ways
			_find_ways(parent, ways, by_wall, by_rune)
		else:
			var still: Array[WayOut] = []
			for way: WayOut in ways.open:
				if room_free[parent][way.socket] != 0 and (by_rune or _still_clear(way.bridge_rect, parent, ways)):
					still.append(way)
			ways.open = still
		ways.laid = laid
		ways.rooms = room_rects.size()
		ways.bridges = bridge_rects.size()
		ways.pieces = avoid_pieces.size()
		if not by_wall:
			ways.open = ways.open.filter(func(way: WayOut) -> bool: return _near_of(way.far, way.near).is_clear(way.core))
		return ways.open

	## Every way out of room `parent` whose bridge lies clear into `ways` (`_ways_out`).
	func _find_ways(parent: int, ways: Ways, by_wall: bool, by_rune: bool) -> void:
		var shape: PieceShape = room_shapes[parent]
		for socket in shape.sockets():
			if room_free[parent][socket] == 0 or (by_wall and not shape.is_open_to_any(socket)):
				continue
			var at: Vector2 = room_places[parent] + shape.socket_at[socket]
			for crossing: Crossing in (seam_crossings[shape.socket_facing[socket]] if by_wall else tables.crossings_from(shape, socket)):
				var way := WayOut.new()
				way.bridge_rect = Rect2(at - crossing.from_at, crossing.size)
				if not by_rune and not _bridge_clear(way.bridge_rect, parent, -1):
					continue
				way.socket = socket
				way.crossing = crossing
				way.far = at + crossing.span
				way.facing = RoomSocket.opposite(crossing.far_facing)
				if not by_wall:
					way.core = Rect2(way.far + tables.cores[way.facing].position, tables.cores[way.facing].size)
					# Most have no room at their end: asked of all that stands, before what is near is kept.
					if not _core_clear(way.core, way.far):
						continue
					way.near = _near_of(way.far)
				ways.open.append(way)

	## True when what every room hung at `far` covers, `core`, may stand clear (some of what it may not lie over
	## is left to `Near.is_clear`).
	func _core_clear(core: Rect2, far: Vector2) -> bool:
		var grown: Rect2 = core.grow(rules.room_gap)
		for other: Rect2 in room_rects:
			if grown.intersects(other):
				return false
		if avoided != null:
			for other: Rect2 in avoided.about(far):
				if core.intersects(other):
					return false
		return true

	## True when a bridge at `rect` off room `parent`, clear as `ways` was last looked through, lies over
	## nothing laid since (`_bridge_clear`).
	func _still_clear(rect: Rect2, parent: int, ways: Ways) -> bool:
		for at in range(ways.rooms, room_rects.size()):
			if at != parent and rect.intersects(room_rects[at]):
				return false
		for at in range(ways.bridges, bridge_rects.size()):
			if rect.intersects(bridge_rects[at]):
				return false
		for at in range(ways.pieces, avoid_pieces.size()):
			if rect.intersects(avoid_pieces[at]):
				return false
		return true

	## What stands near `far`, as far as any room hung there by a socket reaches (`Near`): kept for the
	## growth's life, since pieces are only ever laid, and what was laid since is added as it is asked for
	## (of `known`, when that is its).
	func _near_of(far: Vector2, known: Near = null) -> Near:
		var near: Near = known if known != null else nears.get(far)
		if near == null:
			var most: Vector2 = tables.largest + Vector2.ONE
			near = Near.new(Rect2(far - most, most * 2.0), rules.room_gap)
			if entrance:
				near.add(entrance_side)
			if avoided != null:
				for rect: Rect2 in avoided.about(far):
					near.add(rect)
				near.pieces_seen = avoided.pieces
			nears[far] = near
		while near.rooms_seen < room_rects.size():
			near.add_room(room_rects[near.rooms_seen])
			near.rooms_seen += 1
		while near.bridges_seen < bridge_rects.size():
			near.add(bridge_rects[near.bridges_seen])
			near.bridges_seen += 1
		while near.pieces_seen < avoid_pieces.size():
			near.add(avoid_pieces[near.pieces_seen])
			near.pieces_seen += 1
		return near

	## True when a room at `rect` keeps `MapRules.room_gap` clear of every room placed but `touching`,
	## which it may touch but not overlap (wall to wall; -1: none).
	func _room_clear(rect: Rect2, touching: int = -1) -> bool:
		if entrance and rect.intersects(entrance_side):
			return false
		var grown: Rect2 = rect.grow(rules.room_gap)
		for room in room_rects.size():
			if room == touching:
				if rect.intersects(room_rects[room]):
					return false
			elif grown.intersects(room_rects[room]):
				return false
		if _avoid_near(rect):
			for other: Rect2 in avoid_rooms:
				if rect.intersects(other):
					return false
		return true

	## True when a room at `rect` lies over no bridge placed.
	func _crosses_bridges(rect: Rect2) -> bool:
		for other: Rect2 in bridge_rects:
			if rect.intersects(other):
				return true
		if _avoid_near(rect):
			for other: Rect2 in avoid_pieces:
				if rect.intersects(other):
					return true
		return false

	## False when `rect` lies clear of the box round everything avoided (`avoid_box`), so of each of
	## `avoid_rooms` and `avoid_pieces` (each within it): their rectangles need not be looked through.
	func _avoid_near(rect: Rect2) -> bool:
		if avoid_rooms.is_empty() and avoid_pieces.is_empty():
			return false
		if not avoid_box_made:
			avoid_box_made = true
			var all: Array[Rect2] = avoid_rooms + avoid_pieces
			avoid_box = all[0]
			for other: Rect2 in all:
				avoid_box = avoid_box.merge(other)
		return rect.intersects(avoid_box)

	## True when a bridge at `rect` lies over no other bridge, and over no room but `a` and `b`.
	func _bridge_clear(rect: Rect2, a: int, b: int) -> bool:
		if entrance and rect.intersects(entrance_side):
			return false
		for other: Rect2 in bridge_rects:
			if rect.intersects(other):
				return false
		for room in room_rects.size():
			if room != a and room != b and rect.intersects(room_rects[room]):
				return false
		if _avoid_near(rect):
			for other: Rect2 in avoid_pieces:
				if rect.intersects(other):
					return false
		return true

	## How many loops a room's free socket at `at` facing `facing` (of a room of kind `kind`, hung off
	## `parent`) could close: free sockets a loop may join a bridge's span from it, of a room but
	## `parent`, the bridge clear, where a loop's bridge there would keep the rules (checked on the map
	## as it would be, `_loop_keeps`: such spans are few). Summed over a room's free sockets, the loop
	## pull's count. At whole pixels, the rooms a clear bridge from the spot meets are asked once while
	## the map stands as it is (`loop_clear`); only `parent` and `kind` differ between the rooms asking.
	func _closable_at(at: Vector2, facing: int, parent: int, kind: StringName) -> int:
		if not whole_spans or at != at.round():
			return _closable_from(at, facing, parent, kind)
		var from := Vector3i(roundi(at.x), roundi(at.y), facing)
		if not loop_clear.has(from):
			var others := PackedInt32Array()
			var ends: Dictionary = _loop_ends()
			if ends.has(from):
				for end: Array in ends[from]:
					var crossing: Crossing = end[0]
					if _bridge_clear(Rect2(at - crossing.from_at, crossing.size), end[1], -1):
						others.append(end[1])
			loop_clear[from] = others
		var count: int = 0
		for other: int in loop_clear[from]:
			if other != parent and _loop_keeps_known(parent, kind, other):
				count += 1
		return count

	## `_closable_at`'s count for one socket at `at` facing `facing`, each of its crossings looked up in
	## `free_at` (a socket off whole pixels, or a crossing that is).
	func _closable_from(at: Vector2, facing: int, parent: int, kind: StringName) -> int:
		var count: int = 0
		for crossing: Crossing in crossings[facing]:
			var far: Vector2 = at + crossing.span
			var key := Vector3i(roundi(far.x), roundi(far.y), RoomSocket.opposite(crossing.far_facing))
			if not free_at.has(key):
				continue
			var other: int = (free_at[key] as Vector2i).x
			if other == parent or not _bridge_clear(Rect2(at - crossing.from_at, crossing.size), other, -1):
				continue
			if _loop_keeps_known(parent, kind, other):
				count += 1
		return count

	## `loop_ends` (above) for the map as it stands: for each free socket a loop may join, every
	## crossing whose far end meets it, by where that crossing's near end stands and faces.
	func _loop_ends() -> Dictionary:
		if loop_ends_made:
			return loop_ends
		loop_ends_made = true
		for key: Vector3i in free_at:
			var other: int = (free_at[key] as Vector2i).x
			for facing in crossings.size():
				for crossing: Crossing in crossings[facing]:
					if RoomSocket.opposite(crossing.far_facing) != key.z:
						continue
					var from := Vector3i(key.x - roundi(crossing.span.x), key.y - roundi(crossing.span.y), facing)
					if not loop_ends.has(from):
						loop_ends[from] = []
					(loop_ends[from] as Array).append([crossing, other])
		return loop_ends

	## `_loop_keeps`, asked once for each parent, kind and other room while the map stands as it is.
	func _loop_keeps_known(parent: int, kind: StringName, other: int) -> bool:
		var key: Array = [parent, kind, other]
		if not loops_known.has(key):
			loops_known[key] = _loop_keeps(parent, kind, other)
		return loops_known[key]

	## A piece was laid (a room, a bridge, a rune): what `_closable` worked out goes.
	func _changed() -> void:
		loop_ends.clear()
		loop_ends_made = false
		loops_known.clear()
		pocket_rects.clear()
		pocket_from_rects.clear()
		loop_clear.clear()

	func _shape(id: StringName, mirror: int) -> PieceShape:
		return tables.shapes_of(id)[mirror]

	func _add_room(template: StringName, mirror: int, place: Vector2, rule: KindRule, kind: StringName, depth: int) -> int:
		var shape: PieceShape = _shape(template, mirror)
		var room: int = room_templates.size()
		room_templates.append(template)
		room_places.append(place)
		room_mirrors.append(mirror)
		room_lines.append(rule)
		room_kinds.append(kind)
		room_shapes.append(shape)
		room_rects.append(shape.rect_at(place))
		room_depths.append(depth)
		room_off.append(0)
		var free := PackedByteArray()
		free.resize(shape.sockets())
		free.fill(1)
		# A room with one way on is left by that alone: its other doorways are ways in, joined from without.
		var way_on: int = shape.way_on()
		if way_on >= 0:
			free.fill(0)
			free[way_on] = 1
		# A dead end and the boss's room never take a loop's or an extra entrance's bridge (a secret
		# room is a dead end: the validator, `MapRules.biome_problems`).
		var loops: bool = rule == null or not (rule.dead_end or rule.stands_deepest())
		room_free.append(free)
		room_bridges.append(0)
		_changed()
		if rule != null:
			used[template] = int(used.get(template, 0)) | (1 << mirror) | shape.barred()
		if loops and way_on < 0:
			for socket in shape.sockets():
				var key: Vector3i = _key(room, socket)
				free_at[key] = Vector2i(room, socket)
				spots_to_index.append(key)
		return room

	## A rune in room `host` leading to room `to` (no piece: both rooms count it as a join).
	func _add_rune(host: int, to: int) -> void:
		rune_ends.append_array(PackedInt32Array([host, to]))
		_changed()
		room_bridges[host] += 1
		room_bridges[to] += 1

	func _key(room: int, socket: int) -> Vector3i:
		var at: Vector2 = room_places[room] + room_shapes[room].socket_at[socket]
		return Vector3i(roundi(at.x), roundi(at.y), room_shapes[room].socket_facing[socket])

	## A bridge of `crossing` (its `way`th mirroring) at `place`, its end at room `a`'s socket
	## `socket_a` and its far end at room `b`'s `socket_b`.
	func _add_bridge(crossing: Crossing, way: int, place: Vector2, a: int, socket_a: int, b: int, socket_b: int) -> void:
		var from_end: int = crossing.ends[way]
		var ends: PackedInt32Array = PackedInt32Array([a, socket_a, b, socket_b]) if from_end == 0 else PackedInt32Array([b, socket_b, a, socket_a])
		_lay_bridge(crossing.template, place, crossing.mirrors[way], Rect2(place, crossing.size), ends)

	## A bridge of walkway `template` at `place` in mirroring `mirror`, covering `rect`, its sockets 0
	## and 1 meeting the room sockets `ends` names (END_FIELDS numbers): those sockets taken.
	func _lay_bridge(template: StringName, place: Vector2, mirror: int, rect: Rect2, ends: PackedInt32Array) -> void:
		bridge_templates.append(template)
		bridge_places.append(place)
		bridge_mirrors.append(mirror)
		bridge_ends.append_array(ends)
		bridge_rects.append(rect)
		_changed()
		for end: Vector2i in [Vector2i(ends[0], ends[1]), Vector2i(ends[2], ends[3])]:
			room_free[end.x][end.y] = 0
			room_bridges[end.x] += 1
			free_at.erase(_key(end.x, end.y))

	## `map` (made of this growth's rules, content and shapes) as this growth's rooms and bridges, so
	## what a step would still do to it can be asked (`BiomeGenerator.joins_left`).
	func take_map(map: BiomeMap) -> void:
		var by_kind: Dictionary = {}
		for rule: KindRule in look.lines():
			by_kind[rule.kind] = rule
		for room in map.rooms():
			var rule: KindRule = by_kind.get(map.room_kinds[room]) as KindRule if room > 0 else null
			_add_room(map.room_templates[room], map.room_mirrors[room], map.room_places[room], rule, map.room_kinds[room], map.depths[room])
		for bridge in map.bridges():
			var at: int = bridge * BiomeMap.END_FIELDS
			var shape: PieceShape = _shape(map.bridge_templates[bridge], map.bridge_mirrors[bridge])
			_lay_bridge(map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge], shape.rect_at(map.bridge_places[bridge]), map.bridge_ends.slice(at, at + BiomeMap.END_FIELDS))
		for rune in map.runes():
			_add_rune(map.rune_room(rune, 0), map.rune_room(rune, 1))

	## How many bridges step 5b would still add (none for a map it finished).
	func joins_left() -> int:
		return _joins_kept().size()

	# --- Step 5: the loops ---------------------------------------------------------------------

	## Up to the style's loops still left, bridges between two free sockets a bridge's ends meet, of
	## two rooms not yet joined, each by chance among those that keep the rules.
	func _close_loops() -> void:
		while loops_left > 0:
			var kept: Array = _joins_kept()
			if kept.is_empty():
				return
			var pick: Array = kept[dice.below(Step.LOOPS, kept.size())]
			var crossing: Crossing = pick[0]
			loops_left -= 1
			_join(pick, dice.below(Step.LOOPS, crossing.mirrors.size()))

	## Step 5b, the extra entrances (the owner, 2026-11-20: "rooms can have multiple entrances, if it
	## makes sense in the layout"): once every room stands, every two free sockets of two rooms not
	## yet joined that a walkway of the biome spans (straight or a corner, clear of every other room
	## and bridge) are joined, each only where the rules still hold, one at a time (the depths worked
	## out again after each). No roll: the first that keeps the rules, in the order the sockets were
	## freed, in its walkway's first mirroring that places it so; the same rooms give the same bridges.
	func _add_entrances() -> void:
		while true:
			var kept: Array = _joins_kept()
			if kept.is_empty():
				return
			_join(kept[0], 0)

	## Every bridge between two free sockets a walkway's ends meet, of two rooms not yet joined and not
	## of one template, clear of every other piece, that keeps the rules so far: [crossing, the bridge's place, room a,
	## socket a, room b, socket b] each, in the order the sockets were freed.
	func _joins_kept() -> Array:
		var kept: Array = []
		for key: Vector3i in free_at:
			var from: Vector2i = free_at[key]
			var at := Vector2(key.x, key.y)
			for crossing: Crossing in crossings[key.z]:
				var far: Vector2 = at + crossing.span
				var other_key := Vector3i(roundi(far.x), roundi(far.y), RoomSocket.opposite(crossing.far_facing))
				if not free_at.has(other_key):
					continue
				var to: Vector2i = free_at[other_key]
				# Never two neighbours alike (decision 11): only rooms of one template repeated meet so.
				if to.x <= from.x or _joined(from.x, to.x) or room_templates[from.x] == room_templates[to.x]:
					continue
				var place: Vector2 = at - crossing.from_at
				if not _bridge_clear(Rect2(place, crossing.size), from.x, to.x):
					continue
				var join: Array = [crossing, place, from.x, from.y, to.x, to.y]
				if _keeps_rules(join):
					kept.append(join)
		return kept

	## The bridge `join` (as `_joins_kept` gives it) laid in its crossing's `way`th mirroring, the
	## depths worked out again: a new bridge can shorten a way, and the next rooms hang off the map's.
	func _join(join: Array, way: int) -> void:
		_add_bridge(join[0], way, join[1], join[2], join[3], join[4], join[5])
		var depths: PackedInt32Array = to_map().depths
		for room in room_depths.size():
			room_depths[room] = depths[room]

	func _joined(a: int, b: int) -> bool:
		for bridge in bridge_templates.size():
			var at: int = bridge * BiomeMap.END_FIELDS
			if (bridge_ends[at] == a and bridge_ends[at + 2] == b) or (bridge_ends[at] == b and bridge_ends[at + 2] == a):
				return true
		for at in range(0, rune_ends.size(), BiomeMap.RUNE_FIELDS):
			if (rune_ends[at] == a and rune_ends[at + 1] == b) or (rune_ends[at] == b and rune_ends[at + 1] == a):
				return true
		return false

	## True when the map grown so far, with a room of `kind` off room `parent` that is also bridged to
	## room `other`, would keep the rules so far (`rule_problems` of a map still growing): only who
	## joins whom is read.
	func _loop_keeps(parent: int, kind: StringName, other: int) -> bool:
		var map: BiomeMap = to_map()
		var room: int = map.add_room(&"", Vector2.ZERO, 0, kind)
		map.add_bridge(&"", Vector2.ZERO, 0, parent, 0, room, 0)
		map.add_bridge(&"", Vector2.ZERO, 0, other, 0, room, 1)
		map.work_out_depths()
		for line: String in BiomeGenerator.rule_problems(map, rules, content, shapes, false, look):
			# The made-up room's template is no template: only the rules of who joins whom count.
			if not line.begins_with("room %d's template" % room):
				return false
		return true

	## True when the map with the loop's bridge `loop_bridge` still keeps the rules so far (a loop
	## changes no count; the whole map is checked once grown).
	func _keeps_rules(loop_bridge: Array) -> bool:
		var map: BiomeMap = to_map()
		var crossing: Crossing = loop_bridge[0]
		# Only the joins and kinds are checked: its place is the generator's (checked clear already).
		map.add_bridge(crossing.template, Vector2.ZERO, crossing.mirrors[0], loop_bridge[2], loop_bridge[3], loop_bridge[4], loop_bridge[5])
		map.work_out_depths()
		return BiomeGenerator.rule_problems(map, rules, content, shapes, false, look).is_empty()


## A way a walkway crosses from a room's socket: placed with its end at the socket (`from_at`, in its
## own pixels), its far end `span` on from there, facing `far_facing`; the mirrorings of it (and
## which of its ends meets the room socket in each) that place it so.
class Crossing:
	extends RefCounted
	var template: StringName = &""
	var from_at: Vector2 = Vector2.ZERO
	var span: Vector2 = Vector2.ZERO
	var far_facing: int = 0
	var size: Vector2 = Vector2.ZERO
	var mirrors: Array[int] = []
	var ends: Array[int] = []


## What a growth laid, or must keep clear of, near one spot (`Growth._near_of`): all that a room within
## `box` could lie over.
class Near:
	extends RefCounted
	var box: Rect2 = Rect2()
	var gap: float = 0.0
	## The rooms, which another keeps `gap` clear of, and the rest, which it may not lie over.
	var rooms: Array[Rect2] = []
	var others: Array[Rect2] = []
	## How many of the growth's rooms, bridges and pieces to avoid were looked at.
	var rooms_seen: int = 0
	var bridges_seen: int = 0
	var pieces_seen: int = 0

	func _init(of_box: Rect2, of_gap: float) -> void:
		box = of_box
		gap = of_gap

	func add_room(rect: Rect2) -> void:
		if box.grow(gap).intersects(rect):
			rooms.append(rect)

	func add(rect: Rect2) -> void:
		if box.intersects(rect):
			others.append(rect)

	## True when a room at `rect` (within `box`) stands clear: `Growth._room_clear`, and no bridge crossed
	## (`Growth._crosses_bridges`).
	func is_clear(rect: Rect2) -> bool:
		var grown: Rect2 = rect.grow(gap)
		for other: Rect2 in rooms:
			if grown.intersects(other):
				return false
		for other: Rect2 in others:
			if rect.intersects(other):
				return false
		return true


## A way out of a room placed that a room more may hang by (`Growth._ways_out`): its free socket, the
## bridge from it, where that lies and ends, the way a socket there faces, what stands near there and what
## any room there covers (`GrowthTables.cores`).
class WayOut:
	extends RefCounted
	var socket: int = 0
	var crossing: Crossing = null
	var bridge_rect: Rect2 = Rect2()
	var far: Vector2 = Vector2.ZERO
	var facing: int = 0
	var near: Near = null
	var core: Rect2 = Rect2()


## A room's ways out still open (`Growth._ways_out`), and how much was laid as they were last looked through.
class Ways:
	extends RefCounted
	var open: Array[WayOut] = []
	var laid: int = -1
	var rooms: int = 0
	var bridges: int = 0
	var pieces: int = 0


## What a biome grown toward its neighbours keeps clear of, by area (squares CELL a side): each looked
## through once for every try, not at every spot of each.
class Avoided:
	extends RefCounted
	const CELL: float = 1024.0
	## How many of its rectangles are pieces (`Growth.avoid_pieces` as the growth begins).
	var pieces: int = 0
	var _all: Array[Rect2] = []
	var _most: Vector2 = Vector2.ZERO
	var _cells: Dictionary = {}

	## `most`: how far from a spot asked about a room there reaches, each way.
	func _init(rooms: Array[Rect2], of_pieces: Array[Rect2], most: Vector2) -> void:
		_all = rooms + of_pieces
		pieces = of_pieces.size()
		_most = most

	## Every one a room at `spot` could lie over, and some farther off.
	func about(spot: Vector2) -> Array[Rect2]:
		var cell := Vector2i((spot / CELL).floor())
		if not _cells.has(cell):
			var area := Rect2(Vector2(cell) * CELL - _most, Vector2(CELL, CELL) + _most * 2.0)
			var out: Array[Rect2] = []
			for rect: Rect2 in _all:
				if area.intersects(rect, true):
					out.append(rect)
			_cells[cell] = out
		return _cells[cell]
