extends RefCounted
## What a cue is played with (`Feel.play_cue`), handed to each of its parts' players (the table
## of `Feel.add_cue_part`): who set it off and their ramp, where, which way, how big, in which
## colour and cards, on whom, the colours of what broke, and the spell it is of. Feel keeps one
## per depth of cues played inside a cue's part and fills it for every cue, so playing a cue
## allocates nothing (docs/milestones/spell-spectacle-2.md, S1).

const ActorsScript := preload("res://core/actors/actors.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const CueSizeScript := preload("res://gameplay/feel/cue_size.gd")

## The actor that set it off (`ActorsScript.NONE` for none), and its ramp (`Feel._ramp_of`).
var caster: int = ActorsScript.NONE
var ramp: int = 0
## Where it plays, and its way: the cue's direction made unit length (right when it has none).
var at: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.RIGHT
## How big: the pixels a part's `reach` is times (the seconds a `lasts_size` part lasts).
var size: float = 0.0
## The colour of its element (as `Feel.show_flash`'s `core`) and its cards (a packed look).
var tint: Color = Color.WHITE
var look: int = 0
## The actor it plays on (`hold_target`), and the shot it was sent by (-1 for none).
var target: int = ActorsScript.NONE
var shot: int = -1
## The ramp-table source of what broke, for the surface kinds and marks (a dying body's art;
## -1: the room's walls).
var surface: int = -1
## The own colour of the body the cue is of (a dying enemy's `EnemyBase.hit_color`), for its
## `body` flashes; alpha 0 for none.
var body: Color = Color(0.0, 0.0, 0.0, 0.0)
## How high over its ground point its motes show at birth (a cue at the top of a tall prop,
## `PropTops.height_on`; below 0: each kind's own).
var height: float = -1.0
## The tag of the spell it is of (its cards' motes and marks, `card_kinds.gd`; 0 for none).
var tag: int = 0
## The body it follows (`Feel.play_cue`'s `follow`; null: it stays where it played): its flashes
## move with it, `at` minus the body's position from it, while they last (S6, item 9).
var follow: Node2D = null
## Its caster's anchor as its event was sent (`Feel._moment_anchor`, a call kept until the tick's
## steps ended), where a `stream` part starts; INF for none. `sent`: the cue is of an event's
## moment for its caster, so what it reads of its caster was handed as the event was sent and it
## asks no view (a caster with no anchor then starts no stream); false for a cue the frame plays
## of itself, which reads the views as they are now.
var anchor: Vector2 = Vector2.INF
var sent: bool = false
## The cue's own colour (`CueBase.color`: what its parts with no colour of their own are in
## exactly; alpha 0 for none) and its `power` (what its sizes, counts, holds and shake are times).
var color: Color = Color(0.0, 0.0, 0.0, 0.0)
var power: float = 1.0
## How many times its reference size it plays at (`CueBase.size_ref`, `cue_size.gd`; 1 for a cue with
## none): its motes' counts are times its `counts`, besides its power.
var grow: float = 1.0


## Takes every field of `other` (a cue kept to play on after the one it was played with is
## refilled: a jet, `jets.gd`).
func copy_from(other: RefCounted) -> void:
	var from: CueContextScript = other as CueContextScript
	if from == null:
		push_error("CueContext.copy_from: %s is no cue context" % other)
		return
	caster = from.caster
	ramp = from.ramp
	at = from.at
	aim = from.aim
	size = from.size
	tint = from.tint
	look = from.look
	target = from.target
	shot = from.shot
	surface = from.surface
	body = from.body
	height = from.height
	tag = from.tag
	follow = from.follow
	anchor = from.anchor
	sent = from.sent
	color = from.color
	power = from.power
	grow = from.grow


## What its motes' counts are times: its power, and its growth by size (`cue_size.gd`).
func count_times() -> float:
	return power * CueSizeScript.counts(grow)


## Where a part not prepared into fields plays (a light; `CueBase`'s `along`): its fraction of the cue's line from its point (0, the
## default: the point itself; 1: the line's end), the line being the cue's way for its `size`
## pixels (a staff from its grip to its tip).
func point_of(part: Dictionary) -> Vector2:
	if not part.has("along"):
		return at
	return at + aim * size * clampf(float(part["along"]), 0.0, 1.0)


## The way a part (a Dictionary with an optional `way`, `CueBase.WAYS`) points: along the cue's
## way, against it, right or up.
func way_of(part: Dictionary) -> Vector2:
	match StringName(part.get("way", "aim")):
		&"back":
			return -aim
		&"right":
			return Vector2.RIGHT
		&"up":
			return Vector2.UP
	return aim
