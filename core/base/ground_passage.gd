class_name GroundPassage
extends Resource
## A boss's way through the ground, as data: up out of it into its fight (`BossEntrance`) or down into
## it for good (`BossBurial`), over `seconds`, a stage at a time (`EntranceStage`). The body's parts name
## the stages they come or go in (gameplay/actor/README.md) and Feel draws the ground round it
## (`gameplay/feel/entrance_look.gd`): how it breaks, the light in it and the light of the props round it.

## The least and most it lasts (s).
const MIN_SECONDS: float = 1.0
const MAX_SECONDS: float = 8.0

@export var seconds: float = 4.5
@export var stages: Array[EntranceStage] = []
## The palette ramp of the light in the ground, and of the wisps drawn out of it (`Palette`).
@export var accent: StringName = &"ice"
## How wide the ground breaks round it (px each way; 0: it does not, and nothing is drawn of it: a body that
## lies on the floor).
@export var ground: float = 30.0
## The ground is loose sand: it opens as a crater of wet, darker sand with a raised rim, with no cracks and no
## light in it.
@export var crater: bool = false
## The stage the wisps are drawn in over (empty: none), and from how far.
@export var wisps_in: StringName = &""
@export var wisps_from: float = 110.0
## The stage the ground breaks in (empty: over the entrance's first part).
@export var breaks_in: StringName = &""
## What lies heaped against the body while it is in the ground (null: nothing), its bottom at the floor's line:
## it sinks and thins away as the ground breaks.
@export var mound: Texture2D = null
## The stage light seeps in out of the props that lend it (`PropBase.lends_light`) and streams along
## the ground into it (empty: none), and from how far (px).
@export var lent_in: StringName = &""
@export var lent_from: float = 280.0
## The stage the room's own lights burn low and flicker in (empty: they burn on), how much of them is
## taken at most, and how far (px).
@export var dims_in: StringName = &""
@export_range(0.0, 1.0, 0.01) var dims: float = 0.6
@export var dims_from: float = 420.0


## The stage `id` (null: none).
func stage(id: StringName) -> EntranceStage:
	for one: EntranceStage in stages:
		if one != null and one.id == id:
			return one
	return null


## How far the stage `id` is, `into` seconds in (1 with no such stage).
func share(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return one.share(into) if one != null else 1.0


## How much of what a part names the stage `id` for is there, `into` seconds in.
func came(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return one.came(into) if one != null else 1.0


## How freely what is there by the stage `id` floats.
func loosened(_id: StringName, _into: float) -> float:
	return 1.0


## How far under where its parts lie buried they go (px).
func below() -> float:
	return 0.0


## Whether it goes down into the ground, not up out of it.
func goes_down() -> bool:
	return false


## What its problems call it.
func called() -> String:
	return "passage"


## What is wrong with it, a passage of `owner`, one line each (empty when it is fine); given `known_cue`
## (a cue id to whether the game has it), a cue it does not know too.
func problems(owner: String, known_cue: Callable = Callable()) -> PackedStringArray:
	var found := PackedStringArray()
	if not (seconds >= MIN_SECONDS and seconds <= MAX_SECONDS):
		found.append("%s: its %s lasts %s s; %s to %s" % [owner, called(), seconds, MIN_SECONDS, MAX_SECONDS])
	if not Palette.has(accent):
		found.append("%s: its %s's accent '%s' is no palette ramp" % [owner, called(), accent])
	if (lent_in != &"" and lent_from <= 0.0) or (dims_in != &"" and dims_from <= 0.0):
		found.append("%s: its %s's light is lent or dimmed from no distance" % [owner, called()])
	var seen: Array[StringName] = []
	for one: EntranceStage in stages:
		if one == null or one.id == &"":
			found.append("%s: its %s has a stage with no id" % [owner, called()])
			continue
		if seen.has(one.id):
			found.append("%s: its %s has the stage '%s' twice" % [owner, called(), one.id])
		seen.append(one.id)
		if not (one.from >= 0.0 and one.to > one.from and one.to <= seconds):
			found.append("%s: its %s's stage '%s' is from %s to %s s of %s" % [owner, called(), one.id, one.from, one.to, seconds])
		if known_cue.is_valid() and one.cue != &"" and not known_cue.call(one.cue):
			found.append("%s: its %s's cue '%s' is no cue (content/cues)" % [owner, called(), one.cue])
	for row: Array in [["wisps come", wisps_in], ["ground breaks", breaks_in], ["light is lent", lent_in], ["lights dim", dims_in]]:
		if row[1] != &"" and stage(row[1]) == null:
			found.append("%s: its %s's %s in the stage '%s', which it has not" % [owner, called(), row[0], row[1]])
	return found
