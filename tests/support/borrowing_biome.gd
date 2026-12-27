extends RefCounted
## A small biome with few rooms of its own, borrowing the rest from the crypt (`MapRules.borrows`,
## docs/milestones/graveyard.md, GY6), made of renamed copies of the crypt's content, so its worlds can
## be laid and played as any other: the moor. Its own: six fight rooms, a rest room and a boss's hall,
## with a music track, an ambience, a light and an air of their own (AMBIENT, SHADE, `air`); foes, a boss and a mini boss that fight only in it.
## Borrowed: every other kind, the bridges and the seams. Its run is the Vaults, then the moor by the
## Deep Vaults' rules.
##
##     BorrowingBiome.add_to(registry)     # the run `RUN` can be played; `remove_from` after

const BIOME: StringName = &"moor"
const LENDER: StringName = &"crypt"
const RUN: StringName = &"moor_run"
const PREFIX: String = "moor_"
const FIGHTS: Array[StringName] = [&"arena_02", &"arena_03", &"arena_04", &"arena_05", &"arena_06", &"arena_07"]
## Its own rooms: the crypt's template copied, and the one kind the copy hosts.
const HALLS: Dictionary = {&"crypt_start": &"rest", &"boss_broom": &"boss"}
## Its own rooms' light, darker and greener than the crypt's, so a picture and a test tell them apart.
const AMBIENT: float = 0.45
const SHADE := Color(0.7, 1.0, 0.8)
## And how softly light falls off there (in bands: the crypt's is soft), and how much brighter bodies are drawn.
const SOFT: float = 0.0
const LIFT: float = 1.5
## Its foes, copies of the crypt's: by folder.
const FOES: Dictionary = {&"enemies": [&"bone_husk", &"crypt_mite", &"bone_scepter"], &"bosses": [&"old_broom", &"bound_three"]}


## The moor's rooms, foes and run added to `registry` (the autoload, or a test's own); its run.
static func add_to(registry: Node) -> RunDefinition:
	var music := MusicTrack.new()
	var ambience := Ambience.new()
	var drifts: MoteSource = air()
	for id: StringName in own_kinds():
		var room := (registry.call(&"get_resource", &"rooms", id) as RoomBase).duplicate() as RoomBase
		room.id = named(id)
		room.biome = BIOME
		room.kinds = [own_kinds()[id]] as Array[StringName]
		room.music = music
		room.ambience = ambience
		room.ambient = AMBIENT
		room.shade = SHADE
		room.soft_light = SOFT
		room.body_lift = LIFT
		room.air = drifts
		registry.call(&"add", &"rooms", room)
	for folder: StringName in FOES:
		for id: StringName in FOES[folder]:
			var foe := (registry.call(&"get_resource", folder, id) as EnemyBase).duplicate() as EnemyBase
			foe.id = named(id)
			foe.biomes = [BIOME] as Array[StringName]
			registry.call(&"add", folder, foe)
	var made: RunDefinition = (registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition).copied()
	made.id = RUN
	made.changes = [] as Array[RunRuleChange]
	made.world.biomes_held = 0
	made.world.last_level = &""
	made.world.last_ending = &"gate"
	made.biomes = [made.biomes[0], _rules(made.biomes[1])] as Array[MapRules]
	registry.call(&"add", &"runs", made)
	return made


static func remove_from(registry: Node) -> void:
	registry.call(&"remove", &"runs", RUN)
	for id: StringName in own_kinds():
		registry.call(&"remove", &"rooms", named(id))
	for folder: StringName in FOES:
		for id: StringName in FOES[folder]:
			registry.call(&"remove", folder, named(id))


## What drifts in its own rooms' air: motes that glow on their own, so they show in its dark.
static func air() -> MoteSource:
	var made := MoteSource.new()
	made.kind = &"air_glimmer"
	made.rate = 8.0
	made.spread = 360.0
	made.reach = 0.0
	made.height = 16.0
	made.colours = [&"spark"] as Array[StringName]
	return made


## The id of its copy of the crypt's `id`.
static func named(id: StringName) -> StringName:
	return StringName(PREFIX + String(id))


## Its own rooms, by the crypt template each copies: the kind it hosts.
static func own_kinds() -> Dictionary:
	var kinds: Dictionary = HALLS.duplicate()
	for id: StringName in FIGHTS:
		kinds[id] = &"fight"
	return kinds


static func _rules(deep: MapRules) -> MapRules:
	deep.biome = BIOME
	deep.level = BIOME
	deep.borrows = [LENDER] as Array[StringName]
	deep.pocket_rules.biome = BIOME
	deep.pocket_rules.borrows = [LENDER] as Array[StringName]
	return deep
