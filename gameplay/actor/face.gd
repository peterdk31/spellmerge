class_name Face
extends ActorLook
## The face every living staff wears (living staffs H2, docs/milestones/M2-living-staffs.md, "The
## face layers"): two floating eyes and two floating brows, drawn over the body on two sprite
## layers it makes itself. Players and strays wear the same face; only the style differs.
##
## Inputs: a `style` (the eye shapes: a personality's, or a stray's), a mood (the brow shapes), a
## look direction (one of nine, from the actor's aim) and the body's motion (the actor's position
## plus `body_offset`, which the body's look sets before the face steps: the hover's bob, a
## stray's hop). The brows carry the mood and the eyes carry the style and the look.
##
## Mood, first that holds: down (eyes shut, worried), the controller winding up a cast
## (`ActorController.is_telegraphing`: furious, a telegraph on the face), a mood shown for a while
## (`show_mood`; a hit shows worried for HURT_TIME), an idle raised brow, then `resting_mood`.
##
## A glance on purpose (`glance`; the enemy AI's call to a teammate, docs/milestones/M2-enemy-ai.md
## L4): the pupils look that way and the brows are raised for its seconds, over the look from the
## aim and the idle habits.
##
## Follow-through: the eyes trail the body by LAG seconds and the brows trail the eyes the same
## way, at most MAX_LAG pixels each, so a hop or a stop shows in the layers for free; a jump of
## more than SNAP pixels (a teleport) is not trailed. A cast pops the eyes up POP_EYES pixels and
## the brows POP_BROWS more for POP_TIME seconds.
##
## Idle habits, from a generator seeded per actor (by its key, so a run's faces blink the same every
## time it is played) so no two faces fidget together: blinks
## always; glances and raised brows only while the actor stands and has not cast for IDLE_AFTER
## seconds. How often each comes is the style's (BLINK_EVERY and the rest): the Dozer blinks slowly and never
## raises a brow, the Show-off fidgets, a stray only blinks.
##
## The sheets are art/faces/eyes@2x.svg (one row per style; nine looks, then the blink) and
## art/faces/brows@2x.svg (one column per mood; rows two brows and one). A stray's eyes are drawn
## white and tinted with `glow`. A face of its own (boss plan OB9) draws its `art`'s sheets instead
## (`FaceArt`: the same layout at any frame size, in its body's folder; a player's staff may have
## one too, `StaffBase.face`, worn as it is shown, `wear_art`), its row `art_row` (a phase may show
## another, `restyle`); its `style` still sets its habits. Sheets drawn at 2x detail (`@2x` in their
## names) are drawn at half their size (`ArtDetail`): their frames and origins are in their own
## pixels, the anchor and the lags in world units. Nothing here allocates per step, and the layers are only set when
## their frame or place changed (every actor wears a face; performance pass, 2026-10-28).

## Not state, as every look: the shared sheets on one page (`shared_sheets`), made once.
static var _shared: Array[Texture2D] = []
static var _shared_page: Image = null

enum Style { CHEER, EAGER, SLEEPY, STERN, STRAY, STRAY_ONE }
enum Mood { NEUTRAL, RAISED, ANGRY, FURIOUS, WORRIED }

const EYES_SHEET: Texture2D = preload("res://art/faces/eyes@2x.svg")
const BROWS_SHEET: Texture2D = preload("res://art/faces/brows@2x.svg")
## The eyes are drawn tinted by `glow`: the shared texture pages hold a copy of the eye sheet tinted by
## each scene's glow (core/base/texture_page.gd, `PAGE_TINT`), drawn with a white modulate so the body,
## its eyes and its brows batch into one draw call (a change of modulate is a new call).
const PAGE_TINTED: Array[StringName] = [&"EYES_SHEET"]
const PAGE_TINT: StringName = &"glow"
## No spell's light changes the eyes' and brows' colours (`TexturePage.Lit`).
const PAGE_OWN_COLOURS: Array[StringName] = [&"EYES_SHEET", &"BROWS_SHEET"]
## Every frame of both sheets, in their own art pixels (drawn at 2x detail since ART1: 16x8 world
## units; tools/face_art.py).
const FRAME: Vector2i = Vector2i(32, 16)
## The eye sheet's columns: nine looks ((y + 1) × 3 + x + 1), then the blink.
const BLINK_COLUMN: int = 9
## The seconds an eased blink takes to close and to open, the least open eyes are drawn (a slit), and the
## middle of the eyes under the face's anchor (px), which they close about.
const LID_TIME: float = 0.05
const LID_LEAST: float = 0.25
const LID_MIDDLE: float = 2.5
## Where, in a frame, the left eye's top-left pixel (the face's `anchor`) is: eyes and brows.
const EYES_ORIGIN: Vector2 = Vector2(2.0, 2.0)
const BROWS_ORIGIN: Vector2 = Vector2(2.0, 10.0)
## How far the aim must lean (per axis, of unit length) to move the pupils that way.
const LOOK_LEAN: float = 0.38

## Seconds the eyes trail the body, and the brows the eyes.
const LAG: float = 0.1
## The most each layer trails, in pixels, and a jump that is not trailed at all.
const MAX_LAG: float = 2.0
const SNAP: float = 16.0
## A cast: the eyes pop up this many pixels and the brows this many more, for POP_TIME seconds.
const POP_EYES: float = 2.0
const POP_BROWS: float = 1.0
const POP_TIME: float = 0.12
## Seconds a hit shows the worried brows.
const HURT_TIME: float = 0.25
## Standing still this long without a cast makes the actor idle (glances, raised brows).
const IDLE_AFTER: float = 1.0
const GLANCE_TIME: float = 0.6
const RAISE_TIME: float = 0.5

## The idle habits, one value per style (in Style's order): seconds between blinks, a blink's
## length, seconds between glances and between raised brows (0: never). Each wait is drawn from
## 0.7 to 1.3 times its value.
const BLINK_EVERY: PackedFloat32Array = [3.4, 2.8, 2.4, 4.0, 3.0, 3.0]
const BLINK_TIME: PackedFloat32Array = [0.12, 0.12, 0.4, 0.1, 0.1, 0.1]
const GLANCE_EVERY: PackedFloat32Array = [3.0, 1.8, 5.0, 4.0, 0.0, 0.0]
const RAISE_EVERY: PackedFloat32Array = [7.0, 4.0, 0.0, 0.0, 0.0, 0.0]

## The shared face's middle from its anchor (px).
const SHARED_MIDDLE: Vector2 = Vector2(4.0, 2.0)

@export var style: Style = Style.CHEER
## The brows when nothing else holds: a personality's (the Show-off's raised, the Sergeant's
## angry) or a stray's (angry).
@export var resting_mood: Mood = Mood.NEUTRAL
## Where the left eye's top-left pixel sits on the body at rest, in the actor's space.
@export var anchor: Vector2 = Vector2(11.0, -5.0)
## The face's middle from its anchor (world px): what rides the part that carries it (`BodyPart.carries_face`),
## so a face on a body that is laid flat stays where it sits. Zero: the anchor itself, or, for the shared
## face on a body with a manner, its own middle (`middle_drawn`).
@export var middle: Vector2 = Vector2.ZERO
## The eyes' tint: white for a player, the element colour for a stray.
@export var glow: Color = Color.WHITE
## A face of its own (a boss's): its sheets in place of the shared ones (null: the shared sheets,
## their row the `style`'s), and the row of them it shows.
@export var art: FaceArt = null
@export var art_row: int = 0

## It does not blink while its body winds up a cast (a boss whose eyes are part of the warning).
@export var stares: bool = false

## Whether the part it rides sleeps (`BodyPart.face_sleeps`), told by its body's look.
var asleep: bool = false
## How far along the staff its own head sits that this face rides (`StaffBase.face_at`, px; `StaffLook.carry_face`): it
## goes exactly where that head goes, with no lag and no pop. 0: it floats beside its body.
var rides_at: float = 0.0
## The way its look has its eyes held (`BodyGesture.looks`, `PhaseLook.glances`; zero: they are not).
var held_look: Vector2 = Vector2.ZERO
## Where the body is drawn this step relative to rest (the bob, the hop), set by the body's look.
var body_offset: Vector2 = Vector2.ZERO
## Told by its body's look before it steps: the body waits a step (`StaffMotion.slow`), so the face does
## too and takes both at once next time. It moves with the body meanwhile; only its lag waits.
var waits: bool = false
## Whether the controller winds up a cast (`ActorController.is_telegraphing`), told by the body's
## look that asked it this frame, just before this face steps (`CreatureLook`: an AI's); the step
## uses it once and forgets it. -1: not told, the step asks (performance, 2026-11-28).
var winding_told: int = -1
## How wide its body's look has its eyes open (0 nearly shut, 1 as drawn, a little more for a start) and
## whether its blinks close and open over a few frames (`StaffLook`; a face whose look sets neither is
## drawn as its sheets are).
var lids: float = 1.0
var eased_blinks: bool = false
## Whether its body stands dazed, told by the body's look as it changes (`CreatureLook`): a face whose art
## has a row for that (`FaceArt.dazed_row`) shows it, its brows worried.
var dazed_told: bool = false
## Whether it is a body that puts lights out and none shines round it, told the same way (`FaceArt.dark_row`), and what
## its eyes show.
var dark_told: bool = false
var _dark: bool = false

## How far a blink has the eyes open, eased (`eased_blinks`), and how open they were last drawn.
var _blink_open: float = 1.0
var _opened: float = 1.0
## The eyes' boxes in their frames (`eyes_box`), by row, by sheet: each is measured from the art once in
## a game, for every face, since reading a sheet back is slow (on the web most of all).
static var _eyes_measured: Dictionary[Texture2D, Dictionary] = {}
## Its eyes' own, and the sheet and row that is of.
var _eyes_seen: Rect2 = Rect2()
var _eyes_seen_in: Texture2D = null
var _eyes_seen_row: int = -1
var _eyes: Sprite2D = null
## The eyes once more, over the dark, where a dark hall meets a lit room (`lay_eyes_over`; null: never was one).
var _eyes_over: Sprite2D = null
var _brows: Sprite2D = null
var _rng: RandomNumberGenerator = null
## True once the generator is seeded from its body's key (`_seed`, at its first step).
var _seeded: bool = false
## True when the layers draw its own `art` (set up once, with the layers).
var _own_art: bool = false
## The shared sheets' copies on another page it wears (`wear_sheets`; empty: the shared page's).
var _worn: Array[Texture2D] = []
## Its style, glow and row as its scene made them (taken at its first setup), for `unstyle`.
var _scene_style: Style = Style.CHEER
var _scene_glow: Color = Color.WHITE
var _scene_row: int = 0
## Where the eyes and the brows have got to, trailing the body (global).
var _eye_point: Vector2 = Vector2.ZERO
var _brow_point: Vector2 = Vector2.ZERO
var _placed: bool = false
var _owed: float = 0.0
## Under the ground with the part it rides (`go_under`).
var _under: bool = false
var _pop_left: float = 0.0
var _shown_mood: Mood = Mood.NEUTRAL
var _shown_left: float = 0.0
var _still_for: float = 0.0
var _blink_in: float = 0.0
var _blink_left: float = 0.0
var _glance_in: float = 0.0
var _glance_left: float = 0.0
var _glance: Vector2i = Vector2i.ZERO
## A glance on purpose (`glance`): seconds left and the way.
var _call_left: float = 0.0
var _call_look: Vector2i = Vector2i.ZERO
var _raise_in: float = 0.0
var _raise_left: float = 0.0
## What the layers were last set to (frames and places), so a step sets only what changed.
var _eyes_frame: Vector2i = Vector2i(-1, -1)
var _brows_frame: Vector2i = Vector2i(-1, -1)
var _eyes_at: Vector2 = Vector2.INF
var _brows_at: Vector2 = Vector2.INF
## The eye sheet the eyes are drawn from untinted (its own, or its copy on a page); `_tint_eyes` draws
## its tinted copy in its place when the shared pages hold one.
var _eyes_sheet: Texture2D = null
## How far the layers close on the body in one step of `_k_delta` seconds.
var _k_delta: float = -1.0
var _k: float = 0.0


## The point of the face, from its anchor, that goes with a body with a manner, or with its part.
func middle_drawn() -> Vector2:
	return SHARED_MIDDLE if middle == Vector2.ZERO and art == null else middle


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if _eyes == null:
		var own: bool = art != null and art.problems().is_empty()
		if art != null and not own:
			push_warning("Face: its own art cannot be drawn (%s); it wears the shared sheets." % "; ".join(art.problems()))
		var shared: Array[Texture2D] = _worn if _worn.size() == 2 else shared_sheets()
		_eyes = _layer(art.eyes if own else shared[0], art.eyes_origin if own else EYES_ORIGIN, art.frame if own else FRAME)
		_eyes_sheet = _eyes.texture
		_brows = _layer(art.brows if own else shared[1], art.brows_origin if own else BROWS_ORIGIN, art.frame if own else FRAME)
		_own_art = own
		_rng = RandomNumberGenerator.new()
		_scene_style = style
		_scene_glow = glow
		_scene_row = art_row
	_tint_eyes(glow)
	# Seeded at its first step, once its body has an id (`_seed`).
	_seeded = false
	if actor.caster != null and not ViewLater.hears(actor.caster.cast_done, _on_cast_done):
		ViewLater.hear(actor.caster.cast_done, _on_cast_done)
	# Connected once, on its own actor (not the bus, where a listener per actor was called for every
	# hit on anyone).
	if not ViewLater.hears(actor.damaged, _on_damaged):
		ViewLater.hear(actor.damaged, _on_damaged)
	# A boss's phase restyles it: heard as a view (after the tick's steps), never set by the step
	# that starts the phase (perf plan T4-11e).
	if seen.has_phases:
		var phase_started: Signal = actor.phases.started
		if not ViewLater.hears(phase_started, _on_phase_started):
			ViewLater.hear(phase_started, _on_phase_started)


## A boss's phase began (`Phases.started`): the face takes its look's style, glow and row.
func _on_phase_started(_index: int, phase: EnemyPhase) -> void:
	if phase != null and phase.look != null:
		restyle(phase.look.face_style, phase.look.glow, phase.look.face_row)


## A boss's phase changes the face (`_on_phase_started`): `new_style` (a `Style` as a number; -1 keeps it),
## `new_glow` (alpha 0 keeps it) and `new_row` (the row of its own art, `art_row`; -1 keeps it).
func restyle(new_style: int, new_glow: Color, new_row: int = -1) -> void:
	if new_style >= 0 and new_style < Style.size():
		style = new_style as Style
		_eyes_frame = Vector2i(-1, -1)
		_brows_frame = Vector2i(-1, -1)
	if new_row >= 0:
		art_row = new_row
		_eyes_frame = Vector2i(-1, -1)
		_brows_frame = Vector2i(-1, -1)
	if new_glow.a > 0.0:
		glow = new_glow
		if _eyes != null and not eyes_lifted():
			_tint_eyes(glow)


## Draw the shared sheets from `eyes` and `brows`, their copies on another page (its body's: an
## enemy kind's, `CreatureLook`), so the body and its face, drawn one after the other, are one draw
## call. A face of its own keeps its art. Before or after `setup`.
func wear_sheets(eyes: Texture2D, brows: Texture2D) -> void:
	if eyes == null or brows == null or eyes.get_size() != EYES_SHEET.get_size() or brows.get_size() != BROWS_SHEET.get_size():
		return
	_worn = [eyes, brows]
	if _eyes != null and not _own_art:
		_eyes_sheet = eyes
		_eyes.texture = eyes
		_brows.texture = brows
		ArtDetail.fit(_eyes)
		ArtDetail.fit(_brows)
		if not eyes_lifted():
			_tint_eyes(glow)


## The eyes in `tint`: drawn from the copy of their sheet tinted so on the shared pages, white-modulated,
## when there is one (the same pixels, and it batches with the body), else from the sheet, modulated.
func _tint_eyes(tint: Color) -> void:
	var tinted: Texture2D = null if _own_art else TexturePage.tinted_of(_eyes_sheet, tint)
	_eyes.texture = tinted if tinted != null else _eyes_sheet
	_eyes.modulate = Color.WHITE if tinted != null else tint


## The textures its eyes and brows are drawn from (for tests; empty before `setup`).
func layer_textures() -> Array[Texture2D]:
	if _eyes == null:
		return []
	return [_eyes.texture, _brows.texture]


## Back to its style, glow and row as its scene made them (a snapshot's phase is shown again from
## them: `CreatureLook.sync`).
func unstyle() -> void:
	restyle(_scene_style, _scene_glow, _scene_row)


## Show `mood` for `seconds` (over the resting mood and the idle habits; down and a windup still
## win). A newer call replaces an older one.
func show_mood(mood: Mood, seconds: float) -> void:
	_shown_mood = mood
	_shown_left = seconds


## Look toward `direction` with the brows raised for `seconds` (a call to a teammate): over the
## aim's look and the idle habits; down and a windup still win the brows. A newer one replaces it.
## Asked by a brain in the tick's steps, it is made after them, at the tick's close, with the views'
## kept calls (`ViewLater.call_later`), on one thread too: the look's members are the frame's, which
## may run beside the steps on the tick's own thread (perf plan T4-11j). So a look stepped in the
## steps (`Tick.looks_per_frame` off, a test's) shows it a tick later than before. At once outside
## the steps.
func glance(direction: Vector2, seconds: float) -> void:
	if ViewLater.held():
		ViewLater.call_later(_glance_now, [direction, seconds])
		return
	_glance_now(direction, seconds)


func _glance_now(direction: Vector2, seconds: float) -> void:
	var way: Vector2 = direction.normalized()
	_call_look = Vector2i(_lean(way.x), _lean(way.y))
	_call_left = seconds
	show_mood(Mood.RAISED, seconds)


## True while a glance on purpose (`glance`) holds the pupils.
func is_calling() -> bool:
	return _call_left > 0.0


## The brows now.
func mood() -> Mood:
	if seen.is_downed():
		return Mood.WORRIED
	if seen.is_telegraphing():
		return Mood.FURIOUS
	if _shown_left > 0.0:
		return _shown_mood
	if _raise_left > 0.0:
		return Mood.RAISED
	return resting_mood


## Where the pupils look now: -1, 0 or 1 on each axis.
func look() -> Vector2i:
	if held_look != Vector2.ZERO:
		return Vector2i(_lean(held_look.x), _lean(held_look.y))
	if _call_left > 0.0:
		return _call_look
	if _glance_left > 0.0:
		return _glance
	return Vector2i(_lean(seen.aim.x), _lean(seen.aim.y))


## True while an idle glance holds the pupils.
func is_glancing() -> bool:
	return _glance_left > 0.0


## Its eyes drawn over the dark (Feel's `hub_dark.gd`, hub awakening HA5, and `dark_halls.gd`): the eye layer at
## the absolute `z` (over the light) in `tint`, until `lower_eyes`. Only drawn: nothing reads it.
func lift_eyes(z: int, tint: Color) -> void:
	if _eyes == null:
		return
	_lay_over_none()
	_eyes.z_as_relative = false
	_eyes.z_index = z
	_eyes.texture = _eyes_sheet
	_eyes.modulate = tint


## A copy of its eyes as they are drawn now (null: it has none), for what takes its body away: placed in the world, over
## the dark if they were. A new node, its caller's to add.
func last_eyes() -> Sprite2D:
	if _eyes == null or not is_visible_in_tree():
		return null
	var copy := Sprite2D.new()
	copy.texture = _eyes.texture
	copy.hframes = _eyes.hframes
	copy.vframes = _eyes.vframes
	copy.frame = _eyes.frame
	copy.centered = _eyes.centered
	copy.offset = _eyes.offset
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	copy.modulate = _eyes.modulate
	copy.z_as_relative = _eyes.z_as_relative
	copy.z_index = _eyes.z_index
	copy.top_level = true
	copy.transform = _eyes.global_transform
	return copy


## Its eyes back among its body's layers, in its own glow.
func lower_eyes() -> void:
	if _eyes == null:
		return
	_lay_over_none()
	_eyes.z_as_relative = true
	_eyes.z_index = 0
	_tint_eyes(glow)


## Its eyes on its body as ever, and once more at the absolute `z` (over the light), `share` strong: between eyes the light
## falls on and eyes over the dark, where the one goes over into the other. Till `lift_eyes` or `lower_eyes`.
func lay_eyes_over(z: int, share: float) -> void:
	if _eyes == null:
		return
	if eyes_lifted():
		lower_eyes()
	if _eyes_over == null:
		_eyes_over = Sprite2D.new()
		_eyes_over.centered = false
		_eyes_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_eyes_over.z_as_relative = false
		_eyes_over.use_parent_material = true
		_eyes.add_child(_eyes_over)
	# A child of the eyes: their place, size and colour are its own.
	_eyes_over.z_index = z
	_eyes_over.texture = _eyes.texture
	_eyes_over.offset = _eyes.offset
	_eyes_over.hframes = _eyes.hframes
	_eyes_over.vframes = _eyes.vframes
	_eyes_over.frame = _eyes.frame
	_eyes_over.modulate.a = share
	_eyes_over.visible = true


func _lay_over_none() -> void:
	if _eyes_over != null:
		_eyes_over.visible = false


## How strong its eyes are drawn over the dark beside those on its body (`lay_eyes_over`), for tests.
func eyes_over() -> float:
	return _eyes_over.modulate.a if _eyes_over != null and _eyes_over.visible else 0.0


## True while its eyes are drawn over the dark (`lift_eyes`), for tests.
func eyes_lifted() -> bool:
	return _eyes != null and not _eyes.z_as_relative


## The part it rides is still in the ground (`BodyPart.ground_cut`; null: it is out): the eyes and the
## brows are cut at the floor's line as it is, and it sleeps, eyes shut.
func go_under(cut: Material) -> void:
	_under = cut != null
	if _eyes != null and _eyes.material != cut:
		_eyes.material = cut
		_brows.material = cut
		if cut == null:
			LitArt.again(_eyes)
			LitArt.again(_brows)


## True while the eyes are shut (a blink, down, or asleep in the ground).
func is_shut() -> bool:
	return _under or asleep or _blink_left > 0.0 or seen.is_downed()


## The frames the layers show (column, row of their sheets), for tests.
func eyes_frame() -> Vector2i:
	return _eyes.frame_coords


func brows_frame() -> Vector2i:
	return _brows.frame_coords


## The eye layer's and the brow layer's offsets from the face at rest (lag and pop), for tests.
func eye_offset() -> Vector2:
	return _eyes.position - Vector2(0.0, _lid_middle() * (1.0 - _opened)) - anchor - body_offset


func brow_offset() -> Vector2:
	return _brows.position - _eyes.position + Vector2(0.0, _lid_middle() * (1.0 - _opened))


## How far under the face's anchor its eyes close (px): an own art's say (`FaceArt.lid_middle`).
func _lid_middle() -> float:
	return art.lid_middle if _own_art else LID_MIDDLE


## The box its open eyes are drawn in, in the face's own space, for what must not cover them
## (`gameplay/feel/status_bodies.gd`); empty with none drawn.
func eyes_box() -> Rect2:
	if _eyes == null or not _eyes.visible or _eyes.texture == null:
		return Rect2()
	var row: int = _eyes.frame_coords.y
	if _eyes_seen_in != _eyes.texture or _eyes_seen_row != row:
		_eyes_seen_in = _eyes.texture
		_eyes_seen_row = row
		if not _eyes_measured.has(_eyes.texture):
			_eyes_measured[_eyes.texture] = _measure_eyes(_eyes)
		_eyes_seen = _eyes_measured[_eyes.texture][row]
	return Rect2(_eyes.position - Vector2(0.0, _lid_middle() * (1.0 - _opened)) + _eyes_seen.position * _eyes.scale.x, _eyes_seen.size * _eyes.scale.x)


## The box the eyes are drawn in in each row of `eyes`' sheet (the middle look's), by row.
static func _measure_eyes(eyes: Sprite2D) -> Dictionary[int, Rect2]:
	var frame: Rect2 = eyes.get_rect()
	var size := Vector2i(frame.size)
	# (The faces' own page holds a copy of the sheet: read from the sheet, never back from the GPU.)
	var sheet: Image = ArtPixels.image_of(EYES_SHEET if eyes.texture == shared_sheets()[0] else eyes.texture)
	var boxes: Dictionary[int, Rect2] = {}
	for row in eyes.vframes:
		boxes[row] = frame
		if sheet != null and not sheet.is_empty():
			var used: Rect2i = sheet.get_region(Rect2i(Vector2i(4, row) * size, size)).get_used_rect()
			if used.has_area():
				boxes[row] = Rect2(frame.position + Vector2(used.position), used.size)
	return boxes


func step(delta: float) -> void:
	if waits:
		waits = false
		_owed += delta
		return
	delta += _owed
	_owed = 0.0
	if not _seeded:
		_seed()
	_pop_left = maxf(_pop_left - delta, 0.0)
	_shown_left = maxf(_shown_left - delta, 0.0)
	_call_left = maxf(_call_left - delta, 0.0)
	_step_habits(delta)
	if lids != _opened or (eased_blinks and (_blink_left > 0.0 or _blink_in <= LID_TIME or _blink_open < 1.0)):
		_step_lids(delta)
	_follow(delta)
	# `is_shut`, `look` and `mood` written out (one `is_down` for all three): every actor wears a
	# face and steps it every frame.
	var down: bool = seen.is_downed()
	var column: int = BLINK_COLUMN
	if _blink_left <= 0.0 and not down and not _under and not asleep:
		if held_look != Vector2.ZERO:
			column = (_lean(held_look.y) + 1) * 3 + _lean(held_look.x) + 1
		elif _call_left > 0.0:
			column = (_call_look.y + 1) * 3 + _call_look.x + 1
		elif _glance_left > 0.0:
			column = (_glance.y + 1) * 3 + _glance.x + 1
		else:
			# `_lean` of the aim, written out (two calls a face a frame).
			var aim: Vector2 = seen.aim
			var x: int = 1 if aim.x > LOOK_LEAN else (-1 if aim.x < -LOOK_LEAN else 0)
			var y: int = 1 if aim.y > LOOK_LEAN else (-1 if aim.y < -LOOK_LEAN else 0)
			column = (y + 1) * 3 + x + 1
	# `_eye_row` and `_brow_row` written out too.
	var dazed: bool = dazed_told and _own_art and art.dazed_row >= 0
	if dark_told != _dark and _own_art and art.dark_row >= 0:
		# (It blinks between the two.)
		_dark = dark_told
		_blink_left = BLINK_TIME[style]
	var row: int = art.dazed_row if dazed else (art.dark_row if _dark else art_row)
	var eyes: Vector2i = Vector2i(column, clampi(row, 0, _eyes.vframes - 1) if _own_art else style)
	if eyes != _eyes_frame:
		_eyes_frame = eyes
		_eyes.frame_coords = eyes
	var told: int = winding_told
	winding_told = -1
	var feeling: Mood = resting_mood
	if down or dazed:
		feeling = Mood.WORRIED
	elif told == 1 if told >= 0 else seen.is_telegraphing():
		feeling = Mood.FURIOUS
	elif _shown_left > 0.0:
		feeling = _shown_mood
	elif _raise_left > 0.0:
		feeling = Mood.RAISED
	var brow_row: int = 0
	if _own_art:
		brow_row = clampi(row, 0, _brows.vframes - 1)
	elif style == Style.STRAY_ONE:
		brow_row = 1
	var brows: Vector2i = Vector2i(feeling, brow_row)
	if brows != _brows_frame:
		_brows_frame = brows
		_brows.frame_coords = brows


## The layers trail the body (eyes after it, brows after the eyes) and pop on a cast.
func _follow(delta: float) -> void:
	# Where the body is drawn (between its last two ticks): the eyes trail it smoothly.
	var body: Vector2 = actor.seen.place_seen() + body_offset
	if not _placed or _eye_point.distance_squared_to(body) > SNAP * SNAP:
		_eye_point = body
		_brow_point = body
		_placed = true
	if delta != _k_delta:
		# The same step length every physics step: worked out once.
		_k_delta = delta
		_k = 1.0 - exp(-delta / LAG)
	var k: float = _k
	_eye_point += (body - _eye_point) * k
	_brow_point += (_eye_point - _brow_point) * k
	# Each layer trails at most MAX_LAG whole pixels per axis.
	var eye_lag: Vector2 = (_eye_point - body).clampf(-MAX_LAG, MAX_LAG).round()
	var brow_lag: Vector2 = (_brow_point - _eye_point).clampf(-MAX_LAG, MAX_LAG).round()
	if rides_at > 0.0:
		eye_lag = Vector2.ZERO
		brow_lag = Vector2.ZERO
	elif _pop_left > 0.0:
		eye_lag.y -= POP_EYES
		brow_lag.y -= POP_BROWS
	var eyes_at: Vector2 = anchor + body_offset + eye_lag
	if eyes_at + brow_lag != _brows_at:
		_brows_at = eyes_at + brow_lag
		_brows.position = _brows_at
	if _opened != 1.0:
		# Closed about their middle.
		eyes_at.y += _lid_middle() * (1.0 - _opened)
	if eyes_at != _eyes_at:
		_eyes_at = eyes_at
		_eyes.position = eyes_at


## How open the eyes are drawn now: what its look asks (`lids`), and a blink closing and opening
## (it starts to close LID_TIME before its frame shows).
func _step_lids(delta: float) -> void:
	if eased_blinks:
		var closing: bool = _blink_left > 0.0 or _blink_in <= LID_TIME
		_blink_open = move_toward(_blink_open, 0.0 if closing else 1.0, delta / LID_TIME)
	# Shut, the blink's own frame is drawn whole.
	var open: float = 1.0 if is_shut() else maxf(lids * _blink_open, LID_LEAST)
	if open == _opened:
		return
	_opened = open
	ArtDetail.fit(_eyes, Vector2(1.0, open))


## Blinks always; glances and raised brows only while idle.
func _step_habits(delta: float) -> void:
	_blink_left = maxf(_blink_left - delta, 0.0)
	_blink_in -= delta
	if stares and seen.is_telegraphing():
		_blink_left = 0.0
		_blink_in = maxf(_blink_in, BLINK_TIME[style])
	if _blink_in <= 0.0:
		_blink_left = BLINK_TIME[style]
		_blink_in = _wait(BLINK_EVERY)
	var standing: bool = seen.intent_move.length_squared() < 0.01
	_still_for = _still_for + delta if standing else 0.0
	var idle: bool = _still_for >= IDLE_AFTER
	_glance_left = maxf(_glance_left - delta, 0.0) if idle else 0.0
	_raise_left = maxf(_raise_left - delta, 0.0) if idle else 0.0
	if not idle:
		return
	_glance_in -= delta
	if _glance_in <= 0.0:
		_glance_left = GLANCE_TIME
		_glance = Vector2i(-1 if _rng.randf() < 0.5 else 1, 0)
		_glance_in = _wait(GLANCE_EVERY)
	_raise_in -= delta
	if _raise_in <= 0.0:
		_raise_left = RAISE_TIME
		_raise_in = _wait(RAISE_EVERY)


## Its habits' generator seeded from its body's key (`Actors.key_of`: the same body the same
## numbers, every run and every machine; its name's path for a body with no id), and its first
## waits rolled. At its first step: the body opens its id after its looks are set up.
func _seed() -> void:
	_seeded = true
	# A look's read, in the drawn frame: of the table's view (perf plan T4-10c).
	var key: int = actor.actors.view.key_of(actor.id) if actor.actors != null and actor.id >= 0 else 0
	_rng.seed = hash(key) if key > 0 else hash(String(actor.get_path()))
	_blink_in = _wait(BLINK_EVERY)
	_glance_in = _wait(GLANCE_EVERY)
	_raise_in = _wait(RAISE_EVERY)


## The next wait for a habit (`every`, per style); forever for a habit the style lacks.
func _wait(every_by_style: PackedFloat32Array) -> float:
	var every: float = every_by_style[style]
	if every <= 0.0:
		return INF
	return every * _rng.randf_range(0.7, 1.3)


## The eyes' row of their sheet: its own art's `art_row` (its last row at most), else the style's.
func _eye_row() -> int:
	if _own_art:
		return clampi(art_row, 0, _eyes.vframes - 1)
	return style


## The brows' row: its own art's `art_row` (its last row at most), else one brow for a one-eyed stray.
func _brow_row() -> int:
	if _own_art:
		return clampi(art_row, 0, _brows.vframes - 1)
	return 1 if style == Style.STRAY_ONE else 0


## The shared eye and brow sheets as two regions of one texture (`SHEETS_PAGE`: the eyes on top,
## the brows under them, each a copy of its sheet's pixels), so a face's two layers, drawn one
## after the other, are one draw call, and the faces of a crowd one a face, not two (the
## performance pass, 2026-11-21). Made once; the sheets themselves when they cannot be copied.
static func shared_sheets() -> Array[Texture2D]:
	if _shared.is_empty():
		var eyes: Image = EYES_SHEET.get_image()
		var brows: Image = BROWS_SHEET.get_image()
		if eyes == null or brows == null or eyes.is_empty() or brows.is_empty() or eyes.is_compressed() or brows.is_compressed():
			_shared = [EYES_SHEET, BROWS_SHEET] as Array[Texture2D]
			return _shared
		eyes = eyes.duplicate() as Image
		brows = brows.duplicate() as Image
		eyes.convert(Image.FORMAT_RGBA8)
		brows.convert(Image.FORMAT_RGBA8)
		var page := Image.create_empty(maxi(eyes.get_width(), brows.get_width()), eyes.get_height() + brows.get_height(), false, Image.FORMAT_RGBA8)
		page.blit_rect(eyes, Rect2i(Vector2i.ZERO, eyes.get_size()), Vector2i.ZERO)
		page.blit_rect(brows, Rect2i(Vector2i.ZERO, brows.get_size()), Vector2i(0, eyes.get_height()))
		_shared_page = page
		var texture := ImageTexture.create_from_image(page)
		var eyes_region := AtlasTexture.new()
		eyes_region.atlas = texture
		eyes_region.region = Rect2(Vector2.ZERO, eyes.get_size())
		var brows_region := AtlasTexture.new()
		brows_region.atlas = texture
		brows_region.region = Rect2(Vector2(0, eyes.get_height()), brows.get_size())
		# A copy keeps its sheet's detail (the page has no `@2x` name of its own): ArtDetail.
		ArtDetail.mark(eyes_region, ArtDetail.of(EYES_SHEET))
		ArtDetail.mark(brows_region, ArtDetail.of(BROWS_SHEET))
		_shared = [eyes_region, brows_region] as Array[Texture2D]
	return _shared


## The page the shared sheets were copied onto (null when they could not be; for tests).
static func shared_page() -> Image:
	shared_sheets()
	return _shared_page


func _layer(sheet: Texture2D, origin: Vector2, frame_size: Vector2i) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_draw_sheet(sprite, sheet, origin, frame_size)
	add_child(sprite)
	return sprite


## `sprite` draws `sheet` (frames of `frame_size` and the anchor at `origin`, in the sheet's own art
## pixels), at its size in the world: a sheet drawn at 2x detail at half its size (`ArtDetail`).
static func _draw_sheet(sprite: Sprite2D, sheet: Texture2D, origin: Vector2, frame_size: Vector2i) -> void:
	sprite.texture = sheet
	sprite.offset = -origin
	sprite.hframes = maxi(sheet.get_width() / maxi(frame_size.x, 1), 1)
	sprite.vframes = maxi(sheet.get_height() / maxi(frame_size.y, 1), 1)
	ArtDetail.fit(sprite)


## Wear `new_art`'s sheets from now on (null: the shared ones, or their copies it wears), as a
## player's staff with a face of its own is shown (`StaffLook`). Before or after `setup`.
func wear_art(new_art: FaceArt) -> void:
	if new_art == art:
		return
	art = new_art
	if _eyes == null:
		return
	var own: bool = art != null and art.problems().is_empty()
	var shared: Array[Texture2D] = _worn if _worn.size() == 2 else shared_sheets()
	_draw_sheet(_eyes, art.eyes if own else shared[0], art.eyes_origin if own else EYES_ORIGIN, art.frame if own else FRAME)
	_draw_sheet(_brows, art.brows if own else shared[1], art.brows_origin if own else BROWS_ORIGIN, art.frame if own else FRAME)
	_own_art = own
	# Drawn at their full size again: how open they are is put on at the next step.
	_opened = 1.0
	_eyes_frame = Vector2i(-1, -1)
	_brows_frame = Vector2i(-1, -1)


static func _lean(value: float) -> int:
	if value > LOOK_LEAN:
		return 1
	if value < -LOOK_LEAN:
		return -1
	return 0


func _on_cast_done(_staff: int, _origin: Vector2, _direction: Vector2) -> void:
	_pop_left = POP_TIME


func _on_damaged(_by: int, _amount: float, _element: StringName) -> void:
	show_mood(Mood.WORRIED, HURT_TIME)
