class_name JoinSpots
extends RefCounted
## Where a later biome grown toward its neighbours (`BiomeGenerator.grown_toward`, open-world OW11b)
## can leave a hidden join: each spot a socket of a room of it would meet a neighbour's free doorway a
## walkway apart (`meetings`), and the spots one room before (`leads`), all in the growth's frame (its
## start room at the origin). The world's level fills it once for a biome (`WorldGenerator.Layout`),
## every try at the biome's map reads it and changes nothing in it. A generator's scratch, never state.

const DERIVED: Array[StringName] = [&"wants", &"meetings", &"leads", &"needed"]

## How many meetings are wanted with each neighbour, by its biome.
var wants: Dictionary = {}
## The meetings (`Meeting`) at each spot, keyed by where a socket stands and the way it faces
## (`Vector3i(x, y, facing)`, as `BiomeGenerator.Growth.free_at`).
var meetings: Dictionary = {}
## Where a socket leads to a meeting by one room more: a bridge from it reaches a socket of a template
## the biome may hold whose other socket stands at a meeting's spot. Keyed as `meetings` (a set).
var leads: Dictionary = {}
## The neighbour only a map that keeps a meeting with will do (`BiomeGenerator.Growth` gives up any
## other); -1: any map will.
var needed: int = -1


## A meeting of a socket at `spot`, facing `facing`, with doorway `doorway` (Vector3i(biome, room,
## socket)) at `at`, by a walkway covering `rect`.
func add(spot: Vector2, facing: int, doorway: Vector3i, at: Vector2, rect: Rect2) -> void:
	(meetings.get_or_add(key_of(spot, facing), []) as Array).append(Meeting.new(doorway, at, rect))


## `leads` worked out from the meetings by the biome's templates and bridges (`tables`).
func work_out_leads(tables: GrowthTables) -> void:
	leads.clear()
	for spot: Vector3i in meetings:
		for lead: Vector3i in tables.leads_to[spot.z]:
			leads[Vector3i(spot.x + lead.x, spot.y + lead.y, lead.z)] = true


static func key_of(at: Vector2, facing: int) -> Vector3i:
	return Vector3i(roundi(at.x), roundi(at.y), facing)


## A doorway of a neighbour a socket would meet: the doorway (Vector3i(biome, room, socket)), its
## place, and the rectangle of the walkway between.
class Meeting:
	extends RefCounted
	var doorway: Vector3i = Vector3i.ZERO
	var at: Vector2 = Vector2.ZERO
	var rect: Rect2 = Rect2()

	func _init(of_doorway: Vector3i, of_at: Vector2, of_rect: Rect2) -> void:
		doorway = of_doorway
		at = of_at
		rect = of_rect
