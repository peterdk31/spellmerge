extends RefCounted
## A mini boss for the tests and the screenshots of the mini boss lair (the owner, 2026-12-08), until
## the first real one (the Bound Three, content/bosses/) is in: the imp's body as a mini boss of the
## crypt (`stagger` `mini_boss`, `boss` for its health bar and its standing at once), bigger, with
## more health and a share more for each player. Nothing of the game's content changes; `register`
## adds it under its own id, so a lair picks it as it would a real one.
##
##     var data: EnemyBase = StandInMiniBoss.make(registry)
##     StandInMiniBoss.register(registry, data)

const ID: StringName = &"test_mini_boss"
const NAME: String = "The Stand-in Heap"
const LORE: String = "It was piled up for the tests."


## The mini boss's data: the imp of `registry` as a mini boss of `biome` from depth `min_depth` on.
static func make(registry: Node, biome: StringName = &"crypt", min_depth: int = 0) -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = ID
	# Set by name: a fixture outside the test files reads no field a spell has too (test_spell_field_reads).
	data.set(&"display_name", NAME)
	data.lore = LORE
	data.boss = true
	data.stagger = EnemyBase.MINI_BOSS
	data.biomes = [biome] as Array[StringName]
	data.min_depth = min_depth
	data.max_health = 400.0
	data.health_per_player = 0.5
	data.size = 1.6
	data.boss_intro = null
	data.phases = [] as Array[EnemyPhase]
	return data


## Register `data` in `registry`'s bosses (once: a second call changes nothing).
static func register(registry: Node, data: EnemyBase) -> void:
	if registry.call("get_resource", &"bosses", data.id) == null:
		registry.call("add", &"bosses", data)


## `content` with `data` among its enemies, in id order (a pool reads it as the registry's would).
static func added(content: RunContent, data: EnemyBase) -> RunContent:
	var enemies: Array[EnemyBase] = content.enemies.duplicate()
	enemies.append(data)
	enemies.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool: return String(a.id) < String(b.id))
	content.enemies = enemies
	return content
