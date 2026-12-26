class_name MomentsPlayer
extends Node2D
## Plays the moments of a layered body (`BodyMoments`) by hand, with no run and no fight: its art, its face and
## the ending it leaves, stepped a frame at a time by whoever holds it. It poses the body by the states a fight
## would give it (`BodyPose`), so what it shows is what the game draws.

const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const FULL_SPEED: float = 220.0
## Seconds before its cap comes off for a light.
const LEADS: float = 0.3

var moments: BodyMoments = null
var now: BodyMoment = null
var into: float = 0.0
var pose: BodyPose = null
var parts: Array[BodyPart] = []

var _staff: StaffPoses = StaffPoses.new(null)
var _spell: CompiledSpell = null
var _row: PackedFloat32Array = PackedFloat32Array()
var _look: CreatureLook = null
var _sprite: Sprite2D = null
var _face_art: FaceArt = null
var _face_part: BodyPart = null
var _face_rest: Transform2D = Transform2D.IDENTITY
var _anchor: Vector2 = Vector2.ZERO
var _middle: Vector2 = Vector2.ZERO
var _eyes: Sprite2D = null
var _brows: Sprite2D = null
var _remnants: Node2D = null
var _scene: Node = null
var _changed: bool = false
var _gone: bool = false
var _last_at: Vector2 = Vector2.ZERO
var _home: Vector2 = Vector2.ZERO


static func of(list: BodyMoments) -> MomentsPlayer:
	var player := MomentsPlayer.new()
	player.moments = list
	return player


func _exit_tree() -> void:
	if _scene != null:
		_scene.free()
		_scene = null


## Start the moment `id`, the body made anew at `at`.
func play(id: StringName, at: Vector2 = Vector2.ZERO) -> void:
	for child in get_children():
		child.free()
	if _scene != null:
		_scene.free()
	now = moments.moment(id)
	into = 0.0
	_changed = false
	_gone = false
	_home = at
	position = at
	_last_at = at
	if moments.leaves != null:
		var left := Sprite2D.new()
		left.texture = moments.leaves
		left.scale = Vector2.ONE / float(ArtDetail.of(moments.leaves))
		left.top_level = true
		left.global_position = at + moments.leaves_at
		left.z_index = -1
		add_child(left)
	_scene = moments.body.instantiate()
	_look = _scene.get_node(^"CreatureLook") as CreatureLook
	_sprite = _scene.get_node(^"Sprite") as Sprite2D
	_sprite.owner = null
	_scene.remove_child(_sprite)
	add_child(_sprite)
	parts = [] as Array[BodyPart]
	BodyPart.parts_of(_sprite, parts)
	pose = BodyPose.new()
	pose.aim = now.aim.normalized()
	pose.passage = moments.entrance if now.enters else null
	pose.floor_y = at.y
	pose.charges = now.charges
	_spell = null
	if now.carrier != null:
		_spell = CompiledSpell.new()
		_spell.staff_pose = now.carrier.packed_pose()
		_row.resize(StandInView.SIZE)
	for part in parts:
		part.take_rest()
		for at_phase in (now.phase - 1 if now.changes else now.phase):
			part.take_phase(moments.looks[at_phase], true)
	_wear_face()
	for part in parts:
		part.show_pose(pose)
	_remnants = RemnantsScript.new() as Node2D
	_remnants.top_level = true
	add_child(_remnants)
	step(0.0001)


func _wear_face() -> void:
	var face := _scene.get_node_or_null(^"Face") as Face
	_eyes = null
	if face == null or face.art == null:
		return
	_face_art = face.art
	_anchor = face.anchor
	_middle = face.middle
	for part in parts:
		if part.carries_face:
			_face_part = part
			_face_rest = _in_body(part).affine_inverse()
	_eyes = _layer(_face_art.eyes, _face_art.eyes_origin)
	_brows = _layer(_face_art.brows, _face_art.brows_origin)


func _layer(sheet: Texture2D, origin: Vector2) -> Sprite2D:
	var layer := Sprite2D.new()
	layer.centered = false
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Face._draw_sheet(layer, sheet, origin, _face_art.frame)
	add_child(layer)
	return layer


func _in_body(node: Node2D) -> Transform2D:
	return global_transform.affine_inverse() * node.global_transform


## `delta` on. False once the moment is over.
func step(delta: float) -> bool:
	into += delta
	var cast_at: float = now.wind_up
	var share: float = clampf(into / cast_at, 0.0, 1.0) if cast_at > 0.0 and into < cast_at else 0.0
	if now.aim_to != Vector2.ZERO:
		pose.aim = now.aim.slerp(now.aim_to, smoothstep(0.25, 0.75, into / now.seconds)).normalized()
	position = _home
	var moving: bool = false
	if now.move_seconds > 0.0 and into >= cast_at:
		var gone: float = clampf((into - cast_at) / now.move_seconds, 0.0, 1.0)
		position += now.moves * gone
		moving = gone < 1.0
	var velocity: Vector2 = (position - _last_at) / delta if delta > 0.001 else Vector2.ZERO
	_last_at = position
	var change: BodyGesture = _change()
	pose.progress = share
	pose.pose = _pose_now(share, moving, change != null)
	pose.charges = now.charges if now.charges_to < 0 or into < cast_at else now.charges_to
	pose.hurting = now.pose == BodyPose.Pose.HURT and into > 0.15 and into < 0.4
	pose.daze = move_toward(pose.daze, 1.0 if now.dazed and into < now.seconds - 0.5 else 0.0, BodyPose.DAZE_RATE * delta)
	pose.time += delta
	pose.whole = lerpf(now.whole.x, now.whole.y, clampf(into / now.seconds, 0.0, 1.0))
	pose.floor_y = global_position.y
	pose.into = into
	_put_out()
	pose.move(velocity, FULL_SPEED, Vector2.ZERO, delta)
	_swing_staff()
	if change != null:
		pose.gesture(change, delta, clampf(into / moments.change_seconds, 0.001, 1.0))
	else:
		pose.gesture(_gesture(now.cue) if share > 0.0 else null, delta)
	if now.dies and into > 0.6 and not _gone:
		_gone = true
		_remnants.call("leave", _sprite, _sprite.global_position + Vector2(0.0, -52.0), global_position.y)
		_sprite.visible = false
	for part in parts:
		part.show_pose(pose)
	_show_face(share)
	_remnants.call("step", delta)
	return into < now.seconds


## Its cap off, over a flame and back on, as `Snuffing` goes through it.
func _put_out() -> void:
	if now.snuffs == null:
		return
	pose.snuff_at = _home + now.flame_at
	var left: float = into - LEADS
	pose.snuff_stage = Snuffing.Stage.NONE
	for stage: Array in [[Snuffing.Stage.LOWERS, now.snuffs.lower_seconds], [Snuffing.Stage.COVERS, now.snuffs.cover_seconds], [Snuffing.Stage.RAISES, now.snuffs.raise_seconds]]:
		if left >= 0.0 and left < float(stage[1]):
			pose.snuff_stage = stage[0]
			pose.snuff_share = left / float(stage[1])
		left -= float(stage[1])


## Turn the staff its body goes round with, as its carrier's animation does.
func _swing_staff() -> void:
	if _spell != null and _staff.read_stand_in(_spell, into, now.wind_up, now.swings_for(), pose.aim, 1, _row, 0):
		pose.swing.read(pose.aim.angle() + _row[StaffPoses.Look.TURN], 1, false)
	else:
		pose.swing.lose()


func _pose_now(share: float, moving: bool, changing: bool) -> BodyPose.Pose:
	if changing:
		return BodyPose.Pose.TRANSITION
	if now.pose == BodyPose.Pose.HURT and into > 0.15 and into < 0.4:
		return BodyPose.Pose.HURT
	if share > 0.0:
		return BodyPose.Pose.WINDUP
	return BodyPose.Pose.MOVE if moving else BodyPose.Pose.IDLE


## What it does through the change into its phase, while that lasts (null: it is over, or none).
func _change() -> BodyGesture:
	if not now.changes or into >= moments.change_seconds:
		return null
	var look: PhaseLook = moments.looks[now.phase - 1]
	if not _changed:
		_changed = true
		for part in parts:
			part.take_phase(look)
	return _gesture(look.change)


func _gesture(cue: StringName) -> BodyGesture:
	for one: BodyGesture in _look.gestures:
		if one.cue == cue:
			return one
	return null


func _show_face(share: float) -> void:
	if _eyes == null:
		return
	_eyes.visible = not _gone
	_brows.visible = not _gone
	var row: int = 0
	for at in now.phase:
		if moments.looks[at].face_row >= 0 and (at < now.phase - 1 or not now.changes or into > 0.3):
			row = moments.looks[at].face_row
	if pose.daze > 0.5 and _face_art.dazed_row >= 0:
		row = _face_art.dazed_row
	var look := Vector2i(Face._lean(pose.aim.x), Face._lean(pose.aim.y))
	var cut: Material = _face_part.ground_cut()
	var under: bool = now.enters and cut != null
	var mood: Face.Mood = Face.Mood.NEUTRAL
	if pose.daze > 0.5 or pose.pose == BodyPose.Pose.HURT:
		mood = Face.Mood.WORRIED
	elif share > 0.0 or pose.pose == BodyPose.Pose.TRANSITION:
		mood = Face.Mood.FURIOUS
	_eyes.frame_coords = Vector2i(Face.BLINK_COLUMN if under or (pose.acting != null and pose.acting.shuts_eyes) else (look.y + 1) * 3 + look.x + 1, mini(row, _eyes.vframes - 1))
	# (As the game does: brows of one row stay on it.)
	_brows.frame_coords = Vector2i(mood, mini(row, _brows.vframes - 1))
	_eyes.material = cut
	_brows.material = cut
	var place: Vector2 = (_in_body(_face_part) * (_face_rest * (_anchor + _middle)) - _middle).round()
	# Its middle rides the part; the face itself stays upright.
	_eyes.position = place
	_brows.position = place
