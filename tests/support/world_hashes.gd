extends RefCounted
## A made world as one hash, every row of it (tests/gameplay/run/test_world_pinned.gd,
## tests/benchmark/world_make.gd): the world's own rows (levels, offsets, joins, pockets) and every
## biome's and pocket's map, each by every script member it keeps, so a change to any roll, room,
## bridge, fill or gate changes the hash. Made from the crypt's templates of `PINNED_ROOMS` alone
## (`pinned_content`, `pinned_shapes`) and by its run as it was then (`pinned_run`), so a room added to the crypt later changes no pinned world, and filled with
## `PINNED_FOES` alone (`pin_foes`), so an enemy added later changes none either.

## The crypt's templates when the worlds were pinned (2026-12-11, main 2d7c6ac).
const PINNED_ROOMS: Array[StringName] = [
	&"arena_01", &"arena_02", &"arena_03", &"arena_04", &"arena_05", &"arena_06", &"arena_07",
	&"arena_08", &"arena_09", &"arena_10", &"arena_11", &"arena_12", &"arena_13", &"arena_14",
	&"arena_15", &"arena_16", &"arena_17", &"arena_18", &"arena_19", &"arena_20", &"boss_broom",
	&"crypt_bridge", &"crypt_bridge_192", &"crypt_bridge_64", &"crypt_bridge_96",
	&"crypt_bridge_v128", &"crypt_bridge_v192", &"crypt_bridge_v64", &"crypt_bridge_v96",
	&"crypt_challenge", &"crypt_corner_256x384", &"crypt_corner_320", &"crypt_corner_384x256",
	&"crypt_fountain", &"crypt_lair", &"crypt_seam", &"crypt_seam_v", &"crypt_secret_a",
	&"crypt_secret_b", &"crypt_shop", &"crypt_spellmerger", &"crypt_start", &"crypt_treasure",
	&"crypt_treasure_b", &"crypt_treasure_c",
]

## The crypt's enemies and bosses when the worlds were pinned.
const PINNED_FOES: Array[StringName] = [
	&"bone_husk", &"bone_scepter", &"crypt_mite", &"ember_imp", &"rime_crook", &"spitter",
	&"splinter", &"storm_fork", &"tomb_cudgel", &"bound_three", &"old_broom",
]

## The places a world had when they were last pinned: one added to the run later is not in them.
const PINNED_PLACES: int = 3

## Members added since the pins that hold nothing in any map a pinned world is made of (`biome_ids`, a
## combined map's alone; the last place's and the places' harm, the run area's to set), each with what it
## holds then: left out while they hold it, so the pins hold what was made before them.
# (No constant: a packed array is none.)
static var nothing_since: Dictionary = {&"biome_ids": [], &"last_place": -1, &"last_ending": &"", &"bosses_fall": false, &"last_foe": &"", &"place_harm": PackedFloat32Array()}


## The hash of everything `world` holds.
static func world_hash(world: WorldMap) -> String:
	return var_to_str(_rows(world)).md5_text()


## Every script member of `object`, by name, its BiomeMaps read the same way.
static func _rows(object: Object) -> Array:
	var rows: Array = []
	for property: Dictionary in object.get_property_list():
		if (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var value: Variant = object.get(property.name)
		if nothing_since.has(property.name) and value == nothing_since[property.name]:
			continue
		if value is Array:
			var listed: Array = []
			for item: Variant in value:
				listed.append(_rows(item) if item is Object else item)
			value = listed
		elif value is Object:
			value = _rows(value)
		rows.append([property.name, value])
	return rows


## The crypt's run as it was when the worlds were pinned: its later levels still the crypt's rooms by
## those levels' rules (a copy; the graveyard and then the beach took the place of their rooms,
## docs/milestones/graveyard.md, GY8, docs/milestones/third-place.md, BJ4).
static func pinned_run(run: RunDefinition) -> RunDefinition:
	var made: RunDefinition = run.copied()
	made.biomes = made.biomes.slice(0, PINNED_PLACES)
	made.world.last_level = &""
	made.world.last_ending = &"gate"
	for later: MapRules in made.biomes.slice(1):
		later.biome = made.biomes[0].biome
		later.borrows = [] as Array[StringName]
	# No room had an island across a gap then, so a pocket might take any (`MapRules.with_isles`).
	for rules: MapRules in made.biomes:
		if rules.pocket_rules != null:
			rules.pocket_rules.with_isles = true
	for later: MapRules in made.biomes.slice(1):
		later.pocket_rules = made.biomes[0].pocket_rules
	return made


## `content` with only the crypt's templates of PINNED_ROOMS (every other biome's rooms kept) and its PINNED_FOES.
static func pinned_content(content: RunContent) -> RunContent:
	var kept: Array[RoomBase] = []
	for room: RoomBase in content.rooms:
		if room.biome != &"crypt" or PINNED_ROOMS.has(room.id):
			kept.append(room)
	content.rooms = kept
	return pin_foes(content)


## `content` with only the crypt's PINNED_FOES (every other biome's enemies kept).
static func pin_foes(content: RunContent) -> RunContent:
	content.enemies = content.enemies.filter(func(foe: EnemyBase) -> bool: return not foe.biomes.has(&"crypt") or PINNED_FOES.has(foe.id))
	return content


## `shapes` with only PINNED_ROOMS'.
static func pinned_shapes(shapes: Dictionary) -> Dictionary:
	var kept: Dictionary = {}
	for id: StringName in shapes:
		if PINNED_ROOMS.has(id):
			kept[id] = shapes[id]
	return kept
