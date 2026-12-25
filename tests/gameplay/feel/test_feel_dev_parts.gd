extends "res://tests/support/suite.gd"
## Feel's parts of the developer's view (gameplay/feel/feel_dev_parts.gd): each finds what it hides
## on the game's Feel, hides it switched off and shows it again switched on, and a setting's part
## (shadows, particles) puts the setting back as it was.

const FeelDevParts := preload("res://gameplay/feel/feel_dev_parts.gd")


## The members the parts read by name are Feel's (a rename would leave a part hiding nothing).
func test_the_members_a_part_reads_are_feels() -> void:
	var feel: Node = root.get_node("Feel")
	for name: StringName in [&"_unseen", &"_void", &"_void_tiles", &"_hub_dark", &"_cover_rooms", &"_ground_layout", &"_gate_world_marks", &"_mouth_symbols", &"_mouths"]:
		check(feel.get(name) is Node, "Feel has %s" % name)
	check((feel.get(&"_ground_layout") as Object).has_method(&"laid_roots"), "the ground layout lists its laid pieces")
	check(feel.get(&"step_profile") is PackedInt64Array, "Feel's step profile is read by the measure")


func test_each_part_hides_its_items_and_shows_them_again() -> void:
	var feel: Node = root.get_node("Feel")
	var view: DevView = DevView.main()
	for id: StringName in [&"dark", &"cover", &"marks", &"light", &"spectacle"]:
		var items: Array[CanvasItem] = FeelDevParts.items_of(feel, id)
		var was: Array[bool] = []
		for item in items:
			was.append(item.visible)
		view.set_on(id, false)
		for item in items:
			check(not item.visible, "%s hides %s" % [id, item.name])
		view.set_on(id, true)
		for at in items.size():
			check_equal(items[at].visible, was[at], "%s shows %s as it was" % [id, items[at].name])
	check(not FeelDevParts.items_of(feel, &"dark").is_empty(), "the dark part finds the dark and the void")


func test_a_settings_part_puts_the_setting_back() -> void:
	var feel: Node = root.get_node("Feel")
	var view: DevView = DevView.main()
	var spectacle: Object = feel.call(&"spectacle")
	var shadows_were: bool = spectacle.get(&"shadows_on")
	view.set_on(&"shadows", false)
	check(not spectacle.get(&"shadows_on"), "shadows off")
	view.set_on(&"shadows", true)
	check_equal(spectacle.get(&"shadows_on"), shadows_were, "shadows as they were")
	view.set_on(&"particles", false)
	check(not feel.get(&"particles_enabled"), "particles off")
	view.set_on(&"particles", true)
	check(feel.get(&"particles_enabled"), "particles on again")


## "Half-size light" (the owner, 2026-12-14: compare the two on a real GPU with F3): off, the light's
## factor is worked out at the view's full size, the apply rect told so; on, at half size again.
func test_the_half_size_light_part_switches_the_lights_size() -> void:
	var feel: Node = root.get_node("Feel")
	var view: DevView = DevView.main()
	check(FeelDevParts.PARTS.has(&"light_half"), "a part of the overlay")
	var was: bool = bool(feel.call(&"spectacle").get(&"spell_light"))
	feel.call(&"set_spell_light", true)
	var light: Object = feel.call(&"spectacle").get(&"light")
	if light == null:
		check(false, "the light is made")
		return
	var targets: Object = light.get(&"targets")
	check_equal(float(targets.get(&"downscale")), 2.0, "half size by default")
	view.set_on(&"light_half", false)
	check_equal(float(targets.get(&"downscale")), 1.0, "off: the view's full size")
	view.set_on(&"light_half", true)
	check_equal(float(targets.get(&"downscale")), 2.0, "on: half size again")
	feel.call(&"set_spell_light", was)
