class_name GraphBuilder
extends RefCounted
## The graph logic a run's map shares at both of its levels (open-world OW11, docs/milestones/open-world.md,
## "The recursion is in the rules, not copied"): a biome's rooms (`BiomeGenerator`, `BiomeMap`) and the
## world's biomes (`WorldGenerator`, `WorldMap`) are both nodes joined by joins, read through
## `MapGraph` as a table of each node's neighbours (`MapGraph.joined`). Pure functions of that table:
## the depths (the fewest joins from the start node), how far each node stands from the shortest ways
## to a goal, what is reached from the start past blocked nodes, the cheapest way to a goal where
## entering a node costs, and the rule checks built on them (every node reached, the goal deepest, a
## dead end's one join). What may stand where and how two nodes are joined in space is each level's.
##
## Both levels' `rule_problems` read their graph through these, so a rule of who joins whom is
## checked one way at both. Nothing here rolls or reads a node of the scene tree.


## The fewest joins from `from` to each node over `joined` (-1: not reached).
static func depths(joined: Array[PackedInt32Array], from: int = 0) -> PackedInt32Array:
	return spread(joined, PackedInt32Array([from]) if from >= 0 and from < joined.size() else PackedInt32Array())


## The fewest joins from any node of `sources` to each node over `joined`, -1 where none reaches.
static func spread(joined: Array[PackedInt32Array], sources: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(joined.size())
	out.fill(-1)
	var queue := PackedInt32Array()
	for node: int in sources:
		out[node] = 0
		queue.append(node)
	var head: int = 0
	while head < queue.size():
		var node: int = queue[head]
		head += 1
		for other: int in joined[node]:
			if other >= 0 and other < joined.size() and out[other] < 0:
				out[other] = out[node] + 1
				queue.append(other)
	return out


## How many joins each node stands from the shortest ways from node 0 to `goal` over `joined`: 0 on
## such a way (node 0 and `goal` too), else the fewest joins to a node on one; -1 where none reaches
## (every node, with no such goal).
static func way_distances(joined: Array[PackedInt32Array], goal: int) -> PackedInt32Array:
	if goal < 0 or goal >= joined.size():
		var none := PackedInt32Array()
		none.resize(joined.size())
		none.fill(-1)
		return none
	var from_start: PackedInt32Array = depths(joined, 0)
	var from_goal: PackedInt32Array = depths(joined, goal)
	var way := PackedInt32Array()
	for node in joined.size():
		if from_start[node] >= 0 and from_goal[node] >= 0 and from_start[node] + from_goal[node] == from_start[goal]:
			way.append(node)
	return spread(joined, way)


## The nodes reached from node 0 over `joined` passing no node of `blocked` (1 by node), 1 each.
static func reached_past(joined: Array[PackedInt32Array], blocked: PackedByteArray) -> PackedByteArray:
	var reached := PackedByteArray()
	reached.resize(joined.size())
	if joined.is_empty():
		return reached
	reached[0] = 1
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var node: int = queue.pop_front()
		for other: int in joined[node]:
			if other < 0 or other >= reached.size() or reached[other] != 0 or (other < blocked.size() and blocked[other] != 0):
				continue
			reached[other] = 1
			queue.append(other)
	return reached


## The least cost of a way from node 0 to `goal` over `joined`, entering each node but the goal
## costing its `costs` (node 0 is never entered); the node count plus one where none reaches.
static func cheapest_way(joined: Array[PackedInt32Array], goal: int, costs: PackedInt32Array) -> int:
	if goal < 0 or goal >= joined.size():
		return 0
	var most: int = joined.size() + 1
	var best := PackedInt32Array()
	best.resize(joined.size())
	best.fill(most)
	best[0] = 0
	# Few nodes: relax every join until nothing changes.
	var changed: bool = true
	while changed:
		changed = false
		for from in joined.size():
			if best[from] >= most:
				continue
			for to: int in joined[from]:
				var cost: int = best[from] + (costs[to] if to != goal else 0)
				if cost < best[to]:
					best[to] = cost
					changed = true
	return best[goal]


## The nodes `depths` leaves unreached (-1), in order.
static func unreached(of_depths: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for node in of_depths.size():
		if of_depths[node] < 0:
			out.append(node)
	return out


## The nodes but `goal` standing as deep as it or deeper by `of_depths`, in order (none: the goal
## stands deepest).
static func not_shallower(of_depths: PackedInt32Array, goal: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if goal < 0 or goal >= of_depths.size():
		return out
	for node in of_depths.size():
		if node != goal and of_depths[node] >= of_depths[goal]:
			out.append(node)
	return out


## The nodes of `dead_ends` (1 by node) that more or fewer than one join reaches over `joined`.
static func not_dead_ends(joined: Array[PackedInt32Array], dead_ends: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	for node in mini(joined.size(), dead_ends.size()):
		if dead_ends[node] != 0 and joined[node].size() != 1:
			out.append(node)
	return out


## True when `joined` is a tree over its nodes: every node reached from node 0, and one join fewer
## than nodes (each join counted once from each end).
static func is_tree(joined: Array[PackedInt32Array]) -> bool:
	var ends: int = 0
	for node in joined.size():
		ends += joined[node].size()
	return unreached(depths(joined, 0)).is_empty() and ends == 2 * (joined.size() - 1)
