class_name ActorLook
extends Node2D
## The base of an actor's looks (actors G4, docs/milestones/M2-actors.md, "The components"): the
## wizard's (gameplay/player, G7) and a creature's (gameplay/ai, G6). A look reads the actor's view
## row (`seen`, `Actor.seen`: perf plan T4-10d, gameplay/actor/README.md, "A body's view row") and
## draws it; it changes nothing the game plays by. The actor calls `setup` once in its `_ready`,
## `step` last in every step, after the body's velocity is set, and `sync` after a snapshot gave
## the body its state back; a look has no process callback of its own. A still body is never
## stepped (props W2), so the one exception is a look that animates on its own while its body is
## still (a prop's flickering layer, props W7): it may run `_process`, on the view's clock, only
## while it animates, and must say `VIEW_ONLY`.

## The staff animations (`Spells.poses().staff_pose` and the rest: the carrier card's `staff_pose`, played
## for the actor's own cast) every look shows the same way through `apply_pose` and `pose_offset`:
## the body lifted, pushed along the aim and shaking, stretched along the aim, glowing in the
## infusion's colour (else the ramp's) and the face's brows in the animation's mood. Only the turn
## and the land are the look's own (a wizard's head sheet has 16 directions and a tip to land; a
## creature's sprite has neither).
## Meta of a material a body's sprite wears for a moment only (this look's glow): not the sprite's own look.
const PASSING: StringName = &"passing"
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## The shots' sprite shader (core/README.md, "The shot shaders"): the body's glow keeps the
## sprite's own colours (`core_override` alpha 0) and adds light round it.
const SPRITE_SHADER: Shader = preload("res://core/projectiles/shot_sprite.gdshader")
## How bright the body's glow is at an animation's full glow (`Spells.poses().staff_glow` 1).
const POSE_GLOW: float = 1.6
## How fast a shaking body jitters (radians a second on each axis, out of step).
const SHAKE_RATE: Vector2 = Vector2(97.0, 83.0)
## The brows an animation's mood (`Spells.poses().staff_mood`) shows, by its name, renewed each step for
## this long while the animation says so (it fades right after).
const POSE_MOODS: Dictionary = {&"raised": Face.Mood.RAISED, &"angry": Face.Mood.ANGRY, &"furious": Face.Mood.FURIOUS, &"worried": Face.Mood.WORRIED}
const POSE_MOOD_SECONDS: float = 0.08
## `pose_offset`'s, `pose_scale`'s and `apply_pose`'s `dir` when the caller has not read `pose_dir()`.
const UNREAD: Vector2 = Vector2.INF

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The actor this look draws (set by `setup`), and its view row (`Actor.seen`, gameplay/actor/
## body_view.gd; perf plan T4-10d): a look reads the row (`seen.aim`, `seen.is_downed()`), never the
## body's own members or its components, which a tick may be writing as the frame is drawn. Of the
## body itself it reads what no step writes (its id, its services, its data, its ramp, the points of
## its art) and its node (where it is drawn).
var actor: Actor = null
var seen: BodyView = null
## The body's material while its animation glows (made the first time), and whether the body is
## stretched by its animation (to put its scale back once when it ends).
var _glow_material: ShaderMaterial = null
var _pose_stretched: bool = false
## The Spells `pose_dir` last read its staff animations from, that runtime's view (asked once a
## Spells) and the `StaffPoses` the view names now (read from it each time: the runtime's, or the
## view's copy while it is detached).
var _poses_of: Node = null
var _spells_seen: SpellsView = null
var _poses: StaffPoses = null
## The glow's colour and strength last set on `_glow_material` (NaN: none yet).
var _glow_colour_set: Color = Color(NAN, NAN, NAN, NAN)
var _glow_set: float = NAN
## Where the staff animation as `pose_dir` last read it starts in its poses' table
## (`StaffPoses.look_row`: `look_rows`, in `StaffPoses.Look`'s order). Read only after this step's
## `pose_dir()` was not zero: `dir` handed to the getters below is always that.
var _pose_row: int = 0


func setup(owner_actor: Actor) -> void:
	actor = owner_actor
	seen = owner_actor.seen if owner_actor != null else null


## The place its body stands in now (`LaidPlaces`), for the shared texture page its art is drawn from
## (`TexturePage`). Asked once, as a look is set up: a body that walks on into another place keeps its page.
func page_place() -> StringName:
	var grid: RoomGrid = actor.projectiles.grid() if actor != null and actor.projectiles != null else null
	return LaidPlaces.of_piece(grid.place_at(seen.place_seen()) if grid != null else RoomGrid.NO_PLACE)


## What its body is doing, for a look that keeps it (`BodyPose`; null: none).
func body() -> BodyPose:
	return null


## How far this look has its body's sprite from its rest now (px: a hop, a cast's push).
func pushed() -> Vector2:
	return Vector2.ZERO


## How far from the body's hand its wind-up is drawn now, in the world's pixels (`BodyView.cast_rise`).
## Drawing only: the cast, its lane and its hits start at the hand.
func cast_rise() -> Vector2:
	return Vector2.ZERO


## What it draws of its body outside its `Sprite`, in the world (empty: nothing): a hook on a line. What asks where the
## body is drawn counts it (`gameplay/feel/drawn_bosses.gd`).
func drawn_box() -> Rect2:
	return Rect2()


## Show the actor as it is now, after a snapshot gave it its state back: what the look follows from
## moments it was told of (a prop's state) is read again, and no moment plays. The base has none.
func sync() -> void:
	pass


## Draw the actor as it is after this step (`delta` seconds). The base draws nothing.
func step(_delta: float) -> void:
	pass


## The aim the actor's staff animation turns from, or zero while it plays none (or it is down).
##
## Asked by every look every drawn frame: all of it is read at once (`StaffPoses.look_row`, through
## the poses kept from its Spells: `_poses_of`), into its row of the poses' table, which
## `pose_offset`, `pose_scale`, `apply_pose` and `pose_turn` show when handed this step's `dir`
## (performance, 2026-11-28: each read of a getter walked to the animation's memo again). In the
## frame's looks pass (`Actor.step_all_looks`) the row was read for every body in one call
## (`StaffPoses.begin_looks`, perf plan F4).
func pose_dir() -> Vector2:
	if actor == null or actor.spells == null:
		return Vector2.ZERO
	if actor.spells != _poses_of:
		_poses_of = actor.spells
		_spells_seen = actor.spells.view
	# The animations as the views read them (`SpellsView.poses`: the runtime's, or its view's copy).
	_poses = _spells_seen.poses
	if _poses == null or seen.is_down():
		return Vector2.ZERO
	var row: int = _poses.look_row(actor.id)
	if row < 0:
		return Vector2.ZERO
	_pose_row = row
	return Vector2(_poses.look_rows[row + StaffPoses.Look.DIR_X], _poses.look_rows[row + StaffPoses.Look.DIR_Y])


## The staff animations this step's `pose_dir()` read (null before the first): what a look reads
## its animation's other channels from (`staff_form`, `staff_land`, ...) while that was not zero.
func shown_poses() -> StaffPoses:
	return _poses


## The turn (radians) of the animation `dir` (this step's `pose_dir()`, not zero) plays now: its
## `StaffPoses.staff_pose` x.
func pose_turn() -> float:
	assert(_poses != null, "pose_turn: asked before this step's pose_dir()")
	return _poses.look_rows[_pose_row + StaffPoses.Look.TURN]


## The way the animation `dir` (as for `pose_turn`) swings its staff: 1 clockwise, -1 back.
func pose_side() -> int:
	assert(_poses != null, "pose_side: asked before this step's pose_dir()")
	return _poses.staff_side(actor.id)


## Which way the blow its staff plays its animation for points now (radians: a swing, a rake of claws), as its trail is
## drawn, which the animation follows a tick or two later; NAN while none is out.
func blade_heading() -> float:
	var tag: int = _poses.played_tag(actor.id)
	var heading: float = _heading_in(_spells_seen.swings(), tag)
	return heading if not is_nan(heading) else _heading_in(_spells_seen.rakes(), tag)


func _heading_in(blows: SwingView, tag: int) -> float:
	for at in blows.rows:
		if blows.on[at] != 0 and blows.actor[at] == actor.id and blows.tag[at] == tag:
			return blows.dir[at].angle() + blows.turned[at] * float(blows.side[at])
	return NAN


## How far the animation moves the body now: up by its lift, along the aim by its push and about by
## its shake (at `time`, the look's own clock), in whole pixels; zero while it plays none.
##
## `dir` is `pose_dir()` when the caller read it already this step (a look asks several of these a
## step: `UNREAD` reads it here).
func pose_offset(time: float, dir: Vector2 = UNREAD) -> Vector2:
	if dir == UNREAD:
		dir = pose_dir()
	if dir.is_zero_approx():
		return Vector2.ZERO
	return shift_of(dir, _poses.look_rows[_pose_row + StaffPoses.Look.LIFT], _poses.look_rows[_pose_row + StaffPoses.Look.PUSH], _poses.look_rows[_pose_row + StaffPoses.Look.SHAKE], time)


## How far an animation aimed along `dir` moves a body: up by `lift`, along the aim by `push` and
## about by `shake` (at `time`), in whole pixels. One rule for every body that plays one (an actor's,
## and the stand-in of a carrier no staff holds: Feel's `stand_ins.gd`).
static func shift_of(dir: Vector2, lift: float, push: float, shake: float, time: float) -> Vector2:
	var jitter: Vector2 = Vector2(sin(time * SHAKE_RATE.x), cos(time * SHAKE_RATE.y)) * shake
	return (Vector2(0.0, -lift) + dir * push + jitter).round()


## The body's scale for the animation's stretch: longer along the axis its aim runs most along,
## thinner across (its area kept), squashed for a negative stretch; one while it plays none.
func pose_scale(dir: Vector2 = UNREAD) -> Vector2:
	if dir == UNREAD:
		dir = pose_dir()
	if dir.is_zero_approx():
		return Vector2.ONE
	return stretch_of(dir, _poses.look_rows[_pose_row + StaffPoses.Look.STRETCH])


## A body's scale for an animation's `stretch` along `dir`: longer along the axis the aim runs most
## along, thinner across (its area kept), squashed for a negative one.
static func stretch_of(dir: Vector2, stretch: float) -> Vector2:
	var along: float = maxf(1.0 + stretch, 0.2)
	if absf(dir.x) >= absf(dir.y):
		return Vector2(along, 1.0 / along)
	return Vector2(1.0 / along, along)


## Shows the animation's stretch (unless `keep_scale`: another look owns the scale, a dash),
## glow and mood on `sprite` and `face` (either may be null). Feel's flash on a hit keeps the
## sprite while it shows; the glow takes it back after, and gives it up when it ends. `dir` as for
## `pose_offset`.
func apply_pose(sprite: Sprite2D, face: Face, keep_scale: bool, dir: Vector2 = UNREAD) -> void:
	if dir == UNREAD:
		dir = pose_dir()
	var posing: bool = not dir.is_zero_approx()
	# While it plays none the scale is one, so only a body it stretched has its scale put back.
	# (An animation with no stretch leaves an unstretched body as it is.)
	if sprite != null and not keep_scale and (posing or _pose_stretched) and (_pose_stretched or _poses.look_rows[_pose_row + StaffPoses.Look.STRETCH] != 0.0):
		var scale_now: Vector2 = pose_scale(dir)
		if scale_now != Vector2.ONE or _pose_stretched:
			_pose_stretched = scale_now != Vector2.ONE
			# Times its art's detail: a 2x sprite is drawn at half its size (ArtDetail). Set only
			# when it changed (each set moves the body's children too).
			var drawn: Vector2 = scale_now * ArtDetail.draw_scale(sprite.texture)
			if sprite.scale != drawn:
				sprite.scale = drawn
	if sprite != null:
		_apply_glow(sprite, _poses.look_rows[_pose_row + StaffPoses.Look.GLOW] if posing else 0.0)
	if face != null and posing:
		var mood: int = roundi(_poses.look_rows[_pose_row + StaffPoses.Look.MOOD])
		if mood > 0:
			var mood_name: StringName = CarrierCard.POSE_MOODS[mood - 1]
			if POSE_MOODS.has(mood_name):
				face.show_mood(POSE_MOODS[mood_name] as Face.Mood, POSE_MOOD_SECONDS)


## `apply_pose` then `pose_offset`, for a look that shows both every step: at once while no
## animation plays (`dir`, `pose_dir()` read this step, is zero) and none is left on `sprite` to
## put back (its stretch, its glow).
func show_pose(sprite: Sprite2D, face: Face, keep_scale: bool, time: float, dir: Vector2) -> Vector2:
	if dir.is_zero_approx() and not _pose_stretched and not is_glowing(sprite):
		return Vector2.ZERO
	apply_pose(sprite, face, keep_scale, dir)
	return pose_offset(time, dir)


## True while the body glows with its animation.
func is_glowing(sprite: Sprite2D) -> bool:
	return sprite != null and _glow_material != null and sprite.material == _glow_material


func _apply_glow(sprite: Sprite2D, glow: float) -> void:
	if glow <= 0.0:
		if _glow_material != null and sprite.material == _glow_material:
			sprite.material = null
			LitArt.again(sprite)
		return
	if sprite.material != null and sprite.material != _glow_material:
		return
	if _glow_material == null:
		_glow_material = ShaderMaterial.new()
		_glow_material.shader = SPRITE_SHADER
		_glow_material.set_shader_parameter(&"in_room", 1.0)
		_glow_material.set_meta(PASSING, true)
		_glow_material.set_shader_parameter(&"core_override", Color(0.0, 0.0, 0.0, 0.0))
	# The infusion's colour when it has one, else the actor's ramp's (read with the glow: `pose_dir`).
	# Each set only when it changed (a glowing body is drawn every frame, each set a call to the
	# renderer).
	var tint: Color = Color(_poses.look_rows[_pose_row + StaffPoses.Look.TINT_R], _poses.look_rows[_pose_row + StaffPoses.Look.TINT_G], _poses.look_rows[_pose_row + StaffPoses.Look.TINT_B], _poses.look_rows[_pose_row + StaffPoses.Look.TINT_A])
	var colour: Color = ProjectilesScript.ramp_light(actor.ramp) if tint.is_equal_approx(Color.WHITE) else Color(tint.r, tint.g, tint.b, 1.0)
	if colour != _glow_colour_set:
		_glow_colour_set = colour
		_glow_material.set_shader_parameter(&"glow_color", colour)
	if glow * POSE_GLOW != _glow_set:
		_glow_set = glow * POSE_GLOW
		_glow_material.set_shader_parameter(&"sprite_glow", _glow_set)
	if sprite.material != _glow_material:
		sprite.material = _glow_material

