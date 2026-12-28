extends Control
## The boss bars (boss plan OB16, docs/milestones/boss-old-broom.md, "HUD: the boss bar and the
## entrance"; the owner, 2026-12-09: "When multiple enemies with health bars are in the same arena,
## multiple health bars should show."): a bar for everyone for each body in play that shows one, its
## name, its health and its phases, stacked one under another in one docked panel. It shows what the
## bus says and nothing else: `boss_shown` (a boss entered play) and `bar_shown` (a foe that shows a
## bar, `EnemyBase.shows_bar`: a burst's pieces), `boss_health_changed` and `boss_hidden` (it died or
## left); in play each body's own `boss_hidden` takes its bar away as its body leaves, and the panels
## clear them all with the rest (`clear`: a run starting or ending, the main menu). Display only: it
## takes no input.
##
## **Docked** (HUD redesign H3, the owner's B "Dock" of 2026-12-07): it hangs from the screen's top
## edge at the middle, a glass panel open on top (`HudArt.glass`, `GLASS_CORNER`) with the boss colour
## along that edge, as the corner panels are docked in theirs. A row a bar, in the order they were
## shown, in the thin face (`UiText`, so it follows the Text size setting): a small label on the left
## ("BOSS" for a boss), the name in the middle at the sub-title size, its health in percent on the
## right; under them the health bar (`HudArt.gapped_meter` on the Fire ramp) broken by a gap at each
## phase's mark (a shape, so a phase is never told by colour alone), and under that the thin stagger
## line. Past MOST_ROWS rows, the rest are folded into thin bars of their health alone, a row each,
## so many foes stay readable and the panel stays short.
##
## **Smooth** (docs/STYLE.md, "Smooth"): a bar never pops. A row comes in over FADE_IN, fading in as its
## height grows, and goes over FADE_OUT the same way back, the panel growing and shrinking with it;
## its health and stagger ease to what was told. A body with an intro (`boss_shown`'s `has_intro`,
## docs/milestones/boss-intro.md, rule 5) is kept but not shown until it is released (`release`: its
## intro closed, or none opened for it; the panels' `BossIntroWait` says when). Its health is followed
## meanwhile, so it shows the right share as it comes.
##
## **See-through over a boss** (a tall boss's head reaches the screen's top edge): while a body with a bar is
## drawn behind the panel (`boss_drawn`), its glass, its tracks and its fills fade back over CLEARS seconds and
## its words get an outline, so both the boss and the bar are read; clear of it, the panel comes back.
##
## **A health that waits** (`boss_health_waits`, `EnemyPhase.health_waits`): while a boss makes its big attack its health
## stands at a mark; the bar cools to grey and a post stands at its end, so nobody thinks the harm is lost by mistake.
##
## Under each health bar, a thin stagger line (the owner's decision of 2026-12-07,
## gameplay/combat/README.md, "Stagger"): the body's meter in Gold as `stagger_changed` tells it, with a
## notch where its next wind-up breaks. A full meter dazes it (its daze is drawn on its body,
## `StaggerBars`).

## **What a boss resists and is weak to** (docs/milestones/resistances.md; the owner, 2026-12-28: "Only once you've found
## out"): after its name, a sign an element (`ElementSigns`: a flame, a snowflake, a bolt) and beside it a shield it resists
## it with (two from 0.5) or the arrows of a weak spot. A sign comes in, growing and fading in over SIGN_IN, with the first
## hit of the fight that shows it (`boss_element_struck`); those found before stand there from the start (`signs_known`,
## the save's; found earlier in the run, `_found`). An element it neither resists nor is weak to has none.

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const WardMarks := preload("res://hud/widgets/ward_marks.gd")

## The panel's width in layout pixels: it fits between the top corner panels at 640x360.
const WIDTH: float = 260.0
## Room inside the glass: on the sides, over the words and under the stagger line.
const PAD_SIDE: float = 7.0
const PAD_TOP: float = 3.0
const PAD_BOTTOM: float = 3.0
## The health bar's height, the gaps over and under it, and the stagger line's height.
const BAR_HEIGHT: float = 4.0
const BAR_GAP: float = 2.0
const STAGGER_GAP: float = 1.0
const STAGGER_HEIGHT: float = 2.0
## How far the stagger line's notch stands out above and below the line, and its colour.
const MARK_OUT: float = 1.0
const MARK_COLOR: Color = Color(0.96, 0.92, 0.85, 1.0)
## The boss colour along the top edge, the bar's track, a boss's label.
const BAND: Color = Color("#ffa23c")
const TRACK: Color = Color("#2b2840")
const LABEL_TEXT: String = "BOSS"
## Seconds a row fades in (and grows) and fades out (and shrinks).
const FADE_IN: float = 0.3
const FADE_OUT: float = 0.4
## The stagger line's colours, and how fast it and the health ease (a share of the way a second).
const STAGGER_COLOR: Color = Color("f2c230")
const STAGGER_SHADE: Color = Color("a8781f")
const STAGGER_RATE: float = 12.0
const HEALTH_RATE: float = 12.0
## While a body's health waits at a mark: its bar's colours, the post at its end (its width, and how far it stands out)
## and the seconds it takes to show.
const WAIT_COLOR: Color = Color("9aa3c7")
const WAIT_SHADE: Color = Color("5d6590")
const WAIT_POST: Vector2 = Vector2(2.0, 2.0)
const WAIT_FADE: float = 0.3
## The most rows drawn whole; the rest are folded into thin bars, FOLDED_HEIGHT a row.
const MOST_ROWS: int = 4
## What is left of the glass and the tracks, and of the fills, over a boss; the seconds it takes; and how much
## further off a boss must be for the panel to come back (layout pixels, so it never flickers).
const CLEAR_GLASS: float = 0.35
const CLEAR_FILL: float = 0.7
const CLEARS: float = 0.25
const CLEAR_OF: float = 6.0
const WORDS_EDGE: int = 3
const FOLDED_HEIGHT: float = BAR_HEIGHT + 2.0 * STAGGER_GAP
## The signs after the name: the gap before them, after one's element and after one, the seconds one takes to come in,
## and the colours of a shield and of a weak spot's arrows.
const SIGN_START: float = 7.0
const SIGN_GAP: float = 1.0
const SIGNS_APART: float = 4.0
const SIGN_IN: float = 0.35
const SHIELD_COLOR: Color = Color("b8bdd9")
const WEAK_COLOR: Color = Color("ffd959")
## The room kept between the signs and the percentage.
const NUMBER_ROOM: float = 5.0
## A line between two whole rows.
const DIVIDER: Color = Color(1.0, 1.0, 1.0, 0.08)


## One bar: what was told of its body, and how it is drawn now.
class Row:
	var actor: int = -1
	var name: String = ""
	var label: String = ""
	var marks: PackedFloat32Array = PackedFloat32Array()
	var health: float = 1.0
	var most: float = 1.0
	## How far it has come in (0 to 1), and whether it is going.
	var shown: float = 0.0
	var leaving: bool = false
	## How far it is folded into a thin bar (0 whole, 1 folded: past MOST_ROWS), easing between.
	var fold: float = 0.0
	var held: bool = false
	## The health share drawn (eased toward the told one; below 0 until first drawn).
	var drawn: float = -1.0
	## Its health waits at a mark (`boss_health_waits`), and how far the bar shows it (0 to 1, easing).
	var waits: bool = false
	var waits_shown: float = 0.0
	## The stagger meter told (share, mark share, dazed 0 or 1) and the share and notch drawn.
	var stagger: Vector3 = Vector3(0.0, 1.0, 0.0)
	var stagger_drawn: Vector2 = Vector2(0.0, 1.0)
	## Where its body is drawn, as shares of the screen (`boss_drawn`; empty: nowhere).
	var body: Rect2 = Rect2()
	## Its enemy's id, what it resists of each element (`boss_elements_told`), which of its signs are found (bits), and
	## how far each has come in (0 to 1), by `ActorStats.ELEMENTS`' place.
	var foe: StringName = &""
	var resists: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var found: int = 0
	var signs: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])

	func share() -> float:
		return clampf(health / most, 0.0, 1.0) if most > 0.0 else 0.0

	func percent() -> String:
		return "%d%%" % ceili(share() * 100.0 - 0.0001)


## The bars, in the order they were shown (those going stay until faded out).
var _rows: Array[Row] = []
## Whether a boss is behind the panel, and how see-through it is for it (0 to 1).
var _over: bool = false
var _clear: float = 0.0
## Which signs of an enemy the save knows (`func(foe: StringName) -> int`, bits; the panels hand the save keeper's), and
## those found since the bars were last cleared (a boss that comes back keeps them, save or no).
var signs_known: Callable = Callable()
var _found: Dictionary[StringName, int] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func _notification(what: int) -> void:
	# The text size changed: the words' row grows, and the panel with it.
	if what == NOTIFICATION_THEME_CHANGED:
		_resize()


func _get_minimum_size() -> Vector2:
	var height: float = 0.0
	var pad: float = 0.0
	for row: Row in _rows:
		if row.held:
			continue
		height += lerpf(_row_height(), FOLDED_HEIGHT, row.fold) * _eased(row.shown)
		# The folded bars' bottom pad comes and goes with them.
		pad = maxf(pad, row.fold * _eased(row.shown))
	return Vector2(WIDTH, ceilf(height + PAD_BOTTOM * pad))


## One whole row's height: its words, its bar, its stagger line and its notches, and its pads.
func _row_height() -> float:
	return _bar_top() + BAR_HEIGHT + STAGGER_GAP + STAGGER_HEIGHT + MARK_OUT + PAD_BOTTOM


## The health bar's top in a row, under the words' row (layout pixels).
func _bar_top() -> float:
	return PAD_TOP + ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.SUB))) + BAR_GAP


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.boss_shown, show_boss)
		ViewLater.hear(events.bar_shown, show_bar)
		ViewLater.hear(events.stagger_changed, set_stagger)
		ViewLater.hear(events.boss_health_changed, set_health)
		ViewLater.hear(events.boss_health_waits, set_waits)
		ViewLater.hear(events.boss_hidden, hide_boss)
		ViewLater.hear(events.boss_elements_told, set_elements)
		ViewLater.hear(events.boss_element_struck, find_sign)
		ViewLater.hear(events.boss_drawn, set_body)


## The boss `actor` entered play (`boss_shown`); with an intro it is held until `release`.
func show_boss(actor: int, boss_name: String, _lore: String, marks: PackedFloat32Array, has_intro: bool = false) -> void:
	_show(actor, boss_name, LABEL_TEXT, marks, has_intro)


## The foe `actor` that shows a bar entered play (`bar_shown`): a bar with no label.
func show_bar(actor: int, bar_name: String, marks: PackedFloat32Array) -> void:
	_show(actor, bar_name, "", marks, false)


func _show(actor: int, bar_name: String, label: String, marks: PackedFloat32Array, held: bool) -> void:
	var row: Row = _row_of(actor)
	if row == null:
		row = Row.new()
		row.actor = actor
		row.held = held
		_rows.append(row)
		# A row past the whole ones comes in folded, never folding as it comes.
		row.fold = _fold_goal(row)
	elif row.leaving:
		# Back while it was going (its body came back): it comes in again from where it was.
		row.leaving = false
		row.body = Rect2()
	row.name = bar_name
	row.label = label
	row.marks = marks.duplicate()
	_resize()


## The body `actor` of the enemy `foe` resists `resists` (`boss_elements_told`): the signs known already stand there.
func set_elements(actor: int, foe: StringName, resists: PackedFloat32Array) -> void:
	var row: Row = _row_of(actor)
	if row == null or resists.size() != ActorStats.ELEMENTS.size():
		return
	if row.foe != foe:
		# The id is another's now, its row not yet gone.
		row.found = 0
		row.signs.fill(0.0)
	row.foe = foe
	row.resists = resists.duplicate()
	row.found |= _found.get(foe, 0) | (int(signs_known.call(foe)) if signs_known.is_valid() else 0)
	for at in row.signs.size():
		if _shows_sign(row, at):
			row.signs[at] = 1.0
	queue_redraw()


## A hit showed what the body `actor` resists or is weak to of `element` (`boss_element_struck`): its sign comes in.
func find_sign(actor: int, foe: StringName, element: StringName) -> void:
	var bit: int = 1 << ActorStats.ELEMENTS.find(element)
	_found[foe] = _found.get(foe, 0) | bit
	var row: Row = _row_of(actor)
	if row != null:
		row.found |= bit


## Whether `row` shows its sign of the element at `at`.
static func _shows_sign(row: Row, at: int) -> bool:
	return row.found & (1 << at) != 0 and row.resists[at] != 0.0


## How far each sign on bar `actor` has come in, by `ActorStats.ELEMENTS`' place (for tests and screenshots).
func signs_of(actor: int) -> PackedFloat32Array:
	var row: Row = _row_of(actor)
	return row.signs.duplicate() if row != null else PackedFloat32Array()


## The body `actor` has `health` of `max_health` (`boss_health_changed`); a body not shown is ignored.
func set_health(actor: int, health: float, max_health: float) -> void:
	var row: Row = _row_of(actor)
	if row == null or row.leaving:
		return
	row.health = health
	row.most = max_health
	queue_redraw()


## The health of the body `actor` waits at a mark (`boss_health_waits`), or goes on.
func set_waits(actor: int, waits: bool) -> void:
	var row: Row = _row_of(actor)
	if row != null:
		row.waits = waits


## How far the first bar shows that its health waits (0 to 1; for tests and screenshots).
func shown_wait() -> float:
	var row: Row = _first()
	return row.waits_shown if row != null else 0.0


## The stagger meter of the actor `actor` (`stagger_changed`): kept for a body that shows a bar.
func set_stagger(actor: int, share: float, mark_share: float, dazed: bool) -> void:
	var row: Row = _row_of(actor)
	if row != null and not row.leaving:
		row.stagger = Vector3(share, mark_share, 1.0 if dazed else 0.0)


## The body `actor` is drawn in `box` of the screen (`boss_drawn`, shares of it).
func set_body(actor: int, box: Rect2) -> void:
	var row: Row = _row_of(actor)
	if row != null:
		row.body = box


## How see-through the panel is for a boss behind it (0: whole, 1: all it goes; for tests and screenshots).
func clearness() -> float:
	return _clear


## True while a body with a bar is drawn behind the panel (once it is, till it is CLEAR_OF off).
func _is_over_one() -> bool:
	var screen: Vector2 = get_parent_area_size()
	var mine: Rect2 = Rect2(position, size).grow(CLEAR_OF if _over else 0.0)
	for row: Row in _rows:
		if not row.held and row.body.has_area() and mine.intersects(Rect2(row.body.position * screen, row.body.size * screen)):
			return true
	return false


## The stagger line's share and notch drawn now for the first bar (for tests and screenshots).
func shown_stagger() -> Vector2:
	var row: Row = _first()
	return row.stagger_drawn if row != null else Vector2(0.0, 1.0)


## The boss `actor`'s intro is over (or none opened): its bar comes in.
func release(actor: int, _played: bool = true) -> void:
	var row: Row = _row_of(actor)
	if row == null or not row.held:
		return
	row.held = false
	row.shown = 0.0
	_resize()


## Move the rows' fades, health bars and stagger lines on by `delta` seconds (the HUD's frame).
func step(delta: float) -> void:
	if _rows.is_empty():
		_over = false
		_clear = 0.0
		return
	var changed: bool = false
	_over = _is_over_one()
	var clears: float = 1.0 if _over else 0.0
	if _clear != clears:
		_clear = move_toward(_clear, clears, delta / CLEARS)
		queue_redraw()
	for at in range(_rows.size() - 1, -1, -1):
		var row: Row = _rows[at]
		if row.held:
			continue
		if row.leaving:
			row.shown = maxf(row.shown - delta / FADE_OUT, 0.0)
			changed = true
			if row.shown <= 0.0:
				_rows.remove_at(at)
			continue
		if row.shown < 1.0:
			row.shown = minf(row.shown + delta / FADE_IN, 1.0)
			changed = true
		var goal: float = _fold_goal(row)
		if row.fold != goal:
			row.fold = move_toward(row.fold, goal, delta / FADE_IN)
			changed = true
		changed = _ease(row, delta) or changed
	if changed:
		_resize()


## Row `row`'s health and stagger eased toward what was told (a row first drawn starts where it
## stands); true if anything moved.
func _ease(row: Row, delta: float) -> bool:
	var moved: bool = false
	var share: float = row.share()
	if row.drawn < 0.0:
		row.drawn = share
		moved = true
	elif not is_equal_approx(row.drawn, share):
		row.drawn = lerpf(row.drawn, share, minf(delta * HEALTH_RATE, 1.0))
		if absf(row.drawn - share) < 0.002:
			row.drawn = share
		moved = true
	var waits: float = 1.0 if row.waits else 0.0
	if row.waits_shown != waits:
		row.waits_shown = move_toward(row.waits_shown, waits, delta / WAIT_FADE)
		moved = true
	for at in row.signs.size():
		if row.signs[at] < 1.0 and _shows_sign(row, at):
			row.signs[at] = minf(row.signs[at] + delta / SIGN_IN, 1.0)
			moved = true
	var goal := Vector2(row.stagger.x, row.stagger.y)
	if not row.stagger_drawn.is_equal_approx(goal):
		row.stagger_drawn = row.stagger_drawn.lerp(goal, minf(delta * STAGGER_RATE, 1.0))
		if row.stagger_drawn.distance_to(goal) < 0.002:
			row.stagger_drawn = goal
		moved = true
	return moved


## Whether row `row` should be whole (0) or folded (1): folded when MOST_ROWS rows shown and staying
## come before it (a row going keeps its place while it fades, so nothing folds or unfolds at once).
func _fold_goal(row: Row) -> float:
	var before: int = 0
	for other: Row in _rows:
		if other == row:
			break
		if not other.held and not other.leaving:
			before += 1
	return 1.0 if before >= MOST_ROWS else 0.0


## True while the boss `actor` is kept but not shown (its intro is not over).
func is_held(actor: int) -> bool:
	var row: Row = _row_of(actor)
	return row != null and row.held


## The body `actor` is out of play (`boss_hidden`): its bar fades out (a held one goes at once).
func hide_boss(actor: int) -> void:
	var row: Row = _row_of(actor)
	if row == null:
		return
	if row.held:
		_rows.erase(row)
	else:
		row.leaving = true
	_resize()


## No bar (a run starts or ends): every one goes at once.
func clear() -> void:
	_rows.clear()
	_found.clear()
	_over = false
	_clear = 0.0
	_resize()


## The actor id of the first bar shown (not held, not going), or -1 for none.
func shown_boss() -> int:
	var row: Row = _first()
	return row.actor if row != null else -1


## The actor ids of every bar shown (not held, not going), in their order.
func shown_bosses() -> PackedInt32Array:
	var found := PackedInt32Array()
	for row: Row in _rows:
		if not row.held and not row.leaving:
			found.append(row.actor)
	return found


## How far bar `actor` has come in (0 to 1; 0 for none): it fades and grows with it.
func shown_amount(actor: int) -> float:
	var row: Row = _row_of(actor)
	return row.shown if row != null and not row.held else 0.0


## The name of bar `actor` ("" for none).
func name_of(actor: int) -> String:
	var row: Row = _row_of(actor)
	return row.name if row != null else ""


## The share of its most health bar `actor` shows (0 for none).
func share_of(actor: int) -> float:
	var row: Row = _row_of(actor)
	return row.share() if row != null else 0.0


## How many rows are drawn whole, or mostly (the rest are folded, MOST_ROWS).
func whole_rows() -> int:
	var count: int = 0
	for row: Row in _rows:
		if not row.held and row.fold < 0.5:
			count += 1
	return count


## The share of its most health the first bar's body has (0 to 1; 0 for none).
func shown_share() -> float:
	var row: Row = _first()
	return row.share() if row != null else 0.0


## The share the first bar draws now, easing toward `shown_share` (for tests and screenshots).
func drawn_share() -> float:
	var row: Row = _first()
	return maxf(row.drawn, 0.0) if row != null else 0.0


## The percentage written beside the first bar's name ("" while none shows).
func shown_percent() -> String:
	var row: Row = _first()
	return row.percent() if row != null else ""


## The first bar's name.
func shown_name() -> String:
	var row: Row = _first()
	return row.name if row != null else ""


## The first bar's marks.
func shown_marks() -> PackedFloat32Array:
	var row: Row = _first()
	return row.marks if row != null else PackedFloat32Array()


## True when the first bar has `mark` (a share) behind it: its gap lies in the bar's empty track, where
## it shows faint (a phase ahead breaks the bright fill).
func is_passed(mark: float) -> bool:
	var row: Row = _first()
	return row != null and row.share() <= mark


func _first() -> Row:
	for row: Row in _rows:
		if not row.held and not row.leaving:
			return row
	return null


func _row_of(actor: int) -> Row:
	for row: Row in _rows:
		if row.actor == actor:
			return row
	return null


func _drawn_count() -> int:
	var count: int = 0
	for row: Row in _rows:
		if not row.held:
			count += 1
	return count


## The panel takes its rows' height now (it grows and shrinks with them), shown while any row is.
func _resize() -> void:
	visible = _drawn_count() > 0
	update_minimum_size()
	reset_size()
	queue_redraw()


## A row's height and fade as it comes in or goes: eased, so it starts and ends softly.
static func _eased(shown: float) -> float:
	return smoothstep(0.0, 1.0, shown)


## The glass hanging from the top edge, the boss colour along it; then each row, top down: its bars
## (shapes), then its words (the README, "Draw calls and glyphs").
func _draw() -> void:
	if not visible:
		return
	var glass: float = _left(CLEAR_GLASS)
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_CORNER, HudArt.OPEN_TOP, Color(0.0, 0.0, 0.0, 0.0), 0.0, glass)
	draw_rect(Rect2(0.0, 0.0, size.x, HudArt.OWNER_BAND), _faded(BAND, glass))
	var fill: float = _left(CLEAR_FILL)
	var y: float = 0.0
	var first: bool = true
	for row: Row in _rows:
		if row.held:
			continue
		var eased: float = _eased(row.shown)
		var whole: float = eased * (1.0 - row.fold)
		if whole > 0.0:
			if not first:
				draw_rect(Rect2(PAD_SIDE, y, size.x - 2.0 * PAD_SIDE, 1.0), _faded(DIVIDER, whole))
			_draw_row(row, y, whole)
		var folded: float = eased * row.fold
		if folded > 0.0:
			var bar := Rect2(PAD_SIDE, y + STAGGER_GAP, size.x - 2.0 * PAD_SIDE, BAR_HEIGHT * folded)
			HudArt.meter(self, bar, maxf(row.drawn, 0.0), _faded(HudArt.FIRE[HudArt.BASE], folded * fill), _faded(HudArt.FIRE[HudArt.SHADOW], folded * fill), _faded(TRACK, folded * glass))
		y += lerpf(_row_height(), FOLDED_HEIGHT, row.fold) * eased
		first = false


## A whole row at `top`, faded and squeezed to `eased` of its height as it comes or goes.
func _draw_row(row: Row, top: float, eased: float) -> void:
	var squeeze: float = eased
	var fill: float = eased * _left(CLEAR_FILL)
	var track: Color = _faded(TRACK, eased * _left(CLEAR_GLASS))
	var bar_top: float = top + _bar_top() * squeeze
	var bar := Rect2(PAD_SIDE, bar_top, size.x - 2.0 * PAD_SIDE, BAR_HEIGHT * squeeze)
	var wait: float = _eased(row.waits_shown)
	HudArt.gapped_meter(self, bar, maxf(row.drawn, 0.0), _faded(HudArt.FIRE[HudArt.BASE].lerp(WAIT_COLOR, wait), fill), _faded(HudArt.FIRE[HudArt.SHADOW].lerp(WAIT_SHADE, wait), fill), row.marks, track)
	if wait > 0.0:
		# A post at the bar's end, standing out over and under it: it goes no farther now.
		var post: float = bar.position.x + clampf(roundf(bar.size.x * maxf(row.drawn, 0.0)), 0.0, bar.size.x - WAIT_POST.x)
		draw_rect(Rect2(post, bar.position.y - WAIT_POST.y * wait * squeeze, WAIT_POST.x, bar.size.y + 2.0 * WAIT_POST.y * wait * squeeze), _faded(MARK_COLOR, eased * wait))
	var line := Rect2(bar.position.x, bar.end.y + STAGGER_GAP * squeeze, bar.size.x, STAGGER_HEIGHT * squeeze)
	HudArt.meter(self, line, row.stagger_drawn.x, _faded(STAGGER_COLOR, fill), _faded(STAGGER_SHADE, fill), track)
	if row.stagger_drawn.y < 1.0:
		draw_rect(Rect2(line.position.x + roundf(line.size.x * row.stagger_drawn.y), line.position.y - MARK_OUT * squeeze, 1.0, line.size.y + 2.0 * MARK_OUT * squeeze), _faded(MARK_COLOR, eased))
	if eased < 0.5:
		# Words come in once there is room for them (and go before it closes), fading.
		return
	var words: float = (eased - 0.5) * 2.0
	var font: Font = UiText.font()
	var sub: int = UiText.size_of(UiText.Role.SUB)
	var baseline: float = top + PAD_TOP + font.get_ascent(sub) * squeeze
	var wide: float = font.get_string_size(row.name, HORIZONTAL_ALIGNMENT_LEFT, -1, sub).x
	if row.label != "":
		var label: int = UiText.size_of(UiText.Role.LABEL)
		_word(_snap(Vector2(PAD_SIDE, baseline)), row.label, label, _faded(HudArt.TEXT_DIM, words))
	var number: int = UiText.size_of(UiText.Role.NUMBER)
	var percent: String = row.percent()
	var number_wide: float = font.get_string_size(percent, HORIZONTAL_ALIGNMENT_LEFT, -1, number).x
	# The name in the middle; it gives way to its signs only where they would reach the percentage.
	var signs: float = _signs_wide(row)
	var left: float = minf((size.x - wide) * 0.5, size.x - PAD_SIDE - number_wide - NUMBER_ROOM - signs - wide)
	_word(_snap(Vector2(left, baseline)), row.name, sub, _faded(HudArt.TEXT, words))
	if signs > 0.0:
		_draw_signs(row, Vector2(left + wide, baseline), words)
	_word(_snap(Vector2(size.x - PAD_SIDE - number_wide, baseline)), percent, number, _faded(HudArt.TEXT, words))


## How wide the signs of `row` are now, the gap before them and all (each takes its room as it comes in).
static func _signs_wide(row: Row) -> float:
	var wide: float = 0.0
	for at in row.signs.size():
		wide += _sign_wide(row.resists[at]) * _eased(row.signs[at])
	return wide + (SIGN_START - SIGNS_APART) * _eased(_most(row.signs)) if wide > 0.0 else 0.0


## How wide the sign of a resistance of `share` is, with the gap after it.
static func _sign_wide(share: float) -> float:
	return float(ElementSigns.SIZE) + float(ElementSigns.marks_of(share)) * (SIGN_GAP + float(ElementSigns.MARK_WIDE)) + SIGNS_APART


static func _most(of: PackedFloat32Array) -> float:
	var most: float = 0.0
	for one: float in of:
		most = maxf(most, one)
	return most


## The signs of `row`, the first a gap after `from` (the name's end, on its baseline), at `alpha`: each grows from its
## middle and fades in as it comes.
func _draw_signs(row: Row, from: Vector2, alpha: float) -> void:
	var x: float = from.x + SIGN_START * _eased(_most(row.signs))
	for at in row.signs.size():
		var come: float = _eased(row.signs[at])
		if come <= 0.0:
			continue
		var share: float = row.resists[at]
		var high: float = float(ElementSigns.SIZE)
		var wide: float = _sign_wide(share) - SIGNS_APART
		var middle := Vector2(x + wide * 0.5 * come, from.y - high * 0.5)
		var top: Vector2 = _snap(middle - Vector2(wide, high) * 0.5) if come >= 1.0 else middle - Vector2(wide, high) * 0.5 * come
		var shades: PackedColorArray = WardMarks.shades_of(ActorStats.ELEMENTS[at])
		_draw_picture(ElementSigns.picture_of(ActorStats.ELEMENTS[at]), top, come, shades[1], shades[2], alpha * come)
		var mark: Color = WEAK_COLOR if share < 0.0 else SHIELD_COLOR
		for n in ElementSigns.marks_of(share):
			var beside: float = high + SIGN_GAP + float(n) * (SIGN_GAP + float(ElementSigns.MARK_WIDE))
			_draw_picture(ElementSigns.mark_of(share), top + Vector2(beside, 0.0) * come, come, mark, mark.darkened(0.45), alpha * come)
		x += _sign_wide(share) * come


## One of the signs' pictures with its top left at `top`, `px` layout pixels a pixel, outlined as the words are.
func _draw_picture(picture: PackedStringArray, top: Vector2, px: float, base: Color, light: Color, alpha: float) -> void:
	if _clear > 0.0:
		var edge: Color = _faded(HudArt.OUTLINE, alpha * _eased(_clear))
		for y in picture.size():
			for x in picture[y].length():
				if picture[y].unicode_at(x) != ElementSigns.NONE:
					draw_rect(Rect2(top + Vector2(float(x) - 1.0, float(y) - 1.0) * px, Vector2(3.0, 3.0) * px), edge)
	for y in picture.size():
		for x in picture[y].length():
			var c: int = picture[y].unicode_at(x)
			if c != ElementSigns.NONE:
				draw_rect(Rect2(top + Vector2(float(x), float(y)) * px, Vector2(px, px)), _faded(light if c == ElementSigns.LIGHT else base, alpha))


## One word at `at`, outlined as far as the panel is see-through.
func _word(at: Vector2, text: String, points: int, colour: Color) -> void:
	if _clear > 0.0:
		draw_string_outline(UiText.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, WORDS_EDGE, _faded(HudArt.OUTLINE, colour.a * _eased(_clear)))
	draw_string(UiText.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)


## What is left of a part that keeps `least` of itself over a boss, now.
func _left(least: float) -> float:
	return lerpf(1.0, least, _eased(_clear))


## `colour` at `share` of its alpha.
static func _faded(colour: Color, share: float) -> Color:
	return Color(colour.r, colour.g, colour.b, colour.a * share)


## `at` on the picture's pixels (half a layout pixel), where the thin face's strokes fall.
static func _snap(at: Vector2) -> Vector2:
	return (at / HudArt.A).round() * HudArt.A
