extends Node
## The codex keeper (meta progression MP12; docs/milestones/meta-progression.md, "The codex"): the
## view's side of the codex, beside the save keeper, which makes it (`save_keeper.gd`) and writes
## what it hands over. Nothing of it is in a run's state: no file is written in a step, nothing is
## hashed, nothing is read back by the simulation.
##
## - **What is seen:** the slot in play's seen ids and milestones reached, in memory (`take`, from the
##   save keeper as a slot is chosen; nothing at the main menu).
## - **What it hears**, after the steps: each reaction that fires for a seat's spell
##   (`reaction_triggered`), each foe a seat downs (`enemy_died`) and each combo a seat's staffs make
##   (`combo_cast`, MP12b: told by Spells as a staff is built), read as they are sent (a moment,
##   `ViewLater.hear_at`: the seat driving the caster, the foe's enemy id), as a find of a kind
##   (`CodexSource.KINDS`) and an id (`find`). **In runs only:** from a run's start (`run_begun`) to
##   its end or the hub (`run_ended`, `hub_changed`), so the hub's training dummies and cheat code
##   never fill it; never in a dev run (`dev_run_marked`, until the next landing) and never while a
##   replay plays (an online guest's machine, a replay watched: answer 9).
## - **A find first seen** on this save: every page of its kind listing it (`CodexPage`, the
##   registry's `codex` folder) records it: `entry_seen(id)` for the save keeper, a toast ("New in the
##   codex: Shatter", `codex_toast.gd`), and each milestone of those pages reached now
##   (`CodexPage.milestones_at`) and not yet paid on this save: `milestone_reached(id, runedust)` for
##   the save keeper (answer 28: a little Runedust, paid as reached; the hub shows it from its next
##   landing) and its toast.
## - **The pages are read** at the codex place: the one generic place menu lists them (a `CodexPage`
##   is a `PlaceRow`); a seat's act on one is done by Progression (a page read changes nothing), and
##   on `place_act_done` the keeper opens that seat's reader of the page (`hud/menus/codex`), in its
##   seat's part of the screen. It knows no place by name: any `CodexPage` is read where it stands.
##
## Added by the save keeper; its toast and readers are its own children, drawn on the HUD's layer in
## layout pixels.

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const BOSS_FIRST_TEXT: String = "Beaten for the first time: %s. Heartwood from now on"
const BOSS_LEFT_TEXT: String = "Heartwood from %s"
const ToastScript := preload("res://hud/panels/codex_toast.gd")
const HeartwoodCountScript := preload("res://hud/widgets/heartwood_count.gd")
const MenuScript := preload("res://hud/menus/codex/codex_menu.gd")

## The seats (one reader each).
const SEATS: int = 4
## A toast's words for an entry first seen, and for a milestone reached.
const NEW_TEXT: String = "New in the codex: %s"
const MILESTONE_TEXT: String = "Codex: %s, %d found"
const FULL_TEXT: String = "Codex: %s, all found"

## An entry first seen on this save: its seen id (`CodexPage.seen_id`), for the save keeper.
signal entry_seen(id: StringName)
## A milestone reached on this save (`CodexPage.milestone_id`), paying `runedust`, for the save keeper.
signal milestone_reached(id: StringName, runedust: int)

## The services (`bind`; tests give their own).
var events: EventsScript = null
var frames: FramesScript = null
var registry: Object = null
var actors: ActorsScript = null
var ui_focus: UIFocusScript = null
var input: InputManagerScript = null

## Whether a slot is in play, a run of rooms is on, and it is a dev run.
var has_slot: bool = false
var in_run: bool = false
var dev: bool = false

var _seen: Dictionary[StringName, bool] = {}
var _paid: Dictionary[StringName, bool] = {}
## The pages (found once) and each one's entries (found the first time asked).
var _pages: Array[CodexPage] = []
var _pages_found: bool = false
var _entries: Dictionary[StringName, Array] = {}
var _toast: ToastScript = null
var _menus: Array[MenuScript] = []


func _ready() -> void:
	toast()
	for seat in SEATS:
		var menu := MenuScript.new()
		menu.name = "Codex%d" % (seat + 1)
		menu.index = seat
		add_child(menu)
		_menus.append(menu)
	_bind_menus()


func bind(bus: EventsScript, frames_service: FramesScript, registry_service: Object, actors_service: ActorsScript = null, focus: UIFocusScript = null, input_service: InputManagerScript = null) -> void:
	events = bus
	frames = frames_service
	registry = registry_service
	actors = actors_service
	ui_focus = focus
	input = input_service
	_pages_found = false
	_entries.clear()
	_bind_menus()
	if events == null:
		return
	ViewLater.hear_at(events.reaction_triggered, _on_reaction_triggered, _reaction_moment)
	ViewLater.hear_at(events.enemy_died, _on_enemy_died, _foe_moment)
	ViewLater.hear_at(events.combo_cast, _on_combo_cast, _combo_moment)
	ViewLater.hear(events.run_begun, _on_run_begun)
	ViewLater.hear(events.run_restored, func(run_id: StringName, _room_id: StringName) -> void: _on_run_begun(run_id, 0))
	ViewLater.hear(events.run_ended, _on_run_ended)
	ViewLater.hear(events.hub_changed, _on_hub_changed)
	ViewLater.hear(events.dev_run_marked, _on_dev_run_marked)
	ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)
	ViewLater.hear(events.place_act_done, _on_place_act_done)
	ViewLater.hear(events.boss_beaten, _on_boss_beaten)


func _bind_menus() -> void:
	for menu: MenuScript in _menus:
		menu.bind(events, ui_focus, self)


func _process(delta: float) -> void:
	if _toast != null:
		_toast.step(delta)
	for menu: MenuScript in _menus:
		menu.step(delta)


## The slot in play's codex (`seen`: its seen ids; `paid`: its milestones reached), as the save keeper
## reads it when a slot is chosen; `has` false: no slot in play (nothing is recorded).
func take(seen: Array[StringName], paid: Array[StringName], has: bool = true) -> void:
	has_slot = has
	_seen.clear()
	_paid.clear()
	for id: StringName in seen:
		_seen[id] = true
	for id: StringName in paid:
		_paid[id] = true
	dev = false
	in_run = false


## Whether a find now would be recorded: a slot in play, in a run that is no dev run, no replay playing.
func records() -> bool:
	return has_slot and in_run and not dev and not (frames != null and frames.is_playing())


## Whether the entry of kind `kind` and id `id` is seen on this save.
func is_seen(kind: StringName, id: StringName) -> bool:
	return _seen.has(CodexPage.seen_id(kind, id))


## Whether milestone `id` is reached on this save.
func is_paid(id: StringName) -> bool:
	return _paid.has(id)


## The codex's pages, in order.
func pages() -> Array[CodexPage]:
	if not _pages_found:
		_pages = CodexPage.all_of(registry)
		_pages_found = true
	return _pages


## The entries of `page` (found once).
func entries_of(page: CodexPage) -> Array[CodexEntry]:
	var found: Array[CodexEntry] = []
	if page == null:
		return found
	if not _entries.has(page.id):
		_entries[page.id] = page.entries(registry)
	found.assign(_entries[page.id])
	return found


## How many entries of `page` are seen on this save.
func seen_on(page: CodexPage) -> int:
	var count: int = 0
	for entry: CodexEntry in entries_of(page):
		if is_seen(page.kind(), entry.id):
			count += 1
	return count


## A find of kind `kind` (`CodexSource.KINDS`) with id `id`: recorded if it is new on this save and a
## page lists it (an entry seen, its toast, each milestone reached now). False when nothing changed.
func find(kind: StringName, id: StringName) -> bool:
	if not records() or id == &"" or is_seen(kind, id):
		return false
	var listing: Array[CodexPage] = []
	var title: String = ""
	for page: CodexPage in pages():
		if page.kind() != kind:
			continue
		for entry: CodexEntry in entries_of(page):
			if entry.id == id:
				listing.append(page)
				title = entry.title
				break
	if listing.is_empty():
		return false
	var seen: StringName = CodexPage.seen_id(kind, id)
	_seen[seen] = true
	entry_seen.emit(seen)
	toast().tell(NEW_TEXT % title, 0)
	for page: CodexPage in listing:
		var total: int = entries_of(page).size()
		var count: int = seen_on(page)
		for milestone: Dictionary in page.milestones_at(count, total):
			var milestone_id: StringName = milestone["id"]
			if _paid.has(milestone_id):
				continue
			_paid[milestone_id] = true
			var pays: int = int(milestone["runedust"])
			milestone_reached.emit(milestone_id, pays)
			var words: String = FULL_TEXT % page.named() if String(milestone_id).ends_with("_full") else MILESTONE_TEXT % [page.named(), count]
			toast().tell(words, pays)
	return true


## Its toast (for tests and screenshots).
func toast() -> ToastScript:
	if _toast == null:
		_toast = ToastScript.new()
		_toast.name = "CodexToast"
		add_child(_toast)
	return _toast


## Seat `seat`'s reader (for tests and screenshots).
func menu(seat: int) -> MenuScript:
	return _menus[seat] if seat >= 0 and seat < _menus.size() else null


## Open seat `seat`'s reader of `page` (in its part of the screen). False if it could not open.
func read(seat: int, page: CodexPage) -> bool:
	var reader: MenuScript = menu(seat)
	if reader == null or page == null:
		return false
	reader.room = room_of(seat)
	return reader.open_page(page)


## Seat `seat`'s part of the screen (layout pixels): the whole picture with one seat in play, its
## quarter with more.
func room_of(seat: int) -> Rect2:
	var view: Vector2 = PictureGrid.layout_of(get_viewport() if is_inside_tree() else null)
	var joined: int = 0
	for other in SEATS:
		if input != null and input.is_joined(other):
			joined += 1
	if joined <= 1:
		return Rect2(Vector2.ZERO, view)
	var half: Vector2 = (view * 0.5).floor()
	return Rect2(Vector2(half.x * float(seat % 2), half.y * float(seat >> 1)), half)


# --- What it hears --------------------------------------------------------------------------------

## The seat whose spell `caster` is (its own wizard, or a body it drives); NONE for none. A moments'
## helper (read as the event is sent; tests/support/view_reads.gd, MOMENT_HELPERS).
func _seat_of(caster: int) -> int:
	if actors == null or caster == ActorsScript.NONE:
		return ActorsScript.NONE
	for seat in ActorsScript.SEATS:
		if actors.home_of_seat(seat) == caster:
			return seat
	return actors.seat_of(caster)


## The moment of a `reaction_triggered` (read as it is sent): only a seat's.
func _reaction_moment(args: Array) -> Variant:
	return ViewLater.NOTHING if _seat_of(int(args[0])) != ActorsScript.NONE else null


## The moment of an `enemy_died` (read as it is sent): a seat's kill, and the foe's enemy id.
func _foe_moment(args: Array) -> Variant:
	if _seat_of(int(args[0])) == ActorsScript.NONE:
		return null
	var body: Node = args[1] as Node
	var data: EnemyBase = body.get(&"data") as EnemyBase if is_instance_valid(body) else null
	return [data.id] if data != null and data.id != &"" else null


## The moment of a `combo_cast` (read as it is sent): only a seat's.
func _combo_moment(args: Array) -> Variant:
	return ViewLater.NOTHING if _seat_of(int(args[0])) != ActorsScript.NONE else null


func _on_combo_cast(_caster: int, combo: StringName) -> void:
	find(CodexSource.COMBO, combo)


func _on_reaction_triggered(_caster: int, reaction_id: StringName, _position: Vector2, _shot: int) -> void:
	find(CodexSource.REACTION, reaction_id)


func _on_enemy_died(_killer: int, _enemy: Node, _position: Vector2, _shot: int, foe: StringName) -> void:
	find(CodexSource.FOE, foe)


func _on_run_begun(_run_id: StringName, _players: int) -> void:
	in_run = true


func _on_run_ended(_victory: bool) -> void:
	in_run = false


## The hub entered (a landing): no run on, and no dev run since.
func _on_hub_changed(in_hub: bool) -> void:
	if in_hub:
		in_run = false
		dev = false


func _on_dev_run_marked() -> void:
	dev = true


func _on_main_menu_requested(_player: int) -> void:
	in_run = false
	dev = false
	for reader: MenuScript in _menus:
		reader.close_menu()


## A seat's act done at a place: a codex page read opens its reader for that seat.
func _on_place_act_done(player: int, place: StringName, row: StringName, why: String) -> void:
	if why != "":
		return
	var page := PlaceRow.find(registry, place, row) as CodexPage
	if page != null:
		read(player, page)


## A boss fell (kept staffs KS5, `boss_beaten`): the Heartwood it left, or that it will from the next time on. Said only where
## this machine's save takes it (`records`); a mini boss, which leaves none, says nothing.
func _on_boss_beaten(_run_seed: int, boss: StringName, before: int, heartwood: int, _at: Vector2) -> void:
	if not records():
		return
	var data: EnemyBase = registry.get_resource(&"bosses", boss) as EnemyBase if registry != null else null
	if data == null or data.heartwood <= 0:
		return
	if heartwood > 0:
		toast().tell(BOSS_LEFT_TEXT % data.display_name, heartwood, HeartwoodCountScript.ICON)
	elif before == 0:
		toast().tell(BOSS_FIRST_TEXT % data.display_name)
