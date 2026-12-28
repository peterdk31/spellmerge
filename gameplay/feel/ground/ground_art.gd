extends RefCounted
## A room's ground art loaded only for the pieces near a view (the near-only ground art, 2026-12-14:
## the rooms' scenes held every template's 2x floor, glow, rock face and walls' art, all of it loaded
## in a run). A ground scene names those layers' art by path (`ART_META`, tools/ground_shape.py;
## its 1x floor, but for a small one's or the hub's, is a `NearPicture`: the room's readers measure it by its region and
## read its colours beside it, `RoomBase.floor_shades`), and an unmirrored
## piece (a mirrored one draws its own, `GroundShape`) asks for it here as the look-ahead reaches it
## (`prepare`, from `LaidLooks.ahead`) and bakes its floor of it once it is loaded (`is_ready`, a job's
## readiness; `take`; `ground_layout.gd`). It stays here, kept by template, up to KEEP_BYTES (the least
## used let go first), so a piece walked away from and back to finds it again with no load.
##
## **The 2x floors and rock faces are Images** (`importer="image"` in their `.import`; #1582): loaded off
## the graphics card, handed to the bake as they are (`pictures`), which sends them there a tile's part
## a frame (`floor_tiles.gd`), not up to 20 MB in the frame they are loaded. The glow, a sixteenth of
## their size, is a texture.
##
## **No wait on the game's thread mid-walk:** the loads run on the loader's threads (the registry's
## `art_request`), at most `most_loading` at once (one on the web, whose pool the ground's drawing and
## Feel share), the nearest piece's first (`rank_of`, as `GroundDrawings`). A piece is looked at from
## `LaidLooks.AHEAD_REACH` (2496 px) of a wizard, about a second of a dash before Flow lays it, and its
## job waits for its art (`is_ready`) unless the picture reaches the piece (then `take` loads it at
## once, counted in the registry's `art_waited`). Where art loads on no threads (a build with none,
## or a headless run: the registry's `art_threads`) one template loads a frame on the game's thread
## (`step`, each load counted in `art_waited` too). The walls' art, drawn live (not baked), is let go
## as the piece's bake is (`ground_layout.gd`'s `keep_near`) and put on again with the rest. View only:
## nothing of the game reads the art.

const RegistryScript := preload("res://core/registry/registry.gd")

## The metadata naming a layer's art by path (tools/ground_shape.py's `ART_META`).
const ART_META: StringName = &"ground_art"
## The ground's floor, the layout's own child (tools/ground_shape.py).
const FLOOR: StringName = &"Floor"
## The bytes of art kept when no layer shows it (memory; the glows' video memory): about a fight
## room's and its neighbours'. Less on the web.
const KEEP_BYTES: int = 96 * 1024 * 1024
const KEEP_BYTES_WEB: int = 48 * 1024 * 1024
## The loads under way at once.
const MOST_LOADING: int = 2
const MOST_LOADING_WEB: int = 1

## The registry that loads the art (Feel's; null: nothing loads, nothing is ready).
var registry: RegistryScript = null
## A key's rank, nearest first (its nearest piece's distance squared; `ground_layout.gd`'s).
var rank_of: Callable = Callable()
## The loads under way at once, and the bytes kept unshown (set for the build: smaller on the web).
var most_loading: int = MOST_LOADING_WEB if OS.has_feature("web") else MOST_LOADING
var keep_bytes: int = KEEP_BYTES_WEB if OS.has_feature("web") else KEEP_BYTES
## How many keys' art was loaded, and how many were found kept (for tests and the benchmarks).
var loaded: int = 0
var reused: int = 0

## The art kept, by key: {path: Texture2D or Image}, and when each was last asked for; how many keys hold each path, and
## the bytes of them all, a picture several keys hold once.
var _kept: Dictionary = {}
var _holders: Dictionary[String, int] = {}
var _held: int = 0
var _used: Dictionary = {}
var _clock: int = 0
## The keys waiting to load and the keys loading now, each to its distinct paths (PackedStringArray).
var _waiting: Dictionary = {}
var _loading: Dictionary = {}
## The keys `step` found loaded this frame (made once, cleared, never freed: no frame allocates).
var _done_keys: Array[String] = []
## The near pictures each piece wears, by its layout's instance id, and `let_go_of_gone`'s own.
var _near_worn: Dictionary[int, Array] = {}
var _gone: PackedInt64Array = PackedInt64Array()
const _NONE: Array = []


## As it goes, the near pictures its pieces wear are taken off: they are the rooms' own, and nobody else would.
func _notification(what: int) -> void:
	# (No method of its own can be called then: a static one does it.)
	if what == NOTIFICATION_PREDELETE:
		_take_all_off(_near_worn)


static func _take_all_off(all_worn: Dictionary[int, Array]) -> void:
	for root_id: int in all_worn:
		for near: NearPicture in all_worn[root_id]:
			near.take_off()
	all_worn.clear()


## The paths a laid layout's layers name (`ART_META`, or the file of a `NearPicture` they show), by the layer's path from
## `root` (empty: none, its art is its own). `near_only`: only the near pictures'; `own_floor`: not its
## floor's (a mirrored piece draws its own ground).
static func paths_of(root: Node, near_only: bool = false, own_floor: bool = false) -> Dictionary:
	var found: Dictionary = {}
	if root == null:
		return found
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			stack.append(child)
		if node is Sprite2D and (node as Sprite2D).texture is NearPicture:
			# One Feel laid in it later (a watcher in a window) shows its window's own: that is worn already.
			if node.owner == null and node != root:
				continue
			if own_floor and node.get_parent() == root and node.name == FLOOR:
				continue
			found[root.get_path_to(node)] = ((node as Sprite2D).texture as NearPicture).path
		elif not near_only and node is Sprite2D and node.has_meta(ART_META):
			found[root.get_path_to(node)] = String(node.get_meta(ART_META))
	return found


## `root`'s layers given their art at once, as the game shows them laid (for tests and tools that
## read a ground scene's art: none is kept here, and each load is a wait the registry counts).
## `near_only`: only the near pictures (its floor the 1x one).
static func wear_now(root: Node, registry: RegistryScript, near_only: bool = false) -> void:
	var paths: Dictionary = paths_of(root, near_only)
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer != null and registry != null:
			layer.texture = registry.art_take(paths[at])


## `root`'s layers named by path the walls' bodies hold (`StaticBody2D`: the rock face, the walls' art)
## given their art at once: what a sample of the walls' colours reads (`RoomBase.surface_colors`),
## loading no more.
static func wear_walls_now(root: Node, registry: RegistryScript) -> void:
	var paths: Dictionary = paths_of(root)
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer != null and registry != null and layer.get_parent() is StaticBody2D:
			layer.texture = registry.art_take(paths[at])


## `root`'s layers whose art was put on for a bake (`let_go_meta`) let it go (the piece far from every
## view): `GroundArt` keeps it by template a while, and it is put on again as the piece comes back.
func let_go(root: Node, let_go_meta: StringName) -> void:
	_take_off(root.get_instance_id())
	for at: NodePath in paths_of(root):
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer != null and layer.has_meta(let_go_meta) and not layer.texture is NearPicture:
			layer.texture = null


## `layout` dressed by `wear_now` with the registry under `tree_root` (its autoload), handed back (for
## tests that read a room's layout as a laid piece shows it).
static func worn(layout: Node, tree_root: Node) -> Node:
	wear_now(layout, tree_root.get_node_or_null(^"/root/Registry") as RegistryScript)
	return layout


## A layout's key: its ground scene's paths, the same for every piece of one template.
static func key_of(paths: Dictionary) -> String:
	var list: PackedStringArray = _distinct(paths)
	list.sort()
	return "|".join(list)


## Start loading `key`'s art (`paths`, `paths_of`'s) unless it is kept, waiting or loading: the
## look-ahead's. True when it was asked for now.
func prepare(key: String, paths: Dictionary) -> bool:
	if registry == null or paths.is_empty():
		return false
	if _kept.has(key):
		_touch(key)
		return false
	if _waiting.has(key) or _loading.has(key):
		return false
	_waiting[key] = _distinct(paths)
	return true


## Whether `key`'s art is kept (a job's readiness); one asked for by nobody yet is asked for now.
func is_ready(key: String, paths: Dictionary) -> bool:
	if _kept.has(key) or registry == null or paths.is_empty():
		return true
	prepare(key, paths)
	return false


## `key`'s art, {path: Texture2D or Image}: the kept one, or loaded now (a wait the registry counts).
func take(key: String, paths: Dictionary) -> Dictionary:
	if _kept.has(key):
		reused += 1
		_touch(key)
		return _kept[key]
	var art: Dictionary = {}
	if registry != null:
		for path: String in _distinct(paths):
			art[path] = registry.art_load(path)
	_waiting.erase(key)
	_loading.erase(key)
	_keep(key, art)
	return art


## Puts `key`'s art on `root`'s layers (each named by `ART_META`), each marked as art it lets go once
## its floor is baked (`FloorBake.LET_GO_META`). The layers it could not load draw nothing.
func put_on(root: Node, key: String, paths: Dictionary, let_go_meta: StringName) -> void:
	var bare: Dictionary = put_on_bare(root, key, paths, let_go_meta)
	for at: NodePath in bare:
		(root.get_node(at) as Sprite2D).texture = ArtDetail.mark(ImageTexture.create_from_image(bare[at]), ArtDetail.DETAIL)


## `put_on`, but the layers whose art is an Image are left bare: their pictures, by the layer's path from
## `root`, for the bake to send to the graphics card in parts (`FloorBake.bake`).
func put_on_bare(root: Node, key: String, paths: Dictionary, let_go_meta: StringName) -> Dictionary:
	var art: Dictionary = take(key, paths)
	var pictures: Dictionary = {}
	put_on_near(root, art, paths)
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer == null or layer.texture is NearPicture:
			continue
		var picture := art.get(paths[at], null) as Image
		if picture != null:
			pictures[at] = picture
		layer.texture = art.get(paths[at], null) as Texture2D
		layer.set_meta(let_go_meta, true)
	return pictures


## Puts `art` ({path: Texture2D}) on the near pictures `root`'s layers show (`paths`), each once, until `root` lets them
## go or is gone.
func put_on_near(root: Node, art: Dictionary, paths: Dictionary) -> void:
	var worn: Array[NearPicture] = []
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		var near: NearPicture = layer.texture as NearPicture if layer != null else null
		if near != null and not worn.has(near):
			near.wear(art.get(near.path, null) as Texture2D)
			worn.append(near)
	# (Put on again: the last are taken off after, so nothing is bare between.)
	_take_off(root.get_instance_id())
	if not worn.is_empty():
		_near_worn[root.get_instance_id()] = worn


func _take_off(root_id: int) -> void:
	for near: NearPicture in _near_worn.get(root_id, _NONE):
		near.take_off()
	_near_worn.erase(root_id)


## Once a drawn frame: the near pictures of pieces that are gone are taken off.
func let_go_of_gone() -> void:
	_gone.clear()
	for root_id: int in _near_worn:
		if not is_instance_id_valid(root_id):
			_gone.append(root_id)
	for root_id: int in _gone:
		_take_off(root_id)


## Once a drawn frame: the loads done are kept (a failed one too, as null art: its layers draw
## nothing and it is never asked for again), and the next start, nearest first. Nothing is made but
## the art kept (a load's own dictionary).
func step() -> void:
	if registry == null or (_loading.is_empty() and _waiting.is_empty()):
		return
	_done_keys.clear()
	for key: String in _loading:
		var done: bool = true
		for path: String in _loading[key] as PackedStringArray:
			if registry.art_status(path) == RegistryScript.ArtStatus.LOADING:
				done = false
				break
		if done:
			_done_keys.append(key)
	for key: String in _done_keys:
		var paths: PackedStringArray = _loading[key]
		_loading.erase(key)
		var art: Dictionary = {}
		for path: String in paths:
			art[path] = registry.art_load(path)
		_keep(key, art)
		loaded += 1
	# Where art loads on no threads (the registry's `art_threads`) a request starts nothing: the art
	# loads at the next `step`, one key a frame.
	var most: int = most_loading if registry.art_threads else 1
	while _loading.size() < most and not _waiting.is_empty():
		var next: String = _nearest_waiting()
		var paths: PackedStringArray = _waiting[next]
		_waiting.erase(next)
		_loading[next] = paths
		for path: String in paths:
			registry.art_request(path)


## Every key kept let go and the waits forgotten (a test's, or a new world's). The loads under way go
## on and are kept as they finish: each must be taken from the loader, or its art stays held for good.
func forget() -> void:
	_kept.clear()
	_holders.clear()
	_held = 0
	_used.clear()
	_waiting.clear()


## The bytes kept now (for tests and the census).
func kept_bytes() -> int:
	return _held


## Whether `key`'s art is kept (for tests).
func is_kept(key: String) -> bool:
	return _kept.has(key)


## `paths`' distinct values (two layers may name one file).
static func _distinct(paths: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in paths.values():
		if not out.has(path):
			out.append(path)
	return out


func _nearest_waiting() -> String:
	var best: String = ""
	var best_rank: float = INF
	for key: String in _waiting:
		var rank: float = float(rank_of.call(key)) if rank_of.is_valid() else 0.0
		if best == "" or rank < best_rank:
			best = key
			best_rank = rank
	return best


func _keep(key: String, art: Dictionary) -> void:
	_drop(key)
	_kept[key] = art
	for path: String in art:
		_holders[path] = _holders.get(path, 0) + 1
		if _holders[path] == 1:
			_held += _bytes_of(art[path])
	_touch(key)
	_trim(key)


func _drop(key: String) -> void:
	if not _kept.has(key):
		return
	var art: Dictionary = _kept[key]
	for path: String in art:
		_holders[path] -= 1
		if _holders[path] == 0:
			_holders.erase(path)
			_held -= _bytes_of(art[path])
	_kept.erase(key)
	_used.erase(key)


static func _bytes_of(art: Variant) -> int:
	if art is Image:
		return (art as Image).get_data_size()
	if art is Texture2D:
		return int((art as Texture2D).get_width() * (art as Texture2D).get_height() * 4)
	return 0


func _touch(key: String) -> void:
	_clock += 1
	_used[key] = _clock


## The least used keys let go until the bytes kept are within `keep_bytes` (never `keep`, the newest).
func _trim(keep: String) -> void:
	while _held > keep_bytes and _kept.size() > 1:
		var oldest: String = ""
		for key: String in _used:
			if key != keep and (oldest == "" or int(_used[key]) < int(_used[oldest])):
				oldest = key
		if oldest == "":
			return
		_drop(oldest)
