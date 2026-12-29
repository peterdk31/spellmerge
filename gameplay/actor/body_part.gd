class_name BodyPart
extends Sprite2D
## One part of a layered body (boss plan OB8, docs/milestones/boss-old-broom.md, "Poses and layered
## bodies"): a frame of any size (a strip or a sheet of them, `hframes` and `vframes`) that the
## body's look moves by what the body does (`BodyPose`). A layered body's parts are the `BodyPart`s
## under its `Sprite` (the body sprite Feel flashes, squashes and breaks: content/enemies/README.md),
## so a hit's flash and squash reach every part. A part may hold parts of its own: each moves in its
## parent's frame (a stick on a head rides the head's swish, and leans on top of it).
##
## Where it turns from is its node's `position` (its pivot: where it is bound to its parent); its
## `offset` puts its art round that point. Its numbers say how it moves, each at the body's full speed
## (the look's `full_speed`), and none of them changes the game:
##
## - `lean`: degrees it tilts into the way the body goes (its sideways part), following the pose's
##   drive, so it leans in, swings back past upright when the body brakes and settles; winding up,
##   the body rears back from its aim.
## - `lag`: pixels it trails behind the way the body goes.
## - `swish`: degrees it swings to and fro `swish_rate` times a second while the body goes.
## - `squash`: how much wider and lower it is while the body goes (a head dragged on the floor).
## - `sway`: degrees it sways `sway_rate` times a second while the body stands.
## - `tap`: pixels it lifts and drops, `taps` times in quick succession every `tap_every` seconds,
##   while the body stands idle (the IDLE pose; boss plan OB9: an impatient tap on the floor; a part
##   on the floor lifts the parts on it with it).
## - `wall_squash`: how much it squashes, then stretches, along the way the body met a wall.
## - `shudder`: pixels it shakes as the body meets a wall, and all through a phase change.
## - `fling`: how far it flies when the body dies (Feel's remnant: the parts fly apart where it
##   died; 0 stays where it fell, 2 flies twice as far).
## - `carries_face`: the actor's `Face` rides this part (the look moves the face's `body_offset`
##   with it).
## - `bob`: pixels it floats up and down, `bob_rate` times a second, whatever the body does.
## - `phase`: how far behind the others its sway and its bob run (turns, 0 to 1), so pieces that float
##   side by side do not move as one.
## - `slump`, `slump_turn`: pixels it sinks and degrees it turns while the body is dazed (a full
##   stagger meter), eased in and out.
## - `over_beams`: it is drawn over beams (OVER_BEAMS_Z) at all times, so those its body casts come out
##   from behind it (a face they start at); the rest of the body stays under them.
## - `comes`: the stage of its body's entrance it comes in (`BossEntrance`; empty: it is there from the
##   start). `buried`: how far under its place it lies until then (px; what is under the floor is not
##   drawn, `ground_cut.gdshader`). It neither sways nor bobs until it is up, then more and more.
## - `goes_along`: as its body dies it goes with the part that takes the whole of it away (`FloatingOff`, `PartToppling`), so it
##   leaves nothing of its own.
## - `lies`: degrees it lies over (toppled about its foot) until the stage it comes in; then it heaves itself
##   up, twice in vain.
## - `lights`: the stage it lights up in; until then it is `unlit`.
## - `pose_frames`: with more than one frame, the frame each pose shows, by `BodyPose.Pose`
##   (IDLE, WINDUP, MOVE, WALL, HURT, CAST, TRANSITION); missing or below 0: frame 0. A few drawn
##   frames for the extreme poses (a wind-up, a wall hit).
##
## Drawn only: the part is the look's, and nothing in the game reads it. It sets nothing on itself
## that did not change.

## Where a part `over_beams` is drawn: over Feel's beams, under its lanes, the shots and the flashes (a
## test holds them together).
const OVER_BEAMS_Z: int = 19
## How much wider a body pressed down is, for each share it is lower (`BodyPose.pressed`).
const PRESSED_WIDER: float = 0.8
## What a part wears while it comes up out of the ground.
const GROUND_CUT: Shader = preload("res://gameplay/actor/ground_cut.gdshader")
## It comes up in this many heaves (each as strong as this), trembling so far to the sides (px), and is
## cut this far under its body's feet (px).
const HEAVES: float = 3.0
const HEAVE: float = 0.045
const TREMBLE: float = 0.7
const FLOOR_UNDER: float = 2.0
## A toppled part's two tries at getting up: done at these shares of its stage, so far up; and how much too far
## it swings once it is.
const HEAVE_TRIES: Vector2 = Vector2(0.26, 0.52)
const HEAVE_FAR: Vector2 = Vector2(0.16, 0.34)
const HEAVE_OVER: float = 1.9
## How bright it flares as it lights up.
const FLARE: float = 0.9
const SHAKE_RATE: Vector2 = Vector2(97.0, 83.0)

@export var lean: float = 0.0
@export var lag: float = 0.0
@export var swish: float = 0.0
@export var swish_rate: float = 2.0
@export_range(0.0, 0.6, 0.01) var squash: float = 0.0
@export var sway: float = 0.0
@export var sway_rate: float = 0.5
@export var bob: float = 0.0
@export var bob_rate: float = 0.3
@export_range(0.0, 1.0, 0.01) var phase: float = 0.0
@export var slump: float = 0.0
@export var slump_turn: float = 0.0
@export var tap: float = 0.0
@export var taps: int = 2
@export var tap_every: float = 1.5
@export_range(0.0, 0.6, 0.01) var wall_squash: float = 0.0
@export var shudder: float = 0.0
@export_range(0.0, 4.0, 0.05) var fling: float = 1.0
## It falls over its foot as its body dies (`PartToppling`), so many px down to the floor (below 0: it flies
## off as the others do).
@export var topples: float = -1.0
## It is flung up as its body dies and comes down on its point, stuck in the ground (`PartPlanting`): how far its point is
## over its pivot (px; 0: it does not).
@export var plants: float = 0.0
## It drops out as its body dies and rolls away (`PartRolling`): its radius (px; 0: it does not).
@export var rolls: float = 0.0
## The cue as it hits the floor, at its foot (empty: none).
@export var topples_cue: StringName = &""
## Seconds it then lies there before it fades.
@export var lies_for: float = 1.7
## Falling before its partners (`EnemyBase.partners`), it leaves no piece of this part: the one left is
## brought it (`PhaseLook.brought`), from where it stood. Or, of a body that bursts (`EnemyPhase.bursts`), it
## goes on as one of its pieces.
@export var taken_up: bool = false
## It is the half that comes off its body, or what held the halves together: not drawn while the body's other half stands
## beside it (`Actor.half_of`, `BodyPose.halved`), which wears the same art.
@export var comes_off: bool = false
## Its art stands, its pivot so high over its foot (px): how it falls over as it is brought (`bring`; 0: its art lies
## across, its top to the right).
@export var stands_high: float = 0.0
## It shows its body's gestures (`BodyGesture`): the part all the others hang from.
@export var gestures: bool = false
## Its share of how far its body's staff bends (`BodyGesture.bends`): the pieces of a shaft, each hung from the one below,
## bend it together.
@export var bend_share: float = 0.0
@export var goes_along: bool = false
## The frame it goes in then (below 0: the one it shows).
@export var last_frame: int = -1
## The art it goes in then, as big as its own (null: the one it shows): its eyes shut, say, once its face is gone.
@export var last_texture: Texture2D = null
@export var carries_face: bool = false
@export var over_beams: bool = false
## Where eyes of its own are drawn on it, in shares of its picture (empty: none); a `Face`'s are the face's.
## What is drawn on a body keeps clear of them (`gameplay/feel/status_bodies.gd`).
@export var eyes: Rect2 = Rect2()
@export_group("Entrance")
@export var comes: StringName = &""
@export var buried: float = 0.0
@export var lies: float = 0.0
## It stands on its head until the stage it comes in, its top so far over its foot (px) and `buried` deep in the ground:
## it tugs itself out, twice in vain, leaps, and lands on its foot as the stage ends (0: it does not).
@export var upended: float = 0.0
@export var lights: StringName = &""
@export var unlit: Color = Color(0.42, 0.42, 0.52)
@export_group("")
@export var pose_frames: PackedInt32Array = PackedInt32Array()

## A part that is brought (`bring`; its art lies across, its top to the right) stands where the partner
## stood, falls over its foot in this share of its time, bounces up by that share of the fall, lies until
## that one, then flies so high (px) and turns once more on the way.
const BRING_FALLS: float = 0.2
const BRING_BOUNCE: float = 0.12
const BRING_LIES: float = 0.45
const BRING_ARC: float = 46.0
## An upended part's stage: it is out of the ground at that share of it, and in the air from this one on, so high (px).
const UPENDED_OUT: float = 0.6
const UPENDED_LEAPS: float = 0.66
const UPENDED_ARC: float = 58.0
## How crooked it stands in the ground, and how far each tug rocks it (degrees).
const UPENDED_LEAN: float = 7.0
const UPENDED_ROCKS: float = 9.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How much harder it shudders through a phase change than at a wall hit's start.
const TRANSITION_SHUDDER: float = 1.5
## Seconds of one tap (up and down again).
const TAP_TIME: float = 0.14

## Its place, turn and scale as the scene made it (`take_rest`).
var rest_position: Vector2 = Vector2.ZERO
var rest_rotation: float = 0.0
var rest_scale: Vector2 = Vector2.ONE
## The scene gives it no art: what it shows is given it later, by a phase's look (a fallen partner's body).
var made_bare: bool = false
## Art pixels a world unit of the part it hangs from (its `position` and moves are in them):
## ArtDetail of the parent's texture, 1 under a plain node.
## Its scene draws it lit in a dark room (`RoomBase.LIT_Z`).
var _scene_lit: bool = false
## The layer its scene draws it on.
var _own_z: int = 0
var _parent_detail: float = 1.0
var _rested: bool = false
## Seconds its being brought takes (`bring`; 0: it is in its place), how far into it is, the look's clock
## at its last step, and where in the world it lay.
var _bring_for: float = 0.0
var _brought: float = 0.0
var _bring_clock: float = -1.0
var _lay_at: Vector2 = Vector2.ZERO
## Its scale as made, for art of one art pixel a world unit (`wear`).
var _made_scale: Vector2 = Vector2.ONE
## What it wears instead while it comes up out of the ground (null: it does not).
var _cut: ShaderMaterial = null
var _own_material: Material = null
var _own_shared: bool = false


## Note the part as it stands now as its rest (the look calls it once, before it moves the part).
func take_rest() -> void:
	if _rested:
		return
	_rested = true
	made_bare = texture == null
	rest_position = position
	rest_rotation = rotation
	_own_z = z_index
	# A part drawn at 2x detail (ArtDetail) is drawn at half its size: its node's scale is its
	# detail relative to the part it hangs from, whose art pixels its place and offset are in
	# (a 2x part under a 2x part: scale 1, its numbers in the parent's art pixels).
	var parent_sprite := get_parent() as Sprite2D
	_parent_detail = float(ArtDetail.of(parent_sprite.texture)) if parent_sprite != null and parent_sprite.texture != null else 1.0
	_made_scale = scale * _parent_detail
	rest_scale = _made_scale / float(ArtDetail.of(texture))
	# Drawn at it from now on, so what is measured from the rest (a face riding it) is the drawn one.
	scale = rest_scale
	if over_beams:
		_go_over_beams()


## Take its place over beams, once, as it takes its rest.
func _go_over_beams() -> void:
	draw_over_beams(self)


## Draw `item`, and what it holds, over beams.
static func draw_over_beams(item: CanvasItem) -> void:
	item.z_as_relative = false
	item.z_index = OVER_BEAMS_Z


## The lowest (`way` 1) or highest (`way` -1) y that `sprite`'s art and its parts' reach, `to_feet` being
## its place from the body's feet: its hidden parts' too, as they may come while the body does.
static func reach_of(sprite: Sprite2D, to_feet: Transform2D, way: float) -> float:
	var reach: float = -INF
	if sprite.texture != null:
		var rect: Rect2 = to_feet * sprite.get_rect()
		reach = way * (rect.end.y if way > 0.0 else rect.position.y)
	for i in sprite.get_child_count():
		var part := sprite.get_child(i) as BodyPart
		if part != null:
			reach = maxf(reach, way * reach_of(part, to_feet * part.get_transform(), way))
	return way * reach


## The part of each picture that shows (its opaque pixels' box, as `Sprite2D.get_rect` counts), read once.
static var _opaque: Dictionary[Texture2D, Rect2] = {}


## The box `sprite`'s art shows in, its clear margins left out (a strip of frames: its frame's whole box).
static func opaque_rect(sprite: Sprite2D) -> Rect2:
	var whole: Rect2 = sprite.get_rect()
	if sprite.hframes > 1 or sprite.vframes > 1 or sprite.region_enabled:
		return whole
	if not _opaque.has(sprite.texture):
		var image: Image = ArtPixels.image_of(sprite.texture)
		_opaque[sprite.texture] = Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, whole.size)
	var used: Rect2 = _opaque[sprite.texture]
	return Rect2(whole.position + used.position, used.size)


## Its place on its parent for `drawn_box`: where it is drawn, or will be once it is out of the ground.
func stands_at() -> Transform2D:
	return get_transform()


## The box `sprite`'s art and its shown parts' are drawn in now, `place` being where it stands (empty: none is).
static func drawn_box(sprite: Sprite2D, place: Transform2D) -> Rect2:
	var box := Rect2()
	if not sprite.visible:
		return box
	if sprite.texture != null:
		box = place * opaque_rect(sprite)
	for i in sprite.get_child_count():
		var part := sprite.get_child(i) as BodyPart
		if part != null:
			var one: Rect2 = drawn_box(part, place * part.stands_at())
			if one.has_area():
				box = box.merge(one) if box.has_area() else one
	return box


## Every `BodyPart` under `root` (itself left out), parents before their parts, in the tree's order,
## added to `into`.
static func parts_of(root: Node, into: Array[BodyPart]) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is BodyPart:
			into.append(child as BodyPart)
		parts_of(child, into)


## The frame `pose` shows (see `pose_frames`).
func frame_for(pose: int) -> int:
	var frames: int = hframes * vframes
	if frames <= 1 or pose < 0 or pose >= pose_frames.size() or pose_frames[pose] < 0:
		return 0
	return mini(pose_frames[pose], frames - 1)


## How far up a tap has it at `seconds` on the look's clock, 0 to 1: `taps` quick lifts at the start
## of every `tap_every` seconds, none between.
func tap_lift(seconds: float) -> float:
	var into: float = fmod(seconds, tap_every)
	if into >= TAP_TIME * float(taps):
		return 0.0
	return absf(sin(into / TAP_TIME * PI))


## True for a part that shows its body's wind-up itself (a body of light gathering its glow): the look
## leaves out the flash it lays over the whole body (`CreatureLook.TELEGRAPH_COLOR`).
func shows_windup() -> bool:
	return false


## What this part leaves when its body dies in place of a flying copy of its art (`PartLeaving`; null:
## the copy, `gameplay/feel/remnants.gd`). A new node, its caller's to add, step and free.
func depart() -> PartLeaving:
	if goes_along:
		return PartLeaving.new()
	if plants > 0.0:
		return PartPlanting.of(self, plants)
	if rolls > 0.0:
		return PartRolling.of(self, rolls)
	return PartToppling.of(self, topples) if topples >= 0.0 else null


## Whether it leaves something as its body dies (`depart`) though it is not drawn on it: it lies elsewhere.
func is_elsewhere() -> bool:
	return false


## Whether there is anything of it to see (`last_picture`): its art, or what it draws without any.
func has_picture() -> bool:
	return texture != null


## A copy of it as it goes when its body dies, for what takes its body away. A new node, its caller's to add.
func last_picture() -> Sprite2D:
	var copy := Sprite2D.new()
	copy.texture = last_texture if last_texture != null else texture
	copy.hframes = hframes
	copy.vframes = vframes
	copy.frame = last_frame if last_frame >= 0 else frame
	copy.region_enabled = region_enabled
	copy.region_rect = region_rect
	copy.offset = offset
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return copy


## How far it turns besides what its numbers say (degrees), for a part that moves in a way of its own.
func turned_by(_body: BodyPose) -> float:
	return 0.0


## Its body's phase began (`PhaseLook`), or a snapshot shows the phase it is in (`at_once`: what a phase
## changes over time is changed already): its art, if the look names one for it.
func take_phase(look: PhaseLook, _at_once: bool = false) -> void:
	var art: Texture2D = look.parts.get(StringName(name)) as Texture2D
	if art != null:
		wear(art)


## Back to what it was before any phase (`CreatureLook.sync` puts its art back).
func forget_phases() -> void:
	pass


## Show `art` from now on (null: nothing), at its own detail: a part made with none yet takes the size of
## what it is given.
func wear(art: Texture2D) -> void:
	texture = art
	if _rested and art != null:
		rest_scale = _made_scale / float(ArtDetail.of(art))


## Its partner fell with its foot at `from` (the world), and it is brought to its place in `seconds`
## (`PhaseLook.brought`): it falls over from there, away from this body, lies, then turns through the air
## in an arc and lands as the time is up.
func bring(from: Vector2, seconds: float) -> void:
	_bring_for = maxf(seconds, 0.0)
	_brought = 0.0
	_bring_clock = -1.0
	_lay_at = from


## True while it is on its way (`bring`).
func is_brought() -> bool:
	return _bring_for > 0.0


## It is in its place at once (a snapshot shows its phase).
func brought_already() -> void:
	if _bring_for > 0.0:
		_bring_for = 0.0


## The body's drive as this part feels it: the way its `lean` and `lag` take it (a part on something mirrored
## feels it the other way round: `VanePart`).
func driven_by(body: BodyPose) -> Vector2:
	return body.drive


## Draw the part as `body` says the body moves now.
func show_pose(body: BodyPose) -> void:
	take_rest()
	if comes_off and visible == body.halved:
		visible = not body.halved
	if _scene_lit or z_index == RoomBase.LIT_Z:
		# Down on the floor it lies under whoever it came down on.
		_scene_lit = true
		z_index = 0 if body.landed > 0.5 else RoomBase.LIT_Z
	var loose: float = smoothstep(0.0, 1.0, body.loosened(comes))
	var drive: Vector2 = driven_by(body)
	var degrees: float = lean * drive.x
	degrees += swish * body.going * sin(body.swish_time * TAU * swish_rate)
	degrees += sway * loose * (1.0 - body.going) * sin((body.time * sway_rate - phase) * TAU)
	degrees += slump_turn * body.daze + turned_by(body)
	if lies != 0.0:
		degrees += lies * (1.0 - heaved(body.came(comes)))
	var laid: LyingPose = body.lying
	degrees += (body.bent + (laid.bent if laid != null else 0.0)) * bend_share
	var at: Vector2 = -drive * lag
	at.y += slump * body.daze
	if gestures:
		degrees += body.tipped - rad_to_deg((get_parent() as Node2D).rotation) * body.landed
		at.y += body.dug - body.lifted - body.hopped()
		degrees += body.teetered()
		at += body.thrown + body.tips_round - body.tips_round.rotated(deg_to_rad(body.tipped))
		if body.spun != 0.0:
			# Round a point of its own: its foot goes round that.
			var middle := Vector2(0.0, -body.spun_at)
			at += (middle - middle.rotated(deg_to_rad(body.spun))).rotated(deg_to_rad(degrees))
			degrees += body.spun
		if body.quivers > 0.05:
			at += Vector2(sin(body.time * SHAKE_RATE.x), 0.4 * cos(body.time * SHAKE_RATE.y)) * body.quivers
		if laid != null:
			degrees += laid.turn
			at.y -= laid.lifted
			at += Vector2(sin(body.time * SHAKE_RATE.x), 0.4 * cos(body.time * SHAKE_RATE.y)) * laid.quiver
	if bob != 0.0:
		at.y += bob * loose * sin((body.time * bob_rate - phase) * TAU)
	if upended > 0.0:
		var over: float = _upended_turn(body)
		var middle := Vector2(0.0, -upended * 0.5)
		at += middle - middle.rotated(deg_to_rad(over)) + _upended_at(body)
		degrees += over
	elif buried > 0.0:
		at += _under_ground(body)
	if lights != &"":
		_light_up(body.came(lights))
	if tap > 0.0 and taps > 0 and tap_every > 0.0 and body.pose == BodyPose.Pose.IDLE:
		at.y -= tap * (1.0 - body.going) * tap_lift(body.time)
	var stretch: Vector2 = Vector2(1.0 + squash * body.going, 1.0 - squash * body.going)
	if gestures and body.pressed != 0.0:
		stretch *= Vector2(1.0 + PRESSED_WIDER * body.pressed, 1.0 - body.pressed)
	if gestures and body.away > 0.0:
		stretch.y *= 1.0 - body.away
	if gestures and laid != null:
		stretch.y *= laid.long
	if gestures:
		# Flat on the floor it lies under everybody's feet.
		if laid != null and laid.flat > 0.5:
			z_index = PartToppling.LIES_Z
		elif z_index == PartToppling.LIES_Z:
			z_index = _own_z
	var wall: float = body.wall_share()
	if wall > 0.0 and wall_squash > 0.0:
		# Squashed along the way it hit, then stretched, dying away.
		var through: float = body.wall_through()
		var amount: float = wall_squash * sin(through * TAU) * wall
		if absf(body.wall_dir.x) >= absf(body.wall_dir.y):
			stretch *= Vector2(1.0 - amount, 1.0 + amount)
		else:
			stretch *= Vector2(1.0 + amount, 1.0 - amount)
	var shake: float = shudder * (wall + (TRANSITION_SHUDDER if body.pose == BodyPose.Pose.TRANSITION else 0.0))
	if shake > 0.0:
		at += Vector2(sin(body.time * SHAKE_RATE.x), cos(body.time * SHAKE_RATE.y)) * shake
	# Its moves are world units; its place is in its parent's art pixels.
	var place: Vector2 = rest_position + (at * _parent_detail).round()
	var turn: float = rest_rotation + deg_to_rad(degrees)
	var size: Vector2 = rest_scale * stretch
	if _bring_for > 0.0:
		_brought += maxf(body.time - _bring_clock, 0.0) if _bring_clock >= 0.0 else 0.0
		_bring_clock = body.time
		var through: float = minf(_brought / _bring_for, 1.0)
		if through >= 1.0:
			_bring_for = 0.0
		else:
			var way: float = smoothstep(BRING_LIES, 1.0, through)
			var over := get_parent() as Node2D
			var side: float = -1.0 if over.global_position.x > _lay_at.x else 1.0
			var lying: float = -PI * 0.5 + side * PI * 0.5 * _fallen(through / BRING_FALLS)
			var half: float = stands_high if stands_high > 0.0 else 0.5 * float(texture.get_width()) / float(hframes * ArtDetail.of(texture)) if texture != null else 0.0
			var lay: Vector2 = over.global_transform.affine_inverse() * (_lay_at + half * Vector2.from_angle(lying))
			place = lay.lerp(place, way) + Vector2.UP * BRING_ARC * _parent_detail * 4.0 * way * (1.0 - way)
			turn = lerpf(lying + (PI * 0.5 if stands_high > 0.0 else 0.0) - over.global_rotation, turn + side * TAU, way)
	if position != place:
		position = place
	if rotation != turn:
		rotation = turn
	if scale != size:
		scale = size
	var shown: int = frame_for(body.pose)
	if hframes * vframes > 1 and frame != shown:
		frame = shown


## How far up a toppled part has heaved itself, `share` of its stage gone by (0 lying, 1 upright): twice a
## little way and back down, then up, a little too far, and still.
static func heaved(share: float) -> float:
	if share < HEAVE_TRIES.x:
		return HEAVE_FAR.x * sin(share / HEAVE_TRIES.x * PI)
	if share < HEAVE_TRIES.y:
		return HEAVE_FAR.y * sin((share - HEAVE_TRIES.x) / (HEAVE_TRIES.y - HEAVE_TRIES.x) * PI)
	var left: float = 1.0 - (share - HEAVE_TRIES.y) / (1.0 - HEAVE_TRIES.y)
	return 1.0 - left * left * ((HEAVE_OVER + 1.0) * left - HEAVE_OVER)


## How far over a part that falls has come (0 upright, 1 flat), `share` of its fall gone by: faster and
## faster, then one small bounce.
static func _fallen(share: float) -> float:
	if share < 0.7:
		return pow(maxf(share, 0.0) / 0.7, 3.0)
	return 1.0 - BRING_BOUNCE * sin(clampf((share - 0.7) / 0.3, 0.0, 1.0) * PI)


## How far from its place the ground still holds it, cut at the floor's line while it does.
func _under_ground(body: BodyPose) -> Vector2:
	var came: float = body.came(comes)
	if came >= 1.0:
		_cut_at_floor(body.dug > 0.0, body.floor_y, body)
		return Vector2.ZERO
	_cut_at_floor(true, body.floor_y, body)
	var up: float = came - HEAVE * sin(came * TAU * HEAVES)
	var tremble: float = sin(body.time * SHAKE_RATE.x) * TREMBLE if came > 0.0 else 0.0
	return Vector2(tremble, (buried + (body.passage.below() if body.passage != null else 0.0)) * (1.0 - up))


## How far an upended part is turned over still (degrees): crooked in the ground, rocked by its tugs, then once over.
func _upended_turn(body: BodyPose) -> float:
	var came: float = body.came(comes)
	if came >= 1.0:
		return 0.0
	var tug: float = heaved(minf(came / UPENDED_OUT, HEAVE_TRIES.y)) if came < UPENDED_OUT else 0.0
	var crooked: float = 180.0 + UPENDED_LEAN - UPENDED_ROCKS * tug / HEAVE_FAR.y
	return crooked * (1.0 - smoothstep(UPENDED_LEAPS, 1.0, came))


## How deep it still is in the ground, or how high in the air: cut at the floor's line while it is in it.
func _upended_at(body: BodyPose) -> Vector2:
	var came: float = body.came(comes)
	_cut_at_floor(came < UPENDED_OUT or body.dug > 0.0, body.floor_y, body)
	if came >= 1.0:
		return Vector2.ZERO
	if came < UPENDED_OUT:
		var tremble: float = sin(body.time * SHAKE_RATE.x) * TREMBLE if came > 0.0 else 0.0
		return Vector2(tremble, buried * (1.0 - clampf(heaved(came / UPENDED_OUT), 0.0, 1.0)))
	var leap: float = clampf((came - UPENDED_LEAPS) / (1.0 - UPENDED_LEAPS), 0.0, 1.0)
	return Vector2(0.0, -UPENDED_ARC * 4.0 * leap * (1.0 - leap))


## Draw only what is over the floor's line `floor_line` (the world's y) while `on`: by a material
## worn meanwhile, the one all of `body`'s parts share so that they stay one draw call (null: its own). A part drawn by a shader of its own leaves the rest out itself.
func _cut_at_floor(on: bool, floor_line: float, body: BodyPose = null) -> void:
	if not on:
		if _cut != null:
			material = _own_material
			use_parent_material = _own_shared
			LitArt.again(self)
			_cut = null
		return
	if _cut == null:
		_own_material = material
		_cut = body.floor_cut() if body != null else ShaderMaterial.new()
		_cut.shader = GROUND_CUT
		material = _cut
		# A part that shares its parent's material would not wear its own.
		_own_shared = use_parent_material
		use_parent_material = false
	_cut.set_shader_parameter(&"floor_y", floor_line + FLOOR_UNDER)


## Hold it back at the floor's line `floor_line` (the world's y) while `on`, for a look that brings its body up out of
## the ground itself (`LineLook`).
func hold_at_floor(on: bool, floor_line: float) -> void:
	_cut_at_floor(on, floor_line)


## What it is cut at the floor's line with while the ground still holds it (null: it is out).
func ground_cut() -> Material:
	return _cut


## Whether it is there as its body stands (false: only in a moment of its own, `MomentPart`), so a copy of the body
## and an elite's ring go by it.
func stands() -> bool:
	return true


## True while the face that rides this part sleeps, its eyes shut (`carries_face`).
func face_sleeps() -> bool:
	return false


## Dark until it is lit, flaring as it is.
func _light_up(lit: float) -> void:
	var shown: Color = unlit.lerp(Color.WHITE, lit) * (1.0 + FLARE * sin(lit * PI))
	shown.a = 1.0
	if self_modulate != shown:
		self_modulate = shown
