extends "res://tests/support/suite.gd"
## The wooden strays in loose parts (docs/milestones/enemy-looks.md, set 1): the Cinder Rod's flames lick,
## flare with its wind-up, sink in a daze and go out as it dies; the Storm Fork's arcs climb between its
## opening prongs, and it comes in lit part by part; the Spitter's beak gapes over a filling throat; the
## Tomb Cudgel's stone tips back from its aim and lights its carving. And every living staff whips into its
## aim as its cast leaves, not as its wind-up begins.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const Materialize := preload("res://gameplay/feel/spawn_motions/materialize.gd")
const ROD: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const FORK: EnemyBase = preload("res://content/enemies/storm_fork/storm_fork.tres")
const SPITTER: EnemyBase = preload("res://content/enemies/spitter/spitter.tres")
const CUDGEL: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")

var _world: Fixture = null


func before_each() -> void:
	_world = Fixture.new(root, 1)


func after_each() -> void:
	_world.free_all()


func _look(data: EnemyBase) -> CreatureLook:
	var body: Actor = _world.enemy(data.scene, data, Vector2(-300.0, 0.0))
	return body.get_node(^"CreatureLook") as CreatureLook


func _part(look: CreatureLook, named: String) -> StaffPart:
	return look.sprite.find_child(named, true, false) as StaffPart


## `look` stepped `frames` frames aiming right, `progress` through a wind-up (below 0: none).
func _pose(look: CreatureLook, frames: int, progress: float, dazed: bool = false) -> void:
	var motion: StaffMotion = look.motion()
	var body: BodyPose = look.body()
	body.aim = Vector2.RIGHT
	for i in frames:
		motion.step(1.0 / 60.0, Vector2.ZERO, Vector2.RIGHT, progress, dazed, true, false, false)
		for part in look.parts():
			part.show_pose(body)


func test_the_cinder_rods_flames_flare_and_sink() -> void:
	var look: CreatureLook = _look(ROD)
	var flame := _part(look, "Flame") as FlamePart
	check(flame != null, "its flames are FlameParts")
	var heights := PackedFloat32Array()
	for i in 90:
		_pose(look, 1, -1.0)
		heights.append(flame.scale.y)
	var most: float = Array(heights).max()
	var least: float = Array(heights).min()
	check(most - least > 0.1 * flame.rest_scale.y, "it licks (%f to %f)" % [least, most])
	for i in range(1, heights.size()):
		check(absf(heights[i] - heights[i - 1]) < 0.06, "smoothly (%f)" % absf(heights[i] - heights[i - 1]))
	# They hang from the great flame, in its art's pixels.
	for named: String in ["FlameLeft", "FlameRight"]:
		var off: float = absf(_part(look, named).global_position.x - flame.global_position.x)
		check(absf(off - 5.0) < 1.0, "%s beside it (%f)" % [named, off])
	_pose(look, 60, 1.0)
	check(flame.scale.y > 1.4 * flame.rest_scale.y, "wound up, it flares (%f)" % flame.scale.y)
	check(flame.self_modulate.g < 0.7, "and the glow leaves them red")
	_pose(look, 90, -1.0)
	check(flame.scale.y < 1.3 * flame.rest_scale.y, "and is itself again after (%f)" % flame.scale.y)
	check_equal(flame.self_modulate, Color.WHITE, "in their own colours again")
	_pose(look, 90, -1.0, true)
	check(flame.scale.y < least, "dazed, it burns low")


func test_its_flames_go_out_as_it_dies() -> void:
	var look: CreatureLook = _look(ROD)
	_pose(look, 30, -1.0)
	var remnants := own(RemnantsScript.new()) as RemnantsScript
	root.add_child(remnants)
	check(remnants.leave(look.sprite, Vector2(-300.0, -12.0), 0.0), "it leaves its parts")
	check_equal(remnants.count(), 2, "its rod and its basket fly")
	check_equal(remnants.leaving().size(), 3, "its flames do not")
	var last: float = INF
	for i in roundi(FlameLeaving.SECONDS * 60.0) - 1:
		remnants.step(1.0 / 60.0)
		var wide: float = absf(remnants.leaving()[0].scale.x)
		check(wide < last, "each shrinks into its foot")
		last = wide
	remnants.step(0.1)
	check_equal(remnants.leaving().size(), 0, "and is out")


func test_the_storm_forks_arcs_climb_between_its_prongs() -> void:
	var look: CreatureLook = _look(FORK)
	var arcs: Array[StaffPart] = [_part(look, "ArcLow"), _part(look, "ArcTop")]
	_pose(look, 30, -1.0)
	check(arcs.all(func(arc: StaffPart) -> bool: return not arc.visible), "none at rest")
	var came: Array[int] = [-1, -1]
	for i in 60:
		_pose(look, 1, float(i) / 60.0)
		for at in 2:
			if came[at] < 0 and arcs[at].visible:
				came[at] = i
	check(came[0] >= 0 and came[0] < came[1], "one after another, upward (%s)" % [came])
	_pose(look, 60, 1.0)
	check(_part(look, "ProngLeft").rotation < -0.2 and _part(look, "ProngRight").rotation > 0.2, "its prongs stand apart")


## The materialize look lights a body's parts, each row where the part is drawn.
func test_a_body_in_parts_materializes_by_its_parts() -> void:
	var look: CreatureLook = _look(FORK)
	var art: Array[Sprite2D] = Materialize.art_of(look.actor)
	check_equal(art.size(), look.parts().size(), "its parts, and not its empty sprite")
	var stem: StaffPart = _part(look, "Stem")
	var place: Transform2D = look.sprite.get_transform() * stem.get_transform()
	var bottom: float = Materialize.body_bottom(look.actor)
	var lowest: Rect2 = Materialize.lit_place(stem, place, 0, bottom, 1.0)
	check(lowest.size.y > 0.0, "its foot is in the lowest row")
	check((place * lowest).end.y <= bottom + 0.01 and (place * lowest).position.y >= bottom - 1.01, "where it is drawn (%s)" % (place * lowest))


func test_the_spitters_beak_gapes_over_its_throat() -> void:
	var look: CreatureLook = _look(SPITTER)
	_pose(look, 30, -1.0)
	check(not _part(look, "Throat").visible, "its throat is empty at rest")
	_pose(look, 60, 1.0)
	check(_part(look, "Throat").scale.x > 0.9 * _part(look, "Throat").rest_scale.x, "it fills")
	check(_part(look, "Jaw").rotation - _part(look, "Head").rotation > 0.5, "and its beak gapes")


func test_the_tomb_cudgels_stone_tips_back_and_lights() -> void:
	var look: CreatureLook = _look(CUDGEL)
	_pose(look, 90, 1.0)
	check(_part(look, "Slab").rotation < -0.15, "back from an aim to the right")
	check(_part(look, "Carving").visible and _part(look, "Carving").self_modulate.a > 0.95, "its carving lit")
	_pose(look, 90, -1.0)
	check(not _part(look, "Carving").visible, "and dark after")


## Regression (2026-12-23): `Caster.cast_done` is sent as a cast is pressed, so a body lunged at its aim as
## its wind-up began and did nothing as its shot left.
func test_a_body_whips_as_its_cast_leaves_not_as_it_winds_up() -> void:
	_world.players[0].set_local_place(Vector2(90.0, 0.0))
	var body: Actor = _world.enemy(ROD.scene, ROD, Vector2.ZERO)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var wound: int = 0
	var left: bool = false
	for i in 600:
		_world.run_all(1)
		if body.seen.is_telegraphing():
			wound += 1
			check_equal(look.motion().casts, 0, "no cast shown while it winds up")
		elif wound > 0:
			# Its look is drawn a step behind its mind at most.
			_world.run_all(1)
			left = look.motion().casts == 1
			break
	check(wound > 3 and left, "it whips the frame its wind-up is over (%d frames wound)" % wound)


## Broken late (this world steps a sixteenth of a second: its next step but one would have been the cast's).
func test_a_broken_wind_up_lets_nothing_go() -> void:
	_world.players[0].set_local_place(Vector2(90.0, 0.0))
	var body: Actor = _world.enemy(ROD.scene, ROD, Vector2.ZERO)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	for i in 600:
		_world.run_all(1)
		if body.seen.telegraph_progress() > 0.6:
			break
	check(body.seen.telegraph_progress() > 0.6, "well wound up")
	check_equal(_world.spells.call("interrupt_winds", body.id), 1, "and broken")
	# Shorter than its next wind-up.
	_world.run_all(4)
	check_equal(look.motion().casts, 0, "it does not whip")


## Regression (2026-12-24): its mind steps less often than its look, so the last of a wind-up is seen the
## same twice; its pace was taken for none, and the cast left with no strike.
func test_a_wind_up_seen_the_same_twice_still_strikes() -> void:
	var body: Actor = _world.enemy(ROD.scene, ROD, Vector2.ZERO)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var frame: float = 1.0 / 30.0
	look._pressed = true
	for progress: float in [0.8, 0.8667, 0.9333, 0.9333]:
		look._let_go(frame, progress)
	check_equal(look.motion().casts, 0, "not before it leaves")
	look._let_go(frame, -1.0)
	check_equal(look.motion().casts, 1, "it strikes as its cast leaves")


## Regression (2026-12-23): a part worn mirrored (a scale below 0) was laid one pixel high.
func test_a_mirrored_part_is_whole_in_a_copy_s_picture() -> void:
	var sprite := own(Sprite2D.new()) as Sprite2D
	var art := Image.create_empty(10, 20, false, Image.FORMAT_RGBA8)
	art.fill_rect(Rect2i(0, 0, 4, 20), Color.WHITE)
	var texture: Texture2D = ImageTexture.create_from_image(art)
	for side: float in [-1.0, 1.0]:
		var part := StaffPart.new()
		part.texture = texture
		part.position = Vector2(20.0 * side, 0.0)
		part.scale = Vector2(0.5 * side, 0.5)
		part.take_rest()
		sprite.add_child(part)
	var picture: Image = PartsPicture.of(sprite).get_image()
	var used: Rect2i = picture.get_used_rect()
	check_equal(used.size.y, 20, "as high as it is worn")
	var left: Image = picture.get_region(Rect2i(0, 0, 96, 192))
	left.flip_x()
	check(left.get_data() == picture.get_region(Rect2i(96, 0, 96, 192)).get_data(), "one the other's mirror picture")


## Regression (2026-12-24): asked of a body no look had set up, the picture was laid at the wrong size, and kept.
func test_the_picture_of_a_body_not_set_up_is_its_size() -> void:
	PartsPicture._pictures.clear()
	var body: Node = own(CUDGEL.scene.instantiate())
	var used: Rect2i = PartsPicture.of(body.get_node(^"Sprite") as Sprite2D).get_image().get_used_rect()
	# (Laid without its rest it was twice this: a tall staff is some 100 high.)
	check(used.size.x < 72 and used.size.y < 120, "two art pixels a unit (%s)" % used)


## A flame leaves in the colour it burnt in.
func test_a_flame_that_goes_out_keeps_its_colour() -> void:
	var look: CreatureLook = _look(ROD)
	_pose(look, 60, 1.0)
	var flame := _part(look, "Flame") as FlamePart
	var going := own(flame.depart()) as PartLeaving
	check(going.self_modulate.g < 0.7 and going.self_modulate.is_equal_approx(flame.self_modulate), "as red as in the glow (%s)" % going.self_modulate)
