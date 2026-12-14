extends ColorRect
## A room's low floor mist (docs/milestones/atmosphere.md, F; the room's `RoomBase.mist`, a
## `RoomMist`): one rect over the room drawn by `mist.gdshader`, soft and see-through (the owner's
## exception to the pixel rules, 2026-11-18, docs/STYLE.md), drifting slowly on Feel's clock. The
## spectacle's, made and freed with the spell light (only while the "Dynamic lighting" and "Fog"
## settings are on, easing in and out with "Fog": `share`; the mist reads the light buffer to glow in
## the light, and without the light's dark round it, it would be a flat veil over the room).
##
## - **Where:** at the floor marks' z (the spectacle's MARK_Z), the last of the spectacle's children
##   there, so it lies over the floor, the cover, the marks and the bodies' shadows (a shadow is on the
##   floor and the mist over it; the bodies part the mist round their feet, so their own shadows show
##   clear) and under every body (z 0), and under the spell light's apply rect, which darkens it with
##   the room's dark and lights it by the floor's bands. A room's own art at that z (a pit's `Glow`
##   in its ground, a light shaft's `Pool`) is in the world's tree, after Feel's, so it draws over the
##   mist: a pit's rim keeps its cold glow crisp, the mist pooled in the hole inside it.
## - **Thin over the middle** (crypt rework rule 6): thicker toward the walls and the pits, by the
##   room's mask (`mist_mask.gd`, built once a room from the walls and holes as laid: `lay`).
## - **Pushed and parted:** the world's stirs (the shots' wake, the blasts' push: `stirs.gd`, handed
##   by `step`'s `hand_stirs` whenever their version changes; this knows nothing else of them), and
##   the bodies' feet (a short list, the ground cover's, handed to `step`) through `mist_parting.gd`.
## - **Lit** by the spell light's buffer (`use_light`; in the game the light hands it over, `SpellLight.takes_grid`).
## - **At half the resolution** (the owner, 2026-12-14, after #1291: the mist cost 4 to 9 ms a frame on
##   the web's renderer): how thick it is and its light are worked out by `mist_density.gdshader` into
##   each view's half-resolution target (`mist_targets.gd`), drawn there by a canvas item of its own in
##   the targets' canvas (`draw_into`; `density`, its material, which takes every number but the
##   light's views), and this rect only reads it back softly (`mist.gdshader`; still a reader of the
##   light's, so each view's copy tells its view). The rect and the item show and hide together.
##
## Nothing is made a frame: a frame sets the clock, steps the parting (written where a cell changed)
## and hands the stirs over when they changed.

const SHADER: Shader = preload("res://gameplay/feel/mist.gdshader")
const DENSITY_SHADER: Shader = preload("res://gameplay/feel/mist_density.gdshader")
const MistMaskScript := preload("res://gameplay/feel/mist_mask.gd")
const MistPartingScript := preload("res://gameplay/feel/mist_parting.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const MistPartingGpuScript := preload("res://gameplay/feel/mist_parting_gpu.gd")

## How far the shots' wake and a blast's push move the mist at their fullest (px), how much they
## thin it, and how far a body pushes it aside round its feet and how much it thins where parted
## (mist.gdshader's STIR_SHOT_PIXELS, STIR_BLAST_PIXELS, STIR_THIN, PART_PIXELS, PART_THIN), and
## the most it may hide (THICKEST_DRAWN, RoomMist.THICKEST).
const STIR_SHOT_PIXELS: float = 10.0
const STIR_BLAST_PIXELS: float = 26.0
const STIR_THIN: float = 0.9
const PART_PIXELS: float = 6.0
const PART_THIN: float = 0.92
const THICKEST_DRAWN: float = RoomMist.THICKEST

## The mist drawn (null: none) and the room it lies in (its size, px, and its place, world px: where
## the room stands, connected biomes; the origin for a room of its own). Read only.
var mist: RoomMist = null
var room_size: Vector2 = Vector2.ZERO
var room_origin: Vector2 = Vector2.ZERO
## Where bodies part it. Read only.
var parting: MistPartingScript = MistPartingScript.new()
## The mask of the room laid (null before one). Read only.
var mask: ImageTexture = null
## The material its thickness is worked out with, into the half-resolution targets (`draw_into`):
## where it lies, its billows, the stirs and the parting. Read only.
var density: ShaderMaterial = ShaderMaterial.new()
## Whether its thickness is drawn in the targets now (its canvas item shown, as this rect is). Read only.
var density_shown: bool = false
## How much of it shows (0 to 1; the "Fog" setting easing it in or out, the spectacle sets it each
## frame through `set_share`): its thickness times this. Read only.
var share: float = 1.0

## The room's walls and holes in its own px (from `room_origin`), as the mask is built from them.
var _walls: Array[Rect2] = []
var _holes: Array[Rect2] = []
## The mask is to be built again before the next draw (a room laid, or a mist given to one).
var _stale: bool = false
## A mask worked out ahead for the next build (`lay`'s `built`), let go once used.
var _built: Image = null
## The stirs' version last handed over (-1: hand them at the next step), and Feel's clock then.
var _stirs_version: int = -1
var _now: float = -1.0
## The time `begin_step` handed the parting to step by, and whether it is due (shown this frame).
var _part_delta: float = 0.0
var _parting_due: bool = false
## Whether its room is one nobody has seen yet (`set_unseen`): not drawn, the void shows there.
var _unseen: bool = false
## Its canvas item in the half-resolution targets' canvas (`draw_into`; none before), and the rect it
## drew there last.
var _density_item: RID = RID()
var _density_rect: Rect2 = Rect2()
## The parting's texture handed to `density` last (the CPU's, or the GPU's once its grid is made).
var _parted_handed: Texture2D = null


## Mist drawn at `z` (the spectacle's MARK_Z).
func _init(z: int) -> void:
	name = "Mist"
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = z
	visible = false
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	material = shading
	density.shader = DENSITY_SHADER
	_thick(&"bright_from", SpellLightScript.BRIGHT_FROM)


## Its thickness drawn into `canvas` (MistTargets.canvas: every view's half-resolution target draws it).
func draw_into(canvas: RID) -> void:
	if not _density_item.is_valid():
		_density_item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_material(_density_item, density.get_rid())
		RenderingServer.canvas_item_set_visible(_density_item, false)
	RenderingServer.canvas_item_set_parent(_density_item, canvas)
	_density_rect = Rect2()
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_show_density(is_visible_in_tree())
	elif what == NOTIFICATION_EXIT_TREE:
		_show_density(false)
	elif what == NOTIFICATION_PREDELETE:
		# What the GPU's parting made is the renderer's until let go (no cells carried: it is gone).
		parting.use_gpu(null, false)
		if _density_item.is_valid():
			RenderingServer.free_rid(_density_item)
			_density_item = RID()


## Its canvas item in the targets `shown` as this rect is (the room's look, the developer's view's
## part hiding the mist, out of the tree).
func _show_density(shown: bool) -> void:
	if _density_item.is_valid() and shown != density_shown:
		density_shown = shown
		RenderingServer.canvas_item_set_visible(_density_item, shown)


## The room laid (`room_built`): its size (px), its walls and its holes (world px, as mirrored where it
## stands: `PieceShape.laid_walls`), and its place `at` (world px; the origin for a room of its own).
## `built`: its mask worked out already (`MistMask.build` of `size` and the walls and holes moved by
## `-at`, as `_refresh` builds it: on a worker thread, Spectacle's later rooms), used in place of
## building it again.
func lay(size: Vector2, walls: Array[Rect2], holes: Array[Rect2], at: Vector2 = Vector2.ZERO, built: Image = null) -> void:
	room_size = size
	room_origin = at
	_walls = _moved(walls, -at)
	_holes = _moved(holes, -at)
	_stale = true
	_built = built
	parting.lay(size, at)
	_refresh()


## The room's mist (`RoomBase.mist`; null: none).
func use(given: RoomMist) -> void:
	mist = given
	if mist != null:
		_thick(&"colour", Vector3(mist.colour.r, mist.colour.g, mist.colour.b))
		_thick(&"thickness", mist.thickness * share)
		_thick(&"middle", mist.middle)
		_thick(&"edge_reach", mist.edge_reach / MistMaskScript.REACH)
		_thick(&"pit_reach", mist.pit_reach / MistMaskScript.REACH)
		_thick(&"pit_share", mist.pit_share)
		_thick(&"spill", mist.spill / MistMaskScript.SPILL)
		_thick(&"patchy", mist.patchy)
		_thick(&"scale", mist.scale)
		_thick(&"drift", mist.drift)
		_thick(&"in_dark", mist.in_dark)
		_thick(&"lit", mist.lit)
	parting.clear()
	_refresh()


## How much of it shows (`share`): the mist thins to nothing at 0 (soft, as the mist alone may be).
func set_share(next: float) -> void:
	next = clampf(next, 0.0, 1.0)
	if next == share:
		return
	share = next
	if mist != null:
		_thick(&"thickness", mist.thickness * share)


## Where bodies part it worked out by `gpu` (Spectacle's MistPartingGpu; null: on the CPU, the
## reference and the fallback: `MistParting.use_gpu`), its cells carried over unless not `carry` (the
## mist about to be freed). True when on the GPU.
func use_parting_gpu(gpu: MistPartingGpuScript, carry: bool = true) -> bool:
	var on: bool = parting.use_gpu(gpu, carry)
	_hand_parted()
	return on


## The parting's texture handed to `density` when it is not the one handed last.
func _hand_parted() -> void:
	if parting.texture != _parted_handed:
		_parted_handed = parting.texture
		_thick(&"parted", _parted_handed)


## The spell light's grid it glows by (SpellLight.buffer: the grid's texture; its views come by `read_by`).
func use_light(buffer: Texture2D) -> void:
	_thick(&"light_grid", buffer)


## How many layers of billows it works out (1 to 3; EffectsQuality.mist_billows); between two whole
## numbers the next layer is part way in (an eased change of row, Spectacle's `billows_shown`).
func set_billows(layers: float) -> void:
	_thick(&"billows", clampf(layers, 1.0, 3.0))


## `uniform` of the material it is worked out and lit with (`density`; drawn in the targets alone, never
## watched by the light's readers) set to `value`.
func _thick(uniform: StringName, value: Variant) -> void:
	density.set_shader_parameter(uniform, value)


## Not drawn while its room is one nobody has seen yet (`unseen_standing.gd`), drawn as it stands
## again from the room's reveal.
func set_unseen(unseen: bool) -> void:
	if unseen == _unseen:
		return
	_unseen = unseen
	_refresh()


## Shown when there is a mist and a room to lay it in, not unseen; the mask built again when it is
## stale.
func _refresh() -> void:
	var shown: bool = mist != null and room_size.x > 0.0 and room_size.y > 0.0 and not _unseen
	visible = shown
	_show_density(is_visible_in_tree())
	if not shown:
		return
	position = room_origin
	size = room_size
	var drawn := Rect2(room_origin, room_size)
	if _density_item.is_valid() and drawn != _density_rect:
		_density_rect = drawn
		RenderingServer.canvas_item_clear(_density_item)
		RenderingServer.canvas_item_add_rect(_density_item, drawn, Color.WHITE)
	_thick(&"origin", room_origin)
	if _stale or mask == null:
		_stale = false
		var image: Image = _built if _built != null else MistMaskScript.build(room_size, _walls, _holes, true)
		_built = null
		mask = ImageTexture.create_from_image(image)
		var cell: float = MistMaskScript.cell_of(room_size)
		_thick(&"mask", mask)
		_thick(&"mask_size", Vector2(float(image.get_width()), float(image.get_height())) * cell)
	_hand_parted()
	_thick(&"parted_size", parting.size())


## `rects` moved by `by` (a copy: the caller's are kept).
static func _moved(rects: Array[Rect2], by: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect in rects:
		out.append(Rect2(rect.position + by, rect.size))
	return out


## Once a frame, at Feel's clock `now`: the clock handed over, the mist parted round the first `count`
## of `feet` (the bodies' positions, world px), and the world's stirs handed over by `hand_stirs`
## (taking a ShaderMaterial: `Stirs.hand_to`; handed `density`) whenever `stirs_version` is not the one handed last.
## `begin_step`, `part_step` and `end_step` in turn (Spectacle parts its rooms' mists on threads:
## the first and last on the main thread, the middle one on a worker's).
func step(now: float, feet: PackedVector2Array, count: int, stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	begin_step(now, stirs_version, hand_stirs)
	part_step(feet, count)
	end_step()


## `step`'s first part, on the main thread: the clock and the stirs handed to the shader.
func begin_step(now: float, stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	_part_delta = now - _now if _now >= 0.0 else 0.0
	_now = now
	_parting_due = visible
	if not _parting_due:
		return
	_thick(&"view_time", now)
	if hand_stirs.is_valid() and stirs_version != _stirs_version:
		_stirs_version = stirs_version
		hand_stirs.call(density)


## `step`'s middle part, on any thread: the mist parted round the first `count` of `feet` on this
## mist's own grid (`MistParting.work`).
func part_step(feet: PackedVector2Array, count: int) -> void:
	if _parting_due:
		parting.work(_part_delta, feet, count)


## `step`'s last part, on the main thread: the parting's picture handed to its texture.
func end_step() -> void:
	if _parting_due:
		_parting_due = false
		parting.upload()
		_hand_parted()
