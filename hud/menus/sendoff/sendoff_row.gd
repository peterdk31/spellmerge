extends Control
## One staff in a seat's Sendoff menu and in its rack's (hud/menus/sendoff, hud/menus/rack; docs/milestones/kept-staffs.md): its
## head, its name and its numbers, its damage at their right (what never grows), and over that a word of its own (the view's
## `note`, in the player colour `note_ramp`). A unique one has a gold stone before its name. A flat tile (HUD redesign H5a), in the thin face, as tall as the text
## size wants; its focus and A are the menu's.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const NAME_ROLE: UiText.Role = UiText.Role.BODY
const NUMBERS_ROLE: UiText.Role = UiText.Role.LABEL
const WIDTH: float = 200.0
const HEIGHT: float = 22.0
const ICON: float = 16.0
const PAD: float = 3.0
## Half the height of a unique staff's stone.
const STONE: float = 2.5

## The staff shown (empty: none), and the player ramp of its head.
var view: Dictionary = {}
var ramp: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()


static func row_height() -> float:
	var font: Font = UiText.font()
	var words: float = ceilf(font.get_height(UiText.size_of(NAME_ROLE))) + ceilf(font.get_height(UiText.size_of(NUMBERS_ROLE)))
	return maxf(HEIGHT, words + PAD * 2.0)


func _fit() -> void:
	custom_minimum_size = Vector2(WIDTH, row_height())
	size = custom_minimum_size


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_fit()
		queue_redraw()


## Show the staff `next`; an empty one hides the row.
func show_staff(next: Dictionary, next_ramp: int) -> void:
	view = next
	ramp = next_ramp
	visible = not view.is_empty()
	queue_redraw()


func words() -> String:
	return String(view.get("name", ""))


func note_words() -> String:
	return String(view.get("note", ""))


## What decides whether to keep it: its slots, mana and recharge.
func numbers_words() -> String:
	var numbers: StaffNumbers = view.get("numbers") as StaffNumbers
	return ", ".join(numbers.lines().slice(0, 2)) if numbers != null else ""


## Its damage, said at 100% too: the number that decides what to keep.
func damage_words() -> String:
	var numbers: StaffNumbers = view.get("numbers") as StaffNumbers
	return numbers.words_of(&"damage_mult") if numbers != null else ""


func is_unique() -> bool:
	var staff: StaffBase = view.get("staff") as StaffBase
	return staff != null and staff.unique


func _draw() -> void:
	if view.is_empty():
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	var staff: StaffBase = view.get("staff") as StaffBase
	if staff != null:
		StaffHeadScript.draw(self, staff.still_head(), Rect2(PAD, floorf((size.y - ICON) * 0.5), ICON, ICON), ramp)
	var font: Font = UiText.font()
	var name_size: int = UiText.size_of(NAME_ROLE)
	var numbers_size: int = UiText.size_of(NUMBERS_ROLE)
	var x: float = PAD * 2.0 + ICON
	var name_height: float = ceilf(font.get_height(name_size))
	var top: float = floorf((size.y - name_height - ceilf(font.get_height(numbers_size))) * 0.5)
	var note: String = note_words()
	var note_width: float = ceilf(font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, numbers_size).x) + PAD if note != "" else 0.0
	if note != "":
		var light: Color = HudArt.player_ramp(int(view.get("note_ramp", ramp)))[HudArt.LIGHT]
		draw_string(font, Vector2(size.x - note_width, top + font.get_ascent(name_size)).round(), note, HORIZONTAL_ALIGNMENT_LEFT, note_width, numbers_size, light)
	var name_x: float = x
	if is_unique():
		var middle := Vector2(x + STONE, top + roundf(name_height * 0.5))
		draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -STONE), middle + Vector2(STONE, 0), middle + Vector2(0, STONE), middle + Vector2(-STONE, 0)]), HudArt.GOLD)
		name_x += STONE * 2.0 + PAD
	draw_string(font, Vector2(name_x, top + font.get_ascent(name_size)).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - name_x - PAD - note_width, name_size, HudArt.TEXT)
	var line: float = top + name_height + font.get_ascent(numbers_size)
	var damage: String = damage_words()
	var damage_width: float = ceilf(font.get_string_size(damage, HORIZONTAL_ALIGNMENT_LEFT, -1, numbers_size).x) + PAD
	draw_string(font, Vector2(size.x - damage_width, line).round(), damage, HORIZONTAL_ALIGNMENT_LEFT, -1, numbers_size, HudArt.GOLD)
	draw_string(font, Vector2(x, line).round(), numbers_words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD - damage_width, numbers_size, HudArt.TEXT_MUTED)
