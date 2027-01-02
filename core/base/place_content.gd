class_name PlaceContent
extends RefCounted
## What may stand in each place of the game (a biome's id, `RoomBase.biome`: the hub's, each of a run's),
## worked out from the content's own rules, never from a list of names: a place's rooms (its own, and
## those it borrows: `MapRules.may_hold`), the foes that fight there (`EnemyBase.biomes`) and the props
## they put there (`_props_of`: what a boss that falls leaves, what attacks dig). The props a room places are reached through the
## room. What is told to be of no place (`loose`: a foe with no biome, every prop, since only the rooms
## say where one stands) may be met anywhere, unless a place's rooms hold it. For the shared texture
## pages (`core/loading/shared_page_task.gd`), which hold no boss's own art (content/bosses: big, and one
## stands at a time), so none is listed. Nor is what a kind of room stands in each of its rooms (`alone`: the Sendoff's
## slingshot), or a folk's cage: big, once in a room, its own draw call wherever it is. View only: nothing of the game reads it.

## The places' content (rooms, foes and props), by place, in the rooms' id order.
var of_place: Dictionary[StringName, Array] = {}
## The foes with no biome and every prop: of every place, but for those a place's content holds.
var loose: Array[Resource] = []
## The props a kind of room stands in its rooms (`RoomKind.prop`), and the folk's cages, one a room: on no page, unless a room places them too.
var alone: Array[Resource] = []


## What `registry` (the Registry, or a test's stand-in with its `get_all`, `get_resource` and
## `run_content`) has for each place.
static func of(registry: Node) -> PlaceContent:
	var made := PlaceContent.new()
	var content: RunContent = registry.call(&"run_content") as RunContent
	for room: RoomBase in content.rooms:
		made._add(room.biome, room)
	for item: Resource in registry.call(&"get_all", &"runs"):
		var run := item as RunDefinition
		if run == null:
			continue
		for rules: MapRules in run.every_rules():
			for room: RoomBase in content.rooms:
				if room.biome != rules.biome and rules.may_hold(content, room):
					made._add(rules.biome, room)
	for foe: EnemyBase in content.enemies:
		for id: StringName in _props_of(foe):
			var prop := registry.call(&"get_resource", &"props", id) as Resource
			if prop != null:
				for place: StringName in foe.biomes:
					made._add(place, prop)
	var fought_in: Array[StringName] = []
	var wandering: Array[EnemyBase] = []
	for item: Resource in registry.call(&"get_all", &"enemies"):
		var foe := item as EnemyBase
		if foe == null:
			continue
		for place: StringName in foe.biomes:
			made._add(place, foe)
			if not fought_in.has(place):
				fought_in.append(place)
		if foe.wanders != null:
			wandering.append(foe)
		elif foe.biomes.is_empty():
			made.loose.append(foe)
	for foe in wandering:
		for place in fought_in:
			made._add(place, foe)
	for item: Resource in registry.call(&"get_all", &"room_kinds"):
		var stood: Resource = null if (item as RoomKind).prop == &"" else registry.call(&"get_resource", &"props", (item as RoomKind).prop) as Resource
		if stood != null and not made.alone.has(stood):
			made.alone.append(stood)
	for folk: FolkBase in FolkBase.all_of(registry):
		var cage := registry.call(&"get_resource", &"props", FolkBase.cage_of(folk.id)) as Resource
		if cage != null:
			made.alone.append(cage)
	for prop: Resource in registry.call(&"get_all", &"props"):
		if not made.alone.has(prop):
			made.loose.append(prop)
	return made


## The props `foe` puts into the room it fights in: what it leaves as it falls, and what its attacks dig.
static func _props_of(foe: EnemyBase) -> Array[StringName]:
	var found: Array[StringName] = []
	if foe.burial != null and foe.burial.leaves != &"":
		found.append(foe.burial.leaves)
	for profile: AIProfile in foe.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan != null and plan.digs != null and not found.has(plan.digs.prop):
				found.append(plan.digs.prop)
	return found


## The places there are.
func places() -> Array[StringName]:
	return of_place.keys()


## `item` is met in `place`, once (a room of no biome: nowhere).
func _add(place: StringName, item: Resource) -> void:
	if place == &"":
		return
	if not of_place.has(place):
		of_place[place] = []
	if not of_place[place].has(item):
		of_place[place].append(item)
