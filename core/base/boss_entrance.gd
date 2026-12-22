class_name BossEntrance
extends Resource
## How a boss comes into its fight, as data (`EnemyBase.entrance`; null: it stands as the fight
## starts): it lies asleep where it will stand until a player comes `near`, then it comes for
## `seconds`, a stage at a time, and only then the fight starts: its intro, its bar and its music.
## Whoever wakes it, it comes to the end.
##
## The simulation knows only `near` and `seconds`: it is a spawn that waits
## (`Actor.wait_to_enter`, so until it stands nothing hurts, targets or touches it and it does
## nothing), woken by Flow (`BossEntrances`). What comes in which stage is the look's: the body's parts
## name a stage (gameplay/actor/README.md) and Feel draws the ground it comes out of
## (`gameplay/feel/entrance_look.gd`).

## The spawn style's id of a body that comes so (`Actor.spawn_style`): no style of the registry's.
const STYLE: StringName = &"entrance"
## The least and most an entrance lasts (s), and the least `near` is (px).
const MIN_SECONDS: float = 1.0
const MAX_SECONDS: float = 8.0
const MIN_NEAR: float = 32.0

## How near a player's body comes for it to wake (px, from feet to feet).
@export var near: float = 120.0
## How long it takes from then until the fight starts.
@export var seconds: float = 4.5
@export var stages: Array[EntranceStage] = []
## The palette ramp of the light in the ground, and of the wisps drawn out of it (`Palette`).
@export var accent: StringName = &"ice"
## How wide the ground breaks round it (px each way).
@export var ground: float = 30.0
## The stage the wisps are drawn in over (empty: none), and from how far.
@export var wisps_in: StringName = &""
@export var wisps_from: float = 110.0
## The stage the ground breaks in (empty: over the entrance's first part).
@export var breaks_in: StringName = &""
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


## How far the stage `id` is, `into` seconds in (1 with no such stage: what names none is there).
func came(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return one.share(into) if one != null else 1.0


## How loose what came in the stage `id` is by now: 0 until it came, 1 as the entrance ends.
func loosened(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return clampf((into - one.to) / maxf(seconds - one.to, 0.001), 0.0, 1.0) if one != null else 1.0


## What is wrong with the entrance of `owner`, one line each (empty when it is fine); given `known_cue`
## (a cue id to whether the game has it), a cue it does not know too.
func problems(owner: String, known_cue: Callable = Callable()) -> PackedStringArray:
	var found := PackedStringArray()
	if not (near >= MIN_NEAR and is_finite(near)):
		found.append("%s: its entrance wakes at %s px; at least %s" % [owner, near, MIN_NEAR])
	if not (seconds >= MIN_SECONDS and seconds <= MAX_SECONDS):
		found.append("%s: its entrance lasts %s s; %s to %s" % [owner, seconds, MIN_SECONDS, MAX_SECONDS])
	if not Palette.has(accent):
		found.append("%s: its entrance's accent '%s' is no palette ramp" % [owner, accent])
	if (lent_in != &"" and lent_from <= 0.0) or (dims_in != &"" and dims_from <= 0.0):
		found.append("%s: its entrance's light is lent or dimmed from no distance" % owner)
	var seen: Array[StringName] = []
	for one: EntranceStage in stages:
		if one == null or one.id == &"":
			found.append("%s: its entrance has a stage with no id" % owner)
			continue
		if seen.has(one.id):
			found.append("%s: its entrance has the stage '%s' twice" % [owner, one.id])
		seen.append(one.id)
		if not (one.from >= 0.0 and one.to > one.from and one.to <= seconds):
			found.append("%s: its entrance's stage '%s' is from %s to %s s of %s" % [owner, one.id, one.from, one.to, seconds])
		if known_cue.is_valid() and one.cue != &"" and not known_cue.call(one.cue):
			found.append("%s: its entrance's cue '%s' is no cue (content/cues)" % [owner, one.cue])
	for row: Array in [["wisps come", wisps_in], ["ground breaks", breaks_in], ["light is lent", lent_in], ["lights dim", dims_in]]:
		if row[1] != &"" and stage(row[1]) == null:
			found.append("%s: its entrance's %s in the stage '%s', which it has not" % [owner, row[0], row[1]])
	return found
