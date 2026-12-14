extends "res://tests/support/suite.gd"
## The mist at half the resolution (gameplay/feel/mist_targets.gd, mist.gd; the owner, 2026-12-14): a
## target a view, half its size and a texel over, its canvas transform the view's at half the scale with
## its origin on a whole texel; each mist's thickness drawn into the targets' canvas, its material
## handed the light's grid as the grid grows. How it looks is checked by eye
## (tests/screenshots/shot_atmosphere_mist.gd): headless runs compile no shader.

const MistTargetsScript := preload("res://gameplay/feel/mist_targets.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")


## A world point falls on the same place in the target's texels however the view moves (no swimming),
## and the rect finds it there: its pixel's half place moved by the target's origin's remainder.
func test_a_world_point_keeps_its_place_in_the_texels() -> void:
	for origin: Vector2 in [Vector2.ZERO, Vector2(10.25, -3.5), Vector2(-641.75, 333.125), Vector2(7.0, 7.999)]:
		var full := Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 2.0), origin)
		var target: Transform2D = MistTargetsScript.transform_of(full)
		check(target.origin == target.origin.floor(), "its origin on a whole texel (%s)" % origin)
		var off: Vector2 = target.origin - full.origin / MistTargetsScript.DOWNSCALE
		check(off.x > 0.0 and off.x <= 1.0 and off.y > 0.0 and off.y <= 1.0, "at most a texel moved (%s)" % off)
		for world: Vector2 in [Vector2.ZERO, Vector2(123.5, -77.25)]:
			var pixel: Vector2 = full * world
			check((target * world).is_equal_approx(pixel / MistTargetsScript.DOWNSCALE + off), "the rect's pixel finds the texel it was worked out at")
	# The camera moved by part of a texel: the same world point, the same texel's place within it.
	var a: Transform2D = MistTargetsScript.transform_of(Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 2.0), Vector2(10.0, 4.0)))
	var b: Transform2D = MistTargetsScript.transform_of(Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 2.0), Vector2(11.0, 4.0)))
	check(is_equal_approx(fposmod((b * Vector2(3.0, 0.0)).x, 1.0), fposmod((a * Vector2(3.0, 0.0)).x, 1.0)), "a world point's place within its texel kept as the view moves")


## A target for the one picture, then one a split view (drawn before its view), the rest not drawn.
func test_a_target_a_view_half_its_size() -> void:
	var targets := own(MistTargetsScript.new()) as MistTargetsScript
	root.add_child(targets)
	targets.follow()
	check_equal(targets.targets.size(), 1, "the one picture: one target")
	var shown: Vector2 = root.get_visible_rect().size
	check_equal(targets.targets[0].size, Vector2i(ceili(shown.x / 2.0) + 1, ceili(shown.y / 2.0) + 1), "half the picture and a texel over")
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "drawn")
	check(targets.targets[0].world_2d.canvas == targets.canvas(), "drawing the mists' canvas alone")
	check(is_equal_approx(targets.targets[0].canvas_transform.x.x, (root.global_canvas_transform * root.canvas_transform).x.x / 2.0), "at half the view's scale")
	var first := own(SubViewport.new()) as SubViewport
	var second := own(SubViewport.new()) as SubViewport
	first.size = Vector2i(640, 720)
	second.size = Vector2i(639, 361)
	root.add_child(first)
	root.add_child(second)
	second.canvas_transform = Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 2.0), Vector2(-100.5, 40.25))
	targets.use_views([first, second] as Array[Viewport])
	targets.follow()
	check_equal(targets.targets.size(), 2, "split in two: a target each")
	check_equal(targets.targets[1].size, Vector2i(321, 182), "each half its view and a texel over")
	check_equal(targets.targets[1].canvas_transform, MistTargetsScript.transform_of(second.canvas_transform), "following its own view")
	targets.use_views([] as Array[Viewport])
	targets.follow()
	check_equal(targets.targets[1].render_target_update_mode, SubViewport.UPDATE_DISABLED, "one picture again: the second target not drawn")
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "the first drawn")


## The places and keys the shaders read are declared global uniforms (project.godot), of their types.
func test_the_targets_global_uniforms_are_declared() -> void:
	var declared: Dictionary = {}
	for k in MistTargetsScript.VIEWS_MOST:
		declared[MistTargetsScript.TEXTURES[k]] = "sampler2D"
		declared[MistTargetsScript.PLACES[k]] = "vec4"
		declared[MistTargetsScript.KEYS[k]] = "vec4"
	for uniform: StringName in declared:
		var setting: Variant = ProjectSettings.get_setting("shader_globals/" + String(uniform))
		check(setting is Dictionary and String((setting as Dictionary).get("type", "")) == declared[uniform], "%s declared as a %s" % [uniform, declared[uniform]])


## A mist's thickness is drawn into the targets' canvas, and its material takes every number the room
## gives (the rect's takes none).
func test_a_mists_numbers_go_to_its_half_resolution_pass() -> void:
	var targets := own(MistTargetsScript.new()) as MistTargetsScript
	root.add_child(targets)
	var mist := own(MistScript.new(0)) as MistScript
	root.add_child(mist)
	mist.draw_into(targets.canvas())
	mist.lay(Vector2(320, 240), [] as Array[Rect2], [] as Array[Rect2], Vector2(64, 32))
	var given := RoomMist.new()
	mist.use(given)
	check(mist.visible, "shown")
	check_equal(mist.density.get_shader_parameter(&"origin"), Vector2(64, 32), "its place handed to the pass")
	check_equal(mist.density.get_shader_parameter(&"in_dark"), given.in_dark, "and how it shows in the dark")
	check(mist.density.get_shader_parameter(&"mask") == mist.mask, "and its mask")
	check((mist.material as ShaderMaterial).get_shader_parameter(&"in_dark") == null, "the rect reads none of them")


## The light hands its grid's texture to a material that reads only the grid (the mists' pass), when
## it is taken and whenever the grid grows (a regression: the pass kept the first texture, and the mist
## lost its glow once the atlas grew).
func test_the_light_hands_its_grown_grid_to_the_mists_pass() -> void:
	var light := own(SpellLightScript.new(0)) as SpellLightScript
	root.add_child(light)
	light.follow()
	var pass_material := ShaderMaterial.new()
	pass_material.shader = MistScript.DENSITY_SHADER
	light.takes_grid(&"mist", pass_material)
	check(pass_material.get_shader_parameter(&"light_grid") == light.grid.texture, "taken: the grid's texture")
	var before: Texture2D = light.grid.texture
	var views: Array[Viewport] = []
	for k in 4:
		var view := own(SubViewport.new()) as SubViewport
		view.size = Vector2i(1280, 720)
		root.add_child(view)
		view.canvas_transform = Transform2D(Vector2.RIGHT, Vector2.DOWN, Vector2(-3000.0 * k, 0.0))
		views.append(view)
	light.use_views(views)
	light.follow()
	check(light.grid.texture != before, "the grid grew to a new texture (four views side by side)")
	check(pass_material.get_shader_parameter(&"light_grid") == light.grid.texture, "handed the grown grid")
	light.takes_grid(&"mist", null)
	light.use_views([] as Array[Viewport])


## Its thickness is drawn in the targets exactly while its rect shows: an unseen room, the developer's
## view hiding the mist, no mist, out of the tree.
func test_its_thickness_shows_as_its_rect_does() -> void:
	var targets := own(MistTargetsScript.new()) as MistTargetsScript
	root.add_child(targets)
	var mist := own(MistScript.new(0)) as MistScript
	mist.draw_into(targets.canvas())
	check(not mist.density_shown, "out of the tree: not drawn")
	root.add_child(mist)
	mist.lay(Vector2(320, 240), [] as Array[Rect2], [] as Array[Rect2])
	mist.use(RoomMist.new())
	check(mist.visible and mist.density_shown, "shown: drawn")
	mist.set_unseen(true)
	check(not mist.visible and not mist.density_shown, "an unseen room: neither")
	mist.set_unseen(false)
	check(mist.density_shown, "seen again: drawn")
	mist.visible = false
	check(not mist.density_shown, "hidden (the developer's view's part): not drawn")
	mist.visible = true
	mist.use(null)
	check(not mist.density_shown, "no mist: not drawn")
	mist.use(RoomMist.new())
	root.remove_child(mist)
	check(not mist.density_shown, "taken out of the tree: not drawn")


## The owner's answer of 2026-12-14 on #1325: a view's target is drawn only while a mist shown lies in
## its part of the world, so a room without mist in view draws no mist target. A mist coming into view,
## shown again or easing in (its share from 0 up: the fade in) has its target drawn from that frame on,
## before its view; one fading out keeps it drawn while shown, so no rect ever reads a stale picture.
func test_a_target_is_drawn_only_while_a_mist_shown_lies_in_its_view() -> void:
	var targets := own(MistTargetsScript.new()) as MistTargetsScript
	root.add_child(targets)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "no readers told: drawn, as before")
	var view_world: Rect2 = (root.global_canvas_transform * root.canvas_transform).affine_inverse() * root.get_visible_rect()
	var mist := own(MistScript.new(0)) as MistScript
	root.add_child(mist)
	mist.visible = true
	mist.position = view_world.end + Vector2(500.0, 500.0)
	mist.size = Vector2(300.0, 200.0)
	targets.add_reader(mist)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_DISABLED, "its one mist far off: not drawn")
	check_equal(targets.drawn_count(), 0, "none drawn")
	mist.position = view_world.end - Vector2(100.0, 100.0)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "partly in view: drawn from this frame")
	mist.set_share(0.0)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "faded out to nothing but shown: still drawn (its rect reads it)")
	mist.set_share(0.5)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "easing in: drawn")
	mist.visible = false
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_DISABLED, "hidden (unseen, or the fog switched off): not drawn")
	mist.visible = true
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "shown again: drawn again")
	var first := own(SubViewport.new()) as SubViewport
	var second := own(SubViewport.new()) as SubViewport
	first.size = Vector2i(640, 720)
	second.size = Vector2i(640, 720)
	root.add_child(first)
	root.add_child(second)
	second.canvas_transform = Transform2D(0.0, Vector2(-20000.0, 0.0))
	targets.use_views([first, second] as Array[Viewport])
	mist.position = Vector2(10.0, 10.0)
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_ALWAYS, "split: the view with the mist draws its target")
	check_equal(targets.targets[1].render_target_update_mode, SubViewport.UPDATE_DISABLED, "the view without it does not")
	mist.free()
	targets.use_views([] as Array[Viewport])
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_DISABLED, "its mist freed: forgotten, nothing to read it")
	targets.follow()
	check_equal(targets.targets[0].render_target_update_mode, SubViewport.UPDATE_DISABLED, "and stays undrawn with no reader left")
	root.remove_child(first)
	root.remove_child(second)
