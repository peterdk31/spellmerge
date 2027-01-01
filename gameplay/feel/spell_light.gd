extends Node
## Spell light (docs/milestones/spell-spectacle.md, P3a): flashes, cues and the room's own lights
## light the floor, the walls and the bodies round them. Shots and beams (but burning pools, below) cast no light into it: what
## they light, the floor's drawing and the sides that face them, is `world_glow.gd`'s, worked out in the floor's
## and the bodies' own shaders (the owner, 2026-12-26, in place of 2026-12-14's "no light"); here they only
## uncover a dark hall, as spot rows after the carried ones (`WorldGlow.uncover`). A child of the
## spectacle (gameplay/feel/spectacle.gd, under Feel), made only while the "Dynamic lighting" setting
## is on (`SpellLightSetting`, `spell_light_changed`); with it off none of these nodes exist.
##
## - **Grid lighting** (the owner's decision of 2026-11-21, docs/milestones/connected-biomes.md, "Grid
##   lighting"): the light is worked out on the CPU on a grid of world cells (`grid`,
##   gameplay/feel/light_grid.gd: a grid a view, `grid_cell` px each way, in one small texture), in the
##   native module where it is loaded, every frame just before the draw (`follow`). Its readers take the
##   cell their world point lies in (`light_grid.gdshaderinc`). There is no light buffer drawn by the
##   GPU any more, and no SubViewport a view for it.
## - **Rows are never written twice:** the grid reads the rows their owners already write, as the GPU's
##   light did (its row formats, LightGrid.ROWS_*):
##   - Feel's flashes (flares, rings, casts, arcs, blasts): `light_flashes` hands over the buffers Feel
##     just uploaded. How much each lights is its kind's `room_light` (`FlashKind`; Feel writes it into
##     the row's transform, 0 for an unlit flash), fading out over its life.
##   The rows handed over are let go once the grid has read them (`follow`), so their owners write
##   them in place again.
## - **The cues' lights** (docs/milestones/spell-spectacle-2.md, S6 item 4): a cue's `light` part
##   (`flash`) lights round the cue's point for its seconds, fading; up to CUE_LIGHTS at once (a new one
##   takes the oldest's place). Their rows are this node's own, written each frame while one lasts
##   (`step_cues`). A cue with a light part lights by it alone: Feel codes its flashes' rows as unlit.
## - **The room's lights:** every node in the group `LightSpot.GROUP` (a torch's flame;
##   core/base/light_spot.gd) is a spot row, written only when a spot comes or goes. The light painted
##   into the art (the group `LightSpot.PAINTED`) is hidden while this node is in the tree, and shown
##   again when it leaves, so a torch lights once (S6, item 12).
## - **The room's lights take notice** (docs/milestones/atmosphere.md, E): their rows as drawn may be
##   moved each frame (`show_spots`, gameplay/feel/spot_stirs.gd); the rows as placed stay `spot_rows`
##   (what the bodies' shadows fall away from), and `spots_written` counts each new set.
## - **Carried lights** (docs/milestones/atmosphere.md, A): spot rows their owner writes each frame
##   (gameplay/feel/carried_lights.gd) and hands over (`light_carried`).
## - **The floor's lights** (docs/milestones/floor-look.md): live water's and steam's glow, spot rows
##   the floor's look writes each frame (gameplay/feel/cover_lights.gd) and hands over (`light_floor`).
## - **Burning pools** light the floor a little, as burning oil does (the owner, 2027-01-01: "Let fire pools glow", an
##   exception to 2026-12-26's for them alone): spot rows of gameplay/feel/ground_glow.gd (`light_ground`).
## - **Light blocked** (docs/milestones/atmosphere.md, C): every light is stopped by up to
##   MAX_BLOCKERS boxes handed over by `set_blockers`.
## - **What draws by the light** (docs/milestones/atmosphere.md, B): every reader is handed the grid
##   (`read_by`: the lit-only motes, the mist; `buffer` is its texture).
## - **Applying it:** one rect over the whole world at `z` (Feel's LIGHT_Z), drawn by
##   `light_apply.gdshader`: what is under it, times the room's `ambient` (`set_ambient`, times its
##   `shade`) plus the light, cut into the steps `bands` sets (`set_bands`), by a multiply blend with
##   the factor at most 1 (the owner, 2026-12-14: no read of the screen; a light lifts the dark back
##   toward the art, never brightens past it). Each room's own light may lean toward its kind's light
##   (`set_room_tints`).
## - **Lenses** (`set_warps`, a hole's): drawn just before the apply rect by `lens` (`warp_lens.gd`),
##   each from a copy of its own rect alone: the one read of the screen, and only while one is in view.
## - **A grid a view** (connected biomes CB6): while the screen is split each view has a grid of its own
##   part of the world (`use_views`), side by side in the one texture. What reads the light by the screen
##   reads its own view's (`readers`, `view_readers.gd`: the first two views share an item told apart in
##   its shader, the third and fourth each draw a copy naming its view; `light_views.gdshaderinc`).
## - **At half the resolution** (the owner's choice of 2026-12-14, after the drawing audit, #1315): the
##   factor the apply rect multiplies by is worked out from the grid into a half-resolution target a
##   view (`targets`, light_targets.gd: a quarter of the pixels, the world on the same texels however
##   the camera moves), and the apply rect reads it back whole, with no read of the screen: a light's
##   pool steps by 2 px. Every number of the light's look is the factor's (`targets.material`).

const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const InfusionTableScript := preload("res://core/spells/infusion_table.gd")
const WarpLensScript := preload("res://gameplay/feel/warp_lens.gd")
const LightTargetsScript := preload("res://gameplay/feel/light_targets.gd")
const APPLY_SHADER: Shader = preload("res://gameplay/feel/light_apply.gdshader")
## The grid's cell by default (world px each way; LightGrid.CELLS the choices).
const GRID_CELL: float = LightGridScript.CELL
## The split's cheaper light (SplitBudget's rungs name a light this many times smaller than its view
## once, and more past the first view when frames run slow): past it, the grid's cell is SPLIT_CHEAP_CELL
## (the owner, 2026-11-21: coarser cells as the split's cheaper-light rung).
const DOWNSCALE: int = 4
const SPLIT_CHEAP_CELL: float = 16.0
## The apply rect reaches this far from the origin each way: past any room, so it always covers
## the view (the GPU only shades what is on screen).
const REACH: float = 65536.0
## How the rows read (LightGrid.ROWS_*).
const ROWS_FLASH: int = LightGridScript.ROWS_FLASH
const ROWS_SPOT: int = LightGridScript.ROWS_SPOT
const ROWS_CUE: int = LightGridScript.ROWS_CUE
## The most cue lights at once (`flash`).
const CUE_LIGHTS: int = 64
## The steps the light comes in by default (`light_apply.gdshader`'s `bands`): 3 (dim, lit,
## bright); 0 is smooth. The owner's choice between them is open (2026-11-04).
const DEFAULT_BANDS: int = 3
## From how bright a light (its brightest channel) the floor is lit, and bright: the apply rect's
## steps (`light_apply.gdshader`'s `lit_from`, `bright_from`), set from here. What else draws by the
## light takes its steps from the same numbers (`lit_steps`), so they stay in step when these are tuned.
const LIT_FROM: float = 0.16
const BRIGHT_FROM: float = 0.45
## A lit-only mote's faint first step, a share of LIT_FROM (`lit_steps`): just inside a pool's edge.
const FAINT_SHARE: float = 0.75
## A flash's light reaches this many times its square's half size, plus FLASH_PAD (px); an
## explosion's square is already BLAST_SPAN radii, so it reaches about that far.
const FLASH_REACH: float = 1.6
const BLAST_REACH: float = 1.0
const ARC_REACH: float = 1.0
const FLASH_PAD: float = 10.0
## The flash batches (`light_flashes`).
const FLASHES_FLARE: int = 0
const FLASHES_BLAST: int = 1
const FLASHES_ARC: int = 2
const FLASH_REACHES: PackedFloat32Array = [FLASH_REACH, BLAST_REACH, ARC_REACH]
## The most views a grid each (`use_views`; ScreenViews.VIEWS_MOST).
const VIEWS_MOST: int = ViewReadersScript.VIEWS_MOST
## The uniforms of `light_grid.gdshaderinc`: the grid's texture (each reader's), and the global ones
## (project.godot, `[shader_globals]`; perf plan L2): its cell, whether it is smoothed, and each view's
## grid (its first cell's corner and where it starts in the texture; its columns and rows).
const GRID_TEXTURE: StringName = &"light_grid"
const GRID_CELL_UNIFORM: StringName = &"light_grid_cell"
const GRID_SMOOTH: StringName = &"light_grid_smooth"
const GRID_VIEWS: Array[StringName] = [&"light_grid_view_0", &"light_grid_view_1", &"light_grid_view_2", &"light_grid_view_3"]
const GRID_SIZES: Array[StringName] = [&"light_grid_size_0", &"light_grid_size_1", &"light_grid_size_2", &"light_grid_size_3"]
## Floats a light row holds (a 2D transform, a colour, custom data).
const STRIDE: int = LightGridScript.STRIDE
## Where a spot row (`write_spot_row`) holds its light's reach, its middle's x and y, and its strength.
const ROW_REACH: int = 0
const ROW_X: int = 3
const ROW_Y: int = 7
const SPOT_ROW_COLOUR: int = 8
const SPOT_ROW_STRENGTH: int = 11
## Where a spot row holds where its light stands on the floor, from its middle (x, y).
const SPOT_ROW_GROUND: int = 14
## The most boxes that block light (LightBlockers.MAX).
const MAX_BLOCKERS: int = 32
## The most rooms whose own light the apply rect tints at once (light_apply.gdshaderinc's MAX_TINTS):
## those that reach the views drawn, however many the world holds (`set_room_tints`). The shader's
## uniforms are few on the web, so a bigger world never raises this.
const MAX_TINTS: int = 40
## How far round the views the tints are gathered (world px, `_gather_tints`): a view moves this far
## before every room of the world is looked at again.
const TINT_NEAR: float = 256.0
## How far past its rectangle a room's tint draws (world px; light_apply.gdshaderinc's EDGE_BAND times
## EDGE_BANDS, and a pixel more for the art pixel's centre a band is measured from).
const TINT_REACH: float = 6.0 * 2.0 + 1.0
## The most warp circles drawn at once (`set_warps`; `WarpLens.MOST`): past them a hole is drawn by
## its art alone.
const MAX_WARPS: int = WarpLensScript.MOST
## The grid the light is worked out on, and the rect that applies it. Read only.
var grid: LightGridScript = LightGridScript.new()
var apply: ColorRect = null
## The warp circles' lenses, drawn just before `apply` (`set_warps`). Read only.
var lens: WarpLensScript = null
## The room's light and the colour of its dark (`set_ambient`) and the steps (`set_bands`). Read only.
var ambient: float = 1.0
var shade: Color = Color.WHITE
## How softly the light falls off (`set_ambient`; 0: in its steps). Read only.
var soft_light: float = 0.0
## Whether the dark is read by place in their stead (`set_dark_map`). Read only.
var dark_mapped: bool = false
var bands: int = DEFAULT_BANDS
## How many rooms' tints the light holds (`set_room_tints`), and how many of them the apply rect reads
## now (those that reach a view, `_hand_tints`). Read only.
var tint_count: int = 0
var tints_drawn: int = 0
## The warp circles drawn now (`set_warps`).
var warp_count: int = 0
## Whether the grid is read smoothed between the cells' middles (`set_grid_smooth`; the owner's default,
## 2026-11-21: smoothed, its bands still hard), and how many times it was worked out (for tests). Read only.
var grid_smooth: bool = true
var grids_baked: int = 0
## Microseconds the grid's fill and bake took on this thread since the benchmark last read them, timed
## while `profile_clock` is set (benchmarks only; none by default). Read only.
var fill_usec: int = 0
## Microseconds the readers' copies and views' materials took to follow (`ViewReaders.follow`), timed
## as `fill_usec` is. Read only.
var readers_usec: int = 0
## Microseconds the whole pre-draw took (`follow`: the spots, the grid, its views handed over and the
## readers), timed as `fill_usec` is. Read only.
var follow_usec: int = 0
var profile_clock: Callable = Callable()
## How many times the spots' rows were written anew (`draw_spots`), for what moves them.
var spots_written: int = 0
## Where the spots are left out (`hide_unseen`; null: none).
var unseen: UnseenMaskScript = null
## What reads the light by the screen, drawn once a view (the apply rect and every item drawn with a
## reader's material; `view_readers.gd`). Read only.
var readers: ViewReadersScript = ViewReadersScript.new()
## Where the factor the apply rect multiplies by is worked out, at half the resolution, a target a view
## (light_targets.gd); its `material` holds the light's look (the ambient, the bands, the tints). Read only.
var targets: LightTargetsScript = LightTargetsScript.new()
var _unseen_changes: int = -1
## The spots need writing again (one came or went), their rows as placed and how many, and the rows
## as moved this frame (`show_spots`; empty: as placed).
var _spots_dirty: bool = true
## Whether the spots that sleep are out (`set_spots_asleep`).
var _spots_asleep: bool = false
var _flame_count: int = 0
## `LightSpot.strengths_set` as the spots were last written.
var _strengths_seen: int = 0
var _spot_buffer: PackedFloat32Array = PackedFloat32Array()
var _spot_count: int = 0
var _spot_shown: PackedFloat32Array = PackedFloat32Array()
## The rows handed over this frame, let go once read: the flashes' (by FLASHES_*) and the carried
## lights', and how many of each.
var _flash_rows: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _flash_count: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _carried_rows: PackedFloat32Array = PackedFloat32Array()
var _carried_count: int = 0
var _floor_rows: PackedFloat32Array = PackedFloat32Array()
var _floor_count: int = 0
var _ground_rows: PackedFloat32Array = PackedFloat32Array()
var _ground_count: int = 0
var _no_rows: PackedFloat32Array = PackedFloat32Array()
## The spots' rows lit this frame (`_light_grid` picks them once, for every view's piece).
var _spots_lit: PackedFloat32Array = PackedFloat32Array()
## Where each view's piece of the grid runs (Spectacle's; null: every view on this thread).
var jobs: FeelJobsScript = null
## View `view`'s piece (`_fill_view`), made once.
var _fill_view: Callable = Callable()
## The views the grid covers while the screen is split (`use_views`; empty: the one picture), the
## materials that read the light by the screen besides the apply rect (`read_by`, by name), and each
## view's part of the world this frame (x0, y0, x1, y1).
var _views: Array[Viewport] = []
## The viewports drawn at the last `follow` (the root, or `_views`; the first of VIEWS_MOST), for the lens.
var _drawn_views: Array[Viewport] = []
var _readers: Dictionary = {}
## The materials that read the grid's texture but are drawn in no view (`takes_grid`, by name).
var _grid_takers: Dictionary = {}
var _view_boxes: PackedVector4Array = PackedVector4Array()
## The views the last grid was lit for (`_stands_still`), how many (-1: none yet), and whether any light
## or anything it goes by was handed over since.
var _lit_boxes: PackedVector4Array = PackedVector4Array()
var _lit_views: int = -1
var _changed: bool = true
## The room tints held (`set_room_tints`, every room's of the world), those handed to the apply pass
## (the ones reaching a view, MAX_TINTS long, made once), how many were handed (-1: hand them again)
## and the views they were culled to (the last `follow`'s count; 0: not yet, the first MAX_TINTS handed).
var _tint_rects_all: PackedVector4Array = PackedVector4Array()
var _tint_hues_all: PackedVector4Array = PackedVector4Array()
var _tint_rects: PackedVector4Array = PackedVector4Array()
var _tint_hues: PackedVector4Array = PackedVector4Array()
var _tints_handed: int = -1
var _tint_views: int = 0
## The tints held that stand near the views (`_gather_tints`: their numbers, in order, `_near_count` of
## them), the boxes they were gathered in and for how many views (-1: gather them again).
var _near_tints: PackedInt32Array = PackedInt32Array()
var _near_count: int = 0
var _near_boxes: PackedVector4Array = PackedVector4Array()
var _near_views: int = -1
## Each view's grid as last set on the global uniforms (`_set_global`; set again only when it changes).
var _grid_view_keys: PackedVector4Array = PackedVector4Array()
var _grid_size_keys: PackedVector4Array = PackedVector4Array()
var _tints_version: int = -1
## The cell set (`set_grid_cell`), and whether the split's cheaper light asks for SPLIT_CHEAP_CELL now.
var _base_cell: float = GRID_CELL
var _cheap_split: bool = false
## The light that set the grid's global uniforms last (its instance id; `_set_global`): another light
## (a test's beside the game's) hands them all again at its next `follow`.
static var _globals_by: int = 0
## The grid's global uniforms as this light last set them (`global_value`).
var _globals: Dictionary = {}
## The grid's texture as last handed to the readers (made again when its atlas is laid again).
var _bound_texture: Texture2D = null
## Whether the equal split's void quarter is drawn as one view more (`use_views`).
var _void_view: bool = false
## The views the factor's targets follow (`_fit_factor_views`; the views, then the void quarter's).
var _factor_views: Array[Viewport] = []
## A spot's colour by the texture it is read from (read once per texture).
var _art_colours: Dictionary = {}
## The cue lights, by slot (CUE_LIGHTS of them, the next one `_next_cue`): where, how far they reach,
## how bright, when they began and how long they last (0: none), and their row colour and core; and
## their rows, written while one lasts (`_cue_live` of them).
var _cue_at: PackedVector2Array = PackedVector2Array()
var _cue_reach: PackedFloat32Array = PackedFloat32Array()
var _cue_strength: PackedFloat32Array = PackedFloat32Array()
var _cue_from: PackedFloat32Array = PackedFloat32Array()
var _cue_seconds: PackedFloat32Array = PackedFloat32Array()
var _cue_data: PackedColorArray = PackedColorArray()
var _cue_core: PackedColorArray = PackedColorArray()
var _next_cue: int = 0
var _cue_live: int = 0
var _cue_buffer: PackedFloat32Array = PackedFloat32Array()
## Feel's clock as last told (`step_cues`): what the spots' flicker steps by.
var _now: float = 0.0


## The light of the flashes, cues and spots, applied at `z`.
func _init(z: int) -> void:
	_fill_view = _fill_view_of
	grid.set_cell(GRID_CELL)
	grid.use_native(true)
	grid.use_gpu(true)
	_view_boxes.resize(VIEWS_MOST)
	_lit_boxes.resize(VIEWS_MOST)
	_drawn_views.resize(VIEWS_MOST)
	_near_boxes.resize(VIEWS_MOST)
	_tint_rects.resize(MAX_TINTS)
	_tint_hues.resize(MAX_TINTS)
	_grid_view_keys.resize(VIEWS_MOST)
	_grid_size_keys.resize(VIEWS_MOST)
	_grid_size_keys.fill(Vector4(-1.0, -1.0, -1.0, -1.0))
	_cue_at.resize(CUE_LIGHTS)
	_cue_reach.resize(CUE_LIGHTS)
	_cue_strength.resize(CUE_LIGHTS)
	_cue_from.resize(CUE_LIGHTS)
	_cue_seconds.resize(CUE_LIGHTS)
	_cue_data.resize(CUE_LIGHTS)
	_cue_core.resize(CUE_LIGHTS)
	_cue_buffer.resize(CUE_LIGHTS * STRIDE)
	# Made first: drawn before the apply rect at its z, so the light multiplies a lens as the floor.
	lens = WarpLensScript.new(self, z)
	apply = ColorRect.new()
	apply.name = "LightApply"
	apply.top_level = true
	apply.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply.position = Vector2(-REACH, -REACH)
	apply.size = Vector2(REACH, REACH) * 2.0
	apply.z_index = z
	var material := ShaderMaterial.new()
	material.shader = APPLY_SHADER
	apply.material = material
	add_child(apply)
	add_child(targets)
	readers.watch(material, null)
	_set_apply(&"bands", bands)
	_set_apply(&"lit_from", LIT_FROM)
	_set_apply(&"bright_from", BRIGHT_FROM)
	_set_apply(GRID_TEXTURE, grid.texture)
	_hand_globals()
	readers.take(apply)


## The boxes that stop light from now on (docs/milestones/atmosphere.md, C): `count` of `boxes`
## (each base: x0, y0, x1, y1, world px) and `bodies` (the column over each: x0, top, x1, and how much
## it blocks, 0 to 1), at most MAX_BLOCKERS; every light is stopped by them.
func set_blockers(boxes: PackedVector4Array, bodies: PackedVector4Array, count: int) -> void:
	grid.set_blockers(boxes, bodies, count)
	_changed = true


## How many boxes block light (for tests).
func blocker_count() -> int:
	return grid.blocker_count


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# What the GPU's grid made is the renderer's until let go.
		grid.use_gpu(false)
		# The readers' materials let go of `ViewReaders.set_uniform`'s table, if the light never left a tree.
		readers.clear()


func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.connect(follow)
	var tree: SceneTree = get_tree()
	if not tree.node_added.is_connected(_on_node_changed):
		tree.node_added.connect(_on_node_changed)
		tree.node_removed.connect(_on_node_changed)
		tree.node_added.connect(readers.take)
		tree.node_removed.connect(readers.release)
	_spots_dirty = true
	_show_painted(tree, false)
	readers.watch(apply.material, tree)
	for key: StringName in _readers:
		readers.watch(_readers[key] as ShaderMaterial, tree)
	_use_readers()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.disconnect(follow)
	var tree: SceneTree = get_tree()
	if tree.node_added.is_connected(_on_node_changed):
		tree.node_added.disconnect(_on_node_changed)
		tree.node_removed.disconnect(_on_node_changed)
		tree.node_added.disconnect(readers.take)
		tree.node_removed.disconnect(readers.release)
	_show_painted(tree, true)
	# The copies a view go with the light (made again, as they are needed, when it comes back).
	readers.clear()


func _on_node_changed(node: Node) -> void:
	if node.is_in_group(LightSpot.GROUP):
		_spots_dirty = true
	elif node.is_in_group(LightSpot.PAINTED) and node.is_inside_tree():
		# A torch come into the room while the light is on: its painted glow is the spot's now.
		_show_painted_node(node, false)


## Show or hide the light painted into the room's art (every node in `LightSpot.PAINTED`).
func _show_painted(tree: SceneTree, shown: bool) -> void:
	for node: Node in tree.get_nodes_in_group(LightSpot.PAINTED):
		_show_painted_node(node, shown)


func _show_painted_node(node: Node, shown: bool) -> void:
	var item := node as CanvasItem
	if item != null:
		item.visible = shown


## Just before every draw, after the camera has moved: the spots written again if one came or went,
## each reader's copies a view following it (`readers`), and the grid worked out over each view's part of the world from every light handed
## over this frame (`_light_grid`), its views set on the global uniforms every reader reads (perf plan L2).
func follow() -> void:
	var began: int = int(profile_clock.call()) if profile_clock.is_valid() else 0
	if _globals_by != get_instance_id():
		_hand_globals()
	if _strengths_seen != LightSpot.strengths_set:
		_strengths_seen = LightSpot.strengths_set
		_spots_dirty = true
	if _spots_dirty and is_inside_tree():
		draw_spots()
	var root: Viewport = get_viewport()
	var count: int = 0
	if _views.is_empty():
		if root != null:
			_view_boxes[0] = _world_box(root)
			_drawn_views[0] = root
			count = 1
	else:
		for k in _views.size():
			var shown: Viewport = _views[k]
			if shown == null or not is_instance_valid(shown):
				break
			_view_boxes[k] = _world_box(shown)
			_drawn_views[k] = shown
			count += 1
	if not _stands_still(count):
		_light_grid(count)
	lens.follow(_drawn_views, count)
	_tint_views = count
	_hand_tints()
	# After the grid is handed over: the copies a view take this frame's grid, not last frame's.
	var since: int = int(profile_clock.call()) if profile_clock.is_valid() else 0
	readers.follow(_views)
	if profile_clock.is_valid():
		var ended: int = int(profile_clock.call())
		readers_usec += ended - since
		follow_usec += ended - began


## Whether the last grid is still this frame's: the tree is paused, so nobody hands any light over
## (Feel waits with it), nothing was handed since that grid, and its `count` views show what they did.
## Lit again it would lose every light that is handed over anew each frame, all at once.
func _stands_still(count: int) -> bool:
	if _changed or count != _lit_views or not is_inside_tree() or not get_tree().paused:
		return false
	for view in count:
		if _view_boxes[view] != _lit_boxes[view]:
			return false
	return true


## The part of the world `view` shows (x0, y0, x1, y1).
static func _world_box(view: Viewport) -> Vector4:
	var to_world: Transform2D = (view.global_canvas_transform * view.canvas_transform).affine_inverse()
	var shown: Rect2 = to_world * view.get_visible_rect()
	return Vector4(shown.position.x, shown.position.y, shown.end.x, shown.end.y)


## The grid over the first `count` views' boxes, worked out from every light handed over this frame,
## baked into its texture and handed to the readers; the rows handed over let go.
func _light_grid(count: int) -> void:
	var since: int = int(profile_clock.call()) if profile_clock.is_valid() else 0
	if InfusionTableScript.published_version != _tints_version:
		_tints_version = InfusionTableScript.published_version
		grid.use_tints(InfusionTableScript.published)
	grid.fit(_view_boxes, count)
	if grid.texture != _bound_texture:
		# The atlas was laid again: a texture of its new size.
		_bound_texture = grid.texture
		_each_reader(GRID_TEXTURE, grid.texture)
	grid.clear()
	_spots_lit = _spot_shown if _spot_shown.size() == _spot_count * STRIDE else _spot_buffer
	# Each view lit on a thread of its own on the desktop (its cells are its own: `LightGrid.can_split`),
	# every light in the same order in each, so each cell sums as on one thread.
	if jobs != null and grid.can_split() and grid.view_count > 1:
		jobs.run(_fill_view, grid.view_count)
	else:
		_fill_views(0, LightGridScript.VIEWS_MOST)
	# The rows handed over let go, once every view has read them.
	for kind in FLASH_REACHES.size():
		_flash_rows[kind] = _no_rows
		_flash_count[kind] = 0
	_spot_shown = _no_rows
	_spots_lit = _no_rows
	_carried_rows = _no_rows
	_carried_count = 0
	_floor_rows = _no_rows
	_floor_count = 0
	_ground_rows = _no_rows
	_ground_count = 0
	grid.bake()
	grids_baked += 1
	_changed = false
	_lit_views = count
	for view in count:
		_lit_boxes[view] = _view_boxes[view]
	if profile_clock.is_valid():
		fill_usec += int(profile_clock.call()) - since
	_hand_grid_views()


## View `view`'s piece of the grid (`FeelJobs.run`): every light of this frame on its cells.
func _fill_view_of(view: int) -> void:
	_fill_views(view, 1)


## Every light of this frame on the views `first` to `first` + `views` - 1: the flashes, the cues,
## the spots, the carried lights, the floor's and the burning pools', in that order. Reads only what `_light_grid`
## gathered; writes only those views' cells.
func _fill_views(first: int, views: int) -> void:
	for kind in FLASH_REACHES.size():
		if _flash_count[kind] > 0:
			grid.add_rows(_flash_rows[kind], _flash_count[kind], ROWS_FLASH, FLASH_REACHES[kind], FLASH_PAD, _now, true, first, views)
	if _cue_live > 0:
		grid.add_rows(_cue_buffer, _cue_live, ROWS_CUE, 1.0, 0.0, _now, true, first, views)
	if _spot_count > 0:
		grid.add_rows(_spots_lit, _spot_count, ROWS_SPOT, 1.0, 0.0, _now, true, first, views)
	if _carried_count > 0:
		grid.add_rows(_carried_rows, _carried_count, ROWS_SPOT, 1.0, 0.0, _now, true, first, views)
	if _floor_count > 0:
		grid.add_rows(_floor_rows, _floor_count, ROWS_SPOT, 1.0, 0.0, _now, true, first, views)
	if _ground_count > 0:
		grid.add_rows(_ground_rows, _ground_count, ROWS_SPOT, 1.0, 0.0, _now, true, first, views)


## Each view's grid set on the global uniforms (every reader's and every view's copy's) where it changed.
func _hand_grid_views() -> void:
	for k in VIEWS_MOST:
		var at := Vector4.ZERO
		var size := Vector4.ZERO
		if k < grid.view_count:
			at = Vector4(grid.view_origin[k * 2], grid.view_origin[k * 2 + 1], grid.view_at[k * 2], grid.view_at[k * 2 + 1])
			size = Vector4(grid.view_size[k * 2], grid.view_size[k * 2 + 1], 0.0, 0.0)
		if at == _grid_view_keys[k] and size == _grid_size_keys[k]:
			continue
		_grid_view_keys[k] = at
		_grid_size_keys[k] = size
		_set_global(GRID_VIEWS[k], at)
		_set_global(GRID_SIZES[k], size)


## `uniform` set to `value` on every material that reads the light (the apply rect's, its factor rects',
## the readers'), and on their views' materials (`ViewReaders.set_uniform`): the grid's texture, the one
## of its uniforms each reader holds (the rest are global: `_set_global`).
func _each_reader(uniform: StringName, value: Variant) -> void:
	_set_apply(uniform, value)
	for key: StringName in _readers:
		ViewReadersScript.set_uniform(_readers[key] as ShaderMaterial, uniform, value)
	if uniform == GRID_TEXTURE:
		for key: StringName in _grid_takers:
			(_grid_takers[key] as ShaderMaterial).set_shader_parameter(uniform, value)


## The grid's cell from now on (world px each way; LightGrid.CELLS the choices: a coarser grid is
## cheaper and blockier).
func set_grid_cell(size: float) -> void:
	_base_cell = maxf(size, LightGridScript.CELL_LEAST)
	_use_cell()


## The grid's cell now: SPLIT_CHEAP_CELL while the split's cheaper light asks (`use_views`), else the
## cell set; handed to the readers when it changes.
func _use_cell() -> void:
	var wanted: float = maxf(SPLIT_CHEAP_CELL, _base_cell) if _cheap_split else _base_cell
	if wanted == grid.cell:
		return
	grid.set_cell(wanted)
	_changed = true
	_set_global(GRID_CELL_UNIFORM, grid.cell)


## Whether the readers smooth the grid between its cells' middles (the bands then follow the world's
## pixels, still in hard steps) or take each cell whole (blockier).
func set_grid_smooth(on: bool) -> void:
	grid_smooth = on
	_set_global(GRID_SMOOTH, on)


## The views the light follows from now on, a grid each (`views`, in the order the split screen lays
## them out, at most VIEWS_MOST; empty: the one picture, this node's viewport). The split's cheaper
## light (`extra_downscale` past DOWNSCALE, the budget's rung while frames run slow) draws every view's
## grid in SPLIT_CHEAP_CELL cells. `void_view`: the equal split's void quarter, drawn too, one view
## more than `views` (no grid: no light, only the room's dark), with its own copy of each reader
## (`readers`, `ViewReaders.use`) and its own factor's target (`targets`); null: none.
func use_views(views: Array[Viewport], extra_downscale: int = DOWNSCALE, void_view: Viewport = null) -> void:
	_void_view = void_view != null
	_fit_factor_views(views, void_view)
	_cheap_split = views.size() > 1 and extra_downscale > DOWNSCALE
	_use_cell()
	if views.size() == _views.size():
		var same: bool = true
		for k in views.size():
			same = same and views[k] == _views[k]
		if same:
			# A reader come since (a motes chunk made in a fight) gets its copies.
			_use_readers()
			return
	_views = views.slice(0, VIEWS_MOST)
	_use_readers()
	follow()


## The views the factor's targets follow (`targets`): `views`, and the void quarter's `void_view` after
## them while split. Called every drawn frame: the list is made again only when it changes.
func _fit_factor_views(views: Array[Viewport], void_view: Viewport) -> void:
	var shown_void: Viewport = void_view if views.size() > 1 and views.size() < VIEWS_MOST else null
	var count: int = mini(views.size(), VIEWS_MOST) + (1 if shown_void != null else 0)
	var same: bool = count == _factor_views.size()
	for k in mini(views.size(), VIEWS_MOST):
		same = same and _factor_views[k] == views[k]
	if same and shown_void != null:
		same = _factor_views[count - 1] == shown_void
	if same:
		return
	_factor_views = views.slice(0, VIEWS_MOST)
	if shown_void != null:
		_factor_views.append(shown_void)
	targets.use_views(_factor_views)


## A number of the light's look that its owner keeps (`slow_lights.gd`'s), set on the factor's pass.
func set_look(uniform: StringName, value: Variant) -> void:
	_set_apply(uniform, value)


## The light's look's uniform `uniform` set to `value`: the factor's (`targets.material`), which the
## apply rect reads back.
func _set_apply(uniform: StringName, value: Variant) -> void:
	targets.material.set_shader_parameter(uniform, value)


## The readers drawn in each view for the views now (and the void quarter's).
func _use_readers() -> void:
	readers.use(_views.size() + (1 if _void_view and _views.size() > 1 else 0))


## How many views the light follows (0: the one picture).
func view_count() -> int:
	return _views.size()


## `material` reads the light by the screen as the apply rect does (`light_views.gdshaderinc`,
## `light_grid.gdshaderinc`): it is given the grid and each view's transform from now on, under `key`
## (one a reader: the motes', the mist's; a new one under a key takes the old one's place; null: none).
## `under`: the only branch whose items are drawn with a material just made for it (`ViewReaders.watch`).
func read_by(key: StringName, material: ShaderMaterial, under: Node = null) -> void:
	var before: ShaderMaterial = _readers.get(key) as ShaderMaterial
	if before != null and before != material:
		readers.forget(before)
	if material == null:
		_readers.erase(key)
		return
	_readers[key] = material
	# Watched first, so the grid's texture is handed to its views' materials from the first (`_bind`).
	readers.watch(material, get_tree() if is_inside_tree() else null, under)
	_bind(material)
	_use_readers()


## `material` reads the grid's texture (`light_grid.gdshaderinc`) but is drawn in no view, so it takes
## no view's copy (the mists' half-resolution pass, `mist_density.gdshader`, which finds its view's grid
## itself): it is given the grid's texture from now on and whenever its atlas is laid again, under `key` (null:
## none).
func takes_grid(key: StringName, material: ShaderMaterial) -> void:
	if material == null:
		_grid_takers.erase(key)
		return
	_grid_takers[key] = material
	material.set_shader_parameter(GRID_TEXTURE, grid.texture)


## `read_by` of each of `keys` with the material at its place in `materials`, the tree walked once
## for them all (`ViewReaders.watch_all`, `under` as there): a view's flat looks laid together
## (`Spectacle.read_floor`).
func read_by_all(keys: Array[StringName], materials: Array[ShaderMaterial], under: Node = null) -> void:
	var watched: Array[ShaderMaterial] = []
	for i in keys.size():
		var material: ShaderMaterial = materials[i]
		var before: ShaderMaterial = _readers.get(keys[i]) as ShaderMaterial
		if before != null and before != material:
			readers.forget(before)
		if material == null:
			_readers.erase(keys[i])
			continue
		_readers[keys[i]] = material
		watched.append(material)
	if watched.is_empty():
		return
	# Watched first, so the grid's texture is handed to their views' materials from the first.
	readers.watch_all(watched, get_tree() if is_inside_tree() else null, under)
	for material in watched:
		_bind(material)
	_use_readers()


## The grid's texture on `material`, and on its views' materials (`ViewReaders.set_uniform`); the rest
## of the grid is the global uniforms' (`_hand_globals`).
func _bind(material: ShaderMaterial) -> void:
	ViewReadersScript.set_uniform(material, GRID_TEXTURE, grid.texture)


## The global uniform `uniform` set to `value` (every reader's, and every view's copy of one, at once);
## this light the one that set them last.
func _set_global(uniform: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(uniform, value)
	_globals[uniform] = value
	_globals_by = get_instance_id()


## Every global uniform of the grid set to this light's (at its start, and whenever another light set
## them since: a test's beside the game's).
func _hand_globals() -> void:
	_set_global(GRID_CELL_UNIFORM, grid.cell)
	_set_global(GRID_SMOOTH, grid_smooth)
	for k in VIEWS_MOST:
		_set_global(GRID_VIEWS[k], _grid_view_keys[k])
		_set_global(GRID_SIZES[k], _grid_size_keys[k] if _grid_size_keys[k].x >= 0.0 else Vector4.ZERO)


## The global uniform `uniform` of the grid as this light last set it (the readers' value while it is
## the light that set them last; for tests: a headless renderer keeps none).
func global_value(uniform: StringName) -> Variant:
	return _globals.get(uniform)


## Whether the grid is worked out by the GPU (LightGrid.use_gpu), not on this machine's CPU.
func on_gpu() -> bool:
	return grid.gpu != null


## The grid worked out by the GPU from now on while `on` and it can (GpuCompute), else on the CPU;
## the readers take its texture at the next draw. Returns whether it is on the GPU.
func use_gpu(on: bool) -> bool:
	_changed = true
	return grid.use_gpu(on)


## The grid's texture (the light round everything this frame, by view), for what draws by the light:
## handed over, nothing asked of them.
func buffer() -> Texture2D:
	return grid.texture


## The light's brightest channel from which a lit-only mote (`MoteKind.lit_only`) shows in its
## shadow, base, light and white-hot shade: faint just inside where the floor is lit (FAINT_SHARE of
## LIT_FROM), then at LIT_FROM, halfway to BRIGHT_FROM and at BRIGHT_FROM, the apply rect's steps.
static func lit_steps() -> Vector4:
	return Vector4(LIT_FROM * FAINT_SHARE, LIT_FROM, (LIT_FROM + BRIGHT_FROM) * 0.5, BRIGHT_FROM)


## The room's light where nothing lights it (`RoomBase.ambient`; 1.0 the room as it is), and the
## colour of its dark (`RoomBase.shade`; white an even dark), and how softly light falls off in it
## (`RoomBase.light_fall`; 0 in the light's steps, past 1 so much stronger too).
func set_ambient(to: float, dark: Color = Color.WHITE, soft: float = 0.0) -> void:
	soft_light = clampf(soft, 0.0, 2.0)
	_set_apply(&"soft_light", soft_light)
	ambient = clampf(to, 0.0, 1.0)
	shade = Color(clampf(dark.r, 0.0, 1.0), clampf(dark.g, 0.0, 1.0), clampf(dark.b, 0.0, 1.0))
	_set_apply(&"ambient", ambient)
	_set_apply(&"shade", Vector3(shade.r, shade.g, shade.b))


## A boss's night over all of it (`boss_night.gd`; 0: none).
func set_night(to: float) -> void:
	_set_apply(&"night", clampf(to, 0.0, 1.0))


## The dark by place, in place of `set_ambient`'s one (a world whose rooms are lit apart): `map`'s
## colours, already ambient times shade (alpha: how softly light falls off there), over `rect` of the world, read smoothly, its edge's past it.
## Null: the one ambient and shade everywhere, the map never read. This node knows nothing of rooms.
func set_dark_map(map: Texture2D, rect: Rect2 = Rect2()) -> void:
	dark_mapped = map != null and rect.has_area()
	_set_apply(&"dark_mapped", dark_mapped)
	_set_apply(&"dark_map", map if dark_mapped else null)
	if dark_mapped:
		_set_apply(&"dark_map_at", Vector4(rect.position.x, rect.position.y, 1.0 / rect.size.x, 1.0 / rect.size.y))


## Each room's own light tinted by its kind (connected biomes CB12b, gameplay/feel/room_tints.gd):
## `count` rooms of `rects` (each a world rectangle: x0, y0, x1, y1) and `tints` (each the hue its
## light leans toward, and how far), any number of them; a world pixel in a room's rectangle has its
## dark and the light on it lean toward its hue (`light_apply.gdshader`). This node knows nothing of
## rooms. Set only when a tint changes. The apply pass is handed only those whose tint reaches a view
## drawn (`_hand_tints`, again each
## frame as the views move): a tint whose rectangle and edge bands stand off every view changes no
## pixel drawn, so each pixel's loop over the tints is as short as the rooms in view (the GPU's work,
## the owner's report of 2026-12-13: the open world's rooms entered are many).
func set_room_tints(rects: PackedVector4Array, tints: PackedVector4Array, count: int) -> void:
	tint_count = clampi(count, 0, mini(rects.size(), tints.size()))
	if _tint_rects_all.size() < tint_count:
		_tint_rects_all.resize(tint_count)
		_tint_hues_all.resize(tint_count)
		_near_tints.resize(tint_count)
	for k in tint_count:
		_tint_rects_all[k] = rects[k]
		_tint_hues_all[k] = tints[k]
	_tints_handed = -1
	_near_views = -1
	_hand_tints()


## The tints that reach the views of the last `follow` (the first MAX_TINTS before the first) onto the
## apply pass, in their order (the shader takes the first rectangle a pixel is in), when they changed.
func _hand_tints() -> void:
	if not _near_holds_views():
		_gather_tints()
	var shown: int = 0
	for near in _near_count:
		var k: int = _near_tints[near]
		var rect: Vector4 = _tint_rects_all[k]
		if _tint_views > 0 and not _reaches(rect, _view_boxes):
			continue
		if shown == MAX_TINTS:
			break
		# Written only when changed: the material shares the array handed, so a write copies it.
		if _tint_rects[shown] != rect or _tint_hues[shown] != _tint_hues_all[k]:
			_tints_handed = -1
			_tint_rects[shown] = rect
			_tint_hues[shown] = _tint_hues_all[k]
		shown += 1
	if shown == _tints_handed:
		return
	_tints_handed = shown
	tints_drawn = shown
	_set_apply(&"tint_rects", _tint_rects)
	_set_apply(&"tint_hues", _tint_hues)
	_set_apply(&"tint_count", shown)


## Whether every view of the last `follow` still stands inside the box its tints were gathered in.
func _near_holds_views() -> bool:
	if _near_views != _tint_views:
		return false
	for k in _tint_views:
		var box: Vector4 = _view_boxes[k]
		var near: Vector4 = _near_boxes[k]
		if box.x < near.x or box.y < near.y or box.z > near.z or box.w > near.w:
			return false
	return true


## The tints held that reach within TINT_NEAR of a view of the last `follow` (every one before the
## first), so a frame looks at the few rooms near its views, not at every room of the world.
func _gather_tints() -> void:
	_near_views = _tint_views
	for k in _tint_views:
		_near_boxes[k] = _view_boxes[k] + Vector4(-TINT_NEAR, -TINT_NEAR, TINT_NEAR, TINT_NEAR)
	_near_count = 0
	for k in tint_count:
		if _tint_views > 0 and not _reaches(_tint_rects_all[k], _near_boxes):
			continue
		_near_tints[_near_count] = k
		_near_count += 1


## Whether a tint's rectangle (x0, y0, x1, y1), grown by its edge bands, meets one of the first
## `_tint_views` of `boxes`.
func _reaches(rect: Vector4, boxes: PackedVector4Array) -> bool:
	for k in _tint_views:
		var box: Vector4 = boxes[k]
		if rect.x - TINT_REACH < box.z and rect.z + TINT_REACH > box.x and rect.y - TINT_REACH < box.w and rect.w + TINT_REACH > box.y:
			return true
	return false


## The floor drawn in round `count` circles of `circles` (each a world point x, y, the radius of the
## core round it and how far in its lens draws at the core, any part of a pixel: warp_lens.gdshader's
## `warp`), MAX_WARPS at most, placed at the next draw (`lens`): a hole's lens
## (gameplay/feel/hole_looks.gd). This node knows nothing of holes. Only set when the circles change,
## or while there are any.
func set_warps(circles: PackedVector4Array, count: int) -> void:
	var now: int = clampi(count, 0, mini(MAX_WARPS, circles.size()))
	if now == 0 and warp_count == 0:
		return
	warp_count = now
	lens.set_circles(circles, now)


## The carried lights this frame: `count` spot rows (ROWS_SPOT, STRIDE floats each) of `rows`, read at
## the next draw and let go then.
func light_carried(rows: PackedFloat32Array, count: int) -> void:
	_carried_rows = rows
	_changed = true
	_carried_count = clampi(count, 0, rows.size() / STRIDE)


## The floor's lights this frame (live water, steam: `cover_lights.gd`): `count` spot rows of `rows`,
## read at the next draw and let go then.
func light_floor(rows: PackedFloat32Array, count: int) -> void:
	_floor_rows = rows
	_changed = true
	_floor_count = clampi(count, 0, rows.size() / STRIDE)


## What burning pools light this frame (`ground_glow.gd`): `count` spot rows of `rows`, read at the next draw and let go
## then.
func light_ground(rows: PackedFloat32Array, count: int) -> void:
	_ground_rows = rows
	_changed = true
	_ground_count = clampi(count, 0, rows.size() / STRIDE)


## How many of the floor's lights are lit this frame (for tests).
func floor_count() -> int:
	return _floor_count


## How many carried lights are lit this frame (for tests).
func carried_count() -> int:
	return _carried_count


## The steps the light comes in: 0 smooth, 2 or more that many (dim counted); DEFAULT_BANDS 3.
func set_bands(to: int) -> void:
	bands = 0 if to <= 0 else maxi(to, 2)
	_set_apply(&"bands", bands)


## Feel's flash rows, just uploaded: the flares' (`flares` rows of `flare_rows`), the explosions'
## and the arcs', each buffer `slots` rows long. Read at the next draw and let go then.
func light_flashes(flare_rows: PackedFloat32Array, flares: int, blast_rows: PackedFloat32Array, blasts: int, arc_rows: PackedFloat32Array, arcs: int, slots: int) -> void:
	_take_flashes(FLASHES_FLARE, flare_rows, flares, slots)
	_take_flashes(FLASHES_BLAST, blast_rows, blasts, slots)
	_take_flashes(FLASHES_ARC, arc_rows, arcs, slots)


func _take_flashes(kind: int, rows: PackedFloat32Array, count: int, slots: int) -> void:
	var lit: bool = count > 0 and rows.size() >= slots * STRIDE
	_flash_rows[kind] = rows if lit else _no_rows
	_changed = true
	_flash_count[kind] = mini(count, rows.size() / STRIDE) if lit else 0


## How many of flash batch `kind`'s rows (FLASHES_*) light this frame, and those rows, until the next
## draw reads them (for tests).
func flash_count(kind: int) -> int:
	return _flash_count[kind]


func flash_rows(kind: int) -> PackedFloat32Array:
	return _flash_rows[kind]


## The cue lights' rows (`cue_light_count` of them) and the carried lights' this frame (for tests).
func cue_rows() -> PackedFloat32Array:
	return _cue_buffer


func carried_rows() -> PackedFloat32Array:
	return _carried_rows


## A cue's light (its `light` part): round `at`, reaching `reach` pixels, `strength` bright at
## first and fading to nothing over `seconds`, from the clock time `now` (the spectacle's), in the
## colour of a flash row in the ramp `ramp` with the cards `look` and the core `core` (`look`
## with Feel's EXACT: `core` exactly). Takes the oldest light's place when all are lit.
func flash(at: Vector2, reach: float, strength: float, seconds: float, core: Color, ramp: int, look: int, now: float) -> void:
	if reach <= 0.0 or strength <= 0.0 or seconds <= 0.0 or not at.is_finite():
		return
	var slot: int = _next_cue
	_next_cue = (_next_cue + 1) % CUE_LIGHTS
	_cue_at[slot] = at
	_cue_reach[slot] = reach
	_cue_strength[slot] = strength
	_cue_from[slot] = now
	_cue_seconds[slot] = seconds
	_cue_data[slot] = ProjectileManagerScript.look_color(ramp, 1, look)
	_cue_core[slot] = core
	_cue_live = CUE_LIGHTS


## The cue lights' rows at the clock time `now`, each fading over its seconds; one past its seconds
## goes out. Also the clock the spots' flicker steps by.
func step_cues(now: float) -> void:
	_now = now
	if _cue_live == 0:
		return
	var out: int = 0
	for slot in CUE_LIGHTS:
		if _cue_seconds[slot] <= 0.0:
			continue
		var through: float = (now - _cue_from[slot]) / _cue_seconds[slot]
		if through >= 1.0:
			_cue_seconds[slot] = 0.0
			continue
		var i: int = out * STRIDE
		var reach: float = _cue_reach[slot]
		var at: Vector2 = _cue_at[slot]
		_cue_buffer[i] = reach
		_cue_buffer[i + 1] = 0.0
		_cue_buffer[i + 2] = 0.0
		_cue_buffer[i + 3] = at.x
		_cue_buffer[i + 4] = 0.0
		_cue_buffer[i + 5] = reach
		_cue_buffer[i + 6] = 0.0
		_cue_buffer[i + 7] = at.y
		var data: Color = _cue_data[slot]
		_cue_buffer[i + 8] = data.r
		_cue_buffer[i + 9] = data.g
		_cue_buffer[i + 10] = data.b
		_cue_buffer[i + 11] = data.a
		var core: Color = _cue_core[slot]
		_cue_buffer[i + 12] = core.r
		_cue_buffer[i + 13] = core.g
		_cue_buffer[i + 14] = core.b
		_cue_buffer[i + 15] = _cue_strength[slot] * (1.0 - maxf(through, 0.0))
		out += 1
	_cue_live = out


## How many cue lights are lit (for tests).
func cue_light_count() -> int:
	return _cue_live


## The spots left out where `mask` hides (null: none), written again when it changes.
func hide_unseen(mask: UnseenMaskScript) -> void:
	var changes: int = mask.changes if mask != null else -1
	if mask == unseen and changes == _unseen_changes:
		return
	unseen = mask
	_unseen_changes = changes
	_spots_dirty = true


## The spots that sleep in the hub's dark (`LightSpot.SLEEPS`) out, or lit again.
func set_spots_asleep(asleep: bool) -> void:
	if asleep != _spots_asleep:
		_spots_asleep = asleep
		_spots_dirty = true


## How many of the spots are flames (`LightSpot.FLAME`): the first rows.
func flame_count() -> int:
	return _flame_count


## Write the room's light spots (every node in `LightSpot.GROUP` in the tree, but where `unseen`
## hides) as spot rows: done when one comes, goes or is given another strength, or the mask changes (`follow`), not every frame.
func draw_spots() -> void:
	_spots_dirty = false
	_changed = true
	var found: Array[Node] = get_tree().get_nodes_in_group(LightSpot.GROUP)
	_spot_buffer.resize(found.size() * STRIDE)
	# The flames first, so their halos are the first rows (lamp_halos.gd).
	_flame_count = _write_spots(found, true, 0)
	var at: int = _write_spots(found, false, _flame_count)
	_spot_buffer.resize(at * STRIDE)
	_spot_count = at
	spots_written += 1


## Write the spots of `found` that are flames (or, not `flames`, the others) from row `at`: the row after them.
func _write_spots(found: Array[Node], flames: bool, at: int) -> int:
	for node in found:
		var spot := node as Node2D
		if spot == null or not spot.is_inside_tree() or spot.is_queued_for_deletion():
			continue
		if LightSpot.is_flame(spot) != flames or (_spots_asleep and LightSpot.sleeps(spot)):
			continue
		var where: Vector2 = spot.global_position
		if unseen != null and unseen.hides(where):
			continue
		var reach: float = LightSpot.reach_of(spot)
		var colour: Color = _colour_of(spot)
		# A seed from where it is, so two torches flicker out of step and a run is the same.
		var seed: float = fposmod(where.x * 0.137 + where.y * 0.311, 1.0)
		write_spot_row(_spot_buffer, at, where, reach, colour, LightSpot.strength_of(spot), LightSpot.flicker_of(spot), seed)
		at += 1
	return at


## Write row `at` of `buffer` (STRIDE floats a row) as a spot row (ROWS_SPOT): a light at `where`
## reaching `reach` px, in `colour`, `strength` bright at its middle, its strength dropping by up to
## `flicker` a step a few times a second from `seed` (0 to 1), standing on the floor `ground` from
## `where` (zero: right there; a carried light over its body's feet), which is what blocking goes by
## (docs/milestones/atmosphere.md, C). The rows' one writer: the room's spots and the carried lights.
static func write_spot_row(buffer: PackedFloat32Array, at: int, where: Vector2, reach: float, colour: Color, strength: float, flicker: float, seed: float, ground: Vector2 = Vector2.ZERO) -> void:
	var i: int = at * STRIDE
	buffer[i] = reach
	buffer[i + 1] = 0.0
	buffer[i + 2] = 0.0
	buffer[i + 3] = where.x
	buffer[i + 4] = 0.0
	buffer[i + 5] = reach
	buffer[i + 6] = 0.0
	buffer[i + 7] = where.y
	buffer[i + 8] = colour.r
	buffer[i + 9] = colour.g
	buffer[i + 10] = colour.b
	buffer[i + 11] = clampf(strength, 0.0, 1.0)
	buffer[i + 12] = clampf(flicker, 0.0, 1.0)
	buffer[i + 13] = seed
	buffer[i + 14] = ground.x
	buffer[i + 15] = ground.y


## Spot row `at` of `buffer` (as `write_spot_row` wrote it) moved by the world's stirs: its middle
## leaned `lean` px (where it stands on the floor kept, so what blocks it stays), and its strength
## `duck` (0 to 1) less, a share of `strength`, the row's as written.
static func move_spot_row(buffer: PackedFloat32Array, at: int, lean: Vector2, duck: float, strength: float) -> void:
	var i: int = at * STRIDE
	buffer[i + ROW_X] += lean.x
	buffer[i + ROW_Y] += lean.y
	buffer[i + SPOT_ROW_STRENGTH] = clampf(strength * (1.0 - clampf(duck, 0.0, 1.0)), 0.0, 1.0)
	buffer[i + SPOT_ROW_GROUND] -= lean.x
	buffer[i + SPOT_ROW_GROUND + 1] -= lean.y


## Light the room's spots by `rows` this frame (`spot_count` rows in `spot_rows`' layout: those rows
## moved, `spot_stirs.gd`), or by the rows as placed with `rows` empty. Read at the next draw.
func show_spots(rows: PackedFloat32Array) -> void:
	_spot_shown = rows if rows.size() == _spot_count * STRIDE else _no_rows
	_changed = true


## The rows the room's spots light by this frame (the moved rows `show_spots` was handed, else the rows
## as placed), until the next draw reads them (for tests).
func spot_rows_shown() -> PackedFloat32Array:
	return _spot_shown if _spot_shown.size() == _spot_count * STRIDE and _spot_count > 0 else _spot_buffer


## The room's spots' rows (`spot_count` of them; ROWS_SPOT, `write_spot_row`) as placed, read only:
## what the bodies' shadows fall away from.
func spot_rows() -> PackedFloat32Array:
	return _spot_buffer


## How many spots are lit (also how many rows of `spot_rows` are).
func spot_count() -> int:
	return _spot_count


func _colour_of(spot: Node) -> Color:
	if spot.has_meta(LightSpot.TINT):
		return LightSpot.colour_of(spot)
	var art: Texture2D = LightSpot.art_of(spot)
	if art == null:
		return Color.WHITE
	if not _art_colours.has(art):
		_art_colours[art] = LightSpot.colour_of(spot)
	return _art_colours[art]
