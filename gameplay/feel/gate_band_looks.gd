extends Node2D
## The band gates as the view draws them (open-world OW5b, docs/milestones/open-world.md, "A. Come back
## with the right build: gates"; Flow's `BuildGates`; redrawn 2026-12-11): what each band is, where,
## which way its bridge runs and its state are told by the bus (`gate_band_shown`); nothing in the game
## reads it. This node keeps each band's state and how far its look has come toward it; each gate's
## look is drawn by its own script:
##
## - **Thorn vines** (`gate_vines_look.gd`): a swaying tangle rooted at both walls; burnt, embers run
##   along it, it chars and curls back, and falls to ash over BURN_SECONDS, leaving stubs.
## - **The heavy block** (`gate_block_look.gd`): a carved block in a gap of rubble; shoved, it slides a
##   cell over SLIDE_SECONDS, eased, scraping the floor and throwing dust, and settles over
##   SETTLE_SECONDS.
## - **The dark way** (`gate_dark_layer.gd`, `gate_dark.gdshader`; its lamps `gate_lamps_look.gd`): a
##   living dark over the doorway; a lamp lit lights over LIGHT_SECONDS, pushing the dark back from
##   round it; every lamp lit, the dark is gone.
## - **The hole** (`gate_hole_look.gd`): a drop with a broken lip, a wall falling into the dark and
##   motes rising out of it.
##
## A child of Feel, top level (world space), over the floor and under the bodies (Z): the block and the
## hole on this node, each vines band on a layer of its own over them (`gate_vines_layer.gd`), the dark
## on a layer a dark band over those, the lamps on a layer over the dark. After a restore (a band told
## again) its looks stand as told. A change animates every frame; at rest the looks still move (the
## motes rise, the flames flicker) at IDLE_FPS, and the vines sway at their own SWAY_FPS
## (`gate_vines_look.gd`: at rest they change only on its steps, so their layer is drawn again only
## then, and never for another gate's redraw: the web's frame of 2026-12-13).
## Allocates nothing a frame once warm.
##
## **Only the near bands are drawn** (the web's frame, 2026-12-13: a run's world has a band in many of
## its ~60 rooms, and drawing them all at IDLE_FPS cost ~6 ms a redraw on the desktop, ~14 in the
## browser, wherever the party stood). With Feel's view boxes (`view_boxes`), a band whose area meets a
## view's box grown by NEAR_MARGIN (the near places', past what any camera moves in a frame) is near:
## only the near bands are drawn, and the idle redraw runs only while one is. Every band's state still
## steps every frame, so a band that comes near is drawn where it has come to, never jumping (docs/STYLE.md,
## "Smooth"). With no view boxes (tests) or none set yet, every band is near.

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const VinesLook := preload("res://gameplay/feel/gate_vines_look.gd")
const VinesLayer := preload("res://gameplay/feel/gate_vines_layer.gd")
const BlockLook := preload("res://gameplay/feel/gate_block_look.gd")
const HoleLook := preload("res://gameplay/feel/gate_hole_look.gd")
const LampsLook := preload("res://gameplay/feel/gate_lamps_look.gd")
const DarkLayer := preload("res://gameplay/feel/gate_dark_layer.gd")

## Over the floor (RoomBase.FLOOR_Z) and the water (-1), under the bodies (0).
const Z: int = -1
const CELL: float = RoomGrid.WALL_CELL
## Seconds the vines take to burn away, a block to slide a cell, to settle once it stops, a lamp to
## light (and the dark to lift by its share).
const BURN_SECONDS: float = 1.6
const SLIDE_SECONDS: float = 0.35
const SETTLE_SECONDS: float = 0.3
const LIGHT_SECONDS: float = 0.8
## How often the looks at rest are drawn again (their sway, motes and flicker), a second.
const IDLE_FPS: float = 12.0
## The lamps a dark band has.
const LAMPS: int = BuildGates.LAMPS
## How far past a view's box a band is still near, in world pixels (the near places').
const NEAR_MARGIN: float = NearPlacesScript.MARGIN

## Bands by number in the order told (`index_of` finds one by gate and number): its gate, number,
## area, way along the bridge, state told, how far each look has come toward it (the vines' burn
## 0 ... 1, the block's cells slid as drawn and its settling 1 ... 0, the lamps' light 0 ... 1 each),
## and its look (block or hole; null for the vines and the dark), its vines' layer (null but for the
## vines) and its dark's layer (null but for the dark).
var _gate: Array[StringName] = []
var _number: PackedInt32Array = PackedInt32Array()
var _area: Array[Rect2] = []
var _way: PackedVector2Array = PackedVector2Array()
var _state: PackedInt32Array = PackedInt32Array()
var _burn: PackedFloat32Array = PackedFloat32Array()
var _slid: PackedFloat32Array = PackedFloat32Array()
var _settle: PackedFloat32Array = PackedFloat32Array()
var _lit: PackedFloat32Array = PackedFloat32Array()
## Where each band's lamps stand (LAMPS a band; a band's that has none, its middle).
var _lamp_at: PackedVector2Array = PackedVector2Array()
var _looks: Array[RefCounted] = []
var _vines: Array[Node2D] = []
var _darks: Array[Node2D] = []
## The lamps, drawn over every dark (its own layer, the last child).
var _lamp_layer: Node2D = null
var _lamps: LampsLook = LampsLook.new()
## Seconds drawn, and the last idle step drawn.
var _time: float = 0.0
var _idle_step: int = -1
var _sway_step: int = -1
## How many near bands are other gates than the vines (drawn again on IDLE_FPS's steps; the vines'
## layers on the sway's).
var _near_idle: int = 0
## Feel's view boxes, updated by Feel each frame before this node steps (null: every band near).
var view_boxes: ViewBoxesScript = null
## By band: 1 while near a view (drawn), 0 far; and how many are near (counted each step, `_gather_near`).
var _near: PackedByteArray = PackedByteArray()
var _near_count: int = 0
## How many redraws the steps have asked, of this node and of the vines' layers (tests: far bands ask
## none).
var redraws_asked: int = 0


func _init() -> void:
	ShaderWarmupScript.want(DarkLayer.SHADER, ShaderWarmupScript.RECT)
	_lamp_layer = Node2D.new()
	_lamp_layer.name = "Lamps"
	_lamp_layer.draw.connect(_draw_lamps)
	add_child(_lamp_layer)


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.gate_band_shown, _on_gate_band_shown)


## How many bands it draws (tests).
func count() -> int:
	return _gate.size()


## Band `at`'s gate, how far its vines have burnt, its block's cells slid as drawn, its settling and its
## lamp `lamp`'s light (tests).
func gate_of(at: int) -> StringName:
	return _gate[at] if at >= 0 and at < _gate.size() else &""


func burn_of(at: int) -> float:
	return _burn[at] if at >= 0 and at < _burn.size() else -1.0


func slid_of(at: int) -> float:
	return _slid[at] if at >= 0 and at < _slid.size() else 0.0


func settle_of(at: int) -> float:
	return _settle[at] if at >= 0 and at < _settle.size() else 0.0


func light_of(at: int, lamp: int) -> float:
	var row: int = at * LAMPS + lamp
	return _lit[row] if at >= 0 and lamp >= 0 and lamp < LAMPS and row < _lit.size() else -1.0


## Whether band `at` is near a view, so drawn (tests).
func is_near(at: int) -> bool:
	return _near[at] != 0


## Band `at`'s vines' layer (null but for a vines band; tests).
func vines_of(at: int) -> Node2D:
	return _vines[at] if at >= 0 and at < _vines.size() else null


## Band `at`'s dark layer (null but for a dark band; tests).
func dark_of(at: int) -> Node2D:
	return _darks[at] if at >= 0 and at < _darks.size() else null


## The band of `gate` numbered `band` (-1: none).
func index_of(gate: StringName, band: int) -> int:
	for at in _gate.size():
		if _gate[at] == gate and _number[at] == band:
			return at
	return -1


## True while some look still moves toward its state.
func is_moving() -> bool:
	for at in _gate.size():
		if _burn[at] != _burn_wanted(at) or _slid[at] != float(_state[at]) or _settle[at] > 0.0:
			return true
		for lamp in LAMPS:
			if _lit[at * LAMPS + lamp] != _light_wanted(at, lamp):
				return true
	return false


## Every look `seconds` on toward its state (the frame; tests step it by hand).
func advance(seconds: float) -> void:
	_time += seconds
	var moved: bool = _gather_near()
	var step: int = int(floorf(_time * IDLE_FPS))
	var sway: int = int(floorf(_time * VinesLook.SWAY_FPS))
	var idle: bool = step != _idle_step and _near_idle > 0
	var swayed: bool = sway != _sway_step
	_idle_step = step
	_sway_step = sway
	for at in _gate.size():
		var burn: float = move_toward(_burn[at], _burn_wanted(at), seconds / BURN_SECONDS)
		var slid: float = move_toward(_slid[at], float(_state[at]), seconds / SLIDE_SECONDS)
		var settle: float = move_toward(_settle[at], 0.0, seconds / SETTLE_SECONDS)
		if slid != _slid[at] and slid == float(_state[at]):
			# Arrived: it settles.
			settle = 1.0
		var band_moved: bool = burn != _burn[at] or slid != _slid[at] or settle != _settle[at]
		if band_moved:
			_burn[at] = burn
			_slid[at] = slid
			_settle[at] = settle
		var lights_moved: bool = false
		for lamp in LAMPS:
			var row: int = at * LAMPS + lamp
			var lit: float = move_toward(_lit[row], _light_wanted(at, lamp), seconds / LIGHT_SECONDS)
			if lit != _lit[row]:
				lights_moved = true
				_lit[row] = lit
		if lights_moved:
			band_moved = true
			_tell_dark(at)
		if _near[at] == 0:
			continue
		var layer := _vines[at] as VinesLayer
		if layer == null:
			moved = moved or band_moved
		elif band_moved or (swayed and _burn[at] < 1.0):
			# Burnt away the vines no longer sway: nothing of them changes at rest.
			redraws_asked += 1
			layer.show_at(_burn[at], _time)
	if moved or idle:
		redraws_asked += 1
		queue_redraw()
		_lamp_layer.queue_redraw()


func _process(delta: float) -> void:
	if not _gate.is_empty():
		advance(delta)


## Which bands are near a view now (`_near`): a vines band's layer shown (and drawn where it has come
## to) or hidden as it comes and goes; true when another gate's came or went.
func _gather_near() -> bool:
	var changed: bool = false
	var count_now: int = 0
	var idle_now: int = 0
	var all_near: bool = view_boxes == null or view_boxes.is_empty()
	for at in _gate.size():
		var now: int = 1 if all_near or view_boxes.intersects(_area[at], NEAR_MARGIN) else 0
		if now != _near[at]:
			_near[at] = now
			var layer := _vines[at] as VinesLayer
			if layer == null:
				changed = true
			else:
				layer.visible = now != 0
				if now != 0:
					redraws_asked += 1
					layer.show_at(_burn[at], _time)
		count_now += now
		if _gate[at] != GateRule.GATE_VINES:
			idle_now += now
	_near_count = count_now
	_near_idle = idle_now
	return changed


func _burn_wanted(at: int) -> float:
	return 1.0 if _gate[at] == GateRule.GATE_VINES and _state[at] != 0 else 0.0


func _light_wanted(at: int, lamp: int) -> float:
	return 1.0 if _gate[at] == GateRule.GATE_DARK and (_state[at] & (1 << lamp)) != 0 else 0.0


func _on_gate_band_shown(band: int, gate: StringName, area: Rect2, way: Vector2, state: int, _room: int) -> void:
	if not GateRule.BAND_GATES.has(gate):
		return
	if band < 0:
		for at in range(_gate.size() - 1, -1, -1):
			if _gate[at] == gate:
				_remove(at)
		queue_redraw()
		_lamp_layer.queue_redraw()
		return
	var at: int = index_of(gate, band)
	var fresh: bool = at < 0
	if fresh:
		at = _gate.size()
		_gate.append(gate)
		_number.append(band)
		_area.append(area)
		_way.append(way)
		_state.append(state)
		_burn.append(0.0)
		_slid.append(0.0)
		_settle.append(0.0)
		for lamp in LAMPS:
			_lit.append(0.0)
			_lamp_at.append(area.get_center())
		_looks.append(null)
		_vines.append(null)
		_darks.append(null)
		_near.append(1)
	var laid_anew: bool = fresh or _area[at] != area or _way[at] != way
	_area[at] = area
	_way[at] = way
	_state[at] = state
	if laid_anew:
		# First told (a biome laid, a restore): drawn as it stands.
		_burn[at] = _burn_wanted(at)
		_slid[at] = float(state)
		_settle[at] = 0.0
		for lamp in LAMPS:
			_lit[at * LAMPS + lamp] = _light_wanted(at, lamp)
		_lay(at)
	queue_redraw()
	_lamp_layer.queue_redraw()


## Band `at`'s look laid from where it is (and its dark's layer made, for a dark band).
func _lay(at: int) -> void:
	var doorway: Rect2 = floor_of(at)
	var noise_seed: int = _number[at] * 7919 + int(_area[at].position.x) * 31 + int(_area[at].position.y) * 17
	_looks[at] = null
	match _gate[at]:
		GateRule.GATE_VINES:
			if _vines[at] == null:
				# Under the darks and the lamps, as the vines drawn on this node were.
				_vines[at] = VinesLayer.new()
				add_child(_vines[at])
				move_child(_vines[at], 0)
			var layer := _vines[at] as VinesLayer
			layer.look.lay(doorway, _way[at], noise_seed)
			layer.visible = _near[at] != 0
			layer.show_at(_burn[at], _time)
		GateRule.GATE_BLOCK:
			var block := BlockLook.new()
			block.lay(doorway, BuildGates.block_rect_at(_area[at], _way[at], 0), _way[at], noise_seed)
			_looks[at] = block
		GateRule.GATE_HOLE:
			var hole := HoleLook.new()
			hole.lay(doorway, _way[at], noise_seed)
			_looks[at] = hole
		GateRule.GATE_DARK:
			var lamps: PackedVector2Array = BuildGates.lamps_at(_area[at], _way[at])
			for lamp in mini(lamps.size(), LAMPS):
				_lamp_at[at * LAMPS + lamp] = lamps[lamp]
			if _darks[at] == null:
				_darks[at] = DarkLayer.new()
				add_child(_darks[at])
				move_child(_lamp_layer, -1)
			(_darks[at] as DarkLayer).lay(doorway, _way[at], lamps)
			_tell_dark(at)


func _tell_dark(at: int) -> void:
	var dark := _darks[at] as DarkLayer
	if dark != null:
		dark.light(_lit[at * LAMPS], _lit[at * LAMPS + 1])


func _remove(at: int) -> void:
	if _vines[at] != null:
		_vines[at].queue_free()
	if _darks[at] != null:
		_darks[at].queue_free()
	_gate.remove_at(at)
	_number.remove_at(at)
	_area.remove_at(at)
	_way.remove_at(at)
	_state.remove_at(at)
	_burn.remove_at(at)
	_slid.remove_at(at)
	_settle.remove_at(at)
	for lamp in LAMPS:
		_lit.remove_at(at * LAMPS)
		_lamp_at.remove_at(at * LAMPS)
	_looks.remove_at(at)
	_vines.remove_at(at)
	_darks.remove_at(at)
	_near.remove_at(at)


## The doorway's floor in band `at`: its area less the cell each side its walls keep.
func floor_of(at: int) -> Rect2:
	var across := Vector2(absf(_way[at].y), absf(_way[at].x)) * CELL
	return Rect2(_area[at].position + across, _area[at].size - across * 2.0)


## Where band `at`'s block is drawn: where it has slid to, eased between cells (sub-pixel, docs/STYLE.md
## "Smooth"), never a jump.
func block_drawn_at(at: int) -> Rect2:
	var slid: float = _slid[at]
	var eased: float = floorf(slid) + _ease(slid - floorf(slid))
	var block: Rect2 = BuildGates.block_rect_at(_area[at], _way[at], 0)
	block.position += _way[at] * CELL * eased
	return block


func _draw() -> void:
	for at in _gate.size():
		if _near[at] == 0:
			continue
		var look: RefCounted = _looks[at]
		match _gate[at]:
			GateRule.GATE_BLOCK:
				var moving: float = minf(absf(float(_state[at]) - _slid[at]), 1.0)
				(look as BlockLook).draw(self, block_drawn_at(at), moving, _settle[at])
			GateRule.GATE_HOLE:
				(look as HoleLook).draw(self, _time)


## The dark bands' lamps, over their dark.
func _draw_lamps() -> void:
	for at in _gate.size():
		if _gate[at] != GateRule.GATE_DARK or _near[at] == 0:
			continue
		for lamp in LAMPS:
			_lamps.draw(_lamp_layer, _lamp_at[at * LAMPS + lamp], _lit[at * LAMPS + lamp], _time, lamp)


## Ease in and out (0 ... 1).
static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
