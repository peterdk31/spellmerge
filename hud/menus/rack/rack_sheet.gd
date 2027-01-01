extends RefCounted
## What a seat's rack menu lists of one staff (kept staffs KS6, docs/milestones/kept-staffs.md, "Growing a staff"): taking
## it along, each number Heartwood grows with its next rung and price (`StaffUpgrades`), and undoing it all. Plain views
## for `rack_row.gd`, each with its `key` and its `word` (what A does); made as the menu fills.

const NONE: int = -1
const TAKE: StringName = &"take"

const TAKE_TITLE: String = "Take it along"
const TAKE_DETAIL: String = "Into the next run"
const BACK_TITLE: String = "Hang it back"
const BACK_DETAIL: String = "You take it along"
const THEIRS_TITLE: String = "Player %d takes it along"
const GROW_DETAIL: String = "%s > %s"
const TOP_NOTE: String = "Highest"
const UNDO_TITLE: String = "As it was found"
const UNDO_DETAIL: String = "Gives back all its Heartwood"
const DAMAGE_TEXT: String = "%s, as it was found"
const FIXED_TEXT: String = "Its numbers never change"
const TAKE_WORD: String = "Take along"
const BACK_WORD: String = "Hang back"
const TAKEN_WORD: String = "Taken"
const GROW_WORD: String = "Grow"
const UNDO_WORD: String = "Undo"


## The rows of `staff`, which seat `taker` takes along (NONE: nobody), for the seat `seat` with `heartwood` to spend.
static func rows_of(staff: KeptStaff, taker: int, seat: int, heartwood: int, upgrades: StaffUpgrades, fixed: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = [_take_row(taker, seat)]
	if fixed or upgrades == null:
		return rows
	for ladder: StaffLadder in upgrades.ladders:
		rows.append(_grow_row(staff, ladder, heartwood))
	if staff.spent > 0:
		rows.append({"key": UngrowRow.ID, "title": UNDO_TITLE, "detail": UNDO_DETAIL, "price": staff.spent, "short": false, "back": true, "word": UNDO_WORD})
	return rows


static func _take_row(taker: int, seat: int) -> Dictionary:
	if taker == NONE:
		return {"key": TAKE, "title": TAKE_TITLE, "detail": TAKE_DETAIL, "word": TAKE_WORD}
	if taker == seat:
		return {"key": TAKE, "title": BACK_TITLE, "detail": BACK_DETAIL, "word": BACK_WORD}
	return {"key": TAKE, "title": THEIRS_TITLE % (taker + 1), "detail": "", "word": TAKEN_WORD}


static func _grow_row(staff: KeptStaff, ladder: StaffLadder, heartwood: int) -> Dictionary:
	var now: float = staff.numbers.value_of(ladder.field)
	var rung: int = ladder.next_after(now)
	var row: Dictionary = {"key": StringName("grow_%s" % ladder.field), "title": ladder.title, "detail": said(ladder.field, now), "word": GROW_WORD}
	if rung < 0:
		row["note"] = TOP_NOTE
		return row
	row.merge({"detail": GROW_DETAIL % [said(ladder.field, now), said(ladder.field, ladder.rungs[rung])], "price": ladder.prices[rung], "short": ladder.prices[rung] > heartwood}, true)
	return row


## A number as its row says it: "16", "0.25s".
static func said(field: StringName, value: float) -> String:
	return StaffNumbers.short(value) + ("s" if field == &"cooldown" else "")


## Under the staff's name: what of it stays.
static func head_of(staff: KeptStaff, fixed: bool) -> String:
	return FIXED_TEXT if fixed else DAMAGE_TEXT % staff.numbers.words_of(&"damage_mult")
