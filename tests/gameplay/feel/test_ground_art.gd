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
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")

## Two crypt rooms laid unmirrored.
const ROOM: StringName = &"arena_03"
const OTHER: StringName = &"arena_05"
## The most frames a load may take here.
const LOAD_FRAMES: int = 600
## The art loaded at once, and the textures made on the game's thread meanwhile, in the race's test.
const ART_LOADS: int = 120
const TEXTURES_MADE: int = 20000


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


func _layout(id: StringName = ROOM) -> Node:
	var room := _registry().get_resource(&"rooms", id) as RoomBase
	return own(room.scene.instantiate())


func _art(registry: RegistryScript) -> ArtScript:
	var art := ArtScript.new()
	art.registry = registry
	return art


## Whether `layer` has a picture to draw: its own, or its near one's.
static func _shows(layer: Sprite2D) -> bool:
	var near := layer.texture as NearPicture
	return near.atlas != null if near != null else layer.texture != null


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
		check(not _shows(layer), "%s holds no art till it is put on" % at)
		check(RegistryScript.is_art_path(paths[at]) and ResourceLoader.exists(paths[at]), "%s names art that exists: %s" % [at, paths[at]])
	check_equal(ArtScript.key_of(paths), ArtScript.key_of(ArtScript.paths_of(_layout())), "one key a template")


## The near pictures are the rooms' own, so Feel's art takes them off as it goes, its pieces gone or not (2026-12-28: a
## suite before this one left a room dressed).
func test_ground_art_that_goes_takes_its_near_pictures_off() -> void:
	var layout: Node = _layout(&"arena_08")
	var layer := layout.get_node(ArtScript.paths_of(layout, true).keys()[0] as NodePath) as Sprite2D
	check(_worn_a_while(layout, layer), "worn")
	check(not _shows(layer), "taken off as it goes")


## Whether `layer` shows its near picture while an art of its own dresses `layout`, gone as this returns.
func _worn_a_while(layout: Node, layer: Sprite2D) -> bool:
	var art: ArtScript = _art(_registry())
	var near: Dictionary = ArtScript.paths_of(layout, true)
	art.put_on_near(layout, art.take(ArtScript.key_of(near), near), near)
	return _shows(layer)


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
	check(await _load(art, key), "loaded (on the loader's threads where art loads on them)")
	check(art.is_ready(key, paths), "ready once loaded")
	var waited: int = registry.art_waited
	art.put_on(layout, key, paths, BakeScript.LET_GO_META)
	check_equal(registry.art_waited, waited, "put on with no wait on the game's thread")
	for at: NodePath in paths:
		var layer := layout.get_node(at) as Sprite2D
		check(_shows(layer) and layer.texture.get_size() == _size_of(registry.art_load(paths[at])), "%s wears its art" % at)
		check(layer.texture is NearPicture or layer.has_meta(BakeScript.LET_GO_META), "%s lets it go once baked" % at)
	var again: Node = _layout()
	art.put_on(again, key, paths, BakeScript.LET_GO_META)
	check_equal(art.reused, 2, "a second piece of the template finds it kept")
	check(art.kept_bytes() > 0, "its bytes counted")
	# For a bake: the big layers bare, their pictures handed over (#1582).
	var bare: Node = _layout()
	var pictures: Dictionary = art.put_on_bare(bare, key, paths, BakeScript.LET_GO_META)
	check_equal(pictures.size(), 2, "the 2x floor and the rock face are pictures")
	for at: NodePath in paths:
		check((bare.get_node(at) as Sprite2D).texture == null if pictures.has(at) else (bare.get_node(at) as Sprite2D).texture != null, "%s bare only with its picture handed over" % at)


func _size_of(art: Resource) -> Vector2:
	return Vector2((art as Image).get_size()) if art is Image else (art as Texture2D).get_size()


## Every ground's 2x floor and rock face is imported as an image (`importer="image"`): as a texture its
## whole floor would go to the graphics card in the frame it loads (#1582).
func test_every_ground_s_big_art_is_an_image() -> void:
	var registry: RegistryScript = _registry()
	var seen: int = 0
	for id: StringName in registry.get_ids(&"rooms"):
		var room := registry.get_resource(&"rooms", id) as RoomBase
		if room == null or room.scene == null:
			continue
		for path: String in ArtScript.paths_of(own(room.scene.instantiate())).values():
			if path.ends_with("_ground_floor@2x.png") or path.ends_with("_ground_under@2x.png"):
				seen += 1
				check(registry.art_load(path) is Image, "%s: set importer=\"image\" in its .import (copy another ground's)" % path)
	check(seen > 100, "the rooms' grounds looked at (%d)" % seen)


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
		check(_shows(layout.get_node(at) as Sprite2D), "%s put on before the bake" % at)
	check(layout.has_node(NodePath(BakeScript.BAKE)), "baked")
	bake.tiles_a_frame = 100
	bake.step(10)
	bake.step(11)
	check(BakeScript.is_baked(layout), "shown")
	for at: NodePath in paths:
		# (What lies in the room is drawn beside the bake too: worn while the piece is near.)
		var near: bool = (layout.get_node(at) as Sprite2D).texture is NearPicture
		check_equal(_shows(layout.get_node(at) as Sprite2D), near, "%s's art let go once the bake shows" % at)
	check((layout.get_node("Floor") as Sprite2D).has_meta(BakeScript.KEPT_META), "the 1x floor kept for a release")


## In the game a piece is baked before the picture reaches it: its 2x floor and rock face are sent a
## tile's part at a time, never whole (#1582), an unmirrored piece's (of its art) and a mirrored one's
## (of its drawing) alike; and one the picture reaches first wears them whole, so no floor shows bare.
func test_a_piece_out_of_the_picture_is_baked_bare_and_dressed_as_the_picture_reaches_it() -> void:
	for mirror: Vector2i in [Vector2i.ZERO, Vector2i(1, 0)]:
		var layout: Node = _layout()
		if mirror != Vector2i.ZERO:
			layout.set_meta(ShapeScript.MIRROR_META, mirror)
		var ground_layout := LayoutScript.new()
		ground_layout.registry = _registry()
		var bake := BakeScript.new()
		bake.enabled = true
		bake.picture_scale = 2
		ground_layout.bake = bake
		own(ground_layout)
		root.add_child(layout)
		ground_layout.keep_near(Rect2(-9000.0, -9000.0, 640.0, 360.0))
		ground_layout._on_piece_laid(ROOM, 1, layout)
		check_equal(ground_layout.drawn, 0 if mirror == Vector2i.ZERO else 1, "%s: drawn only when mirrored" % mirror)
		check_equal(bake.pending_count(), 1, "%s: its bake begun" % mirror)
		var ground := layout.get_node("Floor") as Sprite2D
		var big: Array[Sprite2D] = [ground.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D, ground.find_child("Underside", true, false) as Sprite2D]
		for layer in big:
			check(layer.texture == null, "%s: %s is sent in parts, not whole" % [mirror, layer.name])
		ground_layout.keep_near(ground.get_global_transform() * ground.get_rect())
		for layer in big:
			check(layer.texture != null, "%s: %s worn as the picture reaches it" % [mirror, layer.name])
		root.remove_child(layout)


## A piece far from every view lets its art go, the walls' (drawn live, never baked) among it, and the
## walls' colour sample dresses only what the walls' bodies hold.
func test_a_far_piece_lets_its_art_go_and_the_walls_sample_loads_only_the_walls() -> void:
	var registry: RegistryScript = _registry()
	var art: ArtScript = _art(registry)
	var layout: Node = _layout()
	var paths: Dictionary = ArtScript.paths_of(layout)
	var key: String = ArtScript.key_of(paths)
	art.put_on(layout, key, paths, BakeScript.LET_GO_META)
	art.let_go(layout, BakeScript.LET_GO_META)
	for at: NodePath in paths:
		check(not _shows(layout.get_node(at) as Sprite2D), "%s let go" % at)
	check(art.is_kept(key), "kept here by template for its return")
	var walls: Node = _layout()
	ArtScript.wear_walls_now(walls, registry)
	for at: NodePath in ArtScript.paths_of(walls):
		var layer := walls.get_node(at) as Sprite2D
		check(_shows(layer) == (layer.get_parent() is StaticBody2D), "%s dressed only on a wall's body" % at)


## A request under way is taken when its art is asked for at once (so the loader lets it go, and its
## art is freed with its last holder), and counted as a wait. On the loader's threads even headless:
## one load, taken at once, so the game's thread makes no texture while it runs (`Registry.art_threads`).
func test_a_request_under_way_is_taken() -> void:
	var registry: RegistryScript = _registry()
	var path: String = ArtScript.paths_of(_layout(OTHER)).values()[0]
	var threads_were: bool = registry.art_threads
	registry.art_threads = true
	registry.art_request(path)
	check(ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "a request under way")
	var waited: int = registry.art_waited
	var texture: Texture2D = registry.art_take(path)
	registry.art_threads = threads_were
	check(texture != null, "taken")
	check_equal(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no request left with the loader")
	check(registry.art_waited >= waited, "a wait if it was not done")


## Art loads on the loader's threads only where the game draws (`Registry.art_on_threads`): never
## headless, where Godot's stand-in renderer keeps its textures in a table that is not thread-safe.
func test_art_loads_on_threads_only_where_the_game_draws() -> void:
	check(RegistryScript.art_on_threads_for(true, "X11"), "a build with threads, drawing")
	check(RegistryScript.art_on_threads_for(true, "Windows"), "on any display it draws on")
	check(not RegistryScript.art_on_threads_for(false, "X11"), "no threads, none")
	check(not RegistryScript.art_on_threads_for(true, "headless"), "headless, none")
	check_equal(RegistryScript.art_on_threads(), RegistryScript.art_on_threads_for(OS.has_feature("threads"), DisplayServer.get_name()), "this run's")


## Textures made on the game's thread while art loads lose none, and leave none behind at exit (the
## daily build's bot tests, 2026-12-19: headless, art loaded on the loader's threads raced the game's
## own textures in the stand-in renderer's table, which logged "Parameter "t" is null" and textures
## leaked at exit, and the runner failed the file for it). Many loads at once, and textures made all
## the while.
func test_textures_made_while_art_loads_lose_none() -> void:
	var registry: RegistryScript = _registry()
	var paths: PackedStringArray = PackedStringArray()
	for id: StringName in registry.get_ids(&"rooms"):
		var room := registry.get_resource(&"rooms", id) as RoomBase
		if room == null or room.scene == null:
			continue
		for path: String in ArtScript.paths_of(own(room.scene.instantiate())).values():
			if not paths.has(path) and not ResourceLoader.has_cached(path):
				paths.append(path)
		if paths.size() >= ART_LOADS:
			break
	check(paths.size() > 0, "art not loaded yet to load")
	for path: String in paths:
		registry.art_request(path)
		if not registry.art_threads:
			check_equal(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no load on the loader's threads where art loads on none")
	check_equal(registry.art_threads, RegistryScript.art_on_threads(), "this run's (headless: none)")
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	var lost: int = 0
	for i in TEXTURES_MADE:
		var texture := ImageTexture.create_from_image(image)
		if texture.get_image() == null:
			lost += 1
	check_equal(lost, 0, "every texture made holds its picture")
	for path: String in paths:
		check(registry.art_take(path) != null, "%s loaded" % path)
		check_equal(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no request left with the loader")


const CASTLE_ROOM: StringName = &"castle_wax"


## The near pictures of `root`'s sprites, each once.
static func _near_in(root_of: Node) -> Array[NearPicture]:
	var found: Array[NearPicture] = []
	for sprite: Node in root_of.find_children("*", "Sprite2D", true, false):
		var near := (sprite as Sprite2D).texture as NearPicture
		if near != null and not found.has(near):
			found.append(near)
	return found


## A room's large pictures (2026-12-27: about 90 MB of video memory held in every run) are here only while a piece shows them.
func test_a_rooms_large_pictures_are_worn_by_its_pieces_and_let_go_with_the_last() -> void:
	var registry: RegistryScript = _registry()
	var art: ArtScript = _art(registry)
	var one: Node = _layout(CASTLE_ROOM)
	var two: Node = _layout(CASTLE_ROOM)
	var near: Array[NearPicture] = _near_in(one)
	check(near.size() > 0, "the room has large pictures")
	for picture in near:
		check(picture.atlas == null and picture.get_size() == picture.region.size and picture.get_size().x > 0.0, "%s: its size, and nothing held" % picture.path)
		check_equal(ArtDetail.of(picture), ArtDetail.DETAIL if picture.path.contains("@2x") else 1, "%s: its detail before it is worn" % picture.path)
	var paths: Dictionary = ArtScript.paths_of(one)
	check(paths.has(^"Floor") and not ArtScript.paths_of(one, true, true).has(^"Floor"), "its floor's too, but for a mirrored piece, which draws its own")
	var key: String = ArtScript.key_of(paths)
	for layout: Node in [one, two]:
		art.put_on_near(layout, art.take(key, paths), paths)
	for picture in near:
		check(picture.atlas != null and picture.atlas.get_size() == picture.region.size, "%s: worn, as big as its scene says" % picture.path)
	art.put_on_near(one, art.take(key, paths), paths)
	art.let_go(one, BakeScript.LET_GO_META)
	check(near.all(func(picture: NearPicture) -> bool: return picture.atlas != null), "the other piece still shows them")
	two.free()
	art.let_go_of_gone()
	check(near.all(func(picture: NearPicture) -> bool: return picture.atlas == null), "the last one gone: let go")


## Mirrored or not, a piece's floor is baked with its large pictures on; far from the picture they are let go with the
## bake, back near it they are on again before it is baked again, and with the piece gone nothing holds them. As the game
## lays it: by jobs, seen at once (loaded there and then) or come near (loaded ahead).
func test_a_piece_is_baked_with_its_large_pictures_on_each_time_it_comes_near() -> void:
	for mirror: Vector2i in [Vector2i.ZERO, Vector2i(1, 0)]:
		for seen: bool in [true, false]:
			var said: String = "mirrored %s, seen %s" % [mirror, seen]
			var room := _registry().get_resource(&"rooms", CASTLE_ROOM) as RoomBase
			var layout: Node = _layout(CASTLE_ROOM)
			layout.set_meta(PieceShape.GROUND_MIRROR_META, mirror)
			root.add_child(layout)
			var ground := own(LayoutScript.new()) as LayoutScript
			ground.registry = _registry()
			ground.later = own(LaidLooksScript.new()) as LaidLooksScript
			var bake := own(BakeScript.new()) as BakeScript
			bake.enabled = true
			bake.picture_scale = 1
			ground.bake = bake
			root.add_child(ground)
			var near: Array[NearPicture] = _near_in(layout)
			# A mirrored piece draws its own floor: the file's is never loaded for it.
			var plain_floor := (layout.get_node(^"Floor") as Sprite2D).texture as NearPicture
			check(near.has(plain_floor), "%s: the floor is one" % said)
			if mirror != Vector2i.ZERO:
				near.erase(plain_floor)
			var on := func(picture: NearPicture) -> bool: return picture.atlas != null
			check(near.size() > 0 and not near.any(on), "%s: bare before it is laid" % said)
			ground._on_piece_laid(room.id, 3, layout)
			var box: Rect2 = LayoutScript.box_of(layout)
			var here := Rect2(box.get_center(), Vector2(64.0, 64.0))
			var away := Rect2(box.end + Vector2.ONE * LayoutScript.RELEASE_MARGIN * 2.0, Vector2(64.0, 64.0))
			if not seen:
				check(await _done_ahead(ground, away), "%s: done ahead" % said)
			ground.later.step(here)
			check(ground.later.waiting() == 0 and near.all(on), "%s: on as its floor is baked" % said)
			check((plain_floor.atlas != null) == (mirror == Vector2i.ZERO), "%s: its floor's picture only where it shows it" % said)
			ground.keep_near(here)
			ground.bake.tiles_a_frame = 100
			var drawn: int = 10
			while not BakeScript.is_baked(layout) and drawn < 100:
				ground.bake.step(drawn)
				drawn += 1
			check(BakeScript.is_baked(layout), "%s: its bake shown" % said)
			ground.keep_near(away)
			check_equal(ground.let_go(), 1, "%s: its bake let go" % said)
			check(not near.any(on), "%s: let go with it" % said)
			ground.keep_near(here)
			ground.later.step(here)
			check(ground.let_go() == 0 and near.all(on), "%s: on again as it is baked again" % said)
			root.remove_child(layout)
			layout.free()
			ground._process(0.0)
			check(not near.any(on), "%s: the piece gone, let go" % said)


## A picture that shows only what reaches past a piece's floor (the wood behind a graveyard, a wall's light) shows it worn
## (a far teleport, 2026-12-27: seven of them bare till their loads were done).
func test_what_reaches_past_the_floor_is_on_as_it_is_seen() -> void:
	for id: StringName in [&"grave_open", &"arena_18"]:
		for mirror: Vector2i in [Vector2i.ZERO, Vector2i(1, 0)]:
			var layout: Node = _layout(id)
			layout.set_meta(PieceShape.GROUND_MIRROR_META, mirror)
			(layout as Node2D).position = Vector2(3000.0, 2000.0)
			root.add_child(layout)
			var ground := own(LayoutScript.new()) as LayoutScript
			ground.registry = _registry()
			ground.later = own(LaidLooksScript.new()) as LaidLooksScript
			root.add_child(ground)
			ground._on_piece_laid(id, 3, layout)
			var floor_box: Rect2 = LayoutScript.box_of(layout)
			var past: Sprite2D = null
			var spot: Vector2 = Vector2.ZERO
			for node: Node in layout.find_children("*", "Sprite2D", true, false):
				var sprite := node as Sprite2D
				var box: Rect2 = sprite.get_global_transform() * sprite.get_rect()
				if sprite.texture is NearPicture and box.position.y < floor_box.position.y - 40.0:
					past = sprite
					spot = Vector2(box.get_center().x, box.position.y)
			check(past != null, "%s: a picture reaches past its floor" % id)
			if past == null:
				continue
			ground.later.step(Rect2(spot - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
			check((past.texture as NearPicture).atlas != null, "%s, mirrored %s: %s is on as it is seen" % [id, mirror, (past.texture as NearPicture).path])
			root.remove_child(layout)
			layout.free()
			ground._process(0.0)


## `ground`'s jobs done with the picture `away` from them (within LOAD_FRAMES frames).
func _done_ahead(ground: LayoutScript, away: Rect2) -> bool:
	for i in LOAD_FRAMES:
		ground.later.step(away)
		if ground.later.waiting() == 0:
			return true
		await root.get_tree().process_frame
	return false


## tools/near_pictures.py wrote the size of each into its scene: the file's own.
func test_every_near_picture_is_as_big_as_its_file() -> void:
	var seen: Dictionary[String, Vector2] = {}
	for id: StringName in _registry().get_ids(&"rooms"):
		var room := _registry().get_resource(&"rooms", id) as RoomBase
		if room.scene == null:
			continue
		var layout: Node = room.scene.instantiate()
		for picture in _near_in(layout):
			if not seen.has(picture.path):
				seen[picture.path] = _size_of(_registry().art_load(picture.path))
			check_equal(picture.region, Rect2(Vector2.ZERO, seen[picture.path]), "%s in %s" % [picture.path, id])
		layout.free()
	check(seen.size() > 90, "%d pictures" % seen.size())


## A picture several rooms show counts once towards what is kept, however many hold it, and goes with the last of them:
## counted once a room, a few crypts filled the web's share, and their art was let go and loaded again on the way.
func test_a_picture_two_rooms_share_counts_once() -> void:
	var art: ArtScript = ArtScript.new()
	var shared: ImageTexture = ImageTexture.create_from_image(Image.create_empty(64, 64, false, Image.FORMAT_RGBA8))
	var own_one: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	var a: int = 64 * 64 * 4
	var b: int = 32 * 32 * 4
	art._keep("one", {"shared": shared})
	art._keep("two", {"shared": shared, "own": own_one})
	check_equal(art.kept_bytes(), a + b, "the shared one once")
	art._keep("two", {"shared": shared, "own": own_one})
	check_equal(art.kept_bytes(), a + b, "and kept again, the same")
	art.keep_bytes = a + b
	art._keep("three", {"shared": shared})
	check(art.is_kept("one") and art.is_kept("two"), "all three fit")
	art.keep_bytes = a
	art._keep("three", {"shared": shared})
	check_equal(art.kept_bytes(), a, "the last to hold it holds it")
	art.forget()
	check_equal(art.kept_bytes(), 0, "none kept")
