extends "res://tests/support/suite.gd"
## A room's ground art loaded only near a view (gameplay/feel/ground/ground_art.gd; the near-only
## ground art, 2026-12-14): a ground scene's 1x floor is its own (the room's readers measure and
## sample it) and its 2x floor, glow and rock face are named by path, loaded on the loader's threads
## nearest first and a few at once, kept by template up to a budget, put on a laid piece's layers and
## let go once its floor is baked; the registry loads them (the one place a computed path is loaded),
## and counts every wait on the game's thread.
const ArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const LayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Two crypt rooms laid unmirrored.
const ROOM: StringName = &"arena_03"
const OTHER: StringName = &"arena_05"
## The most frames a load may take here.
const LOAD_FRAMES: int = 600


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


func _layout(id: StringName = ROOM) -> Node:
	var room := _registry().get_resource(&"rooms", id) as RoomBase
	return own(room.scene.instantiate())


func _art(registry: RegistryScript) -> ArtScript:
	var art := ArtScript.new()
	art.registry = registry
	return art


## Steps `art` until `key` is kept (false: not within LOAD_FRAMES).
func _load(art: ArtScript, key: String) -> bool:
	for i in LOAD_FRAMES:
		art.step()
		if art.is_kept(key):
			return true
		await root.get_tree().process_frame
	return false


func test_a_ground_scene_holds_its_1x_floor_and_names_the_rest() -> void:
	var layout: Node = _layout()
	var ground := layout.get_node("Floor") as Sprite2D
	check(ground.texture != null and ground.texture.resource_path != "", "the 1x floor is the scene's own (its readers measure it)")
	var paths: Dictionary = ArtScript.paths_of(layout)
	check(paths.size() >= 3, "its 2x floor, glow and rock face are named by path (%d)" % paths.size())
	for at: NodePath in paths:
		var layer := layout.get_node(at) as Sprite2D
		check(layer.texture == null, "%s holds no art till it is put on" % at)
		check(RegistryScript.is_art_path(paths[at]) and ResourceLoader.exists(paths[at]), "%s names art that exists: %s" % [at, paths[at]])
	check_equal(ArtScript.key_of(paths), ArtScript.key_of(ArtScript.paths_of(_layout())), "one key a template")


func test_the_registry_loads_only_art_and_counts_each_wait() -> void:
	var registry: RegistryScript = _registry()
	check(not registry.art_request("res://content/rooms/crypt/arena_03.tres"), "no path that is no art")
	check(not RegistryScript.is_art_path("res://art/../project.godot"), "no way out of art/")
	var path: String = ArtScript.paths_of(_layout()).values()[0]
	var waited: int = registry.art_waited
	var texture: Texture2D = registry.art_take(path)
	check(texture != null, "taken at once")
	check(registry.art_waited >= waited, "a load nobody asked for ahead is a wait, counted")


func test_art_loads_ahead_is_put_on_and_kept_by_template() -> void:
	var registry: RegistryScript = _registry()
	var art: ArtScript = _art(registry)
	var layout: Node = _layout()
	var paths: Dictionary = ArtScript.paths_of(layout)
	var key: String = ArtScript.key_of(paths)
	check(not art.is_ready(key, paths), "not ready before it loads (and asked for now)")
	check(await _load(art, key), "loaded on the loader's threads")
	check(art.is_ready(key, paths), "ready once loaded")
	var waited: int = registry.art_waited
	art.put_on(layout, key, paths, BakeScript.LET_GO_META)
	check_equal(registry.art_waited, waited, "put on with no wait on the game's thread")
	for at: NodePath in paths:
		var layer := layout.get_node(at) as Sprite2D
		check(layer.texture != null and layer.texture.resource_path == paths[at], "%s wears its art" % at)
		check(layer.has_meta(BakeScript.LET_GO_META), "%s lets it go once baked" % at)
	var again: Node = _layout()
	art.put_on(again, key, paths, BakeScript.LET_GO_META)
	check_equal(art.reused, 2, "a second piece of the template finds it kept")
	check(art.kept_bytes() > 0, "its bytes counted")


func test_the_nearest_loads_first_and_a_few_at_once() -> void:
	var art: ArtScript = _art(_registry())
	art.most_loading = 1
	var near: Dictionary = ArtScript.paths_of(_layout(OTHER))
	var far: Dictionary = ArtScript.paths_of(_layout())
	var near_key: String = ArtScript.key_of(near)
	var far_key: String = ArtScript.key_of(far)
	art.rank_of = func(key: String) -> float: return 1.0 if key == near_key else 100.0
	art.prepare(far_key, far)
	art.prepare(near_key, near)
	check(await _load(art, near_key), "the near one loads")
	check(not art.is_kept(far_key) or art.loaded >= 2, "the far one after it")
	check(await _load(art, far_key), "then the far one")


func test_kept_art_past_the_budget_lets_the_least_used_go() -> void:
	var art: ArtScript = _art(_registry())
	var first: Dictionary = ArtScript.paths_of(_layout())
	var second: Dictionary = ArtScript.paths_of(_layout(OTHER))
	art.take(ArtScript.key_of(first), first)
	art.keep_bytes = 1
	art.take(ArtScript.key_of(second), second)
	check(art.is_kept(ArtScript.key_of(second)) and not art.is_kept(ArtScript.key_of(first)), "the newest kept, the older let go")


func test_a_laid_piece_wears_its_art_and_lets_it_go_once_baked() -> void:
	var layout: Node = _layout()
	var ground_layout := LayoutScript.new()
	ground_layout.registry = _registry()
	var bake := BakeScript.new()
	bake.enabled = true
	bake.picture_scale = 1
	ground_layout.bake = bake
	own(ground_layout)
	root.add_child(layout)
	ground_layout._on_piece_laid(ROOM, 1, layout)
	var paths: Dictionary = ArtScript.paths_of(layout)
	for at: NodePath in paths:
		check((layout.get_node(at) as Sprite2D).texture != null, "%s put on before the bake" % at)
	var viewport := layout.get_node_or_null(NodePath(BakeScript.BAKE)) as SubViewport
	check(viewport != null, "baked")
	if viewport == null:
		return
	bake.show_bake(viewport)
	for at: NodePath in paths:
		check((layout.get_node(at) as Sprite2D).texture == null, "%s's art let go once the bake shows" % at)
	check((layout.get_node("Floor") as Sprite2D).has_meta(BakeScript.KEPT_META), "the 1x floor kept for a release")


## A piece far from every view lets its art go, the walls' (drawn live, never baked) among it, and the
## walls' colour sample dresses only what the walls' bodies hold.
func test_a_far_piece_lets_its_art_go_and_the_walls_sample_loads_only_the_walls() -> void:
	var registry: RegistryScript = _registry()
	var art: ArtScript = _art(registry)
	var layout: Node = _layout()
	var paths: Dictionary = ArtScript.paths_of(layout)
	var key: String = ArtScript.key_of(paths)
	art.put_on(layout, key, paths, BakeScript.LET_GO_META)
	ArtScript.let_go(layout, BakeScript.LET_GO_META)
	for at: NodePath in paths:
		check((layout.get_node(at) as Sprite2D).texture == null, "%s let go" % at)
	check(art.is_kept(key), "kept here by template for its return")
	var walls: Node = _layout()
	ArtScript.wear_walls_now(walls, registry)
	for at: NodePath in ArtScript.paths_of(walls):
		var layer := walls.get_node(at) as Sprite2D
		check((layer.texture != null) == (layer.get_parent() is StaticBody2D), "%s dressed only on a wall's body" % at)


## A request under way is taken when its art is asked for at once (so the loader lets it go, and its
## art is freed with its last holder), and counted as a wait.
func test_a_request_under_way_is_taken() -> void:
	var registry: RegistryScript = _registry()
	var path: String = ArtScript.paths_of(_layout(OTHER)).values()[0]
	registry.art_request(path)
	var waited: int = registry.art_waited
	var texture: Texture2D = registry.art_take(path)
	check(texture != null, "taken")
	check_equal(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no request left with the loader")
	check(registry.art_waited >= waited, "a wait if it was not done")
