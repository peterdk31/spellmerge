class_name RunScaling
extends Resource
## How a run grows harder (run generation RG5, docs/milestones/run-generation.md, "Scaling"): one
## scale for each room, from its depth and the number of players in the run, the product of two
## curves (`ScaleCurve`: a start, an end and an ease, as the cards' speed curves are): `per_depth`
## from a biome's start room (its start) to its rules' `MapRules.scale_depth` (its end), and
## `per_player` from one player (its start) to four (its end), each extra player a third of the way.
## `RunDefinition.scaling`; the owner tunes it in data. The scale multiplies the room's enemy budget
## (`scaled_budget`, by the generator) and every enemy's and boss's health (gameplay/difficulty);
## power, spell size and a boss's adds join it as the boss plan's OB7 and OB13 land, and a
## difficulty setting later is one more factor here.
##
## Pure functions of numbers through `DMath`: the same scale on every machine and in every replay.

## The most players a run has (the seats).
const MOST_PLAYERS: int = InputFrame.SEATS

## The factor per depth: its start at the start room, its end at the rules' `scale_depth` (null: 1
## at every depth).
@export var per_depth: ScaleCurve = null
## The factor per extra player: its start with one player, its end with four (null: 1 for any number).
@export var per_player: ScaleCurve = null
## How much harder the foes hit in each place of the run, by how many places the party entered before it
## (a chamber run's level, a world's biome; the last entry holds for every place past it; empty: as
## their data says everywhere).
@export var per_place: Array[PlaceHarm] = []


## A copy of its own, its curves too (run generation RG6, `RunDefinition.copied`).
func copied() -> RunScaling:
	var made: RunScaling = duplicate(false)
	made.per_depth = per_depth.duplicate(false) if per_depth != null else null
	made.per_player = per_player.duplicate(false) if per_player != null else null
	made.per_place = per_place.duplicate()
	return made


## The scale of a room `depth` bridges from the start room (0) of a map whose curve ends at
## `deepest` (`RunDefinition.biome_room_scale`: the rules' `scale_depth`), in a run of `players`
## players (1 to `MOST_PLAYERS`, clamped).
func room_scale(depth: int, deepest: int, players: int) -> float:
	var scale: float = 1.0
	if per_depth != null:
		scale *= per_depth.at(float(depth) / float(deepest) if deepest > 0 else 0.0)
	return scale * for_players(per_player, players)


## The factor `curve` (one player its start, four its end) gives `players` players; 1 with no curve.
static func for_players(curve: ScaleCurve, players: int) -> float:
	if curve == null:
		return 1.0
	return curve.at(float(clampi(players, 1, MOST_PLAYERS) - 1) / float(MOST_PLAYERS - 1))


## `per_place` as plain numbers, for the map (`BiomeMap.place_harm`): by place its bosses', its elites' and
## the others' factor.
func harm_table() -> PackedFloat32Array:
	var made := PackedFloat32Array()
	for place: PlaceHarm in per_place:
		made.append_array([place.bosses, place.elites, place.others])
	return made


## A room's enemy budget `budget` (`MapRules.room_budget`) at the scale `scale`: rounded, 1 at least.
static func scaled_budget(budget: int, scale: float) -> int:
	return maxi(1, roundi(float(budget) * scale))


## What is wrong with the scaling, one line each, named by `what` (the run): each curve's problems.
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	if per_depth != null:
		found.append_array(per_depth.problems("%s: scaling per depth" % what))
	if per_player != null:
		found.append_array(per_player.problems("%s: scaling per player" % what))
	for at in per_place.size():
		var named: String = "%s: harm of place %d" % [what, at]
		if per_place[at] == null:
			found.append("%s is empty." % named)
		else:
			found.append_array(per_place[at].problems(named))
	return found
