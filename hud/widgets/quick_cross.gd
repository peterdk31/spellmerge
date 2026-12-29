extends Control
## A seat's four quick-use slots on its corner panel (the owner, 2026-11-20: "each D-pad direction can
## be bound to a usable item"), a 2×2 block beside the staff tiles (HUD redesign H3, the owner's B
## "Dock" of 2026-12-07; a d-pad cross before): each slot a cell with the bound item's icon and how
## many of it the shown body holds, and on the cell's outer side a small tick pointing its d-pad
## direction (up top left, right top right, left bottom left, down bottom right: each tick on the
## block's outside, so a slot's direction is told by its tick's place and shape). A slot with none left
## keeps its item, greyed, its count 0 (it is full again as one is taken); a slot bound to nothing is
## an empty cell. **The block always shows** (the owner, 2026-11-20), every cell empty before anything
## is bound, as a hint that the d-pad binds: it takes its SIDE × SIDE from the start, beside the staff
## tiles (inside a quarter pane of the Equal split). The counts are the thin face's labels (`UiText`,
## with its one-pixel outline), so they follow the Text size setting. The file keeps its old name;
## `player_panel.gd` puts it beside the tiles; `panels.gd` tells it (`set_slot`) from `quick_bound`
## and `bag_changed`.
##
## **Smooth** (docs/STYLE.md): nothing jumps. A slot steps through its looks at FPS (its cell's
## frame, its icon in shadow, two shades between, its icon): to its frame for a slot bound to
## nothing, to its shadow for one with none left (greying and filling again through the shades
## between); its icon goes out the same way before another comes in. A count that changes nods its
## cell up a pixel (more) or dips it (fewer) through NOD's poses. Whole pixels, never a fade or a
## blur. A slot whose item recharges (an active relic's cooldown: `set_recharge`, told by the
## simulation at each sixteenth and second) has a shutter over its icon; the rows drawn step toward the rows told
## a row a frame, so it drops in over its rows after a use and sinks a row at a time as it recharges
## (`RechargeShutter`), and its count gives way, with a nod, to the seconds left in the shutter's blue
## (the owner, 2026-12-29: a relic that recharges is told apart from one that does nothing). The block
## keeps no clock for it.
##
## Display only: no input, no simulation state; it processes only while something steps and
## allocates nothing a frame.

const RechargeShutter := preload("res://hud/widgets/recharge_shutter.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const SLOTS: int = 4
## A cell's side (an 8-pixel icon in a 1-pixel frame), the gap between two cells, the room round the
## block its ticks are drawn in, and where each slot's cell sits in the block (0 up, 1 right, 2 down,
## 3 left).
const CELL: int = 10
const ICON: int = 8
const GAP: int = 2
const TICK_ROOM: int = 1
const SIDE: int = TICK_ROOM * 2 + CELL * 2 + GAP
const AT: Array[Vector2i] = [Vector2i(TICK_ROOM, TICK_ROOM), Vector2i(TICK_ROOM + CELL + GAP, TICK_ROOM), Vector2i(TICK_ROOM + CELL + GAP, TICK_ROOM + CELL + GAP), Vector2i(TICK_ROOM, TICK_ROOM + CELL + GAP)]
## Each slot's d-pad direction (its tick points that way, on the cell's side that way).
const WAYS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## A tick's length along its cell's side, and its colour.
const TICK: float = 4.0
const TICK_COLOR: Color = Color(0.956863, 0.945098, 0.917647, 0.45)
## A count's outline (the thin face's one-pixel outline: GlyphWarmup.THIN_SIZES).
const COUNT_OUTLINE: int = 2
## A slot's looks: 1 its frame (an empty cell), 2 its icon in shadow, 3 and 4 shades between, 5 its
## icon.
const FRAMED: int = 1
const SHADOW: int = 2
const FULL: int = 5
## How fast every stage steps.
const FPS: float = 20.0
## A count's nod: its cell's offsets (pixels, negative up), a pose a step.
const NOD_UP: PackedInt32Array = [-1, -1, 0]
const NOD_DOWN: PackedInt32Array = [1, 1, 0]
const OUTLINE: Color = Color("#14121f")
const CELL_FACE: Color = Color("#2b2840")
const LINE: Color = Color("#4a4663")
const TEXT: Color = Color("#f4f1ea")
const DIM: Color = Color("#7a7694")
## An icon with none left is drawn in this shade.
const GREY: Color = Color(0.32, 0.31, 0.38, 1.0)

## By slot: the icon bound and its count (told), the icon drawn, its stage, its count drawn and its nod.
var _icon: Array[Texture2D] = [null, null, null, null]
var _count: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _drawn_icon: Array[Texture2D] = [null, null, null, null]
var _stage: PackedInt32Array = PackedInt32Array([FRAMED, FRAMED, FRAMED, FRAMED])
var _drawn_count: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _nod: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _nod_way: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _clock: float = 0.0
## By slot: the shutter rows told (its item's recharge) and the rows drawn, stepping toward them.
var _charge_told: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _charge_rows: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By slot: the whole seconds its item still recharges, told and drawn (0: its count is drawn).
var _seconds_told: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _seconds: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(SIDE, SIDE)
	set_process(false)


## Slot `slot` holds `icon` (null: bound to nothing) and `count` of it. With `at_once`, drawn as it
## stands (a run's start, a snapshot restored).
func set_slot(slot: int, icon: Texture2D, count: int, at_once: bool = false) -> void:
	if slot < 0 or slot >= SLOTS:
		return
	if icon != _icon[slot]:
		# Another item: its own recharge, if any, is told next.
		_charge_told[slot] = 0
		_seconds_told[slot] = 0
	_icon[slot] = icon
	_count[slot] = maxi(count, 0)
	if at_once:
		_drawn_icon[slot] = icon
		_stage[slot] = _wanted(slot)
		_drawn_count[slot] = _count[slot]
		_nod[slot] = 0
		_charge_rows[slot] = _charge_target(slot)
		_seconds[slot] = _seconds_target(slot)
	set_process(is_moving())
	queue_redraw()


## Slot `slot`'s item recharges for `left` more seconds of its `whole` cooldown (0: ready), as the
## simulation told it. With `at_once`, drawn as it stands.
func set_recharge(slot: int, left: float, whole: float, at_once: bool = false) -> void:
	if slot < 0 or slot >= SLOTS:
		return
	_charge_told[slot] = RechargeShutter.rows(left, whole, ICON)
	_seconds_told[slot] = ceili(maxf(left, 0.0))
	var drawn: Vector2i = Vector2i(_charge_rows[slot], _seconds[slot])
	if at_once:
		_charge_rows[slot] = _charge_target(slot)
		_seconds[slot] = _seconds_target(slot)
	set_process(is_moving())
	# What is drawn is the rows and seconds stepped to (`advance`): a recharge told again draws nothing new, so a
	# cached panel is not drawn again for it.
	if Vector2i(_charge_rows[slot], _seconds[slot]) != drawn:
		queue_redraw()


## The shutter rows drawn over slot `slot`'s icon (0: none; for tests).
func recharge_rows(slot: int) -> int:
	return _charge_rows[slot]


## The seconds left drawn in slot `slot` in place of its count (0: its count is drawn; for tests).
func seconds_of(slot: int) -> int:
	return _seconds[slot]


## Slot `slot`'s stage (FRAMED ... FULL; for tests), its count drawn and whether it is bound.
func stage_of(slot: int) -> int:
	return _stage[slot]


func count_of(slot: int) -> int:
	return _drawn_count[slot]


func is_bound(slot: int) -> bool:
	return _icon[slot] != null


## True while a stage still steps.
func is_moving() -> bool:
	for slot in SLOTS:
		if _charge_rows[slot] != _charge_target(slot) or _seconds[slot] != _seconds_target(slot):
			return true
		if _stage[slot] != _wanted(slot) or _drawn_icon[slot] != _icon[slot] or _drawn_count[slot] != _count[slot] or _nod[slot] != 0:
			return true
	return false


## One step of every stage (a frame at FPS; tests call it directly).
func advance() -> void:
	for slot in SLOTS:
		_charge_rows[slot] += signi(_charge_target(slot) - _charge_rows[slot])
	for slot in SLOTS:
		if _nod[slot] != 0:
			_nod[slot] = (_nod[slot] + 1) % (NOD_UP.size() + 1)
			continue
		if _step_seconds(slot):
			continue
		if _drawn_icon[slot] != _icon[slot]:
			# Another item: the one drawn goes out to its frame before the next comes in.
			if _stage[slot] > FRAMED:
				_stage[slot] -= 1
			else:
				_drawn_icon[slot] = _icon[slot]
			continue
		var wanted: int = _wanted(slot)
		if _stage[slot] != wanted:
			_stage[slot] += signi(wanted - _stage[slot])
		elif _drawn_count[slot] != _count[slot] and _stage[slot] >= SHADOW:
			_nod_way[slot] = signi(_count[slot] - _drawn_count[slot])
			_drawn_count[slot] = _count[slot]
			_nod[slot] = 1
		elif _drawn_count[slot] != _count[slot]:
			_drawn_count[slot] = _count[slot]
	queue_redraw()


## Slot `slot`'s seconds drawn as told; its count gives way to them, and comes back, with a nod
## (true: it begins now).
func _step_seconds(slot: int) -> bool:
	var told: int = _seconds_target(slot)
	var gives_way: bool = (told > 0) != (_seconds[slot] > 0)
	if gives_way:
		_nod_way[slot] = -1 if told > 0 else 1
		_nod[slot] = 1
	_seconds[slot] = told
	return gives_way


func _process(delta: float) -> void:
	_clock += delta
	while _clock >= 1.0 / FPS:
		_clock -= 1.0 / FPS
		advance()
	if not is_moving():
		_clock = 0.0
		set_process(false)


## The rows slot `slot`'s shutter is going to: what was told, none while its icon goes out.
func _charge_target(slot: int) -> int:
	return _charge_told[slot] if _drawn_icon[slot] == _icon[slot] else 0


## The seconds slot `slot` is to show: as told, none while its icon goes out.
func _seconds_target(slot: int) -> int:
	return _seconds_told[slot] if _drawn_icon[slot] == _icon[slot] else 0


func _wanted(slot: int) -> int:
	if _icon[slot] == null:
		return FRAMED
	return FULL if _count[slot] > 0 else SHADOW


func _draw() -> void:
	# Shapes (the ticks, every cell), then the icons and their shutters, then the counts (the README,
	# "Draw calls and glyphs").
	for slot in SLOTS:
		_draw_tick(slot)
	for slot in SLOTS:
		_draw_cell(slot)
	for slot in SLOTS:
		_draw_icon(slot)
	for slot in SLOTS:
		if _stage[slot] >= SHADOW and _drawn_icon[slot] != null:
			if _seconds[slot] > 0:
				_draw_count(_cell_of(slot), _seconds[slot], RechargeShutter.EDGE)
			else:
				_draw_count(_cell_of(slot), _drawn_count[slot], TEXT if _drawn_count[slot] > 0 else DIM)


## Slot `slot`'s cell as drawn now (nodded up or down a pixel while its count changes).
func _cell_of(slot: int) -> Rect2:
	var nod: int = 0
	if _nod[slot] > 0:
		nod = (NOD_UP if _nod_way[slot] > 0 else NOD_DOWN)[_nod[slot] - 1]
	return Rect2(Vector2(AT[slot] + Vector2i(0, nod)), Vector2(CELL, CELL))


## Slot `slot`'s tick: a short bar just outside its cell's side its d-pad direction points to.
func _draw_tick(slot: int) -> void:
	var cell := Rect2(Vector2(AT[slot]), Vector2(CELL, CELL))
	var way: Vector2i = WAYS[slot]
	var middle: Vector2 = cell.get_center()
	if way.y != 0:
		var y: float = cell.position.y - float(TICK_ROOM) if way.y < 0 else cell.end.y
		draw_rect(Rect2(middle.x - TICK * 0.5, y, TICK, float(TICK_ROOM)), TICK_COLOR)
	else:
		var x: float = cell.position.x - float(TICK_ROOM) if way.x < 0 else cell.end.x
		draw_rect(Rect2(x, middle.y - TICK * 0.5, float(TICK_ROOM), TICK), TICK_COLOR)


func _draw_cell(slot: int) -> void:
	var cell: Rect2 = _cell_of(slot)
	# Each cell a slot at the art's detail (`HudArt.tile`): the Outline cut at the corners, a stone
	# edge lit on its top and left; dark inside while empty, so it reads as a slot to bind.
	if _stage[slot] < SHADOW:
		draw_rect(HudArt.inside_cut(cell), OUTLINE)
		HudArt.tile(self, cell, LINE, HudArt.STONE[HudArt.SHADOW])
		return
	draw_rect(HudArt.inside_cut(cell), CELL_FACE)
	HudArt.tile(self, cell, DIM, LINE)


func _draw_icon(slot: int) -> void:
	var stage: int = _stage[slot]
	if stage < SHADOW or _drawn_icon[slot] == null:
		return
	var cell: Rect2 = _cell_of(slot)
	# Shadow, the shades between, full: whole steps of the tint, never a fade of the icon.
	var tint: Color = GREY.lerp(Color.WHITE, float(stage - SHADOW) / float(FULL - SHADOW))
	var icon := Rect2(cell.position + Vector2(1, 1), Vector2(ICON, ICON))
	draw_texture_rect(_drawn_icon[slot], icon, false, tint)
	RechargeShutter.draw(self, icon, _charge_rows[slot])


## `count` (99 at most) at `cell`'s lower right in the thin face's label role, in its one-pixel outline.
func _draw_count(cell: Rect2, count: int, colour: Color) -> void:
	var font: Font = UiText.font()
	var size: int = UiText.size_of(UiText.Role.LABEL)
	var words: String = str(mini(count, 99))
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(cell.end.x - wide, cell.end.y - HudArt.A)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, COUNT_OUTLINE, OUTLINE)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _notification(what: int) -> void:
	# The text size changed: the counts are drawn at their new face.
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()
