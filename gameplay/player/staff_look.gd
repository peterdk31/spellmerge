class_name StaffLook
extends ActorLook
## A player's look (living staffs H3, docs/milestones/M2-living-staffs.md, "The player"): the
## floating staff. It reads the actor and draws; it changes nothing the game plays by.
##
## A head with a glass shows the staff's mana in it (`StaffStore`).
##
## The body is the scene's `Sprite` (Feel and Entities find it by that name): the head sheet of
## the staff on show (`Caster.current`, its `StaffBase.head`; `default_head` for a staff without
## one), a frame per direction (DIRECTIONS, clockwise from pointing right, the nearest to the aim)
## and a row per ramp (the player colour is on the head only). The frame's grip (GRIP) sits on the
## actor's hand (`Actor.hand_offset`), so the shot leaves where the drawn staff points; the head's
## tip is the staff's `tip` (`Actor.reach`). There are no walk frames: the staff hovers with a bob
## of HOVER_BOB px (each ramp a little further on, so a group does not bob together), and the
## shadow stays on the floor. Down, it lies flat on the floor (DOWN_LIFT above the feet, pointing
## the way it faced); a friend stands it back up.
##
## It moves as a thing with weight (docs/milestones/player-looks.md): `PlayerMotion` leans it into its
## walk, swings its head after a turn, kicks it back as a cast leaves, throws it the way a blow went
## and drops it as it is downed, never further from its hand than `PlayerMotion.PLACE_MOST`; the loose
## ends of its wrap trail after it (`StaffTassel`), its eyes narrow and widen (`Face.lids`), and
## short marks say where a blow came from and that a cast could not be paid (`StaffMarks`).
##
## The face (`Face`, the actor's child of that kind) is told where the body is each step
## (`Face.body_offset`, before the face steps: this look comes first among the actor's children)
## and takes the personality of the staff on show (`face_style`, `resting_mood`).
##
## The poof (living staffs H4): when another staff goes on show (`Caster.current` changes; the
## cast has already left from the new tip), Feel draws a cloud over the staff (`staff_shown`) and
## the body and face stay as they were until SWAP_AT of POOF_TIME, when the cloud is biggest; then
## both change and the brows lift (`Face.show_mood`, RAISED for BROW_LIFT). Each press of another
## staff starts the poof again, so the change is at the newest cloud's biggest. The same staff
## again changes nothing; another staff on the button on show (the Armory's pick wearing a build)
## poofs as a press does.
##
## A dash, pull or swap stretches and leans the sprite along its way (`Mover.move_direction`, what
## its moves add up to) and leaves three ghosts where the staff was: solid copies
## drawn by the shots' sprite shader (the glow look, 2026-10-27), turned to the ramp's light colour and
## falling apart pixel by pixel, the older the more (GHOST_DISSOLVE), never see-through.
##
## A slam turns the staff's head into a hammer, a javelin's into a spear (its `form` pose channel and
## its card's `staff_form`): a Forms node made at setup (`StaffForms`), over the sprite and under the
## face, shows the form its animation names on the sprite while the channel is above 0, as big as
## the cards grew the spell, a hammer's head smushing while the staff is squashed (its landing).
##
## Drawn by this node: the aim reticle (a chevron), the closing ring while the actor cannot be hurt
## (`Health.protect`, with the body and face 55% opaque) and, while it is down, only the revive
## ring (`BodyView.revive_progress`, the Downed component's: an arc sweeping clockwise from the top, a cross in the middle).
## Colours are the ramp's light shade (the projectile manager's `ramp_light`, docs/STYLE.md).
##
## It redraws only when something drawn changed. Nothing here allocates per step (the ghosts are
## made the first time they are needed).


## The head sheets: 48x48 frames, DIRECTIONS columns, one row per ramp (0-3), the grip at GRIP, in
## world units; a sheet at 2x detail (ArtDetail, `head@2x.png`) has them twice as many art pixels and
## is drawn at half its size.
const FRAME_SIZE: int = 48
const DIRECTIONS: int = 16
const RAMPS: int = 4
const GRIP: Vector2 = Vector2(24.0, 27.0)
## The hover: the body rises and sinks by up to HOVER_BOB px (`PlayerMotion`); each ramp starts
## HOVER_PHASE radians further on.
const HOVER_BOB: float = PlayerMotion.BOB_IDLE
const HOVER_PHASE: float = 1.7
## The poof: its seconds, the part of them at which body and face change, and how long the
## brows stay lifted after.
const POOF_TIME: float = 0.18
const SWAP_AT: float = 0.35
const BROW_LIFT: float = 0.25
## Down, the grip lies this many pixels above the feet.
const DOWN_LIFT: float = 3.0
## Dash look: sprite stretch along the dash (a mostly vertical one swaps the axes), lean in
## radians, a ghost every GHOST_INTERVAL seconds, their dissolve (one per ghost) and glow.
const DASH_STRETCH: Vector2 = Vector2(1.4, 0.76)
const DASH_LEAN: float = 0.12
const GHOST_INTERVAL: float = 0.045
const GHOST_DISSOLVE: Array[float] = [0.05, 0.3, 0.55]
const GHOST_GLOW: float = 0.7
const GHOST_SHADER: Shader = preload("res://core/projectiles/dash_ghost.gdshader")
## A ghost's picture begins so much further right than the one's before it (texels), which tells its shader which it is.
const GHOST_MARK: float = 1.0 / 8.0
## A dash ducks first, already on its way (it delays nothing): pressed to DASH_DUCK in DASH_ON seconds, then out to its
## stretch in DASH_OUT more, eyes shut tight for DASH_SHUT. It goes in DASH_OFF, its ghosts falling apart: the staff comes
## down in a ring of dust, pressed by DASH_SETTLE along the dash, and springs back. Its eyes trail it by DASH_TRAIL px.
const DASH_DUCK: Vector2 = Vector2(0.8, 1.2)
const DASH_ON: float = 0.034
const DASH_OUT: float = 0.07
const DASH_SHUT: float = 0.14
## The fastest its stretch changes (a second).
const DASH_RATE: float = 14.0
const DASH_OFF: float = 0.14
const DASH_SETTLE: float = 0.25
## The share of its way into the ground (`BodyView.is_under`) by which it is upright.
const UPRIGHT_BY: float = 0.4
const DASH_TRAIL: float = 3.0
## The seconds in which it is upright as a sheep (`_wooled`), and back at its aim after.
const WOOLED_IN: float = 0.2
## How fast it is taken to go in a dash, for what streams behind it (px/s).
const DASH_PACE: float = 260.0
## Where its motion is not wholly its own: while an animation aims a cast its lean and kicks show this
## much, coming and going at EASY_RATE a second.
const EASY_CASTING: float = 0.8
const EASY_RATE: float = 8.0
## A jump of its place further than this (px) is an arrival: it comes tall and thin by ARRIVED and springs
## back; a leap's landing presses it low and wide by LANDED, a thing picked up along its shaft by TOOK (once in
## TOOK_EVERY s).
const ARRIVAL: float = 40.0
const ARRIVED: float = 0.22
const LANDED: float = 0.22
const TOOK: float = 0.14
## Starting up from its nap it is drawn out by WOKE; asleep, each breath out leaves a z of BREATH_COLOR, and its light
## is down to NAP_DARK.
const NAP_DARK: float = 0.55
const WOKE: float = 0.4
const BREATH_COLOR: Color = Color("d4d0e0")
const TOOK_EVERY: float = 0.25
## A cast or a blow of this much damage moves it with full weight; the least any does.
const FULL_DAMAGE: float = 18.0
const LEAST_WEIGHT: float = 0.35
## What a cast's element leaves on the head as it has left, in its tint: it smokes, drips or crackles
## (`StaffMarks.Kind`); any other, and none, smokes. At most once in AFTER_EVERY seconds.
const AFTER: Dictionary[StringName, int] = {
	&"frost": StaffMarks.Kind.DRIP,
	&"water": StaffMarks.Kind.DRIP,
	&"oil": StaffMarks.Kind.DRIP,
	&"lightning": StaffMarks.Kind.CRACKLE,
	&"storm": StaffMarks.Kind.CRACKLE,
}
const AFTER_EVERY: float = 0.25
## Smoke starts over the head (px), clear of its gem.
const SMOKES_AT: Vector2 = Vector2(0.0, -7.0)
## How much of its swing bends it (its head keeps more upright than its shaft) rather than turns it.
const BEND: float = 0.4
## Below this share of its health it is weak.
const WEAK_AT: float = 0.3
## The eyes: how open as a cast winds up, right after a blow and while weak, the seconds they stay wide
## and then narrow after a blow, and how fast they follow (a second).
const LIDS_WIND: float = 0.65
const LIDS_START: float = 1.3
const LIDS_HURT: float = 0.6
const LIDS_WEAK: float = 0.72
const LIDS_EMPTY: float = 0.25
const LIDS_SHUT: float = 0.0
const START_TIME: float = 0.12
const HURT_TIME: float = 0.35
const LIDS_RATE: float = 16.0
## How dark it lies (a share of its colours), how much of the light a friend's revive gives back before it
## stands, and how bright it flares as it is lit again, for how long.
const DARK: float = 0.55
const REVIVE_LIGHT: float = 0.7
const RELIT: float = 0.75
const RELIT_TIME: float = 0.4
const RELIT_RISE: float = 0.18
## How long a form broken off takes to fall back into the staff.
const FORM_OFF: float = 0.1
## How long a friend's whole hold, let go, takes to leave its light and the ring.
const HELD_OFF: float = 0.25
## The knot of the wrap's loose ends: this far behind the grip (px).
const KNOT: float = 3.0
## The head's middle, as a share of the way from the grip to the tip.
const HEAD_AT: float = 0.85
## The reticle: its distance from the hand and its size, in pixels.
const RETICLE_DISTANCE: float = 38.0
const RETICLE_SIZE: float = 4.0
## The reticle at the art's detail (ART4): a chevron RETICLE_SIZE deep, its arms RETICLE_ARM art
## pixels thick, drawn pointing the nearest of RETICLE_WAYS to the aim, in the ramp with the Outline.
const RETICLE_WAYS: int = 16
const RETICLE_ARM: float = 3.0
## The protect ring closes over this many seconds at most (it shows how much is left); the
## body's opacity and the ring's size while it shows.
const INVULNERABLE_TIME: float = 2.0
const INVULNERABLE_ALPHA: float = 0.55
## How long its opacity and the ring take to come and go.
const GUARD_EASE: float = 0.12
const INVULNERABLE_RING_RADIUS: float = 15.0
const INVULNERABLE_RING_HEIGHT: float = 14.0
## The revive ring over a downed staff: radius, the height of its centre above the feet and the
## colour of its empty track.
const REVIVE_RING_RADIUS: float = 7.0
const REVIVE_RING_HEIGHT: float = 24.0
const REVIVE_RING_BACK: Color = Color("5a5a6e")
const OUTLINE_COLOR: Color = Color("14121f")
## The hammer a slam's staff turns into (its `form` pose channel with `staff_form` "hammer"):
## drawn by its own node over the staff and under the face (HAMMER_SHADER), a square HAMMER_EXTENT
## pixels each way round the grip at size 1; as many times its size as its cards grew the spell
## (`Spells.poses().staff_grown`: a bigger card's 1.6), never less than 1 and with no most (the
## owner, 2026-11-08: "remove the cap"): its square grows with it, so it is never cut off.
const HAMMER_SHADER: Shader = preload("res://core/projectiles/staff_hammer.gdshader")
const HAMMER_EXTENT: float = 48.0
## The most infusions the hammer's bands show (its shader's `hammer_infusions[4]`).
const HAMMER_INFUSIONS_MOST: int = 4
## The hammer's head at size 1 (its shape is here, handed to its shader, so where it lands and what
## is drawn are one): half as thick along the staff and half as long across it, and how far back
## from the tip its back face is, in pixels. Its half thickness is its striking end's half width,
## `CarrierHammer.FACE_HALF`, what a slam hits round where it lands (`CarrierHammer.face_reach`).
const HAMMER_HALF_THICK: float = CarrierHammer.FACE_HALF
const HAMMER_HALF_LONG: float = 10.0
const HAMMER_BACK: float = 6.0
## How far toward white the ghosts go from the ramp's light shade.
const GHOST_LIGHT: float = 0.4

## The head of a staff that has none (`StaffBase.head` empty), in the same sheet layout.
@export var default_head: Texture2D = null

## The `Sprite` node (null without one) and the actor's Face (null without one).
var _sprite: Sprite2D = null
var _face: Face = null
## The shadow, drawn under the sprite.
var _shadow: Node2D = null
## The forms the staff takes, drawn over the sprite (made at setup; one shown while its pose channel
## is above 0), and which form, how far the staff was in it and how big when last drawn (x, y: what
## `contact_position` reads, as `tip_position` reads the sprite as last stepped).
var _forms: StaffForms = null
var _drawn_form_id: StringName = &""
var _drawn_form: Vector2 = Vector2(0.0, 1.0)
## How far its weapon's drawn tip is past the staff's own while its animation lands a grown weapon
## (`StaffForms.weapon_tip`: a big hammer's or spear's longer haft), from the grip; zero otherwise.
var _drawn_longer: Vector2 = Vector2.ZERO
## The staff whose head and personality show (-1 before the first step), and the time hovered.
var _shown: int = -1
var _time: float = 0.0
## The staff itself whose head and personality show (null: none yet, or the plain staff).
var _shown_base: StaffBase = null
## Seconds into the poof (-1: none), and the staff it swaps to (the staff on show: its button and
## the staff on it).
var _poof_age: float = -1.0
var _target: int = -1
var _target_base: StaffBase = null
var _faces_left: bool = false
## True while the dash look is applied (to reset it once when the move ends).
var _dash_look: bool = false
## Where the staff was at the last ghost ticks of the dash (newest first; a fixed array, only
## overwritten), and the time to the next tick.
var _trail: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _trail_timer: float = 0.0
## The dash ghosts (sprites made the first time they are needed), newest first.
var _ghosts: Array[Sprite2D] = []
## What they wear: all of them one where a region's mark is read right (`ghosts_marked`), for with one material and no
## colour of their own they are one draw call; else each its own.
var _ghosts_wear: Array[ShaderMaterial] = []
## True while the invulnerable look (translucent body and ring) is shown.
var _invulnerable_look: bool = false
## What the last draw showed, to redraw only on a change.
var _drawn_aim: Vector2 = Vector2.ZERO
var _drawn_down: bool = false
var _drawn_under: bool = false
var _drawn_held: float = 0.0
var _drawn_share: float = 0.0
## How it moves, the loose ends of its wrap and the marks round it.
var _motion: PlayerMotion = PlayerMotion.new()
var _tassel: StaffTassel = null
var _marks: StaffMarks = null
## Whether it was down and in the air at the last step, where it stood and the column it showed.
var _was_down: bool = false
var _was_airborne: bool = false
var _stood_at: Vector2 = Vector2.INF
var _column: int = -1
## Whether an animation has it and how far (px) that drew it from its hand, its motion aside, and where the grip was drawn as
## it was downed: it falls from there.
var _posed_by: Vector2 = Vector2.ZERO
var _posed: bool = false
## What is left (seconds of FORM_OFF) of the way home from an animation broken off or a fall cut short,
## and the offset (px) and turn (radians) it goes home from.
var _home_left: float = 0.0
var _home_from: Vector2 = Vector2.ZERO
var _home_turn: float = 0.0
var _fell_from: Vector2 = Vector2.ZERO
## How freely its motion shows now (`PlayerMotion.step`'s `easy`), and how far its dash look is on, the way of it.
var _easy: float = 1.0
## How far it stands up out of a sheep's wool (`BodyView.sheep_left`): upright, and its reticle gone with its spells.
var _wooled: float = 0.0
var _dash_share: float = 0.0
var _dash_way: Vector2 = Vector2.RIGHT
var _dash_age: float = 0.0
var _ghosts_shown: bool = false
## Whether the last step left its eyes and its brows as they rest.
var _eyes_rest: bool = false
## The dash's stretch as it is drawn: it follows `_dash_scale`, so one dash runs on into the next.
var _dash_shape: Vector2 = Vector2.ONE
## The way the column it shows points, and how freely its animation lets its motion show (1: it plays none).
var _way: Vector2 = Vector2.RIGHT
var _true: float = 1.0
## Whether its light is not as it is at rest, and seconds before a cast leaves something on its head again.
var _lit: bool = true
var _after_until: float = 0.0
## Its nap, for a staff that nods off after its row (`StaffBase.nods_off`).
var _nap: StaffNap = StaffNap.new()
## The mana in the glass of a head that has one.
var _store: StaffStore = null
## Whether the last step left it all still but for its hover, and the ramp it showed then (`_stands`).
var _resting: bool = false
## The gusts that pass it (`Gusts`): one throws it as a blow does, with no harm.
var _felt: Gusts.Felt = Gusts.Felt.new()
var _drawn_ramp: int = -1
## The scale its look gives its sprite, without its art's detail (Feel's squash on a hit goes on top).
var _stretch: Vector2 = Vector2.ONE
## Seconds since a blow and left of being lit again and before a pickup shows again, how open its eyes are, and how
## far its protected look is on.
var _since_blow: float = INF
var _relit_left: float = 0.0
## How much of a friend's hold its light and the ring show (`BodyView.revive_progress`, eased back when the hold is
## let go, kept as it gets up, so neither drops at once).
var _held: float = 0.0
var _took_until: float = 0.0
var _lids: float = 1.0
var _guarded: float = 0.0
## The form last shown, falling back into the staff when its animation is broken off (1 to 0), and how the staff was drawn
## then.
var _form_left: float = 0.0
var _form_drawn: Transform2D = Transform2D.IDENTITY


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = actor.get_node_or_null(^"Sprite") as Sprite2D
	for child in actor.get_children():
		if child is Face:
			_face = child as Face
			break
	if _sprite != null:
		_sprite.centered = true
		_fit_head()
		if _store == null:
			_store = StaffStore.new()
			_sprite.add_child(_store)
	if _shadow == null:
		_shadow = Node2D.new()
		_shadow.name = "Shadow"
		# Feel's cast shadows take its place while spell light is on (LightSpot.DRAWN_SHADOW).
		_shadow.add_to_group(LightSpot.DRAWN_SHADOW)
		_shadow.draw.connect(_draw_shadow)
		actor.add_child(_shadow)
		actor.move_child(_shadow, _sprite.get_index() if _sprite != null else 0)
	if _forms == null and _sprite != null:
		_forms = StaffForms.new()
		actor.add_child(_forms)
		actor.move_child(_forms, _sprite.get_index() + 1)
	# Beside this node, whose reticle is plain rects as theirs are, so the three are one draw call.
	if _tassel == null and _sprite != null:
		_tassel = StaffTassel.new()
		_tassel.texture_filter = texture_filter
		actor.add_child(_tassel)
		actor.move_child(_tassel, get_index() + 1)
	if _marks == null:
		_marks = StaffMarks.new()
		_marks.texture_filter = texture_filter
		actor.add_child(_marks)
		actor.move_child(_marks, get_index() + (2 if _tassel != null else 1))
	_marks.dress(light_color(), actor.body_offset)
	if _face != null:
		_face.eased_blinks = true
	_hear()
	_settle()
	_shown = -1
	_poof_age = -1.0
	_target = seen.staff_current
	_target_base = seen.staff
	_show_staff(_target)
	_place_body()
	carry_face(_face, _sprite, maxi(_direction(UNREAD), 0))


## A snapshot gave the body its state back: it lies or stands as it says, at once.
func sync() -> void:
	# The staff on show, with no poof.
	_poof_age = -1.0
	_target = seen.staff_current
	_target_base = seen.staff
	if _shown >= 0 and (_target != _shown or _target_base != _shown_base):
		_show_staff(_target)
	_settle()


func step(delta: float) -> void:
	_time += delta
	var gust: Vector2 = _felt.step(delta, seen.place_seen())
	if gust != Vector2.ZERO and not seen.is_downed():
		_resting = false
		_motion.struck(gust.normalized(), gust.length(), Vector2.from_angle(maxi(_column, 0) * TAU / DIRECTIONS))
	if _resting:
		if _stands():
			_hover(delta)
			return
		_resting = false
	var down: bool = seen.is_downed()
	var moving: bool = not down and seen.is_moving()
	if moving and not _dash_look and _dash_share <= 0.0:
		# The ghosts start on the staff and grow out behind as the move goes on.
		_trail.fill(actor.global_position)
		_trail_timer = GHOST_INTERVAL
	elif _dash_look or _dash_share > 0.0:
		_tick_trail(delta)
	_step_poof(delta)
	# The staff animation's aim, read once for the step (each read walks its table).
	var dir: Vector2 = pose_dir()
	_step_nap(delta, down, dir)
	_step_motion(delta, down, moving, dir)
	_place_body(dir)
	# Its scale is this look's own (`_place_shape`): the animation's stretch, the dash's and its motion's in one.
	apply_pose(_sprite, _face, true, dir)
	if moving or _dash_look:
		_apply_dash_look(moving)
	if moving or _dash_share > 0.0:
		_dash_age += delta
		_dash_share = move_toward(_dash_share, 1.0 if moving else 0.0, delta / (DASH_ON if moving else DASH_OFF))
		_dash_shape = _dash_shape.move_toward(_dash_scale(), DASH_RATE * delta)
	_place_shape(dir)
	carry_face(_face, _sprite, _column)
	if _dash_look or _dash_share > 0.0 or _ghosts_shown:
		_pose_ghosts()
	_place_form(delta, dir)
	if _store != null and _store.visible:
		# The other staff's pool is not its own: until it comes on show this one stays as full.
		_store.step(delta, _pool_share() if _holds_shown() else _store.level, _way, seen.velocity)
	_update_invulnerable_look(delta, down)
	if _lit or down or not _nap.is_awake() or _relit_left > 0.0 or _guarded > 0.0 or _motion.empty > 0.0 or _motion.down_share > 0.0:
		_place_light(delta, down)
	_step_face(delta, down, dir)
	_step_tassel(delta)
	if _motion.skidded != Vector2.ZERO:
		_marks.skid(seen.place_seen(), _motion.skidded)
	if _motion.hopped:
		_marks.sparks(seen.place_seen(), _head_at())
	if _marks.playing:
		_marks.step(delta, seen.place_seen())
	var wooled: float = move_toward(_wooled, 1.0 if seen.sheep_left() > 0.0 else 0.0, delta / WOOLED_IN)
	var under: bool = seen.is_under()
	if wooled != _wooled or under or under != _drawn_under or not seen.aim.is_equal_approx(_drawn_aim) or down != _drawn_down or _held != _drawn_held or _motion.down_share != _drawn_share:
		_wooled = wooled
		_drawn_under = under
		_drawn_aim = seen.aim
		_drawn_down = down
		_drawn_held = _held
		_drawn_share = _motion.down_share
		queue_redraw()
	_resting = dir == Vector2.ZERO and _motion.is_at_rest() and _is_settled()
	_drawn_ramp = actor.ramp


## Whether nothing of its own is under way: no dash, poof, form, flare, mark or look of its eyes.
func _is_settled() -> bool:
	return not _marks.playing and _nap.is_awake() and not _dash_look and _dash_share <= 0.0 and _poof_age < 0.0 and _home_left <= 0.0 and _form_left <= 0.0 and not _lit and _lids == 1.0 and _since_blow >= HURT_TIME and _easy == 1.0 and _sprite != null and _tassel.is_asleep() and _tassel.visible and _store.is_still(_pool_share())


## Whether its body goes on standing just as the last step drew it, so that only its hover is left to do: what a
## blow, a cast or a thing taken change is told (`_resting` ends there), all else is asked here.
func _stands() -> bool:
	return (
		seen.velocity == Vector2.ZERO
		and seen.aim.is_equal_approx(_drawn_aim)
		and _holds_shown()
		and actor.ramp == _drawn_ramp
		and actor.global_position == _stood_at
		and not seen.is_downed()
		and not seen.is_moving()
		and not seen.is_airborne()
		and not seen.is_protected()
		and not seen.is_empty()
		and not seen.is_under()
		and seen.sheep_left() <= 0.0
		and _wooled <= 0.0
		and not _is_weak()
		and _store.is_still(_pool_share())
		and pose_dir() == Vector2.ZERO
		and _rest_left() <= 0.0
	)


## Whether the staff its body holds is the one on show (not so until a poof's cloud covers it).
func _holds_shown() -> bool:
	return seen.staff_current == _shown and seen.staff == _shown_base


## How full the pool of the staff in hand is (1 for one without).
func _pool_share() -> float:
	var most: float = seen.max_mana
	return clampf(seen.mana / most, 0.0, 1.0) if most > 0.0 else 1.0


## A frame of a staff at rest: up and down, its face and its wrap's ends with it.
func _hover(delta: float) -> void:
	_motion.hover(delta, _phase())
	var at: Vector2 = actor.hand_offset + _motion.place
	_sprite.position = at
	if _face != null:
		_face.body_offset = at - actor.hand_offset
		carry_face(_face, _sprite, _column)
	_tassel.position = at - _way * KNOT


## What sets its hover apart from the other players' (radians).
func _phase() -> float:
	return float(maxi(actor.ramp, 0)) * HOVER_PHASE


## The staff (button) whose head shows, -1 before the first step.
func shown_staff() -> int:
	return _shown


## True while a poof is hiding a swap (before and after the body changes).
func is_poofing() -> bool:
	return _poof_age >= 0.0


## The column of the head sheet that shows: the direction nearest the aim, or while the staff plays
## its carrier's animation (`Spells.poses().staff_pose`, the card's `staff_pose`) the aim locked at the cast
## turned by it, so a swinging body steps through the columns while the swing's trail follows the
## true arc (down: flat, the way the staff faced).
func direction() -> int:
	return _direction(UNREAD)


## `direction`, with `dir` the staff animation's aim when it was read this step (`UNREAD`: read here).
func _direction(dir: Vector2) -> int:
	if seen.is_downed():
		return DIRECTIONS / 2 if _faces_left else 0
	if dir == UNREAD:
		dir = pose_dir()
	if not dir.is_zero_approx():
		return direction_of(dir.rotated(pose_turn()))
	return direction_of(seen.aim)


## The column for a direction (0 pointing right, clockwise on screen).
static func direction_of(aim: Vector2) -> int:
	return posmod(roundi(aim.angle() / (TAU / DIRECTIONS)), DIRECTIONS)


## True while the dash look (stretch, lean, ghosts) is on.
func is_dash_look() -> bool:
	return _dash_look


## True while the invulnerable look (translucent body and ring) is on.
func is_invulnerable_look() -> bool:
	return _invulnerable_look


## The ghost sprites (empty until the first dash), newest first.
func ghosts() -> Array[Sprite2D]:
	return _ghosts


## Where the reticle's point is drawn, on the line of the shot.
func reticle_position() -> Vector2:
	return seen.aim_pivot() + seen.aim * RETICLE_DISTANCE


## Not state, as every look: the reticle's chevrons baked once (`PixelShape.arrows`), by way, shared by
## every staff.
static var _chevrons: Array[PixelShape] = []
## The reticle's tones (Outline, light, base, shadow), set as it is drawn.
var _reticle_tones: PackedColorArray = PackedColorArray([OUTLINE_COLOR, Color.WHITE, Color.WHITE, Color.WHITE])


## The light shade of the actor's ramp (the reticle, the rings).
func light_color() -> Color:
	return ProjectilesScript.ramp_light(actor.ramp)


## A new staff on show starts a poof (each press of another staff its own, as Feel's clouds); at
## SWAP_AT of it the body and face change, at its end it is over.
func _step_poof(delta: float) -> void:
	var wanted: int = seen.staff_current
	var wanted_base: StaffBase = seen.staff
	if wanted != _target or wanted_base != _target_base:
		_target = wanted
		_target_base = wanted_base
		_poof_age = 0.0 if wanted != _shown or wanted_base != _shown_base else -1.0
	elif _poof_age >= 0.0:
		_poof_age += delta
	if _poof_age < 0.0:
		return
	if _poof_age >= POOF_TIME * SWAP_AT and (_target != _shown or _target_base != _shown_base):
		_show_staff(_target)
		if _face != null:
			_face.show_mood(Face.Mood.RAISED, BROW_LIFT)
	if _poof_age >= POOF_TIME:
		_poof_age = -1.0


## Show staff `at`'s head and personality: `at` is the staff on show (`seen.staff`).
func _show_staff(at: int) -> void:
	_shown = at
	var staff: StaffBase = seen.staff
	_shown_base = staff
	var head: Texture2D = staff.head if staff != null and staff.head != null else default_head
	if _sprite != null and head != null:
		_sprite.texture = head
		_sprite.hframes = DIRECTIONS
		_sprite.vframes = RAMPS
		# The stretch it moves with is kept; a hit's squash is put on again by its own look.
		_fit_head(_stretch)
		_store.wear(staff, _pool_share())
	if _face != null:
		# A staff with no face of its own (or none on show) wears the shared sheets.
		_face.wear_art(staff.face if staff != null else null)
		_face.rides_at = staff.face_at if staff != null else 0.0
		_face.asleep = false
	_nap.settle(_rest_left(), _shown_base.cooldown if _shown_base != null else 0.0)
	if _face != null and staff != null:
		_face.style = staff.face_style as Face.Style
		_face.resting_mood = staff.resting_mood as Face.Mood


## The head's frame on the hand: its grip on the node's origin, measured in the sheet's own art
## pixels, and the sheet drawn at its size in the world (ArtDetail) times `stretch` (a dash's or an
## animation's).
func _fit_head(stretch: Vector2 = Vector2.ONE) -> void:
	grip_head(_sprite)
	ArtDetail.fit(_sprite, stretch)


## Puts the grip of the head sheet `sprite` shows on the sprite's own place.
static func grip_head(sprite: Sprite2D) -> void:
	sprite.offset = (Vector2(FRAME_SIZE, FRAME_SIZE) * 0.5 - GRIP) * float(ArtDetail.of(sprite.texture))


## The sprite's stretch of the look's own (a dash's, an animation's): its scale without its art's
## detail.
func _sprite_stretch() -> Vector2:
	return _sprite.scale * float(ArtDetail.of(_sprite.texture))


## The body on the hand as it moves (`PlayerMotion`), or on the floor while down, with the frame for the
## aim; the face told where it went. `dir` as for `pose_offset`. The sprite is set only where it changed
## (each set redraws it, and a frame's tells its listeners).
func _place_body(dir: Vector2 = UNREAD) -> void:
	if seen.aim.x < -0.01:
		_faces_left = true
	elif seen.aim.x > 0.01:
		_faces_left = false
	# Down, nothing is landed: its weapon is its own length (`_landed` sets it while it stands).
	_drawn_longer = Vector2.ZERO
	var at: Vector2 = _fell_from
	if not seen.is_downed():
		var rest: Vector2 = actor.hand_offset + _motion.place + Vector2(0.0, StaffNap.SAG * _nap.sunk())
		at = _landed(rest + pose_offset(_time, dir) + _home_from * _home_share())
		_posed_by = at - rest
	at = at.lerp(Vector2(0.0, -DOWN_LIFT), _motion.fallen)
	if _sprite != null:
		if _sprite.position != at:
			_sprite.position = at
		if _sprite.texture != null:
			var frame: Vector2i = Vector2i(_direction(dir) if dir == UNREAD else _column, clampi(actor.ramp, 0, RAMPS - 1))
			if _sprite.frame_coords != frame:
				_sprite.frame_coords = frame
	if _face != null:
		_face.body_offset = at - actor.hand_offset
		if _dash_share > 0.0:
			_face.body_offset -= _dash_way * DASH_TRAIL * _dash_share


## The seconds the staff on show still rests after its row, for one that nods off there (0: it is awake).
func _rest_left() -> float:
	if _shown_base == null or not _shown_base.nods_off or _spells_seen == null:
		return 0.0
	return _spells_seen.rest_left(actor.id, _shown)


## Its nap: once its last cast's animation is over it nods off, and it starts up just before it can cast again. Down it
## has other worries.
func _step_nap(delta: float, down: bool, dir: Vector2) -> void:
	if _shown_base == null or (not _shown_base.nods_off and _nap.is_awake()):
		return
	if down:
		_nap.settle(0.0)
	else:
		_nap.step(delta, _rest_left() if dir == Vector2.ZERO else 0.0)
	if _nap.fell:
		LookCues.ask(_shown_base.nod_cue, actor.id, seen.place_seen() + _head_at())
	elif _nap.woke:
		LookCues.ask(_shown_base.wake_cue, actor.id, seen.place_seen() + _head_at())
		_motion.bumped(-WOKE)
		_relit_left = RELIT_TIME
		_marks.ring(seen.place_seen())
		_marks.sparks(seen.place_seen(), _head_at())
		if _face != null:
			_face.show_mood(Face.Mood.RAISED, BROW_LIFT)
	elif _nap.breathed:
		_marks.throw(seen.place_seen(), _head_at() + SMOKES_AT, Vector2(0.0, -12.0), 0.5, 1, StaffMarks.Kind.SNORE, BREATH_COLOR, 1.3, 7.0)
	if not _nap.is_awake():
		_marks.dial(_nap.left(), _nap.sunk())


## The face `face` on the head of its own that the staff drawn by `sprite` carries (`Face.rides_at`), wherever that is
## drawn, for the sheet's column `column`; one that floats beside its staff is left as it is.
static func carry_face(face: Face, sprite: Sprite2D, column: int) -> void:
	if face == null or face.rides_at <= 0.0 or sprite == null or sprite.texture == null:
		return
	face.body_offset = sprite.transform * ArtDetail.to_art(sprite.texture, tip_of(column, face.rides_at)) - face.anchor


## Its motion's step: what changed since the last one told it (a fall, a rise, a turn, a landing, an
## arrival, an animation broken off), then its springs.
func _step_motion(delta: float, down: bool, moving: bool, dir: Vector2) -> void:
	var column: int = _direction(dir)
	var turn: float = 0.0 if _column < 0 or column == _column else angle_difference(_column * TAU / DIRECTIONS, column * TAU / DIRECTIONS)
	var posed: bool = not dir.is_zero_approx()
	_home_left = maxf(_home_left - delta, 0.0)
	if down != _was_down:
		_was_down = down
		if down:
			# What was left of the way home (a strike broken off just before) goes on in the fall.
			turn -= _home_turn * _home_share() * _true if _home_left > 0.0 else 0.0
			_home_left = 0.0
			_fell_from = _sprite.position if _sprite != null else actor.hand_offset
			_marks.light_out(seen.place_seen(), _head_at())
		else:
			_relit_left = RELIT_TIME
			# From where it fell from, if it is not on the floor yet.
			_go_home(_fell_from - actor.hand_offset, 0.0)
			_marks.light_in(actor.hand_offset + _tip_from_grip(column))
		_motion.lie(down, turn)
	elif _posed and not posed and not down:
		_go_home(_posed_by, -turn)
	elif turn != 0.0 and not posed:
		_motion.turned(turn)
	_posed = posed
	if column != _column:
		_column = column
		_way = Vector2.from_angle(column * TAU / DIRECTIONS)
	var airborne: bool = seen.is_airborne()
	if _was_airborne and not airborne and not down:
		_motion.bumped(LANDED * (_way.y * _way.y - _way.x * _way.x))
	_was_airborne = airborne
	var at: Vector2 = actor.global_position
	if _stood_at.is_finite() and at.distance_squared_to(_stood_at) > ARRIVAL * ARRIVAL:
		_motion.bumped(ARRIVED * (_way.x * _way.x - _way.y * _way.y))
	_stood_at = at
	var easy: float = 1.0
	if posed:
		easy = EASY_CASTING
	if _easy != easy:
		_easy = move_toward(_easy, easy, EASY_RATE * delta)
	# (An animation that lands its point is true to it at once.)
	_true = _true_share() if posed else 1.0
	_motion.step(delta, _way, seen.velocity, minf(_easy, _true), moving, _is_weak(), seen.is_empty(), _phase())


## It goes home over FORM_OFF seconds from `offset` (px from its hand), turning back by `turn` (radians).
func _go_home(offset: Vector2, turn: float) -> void:
	_home_left = FORM_OFF
	_home_from = offset
	_home_turn = turn


## How much of the way home is left (1 to 0).
func _home_share() -> float:
	return smoothstep(0.0, FORM_OFF, _home_left)


## What is left of its motion while its animation strikes a point or has it in a form, whose swing and
## landing are true to the spell: none in a whole one.
func _true_share() -> float:
	var poses: StaffPoses = shown_poses()
	if poses == null:
		return 1.0
	return (1.0 - clampf(poses.staff_land(actor.id), 0.0, 1.0)) * (1.0 - clampf(poses.staff_form(actor.id), 0.0, 1.0))


func _is_weak() -> bool:
	var health: float = seen.health
	return health > 0.0 and health < seen.max_health * WEAK_AT


## The sprite's stretch, turn and bend: the animation's, the dash's and its motion's in one, each set only
## when it changed, so a hit's squash (Feel's, on top) is not written over.
func _place_shape(dir: Vector2) -> void:
	if _sprite == null:
		return
	var dashed: float = _dash_share
	var stretch: Vector2 = _motion.stretch(_way)
	if dir != Vector2.ZERO:
		stretch *= pose_scale(dir)
	var tilt: float = _motion.tilt
	var turn: float = _motion.roll + _motion.spin
	if dashed > 0.0:
		# (In a dash its look is the dash's alone.)
		stretch = stretch.lerp(_dash_shape, dashed)
		tilt *= 1.0 - dashed
		turn += _dash_lean() * dashed
	if stretch != _stretch:
		_stretch = stretch
		ArtDetail.fit(_sprite, stretch)
	var bend: float = tilt * BEND
	var upright: float = _way.y * _way.y
	turn += tilt - bend * upright
	if _home_left > 0.0:
		turn += _home_turn * _home_share() * _true
	turn += _nap.turn(_way, _faces_left)
	var dug: float = _dug()
	if dug > 0.0:
		# It drills into the ground foot first, its head up.
		turn += angle_difference(_way.angle(), -PI / 2.0) * dug
	if _sprite.rotation != turn:
		_sprite.rotation = turn
	bend *= upright * 2.0 - 1.0
	if _sprite.skew != bend:
		_sprite.skew = bend


## How far upright it stands (0 to 1): to go into the ground, or up out of a sheep's wool.
func _dug() -> float:
	return maxf(_wooled, smoothstep(0.0, UPRIGHT_BY, 1.0 - seen.fade_shown()) if seen.is_under() else 0.0)


## Its light: whole while it stands, going out as it falls, some of it back as a friend's hold goes on,
## and a flare as it is lit again. The face goes dark with it.
func _place_light(delta: float, down: bool) -> void:
	# One last step as it is whole again puts all of it back.
	_lit = down or not _nap.is_awake() or _motion.down_share > 0.0 or _relit_left > 0.0 or _guarded > 0.0 or _motion.empty > 0.0
	_relit_left = maxf(_relit_left - delta, 0.0)
	var progress: float = seen.revive_progress()
	if progress >= _held:
		_held = progress
	elif down:
		_held = move_toward(_held, progress, delta / HELD_OFF)
	elif _motion.down_share <= 0.0:
		_held = 0.0
	var fallen: float = _motion.down_share
	var dark: float = lerpf(1.0, lerpf(DARK, 1.0, _held * REVIVE_LIGHT), fallen)
	dark = lerpf(dark, minf(dark, 0.8), _motion.empty)
	dark = minf(dark, lerpf(1.0, NAP_DARK, _nap.sunk()))
	# (The flare comes up over RELIT_RISE, then goes.)
	var flare: float = _relit_left / RELIT_TIME * minf((RELIT_TIME - _relit_left) / RELIT_RISE, 1.0)
	var light: float = dark + RELIT * flare * (1.0 - fallen)
	var tint := Color(light, light, light, lerpf(1.0, INVULNERABLE_ALPHA, _guarded))
	if _sprite != null and _sprite.modulate != tint:
		_sprite.modulate = tint
	if _face != null and _face.modulate != tint:
		_face.modulate = tint


## Its eyes: narrow as a cast winds up, wide at a blow and then narrow, heavy while weak, shut while nobody
## is in it; its brows rest worried while weak.
func _step_face(delta: float, down: bool, dir: Vector2) -> void:
	_since_blow += delta
	if _face == null:
		return
	# Most frames: nothing asks anything of its eyes, and they are as they rest.
	if _lids == 1.0 and _eyes_rest and _nap.is_awake() and _since_blow >= HURT_TIME and dir == Vector2.ZERO and not _dash_look and not down and _motion.weak == 0.0 and _motion.empty == 0.0 and _motion.cough_left <= 0.0 and not seen.is_empty():
		return
	var open: float = 1.0 - (1.0 - LIDS_WEAK) * _motion.weak
	if _dash_look and _dash_age < DASH_SHUT:
		open = LIDS_SHUT
	elif _since_blow < START_TIME:
		open = LIDS_START
	elif _since_blow < HURT_TIME or _motion.cough_left > 0.0:
		open = LIDS_HURT
	elif seen.is_empty():
		open = LIDS_EMPTY
	elif dir != Vector2.ZERO and _is_winding():
		open = LIDS_WIND
	if _lids != open:
		# A start is a start: they open at once, and ease from there.
		_lids = LIDS_START if open == LIDS_START else move_toward(_lids, open, LIDS_RATE * delta)
	_face.asleep = _nap.is_shut()
	_face.lids = 1.0 if down else minf(_lids, _nap.lids()) if not _nap.is_awake() else _lids
	var resting: int = int(Face.Mood.WORRIED)
	if _motion.weak <= 0.5 and _motion.empty <= 0.5:
		resting = _shown_base.resting_mood if _shown_base != null else int(Face.Mood.NEUTRAL)
	_face.resting_mood = resting as Face.Mood
	_eyes_rest = _lids == 1.0 and _nap.is_awake() and not down and _motion.weak == 0.0 and _motion.empty == 0.0


func _is_winding() -> bool:
	return _spells_seen != null and _spells_seen.is_winding(actor.id, seen.staff_current)


## The loose ends of its wrap, tied behind the grip as it is drawn.
func _step_tassel(delta: float) -> void:
	if _tassel == null:
		return
	var share: float = 1.0 - _motion.down_share
	if _drawn_form.x > 0.0 or _form_left > 0.0:
		share *= 1.0 - clampf(maxf(_drawn_form.x, _form_left), 0.0, 1.0)
	if _guarded > 0.0:
		share *= _sprite.modulate.a
	_tassel.step(delta, _sprite.position - _way * KNOT, seen.velocity if not _dash_look else _dash_way * DASH_PACE, share)


## The head's middle as the staff was last drawn, from the feet.
func _head_at() -> Vector2:
	return _sprite.position + (_tip_from_grip(maxi(_column, 0)) * HEAD_AT).rotated(_sprite.rotation) if _sprite != null else actor.hand_offset


## Hears, as a view, what a staff's body answers: a blow, a cast leaving or not paid, a thing picked up,
## a fight won.
func _hear() -> void:
	if not ViewLater.hears(actor.damaged, _on_damaged):
		ViewLater.hear_at(actor.damaged, _on_damaged, _damaged_moment)
	var events := actor.events
	if events == null or ViewLater.hears(events.cast_left, _on_cast_left):
		return
	ViewLater.hear_at(events.cast_left, _on_cast_left, _cast_left_moment)
	ViewLater.hear(events.cast_fizzled, _on_cast_fizzled)
	ViewLater.hear(events.item_picked_up, _on_item_picked_up)
	ViewLater.hear(events.run_ended, _on_run_ended)


## Lies or stands at once, as the body does, with nothing left over.
func _settle() -> void:
	_resting = false
	_was_down = seen.is_downed()
	_motion.settle(_was_down)
	_fell_from = actor.hand_offset
	_stood_at = Vector2.INF
	_column = -1
	_posed_by = Vector2.ZERO
	_posed = false
	_home_left = 0.0
	_relit_left = 0.0
	_held = 0.0
	_form_left = 0.0
	_dash_look = false
	_dash_share = 0.0
	_was_airborne = seen.is_airborne()
	_guarded = 1.0 if seen.is_protected() and not _was_down else 0.0
	_lids = 1.0
	_lit = true
	_easy = 1.0
	if _marks != null:
		_marks.clear()


## The moment of a blow: the way it pushed, from the body that dealt it (zero for none, or its own).
func _damaged_moment(args: Array) -> Array:
	var by: int = args[0] as int
	if actor.actors == null or by == actor.id or by < 0:
		return [Vector2.ZERO]
	var dealer: Node2D = actor.actors.node_of(by) as Node2D
	return [Actor.place_of(dealer).direction_to(actor.place()) if dealer != null else Vector2.ZERO]


func _on_damaged(_by: int, amount: float, _element: StringName, push: Vector2) -> void:
	if amount <= 0.0:
		return
	_resting = false
	_since_blow = 0.0
	_motion.struck(push, _weight(amount), Vector2.from_angle(maxi(_column, 0) * TAU / DIRECTIONS))
	_marks.blow(-push)


## The moment of a cast leaving: its damage and the way it leaves; null (left out) for another's, and for
## one from a spot its body has left (`Spells.leaves_a_spot`: this staff does not cast it).
func _cast_left_moment(args: Array) -> Variant:
	if args[0] as int != actor.id:
		return null
	var spells: Node = actor.spells
	var cast: CompiledCast = spells.call(&"leaving_cast") as CompiledCast if spells != null and spells.has_method(&"leaving_cast") else null
	if cast == null or cast.group == null or (spells.has_method(&"leaves_a_spot") and bool(spells.call(&"leaves_a_spot"))):
		return null
	var element: StringName = cast.infusion_cards[0] if not cast.infusion_cards.is_empty() else &""
	return [cast.group.whole_damage(), actor.aim, spells.call(&"leaving_colours")[0], element]


func _on_cast_left(_caster: int, _staff: int, damage: float, way: Vector2, tint: Color, element: StringName) -> void:
	var weight: float = _weight(damage)
	_resting = false
	_motion.kicked(way, weight)
	if _time < _after_until:
		return
	_after_until = _time + AFTER_EVERY
	var kind: StaffMarks.Kind = AFTER.get(element, StaffMarks.Kind.RISE) as StaffMarks.Kind
	var at: Vector2 = _head_at()
	var origin: Vector2 = seen.place_seen()
	var colour: Color = tint if element != &"" else light_color()
	if kind == StaffMarks.Kind.RISE:
		_marks.throw(origin, at + SMOKES_AT, Vector2(0.0, -26.0), 1.8, 2 + roundi(2.0 * weight), kind, StaffMarks.SMOKE, 0.7, 2.5)
	if kind == StaffMarks.Kind.CRACKLE:
		# Bright, all round the head, where it stays.
		_marks.throw(origin, at, Vector2(0.0, -8.0), TAU, 3 + roundi(3.0 * weight), kind, colour.lerp(Color.WHITE, 0.5), 0.9, 2.5)
	else:
		_marks.throw(origin, at, Vector2(0.0, -34.0), 2.2, 2 + roundi(4.0 * weight), kind, colour, 0.85, 2.0)


func _on_cast_fizzled(caster: int, _staff: int) -> void:
	if caster != actor.id or seen.is_downed() or _motion.cough_left > 0.0:
		return
	_resting = false
	_motion.cough()
	_marks.cough(seen.place_seen(), _head_at())
	if _face != null:
		_face.show_mood(Face.Mood.WORRIED, PlayerMotion.COUGH_TIME)


func _on_item_picked_up(by: int, _kind: StringName, _id: StringName, _at: Vector2) -> void:
	if by != actor.id or _time < _took_until or seen.is_downed():
		return
	_resting = false
	_took_until = _time + TOOK_EVERY
	_motion.bumped(TOOK)
	if _face != null:
		_face.show_mood(Face.Mood.RAISED, BROW_LIFT)


func _on_run_ended(victory: bool) -> void:
	if not victory or seen.is_downed():
		return
	_resting = false
	_motion.cheer(_shown_base.face_style if _shown_base != null else 0)
	if _face != null:
		_face.show_mood(Face.Mood.RAISED, _motion.cheer_left)


## How hard a cast or a blow of `damage` moves it (LEAST_WEIGHT to 1).
static func _weight(damage: float) -> float:
	return clampf(damage / FULL_DAMAGE, LEAST_WEIGHT, 1.0)


## Where the drawn tip of the staff is, in the world: the staff's `tip` (`Actor.reach`) from the grip
## along the column the sprite shows, as it is placed, stretched and leaned (as last stepped). What an animation's
## `land` puts on the point its carrier strikes, and what the alignment checks measure
## (tests/gameplay/player/test_staff_alignment.gd, the screenshot `shot_staff_alignment`).
func tip_position() -> Vector2:
	if _sprite == null:
		return seen.muzzle_position()
	return _sprite.global_transform * ArtDetail.to_art(_sprite.texture, _tip_from_grip(_sprite.frame_coords.x))


## The tip from the grip in the sprite's own frame (before its stretch and lean): `reach` along
## column `column`.
func _tip_from_grip(column: int) -> Vector2:
	return tip_of(column, seen.reach())


## The tip from the grip of a staff `reach` long showing column `column` of its head sheet.
static func tip_of(column: int, reach: float) -> Vector2:
	return Vector2.RIGHT.rotated(column * TAU / DIRECTIONS) * reach


## The body at `at`, moved its animation's `land` of the way to where the drawn point that strikes
## (`StaffForms.contact`: the tip, the middle of the hammer head's striking end, the spear's point) lies on the point its carrier
## strikes (`Spells.poses().staff_land_point`, from the hand): a slam's hammer comes down on its impact
## whichever way it faces. A grown weapon reaches it by its longer haft, its body landing where a
## plain one's does (`StaffForms.weapon_tip`, `_drawn_longer`); a wizard's spear from a body that stays
## (`StaffPoses.staff_land_grip`). `at` as it is while its carrier strikes no point.
func _landed(at: Vector2) -> Vector2:
	_drawn_longer = Vector2.ZERO
	var poses: StaffPoses = actor.spells.view.poses if actor.spells != null else null
	var land: float = poses.staff_land(actor.id) if poses != null else 0.0
	if land <= 0.0:
		return at
	_drawn_form_id = poses.staff_form_id(actor.id)
	_drawn_form = Vector2(_form_amount(poses), _form_size(poses))
	var point: Vector2 = poses.staff_land_point(actor.id)
	var tip: Vector2 = _tip_from_grip(direction()) * pose_scale()
	var grip: Vector2 = poses.staff_land_grip(actor.id)
	var weapon: Vector2 = StaffForms.weapon_tip(point, poses.staff_land_plain(actor.id), _drawn_form_id, tip, _drawn_form, grip)
	_drawn_longer = StaffForms.drawn_tip(tip, weapon, land) - tip
	return StaffForms.landed_at(at, actor.hand_offset, land, point, _drawn_form_id, tip, weapon, _drawn_form, grip)


## Where the drawn point that strikes is, in the world: the tip (`tip_position`), or while the
## staff is in a form its point that strikes (`StaffForms.contact`: the middle of a hammer head's striking end,
## which comes down on the point it strikes; a spear's point). What an animation's `land` puts on the point its carrier strikes, and what the
## alignment checks measure (tests/gameplay/player/test_staff_alignment.gd).
func contact_position() -> Vector2:
	if _sprite == null:
		return tip_position()
	var tip: Vector2 = _tip_from_grip(_sprite.frame_coords.x) * _sprite_stretch()
	return tip_position() + (StaffForms.weapon_contact(_drawn_form_id, tip, tip + _drawn_longer, _drawn_form) - tip).rotated(_sprite.global_rotation)


## How far (0 to 1) the staff is in its form now: its animation's `form` channel, none while it plays
## none (or it is down).
func _form_amount(poses: StaffPoses, dir: Vector2 = UNREAD) -> float:
	if poses == null:
		return 0.0
	if dir == UNREAD:
		dir = pose_dir()
	return poses.staff_form(actor.id) if not dir.is_zero_approx() else 0.0


## The form on the staff while its animation turns it into one (`StaffForms`): on the drawn tip (the
## column's, as the sprite is stretched and leaned), as far turned and as big as the animation's
## spell says, a hammer smushed while the staff is squashed, in its glow's colour. `dir` as for
## `pose_offset`.
func _place_form(delta: float, dir: Vector2 = UNREAD) -> void:
	if _forms == null:
		return
	var poses: StaffPoses = actor.spells.view.poses if actor.spells != null else null
	var amount: float = _form_amount(poses, dir)
	_drawn_form_id = poses.staff_form_id(actor.id) if poses != null else &""
	_drawn_form = Vector2(amount, _form_size(poses))
	if amount <= 0.0:
		_let_form_go(delta)
		return
	_form_left = amount
	_form_drawn = _staff_drawn()
	_forms.transform = Transform2D.IDENTITY
	# On the drawn tip as the staff is stretched, squashed and leaned, its weapon as long as it lands
	# (`_landed`: a grown one's longer haft).
	var tip: Vector2 = _tip_from_grip(_direction(dir)) * _sprite_stretch() + _drawn_longer
	var tint: Color = poses.staff_glow_tint(actor.id)
	var colour: Color = light_color() if tint.is_equal_approx(Color.WHITE) else Color(tint.r, tint.g, tint.b, 1.0)
	# Its head smushes while the staff is squashed as it lands (a negative stretch with `land`: a
	# slam's landing), not by a crouch while it is raised.
	var squash: float = maxf(-poses.staff_stretch(actor.id), 0.0) * poses.staff_land(actor.id)
	# A flail's head whirls out to the point its carrier strikes (`StaffForm.reach`).
	_forms.reach_to(actor.hand_offset + poses.staff_land_point(actor.id))
	_forms.show_form(_drawn_form_id, _sprite, tip, amount, _drawn_form.y, squash, colour, poses.staff_glow(actor.id), poses.staff_infusions(actor.id))


## Its animation is over: a form that was still on it (broken off: a dash, a down) falls back into the
## staff over FORM_OFF seconds, going where the staff goes.
func _let_form_go(delta: float) -> void:
	_form_left = maxf(_form_left - delta / FORM_OFF, 0.0)
	if _form_left <= 0.0:
		_forms.hide_form()
		_forms.transform = Transform2D.IDENTITY
		return
	_forms.transform = _staff_drawn() * _form_drawn.affine_inverse()
	_forms.fade(_form_left)


## Where the staff is drawn and the way it points.
func _staff_drawn() -> Transform2D:
	return Transform2D(_sprite.frame_coords.x * TAU / DIRECTIONS + _sprite.rotation, _sprite.position)


## How big its form is drawn now: as many times its size as its cards grew the spell, at least 1.
func hammer_size() -> float:
	return _form_size(actor.spells.view.poses if actor.spells != null else null)


func _form_size(poses: StaffPoses) -> float:
	return maxf(poses.staff_grown(actor.id) if poses != null else 1.0, 1.0)


## The node of the form `form` (made now if it was not), for tests (null without a sprite).
func form_node(form: StringName) -> StaffForm:
	return _forms.node_of(form) if _forms != null else null


## The hammer's node, for tests (null without a sprite).
func hammer_node() -> Node2D:
	return form_node(&"hammer")


## The size of the square the hammer is drawn in (`StaffHammer.extent`; for tests): HAMMER_EXTENT
## each way times this.
func hammer_extent() -> float:
	var hammer: StaffHammer = form_node(&"hammer") as StaffHammer
	return hammer.extent() if hammer != null else 1.0


## Show or hide the invulnerable look when the state changes; while it shows, the closing ring is
## redrawn every step.
func _update_invulnerable_look(delta: float, down: bool) -> void:
	var now: bool = seen.is_protected() and not down
	if not now and not _invulnerable_look and _guarded <= 0.0:
		return
	_invulnerable_look = now
	_guarded = move_toward(_guarded, 1.0 if now else 0.0, delta / GUARD_EASE)
	queue_redraw()


## The way of the move in progress (unit length).
func _dash_direction() -> Vector2:
	# (Kept after the move ends, while its look goes.)
	if seen.is_moving() and not seen.move_direction().is_zero_approx():
		_dash_way = seen.move_direction()
	return _dash_way


## The sprite scale of a dash, along the dominant axis of it: ducked as it starts, then stretched.
func _dash_scale() -> Vector2:
	var way: Vector2 = _dash_direction()
	var scale_now: Vector2 = DASH_DUCK.lerp(DASH_STRETCH, smoothstep(DASH_ON, DASH_ON + DASH_OUT, _dash_age))
	if absf(way.x) >= absf(way.y):
		return scale_now
	return Vector2(scale_now.y, scale_now.x)


## Lean in radians, into the dash.
func _dash_lean() -> float:
	return clampf(_dash_direction().x, -1.0, 1.0) * DASH_LEAN


## The dash look goes on or off (its stretch and its ghosts ease: `_dash_share`); as it ends the staff
## squashes on its stop and springs back.
func _apply_dash_look(dashing: bool) -> void:
	if _dash_look and not dashing and not seen.is_downed():
		var way: Vector2 = _dash_direction()
		var along: float = way.dot(_way)
		_motion.bumped(DASH_SETTLE * (2.0 * along * along - 1.0))
		_marks.ring(seen.place_seen())
	elif dashing and not _dash_look:
		# One dash right after another goes on from the stretch it has: no second duck.
		_dash_age = 0.0 if _dash_share <= 0.0 else DASH_ON + DASH_OUT
		if _dash_share <= 0.0:
			_dash_shape = Vector2.ONE
	_dash_look = dashing


## Put the dash ghosts where the staff was (`_trail`), stretched and leaned like it, or hide them.
func _pose_ghosts() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	if _ghosts.is_empty():
		if not _dash_look:
			return
		_make_ghosts()
	_ghosts_shown = _dash_look or _dash_share > 0.0
	if _ghosts_shown:
		var light: Color = ProjectilesScript.ramp_light(actor.ramp)
		for worn: ShaderMaterial in _ghosts_wear:
			worn.set_shader_parameter(&"turns_to", light)
			# They come together as it starts, and fall apart once it is over.
			worn.set_shader_parameter(&"stands", _dash_share)
	for i in _ghosts.size():
		var ghost: Sprite2D = _ghosts[i]
		ghost.visible = _ghosts_shown
		if not ghost.visible:
			continue
		ghost.texture = _store.whole if _store != null and _store.whole != null else _sprite.texture
		ghost.region_rect = Rect2(Vector2(GHOST_MARK * i if _ghosts_wear.size() == 1 else 0.0, 0.0), _sprite.texture.get_size())
		ghost.hframes = _sprite.hframes
		ghost.vframes = _sprite.vframes
		ghost.frame = _sprite.frame
		ghost.offset = _sprite.offset
		ghost.centered = _sprite.centered
		ghost.position = _sprite.position + _trail[i] - actor.global_position
		ghost.scale = _sprite.scale
		ghost.rotation = _sprite.rotation


## The ghost sprites, drawn under the staff's own sprite.
func _make_ghosts() -> void:
	var marked: bool = ghosts_marked()
	for i in 1 if marked else GHOST_DISSOLVE.size():
		var worn := ShaderMaterial.new()
		worn.shader = GHOST_SHADER
		worn.set_shader_parameter(&"dissolves", PackedFloat32Array(GHOST_DISSOLVE))
		worn.set_shader_parameter(&"sprite_glow", GHOST_GLOW)
		worn.set_shader_parameter(&"which", -1.0 if marked else float(i))
		_ghosts_wear.append(worn)
	for i in GHOST_DISSOLVE.size():
		var ghost := Sprite2D.new()
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.material = _ghosts_wear[mini(i, _ghosts_wear.size() - 1)]
		ghost.region_enabled = true
		actor.add_child(ghost)
		# Under the staff: before its sprite among the actor's children.
		actor.move_child(ghost, _sprite.get_index())
		_ghosts.append(ghost)


## Whether a shader reads where a region begins to a fraction of a texel: the web's renderer hands it as it is, the
## desktop's rounds it.
static func ghosts_marked() -> bool:
	return RenderingServer.get_rendering_device() == null


## Note where the staff is every GHOST_INTERVAL of the dash (shifts 3 values).
func _tick_trail(delta: float) -> void:
	_trail_timer -= delta
	if _trail_timer > 0.0:
		return
	_trail_timer = GHOST_INTERVAL
	for i in range(_trail.size() - 1, 0, -1):
		_trail[i] = _trail[i - 1]
	_trail[0] = actor.global_position


## A soft shadow on the floor under the staff, below the sprite.
func _draw_shadow() -> void:
	_shadow.draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.4))
	_shadow.draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
	_shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The aim reticle (a chevron in the ramp's colour with an outline) and the protect ring, or the
## revive ring while down. No arrays are made: lines only.
func _draw() -> void:
	if actor == null:
		return
	var fallen: float = _motion.down_share
	# Each fades by how far it is down, so the one goes as the other comes.
	if fallen > 0.0:
		_draw_revive_ring(fallen)
	_draw_invulnerable_ring()
	if fallen >= 1.0 or seen.aim == Vector2.ZERO:
		return
	_draw_reticle((1.0 - fallen) * (1.0 - _wooled) * (seen.fade_shown() if seen.is_under() else 1.0))


## The aim reticle: a chevron at the art's detail (`reticle_shape`) with its tip on the line of the
## shot, in the ramp's light over its base, the Outline round it.
func _draw_reticle(shown: float) -> void:
	var aim: Vector2 = seen.aim
	var shape: PixelShape = reticle_shape(aim)
	var pixel: float = 1.0 / ArtDetail.DETAIL
	_reticle_tones[PixelShape.LIGHT] = light_color()
	_reticle_tones[PixelShape.BASE] = ProjectilesScript.ramp_color(actor.ramp)
	_reticle_tones[PixelShape.SHADOW] = PixelShape.shadow_of(_reticle_tones[PixelShape.BASE])
	_reticle_tones[0] = OUTLINE_COLOR
	for tone in _reticle_tones.size():
		_reticle_tones[tone].a = shown
	# Its corner snapped to the art pixel in the world, not under the body, so it never stands
	# between two.
	var middle: Vector2 = reticle_position() - aim * (RETICLE_SIZE * 0.5)
	var corner: Vector2 = middle - Vector2(shape.width, shape.height) * (pixel * 0.5)
	shape.draw_at(self, (corner / pixel).round() * pixel - actor.global_position, _reticle_tones, pixel)


## The reticle's chevron pointing nearest `aim` (baked the first time).
static func reticle_shape(aim: Vector2) -> PixelShape:
	if _chevrons.is_empty():
		var art: float = float(ArtDetail.DETAIL)
		_chevrons = PixelShape.arrows(RETICLE_SIZE * art, RETICLE_SIZE * art, RETICLE_SIZE * art - RETICLE_ARM, RETICLE_WAYS)
	return _chevrons[PixelShape.way_index(aim, RETICLE_WAYS)]


## A ring round the body that closes as the protected time runs out.
func _draw_invulnerable_ring() -> void:
	if _guarded <= 0.0:
		return
	var left: float = clampf(seen.protect_left() / INVULNERABLE_TIME, 0.0, 1.0)
	var centre: Vector2 = Vector2(0.0, -INVULNERABLE_RING_HEIGHT)
	var end: float = -PI * 0.5 + TAU * left
	draw_arc(centre, INVULNERABLE_RING_RADIUS, -PI * 0.5, end, 24, Color(OUTLINE_COLOR, _guarded), 4.0)
	draw_arc(centre, INVULNERABLE_RING_RADIUS, -PI * 0.5, end, 24, Color(light_color(), _guarded), 2.0)


## The revive ring over a downed staff: a dark ring with an arc that sweeps round clockwise from
## the top as the hold goes on, so the progress reads from the length, not the colour. A small
## cross in the middle marks it as a revive.
func _draw_revive_ring(shown: float) -> void:
	var centre := Vector2(0.0, -REVIVE_RING_HEIGHT)
	var outline := Color(OUTLINE_COLOR, shown)
	var cross := Color(Color.WHITE, shown)
	draw_arc(centre, REVIVE_RING_RADIUS, 0.0, TAU, 24, outline, 4.0)
	draw_arc(centre, REVIVE_RING_RADIUS, 0.0, TAU, 24, Color(REVIVE_RING_BACK, shown), 2.0)
	if _held > 0.0:
		draw_arc(centre, REVIVE_RING_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _held, 24, Color(light_color(), shown), 2.0)
	draw_line(centre + Vector2(-2, 0), centre + Vector2(2, 0), outline, 3.0)
	draw_line(centre + Vector2(0, -2), centre + Vector2(0, 2), outline, 3.0)
	draw_line(centre + Vector2(-2, 0), centre + Vector2(2, 0), cross, 1.0)
	draw_line(centre + Vector2(0, -2), centre + Vector2(0, 2), cross, 1.0)
