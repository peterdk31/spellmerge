class_name StaffStance
extends Resource
## How a living staff's whole body stands in one of its moments (docs/milestones/enemy-looks.md, "Stances"): as it
## winds up, as a move of its spells carries it, or while it is open after an attack (`AttackOpening`). A row of
## `CreatureLook.stances`, laid over what its `StaffManner` does all the time: it leans, sinks or rises, goes along
## its aim and shakes, easing in and out, so one staff's blow falls and its weak moment is seen.
##
## Turns are degrees, moves world pixels, along its aim (a lean goes by how far that points to a side). Drawn only.

enum When {
	## While it winds up a cast (of the staff whose wind-up cue is `cue`): as far as the wind-up has come.
	WINDS,
	## While a move of its spells carries it.
	RUNS,
	## While it is open after an attack (whose `AttackOpening.cue` is `cue`).
	OPEN,
	## For `lasts` seconds after a cast.
	AFTER,
	## While it holds its fire, for it turned somebody just now (`PolymorphKind.turner_rests`).
	RESTS,
}

@export var when: When = When.WINDS
## The cue its moment is known by (empty: any).
@export var cue: StringName = &""
@export_range(0.0, 10.0, 0.05) var lasts: float = 1.0
## Seconds it takes to come and to go. Above any wind-up's own pace WINDS follows that.
@export_range(0.01, 2.0, 0.01) var comes: float = 0.15
@export_range(0.01, 2.0, 0.01) var goes: float = 0.2

@export_group("How it stands")
## It leans over so far into its aim (below 0: back from it).
@export var lean: float = 0.0
## It leans so far whichever way its aim points, to the side it faced as the moment began.
@export var topples: bool = false
## How much lower it stands (a share of its height; below 0: taller), and how far off the floor.
@export_range(-0.4, 0.6, 0.01) var sinks: float = 0.0
@export var rises: float = 0.0
## How far along its aim.
@export var shift: float = 0.0
## How often a second it turns round its own shaft, faster and faster to the moment's end: it narrows and widens by it,
## as a thing as round as a staff does.
@export var whirls: float = 0.0
## What its brows show (`Face.Mood`; -1: what they would).
@export_range(-1, 4) var mood: int = -1
## The cue as it begins (content/cues; empty: none), so far along its aim and up from its feet as its shakes' (`cue_ahead`,
## `cue_up`): a weak moment that is heard as it comes. Once a moment: a body that is in the middle of one as it is first
## drawn, or after a snapshot's restore, asks for none.
@export var start_cue: StringName = &""

@export_group("Shaking")
## It turns to and fro and goes back from its aim and in again so far, `rate` times a second, from the share `shakes_from`
## of the moment on, harder and harder to its end (`grows`) or evenly.
@export var shakes: float = 0.0
@export var tugs: float = 0.0
@export var rate: float = 3.0
@export_range(0.0, 1.0, 0.01) var shakes_from: float = 0.0
@export var grows: bool = false
## The cue at each shake (content/cues; empty: none), so far along its aim and up from its feet.
@export var shake_cue: StringName = &""
@export var cue_ahead: float = 0.0
@export var cue_up: float = 0.0

## (Of a wind-up only if its cast left: one broken off strikes nothing.)
@export_group("As it ends")
## How hard it is squashed (above 0) or springs up (below 0) then: its height's share a second.
@export var squash: float = 0.0
@export var end_cue: StringName = &""


## How far through its moment the body `seen` is (0 to 1), below 0 while it is in none; `since_cast` its look's.
func progress(seen: BodyView, telegraphing: bool, wound: float, since_cast: float) -> float:
	match when:
		When.WINDS:
			return wound if telegraphing and (cue == &"" or cue == seen.winds_by()) else -1.0
		When.RUNS:
			return 0.0 if seen.is_dashing() else -1.0
		When.OPEN:
			var opens: StringName = seen.opens_by()
			return seen.open_progress() if opens != &"" and (cue == &"" or cue == opens) else -1.0
		When.AFTER:
			return since_cast / lasts if since_cast < lasts else -1.0
		When.RESTS:
			return 0.0 if seen.rests() else -1.0
	return -1.0


## How hard it shakes at the share `into` of its moment (0 to 1).
func shaking(into: float) -> float:
	if into < shakes_from:
		return 0.0
	return clampf((into - shakes_from) / maxf(1.0 - shakes_from, 0.01), 0.0, 1.0) if grows else 1.0
