class_name PhaseLook
extends Resource
## How a boss looks in one of its phases (docs/milestones/M2-enemy-ai.md, "The enemy's data"): the
## body's sprite, the face and the size change; the scene stays.

## The body sprite (null: keep).
@export var texture: Texture2D = null
## The face style (`Face.Style` as a number; -1: keep).
@export var face_style: int = -1
## The row of the face's own art it shows from this phase on (`Face.art_row`, a face with a
## `FaceArt`: boss plan OB9, an angrier face for a later phase; -1: keep).
@export var face_row: int = -1
## The eyes' glow (alpha 0: keep).
@export var glow: Color = Color(0.0, 0.0, 0.0, 0.0)
## The body's scale (0: keep).
@export var size: float = 0.0
## A layered body's parts' art from this phase on (boss plan OB8): a texture by the part's node
## name (a `BodyPart` under the body's `Sprite`); a part not named keeps its art.
@export var parts: Dictionary[StringName, Texture2D] = {}
## The part (by its node name, one `parts` gives art) that is brought to the body as this phase starts:
## it lies where the body's partner fell, then turns through the air to its place, there as the phase's
## `transition` ends (`BodyPart.bring`; empty: none).
@export var brought: StringName = &""
## The share of the phase's transition it is brought in: the rest is for what is made of it there (it is tied on).
@export_range(0.1, 1.0, 0.01) var brought_by: float = 1.0
## Its strands catch fire as this phase starts (a body with a `BrushBody` part; false: out again).
@export var sets_alight: bool = false
## How its canopy is from this phase on (a body with a `CanopyBody` part; null: keep).
@export var canopy: CanopyLook = null
## The parts that come undone for good as this phase starts, by node name: a curl that springs open (`CoilPart`), cloth
## that tears off (`ShedPart`).
@export var undoes: Array[StringName] = []
## What a layered body does through the change into this phase: the cue of one of its look's gestures
## (`CreatureLook.gestures`; empty: it only shudders, as every body does).
@export var change: StringName = &""
## Where it looks meanwhile, one after another by their `at`.
@export var glances: Array[LookGlance] = []
## Motes the body gives off from this phase on, following it (boss plan OB8: the burning head's
## sparks), from the part named `motes_on` (empty: the body's `Sprite`); null keeps the last.
@export var motes: MoteSource = null
@export var motes_on: StringName = &""
## A sound held while this phase lasts (boss plan OB15: the burning bristles' loop), looping from
## the body as it goes, until the next phase or the body is gone (Feel; empty: none, and the last
## phase's ends).
@export var sound: StringName = &""
## The cue played from the body as this phase starts (boss plan OB15: the broom's ignition; Feel,
## drawn only; empty: none).
@export var cue: StringName = &""
## How its shots are seen to break as this phase clears the air (`EnemyPhase.clears_air`; null: they only end).
@export var shatter: ShotShatter = null
## How far the storm over its room has torn open from this phase on (0: whole, 1: wide open; below 0: as it was).
## Only in a room that has one (`RoomBase.weather`; gameplay/feel, `SkyStrikes.torn`).
@export_range(-1.0, 1.0, 0.05) var storm_torn: float = -1.0
## How dark its room gets from this phase on, its lamps going out one by one (0: as it is, 1: night; below 0: as it was).
@export_range(-1.0, 1.0, 0.05) var night: float = -1.0
