extends RefCounted
## Source motes: what the world's things give off all the time, as art (props W7,
## docs/milestones/props.md): every node in the group `mote_source` with a sound `MoteSource`
## (core/base/mote_source.gd), the room's own (the hub's island edge) and those a prop's look adds
## for the state it is in. It follows the tree as spell light follows its spots (`watch`: a node in
## the group read when it enters, let go when it leaves; `take` reads them all again), each read
## once into its own copy (where it is in the world, its points, its mask's pixels, its colours), so
## no node is held and nothing is asked of one each frame, but where a node that moves is (a source
## that follows its node, `MoteSource.follows`: a boss's burning head, boss plan OB8): its places
## move by how far its node went since it was read. Each frame (`give_off`) a source near the
## view gives off its rate's share of motes from where its place picks (`mote_places.gd`: one class
## a kind of place, so this file names none), each in one of its colours at random, as motes of many a
## frame (`often`: in a crowded frame they give way to the moments and the hits first), and a
## standing mask places a mote on every lit pixel (`placed_motes.gd`), each cooling in its own turn.
##
## A source that gives off nothing says why, once, naming its node (a problem in its data, nowhere
## to leave from, a kind the pool lacks), so a mistake never fails silently.
##
## View only: nothing in the game reads a source, its dice are its own, and it runs on Feel's clock.

const MotesScript := preload("res://gameplay/feel/mote.gd")
const MotePlaces := preload("res://gameplay/feel/mote_places.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")

## The longest frame it gives off for (s): a frame after a stall gives off no more.
const LONGEST_FRAME: float = 0.1
## How far past the view a source still gives off (px): what flies in from just outside it.
const VIEW_MARGIN: float = 64.0
## How far (px) the views may move before the sources near them are looked up again: the ones found reach
## this much farther.
const KEEP: float = 64.0


## One source, read from its node.
class Source:
	var node: int = 0
	var look: MoteSource = null
	## Where its motes leave from (`mote_places.gd`, one class a `MoteSource.From`), and the world
	## box they fly in (for the view).
	var place: MotePlaces.Place = null
	var bounds: Rect2 = Rect2()
	## Its ramps as the ramp table's sources.
	var sources: PackedInt32Array = PackedInt32Array()
	## A standing mask: each pixel's own turn (0 to 1).
	var seeds: PackedFloat32Array = PackedFloat32Array()
	## Feel's clock when it appeared (below 0: at the next frame), and motes owed (a part of one).
	var born: float = -1.0
	var owed: float = 0.0
	## Where it was read from (for a warning), and whether its missing kind was warned of.
	var path: NodePath = NodePath()
	var warned: bool = false
	## A source that follows its node: where the node was when read, and how far it has gone since.
	var follow: bool = false
	var origin: Vector2 = Vector2.ZERO
	var moved: Vector2 = Vector2.ZERO
	## The tall prop whose part it is (`PropTops.height_on`; null: none's).
	var prop: Actor = null
	## The frame (`give_off_in`'s count) it was last walked in: one not walked the frame before was out
	## of every view then, and owes nothing.
	var walked: int = -2


var _sources: Array[Source] = []
## The sources near the views, found without walking every one of the world (the performance pass
## of 2026-12-14: a run's world holds every laid piece's sources): the fixed ones by square of the
## world (`_buckets`, built again when a source comes or goes, `_changes`), and those that follow a
## node or have no box (`_always`) walked every frame. A frame walks those, lowest first as `_sources`
## lists them (`_near`), and each found far gives off nothing as before. They are looked up again once a
## view has moved by more than KEEP (`_near_boxes`: the views they were found for) or a source came or went.
var _changes: int = 0
var _indexed: int = -1
var _buckets: RectBuckets = RectBuckets.new()
var _always: PackedInt32Array = PackedInt32Array()
var _found: PackedInt32Array = PackedInt32Array()
var _near: PackedInt32Array = PackedInt32Array()
var _near_count: int = 0
var _near_boxes: Array[Rect2] = []
## `give_off_in`'s count (each source's `walked` is one of them).
var _frame: int = 0
## Nodes that entered the group, read at the next frame (their mask's sprite, a sibling, may enter
## the tree after them): instance ids.
var _pending: PackedInt64Array = PackedInt64Array()
var _table: RampTableScript = null
var _tree: SceneTree = null
## Its dice's seed: the same every run, so what it draws is the same picture every time a run is
## played (a new generator starts at a random seed; screenshots compare runs byte for byte); each
## one made takes it with its count (`FeelDice.made`).
const DICE_SEED: int = 0x50CE
var _rng := FeelDice.made(DICE_SEED)
var _last: float = -1.0
## `give_off`'s one box, as views (kept: nothing is made a frame).
var _one: ViewBoxesScript = ViewBoxesScript.new()
## The lit pixels and colours of a texture's frame, read once: {[texture, rect]: ...}.
var _art_pixels: Dictionary = {}
var _art_colours: Dictionary = {}
## Only within `lit_reach` of `lit_at` are motes given off and placed (INF: everywhere): the hub's
## dark hides its edge's motes but for those round the guide, and its reveal gives them back as its
## front passes (`hub_dark.gd`, hub awakening HA5). View only.
var lit_at: Vector2 = Vector2.ZERO
var lit_reach: float = INF
## The smoke plumes a source naming one raises (`MoteSource.plume`), from the middle of where its
## motes leave, while it gives off (null: none).
var plumes: PlumesScript = null
## Motes given off and placed, all told (for tests).
var given: int = 0
var placed: int = 0


## Sources whose colours are rows of `table` (the spectacle's, shared with the motes).
func _init(table: RampTableScript) -> void:
	_table = table


## Follow the sources of `tree` (null: none): every node in the group now, and each that enters or
## leaves it from now on.
func watch(tree: SceneTree) -> void:
	if _tree != null and _tree.node_added.is_connected(_on_node_added):
		_tree.node_added.disconnect(_on_node_added)
		_tree.node_removed.disconnect(_on_node_removed)
	_tree = tree
	if tree != null:
		tree.node_added.connect(_on_node_added)
		tree.node_removed.connect(_on_node_removed)
	take(tree)


## Read every source in `tree` again (null: none), each from now (a new room: the art read for
## the last one is let go).
func take(tree: SceneTree) -> void:
	_sources.clear()
	_changes += 1
	_pending.clear()
	_art_pixels.clear()
	_art_colours.clear()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(MoteSource.GROUP):
		read(node)


## How many sources it gives off from (for tests).
func source_count() -> int:
	return _sources.size()


## Read `node`'s source at the next frame (`give_off`), as it is then.
func add(node: Node) -> void:
	var id: int = node.get_instance_id()
	if not _pending.has(id):
		_pending.append(id)


## Read `node`'s source now (one of the group with a sound `MoteSource`; anything else is left
## out), from now. A node read again replaces what was read before.
func read(node: Node) -> void:
	remove(node)
	var look: MoteSource = MoteSource.of(node)
	var where := node as Node2D
	if look == null or where == null or not where.is_inside_tree():
		return
	var art: Sprite2D = MoteSource.art_of(node)
	var problems: PackedStringArray = look.problems(art != null and art.texture != null)
	if not problems.is_empty():
		push_warning("Mote source %s gives off nothing: %s." % [node.get_path(), "; ".join(problems)])
		return
	var source := Source.new()
	source.node = node.get_instance_id()
	source.path = node.get_path()
	source.look = look
	source.place = MotePlaces.make(look.from)
	source.follow = MoteSource.follows(node)
	source.prop = _tall_prop_of(node)
	# A body's place as the views see it (its row of the table's view, perf plan T4-10d).
	source.origin = (where as Actor).seen.place_seen() if where is Actor else where.global_position
	var mask: PackedVector2Array = _mask_points(art) if source.place.wants_mask() and art != null else PackedVector2Array()
	if not source.place.read(look, where, where.global_transform, mask):
		push_warning("Mote source %s gives off nothing: it has nowhere to leave from (a line of no length, a mask with no lit pixel)." % source.path)
		return
	# What it throws flies a little past where it leaves from.
	source.bounds = source.place.bounds.grow(look.reach + look.height + MotePlaces.JITTER)
	source.sources = _sources_of(look, art)
	if source.sources.is_empty():
		push_warning("Mote source %s gives off nothing: its art has no colours to take." % source.path)
		return
	if look.stand:
		for i in source.place.spots().size():
			source.seeds.append(_rng.randf())
	_sources.append(source)
	_changes += 1


## Let go of `node`'s source, if it had one.
func remove(node: Node) -> void:
	var id: int = node.get_instance_id()
	var waiting: int = _pending.find(id)
	if waiting >= 0:
		_pending.remove_at(waiting)
	for i in _sources.size():
		if _sources[i].node == id:
			_sources.remove_at(i)
			_changes += 1
			return


## Give off the motes owed since the last call, at Feel's clock `now`, into `pool` (null: none,
## the particles are off), from the sources within VIEW_MARGIN of `view` (the world's part on
## screen; an empty one: everywhere); a standing mask's motes are placed in `stand` (null: none).
func give_off(now: float, pool: MotesScript, view: Rect2 = Rect2(), stand: PlacedMotesScript = null) -> void:
	_one.set_one(view)
	give_off_in(now, pool, _one, stand)


## As `give_off`, from the sources within VIEW_MARGIN of any of the views' boxes `seen` (each view's
## own, not one box round them all; none: everywhere).
func give_off_in(now: float, pool: MotesScript, seen: ViewBoxesScript, stand: PlacedMotesScript = null) -> void:
	var dt: float = clampf(now - _last, 0.0, LONGEST_FRAME) if _last >= 0.0 else 0.0
	_last = now
	if not _pending.is_empty():
		var waiting: PackedInt64Array = _pending
		_pending = PackedInt64Array()
		for id: int in waiting:
			var node := instance_from_id(id) as Node
			if node != null and node.is_inside_tree():
				read(node)
	var standing: bool = stand != null and stand.begin(pool, now)
	_frame += 1
	if pool == null or seen.is_empty():
		for source in _sources:
			_give_off_from(source, now, dt, pool, seen, standing, stand)
	else:
		var count: int = _near_sources(now, seen)
		for at in count:
			var source: Source = _sources[_near[at]]
			if source.walked != _frame - 1:
				# Out of every view the frame before (not walked): it owed nothing then.
				source.owed = 0.0
			_give_off_from(source, now, dt, pool, seen, standing, stand)
	if standing:
		stand.finish()


## One source's frame (`give_off_in`): a source out of every view, not begun or past its end owes
## nothing; else it gives off its rate's share, or places its standing mask.
func _give_off_from(source: Source, now: float, dt: float, pool: MotesScript, seen: ViewBoxesScript, standing: bool, stand: PlacedMotesScript) -> void:
	source.walked = _frame
	if source.born < 0.0:
		source.born = now
	if source.follow and not _follow(source):
		return
	if pool == null or (not seen.is_empty() and not seen.intersects(Rect2(source.bounds.position + source.moved, source.bounds.size), VIEW_MARGIN)):
		source.owed = 0.0
		return
	var since: float = now - source.born
	var look: MoteSource = source.look
	if since < look.start or (look.stop > 0.0 and since >= look.stop):
		source.owed = 0.0
		return
	if look.plume != &"" and plumes != null:
		plumes.give_off(plumes.kind_index(look.plume), source.place.bounds.get_center() + source.moved, Vector2.ZERO, dt)
	var k: int = pool.kind_index(look.kind)
	if k < 0:
		if not source.warned:
			source.warned = true
			push_warning("Mote source %s gives off nothing: '%s' is no mote kind (content/motes)." % [source.path, look.kind])
		return
	if look.stand:
		if standing:
			_stand(source, k, since, stand)
		return
	source.owed += look.rate * dt
	while source.owed >= 1.0:
		source.owed -= 1.0
		_throw(source, k, pool)


## The sources that may be near a view of `seen` (not empty) into `_near`, lowest first; how many.
## A source read since the last frame is born now, as every source is the first frame it is walked.
func _near_sources(now: float, seen: ViewBoxesScript) -> int:
	if _indexed == _changes and _still_near(seen):
		return _near_count
	if _indexed != _changes:
		_indexed = _changes
		var rects: Array[Rect2] = []
		rects.resize(_sources.size())
		_always.resize(0)
		for i in _sources.size():
			var source: Source = _sources[i]
			if source.born < 0.0:
				source.born = now
			if source.follow or not source.bounds.has_area():
				_always.append(i)
			else:
				rects[i] = source.bounds
		_buckets.build(rects)
	var reach := Rect2()
	for k in seen.count:
		var box: Rect2 = seen.boxes[k]
		if box.has_area():
			reach = box if not reach.has_area() else reach.merge(box)
	_near_boxes.resize(seen.count)
	for k in seen.count:
		_near_boxes[k] = seen.boxes[k]
	# A pixel past the margin: the squares are asked of a box that holds every one the views meet. The squares
	# are large: of what stands in them, only what a view may meet before it is looked up again.
	var asked: int = _buckets.find(reach.grow(VIEW_MARGIN + KEEP + 1.0), _found)
	var found: int = 0
	for at in asked:
		if seen.intersects(_sources[_found[at]].bounds, VIEW_MARGIN + KEEP + 1.0):
			_found[found] = _found[at]
			found += 1
	# Both lists lowest first: merged in order.
	var always: int = _always.size()
	if _near.size() < found + always:
		_near.resize(found + always)
	var a: int = 0
	var b: int = 0
	var count: int = 0
	while a < found or b < always:
		if b >= always or (a < found and _found[a] < _always[b]):
			_near[count] = _found[a]
			a += 1
		else:
			_near[count] = _always[b]
			b += 1
		count += 1
	_near_count = count
	return count


## Whether the views `seen` are within KEEP of those the near sources were found for.
func _still_near(seen: ViewBoxesScript) -> bool:
	if seen.count != _near_boxes.size():
		return false
	for k in seen.count:
		if seen.boxes[k] != _near_boxes[k] and not (_near_boxes[k].has_area() and _near_boxes[k].grow(KEEP).encloses(seen.boxes[k])):
			return false
	return true


## How far a following source's node has gone since it was read; false when the node is gone (it
## leaves the tree, and the source with it, soon).
func _follow(source: Source) -> bool:
	var node := instance_from_id(source.node) as Node2D
	if node == null or not node.is_inside_tree():
		source.owed = 0.0
		return false
	source.moved = BodyView.drawn_of(node) - source.origin
	return true


## The world middles of the lit pixels of the frame `art` shows, read once a texture's frame.
func _mask_points(art: Sprite2D) -> PackedVector2Array:
	var rect: Rect2i = ArtPixels.frame_of(art)
	var key: Array = [art.texture, rect]
	var pixels: Variant = _art_pixels.get(key)
	if pixels == null:
		pixels = ArtPixels.pixels_of(art.texture, rect)
		_art_pixels[key] = pixels
	var size := Vector2(rect.size)
	var corner: Vector2 = art.offset - (size * 0.5 if art.centered else Vector2.ZERO)
	var to_world: Transform2D = art.global_transform
	var found := PackedVector2Array()
	for p: Vector2 in pixels as PackedVector2Array:
		if art.flip_h:
			p.x = size.x - 1.0 - p.x
		found.append(to_world * (corner + p + Vector2(0.5, 0.5)))
	return found


## The ramp table's sources of `look`'s ramps, else of its art's colours (lightest first, read once
## a texture's frame); empty when it has neither.
func _sources_of(look: MoteSource, art: Sprite2D) -> PackedInt32Array:
	var found := PackedInt32Array()
	if _table == null:
		return found
	for ramp: PackedColorArray in look.ramps():
		found.append(_table.source(ramp))
	if found.is_empty() and art != null and art.texture != null:
		var rect: Rect2i = ArtPixels.frame_of(art)
		var key: Array = [art.texture, rect]
		var colours: Variant = _art_colours.get(key)
		if colours == null:
			colours = ArtPixels.colours_of(art.texture, rect)
			_art_colours[key] = colours
		if not (colours as PackedColorArray).is_empty():
			found.append(_table.source(colours as PackedColorArray))
	return found


## The tall prop `node` is a part of, or null.
static func _tall_prop_of(node: Node) -> Actor:
	var over: Node = node
	while over != null and not over is Actor:
		over = over.get_parent()
	var body := over as Actor
	return body if body != null and body.prop != null and body.prop.is_tall() else null


## One mote of kind `k` off `source`, into `pool`: from where its place picks, in one of its ramps.
func _throw(source: Source, k: int, pool: MotesScript) -> void:
	var look: MoteSource = source.look
	var place: MotePlaces.Place = source.place
	place.pick(_rng, look)
	var ramp: int = source.sources[band_of(look, place.along, source.sources.size()) if look.band_length > 0.0 and not look.colours.is_empty() else _rng.randi() % source.sources.size()]
	var height: float = look.height if look.height > 0.0 else -1.0
	var at: Vector2 = place.at + source.moved
	if lit_reach < INF and at.distance_squared_to(lit_at) > lit_reach * lit_reach:
		return
	var shown: Vector2 = at - Vector2(0.0, look.height) if look.height > 0.0 else at
	if height < 0.0 and source.prop != null and is_instance_valid(source.prop):
		height = PropTops.height_on(source.prop, shown)
	pool.throw_part(k, shown, place.way, ramp, Color.WHITE, 1, look.reach, look.spread, 1.0, false, true, Vector2.ZERO, 1.0, 0, height)
	given += 1


## Which of `count` colours a mote `along` pixels along a banded line takes (`MoteSource.band_length`):
## the bands in the order its colours are named, round again.
static func band_of(look: MoteSource, along: float, count: int) -> int:
	return posmod(floori(along / look.band_length), count)


## A standing mask: a mote of kind `k` on every lit pixel of `source`, `since` seconds after it
## appeared, each in its own turn of the round (`life`), placed in `stand`.
func _stand(source: Source, k: int, since: float, stand: PlacedMotesScript) -> void:
	var life: float = source.look.life
	var count: int = source.sources.size()
	var spots: PackedVector2Array = source.place.spots()
	stand.hold(stand.rows + spots.size())
	for i in spots.size():
		if lit_reach < INF and (spots[i] + source.moved).distance_squared_to(lit_at) > lit_reach * lit_reach:
			continue
		var seed: float = source.seeds[i]
		var ramp: int = source.sources[mini(floori(seed * count), count - 1)]
		stand.put(spots[i] + source.moved, k, ramp, Color.WHITE, fposmod(since + seed * life, life), seed, life)
	placed += spots.size()


func _on_node_added(node: Node) -> void:
	if node.is_in_group(MoteSource.GROUP):
		add(node)


func _on_node_removed(node: Node) -> void:
	if node.is_in_group(MoteSource.GROUP):
		remove(node)
