extends SceneTree
## Every shader compiled by the renderer it is started with (D1, 2026-11-22: the desktop builds draw
## with Vulkan or Direct 3D 12, the web with OpenGL, and a shader must compile on both): Play's own
## warm-up (`tests/support/warm_up.gd`, `core/projectiles/shader_warmup.gd`, which draws every
## shader once) behind the loading screen, then a pinned one-room run is started and drawn for a
## second (the light, the shadows, the mist, the motes, the floor's bake: what the warm-up draws
## with no room). Fails (`RENDERER SHADERS FAILED`, exit 1) on any error logged, a shader that does
## not compile among them (the mote shader's 33 varyings did not on Vulkan, which has 32), or the
## light grid not on the GPU with the Mobile renderer (its compute shader did not compile) or on it
## with Compatibility; else
## `RENDERER SHADERS OK`. The beams' sizes too (`_check_beams`): a beam card's beam drawn plain and
## grown by four Bigger, the grown one as many times wider as its size, its edge's ripple the same
## whole pixels as the plain one's (the owner, 2026-12-18: "Draw it as wide as it hits", "Keep fine
## details 1 px"). The ground's cracks too (`_check_cracks`, the owner, 2026-12-18: "allow it to scale
## well in size"): the crack tree the quake and the crack mark draw, at a plain hammer's size and four
## Bigger's, its lines one or two art pixels across at both and more of them the bigger it is, and the
## quake's the same pixels as the mark's it leaves. The text too (`_check_text`): a known line in
## each of the two fonts, at every size they are drawn at, pixel for pixel what the glyph sheet's cells hold. And the
## rooms' long shades on a body, a prop and their eyes with no spell's light on (`_check_shades`). Needs a
## display (a headless run compiles nothing):
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method mobile --script res://tests/smoke/renderer_shaders.gd -- --expect=mobile
##   ... --rendering-method gl_compatibility ... -- --expect=gl_compatibility   the web's renderer

const FontCells := preload("res://tests/support/font_cells.gd")
## The line `_check_text` draws, and the room round it (art pixels).
const TEXT_LINE: String = "Licences: Move, 0369 & (Qg)"
const TEXT_ROOM := Vector2i(24, 90)
const WarmUp := preload("res://tests/support/warm_up.gd")
const ErrorLogScript := preload("res://bench/error_log.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ROOM: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## Frames the room is drawn for.
const ROOM_FRAMES: int = 60
## The hub's magic field (hub awakening HA-R): drawn by its shader into a view of its own round the
## great circle's rings at a mask pixel a picture pixel, with walking and spell stamps, and sampled
## against its CPU reference (`field_look.gd`); at most FIELD_MISSES of the pixels may differ (a
## distance on a band's edge rounded the other way), and at least FIELD_LIT must be lit. Twice: the
## woken island, and ring 2 going out over it before the awakening (a shockwave: its front's bands and
## the dark behind them, the owner's decision of 2026-12-04), at least SHOCK_LIT lit.
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
const FieldLook := preload("res://gameplay/feel/field_look.gd")
const FieldGlow := preload("res://gameplay/feel/field_glow.gd")
const FIELD_VIEW: int = 192
const FIELD_AT := Vector2(874.0, 560.0)
const FIELD_ROOM := Rect2(-32.0, -32.0, 1664.0, 1152.0)
const FIELD_MISSES: float = 0.005
const FIELD_LIT: int = 200
const SHOCK_LIT: int = 40
## The shockwave's ring: its centre this far left of FIELD_AT, its front this far right of it.
const SHOCK_FROM: float = 150.0
const SHOCK_PAST: float = 12.0
## The beams' sizes (`_check_beams`): a beam card's look (BeamUnion), a plain beam and one BEAM_SIZE
## times its look at rest (four Bigger), drawn BEAM_LENGTH long at zoom 2 (an art pixel a picture
## pixel) with no light. Measured across the beams' middle stretch: the grown one's body (its bands
## each side of its core pixel) within BEAM_WIDTH_SLACK of BEAM_SIZE times the plain one's, and how far its edge steps (its ripple, a
## pulse's bulge, its sparkles) at most BEAM_STEP_SLACK art pixels more than the plain one's.
const BeamUnionScript := preload("res://gameplay/feel/beam_union.gd")
const BEAM_SHADER: Shader = preload("res://content/spells/carriers/beam/beam.gdshader")
const BEAM_VIEW := Vector2i(512, 384)
const BEAM_LENGTH: float = 200.0
const BEAM_SIZE: float = 6.5536
const BEAM_REST_WIDTH: float = 16.0
const BEAM_WIDTH_SLACK: float = 0.06
const BEAM_STEP_SLACK: int = 2
## The shared pages' marks (`_check_page_marks`).
const PAGE_PROBE: Shader = preload("res://tests/smoke/page_lit_probe.gdshader")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
## The rooms' long shades on what stands in them (`_check_shades`): one shade of the test's own over the whole picture, no
## spell's light on, on a grey sprite in each of the bodies' paints. With SHADE_DARK of the dark at SHADE_COLOUR, what is
## left of the grey is worked out as body_shade.gdshaderinc says, to SHADE_SLACK.
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const ShadeFieldScript := preload("res://gameplay/feel/shade_field.gd")
const SHADE_GREY: float = 0.4
const SHADE_COLOUR := Color(0.2, 0.3, 0.4)
const SHADE_TAKES: float = 0.9
const SHADE_SLACK: float = 0.02
const SHADE_BODY: int = 5
## The cracks (`_check_cracks`): the crack tree alone (crack_probe.gdshader, an art pixel a pixel), at
## the reaches (world px) a Hammer's quake and the crack mark it leaves have (3.2 its size, in whole
## zoom steps of 8) at a plain hammer's size (6), two Bigger's (14) and four Bigger's (36), with the
## crack's main cracks at their least (crack.tres's lines, the quake's QUAKE_CRACKS). A line pixel is
## never the middle of three by three line pixels (a line at most two art pixels across) but at the
## few joins (at most CRACK_JOINS of them), and the lines crossing a ring at 70% of the reach grow with
## each size. Drawn as the mark draws it and as the quake does (`by_place`, at CRACK_PLACE turned
## CRACK_TURN), the two are the same pixels: the glow cools into its mark.
const CrackTreeScript := preload("res://core/projectiles/crack_tree.gd")
const CRACK_SHADER: Shader = preload("res://tests/smoke/crack_probe.gdshader")
const CRACK_MARK: MarkKind = preload("res://content/marks/crack.tres")
const CRACK_SIZES: Array[float] = [16.0, 48.0, 112.0]
const CRACK_JOINS: float = 0.01
const CRACK_PLACE := Vector2(-1203.0, 877.0)
const CRACK_TURN: float = 0.7


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	var error_log: Logger = ErrorLogScript.new()
	OS.add_logger(error_log)
	var failed: Array[String] = []
	var method: String = RenderingServer.get_current_rendering_method()
	print("RENDERER SHADERS: %s, %s" % [method, RenderingServer.get_current_rendering_driver_name()])
	# `-- --expect=mobile`: the renderer it must be drawing with (a GPU with no Vulkan falls back to
	# OpenGL with only a warning, which would check the other renderer twice).
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--expect=") and arg.trim_prefix("--expect=") != method:
			failed.append("drawing with %s, not %s (no driver for it?)" % [method, arg.trim_prefix("--expect=")])
	# The light grid's compute shader compiled and run on a software Vulkan too (CI's llvmpipe), which
	# the game itself leaves on the CPU (core/base/gpu_compute.gd).
	GpuCompute.on_software = true
	if not await WarmUp.run(root):
		failed.append("the warm-up did not finish")
	await _check_field(failed, method)
	await _check_field(failed, method, true)
	await _check_beams(failed, method)
	await _check_cracks(failed, method)
	await _check_page_marks(failed, method)
	await _check_shades(failed, method)
	await _check_text(failed, method, "the game's font", PixelFont.font(), PixelFont.SHEET, PixelFont.METRICS.data, int(PixelFont.METRICS.data["detail"]))
	await _check_text(failed, method, "the thin font", ThinFont.font(), ThinFont.SHEET, ThinFont.METRICS.data, 1)
	var feel_node: Node = root.get_node_or_null("Feel")
	if feel_node != null:
		# The light made before this was set picks the GPU again.
		feel_node.call(&"set_gpu_effects", true)
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	if flow != null and input != null:
		input.call("add_virtual_device", 0)
		flow.set(&"run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ROOM))
		flow.call("start_run", 0)
		for i in ROOM_FRAMES:
			await process_frame
		# The light grid on the GPU where the renderer has compute (the Mobile renderer: its compute
		# shader compiled), on the CPU on the web's (core/base/gpu_compute.gd).
		var feel: Node = root.get_node_or_null("Feel")
		var light: Object = feel.call(&"light") if feel != null else null
		var on_gpu: bool = light != null and bool(light.call(&"on_gpu"))
		print("RENDERER SHADERS: the light grid on the %s" % ("GPU" if on_gpu else "CPU"))
		if light != null and on_gpu != (method != "gl_compatibility"):
			failed.append("the light grid on the %s with %s" % ["GPU" if on_gpu else "CPU", method])
		flow.call("stop_run")
	else:
		failed.append("the Flow and PlayerInput autoloads must exist")
	for i in 5:
		await process_frame
	OS.remove_logger(error_log)
	for line: String in error_log.call(&"get_lines"):
		failed.append("logged: " + line)
	if failed.is_empty():
		print("RENDERER SHADERS OK")
		quit(0)
	else:
		for reason in failed:
			printerr("RENDERER SHADERS FAILED: %s" % reason)
		quit(1)


## The magic field's shader drawn and sampled against its reference (see FIELD_VIEW): the woken
## island, or (`shockwave`) ring 2 going out before the awakening.
func _check_field(failed: Array[String], method: String, shockwave: bool = false) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(FIELD_VIEW, FIELD_VIEW)
	view.transparent_bg = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var backdrop := ColorRect.new()
	backdrop.color = Color.BLACK
	backdrop.size = Vector2(4096.0, 4096.0)
	backdrop.position = -backdrop.size * 0.5 + FIELD_AT
	backdrop.z_index = -100
	view.add_child(backdrop)
	var camera := Camera2D.new()
	camera.position = FIELD_AT
	camera.zoom = Vector2(2.0, 2.0)
	view.add_child(camera)
	var field := HubFieldScript.new()
	view.add_child(field)
	root.add_child(view)
	camera.make_current()
	field.in_hub = true
	field.fit_room(FIELD_ROOM)
	if shockwave:
		_shockwave(field)
	else:
		_woken(field)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var drawn: Image = view.get_texture().get_image()
	drawn.convert(Image.FORMAT_RGBA8)
	var mask := FieldLook.Mask.new()
	var mask_image: Image = (load("res://art/grounds/hub/hub_ground_field@2x.png") as Texture2D).get_image()
	mask.grey_alpha = mask_image.get_data()
	mask.width = mask_image.get_width()
	mask.height = mask_image.get_height()
	mask.glow = field.glow.bytes
	mask.glow_width = field.glow.width
	mask.glow_height = field.glow.height
	mask.detail = 2
	mask.origin = field.floor_rect.position
	var first := Vector2i(((FIELD_AT - field.floor_rect.position) * 2.0).round()) - Vector2i(FIELD_VIEW / 2, FIELD_VIEW / 2)
	var misses: int = 0
	var lit: int = 0
	for y in FIELD_VIEW:
		for x in FIELD_VIEW:
			var want: Color = FieldLook.pixel_colour(mask, field.rings, first + Vector2i(x, y))
			if want.a == 0.0:
				want = Color.BLACK
			else:
				lit += 1
			var got: Color = drawn.get_pixel(x, y)
			if absf(got.r - want.r) > 2.5 / 255.0 or absf(got.g - want.g) > 2.5 / 255.0 or absf(got.b - want.b) > 2.5 / 255.0:
				misses += 1
	var what: String = "the magic field's shockwave" if shockwave else "the magic field"
	print("RENDERER SHADERS: %s, %d lit pixels, %d of %d differ from the reference" % [what, lit, misses, FIELD_VIEW * FIELD_VIEW])
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	drawn.save_png("user://screenshots/renderer_field%s_%s.png" % ["_shockwave" if shockwave else "", method])
	if lit < (SHOCK_LIT if shockwave else FIELD_LIT):
		failed.append("%s's reference lit only %d pixels" % [what, lit])
	if float(misses) > FIELD_MISSES * float(FIELD_VIEW * FIELD_VIEW):
		failed.append("%s's shader differs from its reference at %d pixels with %s" % [what, misses, method])
	view.queue_free()


## The beams' sizes (see BEAM_VIEW): a plain beam above and a grown one below, drawn by the beam card's
## look with no light, each measured column by column along its middle stretch.
func _check_cracks(failed: Array[String], method: String) -> void:
	var crossings: Array[int] = []
	for reach_w: float in CRACK_SIZES:
		var drawn: Image = await _draw_crack(reach_w * ArtDetail.DETAIL, CrackTreeScript.seed_at(CRACK_PLACE), false)
		var by_place: Image = await _draw_crack(reach_w * ArtDetail.DETAIL, 0.0, true)
		var middle: Vector2 = Vector2(drawn.get_size()) * 0.5
		var line: int = 0
		var lip: int = 0
		var thick: int = 0
		var differ: int = 0
		for y in drawn.get_height():
			for x in drawn.get_width():
				var c: Color = drawn.get_pixel(x, y)
				differ += 1 if c != by_place.get_pixel(x, y) else 0
				if x == 0 or y == 0 or x == drawn.get_width() - 1 or y == drawn.get_height() - 1:
					continue
				if c.g > 0.5:
					lip += 1
				if c.r < 0.5:
					continue
				line += 1
				# Clear of the crushed middle (crack_tree's CRACK_CRUSH, 5 world pixels at most), with a margin.
				if Vector2(x, y).distance_to(middle) < 5.0 * ArtDetail.DETAIL + 2.0:
					continue
				var full: bool = true
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						full = full and drawn.get_pixel(x + dx, y + dy).r > 0.5
				thick += 1 if full else 0
		# The ring at 70% of the reach, walked a pixel's way at a time: each run of line pixels a line.
		var ring: float = 0.7 * reach_w * ArtDetail.DETAIL
		var steps: int = int(TAU * ring * 2.0)
		var runs: int = 0
		var was: bool = false
		for i in steps + 1:
			var at: Vector2 = middle + Vector2.RIGHT.rotated(TAU * float(i % steps) / float(steps)) * ring
			var on: bool = drawn.get_pixel(int(at.x), int(at.y)).r > 0.5
			runs += 1 if on and not was and i > 0 else 0
			was = on
		crossings.append(runs)
		print("RENDERER SHADERS: the crack %.0f px round: %d line pixels, %d lit, %d thicker than two, %d lines at 70%%, %d pixels the quake's differ from the mark's" % [reach_w, line, lip, thick, runs, differ])
		if line == 0 or lip == 0:
			failed.append("the crack %.0f px round drew %d line and %d lip pixels with %s" % [reach_w, line, lip, method])
		elif float(thick) > CRACK_JOINS * float(line):
			failed.append("the crack %.0f px round has %d of its %d line pixels in lines more than two art pixels across with %s" % [reach_w, thick, line, method])
		if differ > 0:
			failed.append("the quake's crack %.0f px round differs from its mark's in %d pixels with %s (the glow must cool into its mark)" % [reach_w, differ, method])
	for n in range(1, crossings.size()):
		if crossings[n] <= crossings[n - 1]:
			failed.append("the crack has no more lines at %.0f px round than at %.0f (%s) with %s" % [CRACK_SIZES[n], CRACK_SIZES[n - 1], crossings, method])


## How a picture on a shared page is lit is read off where its region begins (`TexturePage.Lit`), wherever on the page, with
## the renderer it is asked of (`LitBodies.can_read_pages`); the other rounds a region and has a paint for each kind.
func _check_page_marks(failed: Array[String], method: String) -> void:
	if not LitBodiesScript.can_read_pages():
		print("RENDERER SHADERS: the shared pages' marks are not asked for with %s" % method)
		return
	var side: int = TexturePage.SHARED_SIDE
	var page := ImageTexture.create_from_image(Image.create_empty(side, 64, false, Image.FORMAT_RGBA8))
	var view := SubViewport.new()
	view.size = Vector2i(48, 48)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var probe := ShaderMaterial.new()
	probe.shader = PAGE_PROBE
	var places: Array[int] = [0, 3, 1021, side - 16]
	for lit in 3:
		for n in places.size():
			var region := AtlasTexture.new()
			region.atlas = page
			region.region = Rect2(places[n] + lit * TexturePage.MARK, 8.0, 16.0, 16.0)
			var sprite := Sprite2D.new()
			sprite.centered = false
			sprite.texture = region
			sprite.flip_h = n % 2 == 1
			sprite.material = probe
			sprite.scale = Vector2(0.5, 0.5)
			sprite.position = Vector2(n * 12, lit * 12)
			view.add_child(sprite)
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var drawn: Image = view.get_texture().get_image()
	for lit in 3:
		for n in places.size():
			var read: int = roundi(drawn.get_pixel(n * 12 + 4, lit * 12 + 4).r * 4.0) - 1
			if read != lit:
				failed.append("a region at %d marked %d is read as %d with %s" % [places[n], lit, read, method])
	print("RENDERER SHADERS: the shared pages' marks")
	view.queue_free()


## A room's low light darkens a prop, a creature and one that carries its number with no spell's light on, by as much as it
## says; eyes on a shared page keep their colour, and with the shades off so does everything (see SHADE_GREY).
func _check_shades(failed: Array[String], method: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(160, 64)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var grey: Image = Image.create_empty(TexturePage.SHARED_SIDE, 64, false, Image.FORMAT_RGBA8)
	grey.fill(Color(SHADE_GREY, SHADE_GREY, SHADE_GREY))
	var page := ImageTexture.create_from_image(grey)
	# Its name, its shader, `body`, how its page says it is lit, and whether the shade is to lie on it.
	var cases: Array[Array] = [
		["a prop", LitBodiesScript.SHADER, 0.0, TexturePage.Lit.THING, true],
		["a creature", LitBodiesScript.SHADER, 1.0, TexturePage.Lit.THING, true],
		["a creature with its number", LitBodiesScript.NUMBERED_SHADER, 0.0, TexturePage.Lit.THING, true],
	]
	if LitBodiesScript.can_read_pages():
		cases.append(["a thing on a shared page", LitBodiesScript.SHADER, -1.0, TexturePage.Lit.THING, true])
		cases.append(["a creature on a shared page", LitBodiesScript.SHADER, -1.0, TexturePage.Lit.CREATURE, true])
		cases.append(["eyes on a shared page", LitBodiesScript.SHADER, -1.0, TexturePage.Lit.OWN_COLOURS, false])
		cases.append(["eyes with their body's number", LitBodiesScript.NUMBERED_SHADER, 0.0, TexturePage.Lit.OWN_COLOURS, false])
	for n in cases.size():
		var region := AtlasTexture.new()
		region.atlas = page
		region.region = Rect2(16.0 + int(cases[n][3]) * TexturePage.MARK, 8.0, 16.0, 16.0)
		var paint := ShaderMaterial.new()
		paint.shader = cases[n][1]
		if paint.shader == LitBodiesScript.SHADER:
			paint.set_shader_parameter(&"body", cases[n][2])
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = region
		sprite.material = paint
		sprite.position = Vector2(4.0 + n * 20.0, 30.0)
		view.add_child(sprite)
		if paint.shader == LitBodiesScript.NUMBERED_SHADER:
			RenderingServer.canvas_item_set_instance_shader_parameter(sprite.get_canvas_item(), &"shade_body", SHADE_BODY)
	_hand_a_shade()
	for on: float in [2.0, 0.0]:
		RenderingServer.global_shader_parameter_set(ShadeFieldScript.ON, on)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var drawn: Image = view.get_texture().get_image()
		for n in cases.size():
			var got: Color = drawn.get_pixel(12 + n * 20, 38)
			var left: Color = Color.WHITE
			if on > 1.0 and bool(cases[n][4]):
				left = Color.WHITE.lerp(Color(SHADE_COLOUR.r * 1.5, SHADE_COLOUR.g * 1.5, SHADE_COLOUR.b * 1.5), SHADE_TAKES)
			var want: Color = Color(SHADE_GREY * left.r, SHADE_GREY * left.g, SHADE_GREY * left.b)
			if maxf(absf(got.r - want.r), maxf(absf(got.g - want.g), absf(got.b - want.b))) > SHADE_SLACK:
				failed.append("%s is drawn %s, not %s, with the rooms' shades at %.0f and no spell's light with %s" % [cases[n][0], got, want, on, method])
	print("RENDERER SHADERS: the rooms' shades on %d paints with no spell's light" % cases.size())
	for named: StringName in [&"room_shade_rows", &"room_shade_cells"]:
		RenderingServer.global_shader_parameter_set(named, null)
	view.queue_free()


## One shade in every square of the world: a thing's side 1000 px across at y 0, its light 1000 px behind it, so it lies
## 200 px down the picture, 100 px high. The body SHADE_BODY stands in the middle of it.
func _hand_a_shade() -> void:
	var rows: Image = Image.create_empty(ShadeFieldScript.ACROSS * RowsScript.WIDE / 4, ShadeFieldScript.STANDS + 1, false, Image.FORMAT_RGBAF)
	rows.set_pixel(SHADE_BODY, 0, Color(80.0, 46.0, 80.0, 32.0))
	rows.set_pixel(0, 1, Color(1.0, 0.0, 0.0, 0.0))
	rows.set_pixel(1, 1, Color(SHADE_BODY, 0.0, 0.0, 0.0))
	# As room_shade.gdshaderinc's `shade_row_at` reads a box, then its colour and its ground.
	var texels: Array[Color] = [
		Color(-500.0, 0.0, 500.0, 0.0), Color(1.0, 0.0, -1.0, 0.0), Color(0.0, -1000.0, 200.0, 0.0), Color(1.0, 0.0, 0.0, 100.0),
		Color(-9999.0, -9999.0, -9998.0, -9998.0), Color(SHADE_COLOUR, 1.0), Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 1.0),
	]
	for k in texels.size():
		rows.set_pixel(RowsScript.WIDE / 4 + k, ShadeFieldScript.STANDS, texels[k])
	var cells: Image = Image.create_empty(ShadeFieldScript.CELLS_WIDE, RowsScript.CELLS_Y + ShadeFieldScript.DRAWN_ROWS, false, Image.FORMAT_RGBA8)
	cells.fill_rect(Rect2i(0, 0, ShadeFieldScript.CELLS_WIDE, RowsScript.CELLS_Y), Color(1.0 / 255.0, 0.0, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set(&"room_shade_rows", ImageTexture.create_from_image(rows))
	RenderingServer.global_shader_parameter_set(&"room_shade_cells", ImageTexture.create_from_image(cells))


## The crack tree `reach` art pixels round, with the crack mark's main cracks and roughness, drawn
## alone at CRACK_PLACE turned CRACK_TURN: its lines red, its lip green, an art pixel a pixel. Seeded
## by `crack_seed` and lit as the mark is, or (`by_place`) by its place and lit as the quake is.
func _draw_crack(reach: float, crack_seed: float, by_place: bool) -> Image:
	var side: int = int(ceilf(reach)) * 2 + 16
	var view := SubViewport.new()
	view.size = Vector2i(side, side)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(side, side)
	var material := ShaderMaterial.new()
	material.shader = CRACK_SHADER
	material.set_shader_parameter(&"reach", reach)
	material.set_shader_parameter(&"base", float(CRACK_MARK.lines))
	material.set_shader_parameter(&"rough", CRACK_MARK.rough)
	material.set_shader_parameter(&"crack_seed", crack_seed)
	material.set_shader_parameter(&"by_place", by_place)
	material.set_shader_parameter(&"place", CRACK_PLACE)
	material.set_shader_parameter(&"turn", CRACK_TURN)
	material.set_shader_parameter(&"size", Vector2(side, side))
	rect.material = material
	view.add_child(rect)
	root.add_child(view)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var drawn: Image = view.get_texture().get_image()
	drawn.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	drawn.save_png("user://screenshots/renderer_crack_%d%s_%s.png" % [int(reach), "_quake" if by_place else "", RenderingServer.get_current_rendering_method()])
	view.queue_free()
	return drawn


## TEXT_LINE drawn by `font` at each of its faces' own sizes, at the picture's detail, against the sheet's cells (FontCells;
## `step` as there): every pixel the same.
func _check_text(failed: Array[String], method: String, what: String, font: Font, sheet: Image, metrics: Dictionary, step: int) -> void:
	var detail: int = int(metrics["detail"])
	var view := SubViewport.new()
	view.transparent_bg = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for face: Dictionary in metrics["faces"]:
		var size: int = int(face["size"])
		var on: Dictionary[Vector2i, bool] = FontCells.line(sheet, metrics, face, TEXT_LINE, step)
		var wide: int = 0
		for at: Vector2i in on:
			wide = maxi(wide, at.x)
		view.size = Vector2i(wide, 0) + TEXT_ROOM * 2
		var page := Node2D.new()
		page.scale = Vector2.ONE * float(detail)
		page.draw.connect(func() -> void: page.draw_string(font, Vector2(TEXT_ROOM) / float(detail), TEXT_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size))
		view.add_child(page)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var drawn: Image = view.get_texture().get_image()
		var wrong: int = 0
		for y in drawn.get_height():
			for x in drawn.get_width():
				wrong += 1 if (drawn.get_pixel(x, y).a > 0.5) != on.has(Vector2i(x, y) - TEXT_ROOM) else 0
		if wrong > 0 or on.is_empty():
			failed.append("%s at %d draws %d pixels its sheet's cells do not hold with %s" % [what, size, wrong, method])
		page.free()
	print("RENDERER SHADERS: %s drawn at %d sizes" % [what, (metrics["faces"] as Array).size()])
	view.queue_free()


func _check_beams(failed: Array[String], method: String) -> void:
	var view := SubViewport.new()
	view.size = BEAM_VIEW
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	view.add_child(camera)
	var union: BeamUnion = BeamUnionScript.new(BEAM_SHADER, 0, 8.0)
	view.add_child(union.node)
	root.add_child(view)
	camera.make_current()
	var ys: PackedFloat32Array = [-48.0, 40.0]
	union.begin()
	for n in 2:
		var size: float = 1.0 if n == 0 else BEAM_SIZE
		var from := Vector2(-BEAM_LENGTH * 0.5, ys[n])
		var to := Vector2(BEAM_LENGTH * 0.5, ys[n])
		var path := PackedVector3Array([Vector3(from.x, from.y, 0.0), Vector3(to.x, to.y, BEAM_LENGTH)])
		union.add(path, 2, from, to, BEAM_LENGTH, Color.WHITE, 0, 0, PackedColorArray(), 1.0, 1.0, BEAM_REST_WIDTH * size, 0.0, size)
	union.publish(0.25)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var drawn: Image = view.get_texture().get_image()
	drawn.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	drawn.save_png("user://screenshots/renderer_beams_%s.png" % method)
	view.queue_free()
	# Each beam's columns over its middle half (clear of its flares): its top and bottom drawn pixels.
	var widths: Array[float] = []
	var steps: Array[int] = []
	var middle_y: Array[int] = []
	for n in 2:
		middle_y.append(BEAM_VIEW.y / 2 + int(ys[n] * 2.0))
	for n in 2:
		var lo: int = 0 if n == 0 else (middle_y[0] + middle_y[1]) / 2
		var hi: int = (middle_y[0] + middle_y[1]) / 2 if n == 0 else BEAM_VIEW.y
		var tops: Array[int] = []
		var spans: Array[int] = []
		for x in range(BEAM_VIEW.x / 2 - int(BEAM_LENGTH * 0.5), BEAM_VIEW.x / 2 + int(BEAM_LENGTH * 0.5)):
			var top: int = -1
			var bottom: int = -1
			for y in range(lo, hi):
				if drawn.get_pixel(x, y).a > 0.5:
					top = y if top < 0 else top
					bottom = y
			if top >= 0:
				tops.append(top)
				spans.append(bottom - top + 1)
		if tops.is_empty():
			failed.append("the %s beam drew nothing with %s" % ["plain" if n == 0 else "grown", method])
			return
		# Its body: the narrowest column (no ripple or bulge out on either side) less its one core pixel.
		widths.append(float(spans.min() - 1))
		steps.append(tops.max() - tops.min())
	print("RENDERER SHADERS: the beams' sizes: widths %s, edge steps %s (art pixels)" % [widths, steps])
	if absf(widths[1] / widths[0] / BEAM_SIZE - 1.0) > BEAM_WIDTH_SLACK:
		failed.append("a beam %.2f times its look at rest is drawn %.2f times as wide with %s" % [BEAM_SIZE, widths[1] / widths[0], method])
	if steps[1] > steps[0] + BEAM_STEP_SLACK:
		failed.append("a grown beam's edge steps %d art pixels, a plain one's %d, with %s (its ripple is not 1 px)" % [steps[1], steps[0], method])


## The woken island: a staff walking over the circle's rings, a fire bolt's trail beside it and a
## ripple's band.
func _woken(field: HubFieldScript) -> void:
	field.awake = true
	field.rings.reached = 3
	field.rings.clock = 0.4
	field.glow.disc(FIELD_AT, HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, HubFieldScript.WALK_BUDGET)
	field.glow.disc(FIELD_AT + Vector2(-16.0, 12.0), HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, HubFieldScript.WALK_BUDGET)
	var fire: int = FieldLook.spell_of(Palette.shades_of(&"fire")[1])
	for i in 10:
		field.glow.stamp(field.glow.texel_at(FIELD_AT + Vector2(-40.0 + i * 4.0, -24.0)), FieldLook.FLARE - (i % 3), fire, FieldGlow.Source.SHOT)
	var void_ramp: int = FieldLook.spell_of(Palette.shades_of(&"void")[1])
	for i in 24:
		var a: float = TAU * float(i) / 24.0
		field.glow.stamp(field.glow.texel_at(FIELD_AT + Vector2(28.0, 20.0) + Vector2(cos(a), sin(a)) * 14.0), FieldLook.LIT, void_ramp, FieldGlow.Source.RIPPLE)
	for i in 4:
		field.step(0.0, null, null, null, FIELD_ROOM, false)


## Ring 2 going out before the awakening, as the guide's live ring (`PulseView`): ring 1 past (level 1
## told), pulse 2 told, its ring's front just past FIELD_AT.
func _shockwave(field: HubFieldScript) -> void:
	var guide: int = 3
	field.call(&"_on_guide_placed", guide, FIELD_AT, null)
	field.call(&"_on_level", 1)
	field.step(1.0 / 60.0, null, PulseView.new(), null, FIELD_ROOM, false)
	field.call(&"_on_pulsed", 2, FIELD_AT)
	var ring := PulseView.new()
	ring.hold(1)
	ring.id[0] = 1
	ring.caster[0] = guide
	ring.centre[0] = FIELD_AT - Vector2(SHOCK_FROM, 0.0)
	ring.radius[0] = SHOCK_FROM + SHOCK_PAST
	ring.rings = 1
	field.rings.clock = 0.4
	field.step(1.0 / 60.0, null, ring, null, FIELD_ROOM, false)

