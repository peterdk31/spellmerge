extends "res://tests/support/suite.gd"
## The spell light at half the resolution (gameplay/feel/light_targets.gd, half_targets.gd,
## light_factor.gdshader, light_apply.gdshader; the owner's choice of 2026-12-14, after the drawing
## audit, #1315): the factor is worked out into a target a view, half its size, and the apply rect
## reads it back whole and multiplies by it. How it looks is checked by eye
## (tests/screenshots/shot_light_half.gd): headless runs compile no shader.

const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const LightTargetsScript := preload("res://gameplay/feel/light_targets.gd")
const HalfTargetsScript := preload("res://gameplay/feel/half_targets.gd")
const MistTargetsScript := preload("res://gameplay/feel/mist_targets.gd")


## The light's look (the ambient, the shade, the bands, its steps, the grid) is set on the factor's
## material, which the apply rect reads back; the apply rect holds none of it.
func test_the_lights_look_is_the_factors() -> void:
	var light := own(SpellLightScript.new(0)) as SpellLightScript
	root.add_child(light)
	light.follow()
	var factor: ShaderMaterial = light.targets.material
	check(factor.shader == LightTargetsScript.FACTOR_SHADER, "the factor's shader")
	light.set_ambient(0.7, Color(0.8, 0.9, 1.0))
	light.set_bands(0)
	check(is_equal_approx(float(factor.get_shader_parameter(&"ambient")), 0.7), "the ambient")
	check((factor.get_shader_parameter(&"shade") as Vector3).is_equal_approx(Vector3(0.8, 0.9, 1.0)), "the dark's colour")
	check_equal(int(factor.get_shader_parameter(&"bands")), 0, "the bands")
	check(is_equal_approx(float(factor.get_shader_parameter(&"lit_from")), SpellLightScript.LIT_FROM), "its steps")
	check(factor.get_shader_parameter(&"light_grid") == light.grid.texture, "the grid")
	var apply := light.apply.material as ShaderMaterial
	check(apply.get_shader_parameter(&"ambient") == null, "the apply rect reads none of it")


## One target for the one picture, half its size and a texel over, at half its scale, drawn; the
## factor drawn into the targets' canvas.
func test_a_target_half_the_picture() -> void:
	var light := own(SpellLightScript.new(0)) as SpellLightScript
	root.add_child(light)
	light.targets.follow()
	check_equal(light.targets.targets.size(), 1, "one picture: one target")
	var target: SubViewport = light.targets.targets[0]
	var shown: Vector2 = root.get_visible_rect().size
	check_equal(target.size, Vector2i(ceili(shown.x / 2.0) + 1, ceili(shown.y / 2.0) + 1), "half the picture and a texel over: a quarter of the pixels")
	check_equal(target.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "drawn")
	check(target.world_2d.canvas == light.targets.canvas(), "drawing the factor's canvas alone")
	check_equal(target.canvas_transform, HalfTargetsScript.transform_of(root.global_canvas_transform * root.canvas_transform), "the world on the same texels however the camera moves")


## Split: a target a view and one for the void quarter (its factor the room's dark alone), none past
## the views drawn.
func test_a_target_a_view_and_the_void_quarters() -> void:
	var light := own(SpellLightScript.new(0)) as SpellLightScript
	root.add_child(light)
	var views: Array[Viewport] = []
	for k in 3:
		var view := own(SubViewport.new()) as SubViewport
		view.size = Vector2i(640, 360)
		root.add_child(view)
		views.append(view)
	var void_view := own(SubViewport.new()) as SubViewport
	void_view.size = Vector2i(640, 360)
	root.add_child(void_view)
	light.use_views(views, SpellLightScript.DOWNSCALE, void_view)
	light.targets.follow()
	check_equal(light.targets.drawn_count(), 4, "three views and the void quarter: a target each")
	check_equal(light.targets.targets[3].size, Vector2i(321, 181), "the void quarter's half its size")
	var kept: Array[Viewport] = light._factor_views
	light.use_views(views, SpellLightScript.DOWNSCALE, void_view)
	check(is_same(light._factor_views, kept), "the same views again (every drawn frame): no list made")
	light.use_views(views)
	light.targets.follow()
	check_equal(light.targets.drawn_count(), 3, "no void quarter: three")
	light.use_views([] as Array[Viewport])
	light.targets.follow()
	check_equal(light.targets.drawn_count(), 1, "one picture again: one")


## The apply rect reads the factor back whole (nearest: a texel a 2x2 block, crisp), never the screen,
## and multiplies by blending; the factor is worked out at each texel's world point an art pixel at a
## time, for the view whose target it is drawn in.
func test_the_apply_rect_reads_the_factor_back_whole() -> void:
	var apply: String = SpellLightScript.APPLY_SHADER.code
	check(apply.contains("render_mode blend_mul;"), "it multiplies by blending")
	check(not apply.contains("hint_screen_texture"), "it reads no screen")
	for k in HalfTargetsScript.VIEWS_MOST:
		check(apply.contains("global uniform sampler2D %s : filter_nearest, repeat_disable;" % LightTargetsScript.TEXTURES[k]), "view %d's target read whole" % k)
	check(not apply.contains("light_factor("), "the factor is not worked out here")
	check(apply.contains("ivec2 texel = clamp(ivec2(floor(half_px + at.xy)), ivec2(0), ivec2(round(1.0 / max(at.zw, vec2(1.0e-6)))) - ivec2(1));"), "a texel fetched, kept inside the target (the renderers' rule)")
	check(not apply.contains("textureLod("), "fetched, not sampled (a sampled read cost about 30 ms a frame on the web's software renderer)")
	var factor: String = LightTargetsScript.FACTOR_SHADER.code
	check(factor.contains("half_target_view_of(CANVAS_MATRIX, light_target_key_0, light_target_key_1, light_target_key_2, light_target_key_3)"), "the factor reads the grid of its target's view")
	check(factor.contains("light_factor(grid_light_in(factor_grid_at, factor_grid_cells, at), at, unchanged)"), "worked out from the grid where it is drawn")


## The targets' global uniforms are declared (project.godot), of their types, and apart from the mist's.
func test_the_targets_global_uniforms_are_declared() -> void:
	for k in HalfTargetsScript.VIEWS_MOST:
		for pair: Array in [[LightTargetsScript.TEXTURES[k], "sampler2D"], [LightTargetsScript.PLACES[k], "vec4"], [LightTargetsScript.KEYS[k], "vec4"]]:
			var setting: Variant = ProjectSettings.get_setting("shader_globals/" + String(pair[0]))
			check(setting is Dictionary and String((setting as Dictionary).get("type", "")) == pair[1], "%s declared as a %s" % pair)
		check(LightTargetsScript.TEXTURES[k] != MistTargetsScript.TEXTURES[k], "apart from the mist's")



## At full size (the overlay's "Half-size light" off) a target is its view's size and a texel a pixel,
## and the apply rect reads its pixel's place over the same scale (a global uniform, declared).
func test_at_full_size_a_target_is_its_views_size() -> void:
	var light := own(SpellLightScript.new(0)) as SpellLightScript
	root.add_child(light)
	light.targets.set_half_size(false)
	light.targets.follow()
	var shown: Vector2 = root.get_visible_rect().size
	check_equal(light.targets.targets[0].size, Vector2i(ceili(shown.x) + 1, ceili(shown.y) + 1), "the view's size and a texel over")
	check_equal(light.targets.targets[0].canvas_transform, HalfTargetsScript.transform_of(root.global_canvas_transform * root.canvas_transform, 1.0), "at the view's scale")
	light.targets.set_half_size(true)
	light.targets.follow()
	check_equal(light.targets.targets[0].size, Vector2i(ceili(shown.x / 2.0) + 1, ceili(shown.y / 2.0) + 1), "half again")
	var setting: Variant = ProjectSettings.get_setting("shader_globals/" + String(LightTargetsScript.SCALE))
	check(setting is Dictionary and String((setting as Dictionary).get("type", "")) == "float", "the scale declared as a float")
	check(SpellLightScript.APPLY_SHADER.code.contains("SCREEN_UV / SCREEN_PIXEL_SIZE / max(light_target_scale, 1.0)"), "the apply rect reads its place over it")
