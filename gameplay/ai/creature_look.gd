class_name CreatureLook
extends ActorLook
## How a creature looks (actors G6, docs/milestones/M2-actors.md, "The components"): the poses
## and the flash of an enemy actor (content/enemies/ember_imp/ember_imp.tscn). It
## reads the actor and the AI driving it and draws; it changes nothing the game plays by. All of
## an enemy's drawing is here, none in the AI (a straight port of what ai.gd drew before G6).
##
## It draws with two nodes of the actor's scene: `sprite` (the body, named "Sprite": Feel and
## Entities find it by that name) and `animation` (the idle animation). Left empty, each is the
## actor's child of that name ("Sprite", "AnimationPlayer"); neither is required.
##
## Telegraph: while the AI driving the actor winds up (`AIController.is_telegraphing`: an enemy's
## cast winding up), the sprite flashes (`modulate`), brighter for the last part. The lane along
## the aim is the cast card's `wind_cue`, which Feel plays (`lane` cue part; docs/milestones/
## cast-timing.md, T6b). An actor driven by a seat (possess, G9) shows none: a human casts when
## they like.
##
## Poses: with `windup_texture` set (a strip of 32 px frames), the sprite shows it from the start
## of the windup and flips between its frames faster and faster (WINDUP_FLASHES), and goes
## brighter still for the last stretch (TELEGRAPH_LAST_FROM). With `hurt_texture` set, a hit on
## the actor (its `Actor.damaged`, sent with each `damage_dealt` naming it; a burn tick that does
## not kill sends none, so a burning enemy does not flinch twice a second) shows it for HURT_TIME
## seconds, over the windup too. A hit never cancels the windup: the shot still comes, so the
## telegraph stays honest (knockback and Feel's flash and squash are Combat's and Feel's). The
## animation is paused while a pose other than the idle shows.
##
## Hop (living staffs H5, docs/milestones/M2-living-staffs.md, "The strays"): a stray moves on its
## tip, so while it walks (faster than HOP_SPEED) the sprite hops HOP_HEIGHT px HOP_RATE times a
## second, and while it stands it bobs HOP_IDLE px; players float, so the two sides read apart by
## motion alone. The hop is the sprite's `offset` only (the telegraph and the hurt circle stay).
## The actor's `Face` (its child of that kind, stepped after this look) is told the same lift
## (`Face.body_offset`), so its eyes and brows trail the hop.
##
## Poses from states and layered bodies (boss plan OB8, docs/milestones/boss-old-broom.md, "Poses and
## layered bodies"): every step it reads what the body is doing (`BodyPose`: TRANSITION through a
## boss's phase change (its AI's TRANSITION), WALL as its own move meets a wall, HURT, WINDUP while
## it telegraphs, MOVE while its own move carries it, CAST while its staff animation plays, else
## IDLE), from states the game already has, so the pose is the same on every machine; only a layered
## body reads it. A layered body is drawn in parts, the `BodyPart`s under its `Sprite` (which shows
## no art then: the strips and a phase's body sprite are a body of one sprite's): each
## step every part is drawn by that pose and motion (its lean, lag, swish, squash, sway, wall squash,
## shudder and pose frames), at `full_speed` px/s whole; the part that `carries_face` takes the
## actor's `Face` with it. A layered body's lift (the hop or the bob) moves its `Sprite`, and with it
## every part. `hops` false: it never hops, only bobs (a body that hovers);
## `planted`: neither, and no shadow (a body stuck in the ground). One whose manner `lies` flies lying down
## (`StaffFlight`) and turns about its grip besides.
##
## A living staff's motion (docs/milestones/enemy-looks.md): with a `manner` (`StaffManner`, content/
## enemies/manners/) the whole body, one sprite or layered, stands on its tip and leans, bends, squashes
## and slides about it (`StaffMotion`): it sways and breathes standing, leans and squashes from hop to
## hop, rears back and crouches as it winds up, whips into its aim and recoils as its cast leaves, is
## knocked over the way a hit went, reels while it is dazed and springs up as it has come in. The face
## goes with it. Its loose parts are `StaffPart`s. Its wind-up brightens it smoothly in its face's glow,
## pulsing faster toward the cast, and fades once it is over. With none it is as it was before: a hop,
## a bob and a flash. As it dies a body of one sprite breaks into `StaffManner.pieces` (Feel reads its
## sprite's meta BREAKS).
##
## A staff stands far over its hurt circle and its hand, so its look tells its body's view row how tall it
## is drawn (`BodyView.drawn_tall`: the daze's sparks and the damage numbers go by it), and of one TALL or
## more the wind-up is drawn at its head (`cast_rise`), where its cast starts still being its hand.
##
## Phases (enemy AI AI7): a boss's phase look (`PhaseLook`) brings its body sprite, its parts' art by
## name (`parts`) and motes that follow the body (`motes`, from the part `motes_on`: a node it adds
## there, `MoteSource.put` with `follow`; a later phase's replace them, none keeps them). After a
## snapshot (`sync`) the look shows the phase the body is in.
##
## Nothing here allocates per frame, and a step sets nothing on the nodes that did not change:
## the sprite's pose only when it changes, the hop's lift only when it moves a whole pixel
## (performance pass, 2026-10-28).

enum Pose { IDLE, WINDUP, HURT }

## `sprite` modulate while the telegraph shows, and for its last part.
const TELEGRAPH_COLOR: Color = Color(1.6, 1.3, 1.3)
const TELEGRAPH_COLOR_LAST: Color = Color(2.0, 1.8, 1.5)
## Where the last part of the windup starts (0..1 progress): from here the sprite is drawn in
## TELEGRAPH_COLOR_LAST and holds its bright frame instead of flipping.
const TELEGRAPH_LAST_FROM: float = 0.8
## Windup frame flips before the last part: frame = floor(progress² × this) mod frames, so it
## starts slow and speeds up, to about 5 bright-dark cycles a second at most.
const WINDUP_FLASHES: float = 5.0
## Seconds the hurt pose shows after a hit.
const HURT_TIME: float = 0.25
## A body pressed flat by a heavy blow (`pressed`): the seconds it springs up in, and how much lower and wider it is, flat.
const PRESS_SPRINGS: float = 0.42
const PRESS_FLAT: float = 0.68
const PRESS_WIDE: float = 0.55
## The hop: pixels high, hops a second, the speed (px/s) from which it hops, and the bob standing.
const HOP_HEIGHT: float = 3.0
const HOP_RATE: float = StaffMotion.HOP_RATE
const HOP_SPEED: float = 5.0
const HOP_IDLE: float = 1.0

## The meta of a body's sprite that says how many pieces it breaks into as it dies (gameplay/feel/feel_hits.gd).
const BREAKS: StringName = &"breaks"
## With a manner: how much brighter than its art the body is wound up, in white and in its face's glow
## besides; the pulses of its brightness, by the square of the wind-up, and how deep they go; how fast
## the brightness fades once it is over (shares a second).
const GLOW_WHITE: float = 0.35
const GLOW_TINT: float = 0.75
const GLOW_PULSES: float = 5.0
const GLOW_DEPTH: float = 0.25
const GLOW_FADE: float = 12.0
## How brightly a wind-up starts and ends: at its dimmest as bright as the flash of a look with no manner.
const GLOW_FROM: float = 0.9
const GLOW_TO: float = 1.2
## A wind-up that would have come this far by now let its cast go as it ended; one that ends sooner was
## broken.
const LEFT_FROM: float = 0.98
## A cast pressed longer than this before it is seen (s) left while the body was off the screen.
const LONG_AGO: float = 0.1
## The status that holds a body (gameplay/combat): its motion waits.
const FREEZE: StringName = &"freeze"
## The status that puts its flame low (`FlamePart.drowns`).
const SOAK: StringName = &"soak"
## How much of its cast's staff animation's stretch a body with a manner takes (its own crouch and spring
## are the rest).
const POSE_STRETCH: float = 0.5
## How much lower a body stands halfway through lifting what it holds before it (a share of its height).
const STOOP: float = 0.13
## A staff drawn at least this tall (px over its feet) winds up at its head, not at its hand.
const TALL: float = 40.0
## How hard it is squashed as it lands from its jump (its height's share a second).
const LAND_SQUASH: float = 2.4
## Whether it is frozen or dazed is asked every so many steps.
const ASKS_EVERY: int = 4
## A stance's mood is asked for again every step, and holds this long past the last (s).
const MOOD_FOR: float = 0.1
## How far it has got up from lying in wait as its face begins to show (a share).
const FACE_FROM: float = 0.55

## Optional poses for the sprite: strips of square frames (width / height frames).
@export var windup_texture: Texture2D = null
@export var hurt_texture: Texture2D = null
## The nodes it draws with (see the class doc); empty: the actor's child of that name.
@export var sprite: Sprite2D = null
@export var animation: AnimationPlayer = null
## The speed (px/s) at which a layered body's parts move whole (a part's lean, lag, swish, squash).
@export var full_speed: float = 120.0
## False: it never hops, only bobs, walking or standing (a body that hovers).
@export var hops: bool = true
## True: it is planted in the ground (a Fallen Staff, graveyard GY7): it neither hops nor bobs, and
## no shadow is cast under it, as its art stands in its own earth; its cast's staff animation glows and
## sets its mood but neither pushes nor stretches it.
@export var planted: bool = false
## How brightly its wind-up shows on its art (a share of every body's), so pale art keeps its colours.
@export_range(0.0, 1.0, 0.05) var glows: float = 1.0
## How high it jumps as a cast leaves (px over its shadow; 0: not), for how long (s), and the cue played where it
## comes down, `lands_ahead` px along its aim. Drawn only: it can be hit all the while.
@export var leaps: float = 0.0
@export var leap_time: float = 0.3
@export var lands_cue: StringName = &""
@export var lands_ahead: float = 0.0
## Where it winds up, px from its feet (zero: at its head, a body TALL enough).
@export var winds_at: Vector2 = Vector2.ZERO
## How it carries itself (see the class doc; null: stiff).
@export var manner: StaffManner = null
## The part of a layered body its manner moves, with all it holds (null: the whole `sprite`); what else
## hangs from the sprite stays where the body stands (the Pallbearer's slab, which stops shots where it is
## drawn). It stoops as what the body holds before it goes down or comes up (`FrontGuard`).
@export var carried: BodyPart = null
## True: a hit does not shake a layered body out of its wind-up's pose (a heavy body: under steady fire it
## would hardly show one).
@export var steady: bool = false
## True: its casts' staff animations neither stretch nor squash it (a tall, stiff body, whose gestures show its
## wind-ups).
@export var stiff: bool = false
## What a layered body does as it winds up each kind of cast (`BodyGesture`, by the staff's wind-up cue).
@export var gestures: Array[BodyGesture] = []
## How it holds what it carries before it (`FrontGuard`) while that is up and it does nothing else: levelled at whom it
## aims at, so it is seen where it stops shots (null: as it stands). `begins_wound`, and with no `follows`.
@export var guards_by: BodyGesture = null
## How the whole of a body with a manner stands in its moments, a loose one's too (`StaffStance`): as it winds up, runs or
## is open after an attack.
@export var stances: Array[StaffStance] = []
## What a layered body does of its own accord between its casts (null: it stands).
@export var acts: BodyActs = null
## The cue as it gets up from lying in wait (`BodyView.is_lying`; empty: none), at its feet. What it lies as and
## what it is are its `MomentPart`s; its face comes last.
@export var wake_cue: StringName = &""
## The cue a hit on it shows (content/cues; empty: none), at the part it flies from (null: its middle), the way
## the hit went: stuffing out of a torn pad. The cue says how often (`CueBase.every`).
@export var hurt_cue: StringName = &""
@export var hurt_from: BodyPart = null

var _idle_texture: Texture2D = null
## The body sprite as the scene made it (a snapshot's phase is shown from it again).
var _scene_texture: Texture2D = null
var _idle_hframes: int = 1
## Seconds the hurt pose still shows.
var _hurt_left: float = 0.0
## The pose now on the sprite.
var _pose: Pose = Pose.IDLE
## True while the telegraph (and the flash) is up.
var _showing: bool = false
## Whether its gesture's strike has been told, and how often its wind-up was (`_throw_up`).
var _threw: bool = false
var _worked: int = 0
## Where its last strike landed, and the cue as it comes free of there.
var _struck_at: Vector2 = Vector2.ZERO
var _frees: StringName = &""
## The actor's Face (null without one), the sprite's own offset, and the time hopped.
var _face: Face = null
var _sprite_offset: Vector2 = Vector2.ZERO
var _hop_time: float = 0.0
var _lift: Vector2 = Vector2.ZERO
## What the body is doing (OB8), its layered body's parts (empty: one sprite), the part the face
## rides and the inverse of its rest in the actor's frame, and the sprite's own place.
var _body: BodyPose = BodyPose.new()
var _parts: Array[BodyPart] = []
var _face_part: BodyPart = null
var _face_rest: Transform2D = Transform2D.IDENTITY
var _sprite_position: Vector2 = Vector2.ZERO
## Seconds since a heavy blow pressed it flat (INF: none did). Its body is held meanwhile, and its look with it
## (`HitStop.crush`), so it is flat as long as the blow lies on it, then springs up over PRESS_SPRINGS.
var _pressed_since: float = INF
## The parts' art as the scene made it (by part), for a snapshot's phase to be shown again, and the
## node giving off the phase's motes (null for none).
var _part_art: Dictionary = {}
var _phase_motes: Node2D = null
## What the body does through the change into its phase (`PhaseLook.change`; null: nothing of its own), how
## long that lasts and how far into it it is (s).
var _change: BodyGesture = null
## Whether it stood as one of two halves, and how many of its gesture's beats are gone by (`BodyGesture.beats`).
var _parted: bool = false
var _beaten: int = 0
var _change_seconds: float = 0.0
var _change_into: float = 0.0
## The way what the phase brings comes from (none: nothing is brought).
var _change_way: Vector2 = Vector2.ZERO
## Where it looks through that change (`PhaseLook.glances`; as ways: the props found as it began), and whether till
## the gesture ends a hit opened the eyes that it shuts.
var _glances: Array[LookGlance] = []
var _glance_ways: PackedVector2Array = PackedVector2Array()
var _woken: bool = false
## How long eyes that a gesture shuts stay shut whatever hits it (a share of it): long enough to be seen.
const SHUT_FOR: float = 0.4
## True for a layered body (`_parts` not empty, set at setup), and the texture whose detail
## (`ArtDetail.of`) the hop's offset was last scaled by, and that detail.
var _layered: bool = false
## True when a part shows the wind-up itself (`BodyPart.shows_windup`): the body is not flashed.
var _own_windup: bool = false
## True when its parts are all loose ones of a body with a motion (`StaffPart`, and what it holds before
## it, `TurnedPart`): they follow that alone, so no pose is read for them.
var _loose: bool = false
## Its loose parts that do more than swing, and the springs of those that swing, one row each.
var _movers: Array[StaffPart] = []
var _springs: StaffSprings = null
var _swinging: int = 0
## Whether it has a flame that water puts low.
var _drowns: bool = false
## What it holds out before it (`TurnedPart`s): drawn where it stands every step, a waiting one's too.
var _held: Array[TurnedPart] = []
var _detail_of: Texture2D = null
var _detail: float = 1.0
## Its motion (null: no `manner`), how brightly its wind-up shows (eased), and whether it was coming in
## at the last step.
var _motion: StaffMotion = null
var _glow_shown: float = 0.0
## In the air of its jump (`leaps`).
var _leaping: bool = false
var _arriving: bool = false
## Whether it lay in wait at the last step, and how much of its face shows.
var _lay: bool = false
var _face_shows: float = 1.0
## Its stances as they show now (null: it has none).
var _stance: StancePlayer = null
var _stretched: Vector2 = Vector2.ONE
var _turned: float = 0.0
var _skewed: float = 0.0
## How it walks, in steps of its own (null: it hops along; `StaffManner.stride`).
var _stride: StaffStride = null
## What `_motion` moves, its place at rest in the body's frame, and where the node it hangs from stands there.
var _moved: Sprite2D = null
var _moved_rest: Vector2 = Vector2.ZERO
var _moved_from: Vector2 = Vector2.ZERO
## Its head at rest from the tip it stands on (halfway from its eyes to its top: over the eyes, INF for
## a body not TALL), that tip, and how the body stands about it now.
var _head: Vector2 = Vector2.INF
## The heads of its parts (`HeadPart`): its wind-up is drawn at the one that casts.
var _heads: Array[HeadPart] = []
var _tip: Vector2 = Vector2.ZERO
var _stands: Transform2D = Transform2D.IDENTITY
## Whether a cast was pressed and has not left yet, and how far its wind-up was last seen (below 0: none).
var _pressed: bool = false
var _wound: float = -1.0
## How much further the wind-up comes a second, as last seen.
var _wind_pace: float = 0.0
## Whether what it does may be stepped every other step while its motion is slow.
var _waits: bool = false
## Steps until it asks again whether it is dazed (ASKS_EVERY), what it was told, and the seconds a slow
## body has not been stepped for yet.
var _ask_in: int = 0
var _dazed: bool = false
var _owed: float = 0.0
## What it does of its own accord (null: nothing), and the partner it hears.
var _acting: ActPlayer = null
var _beside: Actor = null


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if planted:
		actor.add_to_group(LightSpot.NO_SHADOW)
	if sprite == null:
		sprite = actor.get_node_or_null(^"Sprite") as Sprite2D
	if animation == null:
		animation = actor.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	if sprite != null:
		_idle_texture = sprite.texture
		_scene_texture = sprite.texture
		_idle_hframes = sprite.hframes
		_sprite_offset = sprite.offset
		_sprite_position = sprite.position
		_parts.clear()
		BodyPart.parts_of(sprite, _parts)
		# At its art's size in the world (a body drawn at 2x detail at half: ArtDetail); the
		# textures it swaps to are its own kind's, drawn as finely.
		ArtDetail.fit(sprite)
	for child in actor.get_children():
		if child is Face:
			_face = child as Face
			break
	for part in _parts:
		part.take_rest()
		_part_art[part] = part.texture
		if part.carries_face and _face_part == null:
			_face_part = part
		_own_windup = _own_windup or part.shows_windup()
	_layered = not _parts.is_empty()
	if _face_part != null:
		_face_rest = _in_actor(_face_part).affine_inverse()
	if manner != null and sprite != null:
		_set_motion()
		_measure()
	_put_on_page()
	if acts != null and _layered and _acting == null:
		_acting = ActPlayer.new(acts)
	_loose = _layered and _motion != null and _parts.all(func(part: BodyPart) -> bool: return part is StaffPart or part is TurnedPart)
	_held.clear()
	_heads.clear()
	for part in _parts:
		if part is HeadPart:
			_heads.append(part as HeadPart)
		if part is TurnedPart:
			_held.append(part as TurnedPart)
	if not _heads.is_empty():
		actor.take_drawn(seen.drawn_tall, self)
	if _loose and _springs == null:
		_springs = StaffSprings.new()
		for part in _parts:
			var loose := part as StaffPart
			if loose == null:
				continue
			if loose.moves_by_itself():
				_movers.append(loose)
				_drowns = _drowns or (loose is FlamePart and (loose as FlamePart).drowns > 0.0)
			if loose.swings():
				loose.swing_in(_springs)
				_swinging += 1
	# Connected once, on its own actor (not the bus, where a listener per enemy was called for
	# every hit on anyone).
	if not ViewLater.hears(actor.damaged, _on_damaged):
		ViewLater.hear_at(actor.damaged, _on_damaged, _damaged_moment)
	if _motion != null and actor.caster != null and not ViewLater.hears(actor.caster.cast_done, _on_cast_done):
		ViewLater.hear(actor.caster.cast_done, _on_cast_done)
	# A boss's phase may bring another body sprite (enemy AI AI7).
	if actor.phases != null and not ViewLater.hears(actor.phases.started, _on_phase_started):
		ViewLater.hear(actor.phases.started, _on_phase_started)


## Its motion, made once.
func _set_motion() -> void:
	if _motion == null:
		_motion = StaffMotion.new(manner)
		_stride = StaffStride.new(manner) if manner.stride > 0.0 else null
		_stance = StancePlayer.new(stances) if not stances.is_empty() else null
		_body.motion = _motion
		_moved = sprite
		_moved_rest = _sprite_position
		if carried != null:
			_moved = carried
			_moved_from = _sprite_position
			_moved_rest = _sprite_position + carried.rest_position
	if not _layered:
		sprite.set_meta(BREAKS, manner.pieces)


## How tall it is drawn and where its head is, once, from its art as the scene stands it (its loose parts
## at rest).
func _measure() -> void:
	var tall: float = maxf(-BodyPart.reach_of(sprite, sprite.get_transform(), -1.0), 0.0)
	_tip = Vector2(_moved_rest.x, 0.0)
	_stands = Transform2D(0.0, _tip)
	if _face != null and tall >= TALL:
		var eyes: Vector2 = _face.position + _face.anchor + _face.middle_drawn()
		_head = (winds_at if winds_at != Vector2.ZERO else Vector2(eyes.x, (eyes.y - tall) * 0.5)) - _tip
	actor.take_drawn(tall, self if _head.is_finite() else null)


## From its hand to its head as it leans now.
func cast_rise() -> Vector2:
	var caster: HeadPart = null
	for head in _heads:
		if head.casting() > (caster.casting() if caster != null else 0.0):
			caster = head
	if caster != null:
		return caster.to_global(caster.middle()) - actor.global_position - actor.hand_offset
	if _face_part is BowedPart:
		# (It bends far and turns round: where its head hangs now.)
		return _face_part.to_global(_face_part.offset) - actor.global_position - actor.hand_offset
	return (_stands * _head) * seen.size - actor.hand_offset if _head.is_finite() else Vector2.ZERO


## A body of one sprite wearing the shared face puts its art and its face's sheets on one page, its
## kind's (`TexturePage`; in play the shared page of the place it stands in), so the body and the face are one draw call and a crowd of its kind one too
## (the owner's choice of 2026-11-21, after #900). Its poses' strips go on the page as well. A body of
## several sprites (a stray's loose parts too), or with a face of its own, has no page of its kind's: each
## of its pictures that is on the shared page of the place is drawn from there, and parts on none (a boss's art is
## not) from one of their own (`_put_parts_on_page`). A boss (phases) shares its face's sheets besides; a face's own
## art keeps its files.
func _put_on_page() -> void:
	if sprite == null:
		return
	var place: StringName = page_place()
	if seen.has_phases:
		_put_parts_on_page()
		_share_face(place)
		return
	_share_layers(place)
	_put_parts_on_page()
	if sprite.texture == null or not _parts.is_empty() or _face == null or _face.art != null:
		_share_body(place)
		return
	var paged: Array[Texture2D] = TexturePage.regions_of([_scene_texture, windup_texture, hurt_texture, Face.EYES_SHEET, Face.BROWS_SHEET] as Array[Texture2D], place)
	if paged.size() != 5 or not (paged[0] is AtlasTexture):
		return
	if sprite.texture == _idle_texture:
		sprite.texture = paged[0]
	_idle_texture = paged[0]
	_scene_texture = paged[0]
	windup_texture = paged[1]
	hurt_texture = paged[2]
	_face.wear_sheets(paged[3], paged[4])


## The sprites its body's holds (a flame, a layered body's parts) drawn from the shared page of `place`,
## those on it: the same pixels.
func _share_layers(place: StringName) -> void:
	for layer in _pageable_layers():
		_draw_layer_from(layer, TexturePage.shared_of(layer.texture, place))


## A body's parts on no place's page (a boss's, a half of one's) drawn from one page of its kind's, so those one after
## another are one draw call: the same pixels. As many of its pictures as stand side by side on a page no wider than any
## browser takes; the rest keep their files, and so does what a part puts on in a later phase. A shader handed a part's picture asks for its own (`TexturePage.source_of`).
func _put_parts_on_page() -> void:
	var layers: Array[Sprite2D] = _pageable_layers(true)
	var art: Array[Texture2D] = []
	var wide: int = 0
	for layer in layers:
		if layer.texture == null or art.has(layer.texture) or TexturePage.is_shared(layer.texture):
			continue
		var more: int = layer.texture.get_width() + TexturePage.GAP
		if wide + more <= TexturePage.SHARED_SIDE:
			wide += more
			art.append(layer.texture)
	if art.size() < 2:
		return
	var regions: Array[Texture2D] = TexturePage.regions_of(art)
	for layer in layers:
		var at: int = art.find(layer.texture)
		if at >= 0:
			_draw_layer_from(layer, regions[at])


## The sprites its body's holds that may be drawn from a page. One the scene gives a material, its own or the one it
## takes from its parent, may not (a shader may read its UVs); what a body wears in play (a hit's flash, its glow)
## reads a region right, on the body and on its parts alike. Those that show a cut of their picture (a shaft's lengths)
## only with `cuts`: a cut is of its texture, on a page as in a file.
func _pageable_layers(cuts: bool = false) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	for node: Node in sprite.find_children("*", "Sprite2D", true, false):
		var layer := node as Sprite2D
		var from: CanvasItem = layer
		while from.use_parent_material and from.get_parent() is CanvasItem:
			from = from.get_parent() as CanvasItem
		if from.material == null and (cuts or not layer.region_enabled):
			found.append(layer)
	return found


func _draw_layer_from(layer: Sprite2D, picture: Texture2D) -> void:
	layer.texture = picture
	if _part_art.has(layer):
		_part_art[layer] = picture


## The body sprite's own art, its poses' strips and its face from the shared page of `place`, those on it.
func _share_body(place: StringName) -> void:
	if sprite.material == null and not sprite.region_enabled:
		_scene_texture = TexturePage.shared_of(_scene_texture, place)
		windup_texture = TexturePage.shared_of(windup_texture, place)
		hurt_texture = TexturePage.shared_of(hurt_texture, place)
		if sprite.texture == _idle_texture:
			sprite.texture = _scene_texture
		_idle_texture = _scene_texture
	_share_face(place)


## The shared face's sheets from the shared page of `place` (a face of its own art keeps it).
func _share_face(place: StringName) -> void:
	if _face != null and _face.art == null:
		_face.wear_sheets(TexturePage.shared_of(Face.EYES_SHEET, place), TexturePage.shared_of(Face.BROWS_SHEET, place))


## Draw the actor after this step: the telegraph and flash from its AI's windup, then the pose.
func step(delta: float) -> void:
	delta += _owed
	var moving: bool = _loose and not _held.is_empty() and _hold()
	if _waits and not moving and _motion.slow and (_showing or not _pressed) and delta < StaffMotion.SLOW_STEP:
		# Slow enough that every other step shows the same (`StaffMotion.slow`).
		_owed = delta
		if _face != null:
			_face.waits = true
		return
	_owed = 0.0
	# Its controller's telegraph, from the body's view row (`BodyView`, perf plan T4-10d): only an AI
	# winds up (`ActorController.is_telegraphing`: the base never does).
	var telegraphing: bool = seen.is_telegraphing()
	# How far the windup is, read once for the step (the flash and the windup's frame show it).
	var progress: float = seen.telegraph_progress() if telegraphing else 0.0
	if _face != null:
		# The face, stepped next, shows it too: told, not asked again.
		_face.winding_told = 1 if telegraphing else 0
	# The staff animation's aim, read once for the step (each read walks its table).
	var dir: Vector2 = Vector2.ZERO
	if _motion != null:
		dir = pose_dir()
		# A staff animation's strike is fast; its wind-up is not. (A plain `BodyPart` follows the body tick by tick.)
		_waits = (_loose or not _layered) and (telegraphing or dir.is_zero_approx())
		_showing = telegraphing
		_glow_up(delta, progress if telegraphing else -1.0)
		_step_motion(delta, progress if telegraphing else -1.0)
		if _stance != null:
			_stance.step(delta, actor, _motion, telegraphing, progress)
			if _stance.mood >= 0 and _face != null:
				_face.show_mood(_stance.mood as Face.Mood, MOOD_FOR)
	elif telegraphing != _showing:
		_show_telegraph(telegraphing, progress)
	elif telegraphing:
		_update_telegraph(progress)
	if _hurt_left > 0.0:
		_hurt_left = maxf(_hurt_left - delta, 0.0)
		# A hurt pose that goes on changes nothing on the sprite.
		if _hurt_left <= 0.0 or _pose != Pose.HURT:
			_update_sprite(progress)
	elif _pose != Pose.IDLE or _showing:
		# Idle with nothing showing changes nothing either.
		_update_sprite(progress)
	if _motion == null:
		dir = pose_dir()
	if _loose:
		_body.aim = seen.aim
		for part in _movers:
			part.move_by(_motion)
		if _swinging > 0:
			_springs.swing(0, _swinging, _motion.row, _body.aim.x)
	elif _layered:
		# Only a layered body draws its pose (a body of one sprite has its strips above).
		var transition: bool = seen.is_transitioning()
		_body.progress = progress
		_body.hurting = is_hurt()
		_body.halved = seen.is_halved()
		if seen.is_parted() != _parted:
			_parted = not _parted
			_body.part(_parted)
			if _parted:
				# What it did to come apart is done.
				_change = null
		_body.step(actor, delta, full_speed, telegraphing, transition, is_hurt() and not (steady and telegraphing), dir)
		if transition and _change != null:
			_change_into += delta
			var share: float = _change_into / maxf(_change_seconds * _change.over_by, 0.001)
			_body.gesture(_change if share < 1.0 or _change.over_by >= 1.0 else null, delta, clampf(share, 0.001, 1.0), _change_way)
		elif seen.opens_by() != &"":
			# Open after an attack (`AttackOpening`): the whole of it is the gesture's wind-up.
			_body.gesture(_gesture_of(seen.opens_by()), delta, maxf(seen.open_progress(), 0.001), seen.aim)
		elif _acting != null and _act(delta, telegraphing or transition or not dir.is_zero_approx()):
			_body.gesture(_acting.act, delta, _acting.share, _acting.way)
		elif not gestures.is_empty():
			_follow_staff(dir, telegraphing)
			var gesture: BodyGesture = _gesture_now() if telegraphing else null
			if gesture == null and _levels():
				_body.progress = 1.0
				gesture = guards_by
			_body.gesture(gesture, delta, _body.progress, _way_of_stand() if gesture != null and gesture.goes_its_way else Vector2.ZERO)
		if _body.acting != null and _body.acting.stops_at_walls > 0.0:
			_body.land(shown_poses().staff_land_point(actor.id))
		_throw_up()
		for part in _parts:
			part.show_pose(_body)
		if _face != null:
			_face.dazed_told = _body.daze > 0.5
			_face.dark_told = _body.dark
	_hop(delta, dir)


## What it holds before it where it stands now (what it blocks is never drawn a step late). True while it
## goes down or comes up.
func _hold() -> bool:
	_body.aim = seen.aim
	_body.guard = seen.guard_up()
	for part in _held:
		part.show_pose(_body)
	return _body.guard > 0.0 and _body.guard < 1.0


## What it does of its own accord moves on, `busy` with its casts or not. True while it does something.
func _act(delta: float, busy: bool) -> bool:
	var beside: Actor = seen.partner()
	if beside != _beside:
		_hear_partner(beside)
	var from_it := Vector2.INF
	if beside != null and is_instance_valid(beside):
		from_it = beside.seen.place_seen() - seen.place_seen()
	_acting.step(delta, not busy and not _dazed and not seen.is_dashing(), seen.velocity.length_squared() < HOP_SPEED * HOP_SPEED, seen.aim, from_it)
	if _acting.act != null and _acting.act.begins_wound and _acting.is_new():
		_body.take_up(_acting.act, _acting.way)
	return _acting.act != null


## It minds the hits on `beside` from now on (null: on nobody).
func _hear_partner(beside: Actor) -> void:
	if _beside != null and is_instance_valid(_beside):
		ViewLater.unhear(_beside.damaged, _on_partner_damaged)
	_beside = beside
	if beside != null:
		ViewLater.hear(beside.damaged, _on_partner_damaged)


func _on_partner_damaged(_by: int, _amount: float, _element: StringName) -> void:
	if _acting != null and _beside != null and is_instance_valid(_beside):
		_acting.partner_hit((_beside.seen.place_seen() - seen.place_seen()).normalized())


## The cue of a hit that went `way`.
func _show_hurt(way: Vector2) -> void:
	if hurt_cue == &"" or not _layered or actor.events == null or not actor.is_inside_tree():
		return
	var from: Vector2 = hurt_from.global_position if hurt_from != null else seen.place_seen() + actor.body_offset
	actor.events.cue_shown.emit(actor.id, hurt_cue, from, way if not way.is_zero_approx() else Vector2.UP, 0.0, Color.WHITE, 0)


## The way it looks at this moment of its change of phase (zero: where it aims).
func _look_now() -> Vector2:
	var way := Vector2.ZERO
	for at in _glances.size():
		if _change_into >= _glances[at].at:
			way = _glance_ways[at]
	return way


## Where each of `glances` looks from where it stands: toward the nearest prop it names, if there is one.
func _find_glances(glances: Array[LookGlance]) -> void:
	_glances = glances
	_glance_ways.resize(glances.size())
	for at in glances.size():
		var prop: Vector2 = seen.nearest_prop(glances[at].toward) if glances[at].toward != &"" else Vector2.INF
		_glance_ways[at] = (prop - seen.place_seen()).normalized() if prop.is_finite() else glances[at].way


## What its gesture throws up now (`BodyGesture.works_cue`, `strike_cue`, `free_cue`).
func _throw_up() -> void:
	var one: BodyGesture = _body.acting
	var strikes: bool = _body.struck > 0.0
	if _body.strikes and not _threw:
		_struck_at = BodyView.drawn_of(actor) + _body.strikes_way * one.strikes_at + Vector2.UP * one.strikes_up
		_frees = one.free_cue
		LookCues.ask(one.strike_cue, actor.id, _struck_at, _body.strikes_way, one.strikes_size if one.strikes_size > 0.0 else one.thrust)
		if one.gusts > 0.0:
			Gusts.blow(_struck_at, one.gusts)
	if _threw and not strikes:
		LookCues.ask(_frees, actor.id, _struck_at, -_body.strikes_way, 0.0)
		_frees = &""
	_threw = strikes
	var worked: int = 0
	if one != null and not strikes and one.works > 0 and _body.acted > one.works_from:
		worked = 1 + int((_body.acted - one.works_from) / (1.0 - one.works_from) * float(one.works) * 0.999)
	if worked > _worked:
		LookCues.ask(one.works_cue, actor.id, BodyView.drawn_of(actor) + Vector2(0.0, -one.works_over), _body.aim)
	_worked = worked
	var beaten: int = 0
	if one != null and not strikes:
		while beaten < mini(one.beats.size(), one.beat_cues.size()) and _body.acted >= one.beats[beaten]:
			beaten += 1
			if beaten > _beaten:
				LookCues.ask(one.beat_cues[beaten - 1], actor.id, BodyView.drawn_of(actor) + Vector2.UP * one.beats_up, _body.aim)
	_beaten = beaten


## Where the staff is that its body may go round with (`BodySwing`): where its staff animation (aimed along `dir`) has
## it, and once its blow is out, where that is.
func _follow_staff(dir: Vector2, telegraphing: bool) -> void:
	if dir.is_zero_approx():
		_body.swing.lose()
		return
	var blade: float = NAN if telegraphing or _body.acting == null or not _body.acting.swings else blade_heading()
	if is_nan(blade):
		_body.swing.read(dir.angle() + pose_turn(), pose_side(), false)
	else:
		_body.swing.read(blade, pose_side(), true)


## The gesture of what its driver winds up (null: it has none).
func _gesture_now() -> BodyGesture:
	return _gesture_of(seen.winds_by())


## Whether it holds what it carries before it at whom it aims at now (`guards_by`).
func _levels() -> bool:
	return guards_by != null and _body.guard > 0.5 and _body.daze <= 0.0 and _body.passage == null and _body.wall_left <= 0.0 and not _body.is_following_through() and not seen.is_transitioning()


## The way the staff its telegraph is for casts, if it is planted (zero: it is not; `BodyGesture.goes_its_way`).
func _way_of_stand() -> Vector2:
	var view: SpellsView = SpellsView.of(actor.spells) if actor.spells != null else null
	var hand: int = seen.telegraph_staff()
	if view != null and view.is_winding(actor.id, hand) and view.is_standing(actor.id, hand):
		return view.cast_way_of(actor.id, hand)
	return Vector2.ZERO


## Its gesture of the cue `cue` (null: none).
func _gesture_of(cue: StringName) -> BodyGesture:
	for one: BodyGesture in gestures:
		if one.cue == cue:
			return one
	return null


## The pose a layered body shows now (`BodyPose.Pose`; IDLE for a body of one sprite, which reads
## none), and what it is doing (for tests).
func body_pose() -> BodyPose.Pose:
	return _body.pose


func body() -> BodyPose:
	return _body


## The parts of its layered body (empty: one sprite).
func parts() -> Array[BodyPart]:
	return _parts


## Show the phase the body is in after a snapshot gave it its state back (its looks and its face's,
## from the scene's on), and forget where the body was.
func sync() -> void:
	_body.forget()
	if _motion != null:
		_motion.forget()
		if _stride != null:
			_stride.forget()
		if _stance != null:
			_stance.forget()
		# Up or lying as it is now: nothing gets up again.
		_lay = seen.is_lying()
		_motion.rise(0.0, _lay)
		_show_face(_motion.risen)
	_pressed = false
	_wound = -1.0
	_ask_in = 0
	_change = null
	_parted = seen.is_parted()
	_body.part(false)
	if _acting != null:
		_acting.forget()
	_idle_texture = _scene_texture
	if sprite != null and _pose == Pose.IDLE and _parts.is_empty():
		sprite.texture = _idle_texture
	for part in _parts:
		part.brought_already()
		part.wear(_part_art.get(part, part.texture) as Texture2D)
		part.forget_phases()
	_drop_phase_motes()
	if _face != null:
		_face.unstyle()
	if not seen.has_phases:
		return
	for index in seen.phase + 1:
		if index >= 0 and index < actor.data.phases.size() and actor.data.phases[index] != null:
			var phase: EnemyPhase = actor.data.phases[index]
			_show_phase(phase, true)
			if _face != null and phase.look != null:
				_face.restyle(phase.look.face_style, phase.look.glow, phase.look.face_row)
	if _parted:
		_change = null


func pushed() -> Vector2:
	return _lift


## How high the body is off its rest this step (px, up is positive), for tests.
func lift() -> float:
	return -_lift.y


## The hop while walking, the bob while standing, and its cast's staff animation, on the sprite and
## the face; `dir` is the staff animation's aim this step (`pose_dir`).
func _hop(delta: float, dir: Vector2) -> void:
	if _motion != null:
		_carry(dir)
		return
	_hop_time += delta
	var walking: bool = hops and seen.velocity.length_squared() > HOP_SPEED * HOP_SPEED
	var up: float = 0.0
	if planted:
		up = 0.0
	elif walking:
		up = roundf(absf(sin(_hop_time * HOP_RATE * PI)) * HOP_HEIGHT)
	else:
		up = roundf((sin(_hop_time * HOP_RATE) * 0.5 + 0.5) * HOP_IDLE)
	var at: Vector2 = Vector2(0.0, -up)
	# The staff animation of its cast (ActorLook's pose: lift, push, shake) on top: none to show
	# while it plays none and left nothing to put back (`show_pose`'s own test, without its call).
	if not dir.is_zero_approx() or _pose_stretched or _glow_material != null:
		var pushed: Vector2 = show_pose(sprite, _face, planted or stiff, _hop_time, dir)
		# A planted body glows and scowls with its cast, but its earth stays where it is.
		if not planted:
			at += pushed
	if at != _lift:
		# Whole pixels: most steps the body is where it was.
		_lift = at
		if sprite != null and _layered:
			# A layered body lifts as a whole: its parts ride its sprite.
			sprite.position = _sprite_position + _lift
		elif sprite != null:
			# The offset is in the sprite's art pixels (twice the world's at 2x detail: ArtDetail),
			# its texture's detail asked once a texture.
			var texture: Texture2D = sprite.texture
			if texture != _detail_of:
				_detail_of = texture
				_detail = float(ArtDetail.of(texture))
			sprite.offset = _sprite_offset + _lift * _detail
		if _face != null and _face_part == null:
			_face.body_offset = _lift
	if _face != null and _face_part != null:
		_ride_part()


## The face goes with the part it rides (its lift too, through the sprite it hangs from).
func _ride_part() -> void:
	# By its middle where a part turns far (on a spring), so its eyes stay in their sockets; a boss's by the
	# point it names.
	var at: Vector2 = _face.position + _face.anchor + (_face.middle_drawn() if _motion != null else _face.middle)
	var shown: Vector2 = _in_actor(_face_part) * (_face_rest * at) - at
	if _motion == null:
		# A part on a spring goes smoothly; a boss's goes by whole pixels, and its face with it.
		shown = shown.round()
	if _face.body_offset != shown:
		_face.body_offset = shown
	_face.go_under(_face_part.ground_cut())
	var act: BodyGesture = _body.acting
	_woken = _woken and act != null and act.shuts_eyes
	_face.asleep = _face_part.face_sleeps() or (act != null and act.shuts_eyes and not _woken)
	_face.held_look = _look_now() if not _glances.is_empty() and seen.is_transitioning() else act.look_at(_body.acted) if act != null else Vector2.ZERO


## Its motion moves on, by what its row says it does.
func _step_motion(delta: float, progress: float) -> void:
	# Lying in wait it stands as still as one that comes in, and springs up as it does.
	var lying: bool = seen.is_lying()
	if _lay and not lying:
		LookCues.ask(wake_cue, actor.id, BodyView.drawn_of(actor), Vector2.UP)
	_lay = lying
	if lying or _motion.risen < 1.0:
		_motion.rise(delta, lying)
		_show_face(_motion.risen)
	_motion.lent = seen.lent() if progress >= 0.0 else &""
	var arriving: bool = lying or seen.is_spawning()
	if _arriving and not arriving:
		_motion.land()
	_arriving = arriving
	_let_go(delta, progress)
	if _motion.time == 0.0:
		# Each body's clock apart from the others', by its id, so a crowd does not sway as one.
		_motion.time = 1.0 + fmod(float(maxi(actor.id, 0)) * 0.618, 8.0)
	_ask_in -= 1
	if _ask_in <= 0:
		_ask_in = ASKS_EVERY
		_dazed = BodyPose.is_dazed(actor)
		# A frozen body is held as it stands.
		_motion.held = actor.combat != null and actor.combat.view.has_status(actor.id, FREEZE)
		if _drowns:
			_motion.wet = actor.combat != null and actor.combat.view.has_status(actor.id, SOAK)
	if _pressed_since < PRESS_SPRINGS:
		_pressed_since += delta
		_motion.slow = false
	_motion.step(delta, seen.velocity, seen.aim, progress, _dazed, hops and _stride == null, planted, arriving)
	if _stride != null:
		# (Frozen, its foot is held where it is too.)
		var stood: bool = not _stride.is_stepping()
		_stride.step(0.0 if _motion.held else delta, BodyView.drawn_of(actor), seen.velocity)
		if stood and _stride.is_stepping():
			LookCues.ask(manner.step_cue, actor.id, BodyView.drawn_of(actor) + _stride.foot, seen.velocity.normalized())


## Its face comes with the last of its getting up (`risen`).
func _show_face(risen: float) -> void:
	var shows: float = smoothstep(FACE_FROM, 1.0, risen)
	if _face == null or shows == _face_shows:
		return
	_face_shows = shows
	_face.visible = shows > 0.0
	_face.modulate.a = shows


## A cast pressed leaves as its wind-up ends (at once with none, or none that is told): its body whips
## into its aim then. A wind-up that was broken lets nothing go; one that starts over lets the last go.
func _let_go(delta: float, progress: float) -> void:
	var left: bool = _wound + _wind_pace * delta >= LEFT_FROM
	if progress >= 0.0:
		if _pressed and progress < _wound and left:
			_motion.release(seen.aim)
			_wound = -1.0
		if progress != _wound:
			# Seen the same twice (its mind steps less often than its look), it still winds up at its pace.
			_wind_pace = (progress - maxf(_wound, 0.0)) / maxf(delta, 0.001)
		_wound = progress
		return
	# It is seen to end up to a step after it did.
	if _pressed and delta < LONG_AGO and (_wound < 0.0 or left):
		_motion.release(seen.aim)
	_pressed = false
	_wound = -1.0


## How high its jump has it now (px); it comes down hard on what it lands on.
func _leapt() -> float:
	if leaps <= 0.0:
		return 0.0
	var share: float = _motion.since_cast() / leap_time
	if share < 1.0:
		_leaping = true
		_motion.slow = false
		return leaps * 4.0 * share * (1.0 - share)
	if _leaping:
		_leaping = false
		_motion.tall_speed -= LAND_SQUASH
		LookCues.ask(lands_cue, actor.id, BodyView.drawn_of(actor) + seen.aim * lands_ahead, seen.aim)
	return 0.0


## How flat it is pressed (1 all the way, below 0 sprung past its height) `since` seconds after the blow let go of it.
static func pressed(since: float) -> float:
	if since >= PRESS_SPRINGS:
		return 0.0
	var up: float = since / PRESS_SPRINGS
	return cos(up * TAU * 1.5) * (1.0 - up) * (1.0 - up)


## Its body and its face where its motion has them, with its cast's staff animation on top (its lift,
## push and shake; its stretch along the aim).
func _carry(dir: Vector2) -> void:
	var lifted: Vector2 = Vector2.ZERO if planted else Vector2(0.0, -_motion.hop - _leapt())
	var stretch: Vector2 = _motion.stretch_drawn()
	if not dir.is_zero_approx() or _glow_material != null:
		# The stretch is this look's to set, with its own.
		var pushed: Vector2 = show_pose(sprite, _face, true, _motion.time, dir)
		if not planted:
			lifted += pushed
			stretch *= Vector2.ONE.lerp(pose_scale(dir), POSE_STRETCH)
	_lift = lifted
	var at: Vector2 = lifted
	if not planted:
		at += _motion.moved_drawn()
	var turn: float = _motion.turn_drawn()
	var skewed: float = _motion.bend_drawn()
	if _stride != null:
		at += _stride.foot - Vector2(0.0, _stride.lifted)
		turn += _stride.leans(seen.drawn_tall)
		stretch *= _stride.stretch(seen.drawn_tall)
	if _stance != null:
		at += _stance.moved
		turn += _stance.turn
		stretch *= _stance.stretch
	if _pressed_since < PRESS_SPRINGS:
		var down: float = pressed(_pressed_since)
		stretch *= Vector2(1.0 + PRESS_WIDE * down, 1.0 - PRESS_FLAT * down)
	var flat: float = _body.flat()
	if flat > 0.0:
		# On the floor nothing sways, hops or breathes.
		at *= 1.0 - flat
		turn *= 1.0 - flat
		skewed *= 1.0 - flat
		stretch = stretch.lerp(Vector2.ONE, flat)
	if carried != null:
		var stoop: float = STOOP * sin(_body.guard * PI)
		stretch *= Vector2(1.0 + stoop, 1.0 - stoop)
	# It stands on its tip, straight under its sprite at the body's feet (`StaffMotion.place`).
	var about_tip := Transform2D(turn, stretch, skewed, _tip + at)
	if _motion.flight != null:
		about_tip = _motion.flight.flown(about_tip, _tip)
		turn = about_tip.get_rotation()
	_stands = about_tip
	var place: Vector2 = about_tip * (_moved_rest - _tip) - _moved_from
	if _moved.position != place:
		_moved.position = place
	# (Compared with what was last set: a node keeps its turn in single precision.)
	if _turned != turn:
		_turned = turn
		_moved.rotation = turn
	if _skewed != skewed:
		_skewed = skewed
		_moved.skew = skewed
	if stretch != _stretched or stretch != Vector2.ONE:
		_stretched = stretch
		if _moved.texture != _detail_of:
			_detail_of = _moved.texture
			_detail = float(ArtDetail.of(_detail_of))
		var drawn: Vector2 = stretch / _detail
		if _moved.scale != drawn:
			_moved.scale = drawn
	if _face == null:
		return
	if _face_part != null:
		_ride_part()
	else:
		var middle: Vector2 = _face.position + _face.anchor + _face.middle_drawn() - _tip
		_face.body_offset = about_tip * middle - _tip - middle


## Its wind-up on its art (see the class doc): brighter as the cast comes, in its face's glow, eased in
## and out. `progress` below 0: it winds up nothing.
func _glow_up(delta: float, progress: float) -> void:
	if _own_windup:
		return
	var wanted: float = 0.0
	if progress >= 0.0:
		wanted = lerpf(GLOW_FROM, GLOW_TO, progress) * (1.0 - GLOW_DEPTH * (0.5 + 0.5 * cos(progress * progress * GLOW_PULSES * TAU)) * (1.0 - progress))
	elif _glow_shown <= 0.0:
		return
	_glow_shown = move_toward(_glow_shown, wanted, GLOW_FADE * delta)
	var tint: Color = _face.glow if _face != null else Color.WHITE
	var white: float = 1.0 + GLOW_WHITE * glows * _glow_shown
	var by: float = GLOW_TINT * glows * _glow_shown
	sprite.modulate = Color(white + tint.r * by, white + tint.g * by, white + tint.b * by)


## Its motion (null: no `manner`; for its parts' and its tests' sake).
func motion() -> StaffMotion:
	return _motion


## `node`'s transform in the actor's frame.
func _in_actor(node: Node2D) -> Transform2D:
	return actor.global_transform.affine_inverse() * node.global_transform



## True while the hurt pose shows (a hit landed in the last HURT_TIME seconds).
func is_hurt() -> bool:
	return _hurt_left > 0.0


func _show_telegraph(on: bool, progress: float) -> void:
	_showing = on
	if on:
		_update_telegraph(progress)
	elif sprite != null:
		sprite.modulate = Color.WHITE


## Make the sprite brighter as the cast gets closer (the lane is Feel's: the card's `wind_cue`). Set
## only when it is not that already (each set a call to the renderer, every frame of a windup).
func _update_telegraph(progress: float) -> void:
	if sprite != null and not _own_windup:
		var colour: Color = TELEGRAPH_COLOR_LAST if progress >= TELEGRAPH_LAST_FROM else TELEGRAPH_COLOR
		if sprite.modulate != colour:
			sprite.modulate = colour


## Which pose the sprite shows: the hurt one over the windup one over the idle strip. A pose
## without its texture is skipped. `progress` is the windup's this step (`AIController.
## telegraph_progress`; negative: read here).
func _update_sprite(progress: float = -1.0) -> void:
	# A layered body's sprite shows no art: its parts have the poses' frames.
	if sprite == null or not _parts.is_empty():
		return
	var pose: Pose = Pose.IDLE
	if _hurt_left > 0.0 and hurt_texture != null:
		pose = Pose.HURT
	elif _showing and windup_texture != null:
		pose = Pose.WINDUP
	if pose != _pose:
		_pose = pose
		match pose:
			Pose.HURT:
				_show_strip(hurt_texture)
			Pose.WINDUP:
				_show_strip(windup_texture)
			_:
				sprite.hframes = _idle_hframes
				sprite.texture = _idle_texture
				if animation != null and animation.is_inside_tree():
					animation.play()
	if pose == Pose.WINDUP:
		if progress < 0.0:
			progress = seen.telegraph_progress()
		var frame: int = sprite.hframes - 1
		if progress < TELEGRAPH_LAST_FROM:
			frame = int(progress * progress * WINDUP_FLASHES) % sprite.hframes
		# Set only when it changes (each set redraws it and tells its listeners).
		if sprite.frame != frame:
			sprite.frame = frame


## Show a strip of square frames on the sprite and stop the idle animation.
func _show_strip(strip: Texture2D) -> void:
	sprite.hframes = maxi(roundi(float(strip.get_width()) / maxf(float(strip.get_height()), 1.0)), 1)
	sprite.texture = strip
	sprite.frame = 0
	if animation != null and animation.is_inside_tree():
		animation.pause()


## A boss's phase began: its look's body sprite, parts' art and motes (see the class doc).
func _on_phase_started(_index: int, phase: EnemyPhase) -> void:
	_change_way = Vector2.ZERO
	_show_phase(phase)
	if phase.look == null or phase.look.brought == &"" or seen.partner_fell_at() == Vector2.ZERO:
		# Nothing to bring, or no partner fell (a phase begun by its health): it is worn at once.
		return
	_change_way = (seen.partner_fell_at() - seen.place_seen()).normalized()
	var comes_for: float = phase.transition * phase.look.brought_by
	if _face != null:
		_face.glance(_change_way, comes_for)
	for part in _parts:
		if StringName(part.name) == phase.look.brought:
			part.bring(seen.partner_fell_at(), comes_for)


func _show_phase(phase: EnemyPhase, at_once: bool = false) -> void:
	var look: PhaseLook = phase.look
	_change = null
	_glances = []
	if look == null or sprite == null:
		return
	if look.texture != null and _parts.is_empty():
		_idle_texture = look.texture
		if _pose == Pose.IDLE:
			sprite.texture = _idle_texture
	for part in _parts:
		part.take_phase(look, at_once)
	if look.change != &"":
		_change = _gesture_of(look.change)
	_find_glances(look.glances)
	_change_seconds = phase.transition
	_change_into = _change_seconds if at_once else 0.0
	if _change != null and _change.breath > 0.0 and not at_once:
		Gusts.draw_in(seen.place_seen(), _change.breath, _change_seconds * _change.over_by)
	if look.motes != null:
		_drop_phase_motes()
		var on: Sprite2D = sprite
		for part in _parts:
			if look.motes_on != &"" and StringName(part.name) == look.motes_on:
				on = part
				break
		_phase_motes = Node2D.new()
		_phase_motes.name = "PhaseMotes"
		# Its art (a mask's, else the colours it names none of) is the part it comes off.
		MoteSource.put(_phase_motes, look.motes, NodePath(".."), true)
		on.add_child(_phase_motes)


## The phase's motes stop: their node goes.
func _drop_phase_motes() -> void:
	if _phase_motes == null:
		return
	if is_instance_valid(_phase_motes):
		var parent: Node = _phase_motes.get_parent()
		if parent != null:
			parent.remove_child(_phase_motes)
		_phase_motes.free()
	_phase_motes = null


## The node giving off the phase's motes now (null for none), for tests.
func phase_motes() -> Node2D:
	return _phase_motes


## The moment of the actor's `damaged` (`ViewLater.hear_at`): the way the hit went, by the push it gave,
## as it lands (zero: it gave none).
func _damaged_moment(_args: Array) -> Variant:
	if actor.combat == null:
		return [Vector2.ZERO, 0.0]
	return [(actor.combat.knockback_of(actor.id) as Vector2).normalized(), actor.combat.told_crush]


## A hit on the actor shows the hurt pose at once, and knocks its body the way the hit went.
func _on_damaged(_by: int, _amount: float, _element: StringName, way: Vector2 = Vector2.ZERO, crush: float = 0.0) -> void:
	if crush > 0.0:
		_pressed_since = 0.0
	_hurt_left = HURT_TIME
	_woken = _woken or (_body.acting != null and _body.acted > SHUT_FOR)
	_update_sprite()
	if _motion != null:
		# (Asked at once whether the hit froze it.)
		_ask_in = 0
		_motion.struck(way)
	_show_hurt(way)


## A cast was pressed on one of its staffs: it leaves now, or as its wind-up ends (`_let_go`).
func _on_cast_done(at: int, _origin: Vector2, _direction: Vector2) -> void:
	_pressed = true
	if _motion != null:
		_motion.pressed = at
