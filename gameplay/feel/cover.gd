extends Node2D
## Ground cover's look (ground cover GC3, docs/milestones/ground-cover.md, rule 6): the tufts of one
## room's cover, swaying in a slow wind. Feel's own script (`Feel.cover()`, the first room's; one a
## piece of the world, `cover_rooms.gd`, connected biomes CB3b), never more of feel.gd.
##
## **The layout** is heard, never asked: `room_built` (Flow, whenever it lays a room out: a run's
## start, each room entered, a restore into another room) works out the room's cover
## (`CoverLayout.of_piece`, from the layout at its place and mirrored with it, its `RoomBase` and the
## registry's cover kinds) and lays its tufts, at the room's place, scattered again over the mirrored
## cells (the art is drawn, never flipped: decision 6); the layout's node is not kept. In the game
## Feel's `cover_rooms.gd` hears it and hands each room's view its layout (`lay`) and its changes
## (`show_state`); a view made with the bus (a test's) hears the first room's itself. A restore into
## the room shown sends nothing and needs nothing: the tufts are still the room's.
##
## **One batch a kind the room has cells of** (made by `Batches.multimesh()`; its box its room's,
## `Batches.box_of`, so a view that does not show the room never draws it), a later kind's over an
## earlier's, its rows the tufts of every cell of that kind, scattered by `CoverTufts` (the editor's preview draws the same ones), drawn by
## `cover.gdshader` with the kind's sheet. The node is at the floor marks' z (`RoomBase.FLOOR_Z + 1`)
## and before the marks' layer in Feel's tree, so the marks lie over the cover and every body (z 0)
## over both.
##
## **A cell's state picks its tufts' frames** through each row's custom data (`show_state`; the
## cover area's changes, heard as `cover_changed`, GC5): a state that draws no frame folds its
## tufts away. An animated state (`CoverState.animation_frames`; docs/STYLE.md, "Smooth") plays its
## frames from when the cell began to show it (`shown_at`, the grid's second channel), once or
## looping, worked out in the shader. The rows are kept
## here and a changed kind's are handed to its batch once, at the frame's `step`, however many of its
## cells changed.
##
## **Bodies bend it and trample it** (GC4; look only, decision 4): each frame `step` takes the bodies
## of the actor table (wizards, enemies, props: everything that stands), keeps the `BODIES` nearest
## the camera's middle and hands them to the shader, which leans the tufts near each away from it.
## The same bodies walk Feel's view grid of when each covered cell was last walked through
## (`walked_at`, its first channel, Feel's clock; the shader's `cell_times` texture): a walked cell's
## tufts lie flat while bodies are in it and its kind's `trample_hold` seconds after, then spring
## back over its `trample_spring` (`flatness`), drawing their state's `trampled_frames` or pressed down. None of it
## is the game's: no cell's state changes, and the simulation never reads it.
##
## Nothing is allocated once a room is laid: a frame sets the wind's time, hands over the bodies only
## when they moved (into one of two arrays sized once, in turn, so the one the batches hold is never
## written), writes the grid's walked cells into its image and hands that over only when one was,
## and hands over the changed rows (`step`).
##
## **It sways in the world's stirs** (docs/milestones/atmosphere.md, E): a tuft leans with the air the
## shots drag past it and is pushed out by a blast's wave and sways back (`cover.gdshader`, from the
## spectacle's `stirs.gd`, handed to every batch by `step`'s `hand_stirs` whenever their version
## changes; the cover knows nothing else of them), as far as
## its state bends, eased on Feel's clock.
##
## **A burning cell gives off embers and smoke** (GC8): a state's `motes`, given off by
## `cover_motes.gd` from every cell showing it (`show_state` tells it), into the spectacle's pool.
##
## Pure view: no state of the game is here, and nothing here is read by the simulation.

const SHADER: Shader = preload("res://gameplay/feel/cover.gdshader")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const CoverMotesScript := preload("res://gameplay/feel/cover_motes.gd")
const CoverFlatScript := preload("res://gameplay/feel/cover_flat.gd")
const GroundFireScript := preload("res://gameplay/feel/ground_fire.gd")
const CoverRingsScript := preload("res://gameplay/feel/cover_rings.gd")
const CoverLightsScript := preload("res://gameplay/feel/cover_lights.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const NativeScript := preload("res://core/native/native.gd")
const PropFireScript := preload("res://gameplay/actor/prop_fire.gd")
const CoverClockScript := preload("res://gameplay/feel/cover_clock.gd")
const CoverBedsScript := preload("res://gameplay/feel/cover_beds.gd")
const BedAimScript := preload("res://gameplay/feel/bed_aim.gd")

const ROOM_FOLDER: StringName = &"rooms"
const COVER_FOLDER: StringName = &"cover"
## Floats in a row: the transform (8), the colour (4) and the custom data (4).
const STRIDE: int = 16
## The most a tuft sways at its tip, in pixels (the shader's SWAY_CODE).
const SWAY_CODE: float = 8.0
## The most bodies that bend the cover at once: the nearest the camera's middle (the shader's BODIES).
const BODIES: int = 32
## How near a body bends a tuft, and how far a tuft right at a body leans at its tip, in pixels.
const BEND_REACH: float = 14.0
const BEND_PIXELS: float = 4.0
## How far past a tuft's frame and bend a batch's box reaches (px): its sway and its frame's pixels.
const BOX_PAD: float = 8.0
## Where a body's feet reach from its position, in pixels: it walks every covered cell these points
## lie in, the row just in front of it too, whose tufts stand over the trail (GC9: a one-cell
## trail was hidden by them in dense grass).
const FOOTPRINT: PackedVector2Array = [Vector2(-6.0, -4.0), Vector2(6.0, -4.0), Vector2(-6.0, 10.0), Vector2(6.0, 10.0)]
## The least and the most of FOOTPRINT's offsets each way (`_walk`'s test of a body off the piece).
const FOOT_REACH_LOW: Vector2 = Vector2(-6.0, -4.0)
const FOOT_REACH_HIGH: Vector2 = Vector2(6.0, 10.0)
## Flat, a tuft with no trampled frame is pressed down by this much of its height (how long a walked
## cell lies flat and springs back is its kind's: `CoverKind.trample_hold`, `trample_spring`).
const FLATTEN: float = 0.5
## How far the shots' wake and a blast's push lean a tuft's tip at their fullest, px (the shader's
## STIR_SHOT_PIXELS and STIR_BLAST_PIXELS), times its state's bend.
const STIR_SHOT_PIXELS: float = 2.5
const STIR_BLAST_PIXELS: float = 10.0
## When a cell never walked through was walked (long before any clock).
const NEVER: float = -1.0e6
## `step_with`'s box of the bodies found when it is not told one (every view takes them), and
## `found_box` with no body found.
const EVERYWHERE: Rect2 = Rect2(-1.0e9, -1.0e9, 2.0e9, 2.0e9)
const NOWHERE: Rect2 = Rect2(1.0e9, 1.0e9, 0.0, 0.0)
## The native module's `GroundKernel`, shared by every view for its walk (`_walk_bodies`), or null
## (no module, or switched off by a test: `use_native_walk`); `_walk_made` the one made, kept.
static var _walk_made: Object = _native_walk()
static var _walk_kernel: Object = _walk_made


## The bus and the registry (a test's own view's; null for Feel's views, which `cover_rooms.gd` hands
## their rooms, and in a test that lays a layout itself).
var events: EventsScript = null
var registry: RegistryScript = null

## The cover laid (null before the first room). Read only.
var layout: CoverLayout = null
## The motes its cells give off in the states that name some (burning grass's embers and smoke,
## GC8). Read only, but for its `ramp_table` (Feel's spectacle's, set once).
var motes: CoverMotesScript = CoverMotesScript.new()
## The open flowers of its beds, as shown (`cover_beds.gd`). Read only.
var beds: CoverBedsScript = CoverBedsScript.new()
## The aim lines' `version` last handed to the beds' batches (`hand_aim`).
var _aim_version: int = -1
## Each laid kind's batch, in the layout's kinds' order (null for a kind with no sheet, a flat one, and
## one the room has no cell of).
var _batches: Array[MultiMeshInstance2D] = []
## Each kind's flat look (`CoverKind.Look.FLAT`: the floor's water and ice, `cover_flat.gd`), by its
## index; null for a kind drawn in tufts, and one the room has no cell of.
var _flats: Array[CoverFlatScript] = []
## The fire on its ground, over every kind's look (null for a room where nothing can burn).
var _fire: GroundFireScript = null
## How many times flat looks were laid (a new room's or none), so whoever hands their materials to the
## light knows when to again (`flat_materials`). Read only.
var flats_laid: int = 0
## Told (no arguments) whenever this view is laid (`lay`), and whenever it is shown or hidden, before
## it takes what it held back (Feel's rooms, `cover_rooms.gd`: it keeps its lists by them, and hands a
## view at rest what it would have kept). Empty: none.
var on_laid: Callable = Callable()
var on_visibility: Callable = Callable()
## Whether the flat looks play their animated detail (the effects' row, `set_floor_quality`).
var _shimmer: bool = true
## Each laid kind's rows (STRIDE floats a tuft), the copy every change is written to, and whether
## they changed since they were last handed to their batch (`step` hands them over).
var _rows: Array[PackedFloat32Array] = []
var _dirty: PackedByteArray = PackedByteArray()
## Batches made for an earlier room and not used by this one, kept to be used again.
var _spare: Array[MultiMeshInstance2D] = []
## Each cell's first tuft's slot (its tufts' place in its kind's cells, in cell order; -1 for none),
## each kind's row of each slot (the rows are in drawing order, `CoverTufts.draw_key`), and the state
## each cell shows.
var _first_slot: PackedInt32Array = PackedInt32Array()
var _slot_row: Array[PackedInt32Array] = []
## Each kind's roll of each slot (`CoverTufts.roll`), kept from laying it, so a cell's change rolls
## nothing again (a whole room catching at once, GC6).
var _slot_rolls: Array[PackedInt64Array] = []
var _shown: PackedInt32Array = PackedInt32Array()
## The kinds a test or a screenshot gave (`use_kinds`); the registry's while null.
var _given: Array[CoverKind] = []
var _use_given: bool = false
## Each template's cover, worked out once (`CoverTemplates`).
var _templates: CoverTemplates = CoverTemplates.new()
## The actor table's open ids (sized once to every actor), and the nearest bodies found this frame:
## where each is and how far from the camera's middle (squared), `_near_count` of them.
var _ids: PackedInt32Array = PackedInt32Array()
var _near_at: PackedVector2Array = PackedVector2Array()
var _near_far: PackedFloat32Array = PackedFloat32Array()
var _near_count: int = 0
## The two arrays the bodies are handed to the batches in, in turn (`_sent` the one they hold), and
## how many were handed over last.
var _send: Array[PackedVector2Array] = []
var _sent: int = 0
var _sent_count: int = 0
## Feel's view grid, a pixel a cell of an image of the layout's size: when each cell was last walked
## through (red) and when it began to show its state (green), Feel's clock (`NEVER` for never); and
## the texture the batches read it by (`cell_times`), handed over when it changed (`_times_dirty`).
var _times: Image = null
var _times_texture: ImageTexture = null
## `_times`' one upload point (core/base/texture_upload.gd: safe with a separate render thread).
var _times_upload: TextureUpload = TextureUpload.new()
var _times_dirty: bool = false
## Handed over only when the look would change (the performance pass of 2026-12-14, "work only on
## change"; `_times_due`): a cell walked again that was walked at the last walk lies flat in the
## shader as long as its time handed over is within its kind's `trample_hold` of the clock, so while
## the same cells are walked the times are handed over once every half the layout's shortest hold
## (`_hold_refresh`), and at once when a cell is newly walked, when one is walked no more (its time
## then is the last walk's), or when anything else changed them (`_times_dirty`). `_walk_held`: cells
## walked since the times were last handed over; `_handed_at`: Feel's clock then; `_walk_prev` and
## `_walk_cells`: the last walk's clock (NAN for none, which no cell's time equals, not even a never
## walked one's `NEVER`) and how many cells it walked. A test sets
## `hands_times_every_walk` to hand them over after every walk that wrote one, as before.
var _walk_held: bool = false
var _handed_at: float = 0.0
var _hold_refresh: float = 0.0
var _walk_prev: float = NAN
var _walk_cells: int = 0
var hands_times_every_walk: bool = false
## How many times the times were handed over (for tests and the benchmark's census).
var times_handed: int = 0
## Feel's clock at the last `step`: when a change heard since began to show.
var _now: float = 0.0
## The stirs' `version` last handed to the batches (-1: hand them over at the next step).
var _stirs_version: int = -1
## While switched off: true when a `step` held its hand-over back, and the stirs it was told.
var _held: bool = false
var _held_stirs_version: int = -1
var _held_hand_stirs: Callable = Callable()
## True when the bodies handed over (`_send`) changed since the batches were last told them.
var _bodies_held: bool = false
## The box round the bodies found by the last `step` (`found_box`), and, while switched off and out
## of every body's reach, the bodies another view found this frame (`step_with`), taken only when
## shown again (`_bodies_due`; the performance pass, 2026-11-21: 27 views each walked the 32 bodies a
## frame).
var _found_box: Rect2 = NOWHERE
var _due_found: PackedVector2Array = PackedVector2Array()
var _due_count: int = 0
var _bodies_due: bool = false
## The bodies this frame's walk walks when Feel's rooms sorted them (`walk_only`): `_walk_count` of
## `_walk_list` from `_walk_start`; -1: every body found. Held for one walk, then let go.
var _walk_list: PackedVector2Array = PackedVector2Array()
var _walk_start: int = 0
var _walk_count: int = -1


## Cover drawn at `z` (Feel's MARK_Z).
func _init(z: int) -> void:
	top_level = true
	z_index = z
	_ids.resize(ActorsScript.ACTORS)
	_near_at.resize(BODIES)
	_near_far.resize(BODIES)
	for buffer in 2:
		var bodies := PackedVector2Array()
		bodies.resize(BODIES)
		_send.append(bodies)


func _ready() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)
	ShaderWarmupScript.want(CoverFlatScript.SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(GroundFireScript.SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(PropFireScript.SHADER, ShaderWarmupScript.RECT)
	if not visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
	if events != null and not ViewLater.hears(events.cover_changed, _on_cover_changed):
		ViewLater.hear(events.cover_changed, _on_cover_changed)
	if events != null and not ViewLater.hears(events.floor_drained, _on_floor_drained):
		ViewLater.hear(events.floor_drained, _on_floor_drained)


## Lay the cover with `kinds` instead of the registry's from the next room on (tests and
## screenshots, before the game has cover of its own); null: the registry's again.
func use_kinds(kinds: Variant) -> void:
	_use_given = kinds != null
	_given = [] as Array[CoverKind]
	if kinds != null:
		for kind: CoverKind in kinds as Array:
			_given.append(kind)


## The cover kinds a room's cover is worked out with: the registry's that can be drawn
## (`CoverSketch.usable`, as the editor takes them).
func kinds() -> Array[CoverKind]:
	if _use_given:
		return _given
	var found: Array[CoverKind] = []
	if registry != null:
		for item: Resource in registry.get_all(COVER_FOLDER):
			if item is CoverKind and CoverSketch.usable(item as CoverKind):
				found.append(item as CoverKind)
			elif item is CoverKind:
				push_warning("Cover: the cover kind '%s' is left out: %s" % [(item as CoverKind).id, "; ".join((item as CoverKind).problems())])
	return found


## A room was laid out (`room_built`): the first room's cover, from its layout as built.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		lay(laid_from(room_id, layout_root))


## The cover of the piece `room_id` laid as `layout_root` (at its place, mirrored with it), with this
## view's kinds (`CoverLayout.of_piece`, its template's kept: `CoverTemplates`).
func laid_from(room_id: StringName, layout_root: Node) -> CoverLayout:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	return _templates.cover_of(room_id, room, layout_root, kinds())


## The cover of a piece of template `room_id` a biome laid at `place`, mirrored by `mirror`
## (`PieceShape.MIRROR_X`, `MIRROR_Y`), with this view's kinds: `laid_from`'s, with no node of it
## (`CoverTemplates.cover_at`).
func laid_at(room_id: StringName, place: Vector2, mirror: int) -> CoverLayout:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	return _templates.cover_at(room_id, room, place, mirror, kinds())


## The cover area's changes (`cover_changed`, GC5): the first room's cells show their new states.
func _on_cover_changed(room: int, cells: PackedInt32Array, states: PackedInt32Array) -> void:
	if room == EventsScript.FIRST_ROOM:
		show_states(cells, states)


## The sea draws back from the first room's floor (`floor_drained`).
func _on_floor_drained(room: int, _element: StringName, at: PackedVector2Array) -> void:
	if room == EventsScript.FIRST_ROOM:
		drain(at)


## The sea draws back from the cells under `at` (a `floor_drained`'s): their flat look goes with it.
func drain(at: PackedVector2Array) -> void:
	if layout == null:
		return
	for point in at:
		var cell: int = layout.cell_of(point)
		if cell < 0:
			continue
		for flat: CoverFlatScript in _flats:
			if flat != null:
				flat.drain(cell, _now)


## Each of `cells` shows its state of `states` (a `cover_changed`'s).
func show_states(cells: PackedInt32Array, states: PackedInt32Array) -> void:
	for at in mini(cells.size(), states.size()):
		show_state(cells[at], states[at])


## Show `laid`, a room's cover, every cell in its kind's first state (at rest).
func lay(laid: CoverLayout) -> void:
	layout = laid
	for batch in _batches:
		if batch != null:
			batch.multimesh.instance_count = 0
			batch.visible = false
			# A spare holds none of this room's arrays or grid (so they stay written in place).
			var spare_material := batch.material as ShaderMaterial
			spare_material.set_shader_parameter(&"bodies", PackedVector2Array())
			spare_material.set_shader_parameter(&"body_count", 0)
			spare_material.set_shader_parameter(&"aim_strengths", PackedFloat32Array())
			spare_material.set_shader_parameter(&"cell_times", null)
			_spare.append(batch)
	_batches.clear()
	for flat in _flats:
		if flat != null:
			flat.queue_free()
	_flats.clear()
	_rows.clear()
	_slot_row.clear()
	_slot_rolls.clear()
	_first_slot.resize(laid.cells.size())
	_first_slot.fill(-1)
	_shown.resize(laid.cells.size())
	_shown.fill(0)
	_dirty.resize(laid.kinds.size())
	_dirty.fill(0)
	_times = Image.create_empty(maxi(laid.columns, 1), maxi(laid.rows, 1), false, Image.FORMAT_RGF)
	# Shown since the room was laid: a loop then steps evenly (a time from `NEVER` would lose the
	# shader's float precision).
	_times.fill(Color(NEVER, _now, 0.0, 1.0))
	_times_texture = _times_upload.hand(_times)
	_times_dirty = false
	_walk_held = false
	_handed_at = _now
	_walk_prev = NAN
	_walk_cells = 0
	_hold_refresh = INF
	for kind in laid.kinds:
		_hold_refresh = minf(_hold_refresh, kind.trample_hold * 0.5 if kind != null else 0.0)
	_sent_count = -1
	_stirs_version = -1
	for index in laid.kinds.size():
		_rows.append(PackedFloat32Array())
		_slot_row.append(PackedInt32Array())
		_slot_rolls.append(PackedInt64Array())
		# A kind the room has no cell of costs it nothing: no batch, no flat look (every kind of the game
		# is in every layout, and an empty batch is still handed the bodies and gone through each frame).
		var grows: bool = laid.cells.has(index + 1)
		_flats.append(_lay_flat(index) if grows else null)
		_batches.append(_lay_kind(index) if grows and _flats[index] == null else null)
	_lay_fire()
	flats_laid += 1
	motes.lay(laid)
	beds.lay(laid)
	_aim_version = -1
	if on_laid.is_valid():
		on_laid.call()


## The batch of the kind `kind_id` in the room laid (null for none, or a kind with no sheet).
func batch_of(kind_id: StringName) -> MultiMeshInstance2D:
	if layout == null:
		return null
	for index in layout.kinds.size():
		if layout.kinds[index].id == kind_id:
			return _batches[index]
	return null


## The rows of the kind `kind_id` in the room laid, as its batch draws them after the next `step`
## (STRIDE floats a tuft: its transform, colour and custom data; empty for none). Read only.
func rows_of(kind_id: StringName) -> PackedFloat32Array:
	if layout == null:
		return PackedFloat32Array()
	for index in layout.kinds.size():
		if layout.kinds[index].id == kind_id:
			return _rows[index]
	return PackedFloat32Array()


## Every batch of the room laid, in its kinds' order (null for a kind with none: `_batches`).
func batches() -> Array[MultiMeshInstance2D]:
	return _batches


## The state cell `cell` shows (its index in its kind's states; 0 at rest).
func shown_state(cell: int) -> int:
	return _shown[cell] if cell >= 0 and cell < _shown.size() else 0


## Whether its layout covers the world point `at`.
func lies_at(at: Vector2) -> bool:
	return layout != null and layout.rect().has_point(at)


## Whether the floor at the world point `at` shows as water (a state whose flat surface is WATER).
func water_at(at: Vector2) -> bool:
	if not lies_at(at):
		return false
	var cell: int = layout.cell_of(at)
	var kind: CoverKind = layout.kind_at(cell)
	var state: int = shown_state(cell)
	return kind != null and state < kind.states.size() and kind.states[state].flat_surface == CoverState.FlatSurface.WATER


## The cell of the layout's grid the shader reads a tuft's walk from, for its foot `foot` (world
## pixels) on a grid whose corner is `origin` (`CoverLayout.origin`): the cell it stands in, a foot on
## a cell's bottom edge its own (`CoverTufts.foot` puts a foot 1 to `CELL` pixels below its cell's
## top). The shader's expression, mirrored.
static func foot_cell(foot: Vector2, origin: Vector2 = Vector2.ZERO) -> Vector2i:
	var at: Vector2 = (foot - origin) / float(CoverLayout.CELL) - Vector2(0.0, 0.001)
	return Vector2i(floori(at.x), floori(at.y))


## When cell `cell` was last walked through (Feel's clock; `NEVER` for never, or no such cell).
func walked_at(cell: int) -> float:
	if layout == null or _times == null or cell < 0 or cell >= layout.cells.size():
		return NEVER
	return _times.get_pixel(cell % layout.columns, cell / layout.columns).r


## When cell `cell` began to show the state it shows (Feel's clock at the `step` before the change was
## heard, or before the room was laid; `NEVER` for no such cell): an animated state plays from here.
## A restore re-tells a cell whose state this view showed otherwise (the cover area's
## `rebuild_derived`), so its animation plays again from the restore: look only.
func shown_at(cell: int) -> float:
	if layout == null or _times == null or cell < 0 or cell >= layout.cells.size():
		return NEVER
	return _times.get_pixel(cell % layout.columns, cell / layout.columns).g


## The frame of its kind's sheet a tuft of roll `rolled` draws `age` seconds after its cell began to
## show `state` (-1 for none), as the shader works it out: an animated state's tuft steps through its
## frames at its fps, once (holding the last) or looping from its own place (`CoverTufts.phase`).
static func frame_at(state: CoverState, rolled: int, age: float) -> int:
	var first: int = CoverTufts.frame(rolled, state.frames)
	var count: int = state.animation_frames
	if first < 0 or count <= 1:
		return first
	var stepped: int = floori(maxf(age, 0.0) * float(state.animation_fps))
	if state.animation_loops:
		return first + (stepped + roundi(CoverTufts.phase(rolled) * 255.0)) % count
	return first + mini(stepped, count - 1)


## How flat cell `cell`'s tufts lie at Feel's clock `now` before their state's bend scales it (0
## standing, 1 flat), as the shader works it out: flat while walked and its kind's `trample_hold`
## seconds after, springing back over its `trample_spring`; 0 for a cell of no cover.
func flatness(cell: int, now: float) -> float:
	if layout == null or cell < 0 or cell >= layout.cells.size() or layout.cells[cell] == 0:
		return 0.0
	var kind: CoverKind = layout.kinds[layout.cells[cell] - 1]
	return clampf(1.0 - (now - walked_at(cell) - kind.trample_hold) / maxf(kind.trample_spring, 0.001), 0.0, 1.0)


## The bodies handed to the shader by the last `step`, nearest the camera's middle first or not (in
## the order found), `body_count()` of them. Read only.
func bodies() -> PackedVector2Array:
	return _send[_sent]


func body_count() -> int:
	return maxi(_sent_count, 0)


## Once a frame, at Feel's clock `now`: the wind's time; the bodies of `table` (the actor table; null
## for none) nearest `focus` (the middle of the camera's picture; `Vector2.INF`: the first found)
## handed to the shader, and the cells they stand in walked; and the rows of each kind changed since
## the last frame handed to its batch; and the motes of the states that give some off, into `pool`
## (Feel's spectacle's; null: the particles are off) from the cells near `view` (the camera's
## picture; empty: everywhere); and the world's stirs handed to the batches by `hand_stirs` (taking a
## ShaderMaterial; the spectacle's `Stirs.hand_to`; none: not handed) whenever their `stirs_version`
## is not the one handed last.
func step(now: float, table: ActorsScript = null, focus: Vector2 = Vector2.INF, pool: MotesScript = null, view: Rect2 = Rect2(), stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	find(table, focus)
	draw(now, pool, view, stirs_version, hand_stirs)


## `step` in two: the bodies found first (`find`, its `table` and `focus`; read by `found_bodies`),
## then the frame drawn (`draw`, the rest of its arguments), so Feel's rooms can sort the bodies
## found to the views between (`cover_reach.gd`, `walk_only`). With `near` (Feel's bodies near the
## views, `near_bodies.gd`) only its bodies are looked at: one far out of sight bends and walks nothing.
func find(table: ActorsScript = null, focus: Vector2 = Vector2.INF, near: NearBodiesScript = null) -> void:
	_bodies_due = false
	_find_bodies(table, focus, near)


func draw(now: float, pool: MotesScript = null, view: Rect2 = Rect2(), stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	_draw_frame(now, pool, view, stirs_version, hand_stirs)
	_let_walk_go()


## The bodies the last `find` found (`found_count` of them, at most BODIES), in the order found.
func found_bodies() -> PackedVector2Array:
	return _near_at


func found_count() -> int:
	return _near_count


## This frame's walk walks only `count` of `list` from `start` (the bodies found that reach this
## view's cells, by `walk_low` and `walk_high`: Feel's rooms' `cover_reach.gd`), not every body
## found; the same cells walked. Held for the next `step`, `draw` or `step_with` only.
func walk_only(list: PackedVector2Array, start: int, count: int) -> void:
	_walk_list = list
	_walk_start = start
	_walk_count = count


## `step` with the bodies another view found this frame (`found`, `count` of them: Feel's first
## room's `bodies()`, so a frame gathers them once for every room; `box` round them, its
## `found_box()`), the rest as `step`. A view switched off walks its cells under them straight from
## `found` (none at all when no body reaches them) and takes none of them: it takes them only when
## shown again (`_on_visibility_changed`), so it draws then as if it had taken them every frame.
func step_with(found: PackedVector2Array, count: int, now: float, pool: MotesScript = null, view: Rect2 = Rect2(), stirs_version: int = -1, hand_stirs: Callable = Callable(), box: Rect2 = EVERYWHERE) -> void:
	if not is_visible_in_tree():
		# Switched off: the cells a body found reaches are walked straight from `found`, and the
		# bodies are taken only when it is shown again (`_on_visibility_changed`).
		if _walk_count >= 0:
			_walk_given(now)
		elif layout != null and _box_reaches(box):
			_walk_bodies(found, 0, mini(count, found.size()), now)
		else:
			_walk_none()
		# Held as it is (the finding view's newest, which it writes again only two frames on, by then
		# held here no more: copy on write keeps the values either way).
		_due_found = found
		_due_count = count
		_bodies_due = true
		_draw_idle(now, pool, view, stirs_version, hand_stirs)
		_let_walk_go()
		return
	_bodies_due = false
	_due_found = PackedVector2Array()
	_take_found(found, count)
	_draw_frame(now, pool, view, stirs_version, hand_stirs)
	_let_walk_go()


## True while this view is switched off, has been stepped so at least once (`_held`), and its cells
## lie wholly outside `far` (Feel's rooms' box well round the picture, `cover_rooms.gd`): it may rest
## (`rest_with`) instead of being stepped, as nothing of it can be seen or given off near a view.
func rests_outside(far: Rect2) -> bool:
	return layout != null and _held and not is_visible_in_tree() and not far.intersects(layout.rect())


## A frame at rest (`rests_outside`, and no body found walks its cells): only the bodies found are
## kept for when it is shown again (`_on_visibility_changed`), as a switched-off `step_with` keeps
## them, with the clock `now` and the stirs it would hand then; its motes owed and the walk wait for
## its next step.
func rest_with(found: PackedVector2Array, count: int, now: float, stirs_version: int = -1, hand_stirs: Callable = Callable()) -> void:
	_due_found = found
	_due_count = count
	_bodies_due = true
	_now = now
	_held_stirs_version = stirs_version
	_held_hand_stirs = hand_stirs
	_walk_none()
	_let_walk_go()


## True while stepping this view would show and give off nothing (Feel's rooms then let it sleep, the
## class doc of `cover_rooms.gd`): no cell gives off, and it is switched off (stepped so at least once,
## `_held`) or, shown, its cells lie off `drawn` (the picture grown by all a tuft draws past its cell)
## with no flat look still changing. What waits to be handed over is handed at its next step.
func may_sleep(drawn: Rect2) -> bool:
	if layout == null or not motes.is_quiet():
		return false
	if not is_visible_in_tree():
		return _held
	if drawn.intersects(layout.rect()):
		return false
	for flat in _flats:
		if flat != null and not flat.is_settled():
			return false
	return _fire == null or _fire.is_settled()


## Not stepped from Feel's clock `now` on, until `wake`: no bodies held, its cells walked no more, but for
## those under bodies that stand still (`stood_on`), which `wake` walks.
func sleep(now: float, stood_on: bool) -> void:
	_now = now
	_bodies_due = false
	_due_found = PackedVector2Array()
	if not stood_on:
		_walk_none()
	_let_walk_go()


## Asleep until Feel's clock `now`: as if it had been stepped until then, so a change in it starts then and
## the cells under the `count` of `bodies_stood` from `start`, which stood in it as it slept, were walked then.
## `slept_shown`: whether it slept shown, so its flat looks would have been handed until then.
func wake(now: float, slept_shown: bool, bodies_stood: PackedVector2Array, start: int, count: int) -> void:
	_now = now
	if count > 0 and layout != null:
		_walk_bodies(bodies_stood, start, count, now)
	motes.still_until(now)
	if slept_shown:
		for flat in _flats:
			if flat != null:
				flat.still_until(now)


## The bodies found by the last `step` (`step_with`'s, its own), at most BODIES.
func _take_found(found: PackedVector2Array, count: int) -> void:
	_near_count = mini(count, mini(found.size(), BODIES))
	for at in _near_count:
		_near_at[at] = found[at]


## The box round the bodies the last `step` found (NOWHERE with none), for `step_with`.
func found_box() -> Rect2:
	return _found_box


## False when no body inside `box` (`found_box`'s) could walk one of the layout's cells (`_walk_bodies`'s
## test, which then tests each body itself: testing them here first walked them twice, perf plan F3).
func _box_reaches(box: Rect2) -> bool:
	if layout == null:
		return false
	var low: Vector2 = walk_low()
	var high: Vector2 = walk_high()
	return not (box.end.x < low.x or box.end.y < low.y or box.position.x > high.x or box.position.y > high.y)


## The corners of the box a body's position lies in when its footprint may touch the layout's cells
## (`_walk_bodies`'s test; Feel's rooms sort the bodies by it, `cover_reach.gd`).
func walk_low() -> Vector2:
	return layout.origin - FOOT_REACH_HIGH - Vector2.ONE


func walk_high() -> Vector2:
	return layout.origin + Vector2(float(layout.columns * CoverLayout.CELL), float(layout.rows * CoverLayout.CELL)) - FOOT_REACH_LOW + Vector2.ONE


## A frame switched off (`step_with`, its cells walked): the clock and the motes, as `_draw_frame`;
## the bodies and the cells' times left for when it is shown.
func _draw_idle(now: float, pool: MotesScript, view: Rect2, stirs_version: int, hand_stirs: Callable) -> void:
	_now = now
	# The walked cells' times are handed to the texture only when shown again (a prop standing in
	# the grass of a room nobody sees walked its cell, and the texture was sent, every frame).
	motes.give_off(now, pool, view)
	_held_stirs_version = stirs_version
	_held_hand_stirs = hand_stirs
	_held = true


## The frame's look once the bodies are found (`step`).
func _draw_frame(now: float, pool: MotesScript, view: Rect2, stirs_version: int, hand_stirs: Callable) -> void:
	_now = now
	for flat in _flats:
		if flat != null:
			flat.hand(now)
	if _fire != null:
		_fire.hand(now)
	if _walk_count >= 0:
		_walk_given(now)
	elif layout != null:
		_walk_bodies(_near_at, 0, _near_count, now)
	if _times_due(now):
		_hand_times(now)
	motes.give_off(now, pool, view)
	_held_stirs_version = stirs_version
	_held_hand_stirs = hand_stirs
	# The bodies found are taken every frame, shown or not: the other rooms' views and the mist
	# read them (`bodies`) from the first room's view, which may be switched off.
	_take_bodies()
	# A view switched off (a room nobody has entered, a place out of every view: unseen_rooms.gd)
	# draws nothing, so its batches are handed nothing a frame (the performance pass, 2026-11-21:
	# a biome's every room was told the clock and the bodies each frame); the view grid above is
	# kept walked, and the frame it is shown it is handed this frame's (`_on_visibility_changed`).
	if not is_visible_in_tree():
		_held = true
		return
	_ring_steps(now)
	_hand_batches()


## The steps of the bodies found that walk in this room's water, as rings on it (`cover_rings.gd`).
func _ring_steps(now: float) -> void:
	for flat in _flats:
		var rings: CoverRingsScript = flat.rings_wanted() if flat != null else null
		if rings == null:
			continue
		for body in _near_count:
			var at: Vector2 = _near_at[body]
			if lies_at(at):
				rings.walk(body, at, water_at(at), now)


## A shot's end or a blast `radius` wide touched the floor at `at`: a ring where this room's water lies there.
func ring_at(at: Vector2, radius: float) -> void:
	if not is_visible_in_tree() or not water_at(at):
		return
	var rings: CoverRingsScript = _flats[layout.cells[layout.cell_of(at)] - 1].rings_wanted()
	if rings != null:
		rings.touch(at, radius, _now)


## The bodies found (`_near_at`) into the array handed over next, when they differ from the last.
func _take_bodies() -> void:
	if not _bodies_moved():
		return
	_sent = 1 - _sent
	# Taken out while it is written, so the write is in place (as `show_state`'s rows).
	var bodies_now: PackedVector2Array = _send[_sent]
	_send[_sent] = PackedVector2Array()
	for at in _near_count:
		bodies_now[at] = _near_at[at]
	_send[_sent] = bodies_now
	_sent_count = _near_count
	_bodies_held = true


## Hand over what changed: the cover's clock (its one global, `cover_clock.gd`), and to the batches
## the stirs, the bodies found and the rows written (the frame's last `step`'s).
func _hand_batches(clock_forward_only: bool = false) -> void:
	_held = false
	# The clock is the cover's one global uniform (`cover_clock.gd`): set once a frame, for every view;
	# a view shown again hands it only forward.
	if clock_forward_only:
		CoverClockScript.hand_forward(_now)
	else:
		CoverClockScript.hand(_now)
	var stirred: bool = _held_hand_stirs.is_valid() and _held_stirs_version != _stirs_version
	if stirred:
		_stirs_version = _held_stirs_version
	var moved: bool = _bodies_held
	_bodies_held = false
	for index in _batches.size():
		var batch: MultiMeshInstance2D = _batches[index]
		if batch == null:
			continue
		var material := batch.material as ShaderMaterial
		if stirred:
			_held_hand_stirs.call(material)
		if moved:
			material.set_shader_parameter(&"bodies", _send[_sent])
			material.set_shader_parameter(&"body_count", _sent_count)
		if _dirty[index] != 0:
			_dirty[index] = 0
			batch.multimesh.buffer = _rows[index]


## Shown again after a frame or more off: handed what the frame's `step` held back, before it is
## drawn, so it draws as if it had been handed every frame.
func _on_visibility_changed() -> void:
	if on_visibility.is_valid():
		on_visibility.call()
	if _held and is_visible_in_tree():
		if _bodies_due:
			_bodies_due = false
			_take_found(_due_found, _due_count)
			_due_found = PackedVector2Array()
			_take_bodies()
		if _times_dirty or _walk_held:
			_hand_times(_now)
		_hand_batches(true)


## The bodies of `table` nearest `focus`, at most `BODIES`, into `_near_at` (in the order found: by
## actor id, a nearer one taking the place of the farthest kept once they are full).
func _find_bodies(actor_table: ActorsScript, focus: Vector2, near: NearBodiesScript = null) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	_near_count = 0
	_found_box = NOWHERE
	if table == null:
		return
	var ids: PackedInt32Array = near.ids if near != null else _ids
	var open: int = near.count if near != null else table.open_ids(_ids)
	var farthest: int = 0
	for n in open:
		var body := table.node_of(ids[n]) as Node2D
		if body == null or not body.is_inside_tree():
			continue
		var at: Vector2 = table.place_of(body)
		var far: float = at.distance_squared_to(focus) if focus.is_finite() else 0.0
		if _near_count < BODIES:
			_near_at[_near_count] = at
			_near_far[_near_count] = far
			if far > _near_far[farthest]:
				farthest = _near_count
			_near_count += 1
			continue
		if far >= _near_far[farthest]:
			continue
		_near_at[farthest] = at
		_near_far[farthest] = far
		for k in BODIES:
			if _near_far[k] > _near_far[farthest]:
				farthest = k
	if _near_count > 0:
		var low: Vector2 = _near_at[0]
		var high: Vector2 = low
		for at in range(1, _near_count):
			low = low.min(_near_at[at])
			high = high.max(_near_at[at])
		_found_box = Rect2(low, high - low)


## The walk `walk_only` gave, at `now`, and the list let go (so its owner writes it in place).
func _walk_given(now: float) -> void:
	if layout != null:
		_walk_bodies(_walk_list, _walk_start, _walk_count, now)
	_let_walk_go()


## The list `walk_only` gave let go, walked or not, so its owner writes it in place next frame and no
## later frame walks it.
func _let_walk_go() -> void:
	_walk_list = PackedVector2Array()
	_walk_count = -1


## The covered cells under `count` of `bodies` from `start` (their `FOOTPRINT`), walked at `now`; the
## grid marked to be handed over when one was. In one native call where the module is loaded
## (`GroundKernel.cover_walk`, native/src/cover_walk.cpp, the twin of `gd_walk_bodies`: the same
## pixels), else `gd_walk_bodies`.
func _walk_bodies(bodies: PackedVector2Array, start: int, count: int, now: float) -> void:
	var walked := Vector2i(-1, -1)
	if _walk_kernel != null:
		walked = _walk_kernel.call(&"cover_walk", bodies, start, count, now, _walk_prev, walk_low(), walk_high(), FOOTPRINT, layout.cells, layout.columns, layout.rows, layout.origin, float(CoverLayout.CELL), _times)
	if walked.x < 0:
		walked = gd_walk_bodies(bodies, start, count, now)
	# A cell newly walked, or one walked no more (fewer walked, none new): the look changes now.
	if walked.y > 0 or walked.x < _walk_cells or (walked.x > 0 and hands_times_every_walk):
		_times_dirty = true
	elif walked.x > 0:
		_walk_held = true
	_walk_cells = walked.x
	_walk_prev = now


## A frame that walks none of the cells (no body in reach, or at rest): any cell the last walk walked
## is walked no more, and the next walk's cells are all new.
func _walk_none() -> void:
	if _walk_cells > 0:
		_times_dirty = true
	_walk_cells = 0
	_walk_prev = NAN


## True when the times must be handed over at Feel's clock `now` (`_walk_held`'s class doc): changed
## by more than a walk of the same cells, or those cells' times handed over half a hold ago.
func _times_due(now: float) -> bool:
	return _times_dirty or (_walk_held and now - _handed_at >= _hold_refresh)


## The times handed over to the batches' texture at Feel's clock `now`.
func _hand_times(now: float) -> void:
	_times_dirty = false
	_walk_held = false
	_handed_at = now
	times_handed += 1
	_times_texture = _times_upload.hand(_times)


## Whether the views walk their cells in the native module (`_walk_bodies`): on where it is loaded; a
## test switches it to compare the two.
static func use_native_walk(on: bool) -> void:
	_walk_kernel = _walk_made if on else null


static func _native_walk() -> Object:
	var kernel: Object = NativeScript.ground_kernel()
	return kernel if kernel != null and kernel.has_method(&"cover_walk") else null


## `_walk_bodies` in GDScript: the reference `GroundKernel.cover_walk` mirrors, and the fallback.
func gd_walk_bodies(bodies: PackedVector2Array, start: int, count: int, now: float) -> Vector2i:
	# A body whose footprint lies wholly off this piece's cells walks none of them: passed by with
	# one test (a biome's every piece hears every body found; the performance pass, 2026-11-20). The
	# box is a pixel wider than FOOTPRINT's reach each way, so no foot on a cell is passed by.
	var low: Vector2 = walk_low()
	var high: Vector2 = walk_high()
	# The clocks as the image keeps them (single precision), to tell a cell walked in this walk or the last.
	var now_kept: float = Color(now, 0.0, 0.0).r
	var prev_kept: float = Color(_walk_prev, 0.0, 0.0).r
	var walked: int = 0
	var fresh: int = 0
	for at in range(start, start + count):
		var body: Vector2 = bodies[at]
		if body.x < low.x or body.y < low.y or body.x > high.x or body.y > high.y:
			continue
		for foot in FOOTPRINT:
			var cell: int = layout.cell_of(body + foot)
			if cell < 0 or layout.cells[cell] == 0:
				continue
			var x: int = cell % layout.columns
			var y: int = cell / layout.columns
			var times: Color = _times.get_pixel(x, y)
			if times.r == now_kept:
				continue
			if times.r != prev_kept:
				fresh += 1
			walked += 1
			times.r = now
			_times.set_pixel(x, y, times)
	return Vector2i(walked, fresh)


## True when the bodies found differ from the ones handed over last.
func _bodies_moved() -> bool:
	if _near_count != _sent_count:
		return true
	var held: PackedVector2Array = _send[_sent]
	for at in _near_count:
		if held[at] != _near_at[at]:
			return true
	return false


## Show cell `cell` in state `state` of its kind (its index in `CoverKind.states`): its tufts draw
## that state's frames with its sway and bend, or fold away when it draws none.
func show_state(cell: int, state: int) -> void:
	if layout == null or cell < 0 or cell >= layout.cells.size() or layout.cells[cell] == 0:
		return
	var index: int = layout.cells[cell] - 1
	var kind: CoverKind = layout.kinds[index]
	if state < 0 or state >= kind.states.size() or kind.states[state] == null:
		return
	motes.show(cell, state)
	beds.show(cell, state)
	if _fire != null:
		_fire.show_cell(cell, kind.states[state].flames, _now)
	if _flats[index] != null:
		_shown[cell] = state
		_flats[index].show_cell(cell, layout.columns, state, _now)
		return
	if _first_slot[cell] < 0:
		return
	var before: CoverState = kind.states[_shown[cell]]
	_shown[cell] = state
	var x: int = cell % layout.columns
	var y: int = cell / layout.columns
	var times: Color = _times.get_pixel(x, y)
	times.g = _now
	_times.set_pixel(x, y, times)
	_times_dirty = true
	# Taken out while it is written, so the write is in place (a copy-on-write array held twice
	# would be copied).
	var rows: PackedFloat32Array = _rows[index]
	_rows[index] = PackedFloat32Array()
	var slot_row: PackedInt32Array = _slot_row[index]
	var slot_rolls: PackedInt64Array = _slot_rolls[index]
	var first: int = _first_slot[cell]
	var look: CoverState = kind.states[state]
	for tuft in kind.tufts_per_cell:
		_write_look(rows, slot_row[first + tuft] * STRIDE, kind, look, slot_rolls[first + tuft], before)
	_rows[index] = rows
	_dirty[index] = 1


## The flat look of the layout's kind `index` (`CoverKind.Look.FLAT`), laid at rest; null for a kind
## drawn in tufts. Drawn before the tufts (its child first).
func _lay_flat(index: int) -> CoverFlatScript:
	var kind: CoverKind = layout.kinds[index]
	if kind.look != CoverKind.Look.FLAT or kind.states.is_empty():
		return null
	var flat := CoverFlatScript.new()
	flat.name = "Flat%d" % index
	flat.lay(layout, index, _now)
	flat.set_shimmer(_shimmer)
	add_child(flat)
	move_child(flat, 0)
	return flat


## The fire of the room laid, over its flat looks and tufts; none where no kind it grows has a state that burns.
func _lay_fire() -> void:
	if _fire != null:
		_fire.queue_free()
		_fire = null
	for index in layout.kinds.size():
		if (_flats[index] == null and _batches[index] == null) or not layout.kinds[index].burns():
			continue
		_fire = GroundFireScript.new()
		_fire.name = "Fire"
		_fire.lay(layout)
		_fire.set_shimmer(_shimmer)
		add_child(_fire)
		return


## Every flat look's material laid (the shader reads the spell light: Feel hands them to it), into `into`.
func flat_materials(into: Array[ShaderMaterial]) -> void:
	for flat in _flats:
		if flat != null and flat.material is ShaderMaterial:
			into.append(flat.material as ShaderMaterial)


## The floor's lights of this room's flat looks into `lights` at Feel's clock `now` (`cover_lights.gd`).
func write_lights(lights: CoverLightsScript, now: float) -> void:
	for flat in _flats:
		if flat != null:
			flat.write_lights(lights, now)


## The effects' row for the flat kinds (EffectsQuality: `floor_motes`, `floor_shimmer`): the share of
## their states' motes given off, and whether their ripples, twinkles and wisps play.
func set_floor_quality(motes_share: float, shimmer: bool) -> void:
	_shimmer = shimmer
	motes.flat_share = motes_share
	for flat in _flats:
		if flat != null:
			flat.set_shimmer(shimmer)
	if _fire != null:
		_fire.set_shimmer(shimmer)


## The flat look of the kind `kind_id` in the room laid (null for none, or a kind drawn in tufts).
func flat_of(kind_id: StringName) -> CoverFlatScript:
	if layout == null:
		return null
	for index in layout.kinds.size():
		if layout.kinds[index].id == kind_id:
			return _flats[index]
	return null


## The batch of the layout's kind `index`, its rows the tufts of its cells at rest; null for a kind
## with no sheet or no state.
func _lay_kind(index: int) -> MultiMeshInstance2D:
	var kind: CoverKind = layout.kinds[index]
	if kind.sheet == null or kind.states.is_empty() or kind.states[0] == null:
		return null
	var cells: int = 0
	for cell in layout.cells.size():
		if layout.cells[cell] == index + 1:
			cells += 1
	var per_cell: int = kind.tufts_per_cell
	var tufts: int = cells * per_cell
	var kind_key: int = CoverLayout.name_hash(kind.id)
	# The tufts in cell order (their slots), then the order they are drawn in, by their feet.
	var feet := PackedVector2Array()
	feet.resize(tufts)
	var rolls := PackedInt64Array()
	rolls.resize(tufts)
	var keys := PackedInt64Array()
	keys.resize(tufts)
	var slot: int = 0
	for cell in layout.cells.size():
		if layout.cells[cell] != index + 1:
			continue
		_first_slot[cell] = slot
		for tuft in per_cell:
			rolls[slot] = CoverTufts.roll(layout, kind_key, cell, tuft)
			feet[slot] = CoverTufts.foot(layout, cell, tuft, per_cell, rolls[slot], kind.in_rows)
			# Keyed by its foot in the room (a biome's room may lie anywhere in the world).
			keys[slot] = CoverTufts.draw_key(feet[slot] - layout.origin, slot)
			slot += 1
	keys.sort()
	var slot_row := PackedInt32Array()
	slot_row.resize(tufts)
	var rows := PackedFloat32Array()
	rows.resize(tufts * STRIDE)
	var rest: CoverState = kind.states[0]
	for row in tufts:
		var at_slot: int = CoverTufts.slot_of(keys[row])
		slot_row[at_slot] = row
		var foot: Vector2 = feet[at_slot]
		var at: int = row * STRIDE
		rows[at] = -1.0 if CoverTufts.mirrored(rolls[at_slot]) else 1.0
		rows[at + 1] = 0.0
		rows[at + 2] = 0.0
		rows[at + 3] = foot.x
		rows[at + 4] = 0.0
		rows[at + 5] = 1.0
		rows[at + 6] = 0.0
		rows[at + 7] = foot.y
		_write_look(rows, at, kind, rest, rolls[at_slot])
	_slot_row[index] = slot_row
	_slot_rolls[index] = rolls
	var row: int = tufts
	var batch: MultiMeshInstance2D = _batch()
	# Over the kinds laid before it, whichever kind a spare one was last laid for.
	move_child(batch, -1)
	batch.name = "Cover_%s" % kind.id
	batch.texture = kind.sheet
	var material := batch.material as ShaderMaterial
	material.set_shader_parameter(&"frame_size", Vector2(kind.frame_size))
	material.set_shader_parameter(&"sheet_size", Vector2(kind.sheet.get_size()))
	# A sheet drawn at 2x detail stands at half its size in the world (ArtDetail).
	material.set_shader_parameter(&"art_detail", float(ArtDetail.of(kind.sheet)))
	material.set_shader_parameter(&"cell_times", _times_texture)
	# Its view grid's texels are cells from the grid's corner in the world (connected biomes CB3b).
	material.set_shader_parameter(&"cell_origin", layout.origin)
	material.set_shader_parameter(&"body_count", 0)
	material.set_shader_parameter(&"trample_hold", kind.trample_hold)
	material.set_shader_parameter(&"trample_spring", kind.trample_spring)
	batch.multimesh.instance_count = row
	if row > 0:
		batch.multimesh.buffer = rows
	# Its tufts stand only in its room, so a view that does not show the room never draws them (the
	# performance pass, 2026-11-20): its box is the room's, grown by a tuft's frame and its bend.
	batch.multimesh.custom_aabb = BatchesScript.box_of(Rect2(layout.origin, layout.size), float(maxi(kind.frame_size.x, kind.frame_size.y)) + BEND_PIXELS + BOX_PAD)
	batch.visible = true
	_rows[index] = rows
	return batch


## A batch to lay a kind in: a spare one, or a new one.
func _batch() -> MultiMeshInstance2D:
	if not _spare.is_empty():
		return _spare.pop_back()
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad()
	var batch := MultiMeshInstance2D.new()
	batch.multimesh = multimesh
	batch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"bend_reach", BEND_REACH)
	material.set_shader_parameter(&"bend_pixels", BEND_PIXELS)
	material.set_shader_parameter(&"flatten", FLATTEN)
	batch.material = material
	add_child(batch)
	return batch


## Write a tuft's look in `state` of `kind` into the row at `at` of `rows`: its colour (its trampled
## frame; how many frames it plays, and how fast and whether they loop; its alpha `CoverBeds.code`'s for
## the state shown `before`, 0, not drawn, when the state draws no frame) and its custom data (its first frame, its sway, its bend, where its
## sway starts).
static func _write_look(rows: PackedFloat32Array, at: int, kind: CoverKind, state: CoverState, rolled: int, before: CoverState = null) -> void:
	var frame: int = CoverTufts.frame(rolled, state.frames)
	var trampled: int = CoverTufts.frame(rolled, state.trampled_frames)
	rows[at + 8] = float(trampled + 1) / 255.0
	rows[at + 9] = float(clampi(state.animation_frames, 1, 255)) / 255.0
	rows[at + 10] = float(clampi(state.animation_fps, 1, 127) + (128 if state.animation_loops else 0)) / 255.0
	rows[at + 11] = CoverBedsScript.code(before, state) if frame >= 0 else CoverBedsScript.HIDDEN
	rows[at + 12] = float(maxi(frame, 0)) / 255.0
	rows[at + 13] = clampf(kind.sway * state.sway / SWAY_CODE, 0.0, 1.0)
	rows[at + 14] = clampf(state.bend, 0.0, 1.0)
	rows[at + 15] = CoverTufts.phase(rolled)


## The seats' aim lines (`bed_aim.gd`) to the batches of the kinds that lend, when they changed.
func hand_aim(aim: BedAimScript) -> void:
	if beds.lends == null or aim.version == _aim_version:
		return
	_aim_version = aim.version
	for index in _batches.size():
		if _batches[index] == null or not layout.kinds[index].lends():
			continue
		var material := _batches[index].material as ShaderMaterial
		material.set_shader_parameter(&"aim_lines", aim.lines)
		material.set_shader_parameter(&"aim_strengths", aim.strengths)


## One quad: the shader places its corners (a vertex's UV is its corner).
static func _quad() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
