class_name MapLookups
extends RefCounted
## What a biome's map reads of its rules and the content, each asked once (`BiomeGenerator`): the
## biome's lines (`MapRules.biome_lines`), its templates hosting a kind (`MapRules.biome_templates`),
## a template by id, whether a line's room may stand at a depth (its pools, `RunContent.enemy_pool`
## and kin) and what a gate may need (`MapRules.gate_needs`). The generator and its rule check ask
## these again and again for every placement, loop and attempt, and each answer scanned the content
## afresh. Each answer is the one the rules and the content give, made the first time it is asked,
## so a map made or checked with them is the one made or checked without. The arrays given are shared:
## read them, never change them. A generator's scratch, never state: kept for one making (in
## `GrowthTables`), or one check, as the rules and the content never change while it runs.

const DERIVED: Array[StringName] = [&"rules", &"content", &"shapes", &"_lines", &"_lines_made", &"_templates", &"_by_id", &"_by_id_made", &"_pools", &"_needs"]

var rules: MapRules = null
var content: RunContent = null
var shapes: Dictionary = {}

var _lines: Array[KindRule] = []
var _lines_made: bool = false
## Templates by kind, then by the sockets wanted.
var _templates: Dictionary = {}
var _by_id: Dictionary = {}
var _by_id_made: bool = false
## Whether a room filled so finds its foes at a depth, by "fill:depth".
var _pools: Dictionary = {}
## What each gate may need, by gate.
var _needs: Dictionary = {}


func _init(of_rules: MapRules, of_content: RunContent, of_shapes: Dictionary) -> void:
	rules = of_rules
	content = of_content
	shapes = of_shapes


## `MapRules.biome_lines`.
func lines() -> Array[KindRule]:
	if not _lines_made:
		_lines = rules.biome_lines(content, shapes)
		_lines_made = true
	return _lines


## `MapRules.biome_templates` of kind `kind_id` with `sockets` sockets at least.
func templates(kind_id: StringName, sockets: int) -> Array[RoomBase]:
	var of_kind: Dictionary = _templates.get_or_add(kind_id, {})
	if not of_kind.has(sockets):
		of_kind[sockets] = rules.biome_templates(content, shapes, kind_id, sockets)
	return of_kind[sockets]


## The content's room template `id` (null: none).
func template(id: StringName) -> RoomBase:
	if not _by_id_made:
		_by_id_made = true
		# The first of an id, as a scan of the rooms in order finds it.
		for room: RoomBase in content.rooms:
			if not _by_id.has(room.id):
				_by_id[room.id] = room
	return _by_id.get(id) as RoomBase


## True when a room of `rule` may stand `depth` bridges deep in a map whose boss stands `end_depth`
## deep: its line takes the depth, the boss alone at the deepest, and what fills it is there.
func fills_at(rule: KindRule, depth: int, end_depth: int) -> bool:
	if rule.stands_deepest() != (depth == end_depth) or not rule.takes_row(depth, end_depth + 1):
		return false
	var fill: StringName = content.kind(rule.kind).fill
	match fill:
		RoomKind.FILL_ENEMIES, RoomKind.FILL_ELITES, RoomKind.FILL_BOSS, RoomKind.FILL_MINI_BOSS:
			return _pool_at(fill, depth)
	return true


## `MapRules.gate_needs` of `gate`.
func gate_needs(gate: StringName) -> Array[StringName]:
	if not _needs.has(gate):
		_needs[gate] = rules.gate_needs(content, shapes, gate)
	return _needs[gate]


## True when foes to fill a room by `fill` fight in the biome at `depth`.
func _pool_at(fill: StringName, depth: int) -> bool:
	var key: String = "%s:%d" % [fill, depth]
	if not _pools.has(key):
		match fill:
			RoomKind.FILL_BOSS:
				_pools[key] = not content.boss_pool(rules.biome, depth).is_empty()
			RoomKind.FILL_MINI_BOSS:
				_pools[key] = not content.mini_boss_pool(rules.biome, depth).is_empty()
			_:
				_pools[key] = not content.enemy_pool(rules.biome, depth).is_empty()
	return _pools[key]
