class_name ChamberGenerator
extends RefCounted
## Makes a chamber run's map from its definition (docs/milestones/chamber-runs.md, "The map"): each
## level (`ChamberRules`) its rows of rooms, each room's doors into the next row, its template, its place
## and its fill, all at once from the run's seed. A pure function, as `BiomeGenerator` is: the same
## definition, content, shapes, seed and players make the same map on every machine.
##
## **In order**, level by level:
## 1. **The rows**: how many rooms each holds and their kinds. The first room's row, the mini
##    boss's (`ChamberRules.mini_boss_row`) and the boss's hold one room; a breather row its kinds, each once; any other `ChamberRules.doors_least` to `doors_most`
##    rooms of the kind table's lines by weight, each a kind the row does not hold yet while the table
##    has another. A row is never wider than the doors the row before it can hold. Then one room of the level's rescue
##    rows is its rescue room instead (`ChamberRules.rescue_from`).
## 2. **The doors**: how many each room has, and which rooms of the next row they lead to: every room of
##    a row is led to, and a room's doors show as many kinds as they can (two alike are no choice). Every room before the
##    rescue room's row has a door to it, and one to another room.
## 3. **The templates**: a room's hosts its kind, stands in its row (`RoomBase.stands_at`) and has a
##    socket for its entrance and each door; one
##    not used in the level yet before any repeat, then the least used, in a mirroring it has not had,
##    and never the template of a room it is joined to while another fits. The entrance is the west
##    doorway and the doors the others (east first), so a party always comes in from the left. A room with
##    a way on of its own (`PieceShape.way_on`: the wizard's front door, his stairs up) has its first door there.
## 4. **The places**: every room ROOM_GAP clear of every other (below).
## 5. **The fill**: as a biome's room of its depth is filled (`BiomeGenerator.room_fill`), its depth its
##    row counted from the run's start; a level may weigh its boss by the players (`ChamberRules.row_scale`).
##
## **Where the rooms stand** (gameplay/run/README.md, "Where the rooms stand"): in columns, half a
## view apart, so nobody at a room's edge comes near another. The party's room is the only one laid because
## Flow keeps every other unlaid (`ChamberDoors.held_pieces`), never by the distance; closer rooms make
## the world smaller, and the room grid costs memory by the world's size.
##
## **Its rolls** are its own purposes', keyed by level, row and room (`_key`), so one row's or one room's
## never shift another's.

## The rolls' purposes: a row's width and its rooms' kinds; a row's doors; a room's template and
## mirroring; a room's fill.
const ROWS_PURPOSE: StringName = &"chamber_rows"
const DOORS_PURPOSE: StringName = &"chamber_doors"
const ROOMS_PURPOSE: StringName = &"chamber_rooms"
const FILL_PURPOSE: StringName = &"chamber_fill"
## Which of its rows the level's rescue room stands in, and which room of that row it is: apart from every
## other roll, so the rows are rolled the same with and without one.
const RESCUE_PURPOSE: StringName = &"chamber_rescue"

## How far apart two rooms stand at least, in world pixels, on the 32 px grid: a room not laid reads as
## built walls, which stop a shot or a wearer of Void Step, so they stand past what a view shows beside a
## wizard at the lip: half the picture's width at the camera's farthest zoom, 640.
const ROOM_GAP: float = 672.0


## The map of `definition`'s chamber run, made from `content` and `shapes` by `sim`'s chance (its run's
## seed) for a run of `players` players. A map not made (`BiomeMap.is_made` false) says why in
## `BiomeMap.not_made`: only a definition with problems (`RunDefinition.biome_problems`) makes none.
static func generate(definition: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1) -> ChamberMap:
	var map := ChamberMap.new()
	if definition == null or not definition.is_chambers():
		map.not_made = PackedStringArray(["No chamber run definition (RunDefinition.chambers)."])
		return map
	var problems: PackedStringArray = definition.biome_problems(content, shapes)
	if not problems.is_empty():
		map.not_made = problems
		return map
	map.biome = definition.chambers[0].rules.biome
	# The boss's room of the level before, whose door leads to this one's first room.
	var before: int = ChamberMap.NONE
	for level in definition.chambers.size():
		map.biome_ids.append(definition.chambers[level].rules.biome)
		before = _add_level(map, definition.chambers[level], level, before, level < definition.chambers.size() - 1, content, shapes, sim)
	map.work_out_depths()
	map.clear_gates()
	_place(map, shapes)
	for level in definition.chambers.size():
		var rules: ChamberRules = definition.chambers[level]
		for row in rules.rows:
			var rooms: PackedInt32Array = rooms_in(map, level, row)
			for at in rooms.size():
				var dice := MapDice.new(sim, FILL_PURPOSE, _key(level, row, at), BiomeGenerator.Step.size())
				var filled: Array = BiomeGenerator.room_fill(map, rooms[at], definition, rules.rules, content, players, dice)
				map.fill_room(rooms[at], float(filled[0]) * rules.row_scale(row, players), filled[1], filled[2], filled[3])
	return map


## What breaks the generator's rules in `map`, made of `definition` (the class doc), one line each; a
## sound map's own rules are `ChamberMap.problems`.
static func rule_problems(map: ChamberMap, definition: RunDefinition, content: RunContent, shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if map.world_biomes() != definition.chambers.size():
		found.append("%d levels; the run has %d." % [map.world_biomes(), definition.chambers.size()])
		return found
	for level in definition.chambers.size():
		var rules: ChamberRules = definition.chambers[level]
		var last: int = map.first_room(level + 1) - 1
		if map.row_of(last) != rules.rows - 1:
			found.append("level %d has %d rows, not %d." % [level, map.row_of(last) + 1, rules.rows])
			continue
		# By kind: the level's rooms the table placed (never a row of one named room nor a breather's).
		var counts: Dictionary = {}
		for row in rules.rows:
			var rooms: PackedInt32Array = rooms_in(map, level, row)
			var kinds: Array[StringName] = []
			for room: int in rooms:
				kinds.append(map.room_kinds[room])
				if not rules.kinds_at(row).has(map.room_kinds[room]):
					found.append("room %d in row %d of level %d is of kind '%s', which does not stand there." % [room, row, level, map.room_kinds[room]])
				if not rules.is_one_room(row) and rules.breather_at(row) == null:
					counts[map.room_kinds[room]] = int(counts.get(map.room_kinds[room], 0)) + 1
			if rooms.size() > rules.doors_most or (rules.is_one_room(row) and rooms.size() != 1):
				found.append("row %d of level %d holds %d rooms." % [row, level, rooms.size()])
			if rules.breather_at(row) != null and kinds.any(func(kind: StringName) -> bool: return kinds.count(kind) > 1):
				found.append("breather row %d of level %d holds a kind twice (%s)." % [row, level, kinds])
		for line: KindRule in rules.rules.kinds:
			if line.max_per_run > 0 and int(counts.get(line.kind, 0)) > line.max_per_run:
				found.append("level %d holds %d rooms of '%s', more than its max_per_run %d." % [level, counts[line.kind], line.kind, line.max_per_run])
		found.append_array(_rescue_problems(map, rules, level))
		found.append_array(_template_problems(map, rules, level, content, shapes))
	for room in map.rooms():
		var leads: PackedInt32Array = map.leads_to(room)
		if leads.is_empty() != (room == map.rooms() - 1):
			found.append("room %d has %d doors: only the last level's boss's has none." % [room, leads.size()])
		for to: int in leads:
			if leads.count(to) > 1:
				found.append("two doors of room %d lead to room %d." % [room, to])
		if leads.size() > definition.chambers[map.biome_of(room)].doors_most:
			found.append("room %d has %d doors, more than doors_most." % [room, leads.size()])
	for a in map.rooms():
		var near: Rect2 = map.room_shape(a, shapes).rect_at(map.room_places[a]).grow(ROOM_GAP)
		for b in range(a + 1, map.rooms()):
			if near.intersects(map.room_shape(b, shapes).rect_at(map.room_places[b])):
				found.append("rooms %d and %d stand less than %d px apart." % [a, b, int(ROOM_GAP)])
	return found


## Level `level`'s rescue room in `map`: one where it has its rows, led to by every room of the row before, each with
## another way on.
static func _rescue_problems(map: ChamberMap, rules: ChamberRules, level: int) -> PackedStringArray:
	var found := PackedStringArray()
	var rooms: Array = range(map.first_room(level), map.first_room(level + 1)).filter(func(room: int) -> bool: return map.room_kinds[room] == rules.rescue_kind)
	if rules.rescue_from == 0 or rooms.size() != 1:
		if rooms.size() != int(rules.rescue_from > 0):
			found.append("level %d holds %d rescue rooms." % [level, rooms.size()])
		return found
	for before: int in rooms_in(map, level, map.row_of(rooms[0]) - 1):
		var leads: PackedInt32Array = map.leads_to(before)
		if not leads.has(rooms[0]) or leads.size() < 2:
			found.append("room %d has no door to level %d's rescue room, or none past it." % [before, level])
	return found


## The rooms of level `level`'s row `row` in `map`, in order.
static func rooms_in(map: ChamberMap, level: int, row: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for room in range(map.first_room(level), map.first_room(level + 1)):
		if map.row_of(room) == row:
			found.append(room)
	return found


## Level `level`'s templates in `map` against step 3: each hosts its room's kind, none repeats while one
## that would fit stood in no room of the level before it, nor stands beside itself while another fits;
## a repeat is mirrored as none before it was while it can be; a party comes in by a west doorway.
static func _template_problems(map: ChamberMap, rules: ChamberRules, level: int, content: RunContent, shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var used: Array[StringName] = []
	# By template: its mirrorings so far (a bit each).
	var had: Dictionary = {}
	for room in range(map.first_room(level), map.first_room(level + 1)):
		var fitting: Array[StringName] = []
		var row: int = map.depths[room] - map.depths[map.first_room(level)]
		for host: RoomBase in rules.templates_at(content, shapes, map.room_kinds[room], _sockets_for(map, room), row):
			fitting.append(host.id)
		var template: StringName = map.room_templates[room]
		if not fitting.has(template):
			found.append("room %d (%s) does not host '%s' with %d sockets in row %d." % [room, template, map.room_kinds[room], _sockets_for(map, room), row])
		if used.has(template):
			for free: StringName in fitting:
				if not used.has(free):
					found.append("room %d repeats %s while %s stood in no room of its level yet." % [room, template, free])
					break
		used.append(template)
		var beside: Array[StringName] = []
		for other in range(map.first_room(level), room):
			if map.leads_to(other).has(room):
				beside.append(map.room_templates[other])
		if beside.has(template) and fitting.any(func(host: StringName) -> bool: return not beside.has(host)):
			found.append("room %d is %s as a room that leads to it is, while another fits." % [room, template])
		var bits: int = int(had.get(template, 0))
		var bit: int = 1 << map.room_mirrors[room]
		if (bits & bit) != 0 and Array((shapes[template] as PieceShape).mirrorings()).any(func(mirror: int) -> bool: return (bits & (1 << mirror)) == 0):
			found.append("room %d repeats %s in a mirroring it had, while one is left." % [room, template])
		had[template] = bits | bit
		var facings: Array = Array(map.room_shape(room, shapes).socket_facing)
		if map.entrance_of(room) != ChamberMap.NONE and facings.has(RoomSocket.Facing.WEST) and facings[map.entrance_of(room)] != RoomSocket.Facing.WEST:
			found.append("room %d is entered by another doorway than its west one." % room)
	return found


## How many sockets room `room` of `map` needs: its doors', and its entrance's.
static func _sockets_for(map: ChamberMap, room: int) -> int:
	return map.doors_from(room).size() + (0 if room == 0 else 1)


## The key of a roll of level `level`'s row `row`, room `at` in it.
static func _key(level: int, row: int, at: int = 0) -> int:
	return (level * ChamberRules.MOST_ROWS + row) * ChamberRules.MOST_DOORS + at


## Level `level` of `rules` added to `map` (steps 1 to 3), the door of room `before` (NONE: none) leading
## to its first room: its boss's room. `leads_on`: a level follows it.
static func _add_level(map: ChamberMap, rules: ChamberRules, level: int, before: int, leads_on: bool, content: RunContent, shapes: Dictionary, sim: Sim) -> int:
	var rows: Array = _rolled_rows(rules, level, content, shapes, sim)
	var first: int = map.rooms()
	# By room of the level: the rooms its doors lead to, worked out for the whole level before any
	# template is picked (a template is picked by its doors).
	var leads: Array[PackedInt32Array] = []
	var kinds: Array[StringName] = []
	var row_ends := PackedInt32Array()
	for row: Array in rows:
		kinds.append_array(row)
		row_ends.append(kinds.size())
	for row in rows.size():
		if row == rows.size() - 1:
			leads.append(PackedInt32Array())
			break
		for picked: PackedInt32Array in _rolled_doors(rules, level, row, rows[row], rows[row + 1], content, shapes, sim):
			var to := PackedInt32Array()
			for at: int in picked:
				to.append(first + row_ends[row] + at)
			leads.append(to)
	# By template: how many rooms of the level it stands in, and its mirrorings so far (a bit each).
	var used: Dictionary = {}
	var had: Dictionary = {}
	var boss: int = kinds.size() - 1
	for at in kinds.size():
		var row: int = row_ends.bsearch(at + 1)
		var in_row: int = at - (row_ends[row - 1] if row > 0 else 0)
		var dice := MapDice.new(sim, ROOMS_PURPOSE, _key(level, row, in_row), 1)
		var enters: int = 1 if at > 0 or level > 0 else 0
		# The boss's room keeps a socket for its door to the level that follows.
		var sockets: int = enters + (int(leads_on) if at == boss else leads[at].size())
		var beside: Array[StringName] = []
		for other in at:
			if leads[other].has(first + at):
				beside.append(map.room_templates[first + other])
		var template: StringName = _rolled_template(rules.templates_at(content, shapes, kinds[at], sockets, row), used, beside, dice)
		used[template] = int(used.get(template, 0)) + 1
		var mirror: int = _rolled_mirror(shapes[template], int(had.get(template, 0)), dice)
		had[template] = int(had.get(template, 0)) | (1 << mirror)
		var shape: PieceShape = (shapes[template] as PieceShape).mirrored(mirror)
		map.add_chamber(template, Vector2.ZERO, mirror, kinds[at], _entrance(shape) if enters > 0 else ChamberMap.NONE, level)
	if before != ChamberMap.NONE:
		_add_doors(map, before, PackedInt32Array([first]), shapes)
	for at in kinds.size():
		_add_doors(map, first + at, leads[at], shapes)
	return first + boss


## Step 1: the kinds of each of the level's rows' rooms, row by row (each an Array[StringName]).
static func _rolled_rows(rules: ChamberRules, level: int, content: RunContent, shapes: Dictionary, sim: Sim) -> Array:
	var rows: Array = []
	var counts: Dictionary = {}
	var rescue := MapDice.new(sim, RESCUE_PURPOSE, level, 1)
	var rescue_row: int = rules.rescue_from + rescue.below(0, rules.rescue_to - rules.rescue_from + 1) if rules.rescue_from > 0 else ChamberMap.NONE
	for row in rules.rows:
		if rules.is_one_room(row):
			rows.append(rules.kinds_at(row))
			continue
		var dice := MapDice.new(sim, ROWS_PURPOSE, _key(level, row), 1)
		var room: int = 0
		for kind: StringName in rows[row - 1]:
			room += _most_doors(rules, kind, row - 1, content, shapes)
		var width: int = mini(rules.doors_least + dice.below(0, rules.doors_most - rules.doors_least + 1), room)
		var breather: BreatherRow = rules.breather_at(row)
		var kinds: Array[StringName] = []
		if breather != null:
			var left: Array[StringName] = breather.kinds.duplicate()
			while kinds.size() < width and not left.is_empty():
				kinds.append(left.pop_at(dice.below(0, left.size())))
		else:
			for at in width:
				kinds.append(_rolled_kind(rules.lines_at(row), kinds, counts, dice))
				counts[kinds[-1]] = int(counts.get(kinds[-1], 0)) + 1
		if row == rescue_row:
			var instead: int = rescue.below(0, kinds.size())
			if breather == null:
				# The kind it stands in for is not met here: one of few may still come later.
				counts[kinds[instead]] = int(counts[kinds[instead]]) - 1
			kinds[instead] = rules.rescue_kind
		rows.append(kinds)
	return rows


## A kind of `lines` by weight, not one the row holds (`held`) while another is left, and none past its
## `max_per_run` (`counts`: the rooms the table placed in the level so far, by kind; a breather row's and
## the first room's are none of its).
static func _rolled_kind(lines: Array[KindRule], held: Array[StringName], counts: Dictionary, dice: MapDice) -> StringName:
	var free: Array[KindRule] = []
	for line: KindRule in lines:
		if line.max_per_run == 0 or int(counts.get(line.kind, 0)) < line.max_per_run:
			free.append(line)
	var fresh: Array[KindRule] = free.filter(func(line: KindRule) -> bool: return not held.has(line.kind))
	var from: Array[KindRule] = fresh if not fresh.is_empty() else free
	var weights := PackedFloat32Array()
	for line: KindRule in from:
		weights.append(line.weight)
	return from[dice.pick(0, weights)].kind


## The most doors a room of `kind` in row `row` may have: `doors_most`, or its templates' sockets past the entrance.
static func _most_doors(rules: ChamberRules, kind: StringName, row: int, content: RunContent, shapes: Dictionary) -> int:
	return mini(rules.doors_most, rules.most_sockets(content, shapes, kind, row) - 1)


## Step 2: by room of row `row` (its rooms' kinds `kinds`), the rooms of the next row (kinds `next`) its
## doors lead to, each a sorted PackedInt32Array: every room of the next row led to at least once, each
## room's doors the most kinds a set of their number can show.
static func _rolled_doors(rules: ChamberRules, level: int, row: int, kinds: Array[StringName], next: Array[StringName], content: RunContent, shapes: Dictionary, sim: Sim) -> Array:
	var dice := MapDice.new(sim, DOORS_PURPOSE, _key(level, row), 1)
	var most := PackedInt32Array()
	var counts := PackedInt32Array()
	for kind: StringName in kinds:
		most.append(mini(_most_doors(rules, kind, row, content, shapes), next.size()))
		var least: int = mini(rules.doors_least, most[-1])
		counts.append(least + dice.below(0, most[-1] - least + 1))
	# The rescue room, a bit: every room has a door to it.
	var sure: int = next.find(rules.rescue_kind) if rules.rescue_from > 0 else -1
	var must: int = 1 << sure if sure >= 0 else 0
	var ways: Array = _ways_covering(counts, next, must)
	while ways.is_empty():
		# Too few doors to lead to every room: one more for the first room that has a socket for it
		# (step 1 keeps the row within what they hold).
		for at in counts.size():
			if counts[at] < most[at]:
				counts[at] += 1
				break
		ways = _ways_covering(counts, next, must)
	return ways[dice.below(0, ways.size())]


## Every way for rooms of `counts` doors to lead to every room of `next`, each room's doors the most
## kinds a set of their number can show, every set holding the rooms `must` (as bits): each an Array of a sorted
## PackedInt32Array a room.
static func _ways_covering(counts: PackedInt32Array, next: Array[StringName], must: int = 0) -> Array:
	# Each way so far with the rooms it leads to, as bits.
	var ways: Array = [[[], 0]]
	for count: int in counts:
		var grown: Array = []
		for way: Array in ways:
			for bits: int in _best_sets(count, next, must):
				var leads: Array = (way[0] as Array).duplicate()
				var to := PackedInt32Array()
				for at in next.size():
					if (bits & (1 << at)) != 0:
						to.append(at)
				leads.append(to)
				grown.append([leads, int(way[1]) | bits])
		ways = grown
	var found: Array = []
	for way: Array in ways:
		if int(way[1]) == (1 << next.size()) - 1:
			found.append(way[0])
	return found


## The sets of `count` rooms of `next` (each as bits) that hold the rooms `must` and show the most kinds.
static func _best_sets(count: int, next: Array[StringName], must: int = 0) -> PackedInt32Array:
	var best := PackedInt32Array()
	var most: int = -1
	for bits in 1 << next.size():
		var shown: Dictionary = {}
		var size: int = 0
		for at in next.size():
			if (bits & (1 << at)) != 0:
				size += 1
				shown[next[at]] = true
		if size != count or (bits & must) != must or shown.size() < most:
			continue
		if shown.size() > most:
			most = shown.size()
			best.clear()
		best.append(bits)
	return best


## Step 3: one of `hosts` by chance: among those least used in the level (`used`, by template), one no
## joined room is of (`beside`) while there is one.
static func _rolled_template(hosts: Array[RoomBase], used: Dictionary, beside: Array[StringName], dice: MapDice) -> StringName:
	var apart: Array[RoomBase] = hosts.filter(func(host: RoomBase) -> bool: return not beside.has(host.id))
	# A template that stood in no room yet is no neighbour's, so `apart` never passes one over.
	var from: Array[RoomBase] = apart if not apart.is_empty() else hosts
	var least: int = -1
	for host: RoomBase in from:
		var times: int = int(used.get(host.id, 0))
		least = times if least < 0 else mini(least, times)
	var picked: Array[RoomBase] = from.filter(func(host: RoomBase) -> bool: return int(used.get(host.id, 0)) == least)
	return picked[dice.below(0, picked.size())].id


## A mirroring of `shape` by chance, one of those not in `had` (a bit each) while there is one.
static func _rolled_mirror(shape: PieceShape, had: int, dice: MapDice) -> int:
	var free: Array[int] = []
	for mirror: int in shape.mirrorings():
		if (had & (1 << mirror)) == 0:
			free.append(mirror)
	if free.is_empty():
		free.assign(shape.mirrorings())
	return free[dice.below(0, free.size())]


## The socket of `shape` (as placed) a party arrives at: its west doorway, else its first socket.
static func _entrance(shape: PieceShape) -> int:
	return maxi(shape.socket_facing.find(RoomSocket.Facing.WEST), 0)


## Doors from room `room` of `map` to each of `to` (sorted): at its free sockets, its way on first
## (`PieceShape.way_on`), then the east one, north, south and west, set in order from the top of the room so its
## doors never look crossed.
static func _add_doors(map: ChamberMap, room: int, to: PackedInt32Array, shapes: Dictionary) -> void:
	var shape: PieceShape = map.room_shape(room, shapes)
	var free: Array[int] = []
	for facing: int in [RoomSocket.Facing.EAST, RoomSocket.Facing.NORTH, RoomSocket.Facing.SOUTH, RoomSocket.Facing.WEST]:
		for socket in shape.sockets():
			if shape.socket_facing[socket] == facing and socket != map.entrance_of(room):
				free.append(socket)
	if free.has(shape.way_on()):
		free.erase(shape.way_on())
		free.push_front(shape.way_on())
	free.resize(to.size())
	free.sort_custom(func(a: int, b: int) -> bool: return shape.socket_at[a].y < shape.socket_at[b].y or (shape.socket_at[a].y == shape.socket_at[b].y and a < b))
	for at in to.size():
		map.add_door(room, free[at], to[at])


## Step 4: every room's place, in the rooms' order down one column after the other, as many rooms a column
## as makes the world about square; a column as wide as its widest room, ROOM_GAP between any two.
static func _place(map: ChamberMap, shapes: Dictionary) -> void:
	var side: int = 1
	while side * side < map.rooms():
		side += 1
	var at := Vector2.ZERO
	var wide: float = 0.0
	for room in map.rooms():
		if room % side == 0 and room > 0:
			at = Vector2(at.x + _on_grid(wide + ROOM_GAP), 0.0)
			wide = 0.0
		var size: Vector2 = map.room_shape(room, shapes).size
		map.room_places[room] = at
		at.y += _on_grid(size.y + ROOM_GAP)
		wide = maxf(wide, size.x)


static func _on_grid(length: float) -> float:
	return ceilf(length / PieceShape.GRID) * PieceShape.GRID
