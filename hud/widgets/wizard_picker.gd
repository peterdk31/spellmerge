extends Control
## The run's wizards a player chooses among, one shown at a time: its seat's colour and pips, its staffs, its
## health (the owner, 2026-12-30: "he can scroll through the available wizards and select one to play"). One
## part for both places it is done: the small selector in a joining seat's corner (`hud/panels/join_selectors.gd`)
## and the party screen of a saved run (docs/milestones/run-saves.md, RS6).
##
## Its owner tells it who may be had (`offer`, by seat, null: not to be had), steps it (`step_by`) and reads the
## one shown (`choice`). One taken by another player goes: the next comes in its place. It reads no input and
## sends nothing. **Smooth** (docs/STYLE.md): a step slides the next one in as the last slides out, both fading, never one over the other.
##
##     picker.registry = registry
##     picker.offer(wizards, own_seat)
##     picker.step_by(1)
##     picker.advance(delta)      # each frame
##     events.wizard_pick_requested.emit(seat, picker.choice())

const RegistryScript := preload("res://core/registry/registry.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const MeterLineScript := preload("res://hud/widgets/meter_line.gd")

const NONE: int = -1
const SIZE: Vector2 = Vector2(132.0, 56.0)
## Seconds a step takes to slide, and how far the two go.
const SLIDE_SECONDS: float = 0.16
const SLIDE: float = SIZE.x
const TILE: float = 20.0
const TILE_GAP: float = 4.0
const DOWN_TEXT: String = "DOWN"

## Finds the staffs' looks by id (null: empty tiles).
var registry: RegistryScript = null
var _wizards: Array[KeptWizard] = []
var _at: int = NONE
## The one sliding out, the way it goes (-1 or 1) and how far the slide is (1: done).
var _was: KeptWizard = null
var _was_at: int = NONE
var _way: int = 1
var _slide: float = 1.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## It opens anew: nothing of the last choice is left.
func forget() -> void:
	_wizards = []
	_at = NONE
	_was = null
	_slide = 1.0


## `wizards` may be had now, by seat (null: not that one); the first shown is `first`'s where it may be had.
func offer(wizards: Array[KeptWizard], first: int = NONE) -> void:
	var was: int = _at
	var held: KeptWizard = shown()
	_wizards = wizards
	if shown() == null:
		var next: int = first if _is_free(first) else _next(was, 1)
		if was != NONE and next != NONE:
			_slide_to(next, 1, held)
		else:
			_at = next
	queue_redraw()


## The wizard shown (null: none).
func shown() -> KeptWizard:
	return _wizards[_at] if _is_free(_at) else null


## Its seat (NONE: none to be had).
func choice() -> int:
	return _at if _is_free(_at) else NONE


## How many may be had, and which of them is shown (from 1).
func count() -> int:
	return _wizards.filter(func(wizard: KeptWizard) -> bool: return wizard != null).size()


func place() -> int:
	return range(_at + 1).filter(_is_free).size()


## The next one (`way` 1) or the one before (-1), round and round. False with no other.
func step_by(way: int) -> bool:
	var next: int = _next(_at, way)
	if next == NONE or next == _at:
		return false
	_slide_to(next, way, shown())
	return true


func advance(delta: float) -> void:
	if _slide < 1.0:
		_slide = minf(1.0, _slide + delta / SLIDE_SECONDS)
		queue_redraw()


func is_sliding() -> bool:
	return _slide < 1.0


func _is_free(at: int) -> bool:
	return at >= 0 and at < _wizards.size() and _wizards[at] != null


func _next(from: int, way: int) -> int:
	var many: int = _wizards.size()
	for step in range(1, many + 1):
		var at: int = posmod(from + way * step, many)
		if _is_free(at):
			return at
	return NONE


func _slide_to(next: int, way: int, held: KeptWizard) -> void:
	_was = held
	_was_at = _at
	_at = next
	_way = way
	_slide = 0.0
	queue_redraw()


func _draw() -> void:
	var share: float = _slide * _slide * (3.0 - 2.0 * _slide)
	if _slide < 1.0 and _was != null:
		_draw_wizard(_was, _was_at, -share * SLIDE * _way, 1.0 - share)
	if shown() != null:
		_draw_wizard(shown(), _at, (1.0 - share) * SLIDE * _way, share)


## `wizard` of seat `seat`, `across` pixels off its place, at `alpha`.
func _draw_wizard(wizard: KeptWizard, seat: int, across: float, alpha: float) -> void:
	draw_set_transform(Vector2(across, 0.0))
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	draw_rect(Rect2(0.0, 0.0, size.x, HudArt.ACCENT), Color(ramp[HudArt.LIGHT], alpha))
	HudArt.seat_pips(self, Vector2(2.0, 6.0), seat, Color(ramp[HudArt.LIGHT], alpha))
	var word: int = UiText.size_of(UiText.Role.BODY)
	_say("Wizard %d" % (seat + 1), Vector2(20.0, 12.0), word, Color(HudArt.TEXT, alpha), HORIZONTAL_ALIGNMENT_LEFT)
	_draw_staffs(wizard, seat, alpha)
	var most: float = maxf(wizard.max_health, 1.0)
	var line := Rect2(2.0, size.y - 9.0, size.x - 48.0, 5.0)
	HudArt.meter(self, line, 0.0 if wizard.down else wizard.health / most, Color(MeterLineScript.HEALTH_COLOR, alpha), Color(MeterLineScript.HEALTH_SHADE, alpha), Color(HudArt.OUTLINE, alpha))
	_say(DOWN_TEXT if wizard.down else "%d/%d" % [ceili(wizard.health), ceili(most)], Vector2(size.x - 44.0, size.y - 3.0), word, Color(HudArt.TEXT, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 42.0)
	draw_set_transform(Vector2.ZERO)


## Its staffs, those in its hands first, a tile each.
func _draw_staffs(wizard: KeptWizard, seat: int, alpha: float) -> void:
	var order: Array[int] = []
	for number: int in wizard.hands:
		order.append(number)
	for staff: ItemStack in wizard.staffs:
		if not order.has(staff.number):
			order.append(staff.number)
	var x: float = 2.0
	for number: int in order:
		for staff: ItemStack in wizard.staffs:
			if staff.number != number or x + TILE > size.x:
				continue
			var tile := Rect2(x, 18.0, TILE, TILE)
			HudArt.flat_tile(self, tile, Color(HudArt.TILE_FILL, HudArt.TILE_FILL.a * alpha))
			var base: StaffBase = ItemKinds.content(ItemKinds.STAFF, staff.id, registry) as StaffBase if registry != null else null
			if base != null:
				StaffHeadScript.draw(self, base.still_head(), tile.grow(-2.0), seat, alpha)
			x += TILE + TILE_GAP


func _say(text: String, at: Vector2, font_size: int, color: Color, align: HorizontalAlignment, wide: float = -1.0) -> void:
	draw_string(UiText.font(), at, text, align, wide, font_size, color)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()
