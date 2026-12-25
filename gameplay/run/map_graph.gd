class_name MapGraph
extends RefCounted
## The small interface both levels of a run's map answer (open-world OW11, docs/milestones/open-world.md,
## "The recursion is in the rules, not copied"): nodes by number, node 0 the start, and who each
## node is joined to. A biome's map answers it with its rooms and their bridges and runes
## (`BiomeMap`), the world with its biomes and their main joins (`WorldMap`). `GraphBuilder` works out
## what both levels share from it: depths, the way to a goal, what is reached past what, the
## cheapest way, and the checks over them. Where two nodes may be joined, and how, is each level's own
## (a biome's templates and sockets, `BiomeGenerator`; the world's biomes and their border rooms'
## sockets, `WorldGenerator`), so it stays out of this interface.


## How many nodes it has.
func nodes() -> int:
	return 0


## The nodes joined to `node`, once for each join.
func neighbours(_node: int) -> PackedInt32Array:
	return PackedInt32Array()


## Every node's neighbours (`neighbours`), by node: what `GraphBuilder` reads.
func joined() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for node in nodes():
		out.append(neighbours(node))
	return out
