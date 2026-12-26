class_name WorldRules
extends Resource
## The rules a run's world is made by (open-world OW11, docs/milestones/open-world.md, "C. The world":
## the owner's decision 14), on `RunDefinition.world` beside its `biomes`: the world is a biome's map
## one level up, its biomes the nodes and **joins** between them, each an ordinary bridge (a walkway of
## the biome, as between any two rooms) from a socket of a border room of one biome to a socket of a
## border room of the other. `WorldGenerator` (gameplay/run) makes it at the run's start.
##
## - **Its shape** (`style_weights`, by STYLES, as a biome's `MapStyle`s give a biome its shape):
##   `long`, each biome joined on from the last; `branching`, each from any biome before it; `hub`,
##   each from the start biome; `loop`, as long, and the last biome's way home to the start biome by
##   hidden joins too, where their edges allow. The main joins always make a tree from the start
##   biome, so each biome but the first is entered by one main join, at its rest room.
## - **The rest room** (`rest_kind`): the border room on the far side of each main join, the first
##   room a party walks into in a new biome. It is that biome's start room: every biome past the
##   first starts with a room of this kind (`MapRules.start_kind`), one of its sockets kept free for
##   the join (`world_problems` asks for a template of it with two sockets).
## - **Hidden joins** (`hidden_least` to `hidden_most` a pair of neighbours, as their facing edges
##   allow): more bridges between border rooms of two neighbouring biomes, hidden until both of their
##   bosses are down (OW11b shows them). They never shorten the way forward, only the way back.
## - **The joins' bridges** (`longest_join`): the biome's walkways, as between any two of its rooms,
##   up to a walk of their own.
## - **How many biomes** (`biomes_held`): the world holds the first this many of the definition's
##   biomes (0: all, as the crypt's since docs/milestones/third-place.md, BJ4). A rule change may raise
##   it (OW12: `RunRuleChange.Target.BIOMES_HELD`).
## - **A biome's scaling** (OW12, decision 16): a base from its depth in the world (main joins from the
##   start biome: `depth_step` a join) plus `boss_step` for each biome's boss already down when a
##   wizard first enters it, fixed then (Flow's `WorldScaling`, state), so it never shifts under the
##   party (`biome_scale`). It multiplies the scale of each of the biome's fights (its foes' health
##   and aim, `run_room_scaled`, `run_room_leveled`) over the scaling within the biome
##   (`RunScaling`, as before). The start biome, entered with no boss down, is 1: a run of one biome
##   is unchanged.
## - **Its last place** (`last_level`, the wizard's castle CS8b; empty: none, every place alike): the last
##   of the definition's levels, set beside the one listed before it in every style (the style shapes the
##   others alone), joined to it by its main join and no hidden one. Its door opens only once
##   every boss outside it is down (Flow's `WorldJoins`), and until then nothing behind it is laid: the door is
##   that join, or, where the place starts on a doorstep, that room's one way on (`RoomSocket.walkway`).
## - **How the run ends there** (`last_ending`, one of ENDINGS): by the last gate where the last boss fell,
##   as every world does, or by an ending of the place's own.
## - **Its unlock** (`bosses_unlock`, decision 18): the save flag a run earns once every biome's boss of
##   a world of more than one biome is down.

## The world styles (`style_weights`, by index).
const STYLE_LONG: StringName = &"long"
const STYLE_BRANCHING: StringName = &"branching"
const STYLE_LOOP: StringName = &"loop"
const STYLE_HUB: StringName = &"hub"
const STYLES: Array[StringName] = [STYLE_LONG, STYLE_BRANCHING, STYLE_LOOP, STYLE_HUB]
## How a run ends in its last place (`last_ending`): the last gate, or the place's own ending (Flow's
## `_own_ending`; the gate stands in while it has none).
const ENDING_GATE: StringName = &"gate"
const ENDING_OWN: StringName = &"own"
const ENDINGS: Array[StringName] = [ENDING_GATE, ENDING_OWN]
## The most biomes a world may hold, and hidden joins a pair may have.
const MOST_BIOMES: int = 8
const MOST_HIDDEN: int = 8

## Each world style's weight, by STYLES (long, branching, loop, hub); a style weighed 0 is never rolled.
@export var style_weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## How many hidden joins two neighbouring biomes have, at least and at most (as their edges allow).
@export_range(0, 8) var hidden_least: int = 1
@export_range(0, 8) var hidden_most: int = 2
## The kind of each main join's far border room, every later biome's start room (`RoomKind` id).
@export var rest_kind: StringName = &"rest"
## The longest walk a join between two biomes may make, doorway to doorway (`MapRules.walkways_up_to`;
## 0: any walkway of the biome, the corners too). Longer than a biome's own bridges, so two biomes'
## facing edges find more ways across.
@export_range(0, 2048, 32) var longest_join: float = 0.0
## How many of the definition's biomes the world holds, from the first (0, or more than it lists: all).
@export_range(0, 8) var biomes_held: int = 0
## A biome's scaling (decision 16, `biome_scale`): added for each main join between it and the start
## biome, and for each biome's boss down as it is first entered.
@export_range(0.0, 4.0, 0.025) var depth_step: float = 0.0
@export_range(0.0, 4.0, 0.025) var boss_step: float = 0.0
## The level (`MapRules.level_id`) that is the world's last place: the last the definition lists. Empty:
## none. A world that holds fewer biomes than are listed (`biomes_held`) has none either.
@export var last_level: StringName = &""
## How the run ends as the last place's last boss falls (one of ENDINGS). Read only with a last place.
@export var last_ending: StringName = ENDING_GATE
## The save flag a run earns once every biome's boss of its world is down, win or not, in a world of
## more than one biome (OW12). The Run area says it (`unlock_gained`) and the view writes it to the save
## (hud/panels/save_keeper.gd). Empty: none, as in every run since the first world holds every place
## (docs/milestones/third-place.md, BJ4; saves may still have the crypt's `world_lower_vaults`).
@export var bosses_unlock: StringName = &""


## How many biomes a world of `count` listed biomes holds.
func held(count: int) -> int:
	return count if biomes_held <= 0 else mini(biomes_held, count)


## The index of the last place among `biomes` (a run's), -1 for a world without one.
func last_place(biomes: Array[MapRules]) -> int:
	var at: int = held(biomes.size()) - 1
	return at if last_level != &"" and at > 0 and biomes[at] != null and biomes[at].level_id() == last_level else -1


## The scale a biome `depth` main joins from the start biome, first entered with `bosses` biomes'
## bosses down, multiplies its fights by (decision 16): 1, plus `depth_step` a join and `boss_step` a
## boss.
static func biome_scale(depth: int, bosses: int, of_depth_step: float, of_boss_step: float) -> float:
	return 1.0 + of_depth_step * float(maxi(depth, 0)) + of_boss_step * float(maxi(bosses, 0))


## The style rolled by index into STYLES (`style_weights`).
static func style_at(index: int) -> StringName:
	return STYLES[index] if index >= 0 and index < STYLES.size() else STYLE_LONG


## What keeps a world from being made of `biomes` (a run's, `RunDefinition.biomes`) by these rules,
## from `content` and `shapes`, one line each (`name`: the run's): its numbers out of range; no style
## with a weight; more biomes held than MOST_BIOMES (fewer listed than `biomes_held`: all of them); no room kind `rest_kind`; a biome past the first whose
## start room is not of it, or with no template of it with two sockets (one kept for the main join,
## one for the way on); a biome past the first that is the start room alone; a scaling step below 0; a
## `last_level` that is not the last biome listed (or the only one), a `last_ending` unknown.
func world_problems(biomes: Array[MapRules], content: RunContent, shapes: Dictionary, name: String) -> PackedStringArray:
	var found := PackedStringArray()
	if style_weights.size() != STYLES.size():
		found.append("%s: world style_weights has %d weights; %d (long, branching, loop, hub)." % [name, style_weights.size(), STYLES.size()])
	var total: float = 0.0
	for weight: float in style_weights:
		if not (weight >= 0.0):
			found.append("%s: a world style's weight %s; 0 or more." % [name, weight])
		total += maxf(weight, 0.0)
	if total <= 0.0:
		found.append("%s: no world style has a weight." % name)
	if hidden_least < 0 or hidden_least > hidden_most or hidden_most > MOST_HIDDEN:
		found.append("%s: hidden joins %d to %d; 0 or more, the least first, %d at most." % [name, hidden_least, hidden_most, MOST_HIDDEN])
	if not (longest_join >= 0.0):
		found.append("%s: world longest_join %s; 0 or more." % [name, longest_join])
	if not (depth_step >= 0.0) or not (boss_step >= 0.0) or not is_finite(depth_step) or not is_finite(boss_step):
		found.append("%s: world depth_step %s and boss_step %s; 0 or more." % [name, depth_step, boss_step])
	if bosses_unlock != &"" and not RunUnlocks.is_flag(bosses_unlock):
		found.append("%s: world bosses_unlock '%s' is not a save flag (letters, digits and _)." % [name, bosses_unlock])
	if biomes_held < 0 or held(biomes.size()) > MOST_BIOMES:
		found.append("%s: biomes_held %d; 0 (all) or more, %d at most held." % [name, biomes_held, MOST_BIOMES])
	if last_level != &"" and (biomes.size() < 2 or biomes[-1] == null or biomes[-1].level_id() != last_level):
		found.append("%s: the world's last place '%s' (last_level) is not the last of its biomes, with one before it." % [name, last_level])
	if not ENDINGS.has(last_ending):
		found.append("%s: last_ending '%s' is none of %s." % [name, last_ending, ENDINGS])
	if not found.is_empty() or biomes.size() < 2:
		return found
	if content.kind(rest_kind) == null:
		found.append("%s: the world's rest room kind '%s' is no room kind." % [name, rest_kind])
		return found
	for at in range(1, biomes.size()):
		var rules: MapRules = biomes[at]
		if rules == null:
			continue
		var what: String = "%s: biome %d (%s)" % [name, at, rules.level_id()]
		if rules.start_only():
			found.append("%s is the start room alone: a biome entered from another holds a way on." % what)
		elif rules.start_kind != rest_kind:
			found.append("%s starts with a '%s', not the world's rest room '%s': a later biome is entered at its rest room." % [what, rules.start_kind, rest_kind])
		elif rules.biome_templates(content, shapes, rest_kind, 2).is_empty():
			found.append("%s: no room of it (nor one it borrows, MapRules.borrows) with two sockets hosts the rest room '%s' (one kept for the main join, one for the way on)." % [what, rest_kind])
	return found
