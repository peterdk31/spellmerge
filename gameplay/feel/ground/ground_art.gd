extends RefCounted
## A room's ground art loaded only for the pieces near a view (the near-only ground art, 2026-12-14:
## the rooms' scenes held every template's 2x floor, glow, rock face and walls' art, 885 MB of video
## memory in a run). A ground scene names those layers' art by path (`ART_META`, tools/ground_shape.py;
## its 1x floor stays its own texture: the room's readers measure and sample it), and an unmirrored
## piece (a mirrored one draws its own, `GroundShape`) asks for it here as the look-ahead reaches it
## (`prepare`, from `LaidLooks.ahead`), puts it on once it is loaded (`is_ready`, a job's readiness;
## `take`) and bakes its floor the frame after (`ground_layout.gd`). The bake shown, the layers let it
## go (`FloorBake.show_bake`): it stays here, kept by template, up to KEEP_BYTES (the least used let go
## first), so a piece walked away from and back to finds it again with no load.
##
## **No wait on the game's thread mid-walk:** the loads run on the loader's threads (the registry's
## `art_request`), at most `most_loading` at once (one on the web, whose pool the ground's drawing and
## Feel share), the nearest piece's first (`rank_of`, as `GroundDrawings`). A piece is looked at from
## `LaidLooks.AHEAD_REACH` (2496 px) of a wizard, about a second of a dash before Flow lays it, and its
## job waits for its art (`is_ready`) unless the picture reaches the piece (then `take` loads it at
## once, counted in the registry's `art_waited`). View only: nothing of the game reads the art.

const RegistryScript := preload("res://core/registry/registry.gd")

## The metadata naming a layer's art by path (tools/ground_shape.py's `ART_META`).
const ART_META: StringName = &"ground_art"
## The bytes of art kept when no layer shows it (video memory): about a fight room's and its
## neighbours'. Less on the web.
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

## The art kept, by key: {path: Texture2D}, each key's bytes, and when each was last asked for.
var _kept: Dictionary = {}
var _bytes: Dictionary = {}
var _used: Dictionary = {}
var _clock: int = 0
## The keys waiting to load and their paths, and the keys loading now.
var _waiting: Dictionary = {}
var _loading: Dictionary = {}


## The paths a laid layout's layers name (`ART_META`), by the layer's path from `root` (empty: none,
## its art is its own).
static func paths_of(root: Node) -> Dictionary:
	var found: Dictionary = {}
	if root == null:
		return found
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			stack.append(child)
		if node is Sprite2D and node.has_meta(ART_META):
			found[root.get_path_to(node)] = String(node.get_meta(ART_META))
	return found


## `root`'s layers given their art at once, as the game shows them laid (for tests and tools that
## read a ground scene's art: none is kept here, and each load is a wait the registry counts).
static func wear_now(root: Node, registry: RegistryScript) -> void:
	var paths: Dictionary = paths_of(root)
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer != null and registry != null:
			layer.texture = registry.art_take(paths[at])


## `layout` dressed by `wear_now` with the registry under `tree_root` (its autoload), handed back (for
## tests that read a room's layout as a laid piece shows it).
static func worn(layout: Node, tree_root: Node) -> Node:
	wear_now(layout, tree_root.get_node_or_null(^"/root/Registry") as RegistryScript)
	return layout


## A layout's key: its ground scene's paths, the same for every piece of one template.
static func key_of(paths: Dictionary) -> String:
	var list: Array = paths.values()
	list.sort()
	return "|".join(PackedStringArray(list))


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
	_waiting[key] = paths
	return true


## Whether `key`'s art is kept (a job's readiness); one asked for by nobody yet is asked for now.
func is_ready(key: String, paths: Dictionary) -> bool:
	if _kept.has(key) or registry == null or paths.is_empty():
		return true
	prepare(key, paths)
	return false


## `key`'s art, {path: Texture2D}: the kept one, or loaded now (a wait the registry counts).
func take(key: String, paths: Dictionary) -> Dictionary:
	if _kept.has(key):
		reused += 1
		_touch(key)
		return _kept[key]
	var art: Dictionary = {}
	if registry != null:
		for path: String in paths.values():
			if not art.has(path):
				art[path] = registry.art_take(path)
	_waiting.erase(key)
	_loading.erase(key)
	_keep(key, art)
	return art


## Puts `key`'s art on `root`'s layers (each named by `ART_META`), each marked as art it lets go once
## its floor is baked (`FloorBake.LET_GO_META`). The layers it could not load draw nothing.
func put_on(root: Node, key: String, paths: Dictionary, let_go_meta: StringName) -> void:
	var art: Dictionary = take(key, paths)
	for at: NodePath in paths:
		var layer := root.get_node_or_null(at) as Sprite2D
		if layer == null:
			continue
		layer.texture = art.get(paths[at], null) as Texture2D
		layer.set_meta(let_go_meta, true)


## Once a drawn frame: the loads done are kept, and the next start, nearest first. Nothing is made.
func step() -> void:
	if registry == null or (_loading.is_empty() and _waiting.is_empty()):
		return
	for key: String in _loading.keys():
		var paths: Dictionary = _loading[key]
		var done: bool = true
		for path: String in paths.values():
			var status: int = registry.art_status(path)
			if status == RegistryScript.ArtStatus.LOADING:
				done = false
		if done:
			_loading.erase(key)
			var art: Dictionary = {}
			for path: String in paths.values():
				art[path] = registry.art_take(path)
			_keep(key, art)
			loaded += 1
	while _loading.size() < most_loading and not _waiting.is_empty():
		var next: String = _nearest_waiting()
		var paths: Dictionary = _waiting[next]
		_waiting.erase(next)
		_loading[next] = paths
		for path: String in paths.values():
			registry.art_request(path)


## Every key kept let go, and the waits and loads forgotten (a new world).
func forget() -> void:
	_kept.clear()
	_bytes.clear()
	_used.clear()
	_waiting.clear()


## The bytes kept now (for tests and the census).
func kept_bytes() -> int:
	var total: int = 0
	for key: String in _bytes:
		total += int(_bytes[key])
	return total


## Whether `key`'s art is kept (for tests).
func is_kept(key: String) -> bool:
	return _kept.has(key)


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
	var bytes: int = 0
	for texture: Variant in art.values():
		if texture is Texture2D:
			bytes += int((texture as Texture2D).get_width() * (texture as Texture2D).get_height() * 4)
	_kept[key] = art
	_bytes[key] = bytes
	_touch(key)
	_trim(key)


func _touch(key: String) -> void:
	_clock += 1
	_used[key] = _clock


## The least used keys let go until the bytes kept are within `keep_bytes` (never `keep`, the newest).
func _trim(keep: String) -> void:
	var total: int = kept_bytes()
	while total > keep_bytes and _kept.size() > 1:
		var oldest: String = ""
		for key: String in _used:
			if key != keep and (oldest == "" or int(_used[key]) < int(_used[oldest])):
				oldest = key
		if oldest == "":
			return
		total -= int(_bytes[oldest])
		_kept.erase(oldest)
		_bytes.erase(oldest)
		_used.erase(oldest)
