extends "res://tests/support/suite.gd"
## The hub folk (meta progression MP8, content/folk; `FolkBase`): every folk the registry finds is sound
## (its look fits its frames, its lines are speech), names an islet that names it back and keeps that
## islet's place; their orders are their own, the Wright first and caged in the first boss's room;
## each is meta content held in the FOLK set, so a fully unlocked save has every one rescued.

const RegistryScript := preload("res://core/registry/registry.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


func test_every_folk_is_sound() -> void:
	var folk: Array[FolkBase] = FolkBase.all_of(_registry())
	check_equal(folk.size(), 5, "five folk")
	for one: FolkBase in folk:
		check_equal(one.problems(), PackedStringArray(), "%s is sound" % one.id)
		check_equal(String(one.id), one.resource_path.get_base_dir().get_file(), "%s: its id is its folder's name" % one.id)


func test_each_names_an_islet_that_names_it_back_and_keeps_its_place() -> void:
	for one: FolkBase in FolkBase.all_of(_registry()):
		var islet: IsletBase = _registry().get_resource(&"islets", one.islet) as IsletBase
		check(islet != null, "%s: its islet %s is there" % [one.id, one.islet])
		if islet == null:
			continue
		check_equal(islet.folk, one.id, "%s: its islet names it" % one.id)
		check_equal(islet.place, one.place, "%s: the place it keeps is its islet's" % one.id)
	for islet: Resource in _registry().get_all(&"islets"):
		var data := islet as IsletBase
		if data != null:
			check(_registry().get_resource(FolkBase.FOLDER, data.folk) != null, "%s: its folk is there" % data.id)


func test_their_orders_are_their_own_the_wright_first() -> void:
	var folk: Array[FolkBase] = FolkBase.all_of(_registry())
	var orders: Dictionary[int, StringName] = {}
	for one: FolkBase in folk:
		check(not orders.has(one.order), "%s: its order %d is its own" % [one.id, one.order])
		orders[one.order] = one.id
	check_equal(folk[0].id, &"wright", "the Wright first")
	check(folk[0].first_biome and folk[0].cage_kinds == ([&"boss"] as Array[StringName]), "caged in the first biome's boss room")
	for one: FolkBase in folk.slice(1):
		for kind: StringName in one.cage_kinds:
			check(_registry().get_resource(&"room_kinds", kind) != null, "%s: its cage's kind %s is a room kind" % [one.id, kind])


func test_each_is_meta_content_and_a_full_save_has_every_one_rescued() -> void:
	var everything: SaveMeta = SaveMeta.everything(_registry())
	for one: FolkBase in FolkBase.all_of(_registry()):
		check(MetaContent.is_one(one), "%s is meta content" % one.id)
		check_equal(MetaContent.sets_of(one), [RunMeta.FOLK] as Array[StringName], "held in the FOLK set")
		check(everything.has(SaveMeta.FOLK, one.id), "%s rescued in a fully unlocked save" % one.id)
	var wright: FolkBase = _registry().get_resource(FolkBase.FOLDER, &"wright") as FolkBase
	var meta := RunMeta.new()
	check(not wright.is_rescued(meta), "not rescued in a new meta")
	meta.add(RunMeta.FOLK, &"wright")
	check(wright.is_rescued(meta), "rescued once in the FOLK set")


func test_its_frames_wrap_round_its_strip() -> void:
	var wright: FolkBase = _registry().get_resource(FolkBase.FOLDER, &"wright") as FolkBase
	check_equal(wright.frame_rect(0), Rect2(0, 0, 64, 96), "the first")
	check_equal(wright.frame_rect(5), Rect2(64, 0, 64, 96), "wrapping round its four")
	var broken := FolkBase.new()
	check(broken.problems().size() >= 4, "no id, no islet, no cage kind, no look, no lines: each said")
